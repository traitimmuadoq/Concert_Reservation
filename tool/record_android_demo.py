#!/usr/bin/env python3
"""Record the real integration flow on a connected Android device/emulator.

Usage: FLUTTER_BIN=/path/to/flutter python3 tool/record_android_demo.py
The demo intentionally runs with presentation pacing; no synthetic frames.
"""
import os
from pathlib import Path
import subprocess
import sys

ROOT = Path(__file__).resolve().parents[1]
DEVICE = os.environ.get("DEMO_DEVICE", "emulator-5554")
FLUTTER = os.environ.get("FLUTTER_BIN", "flutter")
ADB = ["adb", "-s", DEVICE]
REMOTE = "/sdcard/encore-demo.mp4"
OUTPUT = ROOT / "docs" / "demo" / "encore-demo.mp4"


def adb(*args, **kwargs):
    return subprocess.run(ADB + list(args), check=True, **kwargs)


def stop_recording():
    pids = subprocess.run(ADB + ["shell", "pidof", "screenrecord"],
                          capture_output=True, text=True).stdout.split()
    for pid in pids:
        if pid.isdigit():
            adb("shell", "kill", "-2", pid)


def screenshot(name):
    path = ROOT / "docs" / "screenshots" / name
    path.parent.mkdir(parents=True, exist_ok=True)
    with path.open("wb") as output:
        adb("exec-out", "screencap", "-p", stdout=output)


def main():
    OUTPUT.parent.mkdir(parents=True, exist_ok=True)
    logs = ROOT / "tmp" / "integration.log"
    logs.parent.mkdir(exist_ok=True)
    recorder = None
    command = [FLUTTER, "--no-version-check", "test",
               "integration_test/concert_flow_test.dart", "-d", DEVICE,
               "--dart-define=DEMO_RECORDING=true", "--reporter", "expanded"]
    with logs.open("w") as log:
        flow = subprocess.Popen(command, cwd=ROOT, stdout=subprocess.PIPE,
                                stderr=subprocess.STDOUT, text=True, bufsize=1)
        try:
            for line in flow.stdout:
                log.write(line)
                log.flush()
                print(line, end="", flush=True)
                if "ENCORE_DEMO_READY" in line and recorder is None:
                    recorder = subprocess.Popen(ADB + ["shell", "screenrecord",
                        "--size", "720x1280", "--bit-rate", "2500000",
                        "--time-limit", "180", REMOTE])
                elif "ENCORE_DEMO_LANDSCAPE" in line:
                    screenshot("android-landscape.png")
                elif "ENCORE_DEMO_PORTRAIT" in line:
                    screenshot("android-portrait.png")
                elif "ENCORE_DEMO_DONE" in line and recorder is not None:
                    stop_recording()
            result = flow.wait()
        finally:
            if recorder is not None:
                if recorder.poll() is None:
                    stop_recording()
                recorder.wait(timeout=15)
                adb("pull", REMOTE, str(OUTPUT))
                adb("shell", "rm", REMOTE)
    return result


if __name__ == "__main__":
    sys.exit(main())
