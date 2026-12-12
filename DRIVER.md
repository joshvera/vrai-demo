# Driving the tally

Run from the repository root. The adapter launches one of these child processes
with pipes. Use the [HTTP contract](API.md) for either backend.

```sh
SPOCK=.spock/bin/spock   # see scripts/build-spock.sh
"$SPOCK" trace drive model/sync.spock --model server --seeds 0..100 --steps 20 --require-all-actions --require-fields store.total,store.counts,stale
"$SPOCK" trace drive model/sync.spock --model system --seeds 0..100 --steps 20 --require-all-actions --require-fields store.total,store.counts,stale,local,sent,ack,display,net.pending
```

## Protocol 1

Use one JSON object per line. Flush each reply. Keep diagnostics off the pipe.
Finish each action before reading the next one. No background sync or other
writers. The driver schedules the network, including loss, without timers.

1. Read `{"protocol":1,"inputs":[...]}`. Verify version and supported inputs
   (8 for server or 20 for system). No reply.
2. On **every** `{"start":{"seed":N}}`, POST /reset, recreate both clients at
   zero and clear the queue for system. Reply with the applicable initial
   observation below, using the actual reset result.
3. For example, `{"apply":{"action":"State::increment","args":[0]}}` calls
   the system client's increment. Answer with the complete post-action
   observation, even for a no-op. The example after start gives
   `{"applied":"took","state":{"stale":false,"store":{"total":0,"counts":[0,0]},"local":[1,0],"sent":[0,0],"ack":[0,0],"display":[0,0],"net":{"pending":[]}}}`.
   If a guard rejects an input, change nothing and reply with
   `"applied":"refused"`, a `why` string and full unchanged `state`.
   A transport error, non-200 result, malformed reply or unknown action gets
   `{"error":"description"}`. Never skip an input as unsupported.
4. Save `{"done":...}` without replying. Wait for exit (0 success, 14 divergence,
   16 coverage failure, 150 spec or runtime error). On failure keep the seed,
   step, inputs, trace and message. Write the decoded `done.trace` string as
   JSONL for replay. The [fixtures](fixtures/) show the offline format.

## Inputs

These are the exact wire names. All arguments are positional JSON integers.
`d` is 0 (A) or 1 (B). Submit takes `c` from 0 through 3. Deliver and drop take
1 through 3. All subscripts below refer to device `d`. Change only the named
fields. Each message is the immutable pair `[d,c]`, unique while pending.

| Model | Action | args | Guard and operation |
|---|---|---|---|
| server | `State::submit` | `[d,c]` | Always POST /submit with `{"device":d,"count":c}`, including stale and duplicate counts. |
| system | `State::increment` | `[d]` | If local < 3, increment local only. |
| system | `State::send` | `[d]` | If local > sent, set sent to local and enqueue `[d,sent]`. |
| system | `State::retry` | `[d]` | If sent > ack and `[d,sent]` is absent, enqueue that pair again, even if local has advanced. |
| system | `State::deliver` | `[d,c]` | Remove that pending pair if present and POST /submit with its device and count. Set ack to response.counts[d] and display to response.total. Leave every other message pending. |
| system | `State::drop` | `[d,c]` | Remove that pending pair if present. No HTTP or client change. |
| system | `State::refresh` | `[d]` | Always GET /state. Set only this client's display to response.total. |

Missing pairs disable deliver and drop. Send and retry make no HTTP calls.
Apply responses verbatim, including a falling total. Neither clamp values nor
recompute the merge in the driver.

## Observations

Server start reply

```json
{"state":{"stale":false,"store":{"total":0,"counts":[0,0]}}}
```

System start reply

```json
{"state":{"stale":false,"store":{"total":0,"counts":[0,0]},"local":[0,0],"sent":[0,0],"ack":[0,0],"display":[0,0],"net":{"pending":[]}}}
```

| Field | Read from |
|---|---|
| `stale` | Presence of `Tally-Stale: 1` in the last HTTP response. Retain across local actions. Reads and resets clear it. |
| `store.total`, `store.counts` | Both models use the last actual HTTP response body. Retain it across local operations. |
| `local` | Both system clients' offline counts. |
| `sent` | Last count each client enqueued, retained across drops and deliveries. |
| `ack` | Each client's own count from its most recent submit response, initially zero. |
| `display` | Last server total seen by each client via delivery or refresh, initially zero. |
| `net.pending` | Driver's set of snapshot pairs as an array, sorted by device then count for repeatable logs. |

All per-device arrays are ordered A, B. Omit the model's history fields
`delivered` and `peak`. Server omits the clients and network too. This is why
the commands require named fields. Protocol and server share the arbitrary
submission model. System uses the lossy model. FIFO instead delivers only the
oldest message globally and never drops.

## Rehearsal

For a single seed omit campaign coverage gates. On Spock 5a7939a an in-memory
adapter with the assignment bug reproduced the 2 to 1 drop at step 16 with
the command below. Confirm against each backend. The hand-written bug fixture
isolates the same stale delivery in six actions.

```sh
SPOCK_DRIVE_SEED=867 "$SPOCK" trace drive model/sync.spock --model system --steps 20
"$SPOCK" trace check model/sync.spock fixtures/bug.jsonl --model system --json
```
