# Tally · speaker notes

“My phone reports two arrivals. Then an older message says one.
Should somebody disappear?” Keep each phone's highest count and add them.

## Three claims

1. **Grow and shrink the model.** Add clients and a queue to the merge.
   Test the server alone, then bring the app's clients back in.
2. **Give an agent a reproducible failure.** Freeze the rule, show the
   mismatch, fix the server, replay the seed and rerun the sample.
3. **Rewrite the Swift server in Rust.** Keep the model, clients, API
   and schedules. What changed from the clients' perspective?

## What to point at

| Cue | Evidence | Limit |
|---|---|---|
| 0:00 · Phone | A sees 2, B sees 3. A refreshes to 3. | Two logical devices in one simulator. No background sync. |
| 1:15 · Model | 16 → 2,440 → 5,439 states. Assignment loses a count in two submits. | Exhaustive inside these bounds. No running server yet. |
| 3:00 · Swift | Direct HTTP submissions, then six actions including drop and retry. | Sampled conformance on observed fields. No proof of correctness. |
| 4:30 · Agent | Seed 867, step 16. A's stale 1 overwrites 2. Replay on good code. | Dry run makes no edit. Prior live run took one repair and passed 200 seeds. |
| 7:30 · Rust | Both servers pass 200 seeds. Three traces match byte for byte. | Prepared rewrite. Other schedules may distinguish them. |

## Questions to expect

**Where do handlers swap?** In the model, `type Net = Fifo` or
`type Net = Lossy`. Drive works at the action boundary. The adapter runs
an action and reports observations. It doesn't intercept each effect operation.

**Is the network real?** Delivery uses loopback HTTP. The driver chooses
order and drops messages before HTTP. Replies arrive with delivery.

**Why two phones and counts 0 to 3?** Small enough to explore, large
enough for stale updates. The maximum rule assumes counts only rise.

**Can the agent move the goalposts?** The live loop checks the model digest
before replay. Review the server diff too. A green rerun can miss overfitting.

**What about races?** Each action finishes before the next starts. A separate
burst test exercises overlap. Neither test establishes linearizability.
