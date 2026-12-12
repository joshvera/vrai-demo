#!/usr/bin/env bash
set -euo pipefail
unset TALLY_BUG
swift build --package-path SwiftServer -c release
scripts/app-build.sh
phone=$(scripts/phone.sh)
source scripts/backend.sh swift
xcrun simctl install "$phone" build/DerivedData/Build/Products/Debug-iphonesimulator/TallyApp.app
SIMCTL_CHILD_TALLY_URL="$base" xcrun simctl launch --terminate-running-process "$phone" org.vrai.demo.TallyApp
echo "Tally at $base. Press Return to stop the server."
if [[ -t 0 ]]; then
    read -r
else
    wait "$pid"
fi
