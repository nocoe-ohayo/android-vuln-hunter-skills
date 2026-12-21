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

    with tempfile.TemporaryDirectory() as td:
        pack = Path(td) / "pack"
        r = run("make", "--out", str(pack), "--seed", "42")
        assert r.returncode == 0, r.stderr
        key_path = Path(td) / "pack.key.json"
        assert key_path.is_file() and not (pack / "pack.key.json").exists()
        key = json.loads(key_path.read_text(encoding="utf-8"))["samples"]
        files = sorted(p.name for p in (pack / "samples").iterdir())
        assert len(files) == 30 and files == sorted(key), files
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
        assert r.returncode == 0 and "抓到 15/15" in r.stdout, r.stdout

        # 全报 vuln:抓满但误报 15/15,strict 失败。
        noisy = Path(td) / "noisy.json"
        noisy.write_text(json.dumps({n: "vuln" for n in key}), encoding="utf-8")
        r = run("score", "--key", str(key_path), "--strict", str(noisy))
        assert r.returncode == 1 and "误报 15/15" in r.stdout, r.stdout

    print("test-blind: ok")
    return 0


if __name__ == "__main__":
    sys.exit(main())
