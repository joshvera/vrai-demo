# Tally sync, one model and two backends

Two devices count offline. Each submits its absolute count. The server
keeps each device's maximum so a delayed snapshot cannot erase a person.
The [Sunday walkthrough](DEMO.md) uses one [Spock](https://github.com/joshvera/vrai)
model to isolate a server bug and a client bug, then changes the model
first to flag stale submissions. See the [repair loop](AGENT-LOOP.md) for
agent prompts. The Swift-to-Rust swap is in the appendix.

## Run from the root

Use macOS 14+, Swift 6.4, Rust with edition 2024, Python 3.9+, Bash and
a Spock build with `trace drive` protocol 1. The scripts default to
`.spock/bin/spock`, which `scripts/build-spock.sh` builds from
[vrai](https://github.com/joshvera/vrai) at the pinned commit (needs Rust 1.97+).
Override `SPOCK` with another absolute path if needed.

```sh
scripts/build-spock.sh   # once: builds spock into .spock/bin
scripts/sizes.sh
./run --backend swift --model server --seeds 0..200
./run --backend rust --model system --seeds 0..200
scripts/swap.sh
```

`sizes.sh` checks five bounded configurations and an expected violation
in a temporary copy. For either backend, `server` drives HTTP submissions.
`system` also runs two real [ClientCore](ClientCore/) clients with scripted
loss and reordering. The simulator uses the same core. [Drive](Drive/)
exchanges actions and observations with Spock.

`./run` builds release binaries, starts a private loopback server on a free
port, resets it before each seed and stops it on exit. The upper bound is
exclusive. Campaigns require coverage of all actions and named observations.
`scripts/swap.sh` runs the same 200 system seeds on Swift then Rust and
diffs three observed traces. To record your own, set `TALLY_TRACES` to
an existing empty directory. Use `--base-url http://127.0.0.1:PORT` only
for a dedicated server you manage yourself. Each reset clears both counts.

## Reproduce a failure

```sh
./run --backend swift --model system --seeds 867..1067 --bug assign
SPOCK_DRIVE_SEED=867 ./run --backend swift --model system --bug assign
```

Both commands should exit 14 at step 16. Inspect the seed, inputs, terminal
payload, trace and offline report in `failures/swift-system-seed867/`.
`SPOCK_DRIVE_SEED` overrides the range. The flag sets `TALLY_BUG=assign`
only on a managed server. For the onstage code change use
`git switch stage/bug-swift` and `scripts/agent-loop.sh swift --dry-run`.
Substitute `rust` for either demonstration.

```sh
fixtures/check.sh
swift test --package-path Drive
scripts/check-replay.sh
```

The replay check expects four divergences and compares each fresh replay's
inputs and trace byte for byte. See the [HTTP contract](API.md),
[driver protocol](DRIVER.md), [scope and server checks](SHORTCUTS.md)
and [speaker notes](PRESENTER.md). A green campaign establishes sampled
conformance for the fields observed.
