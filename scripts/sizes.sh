#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
SPOCK=${SPOCK:-"$PWD/.spock/bin/spock"}

check() {
    printf '\n%s | modelled: %s | real when driven: %s\n' "$1" "$2" "$3"
    "$SPOCK" check model/sync.spock --model "$1" --no-cache
}

echo "All counts come from bounded model checking. HTTP starts only with just drive."
check protocol 'arbitrary submissions and merge' 'nothing'
check fifo 'two clients, FIFO queue and server' 'nothing'
check lossy 'two clients, loss, reordering and server' 'nothing'
check server 'submissions and expected merge' 'loopback HTTP and backend'
check system 'allowed transitions and fault schedule' 'ClientCore, loopback HTTP and backend'

echo
echo "Deliberate violation: alter the total in a temporary copy."
mkdir -p failures
work=$(mktemp -d failures/sizes.XXXXXXXX)
trap 'rm -f "$work/altered.spock"; rmdir "$work"' EXIT
sed 's/self.total + merged - old/self.total + merged/' model/sync.spock > "$work/altered.spock"
status=0
report=$("$SPOCK" check "$work/altered.spock" --model protocol --no-cache 2>&1) || status=$?
echo "$report"
if [[ $status != 1 || $report != *"invariant State::exact_tally is violated"* ]]; then
    echo "Expected an exact_tally counterexample" >&2
    exit 1
fi
echo "Expected counterexample found. The original model is unchanged."
