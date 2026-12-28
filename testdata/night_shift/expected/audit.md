# Timesheet audit trail

- rule set: demo-manufacturing-2026-12
- daily rows: 1
- exceptions: 0
- grace (late / early): 5m / 5m
- overtime rounding unit: 15m
- night window: 22:00-06:00
- min rest: 660m; max continuous: 720m

## Daily calculations

### 2026-12-28 · E003 (王五) · workday · shift night

- scheduled=420m normal=420m late=0m early=0m workday_ot=0m restday_ot=0m holiday_ot=0m night=420m
- `SHIFT-01` shift=night 22:00-06:00 span=480m break=60m leave=0m -> scheduled=420m
- `WORK-01` gross=480m break=-60m (threshold=360m) net=420m cap=420m -> normal=420m
- `NIGHT-01` overlap with 22:00-06:00 -> night=420m (tag, not additive)

## Exceptions

None.

