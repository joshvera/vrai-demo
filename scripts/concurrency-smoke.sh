#!/usr/bin/env bash
# shellcheck source=scripts/backend.sh
source "$(dirname "$0")/backend.sh"

http --fail -X POST -H 'Content-Length: 0' "$base/reset" >/dev/null
python3 - "$port" "$1" <<'PY'
from contextlib import ExitStack, closing
from http.client import HTTPConnection
import json
import sys

port = int(sys.argv[1])
# A single peak per device makes a lost update visible even after all retries.
updates = [(0, 3), (1, 2)] + [(i % 2, (i // 2) % 2) for i in range(30)]
expected = [max(c for d, c in updates if d == device) for device in (0, 1)]

def snapshot(conn: HTTPConnection) -> list[int]:
    with conn.getresponse() as response:
        data = response.read()
        if response.status != 200:
            sys.exit(f"HTTP {response.status}: {data!r}")
    state = json.loads(data)
    counts = state["counts"]
    if len(counts) != 2 or sum(counts) != state["total"]:
        sys.exit(f"Inconsistent snapshot: {state}")
    return counts

def check_state(want: list[int]) -> None:
    with closing(HTTPConnection("127.0.0.1", port, timeout=5)) as conn:
        conn.request("GET", "/state")
        actual = snapshot(conn)
        if actual != want:
            sys.exit(f"Expected {want}, got {actual}")

with ExitStack() as stack:
    connections = []
    for device, count in updates:
        conn = stack.enter_context(closing(HTTPConnection("127.0.0.1", port, timeout=5)))
        body = json.dumps({"device": device, "count": count}).encode()
        # The JSON is complete, but the declared trailing whitespace is still in flight.
        conn.request("POST", "/submit", body, {
            "Content-Type": "application/json", "Content-Length": str(len(body) + 1)
        })
        connections.append(conn)
    check_state([0, 0])
    for conn in connections:
        conn.send(b" ")
    for conn, (device, count) in zip(connections, updates):
        counts = snapshot(conn)
        if counts[device] < count or any(c < 0 or c > m for c, m in zip(counts, expected)):
            sys.exit(f"Impossible snapshot for {(device, count)}: {counts}")

check_state(expected)
print(f"{sys.argv[2]}: {len(updates)} overlapping submits, counts={expected}, total={sum(expected)}")
PY
