"""Log phone battery + temperature + audio focus during a Mic Lab session.

Runs on the laptop and talks to the phone over adb (USB or wireless), so the
app needs no battery package. Don't charge the phone during the test (a USB
cable charges it and hides the battery drain; use wireless debugging).

    python scripts/phone_session_monitor.py --device 192.168.1.5:33609 --minutes 16 --out ../spike_data/phone/session_monitor.csv

Each sample records:
- battery level (%) and temperature (°C) from `dumpsys battery`
- who holds Android audio focus (`dumpsys audio`). If SpeakRight itself held
  focus, Android could lower ("duck") the TTS voice; with
  audioInterruption: none it should NOT appear in the focus stack.
"""

from __future__ import annotations

import argparse
import csv
import os
import re
import subprocess
import sys
import time
from pathlib import Path

APP = "io.github.muhammadsaadyahya.speakright"


def adb_path() -> str:
    local = Path(os.environ.get("LOCALAPPDATA", "")) / "Android/Sdk/platform-tools/adb.exe"
    return str(local) if local.exists() else "adb"


def adb(device: str, *args: str) -> str:
    out = subprocess.run([adb_path(), "-s", device, "shell", *args],
                         capture_output=True, text=True, timeout=30)
    return out.stdout


def battery(device: str) -> tuple[int | None, float | None, bool]:
    txt = adb(device, "dumpsys", "battery")
    level = re.search(r"^\s*level:\s*(\d+)", txt, re.M)
    temp = re.search(r"^\s*temperature:\s*(\d+)", txt, re.M)
    charging = bool(re.search(r"(AC|USB|Wireless) powered:\s*true", txt))
    return (int(level.group(1)) if level else None,
            int(temp.group(1)) / 10 if temp else None,  # tenths of °C
            charging)


def focus_holders(device: str) -> str:
    txt = adb(device, "dumpsys", "audio")
    block = txt.split("Audio Focus stack entries")[1].split("\n\n")[0] if "Audio Focus stack entries" in txt else ""
    pkgs = re.findall(r"pack:\s*([\w.]+)", block)
    return ";".join(dict.fromkeys(pkgs)) or "-"


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--device", required=True)
    ap.add_argument("--minutes", type=float, default=16)
    ap.add_argument("--every", type=float, default=30, help="seconds between samples")
    ap.add_argument("--out", type=Path, required=True)
    args = ap.parse_args()
    sys.stdout.reconfigure(encoding="utf-8", errors="replace")

    args.out.parent.mkdir(parents=True, exist_ok=True)
    rows = []
    end = time.time() + args.minutes * 60
    with args.out.open("w", newline="", encoding="utf-8") as f:
        w = csv.writer(f)
        w.writerow(["t_s", "battery_pct", "temp_c", "charging", "audio_focus_holders", "speakright_holds_focus"])
        t0 = time.time()
        while time.time() < end:
            lvl, temp, charging = battery(args.device)
            holders = focus_holders(args.device)
            row = [round(time.time() - t0), lvl, temp, charging, holders, APP in holders]
            w.writerow(row)
            f.flush()
            rows.append(row)
            print(row, flush=True)
            time.sleep(args.every)

    lv = [r[1] for r in rows if r[1] is not None]
    tp = [r[2] for r in rows if r[2] is not None]
    print("\n## Session monitor summary")
    if lv:
        print(f"- battery: {lv[0]}% → {lv[-1]}% (drop {lv[0] - lv[-1]} pts over {rows[-1][0] / 60:.1f} min)")
    if tp:
        print(f"- temperature: start {tp[0]:.1f} °C, max {max(tp):.1f} °C (rise {max(tp) - tp[0]:+.1f} °C)")
    print(f"- charging during test: {'YES (battery numbers not valid)' if any(r[3] for r in rows) else 'no'}")
    print(f"- SpeakRight held audio focus in {sum(r[5] for r in rows)}/{len(rows)} samples "
          "(should be 0: then it can't duck the TTS)")


if __name__ == "__main__":
    main()
