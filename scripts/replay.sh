#!/usr/bin/env bash
set -euo pipefail
unset TALLY_BUG
mode=$1
backend=swift
test=testCountAtTwoDoors
payload=
if [[ $mode != opening ]]; then
    test=testSavedInputs
    plan=$(python3 -B scripts/plan.py "$2" "$3")
    read -r backend merge name expected payload <<< "$plan"
    if [[ $merge == assign ]]; then export TALLY_BUG=assign; fi
    echo "Replaying $name on the current checkout"
fi
if [[ $backend == swift ]]; then
    swift build --package-path SwiftServer -c release
else
    cargo build --manifest-path rust-server/Cargo.toml --release --offline
fi
TALLY_PHONE=$(scripts/phone.sh)
export TALLY_PHONE
source scripts/backend.sh "$backend"
log=build/phone.log
TALLY_TEST_LOG=full NSUnbufferedIO=YES scripts/app-build.sh test -parallel-testing-enabled NO \
    "-only-testing:TallyUITests/ReplayTests/$test" "TALLY_URL=$base" "TALLY_REPLAY=$payload" \
    2>&1 | tee "$log" | python3 -u scripts/capture.py "$mode" "${name:-opening}"
if [[ $mode != opening ]]; then
    state=$(http --fail "$base/state")
    echo "Server replied $state"
    [[ $state == "$expected" ]] || { echo "Wrong server state, expected $expected" >&2; exit 1; }
fi
