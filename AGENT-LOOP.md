# Repair one stale delivery

Use this loop once you have diagnosed an implementation fault from
evidence. The [user-driven exercise](DEMO.md#user-driven-path) begins
with a report and a fresh workspace.

Dry runs start a real system campaign, save a fresh failure under
`failures/agent.*/campaign-0/` and run an offline trace check. The prompt
includes the seed, ordered inputs, first mismatch, final three observations
and replay command. The script stops before invoking Codex. Use `just explain` for the timeline and `just replay-sim` for the phone.
Both accept the directory on the Saved line.

## What the guard checks

Josh approves contract changes. Start from an approved revision. The agent
owns an unstaged edit to the diagnosed implementation file. The loop clears
`TALLY_DRIVE` to build the driver from this checkout.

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

The base check uses the old loop at da4931a. Removing
`display` from the required fields leaves the model hash unchanged and
reaches replay. The fixture exits 49 on its second call. The model check
shows Sunday's rejected edit. The full check rejects forbidden edits and
applies prepared fixes in the disposable clone.

## Live repairs

In a workspace with a confirmed divergence, run `just repair TARGET` with
Codex access. Review the unstaged change and its replay before leaving the workspace.
