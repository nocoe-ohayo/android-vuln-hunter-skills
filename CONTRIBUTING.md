# Contributing / 参与贡献

这个仓库最值钱的不是 Skill 数量，是每条踩坑和误报排除背后的
真实经验。所以最欢迎的 PR 是这三类：

1. **新的坑**：你审计时被误报坑过、或差点漏掉的真漏洞，
   写进对应 Skill 的 Pitfalls 一节。一句话讲清坑在哪、怎么识别。
2. **修正排除条件**：某条误报排除写错了/过时了（比如 Android
   新版本改了默认行为），带上依据来改。
3. **新的 Skill**：文件存储、加密误用、组件间通信……按现有
   5 个的结构写：触发条件 → 流程 → 踩坑 → 误报排除 →
   证据要求 → 严重程度 → 报告模板。没有踩坑和排除条件的
   Skill 不收，那只是提示词。

写的时候请保持人话：具体、带例子、说明理由。不要写
"应确保安全性"这种正确的废话。

The most valuable contributions are real pitfalls and corrected
false-positive exclusions. New skills must follow the existing
structure — a skill without pitfalls and exclusions is just a prompt,
and we don't merge those.
