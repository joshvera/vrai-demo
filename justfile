set positional-arguments
set quiet
export CLANG_MODULE_CACHE_PATH := justfile_directory() / "build/ModuleCache"

# List the demo commands.
default:
    just --list

# Prepare Spock if missing, both servers, Drive and the simulator app.
setup: _spock _servers
    swift build --package-path Drive -c release
    scripts/app-build.sh

_spock:
    test -x "${SPOCK:-.spock/bin/spock}" || scripts/build-spock.sh
    "${SPOCK:-.spock/bin/spock}" --version

_servers:
    mkdir -p "$CLANG_MODULE_CACHE_PATH"
    swift build --package-path SwiftServer -c release
    cargo build --manifest-path rust-server/Cargo.toml --release --offline

# Start a standalone loopback server on port 8080 (max or assign).
serve backend="swift" merge="max": _servers
    #!/usr/bin/env bash
    set -eu
    unset TALLY_BUG
    case $2 in max) ;; assign) export TALLY_BUG=assign ;; *) exit 2 ;; esac
    case $1 in
        swift) exec SwiftServer/.build/release/SwiftServer --port 8080 ;;
        rust) exec rust-server/target/release/rust-server --port 8080 ;;
        *) exit 2 ;;
    esac

# Check the saved server, system and deliberately divergent model traces.
fixtures:
    fixtures/check.sh

# Run all non-UI checks in the presenter checkout.
check: check-session _servers sizes fixtures
    swift test --package-path ClientCore
    swift test --package-path Drive
    cargo test --manifest-path rust-server/Cargo.toml --offline
    for backend in swift rust; do scripts/api-conformance.sh "$backend" && scripts/concurrency-smoke.sh "$backend" || exit 1; done
    scripts/check-replay.sh
    just guard --base
    just guard
    just swap

# Check the isolated exercise lifecycle in a disposable repository.
check-session:
    test -f scripts/check-session.py || { echo 'Run this command in the presenter checkout.' >&2; exit 1; }
    PYTHONOPTIMIZE=2 python3 -B scripts/check-session.py

# Count five bounded models and catch a deliberate violation.
sizes:
    scripts/sizes.sh

# Run the local Spock CLI, for example just spock check model/sync.spock --model system.
spock +args:
    "${SPOCK:-.spock/bin/spock}" "$@"

# Drive swift or rust with server or system, a seed or an exclusive range.
drive backend="swift" model="system" seeds="0..200" *options:
    unset SPOCK_DRIVE_SEED; TALLY_FAILURES="${TALLY_FAILURES:-failures/report}" ./run --backend "$1" --model "$2" --seeds "$3" "${@:4}"

# Rehearse a targeted repair with --dry-run or let Codex apply it.
repair target option="":
    scripts/agent-loop.sh "$1" ${2:+"$2"}

# Exercise the repair guard in a disposable clone (--model for Sunday).
guard option="":
    test -f scripts/check-repair-guard.sh || { echo 'Run this command in the presenter checkout.' >&2; exit 1; }
    scripts/check-repair-guard.sh ${1:+"$1"}

# Apply build/fix.patch to the diagnosed target under the repair guard.
apply-fix target evidence:
    #!/usr/bin/env bash
    set -euo pipefail
    case $1 in
        client) file=ClientCore/Sources/ClientCore/TallyClient.swift ;;
        server) file=SwiftServer/Sources/SwiftServer/main.swift ;;
        *) echo "Expected client or server" >&2; exit 2 ;;
    esac
    test -f "$2/report.json" || { echo "Pass the Saved failure directory." >&2; exit 2; }
    edits=$(git status --porcelain --untracked-files=all)
    [[ -z $edits ]] || { echo "Start clean. Write only build/fix.patch." >&2; exit 1; }
    baseline=$(python3 scripts/repair-guard.py "$file")
    python3 scripts/repair-guard.py "$file" "$2" git apply --recount --include="$file" build/fix.patch 3<<< "$baseline"
    just changes HEAD

# Stash a reviewed, unstaged walkthrough fix before switching to main.
save-fix:
    #!/usr/bin/env bash
    set -euo pipefail
    edits=$(git status --porcelain --untracked-files=all)
    case "$edits" in
        " M ClientCore/Sources/ClientCore/TallyClient.swift"|" M SwiftServer/Sources/SwiftServer/main.swift")
            git stash push -m "Tally walkthrough fix" -- "${edits:3}" ;;
        *) echo "Expected only one unstaged Tally implementation edit. See just status." >&2; exit 1 ;;
    esac

# Show the current branch, edits and feature stages.
status:
    git status --short --branch
    git branch --list 'stage/feature-*'

# Switch a clean checkout to main or a feature stage.
stage name:
    #!/usr/bin/env bash
    set -eu
    case ${1#stage/} in
        main) branch=main ;;
        feature-model|feature-stale) branch=stage/${1#stage/} ;;
        *) echo 'Unknown stage. See just status.' >&2; exit 2 ;;
    esac
    edits=$(git status --porcelain --untracked-files=all)
    if [[ -n $edits ]]; then
        echo 'Preserve your changes before switching. See just status.' >&2
        exit 1
    fi
    if ! git show-ref --verify --quiet "refs/heads/$branch" && git show-ref --verify --quiet "refs/remotes/origin/$branch"; then
        git switch --track "origin/$branch"
    else
        git switch --no-guess "$branch"
    fi

# Show the current stage changes relative to main, or pass a stage to compare.
changes base="main":
    git --no-pager diff --no-ext-diff "$1" --

# Build, boot, install and launch with a private Swift server until you press Return.
app:
    scripts/app.sh

# Open a fresh exercise. Omit the ID to draw at random.
bug id="" mode="":
    just _session start "$1" "$2"

# Launch the clean presenter revision for comparison.
fixed:
    just _session fixed

# Stop the active walkthrough and keep its workspace.
bug-stop:
    just _session stop

# Read the presenter answer after the exercise.
bug-reveal:
    just _session reveal

_session *args:
    test -f scripts/session.py || { echo 'Run this command in the presenter checkout.' >&2; exit 1; }
    python3 -B scripts/session.py "$@"

# Check the three taps on a fresh launch. Pass the expected totals on A and B.
bug-taps a b:
    #!/usr/bin/env bash
    set -eu
    case $1,$2 in
        1,2) scenario=client ;;
        1,1) scenario=server ;;
        2,2) scenario=fixed ;;
        *) echo 'Unsupported walkthrough totals.' >&2; exit 2 ;;
    esac
    scripts/app-build.sh test -parallel-testing-enabled NO -only-testing:TallyUITests/ReplayTests/testWalkthrough TALLY_URL=http://127.0.0.1:8080 "TALLY_REPLAY=$scenario"

# Run the simulator model tests with max or assign.
smoke merge="max":
    case $1 in max) scripts/app-smoke.sh ;; assign) scripts/app-smoke.sh --bug assign ;; *) exit 2 ;; esac

# Compare 200 system seeds and three full traces on Swift and Rust.
swap:
    scripts/swap.sh

# Explain the latest divergence or a saved failure and write timeline.html.
explain failure-dir="":
    python3 -B scripts/failure.py "$1"

# Rehearse the opening taps on a fresh phone and Swift server.
opening:
    scripts/replay.sh opening

# Tap a saved system failure in the simulator on the matching stage.
replay-sim failure-dir="" delay="0.7":
    scripts/replay.sh replay "$1" "$2"

# Save a simulator replay as a local fallback video in recordings/.
record failure-dir="" delay="0.7":
    scripts/replay.sh record "$1" "$2"
