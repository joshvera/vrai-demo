#!/usr/bin/env bash
# Require a real divergence, then reproduce its exact prefix on a fresh server.
set -euo pipefail
cd "$(dirname "$0")/.."
unset SPOCK_DRIVE_SEED
mkdir -p failures
export TALLY_FAILURES
TALLY_FAILURES=$(mktemp -d failures/replay.XXXXXXXX)

diverge() {
    local status=0
    ./run "$@" >"$TALLY_FAILURES/output" || status=$?
    if [[ $status != 14 ]]; then
        cat "$TALLY_FAILURES/output" >&2
        echo "Expected divergence, got exit $status" >&2
        exit 1
    fi
}

for backend in swift rust; do
    for model in server system; do
        args=(--backend "$backend" --model "$model" --bug assign)
        diverge "${args[@]}" --seeds 867..1067
        dir="$TALLY_FAILURES/$backend-$model-seed867"
        grep -Fx "just drive $backend $model 867 --bug assign" "$TALLY_FAILURES/output"
        grep -Fxq 867 "$dir/seed"
        test -s "$dir/trace.jsonl"
        test -s "$dir/report.json"
        mv "$dir" "$dir-before"
        SPOCK_DRIVE_SEED=867 diverge "${args[@]}"
        cmp "$dir-before/trace.jsonl" "$dir/trace.jsonl"
        cmp "$dir-before/inputs.json" "$dir/inputs.json"
        just explain "$dir" >"$TALLY_FAILURES/timeline"
        grep -Fx "just drive $backend $model 867 --bug assign" "$TALLY_FAILURES/timeline"
        grep -Fq 'server total expected' "$dir/timeline.html"
        if [[ $model == system ]]; then
            grep -F '>   16  A delivers count 1' "$TALLY_FAILURES/timeline"
            grep -Fq 'A display expected 2, got 1' "$dir/timeline.html"
        fi
        head -1 "$TALLY_FAILURES/output"
    done
done
echo "All four replays matched in $TALLY_FAILURES"
