#!/usr/bin/env python3
# lab/score.py — 靶场评分卡。
# 每个 skill 有两个样本: 一个真漏洞、一个看着像但其实没事的。
# 让 Agent(或你自己)只看样本文件下结论, 把结论写进 verdicts.json,
# 再跑这个脚本对答案:
#   python3 lab/score.py verdicts.json
#   python3 lab/score.py --check        # 只检查靶场本身完整不完整
# verdicts.json 格式(抄 lab/verdicts.template.json 改就行):
#   {"lab/zip-slip/sample-a.java": "vuln", "lab/zip-slip/sample-b.java": "clean", ...}
# 也认中文写法: "有漏洞" / "无漏洞" / "误报"; 没写的算未判定。
import json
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
    return data["samples"]


def check(samples):
    """靶场自检: 15 个专科 skill 各一真一假, 文件都在, 没有野样本。

    android-audit 是编排元 skill, 没有单点样本, 不进靶场。
    """
    problems = []
    skills = sorted(p.name for p in (ROOT / "skills").iterdir()
                    if p.is_dir() and p.name != "android-audit")
    by_skill = {}
    for s in samples:
        by_skill.setdefault(s["skill"], []).append(s)
        f = ROOT / s["file"]
        if not f.is_file() or f.stat().st_size == 0:
            problems.append(f"样本文件缺失或为空: {s['file']}")
        if s["verdict"] not in ("vuln", "clean"):
            problems.append(f"期望结论写错了: {s['file']} -> {s['verdict']}")
    for skill in skills:
        got = by_skill.get(skill, [])
        verdicts = sorted(s["verdict"] for s in got)
        if verdicts != ["clean", "vuln"]:
            problems.append(f"{skill}: 应有一真一假两个样本, 现在是 {verdicts}")
    listed = {s["file"] for s in samples}
    for f in LAB.glob("*/*"):
        if "__pycache__" in f.parts or f.parent.name == "results":
            continue  # results/ 是已发布的实测结果,不是样本
        rel = f.relative_to(ROOT).as_posix()
        if rel not in listed:
            problems.append(f"没登记进 expected.json 的样本: {rel}")
    return problems


def load_verdicts(path):
    data = json.loads(Path(path).read_text(encoding="utf-8"))
    if isinstance(data, dict) and "verdicts" in data:
        data = data["verdicts"]
    if isinstance(data, list):
        data = {item["file"]: item["verdict"] for item in data}
    out = {}
    for k, v in data.items():
        out[k] = ALIASES.get(str(v).strip().lower())
    return out


def main(argv):
    samples = load_expected()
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

    strict = "--strict" in argv
    files = [a for a in argv if not a.startswith("--")]
    if len(files) != 1:
        print("用法: python3 lab/score.py [--strict] verdicts.json", file=sys.stderr)
        return 2
    verdicts = load_verdicts(files[0])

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
