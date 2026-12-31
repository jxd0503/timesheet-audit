# 12 月赛验收提交文案

> 用途：验收问卷 / 表单开放后直接复制填写。所有数字与仓库 `v0.2.2` 一致。

## 基本信息

- **姓名**：姜鑫道
- **GitHub ID**：jxd0503
- **项目名称**：timesheet-audit（工时账本）
- **项目方向**：通用性说明：面向 HR、财务和考勤系统开发者的可解释工时核算引擎。它不绑定某个企业或排版格式，任何能导出“打卡流水 CSV + 规则 JSON”的组织都可以复用；也可作为 MoonBit 库嵌入考勤、薪资前置核算、审计工具或 Web 应用。
- **项目性质**：原创项目，非移植项目
- **开源许可证**：Apache-2.0
- **GitHub 仓库**：https://github.com/jxd0503/timesheet-audit
- **版本**：v0.2.2（https://github.com/jxd0503/timesheet-audit/releases/tag/v0.2.2）
- **mooncakes**：https://mooncakes.io/docs/jxd0503/timesheet-audit@0.2.2
- **在线 Demo**：https://jxd0503.github.io/timesheet-audit/

## 一句话简介

纯 MoonBit 编写的可解释考勤工时核算引擎：输入打卡流水、规则文件和审批凭证，输出逐日工时账、加班账、异常清单与带规则编号的追溯报告。

## 项目简介（约 200 字）

timesheet-audit 解决“考勤数据算得清、算得可复现、算完能解释”的问题。它读取打卡 CSV、rules.json 和可选的补卡/请假/加班审批凭证，完成跨午夜配对、班次归属、迟到早退、休息日与节假日分类、加班取整与审批额度、夜班标签、连续工作与休息不足检查，最终生成 daily.csv、exceptions.csv、summary.csv、audit.md 以及单文件 JSON。每条结果都带规则编号和代入算式，出现争议时能逐项回溯。项目同时提供 CLI、MoonBit 库、mooncakes 包和无需后端的浏览器试算 Demo。

## 核心功能与完成情况

- **打卡配对**：支持跨午夜、重复打卡、缺卡、孤立卡、未知类型，并给出 `ATT-01` 至 `ATT-04` 异常。
- **规则核算**：支持多班次模板与同日多班次拆分、迟到早退宽限、午休阈值扣除、工作日/休息日/节假日/调休日分类、加班向下取整与审批额度、夜班分钟标签、连续工作超时与休息不足检查。
- **凭证闭环**：`adjustments.csv` 支持补卡、请假、加班审批；按日期填写的凭证只作用于当天最早班次，避免重复计算。
- **可追溯输出**：CSV/Markdown 报告与 `--format json` 单文件输出；每条日结果保留规则编号与代入算式。
- **输入校验**：拒绝小数截断、重复班次 id、负数参数、空 `workweek`、空员工编号等问题，并给出带行号的错误信息。
- **工程交付**：纯 MoonBit 实现，CLI + 库 + 浏览器 Demo；CI 覆盖三平台检查、格式与多后端测试；发布到 mooncakes。

## 验证结果

- `moon check --deny-warn` 通过。
- `moon test --target all`：native、wasm、wasm-gc、js 四个后端均 41 项测试通过。
- 5 个黄金场景（basic、night_shift、restday_ot、exceptions、mixed）在本地与 Ubuntu CI 逐字节比对通过。
- 性能基准：500 人 × 31 天平均 0.672 s；2000 人 × 31 天平均 2.551 s（2026-12-30，Windows 11，release 构建，数据见 docs/BENCH.md）。
- 浏览器 Demo 提供 5 个内置场景，可现场切换并查看日结果、异常、月汇总和规则轨迹。

## 验收材料位置

- README（中文/英文）：项目目标、安装、用法、输入输出格式与示例命令
- `docs/ACCEPTANCE.md`：9 条验收要求逐项对照与本地复核命令
- `docs/RULES.md`：规则编号与输入校验说明
- `docs/DESIGN.md`：设计取舍与边界
- `docs/BENCH.md`：性能基准数据
- `testdata/`：5 个可复现场景及 expected 黄金输出
- `docs/assets/demo-screenshot.png`：浏览器 Demo 截图
- `docs/assets/timesheet-audit-demo.mp4`：演示视频

## 验收表可能出现的短问题

**项目解决了什么真实需求？**

考勤台账经常卡在两个地方：一是规则散落在 Excel 公式和人工判断里，换个人算结果就可能不同；二是员工对迟到、加班、补卡有疑问时，很难说明某条结果是怎么来的。这个项目把规则写成 JSON，把审批凭证写成 CSV，核算后为每一天、每一类工时附上规则编号和计算过程，HR 能复核，开发者也能把同一套逻辑嵌入自己的系统。

**为什么用 MoonBit？**

核算引擎是纯计算、强规则约束的场景，适合用 MoonBit 这类静态类型语言实现，并能同时编译到 native 和浏览器。项目全部业务逻辑都在 MoonBit 中完成，没有 Python/JS 运行时依赖；浏览器 Demo 也是把同一份 MoonBit 库编译成 JS 后直接运行，保证 CLI 和网页结果一致。

**有哪些明确不做的内容？**

不做工资和个税计算、不做审批流、不联网拉取考勤机、不自动同步法定节假日、不做时区换算，也不做排班求解。这些边界让项目专注于“事后可解释核算”，避免和已有排班库或薪资库功能重叠。
