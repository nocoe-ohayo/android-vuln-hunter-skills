# 使用示例 / Usage examples

装好 Skill 之后，直接跟 Agent 说人话。几个我常用的说法：

## 全量审计

> 审计这个 APK（路径 xxx.apk）。依次用 exported-components、
> deep-link、webview-bridge、cleartext-traffic、hardcoded-secrets
> 五个 Skill。只报有证据的，误报按各 Skill 的排除条件直接排除，
> 最后用 templates/report.md 的骨架汇总，附已排除项。

## 只查一块

> 用 webview-bridge 看这个反编译目录，重点查 URL 来源可控的
> WebView 和 bridge 敏感方法，白名单实现要细看。

## 判定一个疑似发现

> 我在 strings.xml 里扫到一个 LTAI 开头的字符串，用
> hardcoded-secrets 的判定流程帮我看这是不是真泄露，
> 严重程度怎么定。不要实际调用任何接口。

## 预期输出长什么样

Agent 应该给出：攻击面清单 → 逐条发现（证据 + PoC + 影响 +
修复建议）→ 已排除项及理由。如果它开始报 Launcher Activity
是高危、Firebase apiKey 是泄露，说明 Skill 没装上或没被触发，
检查安装路径后重试。
