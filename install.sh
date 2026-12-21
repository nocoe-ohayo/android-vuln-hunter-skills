#!/usr/bin/env bash
# install.sh — 把 skills/ 装进 Claude Code / Codex / Cursor
# 用法: ./install.sh [--claude] [--codex] [--cursor [项目目录]] [--all]
# --all 只装 Claude Code + Codex（装进 home）；Cursor 规则要装进项目，
# 必须显式 --cursor <项目目录>，--all 不会往当前目录塞任何东西。
set -euo pipefail

KNOWN_SKILLS="cert-validation cleartext-traffic deep-link dynamic-code-loading exported-components fileprovider hardcoded-secrets ipc-binder native-so plaintext-storage privacy-permissions webview-bridge zip-slip"
MANIFEST=".android-vuln-hunter-skills.manifest"
CALLER_PWD="${AVH_CALLER_PWD:-$PWD}"  # 先记下调用者在哪，cd 之后 OLDPWD 不可靠
CURSOR_TARGET=""           # --cursor 后面可跟项目目录

usage() {
  echo "用法: ./install.sh [--claude] [--codex] [--cursor [项目目录]] [--all]"
  echo "  --all 只装 Claude Code + Codex；Cursor 请显式 --cursor /path/to/project"
}

# 先把参数验完再干活：没参数/不认识的参数直接报错退出，
# 别出现 curl 版先下载一通、最后才说用法不对，也别装一半才发现参数错。
if [ $# -eq 0 ]; then usage >&2; exit 1; fi
_args=("$@")
_i=0
while [ $_i -lt ${#_args[@]} ]; do
  case "${_args[$_i]}" in
    --claude|--codex|--all) ;;
    --cursor)
      if [ $((_i + 1)) -lt ${#_args[@]} ]; then
        case "${_args[$((_i + 1))]}" in --*) ;; *) _i=$((_i + 1)) ;; esac
      fi ;;
    --help|-h) usage; exit 0 ;;
    *) echo "不认识的参数: ${_args[$_i]}" >&2; usage >&2; exit 1 ;;
  esac
  _i=$((_i + 1))
done

cd "$(dirname "$0")" 2>/dev/null || true

# 身边的 skills/ 是不是本仓库的？逐个查已知 skill 的 SKILL.md 特征
# （文件在、且 frontmatter name 对得上）。只看目录名不够——用户项目里
# 恰好有个自己的 skills/ 时，curl 一行版会把人家的东西装进 ~/.claude
# 还报成功，那是最坑的假成功。
is_our_skills() {
  local n
  for n in $KNOWN_SKILLS; do
    [ -f "skills/$n/SKILL.md" ] || return 1
    grep -q "^name: $n\$" "skills/$n/SKILL.md" || return 1
  done
  return 0
}

# curl 一行版：curl -fsSL .../install.sh | bash -s -- --all
# 这时身边没有本仓库的 skills/（或有但不是我们的），把 tarball 拉到
# 临时目录再转交它自己的 install.sh。临时目录用完即删，退出码原样透传。
if ! is_our_skills; then
  TMP="$(mktemp -d)"
  trap 'rm -rf "$TMP"' EXIT
  echo "下载 android-vuln-hunter-skills …"
  curl -fsSL "https://codeload.github.com/nocoe-ohayo/android-vuln-hunter-skills/tar.gz/refs/heads/main" \
    | tar -xz -C "$TMP" --strip-components=1
  AVH_CALLER_PWD="$CALLER_PWD" bash "$TMP/install.sh" "$@"
  exit $?
fi
REPO_DIR="$(pwd -P)"
SKILLS_DIR="skills"

# 升级清理：上次装了什么记在 manifest 里，这次没有的旧 skill 删掉，
# 还在的先整目录删了再拷（不然旧版本多出来的文件会变僵尸残留）。
# 只删 manifest 里记过的、且名字长得像 skill 名的，用户的其他 skill 不碰。
clean_stale() {
  local dest="$1" suffix="${2:-}" old n keep
  [ -f "$dest/$MANIFEST" ] || return 0
  while IFS= read -r old; do
    case "$old" in *[!a-z0-9-]*|"") continue ;; esac
    keep=0
    for n in $KNOWN_SKILLS; do [ "$old" = "$n" ] && keep=1; done
    [ "$keep" -eq 0 ] && rm -rf "$dest/$old$suffix"
  done < "$dest/$MANIFEST"
}

write_manifest() {
  local dest="$1" n
  : > "$dest/$MANIFEST"
  for n in $KNOWN_SKILLS; do echo "$n" >> "$dest/$MANIFEST"; done
}

install_home() {
  local tool="$1" dest="$2" n
  mkdir -p "$dest"
  clean_stale "$dest"
  for n in $KNOWN_SKILLS; do
    rm -rf "$dest/$n"
    cp -r "$SKILLS_DIR/$n" "$dest/$n"
  done
  write_manifest "$dest"
  echo "✓ $tool: 已装到 $dest"
}

install_claude() {
  install_home "Claude Code" "$HOME/.claude/skills"
  echo "  （重启 Claude Code 后生效）"
}

install_codex() {
  install_home "Codex" "$HOME/.codex/skills"
}

# 把路径规范化成绝对路径（解析 ../ 和软链），免得用 ../仓库名 绕过下面的拦截。
# 目标目录还不存在时，先建出来再解析——反正装的时候也要建。
resolve_dir() {
  local p="$1"
  case "$p" in /*) ;; *) p="$CALLER_PWD/$p" ;; esac
  mkdir -p "$p"
  (cd "$p" && pwd -P)
}

install_cursor() {
  local target
  target="$(resolve_dir "${CURSOR_TARGET:-$CALLER_PWD}")"
  if [ "$target" = "$REPO_DIR" ]; then
    echo "✗ --cursor 要装到你的项目里，不是这个仓库。" >&2
    echo "  cd 到项目目录再跑，或指定目录: ./install.sh --cursor /path/to/project" >&2
    return 1
  fi
  local dest="$target/.cursor/rules"
  mkdir -p "$dest"
  clean_stale "$dest" ".mdc"
  local n desc
  for n in $KNOWN_SKILLS; do
    # .mdc 要有自己的 frontmatter：description 给 Cursor 判断相关性，
    # globs 限定在 Android 相关文件上触发，alwaysApply=false 别常驻占上下文。
    # SKILL.md 的 name/description 不能原样搬，description 抽出来复用，
    # 正文去掉原 frontmatter 再拼上。
    desc="$(sed -n 's/^description:[[:space:]]*//p' "$SKILLS_DIR/$n/SKILL.md" | head -1)"
    {
      echo "---"
      echo "description: $desc"
      echo 'globs: ["**/*.xml", "**/*.java", "**/*.kt", "**/*.kts", "**/*.smali", "**/*.apk"]'
      echo "alwaysApply: false"
      echo "---"
      awk 'BEGIN{n=0} n<2 && /^---[[:space:]]*$/{n++; next} n>=2{print}' "$SKILLS_DIR/$n/SKILL.md"
    } > "$dest/$n.mdc"
  done
  write_manifest "$dest"
  echo "✓ Cursor: 已装到 $dest"
}

while [ $# -gt 0 ]; do
  case "$1" in
    --claude) install_claude ;;
    --codex)  install_codex ;;
    --cursor)
      # 后面跟的非 -- 参数当项目目录
      if [ $# -ge 2 ]; then case "$2" in --*) ;; *) CURSOR_TARGET="$2"; shift ;; esac; fi
      install_cursor ;;
    --all)
      install_claude; install_codex
      echo "（--all 不装 Cursor；要装规则请跑 --cursor /path/to/your-project）" ;;
    *) echo "不认识的参数: $1" >&2; exit 1 ;;  # 前面已验过，走到这算 bug
  esac
  shift
done

echo "装完了。把 APK 丢给 Agent，说：用 exported-components 审计这个 APK，只报有证据的。"
