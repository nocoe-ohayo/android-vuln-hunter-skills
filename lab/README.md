# 靶场 / Lab

光说「只报有证据的」没用，得能测。这里每个 skill 配了两个样本：
一个真漏洞，一个看着很像、其实没事的（误报陷阱）。样本是文本/伪代码，
上下文写在文件头注释里，不需要真 APK。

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
   # 评分卡: 抓到 11/13 个真漏洞, 误报 2/13 个假阳性, 未判定 0 个。
   ```

   漏报和误报会把原因打出来（来自 `expected.json` 的 `why`），
   正好用来改对应 skill 的误报排除条件。加 `--strict` 时没全对就返回非零，
   可以挂 CI。

`python3 lab/score.py --check` 只检查靶场本身：13 个 skill 各一真一假、
样本文件都在、没有没登记的野样本。

## 加新样本

在 `lab/<skill>/` 下放样本文件，在 `expected.json` 里登记
`skill` / `file` / `verdict`（`vuln` 或 `clean`）/ `why`（一句话原因），
然后跑 `--check`。假阳性样本要「看着像」：把缓解措施写在代码里，
别在注释里直接写答案。
