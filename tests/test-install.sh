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
test "$(ls "$HOME/.claude/skills" | wc -l)" -eq 13
test "$(ls "$HOME/.codex/skills" | wc -l)" -eq 13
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
test "$(ls "$HOME/.claude/skills" | wc -l)" -eq 13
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

# 5. 升级清理僵尸：旧 manifest 里的已删 skill、skill 目录里的旧文件都要清，
#    用户自己的 skill 不能动。
export HOME="$WORK/home5"; mkdir -p "$HOME"
"$REPO/install.sh" --claude >/dev/null
mkdir -p "$HOME/.claude/skills/removed-old-skill" "$HOME/.claude/skills/users-own"
echo x > "$HOME/.claude/skills/removed-old-skill/SKILL.md"
echo x > "$HOME/.claude/skills/users-own/SKILL.md"
echo x > "$HOME/.claude/skills/exported-components/STALE.txt"
echo "removed-old-skill" >> "$HOME/.claude/skills/.android-vuln-hunter-skills.manifest"
"$REPO/install.sh" --claude >/dev/null
test ! -e "$HOME/.claude/skills/removed-old-skill"
test ! -e "$HOME/.claude/skills/exported-components/STALE.txt"
test -f "$HOME/.claude/skills/users-own/SKILL.md"
pass "升级清僵尸，不动用户自己的 skill"

# 6. install.js 同样脾气：--all 不塞 .cursor，坏参数先验
export HOME="$WORK/home6"; mkdir -p "$HOME" "$WORK/proj6"
(cd "$WORK/proj6" && node "$REPO/bin/install.js" --all >/dev/null)
test "$(ls "$HOME/.claude/skills" | wc -l)" -eq 13
test ! -e "$WORK/proj6/.cursor"
if node "$REPO/bin/install.js" --claude --bogus >/dev/null 2>&1; then
  echo "FAIL: install.js 坏参数应该报错"; exit 1
fi
pass "install.js --all 与坏参数行为一致"

# 7. --cursor 快乐路径 + 显式装进仓库要报错
mkdir -p "$WORK/proj7"
"$REPO/install.sh" --cursor "$WORK/proj7" >/dev/null
test "$(ls "$WORK/proj7/.cursor/rules/"*.mdc | wc -l)" -eq 13
if (cd "$REPO" && ./install.sh --cursor >/dev/null 2>&1); then
  echo "FAIL: --cursor 装进仓库应该报错"; exit 1
fi
pass "--cursor 正常，装进仓库被拦"

echo "全部通过"
