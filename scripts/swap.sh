#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
unset SPOCK_DRIVE_SEED
mkdir -p Drive/.build
traces=$(mktemp -d Drive/.build/swap.XXXXXXXX)
echo "Observed traces in $traces"
for backend in swift rust; do
    echo "$backend / system / 867..1067"
    mkdir "$traces/$backend"
    TALLY_TRACES="$traces/$backend" ./run --backend "$backend" --model system --seeds 867..1067
done

for seed in 867 868 869; do
    swift="$traces/swift/$seed.jsonl"
    if [[ $(wc -l < "$swift") -ne 21 ]]; then
        echo "Expected a reset and 20 steps in $swift" >&2
        exit 1
    fi
    diff -u "$swift" "$traces/rust/$seed.jsonl"
    echo "seed $seed: identical reset and 20 observed steps"
done
