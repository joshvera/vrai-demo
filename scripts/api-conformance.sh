#!/usr/bin/env bash
# Compare the entire response, including CRLF, header order and the last byte.
# shellcheck source=scripts/backend.sh
source "$(dirname "$0")/backend.sh"

expected() {
    local body="$root/fixtures/api/${1#stale-}.json" status
    case $1 in
        bad-request) status="400 Bad Request" ;;
        not-found) status="404 Not Found" ;;
        *) status="200 OK" ;;
    esac
    printf 'HTTP/1.1 %s\r\nContent-Type: application/json\r\n' "$status"
    printf 'Content-Length: %d\r\n' "$(wc -c < "$body")"
    if [[ $1 == stale-* ]]; then printf 'Tally-Stale: 1\r\n'; fi
    printf 'Connection: close\r\n\r\n'
    cat "$body"
}

checks=0
check() {
    local golden=$1 path=$2
    shift 2
    # Read through close so diff sees extra bytes beyond the declared length.
    if ! http --include --ignore-content-length "$base$path" "$@" | diff -u <(expected "$golden") -; then
        echo "Failed $path $* (expected $golden)" >&2
        exit 1
    fi
    checks=$((checks + 1))
}

submit() {
    check "$1" /submit -H 'cOnTeNt-TyPe: application/json' --data-binary "$2"
}

check zero /state
check zero /reset -X POST -H 'Content-Length: 0'
submit a2 '{"device":0,"count":2}'
submit stale-a2 '{"device":0,"count":1}' # assignment drops the total here
submit a2 '{"device":0,"count":2}'
submit a2-b1 $' \r\n{ "count" : 1,\t"device" : 1 }\n'
submit stale-a2-b1 '{"device":0,"count":1}'
submit stale-a2-b1 '{"device":1,"count":0}'
check a2-b1 /state -H 'X-Test: ignored: value'
# A combining accent must not swallow the header delimiter.
check a2-b1 /state -H $'X:\xcc\x81'

for bad in '' '{' '[]' '{}' '{"device":0}' '{"device":2,"count":1}' \
    '{"device":0,"count":-1}' '{"device":0,"count":4}' '{"device":0,"count":01}' \
    '{"device":true,"count":1}' '{"device":0,"count":"3"}' '{"device":0,"count":3.0}' \
    '{"device":0,"count":3e0}' '{"device":0,"count":3,"extra":1}' \
    '{"device":0,"counts":3}' '{"device":0,"count":3}x'; do
    submit bad-request "$bad"
done
check bad-request /reset --data-binary '{}'
check bad-request /state -X GET --data-binary '{}'
check bad-request /reset -X POST -H 'Content-Length: +0'
check bad-request /reset -X POST -H 'Transfer-Encoding: chunked'
check not-found /submit
check not-found /state -X POST
check not-found '/state?test=1'
check not-found /unknown
check a2-b1 /state
check a2-b3 /submit -H 'Content-Type: application/json' -H 'cOnTeNt-LeNgTh: 22' \
    --data-binary '{"device":1,"count":3}'
submit full '{"device":0,"count":3}'
check full /state
check zero /reset -X POST
check zero /state
echo "$1: $checks HTTP responses match"
