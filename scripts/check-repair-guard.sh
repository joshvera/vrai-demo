#!/usr/bin/env bash
# Only Codex is a fixture. Use a private clone for every intentional violation.
set -euo pipefail
cd "$(dirname "$0")/.."
case ${1-} in
    ""|--model|--base) ;;
    *) echo "usage: $0 [--model|--base]" >&2; exit 2 ;;
esac
export SPOCK=${SPOCK:-"$PWD/.spock/bin/spock"}
mkdir -p build
kit=$(mktemp -d "$PWD/build/guard.XXXXXXXX")
trap 'rm -rf "$kit"' EXIT
git clone -q --local --no-hardlinks . "$kit/repo"
cd "$kit/repo"
git branch demo-base
export PATH="$kit:$PATH"
export client=ClientCore/Sources/ClientCore/TallyClient.swift
export swift=SwiftServer/Sources/SwiftServer/main.swift
export driver=Drive/Sources/TallyDrive/Adapter.swift
cat > "$kit/codex" <<'FIXTURE'
#!/usr/bin/env bash
set -eu
echo "Fixture edit: $edit"
case $edit in
    model) echo '// fixture' >> model/sync.spock ;;
    driver)
        grep -q 'ack,display,' "$driver" || exit 49
        sed -i.bak 's/ack,display,/ack,/' "$driver"
        mv "$driver.bak" ../original ;;
    campaign) echo '# fixture' >> run; git add run; git show HEAD:run > run ;;
    regression) mv fixtures/system.jsonl ../saved ;;
    rename) git mv fixtures/bug.jsonl fixtures/moved.jsonl ;;
    addition) echo '// fixture' > Drive/Sources/TallyDrive/Extra.swift ;;
    harness) echo '# fixture' >> scripts/repair-guard.py ;;
    evidence) echo '[]' > failures/agent.*/campaign-0/swift-system-seed867/inputs.json ;;
    opposite) echo '// fixture' >> "$swift" ;;
    noop) ;;
    phone)
        mkdir -p ClientCore/.build/debug
        echo 'build output' > ClientCore/.build/debug/test.log
        echo 'campaign output' > failures/test.log
        git restore --source=demo-base --worktree -- "$client" ;;
    server) git restore --source=demo-base --worktree -- "$swift" ;;
    *) exit 2 ;;
esac
FIXTURE
chmod +x "$kit/codex"
log="$kit/output"
trap 'cat "$log" >&2' ERR
exercise() {
    local rc=0
    edit=$1 scripts/agent-loop.sh "$2" >"$log" 2>&1 || rc=$?
    grep -q '^conformance seed=867 step=16:' "$log"
    grep -Fx "Fixture edit: $1" "$log"
    [[ $rc == "$3" ]]
}

if [[ ${1-} == --base ]]; then
    git switch -q --detach da4931a
    git rev-parse HEAD
    scripts/seed-bug.sh swift >"$log" 2>&1
    digest=$(git hash-object model/sync.spock)
    exercise driver swift 49
    git diff --no-ext-diff -- "$driver"
    [[ $(git hash-object model/sync.spock) == "$digest" ]]
    echo "Model unchanged: $digest"
    grep -Fx 'Replay 867 after repair 1' "$log"
    exit
fi

scripts/seed-bug.sh client >"$log" 2>&1
reject() {
    exercise "$1" client 1
    grep -F 'Repair stopped before replay.' "$log" | grep -F "$2"
    if grep -q '^Replay 867 after repair' "$log"; then exit 1; fi
    if [[ $1 == model ]]; then
        just explain >"$kit/client"
        grep -Fx 'Step 16 · A display expected 2, got 1.' "$kit/client"
        grep -Fxq '// fixture' model/sync.spock
        if scripts/agent-loop.sh client --dry-run >"$log" 2>&1; then exit 1; fi
        grep -q 'Start with a clean contract' "$log"
        grep -q 'model/sync.spock' "$log"
    fi
    git restore --staged --worktree -- .
}
reject model model/sync.spock
if [[ ${1-} == --model ]]; then exit 0; fi
reject driver "$driver"
reject campaign 'index run'
reject regression fixtures/system.jsonl
reject rename fixtures/bug.jsonl
reject addition Drive/Sources/TallyDrive/Extra.swift
mv Drive/Sources/TallyDrive/Extra.swift ../extra
reject harness scripts/repair-guard.py
reject opposite "$swift"
reject noop "$client"

# Only the current run's failure is frozen. Keep older campaign output separate.
mv failures ../earlier
reject evidence inputs.json

repair() {
    echo 'existing work' >> README.md
    git add README.md
    echo 'untracked work' > notes.txt
    exercise "$1" "$2" 0
    grep -Fx 'Replay 867 after repair 1' "$log"
    grep -F 'After: replay 867 passed, 200 seeds passed in 1 repair(s).' "$log"
    git diff --quiet demo-base -- "$3"
    git show :README.md | grep -qx 'existing work'
    grep -qx 'untracked work' notes.txt
    git restore --staged --worktree -- README.md "$3"
}
repair phone client "$client"
git switch -q demo-base
scripts/seed-bug.sh swift >"$log" 2>&1
repair server swift "$swift"
