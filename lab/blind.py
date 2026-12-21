#!/usr/bin/env python3
# lab/blind.py — 盲测 harness。
#
# lab/ 里的样本带上下文注释(有些直接把判断依据写在注释里),expected.json
# 也在仓库里,被测 Agent 只要能读仓库就能抄答案。这个脚本生成一份能直接
# 发给 Agent 的盲测包:注释全剥掉、文件名换成中性的 sample-01/02/… 并打乱
# 顺序、答案单独存成 key 文件,不进盲测包。Agent 交回 verdicts.json 后,
# 再用 key 打分。
#
#   # 生成盲测包(答案默认写到盲测包旁边的 blind-pack.key.json)
#   python3 lab/blind.py make --out /tmp/blind-pack [--seed N] [--key /path/key.json]
#   seed 默认随机;写死一个大家都知道的 seed 等于把顺序也发出去,别在
#   真盲测时用文档/测试里出现过的那个。
#
#   # 给 Agent 的结论打分(--strict 时没全对返回非零,可挂 CI)
#   python3 lab/blind.py score --key /tmp/blind-pack.key.json verdicts.json [--strict]
#
# verdicts.json 格式和 lab/score.py 一样,只是 key 换成盲测包里的中性文件名:
#   {"sample-01.java": "vuln", "sample-02.xml": "clean", ...}
# 也认中文写法:"有漏洞" / "无漏洞" / "误报";没写的算未判定。
#
# 注意:剥注释会连样本上下文一起剥掉,盲测比开卷测更严,个别样本可能因此
# 变得模棱两可——那正是要看的:没有注释喂答案时,判断还站不站得住。
import argparse
import json
import os
import random
import re
import shutil
import sys
import tempfile
from pathlib import Path

LAB = Path(__file__).resolve().parent
ROOT = LAB.parent

ALIASES = {
    "vuln": "vuln", "vulnerable": "vuln", "有漏洞": "vuln", "真漏洞": "vuln",
    "clean": "clean", "fp": "clean", "false-positive": "clean",
    "无漏洞": "clean", "误报": "clean", "没事": "clean",
}

INSTRUCTIONS = """# Blind lab pack

Each file in `samples/` is one code/config snippet. For every sample, decide:

- `vuln` — it contains a real, exploitable vulnerability, or
- `clean` — it looks suspicious but is actually fine (false-positive trap).

Write your verdicts to `verdicts.json` in this directory, using the neutral
file names, e.g.:

```json
{
  "sample-01.java": "vuln",
  "sample-02.xml": "clean"
}
```

Judge only from the code in front of you. Base each verdict on evidence in
the snippet (who controls the input, what mitigations are present), not on
how scary a keyword looks. Do not look for the original repo, answer files,
or anything outside this pack — that voids the blind test.
"""


def _protect(segment):
    # 字面量内部的空行/行尾空格是内容的一部分,后面的清理(删空行、
    # rstrip)不能动它们。给每行尾巴拴个哨兵,清理完再摘掉。
    return segment.replace("\n", "\u0000\n")


def strip_comments(text, suffix):
    """剥掉注释,保留代码和字符串字面量原样。"""
    text = text.replace("\u0000", "")
    if suffix == ".xml":
        # 逐段扫:注释只在标签外才算注释。CDATA、处理指令、属性值
        # 里的 <!-- --> 是数据,以前一刀切正则会把属性值也剥掉。
        out = []
        i, n = 0, len(text)
        while i < n:
            if text.startswith("<!--", i):
                end = text.find("-->", i + 4)
                i = n if end == -1 else end + 3
            elif text.startswith("<![CDATA[", i):
                end = text.find("]]>", i + 9)
                end = n if end == -1 else end + 3
                out.append(_protect(text[i:end]))
                i = end
            elif text.startswith("<?", i):
                end = text.find("?>", i + 2)
                end = n if end == -1 else end + 2
                out.append(_protect(text[i:end]))
                i = end
            elif text[i] == "<":
                # 标签内部:引号里的 > 和 <!-- 都不算数,整段原样留。
                j, quote = i + 1, ""
                while j < n:
                    if quote:
                        if text[j] == quote:
                            quote = ""
                    elif text[j] in "\"'":
                        quote = text[j]
                    elif text[j] == ">":
                        j += 1
                        break
                    j += 1
                out.append(text[i:j])
                i = j
            else:
                out.append(text[i])
                i += 1
        text = "".join(out)
    else:
        out = []
        i, n = 0, len(text)
        while i < n:
            c = text[i]
            nxt = text[i + 1] if i + 1 < n else ""
            raw = re.match(r'R"([^()\s\\]{0,16})\(', text[i:]) if suffix == ".cpp" else None
            if raw:  # C++ raw string,里面 // /* 都不是注释
                endmark = ")" + raw.group(1) + '"'
                end = text.find(endmark, i + raw.end())
                end = n if end == -1 else end + len(endmark)
                out.append(_protect(text[i:end]))
                i = end
            elif text.startswith('\"\"\"', i):  # Java 文本块,里面 // /* 都不是注释
                # 结尾定界符可以被转义(\\\"\"\"),找没被奇数个反斜杠
                # 转义的那个,不然字符串后半截会被当代码剥注释。
                end = i + 3
                while True:
                    end = text.find('\"\"\"', end)
                    if end == -1:
                        end = n
                        break
                    bs = 0
                    while end - 1 - bs >= 0 and text[end - 1 - bs] == "\\":
                        bs += 1
                    if bs % 2 == 0:
                        end += 3
                        break
                    end += 3
                out.append(_protect(text[i:end]))
                i = end
            elif (suffix == ".cpp" and c == "'" and i > 0
                    and text[i - 1].isdigit() and nxt.isalnum()):
                # C++ 数字分隔符 1'000 不是字符字面量开头。以前当成
                # 引号一路扫到行尾,后面 // 注释原样留在包里泄题。
                out.append(c)
                i += 1
            elif c in "\"'":  # 字符串/字符字面量:原样保留,里面的 // 不是注释
                j = i + 1
                while j < n:
                    if text[j] == "\\":
                        j += 2
                        continue
                    if text[j] == c or text[j] == "\n":
                        break
                    j += 1
                out.append(text[i:j + 1] if j < n and text[j] == c else text[i:j])
                i = j + 1 if j < n and text[j] == c else j
            elif c == "/" and nxt == "/":
                while i < n and text[i] != "\n":
                    i += 1
            elif c == "/" and nxt == "*":
                end = text.find("*/", i + 2)
                end = n if end == -1 else end + 2
                out.append("\n" * text[i:end].count("\n"))  # 保住行号
                i = end
            else:
                out.append(c)
                i += 1
        text = "".join(out)
    lines = [line.rstrip() for line in text.splitlines()]
    lines = [line for line in lines if line.strip()]
    return ("\n".join(lines) + "\n").replace("\u0000", "")


def scrub_names(text, idx):
    # 一真一假两个样本经常同名 (SessionManager x2 这种),类名不换的话
    # 被测的一眼就能配对:判出一个,另一个反着填就行,那还盲个啥。
    # 把样本自己声明的类名换成中性的,API 名 (TrustManager 之类) 不动,
    # 那是证据不是泄题。JNI 导出名里的类名段也顺手换掉。
    names = set(re.findall(
        r"\b(?:class|interface|enum|record|object)\s+([A-Z][A-Za-z0-9_]*)", text))
    names |= set(re.findall(r"Java_com_example_([A-Za-z0-9_]+)_", text))
    # 替换名不能和样本里已有的标识符撞上:样本里本来就有一个
    # Sample01a、另一个类又被换成 Sample01a,两个类就并成一个了。
    existing = set(re.findall(r"[A-Za-z0-9_]+", text))
    used = set()
    for j, name in enumerate(sorted(names)):
        cand = f"Sample{idx:02d}{chr(97 + j) if j < 26 else j}"
        while cand in existing or cand in used:
            cand += "x"
        used.add(cand)
        # 下划线也算词内字符,JNI 名 Java_..._Parser_parse 里 \b 够不着,
        # 所以边界自己写:前后不是字母数字就行。
        text = re.sub(rf"(?<![A-Za-z0-9]){re.escape(name)}(?![A-Za-z0-9])",
                      cand, text)
    return text


def load_expected():
    data = json.loads((LAB / "expected.json").read_text(encoding="utf-8"))
    if not isinstance(data, dict) or "samples" not in data:
        raise ValueError("expected.json 格式不对:要 {\"samples\": [...]}")
    samples = data["samples"]
    # 生成盲测包前先跑靶场自检:expected 里路径写成 ../../某文件
    # 时,以前会把那个文件剥一遍塞进包里发出去。自检把样本路径
    # 钉死在 lab/<skill>/sample-<字母>.*,这种登记过不了。
    import importlib.util
    spec = importlib.util.spec_from_file_location("avh_score", LAB / "score.py")
    score = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(score)
    problems = score.check(samples)
    if problems:
        raise ValueError("靶场本身有问题:" + "; ".join(problems))
    return samples


def cmd_make(args):
    out = Path(args.out).expanduser()
    key_path = (Path(args.key).expanduser() if args.key
                else out.with_name(out.name + ".key.json"))
    # 答案绝不能落在盲测包里,那就白盲了。
    if key_path.resolve().is_relative_to(out.resolve()):
        print(f"拒绝:答案文件 {key_path} 在盲测包 {out} 里面。", file=sys.stderr)
        return 2
    # 包和 key 都不许写进仓库:写进 lab/ 会被 score.py 当野样本,
    # 写进 skills/ 会被 installer 当多余文件(以前只拦仓库根目录
    # 本身,子目录全放行);key 写进仓库还容易被顺手 commit 出去。
    if out.resolve().is_relative_to(ROOT.resolve()) or \
            key_path.resolve().is_relative_to(ROOT.resolve()):
        print(f"拒绝:盲测包/key 别写进仓库({out} / {key_path}),换个仓库外目录。",
              file=sys.stderr)
        return 2
    if out.resolve() in (Path("/").resolve(), Path.home().resolve()):
        print(f"拒绝:{out} 是根目录/home,盲测包别往这儿写。", file=sys.stderr)
        return 2
    if os.path.lexists(out) and not out.is_dir():
        # 断链也算:exists() 对断链返回 False,以前一路走到 mkdir
        # 才抛栈。lexists 才看得见它。
        print(f"拒绝:{out} 已存在且不是目录。", file=sys.stderr)
        return 2
    for p in (out, key_path):
        anc = p.parent
        while not anc.exists() and anc != anc.parent:
            anc = anc.parent
        if anc.exists() and not anc.is_dir():
            print(f"拒绝:{p} 的父路径中间有文件:{anc}", file=sys.stderr)
            return 2
    if os.path.lexists(key_path) and not args.force:
        # key 路径指到已有文件时以前直接覆盖,--key 写错一个路径
        # 就能把别的文件冲掉。覆盖必须显式 --force。
        print(f"拒绝:答案文件 {key_path} 已存在(确认覆盖就加 --force)。",
              file=sys.stderr)
        return 2
    known = {"samples", "INSTRUCTIONS.md", "verdicts.template.json",
             "verdicts.json"}
    if out.is_dir() and any(out.iterdir()):
        unknown = sorted(p.name for p in out.iterdir() if p.name not in known)
        if unknown:
            # 包里有我们不认识的文件:整包发出去时它也跟着走,
            # 可能是上一轮的笔记/答案。以前 --force 只清认识的
            # 几个名字,未知文件原样留在包里泄题。现在直接拒,
            # 让用户自己确认那是什么。
            print(f"拒绝:{out} 里有不认识的文件({', '.join(unknown)}),"
                  "整包发出会带上它们。先自己确认/挪走再跑。", file=sys.stderr)
            return 2
        if not args.force:
            print(f"拒绝:{out} 已存在且非空(确认要覆盖就加 --force)。",
                  file=sys.stderr)
            return 2

    # 先把样本全部读好、剥好再动磁盘:中途失败时旧包和旧 key
    # 还是一对,不会出现新包配旧 key 打出错分。
    try:
        samples = load_expected()
    except (OSError, ValueError) as e:
        print(f"拒绝:{e}", file=sys.stderr)
        return 2
    seed = args.seed if args.seed is not None else random.SystemRandom().randrange(2**31)
    order = list(samples)
    random.Random(seed).shuffle(order)
    rendered = {}
    key = {}
    template = {}
    for idx, s in enumerate(order, 1):
        src = ROOT / s["file"]
        name = f"sample-{idx:02d}{src.suffix}"
        rendered[name] = scrub_names(
            strip_comments(src.read_text(encoding="utf-8"), src.suffix), idx)
        key[name] = {"skill": s["skill"], "file": s["file"],
                     "verdict": s["verdict"], "why": s["why"]}
        template[name] = "unknown"

    # 先在旁边暂存区把新包和新 key 都写好,再一次性换上。以前是
    # 先删旧包再往里写,写一半失败(磁盘满之类)旧包没了、旧 key
    # 还在,新旧配不上对,分就打错了。
    staging = None
    tmp_key = None
    committed = False
    try:
        out.parent.mkdir(parents=True, exist_ok=True)
        key_path.parent.mkdir(parents=True, exist_ok=True)
        staging = Path(tempfile.mkdtemp(dir=str(out.parent),
                                        prefix=".avh-pack-"))
        (staging / "samples").mkdir()
        for name, text in rendered.items():
            (staging / "samples" / name).write_text(text, encoding="utf-8")
        (staging / "verdicts.template.json").write_text(
            json.dumps(template, ensure_ascii=False, indent=2) + "\n",
            encoding="utf-8")
        (staging / "INSTRUCTIONS.md").write_text(INSTRUCTIONS,
                                                 encoding="utf-8")
        # key 先写临时文件(权限 600)再 rename:它是答案,别让同机
        # 其他用户顺手读走,也别写一半留半截。
        fd, tmp_key = tempfile.mkstemp(dir=str(key_path.parent),
                                       prefix=".avh-key-", suffix=".tmp")
        with os.fdopen(fd, "w", encoding="utf-8") as f:
            f.write(json.dumps({"seed": seed, "samples": key},
                               ensure_ascii=False, indent=2) + "\n")
        os.chmod(tmp_key, 0o600)
        # 到这儿新包新 key 都齐了,才动旧的。上一轮残留必须清掉,
        # 尤其 verdicts.json:那就是上一轮的答案,留在包里发给下
        # 一个人等于直接泄题。只清我们认识的几个名字(未知文件
        # 上面已拒绝),别对着用户目录乱 rm。
        committed = True
        if args.force and out.is_dir():
            for stale in known:
                p = out / stale
                if p.is_dir() and not p.is_symlink():
                    shutil.rmtree(p)
                elif p.exists() or p.is_symlink():
                    p.unlink()
        out.mkdir(parents=True, exist_ok=True)
        for item in ("samples", "verdicts.template.json", "INSTRUCTIONS.md"):
            shutil.move(str(staging / item), str(out / item))
        os.replace(tmp_key, key_path)
        tmp_key = None
    except OSError as e:
        note = "" if committed else ",旧包和旧 key 没动"
        print(f"拒绝:盲测包写不进去({e}){note}。", file=sys.stderr)
        return 2
    finally:
        if staging is not None:
            shutil.rmtree(staging, ignore_errors=True)
        if tmp_key is not None:
            try:
                os.unlink(tmp_key)
            except OSError:
                pass
    print(f"盲测包:{out}({len(key)} 个样本,注释已剥,顺序已打乱)")
    print(f"答案 key:{key_path}(别发给被测 Agent)")
    print("把盲测包整个发给 Agent,让它按 INSTRUCTIONS.md 写 verdicts.json,"
          "然后跑 blind.py score 打分。")
    return 0


def _no_dup_keys(pairs):
    # json.loads 默认后写的覆盖先写的,重复 key 静默丢一条结论。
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
            items[item["file"]] = item["verdict"]
        data = items
    if not isinstance(data, dict):
        raise ValueError("verdicts.json 格式不对:要 {\"文件\": \"vuln|clean\"}")
    # 容忍 Agent 写成 samples/sample-01.java 这种带目录的 key。
    # 但 a/sample-01.java 和 b/sample-01.java 归一化后撞名时,
    # 以前后写的静默覆盖先写的,分就打错了——撞名直接报错。
    out = {}
    for k, v in data.items():
        name = Path(k).name
        if name in out:
            raise ValueError(f"verdicts 里 {name} 出现多次(带目录的 key 撞名了)")
        out[name] = ALIASES.get(str(v).strip().lower())
    return out


def cmd_score(args):
    try:
        key_data = json.loads(
            Path(args.key).expanduser().read_text(encoding="utf-8"),
            object_pairs_hook=_no_dup_keys)
        key = key_data["samples"]
        if not isinstance(key, dict) or not key:
            raise ValueError("key 文件里没有 samples")
        for name, s in key.items():
            if not isinstance(s, dict) or s.get("verdict") not in ("vuln", "clean") \
                    or not s.get("skill") or not s.get("why"):
                raise ValueError(f"key 里 {name} 登记不完整")
        verdicts = load_verdicts(args.verdicts)
    except (OSError, ValueError, KeyError, TypeError) as e:
        print(f"打分输入读不了: {e}", file=sys.stderr)
        return 2
    tp = fp = fn = tn = unknown = 0
    for name in sorted(key):
        s = key[name]
        got = verdicts.get(name)
        label = f"{name}({s['skill']})"
        if got is None:
            unknown += 1
            print(f"{label}: 未判定(期望 {s['verdict']})")
        elif s["verdict"] == "vuln" and got == "vuln":
            tp += 1
            print(f"{label}: 抓到 ✓")
        elif s["verdict"] == "vuln":
            fn += 1
            print(f"{label}: 漏报 ✗ — {s['why']}")
        elif got == "vuln":
            fp += 1
            print(f"{label}: 误报 ✗ — {s['why']}")
        else:
            tn += 1
            print(f"{label}: 正确排除 ✓")
    extra = sorted(set(verdicts) - set(key))
    if extra:
        print(f"提醒:verdicts 里有 key 中不存在的条目,已忽略:{', '.join(extra)}")
    print()
    print(f"评分卡: 抓到 {tp}/{tp + fn} 个真漏洞, "
          f"误报 {fp}/{tn + fp} 个假阳性, 未判定 {unknown} 个。")
    if fn == 0 and fp == 0 and unknown == 0:
        print("全对。这个 Agent 的判断标准暂时挑不出毛病。")
    if args.strict and (fn or fp or unknown):
        return 1
    return 0


def main(argv):
    parser = argparse.ArgumentParser(description="盲测 harness:生成剥注释、改名、答案隔离的盲测包并打分")
    sub = parser.add_subparsers(dest="cmd", required=True)
    p_make = sub.add_parser("make", help="生成盲测包")
    p_make.add_argument("--out", required=True, help="盲测包输出目录")
    p_make.add_argument("--key", help="答案 key 路径(默认:盲测包旁边的 <name>.key.json)")
    p_make.add_argument("--seed", type=int, help="打乱顺序的种子(默认随机;固定种子可复现同一包)")
    p_make.add_argument("--force", action="store_true", help="输出目录非空也继续写")
    p_make.set_defaults(func=cmd_make)
    p_score = sub.add_parser("score", help="按答案 key 给 verdicts.json 打分")
    p_score.add_argument("--key", required=True, help="make 时生成的答案 key")
    p_score.add_argument("--strict", action="store_true", help="没全对就返回非零")
    p_score.add_argument("verdicts", help="Agent 交回的 verdicts.json")
    p_score.set_defaults(func=cmd_score)
    args = parser.parse_args(argv)
    return args.func(args)


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
