#!/usr/bin/env bash
# install.sh — 把 skills/ 装进 Claude Code / Codex / Cursor
# 用法: ./install.sh [--claude] [--codex] [--cursor] [--all]
set -euo pipefail

CALLER_PWD="$PWD"          # 先记下调用者在哪，cd 之后 OLDPWD 不可靠
cd "$(dirname "$0")"
REPO_DIR="$PWD"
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

install_cursor() {
  # Cursor 用 .cursor/rules/*.mdc，装到目标项目的 .cursor/rules/
  # 目标：--cursor <目录> 指定；没指定就用调用时所在的目录。
  # 在本仓库里直接跑又没指定目录的话，规则会装进仓库自己——拦下来。
  local target="${CURSOR_TARGET:-$CALLER_PWD}"
  case "$target" in /*) ;; *) target="$CALLER_PWD/$target" ;; esac
  if [ "$target" = "$REPO_DIR" ]; then
    echo "✗ --cursor 要装到你的项目里，不是这个仓库。" >&2
    echo "  cd 到项目目录再跑，或指定目录: ./install.sh --cursor /path/to/project" >&2
    return 1
  fi
  local dest="$target/.cursor/rules"
  mkdir -p "$dest"
  for d in "$SKILLS_DIR"/*/; do
    local name
    name="$(basename "$d")"
    # SKILL.md 的 frontmatter 和 .mdc 基本兼容，直接复制改后缀就行
    cp "$d/SKILL.md" "$dest/$name.mdc"
  done
  echo "✓ Cursor: 已装到 $dest （当前项目）"
}

if [ $# -eq 0 ]; then
  echo "用法: ./install.sh [--claude] [--codex] [--cursor] [--all]"
  echo "没指定就默认 --all 也可以，直接跑 ./install.sh --all"
  exit 1
fi

while [ $# -gt 0 ]; do
  case "$1" in
    --claude) install_claude ;;
    --codex)  install_codex ;;
    --cursor)
      # 后面跟的非 -- 参数当项目目录
      if [ $# -ge 2 ]; then case "$2" in --*) ;; *) CURSOR_TARGET="$2"; shift ;; esac; fi
      install_cursor ;;
    --all)    install_claude; install_codex; install_cursor ;;
    *) echo "不认识的参数: $1"; exit 1 ;;
  esac
  shift
done

echo "装完了。把 APK 丢给 Agent，说：用 exported-components 审计这个 APK，只报有证据的。"
