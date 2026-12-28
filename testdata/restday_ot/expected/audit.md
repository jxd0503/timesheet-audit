# Timesheet audit trail

- rule set: demo-manufacturing-2026-12
- daily rows: 1
- exceptions: 0
- grace (late / early): 5m / 5m
- overtime rounding unit: 15m
- night window: 22:00-06:00
- min rest: 660m; max continuous: 720m

## Daily calculations

### 2026-12-27 · E001 (张三) · restday · shift day

- scheduled=480m normal=0m late=0m early=0m workday_ot=0m restday_ot=240m holiday_ot=0m night=0m
- `SHIFT-01` shift=day 08:30-17:30 span=540m break=0m leave=0m -> scheduled=480m
- `WORK-01` gross=240m break=-0m (threshold=360m) net=240m cap=480m -> normal=0m
- `OT-02` day_kind=restday raw_ot=240m round_down=15m -> ot=240m approved=240m paid=240m

## Exceptions

None.

