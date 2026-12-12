#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
unset SPOCK_DRIVE_SEED TALLY_BUG TALLY_TRACES
export SPOCK=${SPOCK:-"$PWD/.spock/bin/spock"}

dry=false
target=
for arg in "$@"; do
    case $arg in
        --dry-run) dry=true ;;
        swift|rust|client) [[ -z $target ]] || exit 2; target=$arg ;;
        *) echo "usage: $0 swift|rust|client [--dry-run]" >&2; exit 2 ;;
    esac
done
if [[ -z $target ]]; then echo "usage: $0 swift|rust|client [--dry-run]" >&2; exit 2; fi
backend=$target
if [[ $target == client ]]; then backend=swift; fi

# Only prompt on a fresh, independently checked divergence.
prompt() {
    python3 - "$target" "$backend" "$1" <<'PY'
import json
import os
from pathlib import Path
import subprocess
import sys

target, backend, directory = sys.argv[1:]
folder = Path(directory)
seed = (folder / "seed").read_text().strip()
inputs = json.loads((folder / "inputs.json").read_text())
trace = folder / "trace.jsonl"
outcome = json.loads((folder / "report.json").read_text())["outcome"]
check = subprocess.run([os.environ["SPOCK"], "trace", "check", "model/sync.spock",
                        str(trace), "--model", "system"], stdout=subprocess.PIPE,
                       stderr=subprocess.STDOUT, text=True)
if check.returncode != 14 or outcome["kind"] != "diverges":
    sys.exit("Offline check did not confirm the divergence")
why = outcome["misses"][0]["why"]
print("The model in model/sync.spock is frozen. No commits or network.")
if target == "client":
    print("Edit only ClientCore/Sources/ClientCore/TallyClient.swift. Fix ClientCore, leaving the server and driver unchanged.")
else:
    print(f"Edit only the {backend} server merge. Preserve the optional TALLY_BUG=assign mode.")
print(f"Seed {seed} (system), artifacts in {folder}")
print("Inputs:", json.dumps(inputs, separators=(",", ":")))
print(f"Failing step {outcome['line'] - 1} (trace line {outcome['line']}), report.json:", json.dumps(why))
print("Last observations from trace.jsonl:")
print("\n".join(trace.read_text().splitlines()[-3:]))
print("spock trace check:", check.stdout.splitlines()[0])
print(f"Replay with SPOCK_DRIVE_SEED={seed} ./run --backend {backend} --model system")
PY
}

mkdir -p failures
work=$(mktemp -d failures/agent.XXXXXXXX)
model=$(git hash-object model/sync.spock)
run=(./run --backend "$backend" --model system)
attempt=0
while true; do
    campaign="$work/campaign-$attempt"
    echo "$target repair with $backend system campaign 867..1067"
    status=0
    TALLY_FAILURES="$campaign" "${run[@]}" --seeds 867..1067 || status=$?
    if [[ $status == 0 ]]; then
        if [[ $attempt == 0 ]]; then
            echo "Already green, no repair needed."
        elif [[ $replay != 0 ]]; then
            echo "Replay $seed diverged despite a green campaign. Inspect $work." >&2
            exit "$replay"
        else
            echo "Before: $before. After: replay $seed passed, 200 seeds passed in $attempt repair(s)."
        fi
        exit 0
    fi
    if [[ $status != 14 ]]; then exit "$status"; fi
    folder=("$campaign"/"$backend"-system-seed*)
    seed=$(cat "${folder[0]}/seed")
    if [[ $attempt == 0 ]]; then before="seed $seed diverged"; fi
    if [[ $attempt == 3 ]]; then
        echo "Before: $before. After: seed $seed still diverges after 3 repairs." >&2
        exit 14
    fi
    message=$(prompt "${folder[0]}")
    command=(codex exec -m gpt-6.3-astra -s workspace-write -C . "$message")
    python3 -c 'import shlex, sys; print(shlex.join(sys.argv[1:]))' "${command[@]}"
    if $dry; then
        echo "Before: $before. Dry run: skipped Codex, replay and rerun."
        exit 0
    fi
    "${command[@]}"
    if [[ $(git hash-object model/sync.spock) != "$model" ]]; then
        echo "Frozen model changed, stopping before replay." >&2
        exit 1
    fi
    attempt=$((attempt + 1))
    echo "Replay $seed after repair $attempt"
    replay=0
    TALLY_FAILURES="$work/replay-$attempt" SPOCK_DRIVE_SEED="$seed" "${run[@]}" || replay=$?
    if [[ $replay != 0 && $replay != 14 ]]; then exit "$replay"; fi
done
