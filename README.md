# Tally sync, one model and two backends

Two devices count offline. Each submits its absolute count. The server
keeps each device's maximum so a delayed snapshot cannot erase a person.
The [Sunday walkthrough](DEMO.md) uses one [Spock](https://github.com/joshvera/vrai)
model to isolate a client bug and a server bug, then changes the model first
to flag stale submissions. See the [speaker notes](PRESENTER.md) and
[repair loop](AGENT-LOOP.md).

## From the repository root

Use macOS 14+, Swift 6.4, Rust with edition 2024, Python 3.9+, Bash, just,
Xcode, XcodeGen and an iPhone simulator with iOS 17+. Setup uses the local
Spock executable or the absolute path in SPOCK. Only a missing installation
requires a network connection and Rust 1.97+ to build Spock at 5a7939af.
The rest of the walkthrough is offline. Run one simulator recipe at a time.

```sh
just --list
just setup
just check
just app
```

The app gets a dedicated loopback server. Leave its terminal running until
you finish tapping, then press Return. The [non-UI checks](SHORTCUTS.md)
include real HTTP, model and replay checks and a disposable repair fixture.

```sh
just sizes
just drive
just drive swift server 867
just drive rust system 0..200
just swap
```

Drive defaults to Swift, system and 0..200 (end excluded). Each seed resets
a private server. Server drives submit over HTTP. System drives add two real
[ClientCore](ClientCore/) devices, loss and reordering. Ranges longer than
one seed require all actions and named observations. Swap compares the same
200 schedules across servers and diffs three complete traces.

## Reproduce a failure

Start on clean main with the local [stage branches](DEMO.md).

```sh
just stage bug-client
just repair client --dry-run
just explain
just replay-sim
just record
just stage main
just drive swift system 867
```

Both phone recipes replay the full saved prefix against the current build.
The last delivery should show 1 on A while the server holds 2. Recordings
stay under recordings/. Explain writes a self-contained timeline.html
beside the trace. Each recipe accepts a failure directory from the Saved
line, defaulting to the newest divergent report. Reopening a timeline
doesn't change that order. For a server-only comparison on working main,
the following drive deliberately exits 14 at step 2.

```sh
just drive swift server 867 --bug assign
just explain
```

See the [HTTP contract](API.md), [driver protocol](DRIVER.md) and
[limits](SHORTCUTS.md). A green campaign establishes sampled conformance
for the fields observed.
