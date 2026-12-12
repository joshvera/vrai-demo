#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."

merge=max
unset TALLY_BUG
if [[ $# == 2 && $1 == --bug && $2 == assign ]]; then
    merge=assign
    export TALLY_BUG=assign
elif [[ $# != 0 ]]; then
    echo "usage: $0 [--bug assign]" >&2
    exit 2
fi

export CLANG_MODULE_CACHE_PATH="$PWD/build/ModuleCache"
swift build --package-path SwiftServer -c release --cache-path "$PWD/build/swift-cache"
# Starts a dedicated loopback server, sets base and traps EXIT for cleanup.
source scripts/backend.sh swift
scripts/app-build.sh test -only-testing:TallyAppTests -parallel-testing-enabled NO \
    "TALLY_SMOKE_URL=$base" "TALLY_SMOKE_MERGE=$merge"
