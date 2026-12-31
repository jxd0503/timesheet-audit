# timesheet-audit（工时账本）

[English README](README.en.md)

用纯 MoonBit 写的**考勤工时核算引擎**：把考勤机导出的打卡流水（CSV）和一份规则文件（JSON）核算成可追溯的逐日工时账、加班账、异常清单和月度汇总，并给出每条数字对应的规则编号与计算式。

> 它解决的是**事后核算**：实际上了多少班、加班该认多少、哪里对不上、依据是哪条规则。
> 它不做**事前排班**（排谁上班、优化班表），也不做工资/个税计算。

![timesheet-audit 浏览器试算 Demo](docs/assets/demo-screenshot.png)

> 在线试算：<https://jxd0503.github.io/timesheet-audit/> ｜ [演示视频（33 秒）](docs/assets/timesheet-audit-demo.mp4) ｜ 设计与取舍见 [docs/DESIGN.md](docs/DESIGN.md)

## 为什么需要它

月末算工时最容易被这些情况绕晕：跨午夜夜班归属哪天、午休扣不扣、迟到 5 分钟宽限、调休上班日、补卡凭证、没有审批单的加班算不算。  
`timesheet-audit` 的答案是：**规则写清楚、计算确定、每条结果可追溯**。

- 同一份输入，输出永远一致（行顺序无关、跨平台 `\n` 换行）
- 每条结果都带规则编号（`ATT-05`、`OT-01`……）与计算式（见 `audit.md`）
- 不做“黑盒 AI 估算”，纯确定性计算，便于 HR 复核与争议处理

## 快速开始

前置：安装 [MoonBit](https://www.moonbitlang.com/download)（本仓库在 `moonc v1.0.0-rc3+59b6157b9`、`moon 0.1.20261218` 上验证，满足 12 月赛 `moonc >= 1.0.0-rc3` 的要求）。

```bash
# 运行单元测试
moon test

# 核算 testdata/basic 场景
moon run cmd/main -- compute \
  --punches testdata/basic/punches.csv \
  --rules testdata/rules.json \
  --out out/basic

# 带补卡/加班审批凭证
moon run cmd/main -- compute \
  --punches testdata/restday_ot/punches.csv \
  --rules testdata/rules.json \
  --adjust testdata/restday_ot/adjustments.csv \
  --out out/restday_ot

# 以单个 JSON 文件输出（适合脚本或其他系统接入）
moon run cmd/main -- compute \
  --punches testdata/basic/punches.csv \
  --rules testdata/rules.json \
  --out out/basic_json --format json

# 全部 5 个场景与黄金输出比对
bash scripts/check_golden.sh
python scripts/bench.py      # 500 人 × 31 天性能基准，见 docs/BENCH.md
```

输出文件（写入 `--out` 目录）：

| 文件 | 内容 |
|---|---|
| `daily.csv` | 每人每班次日：应出勤、迟到、早退、正常工时、工作日/休息日/节假日加班、夜班小时、缺卡标记、未获审批的加班 |
| `exceptions.csv` | 异常清单：缺卡、重复打卡、迟到、早退、未审批加班、超长连续工作、休息不足 |
| `summary.csv` | 月度每人汇总 |
| `audit.md` | 人读版审计轨迹：每天每条规则的代入算式与例外列表 |

加 `--format json` 时不再写上面四个文件，只写一个 `result.json`：顶层是 `tool`、`rule_set`、`daily`、`exceptions`、`summaries`；每条 `daily` 里嵌套当天的 `exceptions` 和 `traces`（规则编号 + 算式），字段与 CSV 一一对应。

## 浏览器试算 Demo

在线版：<https://jxd0503.github.io/timesheet-audit/>

不需要装 MoonBit，也不用起后端：页面里选一个内置场景（基础白班 / 跨午夜夜班 / 休息日加班 / 异常与补卡），或者直接改 `punches.csv`、`adjustments.csv`、`rules.json`，点「开始核算」就能看到日结果、异常、月汇总和规则轨迹。核算由 MoonBit 编译到浏览器端的 `cmd/webdemo` 完成，与 `--format json` 使用同一套库代码。

本地打开方式：

```bash
python scripts/build_demo.py   # 编译 cmd/webdemo 并生成 demo/ 下的静态脚本
# 然后用浏览器打开 demo/index.html
```

## 输入格式

### `punches.csv`

```csv
employee_id,name,timestamp,type,device
E001,张三,2026-12-28 08:30,in,gate-1
E001,张三,2026-12-28 17:30,out,gate-1
```

- `type` 支持 `in/out`、`上班/下班`、`签到/签退`、`1/2`
- 引号字段、UTF-8 BOM、CRLF 换行均可解析；出错时报告源文件行号
- 打卡顺序无关；跨午夜的一进一出会自动配成一条工作区间

### `rules.json`

```json
{
  "name": "demo-manufacturing-2026-12",
  "shifts": [
    { "id": "day",   "name": "白班", "start": "08:30", "end": "17:30", "break_minutes": 60, "break_threshold_min": 360 },
    { "id": "night", "name": "夜班", "start": "22:00", "end": "06:00", "break_minutes": 60, "break_threshold_min": 360 }
  ],
  "default_shift": "day",
  "grace_late_min": 5,
  "grace_early_min": 5,
  "rounding_min": 15,
  "night_start": "22:00",
  "night_end": "06:00",
  "min_rest_min": 660,
  "max_continuous_min": 720,
  "workweek": [1, 2, 3, 4, 5],
  "holidays": ["2026-12-25"],
  "make_up_workdays": ["2026-12-26"]
}
```

| 字段 | 默认值 | 说明 |
|---|---|---|
| `shifts` | 必填 | 班次模板；`end <= start` 视为跨午夜（如 22:00–06:00） |
| `shifts[].break_threshold_min` | 360 | 毛工作时长达到该阈值才扣午休 |
| `default_shift` | 第一个班次 | 保留字段；当前班次按“打卡时间最接近班次开始时间”自动归属（含前一日夜班） |
| `grace_late_min` / `grace_early_min` | 0 | 迟到/早退宽限，仅工作日生效 |
| `rounding_min` | 1 | 加班向下取整单位（分钟） |
| `night_start` / `night_end` | 22:00 / 06:00 | 夜班时段，可跨午夜 |
| `min_rest_min` | 660 | 相邻两个班次日之间的最小休息间隔 |
| `max_continuous_min` | 720 | 单段连续打卡上限 |
| `workweek` | [1..5] | ISO 星期，1=周一 |
| `holidays` | [] | 法定节假日（`YYYY-MM-DD`） |
| `make_up_workdays` | [] | 调休上班日（周末按工作日算） |

### `adjustments.csv`（可选）

```csv
employee_id,date,type,minutes,note
E004,2026-12-28,patch_out,1050,忘打卡，主管确认17:30下班
E001,2026-12-27,ot_approved,240,周日盘库加班已批准
```

- `patch_in` / `patch_out`：`minutes` 为**相对班次日**的分钟数（08:30 = 510；夜班次日 06:00 = 1800）
- `leave` / `ot_approved`：`minutes` 为时长（分钟）

## 规则编号

| 编号 | 含义 |
|---|---|
| `ATT-01` | 缺下班卡（MISSING_OUT） |
| `ATT-02` | 孤立下班卡（ORPHAN_OUT） |
| `ATT-03` | 连续同向重复打卡（DUPLICATE_PUNCH） |
| `ATT-04` | 打卡类型未知（UNKNOWN_PUNCH） |
| `ATT-05` | 迟到（超出宽限） |
| `ATT-06` | 早退（超出宽限） |
| `SHIFT-01` | 应出勤 = 班次跨度 − 午休（− 请假） |
| `WORK-01` | 正常工时 = min(净工时, 应出勤) |
| `OT-01` / `OT-02` / `OT-03` | 工作日延长 / 休息日 / 法定节假日加班（向下取整后，仅在审批额度内计薪） |
| `OT-04` | 未审批加班不计薪并记异常 |
| `NIGHT-01` | 夜班分钟标签（与正常/加班重叠，不可相加） |
| `REST-01` / `REST-02` | 连续工作超限 / 班次间隔休息不足 |

## 边界与非目标（v0.2）

- 同一员工同一天做两个不同班次（如白班 + 夜班）时，按班次拆成两行分别核算；按日期填写的请假、加班审批凭证只作用于当天最早的那个班次
- 只核算**工时分钟**，不折算金额、不算个税、不生成工资条
- 不包含审批流；补卡/请假/加班审批以 `adjustments.csv` 凭证为准
- 法定节假日与调休上班日由规则文件显式配置，不自动联网更新
- 时间均为考勤机本地时间，不做时区换算
- 缺卡且未补卡的一天不会产生 `daily.csv` 行，只出现在 `exceptions.csv`；补卡后正常出账

## 仓库结构

```
src/model/     领域类型（打卡、班次、规则、日结果、月汇总）
src/timeutil/  日期/时钟解析、星期、跨午夜重叠计算
src/parse/     CSV（引号、CRLF、BOM）与 rules.json 解析
src/pair/      打卡配对状态机与配对异常
src/compute/   班次归属、日类型判定、工时/加班/夜班/异常、月汇总
src/report/    daily.csv / exceptions.csv / summary.csv / audit.md
cmd/main/      CLI：tsa compute
cmd/webdemo/   浏览器试算入口：导出 run_json / run_audit_md
demo/          静态试算页面（由 scripts/build_demo.py 生成）
testdata/      5 个场景及 expected/ 黄金输出
scripts/       check_golden.sh 黄金比对、bench.py 性能基准、build_demo.py 打包 Demo
docs/          设计说明（DESIGN.md）、规则说明、性能数据、验收对照表（ACCEPTANCE.md）、验收提交文案（ACCEPTANCE_SUBMISSION.md）
```

## 与同类项目的差异

MoonBit 生态里已有若干**排班**项目（rosterweave、shiftweave 等），它们回答“未来排谁上班、怎么优化”。  
`timesheet-audit` 回答的是另一段流程：**已经打了卡，怎么把工时和加班算清、算对、说得清依据**。输入是考勤机流水而不是排班表，核心是确定性核算 + 规则追溯 + 异常凭证闭环，不含求解器。

## 开发与验证

```bash
moon fmt
moon check --deny-warn
moon test
moon test --target wasm-gc   # 库包跨后端编译验证
bash scripts/check_golden.sh
python scripts/bench.py      # 500 人 × 31 天性能基准，见 docs/BENCH.md
```

## 许可证

Apache-2.0，见 [LICENSE](LICENSE)。浏览器 Demo 脚本包含 MoonBit core 的编译产物，上游开发者署名与完整 NOTICE 见 [NOTICE](NOTICE)（Demo 目录内同时提供 `demo/NOTICE.txt`）。AI 辅助使用说明见 [PROVENANCE.md](PROVENANCE.md)，项目方案与当前状态见 [docs/PLAN.md](docs/PLAN.md)。