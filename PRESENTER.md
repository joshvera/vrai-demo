# Tally · Sunday cue card

“Two people walk in. An old message says one. Where did the other person go?”

**Live path** · `just bug client`. Deliver 2, wait, deliver 1, then Sync B.
Pause on A = 1, B = 2. In a fresh session type
`Follow prompts/find-the-bug-client.md`. Review the diff, seed replay and
200 seeds. `just save-fix` stashes the edit. Repeat on `just fixed client`,
then `just bug-stop`. [Server variant and taps](DEMO.md#user-driven-path).

## Scripted backup

Follow [warm-up](DEMO.md#before-the-clock). Keep both fallback clips and
the guard rejection handy. Each replay builds the current stage and runs
a private server. Finish one simulator command before starting another.
Both dry runs stop before editing. Main holds the prepared fixes.

| Time | Do | Point out |
|---|---|---|
| 0:00 | `just app`. Offline both. A + twice, B + once. Online both. Sync A, B, A. Return. | A reads 2, B reads 3, A catches up to 3. |
| 1:15 | `just sizes` | 16 → 2,440 → 5,439 → 16 → 5,439. The temporary assignment failure is expected. |
| 2:30 | `just stage bug-client`, `just repair client --dry-run`, `just explain`, `just replay-sim` | Seed 867, step 16, trace line 17. Only A shows 1. The server still has 2. |
| 4:15 | Show the guard output from warm-up. | A disposable fixture tried to edit the model. The loop named the file and stopped before replay. |
| 4:40 | `just changes`, `just stage main`, `just drive swift system 867`, `just repair client --dry-run` | Display the response total. The full sample is already green. |
| 5:45 | `just stage bug-swift`, `just repair swift --dry-run`, `just explain`, `just replay-sim` or the swift clip | Same step. Store, ack and display all fall. |
| 6:45 | `just changes`, `just stage main`, `just drive swift system 867`, `just drive swift system 867..1067` | Keep the maximum. Replay one seed, then 200. |
| 7:15 | `just stage feature-model`, `just changes`, `just sizes`, `just drive swift server 867..1067`, `just explain` | 31 → 2,440 → 6,958 → 31 → 6,958. Expected exit 14. A sends 3 then 2. Only the flag is missing. |
| 8:45 | `just stage feature-stale`, `just changes stage/feature-model`, `just drive swift server 867`, `just drive swift server 867..1067`, `just drive swift system 867..1067` | Strictly older earns the flag. Equality is a retry. Each sample covers 4,000 steps. |
| 10:00 | `just stage main`, `just status` | Two repairs kept the rule. The feature changed it. Save `just swap` for later. |

## If something surprises you

- **Already green before a repair** means check `just status` and
  `just changes`. After returning to main, green is expected.
- **Wrong replay** means check the Saved directory. Pass it explicitly to
  `just explain` and `just replay-sim` on the matching bug stage.
- **Slow simulator** means show the corresponding recording or timeline.html.
  A simulator recipe needs time for Xcode startup as well as the taps.
- **No trace** means check the exit code. A startup error cannot establish a
  mismatch. Look for exit 14 from the offline trace check.

## Questions

**Why does FIFO stay the same size?** It drains snapshots in order. With
loss and reordering, a smaller snapshot can arrive after a larger one.

**Where is the real network?** Spock picks actions. Drive queues or drops
messages before HTTP. Delivery includes the reply. The simulator taps the
same operations. See [replay controls](SHORTCUTS.md#simulator-rehearsal).

**Could the agent change the rules?** Only the selected implementation file
may change. The loop checks the checkout, staging area and saved evidence
before replay. Review the diff before accepting a fix.

**What did we establish?** Exhaustive checks inside the bounds, then sampled
conformance of observed fields. Drive serializes actions. The separate
burst test cannot establish linearizability.
