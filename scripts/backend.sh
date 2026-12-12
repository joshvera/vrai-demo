#!/usr/bin/env bash
# Sourced by both checks. Accept a release backend name or a binary path.
set -euo pipefail

if [[ $# != 1 ]]; then
    echo "usage: $0 swift|rust|PATH" >&2
    exit 2
fi
root=$(cd "$(dirname "$0")/.." && pwd)
case $1 in
    swift) binary="$root/SwiftServer/.build/release/SwiftServer" ;;
    rust) binary="$root/rust-server/target/release/rust-server" ;;
    *) binary=$1 ;;
esac
if [[ ! -f $binary || ! -x $binary ]]; then
    echo "Build the release binary first: $binary" >&2
    exit 2
fi

port=$(python3 -c '
import socket
with socket.socket() as s:
    s.bind(("127.0.0.1", 0))
    print(s.getsockname()[1])
')
base="http://127.0.0.1:$port"
http() {
    curl -q --noproxy '*' --http1.1 --max-time 5 --silent --show-error "$@"
}

"$binary" --port "$port" &
pid=$!
cleanup() {
    kill "$pid" 2>/dev/null || true
    wait "$pid" 2>/dev/null || true
}
trap cleanup EXIT
trap 'exit 1' HUP INT TERM

wait_ready() {
    for ((attempt = 0; attempt < 100; attempt++)); do
        if http --fail --max-time 1 "$base/state" >/dev/null 2>&1 && kill -0 "$pid" 2>/dev/null; then
            return 0
        fi
        kill -0 "$pid" 2>/dev/null || break
        sleep 0.05
    done
    echo "$binary failed to start on $base" >&2
    exit 1
}
wait_ready
