#!/usr/bin/env python3
"""Synthetic benchmark for timesheet-audit.

Generates deterministic attendance punches for many employees over a whole
month, builds the release native binary and times the CLI end to end
(parse -> pair -> audit -> write reports). Numbers are reported as wall-clock
seconds per run; no third-party packages are required.

Usage (from the repository root):
    python scripts/bench.py
    python scripts/bench.py --employees 500 --days 31 --runs 3
"""

import argparse
import calendar
import csv
import datetime as dt
import os
import platform
import random
import shutil
import statistics
import subprocess
import sys
import time
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent


def month_dates(year: int, month: int, days: int):
    out = []
    for day in range(1, days + 1):
        out.append(dt.date(year, month, day))
    return out


def generate(punches_path: Path, adjust_path: Path, employees: int, year: int, month: int, days: int):
    rng = random.Random(20261228)
    dates = month_dates(year, month, days)
    # 2026-12 rules used in testdata: 12-25 holiday, 12-26 make-up workday.
    holidays = {dt.date(2026, 12, 25)}
    make_up = {dt.date(2026, 12, 26)}
    rows = 0
    with punches_path.open("w", newline="", encoding="utf-8") as f:
        w = csv.writer(f, lineterminator="\n")
        w.writerow(["employee_id", "name", "timestamp", "type", "device"])
        for emp in range(1, employees + 1):
            eid = f"E{emp:04d}"
            name = f"员工{emp:04d}"
            for d in dates:
                is_workday = d in make_up or (d.weekday() < 5 and d not in holidays)
                if not is_workday:
                    # About 8% of employees work one rest day with approved OT.
                    if (emp + d.day) % 13 != 0:
                        continue
                    start = dt.datetime(d.year, d.month, d.day, 9, 0)
                    end = dt.datetime(d.year, d.month, d.day, 13, 0)
                    w.writerow([eid, name, start.strftime("%Y-%m-%d %H:%M"), "in", "gate-1"])
                    w.writerow([eid, name, end.strftime("%Y-%m-%d %H:%M"), "out", "gate-1"])
                    rows += 2
                    continue
                # Normal day shift with occasional late arrival and overtime.
                in_min = 8 * 60 + 30 + rng.choice([0, 0, 0, 0, 2, 5, 8, 12])
                out_min = 17 * 60 + 30 + rng.choice([0, 0, 0, 0, 0, 0, 30, 60, 90])
                start = dt.datetime(d.year, d.month, d.day, in_min // 60, in_min % 60)
                end = dt.datetime(d.year, d.month, d.day, out_min // 60, out_min % 60)
                w.writerow([eid, name, start.strftime("%Y-%m-%d %H:%M"), "in", "gate-1"])
                rows += 1
                # Every 97th employee-day omits the out punch (missing punch).
                if (emp * 31 + d.day) % 97 != 0:
                    w.writerow([eid, name, end.strftime("%Y-%m-%d %H:%M"), "out", "gate-1"])
                    rows += 1
    adj_rows = 0
    with adjust_path.open("w", newline="", encoding="utf-8") as f:
        w = csv.writer(f, lineterminator="\n")
        w.writerow(["employee_id", "date", "type", "minutes", "note"])
        for emp in range(1, employees + 1):
            for d in dates:
                is_workday = d in make_up or (d.weekday() < 5 and d not in holidays)
                if not is_workday and (emp + d.day) % 13 == 0:
                    w.writerow([f"E{emp:04d}", d.isoformat(), "ot_approved", 240, "restday stocktake"])
                    adj_rows += 1
    return rows, adj_rows


def find_binary():
    candidates = [
        ROOT / "_build" / "native" / "release" / "build" / "cmd" / "main" / "main.exe",
        ROOT / "_build" / "native" / "release" / "build" / "cmd" / "main" / "main",
    ]
    for p in candidates:
        if p.exists():
            return p
    return None


def main():
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument("--employees", type=int, default=500)
    ap.add_argument("--year", type=int, default=2026)
    ap.add_argument("--month", type=int, default=12)
    ap.add_argument("--days", type=int, default=31)
    ap.add_argument("--runs", type=int, default=3)
    ap.add_argument("--moon", default=os.environ.get("MOON_BIN") or shutil.which("moon") or "moon")
    args = ap.parse_args()

    if args.days > calendar.monthrange(args.year, args.month)[1]:
        sys.exit("--days exceeds the number of days in the month")

    work = ROOT / "_out" / "bench"
    work.mkdir(parents=True, exist_ok=True)
    punches = work / "punches.csv"
    adjustments = work / "adjustments.csv"
    out_dir = work / "out"
    rows, adj_rows = generate(punches, adjustments, args.employees, args.year, args.month, args.days)

    print(f"building release native binary ...")
    build = subprocess.run(
        [args.moon, "build", "--release", "--target", "native"],
        cwd=ROOT, capture_output=True, text=True,
    )
    if build.returncode != 0:
        sys.stderr.write(build.stdout + build.stderr)
        sys.exit("moon build failed")
    binary = find_binary()
    if binary is None:
        sys.exit("release binary not found")

    cmd = [
        str(binary), "compute",
        "--punches", str(punches),
        "--rules", str(ROOT / "testdata" / "rules.json"),
        "--adjust", str(adjustments),
        "--out", str(out_dir),
        "--quiet",
    ]
    # Warm-up run (page cache, output directory creation).
    t0 = time.perf_counter()
    warm = subprocess.run(cmd, cwd=ROOT, capture_output=True, text=True)
    if warm.returncode != 0:
        sys.stderr.write(warm.stdout + warm.stderr)
        sys.exit("warm-up run failed")
    times = []
    for _ in range(args.runs):
        t0 = time.perf_counter()
        r = subprocess.run(cmd, cwd=ROOT, capture_output=True, text=True)
        times.append(time.perf_counter() - t0)
        if r.returncode != 0:
            sys.stderr.write(r.stdout + r.stderr)
            sys.exit("benchmark run failed")

    daily_lines = sum(1 for _ in (out_dir / "daily.csv").open(encoding="utf-8")) - 1
    exc_lines = sum(1 for _ in (out_dir / "exceptions.csv").open(encoding="utf-8")) - 1
    print(f"employees: {args.employees}, days: {args.days}, punches: {rows}, adjustments: {adj_rows}")
    print(f"daily rows: {daily_lines}, exceptions: {exc_lines}")
    print(f"platform: {platform.system()} {platform.release()} ({platform.machine()})")
    print(f"runs: {len(times)}s -> " + ", ".join(f"{t:.3f}s" for t in times))
    print(f"avg: {statistics.mean(times):.3f}s, min: {min(times):.3f}s, max: {max(times):.3f}s")


if __name__ == "__main__":
    main()