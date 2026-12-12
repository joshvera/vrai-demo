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
    client) stage=bug-client; totals='A drops to 1. B reads 2.' ;;
    server) stage=bug-swift; totals='A drops to 1. B reads 1.' ;;
    *) echo 'Choose client or server. See just bug.' >&2; exit 2 ;;
esac
if [[ $1 == fixed ]]; then
    stage=main
    totals='A stays at 2. B reads 2.'
fi
just stage "$stage"
stop_server
scripts/app.sh "$session"
echo 'A is offline with two updates queued. In Network:'
echo '1. Deliver Count 2. Wait for A to show 2.'
echo '2. Deliver Count 1. Check A before the next tap.'
echo '3. Tap Sync on B.'
echo "$totals"
echo 'Run just bug-stop to stop Tally and return to main.'
