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

KNOWN_SKILLS="accessibility-service account-manager android-audit auth-session autofill-service backup-rules biometric-auth bluetooth-ble broadcast-spoofing cert-validation cleartext-traffic clipboard-data content-provider crypto-misuse deep-link device-admin dynamic-code-loading exported-components fileprovider flag-secure foreground-service hardcoded-secrets ime-keyboard insecure-logging intent-redirection ipc-binder keystore local-server media-projection native-so nearby-connections nfc-hce notification-listener package-installer pending-intent plaintext-storage play-billing play-integrity privacy-permissions sms-otp tapjacking-overlay task-hijacking vpn-service webview-bridge zip-slip"
MANIFEST=".android-vuln-hunter-skills.manifest"
MARKER=".avh-owned"
OWNER_ID="android-vuln-hunter-skills"
CALLER_PWD="$PWD"  # 先记下调用者在哪，cd 之后 OLDPWD 不可靠。别从环境变量读这个：CI/包装脚本里残留一个 AVH_CALLER_PWD 就能把 --cursor 的相对路径拐到别的项目去卸载/安装。

# curl 一行版固定到 tag，不追 main——main 上推了什么就执行什么，
# 太刺激了。为啥用 tag 不用 commit 哈希：脚本没法把自己所在的
# commit 写进自己（写进去那一刻哈希就变了），钉 commit 必然是
# 脚本钉 A、tarball 钉 A 的爹，两级漂移，装到的永远是上一版
# （之前就这么装出过 13 个 skill，README 还写着 16 个）。tag 名
# 可以提前定好：README 的 curl 链接和这里写同一个 tag，发版时
# 给那个 commit 打上同名 tag 推上去，两边就严丝合缝。
# 想再加一层校验的，设 AVH_TARBALL_SHA256=<哈希> 会在解压前比对。
PINNED_REF="v1.16.0"

# 身边 skills/ 的内容指纹。只查 frontmatter 的 name: 行太弱了，
# 谁都能照着抄 45 行假的出来，curl 版在别人项目目录里一跑就把
# 假 skill 装进 ~/.claude 还报成功。所以逐文件对 SHA-256。
# 代价：改了任何 SKILL.md 都得更新这里，不然本地跑会当成
# 「不是我们的」跑去下载。tests 里有一条专门查这个，忘了更新
# 测试会喊。重新生成就对每个文件跑 sha256sum 抄过来，没啥花活。
SKILL_HASHES="
skills/accessibility-service/SKILL.md 4bccf86bbde6839e0687b6e55dc1fed87e0f87250b357d8f47ae4237610b3ee7
skills/account-manager/SKILL.md 7d4e3f3cd0fcc21da0f39414ce93da6bebaa9874f69d2ab837923b4c19c28291
skills/android-audit/SKILL.md 31f0697fea899db94ee673179e3ab7d89ebfcebe5f4c3e22eb5c9d35875eda66
skills/android-audit/templates/report.md ad4e2249172b0374c7626d277305f795e1f835d04a37c037f274214a83c4bec9
skills/auth-session/SKILL.md 4cb218ea694ec4773a03e4eb8a1a2aeeecf5bc3c5ad9657f691ee8a366e83dd0
skills/autofill-service/SKILL.md d9ab7c0087eb58e352d9ca7b71358a114e4fe3f4bfd13982bf9c1f55bd3914d1
skills/backup-rules/SKILL.md 0bcd69b0ff822b1dd1485c59f2ea6d911c2e0bedcb620d1cf9a687e9347d0b94
skills/biometric-auth/SKILL.md 42d94c3f39098681a5dd68aca9d7ef5a1d0bd7fc29488b6f4d59cc1f6818254f
skills/bluetooth-ble/SKILL.md 618e0e04ebba07ac21a8c90b43de77fe9a5461aa788e2f1828ac6c7ff66601b7
skills/broadcast-spoofing/SKILL.md 97765021913383764959d8aace26fc30a5d5d8f1f4ee855d51e6c62eb49df280
skills/cert-validation/SKILL.md 4a5f64c55d470bc5710ca17aa82ba894484c094854da48ade4303166022e9b47
skills/cleartext-traffic/SKILL.md 5ddf62379efeec6913788edbd3179f2b110f7b076209d3b533a429089c989fa2
skills/clipboard-data/SKILL.md cf1529aeb8fa72c8f29256730d99aa3d54e862623a20bb635ad90ac7a8885318
skills/content-provider/SKILL.md 72cdc76c635eb536db807b69628331db05e32b47c9ef7ce7dfe6822167a29265
skills/crypto-misuse/SKILL.md e96c4653ed836df9c99ec4b553df68de826202a34b472d9e60bf21255fb14e3e
skills/deep-link/SKILL.md b35fedeae5cdd3d5b2785d4618785fc303344d6b4ca4ab19d8661a9822ed761f
skills/device-admin/SKILL.md 86374bd40c066eedaf0470279875c6e8e55ae8a340eacf276227685174e3fbd1
skills/dynamic-code-loading/SKILL.md bb8067de3640e46e253f779dd26914bc34c1f629dec1e51ecda5df0912cc4a50
skills/exported-components/SKILL.md 94cfaa20bf0ed1fa248a0fcbf01880ba2901f9b2590c4a8ab4b275a5ea18bb1d
skills/fileprovider/SKILL.md eefbb07abbdd3896e4ffa7a7ed64f45d93e98d69481e37a7fb233c133e9c20f3
skills/flag-secure/SKILL.md e3dd3be0d73e7e1399fafa6857be78d25ebd1bce66da204e245104ecf9ca84e3
skills/foreground-service/SKILL.md 80e7b67a16721510e89d7fba1eceef0854f38a04e1b9fd7794a6cddcc12830bb
skills/hardcoded-secrets/SKILL.md 4c2916552c5dd792156817298b222f24a71ad2650b41a743fb80d9bed6c5a20c
skills/ime-keyboard/SKILL.md f42477a71bf8f04528999595cf59280b38113ca9caaf039efe602f90d339dbac
skills/insecure-logging/SKILL.md 5ca3f04bc93819c3ed427762e762df3a66f2d42f0e0bb1b1823702b81b333eb0
skills/intent-redirection/SKILL.md b41fb6a0399bef3ca301412e13b1a1ac5a0b327674c8c65092aad50db5496083
skills/ipc-binder/SKILL.md 16f38139ef3e3c0fd1087665e72f25fa551f6e8ccecd156ff277dd2ccbe13e0a
skills/keystore/SKILL.md 2a9812300d740ea3072a2783652022e3ebfa5dabdd6acc429284547f42327475
skills/local-server/SKILL.md b783221665dc4f8424e973d32cf24691f6cb87eafde9cdf34333aef47eb25e1c
skills/media-projection/SKILL.md dfe821882c53de8b7b8a8dcd276ac797cdca82915dab6f164a14842656b0d6c8
skills/native-so/SKILL.md 83043098fbb0659ce7e73e6d5f837dfbeb8d054234901e60b5922100f7427ace
skills/nearby-connections/SKILL.md dbfceb5badcb37eea482194ac58bcc08328db2476e4a1708f80bb750102360e1
skills/nfc-hce/SKILL.md 748b2e05c55d373f90d1c155115be144abb5bfb61cf6d9705c7245b4481b3dc8
skills/notification-listener/SKILL.md 8984f16216ad7c4b5cf76d1d16a66da0d6f2e2b063657e7e6e9663b3cd571f7e
skills/package-installer/SKILL.md 72cf4ad3c9c6408c26cd6d3e2069f69962a9325eaf4fc7479829688653c1b78c
skills/pending-intent/SKILL.md 64c32eee362533038b626cd79965476034312954ef2fbc9f439540f870fa4be8
skills/plaintext-storage/SKILL.md b66cbb5863e6495dbbc85819208d294c5656273d090910d3a797f2fb5847fb1b
skills/play-billing/SKILL.md 46fdd63889b5d56aae644dae5af6898f6dbc9e0c66bb36faa79e078e3b4073c1
skills/play-integrity/SKILL.md f654947dd01cdd53feec3ce9809ecc4e19f29a0450e849dfbef7e7d0878dcd9a
skills/privacy-permissions/SKILL.md afd9626ac3c59a49e4219ec70ab9d26c516cb5a495d6639c4861d36792a745d6
skills/sms-otp/SKILL.md 1c720826eddc0b8324f85f9516b21f719742b4b65f1ab4eae577cd72041b9e06
skills/tapjacking-overlay/SKILL.md 150c4cffe530c4b54fa793dc9b0710d0284748c5ecf3da00ea6c79ef00b6dd47
skills/task-hijacking/SKILL.md dd6349494803902ee855cc1b92c00e0c6147b1b34459f3dda5a2a127363ead32
skills/vpn-service/SKILL.md d34dbbc2f9372753a74500818e8905ebb0d71cb8ffa759a875f8ab08bacd84c2
skills/webview-bridge/SKILL.md a48e2d3af292ae0d2c2aff2034be9d98f273f9a8545ce926218a5b7bdd3285b2
skills/zip-slip/SKILL.md 3af5337af9ed90583d7327ed4b273c9bdb1ac0a63bf98dffe9105866b63003a9
"
MAX_DOWNLOAD_BYTES=20971520   # 20MB，仓库本体远小于这个
MAX_UNPACKED_BYTES=52428800   # 解压后 50MB，防 gzip 炸弹
MAX_TAR_MEMBERS=500

DRY_RUN=0
UNINSTALL=0
SELECTED=""  # --only 选的子集，空=全部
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
  echo "  --list 列出 45 个 skill；--only a,b 只装这几个；--agents claude,codex 等于 --claude --codex"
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
    --cursor|--cursor=*)
      case "${_args[$_i]}" in
        --cursor=*) _arg="${_args[$_i]#--cursor=}"
          [ -n "$_arg" ] || { echo "--cursor= 后面是空的" >&2; exit 1; } ;;
    *) _arg=""
          if [ $((_i + 1)) -lt ${#_args[@]} ]; then
            case "${_args[$((_i + 1))]}" in
              --*) ;;
              *) _arg="${_args[$((_i + 1))]}"; _i=$((_i + 1)) ;;
            esac
          fi ;;
      esac
      add_target cursor "$_arg" ;;
    --list)
      for n in $KNOWN_SKILLS; do echo "$n"; done; exit 0 ;;
    --version|-v) echo "1.16.0"; exit 0 ;;
    --only|--only=*)
      case "${_args[$_i]}" in --only=*) _v="${_args[$_i]#--only=}" ;;
        *) _i=$((_i + 1)); _v="${_args[$_i]:-}" ;; esac
      case ",$_v," in *,,*) echo "--only 里有空名字: $_v" >&2; exit 1 ;; esac
      # --only 可以重复给，取并集。以前后一个把前一个整个覆盖掉，
      # --only a --only b 只装 b，用户还以为两个都装了。
      for n in $(echo "$_v" | tr ',' ' '); do
        case " $KNOWN_SKILLS " in *" $n "*) ;; *) echo "--only 不对: $n，先 --list 看名字" >&2; exit 1 ;; esac
        case " $SELECTED " in *" $n "*) ;; *) SELECTED="$SELECTED $n" ;; esac
      done
      SELECTED="${SELECTED# }"
      [ -n "$SELECTED" ] || { echo "--only 是空的" >&2; exit 1; } ;;
    --agents|--agents=*)
      case "${_args[$_i]}" in --agents=*) _v="${_args[$_i]#--agents=}" ;;
        *) _i=$((_i + 1)); _v="${_args[$_i]:-}" ;; esac
      # 空 --agents 必须报错。以前它一个 target 都不加，配上
      # --uninstall 就落进「没给目标默认卸 claude+codex」，
      # 用户打错一个空参数，两个工具的 skill 全没了。
      case ",$_v," in *,,*) echo "--agents 是空的/有空名字: '$_v'（claude/codex/cursor）" >&2; exit 1 ;; esac
      for ag in $(echo "$_v" | tr ',' ' '); do
        case "$ag" in claude|codex) add_target "$ag" ;; cursor) add_target cursor "" ;;
          *) echo "不认识的 agent: $ag（claude/codex/cursor）" >&2; exit 1 ;; esac
      done ;;
    --uninstall) UNINSTALL=1 ;;
    --dry-run)   DRY_RUN=1 ;;
    --help|-h) usage; exit 0 ;;
    *) echo "不认识的参数: ${_args[$_i]}" >&2; usage >&2; exit 1 ;;
  esac
  _i=$((_i + 1))
done
# --agents cursor 给的是个没写目录的占位目标（默认当前目录）。
# 同一条命令里又显式 --cursor <项目> 时，占位那个就该让位，
# 不然当前目录和项目目录各装一份。真想两个都装就 --cursor . 写明。
_has_explicit_cursor=0
_i=0
while [ $_i -lt ${#TARGET_KIND[@]} ]; do
  if [ "${TARGET_KIND[$_i]}" = cursor ] && [ -n "${TARGET_ARG[$_i]}" ]; then
    _has_explicit_cursor=1
  fi
  _i=$((_i + 1))
done
if [ "$_has_explicit_cursor" -eq 1 ]; then
  _kinds=(); _args2=(); _i=0
  while [ $_i -lt ${#TARGET_KIND[@]} ]; do
    if [ "${TARGET_KIND[$_i]}" != cursor ] || [ -n "${TARGET_ARG[$_i]}" ]; then
      _kinds+=("${TARGET_KIND[$_i]}"); _args2+=("${TARGET_ARG[$_i]}")
    fi
    _i=$((_i + 1))
  done
  TARGET_KIND=("${_kinds[@]}"); TARGET_ARG=("${_args2[@]}")
fi
# --only 把 45 个全选了（不管顺序）就是全量。以前只认和名单
# 一字不差的顺序，反着列全 45 个去卸载，旧版残留会被当成
# 「没选中的」留下来，manifest 也清不干净。
if [ -n "$SELECTED" ] && [ "$(echo $SELECTED | wc -w)" -eq 45 ]; then
  SELECTED="$KNOWN_SKILLS"
fi
if [ ${#TARGET_KIND[@]} -eq 0 ]; then
  if [ "$UNINSTALL" -eq 1 ]; then
    add_target claude; add_target codex
  else
    usage >&2; exit 1
  fi
fi

[ -n "$SELECTED" ] || SELECTED="$KNOWN_SKILLS"
cd "$(dirname "$0")" 2>/dev/null || true

sha256_of() {  # 没工具就返回空，调用方按「对不上」处理，宁可去下载
  if command -v sha256sum >/dev/null 2>&1; then
    sha256sum "$1" 2>/dev/null | awk '{print $1}'
  elif command -v shasum >/dev/null 2>&1; then
    shasum -a 256 "$1" 2>/dev/null | awk '{print $1}'
  fi
}

# 身边的 skills/ 是不是本仓库的？逐文件对内容哈希（见 SKILL_HASHES
# 那段为啥）。name: 行也顺手查一下，哈希对了它本来就对，纯属便宜。
# 用户项目里恰好有个自己的 skills/、甚至照着抄了 name 行的，
# 哈希对不上就去下载正版，绝不把人家的/伪造的装进去报成功。
is_our_skills() {
  local n path want found expected
  [ -d skills ] && [ ! -L skills ] || return 1
  for n in $KNOWN_SKILLS; do
    [ -d "skills/$n" ] && [ ! -L "skills/$n" ] || return 1
    [ -f "skills/$n/SKILL.md" ] && [ ! -L "skills/$n/SKILL.md" ] || return 1
    grep -q "^name: $n\$" "skills/$n/SKILL.md" || return 1
  done
  [ -d skills/android-audit/templates ] && [ ! -L skills/android-audit/templates ] || return 1
  # 光哈希 24 个已知文件不够：skill 目录里多塞一个 EXTRA.md 或
  # 一条 .avh-owned -> ~/重要文件 的符号链接，以前照样算「我们的」，
  # cp -r 把链接原样装过去，写 marker 时顺着链接把目标文件覆盖了。
  # 所以文件集必须精确等于指纹表：不多、不少、没有链接/特殊文件。
  # shellcheck disable=SC2086  # SKILL_HASHES 就是要按词拆
  set -- $SKILL_HASHES
  expected=""
  while [ $# -ge 2 ]; do
    path="$1"; want="$2"; shift 2
    expected="$expected
$path"
    [ -f "$path" ] && [ ! -L "$path" ] || return 1
    [ "$(sha256_of "$path")" = "$want" ] || return 1
  done
  found="$(find skills \( -type f -o -type l \) -print 2>/dev/null | sort)"
  [ "$found" = "$(printf '%s\n' "$expected" | sed '/^$/d' | sort)" ] || return 1
  # 目录集也钉死，免得空目录/多余 skill 目录混进来以后被别处当真。
  found="$(find skills -type d -print 2>/dev/null | sort)"
  expected="skills
skills/android-audit/templates"
  for n in $KNOWN_SKILLS; do expected="$expected
skills/$n"; done
  [ "$found" = "$(printf '%s\n' "$expected" | sort)" ] || return 1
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
  # 重复成员名也拒：tar 解压后写的覆盖先写的，第二个 install.sh
  # / SKILL.md 能把验过的那份换掉，验货就白验了。GitHub 的
  # tarball 不会有重复成员，有就是不对劲。
  if [ -n "$(sort "$dest/.members" | uniq -d)" ]; then
    echo "✗ tarball 里有重复成员名，停。" >&2; return 1
  fi
  rm -f "$dest/.members" "$dest/.members-v"
  # 上面的大小上限数的是解压后的 tar 字节流，稀疏文件能绕：
  # 一个 200MB 的稀疏成员在 tar 流里只有几 KB。解压时给单文件
  # 大小封顶（ulimit -f 单位各平台 512/1024 字节不等，取小了
  # 也远大于仓库本体），超了 tar 被 SIGXFSZ 停掉，整单失败。
  ( ulimit -f 51200 2>/dev/null || true
    tar -xzf "$tgz" -C "$dest" --strip-components=1 ) 2>/dev/null || {
    echo "✗ tarball 解压失败（或单文件超过大小上限），停。" >&2; return 1; }
}

# curl 一行版：curl -fsSL .../install.sh | bash -s -- --all
# 这时身边没有本仓库的 skills/（或有但不是我们的），把固定版本的
# tarball 拉到临时目录、验完货再转交它自己的 install.sh。
# 临时目录用完即删，退出码原样透传。
# 卸载例外：卸载只认 manifest + 标记，根本不需要源包。以前本地
# clone 改过一个 SKILL.md，--uninstall 也会先去下载，断网就卸不掉。
if [ "$UNINSTALL" -eq 0 ] && ! is_our_skills; then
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
    echo "✗ 下载下来的包内容指纹对不上（或本机没有 sha256sum/shasum 没法验），停。" >&2; exit 1; }
  # 转交时先 cd 回调用者目录，内层脚本的 CALLER_PWD 自然就是
  # 调用者位置，不用环境变量传（环境变量谁都能预置，见文件头）。
  (cd "$CALLER_PWD" && bash "$TMP/install.sh" "$@")
  exit $?
fi
# REPO_DIR 只用来拦 --cursor 装进本仓库。curl 管道卸载时身边
# 没有仓库（cd 的是调用者项目），把项目误认成本仓库会拦错；
# 身边真有本仓库的 skill 才认这个目录是仓库。
if [ -f install.sh ] && [ -f skills/android-audit/SKILL.md ]; then
  REPO_DIR="$(pwd -P)"
else
  REPO_DIR="/nonexistent-avh-repo"
fi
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
  local dest="$1" tmp
  # 先写临时文件再 mv 换名：直接 > 截断的话，写一半断电/被杀
  # manifest 就成半截的，卸载再也找不全；顺着符号链接写的问题
  # 预检查过，但 mv 换名连竞态窗口一起关掉。
  tmp="$(mktemp "$dest/.avh-manifest.XXXXXX")"
  { echo "# $OWNER_ID manifest v1"; cat; } > "$tmp"
  mv -f "$tmp" "$dest/$MANIFEST"
}

# 挪进 .avh-backups/ 备份，不删。没标记的、带标记但被用户改过的、
# 升级要清的旧 skill，都走这儿。挪完把新位置告诉用户。
backup_move() {  # $1=源 $2=dest $3=备份名 $4=为啥挪（可选）
  local src="$1" dest="$2" base="$3" why="${4:-没有我们的标记}" ts target i=1
  if [ "$DRY_RUN" -eq 1 ]; then
    echo "[dry-run] $src（$why），会挪到 $dest/.avh-backups/$base.<时间戳> 备份（不删）"
    return 0
  fi
  mkdir -p "$dest/.avh-backups"
  ts="$(date +%Y%m%d%H%M%S)"
  target="$dest/.avh-backups/$base.$ts"
  while [ -e "$target" ] || [ -L "$target" ]; do
    target="$dest/.avh-backups/$base.$ts.$i"
    i=$((i + 1))
  done
  # mv -n 防竞态：检查完到 mv 之间 target 被人建出来时，普通 mv
  # 会把 src 塞进那个目录里（甚至顺着链接塞到别处），备份位置
  # 就对不上打印的了。-n 不覆盖，挪完再确认 src 真的不在了。
  mv -n "$src" "$target"
  if [ -e "$src" ] || [ -L "$src" ]; then
    echo "✗ 备份没挪成（$src 还在，目标 $target 可能刚被占用），停，什么都没覆盖。" >&2
    exit 1
  fi
  echo "⚠ $src（$why），已挪到 $target，没删。确认没用了再自己删。"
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

# 可写性也预检：以前只查链接/类型，--all 时 ~/.codex/skills
# 只读要等 Claude 装完、轮到 Codex 才失败，装一半留一半。
# dry-run 不落盘，不查可写（只打印计划）；可读要查，manifest/
# marker 读不了计划本身就是错的。
check_writable_dir() {  # $1=路径 $2=说明
  if [ "$DRY_RUN" -eq 0 ] && [ -d "$1" ] && [ ! -L "$1" ]; then
    if [ ! -w "$1" ] || [ ! -x "$1" ]; then
      echo "✗ $2 不可写: $1，先改权限再跑（预检阶段停，什么都没动）。" >&2
      PREFLIGHT_FAIL=1
    fi
  fi
}

check_readable_file() {  # $1=路径 $2=说明
  if [ -f "$1" ] && [ ! -L "$1" ] && [ ! -r "$1" ]; then
    echo "✗ $2 读不了（权限）: $1，先改权限再跑。" >&2
    PREFLIGHT_FAIL=1
  fi
}

preflight_common() {  # $1=dest（skills 或 rules 目录）
  local dest="$1"
  check_link "$dest" "目标目录"
  check_dir_slot "$dest" "目标目录"
  check_writable_dir "$dest" "目标目录"
  check_link "$dest/$MANIFEST" "manifest"
  if [ -e "$dest/$MANIFEST" ] && [ ! -f "$dest/$MANIFEST" ]; then
    echo "✗ manifest 存在但不是普通文件: $dest/$MANIFEST" >&2
    PREFLIGHT_FAIL=1
  fi
  check_readable_file "$dest/$MANIFEST" "manifest"
  check_link "$dest/.avh-backups" "备份目录"
  check_dir_slot "$dest/.avh-backups" "备份目录"
  check_writable_dir "$dest/.avh-backups" "备份目录"
  # dest 还不存在时，mkdir -p 要在最近的已存在祖先里建目录，
  # 那个祖先不可写就装一半失败，预检先拦。dest 已存在时祖先
  # 只读没关系，不拦。
  if [ "$DRY_RUN" -eq 0 ] && [ ! -e "$dest" ]; then
    local anc="$dest"
    while [ ! -e "$anc" ] && [ "$anc" != "/" ]; do anc="$(dirname "$anc")"; done
    check_writable_dir "$anc" "目标目录的父目录"
  fi
}

# 将要 rm -rf 的目录，里面有不可写的子目录就会删一半失败。
# 只查真会走 rm 的（带标记且没改过 / 卸载带标记的），走备份
# mv 的不需要里面可写，别拦。
check_rm_writable() {  # $1=目录 $2=说明
  local bad
  [ "$DRY_RUN" -eq 0 ] && [ -d "$1" ] && [ ! -L "$1" ] || return 0
  bad="$(find "$1" -type d ! -writable -print 2>/dev/null | head -1 || true)"
  if [ -n "$bad" ]; then
    echo "✗ $2 里有不可写的子目录，删到一半会失败: $bad，先改权限再跑。" >&2
    PREFLIGHT_FAIL=1
  fi
}

# 安装预检（home）：链路每一环 + 每个目标 skill 目录/里面的链接
preflight_home_install() {  # $1=dest
  local dest="$1" parent n link
  parent="$(dirname "$dest")"   # ~/.claude 或 ~/.codex
  check_link "$parent" "工具目录"
  check_dir_slot "$parent" "工具目录"
  preflight_common "$dest"
  for n in $SELECTED; do
    check_link "$dest/$n" "skill 目录 $n"
    check_readable_file "$dest/$n/$MARKER" "skill $n 的标记"
    if [ -d "$dest/$n" ] && [ ! -L "$dest/$n" ]; then
      link="$(find "$dest/$n" -type l -print 2>/dev/null | head -1 || true)"
      if [ -n "$link" ]; then
        echo "✗ skill 目录 $n 里有符号链接，拒绝覆盖: $link" >&2
        PREFLIGHT_FAIL=1
      elif marker_ok_dir "$dest" "$n" && same_as_source "$n" "$dest/$n"; then
        check_rm_writable "$dest/$n" "skill 目录 $n"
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
    check_readable_file "$dest/$old/$MARKER" "skill $old 的标记"
    if marker_ok_dir "$dest" "$old"; then
      check_rm_writable "$dest/$old" "skill 目录 $old"
    fi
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
      check_readable_file "$dest/$old.mdc" "规则文件 $old.mdc"
    done
  else
    for n in $SELECTED; do
      check_link "$dest/$n.mdc" "规则文件 $n.mdc"
      check_readable_file "$dest/$n.mdc" "规则文件 $n.mdc"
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
  local p="$1" cur rest="" real
  case "$p" in /*) ;; *) p="$CALLER_PWD/$p" ;; esac
  p="$(normalize_lexical "$p")"
  cur="$p"
  while [ ! -e "$cur" ] && [ "$cur" != "/" ]; do
    rest="/$(basename "$cur")$rest"
    cur="$(dirname "$cur")"
  done
  # cur 存在但不是目录（比如 --cursor 指到一个文件）时 cd 会失败，
  # 以前这里拼出空字符串，后面 dest 就变成 /.cursor/rules，往根
  # 目录写删。解析不出来就老老实实返回空，调用方预检拦下。
  real="$(cd "$cur" 2>/dev/null && pwd -P)" || real=""
  [ -n "$real" ] || return 0
  if [ "$real" = "/" ]; then
    printf '/%s' "${rest#/}"
  else
    printf '%s%s' "$real" "$rest"
  fi
}

# ---- 安装 ----

# 升级清理：manifest 里记着、这次名单里没有的旧 skill，带标记的
# 挪去备份（以前直接 rm，用户在里面改过东西就没了）；没标记的
# （可能是伪造 manifest 想借我们的手删同级目录）留着并提醒。
clean_stale() {  # $1=dest $2=后缀（cursor 是 .mdc） $3=类型 home|cursor
  local dest="$1" suffix="${2:-}" kind="$3" old seen=""
  for old in $(manifest_entries "$dest"); do
    in_list "$old" "$seen" && continue
    seen="$seen $old"
    in_list "$old" "$KNOWN_SKILLS" && continue
    [ -e "$dest/$old$suffix" ] || [ -L "$dest/$old$suffix" ] || continue
    if { [ "$kind" = home ] && marker_ok_dir "$dest" "$old"; } ||
       { [ "$kind" = cursor ] && marker_ok_mdc "$dest" "$old"; }; then
      backup_move "$dest/$old$suffix" "$dest" "$old$suffix" "旧版残留，升级清理"
    else
      echo "⚠ manifest 里记着 $old，但 $dest/$old$suffix 没有我们的标记，不删，留着你自己确认。"
    fi
  done
}

# 装好的 skill 目录和源头一模一样吗（标记文件不算）？一样才敢直接
# rm 换新；用户改过任何文件就走备份，别把人家的改动一把删了。
same_as_source() {  # $1=skill名 $2=已装目录
  diff -rq -x "$MARKER" "$SKILLS_DIR/$1" "$2" >/dev/null 2>&1
}

install_home() {  # $1=工具名 $2=dest
  local tool="$1" dest="$2" n
  if [ "$DRY_RUN" -eq 1 ]; then
    echo "[dry-run] 会把 $(echo $SELECTED | wc -w) 个 skill 装到 $dest（$tool）"
    clean_stale "$dest" "" home
    for n in $SELECTED; do
      if [ -e "$dest/$n" ] || [ -L "$dest/$n" ]; then
        if ! marker_ok_dir "$dest" "$n"; then
          backup_move "$dest/$n" "$dest" "$n"
        elif ! same_as_source "$n" "$dest/$n"; then
          backup_move "$dest/$n" "$dest" "$n" "带我们的标记但你改过"
        fi
      fi
    done
    echo "[dry-run] 会写 manifest: $dest/$MANIFEST"
    return 0
  fi
  mkdir -p "$dest"
  clean_stale "$dest" "" home
  for n in $SELECTED; do
    if [ -e "$dest/$n" ] || [ -L "$dest/$n" ]; then
      if marker_ok_dir "$dest" "$n" && same_as_source "$n" "$dest/$n"; then
        rm -rf "$dest/$n"   # 我们装的且没被改过，整目录换新不留僵尸
      elif marker_ok_dir "$dest" "$n"; then
        backup_move "$dest/$n" "$dest" "$n" "带我们的标记但你改过"
      else
        backup_move "$dest/$n" "$dest" "$n"
      fi
    fi
    cp -r "$SKILLS_DIR/$n" "$dest/$n"
    # 源包文件集已验过、里面不该有 marker；万一竞态塞进来一条
    # 同名符号链接，先删链接本身再写，绝不顺着它写到别处。
    rm -f "$dest/$n/$MARKER"
    { echo "$OWNER_ID"; echo "skill=$n"; } > "$dest/$n/$MARKER"
  done
  { for old in $(manifest_entries "$dest"); do in_list "$old" "$KNOWN_SKILLS" && echo "$old"; done; for n in $SELECTED; do echo "$n"; done; } | awk '!seen[$0]++' | write_manifest "$dest"
  echo "✓ $tool: 已装到 $dest"
}

# Cursor 的 globs 是逗号分隔的裸字符串，不是 YAML 数组——写成
# ["**/*.java"] 那种它不认，规则永远不自动触发，还不报错。
# 每个 skill 触发的文件也不一样：native-so 该盯 .cpp/.h，
# ipc-binder 该盯 .aidl，45 条全挂同一串 xml/java 只会一开文件
# 全涌进来。apk 是二进制，挂了也白挂，不挂。
cursor_globs() {
  case "$1" in
    android-audit)       echo '**/AndroidManifest.xml, **/*.java, **/*.kt, **/*.smali' ;;
    auth-session)        echo '**/*.java, **/*.kt, **/*.smali, **/AndroidManifest.xml' ;;
    biometric-auth)      echo '**/*.java, **/*.kt, **/*.smali, **/AndroidManifest.xml' ;;
    crypto-misuse)       echo '**/*.java, **/*.kt, **/*.kts, **/*.smali' ;;
    dynamic-code-loading) echo '**/*.java, **/*.kt, **/*.smali, **/AndroidManifest.xml' ;;
    intent-redirection)  echo '**/AndroidManifest.xml, **/*.java, **/*.kt, **/*.smali' ;;
    foreground-service)  echo '**/AndroidManifest.xml, **/*.java, **/*.kt, **/*.smali' ;;
    clipboard-data)      echo '**/*.java, **/*.kt, **/*.smali, **/AndroidManifest.xml' ;;
    zip-slip)            echo '**/*.java, **/*.kt, **/*.smali' ;;
    cert-validation)     echo '**/*.java, **/*.kt, **/*.smali, **/*network*config*.xml' ;;
    cleartext-traffic)   echo '**/AndroidManifest.xml, **/*network*config*.xml, **/*.java, **/*.kt' ;;
    content-provider)    echo '**/AndroidManifest.xml, **/*.java, **/*.kt, **/*.smali' ;;
    deep-link)           echo '**/AndroidManifest.xml, **/assetlinks.json, **/*.java, **/*.kt' ;;
    exported-components) echo '**/AndroidManifest.xml, **/*.java, **/*.kt, **/*.smali' ;;
    fileprovider)        echo '**/*file_paths*.xml, **/*provider_paths*.xml, **/AndroidManifest.xml, **/*.java, **/*.kt' ;;
    hardcoded-secrets)   echo '**/*.java, **/*.kt, **/*.kts, **/*.properties, **/strings.xml, **/google-services.json, **/*.gradle' ;;
    ipc-binder)          echo '**/*.aidl, **/*.java, **/*.kt, **/*.smali, **/AndroidManifest.xml' ;;
    native-so)           echo '**/*.c, **/*.cpp, **/*.cc, **/*.h, **/*.hpp, **/CMakeLists.txt, **/*.mk' ;;
    pending-intent)      echo '**/*.java, **/*.kt, **/*.smali, **/AndroidManifest.xml' ;;
    tapjacking-overlay)  echo '**/AndroidManifest.xml, **/*.java, **/*.kt, **/*.xml' ;;
    plaintext-storage)   echo '**/*.java, **/*.kt, **/*.smali, **/*backup*.xml, **/*data_extraction*.xml, **/AndroidManifest.xml' ;;
    privacy-permissions) echo '**/AndroidManifest.xml, **/*.java, **/*.kt, **/*.kts, **/*.gradle' ;;
    webview-bridge)      echo '**/*.java, **/*.kt, **/*.smali, **/*.html, **/*.js' ;;
    backup-rules) echo '**/AndroidManifest.xml, **/*backup*.xml, **/*data_extraction*.xml, **/*.java, **/*.kt' ;;
    accessibility-service) echo '**/AndroidManifest.xml, **/*accessibility*.xml, **/*.java, **/*.kt, **/*.smali' ;;
    notification-listener) echo '**/AndroidManifest.xml, **/*.java, **/*.kt, **/*.smali' ;;
    task-hijacking) echo '**/AndroidManifest.xml, **/*.java, **/*.kt' ;;
    flag-secure) echo '**/*.java, **/*.kt, **/*.smali' ;;
    play-integrity) echo '**/*.java, **/*.kt, **/*.smali' ;;
    broadcast-spoofing) echo '**/AndroidManifest.xml, **/*.java, **/*.kt, **/*.smali' ;;
    insecure-logging) echo '**/*.java, **/*.kt, **/*.kts, **/*.smali' ;;
    vpn-service) echo '**/AndroidManifest.xml, **/*.java, **/*.kt, **/*.smali' ;;
    autofill-service) echo '**/AndroidManifest.xml, **/*.java, **/*.kt, **/*.smali' ;;
    local-server) echo '**/*.java, **/*.kt, **/*.smali' ;;
    ime-keyboard) echo '**/AndroidManifest.xml, **/*.java, **/*.kt, **/*.smali' ;;
    media-projection) echo '**/AndroidManifest.xml, **/*.java, **/*.kt, **/*.smali' ;;
    account-manager) echo '**/AndroidManifest.xml, **/*.java, **/*.kt, **/*.smali' ;;
    device-admin) echo '**/AndroidManifest.xml, **/*device_admin*.xml, **/*.java, **/*.kt' ;;
    keystore) echo '**/*.java, **/*.kt, **/*.smali' ;;
    sms-otp) echo '**/AndroidManifest.xml, **/*.java, **/*.kt, **/*.smali' ;;
    package-installer) echo '**/AndroidManifest.xml, **/*.java, **/*.kt, **/*.smali' ;;
    nfc-hce) echo '**/AndroidManifest.xml, **/*apduservice*.xml, **/*.java, **/*.kt' ;;
    bluetooth-ble) echo '**/AndroidManifest.xml, **/*.java, **/*.kt, **/*.smali' ;;
    play-billing) echo '**/AndroidManifest.xml, **/*.java, **/*.kt, **/*.smali' ;;
    nearby-connections) echo '**/AndroidManifest.xml, **/*.java, **/*.kt, **/*.smali' ;;
    *)                   echo '**/*.java, **/*.kt, **/*.kts, **/*.smali' ;;  # 兜底,新 skill 记得在上面加自己的
  esac
}

build_mdc() {  # $1=skill名，.mdc 全文打到 stdout
  local n="$1" desc
  desc="$(sed -n 's/^description:[[:space:]]*//p' "$SKILLS_DIR/$n/SKILL.md" | head -1 || true)"
  echo "---"
  echo "description: $desc"
  echo "globs: $(cursor_globs "$n")"
  echo "alwaysApply: false"
  echo "---"
  awk 'BEGIN{n=0} n<2 && /^---[[:space:]]*$/{n++; next} n>=2{print}' "$SKILLS_DIR/$n/SKILL.md"
  echo ""
  echo "<!-- avh-owned: $OWNER_ID/$n -->"
}

install_cursor() {  # $1=项目目录 $2=dest
  local target="$1" dest="$2" n tmp
  if [ "$DRY_RUN" -eq 1 ]; then
    echo "[dry-run] 会把 $(echo $SELECTED | wc -w) 条 Cursor 规则装到 $dest"
    clean_stale "$dest" ".mdc" cursor
    for n in $SELECTED; do
      if [ -e "$dest/$n.mdc" ] || [ -L "$dest/$n.mdc" ]; then
        if ! marker_ok_mdc "$dest" "$n"; then
          backup_move "$dest/$n.mdc" "$dest" "$n.mdc"
        elif ! build_mdc "$n" | cmp -s - "$dest/$n.mdc"; then
          backup_move "$dest/$n.mdc" "$dest" "$n.mdc" "带我们的标记但你改过"
        fi
      fi
    done
    echo "[dry-run] 会写 manifest: $dest/$MANIFEST"
    return 0
  fi
  mkdir -p "$dest"
  clean_stale "$dest" ".mdc" cursor
  for n in $SELECTED; do
    # 先生成到临时文件比一比：带标记但被用户改过的 .mdc 先备份
    # 再覆盖，没改过的直接换。临时文件放 dest 里保证 mv 同盘。
    tmp="$(mktemp "$dest/.avh-tmp.XXXXXX")"
    build_mdc "$n" > "$tmp"
    if [ -e "$dest/$n.mdc" ] || [ -L "$dest/$n.mdc" ]; then
      if ! marker_ok_mdc "$dest" "$n"; then
        backup_move "$dest/$n.mdc" "$dest" "$n.mdc"
      elif ! cmp -s "$tmp" "$dest/$n.mdc"; then
        backup_move "$dest/$n.mdc" "$dest" "$n.mdc" "带我们的标记但你改过"
      fi
    fi
    mv "$tmp" "$dest/$n.mdc"
  done
  { for old in $(manifest_entries "$dest"); do in_list "$old" "$KNOWN_SKILLS" && echo "$old"; done; for n in $SELECTED; do echo "$n"; done; } | awk '!seen[$0]++' | write_manifest "$dest"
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
    if [ "$SELECTED" != "$KNOWN_SKILLS" ] && ! in_list "$old" "$SELECTED"; then
      remaining="$remaining $old"; continue
    fi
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
    claude|codex)
      # HOME 没设/是根目录/是相对路径时，dest 会拼成 /.claude/skills
      # 这种往根目录写的东西。先拦下，别等 mkdir -p 真去建。
      case "${HOME:-}" in
        ""|"/")
          echo "✗ HOME 不正常（'${HOME:-}'），没法确定装到哪，停。" >&2
          PREFLIGHT_FAIL=1 ;;
        /*) ;;
        *) echo "✗ HOME 不是绝对路径（$HOME），停。" >&2; PREFLIGHT_FAIL=1 ;;
      esac
      if [ "${TARGET_KIND[$_i]}" = claude ]; then
        TARGET_DIR[$_i]="${HOME:-}/.claude/skills"
      else
        TARGET_DIR[$_i]="${HOME:-}/.codex/skills"
      fi ;;
    cursor)
      _proj="$(resolve_target "${TARGET_ARG[$_i]:-$CALLER_PWD}")"
      # 解析失败（指到文件之类）、解析到根目录、指到已存在的
      # 非目录，都停。往 / 下面建 .cursor/rules 不是任何人想要的。
      if [ -z "$_proj" ] || [ "$_proj" = "/" ]; then
        echo "✗ --cursor 的项目目录不对（'${TARGET_ARG[$_i]:-$CALLER_PWD}'），要给一个真项目目录，别给根目录或文件。" >&2
        PREFLIGHT_FAIL=1
        _proj="/nonexistent-avh-target"
      elif [ -e "$_proj" ] && [ ! -d "$_proj" ]; then
        echo "✗ --cursor 指到的不是目录: $_proj" >&2
        PREFLIGHT_FAIL=1
      fi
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

# 同一个目标目录写了两遍（--cursor proj --cursor ./proj 这种）
# 只装/卸一次。以前原样跑两遍，卸载第二遍还报找不到 manifest。
_kinds=(); _args2=(); _dirs=(); _i=0
while [ $_i -lt ${#TARGET_KIND[@]} ]; do
  # 逐个比字符串,别用 case 模式:项目路径里带 * [ 这种字符时
  # 模式匹配会误判成重复/不重复。
  _dup=0; _j=0
  while [ $_j -lt ${#_dirs[@]} ]; do
    [ "${_dirs[$_j]}" = "${TARGET_DIR[$_i]}" ] && _dup=1
    _j=$((_j + 1))
  done
  if [ "$_dup" -eq 0 ]; then
    _kinds+=("${TARGET_KIND[$_i]}"); _args2+=("${TARGET_ARG[$_i]}")
    _dirs+=("${TARGET_DIR[$_i]}")
  fi
  _i=$((_i + 1))
done
TARGET_KIND=("${_kinds[@]}"); TARGET_ARG=("${_args2[@]}"); TARGET_DIR=("${_dirs[@]}")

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
