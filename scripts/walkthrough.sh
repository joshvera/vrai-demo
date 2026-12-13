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

case $1 in
    stop) stop_server ;;
    show)
        export CLANG_MODULE_CACHE_PATH="$PWD/build/ModuleCache"
        scripts/app.sh "$session" ;;
    *) exit 2 ;;
esac
