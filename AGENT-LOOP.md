# Repair one stale delivery

Start clean at the working branch. Choose one pair and switch before
running the command. See [DEMO.md](DEMO.md) for the offline presentation.

| Branch | Rehearse | Repair target |
|---|---|---|
| `stage/bug-client` | `just repair client --dry-run` | `ClientCore/Sources/ClientCore/TallyClient.swift` |
| `stage/bug-swift` | `just repair swift --dry-run` | `SwiftServer/Sources/SwiftServer/main.swift` |
| `stage/bug-rust` | `just repair rust --dry-run` | `rust-server/src/main.rs` (appendix) |

These are committed bugs. No flag activates them. If a bug branch is
missing, `just seed client` creates it from the working revision
and commits the one-line change. Substitute `swift` or `rust` as needed.

Dry runs start a real system campaign, save a fresh failure under
`failures/agent.*/campaign-0/` and run an offline trace check. The prompt
includes the seed, ordered inputs, first mismatch, final three observations
and replay command. The script stops before invoking Codex. Both Swift
targets use `swift-system-seed867` in separate run directories.

Seed 867 delivers A's 2 before 1. At step 16 (line 17 including reset),
the server bug drops the total, acknowledgement and display to 1. With
the client bug, the response and acknowledgement stay at 2. Only the
display falls to 1. Use `just explain` for the timeline and `just replay-sim` for the phone
before changing stages. Both accept the directory on the Saved line.

## What the guard checks

Josh approves contract changes. Start from an approved revision. The agent
owns an unstaged edit to the one file in the table. The client campaign
uses the Swift server. The loop clears `TALLY_DRIVE` to build the driver
from this checkout.

Before the first campaign the loop records HEAD, the Git index and the
working files, including untracked files. It fingerprints file contents
and modes, including the model, Drive's observation mapping and campaign
settings, `run`, `fixtures/`, tests, scripts and the other implementations.
The selected file, model, Drive, fixtures, runner, scripts and package
manifests must start clean. This keeps a rejected model edit from becoming
the next baseline on restart. Existing unrelated edits are part of the
snapshot. Staging changes, adding, removing or renaming files, and
changing protected content all stop the loop. The guard names the path
and leaves the diff and artifacts for inspection.

Before each Codex call the guard also freezes the files already saved in
this run, including seed, inputs, trace and report. It checks again when
Codex returns, before replay. Each attempt needs a new implementation
edit that differs from the starting revision. Replay runs the failing
seed first, followed by 867 through 1066, for at most three attempts.
Review the actual fix with `just changes HEAD` even when the sample passes.

The check excludes untracked build and log output under `build/`,
`failures/`, package `.build/` directories, `rust-server/target/`, the
generated Xcode project and plist, and the local `.spock/` installation.
It trusts the tools, caches and operator. A local snapshot cannot detect
temporary edits restored between checks, isolate hostile code or establish
that an edit makes sense. If the model is wrong, stop. Get Josh's approval
for a separate contract change, commit it with its observations and
regressions, then start a fresh baseline. Keep the original failure.

## Offline checks

Run from the working branch with full local history. Each command creates a disposable clone under `build/`.
Only the `codex` executable is replaced, through the test process's PATH.
The campaigns, offline checks and replays use real binaries.

```sh
just guard --base
just guard --model
just guard
```

The base check uses the Swift bug with the old loop at da4931a. Removing
`display` from the required fields leaves the model hash unchanged and
reaches replay. The fixture exits 49 on its second call. The model check
shows Sunday's rejected edit. The full check rejects forbidden edits and
applies the prepared client and Swift fixes, one per seeded branch.

## Live repairs

Run each pair separately with Codex access. Review and preserve the first
edit before switching branches. Sunday's dry runs skip Codex and use the
prepared fixes on main.

```sh
just stage bug-client
just repair client
```

```sh
just stage bug-swift
just repair swift
```
