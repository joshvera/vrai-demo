# I counted two people and one disappeared

Device A was offline. I had counted one person and tapped Sync, then
counted another and tapped Sync again. Network had both counts queued.

1. I tapped **Deliver** beside **Count 2**. A's server total went to 2.
2. I tapped **Deliver** beside the older **Count 1**. A still had two
   locally, but its server total fell to 1.
3. I tapped **Sync** on B, which hadn't counted anyone. B showed **2**.

I expected both totals to read 2. Can you find and fix this with vrai?

## How to investigate

Stay offline on this checkout. Use only the local loopback servers that
Drive starts. Don't use Git history, other branches, cross-branch diffs,
presenter notes or bug setup scripts to find the answer.

1. Read README.md and the approved contract in `model/sync.spock`.
   Restate the report as a property or an ordered trace. Map A to 0 and B
   to 1. Include both sends, the delivery order and B's final read.
   Run `just spock check model/sync.spock --model system --no-cache`.
   A passing model still needs an implementation check.
2. Run `TALLY_FAILURES=failures/report-client just drive swift system 867`
   to keep this report separate. Seed 867 includes a retry and an unsent
   third increment. Compare the 2 then 1 deliveries. Drive stops at the
   first mismatch, before the final Sync on B in my report. It runs
   `spock trace check` on that prefix. Look for a conformance failure and
   **trace check exit 14**. A startup failure proves nothing. If the seed
   passes, try `just drive swift system 867..1067`. If you cannot reproduce
   the symptom, report the gap and stop.
3. Run `just explain` with the **Saved** directory from that system run.
   Compare inputs.json, trace.jsonl and report.json. Line 1 is reset.
   Record the seed, failing step, expected and observed store, ack and
   display. Isolate HTTP submissions with
   `TALLY_FAILURES=failures/report-client just drive swift server 867`.
   Explain its own Saved directory if it diverges. The models generate
   different schedules. Use the first mismatching fields and the independent
   server result to locate the fault before reading implementation code.
4. Keep the model, driver, observations, tests and saved evidence unchanged.
   Choose **one** target from the evidence. For `client` inspect
   `ClientCore/Sources/ClientCore/TallyClient.swift`. For `server` inspect
   `SwiftServer/Sources/SwiftServer/main.swift`. Preserve existing options.
   If the contract needs revision, stop and ask. Otherwise write a minimal
   unified diff to `build/fix.patch` with `--- a/...` and `+++ b/...` paths
   and context. Leave tracked files clean until the repair guard applies it.
   Run `just apply-fix TARGET DIRECTORY`, substituting the chosen target
   and the full system Saved directory (the folder containing report.json).
   Stop on a guard rejection.
5. Replay the **actual failing system seed** with `just drive swift system 867`
   (replace 867 if different), then repeat `just drive swift server 867`
   and run `just drive swift system 867..1067` for 200 seeds. Only the range
   checks coverage. Look for six actions and zero unsupported inputs. Report the
   counterexample, diagnosis, `just changes HEAD` diff and before/after
   evidence, including coverage and any failures. Leave the fix unstaged
   for review. Don't stash, commit or switch branches.
