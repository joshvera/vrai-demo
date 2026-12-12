# Tally sync

Two offline counters, Swift and Rust HTTP servers, and a SwiftUI phone app.
Vrai's Spock CLI checks the model and drives the real implementations.

- Run `just --list` from the root. Use the recipes for every command.
- `model/sync.spock` is the approved contract. Keep it and the checks fixed.
- `just spock check model/sync.spock --model system --no-cache` checks the
  bounded model. `just drive` exercises the real system. `just explain`
  compares the latest divergence with the model.
- If the user reports a bug, follow the matching
  [prompts/find-the-bug-*.md](prompts/README.md) on this checkout.
  Match B's reading after Sync. Use the trace to diagnose it. Avoid Git
  history, other branches and presenter notes.
