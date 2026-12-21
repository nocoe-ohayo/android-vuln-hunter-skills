---
name: webview-bridge
description: Audit Android WebView usage and JavaScript bridges in an APK or decompiled source. Use when asked to check WebView security, JS bridge exposure, file access from web content, or XSS-to-native escalation. Judges bridges by who can load pages, not by their mere existence.
---

# WebView & JS Bridge Audit / WebView 审计

`addJavascriptInterface` 出现不等于 RCE。Bridge 危不危险，只看一个
问题：**谁能让这个 WebView 加载他控制的页面？** 页面来源可控，
bridge 就是后门；页面来源锁死，bridge 就是正常功能。

A JS bridge is not automatically RCE. One question decides everything:
**who can make this WebView load a page they control?**

## When to use / 触发条件

- 审计 WebView、JS Bridge、混合 App（Cordova/Ionic/自研容器）
- 怀疑 XSS 升级到原生代码执行、本地文件被网页读走
- deep link 能打开 WebView 页面时，和 deep-link Skill 联动

## Workflow / 审计流程

1. **先找所有 WebView 入口。** grep `WebView`、`loadUrl`、
   `loadDataWithBaseURL`、`addJavascriptInterface`。每个 WebView
   记录：加载什么 URL、URL 从哪来（写死 / Intent 参数 / 远程配置 /
   deep link）、开了哪些设置。
2. **判定页面来源可控性**（这是分水岭）：
   - URL 写死且是 HTTPS 官方域名 → 来源基本可信，降级处理
   - URL 来自 Intent extra / deep link 参数 → 任何 App / 网页都能喂
     任意页面，高危信号
   - URL 来自服务器下发但走 HTTP → 中间人可控
   - `shouldOverrideUrlLoading` 里有没有域名白名单？白名单写法对不对
     （`contains` 判断域名是经典绕过：`evil-example.com`、
     `example.com.evil.com` 都能过）
3. **盘点 Bridge 暴露面。** 每个 `@JavascriptInterface` 方法问：
   它能干什么？读文件、拿 token、调支付、装包、打开任意组件？
   方法越敏感，页面来源要求越严。注意 minSdk < 17 的老问题
   （反射拿 Runtime）现在基本绝种，别拿它凑数。
4. **查文件访问设置：**
   - `setAllowFileAccess(true)` + 能加载外部页面 = 网页读本地文件
   - `setAllowFileAccessFromFileURLs` /
     `setAllowUniversalAccessFromFileURLs` 开了基本就是送分题
   - `setJavaScriptEnabled(true)` 本身不是漏洞，别单独报
5. **查 SSL 错误处理。** `onReceivedSslError` 里直接 `handler.proceed()`
   的，等于证书校验不存在，中间人随便看。这一条经常和明文流量
   一起出现，联动 cleartext-traffic Skill。
6. **验证。** 能构造测试页面的构造：一个调用 bridge 方法并把结果
   外发的 HTML，通过 deep link / Intent 喂进去。写不出完整 PoC 的，
   把链路贴全：入口参数 → loadUrl → bridge 方法 → 敏感操作。

## Pitfalls / 踩坑记录

- **域名白名单的 `contains` 绕过**我见过太多次了：
  `url.contains("example.com")` 一行，攻击者注册
  `example.com.attacker.com` 就绕过去了。看到白名单先看实现，
  别看到"有校验"就放行。
- **Bridge 方法名混淆。** 混淆后 `@JavascriptInterface` 方法名可能
  变短，但注解还在。按注解找，不要按方法名猜。
- **`loadDataWithBaseURL` 的 baseUrl 陷阱。** baseUrl 设成
  `file:///` 的时候，页面里的相对请求能读本地文件，看着像加载
  字符串，其实权限大得很。
- **第三方 SDK 的 WebView 别算到 App 头上。** 广告 SDK、支付 SDK
  都有自己的 WebView 和 bridge。先分清是谁的，报的时候写清归属，
  不然厂商一句"这是 SDK 的问题"就把报告打回来。（查 SDK 归属
  可以用 cn-sdk-atlas。）
- **Cookie 和 token 注入。** 有些 App 把登录 token 通过
  `evaluateJavascript` 注入页面，或者 bridge 方法直接返回 token。
  页面来源一旦可控，这就是账号接管，严重程度直接拉满。

## False-positive exclusions / 误报排除

- URL 写死为官方 HTTPS 域名 + 有正确的域名白名单 + bridge 方法
  不敏感 → 不报
- 只开了 JavaScript、没有 bridge、不能加载外部页面 → 不报
- Bridge 存在但 WebView 只加载本地 assets 页面且无外部入口 → 不报
  （先确认没有 deep link / Intent 能改 URL）
- SDK 自带的 WebView 且 App 无法控制其页面来源 → 单独标注归属，
  不作为 App 本体的发现

## Evidence requirements / 证据要求

1. WebView 入口位置 + URL 来源（写死/参数/远程），贴代码
2. 页面来源可控的证据：参数如何从外部进入 loadUrl，或白名单绕过写法
3. Bridge 方法清单 + 敏感方法代码
4. 相关设置：file access、SSL 错误处理，贴出来
5. PoC 页面 + 喂入方式（deep link / adb / 测试 App）

## Severity guide / 严重程度

- **Critical**：外部可控页面 + bridge 能拿 token / 执行特权操作
- **High**：外部可控页面 + bridge 读文件/调敏感功能；SSL proceed +
  页面加载登录态内容
- **Medium**：白名单可绕过但 bridge 影响有限；file access 开启但
  页面来源半可控
- **Low**：设置不规范但无实际可控入口（只写建议，不算漏洞）

## Report template / 报告模板

```markdown
## [WebView 所在页面] 外部页面可调用 JS Bridge 获取 [敏感数据/操作]

- **Severity**: Critical / High / Medium
- **Entry**: deep link / Intent extra `url`，见 `WebActivity.java:87`
- **Bridge**: `window.AndroidBridge.getToken()`，见 `Bridge.java:45`

### 链路
攻击者通过 ... 让 WebView 加载任意页面，页面 JS 调用 bridge 方法，
拿到 ...。域名校验使用 contains 判断，可被 example.com.evil.com 绕过。

### PoC
（测试页面代码 + 触发命令）

### 影响
任意 App / 网页可窃取登录 token，导致账号接管。

### 修复建议
URL 白名单改用 host 精确匹配；bridge 方法加页面来源校验；
敏感方法不要暴露给 WebView。
```
