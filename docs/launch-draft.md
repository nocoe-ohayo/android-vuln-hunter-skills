# launch 草稿(没发,等我点头再说)

写给自己看的。发之前再改一遍,
数字以发的那天仓库为准。

## X

ai audit apk be like: exported activity = critical,
webview = rce, api_key string = secret leak.
100 findings, 90 fake, real one buried.

so i wrote down how i actually judge.
37 skills for claude code / codex / cursor.
1 orchestrator + 36 specialist.
each one: when to use, workflow, pitfalls,
false positive exclude, evidence, severity.

lab has 74 samples, 37 real 37 trap.
blind test on old 30 tied btw. with skills
and without, same score. proves nothing yet,
i wrote that in readme first line.
new samples not run, no score, don't quote one.

github.com/nocoe-ohayo/android-vuln-hunter-skills

## Show HN / reddit 标题备选

- Show HN: 37 agent skills that teach an AI to audit an APK like a researcher, not a scanner
- i got tired of AI reporting every exported Activity as critical, so i wrote my audit workflow as skills

## 正文骨架(英文,短句)

problem first. scanner output is clues, not findings.
model is not stupid, nobody wrote down the judging.

what is in it: routing, overlap adjudication,
exclusion rules, evidence bar, report template.
newest: local-server (loopback is not a safe),
ime-keyboard (cloud candidate = keylogger?),
media-projection (one consent != forever recording),
account-manager (authenticator gives token to who?).

honest part, keep it: blind test tied.
samples too textbook, judge was me,
not independent. need harder samples and
a judge who never saw the repo.
that is the next step, not a footnote.

ask: exclusion rule wrong? pitfall i missed?
PR welcome. more people poke, judgment sharper.

## 别这么发

- 不写"首个/最强/革命性",没那回事
- 不报没跑过的分数,74 样本只有就绪没有成绩
- 不拿 tied 的盲测当卖点吹,写清局限反而是卖点
- 一次只发一个渠道,先看反馈再说
