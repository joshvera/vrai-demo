"""Pass a validated, compact saved input sequence to the UI test runner."""
from __future__ import annotations

import base64
import json
import sys

from failure import Failure


def plan(failure: Failure, delay: float) -> None:
    if failure.model != "system":
        raise ValueError("Phone replay requires a system failure")
    if not 0 <= delay <= 60:
        raise ValueError("Use a delay between 0 and 60 seconds")
    steps = []
    for command, observation in zip(failure.inputs, failure.trace[1:]):
        args, action = command["args"], command["action"]
        if action in ("State::deliver", "State::drop"):
            if len(args) != 2 or args[1] not in range(1, 4):
                raise ValueError("Invalid snapshot")
        elif action not in ("State::increment", "State::refresh", "State::send", "State::retry") or len(args) != 1:
            raise ValueError("Unsupported phone action")
        state = observation["state"]
        if args[0] not in (0, 1) or len(state["display"]) != 2 or len(state["sent"]) != 2:
            raise ValueError("Expected two devices")
        steps.append(dict(command, display=state["display"], sent=state["sent"]))
    payload = json.dumps(dict(steps=steps, delay=delay), separators=(",", ":"))
    store = failure.trace[-1]["state"]["store"]
    expected = json.dumps(dict(total=store["total"], counts=store["counts"]), separators=(",", ":"))
    target = "client" if {d["path"] for d in failure.differences} == {"display"} else failure.backend
    print(failure.backend, "assign" if failure.bug == "assign" else "default",
          f"{target}-seed{failure.seed}", expected, base64.b64encode(payload.encode()).decode())


if __name__ == "__main__":
    try:
        plan(Failure(sys.argv[1]), float(sys.argv[2]))
    except (OSError, ValueError, TypeError, KeyError, IndexError) as error:
        sys.exit(f"Cannot replay failure: {error}")
