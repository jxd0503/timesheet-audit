# timesheet-audit 项目方案与当前状态

> MoonBit 线上开源黑客松 · 2026-12 月度赛

> 当前版本：`v0.2.2`（2026-12-30）

## 1. 一句话定位

纯 MoonBit 的考勤工时核算 CLI + 库：输入打卡流水、规则文件和可选审批凭证，输出逐日工时账、加班账、异常清单与可追溯的规则报告。

## 2. 为什么不是“排班”项目

参赛前在 mooncakes.io 检索发现已有多个排班项目：

- `SUIKKKA/shiftweave`：可解释排班 + 最小变更修复
- `zhou506403/rosterweave` / `fairshift`：公平排班优化
- `zjk9993/neighbor_rota`：社区照护排班
- `cn-xjr/moonplan`、`mjfmjf879/moonbit_constraint`：通用约束求解

因此本项目主动转向**事后核算**，与上述项目零功能重叠：不排班、不求解、不做工资金额（生态已有 `wagekit` 做薪资税）。`考勤` / `attendance` 在 mooncakes 检索为 0 结果。

## 3. 范围

做：打卡配对（跨午夜/重复/缺卡）、午休扣除、迟到早退宽限、工作日/休息日/节假日/调休日分类、加班取整与审批额度、夜班标签、连续超时与休息不足、补卡/请假/加班凭证、规则校验、CSV/Markdown/JSON 输出。

不做：工资个税、审批流、联网拉取考勤机、法定节假日自动更新、时区换算。

## 4. 模块

| 包 | 职责 |
|---|---|
| `src/model` | 领域类型 |
| `src/timeutil` | 日期/时钟解析、星期、夜班窗口重叠 |
| `src/parse` | CSV（引号/CRLF/BOM/行号报错）、`rules.json` 校验、`adjustments.csv` 校验 |
| `src/pair` | 打卡配对状态机与 `ATT-01..04` 异常 |
| `src/compute` | 班次归属、日类型、工时/加班/夜班/异常、月汇总 |
| `src/report` | CSV、Markdown 与 JSON 输出 |
| `cmd/main` | `tsa compute` CLI（`--format csv|json`） |
| `cmd/webdemo` | 浏览器试算导出接口（`run_json` / `run_audit_md`） |

## 5. 关键规则

- 班次归属：每段配对区间归到开始时间距离最近的班次模板与班次日（允许前一日夜班）；距离打平时取更早的候选开始时间，再取 `rules.shifts` 中靠前的模板
- 日类型：`holidays` → 节假日；`make_up_workdays` → 工作日；否则按 `workweek` 星期判定
- 净工时 = 毛工时 − 午休（毛工时 ≥ `break_threshold_min` 才扣）
- 工作日：正常 = min(净工时, 应出勤)；超出部分为延长加班；休息日/节假日全部为对应加班
- 加班先向下取整到 `rounding_min`，再与 `ot_approved` 额度取小；未获审批部分不计薪并记 `UNAPPROVED_OVERTIME`
- 迟到/早退只看工作日并扣宽限；休息日/节假日出勤不计迟到早退
- 夜班分钟 = 各区间与夜班窗口重叠之和（封顶净工时），仅作标签不可与正常/加班相加
- 休息不足：相邻两段同员工区间若属于不同日期且间隔 < `min_rest_min` 记 `REST-02`
- 同一员工同一天命中两个不同班次模板时拆成多行；按日期填写的请假与加班审批只作用于当天最早班次

规则编号与代入算式见 `docs/RULES.md`，设计取舍见 `docs/DESIGN.md`。

## 6. 当前验证状态

| 层 | 内容 | 状态 |
|---|---|---|
| 单元测试 | `timeutil`、`parse`、`pair`、`compute`、`report` 各包；含输入校验、班次打平、行序无关与月汇总不变量 | native / wasm / wasm-gc / js 均 41 项通过 |
| 黄金场景 | `basic`、`night_shift`、`restday_ot`、`exceptions`、`mixed` 四份输出逐字节比对 | 本地与 Ubuntu CI 通过 |
| 性能基准 | 500 人 × 31 天平均 0.672 s；2000 人 × 31 天平均 2.551 s | 见 `docs/BENCH.md` |
| 持续集成 | Ubuntu / macOS / Windows：`moon check --deny-warn`、格式、测试、release 测试；Ubuntu 额外跑黄金场景 | 通过 |
| 发布 | mooncakes `jxd0503/timesheet-audit@0.2.2`，GitHub Release `v0.2.2`，在线 Demo 已部署 | 已完成 |

## 7. 当前进度

2026-12-30 已完成：

- 核心引擎、CLI、库 API、JSON 输出与浏览器 Demo；
- 输入校验补强、性能线性化、组合黄金场景与不变量测试；
- `NOTICE` 与浏览器 Demo 上游开发者署名修复；
- `v0.2.1`、`v0.2.2` 发布及配套文档、截图与设计说明。

接下来只做验收相关事宜：

1. 关注赛事群 / 组委会邮件 / 赛事小助手通知，确认 12 月赛验收表入口与截止时间；
2. 用 `docs/ACCEPTANCE_SUBMISSION.md` 中的文案提交验收；
3. 提交后保持仓库现状，等待验收结果与季度评选通知；除修复明确的验收问题外不再扩大功能范围。

## 8. 验收材料对照

| 官方要求 | 对应材料 |
|---|---|
| MoonBit 为主 | 全部业务逻辑、CLI 与浏览器入口均为纯 MoonBit，无第三方运行时依赖 |
| 公开仓库 + 连续提交 | GitHub 公开仓库，按主题提交，记录可追溯 |
| README + 可运行示例 + 测试 | 中英文 README、41 项测试、5 个黄金场景、在线 Demo |
| 实质性新增 | 全新原创项目，非移植 |
| 开源合规 | Apache-2.0 + `PROVENANCE.md` + `NOTICE` |
| 可解释 | 每条结果带规则编号与代入算式（`audit.md` / JSON `traces`） |

详细对照与复现命令见 `docs/ACCEPTANCE.md`。
