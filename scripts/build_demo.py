#!/usr/bin/env python3
"""Build the static browser demo for timesheet-audit.

Compiles cmd/webdemo with the MoonBit JS backend, converts the ES module output
into a classic script exposing window.TimesheetAudit, and embeds the testdata
scenarios into demo/scenarios.js. The result in demo/ can be opened directly
(file://) or served by any static file server.

Usage (from the repository root):
    python scripts/build_demo.py
"""

import json
import os
import re
import shutil
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
DEMO = ROOT / "demo"


def main():
    moon = os.environ.get("MOON_BIN") or shutil.which("moon") or "moon"
    print("building cmd/webdemo (target js, release) ...")
    r = subprocess.run(
        [moon, "build", "cmd/webdemo", "--target", "js", "--release"],
        cwd=ROOT,
    )
    if r.returncode != 0:
        sys.exit("moon build failed")

    src = ROOT / "_build" / "js" / "release" / "build" / "cmd" / "webdemo" / "webdemo.js"
    if not src.exists():
        sys.exit(f"generated JS not found: {src}")
    code = src.read_text(encoding="utf-8")

    # Turn the single trailing ES module export into a classic-script global.
    m = re.search(r"export\s*\{([^}]*)\}\s*;?\s*$", code)
    if not m:
        sys.exit("could not find export block in generated JS")
    pairs = []
    for item in m.group(1).split(","):
        item = item.strip()
        if not item:
            continue
        if " as " in item:
            local, exported = [x.strip() for x in item.split(" as ", 1)]
        else:
            local = exported = item
        pairs.append(f"{exported}: {local}")
    code = code[: m.start()] + "\nwindow.TimesheetAudit = { " + ", ".join(pairs) + " };\n"

    DEMO.mkdir(parents=True, exist_ok=True)
    (DEMO / "timesheet_audit_demo.js").write_text(code, encoding="utf-8")

    rules = (ROOT / "testdata" / "rules.json").read_text(encoding="utf-8").strip()
    scenarios = {
        "basic": {
            "label": "基础白班",
            "desc": "两个员工一天的白班：一人满勤，一人迟到 10 分钟。",
            "punches": (ROOT / "testdata" / "basic" / "punches.csv").read_text(encoding="utf-8").strip(),
            "adjust": "",
            "rules": rules,
        },
        "night_shift": {
            "label": "跨午夜夜班",
            "desc": "22:00 上班、次日 06:00 下班，夜班归属到开始日期并打夜班标签。",
            "punches": (ROOT / "testdata" / "night_shift" / "punches.csv").read_text(encoding="utf-8").strip(),
            "adjust": "",
            "rules": rules,
        },
        "restday_ot": {
            "label": "休息日加班（有审批）",
            "desc": "周日上班 4 小时，附一条 240 分钟加班审批凭证，全额计休息日加班。",
            "punches": (ROOT / "testdata" / "restday_ot" / "punches.csv").read_text(encoding="utf-8").strip(),
            "adjust": (ROOT / "testdata" / "restday_ot" / "adjustments.csv").read_text(encoding="utf-8").strip(),
            "rules": rules,
        },
        "exceptions": {
            "label": "异常与补卡",
            "desc": "缺下班卡、孤立下班卡、补卡修复、请假抵扣、未审批加班。",
            "punches": (ROOT / "testdata" / "exceptions" / "punches.csv").read_text(encoding="utf-8").strip(),
            "adjust": (ROOT / "testdata" / "exceptions" / "adjustments.csv").read_text(encoding="utf-8").strip(),
            "rules": rules,
        },
    }
    (DEMO / "scenarios.js").write_text(
        "window.DEMO_SCENARIOS = " + json.dumps(scenarios, ensure_ascii=False, indent=2) + ";\n",
        encoding="utf-8",
    )
    print(f"wrote {DEMO / 'timesheet_audit_demo.js'} ({len(code)} chars)")
    print(f"wrote {DEMO / 'scenarios.js'}")


if __name__ == "__main__":
    main()