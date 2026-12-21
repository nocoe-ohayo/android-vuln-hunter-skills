---
name: plaintext-storage
description: Audit Android local data storage for plaintext secrets and sensitive data in SharedPreferences, SQLite, files, and logs in an APK or decompiled source. Use when asked to check insecure storage, token storage, backup exposure, or sensitive data at rest. Distinguishes truly sensitive data from harmless preferences.
---

# Plaintext Storage Audit / 明文存储审计

`SharedPreferences` 里存东西本身不是漏洞，存**什么**才是。
要回答的是：**这份数据被谁拿到会出事，拿到它的门槛有多高？**
token 明文 + allowBackup，和主题设置明文，完全是两回事。

Storing things locally isn't the bug — storing *what*, readable by
*whom*, is. A plaintext token with backups on is not a theme setting.

## When to use / 触发条件

- 审计本地存储、token/密码保存、敏感数据落盘
- 怀疑备份提取、root 后读数据、日志泄露
- App 有登录态、支付、身份证/银行卡等敏感信息

## Workflow / 审计流程

1. **先盘点存了什么。** grep `SharedPreferences`、`getSharedPreferences`、
   `openOrCreateDatabase`、`SQLiteDatabase`、`FileOutputStream` 写
   私有目录的位置；再看 MMKV / DataStore 的 key 名。
   按敏感度分：凭据/token > 个人信息 > 业务数据 > UI 偏好。
2. **看存法。** 明文还是加密？用了 EncryptedSharedPreferences /
   Android Keystore 吗？自己写的"加密"是不是硬编码 key 的 AES
   （联动 hardcoded-secrets，那等于没加密，只是编码）。
   SQLite 有没有 SQLCipher，key 存在哪。
3. **看谁能读。**
   - `allowBackup=true`（或没写，默认 true）→ adb backup /
     云备份能整包带走，这是最常见的放大器
   - 文件建在外部存储（`/sdcard/`）→ 任何有存储权限的 App 都能读
   - `MODE_WORLD_READABLE` 之类老写法 → 直接报
   - 日志：`Log.d` 打 token/密码，release 包没关 → 其他 App
     虽然读不了日志，但用户分享日志、崩溃上报会带出去
4. **验证。** 自己设备/模拟器上登录后，直接看
   `shared_prefs/`、数据库文件内容，截图留证（敏感值打码，
   只露字段名和明文形态）。

## Pitfalls / 踩坑记录

- **加密了但 key 和密文放一起。** key 写死在代码或存在同一个
  SharedPreferences 里，拿到文件就能解，报告里要把这条链写全。
- **只加密了 token，refresh token 明文。** 短命的保护了，
  长命的裸奔，实际风险反而更高。两个都查。
- **备份规则写了一半。** `dataExtractionRules` /
  `fullBackupContent` 排除了一个文件，token 在另一个文件里。
  逐个文件对，不要看到有规则就放行。
- **WebView 的 localStorage / cookie。** H5 登录态存在 WebView
  数据目录里，同样能被备份带走，经常被漏查。
- **删除不等于擦除。** 退出登录只删 token 不删用户信息缓存，
  换账号后还能看到上一个人的数据，这类算信息泄露。

## False-positive exclusions / 误报排除

- 只存 UI 偏好、非敏感配置 → 不报
- token 用 Keystore 加密且 allowBackup 关闭/已排除 → 不报
- 数据已过期或是一次性验证码且用后即删 → 降级
- 需要 root 才能读且无备份/外部存储放大器 → 标注前提，
  一般降为 Low 或建议（root 场景多数厂商不收）

## Evidence requirements / 证据要求

1. 数据证据：存了什么字段、敏感度（截图打码）
2. 存法证据：明文/假加密的代码位置
3. 可读性证据：allowBackup、外部存储、日志等放大器
4. 影响：拿到这份数据能做什么（免密登录、冒充、隐私泄露）

## Severity guide / 严重程度

- **High**：凭据/refresh token 明文 + 可备份提取或外部存储可读
- **Medium**：个人信息明文落盘；token 明文但仅私有目录
- **Low**：非敏感业务数据明文；日志含部分敏感信息
- **Info**：存储方式不规范但数据无害

## Report template / 报告模板

```markdown
## 登录 token 明文存储且可通过备份提取

- **Severity**: High / Medium / Low
- **Storage**: shared_prefs/auth.xml，字段 refresh_token 明文
- **Amplifier**: AndroidManifest allowBackup=true

### 证据
登录后查看私有目录，refresh_token 以明文保存（见打码截图）；
adb backup 可完整导出该文件。

### 影响
拿到备份文件即可长期冒充用户登录。

### 修复建议
token 存 EncryptedSharedPreferences / Keystore；
关闭 allowBackup 或在备份规则中排除凭据文件。
```
