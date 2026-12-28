# Timesheet audit trail

- rule set: demo-manufacturing-2026-12
- daily rows: 2
- exceptions: 1
- grace (late / early): 5m / 5m
- overtime rounding unit: 15m
- night window: 22:00-06:00
- min rest: 660m; max continuous: 720m

## Daily calculations

### 2026-12-28 · E001 (张三) · workday · shift day

- scheduled=480m normal=480m late=0m early=0m workday_ot=0m restday_ot=0m holiday_ot=0m night=0m
- `SHIFT-01` shift=day 08:30-17:30 span=540m break=60m leave=0m -> scheduled=480m
- `WORK-01` gross=540m break=-60m (threshold=360m) net=480m cap=480m -> normal=480m

### 2026-12-28 · E002 (李四) · workday · shift day

- scheduled=480m normal=465m late=5m early=0m workday_ot=0m restday_ot=0m holiday_ot=0m night=0m
- `SHIFT-01` shift=day 08:30-17:30 span=540m break=60m leave=0m -> scheduled=480m
- `ATT-05` first_in=08:40 scheduled_start=08:30 grace=5m -> late=5m
- `WORK-01` gross=525m break=-60m (threshold=360m) net=465m cap=480m -> normal=465m

## Exceptions

| date | employee | code | rule | minutes | message |
|---|---|---|---|---|---|
| 2026-12-28 | E002 | LATE | ATT-05 | 5 | arrived 5m late beyond grace 5m |

