# 规则说明（Rule Reference）

本文件是 `audit.md` 中规则编号的完整定义，便于 HR 复核与争议解释。

## 输入预处理

1. `adjustments.csv` 中 `patch_in` / `patch_out` 转换为虚拟打卡（`minutes` 相对班次日，0 点起算；跨日写 `1440+分钟`）。
2. 所有打卡按（员工、绝对时间、源行号）排序后配对。

## 配对规则

| 编号 | 代码 | 触发条件 | 处理 |
|---|---|---|---|
| ATT-01 | MISSING_OUT | 一天内最后一次上班卡后没有下班卡（或换员工时仍未闭合） | 不产生工作区间，记异常 |
| ATT-02 | ORPHAN_OUT | 下班卡前没有上班卡 | 忽略该卡，记异常 |
| ATT-03 | DUPLICATE_PUNCH | 相邻同向卡（1 分钟内重复，或上次上班未闭合又来上班卡；或下班卡时间不晚于上班卡） | 保留最早上班卡，多余卡忽略并记异常 |
| ATT-04 | UNKNOWN_PUNCH | `type` 为空或无法识别 | 忽略并记异常 |

## 日核算规则

1. **班次归属**：对每段区间取其开始时间，选择班次时段 `[start, end)` 与之距离最近的班次模板（落在时段内距离为 0，否则取到最近端点的距离）；候选班次日为该日、前一日、后一日。距离相同时取候选开始时间更早的班次，仍相同则取 `rules.shifts` 中靠前的模板。同一员工同一天命中两个不同班次时，按（员工，班次日，班次模板）拆成两条日结果。按日期填写的 `leave`、`ot_approved` 只作用于当天最早开始的班次。
2. **日类型**：日期在 `holidays` → `Holiday`；在 `make_up_workdays` → `Workday`；否则星期在 `workweek` → `Workday`；其余 → `Restday`。
3. **应出勤** `SHIFT-01` =（班次结束 − 班次开始）− 午休 − 请假抵扣（不超过班次净时长）。
4. **毛工时** = 该员工该班次日、该班次模板下所有区间时长之和。
5. **午休扣除** `BREAK-01`：`break_minutes > 0` 且毛工时 ≥ `break_threshold_min` 时扣除，否则不扣。
6. **净工时** = max(0, 毛工时 − 午休扣除)。
7. **迟到** `ATT-05`（仅工作日）= max(0, 最早上班 − 应到岗 − `grace_late_min`)。
8. **早退** `ATT-06`（仅工作日）= max(0, 应下班 − 最晚下班 − `grace_early_min`)。
9. **正常工时** `WORK-01`：
   - 工作日：min(净工时, 应出勤)
   - 休息日 / 节假日：0
10. **加班**：原始加班 = `max(0, 净工时 − 应出勤)`（工作日）或净工时（休息日/节假日）；向下取整到 `rounding_min` 得应计加班；只有 `ot_approved` 额度内的部分计薪，分别写入 `workday_ot_minutes` / `restday_ot_minutes` / `holiday_ot_minutes`（`OT-01/02/03`）；超出审批的部分记 `UNAPPROVED_OVERTIME`（`OT-04`）。
11. **夜班** `NIGHT-01`：各区间与每日 `[night_start, night_end)` 窗口（可跨午夜）重叠分钟数之和，封顶为净工时；仅标签统计，不参与相加。
12. **连续超时** `REST-01`：单段区间时长 > `max_continuous_min` 记异常，差值为超出分钟。
13. **休息不足** `REST-02`：同一员工相邻两段区间属于不同日期且间隔 ≥0 且 < `min_rest_min` 时记异常。

## 输出列含义

- `scheduled_minutes`：应出勤（已扣请假）
- `late_minutes` / `early_minutes`：超出宽限的迟到/早退分钟
- `normal_minutes`：正常工时
- `workday_ot_minutes` / `restday_ot_minutes` / `holiday_ot_minutes`：获审批的对应类型加班
- `night_minutes`：夜班分钟标签
- `missing_punch`：该员工该日存在 ATT-01/ATT-02 异常
- `overtime_unapproved_minutes`：未获审批、不计薪的加班分钟

## 输入校验

- `rules.json`：`shifts` 至少一个、班次 `id` 不重复、`default_shift` 必须存在；`rounding_min >= 1`；`grace_late_min`、`grace_early_min`、`min_rest_min`、`max_continuous_min`、`break_threshold_min` 不得为负；`workweek` 至少含一个 1..7 的星期；所有整数字段拒绝小数（不会被静默截断）。
- `punches.csv`：`device`（`设备`）列可省略，省略时设备记为空字符串；时间戳、打卡类型与必填列缺失会报错并带行号。
- `adjustments.csv`：`employee_id`、日期、类型与分钟数均校验，`minutes` 不得为负，空 `employee_id` 会被拒绝。