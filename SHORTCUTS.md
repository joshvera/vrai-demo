# Shortcuts

Every skipped check, deferred feature or cut scope: what, why, risk, what closes it.


| What | Why | Risk | Closes it |
|---|---|---|---|
| Offline presentation uses a dry run, then replays on the known good branch | No external access during rehearsal | The audience could mistake the branch switch for a fresh agent edit | Label the earlier live result separately. For a fresh edit, use the [live loop](AGENT-LOOP.md) on the buggy branch with Codex access. |
| Effect operations are not driven per op; handler swaps are model bindings (`type Net = ...`) and the driver works at the action boundary | `spock trace drive` protocol 1 has no ops lines | The "real network as a handler" story is shown by explicit loss/reorder actions, not by an external handler | Ops in the drive protocol (F0022 next) |
| Passing drive campaigns show observed conformance on sampled seeds, not substitution | Simulation obligations are Lean work, out of scope | Overclaiming in the demo script | Say "sampled conformance" on stage |
| No persistence, auth, deployment, background sync, trace minimization, concurrent linearizability | Weekend scope | None for the demo | Later work |
| Two devices, counts 0 through 3, one pending copy per snapshot, retry only the latest sent count | Keep exhaustive checks small and delivery IDs deterministic | No duplicate in-flight copies or older retries after a newer send | Add attempt IDs and expand bounds. Direct submissions already cover repeats. |
| Loss occurs before HTTP. Delivery includes the response. Local steps retain the last HTTP snapshot. | One isolated campaign, one action at a time | Misses lost replies, external writes and changes visible only on readback | Add separate reply actions and independent state probes. Run the concurrency smoke separately. |
| Restricted HTTP and JSON in API.md | Support two dependency-free loopback servers | General clients may use unsupported framing or key encodings | Use full HTTP and JSON libraries before expanding beyond the demo. |
| A worker per connection and a five-second receive timeout | Only local demo clients are expected | Stalled or oversized requests can tie up workers or memory | Bound request sizes and concurrency before accepting untrusted traffic. |
| One fixed burst of 32 overlapping submits from A and B | Keep the smoke test repeatable and independent of the driver | Snapshot and final maximum checks can miss other interleavings | Record invocation and response histories and check linearizability across schedules. |
| Drive XCTest uses a serial in-process server | Exercise transport failures and malformed responses in isolation | Unit tests miss real process startup and concurrency | Run `scripts/check-replay.sh`, `scripts/swap.sh` and the server checks below. |
| Only Spock can supply the failing seed and trace. | A broken handshake can end before `done` | No offline trace check for such failures. The wrapper saves diagnostics and the command in `failures/<backend>-<model>-driver/`. | Fix the launch or protocol error and rerun. Use the full campaign command to reproduce coverage failures. |
| One simulator hosts both devices and serializes network actions. Offline affects Sync. Deliver explicitly overrides it. | Give the presenter control of the order | No background drain, device isolation or lost replies. A failed manual delivery stays queued. | Test on separate devices and model reply loss before relying on automatic recovery. |

## Server checks

Build the [Swift](SwiftServer/README.md) and [Rust](rust-server/README.md)
release binaries first. From the repository root with Bash, curl and Python 3.9+
run the following checks. Each starts and stops its own loopback server.

```sh
for backend in swift rust; do
    scripts/api-conformance.sh "$backend"
    scripts/concurrency-smoke.sh "$backend"
done
```

Both scripts also accept a binary path. To rehearse the failure, run
`TALLY_BUG=assign scripts/api-conformance.sh swift` or substitute `rust`.
Expect exit 1 and a diff showing the total falling from 2 to 1.
## Simulator rehearsal

Use Swift 6.4, XcodeGen and an installed iPhone simulator (iOS 17+).
From the repo root, run one command at a time.

```sh
scripts/app-build.sh
scripts/app-smoke.sh
scripts/app-smoke.sh --bug assign
```

Each smoke starts and stops a dedicated Swift server on a free loopback port.
The app's XCTest checks totals `2 -> 2` and `2 -> 1` respectively. The smoke
wrapper translates `--bug assign` to the server's `TALLY_BUG=assign`.

For the live demo, start a fresh server in a terminal after the smoke.

```sh
TALLY_BUG=assign SwiftServer/.build/release/SwiftServer --port 8080
```

Run the generated `TallyApp/TallyApp.xcodeproj` on the simulator. Tap the
URL to change the loopback port. Changing servers clears both clients and
the queue. **Reset** also resets the selected server, so use an exclusive one.

1. Turn on **Offline** for A. Tap **+**, **Sync**, **+**, **Sync**.
2. In [Network](docs/app.png), deliver A's count 2, then count 1.
   Watch A's server total fall. Tap **Sync** on B to read it independently.
3. Restart the server without `TALLY_BUG`, reset and repeat. A stays at 2.

Going online leaves queued snapshots in place. **Drop** removes one.
**Sync** sends fresh work, retries a dropped latest unacknowledged count,
or refreshes the total when online with nothing to send.

