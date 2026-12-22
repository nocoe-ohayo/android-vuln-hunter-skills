# walkthrough: audit one local server, start to finish

one concrete run. target is the lab sample
`lab/local-server/sample-a.java` — a cast-helper app
that runs its own http server on the phone.
sample code, not a real app. commands and judging
steps are the real workflow. outputs below are
from actually running them in this repo.

## 1. signal first, skill second

grep the decompiled tree for listeners:

```bash
grep -n "NanoHTTPD\|8765\|sessionToken\|/sdcard" lab/local-server/sample-a.java
```

```
3:public class CastServer extends NanoHTTPD {
4:    public CastServer() { super(8765); }          // 端口写死
9:            return json("{\"token\":\"" + AuthStore.sessionToken() + "\"}");
12:            File f = new File("/sdcard/", uri.substring(7)); // ../ 不拦
```

embedded server + fixed port. that routes to
the local-server skill. not exported-components,
not cleartext-traffic. one root cause, one skill.

## 2. three questions, in order

local-server asks: bound where, who can call,
what do they get.

- bound where: `super(8765)`, no address.
  NanoHTTPD default is wildcard. same wifi
  can reach it, not only same-phone apps.
- who can call: read the route handler.
  no token check, no Host/Origin check.
  anyone who can open a socket.
- what do they get: `/api/session` returns
  the login token. `/files/` joins user input
  onto `/sdcard/` with no `../` guard.

three answers together = finding. any one
alone would not be. loopback-only + random
token + safe path join is sample-b, and that
one is clean. same feature, opposite verdict.
that pair is the whole point of the lab.

## 3. what gets excluded, and why

- "cleartext http" — not reported here.
  traffic inside the phone is not the bug.
  the bug is no auth on a reachable port.
  cleartext-traffic is for data leaving
  the device.
- "hardcoded port" — not a finding alone.
  fixed port only makes it easy to find.
  it goes in the report as an amplifier,
  not its own line.

excluded list goes in the report. that is
the coverage proof, not filler.

## 4. severity, with the precondition written

attacker position: any app on the phone,
or anyone on the same wifi. no permission,
no user tap. prize: login token + files.
that is High, and the report says why:

```markdown
## 本地 HTTP 服务无鉴权,同机任意 App 可读登录 token

- **Severity**: High
- **Listen**: 通配地址:8765 常驻,端口写死,
  route /api/session 无鉴权校验
- **Evidence**: CastServer.serve 处理代码;
  样本为 lab 代码,未做真机实测,标待验证
```

note the last line. this walkthrough did not
run it on a phone, so it says so. a real
audit would add: test app on isolated device,
plain GET, token received (redacted).
no test, no pretending.

## 5. check the lab still agrees with itself

```bash
python3 lab/score.py --check
python3 tests/check-consistency.py
```

sample counts, skill list, version, installer
fingerprints. numbers drift, these two catch it.

---

41 skills, lab 82 samples (41 real / 41 trap).
blind test on the old 30 tied, with and without
skills. new samples not run yet, no score.
full story in the README, read it before
quoting any number.
