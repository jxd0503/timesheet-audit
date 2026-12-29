# Provenance / AI 使用声明

- 项目：`jxd0503/timesheet-audit`
- 许可证：Apache-2.0
- 原创声明：本项目为新写的原创项目，不属于任何已有项目的移植、拆分或重复提交；未复制其他项目的代码。
- AI 使用范围：开发过程中使用 AI 编程助手辅助生成了初始代码框架、测试夹具与文档草稿。所有规则设计、数据结构、边界决策与最终代码均由参赛者审阅、运行验证（`moon test`、`moon check --deny-warn`、黄金场景比对）并负责解释。
- 第三方依赖：仅使用 MoonBit 标准库（`moonbitlang/core`），无第三方求解器或 FFI。
- 第三方声明：浏览器试算脚本 `demo/timesheet_audit_demo.js` 由 MoonBit 工具链生成，包含 `moonbitlang/core` 的编译产物。上游 NOTICE 中的开发者署名（International Digital Economy Academy，https://www.idea.edu.cn/ ）及完整声明已保留在根目录 `NOTICE`、`demo/NOTICE.txt` 和生成脚本的文件头注释中；Demo 页面页脚也展示该署名。
- 参考与灵感：排班类项目（rosterweave、shiftweave 等）仅用于确认选题不撞车；本项目未复用其代码或设计文件。
- 测试数据：`testdata/` 下所有姓名、工号与打卡记录均为虚构示例，不含真实个人信息。