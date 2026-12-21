---
name: deep-link
description: Audit Android deep links and App Links in an APK or decompiled source. Use when asked to check deep link hijacking, unverified App Links, parameter injection via URI, or remote entry points into the app. Traces every URI parameter to its sink.
---

# Deep Link Audit / Deep Link 审计

Deep link 是 App 对外开的远程入口：一条链接就能从浏览器、短信、
别的 App 跳进来。参数没校验的 deep link，等于把内部功能挂在
公网上。审计的核心就一句：**每个 URI 参数，最后流到了哪？**

A deep link is a remote entry point. The whole audit is one question:
**where does each URI parameter end up?**

## When to use / 触发条件

- 审计 deep link / App Links / URL scheme
- 怀疑链接劫持、参数注入、通过链接打开内部页面或 WebView
- 和 webview-bridge 联动：deep link 打开 WebView 是经典组合拳

## Workflow / 审计流程

1. **枚举所有入口。** manifest 里找 `VIEW` + `BROWSABLE` 的
   intent-filter，记录 scheme、host、pathPattern。分清三类：
   - 自定义 scheme（`myapp://`）：任何 App 都能注册抢占，劫持风险天生存在
   - App Links（`https://` + `autoVerify=true`）：看 assetlinks.json
     验证是否真的配好，配错了就退化成普通 deep link
   - 普通 https deep link（无 autoVerify）：用户会看到选择器，
     但仍可被钓鱼页面触发
2. **逐个参数追数据流。** `getData()` / `getQueryParameter()` 拿到的
   每个参数，追到 sink：
   - 进 WebView 的 URL → 联动 webview-bridge，按高危处理
   - 进文件路径 → 目录穿越
   - 进 SQL / 查询 → 注入
   - 作为跳转目标（打开任意 Activity / 外部链接）→ 开放重定向、
     内部页面绕过登录直达
   - 触发动作（支付、加好友、改设置、下载）→ CSRF 式攻击，
     看有没有二次确认
3. **查校验。** 参数有没有白名单、签名、登录态检查？
   敏感页面（钱包、设置、个人资料）能不能未登录直达？
   跳转类参数有没有限制目标域名/组件？
4. **查 App Links 验证。** autoVerify 的域名，assetlinks.json
   是否存在、包名和指纹对不对。验证失败的 App Links 和普通
   deep link 没区别，报告里要写清。
5. **验证。** adb 直接打：
   `adb shell am start -a android.intent.action.VIEW -d "myapp://host/path?param=value"`
   能触发的都触发一遍，截图或录屏留证。

## Pitfalls / 踩坑记录

- **自定义 scheme 被抢注是设计问题，不是实现漏洞。** 报的时候
  分清：scheme 劫持本身很多厂商不收，但"劫持后能拿到回调里的
  token"就收。OAuth 回调走自定义 scheme 的，重点看回调参数
  里有没有 code/token 能被抢注 App 截走。
- **pathPattern 的匹配比想象中松。** `.*` 写法的 path 等于全放行；
  还有人把敏感路径和公开路径写在同一个 intent-filter 里，
  以为分开了，其实没有。
- **参数二次解析。** 参数先 URL decode 一次、业务层又 decode 一次，
  双重编码就能绕过校验（`%252e%252e%252f`）。看到校验别急着放行，
  数一下 decode 了几次。
- **Fragment 和 query 混用。** 有些 App 从 fragment 里取参数，
  审计时只看 query 会漏。`getData()` 拿到的整个 URI 都要过一遍。
- **登录态检查的时序。** 页面先打开、后校验登录态，闪一下就跳走
  的那种，如果敏感数据已经加载进页面，截图/无障碍都能拿到。
  别只看"最后跳走了"就判安全。

## False-positive exclusions / 误报排除

- Deep link 只打开公开页面（商品详情、文章），参数只用于展示 → 不报
- 参数有严格白名单/签名校验且实现正确 → 不报（贴校验代码说明）
- App Links 验证配置正确且参数无敏感 sink → 不报
- 敏感动作有二次确认弹窗且不可绕过 → 降级或不报

## Evidence requirements / 证据要求

1. intent-filter 片段（scheme/host/path + autoVerify 状态）
2. 参数名 + 数据流路径（入口 → sink），贴关键代码
3. 校验缺失或可绕过的证据
4. PoC 链接 + adb 触发命令 + 触发结果（截图/描述）
5. 前置条件：需不需要登录、需不需要用户点击

## Severity guide / 严重程度

- **Critical**：链接直达敏感操作无确认（转账、改密）、OAuth token 可截获
- **High**：参数进 WebView 任意 URL、内部敏感页面未登录直达、
  文件路径穿越
- **Medium**：开放重定向到钓鱼页、非敏感内部页面直达
- **Low**：scheme 可抢注但无敏感数据流经

## Report template / 报告模板

```markdown
## Deep Link 参数 [param] 未校验可 [影响]

- **Severity**: High / Medium / Low
- **Link**: myapp://open/web?url=...（autoVerify: 否）
- **Entry**: `RouterActivity.java:56`

### 数据流
参数 url 未经域名校验直接传入 WebView.loadUrl，见代码 ...

### PoC
adb shell am start -a android.intent.action.VIEW \
  -d "myapp://open/web?url=https://evil.example/phish"

### 影响
攻击者发一条链接即可让受害者在 App 内打开钓鱼页面，
且页面可调用 JS Bridge（见 webview-bridge 发现）。

### 修复建议
URL 参数做 host 白名单；敏感页面加登录态校验；
迁移到 App Links 并正确配置 assetlinks.json。
```
