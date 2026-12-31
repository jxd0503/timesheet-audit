# timesheet-audit

A pure-MoonBit engine for auditing attendance timesheets. It reads punch-clock records (CSV) and a declarative rule file (`rules.json`), optionally applies adjustment vouchers (patches, leave, approved overtime), and produces per-day ledgers, an exception list, monthly summaries and a calculation trail that points every figure back to a numbered rule.

It covers **after-the-fact auditing**: how long someone actually worked, how much overtime is payable, what does not add up, and which rule supports each number. It does not do scheduling or payroll/tax.

![timesheet-audit browser demo](docs/assets/demo-screenshot.png)

> Live demo: <https://jxd0503.github.io/timesheet-audit/> | [Demo video (33 s)](docs/assets/timesheet-audit-demo.mp4) | Design notes and trade-offs: [docs/DESIGN.md](docs/DESIGN.md) (Chinese)

## Why

Month-end timesheet calculation gets messy around overnight shifts, unpaid breaks, late-arrival grace, make-up workdays, patch vouchers and unapproved overtime. timesheet-audit keeps the rules explicit, the calculation deterministic and every result traceable.

- Same input always gives the same output, regardless of input order; line endings are `\n` on every platform.
- Every result carries a rule id (`ATT-05`, `OT-01`, ...) and, in `audit.md`, the formula with substituted values.
- No black-box estimates: pure deterministic arithmetic that HR can review.

## Quick start

Requires [MoonBit](https://www.moonbitlang.com/download) (verified with `moonc v1.0.0-rc3+59b6157b9` and `moon 0.1.20261218`, meeting the December hackathon requirement of `moonc >= 1.0.0-rc3`).

```bash
# unit tests
moon test

# basic scenario
moon run cmd/main -- compute \
  --punches testdata/basic/punches.csv \
  --rules testdata/rules.json \
  --out out/basic

# with patch / overtime approval vouchers
moon run cmd/main -- compute \
  --punches testdata/restday_ot/punches.csv \
  --rules testdata/rules.json \
  --adjust testdata/restday_ot/adjustments.csv \
  --out out/restday_ot

# single JSON document instead of the four report files
moon run cmd/main -- compute \
  --punches testdata/basic/punches.csv \
  --rules testdata/rules.json \
  --out out/basic_json --format json

# compare all five golden scenarios
bash scripts/check_golden.sh
```

### Output files

By default the following files are written into the `--out` directory:

| File | Content |
|---|---|
| `daily.csv` | One row per employee per shift date per shift template: scheduled minutes, late/early, normal minutes, workday/restday/holiday overtime, night minutes, missing-punch flag, unapproved overtime |
| `exceptions.csv` | Exceptions with rule ids: missing/orphan/duplicate/unknown punches, late, early leave, unapproved overtime, long continuous work, insufficient rest |
| `summary.csv` | Monthly roll-up per employee |
| `audit.md` | Human-readable calculation trail with per-day formulas and the exception list |

With `--format json` the four files are replaced by a single `result.json`. Its top-level keys are `tool`, `rule_set`, `daily`, `exceptions` and `summaries`; every daily entry embeds that day's `exceptions` and `traces` (rule id and formula). Field names match the CSV columns.

## Browser demo

Live: <https://jxd0503.github.io/timesheet-audit/>

A static single-page demo compiled from the same MoonBit library (`cmd/webdemo`). Pick a built-in scenario (basic day shift / night shift across midnight / rest-day overtime with approval / exceptions and adjustments), edit the CSV and JSON inputs, and run the audit entirely in the browser.

To rebuild it locally:

```bash
python scripts/build_demo.py
# then open demo/index.html in a browser
```

## Input format

### `punches.csv`

```csv
employee_id,name,timestamp,type,device
E001,张三,2026-12-28 08:30,in,gate-1
E001,张三,2026-12-28 17:30,out,gate-1
```

- `type` accepts `in`/`out`, `上班`/`下班`, `签到`/`签退`, `1`/`2`.
- Quoted fields, UTF-8 BOM and CRLF are supported; malformed rows report the 1-based source line.
- Punches are paired per employee in chronological order. Two different shift templates on the same date (for example a day shift and a night shift) are audited as separate daily rows.

### `rules.json`

The file defines named shift templates (`start`, `end` in `HH:MM`, `end <= start` means the shift crosses midnight), break minutes and the break threshold, late/early grace, overtime rounding unit, night window, minimum rest, maximum continuous interval, workweek days, holidays and make-up workdays. Missing fields fall back to defaults; see `testdata/rules.json` for a complete example and `docs/RULES.md` for every rule id.

### `adjustments.csv` (optional)

Columns: `employee_id,date,type,minutes,note`. Types are `patch_in`, `patch_out`, `leave` and `ot_approved`. Leave and approved-overtime vouchers apply to the earliest shift of that employee on that date.

## Rule summary

| Rule id | Meaning |
|---|---|
| `SHIFT-01` | Scheduled minutes = shift span - unpaid break (- leave) |
| `ATT-01`..`ATT-06` | Missing out, orphan out, duplicate punch, unknown punch, late, early leave |
| `WORK-01` | Normal minutes = min(net worked, scheduled) |
| `OT-01` / `OT-02` / `OT-03` | Workday extension / rest-day / statutory-holiday overtime, rounded down and capped by approval |
| `OT-04` | Unapproved overtime is recorded but not paid |
| `NIGHT-01` | Minutes overlapping the night window (tag only, not additive) |
| `REST-01` / `REST-02` | Continuous interval exceeds limit / rest gap below minimum |

## Scope and non-goals

- One employee can have several shift templates on the same date; each becomes its own daily row. Dated leave/overtime approvals apply only to the earliest shift of that date.
- Minutes only: no money conversion, payroll, or tax.
- No approval workflow; adjustments are supplied as vouchers.
- Public holidays and make-up workdays are configured in `rules.json`; no online calendar sync.
- Local clock time only, no timezone conversion.
- A day with an unpatched missing punch produces no `daily.csv` row, only an exception; adding a patch voucher restores the row.

## Repository layout

```
src/model/     domain types (punches, shifts, rules, daily results, summaries)
src/timeutil/  date/clock parsing, ISO weekday, cross-midnight overlap
src/parse/     CSV (quotes, CRLF, BOM) and rules.json parsing
src/pair/      punch-pairing state machine and pairing exceptions
src/compute/   shift assignment, day classification, work/overtime/night rules, monthly roll-up
src/report/    daily.csv / exceptions.csv / summary.csv / audit.md and result.json
cmd/main/      CLI: tsa compute
cmd/webdemo/   browser entry: exports run_json and run_audit_md
demo/          static browser demo generated by scripts/build_demo.py
testdata/      five scenarios with expected golden output
scripts/       check_golden.sh, bench.py, build_demo.py
docs/          design notes, plan, rule reference, benchmark, application and acceptance documents
```

## How it differs from related projects

MoonBit already has scheduling projects (rosterweave, shiftweave, fairshift, neighbor_rota) that answer "who should work when, and how to optimize the roster", and payroll/tax projects such as wagekit. timesheet-audit covers a different step: **given punches that already happened, calculate work and overtime correctly and explain the basis**. Its input is the punch log, not a roster; its core is deterministic calculation, rule traces and adjustment vouchers, with no solver.

## Development and verification

```bash
moon fmt
moon check --deny-warn
moon test
moon test --target wasm-gc   # library packages across backends
bash scripts/check_golden.sh
python scripts/bench.py      # 500 employees x 31 days; results in docs/BENCH.md
```

## License

Apache-2.0, see [LICENSE](LICENSE). The browser demo bundle includes compiled output of MoonBit core; upstream developer attributions and the full NOTICE are in [NOTICE](NOTICE) (also bundled as `demo/NOTICE.txt`). AI-assistance disclosure is in [PROVENANCE.md](PROVENANCE.md); Chinese plan and rule reference are in [docs/PLAN.md](docs/PLAN.md) and [docs/RULES.md](docs/RULES.md).