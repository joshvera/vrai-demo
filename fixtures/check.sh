#!/bin/sh
set -eu
cd "$(dirname "$0")/.."
SPOCK=${SPOCK:-"$PWD/.spock/bin/spock"}

check_trace() {
    "$SPOCK" trace check model/sync.spock "fixtures/$1.jsonl" --model "$2" --require-all-actions
}

check_trace server server
check_trace system system

# An earlier divergence (e.g. a typo in the prefix) would also exit 14.
code=0
report=$(check_trace bug system 2>&1) || code=$?
if [ "$code" -ne 14 ] ||
    ! printf '%s\n' "$report" | grep -Fq 'matches line 7 of fixtures/bug.jsonl' ||
    ! printf '%s\n' "$report" | grep -Fq 'State::deliver(0, 1) differs' ||
    ! printf '%s\n' "$report" | grep -Fq 'store: the line says Tally { total: 1, counts: [1, 0] }, the spec gives Tally { total: 2, counts: [2, 0] }'
then
    printf 'Expected exit 14 for the stale delivery on line 7, got %s\n%s\n' "$code" "$report" >&2
    exit 1
fi
printf 'bug: expected divergence (exit %s)\n' "$code"
printf '%s\n' "$report" | grep -F 'store: the line says'
