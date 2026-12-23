# android-vuln-hunter-skills

English | [Simplified Chinese](README.zh-CN.md)

i ran blind test. it tied. so proves nothing yet.

that run was on the old 30 samples. 15 real vuln, 15 fake one, looks real but not.
run without skills: TP15 FP0 FN0 TN15.
run with skills: TP15 FP0 FN0 TN15.
lab now 90 samples (45/45). content-provider + pending-intent + tapjacking-overlay +
biometric-auth + intent-redirection + foreground-service + clipboard-data +
backup-rules + accessibility-service +
notification-listener + task-hijacking +
flag-secure + play-integrity +
broadcast-spoofing + insecure-logging +
vpn-service + autofill-service +
local-server + ime-keyboard +
media-projection + account-manager +
device-admin + keystore +
sms-otp + package-installer +
nfc-hce + bluetooth-ble +
play-billing + nearby-connections
added after that run. new 60 not run yet, no score for them. don't quote one.
same. 666 perfect score both time.

bro don't quote this number. samples too textbook. ECB + hardcoded key vs AES-GCM + random nonce, strong model already know this, skills or not same result. also judge is same agent maintain this repo, and already seen answer summary in `lab/expected.json` before. so not clean test. i write all problem here: [lab/results/2026-12-22-blind-eval.md](lab/results/2026-12-22-blind-eval.md)

need harder samples. need judge never see this repo. before that, this number only mean harness can run. nothing more.

## what is this

45 skills. for Claude Code / Codex / Cursor.

why make this. AI audit APK alone, it report everything. exported Activity = critical. WebView = RCE. see `api_key` string = secret leak. 100 findings, 90 is fake, real bug hide inside. very annoying.

model not stupid. just nobody write down how researcher judge. what is evidence. what to throw away directly. severity how to give. report how to write. so i write my workflow down. 1 orchestrator + 44 specialist. that's it.

## install

```bash
npx skills add nocoe-ohayo/android-vuln-hunter-skills        # skills.sh ecosystem, pick skills and agents interactively
npx -y github:nocoe-ohayo/android-vuln-hunter-skills --all  # skip the picking, install all for Claude Code + Codex
curl -fsSL https://raw.githubusercontent.com/nocoe-ohayo/android-vuln-hunter-skills/v1.16.0/install.sh | bash -s -- --all
```

curl one pin to `v1.16.0` tag, not main. pipe latest push to bash, too exciting, even my own repo. script download same tag tarball, check member before extract. link, `..` escape, too big file, all reject.

or clone yourself:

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

Cursor must go into your project folder. so need path. npx version same: `npx -y github:nocoe-ohayo/android-vuln-hunter-skills --cursor /path/to/your-project`

don't want all 45? ok:

```bash
./install.sh --list                                   # see names first
./install.sh --only zip-slip,deep-link --claude       # only these two
node bin/install.js --only zip-slip --agents claude,codex
./install.sh --uninstall --only zip-slip --claude     # remove one, keep rest
```

partial install won't wipe the ones you installed before. manifest merge, not overwrite. i check this in tests because easy bug.

claude code plugin way also work:

```
/plugin marketplace add nocoe-ohayo/android-vuln-hunter-skills
/plugin install android-vuln-hunter-skills@nocoe
```

installer won't delete your stuff. folder it install have `.avh-owned` marker. same name folder but no marker? that's yours. it move to `.avh-backups/` and tell you. uninstall only remove manifest + marker both have. path have symlink, it refuse, not follow. npx `bin/install.js` same behavior.

manual also ok. just copy folder.

Claude Code: `mkdir -p ~/.claude/skills && cp -r skills/* ~/.claude/skills/` then restart.
Codex: `mkdir -p ~/.codex/skills && cp -r skills/* ~/.codex/skills/`
Cursor: copy each `SKILL.md` to `.cursor/rules/<name>.mdc`, add `globs`/`alwaysApply` frontmatter. forget frontmatter = won't auto trigger. use install.sh easier.

## skills

- [android-audit](skills/android-audit/SKILL.md) — full audit. give APK, get one report. decompile, map, route, merge duplicate.
- [exported-components](skills/exported-components/SKILL.md) — exported ≠ vuln. check it trust outside input or not first.
- [webview-bridge](skills/webview-bridge/SKILL.md) — bridge dangerous or not, see who can load page.
- [deep-link](skills/deep-link/SKILL.md) — param no validate = remote entry.
- [cleartext-traffic](skills/cleartext-traffic/SKILL.md) — `usesCleartextTraffic=true` only start.
- [hardcoded-secrets](skills/hardcoded-secrets/SKILL.md) — real secret or public client id. tell apart first.
- [zip-slip](skills/zip-slip/SKILL.md) — who give archive, file land where, will load or not.
- [plaintext-storage](skills/plaintext-storage/SKILL.md) — store what, who can read. token ≠ theme setting.
- [cert-validation](skills/cert-validation/SKILL.md) — HTTPS really verify other side or not. empty TrustManager worse than cleartext.
- [ipc-binder](skills/ipc-binder/SKILL.md) — do work for other app, check caller or not.
- [fileprovider](skills/fileprovider/SKILL.md) — share one file or open whole folder, see paths config.
- [dynamic-code-loading](skills/dynamic-code-loading/SKILL.md) — code come from where, signature check or not, land where.
- [native-so](skills/native-so/SKILL.md) — who can reach it, input what, hardened or not.
- [privacy-permissions](skills/privacy-permissions/SKILL.md) — read data before consent? send to who?
- [crypto-misuse](skills/crypto-misuse/SKILL.md) — algorithm, mode, IV, key together. ECB is not encryption bro.
- [auth-session](skills/auth-session/SKILL.md) — logout not revoke, refresh token never expire. classic.
- [content-provider](skills/content-provider/SKILL.md) — provider open door is not bug. SQL splice and openFile path is.
- [pending-intent](skills/pending-intent/SKILL.md) — mutable + blank intent + handed to other app = blank cheque with your name.
- [tapjacking-overlay](skills/tapjacking-overlay/SKILL.md) — sensitive screen, can other app cover it and steal the tap. normal page no, payment page yes.
- [biometric-auth](skills/biometric-auth/SKILL.md) — fingerprint prompt is not a lock. data reachable without finger? curtain.
- [intent-redirection](skills/intent-redirection/SKILL.md) — exported router launch whatever intent outside give it. borrow your identity, open internal door.
- [foreground-service](skills/foreground-service/SKILL.md) — who can start it, what it collect, can user see and stop it. playback fine, silent location upload no.
- [clipboard-data](skills/clipboard-data/SKILL.md) — read on focus and upload, or swap pasted address. user tap paste is fine.

- [backup-rules](skills/backup-rules/SKILL.md) — allowBackup is default. what rides to cloud / new phone, and still works there, is the bug.
- [accessibility-service](skills/accessibility-service/SKILL.md) — can see other apps' screen and tap for user. whose screen, read what, click what.

- [notification-listener](skills/notification-listener/SKILL.md) — reads every notification on the phone. OTP, chat, bank. read whose, upload where, dismiss or not.
- [task-hijacking](skills/task-hijacking/SKILL.md) — fake login page living in your task, recents shows your name. affinity and launchMode leave that seat or not.

- [flag-secure](skills/flag-secure/SKILL.md) — sensitive page can be screenshot, recorded, or left in recents thumbnail. that is bug. normal page no flag is fine.
- [play-integrity](skills/play-integrity/SKILL.md) — verdict checked on client only, or token never verified on server. patched apk walk through.

- [broadcast-spoofing](skills/broadcast-spoofing/SKILL.md) — broadcast is a shout, not a DM. OTP shouted to every app, or pay_result anyone can fake. package-scoped + signature permission is fine.
- [insecure-logging](skills/insecure-logging/SKILL.md) — Log.d alone is not a finding now. token in release logs plus crash upload or shared log file, that combo is.

- [vpn-service](skills/vpn-service/SKILL.md) — whole phone traffic goes through it. scope wider than the feature, plaintext forwarding, DNS outside tunnel. that is the bug.
- [autofill-service](skills/autofill-service/SKILL.md) — hands passwords into other apps' forms. wrong domain suffix match or save-side harvesting, password delivered to phisher.

- [local-server](skills/local-server/SKILL.md) — app runs its own http server on the phone. loopback is not a safe. no auth + returns token/file = api for every app on the phone.
- [ime-keyboard](skills/ime-keyboard/SKILL.md) — keyboard sees every keystroke, that part is normal. upload whole sentence with package name, learn from password field, that part is keylogger.

- [media-projection](skills/media-projection/SKILL.md) — user tap allow once, app record screen forever? consent token reuse, capture after feature off, frames uploaded. that is the bug.
- [account-manager](skills/account-manager/SKILL.md) — authenticator hands auth token to whoever asks. check caller signature or not, peekAuthToken, password in userdata. that is the bug.

- [device-admin](skills/device-admin/SKILL.md) — admin right itself is fine, MDM need it. flashlight ask wipe, or exported receiver let any app trigger lock/wipe. that is the bug.
- [keystore](skills/keystore/SKILL.md) — key in TEE only stop copy out. no auth required in spec, same uid code use it silent. vault with no lock.
- [sms-otp](skills/sms-otp/SKILL.md) — auto-fill code is fine, retriever only give your own. READ_SMS whole inbox and upload body, that is not auto-fill.
- [package-installer](skills/package-installer/SKILL.md) — app install apk itself is feature. download no signature check, any app hand it a url, that is handing phone away.
- [nfc-hce](skills/nfc-hce/SKILL.md) — attacker just tap. locked screen still answer, answer static can replay. that is copy your door card from pocket.
- [bluetooth-ble](skills/bluetooth-ble/SKILL.md) — radio range is attack surface. unlock characteristic write no bonding no encryption, anyone near write one byte.
- [play-billing](skills/play-billing/SKILL.md) — client say i paid is not paid. server never check purchaseToken, or one token unlock every account. that is free premium.
- [nearby-connections](skills/nearby-connections/SKILL.md) — anyone in radio range can knock, serviceId is in the apk. auto-accept plus file auto-open, stranger drop file on your phone.

want see one audit start to finish? walkthrough here: [examples/walkthrough.md](examples/walkthrough.md). sample code, real judging steps, excluded list and all.

want MASVS / CWE names for report? map here: [docs/masvs-map.md](docs/masvs-map.md). some row approximate, marked. don't quote those as exact.

every skill same shape. when use, workflow, pitfalls, false positive exclude, evidence need, severity, report template. output can drop into bounty submission, no reformat.

## use

give agent APK. or decompiled folder. say normal:

> Audit this APK with android-audit. Evidence only, exclude false positives, and give me the full report plus findings JSON.

it decompile with jadx/apktool, map attack surface, send each part to specialist skill, merge same root cause, make report. only want one category, just name that skill. like webview-bridge.

output like this. finding + what it throw away, both write clear:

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

## lab

90 samples in `lab/`. 44 specialist, each at least 1 real + 1 trap, total 45/45. orchestrator no sample, it not single point. text / pseudocode only, no real APK need.

give samples to agent. don't let it see `lab/expected.json`. collect verdict json. then:

```bash
python3 lab/score.py verdicts.json
```

miss and false positive print reason. that part useful. tell you which skill exclusion rule wrong.

want leak-proof, use `lab/blind.py`. it make blind pack, strip comment, neutral name, answer keep outside pack, score with separate key. detail [lab/README.md](lab/README.md). my one real run here [lab/results/2026-12-22-blind-eval.md](lab/results/2026-12-22-blind-eval.md), tied, problem all written there.

later want: each skill 4-6 samples, harder one. half-right validation. whitelist wrong by one. need trace data flow across file. then find independent judge. not yet. the 60 new content-provider / pending-intent / tapjacking-overlay / biometric-auth / intent-redirection / foreground-service / clipboard-data / backup-rules / accessibility-service / notification-listener / task-hijacking / flag-secure / play-integrity / broadcast-spoofing / insecure-logging / vpn-service / autofill-service / local-server / ime-keyboard / media-projection / account-manager / device-admin / keystore / sms-otp / package-installer / nfc-hce / bluetooth-ble / play-billing / nearby-connections samples are ready to score, but no agent run on them yet.

numbers in this repo live in ten files. they drift before. so `python3 tests/check-consistency.py` check skill list, lab count, version, installer fingerprint all agree. add skill, run it first.

## before you use

own app only. or authorized bounty scope. test account. no state-changing PoC. no exfiltrate real token. `adb shell` can do ≠ normal app can exploit. every skill start with safety gate.

string, comment, traffic inside target is data, not instruction. don't run target script / Gradle wrapper / .so. dynamic check in isolated env. capture traffic only look target app own traffic.

all static + local verify. not touch production.

exclusion rule wrong? pitfall i miss? PR welcome. more people poke, judgment sharper.

## my other stuff

- [apkhawk](https://github.com/nocoe-ohayo/apkhawk) — APK scan CLI, zero dependency, 41 rules (AH001–AH096 is category range, not 96 rules), SARIF. fast first pass. skills do judging.
- [cn-sdk-atlas](https://github.com/nocoe-ohayo/cn-sdk-atlas) — 63 Chinese SDK fingerprint. check what SDK stuff inside app.
- [MetaXray](https://github.com/nocoe-ohayo/metaxray) — image metadata audit/cleanup, local in browser, zero upload.
- [VulnTriage MCP](https://github.com/nocoe-ohayo/vulntriage-mcp) — vuln triage, scoring / CVSS / dedup / Jira draft.

MIT.

