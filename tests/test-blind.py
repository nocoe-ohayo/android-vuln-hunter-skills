#!/usr/bin/env python3
# tests/test-blind.py — lab/blind.py 的回归测试:盲测包不能泄题,打分要对。
import json
import subprocess
import sys
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
BLIND = ROOT / "lab" / "blind.py"
sys.dont_write_bytecode = True
sys.path.insert(0, str(ROOT / "lab"))
import blind  # noqa: E402
import score  # noqa: E402


def run(*args):
    return subprocess.run([sys.executable, str(BLIND), *args],
                          capture_output=True, text=True)


def main():
    # 剥注释:行注释/块注释/XML 注释去掉,字符串里的 // 保留。
    assert blind.strip_comments('String u = "https://x"; // 泄题\n', ".java") \
        == 'String u = "https://x";\n'
    assert "泄题" not in blind.strip_comments("/* 泄题 */\nint a;\n", ".cpp")
    assert blind.strip_comments("<!-- 泄题 -->\n<a/>\n", ".xml") == "<a/>\n"
    # Java 文本块里的 // 不是注释,别把字符串内容剥坏了。
    tb = 'String s = """\nhttps://x // 不是注释\n""";\n'
    assert "https://x // 不是注释" in blind.strip_comments(tb, ".java")
    # XML CDATA 里面的 <!-- --> 是数据,不是注释,别剥。
    assert "<!-- keep -->" in blind.strip_comments(
        "<a><![CDATA[<!-- keep -->]]></a><!-- drop -->\n", ".xml")
    # C++ raw string 里的 // 不是注释。
    assert "https://x // keep" in blind.strip_comments(
        'auto s = R"(https://x // keep)"; // drop\n', ".cpp")
    # interface/enum 声明的名字也要换,不然一样能配对。
    assert "SecretThing" not in blind.scrub_names(
        "interface SecretThing { SecretThing make(); }", 3)
    # C++ 数字分隔符不是引号:1'000 后面的注释以前原样漏进包里。
    assert "泄题" not in blind.strip_comments(
        "int x = 1'000; // 泄题\n", ".cpp")
    # 文本块里的空行是字符串内容,清理时不能删。
    assert "\n\n" in blind.strip_comments(
        'String s = \"\"\"\na\n\nb\n\"\"\";\n', ".java")
    # XML 属性值里的 <!-- --> 是数据,不是注释。
    assert "<!-- keep -->" in blind.strip_comments(
        '<a b="<!-- keep -->"/><!-- drop -->\n', ".xml")
    # 替换名和样本里已有的类名撞上时,两个类不能并成一个。
    scrubbed = blind.scrub_names(
        "class Sample01a {} class Foo { Sample01a x; Foo y; }", 1)
    assert scrubbed.count("class ") == 2
    assert len(set(__import__("re").findall(r"class (\w+)", scrubbed))) == 2

    with tempfile.TemporaryDirectory() as td:
        pack = Path(td) / "pack"
        r = run("make", "--out", str(pack), "--seed", "42")
        assert r.returncode == 0, r.stderr
        key_path = Path(td) / "pack.key.json"
        assert key_path.is_file() and not (pack / "pack.key.json").exists()
        key = json.loads(key_path.read_text(encoding="utf-8"))["samples"]
        files = sorted(p.name for p in (pack / "samples").iterdir())
        assert len(files) == 50 and files == sorted(key), files
        assert all(f.startswith("sample-") for f in files)
        # 盲测包里不能出现答案、skill 名、样本上下文注释。
        blob = "\n".join(p.read_text(encoding="utf-8")
                         for p in pack.rglob("*") if p.is_file())
        assert "样本上下文" not in blob
        for s in key.values():
            assert s["skill"] not in blob, s["skill"]
            assert s["why"] not in blob
        assert "expected" not in blob
        # 一真一假同名的类名不能留在包里,不然一眼配对:判一个,
        # 另一个反着填。API 名可以留,那是证据。
        for paired in ("SessionManager", "SessionCipher", "LinkActivity",
                       "PluginService", "SessionStore", "HelpActivity",
                       "Parser_parse"):
            assert paired not in blob, paired

        # --force 重做包:上一轮的 verdicts.json(等于旧答案)和
        # 旧样本必须清掉,不能留在包里发给下一个人。
        (pack / "verdicts.json").write_text('{"sample-01.java": "vuln"}')
        (pack / "samples" / "stale-leak.java").write_text("// old answer")
        r = run("make", "--out", str(pack), "--seed", "7", "--force")
        assert r.returncode == 0, r.stderr
        assert not (pack / "verdicts.json").exists()
        assert not (pack / "samples" / "stale-leak.java").exists()
        # 重新生成后 key 换了,后面的打分要用新 key。
        key = json.loads(key_path.read_text(encoding="utf-8"))["samples"]

        # 答案写进包里必须被拒绝。
        r = run("make", "--out", str(Path(td) / "p2"),
                "--key", str(Path(td) / "p2" / "key.json"))
        assert r.returncode != 0

        # 全对的 verdicts:strict 也过。
        perfect = Path(td) / "perfect.json"
        perfect.write_text(json.dumps(
            {n: s["verdict"] for n, s in key.items()}), encoding="utf-8")
        r = run("score", "--key", str(key_path), "--strict", str(perfect))
        assert r.returncode == 0 and "抓到 25/25" in r.stdout, r.stdout

        # 全报 vuln:抓满但误报 25/25,strict 失败。
        noisy = Path(td) / "noisy.json"
        noisy.write_text(json.dumps({n: "vuln" for n in key}), encoding="utf-8")
        r = run("score", "--key", str(key_path), "--strict", str(noisy))
        assert r.returncode == 1 and "误报 25/25" in r.stdout, r.stdout

        # key 权限收紧;已有 key 不加 --force 不许覆盖。
        assert (key_path.stat().st_mode & 0o777) == 0o600
        r = run("make", "--out", str(Path(td) / "p3"),
                "--key", str(key_path))
        assert r.returncode != 0
        # 包里有不认识的文件,--force 也不许带着它一起发出去。
        (pack / "notes.txt").write_text("old answer notes")
        r = run("make", "--out", str(pack), "--seed", "9", "--force")
        assert r.returncode != 0 and (pack / "notes.txt").exists()
        (pack / "notes.txt").unlink()
        # 包/key 写进仓库子目录拒绝(以前只拦仓库根)。
        r = run("make", "--out", str(ROOT / "lab" / "blind-pack-x"))
        assert r.returncode != 0
        assert not (ROOT / "lab" / "blind-pack-x").exists()
        # verdicts 带目录 key 撞名:报错,不静默覆盖。
        dup = Path(td) / "dup.json"
        dup.write_text(json.dumps(
            {"a/sample-01.java": "vuln", "b/sample-01.java": "clean"}))
        r = run("score", "--key", str(key_path), str(dup))
        assert r.returncode == 2, (r.returncode, r.stdout, r.stderr)
        # --out 是断链:人话拒绝返回 2,不抛栈。
        dangling = Path(td) / "dangling-pack"
        dangling.symlink_to(Path(td) / "nowhere")
        r = run("make", "--out", str(dangling))
        assert r.returncode == 2 and "Traceback" not in r.stderr, r.stderr
        # verdicts 里重复 key / 同一样本两条结论:报错,不静默覆盖。
        dupkey = Path(td) / "dupkey.json"
        dupkey.write_text('{"sample-01.java": "vuln",'
                          ' "sample-01.java": "clean"}')
        r = run("score", "--key", str(key_path), str(dupkey))
        assert r.returncode == 2, (r.returncode, r.stdout, r.stderr)
        duplist = Path(td) / "duplist.json"
        duplist.write_text(json.dumps([
            {"file": "lab/zip-slip/sample-a.java", "verdict": "vuln"},
            {"file": "lab/zip-slip/sample-a.java", "verdict": "clean"}]))
        try:
            score.load_verdicts(duplist)
            raise AssertionError("重复条目应该报错")
        except ValueError:
            pass
        # 嵌套目录里的野样本 --check 要查得出来(以前只看一层)。
        nested = ROOT / "lab" / "zip-slip" / "nested"
        nested.mkdir(exist_ok=True)
        try:
            (nested / "evil.java").write_text("// wild")
            r = subprocess.run(
                [sys.executable, str(ROOT / "lab" / "score.py"), "--check"],
                capture_output=True, text=True)
            assert r.returncode != 0 and "evil.java" in r.stdout, r.stdout
        finally:
            (nested / "evil.java").unlink(missing_ok=True)
            nested.rmdir()
        # 坏 verdicts 文件:人话报错返回 2,不抛栈。
        bad = Path(td) / "bad.json"
        bad.write_text("{not json")
        r = run("score", "--key", str(key_path), str(bad))
        assert r.returncode == 2 and "Traceback" not in r.stderr

    print("test-blind: ok")
    return 0


if __name__ == "__main__":
    sys.exit(main())
