# Repair one stale delivery

Start clean at the working branch. Choose one pair and switch before
running the command. See [DEMO.md](DEMO.md) for the offline presentation.

| Branch | Rehearse | Repair target |
|---|---|---|
| `stage/bug-swift` | `scripts/agent-loop.sh swift --dry-run` | Swift merge |
| `stage/bug-client` | `scripts/agent-loop.sh client --dry-run` | ClientCore with the correct Swift server |
| `stage/bug-rust` | `scripts/agent-loop.sh rust --dry-run` | Rust merge (appendix) |

These are committed bugs. No flag activates them. If a bug branch is
missing, `scripts/seed-bug.sh client` creates it from the working revision
and commits the one-line change. Substitute `swift` or `rust` as needed.

Dry runs start a real system campaign, save a fresh failure under
`failures/agent.*/campaign-0/` and run an offline trace check. The prompt
includes the seed, ordered inputs, first mismatch, final three observations
and replay command. The script stops before invoking Codex. Both Swift
targets use `swift-system-seed867` in separate run directories.

Seed 867 delivers A's 2 before 1. At step 16 (line 17 including reset),
the server bug drops the total, acknowledgement and display to 1. With
the client bug, the response and acknowledgement stay at 2. Only the
display falls to 1. Use the saved `report.json` to tell them apart.

With Codex access, omit `--dry-run` for a live edit on the selected branch.
The loop asks Codex to edit just the merge or `TallyClient.swift`. It
checks the digest of `model/sync.spock` before replaying the failing seed
and rerunning 867 through 1066. It allows up to three repairs and leaves
the edit for inspection with `git diff`. Review and preserve any live
edits before switching branches. Sunday's offline path switches to the
prepared fix for replay and the 200-seed sample.
