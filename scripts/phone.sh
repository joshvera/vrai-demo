#!/usr/bin/env bash
set -euo pipefail
# Use the same UDID for installation, taps and recording even with several booted phones.
phone=$(xcrun simctl list devices available -j | python3 -c '
import json, sys
phones = []
for runtime, devices in json.load(sys.stdin)["devices"].items():
    if ".iOS-" not in runtime:
        continue
    version = tuple(map(int, runtime.split(".iOS-")[1].split("-")))
    for device in devices:
        if version >= (17,) and device["name"].startswith("iPhone "):
            phones.append((device["state"] == "Booted", version, device["name"], device["udid"]))
if not phones:
    sys.exit("Install an iPhone simulator with iOS 17 or later.")
print(max(phones)[-1])
')
xcrun simctl bootstatus "$phone" -b >&2
echo "$phone"
