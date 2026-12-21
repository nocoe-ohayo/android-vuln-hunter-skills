---
name: dynamic-code-loading
description: Audit Android dynamic code loading — DexClassLoader, PathClassLoader, plugin frameworks, hotfix, and downloaded dex/jar/so — for unsigned or attacker-controlled code execution in an APK or decompiled source. Use when asked to check dynamic loading, plugins, hot patching, or remote code. Distinguishes signed first-party updates from load-anything loaders.
---

# Dynamic Code Loading Audit / 动态代码加载审计

动态加载本身不是漏洞，插件化、热修复、离线包都靠它。
要命的问题是：**加载的代码从哪来、验没验签名、落盘的位置别人能不能写。**
这三条有一条塌了，等于给攻击者留了个远程代码执行的门。

Loading code at runtime is normal. Loading code that is unsigned,
remote-controlled, or stored somewhere writable is a remote-code-
execution door. Check source, signature, and storage location.

## When to use / 触发条件

- 审计插件框架、热修复、动态下发 dex/jar/so、H5 离线包转 native
- grep 到 `DexClassLoader`、`PathClassLoader`、`loadDex`、
  `System.load` 加载非常规路径
- 怀疑远程代码执行、更新包劫持

## Workflow / 审计流程

1. **先找加载点。** grep `DexClassLoader`、`InMemoryDexClassLoader`、
   `PathClassLoader`、`loadLibrary` / `System.load` 的非常规用法，
   每个加载点记：文件来源（网络 / 外部存储 / assets / 私有目录）、
   加载前做没做校验。
2. **查签名校验。** 正规做法：下载包验签名（和 App 同签名或
   固定公钥验签）再加载。只验 MD5 的等于没验——MD5 和文件
   一起从服务器下来，中间人一起改。校验的公钥/哈希是不是
   硬编码在 App 里、还是也从网络取，后者同样等于没验。
3. **查落盘位置。** dex/so 放在外部存储（`/sdcard/...`）或
   其他 App 可写的目录，任何 App 都能提前把文件换掉，
   下次加载就是别人的代码。放私有目录但目录权限被改成
   world-writable 的同理。老版本 Android 上这个问题尤其常见。
4. **查下载通道。** 代码包走 HTTP 明文下载、或 HTTPS 但不验
   证书（联动 cert-validation / cleartext-traffic），
   中间人直接换包。URL 可不可被外部指定（deep link、配置文件、
   服务端下发的任意 URL），可指定就是远程入口。
5. **验证。** 本地把待加载文件替换成自己编译的测试 dex/so
   （只做无害标记，如写日志），重启或触发加载，看有没有被执行。
   只在自己设备/模拟器、自己账号环境下验证，不碰线上服务。

## Pitfalls / 踩坑记录

- **验了签名，但验的是"有没有签名"。** 检查包带签名就放行、
  不比对是不是自己的签名，攻击者自签一个照样过。
- **校验和加载之间有时间差。** 先校验文件、再从同一路径加载，
  中间文件被换掉（TOCTOU）。校验完把文件挪到私有只读位置
  或直接内存加载才稳妥。
- **热修复框架的默认配置。** 某些框架默认不验签或验签可关，
  集成时没打开。看实际配置，别看文档说"支持验签"。
- **SDK 动态加载算谁的。** 广告/推送 SDK 下发 dex 是行业常态，
  但包被劫持时代码跑在宿主 App 进程里。归属写清：
  宿主能做的（关掉 SDK 动态加载、限制来源）要写进修复建议。
- **so 加载比 dex 更隐蔽。** `System.load(绝对路径)` 加载
  外部目录的 so，grep classloader 时容易漏。native 代码
  执行后果和 dex 一样，按同样标准查。

## False-positive exclusions / 误报排除

- 加载包验固定公钥签名且校验失败拒绝加载 → 不报
- 只加载 assets 内自带代码、落盘私有目录 → 不报
- 下载走 HTTPS 且证书校验完整、URL 不可外部指定 → 降级或不报
- 动态加载功能默认关闭且开启需用户明确操作 → 标注前提，降级

## Evidence requirements / 证据要求

1. 加载点证据：类加载器调用位置、文件来源
2. 校验缺失证据：无验签 / 只验 MD5 / 校验可绕的代码路径
3. 验证证据：替换测试文件后被执行的日志/截图
4. 前提证据：攻击者需要什么位置（中间人 / 已装恶意 App / 远程指定 URL）

## Severity guide / 严重程度

- **Critical**：远程可指定或劫持代码包且无验签，直接 RCE
- **High**：本地其他 App 可替换待加载文件（外部存储落盘）
- **Medium**：校验弱（MD5）但通道是完整 HTTPS，或触发条件苛刻
- **Low**：配置不规范但实际链路无可利用点

## Report template / 报告模板

```markdown
## 动态加载 dex 未验签，可被 [中间人/本地 App] 替换执行

- **Severity**: Critical / High / Medium
- **Loader**: `PluginManager.java:87` DexClassLoader 加载下载的 dex
- **Storage**: 文件落盘 /sdcard/Android/data/.../plugins/，其他 App 可写

### 证据
将插件 dex 替换为测试 dex 后重启 App，测试代码被执行
（日志截图），全程无签名校验。

### 影响
已安装的恶意 App 或中间人可让任意代码在该 App 进程内运行。

### 修复建议
加载前用固定公钥验签；文件放私有目录并设只读；
下载通道强制 HTTPS 且完整校验证书。
```
