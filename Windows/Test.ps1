# Run with Windows PowerShell 5.1 in STA mode after Windows/Build.ps1.
# The real window stays offscreen. Use -Realtime to also exercise the dispatcher clock.
param([switch]$Realtime)
$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest
if ([Threading.Thread]::CurrentThread.GetApartmentState() -ne 'STA') {
    throw 'Run this test using powershell.exe -NoProfile -STA -File Windows\Test.ps1'
}
Add-Type -AssemblyName WindowsBase, PresentationCore, PresentationFramework, System.Xaml
$root = Split-Path -Parent $PSScriptRoot
$screens = Join-Path $root '.build\windows\screens'
$assembly = [Reflection.Assembly]::LoadFrom((Join-Path $root 'dist\m0d1fy.exe'))

function Assert-EmbeddedResources {
    $references = @($assembly.GetReferencedAssemblies() | ForEach-Object { $_.Name })
    $framework = @('mscorlib', 'System', 'System.Core', 'System.Xaml',
                   'WindowsBase', 'PresentationCore', 'PresentationFramework')
    foreach ($reference in $references) {
        if ($reference -notin $framework) { throw "Unexpected dependency $reference" }
    }
    foreach ($reference in 'PresentationCore', 'PresentationFramework', 'WindowsBase') {
        if ($reference -notin $references) { throw "Missing WPF dependency $reference" }
    }
    foreach ($name in 'Mark.png', 'Laugh.wav', 'Surface.xaml') {
        if ($name -cnotin $assembly.GetManifestResourceNames()) { throw "Missing resource $name" }
    }
    $mark = $assembly.GetManifestResourceStream('Mark.png')
    try {
        $source = Get-FileHash -LiteralPath (Join-Path $root 'Resources\Mark.png')
        if ((Get-FileHash -InputStream $mark).Hash -ne $source.Hash) { throw 'Embedded mark differs from Mark.png' }
    }
    finally { $mark.Dispose() }

    $wave = $assembly.GetManifestResourceStream('Laugh.wav')
    $reader = [IO.BinaryReader]::new($wave)
    try {
        if ((-join $reader.ReadChars(4)) -cne 'RIFF' -or $reader.ReadUInt32() + 8 -ne $wave.Length -or
            (-join $reader.ReadChars(4)) -cne 'WAVE') { throw 'Invalid RIFF/WAVE header' }
        $rate = $samples = 0
        while ($wave.Position + 8 -le $wave.Length) {
            $id = -join $reader.ReadChars(4)
            $size = $reader.ReadUInt32()
            $end = $wave.Position + $size
            if ($end -gt $wave.Length) { throw 'Truncated WAV chunk' }
            if ($id -ceq 'fmt ') {
                if ($size -lt 16 -or $reader.ReadUInt16() -ne 1 -or $reader.ReadUInt16() -ne 2 -or
                    $reader.ReadUInt32() -ne 44100) { throw 'Expected 44.1 kHz stereo PCM' }
                $rate = $reader.ReadUInt32()
                if ($rate -ne 176400 -or $reader.ReadUInt16() -ne 4 -or $reader.ReadUInt16() -ne 16) {
                    throw 'Expected 16-bit stereo PCM with four bytes per frame'
                }
            }
            if ($id -ceq 'data') { $samples = $size }
            $wave.Position = $end + ($size % 2)
        }
        if (-not $rate -or [Math]::Abs($samples / $rate - 6.59) -gt 0.06) {
            throw 'Expected a laugh of approximately 6.59 seconds'
        }
    }
    finally { $reader.Dispose() }
}

function Assert-Stage([string]$Expected) {
    $actual = $stageField.GetValue($window).ToString()
    if ($actual -cne $Expected) { throw "Expected $Expected, got $actual" }
}

function Wait-ForStage([string]$From, [string]$To, [double]$Minimum) {
    $clock = [Diagnostics.Stopwatch]::StartNew()
    $pulse = [Windows.Threading.DispatcherTimer]::new()
    $pulse.Interval = [TimeSpan]::FromMilliseconds(50)
    $pulse.add_Tick({ $frame.Continue = $false })
    $pulse.Start()
    try {
        while ($stageField.GetValue($window).ToString() -ceq $From) {
            if ($clock.Elapsed.TotalSeconds -gt ($Minimum + 4)) { throw "Timeout in $From" }
            $frame = [Windows.Threading.DispatcherFrame]::new()
            [Windows.Threading.Dispatcher]::PushFrame($frame)
        }
    }
    finally { $pulse.Stop() }
    Assert-Stage $To
    if ($clock.Elapsed.TotalSeconds -lt $Minimum) { throw "$From ended too soon" }
    Write-Output ("{0} -> {1} in {2:N2}s" -f $From, $To, $clock.Elapsed.TotalSeconds)
}

function Invoke-Advance([double]$Seconds, [string]$Expected) {
    [void]$advance.Invoke($window, [object[]]@($Seconds))
    Assert-Stage $Expected
}

function Invoke-Button([string]$Name, [string]$Expected) {
    $button = $grid.FindName($Name)
    if ($button -isnot [Windows.Controls.Button] -or -not $button.IsEnabled -or $button.Visibility -ne 'Visible') {
        throw "Button $Name is unavailable"
    }
    $button.RaiseEvent([Windows.RoutedEventArgs]::new([Windows.Controls.Button]::ClickEvent, $button))
    Assert-Stage $Expected
}

function Assert-Switches([bool]$Expected) {
    foreach ($toggle in $switches) {
        if ($toggle.IsChecked -ne $Expected) { throw "Expected every switch to be $Expected" }
    }
}

function Save-Frame([string]$Name) {
    $view.Measure([Windows.Size]::new(876, 556))
    $view.Arrange([Windows.Rect]::new(0, 0, 876, 556))
    $view.UpdateLayout()
    $image = [Windows.Media.Imaging.RenderTargetBitmap]::new(876, 556, 96, 96, [Windows.Media.PixelFormats]::Pbgra32)
    $image.Render($view)
    $encoder = [Windows.Media.Imaging.PngBitmapEncoder]::new()
    $encoder.Frames.Add([Windows.Media.Imaging.BitmapFrame]::Create($image))
    $stream = [IO.File]::Create((Join-Path $screens "$Name.png"))
    try {
        $encoder.Save($stream)
        if ($stream.Length -lt 5000) { throw "Blank screenshot at $Name" }
    }
    finally { $stream.Dispose() }
}

Assert-EmbeddedResources
[void][IO.Directory]::CreateDirectory($screens)
$type = $assembly.GetType('M0d1fy.DesktopWindow', $true)
$flags = [Reflection.BindingFlags]'Instance, NonPublic'
$stageField = $type.GetField('stage', $flags)
$advance = $type.GetMethod('Advance', $flags)
$constructor = $type.GetConstructor($flags, $null, [type[]]@([bool]), $null)
$window = $constructor.Invoke([object[]]@($false))
try {
    $view = $window.Content
    $grid = $view.Child
    if ($view -isnot [Windows.Controls.Viewbox] -or $grid -isnot [Windows.Controls.Grid] -or
        $grid.Width -ne 876 -or $grid.Height -ne 556) { throw 'Unexpected window layout' }
    Assert-Stage Home
    Save-Frame home
    Invoke-Button Primary Progress
    Invoke-Advance 2.6 Progress
    Save-Frame progress
    Invoke-Button Primary Home

    Invoke-Button Primary Progress
    Invoke-Advance 8 Panel
    if ($grid.FindName('Panel').Visibility -ne 'Visible') { throw 'Missing customization panel' }
    $switches = foreach ($name in 'DesktopItems', 'TaskbarItems', 'SystemItems') {
        $stack = $grid.FindName($name)
        $buttons = @($stack.Children | Where-Object { $_ -is [Windows.Controls.Primitives.ToggleButton] })
        if ($stack -isnot [Windows.Controls.StackPanel] -or $buttons.Count -ne 4) {
            throw "Expected four switches in $name"
        }
        $buttons
    }
    Assert-Switches $false
    Save-Frame panel
    $switches[0].IsChecked = $true
    Assert-Stage Armed
    Invoke-Advance 1.0 Armed
    Invoke-Advance 1.5 Party
    Invoke-Advance 1.1 Party
    Save-Frame party
    Invoke-Advance 1.85 Party
    Assert-Switches $true
    Invoke-Advance 2.05 Party
    Assert-Switches $false
    Invoke-Button Skip Reveal
    Save-Frame reveal
    Invoke-Button Primary Home

    # Repeat with another switch and let the animation finish on its own.
    Invoke-Button Primary Progress
    Invoke-Advance 8 Panel
    Assert-Switches $false
    $switches[-1].IsChecked = $true
    Assert-Stage Armed
    Invoke-Advance 1.5 Party
    Invoke-Advance 7.5 Reveal
    Invoke-Button Primary Home
    Invoke-Button Primary Progress
    Invoke-Advance 8 Panel
    Assert-Switches $false
    Invoke-Button Reset Home
    if ($Realtime) {
        Invoke-Button Primary Progress
        Wait-ForStage Progress Panel 6.4
        $switches[5].IsChecked = $true
        Wait-ForStage Armed Party 1.2
        Wait-ForStage Party Reveal 6.4
        Invoke-Button Primary Home
    }
}
finally { $window.Close() }
Write-Output "Windows smoke test passed. Five screenshots saved in $screens"
