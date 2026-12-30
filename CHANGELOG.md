# Changelog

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