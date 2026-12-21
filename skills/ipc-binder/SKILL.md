---
name: ipc-binder
description: Audit Android IPC — Binder services, AIDL interfaces, Messenger, and intent-based IPC — for missing caller checks in an APK or decompiled source. Use when asked to check Binder, AIDL, service interfaces, confused deputy, or privilege escalation between apps. Distinguishes exported services with real caller verification from open doors.
---

# IPC / Binder Audit / Binder 与 IPC 审计

导出的 Service 本身不稀奇，稀奇的是它**替别人干活时查不查来客**。
Binder 接口等于把 App 的内部能力开个窗口：窗口后面是查个版本号，
还是能读文件、发请求、装东西——这才是严重程度的分界线。

An exported service is not a bug. A service that does privileged work
without checking **who is calling** is. Trace what the interface can
reach, not just that it exists.

## When to use / 触发条件

- 审计导出的 Service、AIDL 接口、Messenger handler
- 怀疑 confused deputy：低权限 App 借高权限 App 的手做事
- 系统预装 App / 厂商服务（这类权限大，接口又多）
- 和 exported-components 联动：组件导出了，进去之后能干嘛

## Workflow / 审计流程

1. **先列接口面。** Manifest 里找导出的 Service，代码里 grep
   `Stub`、`onTransact`、`Messenger`、`Handler` 处理外部消息的地方。
   每个接口记三件事：谁能连（exported / 权限保护）、方法列表、
   每个方法最终调到哪。
2. **查调用者校验。** 正经写法：`Binder.getCallingUid()` /
   `getCallingPid()` 后核对包名或签名，或者 Manifest 上挂
   signature 级权限。看到 `checkCallingPermission` 要确认查的是
   调用方不是自己——`checkSelfPermission` 在这儿等于没查，
   这个坑见过不止一次。
3. **追能力上限。** 接口参数一路跟到 sink：文件读写（路径可控吗）、
   网络请求（URL 可控吗，等于 SSRF 跳板）、`startActivity` /
   `sendBroadcast` 转发（等于绕过导出限制）、安装/卸载、设置项
   写入。参数里带 Intent / Bundle / Parcelable 的尤其小心，
   那是把整包东西递进来让 App 替你执行。
4. **看身份混淆。** 方法内部如果用 App 自己的身份访问
   ContentProvider、文件、账号，调用方就借到了 App 的权限。
   特别留意 `clearCallingIdentity()` 的范围：清完身份做完事
   有没有恢复，恢复前做的事算谁的。
5. **验证。** 写个最小测试 App（或用 `service call` 命令）以普通
   第三方身份连接口，调目标方法，看能不能拿到不该拿的东西。
   只在自己设备/模拟器上验证。

## Pitfalls / 踩坑记录

- **权限查了，但查的是 normal 级。** Manifest 上挂了个
  `protectionLevel="normal"` 的自定义权限，任何 App 声明一下
  就有，等于没锁。和 exported-components 里那个坑是同一个。
- **校验包名但不校验签名。** 只比对包名字符串的，卸载重装个
  同名包就绕过去了——除非同时查签名指纹。
- **onTransact 里先处理后校验。** 校验写在方法最后、或者只在
  某些 transaction code 上查，换个 code 就进去了。逐个 code 看。
- **厂商/系统服务的接口默认可信。** 预装 App 权限大、接口多，
  还常带"内部调用"的假设。普通 App 能连上的厂商服务，
  是真实世界里出过很多洞的地方，别因为它叫 system 就跳过。
- **AIDL 接口方法名很无害，参数很要命。** `query(String path)`
  这种，名字像查询，path 不校验就是任意文件读。看 sink 不看名字。

## False-positive exclusions / 误报排除

- 接口只返回版本、状态等公开信息，不触及文件/账号/网络 → 不报
- signature 级权限保护且校验完整 → 不报
- 调用者校验查签名指纹且每个方法都查 → 不报
- 接口需要用户在界面上确认才执行敏感操作 → 标注前提，降级

## Evidence requirements / 证据要求

1. 入口证据：Service 导出状态、权限保护情况
2. 代码证据：目标方法缺失或可绕的调用者校验、参数到 sink 的路径
3. 验证证据：第三方测试 App 调通接口的截图/日志
4. 后果证据：借到的能力具体能读/写/执行什么

## Severity guide / 严重程度

- **Critical**：普通 App 可借接口执行代码、安装应用、读任意私有文件
- **High**：可读写敏感数据、改设置、冒充身份发请求
- **Medium**：能力有限（如只能触发无害操作）或需特定条件
- **Low**：接口暴露但只泄露非敏感信息

## Report template / 报告模板

```markdown
## [Service] Binder 接口未校验调用者，可借其身份 [后果]

- **Severity**: High / Medium / Low
- **Entry**: 导出的 Service `com.example.SyncService`，无权限保护
- **Code**: `SyncService.java:112` 的 `readFile(String)` 未查 callingUid

### 证据
普通测试 App 绑定该 Service 后调用 readFile 读出私有目录文件
（见截图），全程无任何调用者校验。

### 影响
任意已安装 App 可借该 App 身份读取其私有数据。

### 修复建议
接口入口校验 callingUid 对应包名+签名；或挂 signature 级权限；
参数路径做白名单限制。
```
