#!/usr/bin/env python3
"""Record the 2-part Encore 2D+3D Android showcase and save exact chapter cues."""

import json
import os
from pathlib import Path
import subprocess
import sys
from time import monotonic
from uuid import uuid4

ROOT = Path(__file__).resolve().parents[1]
DEVICE = os.environ.get("DEMO_DEVICE", "emulator-5554")
FLUTTER = os.environ.get("FLUTTER_BIN", "/Users/vundle/development/flutter/bin/flutter")
ADB_BIN = os.path.expanduser("~/Library/Android/sdk/platform-tools/adb")
ADB = [ADB_BIN, "-s", DEVICE]
TEMP = ROOT / "tmp" / "showcase"


def adb(*args, **kwargs):
    return subprocess.run(ADB + list(args), check=True, **kwargs)


def stop_recording(remote):
    rows = adb("shell", "ps", "-A", "-o", "PID,ARGS",
               capture_output=True, text=True).stdout.splitlines()
    for row in rows:
        parts = row.strip().split(maxsplit=1)
        if len(parts) == 2 and parts[0].isdigit() and parts[1].endswith(" " + remote):
            adb("shell", "kill", "-2", parts[0])


def main():
    TEMP.mkdir(parents=True, exist_ok=True)
    remote1 = f"/sdcard/encore-p1-{uuid4().hex}.mp4"
    remote2 = f"/sdcard/encore-p2-{uuid4().hex}.mp4"
    rec1 = None
    rec2 = None
    start1 = 0.0
    start2 = 0.0
    active_part = 0
    cues = {"part1": {}, "part2": {}}

    command = [
        FLUTTER, "--no-version-check", "test", "--no-pub",
        "integration_test/demo_showcase_test.dart", "-d", DEVICE,
        "--reporter", "expanded",
    ]

    with (TEMP / "record.log").open("w") as log:
        flow = subprocess.Popen(
            command, cwd=ROOT, stdout=subprocess.PIPE,
            stderr=subprocess.STDOUT, text=True, bufsize=1,
        )
        try:
            for line in flow.stdout:
                log.write(line)
                log.flush()
                print(line, end="", flush=True)
                s = line.strip()
                if "SHOWCASE_PART1_READY" in s and rec1 is None:
                    active_part = 1
                    start1 = monotonic()
                    cues["part1"]["START"] = 0.0
                    rec1 = subprocess.Popen(
                        ADB + [
                            "shell", "screenrecord",
                            "--size", "720x1280",
                            "--bit-rate", "5000000",
                            "--time-limit", "178",
                            remote1,
                        ]
                    )
                elif "SHOWCASE_PART1_END" in s and rec1 is not None:
                    cues["part1"]["END"] = round(monotonic() - start1, 2)
                    stop_recording(remote1)
                    rec1.wait(timeout=15)
                    rec1 = None
                    active_part = 0
                elif "SHOWCASE_PART2_READY" in s and rec2 is None:
                    active_part = 2
                    start2 = monotonic()
                    cues["part2"]["START"] = 0.0
                    rec2 = subprocess.Popen(
                        ADB + [
                            "shell", "screenrecord",
                            "--size", "720x1280",
                            "--bit-rate", "5000000",
                            "--time-limit", "178",
                            remote2,
                        ]
                    )
                elif "SHOWCASE_PART2_END" in s and rec2 is not None:
                    cues["part2"]["END"] = round(monotonic() - start2, 2)
                    stop_recording(remote2)
                    rec2.wait(timeout=15)
                    rec2 = None
                    active_part = 0
                elif "SHOWCASE_CUE:" in s:
                    name = s.split("SHOWCASE_CUE:", 1)[1].strip()
                    if active_part == 1:
                        cues["part1"][name] = round(monotonic() - start1, 2)
                    elif active_part == 2:
                        cues["part2"][name] = round(monotonic() - start2, 2)

            status = flow.wait()
        finally:
            for rec, rem in [(rec1, remote1), (rec2, remote2)]:
                if rec is not None and rec.poll() is None:
                    stop_recording(rem)
                    rec.wait(timeout=15)
            try:
                if flow.returncode == 0:
                    adb("pull", remote1, str(TEMP / "part1.mp4"))
                    adb("pull", remote2, str(TEMP / "part2.mp4"))
                    (TEMP / "cues.json").write_text(json.dumps(cues, indent=2))
            finally:
                adb("shell", "rm", "-f", remote1, remote2)

    print("\nSAVED CUES:\n" + json.dumps(cues, indent=2), flush=True)
    return status


if __name__ == "__main__":
    sys.exit(main())
