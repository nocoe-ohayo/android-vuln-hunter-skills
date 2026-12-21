# 目录提交文案 / Directory submissions

往各 Agent Skills 目录站提交时直接抄这里，别每次现编。
提交前确认：仓库公开、README 首屏有一行安装、16 个 `skills/*/SKILL.md`
frontmatter 的 `name`/`description` 齐全、CI validate 是绿的。

## 一句话介绍（英文，目录站通用）

> 16 Agent Skills that teach Claude Code / Codex / Cursor to audit an APK
> like an Android security researcher — evidence requirements,
> false-positive exclusions, severity guides, and report templates for
> exported components, WebView bridges, deep links, secrets, and more.

## 一句话介绍（中文）

> 16 个 Agent Skill，让 Claude Code / Codex / Cursor 像 Android 安全
> 研究员一样审计 APK：什么算证据、什么直接排除、严重程度怎么定、
> 报告怎么写，全写死了，不再报一百条误报。

## 长介绍（英文，200 词内）

AI coding agents auditing an APK report *everything*: every exported
Activity is critical, every WebView is RCE, every `api_key` string is a
leaked secret. A hundred findings, ninety false positives.

android-vuln-hunter-skills is a working Android bug hunter's audit
workflow written as 16 Agent Skills: a full-audit orchestrator plus
15 specialists — exported components, WebView/JS bridges, deep links,
cleartext traffic, certificate validation, hardcoded secrets, zip
slip, plaintext storage, Binder/IPC, FileProvider, dynamic code
loading, native .so, privacy/permissions, crypto misuse, and
auth/session lifecycle.

Every skill follows the same shape — when to use, audit workflow,
real-world pitfalls, false-positive exclusions, evidence requirements,
severity guide, and a report template that drops straight into a
bug-bounty submission. Each one starts with a safety gate: authorized
targets only, test accounts, no state-changing PoCs, and a reminder
that adb shell is not an ordinary app.

Install in one line:

```bash
npx skills add nocoe-ohayo/android-vuln-hunter-skills
# or: npx -y github:nocoe-ohayo/android-vuln-hunter-skills --all
```

MIT licensed. Works with Claude Code, Codex, and Cursor.

## 标签 / Tags

`android` `security` `apk` `vulnerability` `bug-bounty`
`claude-code` `codex` `cursor` `agent-skills` `mobile-security`

## 各目录提交方式

### skills.sh（Vercel 的 Agent Skills 目录）

没有提交表单，仓库公开 + 有人跑过一次安装就会被收录进排行榜：

```bash
npx skills add nocoe-ohayo/android-vuln-hunter-skills --list   # 先确认能列出 16 个
npx skills add nocoe-ohayo/android-vuln-hunter-skills -g -a claude-code
```

收录后每个 skill 有独立页面和自动安全审计结果，别在 SKILL.md 里
写会触发审计红旗的指令（外发数据、绕过授权之类）——安全门那段正好
是加分项。

### awesome-claude-skills 类精选列表（GitHub PR）

往列表仓库提 PR，在 Security / Development 类别下加一行（按对方
README 的格式微调字母序）：

```markdown
- [android-vuln-hunter-skills](https://github.com/nocoe-ohayo/android-vuln-hunter-skills) - 16 skills that teach Claude Code to audit an APK like an Android security researcher: evidence rules, false-positive exclusions, severity guides, report templates.
```

PR 描述模板：

```markdown
Adds android-vuln-hunter-skills, a set of 16 Agent Skills for Android
APK security auditing (exported components, WebView bridges, deep
links, secrets, IPC, native code, privacy...). Each skill includes
false-positive exclusions and evidence requirements to cut audit noise,
plus an authorization safety gate. MIT, one-line install via
`npx skills add nocoe-ohayo/android-vuln-hunter-skills`.
```

### 中文社区（掘金 / V2EX / 即刻）

标题备选：

- 我把挖 Android 漏洞的审计流程写成了 16 个 Agent Skill
- AI 审 APK 全是误报？我把研究员的判断标准写给了它

正文要点：误报痛点 → 16 个 skill 列表 → 一行安装 → 示例输出
（README 里那段报告）→ 安全门（授权边界）→ 仓库链接。
别吹「自动挖洞」，定位是「审计清单 + 判断标准」，吹过头会被喷。

## 提交检查清单

- [ ] 仓库 About 描述和 topics 已填（android / security / claude-code / agent-skills）
- [ ] README 首屏一行安装能跑（npx / curl 两种都试过）
- [ ] validate CI 绿
- [ ] 每个 SKILL.md 的 description 含触发场景（目录站靠它做搜索匹配）
- [ ] 没有把真实 token / 个人信息写进示例
