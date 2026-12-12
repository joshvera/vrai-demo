"""Hold the original checkout fixed across repair attempts. Run from agent-loop.sh."""
from __future__ import annotations

import hashlib
import json
import os
from pathlib import Path
import stat
import subprocess
import sys

# Only untracked outputs are excluded. Never inherit arbitrary Git ignore rules.
OUTPUTS = (
    "/build/", "/failures/", "/.spock/", "/rust-server/target/",
    "/Drive/.build/", "/ClientCore/.build/", "/SwiftServer/.build/",
    "/TallyApp/*.xcodeproj/", "/TallyApp/Info.plist",
)


def git(*args: str) -> str:
    return os.fsdecode(subprocess.check_output(["git", *args]))


def fingerprint(path: Path) -> str:
    try:
        mode = path.lstat().st_mode
    except (FileNotFoundError, NotADirectoryError):
        return "missing"
    if stat.S_ISREG(mode):
        data = path.read_bytes()
    elif stat.S_ISLNK(mode):
        data = os.fsencode(os.readlink(path))
    else:
        return str(mode)
    return f"{mode} {hashlib.sha256(data).hexdigest()}"


def snapshot() -> dict[str, str]:
    files = {}
    for entry in git("ls-files", "--stage", "-z").split("\0")[:-1]:
        info, name = entry.split("\t", 1)
        files["index " + name] = info
        files["worktree " + name] = fingerprint(Path(name))
    others = git("ls-files", "--others", "-z", *("--exclude=" + item for item in OUTPUTS))
    for name in others.split("\0")[:-1]:
        files["worktree " + name] = fingerprint(Path(name))
    files["HEAD"] = git("rev-parse", "HEAD")
    return files


def check(original: dict[str, str], current: dict[str, str], target: str) -> None:
    # A rename changes multiple paths. Report them consistently across hash seeds.
    for name in sorted(original.keys() | current.keys(), key=lambda path: (path == "HEAD", path)):
        if name != target and original.get(name) != current.get(name):
            sys.exit(f"Repair stopped before replay. Protected path changed: {name}")
    if original[target].split()[0] != current.get(target, "missing").split()[0]:
        sys.exit(f"Repair stopped before replay. File type or mode changed: {target}")


def main() -> int:
    target = sys.argv[1]
    if len(sys.argv) == 2:
        # A rejected contract edit must not become the baseline on restart.
        contract = ("model", "Drive", "fixtures", "run", "scripts", "ClientCore/Package.swift",
                    "SwiftServer/Package.swift", "rust-server/Cargo.toml", "rust-server/Cargo.lock")
        dirty = git("status", "--porcelain", "--untracked-files=all", "--", target, *contract)
        if dirty:
            sys.exit(f"Start with a clean contract and repair target. Inspect these paths:\n{dirty}")
        if not Path(target).is_file():
            sys.exit(f"Missing repair target: {target}")
        print(json.dumps(snapshot()))
        return 0

    target = "worktree " + target
    # The parent retains the pre-campaign snapshot. The agent can't refresh it.
    with os.fdopen(3) as stream:
        original = json.load(stream)
    before = snapshot()
    check(original, before, target)
    evidence = {path: fingerprint(path) for path in Path(sys.argv[2]).rglob("*") if path.is_file()}
    result = subprocess.run(sys.argv[3:])
    after = snapshot()
    check(original, after, target)
    for path, saved in evidence.items():
        if fingerprint(path) != saved:
            sys.exit(f"Repair stopped before replay. Frozen evidence changed: {path}")
    if result.returncode:
        return result.returncode
    if after[target] in (before[target], original[target]):
        sys.exit(f"Repair stopped before replay. Expected a new implementation edit: {target}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
