#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."

export CLANG_MODULE_CACHE_PATH="$PWD/build/ModuleCache"
mkdir -p "$CLANG_MODULE_CACHE_PATH"
xcodegen generate --spec TallyApp/project.yml
destination="generic/platform=iOS Simulator"
if [[ $# == 0 ]]; then
    set -- build
else
    destination="platform=iOS Simulator,id=${TALLY_PHONE:-$(scripts/phone.sh)}"
fi
if [[ ${TALLY_TEST_LOG:-} != full ]]; then set -- -quiet "$@"; fi
xcodebuild -project TallyApp/TallyApp.xcodeproj -scheme TallyApp \
    -destination "$destination" -derivedDataPath ./build/DerivedData -jobs 6 \
    -disableAutomaticPackageResolution -skipPackageUpdates "$@"
