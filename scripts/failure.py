"""Read an offline Spock divergence without running or modifying the model."""
from __future__ import annotations

from html import escape
import json
import os
from pathlib import Path
import shlex
import sys


def latest() -> Path:
    root = Path(os.getenv("TALLY_FAILURES", "failures"))
    for report in sorted(root.rglob("report.json"), key=lambda p: p.stat().st_mtime_ns, reverse=True):
        try:
            if json.loads(report.read_text())["outcome"]["kind"] == "diverges":
                return report.parent
        except (ValueError, KeyError):
            continue
    raise ValueError("No saved divergence. Run just repair client --dry-run on the client stage.")


class Failure:
    def __init__(self, directory: str):
        self.folder = Path(directory) if directory else latest()

        def read(name: str):
            return json.loads((self.folder / name).read_text())

        report = read("report.json")
        outcome = report["outcome"]
        if outcome["kind"] != "diverges":
            raise ValueError("Expected an offline divergence")
        self.model = report["model"]
        self.seed = int((self.folder / "seed").read_text())
        self.inputs = read("inputs.json")
        self.trace = [json.loads(line) for line in (self.folder / "trace.jsonl").read_text().splitlines()]
        self.step = outcome["line"] - 1
        why = outcome["misses"][0]["why"]
        self.differences = why["differences"]
        self.allowed = [*report["behavior"], why["step"]]
        if (len(self.trace) != self.step + 1 or len(self.allowed) != len(self.trace)
                or self.inputs != [dict(action=r["action"], args=r["args"]) for r in self.trace[1:]]
                or any(r["action"] != s["action"] or r["args"] != s["args"]
                       for r, s in zip(self.trace[1:], self.allowed[1:]))):
            raise ValueError("Saved inputs, trace and report disagree")
        # Older runs have only the conventional directory name.
        meta = read("run.json") if (self.folder / "run.json").exists() else {}
        self.backend = meta.get("backend", self.folder.name.split("-")[0])
        if self.backend not in ("swift", "rust"):
            raise ValueError("Expected a swift or rust failure directory")
        self.bug = meta.get("bug")
        self.replay = shlex.join(["just", "drive", self.backend, self.model, str(self.seed),
                                  *(["--bug", self.bug] if self.bug else [])])

    def summary(self) -> str:
        changes = []
        for diff in self.differences:
            path, spec, seen = diff["path"], diff["spec"], diff["seen"]
            if path == "store" and spec["total"] != seen["total"]:
                path, spec, seen = "server total", spec["total"], seen["total"]
            if path in ("display", "ack"):
                for name, expected, actual in zip("AB", spec, seen):
                    if expected != actual:
                        changes.append(f"{name} {path} expected {expected}, got {actual}")
            else:
                changes.append(f"{path} expected {json.dumps(spec)}, got {json.dumps(seen)}")
        return f"Step {self.step} · " + " / ".join(changes) + "."

    def rows(self) -> list[tuple[str, str, str, str]]:
        rows = []
        i = 0
        while i <= self.step:
            row = self.trace[i]
            actual, allowed = row["state"], self.allowed[i]["state"]
            start = i
            label = action(row) if i else "Reset"
            if row.get("action") == "State::refresh" and actual == self.trace[i-1]["state"]:
                while (i + 1 < self.step and self.trace[i+1]["action"] == "State::refresh"
                       and self.trace[i+1]["state"] == actual):
                    i += 1
                if i - start >= 2:
                    label = "Refresh " + " ".join("AB"[r["args"][0]] for r in self.trace[start:i+1])
                else:
                    i = start
            number = str(i) if start == i else f"{start}–{i}"
            rows.append((number, label, totals(actual, self.model), totals(allowed, self.model)))
            i += 1
        return rows


def action(row: dict) -> str:
    args, state = row["args"], row["state"]
    device = args[0]
    verb = row["action"].removeprefix("State::")
    if verb == "increment":
        words = f"counts to {state['local'][device]}"
    elif verb in ("send", "retry"):
        words = ("queues" if verb == "send" else "retries") + f" count {state['sent'][device]}"
    elif verb == "refresh":
        words = "refreshes"
    else:
        words = f"{verb}s count {args[1]}"
    return "AB"[device] + " " + words


def totals(state: dict, model: str) -> str:
    result = str(state["store"]["total"])
    if model == "system":
        result = "  ".join(map(str, [*state["display"], result]))
    if "stale" in state:
        result += "  " + ("late" if state["stale"] else "clear")
    return result


def explain(failure: Failure) -> None:
    title = f"{failure.backend} / {failure.model} · seed {failure.seed}"
    columns = "A  B  S" if failure.model == "system" else "S"
    print(f"{title}    S = server")
    rows = [("Step", "Action", f"Saw {columns}", f"Model {columns}"), *failure.rows()]
    table = []
    for number, label, actual, expected in rows:
        last = number == str(failure.step)
        line = f"{'>' if last else ' '} {number:>4}  {label:<21} {actual:<16} {expected}"
        print(f"\033[1;31m{line}\033[0m" if last and sys.stdout.isatty() else line)
        tag = "th" if not table else "td"
        cells = "".join(f"<{tag}>{escape(cell)}</{tag}>" for cell in (number, label, actual, expected))
        table.append(f"<tr>{cells}</tr>")
    summary = failure.summary()
    print(summary)
    print(failure.replay)
    page = failure.folder / "timeline.html"
    page.write_text(f"""<!doctype html>
<html lang="en"><meta charset="utf-8"><meta name="viewport" content="width=device-width">
<title>{escape(title)}</title>
<style>
body{{background:#101c2c;color:#f8fafc;max-width:48em;margin:2vh auto;padding:0 1em;
font:clamp(16px,2.6vh,32px)/1.35 system-ui;font-variant-numeric:tabular-nums}}
h1{{font-size:1.3em}} table{{width:100%;border-collapse:collapse;text-align:left}}
td,th{{padding:.12em .5em;white-space:pre;border-bottom:1px solid #405066}}
th,code{{color:#78ead0}} tr:last-child,strong{{background:#852d38;color:white}}
strong{{display:block;padding:.5em}}code{{display:block;margin-top:.5em}}
</style><h1>{escape(title)} · S = server</h1>
<table>{''.join(table)}</table><strong>{escape(summary)}</strong>
<code>{escape(failure.replay)}</code></html>
""", encoding="utf-8")
    print(page)


if __name__ == "__main__":
    try:
        explain(Failure(sys.argv[1]))
    except (OSError, KeyError, IndexError, ValueError, TypeError) as error:
        sys.exit(f"Cannot explain failure: {error}")
