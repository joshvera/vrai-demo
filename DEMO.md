# Sunday · Tally in ten minutes

“Two people walk in. A phone sends 2 and then an old message says 1.
Where could a person disappear?” Show the count, follow one delivery through
two failures, then ask for a new way to spot late messages.

**Rehearsal evidence.** The simulator, model checks, HTTP campaigns, saved
failures, replays and green runs below were real. Both agent loops used
**dry runs** and skipped Codex. We inspected the prompts and switched to
the prepared fixes ourselves. A separate fixture tried a forbidden edit
in a disposable clone. The feature took two local commits.
The excerpts below are from this rehearsal. No external service is needed.

## Before the clock

Start at the repository root on a clean, named branch with the working app
(`lane/walkthrough` here). Use the [README toolchain](README.md),
installed Spock, XcodeGen and one booted iPhone simulator on iOS 17+.
Reserve port 8080 for Tally. Check that the Swift bug, client bug and
feature branches are local. Run one command at a time and stop on
unexpected errors.

```sh
git status --short --branch
git branch --list 'stage/*'
base=$(git branch --show-current)
unset SPOCK_DRIVE_SEED TALLY_BUG TALLY_TRACES TALLY_DRIVE TALLY_FAILURES
export SPOCK="$PWD/.spock/bin/spock" CLANG_MODULE_CACHE_PATH="$PWD/build/ModuleCache"
set -o pipefail
mkdir -p failures "$CLANG_MODULE_CACHE_PATH"
kit=$(mktemp -d failures/sunday.XXXXXXXX)
cp DEMO.md PRESENTER.md "$kit/"
echo "$kit"
"$SPOCK" --version
xcrun simctl bootstatus booted
```

Read the **copies** in `$kit` and keep this shell open. Branches change the
files under the editor. Build both apps now. Switching Git branches leaves
the installed app alone, so install the named build at each cue.

```sh
scripts/check-repair-guard.sh --model | tee "$kit/guard.log"
app=build/DerivedData/Build/Products/Debug-iphonesimulator/TallyApp.app
scripts/app-build.sh && ditto "$app" "$kit/good.app"
git switch stage/bug-client
scripts/app-build.sh && ditto "$app" "$kit/client.app"
git switch "$base"
show_tally() {
    xcrun simctl install booted "$kit/$1.app" &&
    xcrun simctl launch --terminate-running-process booted org.vrai.demo.TallyApp
}
show_tally good
./run --backend swift --model system --seeds 867..1067 | tee "$kit/green.log"
cp SwiftServer/.build/release/SwiftServer "$kit/server"
"$kit/server" --port 8080 &
tally_pid=$!
```

Expect a fixture rejection naming `model/sync.spock` before replay.
The check exits successfully only if the loop blocks the edit. Then expect
two successful app builds, a launch PID and a green 200-seed run. Keep
this **good** server running for the phone. Each drive starts a separate
server on its own port. Check the phone URL is `http://127.0.0.1:8080`.

## 0:00 to 1:15 · Count at two doors

1. Turn **Offline** on for both devices. Tap **+** twice on A and once on B.
   Ask which number the server knows. Both server totals still read 0.
2. Go online on both. Tap **Sync** on A, wait for 2, then **Sync** on B.
   B sees 3. A still shows the last reply it received.
3. **Sync** A again. Both show 3. With nothing new to send,
   A reads the current total.

## 1:15 to 2:30 · Decide what to check

```sh
scripts/sizes.sh
```

Open `model/sync.spock`. Point at `Tally.merge` and the independent
maximum checked by `State.exact_tally`. Grow from arbitrary submits (**16** states)
to clients with FIFO (**2,440**) and loss and reordering (**5,439**).
Shrink to `server` (16), then bring the clients back with `system` (5,439).
These checks exhaust the bounded states. They run entirely inside Spock.

The final `FAIL` is deliberate. Assignment in a temporary model lets A's
1 then 0 erase an arrival. Expect `Expected counterexample found. The original
model is unchanged.` Now keep that model fixed for both repairs.

## 2:30 to 5:45 · Fix the phone

“Did the server lose a person, or did the screen go backwards?”

```sh
git switch stage/bug-client
show_tally client
```

1. Tap **Reset** and confirm. Turn **Offline** on for A only. Tap **+**,
   **Sync**, **+**, **Sync** on A. Wait for both rows in **Network**.
2. **Deliver** A count 2, then count 1. Pause on the red warning.
   **Server total** on A falls from 2 to 1. A's local count stays 2.
3. Tap **Sync** on B. B reads 2 from the server while A still shows 1.
   Read the warning first because the next network action clears it.

```sh
scripts/agent-loop.sh client --dry-run | tee "$kit/client.log" |
  grep -E '^(conformance|the spec|Saved |Edit only|Replay with|Before:|Already green)'
```

```text
conformance seed=867 step=16: error: no behavior of system matches line 17 of the trace
the spec's State::deliver(0, 1) gives display = [2, 0], and the line says display = [1, 0]
Before: seed 867 diverged. Dry run: skipped Codex, replay and rerun.
```

Open the `Saved` directory from the [repair loop](AGENT-LOOP.md).
`inputs.json` gives the schedule, `trace.jsonl` the observations and
`report.json` the differences. Reset is line 1. The offline check confirms
exit 14 at step 16. Only `display` differs. The driver's two real
ClientCore instances expose a failure invisible to a server-only drive.
The phone demonstrates the decisive deliveries. The full seed also drops,
retries and increments. Show the prompt in `$kit/client.log`. Its only edit
target is `TallyClient.swift`.

**Guard beat.** “Could we make the test easier instead?” Show the recorded
warm-up. A fixture stood in for Codex on a disposable client bug branch
and appended a comment to the model.

```sh
cat "$kit/guard.log"
```

```text
Fixture edit: model
Repair stopped before replay. Protected path changed: worktree model/sync.spock
```

Even that comment stops replay. The driver and frozen inputs are protected
too. Josh approves changes to the rules separately. Show the prepared
phone fix now. Read the reply total instead of displaying the count from
the outgoing message.

```sh
git --no-pager diff --no-ext-diff HEAD "$base" -- ClientCore
git switch "$base"
show_tally good
SPOCK_DRIVE_SEED=867 ./run --backend swift --model system
scripts/agent-loop.sh client --dry-run
```

Repeat the taps starting with **Reset**. A stays at 2, B reads 2. The replay
passed 20 steps and the loop ran all 200 seeds, then printed
`Already green, no repair needed.` If the simulator is unavailable, show
the two final `State::deliver` observations in the saved trace.

## 5:45 to 7:15 · Fix the server

“What if the reply itself went backwards?” Keep the good app installed.
Show the one-line server change and run the same schedule on a private port.

```sh
git switch stage/bug-swift
git --no-pager show --no-ext-diff --oneline -1
scripts/agent-loop.sh swift --dry-run |
  grep -E '^(conformance|  (store|ack|display):|Saved |Edit only|spock trace check:|Before:|Already green)'
```

```text
conformance seed=867 step=16: error: no behavior of system matches line 17 of the trace
  store: the line says Tally { total: 1, counts: [1, 0] }, the spec gives Tally { total: 2, counts: [2, 0] }
Before: seed 867 diverged. Dry run: skipped Codex, replay and rerun.
```

Same delivery, same seed. This time the store, acknowledgement and
display all fall to 1. The prompt names the Swift server merge.
The loop now protects the client too.

Reveal the prepared fix, replay the exact seed, then broaden the sample.

```sh
git --no-pager diff --no-ext-diff HEAD "$base" -- SwiftServer
git switch "$base"
SPOCK_DRIVE_SEED=867 ./run --backend swift --model system
./run --backend swift --model system --seeds 867..1067
```

Read `"seeds_run":1,"steps":20`, then `"seeds_run":200,"steps":4000`
and `"unsupported":0`. The campaign covers six actions, including 296 drops
and 145 retries. Coverage gates apply to the range. The replay isolates
one schedule.

## 7:15 to 10:00 · Ask the server to flag late arrivals

“Can we tell an old snapshot from an equal retry without changing anyone's
total?” Now **change the model first**. Show the first of two commits.
It defines `stale` and teaches Drive to read a response header. Both
servers are still unchanged.

```sh
git switch --detach stage/feature-stale~1
git --no-pager show --no-ext-diff HEAD -- model/sync.spock
scripts/sizes.sh
TALLY_FAILURES="$kit/feature" ./run --backend swift --model server --seeds 867..1067
```

Compare the incoming count with the previous maximum for **that device**.
Only a strictly smaller count earns `Tally-Stale: 1`. The response JSON
stays the same. Local actions retain the last observation. Reads, resets,
equal retries and fresh submissions have no marker.

All five bounded checks passed at **31 → 2,440 → 6,958 → 31 → 6,958**.
FIFO can't deliver a newer snapshot first, so its size stays put. The
last drive **should exit 14**. A sent 3 then 2. The total is already right.

```text
conformance seed=867 step=2: error: no behavior of server matches line 3 of the trace
the spec's State::submit(0, 2) gives stale = true, and the line says stale = false
```

```sh
cat "$kit/feature/swift-server-seed867/trace.jsonl"
git switch stage/feature-stale
git --no-pager show --no-ext-diff HEAD -- SwiftServer
SPOCK_DRIVE_SEED=867 ./run --backend swift --model server
./run --backend swift --model server --seeds 867..1067
./run --backend swift --model system --seeds 867..1067
```

Point at the comparison under the lock, before the merge. The replay passed
20 steps. Both campaigns now include `stale` in `observed_fields` and report
`"seeds_run":200,"steps":4000`, `"unsupported":0`. Drive reads the wire,
so a green run means the implementation met the new rule on these schedules.

Close with the three differences. **Wrong display** led to a client fix.
**Wrong server total** led to a server fix. **Missing signal** started with a
new requirement. Only the third changed the model.

```sh
kill "$tally_pid"
git switch "$base"
git status --short --branch
```

## Appendix · After Sunday, swap the server

For the optional assignment failure, switch to `stage/bug-rust`, run
`scripts/agent-loop.sh rust --dry-run` and return with `git switch "$base"`.

From the working branch, run `scripts/swap.sh`. Repeat on
`stage/feature-stale` to include the header. Return with `git switch "$base"`.
Both backends passed 200 system seeds on each version. The script also
compares three complete observation traces byte for byte.

```text
seed 867: identical reset and 20 observed steps
seed 868: identical reset and 20 observed steps
seed 869: identical reset and 20 observed steps
```

This is sampled conformance. Other schedules, concurrent requests and
unobserved fields can still distinguish the servers.
