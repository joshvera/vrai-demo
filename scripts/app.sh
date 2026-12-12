#!/usr/bin/env bash
set -euo pipefail
unset TALLY_BUG
swift build --package-path SwiftServer -c release
scripts/app-build.sh
phone=$(scripts/phone.sh)
if [[ $# == 1 ]]; then
    source scripts/backend.sh swift 8080
    export SIMCTL_CHILD_TALLY_WALKTHROUGH=1
else
    source scripts/backend.sh swift
fi
xcrun simctl install "$phone" build/DerivedData/Build/Products/Debug-iphonesimulator/TallyApp.app
SIMCTL_CHILD_TALLY_URL="$base" xcrun simctl launch --terminate-running-process "$phone" org.vrai.demo.TallyApp
if [[ $# == 1 ]]; then
    started=$(ps -p "$pid" -o lstart=)
    echo "$pid $started" > "$1"
    trap - EXIT
    echo "Tally at $base"
    exit
fi
echo "Tally at $base. Press Return to stop the server."
if [[ -t 0 ]]; then
    read -r
else
    wait "$pid"
fi
