# Tally HTTP contract

Both backends bind plain HTTP on IPv4 loopback only. Use `--port N`, else the
`TALLY_PORT` environment variable, else `8080`. The selected port must be a
decimal integer from 1 through 65535. Exit nonzero on invalid port or bind
failure. Probe readiness with `GET /state`. Use a separate port per process.

## Operations

| Request | Body | Result on success |
|---|---|---|
| `POST /reset` | empty | Clear both counts. Return `{"total":0,"counts":[0,0]}`. |
| `POST /submit` | e.g. `{"device":0,"count":2}` | Merge one snapshot and return the resulting state. |
| `GET /state` | empty | Return the current state without changing it. |

Start at zero. The driver resets before **each seed**, with no other requests
in flight. Reset is for test isolation, including replay. Use one exclusive
server per campaign.

Device A is integer 0 and B is 1. A count is an **absolute** integer from
0 through 3 inclusive. Update only `counts[device]` to the larger of its old
value and the submitted count. Repeats and stale submissions succeed. Total
is always `counts[0] + counts[1]`. Serialize each operation including its
snapshot, even when requests overlap. For example, after A submits 2, B
submits 1 and A submits 1, the final response is `{"total":3,"counts":[2,1]}`.

## Wire format

Use HTTP/1.1, one request per connection, CRLF lines, a blank line before
the body and UTF-8 JSON. Clients send `Host: 127.0.0.1:8080` (adjust the port),
`Content-Type: application/json` for submit and a decimal `Content-Length`
in bytes for POST (0 for reset). An empty request may omit the length, which
means zero. Accept header names case-insensitively and ignore unrelated
headers. Read the full declared body across packet boundaries. No chunking,
pipelining, compression or persistent connections.

Submit accepts a JSON object with exactly the two named fields in either
order, with ordinary JSON whitespace. Use decimal integers without a fraction
or exponent. Duplicate keys and escaped key spellings are outside this demo.
Use exact method and path pairs, without query strings.

Every response uses this header order and spelling. The example body is
26 bytes. There is no newline after the body.

```http
HTTP/1.1 200 OK
Content-Type: application/json
Content-Length: 26
Connection: close

{"total":2,"counts":[2,0]}
```

For a successful `POST /submit` whose count is **strictly less** than that
device’s count before the merge, insert `Tally-Stale: 1` just before
`Connection: close`. Omit it on every other response, including equal retries,
reads and resets. The flag applies to this request only. Older clients can
ignore the header. The JSON and its byte length stay the same.

Use compact JSON in the order shown, without spaces or extra fields. Replace
the status, length and body as follows, then close the connection.

| Status | Condition | Exact body |
|---|---|---|
| `200 OK` | Success | `{"total":T,"counts":[A,B]}` with integer values |
| `400 Bad Request` | Invalid framing (including transfer encoding), unexpected body, malformed submit, wrong fields, types or ranges | `{"error":"bad_request"}` |
| `404 Not Found` | Any other method/path pair with valid framing | `{"error":"not_found"}` |

Errors leave the tally unchanged.
