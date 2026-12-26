# m0d1fy

A SwiftUI prank for iPhone running iOS 16 or later. It has no jailbreak logic, device management, network access, special entitlements or persistent settings. The restart is a black screen, the app's M mark and a progress bar.

## Play

1. Tap **Jailbreak**. The simulated installation and restart take about 11 seconds.
2. Switch on any of 12 tweaks. After a short pause the laugh plays once, switches flip and the panel spins. Silent Mode silences the clip. Reduce Motion disables the spin and limits the stickers.
3. Tap **Skip** during the effect to stop the audio and see the reveal. **Play again** returns to the start. Leaving the app during the prank also stops playback.

## Run on an iPhone

The local source archive includes all four resources. Extract it, open `m0d1fy.xcodeproj` in Xcode, and choose the m0d1fy target. Under **Signing & Capabilities**, select your development team and use a unique bundle identifier if needed. Select your iPhone and press Run.

The supplied IPA is an **unsigned arm64 device build**. Installing it requires a valid iOS signature and provisioning for the target device. It cannot be installed by opening the file in Files.

## Build and verify

The Git repository excludes the artwork and audio. The complete local project includes these files in `Resources/`.

- `Mark.png` is the original M artwork.
- `AppIcon60x60@2x.png` and `AppIcon60x60@3x.png` are its 120 and 180 pixel icon exports.
- `laugh.mp3` contains the original 6.59 second recording.

To reproduce the unsigned package on a Mac with Xcode and Python 3.9 or later, run these commands at the project root.

```sh
xcodebuild -quiet -project m0d1fy.xcodeproj -scheme m0d1fy \
  -configuration Release -destination 'generic/platform=iOS' \
  -derivedDataPath build CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO \
  ARCHS=arm64 build
python3 Tools/package.py build/Build/Products/Release-iphoneos/m0d1fy.app/m0d1fy
python3 Tools/package.py --verify
```

The workflow builds the device executable and tests the sequence on a simulator with a substitute mark and silent audio. It keeps the executable and test screenshots in a private draft release. Pass the downloaded executable to `python Tools/package.py` in the local project to build `dist/m0d1fy.ipa`. The packager checks the device platform, deployment target, SwiftUI link, icons, executable permissions and the original MP3 hash. If replacing the audio on purpose, update the expected SHA-256 in the packager.
