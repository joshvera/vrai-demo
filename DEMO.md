# Sunday · Tally in ten minutes

“Two people walk in. A phone sends 2 and then an old message says 1.
Where could a person disappear?”

## User-driven path

Start from the presenter checkout with the kit installed and port 8080 free.

1. Run `just bug` to draw an exercise, or pass an opaque ID from the answer
   key. The app opens with A offline and two counts waiting in **Network**.
   Tap **Deliver** beside **Count 2**, then beside **Count 1**. Tap **Sync**
   on B and record the two totals. Keep the presenter terminal private.
2. Open a fresh Codex session in the printed workspace. Give it only the
   text of [the report](prompts/find-the-bug.md).
3. Review the counterexample, unstaged diff and 200-seed replay in that
   workspace. Run `just bug-reveal` in the presenter checkout after diagnosis.
   The answer key lives in the presenter's local kit outside both checkouts.
4. Run `just fixed` in the presenter checkout and repeat the taps. Both
   totals should stay at 2. Finish with `just bug-stop`. The workspaces remain
   available for review.

## Scripted backup

Open an exercise with `just bug ID headless`. In the printed workspace, run
the dry run from the private answer key, then `just explain`, `just replay-sim`
or `just record` using its Saved directory. Start each rehearsal from a
fresh workspace. Use the clean presenter checkout for the feature stages.

## Before the clock

Use the [README toolchain](README.md) and run these in the presenter checkout.

```sh
just status
just setup
just check
just guard --model
just drive swift system 867..1067
```

Keep one simulator visible, the guard result in scrollback and a fallback
recording for each rehearsal. Use one simulator command at a time.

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

## 2:30 to 7:15 · Diagnose the dropped count

Pause on the late delivery in the timeline. Compare the stored count,
acknowledgement and displayed total with the model. Show the relevant
observation and the guard rejection from warm-up. Run the same seed and the
200-seed sample in the clean presenter checkout. Look for six actions and
zero unsupported inputs. Only the range gates coverage.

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
now observe stale. Only the feature required a model change.

## Appendix · Swap the server

Open the appendix exercise from the private answer key. After the dry run
and timeline, use `just swap` on the clean presenter checkout and again
on the feature stage.

Look for identical resets and 20 steps for each of 867, 868 and 869.
Other schedules, concurrent requests and unobserved fields can still
distinguish the servers.
