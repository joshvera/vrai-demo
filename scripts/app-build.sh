#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."

export CLANG_MODULE_CACHE_PATH="$PWD/build/ModuleCache"
mkdir -p "$CLANG_MODULE_CACHE_PATH"
/opt/homebrew/bin/xcodegen generate --spec TallyApp/project.yml

# Prefer a booted phone. Use the newest installed runtime otherwise.
phone=$(xcrun simctl list devices available -j | python3 -c '
import json, sys
phones = []
for runtime, devices in json.load(sys.stdin)["devices"].items():
    if ".iOS-" not in runtime:
        continue
    version = tuple(map(int, runtime.split(".iOS-")[1].split("-")))
    for device in devices:
        if version >= (17,) and device["name"].startswith("iPhone "):
            phones.append((device["state"] == "Booted", version, device["name"]))
if not phones:
    sys.exit("Install an iPhone simulator with iOS 17 or later.")
print(max(phones)[2])
')
echo "Building for $phone"
xcodebuild -project TallyApp/TallyApp.xcodeproj -scheme TallyApp \
    -destination "platform=iOS Simulator,name=$phone" \
    -derivedDataPath ./build/DerivedData -jobs 6 -disableAutomaticPackageResolution \
    -skipPackageUpdates "${@:-build}"
