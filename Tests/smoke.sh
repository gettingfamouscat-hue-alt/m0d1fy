#!/bin/bash
set -euo pipefail

app=${1:?Usage: bash Tests/smoke.sh path/to/Simulator.app output-dir [device-substring]}
out=${2:?Missing screenshot directory}
bundle=app.m0d1fy.ios
mkdir -p "$out"

# Use a disposable simulator so a previous run cannot satisfy a checkpoint.
udid=$(python3 - "${3:-}" <<'PY'
import json, subprocess, sys

sim = ["xcrun", "simctl"]
inventory = json.loads(subprocess.check_output(sim + ["list", "--json"]))
needle = sys.argv[1].casefold()
preferred = ["iPhone 16 Pro", "iPhone 15 Pro", "iPhone 17 Pro", "iPhone 16", "iPhone 15"]
choices = []
for runtime in inventory["runtimes"]:
    rid = runtime["identifier"]
    if not runtime.get("isAvailable") or ".iOS-" not in rid:
        continue
    version = tuple(map(int, runtime["version"].split(".")))
    models = {d["name"]: d["identifier"] for d in runtime.get("supportedDeviceTypes", [])}
    for device in inventory["devices"].get(rid, []):
        if device.get("isAvailable") and device.get("deviceTypeIdentifier"):
            models.setdefault(device["name"], device["deviceTypeIdentifier"])
    for name, model in models.items():
        if name.startswith("iPhone") and needle in name.casefold():
            rank = preferred.index(name) if name in preferred else len(preferred)
            choices.append((version, -rank, name, model, rid))
if not choices:
    sys.exit(f"No available iPhone simulator matching {needle!r}")
_, _, name, model, rid = max(choices)
print(f"Testing {name} on {rid}", file=sys.stderr)
print(subprocess.check_output(sim + ["create", "m0d1fy smoke", model, rid], text=True).strip())
PY
)
trap 'xcrun simctl delete "$udid" || true' EXIT

python3 - "$udid" <<'PY'
import subprocess, sys
try:
    subprocess.run(["xcrun", "simctl", "bootstatus", sys.argv[1], "-b"], check=True, timeout=190)
except subprocess.TimeoutExpired:
    sys.exit("Simulator failed to boot within 190 seconds")
PY

xcrun simctl install "$udid" "$app"
docs="$(xcrun simctl get_app_container "$udid" "$bundle" data)/Documents"
mkdir -p "$docs"
python3 - "$docs" <<'PY'
import sys, plistlib, zipfile, pathlib
docs = pathlib.Path(sys.argv[1])
with zipfile.ZipFile(docs / 'Example.ipa', 'w', compression=zipfile.ZIP_DEFLATED) as archive:
    archive.writestr('Payload/Example.app/Info.plist', plistlib.dumps({
        'CFBundleIdentifier':'test.example', 'CFBundleDisplayName':'Example', 'CFBundleShortVersionString':'1.2'}))
with (docs / 'Example.deb').open('wb') as f:
    f.write(b'!<arch>\n')
    for name, data in [('debian-binary',b'2.0\n'),('control.tar',bytes(1024)),('data.tar',bytes(1024))]:
        f.write(f'{name:<16}{0:<12}{0:<6}{0:<6}{"100644":<8}{len(data):<10}`\n'.encode())
        f.write(data)
(docs / 'invalid.ipa').write_bytes(bytes(32))
PY
xcrun simctl launch "$udid" "$bundle" -smokeTour
for stage in home progress reboot desktop packages tweaks modified controls lock settings ote resume prank reveal return coldstart; do
    if [[ "$stage" == coldstart ]]; then
        xcrun simctl terminate "$udid" "$bundle"
        xcrun simctl launch "$udid" "$bundle" -smokeTour -checkResume
    fi
    echo "Waiting for $stage.ready"
    deadline=$((SECONDS + 25))
    until [[ -f "$docs/$stage.ready" ]]; do
        if (( SECONDS >= deadline )); then
            echo "Timed out after 25 seconds waiting for $stage.ready" >&2
            xcrun simctl io "$udid" screenshot "$out/timeout-$stage.png" || true
            exit 1
        fi
        sleep 0.1
    done
    if [[ "$stage" != return ]]; then
        sleep 0.4
        xcrun simctl io "$udid" screenshot "$out/$stage.png"
        test -s "$out/$stage.png"
    fi
    touch "$docs/$stage.next"
done
echo "All sixteen m0d1fy checkpoints passed."
