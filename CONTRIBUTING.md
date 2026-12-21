# Contributing

说实话，这个仓库我最想收的 PR 不是新 skill，是坑。

你审计的时候被哪条误报坑过、差点漏掉哪个真漏洞、哪条排除条件
写错了（Android 新版本改默认行为那种），带上依据改到对应 skill
的 Pitfalls / 误报排除里，一句话讲清坑在哪、怎么认出来。这种
我看到基本就合。

新 skill 也收，但得按现有的样子写：触发条件、流程、踩坑、
误报排除、证据要求、严重程度、报告模板。没有踩坑和排除条件的
我不收——那就是一段提示词，网上到处都是。

写的时候说人话，具体点，带例子。"应确保安全性"这种正确的废话
就别写了，我自己看着都困。

两个容易忘的，提醒一下（我自己都忘过）：

- 改了任何 `SKILL.md`，`install.sh` 里 `SKILL_HASHES` 的指纹要
  同步更新，`sha256sum` 抄过去就行，测试会拦你。
- 发版时 README 的 curl 链接和 `install.sh` 的 `PINNED_REF`
  一起换新 tag，再给那个 commit 打同名 tag 推上去。少一步，
  curl 版要么 404 要么装到旧版，别问我怎么知道的。

English version, short: PRs with real pitfalls and corrected
false-positive exclusions are what I actually want. New skills need
pitfalls and exclusions or I won't merge them — without those it's
just a prompt.
