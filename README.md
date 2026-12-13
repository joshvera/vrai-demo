# Tally bug demos

## Run the demo

From the presenter checkout with the private kit installed, run `just bug`.

1. Wait for **Network** to show two queued updates from A. A's **Offline**
   switch starts on and B's starts off. Leave both switches as they are
   throughout the demo. The two counts are already queued.
2. Tap **Deliver** on the bottom row, **Count 2**. Wait for that row to clear,
   then tap **Deliver** on the remaining row, **Count 1**. Watch A's total.
3. Tap **Sync** on B once the queue clears. Note B's total.
4. Start the fresh session below. After it diagnoses the bug, run
   `just bug-reveal` in the presenter checkout.
5. Run `just fixed` there to open the clean comparison. Repeat the same
   three taps with A offline and B online. Both totals should read 2 at
   the end. Run `just bug-stop` when finished.

## Start a fresh Claude or Codex session

Open it in the workspace printed by `just bug`. Type this same line for
every scenario.

```text
Follow prompts/find-the-bug.md
```
