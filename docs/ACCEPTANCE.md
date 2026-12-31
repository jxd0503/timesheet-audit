# 验收对照表（v0.2.2）

本文件把 2026 年 12 月 MoonBit 线上开源黑客松的验收要求逐条对应到仓库里的实际文件与可复现命令，方便初审和验收时快速核对。

- 仓库：<https://github.com/jxd0503/timesheet-audit>
- 版本：`v0.2.2`（mooncakes：<https://mooncakes.io/docs/jxd0503/timesheet-audit@0.2.2>）
- 浏览器试算 Demo：<https://jxd0503.github.io/timesheet-audit/>（源码在 `demo/`，由 `scripts/build_demo.py` 生成）
- 演示视频：`docs/assets/timesheet-audit-demo.mp4`（33 秒，含 5 个场景切换、异常 / 月汇总 / 规则轨迹与重新核算）
- 验收提交文案：`docs/ACCEPTANCE_SUBMISSION.md`
- 核对日期：2026-12-31

## 一、阶段三验收要求（9 条）

| # | 官方要求 | 状态 | 仓库中的对应位置 / 复现方式 |
|---|---|---|---|
| 1 | MoonBit 为主要实现语言，`moonc` 版本不低于 1.0.0-rc3 | 满足 | 全部业务逻辑、CLI、浏览器试算入口均为 MoonBit（`src/` 6 个包、`cmd/main/`、`cmd/webdemo/`，无第三方运行时依赖，见 `moon.mod`）。本地验证工具链为 `moonc v1.0.0-rc3+59b6157b9`、`moon 0.1.20261218`，CI 每次运行 `moon version --all` 记录实际版本。Python 仅用于性能压测脚本和 Demo 静态资源打包，不参与核算。 |
| 2 | GitHub 仓库公开可访问，提交记录清晰 | 满足 | 公开仓库 <https://github.com/jxd0503/timesheet-audit>，`main` 分支。功能按单一主题分提交（同日多班次、JSON 输出、性能优化、英文 README、0.2.0/0.2.1 发布、Demo、验收文档），没有空提交或拆碎提交；`git log --oneline` 可直接查看。 |
| 3 | 源码结构清晰，能完成核心功能 | 满足 | 按职责分层：`src/model`（领域类型）、`src/timeutil`（日期与跨午夜）、`src/parse`（CSV / rules.json）、`src/pair`（打卡配对）、`src/compute`（工时 / 加班 / 夜班 / 异常 / 月汇总）、`src/report`（CSV / Markdown / JSON 输出）、`cmd/main`（CLI）。结构说明见 README「仓库结构」。 |
| 4 | README 说明目标、安装、使用方法和示例，且可复现 | 满足 | 中文 `README.md`、英文 `README.en.md`：包含目标与非目标、MoonBit 安装、`moon run cmd/main -- compute ...` 完整命令、输入格式、4 个输出文件说明、规则编号表和示例数据位置（`testdata/`）。所有命令可原样复制运行。 |
| 5 | CI 覆盖检查、构建、测试 | 满足 | `.github/workflows/stable_check.yml` 在 `ubuntu-latest`、`macos-latest`、`windows-latest` 三平台执行 `moon build --target all`（构建）、`moon check --deny-warn`（检查）、`moon fmt` 差异检查、`moon test --target all`、`moon test --target all --release`（测试），Ubuntu 额外跑 5 个黄金场景。 |
| 6 | 至少一个可运行示例 / 最小样例 | 满足 | `testdata/basic/` 为最小样例（2 人 1 天），另外还有 `night_shift`（跨午夜）、`restday_ot`（休息日加班凭证）、`exceptions`（缺卡 / 重复打卡 / 请假 / 未审批加班）、`mixed`（夜班、请假、同日多班次、部分加班审批、节假日/休息日加班、缺卡组合）共 5 个场景；每个场景都带 `expected/` 黄金输出。`python scripts/build_demo.py` 会把 5 个场景打包进 `demo/`，在浏览器里直接试算。 |
| 7 | 完整测试覆盖核心路径 | 满足 | 单元测试分布在各包 `*_test.mbt`（`timeutil`、`parse`、`pair`、`compute`、`report`），`moon test --target all` 在 native、wasm、wasm-gc 和 js 后端均通过 41 项测试；`scripts/check_golden.sh` 对 5 个场景的 `daily.csv`、`exceptions.csv`、`summary.csv`、`audit.md` 逐字节比对；`scripts/bench.py` 覆盖 500 人和 2000 人 × 31 天的性能路径（数据见 `docs/BENCH.md`）。 |
| 8 | 发布到 mooncakes.io | 满足 | 模块 `jxd0503/timesheet-audit@0.2.2` 已发布（2026-12-30），页面 <https://mooncakes.io/docs/jxd0503/timesheet-audit@0.2.2> 返回 200；`moon view jxd0503/timesheet-audit` 可查到版本、许可证与仓库地址。 |
| 9 | 采用 OSI 认可的许可证 | 满足 | Apache License 2.0，全文见 `LICENSE`；`moon.mod` 中 `license = "Apache-2.0"`；README 与 mooncakes 页面均标注。浏览器 Demo 脚本包含 MoonBit core 编译产物，上游开发者署名与完整 NOTICE 保留在根目录 `NOTICE`、`demo/NOTICE.txt`、生成脚本文件头与页面页脚。 |

## 二、本地一键复核

```bash
# 0. 确认工具链（moonc 不低于 1.0.0-rc3）
moon version --all

# 1. 构建（与 CI 一致）
moon build --target all

# 2. 静态检查（零告警）
moon check --deny-warn

# 3. 格式检查
moon fmt && git diff --exit-code

# 4. 单元测试（native）
moon test

# 5. 库包跨后端测试
moon test --target wasm-gc

# 6. 5 个场景与黄金输出逐字节比对
bash scripts/check_golden.sh

# 7. 重新生成浏览器试算 Demo，然后打开 demo/index.html
python scripts/build_demo.py
```

## 三、补充说明

- **原创性**：`PROVENANCE.md` 记录了设计来源与 AI 辅助使用边界；项目为原创，不属于移植项目，未复制其他开源项目的代码。
- **规则可追溯**：每条日结果在 `audit.md` 和 `--format json` 的 `traces` 中带规则编号与代入算式（如 `ATT-05`、`SHIFT-01`、`OT-04`），异常通过 `adjustments.csv` 凭证闭环。
- **边界**：只核算工时分钟，不计算工资金额、个税，不做排班；详见 README「边界与非目标」。