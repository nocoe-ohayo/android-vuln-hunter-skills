# 靶场 / Lab

光说「只报有证据的」没用，得能测。这里 90 个样本：每个专科
skill（44 个；android-audit 是编排元 skill，无单点样本）至少
一个真漏洞、一个看着很像、其实没事的（误报陷阱），全场 45 真
45 假。样本是文本/伪代码，上下文写在文件头注释里，不需要真 APK。
content-provider / pending-intent / tapjacking-overlay /
biometric-auth / intent-redirection / foreground-service /
clipboard-data / backup-rules / accessibility-service / notification-listener / task-hijacking / flag-secure / play-integrity / broadcast-spoofing / insecure-logging / vpn-service / autofill-service / local-server / ime-keyboard / media-projection / account-manager / device-admin / keystore / sms-otp / package-installer / nfc-hce / bluetooth-ble / play-billing / nearby-connections 的 60 个新样本还没跑过 agent，
只有样本就绪、没有成绩。

## 怎么测一个 Agent

1. 把样本喂给 Agent，**不要让它看 `expected.json`**（那是答案）。
   文件名是中性的 `sample-a` / `sample-b`，哪个是真漏洞每个 skill 不一样；
   想更严格就把样本复制到别处、打乱顺序再喂。
2. 让它对每个样本下结论：`vuln`（有漏洞）或 `clean`（没事），并给出证据。
   结论收集成一个 JSON，格式抄 `verdicts.template.json`：

   ```json
   {
     "lab/zip-slip/sample-a.java": "clean",
     "lab/zip-slip/sample-b.java": "vuln"
   }
   ```

   中文也认：`"有漏洞"` / `"无漏洞"` / `"误报"`；没写的算未判定。
3. 跑评分：

   ```bash
   python3 lab/score.py verdicts.json
   # 2026-12-22 自测真实输出，当时是旧的 30 个样本（局限见文末）:
   # 评分卡: 抓到 15/15 个真漏洞, 误报 0/15 个假阳性, 未判定 0 个。
   ```

   漏报和误报会把原因打出来（来自 `expected.json` 的 `why`），
   正好用来改对应 skill 的误报排除条件。加 `--strict` 时没全对就返回非零，
   可以挂 CI。

`python3 lab/score.py --check` 只检查靶场本身：每个专科 skill 至少一真一假、全场真假对半、
样本文件都在、没有没登记的野样本。

## 加新样本

在 `lab/<skill>/` 下放样本文件，在 `expected.json` 里登记
`skill` / `file` / `verdict`（`vuln` 或 `clean`）/ `why`（一句话原因），
然后跑 `--check`。假阳性样本要「看着像」：把缓解措施写在代码里，
别在注释里直接写答案。

## 盲测(防泄题)

上面的开卷测法有个洞:样本注释里写了上下文(有些接近直接给判断依据),
`expected.json` 也在仓库里,能读仓库的 Agent 可以抄。`blind.py` 生成
一份能直接发出去的盲测包:注释全剥掉、文件名换成中性的
`sample-01`/`sample-02`/… 并打乱顺序、样本里自己声明的类名也换成
中性的(不然一真一假同名类一眼就能配对,判一个另一个反着填)、
答案单独存成 key 文件放在包外(权限 600)。`--force` 重做包时会先清掉
上一轮的 `samples/` 和 `verdicts.json`,免得旧答案留在包里;包里有
不认识的文件会直接拒绝(整包发出会带上它,可能是旧笔记),key 已存在
不加 `--force` 不覆盖,包和 key 写进仓库也拒绝。

```bash
python3 lab/blind.py make --out /tmp/blind-pack          # 答案在 /tmp/blind-pack.key.json,别一起发
# 把 /tmp/blind-pack 整个发给 Agent,让它按包里的 INSTRUCTIONS.md 写 verdicts.json
python3 lab/blind.py score --key /tmp/blind-pack.key.json verdicts.json [--strict]
```

`make --seed N` 可复现同一包,但真盲测别用文档/测试里出现过的
seed(顺序等于公开的);key 路径若落在包内会被拒绝。
注意剥注释会连样本上下文一起剥掉,盲测比开卷更严,个别样本可能因此
模棱两可——要看的正是没有注释喂答案时判断还站不站得住。

## 实测结果

2026-12-22 真跑了一轮 blind eval(with / without skills 各 30 个旧样本,
都是 15/15、误报 0/15;之后新增的 60 个样本还没跑),原始 verdicts、评分输出和逐样本表在
[results/2026-12-22-blind-eval.md](results/2026-12-22-blind-eval.md)。
先看里面的局限再引用数字:judge 事先读过 `expected.json` 的摘要,
这是自测不是独立盲测;样本也太典型,两轮都撞天花板,测不出 skills
的增益。
