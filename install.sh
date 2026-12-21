#!/usr/bin/env bash
# install.sh — 把 skills/ 装进 Claude Code / Codex / Cursor
# 用法: ./install.sh [--claude] [--codex] [--cursor [项目目录]] [--all]
set -euo pipefail

CALLER_PWD="${AVH_CALLER_PWD:-$PWD}"  # 先记下调用者在哪，cd 之后 OLDPWD 不可靠
cd "$(dirname "$0")" 2>/dev/null || true
# curl 一行版：curl -fsSL .../install.sh | bash -s -- --all
# 这时身边没有 skills/，先把仓库 tarball 拉到临时目录再转交它自己的 install.sh。
if [ ! -d "skills" ]; then
  TMP="$(mktemp -d)"
  echo "下载 android-vuln-hunter-skills …"
  curl -fsSL "https://codeload.github.com/nocoe-ohayo/android-vuln-hunter-skills/tar.gz/refs/heads/main" \
    | tar -xz -C "$TMP" --strip-components=1
  AVH_CALLER_PWD="$CALLER_PWD" exec bash "$TMP/install.sh" "$@"
fi
REPO_DIR="$(pwd -P)"
SKILLS_DIR="skills"
CURSOR_TARGET=""           # --cursor 后面可跟项目目录

install_claude() {
  local dest="$HOME/.claude/skills"
  mkdir -p "$dest"
  cp -r "$SKILLS_DIR"/* "$dest"/
  echo "✓ Claude Code: 已装到 $dest （重启 Claude Code 后生效）"
}

install_codex() {
  local dest="$HOME/.codex/skills"
  mkdir -p "$dest"
  cp -r "$SKILLS_DIR"/* "$dest"/
  echo "✓ Codex: 已装到 $dest"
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
  # $1 = "strict"（单独 --cursor，装错地方就报错）
  #      "skip"  （--all 里顺带装，目标是本仓库就跳过并提示，不半失败）
  local mode="${1:-strict}"
  local target
  target="$(resolve_dir "${CURSOR_TARGET:-$CALLER_PWD}")"
  if [ "$target" = "$REPO_DIR" ]; then
    if [ "$mode" = "skip" ]; then
      echo "⚠ Cursor: 跳过——你现在在本仓库目录里，规则不能装进仓库自己。"
      echo "  想装 Cursor 的话指定你的项目: ./install.sh --cursor /path/to/your-project"
      return 0
    fi
    echo "✗ --cursor 要装到你的项目里，不是这个仓库。" >&2
    echo "  cd 到项目目录再跑，或指定目录: ./install.sh --cursor /path/to/project" >&2
    return 1
  fi
  local dest="$target/.cursor/rules"
  mkdir -p "$dest"
  for d in "$SKILLS_DIR"/*/; do
    local name desc
    name="$(basename "$d")"
    # .mdc 要有自己的 frontmatter：description 给 Cursor 判断相关性，
    # globs 限定在 Android 相关文件上触发，alwaysApply=false 别常驻占上下文。
    # SKILL.md 的 name/description 不能原样搬，description 抽出来复用，
    # 正文去掉原 frontmatter 再拼上。
    desc="$(sed -n 's/^description:[[:space:]]*//p' "$d/SKILL.md" | head -1)"
    {
      echo "---"
      echo "description: $desc"
      echo 'globs: ["**/*.xml", "**/*.java", "**/*.kt", "**/*.kts", "**/*.smali", "**/*.apk"]'
      echo "alwaysApply: false"
      echo "---"
      awk 'BEGIN{n=0} n<2 && /^---[[:space:]]*$/{n++; next} n>=2{print}' "$d/SKILL.md"
    } > "$dest/$name.mdc"
  done
  echo "✓ Cursor: 已装到 $dest"
}

if [ $# -eq 0 ]; then
  echo "用法: ./install.sh [--claude] [--codex] [--cursor [项目目录]] [--all]"
  exit 1
fi

while [ $# -gt 0 ]; do
  case "$1" in
    --claude) install_claude ;;
    --codex)  install_codex ;;
    --cursor)
      # 后面跟的非 -- 参数当项目目录
      if [ $# -ge 2 ]; then case "$2" in --*) ;; *) CURSOR_TARGET="$2"; shift ;; esac; fi
      install_cursor strict ;;
    --all)    install_claude; install_codex; install_cursor skip ;;
    *) echo "不认识的参数: $1"; exit 1 ;;
  esac
  shift
done

echo "装完了。把 APK 丢给 Agent，说：用 exported-components 审计这个 APK，只报有证据的。"
