# Tally · Sunday cue card

“Two people walk in. An old message says one. Where did the other person go?”

Before the clock, follow [DEMO.md](DEMO.md) through `show_tally good` and
server startup. Keep the same shell, the static copies in `$kit` and one
booted phone. The phone always talks to the good server on port 8080.
Each drive has a private server. Both Codex prompts are dry runs.
The failures, replays and 200-seed samples are live. Show the fixture's
recorded guard rejection from `$kit/guard.log`.

| Time | Do | Point out |
|---|---|---|
| 0:00 | Offline both. A + twice, B + once. Online both. Sync A, B, A. | A reads 2, B reads 3, A catches up to 3. |
| 1:15 | `scripts/sizes.sh` | 16 → 2,440 → 5,439 → 16 → 5,439. The final temporary assignment failure is expected. |
| 2:30 | `stage/bug-client`, `show_tally client`, Reset, Offline A, + Sync + Sync. Deliver 2 then 1. Pause, then Sync B. | Only A shows 1. B reads 2. The warning clears on B's read. |
| 3:35 | Client dry run. Show the saved trace and prompt. | Seed 867, step 16, trace line 17. Only display differs. The target is TallyClient.swift. |
| 4:15 | `cat "$kit/guard.log"` | A disposable fixture tried to edit the model. The loop named the file and stopped before replay. Josh approves rule changes separately. |
| 4:40 | Show the prepared client fix, return to `$base`, `show_tally good`, replay, rerun and repeat taps from Reset. | The fix reads the response total. Both cards finish at 2. |
| 5:45 | `stage/bug-swift`, Swift dry run, reveal the merge fix on `$base`, replay 867 and rerun. | Same step. Store, ack and display all fall. Now the server needs the fix. |
| 7:15 | Detach at `stage/feature-stale~1`. Show the model and sizes, drive `server`. | 31 → 2,440 → 6,958 → 31 → 6,958. Seed 867 step 2, A sends 3 then 2. Only the header is missing. |
| 8:45 | Switch to `stage/feature-stale`. Show Swift, replay, run both models. | Strictly older earns the flag. Equality is a retry. Each sample covers 4,000 steps. |
| 10:00 | Stop the phone server and return to `$base`. | Two repairs kept the rule. The feature changed it. Save the Rust swap for later. |

## If something surprises you

- **Already green before a repair** means check the branch and the last
  commit. After returning to the fix, green is expected.
- **No warning** usually means the good app is installed. Git doesn't
  replace a running app. Reinstall with `show_tally client` and reset.
- **No simulator** means use the last two deliveries in the saved
  `trace.jsonl`. **Slow campaign** means show the warm-up sample in
  `$kit/green.log` while waiting. That sample predates the new header.
- **No saved trace** means check the exit code. A driver startup error
  cannot establish a model mismatch. Look for exit 14 from trace check.

## Questions

**Why does FIFO stay the same size?** It drains snapshots in order. With
loss and reordering, a smaller snapshot can arrive after a larger one.

**Where is the real network?** Spock picks actions. Drive queues or drops
messages before HTTP. Delivery includes the reply. The model binds
`type Net = Fifo` or `Lossy`. Drive observes complete actions.

**Could the agent change the rules?** Only the selected implementation file
may change. The loop checks the checkout, staging area and saved evidence
before replay. It is a local check. Inspect the diff before accepting a fix.

**What did we establish?** Exhaustive checks inside the model bounds, then
sampled conformance of observed fields. The driver serializes actions.
The separate burst test cannot establish linearizability.
