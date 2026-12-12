# Repair one stale delivery

Start on a clean, working revision. Pick Swift or substitute `rust` throughout.

```sh
git switch stage/bug-swift
scripts/agent-loop.sh swift --dry-run
```

The stage branch already contains the one-line overwrite. Only if the
branch is absent locally and on the remote, use `scripts/seed-bug.sh swift`
instead of switching. It creates the branch and commits the bug.
No flag activates this bug.

The dry run starts a real system campaign and prints the proposed command and prompt.
It stops before calling Codex. For a live repair with Codex access, run
`scripts/agent-loop.sh swift`. It invokes

```sh
codex exec -m gpt-6.3-astra -s workspace-write -C "$PWD" "$prompt"
```

The agent gets the seed, ordered inputs, expected step and differences from
`report.json`, the final three observations, and the offline `spock trace check`
error. The model in `model/sync.spock` is frozen. The agent must fix the
server. The script checks the model digest before replay and leaves the edit
for inspection with `git diff`.

Seed 867 delivers A's count 2 before count 1. The stale delivery at step 16
drops the total to 1. Resetting both clients and the server lets one seed
repeat that schedule against the edited code. The initial state occupies
line 1, so the failing action is on line 17.

After each edit the loop replays that seed, then reruns the 200 seeds from
867 through 1066. It allows up to three repair attempts. Green means sampled
conformance for the observed fields and schedules. It proves neither general
equivalence nor correctness under concurrent requests.
