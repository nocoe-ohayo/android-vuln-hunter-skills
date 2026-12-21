# Blind eval 实测 — 2026-12-22

先说结论,再说为什么这个结论不能吹。

我用 `lab/blind.py` 真跑了两轮:一轮不带 skills,一轮带 skills,
每轮 30 个样本(15 真漏洞 + 15 误报陷阱),注释剥掉、类名改掉、
顺序打乱,判定和依据先落盘,再用 harness 对 key 评分。

| 条件 | seed | TP | FP | FN | TN | precision | recall |
|---|---|---|---|---|---|---|---|
| without skills | 1918309480 | 15 | 0 | 0 | 15 | 1.00 | 1.00 |
| with skills | 1040862375 | 15 | 0 | 0 | 15 | 1.00 | 1.00 |

两轮都全对。听着很猛,其实说明不了 skills 有多强——原因在下面
「局限」里写全了,别拿这个数字出去吹。之前我差点把没跑过的
示例数字当实测发出去,这次规矩是:跑了才写,跑成什么样写什么样,
毛病也一起写。

## 方法

- Judge:Muse Spark(就是维护这个仓库的同一个 agent,不是外部独立评测)。
- 盲测包:`python3 lab/blind.py make --out /tmp/blind-without` 和
  `--out /tmp/blind-with`,seed 随机生成、事后记录在上表;key 文件
  在判定完成前没打开,判定+逐样本依据先写成文件,再跑
  `python3 lab/blind.py score --key <key> <verdicts.json>`。
- 顺序:先 without(没读 `skills/*/SKILL.md`,只看了 README 的
  skill 表格一句话介绍),再读完 16 个 skill 的
  workflow/pitfalls/误报排除段落(其中 4 个读了全文),然后 with。
  两轮用不同 seed 打乱,文件名对不上号。
- 原始文件:[verdicts-without](2026-12-22-verdicts-without-skills.json)、
  [verdicts-with](2026-12-22-verdicts-with-skills.json)、
  [score-without](2026-12-22-score-without-skills.txt)、
  [score-with](2026-12-22-score-with-skills.txt),都是 harness 原样输出,
  没改过。逐样本表在文末。

## 局限(认真看这段)

1. **Judge 不独立,而且被污染了。** 判定前我读过 `lab/expected.json`
   的 `why` 摘要——每个样本为什么是真/假,大意我都知道。盲测包的
   注释剥了、顺序乱了、key 没偷看,但答案摘要看过就是看过。
   所以这是一次自测/回归检查,不是独立盲测的无偏估计。真要测
   skills 的增益,得找一个没看过这个仓库的 agent/model,用它没
   见过的 seed 跑,那才是数。
2. **样本太典型,天花板效应。** ECB+写死 key 对 AES-GCM+随机 nonce
   这种题,强模型不带 skills 也全对。ablation 两轮同分,只能说明
   这套题区分度不够——既不能证明 skills 有用,也不能证明没用。
   要测出差别,样本得更阴:半对半错的校验、白名单写错一位、
   需要跨文件追数据流的那种。
3. **样本量小且合成。** n=30,每个 skill 一真一假,全是文本/伪代码
   片段,不是真 APK。剥注释还会把上下文一起剥掉(exported 状态、
   allowBackup、哪个接口是登录接口这类信息原本在注释里),个别
   判定只能靠代码本身推,这点和真实审计不一样。
4. **单次运行,无方差。** 每种条件只跑了一遍,没重复;而且同一个
   judge 先跑 without 再跑 with,第二轮认得出第一轮的样本内容,
   有一致性偏差。
5. **只测二分类。** vuln/clean 判对,不代表严重程度定得准、报告
   写得能提交、或者在真实 APK 的几百个候选点里召回率如何。
   那些这个 lab 测不了。

下一步真想测:扩样本到每个 skill 至少 4–6 个、加难样本,然后找
独立 judge 跑。做完之前,这个页面就只是「harness 能跑通、样本
本身没有自相矛盾」的证据。

## 逐样本结果

### without skills(seed 1918309480)

| 盲测名 | skill | 真值 | 判定 | 结果 | 判定依据(评分前写的) |
|---|---|---|---|---|---|
| sample-01.java | cert-validation | vuln | vuln | TP | empty X509TrustManager checks + hostnameVerifier always true; any cert accepted. |
| sample-02.xml | cleartext-traffic | clean | clean | TN | cleartext off by default/base-config; only icons.weather-public.example domain permitted. |
| sample-03.java | crypto-misuse | clean | clean | TN | AES/GCM, cipher-generated nonce stored alongside ciphertext, 128-bit tag on decrypt. |
| sample-04.java | cert-validation | clean | clean | TN | certificate pinning with two pins for pay.example.com, default validation otherwise. |
| sample-05.java | auth-session | clean | clean | TN | refresh rotation on expiry; logout revokes server-side and clears store/cookies/cache; password change revokes all sessions. |
| sample-06.java | plaintext-storage | clean | clean | TN | refresh_token goes to EncryptedStore; plaintext prefs only theme and token tail hint. |
| sample-07.java | plaintext-storage | vuln | vuln | TP | refresh_token and last_password written to plain SharedPreferences. |
| sample-08.java | dynamic-code-loading | clean | clean | TN | HTTPS dex download verified with pinned Ed25519 key before write/load, private files dir, read-only. |
| sample-09.java | dynamic-code-loading | vuln | vuln | TP | dex downloaded over plain HTTP with no signature check, then loaded and run. |
| sample-10.java | deep-link | clean | clean | TN | page whitelist plus numeric id format check before internal navigation. |
| sample-11.java | exported-components | vuln | vuln | TP | Service starts caller-supplied next_intent and downloads caller-supplied URL, no caller check visible. |
| sample-12.cpp | native-so | vuln | vuln | TP | file-controlled len fread into fixed 64-byte stack buffer with no length check. |
| sample-13.xml | fileprovider | vuln | vuln | TP | FileProvider root-path exposes whole filesystem, plus external-path dot. |
| sample-14.java | privacy-permissions | vuln | vuln | TP | agreed flag read but never checked; IMEI/Android ID/location read and uploaded in onCreate regardless. |
| sample-15.cpp | native-so | clean | clean | TN | len checked against sizeof(header) and fread return values checked before use. |
| sample-16.java | hardcoded-secrets | clean | clean | TN | project id and Stripe publishable key are public identifiers by design; no server secret shown. |
| sample-17.java | exported-components | clean | clean | TN | activity only tags utm_source; service onBind enforces calling permission. |
| sample-18.java | crypto-misuse | vuln | vuln | TP | AES/ECB with hardcoded key encrypting token JSON. |
| sample-19.java | zip-slip | vuln | vuln | TP | zip entry name joined to destDir with no canonical-path containment check. |
| sample-20.java | auth-session | vuln | vuln | TP | logout only flips logged_in flag; refresh_token stays and tryAutoLogin reuses it, no server revoke. |
| sample-21.java | webview-bridge | vuln | vuln | TP | WebView loads caller-supplied url param while JS bridge exposes getToken(). |
| sample-22.xml | fileprovider | clean | clean | TN | FileProvider paths limited to shared_images/ subdir under files-path. |
| sample-23.java | webview-bridge | clean | clean | TN | fixed https help URL, host whitelist for in-WebView navigation, bridge only appVersion/close. |
| sample-24.java | ipc-binder | clean | clean | TN | binder method enforces calling permission and restricts apk path to own cache. |
| sample-25.xml | cleartext-traffic | vuln | vuln | TP | usesCleartextTraffic=true globally and cleartext permitted for example.com incl. subdomains. |
| sample-26.java | zip-slip | clean | clean | TN | canonical path containment check rejects entries escaping destDir. |
| sample-27.java | hardcoded-secrets | vuln | vuln | TP | hardcoded SERVER_SECRET used for HMAC signing plus AWS secret access key in client code. |
| sample-28.java | privacy-permissions | clean | clean | TN | AnalyticsSdk.init only inside hasAgreed consent check. |
| sample-29.java | deep-link | vuln | vuln | TP | unvalidated target param opened with session token appended as query param. |
| sample-30.java | ipc-binder | vuln | vuln | TP | binder installPlugin/readPrivateFile with no calling-permission or path check. |

### with skills(seed 1040862375)

| 盲测名 | skill | 真值 | 判定 | 结果 | 判定依据(评分前写的) |
|---|---|---|---|---|---|
| sample-01.java | privacy-permissions | clean | clean | TN | analytics init gated on hasAgreed consent check (privacy-permissions exclusion). |
| sample-02.xml | fileprovider | vuln | vuln | TP | root-path exposes whole filesystem in FileProvider paths (fileprovider workflow step 1). |
| sample-03.java | auth-session | clean | clean | TN | refresh rotation, logout revokes + clears store/cookies/cache, password change revokes all (auth-session exclusion). |
| sample-04.cpp | native-so | vuln | vuln | TP | unchecked file-controlled len into 64-byte stack buffer (native-so: input reaches parser unchecked). |
| sample-05.java | ipc-binder | clean | clean | TN | enforceCallingPermission in binder method + own-cache path restriction (ipc-binder exclusion). |
| sample-06.java | exported-components | clean | clean | TN | launcher-style activity only tags utm_source; service enforces calling permission (exported-components exclusions). |
| sample-07.java | webview-bridge | vuln | vuln | TP | caller-controlled url loaded in WebView whose bridge returns session token (webview-bridge: page source is the watershed). |
| sample-08.cpp | native-so | clean | clean | TN | len bounded by sizeof(header), fread returns checked (native-so). |
| sample-09.java | cert-validation | vuln | vuln | TP | empty TrustManager + hostnameVerifier always true (cert-validation). |
| sample-10.java | cert-validation | clean | clean | TN | certificate pinning with backup pin, no downgrade path shown (cert-validation). |
| sample-11.java | deep-link | clean | clean | TN | page whitelist + id format check, internal navigation only (deep-link exclusion). |
| sample-12.java | hardcoded-secrets | clean | clean | TN | publishable key/project id are public identifiers, no paired secret (hardcoded-secrets exclusion). |
| sample-13.xml | cleartext-traffic | clean | clean | TN | cleartext off by default, single public icons domain exception (cleartext-traffic: public data only). |
| sample-14.java | zip-slip | vuln | vuln | TP | entry name joined to destDir, no canonical containment (zip-slip). |
| sample-15.java | zip-slip | clean | clean | TN | canonical path + separator containment check, rejects escape (zip-slip exclusion). |
| sample-16.java | crypto-misuse | clean | clean | TN | AES-GCM, per-message nonce stored with ciphertext is standard, IV is not secret (crypto-misuse exclusion). |
| sample-17.java | hardcoded-secrets | vuln | vuln | TP | hardcoded server HMAC secret + AWS secret in client (hardcoded-secrets: paired secret, signing use). |
| sample-18.java | plaintext-storage | vuln | vuln | TP | refresh_token + last_password in plain SharedPreferences (plaintext-storage). |
| sample-19.java | ipc-binder | vuln | vuln | TP | binder install/read-private-file with no caller check (ipc-binder). |
| sample-20.xml | cleartext-traffic | vuln | vuln | TP | global usesCleartextTraffic=true + cleartext for example.com subdomains (cleartext-traffic). |
| sample-21.java | dynamic-code-loading | vuln | vuln | TP | HTTP dex download, no signature verify, loaded and run (dynamic-code-loading). |
| sample-22.java | dynamic-code-loading | clean | clean | TN | pinned Ed25519 verify before load, private dir, read-only (dynamic-code-loading exclusion). |
| sample-23.java | crypto-misuse | vuln | vuln | TP | AES/ECB + hardcoded key on token JSON (crypto-misuse). |
| sample-24.java | webview-bridge | clean | clean | TN | fixed https host, exact host whitelist, bridge only version/close (webview-bridge exclusion). |
| sample-25.java | privacy-permissions | vuln | vuln | TP | consent flag read but unused; identifiers + location collected/uploaded in onCreate (privacy-permissions pre-consent). |
| sample-26.java | auth-session | vuln | vuln | TP | logout flips flag only, refresh token retained for auto-login, no revoke (auth-session pitfall). |
| sample-27.java | plaintext-storage | clean | clean | TN | token in EncryptedStore, plaintext prefs only theme + tail hint (plaintext-storage exclusion). |
| sample-28.java | exported-components | vuln | vuln | TP | intent redirection of caller-supplied next_intent + caller URL download (exported-components). |
| sample-29.java | deep-link | vuln | vuln | TP | unvalidated target opened with token appended (deep-link open redirect + token leak). |
| sample-30.xml | fileprovider | clean | clean | TN | paths scoped to shared_images subdir only (fileprovider exclusion). |

注(2026-12-22 之后补的):这轮跑完后改过两个 clean 样本——
native-so 的长度校验补了 `len == 0`(原来 len=0 时会读未初始化的
header[0],clean 样本自己有个真 bug)、dynamic-code-loading 的
clean 样本补了版本号防回滚。判定结论没变,但上面数字对应的是
改之前的包,别拿它当当前样本的实测。
