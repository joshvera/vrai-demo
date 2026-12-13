# Shortcuts

The [walkthrough](DEMO.md) and developer checks have the following limits.

| What | Why | Risk | Closes it |
|---|---|---|---|
| The repair guard compares local files and the Git index at checkpoints. | The walkthrough uses a trusted checkout and tools | Temporary edits, compromised builds or a misleading in-scope edit can escape detection | Review the diff and replay in an isolated, clean environment before relying on an untrusted agent. |
| The feature flags each late submit with an optional header. | Preserve the compact JSON and existing clients | No historical count or UI indicator. An old server looks like a fresh submit until a stale one arrives. | Require `stale` in both drives and compare full HTTP responses. Seed 867 exercises both cases. |
| Effect operations are not driven per op; handler swaps are model bindings (`type Net = ...`) and the driver works at the action boundary | `spock trace drive` protocol 1 has no ops lines | The "real network as a handler" story is shown by explicit loss/reorder actions, not by an external handler | Ops in the drive protocol (F0022 next) |
| Passing drive campaigns show observed conformance on sampled seeds, not substitution | Simulation obligations are Lean work, out of scope | Overclaiming in the demo script | Say "sampled conformance" on stage |
| No persistence, auth, deployment, background sync, trace minimization, concurrent linearizability | Weekend scope | None for the demo | Later work |
| Two devices, counts 0 through 3, one pending copy per snapshot, retry only the latest sent count | Keep exhaustive checks small and delivery IDs deterministic | No duplicate in-flight copies or older retries after a newer send | Add attempt IDs and expand bounds. Direct submissions already cover repeats. |
| Loss occurs before HTTP. Delivery includes the response. Local steps retain the last HTTP snapshot. | One isolated campaign, one action at a time | Misses lost replies, external writes and changes visible only on readback | Add separate reply actions and independent state probes. Run the concurrency smoke separately. |
| Restricted HTTP and JSON in API.md | Support two dependency-free loopback servers | General clients may use unsupported framing or key encodings | Use full HTTP and JSON libraries before expanding beyond the demo. |
| A worker per connection and a five-second receive timeout | Only local demo clients are expected | Stalled or oversized requests can tie up workers or memory | Bound request sizes and concurrency before accepting untrusted traffic. |
| One fixed burst of 32 overlapping submits from A and B | Keep the smoke test repeatable and independent of the driver | Snapshot and final maximum checks can miss other interleavings | Record invocation and response histories and check linearizability across schedules. |
| Drive XCTest uses a serial in-process server | Exercise transport failures and malformed responses in isolation | Unit tests miss real process startup and concurrency | Run `just check`, `just swap` and the server checks below. |
| Only Spock can supply the failing seed and trace. | A broken handshake can end before `done` | No offline trace check for such failures. The wrapper saves diagnostics and the command in `failures/report/<backend>-<model>-driver/`. | Fix the launch or protocol error and rerun. Use the full campaign command to reproduce coverage failures. |
| One simulator hosts both devices and serializes network actions. Offline affects Sync. Deliver explicitly overrides it. | Give the presenter control of the order | No background drain, device isolation or lost replies. A failed manual delivery stays queued. | Test on separate devices and model reply loss before relying on automatic recovery. |

## Server checks

Run `just check` on clean main. It builds both servers and covers the
bounded model sizes, trace fixtures, ClientCore, Drive, Rust tests, complete
HTTP responses, overlapping submissions, four deterministic replays,
timelines, guard fixtures and Swift/Rust parity. The historical guard
fixture needs full Git history. Only the disposable clones substitute a
fixture for Codex.

## Simulator checks

```sh
just smoke
just smoke assign
```

The model smoke tests expect 2 → 2 and 2 → 1 respectively. Follow the
[manual walkthrough](README.md) for the phone demo.
