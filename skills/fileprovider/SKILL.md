---
name: fileprovider
description: Audit Android FileProvider and content URI sharing for overly broad paths, grant leaks, and path traversal in an APK or decompiled source. Use when asked to check FileProvider, content:// URIs, file sharing, FLAG_GRANT_READ_URI_PERMISSION, or provider path config. Distinguishes intentional sharing of one file from exposing a whole directory.
---

# FileProvider Audit / 文件共享审计

FileProvider 本来是来解决问题的：别再把 `file://` 路径到处发。
但配置写宽了，它就从"分享一个文件"变成"整个目录对外开放"。
**看的不是有没有用 FileProvider，是 paths 配置圈了多大、授权发给了谁。**

FileProvider done right shares one file. Done lazily, it exposes a
whole directory. Read the paths XML and the grant flags, not just
the API call.

## When to use / 触发条件

- 审计文件分享、附件发送、拍照回传、打开外部文件
- 看到 `FileProvider.getUriForFile`、`content://` URI 拼接
- 怀疑私有文件泄露、目录穿越、授权被转发

## Workflow / 审计流程

1. **先看 paths 配置。** 找到 `res/xml/*paths*.xml`，逐条看：
   `root-path`（整个文件系统，最危险）、`files-path` /
   `cache-path` 配 `path="."` 或 `path="/"`（等于整个私有目录）、
   `external-path` 大范围。圈得越大，后面越要小心。
2. **追 URI 怎么发出去。** grep `getUriForFile` 的调用点：
   发给谁（指定包名还是任意 App）、带不带
   `FLAG_GRANT_READ_URI_PERMISSION` / 写权限、授权是临时的
   还是 `grantUriPermission` 长期给了某个包。写权限比读权限
   危险一个量级——能写就能覆盖。
3. **查路径可控性。** 文件路径里有没有外部输入拼进去的段：
   文件名来自 intent extra、下载文件名、分享进来的 Uri 的
   lastPathSegment。`../` 能不能跳出配置目录，要实测，
   不同 Android 版本和实现对穿越的拦截不一样，别想当然。
4. **看接收方处理。** App 收到别人分享的 content URI 时，
   读之前查不查类型/大小，写到本地时文件名取自哪。
   这头出问题就是 zip-slip 的表亲：外部文件落到私有目录覆盖东西。
5. **验证。** 用测试 App 或 adb 尝试通过该 provider 读配置范围
   外的文件、或读同目录下不该分享的文件（如数据库、shared_prefs），
   看 provider 拦不拦。只在自己设备/模拟器上验证。

## Pitfalls / 踩坑记录

- **`path="."` 是最常见的懒。** 开发图省事把整个 files 目录
  都圈进去，想着"反正 URI 是我生成的"。但 URI 一旦发出去，
  接收方改一下路径段就可能摸到同目录其他文件——前提是 provider
  实现不校验，实测为准。
- **授权给了 A，A 能转发给 B。** Intent 带着 grant flag 被转发，
  授权跟着走。分享链路越长，实际能读的人越多。
- **写权限顺手一起给了。** 复制粘贴的分享代码常带
  `FLAG_GRANT_WRITE_URI_PERMISSION`，其实只读就够。能写
  共享文件 = 能篡改下次被读的内容，拍照回传场景尤其。
- **external 目录的"私有"错觉。** `getExternalFilesDir` 里的
  文件其他 App 在旧版本/有存储权限时能直接读，FileProvider
  圈不圈它区别不大；敏感文件放这儿本身就是问题，
  联动 plaintext-storage 看。
- **自定义 ContentProvider 冒充 FileProvider。** 自己写的
  provider 在 `openFile` 里直接 `new File(uri.getPath())`
  不做校验的，穿越一打一个准，比官方实现危险得多。

## False-positive exclusions / 误报排除

- paths 只圈单个子目录且只放待分享文件，授权临时且指定接收方 → 不报
- 分享的是用户主动选择的文件，用户知情 → 不报
- 配置宽但实测 provider 拦截目录外访问、且同目录无敏感文件 → 低或不报
- 只读授权、无写权限、文件本身非敏感 → 降级

## Evidence requirements / 证据要求

1. 配置证据：paths XML 原文，圈定的范围
2. 代码证据：URI 生成与授权发放的位置、flag 情况
3. 验证证据：读到不该读的文件的截图/命令输出
4. 后果证据：泄露或可覆盖的文件敏感程度

## Severity guide / 严重程度

- **Critical**：可读/写任意私有文件（含数据库、token、so/dex）
- **High**：可读同目录敏感文件，或可写会被加载/执行的文件
- **Medium**：范围偏宽但敏感文件不在圈内，或需用户主动分享触发
- **Low**：配置不规范但实测无实际泄露

## Report template / 报告模板

```markdown
## FileProvider 配置过宽，可读取 [敏感文件]

- **Severity**: High / Medium / Low
- **Config**: `res/xml/file_paths.xml` 中 `files-path path="."`
- **Code**: `ShareUtil.java:44` 生成 URI 并带读授权发出

### 证据
拿到分享 URI 后修改路径段，成功读出同目录下 databases/app.db
（见截图），provider 未拦截。

### 影响
任何收到分享链接的 App 可读取 App 私有目录内其他文件。

### 修复建议
paths 只圈待分享子目录；授权只给读、只给指定包；
敏感文件与分享文件分目录存放。
```
