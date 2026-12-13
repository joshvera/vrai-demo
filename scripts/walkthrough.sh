#!/usr/bin/env bash
set -euo pipefail

session=build/walkthrough.pid
stop_server() {
    [[ -f $session ]] || return 0
    local pid started command current
    read -r pid started < "$session"
    if [[ ! $pid =~ ^[1-9][0-9]*$ || -z $started ]]; then
        echo "Invalid $session. Inspect it before restarting." >&2
        exit 1
    fi
    if kill -0 "$pid" 2>/dev/null; then
        command=$(ps -ww -p "$pid" -o command=)
        # macOS pads lstart with spaces. Trim both timestamps with read.
        read -r current <<< "$(ps -p "$pid" -o lstart=)"
        if [[ $command != "$PWD/SwiftServer/.build/release/SwiftServer --port 8080" ||
              $current != "$started" ]]; then
            echo "PID $pid no longer matches this walkthrough. Leaving it alone." >&2
        else
            kill "$pid"
            for ((i = 0; i < 100; i++)); do
                kill -0 "$pid" 2>/dev/null || break
                sleep 0.05
            done
            if kill -0 "$pid" 2>/dev/null; then
                echo "Walkthrough server still running. Try just bug-stop again." >&2
                exit 1
            fi
        fi
    fi
    rm -f "$session"
}

if [[ $1 == stop ]]; then
    stop_server
    exec just stage main
fi
case $2 in
    '') printf '%s\n' 'client  A falls from 2 to 1. B syncs and sees 2.' \
                     'server  A falls from 2 to 1. B syncs and sees 1.'; exit ;;
    client) stage=bug-client; step2="A's server total: 1  (the bug: it was 2)"; step3="B's server total: 2  (the server kept both)" ;;
    server) stage=bug-swift; step2="A's server total: 1  (the bug: it was 2)"; step3="B's server total: 1  (the server lost one)" ;;
    *) echo 'Choose client or server. See just bug.' >&2; exit 2 ;;
esac
if [[ $1 == fixed ]]; then
    stage=main
    step2="A's server total: 2  (correct)"; step3="B's server total: 2  (correct)"
fi
just stage "$stage"
stop_server
scripts/app.sh "$session"
cat <<EOF

The app opens with A offline and two updates waiting in Network:
Count 1 on the top row, Count 2 on the bottom row. Both server totals read 0.
Leave the Offline switches and the + buttons alone.

1. In Network, tap Deliver on the BOTTOM row (Count 2).   A's server total: 2
2. Tap Deliver on the row that is left (Count 1).          $step2
3. Tap Sync on Device B.                                   $step3

To start over, run the same just command again. just bug-stop stops Tally and returns to main.
EOF
