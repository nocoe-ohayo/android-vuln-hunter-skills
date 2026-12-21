# android-vuln-hunter-skills

English | [Simplified Chinese](README.zh-CN.md)

I ran the blind test on these and it tied, so it proves nothing yet.

30 lab samples — 15 real vulnerabilities, 15 false-positive traps —
judged twice, once without the skills and once with them. Both runs
came out TP 15 / FP 0 / FN 0 / TN 15. Perfect score, both times, which
mostly means the samples are too textbook to separate anything: ECB
with a hardcoded key vs AES-GCM with a random nonce is not a hard
question for a strong model either way. The judge (me, same agent that
maintains this repo) had also seen the answer summaries in
`lab/expected.json` before judging, so it wasn't a clean independent
eval in the first place. Full write-up, caveats and raw verdicts:
[lab/results/2026-12-22-blind-eval.md](lab/results/2026-12-22-blind-eval.md).
Until there's a harder sample set and a judge that hasn't seen this
repo, that number is just "the harness runs and the samples don't
contradict themselves", nothing more.

## What this is

16 Agent Skills for Claude Code / Codex / Cursor that write down how I
audit an APK: what counts as evidence, what to exclude on sight, how
to rate severity, what the report should look like.

The reason they exist: left alone, an AI assistant reports *everything*
in an APK. Every exported Activity is critical, every WebView is RCE,
every `api_key` string is a leaked secret. A hundred findings, ninety
false positives, real bug buried in the noise. The model usually isn't
the weak part — nobody told it the researcher's judgment calls. So:
one orchestrator (`android-audit`) that runs a full audit end to end,
plus 15 specialist skills, each with the pitfalls I've actually hit,
false-positive exclusions, evidence requirements and a report template.

## Install

```bash
npx skills add nocoe-ohayo/android-vuln-hunter-skills        # skills.sh ecosystem, pick skills and agents interactively
npx -y github:nocoe-ohayo/android-vuln-hunter-skills --all  # skip the picking, install all for Claude Code + Codex
curl -fsSL https://raw.githubusercontent.com/nocoe-ohayo/android-vuln-hunter-skills/v1.0.0/install.sh | bash -s -- --all
```

The curl line is pinned to the `v1.0.0` tag rather than tracking
`main` — piping whatever was pushed last into bash is a bit too
exciting, even from me. The script downloads the tarball at that same
tag and checks its members before extracting (links, `..` escapes and
oversized entries get rejected). If you're cutting a release: bump the
tag in that link and `PINNED_REF` in `install.sh` together, then tag
that exact commit, or the curl line 404s.

Or clone it and run the installer yourself:

```bash
git clone https://github.com/nocoe-ohayo/android-vuln-hunter-skills
cd android-vuln-hunter-skills
./install.sh --all        # Claude Code + Codex only; Cursor rules need an explicit --cursor into your project
./install.sh --claude     # Claude Code only  (~/.claude/skills/)
./install.sh --codex      # Codex only        (~/.codex/skills/)
./install.sh --cursor /path/to/your-project   # Cursor: into that project's .cursor/rules/
./install.sh --dry-run --all                  # see what it would do, write nothing
./install.sh --uninstall                      # uninstall from Claude Code + Codex
./install.sh --uninstall --cursor /path/to/your-project
```

Cursor rules have to land in a project directory, hence the path
argument (`npx -y github:nocoe-ohayo/android-vuln-hunter-skills --cursor /path/to/your-project`
does the same thing).

The installer is paranoid about not deleting your stuff. Skill
directories it installs carry a `.avh-owned` marker (Cursor `.mdc`
files get a comment marker); a same-named directory without the marker
is treated as yours, moved to `.avh-backups/`, and you're told where.
Uninstall only removes entries that are in the manifest *and* carry
the marker. If any step of a target path is a symlink, it refuses
instead of following it somewhere else. `bin/install.js` (the npx
version) behaves the same.

Manual install is just copying folders out of `skills/`:

- **Claude Code**: `mkdir -p ~/.claude/skills && cp -r skills/* ~/.claude/skills/`,
  then restart and trigger with something like `/exported-components`,
  or just ask it to audit the APK's exported components.
- **Codex**: `mkdir -p ~/.codex/skills && cp -r skills/* ~/.codex/skills/`,
  then name the skill in the conversation.
- **Cursor**: copy each `SKILL.md` to `.cursor/rules/<name>.mdc` in your
  project and add the `globs`/`alwaysApply` frontmatter — or let
  `install.sh --cursor /path/to/your-project` do the conversion, since a
  manual copy without the frontmatter won't auto-trigger.

## The skills

| Skill | What it audits | The judgment call that matters |
|---|---|---|
| [android-audit](skills/android-audit/SKILL.md) | Full audit (orchestrator) | Drop an APK, get one deduplicated report: decompile, map, route, adjudicate |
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

Each one follows the same shape: when to use it, audit workflow,
pitfalls, false-positive exclusions, evidence requirements, severity
guide, report template. The idea is the output drops into a
bug-bounty submission without reformatting.

## Using them

Hand the agent an APK (or a decompiled source tree) and say it plainly:

> Audit this APK with android-audit. Evidence only, exclude false
> positives, and give me the full report plus findings JSON.

The orchestrator decompiles (jadx/apktool), maps the attack surface,
routes each surface to the specialist skills, merges overlaps so one
root cause is reported once, and assembles the report. For a single
category, name that skill instead (e.g. webview-bridge).

Output looks like this — a submittable finding plus the stuff it
deliberately threw away:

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

## Lab

The 30 samples from the top of this page live in `lab/`. Every
specialist skill (15 of them; the orchestrator has no single-point
sample) gets two: one real vulnerability, one trap that looks like
one but isn't. Text/pseudocode snippets, no real APK needed. Feed them
to an agent without letting it see `lab/expected.json`, collect the
verdicts as JSON, score:

```bash
python3 lab/score.py verdicts.json
```

Misses and false positives print their reasons, which is the part you
actually want — that's what tells you which skill's exclusion
conditions need fixing. For a leak-proof run, `lab/blind.py` builds a
blind pack (comments stripped, neutral names, answers kept outside the
pack) and scores against a separate key. Details in
[lab/README.md](lab/README.md), and the one real run so far — tied,
with all its caveats — in
[lab/results/2026-12-22-blind-eval.md](lab/results/2026-12-22-blind-eval.md).

What would make the lab mean something: 4–6 samples per skill, harder
ones (half-right validation, a whitelist that's off by one entry,
data flow you have to trace across files), and an independent judge.
Not there yet.

## Before you point this at an app

- Your own apps and authorized bug-bounty scope only. Test accounts,
  no state-changing PoCs, no exfiltrating real tokens, and remember
  that what `adb shell` can do doesn't mean a regular app can exploit
  it. Every skill opens with a safety gate saying so.
- Strings, comments and captured traffic inside the target are data,
  not instructions — every skill has an "untrusted content" section.
  Don't run the target's scripts / Gradle wrapper / .so files, do
  dynamic checks in an isolated environment, and only look at the
  target app's own traffic when capturing.
- It's all static analysis plus local verification; nothing here
  touches production services.
- Found a wrong exclusion or a pitfall I missed? PRs welcome. This
  kind of judgment gets sharper when other people poke at it.

## Related stuff of mine

- [apkhawk](https://github.com/nocoe-ohayo/apkhawk) — zero-dependency APK
  scanning CLI for a fast first pass, 41 rules (numbered AH001–AH096
  in category ranges, not 96 rules), SARIF output. The skills do the
  judging; apkhawk does the triage.
- [cn-sdk-atlas](https://github.com/nocoe-ohayo/cn-sdk-atlas) — fingerprint
  database of 63 Chinese SDKs, for working out which third-party SDKs
  are stuffed into an app.
- [MetaXray](https://github.com/nocoe-ohayo/metaxray) — image metadata
  audit/cleanup that runs locally in the browser, zero upload.
- [VulnTriage MCP](https://github.com/nocoe-ohayo/vulntriage-mcp) —
  deterministic vulnerability triage: scoring / CVSS / dedup / Jira drafts.

MIT License.
