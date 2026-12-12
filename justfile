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

# Run all non-UI checks on the working version.
check: _servers sizes fixtures
    swift test --package-path ClientCore
    swift test --package-path Drive
    cargo test --manifest-path rust-server/Cargo.toml --offline
    for backend in swift rust; do scripts/api-conformance.sh "$backend" && scripts/concurrency-smoke.sh "$backend" || exit 1; done
    scripts/check-replay.sh
    just guard --base
    just guard
    just swap

# Count five bounded models and catch a deliberate violation.
sizes:
    scripts/sizes.sh

# Run the local Spock CLI, for example just spock check model/sync.spock --model system.
spock +args:
    "${SPOCK:-.spock/bin/spock}" "$@"

# Drive swift or rust with server or system, a seed or an exclusive range.
drive backend="swift" model="system" seeds="0..200" *options:
    unset SPOCK_DRIVE_SEED; ./run --backend "$1" --model "$2" --seeds "$3" "${@:4}"

# Rehearse with --dry-run or let Codex repair client, swift or rust.
repair target option="":
    scripts/agent-loop.sh "$1" ${2:+"$2"}

# Exercise the repair guard in a disposable clone (--model for Sunday).
guard option="":
    scripts/check-repair-guard.sh ${1:+"$1"}

# Apply build/fix.patch under the repair guard. Pass client or server and the Saved directory.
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

# Show the current branch, edits and local stages.
status:
    git status --short --branch
    git branch --list 'stage/*'

# Switch a clean checkout to main, bug-client, bug-swift, bug-rust, feature-model or feature-stale.
stage name:
    #!/usr/bin/env bash
    set -eu
    case ${1#stage/} in
        main) branch=main ;;
        bug-client|bug-swift|bug-rust|feature-model|feature-stale) branch=stage/${1#stage/} ;;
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

# Create a missing local bug stage from a clean working version.
seed target:
    scripts/seed-bug.sh "$1"

# Show the current stage changes relative to main, or pass a stage to compare.
changes base="main":
    git --no-pager diff --no-ext-diff "$1" --

# Build, boot, install and launch with a private Swift server until you press Return.
app:
    scripts/app.sh

# List the reports or launch client or server on port 8080.
bug name="":
    scripts/walkthrough.sh bug "$1"

# Repeat the three taps on clean main (client or server).
fixed name:
    scripts/walkthrough.sh fixed "$1"

# Stop this checkout's walkthrough server and return to clean main.
bug-stop:
    scripts/walkthrough.sh stop

# Check the three taps on a freshly launched client, server or fixed demo.
bug-taps expected:
    case $1 in client|server|fixed) ;; *) echo "Expected client, server or fixed" >&2; exit 2 ;; esac
    scripts/app-build.sh test -parallel-testing-enabled NO -only-testing:TallyUITests/ReplayTests/testWalkthrough TALLY_URL=http://127.0.0.1:8080 "TALLY_REPLAY=$1"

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
