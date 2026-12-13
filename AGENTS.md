# Tally sync

Two offline counters, Swift and Rust HTTP servers, and a SwiftUI phone app.
Vrai's Spock CLI checks the model and drives the real implementations.

- Run `just --list` from the root. Use the recipes for every command.
- `model/sync.spock` is the approved contract. Keep it and the checks fixed.
- `just spock check model/sync.spock --model system --no-cache` checks the
  bounded model. `just drive` exercises the real system. `just explain`
  compares the latest divergence with the model.
- For the [user report](prompts/find-the-bug.md), reproduce the delivery
  order before editing. Check the bounded system model, then drive seed 867
  with both the system and server models on the same backend. Use
  `just explain` on the Saved directory. Compare the store, ack and
  display at the first mismatch before inspecting implementation code.
  Trace check exit 14 confirms a divergence. Startup errors do not.
- Keep the model, driver, tests and saved evidence fixed. Leave the
  implementation repair unstaged. Verify the failing seed, then drive
  867..1067 and report coverage. If the environment blocks a check,
  report the gap. List the files and commands you consulted and flag
  anything that gave away the active fault before the trace did.
