#!/usr/bin/env bash
# install.sh / bin/install.js 回归测试。跑法: bash tests/test-install.sh
# 全程用临时 HOME，不碰你真实的 ~/.claude。
set -euo pipefail
REPO="$(cd "$(dirname "$0")/.." && pwd -P)"
WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT
pass() { echo "ok - $1"; }

# 1. --all 在普通项目目录跑：只装 home，不往当前目录塞 .cursor
export HOME="$WORK/home1"; mkdir -p "$HOME" "$WORK/proj1"
(cd "$WORK/proj1" && "$REPO/install.sh" --all >/dev/null)
test "$(ls "$HOME/.claude/skills" | wc -l)" -eq 45
test "$(ls "$HOME/.codex/skills" | wc -l)" -eq 45
test ! -e "$WORK/proj1/.cursor"
pass "--all 只装 Claude+Codex，不塞当前目录"

# 2. --all 在仓库目录跑也不生成 .cursor
export HOME="$WORK/home2"; mkdir -p "$HOME"
(cd "$REPO" && ./install.sh --all >/dev/null)
test ! -e "$REPO/.cursor"
pass "--all 在仓库目录不生成 .cursor"

# 3. curl 版遇上用户自己的 skills/：不能把人家的装进去报成功。
#    用假 curl 喂本地 tarball，模拟下载。
export HOME="$WORK/home3"; mkdir -p "$HOME" "$WORK/userproj/skills/my-own-skill" "$WORK/fakebin"
echo "---" > "$WORK/userproj/skills/my-own-skill/SKILL.md"
echo "name: my-own-skill" >> "$WORK/userproj/skills/my-own-skill/SKILL.md"
tar -czf "$WORK/repo.tar.gz" -C "$(dirname "$REPO")" --exclude=.git "$(basename "$REPO")"
printf '#!/bin/sh\ncat "%s/repo.tar.gz"\n' "$WORK" > "$WORK/fakebin/curl"
chmod +x "$WORK/fakebin/curl"
cp "$REPO/install.sh" "$WORK/userproj/install.sh"
(cd "$WORK/userproj" && PATH="$WORK/fakebin:$PATH" bash install.sh --claude >/dev/null)
test "$(ls "$HOME/.claude/skills" | wc -l)" -eq 45
test ! -e "$HOME/.claude/skills/my-own-skill"
test -f "$HOME/.claude/skills/exported-components/SKILL.md"
pass "curl 版不误装用户自己的 skills/"

# 4. 没参数/坏参数：报错退出，且不下载（假 curl 被调用就留痕）
printf '#!/bin/sh\ntouch "%s/curl-called"\nexit 1\n' "$WORK" > "$WORK/fakebin/curl"
chmod +x "$WORK/fakebin/curl"
if (cd "$WORK/userproj" && PATH="$WORK/fakebin:$PATH" bash install.sh 2>/dev/null); then
  echo "FAIL: 无参应该报错"; exit 1
fi
if (cd "$WORK/userproj" && PATH="$WORK/fakebin:$PATH" bash install.sh --bogus 2>/dev/null); then
  echo "FAIL: 坏参数应该报错"; exit 1
fi
test ! -e "$WORK/curl-called"
pass "参数先验，不下载不误装"

# 5. 升级清理僵尸：带我们标记的旧 skill、skill 目录里的旧文件都要清；
#    没标记的哪怕写进 manifest（伪造的）也不能删，用户自己的 skill 不能动。
export HOME="$WORK/home5"; mkdir -p "$HOME"
"$REPO/install.sh" --claude >/dev/null
mkdir -p "$HOME/.claude/skills/removed-old-skill" "$HOME/.claude/skills/users-own"
echo x > "$HOME/.claude/skills/removed-old-skill/SKILL.md"
printf 'android-vuln-hunter-skills\nskill=removed-old-skill\n' \
  > "$HOME/.claude/skills/removed-old-skill/.avh-owned"
echo x > "$HOME/.claude/skills/users-own/SKILL.md"
echo x > "$HOME/.claude/skills/exported-components/STALE.txt"
echo "removed-old-skill" >> "$HOME/.claude/skills/.android-vuln-hunter-skills.manifest"
echo "users-own" >> "$HOME/.claude/skills/.android-vuln-hunter-skills.manifest"
"$REPO/install.sh" --claude >/dev/null
test ! -e "$HOME/.claude/skills/removed-old-skill"
test ! -e "$HOME/.claude/skills/exported-components/STALE.txt"
test -f "$HOME/.claude/skills/users-own/SKILL.md"
pass "升级清带标记的僵尸，伪造 manifest 删不掉用户 skill"

# 6. install.js 同样脾气：--all 不塞 .cursor，坏参数先验
export HOME="$WORK/home6"; mkdir -p "$HOME" "$WORK/proj6"
(cd "$WORK/proj6" && node "$REPO/bin/install.js" --all >/dev/null)
test "$(ls "$HOME/.claude/skills" | wc -l)" -eq 45
test ! -e "$WORK/proj6/.cursor"
if node "$REPO/bin/install.js" --claude --bogus >/dev/null 2>&1; then
  echo "FAIL: install.js 坏参数应该报错"; exit 1
fi
pass "install.js --all 与坏参数行为一致"

# 7. --cursor 快乐路径 + 显式装进仓库要报错
mkdir -p "$WORK/proj7"
"$REPO/install.sh" --cursor "$WORK/proj7" >/dev/null
test "$(ls "$WORK/proj7/.cursor/rules/"*.mdc | wc -l)" -eq 45
if (cd "$REPO" && ./install.sh --cursor >/dev/null 2>&1); then
  echo "FAIL: --cursor 装进仓库应该报错"; exit 1
fi
pass "--cursor 正常，装进仓库被拦"


# 8. 符号链接拒绝覆盖（install.sh）：.cursor、单个 .mdc、manifest、
#    home 里的 skill 目录，任一是链接就整单拒绝且什么都不写。
mkdir -p "$WORK/proj8" "$WORK/elsewhere8"
ln -s "$WORK/elsewhere8" "$WORK/proj8/.cursor"
if "$REPO/install.sh" --cursor "$WORK/proj8" >/dev/null 2>&1; then
  echo "FAIL: .cursor 是符号链接应该拒绝"; exit 1
fi
test -z "$(ls -A "$WORK/elsewhere8")"
mkdir -p "$WORK/proj8b/.cursor/rules"
echo victim > "$WORK/victim8.txt"
ln -s "$WORK/victim8.txt" "$WORK/proj8b/.cursor/rules/zip-slip.mdc"
if "$REPO/install.sh" --cursor "$WORK/proj8b" >/dev/null 2>&1; then
  echo "FAIL: .mdc 是符号链接应该拒绝"; exit 1
fi
test "$(cat "$WORK/victim8.txt")" = victim
test "$(ls "$WORK/proj8b/.cursor/rules" | wc -l)" -eq 1
export HOME="$WORK/home8"; mkdir -p "$HOME/.claude/skills" "$WORK/elsewhere8b"
ln -s "$WORK/elsewhere8b" "$HOME/.claude/skills/deep-link"
if "$REPO/install.sh" --claude >/dev/null 2>&1; then
  echo "FAIL: skill 目录是符号链接应该拒绝"; exit 1
fi
test -z "$(ls -A "$WORK/elsewhere8b")"
test "$(ls "$HOME/.claude/skills" | wc -l)" -eq 1
rm "$HOME/.claude/skills/deep-link"
ln -s "$WORK/victim8.txt" "$HOME/.claude/skills/.android-vuln-hunter-skills.manifest"
if "$REPO/install.sh" --claude >/dev/null 2>&1; then
  echo "FAIL: manifest 是符号链接应该拒绝"; exit 1
fi
test "$(cat "$WORK/victim8.txt")" = victim
pass "install.sh 符号链接一律拒绝，链接目标没被写"

# 9. 符号链接拒绝覆盖（install.js 同样脾气）
export HOME="$WORK/home9"; mkdir -p "$HOME/.codex/skills" "$WORK/elsewhere9"
ln -s "$WORK/elsewhere9" "$HOME/.codex/skills/webview-bridge"
if node "$REPO/bin/install.js" --codex >/dev/null 2>&1; then
  echo "FAIL: install.js skill 目录是符号链接应该拒绝"; exit 1
fi
test -z "$(ls -A "$WORK/elsewhere9")"
mkdir -p "$WORK/proj9/.cursor"
ln -s "$WORK/elsewhere9" "$WORK/proj9/.cursor/rules"
if node "$REPO/bin/install.js" --cursor "$WORK/proj9" >/dev/null 2>&1; then
  echo "FAIL: install.js .cursor/rules 是符号链接应该拒绝"; exit 1
fi
test -z "$(ls -A "$WORK/elsewhere9")"
pass "install.js 符号链接一律拒绝"

# 10. 所有权标记：同名但没标记的 skill 不静默删，挪去备份；.mdc 同理。
export HOME="$WORK/home10"
mkdir -p "$HOME/.claude/skills/exported-components"
echo mine > "$HOME/.claude/skills/exported-components/keep.txt"
echo mine > "$HOME/.claude/skills/exported-components/SKILL.md"
"$REPO/install.sh" --claude >/dev/null
grep -q "^name: exported-components" "$HOME/.claude/skills/exported-components/SKILL.md"
ls "$HOME"/.claude/skills/.avh-backups/exported-components.*/keep.txt >/dev/null
mkdir -p "$WORK/proj10/.cursor/rules"
echo mine > "$WORK/proj10/.cursor/rules/zip-slip.mdc"
"$REPO/install.sh" --cursor "$WORK/proj10" >/dev/null
grep -q "avh-owned: android-vuln-hunter-skills/zip-slip" "$WORK/proj10/.cursor/rules/zip-slip.mdc"
ls "$WORK"/proj10/.cursor/rules/.avh-backups/zip-slip.mdc.* >/dev/null
pass "没标记的同名 skill/.mdc 备份保留，不静默覆盖"

# 11. --uninstall：只删 manifest 记着且带标记的，用户 skill 和备份都留。
mkdir -p "$HOME/.claude/skills/users-own"
echo x > "$HOME/.claude/skills/users-own/SKILL.md"
echo "users-own" >> "$HOME/.claude/skills/.android-vuln-hunter-skills.manifest"
"$REPO/install.sh" --uninstall --claude >/dev/null
test ! -e "$HOME/.claude/skills/exported-components"
test -f "$HOME/.claude/skills/users-own/SKILL.md"
ls "$HOME"/.claude/skills/.avh-backups/exported-components.*/keep.txt >/dev/null
"$REPO/install.sh" --uninstall --cursor "$WORK/proj10" >/dev/null
test ! -e "$WORK/proj10/.cursor/rules/zip-slip.mdc"
test ! -e "$WORK/proj10/.cursor/rules/.android-vuln-hunter-skills.manifest"
ls "$WORK"/proj10/.cursor/rules/.avh-backups/zip-slip.mdc.* >/dev/null
pass "--uninstall 只删带标记的，用户东西和备份都留"

# 12. --dry-run 不落盘；install.js 的 uninstall/dry-run 同样行为。
export HOME="$WORK/home12"; mkdir -p "$HOME"
out="$("$REPO/install.sh" --dry-run --all)"
case "$out" in *"[dry-run]"*) ;; *) echo "FAIL: dry-run 没打印计划"; exit 1 ;; esac
test ! -e "$HOME/.claude"
test ! -e "$HOME/.codex"
"$REPO/install.sh" --dry-run --cursor "$WORK/proj12-new" >/dev/null
test ! -e "$WORK/proj12-new"
node "$REPO/bin/install.js" --all >/dev/null
node "$REPO/bin/install.js" --dry-run --uninstall >/dev/null
test -f "$HOME/.claude/skills/exported-components/SKILL.md"
node "$REPO/bin/install.js" --uninstall --codex >/dev/null
test ! -e "$HOME/.codex/skills/exported-components"
test -f "$HOME/.claude/skills/exported-components/SKILL.md"
node "$REPO/bin/install.js" --uninstall >/dev/null
test ! -e "$HOME/.claude/skills/exported-components"
pass "--dry-run 不落盘，install.js uninstall 行为一致"

# 13. curl 下载的 tarball 验货：带符号链接成员、../ 逃逸成员都拒绝安装。
export HOME="$WORK/home13"; mkdir -p "$HOME" "$WORK/userproj13" "$WORK/evil13/pkg"
ln -s /etc/passwd "$WORK/evil13/pkg/link"
tar -czf "$WORK/evil-link.tar.gz" -C "$WORK/evil13" pkg
printf '#!/bin/sh\ncat "%s/evil-link.tar.gz"\n' "$WORK" > "$WORK/fakebin/curl"
chmod +x "$WORK/fakebin/curl"
cp "$REPO/install.sh" "$WORK/userproj13/install.sh"
if (cd "$WORK/userproj13" && PATH="$WORK/fakebin:$PATH" bash install.sh --claude >/dev/null 2>&1); then
  echo "FAIL: tarball 带符号链接成员应该拒绝"; exit 1
fi
test ! -e "$HOME/.claude"
python3 - "$WORK" <<'PYEOF'
import io, sys, tarfile
work = sys.argv[1]
with tarfile.open(f"{work}/evil-dotdot.tar.gz", "w:gz") as tar:
    data = b"pwned"
    info = tarfile.TarInfo("../evil.txt")
    info.size = len(data)
    tar.addfile(info, io.BytesIO(data))
PYEOF
printf '#!/bin/sh\ncat "%s/evil-dotdot.tar.gz"\n' "$WORK" > "$WORK/fakebin/curl"
chmod +x "$WORK/fakebin/curl"
if (cd "$WORK/userproj13" && PATH="$WORK/fakebin:$PATH" bash install.sh --claude >/dev/null 2>&1); then
  echo "FAIL: tarball 带 ../ 成员应该拒绝"; exit 1
fi
test ! -e "$HOME/.claude"
pass "curl tarball 成员验货：链接和 .. 逃逸都拒绝"

# 14. 每个 SKILL.md 都有不可信内容一节；靶场完整且评分卡能跑。
for f in "$REPO"/skills/*/SKILL.md; do
  grep -q "不可信内容" "$f" || { echo "FAIL: $f 缺不可信内容一节"; exit 1; }
done
python3 "$REPO/lab/score.py" --check >/dev/null
python3 - "$REPO" "$WORK" <<'PYEOF'
import json, sys
repo, work = sys.argv[1], sys.argv[2]
samples = json.load(open(f"{repo}/lab/expected.json"))["samples"]
json.dump({s["file"]: s["verdict"] for s in samples}, open(f"{work}/perfect.json", "w"))
json.dump({s["file"]: "vuln" for s in samples}, open(f"{work}/allvuln.json", "w"))
PYEOF
out="$(python3 "$REPO/lab/score.py" --strict "$WORK/perfect.json")"
case "$out" in *"抓到 45/45"*"误报 0/45"*) ;; *) echo "FAIL: 完美答卷评分不对: $out"; exit 1 ;; esac
out="$(python3 "$REPO/lab/score.py" "$WORK/allvuln.json")"
case "$out" in *"抓到 45/45"*"误报 45/45"*) ;; *) echo "FAIL: 全报漏洞评分不对: $out"; exit 1 ;; esac
pass "SKILL.md 不可信内容齐全，靶场评分卡可跑"

# 15. pin 不能两级漂移：README curl 链接和 PINNED_REF 必须是同一个
#     tag；指纹哈希必须和当前 SKILL.md 对得上（改了 skill 忘更新
#     哈希，这条会喊）；文档里 apkhawk/atlas 的数字别再漂回去。
pin="$(sed -n 's/^PINNED_REF="\(.*\)"$/\1/p' "$REPO/install.sh")"
case "$pin" in v[0-9]*) ;; *) echo "FAIL: PINNED_REF 应该是 tag 不是 $pin"; exit 1 ;; esac
grep -q "android-vuln-hunter-skills/$pin/install.sh" "$REPO/README.md" || { echo "FAIL: README curl pin 和 PINNED_REF 对不上"; exit 1; }
grep -q "android-vuln-hunter-skills/$pin/install.sh" "$REPO/README.zh-CN.md" || { echo "FAIL: 中文 README curl pin 对不上"; exit 1; }
python3 - "$REPO" <<'PYEOF'
import hashlib, re, sys
from pathlib import Path
repo = Path(sys.argv[1])
text = (repo / "install.sh").read_text()
block = re.search(r'SKILL_HASHES="(.*?)"', text, re.S).group(1)
pairs = [line.split() for line in block.strip().splitlines()]
assert len(pairs) == 46, pairs
for rel, want in pairs:
    got = hashlib.sha256((repo / rel).read_bytes()).hexdigest()
    assert got == want, f"指纹过期: {rel} 改了 SKILL.md 记得更新 install.sh 的 SKILL_HASHES"
PYEOF
grep -q "41 rules" "$REPO/README.md" && grep -q "63 Chinese SDK" "$REPO/README.md" || { echo "FAIL: README 数字漂了"; exit 1; }
grep -q "41 条规则" "$REPO/README.zh-CN.md" && grep -q "63 个 SDK" "$REPO/README.zh-CN.md" || { echo "FAIL: 中文 README 数字漂了"; exit 1; }
if grep -qE "30 rules|34 rules|56 SDKs|30 条规则|34 条规则|56 个 SDK" "$REPO/README.md" "$REPO/README.zh-CN.md"; then
  echo "FAIL: README 里还有旧数字"; exit 1
fi
test -f "$REPO/skills/android-audit/templates/report.md"
pass "pin 同 tag、指纹哈希新鲜、文档数字没漂、元 skill 自带报告模板"

# 16. 伪造指纹：45 个假 skill，name 行抄得一模一样、内容是假的，
#     curl 版不能装假的，必须去下载正版。
export HOME="$WORK/home16"; mkdir -p "$HOME" "$WORK/fakeproj16/skills"
for n in accessibility-service android-audit auth-session autofill-service backup-rules biometric-auth broadcast-spoofing cert-validation cleartext-traffic clipboard-data content-provider crypto-misuse deep-link dynamic-code-loading exported-components fileprovider flag-secure foreground-service hardcoded-secrets insecure-logging intent-redirection ipc-binder native-so notification-listener pending-intent plaintext-storage play-integrity privacy-permissions tapjacking-overlay task-hijacking vpn-service webview-bridge zip-slip local-server ime-keyboard media-projection account-manager device-admin keystore sms-otp package-installer nfc-hce bluetooth-ble play-billing nearby-connections; do
  mkdir -p "$WORK/fakeproj16/skills/$n"
  printf -- '---\nname: %s\ndescription: fake\n---\nFAKE\n' "$n" > "$WORK/fakeproj16/skills/$n/SKILL.md"
done
printf '#!/bin/sh\ncat "%s/repo.tar.gz"\n' "$WORK" > "$WORK/fakebin/curl"
chmod +x "$WORK/fakebin/curl"
cp "$REPO/install.sh" "$WORK/fakeproj16/install.sh"
(cd "$WORK/fakeproj16" && PATH="$WORK/fakebin:$PATH" bash install.sh --claude >/dev/null)
if grep -q FAKE "$HOME/.claude/skills/zip-slip/SKILL.md"; then
  echo "FAIL: 伪造的 skill 被装进去了"; exit 1
fi
test -f "$HOME/.claude/skills/android-audit/templates/report.md"
pass "name 行抄对、内容伪造的 skills 装不进去，走下载正版"

# 17. install.js 包不完整：缺一个 skill 就停，已装好的不能被当残留删。
export HOME="$WORK/home17"; mkdir -p "$HOME"
node "$REPO/bin/install.js" --claude >/dev/null
mkdir -p "$WORK/badpkg/bin"
cp "$REPO/bin/install.js" "$WORK/badpkg/bin/"
cp -r "$REPO/skills" "$WORK/badpkg/skills"
rm -rf "$WORK/badpkg/skills/zip-slip"
if node "$WORK/badpkg/bin/install.js" --claude >/dev/null 2>&1; then
  echo "FAIL: 包不完整应该拒绝安装"; exit 1
fi
test -f "$HOME/.claude/skills/zip-slip/SKILL.md"
grep -q "^zip-slip$" "$HOME/.claude/skills/.android-vuln-hunter-skills.manifest"
pass "install.js 包不完整拒绝安装，已装 skill 没被删"

# 18. 路径守卫：--cursor 指根目录/文件、HOME 是根目录或没设，
#     都得停，不能往 /.cursor、/.claude 写。sh 和 js 一样。
touch "$WORK/afile18"
for cmd in "$REPO/install.sh --dry-run --cursor /" \
           "$REPO/install.sh --dry-run --cursor $WORK/afile18" \
           "node $REPO/bin/install.js --dry-run --cursor /" \
           "node $REPO/bin/install.js --dry-run --cursor $WORK/afile18"; do
  if $cmd >/dev/null 2>&1; then echo "FAIL: 应该拒绝: $cmd"; exit 1; fi
done
if HOME=/ "$REPO/install.sh" --dry-run --claude >/dev/null 2>&1; then
  echo "FAIL: HOME=/ 应该拒绝"; exit 1
fi
if env -u HOME "$REPO/install.sh" --dry-run --claude >/dev/null 2>&1; then
  echo "FAIL: HOME 没设应该拒绝"; exit 1
fi
if HOME=/ node "$REPO/bin/install.js" --dry-run --claude >/dev/null 2>&1; then
  echo "FAIL: install.js HOME=/ 应该拒绝"; exit 1
fi
pass "根目录/文件/HOME 异常一律拒绝，不往根路径写"

# 19. 带标记但被用户改过的，升级先备份再换新；没改过的不产生备份；
#     旧版残留也进备份不直接删。Cursor .mdc 同理。
export HOME="$WORK/home19"; mkdir -p "$HOME"
"$REPO/install.sh" --claude >/dev/null
echo "我的改动" >> "$HOME/.claude/skills/zip-slip/SKILL.md"
"$REPO/install.sh" --claude >/dev/null
grep -rq "我的改动" "$HOME/.claude/skills/.avh-backups/" || { echo "FAIL: 改过的 skill 没备份"; exit 1; }
if grep -q "我的改动" "$HOME/.claude/skills/zip-slip/SKILL.md"; then
  echo "FAIL: 升级没换上新版"; exit 1
fi
before="$(ls "$HOME/.claude/skills/.avh-backups" | wc -l)"
"$REPO/install.sh" --claude >/dev/null
test "$(ls "$HOME/.claude/skills/.avh-backups" | wc -l)" -eq "$before"
mkdir -p "$WORK/proj19"
"$REPO/install.sh" --cursor "$WORK/proj19" >/dev/null
echo "我的规则" >> "$WORK/proj19/.cursor/rules/zip-slip.mdc"
node "$REPO/bin/install.js" --cursor "$WORK/proj19" >/dev/null
grep -rq "我的规则" "$WORK/proj19/.cursor/rules/.avh-backups/" || { echo "FAIL: 改过的 .mdc 没备份"; exit 1; }
mkdir -p "$HOME/.claude/skills/old-gone"
printf 'android-vuln-hunter-skills\nskill=old-gone\n' > "$HOME/.claude/skills/old-gone/.avh-owned"
echo "old-gone" >> "$HOME/.claude/skills/.android-vuln-hunter-skills.manifest"
"$REPO/install.sh" --claude >/dev/null
test ! -e "$HOME/.claude/skills/old-gone"
ls "$HOME"/.claude/skills/.avh-backups/old-gone.*/.avh-owned >/dev/null
pass "改过的/旧版残留升级进备份，没改过的不乱备份"

# 20. Cursor globs：裸逗号字符串不是 YAML 数组，按 skill 分，
#     sh 和 js 生成的 .mdc 必须一模一样。
mkdir -p "$WORK/proj20a" "$WORK/proj20b"
"$REPO/install.sh" --cursor "$WORK/proj20a" >/dev/null
node "$REPO/bin/install.js" --cursor "$WORK/proj20b" >/dev/null
diff -r "$WORK/proj20a/.cursor/rules" "$WORK/proj20b/.cursor/rules" >/dev/null
if grep -q '^globs: \[' "$WORK/proj20a/.cursor/rules/"*.mdc; then
  echo "FAIL: globs 写成 YAML 数组了，Cursor 不认"; exit 1
fi
grep -q '^globs:.*\*\*/\*.cpp' "$WORK/proj20a/.cursor/rules/native-so.mdc"
grep -q '^globs:.*\*\*/\*.aidl' "$WORK/proj20a/.cursor/rules/ipc-binder.mdc"
if grep -q 'apk' "$WORK/proj20a/.cursor/rules/android-audit.mdc" && grep '^globs:' "$WORK/proj20a/.cursor/rules/android-audit.mdc" | grep -q apk; then
  echo "FAIL: globs 里挂 apk 没用"; exit 1
fi
pass "Cursor globs 格式对、按 skill 分、sh/js 一致"

# 21. --list / --only / --agents：部分装不抹掉之前装的，卸一个留其余
test "$("$REPO/install.sh" --list | wc -l)" -eq 45
test "$(node "$REPO/bin/install.js" --list | wc -l)" -eq 45
export HOME="$WORK/home21"; mkdir -p "$HOME"
"$REPO/install.sh" --only zip-slip,deep-link --claude >/dev/null
test -d "$HOME/.claude/skills/zip-slip" && test -d "$HOME/.claude/skills/deep-link"
test ! -e "$HOME/.claude/skills/native-so"
node "$REPO/bin/install.js" --only native-so --agents claude >/dev/null
test -d "$HOME/.claude/skills/native-so" && test -d "$HOME/.claude/skills/zip-slip"
grep -q '^zip-slip$' "$HOME/.claude/skills/.android-vuln-hunter-skills.manifest"
grep -q '^native-so$' "$HOME/.claude/skills/.android-vuln-hunter-skills.manifest"
"$REPO/install.sh" --uninstall --only zip-slip --claude >/dev/null
test ! -e "$HOME/.claude/skills/zip-slip" && test -d "$HOME/.claude/skills/native-so"
if "$REPO/install.sh" --only nope --claude >/dev/null 2>&1; then echo "FAIL: --only 假名字应该拒绝"; exit 1; fi
if node "$REPO/bin/install.js" --only nope --claude >/dev/null 2>&1; then echo "FAIL: js --only 假名字应该拒绝"; exit 1; fi
pass "--list/--only/--agents 部分装卸不误伤"

# 22. 空 --agents 不能落进默认卸载；--only 空名字拒绝；
#     --cursor=path 写法可用；js 的 --cursor 文件祖先要拒绝。
export HOME="$WORK/home22"; mkdir -p "$HOME"
"$REPO/install.sh" --claude >/dev/null
if "$REPO/install.sh" --uninstall --agents= >/dev/null 2>&1; then
  echo "FAIL: sh 空 --agents 应该报错"; exit 1
fi
if node "$REPO/bin/install.js" --uninstall --agents=,, >/dev/null 2>&1; then
  echo "FAIL: js 空 --agents 应该报错"; exit 1
fi
test -f "$HOME/.claude/skills/zip-slip/SKILL.md"
if "$REPO/install.sh" --only zip-slip,,deep-link --claude >/dev/null 2>&1; then
  echo "FAIL: --only 空名字应该拒绝"; exit 1
fi
mkdir -p "$WORK/proj22"
"$REPO/install.sh" --cursor="$WORK/proj22" >/dev/null
test "$(ls "$WORK/proj22/.cursor/rules/"*.mdc | wc -l)" -eq 45
touch "$WORK/afile22"
if node "$REPO/bin/install.js" --dry-run --cursor "$WORK/afile22/sub" >/dev/null 2>&1; then
  echo "FAIL: js --cursor 指到文件下面应该拒绝"; exit 1
fi
if env -u HOME node "$REPO/bin/install.js" --dry-run --claude >/dev/null 2>&1; then
  echo "FAIL: js HOME 没设应该拒绝（和 sh 一致）"; exit 1
fi
pass "空 --agents 不误卸载、--cursor= 可用、文件祖先拒绝"

# 23. AVH_CALLER_PWD 环境变量不能把 --cursor 拐到别的项目。
mkdir -p "$WORK/realproj23" "$WORK/otherproj23"
out="$(cd "$WORK/realproj23" && AVH_CALLER_PWD="$WORK/otherproj23" "$REPO/install.sh" --dry-run --cursor .)"
case "$out" in *"$WORK/realproj23/.cursor/rules"*) ;; *) echo "FAIL: caller pwd 被环境变量拐了: $out"; exit 1 ;; esac
pass "AVH_CALLER_PWD 预置不影响 --cursor 相对路径"

# 24. 源包多余文件/链接：js 直接拒绝且不写穿 marker 链接；
#     sh 当成不是我们的包、走下载正版，EXTRA 不进安装目录。
mkdir -p "$WORK/badsrc24"
cp -r "$REPO/skills" "$REPO/bin" "$REPO/package.json" "$REPO/install.sh" "$WORK/badsrc24/"
echo "extra instruction" > "$WORK/badsrc24/skills/zip-slip/EXTRA.md"
echo victim > "$WORK/victim24.txt"
ln -s "$WORK/victim24.txt" "$WORK/badsrc24/skills/deep-link/.avh-owned"
export HOME="$WORK/home24"; mkdir -p "$HOME"
if node "$WORK/badsrc24/bin/install.js" --only deep-link --claude >/dev/null 2>&1; then
  echo "FAIL: js 源包有多余文件/链接应该拒绝"; exit 1
fi
test "$(cat "$WORK/victim24.txt")" = victim
printf '#!/bin/sh\ncat "%s/repo.tar.gz"\n' "$WORK" > "$WORK/fakebin/curl"
chmod +x "$WORK/fakebin/curl"
(cd "$WORK/badsrc24" && PATH="$WORK/fakebin:$PATH" bash install.sh --only zip-slip --claude >/dev/null)
test -f "$HOME/.claude/skills/zip-slip/SKILL.md"
test ! -e "$HOME/.claude/skills/zip-slip/EXTRA.md"
pass "源包多余文件/链接装不进去，marker 链接不写穿"

# 25. 卸载不需要源包/网络：本地 clone 改过 SKILL.md 也能离线卸；
#     curl 管道卸载 Cursor 项目不被误认成本仓库。
export HOME="$WORK/home25"; mkdir -p "$HOME"
"$REPO/install.sh" --claude >/dev/null
mkdir -p "$WORK/modclone25"
cp -r "$REPO/skills" "$REPO/install.sh" "$WORK/modclone25/"
echo "local tweak" >> "$WORK/modclone25/skills/zip-slip/SKILL.md"
printf '#!/bin/sh\ntouch "%s/curl-called25"\nexit 1\n' "$WORK" > "$WORK/fakebin/curl"
chmod +x "$WORK/fakebin/curl"
(cd "$WORK/modclone25" && PATH="$WORK/fakebin:$PATH" bash install.sh --uninstall --claude >/dev/null)
test ! -e "$HOME/.claude/skills/zip-slip"
test ! -e "$WORK/curl-called25"
mkdir -p "$WORK/proj25"
"$REPO/install.sh" --cursor "$WORK/proj25" >/dev/null
cat "$REPO/install.sh" | bash -s -- --uninstall --cursor "$WORK/proj25" >/dev/null
test ! -e "$WORK/proj25/.cursor/rules/zip-slip.mdc"
pass "卸载离线可用，curl 管道卸 Cursor 不误拦"

# 26. tarball 重复成员拒绝（后写覆盖先验过的那份）。
export HOME="$WORK/home26"; mkdir -p "$HOME" "$WORK/userproj26"
cp "$REPO/install.sh" "$WORK/userproj26/install.sh"
python3 - "$WORK" <<'PYEOF'
import io, sys, tarfile
work = sys.argv[1]
with tarfile.open(f"{work}/dup.tar.gz", "w:gz") as tar:
    for data in (b"first", b"second"):
        info = tarfile.TarInfo("pkg/install.sh")
        info.size = len(data)
        tar.addfile(info, io.BytesIO(data))
PYEOF
printf '#!/bin/sh\ncat "%s/dup.tar.gz"\n' "$WORK" > "$WORK/fakebin/curl"
chmod +x "$WORK/fakebin/curl"
if (cd "$WORK/userproj26" && PATH="$WORK/fakebin:$PATH" bash install.sh --claude >/dev/null 2>&1); then
  echo "FAIL: tarball 重复成员应该拒绝"; exit 1
fi
test ! -e "$HOME/.claude"
pass "tarball 重复成员拒绝"

# 27. 版本号四处一致（package/plugin/install.sh/README pin），
#     文档数字不漂回旧版。
ver="$(sed -n 's/.*"version": "\(.*\)".*/\1/p' "$REPO/package.json" | head -1)"
grep -q "\"version\": \"$ver\"" "$REPO/.claude-plugin/plugin.json" || { echo "FAIL: plugin 版本和 package 不一致"; exit 1; }
test "$("$REPO/install.sh" --version)" = "$ver" || { echo "FAIL: install.sh --version 不一致"; exit 1; }
test "$(node "$REPO/bin/install.js" --version)" = "$ver" || { echo "FAIL: install.js --version 不一致"; exit 1; }
grep -q "android-vuln-hunter-skills/v$ver/install.sh" "$REPO/README.md" || { echo "FAIL: README pin 版本不一致"; exit 1; }
grep -q "AH001–AH096" "$REPO/README.md" && grep -q "AH001–AH096" "$REPO/README.zh-CN.md" || { echo "FAIL: AH 编号范围两份 README 不一致"; exit 1; }
if grep -qE "34 条规则|AH080" "$REPO/README.md" "$REPO/README.zh-CN.md" "$REPO"/skills/*/SKILL.md; then
  echo "FAIL: 文档里还有旧数字 34/AH080"; exit 1
fi
pass "版本号一致、文档数字没漂"

# 28. 重复 --only 取并集、同一目标写两遍只跑一次、
#     --agents cursor + --cursor 项目 不装两份、
#     --only 反序全选 45 个卸载时旧残留也清。
export HOME="$WORK/home28"; mkdir -p "$HOME"
out="$("$REPO/install.sh" --dry-run --only zip-slip --only deep-link --claude)"
case "$out" in *"会把 2 个 skill"*) ;; *) echo "FAIL: sh 重复 --only 没取并集: $out"; exit 1 ;; esac
out="$(node "$REPO/bin/install.js" --dry-run --only zip-slip --only deep-link --claude)"
case "$out" in *"已装 2 个"*|*"会把 2 个 skill"*) ;; *) echo "FAIL: js 重复 --only 没取并集: $out"; exit 1 ;; esac
mkdir -p "$WORK/proj28" "$WORK/cwd28"
out="$("$REPO/install.sh" --dry-run --cursor "$WORK/proj28" --cursor "$WORK/./proj28")"
test "$(echo "$out" | grep -c 'Cursor 规则')" -eq 1 || { echo "FAIL: 同一 cursor 目标跑了两遍"; exit 1; }
out="$(cd "$WORK/cwd28" && node "$REPO/bin/install.js" --dry-run --agents cursor --cursor "$WORK/proj28")"
test "$(echo "$out" | grep -c 'Cursor 规则')" -eq 1 || { echo "FAIL: --agents cursor 占位没让位"; exit 1; }
case "$out" in *"$WORK/proj28/.cursor/rules"*) ;; *) echo "FAIL: cursor 装错目录: $out"; exit 1 ;; esac
"$REPO/install.sh" --claude >/dev/null
mkdir -p "$HOME/.claude/skills/old-gone28"
printf 'android-vuln-hunter-skills\nskill=old-gone28\n' > "$HOME/.claude/skills/old-gone28/.avh-owned"
echo "old-gone28" >> "$HOME/.claude/skills/.android-vuln-hunter-skills.manifest"
"$REPO/install.sh" --uninstall --claude --only nearby-connections,play-billing,bluetooth-ble,nfc-hce,package-installer,sms-otp,keystore,device-admin,zip-slip,media-projection,account-manager,webview-bridge,vpn-service,task-hijacking,tapjacking-overlay,privacy-permissions,play-integrity,plaintext-storage,pending-intent,notification-listener,native-so,local-server,ipc-binder,intent-redirection,insecure-logging,ime-keyboard,hardcoded-secrets,foreground-service,flag-secure,fileprovider,exported-components,dynamic-code-loading,deep-link,crypto-misuse,content-provider,clipboard-data,cleartext-traffic,cert-validation,broadcast-spoofing,biometric-auth,backup-rules,autofill-service,auth-session,android-audit,accessibility-service >/dev/null
test ! -e "$HOME/.claude/skills/old-gone28" || { echo "FAIL: --only 反序全选卸载留了旧残留"; exit 1; }
test ! -e "$HOME/.claude/skills/.android-vuln-hunter-skills.manifest"
pass "重复 --only 并集、目标去重、占位让位、全选即全量"

echo "全部通过"
