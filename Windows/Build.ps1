# Run with Windows PowerShell 5.1 or PowerShell 7 on Windows.
$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest

$root = Split-Path -Parent $PSScriptRoot
$work = Join-Path $root '.build\windows'
$dist = Join-Path $root 'dist'
$mark = Join-Path $root 'Resources\Mark.png'
$audio = Join-Path $root 'Resources\laugh.mp3'
$icon = Join-Path $work 'm0d1fy.ico'
$wave = Join-Path $work 'Laugh.wav'
$manifest = Join-Path $PSScriptRoot 'app.manifest'
$surface = Join-Path $PSScriptRoot 'Surface.xaml'
$output = Join-Path $dist 'm0d1fy.exe'

$framework = Join-Path $env:WINDIR 'Microsoft.NET\Framework64\v4.0.30319'
if (-not (Test-Path -LiteralPath "$framework\csc.exe")) {
    $framework = Join-Path $env:WINDIR 'Microsoft.NET\Framework\v4.0.30319'
}
$compiler = Join-Path $framework 'csc.exe'
foreach ($file in @($compiler, $mark, $audio)) {
    if (-not (Test-Path -LiteralPath $file -PathType Leaf)) {
        throw "Required file missing: $file"
    }
}
$ffmpeg = (Get-Command ffmpeg.exe -CommandType Application | Select-Object -First 1).Source
[void][IO.Directory]::CreateDirectory($work)
[void][IO.Directory]::CreateDirectory($dist)
Add-Type -AssemblyName System.Drawing

function Write-AppIcon([string]$Source, [string]$Destination) {
    $sizes = @(16, 24, 32, 48, 64, 128, 256)
    $frames = [Collections.Generic.List[byte[]]]::new()
    $image = [Drawing.Image]::FromFile($Source)
    $attributes = [Drawing.Imaging.ImageAttributes]::new()
    try {
        $attributes.SetWrapMode([Drawing.Drawing2D.WrapMode]::TileFlipXY)
        foreach ($size in $sizes) {
            $bitmap = [Drawing.Bitmap]::new($size, $size, [Drawing.Imaging.PixelFormat]::Format32bppArgb)
            $graphics = [Drawing.Graphics]::FromImage($bitmap)
            $stream = [IO.MemoryStream]::new()
            try {
                $graphics.InterpolationMode = [Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
                $graphics.PixelOffsetMode = [Drawing.Drawing2D.PixelOffsetMode]::HighQuality
                $bounds = [Drawing.Rectangle]::new(0, 0, $size, $size)
                $graphics.DrawImage($image, $bounds, 0, 0, $image.Width, $image.Height,
                    [Drawing.GraphicsUnit]::Pixel, $attributes)
                $bitmap.Save($stream, [Drawing.Imaging.ImageFormat]::Png)
                $frames.Add($stream.ToArray())
            }
            finally {
                $stream.Dispose()
                $graphics.Dispose()
                $bitmap.Dispose()
            }
        }
    }
    finally {
        $attributes.Dispose()
        $image.Dispose()
    }

    # ICO has a six-byte header and one 16-byte directory entry per PNG.
    $writer = [IO.BinaryWriter]::new([IO.File]::Create($Destination))
    try {
        $writer.Write([uint16]0)
        $writer.Write([uint16]1)
        $writer.Write([uint16]$frames.Count)
        $offset = 6 + 16 * $frames.Count
        for ($i = 0; $i -lt $frames.Count; $i++) {
            $dimension = [byte]($sizes[$i] % 256) # Zero means 256 pixels.
            $writer.Write($dimension)
            $writer.Write($dimension)
            $writer.Write([uint16]0)
            $writer.Write([uint16]1)
            $writer.Write([uint16]32)
            $writer.Write([uint32]$frames[$i].Length)
            $writer.Write([uint32]$offset)
            $offset += $frames[$i].Length
        }
        foreach ($frame in $frames) { $writer.Write($frame) }
    }
    finally {
        $writer.Dispose()
    }
}

Write-AppIcon $mark $icon
& $ffmpeg -hide_banner -loglevel error -nostdin -y -i $audio -map 0:a:0 -map_metadata -1 `
    -ac 2 -ar 44100 -c:a pcm_s16le -fflags +bitexact -f wav $wave
if ($LASTEXITCODE -ne 0) { throw "FFmpeg failed with exit code $LASTEXITCODE" }

$sources = @(Get-ChildItem -LiteralPath $PSScriptRoot -Filter '*.cs' -File | Sort-Object Name)
if (-not $sources.Count -or -not (Test-Path -LiteralPath $manifest -PathType Leaf) -or
    -not (Test-Path -LiteralPath $surface -PathType Leaf)) {
    throw 'Expected C# source files, app.manifest and Surface.xaml in Windows.'
}
$options = @(
    '/nologo', '/noconfig', '/langversion:5', '/codepage:65001', '/target:winexe', '/platform:anycpu',
    '/optimize+', '/debug-', '/main:M0d1fy.Program', "/out:$output",
    "/win32manifest:$manifest", "/win32icon:$icon",
    "/resource:$mark,Mark.png", "/resource:$wave,Laugh.wav", "/resource:$surface,Surface.xaml",
    "/reference:$framework\System.dll", "/reference:$framework\System.Core.dll",
    "/reference:$framework\System.Xml.dll", "/reference:$framework\System.Xaml.dll",
    "/reference:$framework\WPF\WindowsBase.dll",
    "/reference:$framework\WPF\PresentationCore.dll",
    "/reference:$framework\WPF\PresentationFramework.dll"
)
& $compiler @options $sources.FullName
if ($LASTEXITCODE -ne 0) { throw "C# compilation failed with exit code $LASTEXITCODE" }
Write-Output "Built $output"
