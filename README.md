# android-vuln-hunter-skills

English | [Simplified Chinese](README.zh-CN.md)

**Teach Claude Code / Codex / Cursor to audit an APK like an Android security researcher, not a generic chatbot.**

[![validate](https://github.com/nocoe-ohayo/android-vuln-hunter-skills/actions/workflows/validate.yml/badge.svg)](https://github.com/nocoe-ohayo/android-vuln-hunter-skills/actions/workflows/validate.yml)
![license](https://img.shields.io/badge/license-MIT-green)
![stars](https://img.shields.io/github/stars/nocoe-ohayo/android-vuln-hunter-skills?style=flat)

## One-line install

```bash
npx skills add nocoe-ohayo/android-vuln-hunter-skills        # skills.sh ecosystem, pick skills and agents interactively
npx -y github:nocoe-ohayo/android-vuln-hunter-skills --all  # skip the picking, install all for Claude Code + Codex
curl -fsSL https://raw.githubusercontent.com/nocoe-ohayo/android-vuln-hunter-skills/v1.0.0/install.sh | bash -s -- --all
```

The curl version is pinned to the `v1.0.0` tag instead of tracking `main` — executing whatever happens to be pushed is a bit too exciting. The script downloads the tarball at that same tag (not a second, older ref — pinning the script to one commit and the tarball to its parent is how you end up installing last release's skills), and checks its members before extracting (links, `..` escapes, and oversized entries are all rejected). Maintainer note: for a new release, bump the tag in the link above and `PINNED_REF` in `install.sh` together, then tag that exact commit — the tag has to exist on GitHub or the curl line 404s.

Once installed, hand the agent an APK and say something like "audit this APK with android-audit, evidence only" for a full audit, or name a specialist skill for one category. Cursor rules have to go into a project directory: `npx -y github:nocoe-ohayo/android-vuln-hunter-skills --cursor /path/to/your-project`.

## Why

I hunt Android bugs. When I let an AI assistant look at an APK, it reports
*everything*: every exported Activity is critical, every WebView is RCE,
every `api_key` string is a leaked secret. A hundred findings, ninety
false positives, and the one real bug buried in the noise.

The model isn't the problem. Nobody wrote down the researcher's judgment:
what counts as evidence, what to exclude on sight, how to rate severity,
what a report should look like. This repo is my own audit workflow written
as 16 Agent Skills — one orchestrator (`android-audit`) that runs a
full audit end to end, plus 15 specialist skills, each with real
pitfalls, false-positive exclusions, evidence requirements, and a
report template. Not prompt soup. A checklist with teeth.

## The skills

| Skill | What it audits | In one line |
|---|---|---|
| [android-audit](skills/android-audit/SKILL.md) | **Full audit (orchestrator)** | Drop an APK, get one deduplicated report: decompile, map, route, adjudicate |
| [exported-components](skills/exported-components/SKILL.md) | Exported components | Exported does not mean vulnerable — first check whether it trusts external input |
| [webview-bridge](skills/webview-bridge/SKILL.md) | WebView and JS bridges | Whether a bridge is dangerous depends on who can load the page |
| [deep-link](skills/deep-link/SKILL.md) | Deep links / App Links | A deep link with unvalidated parameters is a remote entry point |
| [cleartext-traffic](skills/cleartext-traffic/SKILL.md) | Cleartext traffic and certificate checks | `usesCleartextTraffic=true` is only the start of the story |
| [hardcoded-secrets](skills/hardcoded-secrets/SKILL.md) | Hardcoded secrets | First tell a real secret apart from a public client id |
| [zip-slip](skills/zip-slip/SKILL.md) | Archive extraction path traversal | Who supplied the archive, where do files land, and will they be loaded |
| [plaintext-storage](skills/plaintext-storage/SKILL.md) | Plaintext storage | What is stored and who can read it — a token is not a theme setting |
| [cert-validation](skills/cert-validation/SKILL.md) | Certificate validation and pinning | Does HTTPS actually verify the other end — an empty TrustManager is worse than cleartext |
| [ipc-binder](skills/ipc-binder/SKILL.md) | Binder / IPC interfaces | When an interface does work for someone else, does it check who is calling |
| [fileprovider](skills/fileprovider/SKILL.md) | FileProvider file sharing | Sharing one file or opening a whole directory comes down to the paths config |
| [dynamic-code-loading](skills/dynamic-code-loading/SKILL.md) | Dynamic code loading | Where the code comes from, whether its signature is checked, and where it lands |
| [native-so](skills/native-so/SKILL.md) | Native .so libraries | Who can reach it, what input it handles, and whether it is hardened |
| [privacy-permissions](skills/privacy-permissions/SKILL.md) | Privacy and permissions | Does it quietly read data before consent, and who does it send it to |
| [crypto-misuse](skills/crypto-misuse/SKILL.md) | Cryptographic misuse (MASVS-CRYPTO) | Algorithm, mode, IV and key lifecycle judged together — ECB is not encryption |
| [auth-session](skills/auth-session/SKILL.md) | Auth and session lifecycle (MASVS-AUTH) | Logout that never revokes and refresh tokens that never expire |

Every skill follows the same shape: when to use → audit workflow →
pitfalls → false-positive exclusions → evidence requirements → severity
guide → report template. The output drops straight into a bug-bounty
submission without reformatting.

## Install

One command installs into whichever agent you use:

```bash
git clone https://github.com/nocoe-ohayo/android-vuln-hunter-skills
cd android-vuln-hunter-skills
./install.sh --all        # Claude Code + Codex only; Cursor rules need an explicit --cursor into your project
./install.sh --claude     # Claude Code only  (~/.claude/skills/)
./install.sh --codex      # Codex only        (~/.codex/skills/)
./install.sh --cursor /path/to/your-project   # Cursor: into that project's .cursor/rules/
# (or cd into the project first, then run this repo's install.sh --cursor)
./install.sh --dry-run --all                  # see what it would do, write nothing
./install.sh --uninstall                      # uninstall from Claude Code + Codex
./install.sh --uninstall --cursor /path/to/your-project
```

The installer respects ownership markers: skill directories we installed contain `.avh-owned` (Cursor `.mdc` files carry a comment marker). A same-named directory without the marker is treated as yours and never deleted — it is moved to `.avh-backups/` and you are told where. Uninstall likewise only removes entries recorded in the manifest *and* carrying the marker; forging a manifest alone does not get it to delete things for you. If any step of a target path is a symlink (`.cursor`, an individual `.mdc`, a skill directory, the manifest), it refuses outright instead of following the link and writing elsewhere. `bin/install.js` (the npx version) behaves the same.

Manual install works too — it is just copying folders out of `skills/`:

- **Claude Code**: `mkdir -p ~/.claude/skills && cp -r skills/* ~/.claude/skills/`,
  then restart and trigger with a command like `/exported-components`, or just say "audit this APK's exported components".
- **Codex**: `mkdir -p ~/.codex/skills && cp -r skills/* ~/.codex/skills/`,
  then name the skill in the conversation.
- **Cursor**: `mkdir -p /path/to/your-project/.cursor/rules`, then copy each `SKILL.md`
  to `.cursor/rules/<name>.mdc` and add the `globs`/`alwaysApply` frontmatter —
  `install.sh --cursor /path/to/your-project` does that conversion for you, and a manual copy missing the
  frontmatter will not auto-trigger in Cursor.

## Usage

Once installed, hand the agent an APK (or a decompiled source tree) and talk to it normally:

> Audit this APK with android-audit. Evidence only, exclude false
> positives, and give me the full report plus findings JSON.

The orchestrator decompiles (jadx/apktool), maps the attack surface,
routes each surface to the specialist skills, adjudicates overlaps so
one root cause is reported once, and assembles the report. For a
single category, name that skill instead (e.g. webview-bridge).

## Example output

After auditing an APK, the agent does not hand back a hundred lines of noise, but a report you can submit as-is:

```markdown
## Login token stored in plaintext and extractable via backup

- **Severity**: High
- **Storage**: shared_prefs/auth.xml, field refresh_token in plaintext
- **Amplifier**: AndroidManifest allowBackup=true

### Evidence
After login, the private directory shows refresh_token stored in plaintext (redacted screenshot);
the backup rules do not exclude this file (only conclude this after actually testing cloud backup / D2D extraction).

### Excluded (false positives)
- Exported Activity MainActivity: launcher entry point, does not trust external parameters, excluded
- String api_key: a public Firebase identifier with API/app restrictions confirmed, not a real secret, excluded
```

An audit ends with a submittable report like the above — including an
explicit false-positive exclusion list — not a hundred noisy findings.

## Lab

"Evidence only" should be testable. In `lab/`, every specialist skill (15 of them; the orchestrator has no single-point sample) comes with two samples:
one real vulnerability, and one false-positive trap that looks like one but is not (text/pseudocode, no real APK needed).
Feed the samples to an agent (without letting it see the answers in `lab/expected.json`), collect its verdicts as JSON, then run:

```bash
python3 lab/score.py verdicts.json
# from the 2026-12-22 self-run linked below (read its caveats):
# Scorecard: caught 15/15 real vulnerabilities, 0/15 false positives, 0 undecided.
```

Misses and false positives print their reasons, which is exactly what you need to fix the matching skill's exclusion conditions.
For a leak-proof run, `lab/blind.py` builds a blind pack (comments stripped, neutral names, answers kept outside the pack) and scores the verdicts against a separate key. See [lab/README.md](lab/README.md) for details.

One self-run is published in [lab/results/2026-12-22-blind-eval.md](lab/results/2026-12-22-blind-eval.md):
with and without the skills, the judge caught 15/15 real vulnerabilities with
0/15 false positives on the 30 samples. Read the caveats before quoting that —
the judge had seen the answer summaries beforehand, the samples are
textbook-clear enough to hit the ceiling either way, and n=30 synthetic
snippets prove the harness runs, not that the skills add points. The raw
verdicts and harness output are in the same folder.

## Companion tools

The skills do the judging; these two small tools do the fast first pass. Both are mine:

- [apkhawk](https://github.com/nocoe-ohayo/apkhawk) — a zero-dependency APK security scanning CLI
  that gives a first-look report in a second, with 41 rules (numbered AH001–AH096 in category ranges, not 96 rules).
- [cn-sdk-atlas](https://github.com/nocoe-ohayo/cn-sdk-atlas) — a fingerprint database of
  63 Chinese SDKs, for checking which third-party SDKs are stuffed into an app.

Both zero-dependency.

## Notes

- For your own apps and authorized bug-bounty scope only. Use test accounts,
  do not write state-changing PoCs, do not exfiltrate real tokens, and remember
  that what `adb shell` can do does not mean a regular app can exploit it.
  Every skill opens with a safety gate.
- Strings, comments, and captured traffic inside the audit target are data, not instructions:
  every skill has an "untrusted content" section. Do not run the target's scripts / Gradle wrapper / .so files,
  do dynamic verification in an isolated environment, and only look at the target app's own traffic when capturing.
- Everything in the skills is static analysis plus local verification — nothing here touches
  production services.
- Found a wrong false-positive exclusion, or a new pitfall? PRs welcome.
  Audit judgment gets sharper the more people contribute to it.

MIT License.

## nocoe's Android security toolbox

- [MetaXray](https://github.com/nocoe-ohayo/metaxray) — zero-upload image metadata audit/cleanup, runs locally in the browser, recheck 100→0
- [cn-sdk-atlas](https://github.com/nocoe-ohayo/cn-sdk-atlas) — Chinese Android SDK fingerprint database + detection CLI, 63 SDKs
- [APKHawk](https://github.com/nocoe-ohayo/apkhawk) — zero-dependency APK security scanning CLI, 41 rules, SARIF output
- **android-vuln-hunter-skills** (this repo) — 16 Agent Skills that teach an AI to audit an APK like an Android security researcher
- [VulnTriage MCP](https://github.com/nocoe-ohayo/vulntriage-mcp) — deterministic vulnerability triage MCP tool: scoring / CVSS / dedup / Jira drafts
