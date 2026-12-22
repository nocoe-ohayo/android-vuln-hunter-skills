# 通用报告模板 / Shared report template

22 个专科 Skill 各有自己的模板，这个是 android-audit 全量审计时汇总用的骨架。
单个发现的写法以对应 Skill 的模板为准。

```markdown
# [App 名] Android 安全审计报告

- **Package**: com.example.app
- **Version**: 1.2.3 (versionCode 123)
- **targetSdk / minSdk**: 34 / 24
- **审计范围**: 见覆盖矩阵（22 个专科逐个标已查/不适用/未查）
- **授权范围**: [自己的 App / 赏金计划名+范围]，测试账号，无状态变更 PoC
- **方法**: 静态分析 + 本地验证（自己的设备/模拟器），未触碰生产服务
- **验证身份**: 普通 App / adb shell（shell 结果不等于普通 App 可利用）
- **断言口径**: 没实测的发现标注「疑似/待验证」，不预设结论

## 攻击面概览
- 导出组件: X 个（其中 Y 个处理外部输入）
- Deep Link 入口: X 个 scheme/host
- WebView: X 处（Y 处 URL 来源可控）
- 第三方 SDK: （可用 cn-sdk-atlas 扫描结果贴表）

## 覆盖矩阵
| Skill | 状态 | 说明 |
|---|---|---|
| exported-components | 已查 | ... |
| native-so | 不适用/未查 | 理由 |

## 发现汇总
| # | 标题 | Severity | 主报 Skill | 状态 |
|---|---|---|---|---|
| F-001 | ... | High | exported-components | confirmed |

## 发现详情
（逐条按对应 Skill 的报告模板写：证据、PoC、影响、修复建议）

## 已排除项
审计过但判定为误报/无风险的点，列出来并写一句理由。
这一节是给审核员看的：证明你查过，不是漏了。

## 修复优先级建议
先修能被远程触发的，再修需要本地 App 配合的，最后处理配置类问题。
```
