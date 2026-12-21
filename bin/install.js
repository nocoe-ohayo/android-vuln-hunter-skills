#!/usr/bin/env node
// android-vuln-hunter-skills installer — npx 一行装，不用先 clone。
//   npx -y github:nocoe-ohayo/android-vuln-hunter-skills --all
// 逻辑和 install.sh 一致：Claude/Codex 装进 home，Cursor 装进你的项目。
// 零依赖，Node >= 16 就行（fs.cpSync）。
'use strict';
const fs = require('fs');
const os = require('os');
const path = require('path');

const repoDir = path.resolve(__dirname, '..');
const skillsDir = path.join(repoDir, 'skills');
const callerPwd = process.cwd();

function skillNames() {
  return fs.readdirSync(skillsDir, { withFileTypes: true })
    .filter((d) => d.isDirectory()).map((d) => d.name).sort();
}

function installHome(tool, dest) {
  fs.mkdirSync(dest, { recursive: true });
  for (const name of skillNames()) {
    fs.cpSync(path.join(skillsDir, name), path.join(dest, name), { recursive: true });
  }
  console.log(`✓ ${tool}: 已装 ${skillNames().length} 个 skill 到 ${dest}`);
}

function resolveDir(p) {
  const abs = path.isAbsolute(p) ? p : path.join(callerPwd, p);
  fs.mkdirSync(abs, { recursive: true });
  return fs.realpathSync(abs);
}

function installCursor(targetArg, mode) {
  const target = resolveDir(targetArg || callerPwd);
  if (target === fs.realpathSync(repoDir)) {
    if (mode === 'skip') {
      console.log('⚠ Cursor: 跳过——你现在在本仓库目录里，规则不能装进仓库自己。');
      console.log('  想装 Cursor 的话指定你的项目: --cursor /path/to/your-project');
      return true;
    }
    console.error('✗ --cursor 要装到你的项目里，不是这个仓库。');
    console.error('  cd 到项目目录再跑，或指定目录: --cursor /path/to/project');
    return false;
  }
  const dest = path.join(target, '.cursor', 'rules');
  fs.mkdirSync(dest, { recursive: true });
  for (const name of skillNames()) {
    const raw = fs.readFileSync(path.join(skillsDir, name, 'SKILL.md'), 'utf8');
    const m = raw.match(/^description:\s*(.+)$/m);
    const desc = m ? m[1].trim() : name;
    // 去掉原 frontmatter，换成 Cursor 的 .mdc frontmatter
    const body = raw.replace(/^---\n[\s\S]*?\n---\n/, '');
    const mdc = `---\ndescription: ${desc}\n` +
      'globs: ["**/*.xml", "**/*.java", "**/*.kt", "**/*.kts", "**/*.smali", "**/*.apk"]\n' +
      `alwaysApply: false\n---\n${body}`;
    fs.writeFileSync(path.join(dest, `${name}.mdc`), mdc);
  }
  console.log(`✓ Cursor: 已装 ${skillNames().length} 条规则到 ${dest}`);
  return true;
}

const args = process.argv.slice(2);
if (args.length === 0 || args.includes('--help') || args.includes('-h')) {
  console.log('用法: android-vuln-hunter-skills [--claude] [--codex] [--cursor [项目目录]] [--all]');
  console.log('  npx -y github:nocoe-ohayo/android-vuln-hunter-skills --all');
  process.exit(args.length === 0 ? 1 : 0);
}

let ok = true;
for (let i = 0; i < args.length; i++) {
  const a = args[i];
  if (a === '--claude') installHome('Claude Code', path.join(os.homedir(), '.claude', 'skills'));
  else if (a === '--codex') installHome('Codex', path.join(os.homedir(), '.codex', 'skills'));
  else if (a === '--cursor') {
    let target = null;
    if (args[i + 1] && !args[i + 1].startsWith('--')) target = args[++i];
    ok = installCursor(target, 'strict') && ok;
  } else if (a === '--all') {
    installHome('Claude Code', path.join(os.homedir(), '.claude', 'skills'));
    installHome('Codex', path.join(os.homedir(), '.codex', 'skills'));
    ok = installCursor(null, 'skip') && ok;
  } else {
    console.error(`不认识的参数: ${a}`);
    ok = false;
  }
}
if (ok) console.log('装完了。把 APK 丢给 Agent，说：用 exported-components 审计这个 APK，只报有证据的。');
process.exit(ok ? 0 : 1);
