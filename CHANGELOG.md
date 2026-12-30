# Changelog

## 0.2.2 — 2026-12-30

### Changed

- `audit()` buckets leave and approved-overtime vouchers by (employee, shift date) once instead of scanning all adjustments per daily row.
- `summarize()` aggregates daily rows and exception counts in one pass with a Map index, keeping first-appearance employee order and name override semantics.
- Shift tie-breaking is explicit: nearest scheduled window, then earlier candidate start, then the earlier template in `rules.shifts`; documented in `docs/RULES.md`.
- `docs/BENCH.md` now records 500 × 31 and 2000 × 31 scaling runs after the linearization.

### Fixed

- `rules.json` rejects fractional values in integer fields instead of silently truncating, duplicate shift ids, negative grace/rest/continuous/break-threshold settings, and an empty `workweek`.
- `punches.csv` treats the `device` column as truly optional (empty string when omitted).
- `adjustments.csv` rejects rows with an empty `employee_id`.

### Added

- Unit tests for tie-breaking, input-order invariance, monthly summary aggregation invariants, optional device column, empty adjustment employee id, and rule validation.
- Golden scenario `testdata/mixed`: night shift, leave, multiple shifts on one day, partial overtime approval, holiday/restday overtime and a missing punch in one case.

### Validation

- `moon check --deny-warn` passes; `moon test --target all` passes 41 tests on native, wasm, wasm-gc and js; all five golden scenarios match expected outputs.

## 0.2.1 — 2026-12-30

### Fixed

- Preserve the upstream NOTICE attribution for the compiled MoonBit core code bundled in `demo/timesheet_audit_demo.js`: added root `NOTICE`, bundled `demo/NOTICE.txt`, a header comment in the generated JS, a visible attribution in the demo footer, and references in both READMEs.

### Validation

- `moon check --deny-warn` passes; `moon test --target all` passes 32 tests on native, wasm, wasm-gc and js; the demo loads and runs the four scenarios; GitHub Actions passes and GitHub Pages deploys the updated demo.

## 0.2.0 — 2026-12-28

### Added

- Split one employee's same-day work across different shift templates into separate daily rows (for example day shift + night shift). Shift assignment now measures distance to the scheduled window `[start, end)` instead of the start time alone, so overtime right after a day shift stays with that day shift.
- Leave and approved-overtime vouchers dated on a multi-shift day apply to the earliest shift of that day only.
- `--format json` on the CLI writes a single `result.json` (daily rows with nested exceptions and traces, top-level exceptions and monthly summaries).
- `scripts/bench.py`: deterministic synthetic benchmark (500 employees x 31 days) with measured results in `docs/BENCH.md`.
- `README.en.md`: English documentation.
- Static browser demo (`cmd/webdemo/`, `demo/`, `scripts/build_demo.py`): runs the same MoonBit library in the browser with four built-in scenarios and editable CSV/JSON inputs.
- `docs/ACCEPTANCE.md`: one-page acceptance checklist mapped to the hackathon requirements.

### Changed

- Daily lookups for the earliest shift and missing-punch days are indexed in maps instead of rescanning all rows.
- Rule 1 in `docs/RULES.md` updated to describe window-based shift assignment and multi-shift splitting.

### Validation

- 32 unit tests pass; the four golden scenarios (`basic`, `night_shift`, `restday_ot`, `exceptions`) remain byte-identical.

## 0.1.0 — 2026-12-28

- Initial release: CSV and rules.json parsing, punch pairing, shift assignment, workday/restday/holiday classification, work and overtime rules, night/rest/continuous-work checks, adjustment vouchers, CSV/Markdown reports, CLI and golden tests.