# Timesheet audit trail

- rule set: demo-manufacturing-2026-12
- daily rows: 3
- exceptions: 2
- grace (late / early): 5m / 5m
- overtime rounding unit: 15m
- night window: 22:00-06:00
- min rest: 660m; max continuous: 720m

## Daily calculations

### 2026-12-28 · E004 (赵六) · workday · shift day

- scheduled=480m normal=480m late=0m early=0m workday_ot=0m restday_ot=0m holiday_ot=0m night=0m
- `SHIFT-01` shift=day 08:30-17:30 span=540m break=60m leave=0m -> scheduled=480m
- `WORK-01` gross=540m break=-60m (threshold=360m) net=480m cap=480m -> normal=480m

### 2026-12-28 · E005 (孙七) · workday · shift day

- scheduled=480m normal=480m late=0m early=0m workday_ot=0m restday_ot=0m holiday_ot=0m night=0m
- `SHIFT-01` shift=day 08:30-17:30 span=540m break=60m leave=0m -> scheduled=480m
- `WORK-01` gross=690m break=-60m (threshold=360m) net=630m cap=480m -> normal=480m
- `OT-01` day_kind=workday raw_ot=150m round_down=15m -> ot=150m approved=0m paid=0m

### 2026-12-28 · E006 (周八) · workday · shift day

- scheduled=480m normal=480m late=0m early=0m workday_ot=0m restday_ot=0m holiday_ot=0m night=0m
- `SHIFT-01` shift=day 08:30-17:30 span=540m break=60m leave=0m -> scheduled=480m
- `WORK-01` gross=540m break=-60m (threshold=360m) net=480m cap=480m -> normal=480m

## Exceptions

| date | employee | code | rule | minutes | message |
|---|---|---|---|---|---|
| 2026-12-28 | E005 | UNAPPROVED_OVERTIME | OT-04 | 150 | 150m overtime has no approval voucher and is not paid |
| 2026-12-28 | E006 | DUPLICATE_PUNCH | ATT-03 | 0 | duplicate in-punch at 08:30; extra record ignored |

