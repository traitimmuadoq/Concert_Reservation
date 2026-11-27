#!/usr/bin/env python3
"""Record the Android integration flow and write chapter cues for editing."""

import json
import os
from pathlib import Path
import subprocess
import sys
from time import monotonic
from uuid import uuid4

ROOT = Path(__file__).resolve().parents[1]
DEVICE = os.environ.get("DEMO_DEVICE", "emulator-5554")
FLUTTER = os.environ.get("FLUTTER_BIN", "flutter")
ADB = ["adb", "-s", DEVICE]
TEMP = ROOT / "tmp"
CHAPTERS = {
    "MAP", "PINCH", "PAN", "HIT", "FILTER", "SHEET", "RESET",
    "ROTATE", "LANDSCAPE", "TICKET", "RECEIPT", "DONE",
}
SCREENS = {
    "READY": "android-initial.png",
    "LANDSCAPE": "android-landscape.png",
    "PORTRAIT": "android-portrait.png",
    "RECEIPT": "android-ticket.png",
}


def adb(*args, **kwargs):
    return subprocess.run(ADB + list(args), check=True, **kwargs)


def stop_recording(remote):
    # Match this recording's unique destination instead of stopping other captures.
    rows = adb("shell", "ps", "-A", "-o", "PID,ARGS",
               capture_output=True, text=True).stdout.splitlines()
    for row in rows:
        parts = row.strip().split(maxsplit=1)
        if len(parts) == 2 and parts[0].isdigit() and parts[1].endswith(" " + remote):
            adb("shell", "kill", "-2", parts[0])


def main():
    TEMP.mkdir(exist_ok=True)
    remote = f"/sdcard/encore-{uuid4().hex}.mp4"
    recorder = None
    screenshots = {}
    cues = {}
    command = [FLUTTER, "--no-version-check", "test", "--no-pub",
               "integration_test/concert_flow_test.dart", "-d", DEVICE,
               "--dart-define=DEMO_RECORDING=true", "--reporter", "expanded"]

    with (TEMP / "integration.log").open("w") as log:
        flow = subprocess.Popen(command, cwd=ROOT, stdout=subprocess.PIPE,
                                stderr=subprocess.STDOUT, text=True, bufsize=1)
        try:
            for line in flow.stdout:
                log.write(line)
                log.flush()
                print(line, end="", flush=True)
                if not line.startswith("ENCORE_DEMO_"):
                    continue
                event = line.strip().removeprefix("ENCORE_DEMO_")
                if event == "READY" and recorder is None:
                    started = monotonic()
                    recorder = subprocess.Popen(ADB + ["shell", "screenrecord",
                        "--size", "720x1280", "--bit-rate", "4500000",
                        "--time-limit", "180", remote])
                if event in CHAPTERS and recorder is not None:
                    cues[event] = round(monotonic() - started, 2)
                if event in SCREENS:
                    screenshots[SCREENS[event]] = adb(
                        "exec-out", "screencap", "-p", capture_output=True).stdout
                if event == "DONE" and recorder is not None:
                    stop_recording(remote)
            status = flow.wait()
        finally:
            if recorder is not None:
                if recorder.poll() is None:
                    stop_recording(remote)
                recorder.wait(timeout=15)
                try:
                    if flow.returncode == 0 and cues.keys() >= CHAPTERS:
                        adb("pull", remote, str(TEMP / "encore-raw.mp4"))
                        (TEMP / "encore-cues.json").write_text(json.dumps(cues, indent=2))
                        for name, pixels in screenshots.items():
                            (ROOT / "docs" / "screenshots" / name).write_bytes(pixels)
                finally:
                    adb("shell", "rm", "-f", remote)
    return status if status != 0 else int(cues.keys() < CHAPTERS)


if __name__ == "__main__":
    sys.exit(main())
