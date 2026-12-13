# Sunday · Tally in ten minutes

“Two people walk in. A phone sends 2 and then an old message says 1.
Where could a person disappear?”

## User-driven path

Start with the [README setup](README.md#from-the-repository-root), a clean
checkout and port 8080 free. `just bug` lists both reports.

1. Run `just bug client`. The app opens with A offline and two counts
   waiting under **Network**: Count 1 on the top row, Count 2 on the bottom
   row. Leave the Offline switches and **+** buttons alone.
   - Tap **Deliver** on the **bottom** row (Count 2). A's server total: 2.
   - Tap **Deliver** on the row that is left (Count 1). A's server total
     falls to 1, with a red warning. That's the bug.
   - Tap **Sync** on B. B's server total: 2, so the server kept both.

   Delivering the top row first doesn't show the bug (the newer count
   arrives last). To start over, run `just bug client` again.
2. Open a fresh Claude or Codex session in this repository. Type exactly
   `Follow prompts/find-the-bug-client.md` or paste the
   [report](prompts/find-the-bug-client.md).
3. Watch it drive vrai, explain the counterexample, isolate the fault and
   apply a guarded fix. Look for the failing seed to pass, then 200 green
   seeds. Review `just changes HEAD`. Run `just save-fix` to stash that
   single edit locally before switching. The launcher refuses a dirty tree.
4. Run `just fixed client` to compare with the prepared fix on main.
   Repeat the three taps. Both totals should stay at 2 after B syncs.
   Finish with `just bug-stop`.

For the second report, use `just bug server` and the same taps. B reads 1.
Type `Follow prompts/find-the-bug-server.md`. Review and save the fix
as above, then try `just fixed server` and `just bug-stop`.

For a hands-free check, run `just bug-taps client`, `just bug-taps server`
or `just bug-taps fixed` immediately after the corresponding launch, before
any manual taps. Each test uses the running server on 8080.

## Scripted backup

Keep the live agent out of this path. The dry runs print the prompts and
main contains the prepared fixes.

## Before the clock

Use the [README toolchain](README.md) at the repository root on clean main.
Check for all three bug stages, feature-model and feature-stale. Keep one
iPhone simulator visible. If several are booted, the newest standard iPhone
wins. Finish each command before starting the next.

```sh
just status
just setup
just check
just guard --model
just drive swift system 867..1067
```

Keep the guard result visible in scrollback. A fixture in a disposable clone
tries to append a comment to the model. Look for the rejection naming
model/sync.spock before replay. Save two fallback clips before going onstage.

```sh
just stage bug-client
just repair client --dry-run
just record
just stage bug-swift
just repair swift --dry-run
just record
just stage main
```

Each clip in recordings/ includes its target, seed and a unique timestamp.
Keep the latest client and swift clips handy. Open the simulator and launch
the fresh app. Its private Swift server lasts until you press Return.

```sh
just app
```

## 0:00 to 1:15 · Count at two doors

1. Turn **Offline** on for both. Tap **+** twice on A and once on B.
   Both server totals still read 0.
2. Go online on both. Tap **Sync** on A, wait for 2, then **Sync** on B.
   B sees 3. A still shows the last reply it received.
3. **Sync** A again. Both show 3. With nothing new to send, A reads
   the current total. Press Return in the app terminal.

For a hands-free rehearsal, `just opening` performs and checks those same
taps on a fresh server.

## 1:15 to 2:30 · Decide what to check

```sh
just sizes
```

Open model/sync.spock. Point at Tally.merge and the independent maximum
checked by State.exact_tally. Grow from arbitrary submits **16** to FIFO
**2,440** to loss and reordering **5,439**. Shrink to server **16**, then
add the clients back for system **5,439**. These exhaust the bounded states.
The deliberate final failure uses a temporary model. Assignment lets A’s
1 then 0 erase an arrival. Keep the real model fixed for both repairs.

## 2:30 to 5:45 · Fix the phone

“Did the server lose a person, or did the screen go backwards?”

```sh
just stage bug-client
just repair client --dry-run
just explain
just replay-sim
```

Pause on step 16 of seed 867. A delivers 2 then 1. Only A’s display falls.
A counted to 3 locally, but never sent the third increment. The server and
acknowledgement stay at 2. The replay taps every input, including the early
refreshes collapsed in the timeline. Watch for the red warning. Use the
client clip if time is tight. Open the printed timeline.html for projection.

Show the [prompt](AGENT-LOOP.md). Its only edit target is TallyClient.swift.
The Saved directory has inputs.json (schedule), trace.jsonl (observations)
and report.json (offline check). Line 1 is reset, so line 17 is step 16.
A server-only drive would miss this bug.

“Could we make the test easier instead?” Show the guard result from warm-up.
Even a comment in the model stopped replay. Josh approves rule changes
separately. Reveal the one-line difference from main and return to the fix.

```sh
just changes
just stage main
just drive swift system 867
just repair client --dry-run
```

The fix displays the reply total. The seed finishes 20 steps. The loop
checks the whole sample and reports “Already green, no repair needed.”

## 5:45 to 7:15 · Fix the server

“What if the reply itself went backwards?”

```sh
just stage bug-swift
just repair swift --dry-run
just explain
just replay-sim
```

Same seed, same delivery. This time the server, acknowledgement and display
all fall to 1. The prompt targets the Swift merge and protects the client.
If the phone is slow, play the swift clip instead of the live replay.

```sh
just changes
just stage main
just drive swift system 867
just drive swift system 867..1067
```

Maximum wins again. Look for one seed, then 200 seeds, 4,000 steps,
six actions and zero unsupported inputs. Only the range gates coverage.

## 7:15 to 10:00 · Ask the server to flag late arrivals

“Can we tell an old snapshot from an equal retry without changing totals?”
Change the model first. The intermediate stage adds stale and teaches Drive
to observe the response header. Both server implementations are unchanged.

```sh
just stage feature-model
just changes
just sizes
just drive swift server 867..1067
just explain
```

Expect **31 → 2,440 → 6,958 → 31 → 6,958**. FIFO still prevents reordering.
The drive **should exit 14**. A sent 3 then 2. At step 2 the total is
correct but the flag is missing. Compare against that device’s previous
maximum. Only a strictly smaller count earns Tally-Stale: 1. Reads, resets,
equal retries and fresh submissions have no marker. JSON stays unchanged.

```sh
just stage feature-stale
just changes stage/feature-model
just drive swift server 867
just drive swift server 867..1067
just drive swift system 867..1067
just stage main
just status
```

Point at the comparison under the lock, before the merge. Both campaigns
now observe stale. Close on the distinction. **Wrong display** led to a
client fix. **Wrong server total** led to a server fix. **Missing signal**
started with a new requirement. Only the third changed the model.

## Appendix · Swap the server

```sh
just stage bug-rust
just repair rust --dry-run
just explain
just stage main
just drive rust system 867
just swap
just stage feature-stale
just swap
just stage main
```

Look for identical resets and 20 steps for each of 867, 868 and 869.
Other schedules, concurrent requests and unobserved fields can still
distinguish the servers.
