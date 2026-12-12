#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."

case ${1-} in
    swift)
        file=SwiftServer/Sources/SwiftServer/main.swift
        merge='counts[device] = assign ? count : max(counts[device], count)'
        assignment='counts[device] = count' ;;
    rust)
        file=rust-server/src/main.rs
        merge='*old = if self.assign { count } else { count.max(*old) };'
        assignment='*old = count;' ;;
    client)
        file=ClientCore/Sources/ClientCore/TallyClient.swift
        merge='display = response.total'
        assignment='display = count' ;;
    *) echo "usage: $0 swift|rust|client" >&2; exit 2 ;;
esac

if [[ $# != 1 ]] || ! git diff --quiet HEAD -- "$file"; then
    echo "Expected one target and a clean $file" >&2
    exit 1
fi
if [[ $(grep -Fc "$merge" "$file") != 1 ]]; then
    echo "Expected exactly one matching line in $file" >&2
    exit 1
fi

git switch -c "stage/bug-$1"
python3 - "$file" "$merge" "$assignment" <<'PY'
from pathlib import Path
import sys

path = Path(sys.argv[1])
path.write_text(path.read_text().replace(sys.argv[2], sys.argv[3], 1))
PY
git add -- "$file"
git diff --cached --check -- "$file"
git diff --cached --no-ext-diff -- "$file"
git commit --only -m "demo: seed stale assignment in $1" \
    -m 'Co-Authored-By: Codex <noreply@openai.com>' -- "$file"
