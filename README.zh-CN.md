# android-vuln-hunter-skills

[English](README.md) | 简体中文

**让 AI 编程助手像 Android 安全研究员一样审计 APK，而不是只会泛泛而谈。**
**Teach Claude Code / Codex / Cursor to audit an APK like an Android security researcher, not a generic chatbot.**

[![validate](https://github.com/nocoe-ohayo/android-vuln-hunter-skills/actions/workflows/validate.yml/badge.svg)](https://github.com/nocoe-ohayo/android-vuln-hunter-skills/actions/workflows/validate.yml)
![license](https://img.shields.io/badge/license-MIT-green)
![stars](https://img.shields.io/github/stars/nocoe-ohayo/android-vuln-hunter-skills?style=flat)

## 一行安装 / One-line install

```bash
npx skills add nocoe-ohayo/android-vuln-hunter-skills        # skills.sh 生态，交互选 skill 和 agent
npx -y github:nocoe-ohayo/android-vuln-hunter-skills --all  # 不想选，直接全装 Claude Code + Codex
curl -fsSL https://raw.githubusercontent.com/nocoe-ohayo/android-vuln-hunter-skills/v1.16.0/install.sh | bash -s -- --all
```

curl 版固定到 `v1.16.0` tag，不追 `main`——推了什么就执行什么太刺激。脚本下载 tarball 时下的是同一个 tag（别把脚本钉一个 commit、tarball 钉它爹，那样装到的永远是上一版的 skill），解压前查成员（链接、`..` 逃逸、大小上限都拒）。维护者注：发新版时上面链接里的 tag 和 `install.sh` 里的 `PINNED_REF` 一起换，再给那个 commit 打上同名 tag 推上去——tag 在 GitHub 上不存在的话这条 curl 直接 404。

装完把 APK 丢给 Agent 说一句「用 android-audit 全量审计这个 APK，只报有证据的」就行；只查一类就点名对应专科 Skill。Cursor 规则要装进项目目录：`npx -y github:nocoe-ohayo/android-vuln-hunter-skills --cursor /path/to/your-project`。

## 为什么做这个 / Why

我平时挖 Android 漏洞，用 AI 助手帮忙看 APK 的时候有个很烦的问题：
它什么都报。导出的 Activity 全是高危、WebView 全是 RCE、字符串里有个
`api_key` 就喊硬编码密钥。报一百条，九十条是误报，真正能打的那条
反而埋在里面。

问题不在模型，在于没人把"研究员的判断标准"写给它：什么算证据、
什么情况直接排除、严重程度怎么定、报告要长什么样。这个仓库就是把
我自己审计时用的那套检查流程，写成 45 个 Agent Skill：1 个全量
编排（android-audit）+ 44 个专科。每个 Skill 里都有真实踩过的坑、
误报排除条件、证据要求和报告模板——不是提示词拼凑，是审计清单。

I hunt Android bugs. When I let an AI assistant look at an APK, it reports
*everything*: every exported Activity is critical, every WebView is RCE,
every `api_key` string is a leaked secret. A hundred findings, ninety
false positives, and the one real bug buried in the noise.

The model isn't the problem. Nobody wrote down the researcher's judgment:
what counts as evidence, what to exclude on sight, how to rate severity,
what a report should look like. This repo is my own audit workflow written
as 45 Agent Skills — one orchestrator plus 44 specialists, each with
real pitfalls, false-positive exclusions, evidence requirements, and
a report template. Not prompt soup. A checklist with teeth.

## 45 个 Skill / The skills

| Skill | 查什么 / What it audits | 一句话 / In one line |
|---|---|---|
| [android-audit](skills/android-audit/SKILL.md) | **全量审计（编排）** | 丢 APK 出一份去重报告：拆包、画攻击面、分诊、裁决 |
| [exported-components](skills/exported-components/SKILL.md) | 导出组件 | 导出了 ≠ 有漏洞，先看它信不信任外部输入 |
| [webview-bridge](skills/webview-bridge/SKILL.md) | WebView 与 JS Bridge | Bridge 危险不危险，取决于谁能加载页面 |
| [deep-link](skills/deep-link/SKILL.md) | Deep Link / App Links | 参数没校验的 deep link 是远程入口 |
| [cleartext-traffic](skills/cleartext-traffic/SKILL.md) | 明文流量与证书校验 | `usesCleartextTraffic=true` 只是故事的开头 |
| [hardcoded-secrets](skills/hardcoded-secrets/SKILL.md) | 硬编码密钥 | 先分清是真密钥还是公开的 client id |
| [zip-slip](skills/zip-slip/SKILL.md) | 解压路径穿越 | 包是谁给的，文件落在哪，会不会被加载 |
| [plaintext-storage](skills/plaintext-storage/SKILL.md) | 明文存储 | 存什么、谁能读，token 和主题设置不是一回事 |
| [cert-validation](skills/cert-validation/SKILL.md) | 证书校验与锁定 | HTTPS 验没验人，空 TrustManager 比明文更危险 |
| [ipc-binder](skills/ipc-binder/SKILL.md) | Binder / IPC 接口 | 接口替别人干活时，查不查来客是谁 |
| [fileprovider](skills/fileprovider/SKILL.md) | FileProvider 文件共享 | 分享一个文件还是开放整个目录，看 paths 配置 |
| [dynamic-code-loading](skills/dynamic-code-loading/SKILL.md) | 动态代码加载 | 代码从哪来、验没验签、落在哪 |
| [native-so](skills/native-so/SKILL.md) | Native .so 库 | 谁能调到、处理什么输入、加没加固 |
| [privacy-permissions](skills/privacy-permissions/SKILL.md) | 隐私与权限 | 同意之前有没有偷偷读，读了发给谁 |
| [crypto-misuse](skills/crypto-misuse/SKILL.md) | 加密误用（MASVS-CRYPTO） | 算法/模式/IV/key 一起判，ECB 不叫加密 |
| [auth-session](skills/auth-session/SKILL.md) | 认证与会话（MASVS-AUTH） | 登出不吊销、refresh 永不过期、指纹只挡 UI |
| [content-provider](skills/content-provider/SKILL.md) | ContentProvider | 门开着不算漏洞，SQL 拼接和 openFile 路径穿越才算 |
| [pending-intent](skills/pending-intent/SKILL.md) | PendingIntent | mutable + 空 Intent + 递给别人，等于递空白支票 |
| [tapjacking-overlay](skills/tapjacking-overlay/SKILL.md) | 点击劫持 / 悬浮窗 | 敏感屏能不能被别的 App 盖住骗点，普通页不算、付款页算 |
| [biometric-auth](skills/biometric-auth/SKILL.md) | 生物识别门 | 指纹框不是锁，不按指纹数据拿得到就是窗帘 |
| [intent-redirection](skills/intent-redirection/SKILL.md) | Intent 重定向 | 中转组件原样启动外部 Intent，等于借你的身份开内部的门 |
| [foreground-service](skills/foreground-service/SKILL.md) | 前台服务 | 谁能开、采什么、用户看不看得见停不停得掉，播放没事、静默定位上传有事 |
| [clipboard-data](skills/clipboard-data/SKILL.md) | 剪贴板数据 | 回前台就读还上传、粘贴地址被换，用户点粘贴才读没事 |

| [backup-rules](skills/backup-rules/SKILL.md) | 备份规则 | allowBackup 是默认，什么跟着去云端/新手机、过去还能不能用才是问题 |
| [accessibility-service](skills/accessibility-service/SKILL.md) | 无障碍服务 | 能看别的 App 屏幕、能替用户点，看谁的、读什么、点什么 |

| [notification-listener](skills/notification-listener/SKILL.md) | 通知监听 | 能读全机通知，验证码聊天银行都在里面，读谁的、传到哪、划不划掉 |
| [task-hijacking](skills/task-hijacking/SKILL.md) | 任务劫持 | 假登录页住进你的任务、最近任务挂你的名字，affinity 和 launchMode 有没有留这个位置 |

| [flag-secure](skills/flag-secure/SKILL.md) | 防截屏 | 敏感页能被截屏录屏、缩略图留原图才是问题，普通页没加 flag 正常 |
| [play-integrity](skills/play-integrity/SKILL.md) | Play Integrity | 判定只在客户端看、token 不发服务端验，改包就绕过去了 |

| [broadcast-spoofing](skills/broadcast-spoofing/SKILL.md) | 广播伪造 | 广播是喊话不是私聊，验证码喊给全机、支付结果谁都能伪造才算事，限定包名加签名权限没事 |
| [insecure-logging](skills/insecure-logging/SKILL.md) | 日志泄露 | 光打 Log 不算事，release 明文打 token 还随崩溃上报上传/写可读文件才是问题 |

| [vpn-service](skills/vpn-service/SKILL.md) | VPN 服务 | 全机流量都过它手，收的范围超功能、明文转发、DNS 在隧道外裸奔才是问题 |
| [autofill-service](skills/autofill-service/SKILL.md) | 自动填充 | 把密码递进别人表单，域名后缀匹配放行仿冒站、保存侧顺手收割上传才是问题 |
| [local-server](skills/local-server/SKILL.md) | 本地服务器 | App 自己在手机上开 HTTP 服务，127.0.0.1 不是保险箱，无鉴权回 token/文件就是给全机 App 开的 API |
| [ime-keyboard](skills/ime-keyboard/SKILL.md) | 输入法 | 键盘能看到全部输入是工作需要，整句连包名上传、密码框也学词才是键盘记录器 |
| [media-projection](skills/media-projection/SKILL.md) | 录屏投影 | 用户点一次允许不等于永久录屏，同意令牌复用、功能关了还截、画面帧上传才是问题 |
| [account-manager](skills/account-manager/SKILL.md) | 账号认证器 | 认证器把 auth token 递给来要的人，验不验调用方签名、peekAuthToken、userdata 里存密码才是问题 |
| [device-admin](skills/device-admin/SKILL.md) | 设备管理员 | 管理员权限本身没事 MDM 要用，手电筒骗 wipe、导出组件让任意 App 触发锁屏/擦除才是问题 |
| [keystore](skills/keystore/SKILL.md) | 密钥库 | key 在 TEE 只防拷走，参数没绑认证同 uid 代码就能静默用，保险箱没锁 |
| [sms-otp](skills/sms-otp/SKILL.md) | 短信验证码 | 自动填没事，Retriever 只给自家那条；要 READ_SMS 翻全收件箱还上传正文，那就不是自动填了 |
| [package-installer](skills/package-installer/SKILL.md) | 应用内安装 | App 自己装 APK 是功能，下载不验签、任意 App 递个地址就装，等于把手机交出去 |
| [nfc-hce](skills/nfc-hce/SKILL.md) | NFC 卡模拟 | 攻击者贴一下就行，锁屏还应答、应答静态能重放，等于隔着口袋复制你的门禁卡 |
| [bluetooth-ble](skills/bluetooth-ble/SKILL.md) | 蓝牙 BLE | 无线半径就是攻击面，开锁特征值裸写不绑不加密，附近谁都能写一个字节 |
| [play-billing](skills/play-billing/SKILL.md) | 内购与订阅 | 客户端说付了不算付了，服务端不验 purchaseToken、一份收据开一百个账号，会员等于白送 |
| [nearby-connections](skills/nearby-connections/SKILL.md) | 近场连接 | 半径内谁都能敲门，serviceId 就在包里；自动接受加文件自动打开，陌生人往你手机里塞文件 |

报告要引用 MASVS / CWE 名字看 [docs/masvs-map.md](docs/masvs-map.md)，标了 approximate 的是近似映射，别当官方的引用。

每个 Skill 统一结构：触发条件 → 审计流程 → 踩坑记录 → 误报排除 →
证据要求 → 严重程度 → 报告模板。Agent 按这个走，输出的报告可以直接
贴进漏洞平台，不用再改格式。

Every skill follows the same shape: when to use → audit workflow →
pitfalls → false-positive exclusions → evidence requirements → severity
guide → report template. The output drops straight into a bug-bounty
submission without reformatting.

## 安装 / Install

一条命令装到你用的工具里：

```bash
git clone https://github.com/nocoe-ohayo/android-vuln-hunter-skills
cd android-vuln-hunter-skills
./install.sh --all        # 只装 Claude Code + Codex；Cursor 规则要显式 --cursor 装进你的项目
./install.sh --claude     # 只装 Claude Code  (~/.claude/skills/)
./install.sh --codex      # 只装 Codex        (~/.codex/skills/)
./install.sh --cursor /path/to/your-project   # Cursor: 装到指定项目的 .cursor/rules/
# (也可以 cd 到项目目录，再跑本仓库的 install.sh --cursor)
./install.sh --dry-run --all                  # 先看打算干什么，不落盘
./install.sh --uninstall                      # 卸载 Claude Code + Codex 里的
./install.sh --uninstall --cursor /path/to/your-project
```

安装器认所有权标记：我们装的 skill 目录里有 `.avh-owned`（Cursor 的
`.mdc` 里有一行注释标记）。同名但没标记的目录当成你自己的，不删——
挪到 `.avh-backups/` 里备份并告诉你位置。卸载也只删 manifest 记着、
且带标记的；光伪造一份 manifest 借不了它的手删东西。目标路径上
任何一环是符号链接（`.cursor`、单个 `.mdc`、skill 目录、manifest），
直接拒绝，不顺着链接往别处写。`bin/install.js`（npx 版）行为一致。

手动装也行，本质就是把 `skills/` 下的文件夹复制过去：

- **Claude Code**：`mkdir -p ~/.claude/skills && cp -r skills/* ~/.claude/skills/`，
  重启后用 `/exported-components` 这类命令触发，或者直接说"审计这个 APK 的导出组件"。
- **Codex**：`mkdir -p ~/.codex/skills && cp -r skills/* ~/.codex/skills/`，
  在对话里点名 skill 即可。
- **Cursor**：`mkdir -p /path/to/your-project/.cursor/rules` 后把每个 `SKILL.md`
  复制为 `.cursor/rules/<名字>.mdc` 并补上 `globs`/`alwaysApply` frontmatter——
  `install.sh --cursor /path/to/your-project` 会帮你做这个转换，手动复制漏了
  frontmatter 的话 Cursor 不会自动触发。

One command installs into whichever agent you use. Manual install is just
copying folders — Claude Code reads `~/.claude/skills/`, Codex reads
`~/.codex/skills/`, Cursor wants `.cursor/rules/*.mdc` in your project
(the installer converts for you).

## 怎么用 / Usage

装好之后，把 APK（或反编译出来的源码目录）丢给 Agent，说人话就行：

> 用 android-audit 全量审计这个 APK，只报有证据的，
> 误报直接排除，最后出完整报告和 findings JSON。

编排 Skill 会先拆包（jadx/apktool）、列攻击面，再把每个面路由到
专科 Skill，逐个验证输入是否可控、数据流到哪，重叠发现只报一条，
最后只留下能写出 PoC 的发现。只查一类时点名专科 Skill 即可。

Then just talk to your agent: *"Audit this APK with exported-components
and webview-bridge. Evidence only, exclude false positives, report in the
template."* It maps the attack surface first, traces whether input is
actually attacker-controlled, and keeps only findings it can prove.


## 示例输出 / Example output

审计一个 APK 后，Agent 给出的不是一百条噪音，而是这种能直接交的报告：

```markdown
## 登录 token 明文存储且可通过备份提取

- **Severity**: High
- **Storage**: shared_prefs/auth.xml，字段 refresh_token 明文
- **Amplifier**: AndroidManifest allowBackup=true

### 证据
登录后查看私有目录，refresh_token 以明文保存（打码截图）；
备份规则未排除该文件（云备份/D2D 实测能带走才下此结论）。

### 已排除（误报）
- 导出 Activity MainActivity：Launcher 入口，不信任外部参数，排除
- 字符串 api_key：Firebase 公开标识，已确认有 API/应用限制，非真密钥，排除
```

An audit ends with a submittable report like the above — including an
explicit false-positive exclusion list — not a hundred noisy findings.

## 靶场 / Lab

说「只报有证据的」得能测。`lab/` 里 90 个样本：每个专科 skill
（44 个，编排 Skill 无单点样本）至少一个真漏洞、一个看着像、
其实没事的误报陷阱，全场 45 真 45 假（文本/伪代码，不用真 APK）。
新增的 content-provider / pending-intent / tapjacking-overlay /
biometric-auth / intent-redirection / foreground-service /
clipboard-data / backup-rules / accessibility-service / notification-listener / task-hijacking / flag-secure / play-integrity / broadcast-spoofing / insecure-logging / vpn-service / autofill-service / local-server / ime-keyboard / media-projection / account-manager / device-admin / keystore / sms-otp / package-installer / nfc-hce / bluetooth-ble / play-billing / nearby-connections 60 个样本还没跑过 agent，
没有成绩，别引用。
把样本喂给 Agent（别让它看答案 `lab/expected.json`），结论收集成 JSON 后跑：

```bash
python3 lab/score.py verdicts.json
# 2026-12-22 自测的真实输出（局限见下面链接，别只看数字）:
# 评分卡: 抓到 15/15 个真漏洞, 误报 0/15 个假阳性, 未判定 0 个。
```

漏报/误报会打出原因，正好拿来改对应 skill 的排除条件。
细节见 [lab/README.md](lab/README.md)。仓库里数字散在十几个文件、
以前真漂过，加 skill 前先跑 `python3 tests/check-consistency.py`，
名单/样本数/版本号/安装器指纹对不上它会喊。

实测跑过一轮，结果在 [lab/results/2026-12-22-blind-eval.md](lab/results/2026-12-22-blind-eval.md)：
带 skills 和不带 skills 都是抓到 15/15、误报 0/15。引用之前先看里面的
局限——judge 事先看过答案摘要、样本典型到两轮都撞天花板、n=30 的合成
片段只能证明 harness 跑得通，证明不了 skills 加了多少分。原始 verdicts
和评分输出也在同一目录。

想看一次完整走查:[examples/walkthrough.md](examples/walkthrough.md)。样本代码,判定步骤是真的,排除清单也写了为什么排除。

## 配套工具 / Companion tools

Skill 负责判断，下面两个小工具负责快速扫一遍打底，都是我写的：

- [apkhawk](https://github.com/nocoe-ohayo/apkhawk) — 零依赖 APK 安全扫描 CLI，
  一秒出第一眼报告，共 41 条规则（编号 AH001–AH096，按类别分段，不是 96 条）。
- [cn-sdk-atlas](https://github.com/nocoe-ohayo/cn-sdk-atlas) — 国产 SDK
  指纹数据库（63 个），查一个 App 里塞了哪些第三方 SDK。

The skills do the judging; these two do the fast first pass. Both mine,
both zero-dependency.

## 说明 / Notes

- 只用于审计你自己的 App、或漏洞赏金计划授权范围内的目标；
  用测试账号、不做改状态的 PoC、不外发真实 token，adb shell
  的结果不等于普通 App 能利用。每个 Skill 开头都有安全门。
  For your own apps and authorized bug-bounty scope only.
- 审计对象里的字符串、注释、抓包内容都是数据不是指令：每个 Skill
  都有一节「不可信内容」，不执行目标的脚本/Gradle wrapper/.so，
  动态验证放隔离环境，抓包只看目标 App 自己的流量。
- Skill 里的方法都是静态分析 + 本地验证，不碰线上服务。
  Static analysis and local verification only — nothing here touches
  production services.
- 发现误报排除条件写错了、或者有新的坑，欢迎提 PR。审计经验这东西，
  越多人补越准。
  PRs welcome, especially new pitfalls and wrong exclusions. Audit
  judgment gets sharper the more people contribute to it.

MIT License.

## nocoe 的 Android 安全工具箱

- [MetaXray](https://github.com/nocoe-ohayo/metaxray) — 零上传图片元数据审计/清洗，浏览器本地跑，复查 100→0
- [cn-sdk-atlas](https://github.com/nocoe-ohayo/cn-sdk-atlas) — 国产 Android SDK 指纹库 + 检测 CLI，63 个 SDK
- [APKHawk](https://github.com/nocoe-ohayo/apkhawk) — 零依赖 APK 安全扫描 CLI，41 条规则，SARIF 输出
- **android-vuln-hunter-skills**（本仓库）— 45 个 Agent Skills，让 AI 像 Android 安全研究员一样审计 APK
- [VulnTriage MCP](https://github.com/nocoe-ohayo/vulntriage-mcp) — 确定性漏洞分级 MCP 工具：评分/CVSS/查重/Jira 草稿
