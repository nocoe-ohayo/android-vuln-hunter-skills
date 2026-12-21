#!/usr/bin/env node
// android-vuln-hunter-skills installer — npx 一行装，不用先 clone。
//   npx -y github:nocoe-ohayo/android-vuln-hunter-skills --all
// 逻辑和 install.sh 一致：--all 只装 Claude/Codex 进 home，
// Cursor 规则装进你的项目，必须显式 --cursor <项目目录>。
// 零依赖，Node >= 16.7（fs.cpSync 是 16.7 才有的）。
'use strict';
const fs = require('fs');
const os = require('os');
const path = require('path');

const repoDir = path.resolve(__dirname, '..');
const skillsDir = path.join(repoDir, 'skills');
const callerPwd = process.cwd();
const MANIFEST = '.android-vuln-hunter-skills.manifest';

function skillNames() {
  return fs.readdirSync(skillsDir, { withFileTypes: true })
    .filter((d) => d.isDirectory()).map((d) => d.name).sort();
}

// 升级清理：manifest 记着上次装了什么，这次没有的旧 skill 删掉；
// 还在的整目录删了再拷，旧版本多出来的文件不留僵尸。
// 只删 manifest 里记过的、名字像 skill 名的，用户自己的 skill 不碰。
function cleanStale(dest, suffix) {
  const mf = path.join(dest, MANIFEST);
  if (!fs.existsSync(mf)) return;
  const current = new Set(skillNames());
  for (const old of fs.readFileSync(mf, 'utf8').split('\n')) {
    if (!/^[a-z0-9-]+$/.test(old) || current.has(old)) continue;
    fs.rmSync(path.join(dest, old + (suffix || '')), { recursive: true, force: true });
  }
}

function writeManifest(dest) {
  fs.writeFileSync(path.join(dest, MANIFEST), skillNames().join('\n') + '\n');
}

function installHome(tool, dest) {
  fs.mkdirSync(dest, { recursive: true });
  cleanStale(dest);
  for (const name of skillNames()) {
    fs.rmSync(path.join(dest, name), { recursive: true, force: true });
    fs.cpSync(path.join(skillsDir, name), path.join(dest, name), { recursive: true });
  }
  writeManifest(dest);
  console.log(`✓ ${tool}: 已装 ${skillNames().length} 个 skill 到 ${dest}`);
}

function resolveDir(p) {
  const abs = path.isAbsolute(p) ? p : path.join(callerPwd, p);
  fs.mkdirSync(abs, { recursive: true });
  return fs.realpathSync(abs);
}

function installCursor(targetArg) {
  const target = resolveDir(targetArg || callerPwd);
  if (target === fs.realpathSync(repoDir)) {
    console.error('✗ --cursor 要装到你的项目里，不是这个仓库。');
    console.error('  cd 到项目目录再跑，或指定目录: --cursor /path/to/project');
    return false;
  }
  const dest = path.join(target, '.cursor', 'rules');
  fs.mkdirSync(dest, { recursive: true });
  cleanStale(dest, '.mdc');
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
  writeManifest(dest);
  console.log(`✓ Cursor: 已装 ${skillNames().length} 条规则到 ${dest}`);
  return true;
}

const args = process.argv.slice(2);
if (args.length === 0 || args.includes('--help') || args.includes('-h')) {
  console.log('用法: android-vuln-hunter-skills [--claude] [--codex] [--cursor [项目目录]] [--all]');
  console.log('  --all 只装 Claude Code + Codex；Cursor 请显式 --cursor /path/to/project');
  console.log('  npx -y github:nocoe-ohayo/android-vuln-hunter-skills --all');
  process.exit(args.length === 0 ? 1 : 0);
}

// 先验完参数再装，别装一半才发现参数打错（和 install.sh 一个脾气）
for (let i = 0; i < args.length; i++) {
  const a = args[i];
  if (a === '--cursor') {
    if (args[i + 1] && !args[i + 1].startsWith('--')) i++;
  } else if (!['--claude', '--codex', '--all'].includes(a)) {
    console.error(`不认识的参数: ${a}`);
    process.exit(1);
  }
}

let ok = true;
for (let i = 0; i < args.length; i++) {
  const a = args[i];
  if (a === '--claude') installHome('Claude Code', path.join(os.homedir(), '.claude', 'skills'));
  else if (a === '--codex') installHome('Codex', path.join(os.homedir(), '.codex', 'skills'));
  else if (a === '--cursor') {
    let target = null;
    if (args[i + 1] && !args[i + 1].startsWith('--')) target = args[++i];
    ok = installCursor(target) && ok;
  } else if (a === '--all') {
    installHome('Claude Code', path.join(os.homedir(), '.claude', 'skills'));
    installHome('Codex', path.join(os.homedir(), '.codex', 'skills'));
    console.log('（--all 不装 Cursor；要装规则请跑 --cursor /path/to/your-project）');
  }
}
if (ok) console.log('装完了。把 APK 丢给 Agent，说：用 exported-components 审计这个 APK，只报有证据的。');
process.exit(ok ? 0 : 1);
