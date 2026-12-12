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

From a clean checkout, run `just bug` to list reports. Try `just bug client`
or `just bug server` and follow the three taps. Leave the Swift server
running on 8080 while a fresh session follows the matching
[user report](prompts/README.md). See the [user-driven path](DEMO.md#user-driven-path)
for saving a reviewed fix, comparing with main and stopping the server
with `just bug-stop`.

A diverging drive saves a trace and checks it offline. Pass its Saved
directory to `just explain` for a timeline.html or, for a system failure,
to `just replay-sim` or `just record` for the full phone replay. With no
directory they use the newest divergent report. Recordings stay under
recordings/. The [scripted backup](DEMO.md#scripted-backup) needs no live agent.

See the [HTTP contract](API.md), [driver protocol](DRIVER.md) and
[limits](SHORTCUTS.md). A green campaign establishes sampled conformance
for the fields observed.
