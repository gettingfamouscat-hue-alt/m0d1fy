"""Assemble or verify m0d1fy's unsigned device IPA using Python 3's standard library."""

import argparse
import hashlib
import plistlib
import stat
import struct
import tempfile
import zipfile
from pathlib import Path


ROOT = Path(__file__).resolve().parents[1]
IPA = ROOT / "dist" / "m0d1fy.ipa"
APP = "Payload/m0d1fy.app/"
RESOURCES = ("Mark.png", "AppIcon60x60@2x.png", "AppIcon60x60@3x.png", "laugh.mp3")
# Pin the user's original clip to catch truncated downloads and placeholder audio.
LAUGH_SHA256 = "1a8862951f78fa5745a126254770c133e8a5b8b33745f1b5f898d78508e095ba"


def check(condition, message):
    if not condition:
        raise ValueError(message)


def device_sdk(binary):
    """Check the actual Mach-O load commands, rejecting simulator builds and signed input."""
    magic, cpu, _, kind, count, size, _, _ = struct.unpack_from("<8I", binary)
    check((magic, cpu, kind) == (0xFEEDFACF, 0x0100000C, 2),
          "Expected a thin arm64 Mach-O executable")
    offset, end = 32, 32 + size
    check(end <= len(binary), "Truncated Mach-O header")
    entry, sdk, text_size, swiftui = 0, 0, 0, False
    for _ in range(count):
        cmd, length = struct.unpack_from("<II", binary, offset)
        check(length >= 8 and length % 8 == 0 and offset + length <= end,
              "Invalid Mach-O load command")
        chunk = binary[offset:offset + length]
        if cmd == 0x1D:  # LC_CODE_SIGNATURE
            raise ValueError("Expected an unsigned executable. Build with code signing disabled.")
        if cmd == 0x32:  # LC_BUILD_VERSION
            platform, minimum, sdk, _ = struct.unpack_from("<4I", chunk, 8)
            check(platform == 2 and minimum == 0x00100000, "Expected iPhoneOS target 16.0")
        elif cmd == 0x19 and chunk[8:24].rstrip(b"\0") == b"__TEXT":  # LC_SEGMENT_64
            start, text_size, _, protection = struct.unpack_from("<QQII", chunk, 40)
            check(start == 0 and protection & 4, "Invalid __TEXT segment")
        elif cmd == 0x80000028:  # LC_MAIN
            entry, _ = struct.unpack_from("<QQ", chunk, 8)
        elif cmd in (0xC, 0x80000018):  # LC_LOAD_DYLIB, LC_LOAD_WEAK_DYLIB
            name_offset, = struct.unpack_from("<I", chunk, 8)
            name = chunk[name_offset:].split(b"\0", 1)[0]
            swiftui |= name == b"/System/Library/Frameworks/SwiftUI.framework/SwiftUI"
        offset += length
    check(offset == end and end <= entry < text_size <= len(binary), "Missing or invalid entry point")
    check(swiftui, "SwiftUI framework is missing")
    check(sdk >= 0x00100000, "Missing or incompatible iOS SDK version")
    return f"iphoneos{sdk >> 16}.{(sdk >> 8) & 255}"


def bundle_info(sdk):
    info = plistlib.loads((ROOT / "App" / "Info.plist").read_bytes())
    info.update(CFBundleIdentifier="app.m0d1fy.prank", CFBundleSupportedPlatforms=["iPhoneOS"],
                MinimumOSVersion="16.0", UIDeviceFamily=[1], DTPlatformName="iphoneos",
                DTSDKName=sdk)
    return info


def verify(path):
    with zipfile.ZipFile(path) as archive:
        expected = {"Payload/", APP} | {APP + name for name in ("Info.plist", "m0d1fy", *RESOURCES)}
        check(sorted(archive.namelist()) == sorted(expected), "Unexpected or missing IPA entries")
        for item in archive.infolist():
            mode = item.external_attr >> 16
            if item.is_dir():
                check(mode == (stat.S_IFDIR | 0o755), f"Invalid directory mode for {item.filename}")
            else:
                expected_mode = 0o755 if item.filename == APP + "m0d1fy" else 0o644
                check(mode == (stat.S_IFREG | expected_mode), f"Invalid file mode for {item.filename}")
        sdk = device_sdk(archive.read(APP + "m0d1fy"))
        info = plistlib.loads(archive.read(APP + "Info.plist"))
        check(info == bundle_info(sdk) and "$(" not in str(info), "Incorrect or unresolved Info.plist")
        for key in ("CFBundleExecutable", "CFBundleName", "CFBundleDisplayName"):
            check(info.get(key) == "m0d1fy", f"Incorrect {key}")
        check(info.get("CFBundlePackageType") == "APPL", "Incorrect bundle type")
        icons = info.get("CFBundleIcons", {}).get("CFBundlePrimaryIcon", {})
        check("AppIcon60x60" in icons.get("CFBundleIconFiles", []), "Missing icon declaration")
        for name, side in zip(RESOURCES[:3], (None, 120, 180)):
            png = archive.read(APP + name)
            check(png == (ROOT / "Resources" / name).read_bytes(), f"Changed asset {name}")
            check(png.startswith(b"\x89PNG\r\n\x1a\n\0\0\0\rIHDR") and b"IEND" in png[-12:],
                  f"Invalid PNG {name}")
            width, height = struct.unpack_from(">II", png, 16)
            check(width and height and (not side or width == height == side), f"Wrong size for {name}")
        audio = archive.read(APP + "laugh.mp3")
        check(hashlib.sha256(audio).hexdigest() == LAUGH_SHA256, "Incorrect or damaged laugh.mp3")
    return sdk


def package(executable):
    binary = executable.read_bytes()
    info = bundle_info(device_sdk(binary))
    IPA.parent.mkdir(parents=True, exist_ok=True)
    with tempfile.NamedTemporaryFile(dir=IPA.parent, delete=False) as temp:
        staging = Path(temp.name)
    try:
        with zipfile.ZipFile(staging, "w") as archive:
            def add(name, data, mode):
                item = zipfile.ZipInfo(name)
                item.create_system = 3  # UNIX file modes, even when packaging on Windows
                item.external_attr = mode << 16
                if name.endswith("/"):
                    item.external_attr |= 0x10
                else:
                    item.compress_type = zipfile.ZIP_DEFLATED
                archive.writestr(item, data)

            for folder in ("Payload/", APP):
                add(folder, b"", stat.S_IFDIR | 0o755)
            add(APP + "m0d1fy", binary, stat.S_IFREG | 0o755)
            add(APP + "Info.plist", plistlib.dumps(info, fmt=plistlib.FMT_BINARY), stat.S_IFREG | 0o644)
            for name in RESOURCES:
                add(APP + name, (ROOT / "Resources" / name).read_bytes(), stat.S_IFREG | 0o644)
        sdk = verify(staging)
        staging.replace(IPA)
        return sdk
    finally:
        staging.unlink(missing_ok=True)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("executable", nargs="?", type=Path, help="Unsigned iPhoneOS executable")
    parser.add_argument("--verify", nargs="?", type=Path, const=IPA, metavar="IPA",
                        help="Check an existing IPA against this project (default dist/m0d1fy.ipa)")
    args = parser.parse_args()
    if bool(args.executable) == bool(args.verify):
        parser.error("Provide either an executable to package or --verify [IPA]")
    try:
        version = verify(args.verify) if args.verify else package(args.executable)
    except (OSError, ValueError, struct.error, zipfile.BadZipFile, plistlib.InvalidFileException) as exc:
        parser.exit(1, f"Packaging check failed: {exc}\n")
    print(f"Verified {args.verify or IPA} (unsigned arm64, {version}, iOS 16.0+, SwiftUI)")
