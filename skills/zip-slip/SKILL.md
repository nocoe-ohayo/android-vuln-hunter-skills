---
name: zip-slip
description: Audit Android archive extraction (zip/tar) for path traversal / Zip Slip in an APK or decompiled source. Use when asked to check unzip, archive extraction, file overwrite, or path traversal. Distinguishes extraction of attacker-controlled archives from trusted bundled assets.
---

# Zip Slip Audit / 路径穿越审计

解压代码到处都是，能打的没几个。关键问题只有一个：
**压缩包是谁给的，解出来的文件最后落在哪、会不会被执行或加载？**
自己 assets 里打包的 zip 解到自己目录，那不叫漏洞，叫正常功能。

Extraction code is everywhere; exploitable extraction is not. Ask:
**who supplies the archive, where do files land, and does anything
load or execute them afterwards?**

## When to use / 触发条件

- 审计解压、导入备份、插件/主题/离线包下载后解包
- 怀疑任意文件覆盖、路径穿越、Zip Slip
- App 接收外部文件（分享、deep link 下载、扫码下载资源包）后解压

## Workflow / 审计流程

1. **先找解压入口。** grep `ZipInputStream`、`ZipFile`、
   `ZipEntry`、`TarArchiveInputStream`、第三方解压库的调用点，
   逐个记下：包的来源（网络下载 / 外部存储 / 分享导入 / assets）、
   目标目录。
2. **看 entry 名字怎么拼路径。** 危险写法长这样：
   `new File(destDir, entry.getName())` 直接拼，没有校验。
   安全写法：`getCanonicalPath()` 后检查是否以目标目录 canonical
   路径开头，或者干脆只取 `new File(entry.getName()).getName()`。
   注意只查 `contains("..")` 的是假校验——`....//`、绝对路径、
   反斜杠都能绕。
3. **追覆盖后果。** 能写出目标目录之后，能写到哪：
   - 覆盖 `shared_prefs/`、数据库 → 改配置、改登录态
   - 覆盖 `.so` / dex / 插件 jar → 下次加载时代码执行（最严重）
   - 覆盖 WebView 缓存、H5 离线包 → 注入页面
   - 只能写到自己的 cache 且没人读 → 基本没影响，降级
4. **验证。** 本地构造一个 entry 名为 `../../files/pwned.txt`
   的 zip，走 App 的导入/解压路径，看文件有没有落到目标目录外。
   只在自己设备/模拟器上验证，截图或 ls 输出留证。

## Pitfalls / 踩坑记录

- **校验了但校验错对象。** 查的是 entry 名有没有 `..`，
  没查绝对路径 `/data/data/...`——`new File(dir, "/abs/path")`
  在 Java 里子路径是绝对路径时直接忽略父目录。
- **canonical 校验写对了但目标目录本身可控。** 解压目录来自
  外部参数（intent extra、配置文件），那校验形同虚设，
  联动 exported-components / deep-link 一起看。
- **符号链接 entry。** zip 里可以塞 symlink，后续 entry 穿过
  symlink 写到外面。只查字符串路径的校验挡不住这个，
  解压库支不支持 symlink 要确认。
- **SDK 里的解压不等于 App 的漏洞。** 广告/统计 SDK 解自己的
  资源包，包来自 SDK 服务器——归属写清，严重程度按
  "需要先攻破 SDK 服务器"打折，别直接算 App 头上。

## False-positive exclusions / 误报排除

- 压缩包只来自 App 自带 assets / 签名校验过的更新包 → 不报
- entry 名只取文件名部分（getName）或 canonical 校验完整 → 不报
- 能穿越但只能写到无敏感文件的隔离目录且不被加载 → 低或不报
- 解压入口需要已登录且包由用户本人从自己账号导出 → 标注前提，降级

## Evidence requirements / 证据要求

1. 入口证据：压缩包来源可被攻击者控制（下载 URL、导入路径）
2. 代码证据：拼路径的位置、缺失或可绕的校验
3. 验证证据：构造的 zip + 文件落到目录外的截图/ls
4. 后果证据：被覆盖的文件会被谁读/加载/执行

## Severity guide / 严重程度

- **Critical**：可覆盖 so/dex/插件并被加载，远程包即可触发
- **High**：可覆盖 shared_prefs/数据库/H5 包，影响登录态或页面
- **Medium**：可写出目标目录但后果有限，或触发需要用户手动导入
- **Low**：只能写无害位置，或包来源基本可信

## Report template / 报告模板

```markdown
## [功能] 解压路径穿越可覆盖 [目标文件]

- **Severity**: High / Medium / Low
- **Entry**: 离线包下载后解压，URL 可由 deep link 指定
- **Code**: `UnzipUtil.java:58` 直接 `new File(dir, entry.getName())`

### 证据
构造 entry 名为 `../../shared_prefs/config.xml` 的 zip，
导入后文件落在 files 目录外（见截图），重启后配置被篡改。

### 影响
攻击者诱导用户下载恶意离线包即可覆盖 App 私有文件。

### 修复建议
解压前 canonical 路径校验；拒绝绝对路径与 symlink entry；
更新包做签名校验。
```
