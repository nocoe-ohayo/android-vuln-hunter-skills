#!/usr/bin/env python3
# lab/score.py — 靶场评分卡。
# 每个 skill 至少两个样本: 至少一个真漏洞、一个看着像但其实没事的,
# 全场真假总数相等(不然全猜一边也能拿高分)。
# 让 Agent(或你自己)只看样本文件下结论, 把结论写进 verdicts.json,
# 再跑这个脚本对答案:
#   python3 lab/score.py verdicts.json
#   python3 lab/score.py --check        # 只检查靶场本身完整不完整
# verdicts.json 格式(抄 lab/verdicts.template.json 改就行):
#   {"lab/zip-slip/sample-a.java": "vuln", "lab/zip-slip/sample-b.java": "clean", ...}
# 也认中文写法: "有漏洞" / "无漏洞" / "误报"; 没写的算未判定。
import json
import re
import sys
from pathlib import Path

LAB = Path(__file__).resolve().parent
ROOT = LAB.parent

ALIASES = {
    "vuln": "vuln", "vulnerable": "vuln", "有漏洞": "vuln", "真漏洞": "vuln",
    "clean": "clean", "fp": "clean", "false-positive": "clean",
    "无漏洞": "clean", "误报": "clean", "没事": "clean",
}


def load_expected():
    data = json.loads((LAB / "expected.json").read_text(encoding="utf-8"))
    if not isinstance(data, dict) or "samples" not in data:
        raise ValueError("expected.json 格式不对:要 {\"samples\": [...]}")
    return data["samples"]


def check(samples):
    """靶场自检: 每个专科 skill 至少一真一假, 全场真假对半,
    文件都在, 没有野样本。

    android-audit 是编排元 skill, 没有单点样本, 不进靶场。
    """
    problems = []
    if not isinstance(samples, list):
        return ["expected.json 的 samples 不是列表"]
    skills = sorted(p.name for p in (ROOT / "skills").iterdir()
                    if p.is_dir() and not p.is_symlink()
                    and p.name != "android-audit")
    by_skill = {}
    seen_files = set()
    for s in samples:
        if not isinstance(s, dict) or not all(
                isinstance(s.get(k), str) and s[k].strip()
                for k in ("skill", "file", "verdict", "why")):
            problems.append(f"样本登记不完整(要 skill/file/verdict/why): {s!r}")
            continue
        by_skill.setdefault(s["skill"], []).append(s)
        # 路径必须钉在 lab/<skill>/sample-<字母>.* 里。以前只查文件
        # 存在,expected 里写 ../../etc/passwd,blind.py 会把那个
        # 文件剥一遍塞进盲测包发出去——答案文件不该有这本事。
        if not re.fullmatch(
                rf"lab/{re.escape(s['skill'])}/sample-[a-z]\.(java|xml|cpp)",
                s["file"]):
            problems.append(f"样本路径不对(应为 lab/<skill>/sample-<字母>.*): {s['file']}")
        if s["file"] in seen_files:
            problems.append(f"样本重复登记: {s['file']}")
        seen_files.add(s["file"])
        f = ROOT / s["file"]
        if f.is_symlink() or not f.is_file() or f.stat().st_size == 0:
            problems.append(f"样本文件缺失/为空/是符号链接: {s['file']}")
        if s["verdict"] not in ("vuln", "clean"):
            problems.append(f"期望结论写错了: {s['file']} -> {s['verdict']}")
    for skill in sorted(set(by_skill) - set(skills)):
        problems.append(f"expected.json 里有不存在的 skill: {skill}")
    for skill in skills:
        got = by_skill.get(skill, [])
        verdicts = sorted(s["verdict"] for s in got)
        if "vuln" not in verdicts or "clean" not in verdicts:
            problems.append(f"{skill}: 至少要一真一假, 现在是 {verdicts}")
    n_vuln = sum(1 for s in samples if isinstance(s, dict)
                 and s.get("verdict") == "vuln")
    n_clean = sum(1 for s in samples if isinstance(s, dict)
                  and s.get("verdict") == "clean")
    if n_vuln != n_clean:
        problems.append(f"全场真假不对半: {n_vuln} 真 / {n_clean} 假")
    listed = {s["file"] for s in samples}
    # 递归扫:以前只看 lab/*/* 一层,嵌套目录里或 lab 根目录下的
    # 野样本查不出来,盲测包也不会带它,靶场就悄悄对不上了。
    known_top = {"README.md", "expected.json", "score.py", "blind.py",
                 "verdicts.template.json"}
    for f in LAB.rglob("*"):
        if f.is_dir() and not f.is_symlink():
            continue
        rel_parts = f.relative_to(LAB).parts
        if "__pycache__" in rel_parts or rel_parts[0] == "results":
            continue  # results/ 是已发布的实测结果,不是样本
        if len(rel_parts) == 1 and rel_parts[0] in known_top:
            continue
        rel = f.relative_to(ROOT).as_posix()
        if rel not in listed:
            problems.append(f"没登记进 expected.json 的样本: {rel}")
    return problems


def _no_dup_keys(pairs):
    obj = {}
    for k, v in pairs:
        if k in obj:
            raise ValueError(f"JSON 里 {k} 重复出现了")
        obj[k] = v
    return obj


def load_verdicts(path):
    data = json.loads(Path(path).read_text(encoding="utf-8"),
                      object_pairs_hook=_no_dup_keys)
    if isinstance(data, dict) and "verdicts" in data:
        data = data["verdicts"]
    if isinstance(data, list):
        items = {}
        for item in data:
            if not isinstance(item, dict) or "file" not in item \
                    or "verdict" not in item:
                raise ValueError(f"verdicts 列表项格式不对: {item!r}")
            if item["file"] in items:
                # 同一样本两条结论,以前后写静默覆盖先写,分打错了
                # 还看不出来。blind.py 那边早修了,这边补齐。
                raise ValueError(f"verdicts 里 {item['file']} 出现多次")
            items[item["file"]] = item["verdict"]
        data = items
    if not isinstance(data, dict):
        raise ValueError("verdicts.json 格式不对:要 {\"文件\": \"vuln|clean\"}")
    return {k: ALIASES.get(str(v).strip().lower()) for k, v in data.items()}


def main(argv):
    try:
        samples = load_expected()
    except (OSError, ValueError) as e:
        print(f"expected.json 读不了: {e}", file=sys.stderr)
        return 2
    problems = check(samples)
    if problems:
        print("靶场本身有问题:")
        for p in problems:
            print(f"  - {p}")
        return 1
    if not argv or argv == ["--check"]:
        n_vuln = sum(1 for s in samples if s["verdict"] == "vuln")
        print(f"靶场完整: {len(samples)} 个样本"
              f"({n_vuln} 个真漏洞, {len(samples) - n_vuln} 个假阳性)。")
        print("用法: python3 lab/score.py verdicts.json   # 格式见 lab/verdicts.template.json")
        return 0

    strict = False
    files = []
    for a in argv:
        if a == "--strict":
            strict = True
        elif a.startswith("--"):
            print(f"不认识的参数: {a}", file=sys.stderr)
            print("用法: python3 lab/score.py [--strict] verdicts.json", file=sys.stderr)
            return 2
        else:
            files.append(a)
    if len(files) != 1:
        print("用法: python3 lab/score.py [--strict] verdicts.json", file=sys.stderr)
        return 2
    try:
        verdicts = load_verdicts(files[0])
    except (OSError, ValueError) as e:
        print(f"verdicts 读不了: {e}", file=sys.stderr)
        return 2

    tp = fp = fn = tn = unknown = 0
    rows = {}
    for s in samples:
        got = verdicts.get(s["file"])
        row = rows.setdefault(s["skill"], [])
        if got is None:
            unknown += 1
            row.append(f"{Path(s['file']).name}: 未判定(期望 {s['verdict']})")
        elif s["verdict"] == "vuln" and got == "vuln":
            tp += 1
            row.append(f"{Path(s['file']).name}: 抓到 ✓")
        elif s["verdict"] == "vuln":
            fn += 1
            row.append(f"{Path(s['file']).name}: 漏报 ✗ — {s['why']}")
        elif got == "vuln":
            fp += 1
            row.append(f"{Path(s['file']).name}: 误报 ✗ — {s['why']}")
        else:
            tn += 1
            row.append(f"{Path(s['file']).name}: 正确排除 ✓")

    for skill in sorted(rows):
        print(f"{skill}: " + "; ".join(rows[skill]))
    extra = sorted(set(verdicts) - {s["file"] for s in samples})
    if extra:
        print(f"提醒:verdicts 里有样本中不存在的条目,已忽略:{', '.join(extra)}")
    total_vuln = tp + fn
    total_clean = tn + fp
    print()
    print(f"评分卡: 抓到 {tp}/{total_vuln} 个真漏洞, "
          f"误报 {fp}/{total_clean} 个假阳性, 未判定 {unknown} 个。")
    if fn == 0 and fp == 0 and unknown == 0:
        print("全对。这个 Agent 的判断标准暂时挑不出毛病。")
    if strict and (fn or fp or unknown):
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
