#!/usr/bin/env bash
set -euo pipefail
unset TALLY_BUG
swift build --package-path SwiftServer -c release
scripts/app-build.sh
phone=$(scripts/phone.sh)
source scripts/backend.sh swift
xcrun simctl install "$phone" build/DerivedData/Build/Products/Debug-iphonesimulator/TallyApp.app
SIMCTL_CHILD_TALLY_URL="$base" xcrun simctl launch --terminate-running-process "$phone" org.vrai.demo.TallyApp
echo "Tally at $base. Press Ctrl-C to stop the server."
trap "exit 0" INT
wait "$pid"
