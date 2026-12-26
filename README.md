# m0d1fy

A SwiftUI demo for iPhone with a dark interface, a custom progress dial and 12 interactive switches. It runs offline on iOS 16 or later.

[Download m0d1fy.ipa](https://github.com/gettingfamouscat-hue-alt/m0d1fy/releases/latest/download/m0d1fy.ipa) · [Release notes](https://github.com/gettingfamouscat-hue-alt/m0d1fy/releases/latest)

Tap **Jailbreak**, wait for the progress dial to finish, then try a switch on the **Customization** screen. The app respects Silent Mode and Reduce Motion.

## Run on an iPhone

The release IPA is an **unsigned arm64 device build**. Installation requires a valid iOS signature and provisioning for your iPhone.

To run from source, prepare the resources below and open `m0d1fy.xcodeproj` in Xcode. Select the m0d1fy target, choose your team under **Signing & Capabilities**, then select your iPhone and press Run.

## Build and verify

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
