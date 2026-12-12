# Tally in ten minutes

Allow nine minutes plus one minute for questions. The times in parentheses
are measured execution times, including automated taps, before narration.
Keep [PRESENTER.md](PRESENTER.md) and these notes open as static copies.
Switching to the bug branch can change the files under your editor.

## Before the clock

Use two terminals at the **same repository root**. Start on a clean, named,
working branch such as `main`. Use the [README toolchain](README.md), full
Xcode, Homebrew XcodeGen at `/opt/homebrew/bin/xcodegen` and an installed
iPhone simulator (iOS 17+). Reserve loopback port 8080 for Tally.

In terminal 1, run one command at a time. Stop on any unexpected failure.
Keep this shell open to retain `base`. Adjust `SPOCK` if your local protocol 1
build lives elsewhere. Check for a clean status and
`stage/bug-swift` locally or under `remotes/origin`. Git can switch to a
unique tracking branch automatically. The stage branches are already seeded.

```sh
git status --short --branch
git branch -a --list '*stage/bug-*'
base=$(git branch --show-current)
scripts/build-spock.sh   # once: builds spock into .spock/bin
unset SPOCK_DRIVE_SEED TALLY_BUG TALLY_TRACES TALLY_DRIVE TALLY_FAILURES
set -o pipefail
export CLANG_MODULE_CACHE_PATH="$PWD/build/ModuleCache"
mkdir -p failures
mkdir -p "$CLANG_MODULE_CACHE_PATH"
cp DEMO.md PRESENTER.md failures/
scripts/sizes.sh | tee failures/sizes.log
scripts/swap.sh | tee failures/swap.log
```

Read the copies in `failures/` for the rest of the demo. The swap builds
Drive and both release servers, including the binary for terminal 2.
Expect the counterexample and all three identical traces below (19 s cold swap).

On Xcode 27 open DeviceHub, then bring up **one** iPhone simulator and
wait until it's booted. On older Xcode use the Simulator app instead.

```sh
open "$(xcode-select -p)/../Applications/DeviceHub.app"
```

With only that phone booted, build and install **from this checkout**.

```sh
xcrun simctl bootstatus booted
scripts/app-build.sh
xcrun simctl install booted ./build/DerivedData/Build/Products/Debug-iphonesimulator/TallyApp.app
xcrun simctl launch --terminate-running-process booted org.vrai.demo.TallyApp
```

The script generates the project and runs xcodebuild with
`-derivedDataPath ./build/DerivedData` (7 s cold). Look for
`** BUILD SUCCEEDED **`, then `org.vrai.demo.TallyApp: <pid>` on launch.
Check both cards show zero and the URL is `http://127.0.0.1:8080`.

## 0:00 to 1:15 · Count offline (20 s)

In terminal 2 start a fresh server. Silence is normal. Leave it running.

```sh
unset TALLY_BUG
SwiftServer/.build/release/SwiftServer --port 8080
```

1. Turn **Offline** on for both. Tap **+** twice on A, once on B.
   Local counts are 2 and 1. Both server totals are still 0.
2. Turn both switches off. Tap **Sync** on A, then on B, waiting for each
   reply. A shows 2 and B shows 3.
3. Tap **Sync** on A again to refresh. Both now show 3. Each device sends
   its running count, so a repeat must never count a person twice.

Stop the server with Control-C. Use terminal 1 from here on.
If the phone fails, run `head -5 fixtures/server.jsonl`. In this separate
example A submits 2 then 1, B submits 3 twice, and the totals are 0, 2, 2, 5, 5.

## 1:15 to 3:00 · Grow and shrink the model (0.2 s)

```sh
scripts/sizes.sh
```

Read the distinct states in order. Submissions alone give **16**, adding
clients and FIFO gives **2,440**, allowing loss and reordering gives **5,439**.
Shrink to `server` (16), then grow back to `system` (5,439). All five are
bounded model checks. No HTTP yet.

The last `FAIL` is intentional. In a temporary copy, assignment lets A's
1 then 0 erase a count. Look for `Expected counterexample found. The original
model is unchanged.` For backup output run `cat failures/sizes.log`.

## 3:00 to 4:30 · Drive Swift (11 s)

```sh
./run --backend swift --model server --seeds 867..1067
./run --backend swift --model system --seeds 867..1067
```

First show 4,000 `State::submit` actions over loopback HTTP. Now include the
app's Swift ClientCore. Each campaign reports `"seeds_run":200,"steps":4000`
and `"unsupported":0`. The second covers all six actions, including 296 drops
and 145 retries. Spock chooses the schedule. The driver resets for each seed.
Backup for the system run is `head -3 failures/swap.log`.

## 4:30 to 7:30 · Catch the bug and show the repair loop (15 s)

Switch to the committed Swift bug **before** the dry run. Check the branch
switch succeeded. Show the commit replacing the maximum with assignment.

```sh
git switch stage/bug-swift
git --no-pager show --no-ext-diff --oneline -1
scripts/agent-loop.sh swift --dry-run | tee failures/repair.log |
  grep -E '^(conformance|  store:|Saved |codex exec|Edit only|spock trace check:|Before:|Already green)'
git diff --no-ext-diff
```

Point to `conformance seed=867 step=16` (trace line 17 because reset takes
line 1). A delivered 2 then 1. The model requires 2. Total, acknowledgement
and display all fell to 1. The offline trace check exits 14. The full prompt,
ordered inputs and last observations are in `failures/repair.log`.

```text
Before: seed 867 diverged. Dry run: skipped Codex, replay and rerun.
```

The diff is empty. If you see `Already green`, check the branch. A live
run on the buggy branch asks Codex to fix the merge, checks the frozen
model's digest, replays the seed and reruns the campaign. **Expected live
output from the earlier successful run outside the sandbox** follows.

```text
Before: seed 867 diverged. After: replay 867 passed, 200 seeds passed in 1 repair(s).
```

For this offline demo, explicitly switch back to the known good code.
Verify the switch before continuing. This replay tests that code, independently
of the earlier agent run.

```sh
git switch "$base"
SPOCK_DRIVE_SEED=867 ./run --backend swift --model system
./run --backend swift --model system --seeds 867..1067
```

Show `"seeds_run":1,"steps":20`, then 200 seeds and 4,000 steps.
Coverage arrays are empty on the single replay. Use the campaign for coverage.

## 7:30 to 9:00 · Swap in Rust (9 s)

```sh
scripts/swap.sh
```

Keep the model, Swift clients and schedules fixed. Swap only the HTTP server.
Both implementations pass 200 seeds. The script also diffs three observed
JSONL files byte for byte in the printed directory. Backup is `cat failures/swap.log`.

```text
seed 867: identical reset and 20 observed steps
seed 868: identical reset and 20 observed steps
seed 869: identical reset and 20 observed steps
```

Close with **sampled conformance**. Other schedules, fields we did not
observe and concurrent requests remain open.
