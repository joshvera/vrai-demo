# Shortcuts

Sunday's [walkthrough](DEMO.md) uses the following limits.

| What | Why | Risk | Closes it |
|---|---|---|---|
| Both agent calls stop at the prompt. Replay uses the prepared fix on the starting branch. | Offline rehearsal | A branch switch could look like a fresh agent edit | Show the diff and call out the dry run. See the [live loop](AGENT-LOOP.md) for an actual edit. |
| The guard beat uses a disposable fixture in place of Codex and shows the warm-up log. | Keep the phone sequence offline and avoid a cold build on stage | A prepared edit says nothing about live agent performance | Run the two [live repairs](AGENT-LOOP.md#live-repairs) separately with Codex access. |
| The repair guard compares local files and the Git index at checkpoints. | Sunday uses a trusted checkout and tools | Temporary edits, compromised builds or a misleading in-scope edit can escape detection | Review the diff and replay in an isolated, clean environment before relying on an untrusted agent. |
| The Rust swap is an appendix. | Keep ten minutes for developing through the model | Losing parity as the feature evolves | Run `just swap` on both the working branch and `stage/feature-stale`. |
| The feature flags each late submit with an optional header. | Preserve the compact JSON and existing clients | No historical count or UI indicator. An old server looks like a fresh submit until a stale one arrives. | Require `stale` in both drives and compare full HTTP responses. Seed 867 exercises both cases. |
| Replay adds Refresh and Retry buttons only during UI tests. | Sync would send newer work or retry when the driver only reads. | Two controls differ from manual use. | Compare every saved action with the taps and read the final server state. |
| Recording follows the UI test’s start and finish messages. | Keep Xcode startup off the projector. | Simulator, automation or capture trouble can spoil a clip. | Play both local files before presenting and keep timeline.html ready. |
| Effect operations are not driven per op; handler swaps are model bindings (`type Net = ...`) and the driver works at the action boundary | `spock trace drive` protocol 1 has no ops lines | The "real network as a handler" story is shown by explicit loss/reorder actions, not by an external handler | Ops in the drive protocol (F0022 next) |
| Passing drive campaigns show observed conformance on sampled seeds, not substitution | Simulation obligations are Lean work, out of scope | Overclaiming in the demo script | Say "sampled conformance" on stage |
| No persistence, auth, deployment, background sync, trace minimization, concurrent linearizability | Weekend scope | None for the demo | Later work |
| Two devices, counts 0 through 3, one pending copy per snapshot, retry only the latest sent count | Keep exhaustive checks small and delivery IDs deterministic | No duplicate in-flight copies or older retries after a newer send | Add attempt IDs and expand bounds. Direct submissions already cover repeats. |
| Loss occurs before HTTP. Delivery includes the response. Local steps retain the last HTTP snapshot. | One isolated campaign, one action at a time | Misses lost replies, external writes and changes visible only on readback | Add separate reply actions and independent state probes. Run the concurrency smoke separately. |
| Restricted HTTP and JSON in API.md | Support two dependency-free loopback servers | General clients may use unsupported framing or key encodings | Use full HTTP and JSON libraries before expanding beyond the demo. |
| A worker per connection and a five-second receive timeout | Only local demo clients are expected | Stalled or oversized requests can tie up workers or memory | Bound request sizes and concurrency before accepting untrusted traffic. |
| One fixed burst of 32 overlapping submits from A and B | Keep the smoke test repeatable and independent of the driver | Snapshot and final maximum checks can miss other interleavings | Record invocation and response histories and check linearizability across schedules. |
| Drive XCTest uses a serial in-process server | Exercise transport failures and malformed responses in isolation | Unit tests miss real process startup and concurrency | Run `just check`, `just swap` and the server checks below. |
| Only Spock can supply the failing seed and trace. | A broken handshake can end before `done` | No offline trace check for such failures. The wrapper saves diagnostics and the command in `failures/<backend>-<model>-driver/`. | Fix the launch or protocol error and rerun. Use the full campaign command to reproduce coverage failures. |
| One simulator hosts both devices and serializes network actions. Offline affects Sync. Deliver explicitly overrides it. | Give the presenter control of the order | No background drain, device isolation or lost replies. A failed manual delivery stays queued. | Test on separate devices and model reply loss before relying on automatic recovery. |

## Server checks

Run `just check` on clean main. It builds both servers and covers the
bounded model sizes, trace fixtures, ClientCore, Drive, Rust tests, complete
HTTP responses, overlapping submissions, four deterministic replays,
timelines, guard fixtures and Swift/Rust parity. The historical guard
fixture needs full Git history. Only the disposable clones substitute a
fixture for Codex. The Sunday repair commands use dry runs.

## Simulator rehearsal

Use the [README toolchain](README.md). On main, run one command at a time.

```sh
just opening
just smoke
just smoke assign
just app
```

Opening checks the two-door sequence. The model smoke tests use a private
Swift server and expect 2 → 2 and 2 → 1 respectively. The interactive app
runs until you stop its server with Return. For a short manual comparison,
turn on Offline for A. Tap +, Sync, +, Sync. In [Network](docs/app.png)
deliver A’s count 2 then 1, pause for the warning, then Sync B. A read
clears the warning. Repeat on each stage with a fresh app.

| Stage | A after deliveries | B after read |
|---|---|---|
| main | 2 → 2 | 2 |
| bug-client | 2 → 1 | 2 |
| bug-swift | 2 → 1 | 1 |

For the **full** saved system failure, follow [DEMO.md](DEMO.md). Stay on
the matching stage. The UI test reads the saved inputs, starts both
devices offline via taps and uses + for increment, Sync for send and the
matching Network row for Deliver or Drop. The replay-only Refresh and Retry
buttons call TallyModel and then the same ClientCore operations as Drive.
At step 9 a normal Sync would retry a dropped snapshot. The model asks for
a read first. The test checks the displayed totals against saved observations,
then the wrapper reads the private server. No recorded number is injected
into the app. Direct server submissions have no phone equivalent.

```sh
just replay-sim
just record
just replay-sim '' 0.3
```

The empty directory argument selects the latest divergent report. Replace
it with the printed failure directory to select another. The second argument
is the added pause in seconds per input, default 0.7. XCTest also waits for
controls and animations. The simulator ID stays fixed through recording.
Videos in recordings/ are ignored by Git. Xcode diagnostics stay in
build/phone.log. A recording only covers the simulator screen.
