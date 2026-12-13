"""Prepare and manage a walkthrough from the presenter checkout."""

from __future__ import annotations

import fcntl
import os
from pathlib import Path
import re
import secrets
import shutil
import subprocess
import sys
import tempfile


def git(*args: str, cwd: Path, **kwargs) -> subprocess.CompletedProcess:
    return subprocess.run(["git", "--no-replace-objects", *args], cwd=cwd, check=True, **kwargs)


def valid_id(value: str) -> bool:
    return re.fullmatch(r"[0-9a-f]{16}", value) is not None


def select_case(state: Path, identifier: str) -> Path:
    cases = state / "cases"
    if identifier:
        if valid_id(identifier):
            for directory in (cases, state / "extras"):
                case = directory / identifier
                if (case / "patch").is_file() and (case / "answer").is_file():
                    return case
        sys.exit("Unknown exercise ID. Check the presenter kit.")
    choices = [
        case for case in cases.glob("*") if valid_id(case.name)
        and (case / "patch").is_file() and (case / "answer").is_file()
    ]
    if not choices:
        sys.exit("Install the presenter kit before starting an exercise.")
    return secrets.choice(choices)


def prepare(source: Path, case: Path | None) -> Path:
    workspace = Path(tempfile.mkdtemp(prefix="tally.")).resolve()
    try:
        with tempfile.TemporaryFile() as tree:
            git("archive", "HEAD", cwd=source, stdout=tree)
            tree.seek(0)
            subprocess.run(["tar", "-xf", "-"], cwd=workspace, stdin=tree, check=True)
        git("init", "--quiet", "--initial-branch=main", "--template=", cwd=workspace)
        if case is not None:
            try:
                git("apply", "--whitespace=error", str(case / "patch"),
                    cwd=workspace, capture_output=True)
            except subprocess.CalledProcessError:
                sys.exit("The exercise patch did not apply to this revision.")
        git("add", "--all", "--force", cwd=workspace)
        git("-c", "user.name=Tally Demo", "-c", "user.email=demo@localhost",
            "-c", "commit.gpgsign=false", "-c", "core.hooksPath=/dev/null",
            "commit", "--quiet", "--message=Initialize demo workspace", cwd=workspace)
        spock = Path(os.environ.get("SPOCK", ".spock/bin/spock")).resolve()
        if spock.is_file() and os.access(spock, os.X_OK):
            tool = workspace / ".spock/bin/spock"
            tool.parent.mkdir(parents=True)
            shutil.copy2(spock, tool)
    except BaseException:
        shutil.rmtree(workspace)
        raise
    return workspace


def stop(source: Path, active: Path) -> None:
    workspace = Path(active.read_text().strip()) if active.is_file() else source
    if workspace.is_dir():
        subprocess.run(["scripts/walkthrough.sh", "stop"], cwd=workspace, check=True)
    active.unlink(missing_ok=True)


def main() -> None:
    command, *args = sys.argv[1:]
    source = Path.cwd()
    default_state = Path(os.environ.get("XDG_STATE_HOME") or Path.home() / ".local/state") / "vrai-demo"
    state = Path(os.environ.get("TALLY_DEMO_STATE") or default_state).resolve()
    if state == source or source in state.parents:
        sys.exit("Keep the presenter state outside this checkout.")
    state.mkdir(mode=0o700, parents=True, exist_ok=True)
    active = state / "active"
    last = state / "last"
    with (state / "lock").open("a") as lock:
        fcntl.flock(lock, fcntl.LOCK_EX)
        if command == "stop":
            stop(source, active)
            return
        if command == "reveal":
            if not last.is_file():
                sys.exit("There is no exercise to reveal.")
            identifier = last.read_text().strip()
            if not valid_id(identifier):
                sys.exit("The saved exercise ID is invalid.")
            print((select_case(state, identifier) / "answer").read_text().strip())
            return
        if command == "start":
            identifier, mode = args
            if mode not in ("", "headless"):
                sys.exit("Use headless to prepare the workspace without the phone.")
            case = select_case(state, identifier)
        elif command == "fixed":
            mode = ""
            case = None
        else:
            sys.exit("Unknown walkthrough command.")

        workspace = prepare(source, case)
        stop(source, active)
        if mode != "headless":
            log = workspace / "build/session.log"
            log.parent.mkdir()
            with log.open("wb") as output:
                result = subprocess.run(["scripts/walkthrough.sh", "show"], cwd=workspace,
                                        stdout=output, stderr=subprocess.STDOUT)
            if result.returncode:
                sys.exit(f"Could not launch the walkthrough. See {log}")
        active.write_text(f"{workspace}\n")
        if case is not None:
            last.write_text(f"{case.name}\n")
        print(f"Workspace: {workspace}")
        if mode != "headless":
            print("Tap Deliver beside Count 2, then Deliver beside Count 1. Tap Sync on Device B.")


if __name__ == "__main__":
    try:
        main()
    except (OSError, subprocess.CalledProcessError) as error:
        sys.exit(f"Walkthrough: {error}")
