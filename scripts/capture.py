"""Record only the visible test, leaving builds and app launch out of the clip."""
from pathlib import Path
import os
import signal
import subprocess
import sys
import time


def capture(mode: str, name: str) -> None:
    recording = None
    completed = False
    path = Path("recordings") / f"{name}-{time.time_ns()}.mp4"
    try:
        for line in sys.stdin:
            if line.startswith(("Tally ", "Tap ", "Test Case")) or "error:" in line:
                print(line, end="")
            if mode == "record" and line.strip() == "Tally replay ready":
                path.parent.mkdir(exist_ok=True)
                recording = subprocess.Popen(["xcrun", "simctl", "io", os.environ["TALLY_PHONE"],
                                              "recordVideo", "--codec=h264", str(path)])
            if line.strip() in ("Tally replay finished", "Tally opening A=3 B=3"):
                completed = True
                if recording:
                    recording.send_signal(signal.SIGINT)
    finally:
        if recording:
            if not completed:
                recording.send_signal(signal.SIGINT)
            if recording.wait() or not path.is_file() or not path.stat().st_size:
                sys.exit("Simulator video capture failed")
    if not completed or (mode == "record" and not recording):
        sys.exit("Incomplete phone rehearsal. See build/phone.log")
    if recording:
        print(f"Recorded {path}")


if __name__ == "__main__":
    capture(*sys.argv[1:])
