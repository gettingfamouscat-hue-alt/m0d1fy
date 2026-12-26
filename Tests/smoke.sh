#!/bin/bash
set -euo pipefail

app=${1:?Usage: bash Tests/smoke.sh path/to/Simulator.app output-dir [device-substring]}
out=${2:?Missing screenshot directory}
bundle=app.m0d1fy.prank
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
    subprocess.run(["xcrun", "simctl", "bootstatus", sys.argv[1], "-b"], check=True, timeout=140)
except subprocess.TimeoutExpired:
    sys.exit("Simulator failed to boot within 140 seconds")
PY

xcrun simctl install "$udid" "$app"
docs="$(xcrun simctl get_app_container "$udid" "$bundle" data)/Documents"
xcrun simctl launch "$udid" "$bundle" -smokeTour
for stage in home progress reboot panel prank reveal reset; do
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
    if [[ "$stage" != reset ]]; then
        sleep 0.4
        xcrun simctl io "$udid" screenshot "$out/$stage.png"
        test -s "$out/$stage.png"
    fi
    touch "$docs/$stage.next"
done
echo "All seven m0d1fy checkpoints passed."
