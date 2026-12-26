# m0d1fy

An offline demo for Windows and iPhone with a dark interface, a custom progress dial and 12 interactive switches. All effects stay inside the app.

[Windows EXE](https://github.com/gettingfamouscat-hue-alt/m0d1fy/releases/latest/download/m0d1fy.exe) · [iPhone IPA](https://github.com/gettingfamouscat-hue-alt/m0d1fy/releases/latest/download/m0d1fy.ipa) · [Release notes](https://github.com/gettingfamouscat-hue-alt/m0d1fy/releases/latest)

Choose **Jailbreak**, wait for the dial to finish, then try a switch on the **Customization** screen.

## Run on Windows

Download **m0d1fy.exe** and open it on Windows 10 or 11 with .NET Framework 4.8. The unsigned portable app includes the artwork and sound. It runs as a regular user with no installation. The progress dial goes straight to Desktop, Taskbar and System controls with no restart screen.

Use **Esc** to cancel or return, or close the window at any time. The desktop version respects the Windows animation setting.

## Run on an iPhone

The SwiftUI app supports iOS 16 and later and respects Silent Mode and Reduce Motion. The release IPA is an **unsigned arm64 device build**. Installation requires a valid iOS signature and provisioning for your iPhone.

To run from source, prepare the resources below and open `m0d1fy.xcodeproj` in Xcode. Select the m0d1fy target, choose your team under **Signing & Capabilities**, then select your iPhone and press Run.

## Build and verify on Windows

Use Windows PowerShell 5.1 and FFmpeg on your PATH. If the `Resources` folder is missing, open a copy of the release IPA as a ZIP and copy the PNG and MP3 files from `Payload/m0d1fy.app` into `Resources`. From the project root, run the following commands.

```powershell
powershell.exe -NoProfile -File Windows\Build.ps1
powershell.exe -NoProfile -STA -File Windows\Test.ps1 -Realtime
```

The build produces `dist/m0d1fy.exe`. The tests run offscreen without playing sound. They verify the embedded media, exercise the controls and timing, and save screenshots under `.build/windows/screens`.

## Build and verify on macOS

The complete local project includes the artwork and audio. If using a Git checkout or GitHub's source archive, download the matching IPA and place it at the project root. On macOS, copy the bundled resources into the project with these commands.

```sh
mkdir -p Resources
unzip -jn m0d1fy.ipa 'Payload/m0d1fy.app/*.png' 'Payload/m0d1fy.app/*.mp3' -d Resources
```

To reproduce the unsigned package on a Mac with Xcode and Python 3.9 or later, run these commands at the project root.

```sh
xcodebuild -quiet -project m0d1fy.xcodeproj -scheme m0d1fy \
  -configuration Release -destination 'generic/platform=iOS' \
  -derivedDataPath build CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO \
  ARCHS=arm64 build
python3 Tools/package.py build/Build/Products/Release-iphoneos/m0d1fy.app/m0d1fy
python3 Tools/package.py --verify
```

The workflow uses a substitute mark and silent audio for simulator tests. The packaging script checks the device platform, deployment target, SwiftUI link, icons, executable permissions and original audio checksum before writing `dist/m0d1fy.ipa`.
