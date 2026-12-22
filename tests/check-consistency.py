#!/usr/bin/env python3
# tests/check-consistency.py — 防数字漂移。
# 这个仓的 skill 数、样本数、版本号散在十几个文件里,
# 以前真漂过:README 写 16 个,装出来 13 个。
# 加 skill / 加样本 / 发新版之前跑一遍:
#   python3 tests/check-consistency.py
# 对不上就逐条打印哪边错了,退出码非零。CI 里也挂了。
import hashlib
import json
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
problems = []


def read(p):
    return (ROOT / p).read_text(encoding="utf-8")


def check(cond, msg):
    if not cond:
        problems.append(msg)


def flat(text):
    # README 会折行,"21 真\n21 假" 这种,压平再找
    return re.sub(r"\s+", " ", text)


skills = sorted(p.name for p in (ROOT / "skills").iterdir() if p.is_dir())
n = len(skills)
specialists = [s for s in skills if s != "android-audit"]

install_sh = read("install.sh")
install_js = read("bin/install.js")
readme = read("README.md")
readme_zh = read("README.zh-CN.md")
masvs = read("docs/masvs-map.md")
orchestrator = read("skills/android-audit/SKILL.md")

# 1. 名单:目录、两个安装器、两份 README、MASVS 表,必须是同一份
m = re.search(r'KNOWN_SKILLS="([^"]+)"', install_sh)
check(m and sorted(m.group(1).split()) == skills,
      f"install.sh KNOWN_SKILLS 和 skills/ 目录对不上: {m.group(1) if m else '没找到'}")
m = re.search(r"const EXPECTED = \[(.*?)\];", install_js, re.S)
js_names = sorted(re.findall(r"'([a-z-]+)'", m.group(1))) if m else []
check(js_names == skills, f"bin/install.js EXPECTED 和 skills/ 目录对不上: {js_names}")
for label, text in [("README.md", readme), ("README.zh-CN.md", readme_zh),
                    ("docs/masvs-map.md", masvs)]:
    linked = sorted(set(re.findall(r"skills/([a-z-]+)/SKILL\.md", text)))
    check(linked == skills, f"{label} 里的 skill 链接和目录对不上: {linked}")
for s in specialists:
    check(s in orchestrator, f"android-audit 路由表里没提 {s},全量审计会漏掉它")

# 2. 每个 SKILL.md 的 frontmatter 和必备章节
for s in skills:
    text = read(f"skills/{s}/SKILL.md")
    check(re.search(rf"^name: {re.escape(s)}$", text, re.M),
          f"skills/{s}/SKILL.md frontmatter name 不是 {s}")
    check(re.search(r"^description:\s*\S", text, re.M),
          f"skills/{s}/SKILL.md 没 description")
    # 只查核心章节。Overlap 是后来几个 skill 才有的,
    # 不逼老 skill 为过检查批量补模板段。
    for section in ["安全门", "不可信内容", "False-positive",
                    "Evidence requirements", "Severity guide",
                    "Report template"]:
        check(section in text, f"skills/{s}/SKILL.md 缺 {section} 章节")

# 3. install.sh 的内容指纹表:文件集精确、哈希对得上
#    (改了 SKILL.md 忘了更新指纹,本地 install 会当成假包去下载)
hash_block = re.search(r'SKILL_HASHES="\n(.*?)\n"', install_sh, re.S)
listed = {}
if hash_block:
    for line in hash_block.group(1).splitlines():
        path, _, digest = line.partition(" ")
        listed[path.strip()] = digest.strip()
actual = sorted(str(p.relative_to(ROOT))
                for p in (ROOT / "skills").rglob("*") if p.is_file())
check(sorted(listed) == actual,
      f"install.sh SKILL_HASHES 文件集和 skills/ 对不上: "
      f"表里 {sorted(listed)},实际 {actual}")
for path, digest in listed.items():
    if (ROOT / path).is_file():
        real = hashlib.sha256((ROOT / path).read_bytes()).hexdigest()
        check(real == digest, f"install.sh 里 {path} 的指纹过期了,重新 sha256sum 抄过来")

# 4. 版本号:package.json / plugin.json / install.sh 钉的 tag /
#    --version / 两份 README 的 curl 链接,全得是同一个
version = json.loads(read("package.json"))["version"]
plugin = json.loads(read(".claude-plugin/plugin.json"))
check(plugin["version"] == version,
      f"plugin.json 版本 {plugin['version']} != package.json {version}")
check(f'PINNED_REF="v{version}"' in install_sh,
      f"install.sh PINNED_REF 不是 v{version}")
check(f'echo "{version}"' in install_sh,
      f"install.sh --version 不是 {version}")
for label, text in [("README.md", readme), ("README.zh-CN.md", readme_zh)]:
    check(f"/v{version}/install.sh" in text,
          f"{label} curl 链接没钉 v{version}(tag 不存在的话直接 404)")
for label, desc in [("package.json", json.loads(read("package.json"))["description"]),
                    ("plugin.json", plugin["description"]),
                    ("marketplace.json",
                     json.loads(read(".claude-plugin/marketplace.json"))
                     ["plugins"][0]["description"])]:
    check(desc.startswith(f"{n} "),
          f"{label} description 开头不是 {n} 个 skill: {desc!r}")

# 5. 安装器里写死的 skill 数(usage 和全选判定)
check(f"列出 {n} 个 skill" in install_sh, "install.sh usage 里 skill 数不对")
check(f"列出 {n} 个 skill" in install_js, "bin/install.js usage 里 skill 数不对")
check(f'-eq {n} ]' in install_sh,
      f"install.sh 全选判定不是 -eq {n},反序全选卸载会出问题")

# 6. Cursor globs:两个安装器每条都得有、且一致
#    (漏一条就落默认 globs,规则触发时机就变了,还不报错)
sh_globs = dict(re.findall(r"^\s{4}([a-z-]+)\)\s+echo '([^']+)'", install_sh, re.M))
js_block = re.search(r"const CURSOR_GLOBS = \{(.*?)\};", install_js, re.S)
js_globs = dict(re.findall(r"'([a-z-]+)': '([^']+)'", js_block.group(1))) if js_block else {}
check(sorted(sh_globs) == skills,
      f"install.sh cursor_globs 没覆盖全部 skill: {sorted(sh_globs)}")
check(sh_globs == js_globs, "install.sh 和 bin/install.js 的 cursor globs 不一致")

# 7. 靶场数字:expected.json 是源头,README/lab README 跟着它
samples = json.loads(read("lab/expected.json"))["samples"]
total = len(samples)
vuln = sum(1 for s in samples if s["verdict"] == "vuln")
clean = total - vuln
for s in specialists:
    kinds = {x["verdict"] for x in samples if x["skill"] == s}
    check(kinds == {"vuln", "clean"}, f"lab 里 {s} 不是一真一假齐全: {kinds}")
check(f"{total} samples" in flat(readme), f"README.md 样本数不是 {total}")
check(f"({vuln}/{clean})" in flat(readme), f"README.md 真假数不是 {vuln}/{clean}")
for label, text in [("README.zh-CN.md", readme_zh), ("lab/README.md", read("lab/README.md"))]:
    check(f"{total} 个样本" in flat(text), f"{label} 样本数不是 {total}")
    check(f"{vuln} 真 {clean} 假" in flat(text), f"{label} 真假数不是 {vuln}/{clean}")
check(f"{n} skills" in flat(readme), f"README.md 没写 {n} skills")
check(f"{len(specialists)} specialist" in flat(readme),
      f"README.md 专科数不是 {len(specialists)}")
check(f"{n} 个" in flat(readme_zh), f"README.zh-CN.md 没写 {n} 个")

if problems:
    print(f"✗ 一致性检查没过,{len(problems)} 处:")
    for p in problems:
        print(f"  - {p}")
    sys.exit(1)
print(f"✓ 一致性 ok:{n} skills({len(specialists)} 专科),"
      f"lab {total} 样本({vuln} 真 {clean} 假),版本 {version}")
