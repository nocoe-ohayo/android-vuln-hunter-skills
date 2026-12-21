#!/usr/bin/env bash
# install.sh — 把 skills/ 装进 Claude Code / Codex / Cursor
# 用法: ./install.sh [--claude] [--codex] [--cursor [项目目录]] [--all]
#       ./install.sh --uninstall [--claude|--codex|--cursor 项目目录|--all]
#       ./install.sh --dry-run --all        # 只打印打算干什么，不落盘
# --all 只装 Claude Code + Codex（装进 home）；Cursor 规则要装进项目，
# 必须显式 --cursor <项目目录>，--all 不会往当前目录塞任何东西。
#
# 安全上的几条规矩（别随手改掉）：
# - 目标链路上任何一环是符号链接就拒绝，不顺着链接往别处写。
# - 我们装的 skill 目录里有 .avh-owned 标记（Cursor 的 .mdc 里有一行
#   avh-owned 注释）。删除/覆盖只认标记；没标记的同名目录当成用户自己的，
#   挪到 .avh-backups/ 里备份，绝不静默 rm。manifest 只是清单，
#   光凭 manifest 里写了名字不足以删东西——那玩意儿谁都能伪造。
set -euo pipefail

KNOWN_SKILLS="android-audit auth-session cert-validation cleartext-traffic crypto-misuse deep-link dynamic-code-loading exported-components fileprovider hardcoded-secrets ipc-binder native-so plaintext-storage privacy-permissions webview-bridge zip-slip"
MANIFEST=".android-vuln-hunter-skills.manifest"
MARKER=".avh-owned"
OWNER_ID="android-vuln-hunter-skills"
CALLER_PWD="${AVH_CALLER_PWD:-$PWD}"  # 先记下调用者在哪，cd 之后 OLDPWD 不可靠

# curl 一行版下载的版本固定到具体 commit，不追 main——main 上推了什么
# 就执行什么，太刺激了。发版时把这里和 README 里的 curl 链接一起换成
# 新 tag（或新 commit）。想再加一层校验的，设 AVH_TARBALL_SHA256=<哈希>
# 会在解压前比对 tarball 的 SHA-256。
PINNED_REF="0cd8c3b8caf080199c04797b852a98c3562fae73"
MAX_DOWNLOAD_BYTES=20971520   # 20MB，仓库本体远小于这个
MAX_UNPACKED_BYTES=52428800   # 解压后 50MB，防 gzip 炸弹
MAX_TAR_MEMBERS=500

DRY_RUN=0
UNINSTALL=0
TARGET_KIND=()   # claude / codex / cursor
TARGET_ARG=()    # cursor 的项目目录（原样），其余为空
TARGET_DIR=()    # 预检时解析好的绝对目标目录
PREFLIGHT_FAIL=0

usage() {
  echo "用法: ./install.sh [--claude] [--codex] [--cursor [项目目录]] [--all]"
  echo "      ./install.sh --uninstall [--claude|--codex|--cursor 项目目录|--all]"
  echo "      ./install.sh --dry-run --all"
  echo "  --all 只装 Claude Code + Codex；Cursor 请显式 --cursor /path/to/project"
  echo "  --uninstall 不带目标时卸 Claude Code + Codex；--dry-run 只打印不落盘，可和 --uninstall 组合"
}

add_target() {
  local kind="$1" arg="${2:-}" i=0
  while [ $i -lt ${#TARGET_KIND[@]} ]; do
    if [ "${TARGET_KIND[$i]}" = "$kind" ] && [ "${TARGET_ARG[$i]}" = "$arg" ]; then
      return 0
    fi
    i=$((i + 1))
  done
  TARGET_KIND+=("$kind")
  TARGET_ARG+=("$arg")
}

# 先把参数验完再干活：没参数/不认识的参数直接报错退出，
# 别出现 curl 版先下载一通、最后才说用法不对，也别装一半才发现参数错。
_args=("$@")
_i=0
while [ $_i -lt ${#_args[@]} ]; do
  case "${_args[$_i]}" in
    --claude) add_target claude ;;
    --codex)  add_target codex ;;
    --all)    add_target claude; add_target codex ;;
    --cursor)
      _arg=""
      if [ $((_i + 1)) -lt ${#_args[@]} ]; then
        case "${_args[$((_i + 1))]}" in
          --*) ;;
          *) _arg="${_args[$((_i + 1))]}"; _i=$((_i + 1)) ;;
        esac
      fi
      add_target cursor "$_arg" ;;
    --uninstall) UNINSTALL=1 ;;
    --dry-run)   DRY_RUN=1 ;;
    --help|-h) usage; exit 0 ;;
    *) echo "不认识的参数: ${_args[$_i]}" >&2; usage >&2; exit 1 ;;
  esac
  _i=$((_i + 1))
done
if [ ${#TARGET_KIND[@]} -eq 0 ]; then
  if [ "$UNINSTALL" -eq 1 ]; then
    add_target claude; add_target codex
  else
    usage >&2; exit 1
  fi
fi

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

# 下载下来的 tarball 先验货再解压：成员数/总大小有上限，成员名不许
# 绝对路径、不许 .. 逃逸、不许反斜杠，成员类型只许普通文件和目录
# （符号链接/硬链接/设备文件一律拒绝）。全过了才解压。
verify_and_extract() {
  local tgz="$1" dest="$2" size unpacked count top name type
  size="$(wc -c < "$tgz" | tr -d ' ')"
  if [ "$size" -gt "$MAX_DOWNLOAD_BYTES" ]; then
    echo "✗ 下载的文件有 $size 字节，超过上限 $MAX_DOWNLOAD_BYTES，不对劲，停。" >&2
    return 1
  fi
  if [ -n "${AVH_TARBALL_SHA256:-}" ]; then
    local actual=""
    if command -v sha256sum >/dev/null 2>&1; then
      actual="$(sha256sum "$tgz" | awk '{print $1}')"
    elif command -v shasum >/dev/null 2>&1; then
      actual="$(shasum -a 256 "$tgz" | awk '{print $1}')"
    else
      echo "✗ 设了 AVH_TARBALL_SHA256 但找不到 sha256sum/shasum，没法校验，停。" >&2
      return 1
    fi
    if [ "$actual" != "$AVH_TARBALL_SHA256" ]; then
      echo "✗ tarball 的 SHA-256 对不上（实际 $actual），停。" >&2
      return 1
    fi
  fi
  # 只解压到上限+1 字节数一数，gzip 炸弹在这里就被截住，不会真写满盘。
  unpacked="$(gzip -dc "$tgz" 2>/dev/null | head -c $((MAX_UNPACKED_BYTES + 1)) | wc -c | tr -d ' ' || true)"
  if [ "$unpacked" -gt "$MAX_UNPACKED_BYTES" ]; then
    echo "✗ tarball 解压后超过 $MAX_UNPACKED_BYTES 字节，像解压炸弹，停。" >&2
    return 1
  fi
  tar -tzf "$tgz" > "$dest/.members" 2>/dev/null || {
    echo "✗ tarball 读不出来（下载不完整？），停。" >&2; return 1; }
  count="$(wc -l < "$dest/.members" | tr -d ' ')"
  if [ "$count" -eq 0 ] || [ "$count" -gt "$MAX_TAR_MEMBERS" ]; then
    echo "✗ tarball 里有 $count 个成员，不正常（上限 $MAX_TAR_MEMBERS），停。" >&2
    return 1
  fi
  top=""
  while IFS= read -r name; do
    case "$name" in
      /*|..|../*|*/..|*/../*|*\\*|"")
        echo "✗ tarball 里有可疑路径: $name，停。" >&2; return 1 ;;
    esac
    if [ -z "$top" ]; then top="${name%%/*}"; fi
    case "$name" in
      "$top"|"$top"/*) ;;
      *) echo "✗ tarball 成员不在同一个顶层目录里: $name，停。" >&2; return 1 ;;
    esac
  done < "$dest/.members"
  # 成员类型看 tar -tv 每行第一个字符：- 普通文件，d 目录，其余全拒。
  # 行数和成员数对不上说明文件名里塞了换行之类的花活，也拒。
  tar -tvzf "$tgz" > "$dest/.members-v" 2>/dev/null || {
    echo "✗ tarball 明细读不出来，停。" >&2; return 1; }
  if [ "$(wc -l < "$dest/.members-v" | tr -d ' ')" -ne "$count" ]; then
    echo "✗ tarball 成员名里有换行之类的怪东西，停。" >&2; return 1
  fi
  while IFS= read -r name; do
    type="$(printf '%s' "$name" | cut -c1)"
    case "$type" in
      -|d) ;;
      *) echo "✗ tarball 里有链接或特殊文件（类型 $type）: $name，停。" >&2; return 1 ;;
    esac
  done < "$dest/.members-v"
  rm -f "$dest/.members" "$dest/.members-v"
  tar -xzf "$tgz" -C "$dest" --strip-components=1
}

# curl 一行版：curl -fsSL .../install.sh | bash -s -- --all
# 这时身边没有本仓库的 skills/（或有但不是我们的），把固定版本的
# tarball 拉到临时目录、验完货再转交它自己的 install.sh。
# 临时目录用完即删，退出码原样透传。
if ! is_our_skills; then
  TMP="$(mktemp -d)"
  trap 'rm -rf "$TMP"' EXIT
  echo "下载 android-vuln-hunter-skills @ ${PINNED_REF} …"
  curl -fsSL --proto '=https' --proto-redir '=https' \
    --connect-timeout 10 --max-time 120 \
    --max-filesize "$MAX_DOWNLOAD_BYTES" \
    "https://codeload.github.com/nocoe-ohayo/android-vuln-hunter-skills/tar.gz/$PINNED_REF" \
    > "$TMP/pkg.tar.gz"
  verify_and_extract "$TMP/pkg.tar.gz" "$TMP" || exit 1
  rm -f "$TMP/pkg.tar.gz"
  # 解出来的东西再验一遍指纹，别下载对了、内容却不是我们的
  (cd "$TMP" && is_our_skills) || {
    echo "✗ 下载下来的包里没有预期的 skills/，停。" >&2; exit 1; }
  AVH_CALLER_PWD="$CALLER_PWD" bash "$TMP/install.sh" "$@"
  exit $?
fi
REPO_DIR="$(pwd -P)"
SKILLS_DIR="skills"

# ---- 所有权标记与 manifest ----

marker_ok_dir() {  # $1=dest $2=skill名：目录里有我们的标记才算我们装的
  local f="$1/$2/$MARKER"
  [ -f "$f" ] && [ ! -L "$f" ] || return 1
  grep -qx "$OWNER_ID" "$f" 2>/dev/null && grep -qx "skill=$2" "$f" 2>/dev/null
}

marker_ok_mdc() {  # $1=dest $2=skill名：.mdc 里有我们的注释标记
  local f="$1/$2.mdc"
  [ -f "$f" ] && [ ! -L "$f" ] || return 1
  grep -Fqx "<!-- avh-owned: $OWNER_ID/$2 -->" "$f" 2>/dev/null
}

# manifest 只当清单读：跳过注释/空行，名字不像 skill 名的一律忽略，
# 最多读 200 行。删不删东西最终看标记，不看这份清单。
manifest_entries() {
  local mf="$1/$MANIFEST" line count=0
  [ -f "$mf" ] && [ ! -L "$mf" ] || return 0
  while IFS= read -r line || [ -n "$line" ]; do
    count=$((count + 1))
    [ "$count" -gt 200 ] && break
    line="${line%$'\r'}"
    case "$line" in ''|'#'*) continue ;; esac
    case "$line" in *[!a-z0-9-]*|-*|*-) continue ;; esac
    printf '%s\n' "$line"
  done < "$mf"
}

in_list() {  # $1=名字 $2=空格分隔的名单
  case " $2 " in *" $1 "*) return 0 ;; *) return 1 ;; esac
}

write_manifest() {  # $1=dest，名单从 stdin 读
  local dest="$1"
  { echo "# $OWNER_ID manifest v1"; cat; } > "$dest/$MANIFEST"
}

# 没标记的同名东西挪进 .avh-backups/，不删。挪完把新位置告诉用户。
backup_move() {  # $1=源路径 $2=dest $3=备份名
  local src="$1" dest="$2" base="$3" ts target i=1
  if [ "$DRY_RUN" -eq 1 ]; then
    echo "[dry-run] $src 没有我们的标记，会挪到 $dest/.avh-backups/$base.<时间戳> 备份（不删）"
    return 0
  fi
  mkdir -p "$dest/.avh-backups"
  ts="$(date +%Y%m%d%H%M%S)"
  target="$dest/.avh-backups/$base.$ts"
  while [ -e "$target" ] || [ -L "$target" ]; do
    target="$dest/.avh-backups/$base.$ts.$i"
    i=$((i + 1))
  done
  mv "$src" "$target"
  echo "⚠ $src 不是我们装的（没有所有权标记），已挪到 $target，没删。确认没用了再自己删。"
}

# ---- 预检：所有目标都查完才动手，免得装一半才发现问题 ----

check_link() {  # $1=路径 $2=说明
  if [ -L "$1" ]; then
    echo "✗ $2 是符号链接，拒绝顺着它写: $1" >&2
    echo "  先自己确认它指向哪；要装就把它换成真目录/真文件再跑。" >&2
    PREFLIGHT_FAIL=1
  fi
}

check_dir_slot() {  # $1=路径 $2=说明：存在就必须是目录（链接已单独查）
  if [ -e "$1" ] && [ ! -d "$1" ]; then
    echo "✗ $2 存在但不是目录: $1，先挪走再跑。" >&2
    PREFLIGHT_FAIL=1
  fi
}

preflight_common() {  # $1=dest（skills 或 rules 目录）
  local dest="$1"
  check_link "$dest" "目标目录"
  check_dir_slot "$dest" "目标目录"
  check_link "$dest/$MANIFEST" "manifest"
  if [ -e "$dest/$MANIFEST" ] && [ ! -f "$dest/$MANIFEST" ]; then
    echo "✗ manifest 存在但不是普通文件: $dest/$MANIFEST" >&2
    PREFLIGHT_FAIL=1
  fi
  check_link "$dest/.avh-backups" "备份目录"
  check_dir_slot "$dest/.avh-backups" "备份目录"
}

# 安装预检（home）：链路每一环 + 每个目标 skill 目录/里面的链接
preflight_home_install() {  # $1=dest
  local dest="$1" parent n link
  parent="$(dirname "$dest")"   # ~/.claude 或 ~/.codex
  check_link "$parent" "工具目录"
  check_dir_slot "$parent" "工具目录"
  preflight_common "$dest"
  for n in $KNOWN_SKILLS; do
    check_link "$dest/$n" "skill 目录 $n"
    if [ -d "$dest/$n" ] && [ ! -L "$dest/$n" ]; then
      link="$(find "$dest/$n" -type l -print 2>/dev/null | head -1 || true)"
      if [ -n "$link" ]; then
        echo "✗ skill 目录 $n 里有符号链接，拒绝覆盖: $link" >&2
        PREFLIGHT_FAIL=1
      fi
    fi
  done
}

# 卸载预检（home）：只查 manifest 记着的那些 + 链路，别人的东西不拦路
preflight_home_uninstall() {
  local dest="$1" parent old
  parent="$(dirname "$dest")"
  check_link "$parent" "工具目录"
  check_dir_slot "$parent" "工具目录"
  preflight_common "$dest"
  for old in $(manifest_entries "$dest"); do
    check_link "$dest/$old" "skill 目录 $old"
  done
}

preflight_cursor() {  # $1=项目目录（已解析） $2=dest
  local target="$1" dest="$2" n old
  check_link "$target/.cursor" ".cursor"
  check_dir_slot "$target/.cursor" ".cursor"
  preflight_common "$dest"
  if [ "$UNINSTALL" -eq 1 ]; then
    for old in $(manifest_entries "$dest"); do
      check_link "$dest/$old.mdc" "规则文件 $old.mdc"
    done
  else
    for n in $KNOWN_SKILLS; do
      check_link "$dest/$n.mdc" "规则文件 $n.mdc"
    done
  fi
}

# 把项目目录规范化成绝对路径：相对路径按调用者位置算，../ 先折叠，
# 已存在的部分解析符号链接（用户显式指的项目目录本身是链接可以，
# 但 .cursor 往里不许是链接，预检会查）。不建目录——dry-run 不能落盘，
# 真装的时候执行阶段再建。
normalize_lexical() {
  printf '%s' "$1" | awk -F/ '{
    n = 0
    for (i = 1; i <= NF; i++) {
      if ($i == "" || $i == ".") continue
      else if ($i == "..") { if (n > 0) n-- }
      else stack[++n] = $i
    }
    out = ""
    for (i = 1; i <= n; i++) out = out "/" stack[i]
    if (out == "") out = "/"
    printf "%s", out
  }'
}

resolve_target() {
  local p="$1" cur rest=""
  case "$p" in /*) ;; *) p="$CALLER_PWD/$p" ;; esac
  p="$(normalize_lexical "$p")"
  cur="$p"
  while [ ! -e "$cur" ] && [ "$cur" != "/" ]; do
    rest="/$(basename "$cur")$rest"
    cur="$(dirname "$cur")"
  done
  printf '%s%s' "$(cd "$cur" 2>/dev/null && pwd -P)" "$rest"
}

# ---- 安装 ----

# 升级清理：manifest 里记着、这次名单里没有的旧 skill，只有带标记的
# 才删；没标记的（可能是伪造 manifest 想借我们的手删同级目录）留着并提醒。
clean_stale() {  # $1=dest $2=后缀（cursor 是 .mdc） $3=类型 home|cursor
  local dest="$1" suffix="${2:-}" kind="$3" old seen=""
  for old in $(manifest_entries "$dest"); do
    in_list "$old" "$seen" && continue
    seen="$seen $old"
    in_list "$old" "$KNOWN_SKILLS" && continue
    [ -e "$dest/$old$suffix" ] || [ -L "$dest/$old$suffix" ] || continue
    if { [ "$kind" = home ] && marker_ok_dir "$dest" "$old"; } ||
       { [ "$kind" = cursor ] && marker_ok_mdc "$dest" "$old"; }; then
      if [ "$DRY_RUN" -eq 1 ]; then
        echo "[dry-run] 会删掉旧版残留 $dest/$old$suffix（带我们的标记）"
      else
        rm -rf "$dest/$old$suffix"
        echo "  清掉旧版残留 $old$suffix"
      fi
    else
      echo "⚠ manifest 里记着 $old，但 $dest/$old$suffix 没有我们的标记，不删，留着你自己确认。"
    fi
  done
}

install_home() {  # $1=工具名 $2=dest
  local tool="$1" dest="$2" n
  if [ "$DRY_RUN" -eq 1 ]; then
    echo "[dry-run] 会把 16 个 skill 装到 $dest（$tool）"
    clean_stale "$dest" "" home
    for n in $KNOWN_SKILLS; do
      if { [ -e "$dest/$n" ] || [ -L "$dest/$n" ]; } && ! marker_ok_dir "$dest" "$n"; then
        backup_move "$dest/$n" "$dest" "$n"
      fi
    done
    echo "[dry-run] 会写 manifest: $dest/$MANIFEST"
    return 0
  fi
  mkdir -p "$dest"
  clean_stale "$dest" "" home
  for n in $KNOWN_SKILLS; do
    if [ -e "$dest/$n" ] || [ -L "$dest/$n" ]; then
      if marker_ok_dir "$dest" "$n"; then
        rm -rf "$dest/$n"   # 我们上次装的，整目录换新，旧文件不留僵尸
      else
        backup_move "$dest/$n" "$dest" "$n"
      fi
    fi
    cp -r "$SKILLS_DIR/$n" "$dest/$n"
    { echo "$OWNER_ID"; echo "skill=$n"; } > "$dest/$n/$MARKER"
  done
  for n in $KNOWN_SKILLS; do echo "$n"; done | write_manifest "$dest"
  echo "✓ $tool: 已装到 $dest"
}

install_cursor() {  # $1=项目目录 $2=dest
  local target="$1" dest="$2" n desc
  if [ "$DRY_RUN" -eq 1 ]; then
    echo "[dry-run] 会把 16 条 Cursor 规则装到 $dest"
    clean_stale "$dest" ".mdc" cursor
    for n in $KNOWN_SKILLS; do
      if { [ -e "$dest/$n.mdc" ] || [ -L "$dest/$n.mdc" ]; } && ! marker_ok_mdc "$dest" "$n"; then
        backup_move "$dest/$n.mdc" "$dest" "$n.mdc"
      fi
    done
    echo "[dry-run] 会写 manifest: $dest/$MANIFEST"
    return 0
  fi
  mkdir -p "$dest"
  clean_stale "$dest" ".mdc" cursor
  for n in $KNOWN_SKILLS; do
    if { [ -e "$dest/$n.mdc" ] || [ -L "$dest/$n.mdc" ]; } && ! marker_ok_mdc "$dest" "$n"; then
      backup_move "$dest/$n.mdc" "$dest" "$n.mdc"
    fi
    # .mdc 要有自己的 frontmatter：description 给 Cursor 判断相关性，
    # globs 限定在 Android 相关文件上触发，alwaysApply=false 别常驻占上下文。
    # 正文去掉原 frontmatter 再拼上，最后加一行所有权标记注释，
    # 以后覆盖/卸载靠它认人，不靠 manifest。
    desc="$(sed -n 's/^description:[[:space:]]*//p' "$SKILLS_DIR/$n/SKILL.md" | head -1 || true)"
    {
      echo "---"
      echo "description: $desc"
      echo 'globs: ["**/*.xml", "**/*.java", "**/*.kt", "**/*.kts", "**/*.smali", "**/*.apk"]'
      echo "alwaysApply: false"
      echo "---"
      awk 'BEGIN{n=0} n<2 && /^---[[:space:]]*$/{n++; next} n>=2{print}' "$SKILLS_DIR/$n/SKILL.md"
      echo ""
      echo "<!-- avh-owned: $OWNER_ID/$n -->"
    } > "$dest/$n.mdc"
  done
  for n in $KNOWN_SKILLS; do echo "$n"; done | write_manifest "$dest"
  echo "✓ Cursor: 已装到 $dest"
}

# ---- 卸载：只删 manifest 记着、且带我们标记的 ----

uninstall_generic() {  # $1=工具名 $2=dest $3=后缀 $4=类型
  local tool="$1" dest="$2" suffix="$3" kind="$4"
  local old seen="" remaining="" n
  if [ ! -f "$dest/$MANIFEST" ]; then
    echo "$tool: 没找到 manifest（$dest/$MANIFEST），不删任何东西。"
    # 带标记却没清单的也提醒一句，但按规矩不删
    for n in $KNOWN_SKILLS; do
      if { [ "$kind" = home ] && marker_ok_dir "$dest" "$n"; } ||
         { [ "$kind" = cursor ] && marker_ok_mdc "$dest" "$n"; }; then
        echo "  注意: $dest/$n$suffix 带我们的标记但不在 manifest 里，留着没删。"
      fi
    done
    return 0
  fi
  for old in $(manifest_entries "$dest"); do
    in_list "$old" "$seen" && continue
    seen="$seen $old"
    if [ ! -e "$dest/$old$suffix" ] && [ ! -L "$dest/$old$suffix" ]; then
      echo "  $old$suffix 已经不在了，跳过"
      continue
    fi
    if { [ "$kind" = home ] && marker_ok_dir "$dest" "$old"; } ||
       { [ "$kind" = cursor ] && marker_ok_mdc "$dest" "$old"; }; then
      if [ "$DRY_RUN" -eq 1 ]; then
        echo "[dry-run] 会删 $dest/$old$suffix"
      else
        rm -rf "$dest/$old$suffix"
        echo "  已删 $old$suffix"
      fi
    else
      echo "⚠ $dest/$old$suffix 没有我们的标记，不删（manifest 里写了也不算数）。"
      remaining="$remaining $old"
    fi
  done
  for n in $KNOWN_SKILLS; do
    in_list "$n" "$seen" && continue
    if { [ "$kind" = home ] && marker_ok_dir "$dest" "$n"; } ||
       { [ "$kind" = cursor ] && marker_ok_mdc "$dest" "$n"; }; then
      echo "  注意: $dest/$n$suffix 带我们的标记但不在 manifest 里，留着没删。"
    fi
  done
  if [ "$DRY_RUN" -eq 1 ]; then
    if [ -n "$remaining" ]; then
      echo "[dry-run] manifest 会保留没删掉的:$remaining"
    else
      echo "[dry-run] 会删 manifest: $dest/$MANIFEST"
    fi
  elif [ -n "$remaining" ]; then
    for old in $remaining; do echo "$old"; done | write_manifest "$dest"
    echo "$tool: 卸了一部分，没标记的留下了，manifest 已更新。"
  else
    rm -f "$dest/$MANIFEST"
    echo "✓ $tool: 已卸载（$dest）"
  fi
}

# ---- 预检全部目标，通过了才执行 ----

_i=0
while [ $_i -lt ${#TARGET_KIND[@]} ]; do
  case "${TARGET_KIND[$_i]}" in
    claude) TARGET_DIR[$_i]="$HOME/.claude/skills" ;;
    codex)  TARGET_DIR[$_i]="$HOME/.codex/skills" ;;
    cursor)
      _proj="$(resolve_target "${TARGET_ARG[$_i]:-$CALLER_PWD}")"
      if [ "$_proj" = "$REPO_DIR" ]; then
        echo "✗ --cursor 要装到你的项目里，不是这个仓库。" >&2
        echo "  cd 到项目目录再跑，或指定目录: ./install.sh --cursor /path/to/project" >&2
        PREFLIGHT_FAIL=1
      fi
      case "$_proj" in
        "$REPO_DIR"/*)
          echo "✗ --cursor 目标在本仓库里面（$_proj），换个项目目录。" >&2
          PREFLIGHT_FAIL=1 ;;
      esac
      TARGET_DIR[$_i]="$_proj/.cursor/rules"
      ;;
  esac
  _i=$((_i + 1))
done

_i=0
while [ $_i -lt ${#TARGET_KIND[@]} ]; do
  case "${TARGET_KIND[$_i]}" in
    claude|codex)
      if [ "$UNINSTALL" -eq 1 ]; then
        preflight_home_uninstall "${TARGET_DIR[$_i]}"
      else
        preflight_home_install "${TARGET_DIR[$_i]}"
      fi ;;
    cursor)
      preflight_cursor "$(dirname "$(dirname "${TARGET_DIR[$_i]}")")" "${TARGET_DIR[$_i]}" ;;
  esac
  _i=$((_i + 1))
done

if [ "$PREFLIGHT_FAIL" -ne 0 ]; then
  echo "预检没过，什么都没动。" >&2
  exit 1
fi

_i=0
while [ $_i -lt ${#TARGET_KIND[@]} ]; do
  case "${TARGET_KIND[$_i]}" in
    claude)
      if [ "$UNINSTALL" -eq 1 ]; then
        uninstall_generic "Claude Code" "${TARGET_DIR[$_i]}" "" home
      else
        install_home "Claude Code" "${TARGET_DIR[$_i]}"
        [ "$DRY_RUN" -eq 0 ] && echo "  （重启 Claude Code 后生效）"
      fi ;;
    codex)
      if [ "$UNINSTALL" -eq 1 ]; then
        uninstall_generic "Codex" "${TARGET_DIR[$_i]}" "" home
      else
        install_home "Codex" "${TARGET_DIR[$_i]}"
      fi ;;
    cursor)
      if [ "$UNINSTALL" -eq 1 ]; then
        uninstall_generic "Cursor" "${TARGET_DIR[$_i]}" ".mdc" cursor
      else
        install_cursor "$(dirname "$(dirname "${TARGET_DIR[$_i]}")")" "${TARGET_DIR[$_i]}"
      fi ;;
  esac
  _i=$((_i + 1))
done

if [ "$DRY_RUN" -eq 1 ]; then
  echo "dry-run 结束，没动任何文件。"
elif [ "$UNINSTALL" -eq 1 ]; then
  echo "卸载完了。备份目录 .avh-backups/（如果有）没动，需要的话自己删。"
else
  echo "装完了。把 APK 丢给 Agent，说：用 android-audit 全量审计这个 APK，只报有证据的。"
fi
