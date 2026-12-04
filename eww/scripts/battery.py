#!/usr/bin/env python3
"""Battery stats for the dashboard as JSON.

Live values come from /sys; "today" stats come from the battery logger CSV
(~/battery-logs/battery.csv), counting only awake, on-battery intervals.
"""
import csv
import json
from datetime import datetime
from pathlib import Path

BAT = Path("/sys/class/power_supply/BAT0")
LOG = Path.home() / "battery-logs" / "battery.csv"
GAP_S = 180  # longer gaps = asleep / logger off


def read(name, default=0):
    try:
        return (BAT / name).read_text().strip()
    except OSError:
        return default


pct = int(read("capacity", 0))
status = read("status", "Unknown")
energy = int(read("energy_now", 0)) / 1e6
power = int(read("power_now", 0)) / 1e6

used_wh = secs = 0.0
today = datetime.now().date()
try:
    with open(LOG, newline="") as f:
        for r in csv.DictReader(f):
            try:
                t = datetime.fromisoformat(r["timestamp"])
            except (KeyError, ValueError):
                continue
            if t.date() != today or r["ac_online"] != "0" or not r["used_wh"]:
                continue
            dt = float(r["interval_s"] or 0)
            if 0 < dt <= GAP_S:
                used_wh += float(r["used_wh"])
                secs += dt
except OSError:
    pass

avg = used_wh / (secs / 3600) if secs else 0.0
if status == "Discharging" and power > 0.5:
    mins = energy / power * 60
    left = f"{int(mins // 60)}時間{int(mins % 60):02d}分"
elif status == "Charging" and power > 0.5:
    # charging stops at the end threshold (e.g. 80%) if one is set
    full = int(read("energy_full", 0)) / 1e6
    stop = int(read("charge_control_end_threshold", 100) or 100)
    mins = max(0.0, full * stop / 100 - energy) / power * 60
    left = f"満充電まで {int(mins // 60)}時間{int(mins % 60):02d}分"
else:
    left = "接続中"

state_jp = {"Discharging": "放電中", "Charging": "充電中", "Full": "満充電",
            "Not charging": "待機中"}.get(status, status)

print(json.dumps({
    "pct": pct,
    "status": state_jp,
    "watts": f"{power:.1f}",
    "left": left,
    "today_h": f"{secs / 3600:.1f}",
    "today_wh": f"{used_wh:.1f}",
    "today_avg": f"{avg:.1f}",
}, ensure_ascii=False))
