# Timesheet audit trail

- rule set: demo-manufacturing-2026-12
- daily rows: 4
- exceptions: 3
- grace (late / early): 5m / 5m
- overtime rounding unit: 15m
- night window: 22:00-06:00
- min rest: 660m; max continuous: 720m

## Daily calculations

### 2026-12-25 · E102 (组合场景) · holiday · shift day

- scheduled=480m normal=0m late=0m early=0m workday_ot=0m restday_ot=0m holiday_ot=180m night=0m
- `SHIFT-01` shift=day 08:30-17:30 span=540m break=0m leave=0m -> scheduled=480m
- `WORK-01` gross=180m break=-0m (threshold=360m) net=180m cap=480m -> normal=0m
- `OT-03` day_kind=holiday raw_ot=180m round_down=15m -> ot=180m approved=180m paid=180m

### 2026-12-27 · E102 (组合场景) · restday · shift day

- scheduled=480m normal=0m late=0m early=0m workday_ot=0m restday_ot=0m holiday_ot=0m night=0m
- `SHIFT-01` shift=day 08:30-17:30 span=540m break=0m leave=0m -> scheduled=480m
- `WORK-01` gross=240m break=-0m (threshold=360m) net=240m cap=480m -> normal=0m
- `OT-02` day_kind=restday raw_ot=240m round_down=15m -> ot=240m approved=0m paid=0m

### 2026-12-28 · E101 (组合场景) · workday · shift day

- scheduled=420m normal=420m late=0m early=0m workday_ot=60m restday_ot=0m holiday_ot=0m night=0m
- `SHIFT-01` shift=day 08:30-17:30 span=540m break=60m leave=60m -> scheduled=420m
- `WORK-01` gross=600m break=-60m (threshold=360m) net=540m cap=420m -> normal=420m
- `OT-01` day_kind=workday raw_ot=120m round_down=15m -> ot=120m approved=60m paid=60m

### 2026-12-28 · E101 (组合场景) · workday · shift night

- scheduled=420m normal=420m late=0m early=0m workday_ot=0m restday_ot=0m holiday_ot=0m night=420m
- `SHIFT-01` shift=night 22:00-06:00 span=480m break=60m leave=0m -> scheduled=420m
- `WORK-01` gross=480m break=-60m (threshold=360m) net=420m cap=420m -> normal=420m
- `NIGHT-01` overlap with 22:00-06:00 -> night=420m (tag, not additive)

## Exceptions

| date | employee | code | rule | minutes | message |
|---|---|---|---|---|---|
| 2026-12-27 | E102 | UNAPPROVED_OVERTIME | OT-04 | 240 | 240m overtime has no approval voucher and is not paid |
| 2026-12-28 | E101 | UNAPPROVED_OVERTIME | OT-04 | 60 | 60m overtime has no approval voucher and is not paid |
| 2026-12-29 | E103 | MISSING_OUT | ATT-01 | 0 | missing out-punch after 08:30 in-punch; pair not closed |

