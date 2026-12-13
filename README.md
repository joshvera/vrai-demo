# Tally sync, one model and two backends

Two devices count offline. Each submits its absolute count. The server
keeps each device's maximum so a delayed snapshot cannot erase a person.
The [Sunday walkthrough](DEMO.md) uses one [Spock](https://github.com/joshvera/vrai)
model to diagnose a dropped count, then changes the model first to flag
stale submissions. See the [repair loop](AGENT-LOOP.md).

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

Use the [user report](prompts/find-the-bug.md) in the workspace provided for
the exercise. Start with the bounded system model and compare the observed
fields with the contract at the first mismatch. The historical guard fixture
in `just check` requires a presenter checkout with full history.

A diverging `just drive` saves a trace under `failures/report/` and checks it
offline. Pass its Saved directory to `just explain` for a timeline.html or, for a system failure,
to `just replay-sim` or `just record` for the full phone replay. With no
directory they use the newest divergent report. Recordings stay under
recordings/. The [scripted backup](DEMO.md#scripted-backup) needs no live agent.

See the [HTTP contract](API.md), [driver protocol](DRIVER.md) and
[limits](SHORTCUTS.md). A green campaign establishes sampled conformance
for the fields observed.
