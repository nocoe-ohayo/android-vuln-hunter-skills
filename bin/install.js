#!/usr/bin/env node
// android-vuln-hunter-skills installer — npx 一行装，不用先 clone。
//   npx -y github:nocoe-ohayo/android-vuln-hunter-skills --all
// 逻辑和 install.sh 一致：--all 只装 Claude/Codex 进 home，
// Cursor 规则装进你的项目，必须显式 --cursor <项目目录>。
// --uninstall 只删 manifest 记着且带所有权标记的；--dry-run 只打印不落盘。
// 目标链路上任何一环是符号链接就拒绝；没标记的同名 skill 当成用户自己的，
// 挪到 .avh-backups/ 备份，绝不静默删。manifest 只是清单，谁都能伪造，
// 删东西只认标记（skill 目录里的 .avh-owned / .mdc 里的 avh-owned 注释）。
// 零依赖，Node >= 16.7（fs.cpSync 是 16.7 才有的）。
'use strict';
const crypto = require('crypto');
const fs = require('fs');
const os = require('os');
const path = require('path');

const repoDir = path.resolve(__dirname, '..');
const skillsDir = path.join(repoDir, 'skills');
const callerPwd = process.cwd();
const MANIFEST = '.android-vuln-hunter-skills.manifest';
const MARKER = '.avh-owned';
const OWNER_ID = 'android-vuln-hunter-skills';

let dryRun = false;
let uninstall = false;
let selected = null;  // --only 选的子集，null = 全部
const preflightErrors = [];

// 名单写死，不从 skills/ 目录现数。以前是现数的：包不完整时
// （下载截断、打包漏文件）数出几个装几个，cleanStale 还会把
// 已装的、这次「没有」的带标记 skill 当旧版残留删掉——包坏了
// 反而把用户装好的删了。名单写死 + 装前验完整，缺一个就停，
// 什么都不动。和 install.sh 的 KNOWN_SKILLS 保持一致。
const EXPECTED = ['accessibility-service', 'account-manager', 'android-audit', 'auth-session',
  'autofill-service', 'backup-rules', 'biometric-auth', 'bluetooth-ble',
  'broadcast-spoofing', 'cert-validation', 'cleartext-traffic', 'clipboard-data',
  'content-provider', 'crypto-misuse', 'deep-link', 'device-admin',
  'dynamic-code-loading', 'exported-components', 'fileprovider', 'flag-secure',
  'foreground-service', 'hardcoded-secrets', 'ime-keyboard', 'insecure-logging',
  'intent-redirection', 'ipc-binder', 'keystore', 'local-server',
  'media-projection', 'native-so', 'nearby-connections', 'nfc-hce',
  'notification-listener', 'package-installer', 'pending-intent',
  'plaintext-storage', 'play-billing', 'play-integrity',
  'privacy-permissions', 'sms-otp', 'tapjacking-overlay', 'task-hijacking',
  'vpn-service', 'webview-bridge', 'zip-slip'];

function skillNames() { return (selected || EXPECTED).slice(); }

// 装之前验包：45 个 SKILL.md 都在、frontmatter name 对得上，
// android-audit 自带的报告模板也在。卸的时候不验——包坏了也得
// 能卸，卸载只认 manifest + 标记。
// 文件集必须精确：多一个 EXTRA.md、或一条 .avh-owned 指向别处
// 的符号链接，以前照样装，写 marker 时顺着链接把目标覆盖了。
// 和 install.sh 的指纹表同一个口径（那边还逐文件对哈希）。
function validatePackage() {
  const bad = [];
  const expectedFiles = new Set();
  for (const name of EXPECTED) {
    expectedFiles.add(`${name}/SKILL.md`);
    const f = path.join(skillsDir, name, 'SKILL.md');
    let ok = false;
    try {
      const st = fs.lstatSync(f);
      const text = st.isFile() ? fs.readFileSync(f, 'utf8') : '';
      ok = st.isFile() &&
        new RegExp(`^name: ${name}$`, 'm').test(text) &&
        /^description:\s*\S/m.test(text);
    } catch { ok = false; }
    if (!ok) bad.push(name);
  }
  expectedFiles.add('android-audit/templates/report.md');
  const foundFiles = [];
  const foundDirs = [];
  const walk = (dir, base) => {
    let entries;
    try { entries = fs.readdirSync(dir, { withFileTypes: true }); }
    catch { bad.push(base || 'skills/'); return; }
    for (const e of entries) {
      const rel = base ? `${base}/${e.name}` : e.name;
      if (e.isDirectory()) { foundDirs.push(rel); walk(path.join(dir, e.name), rel); }
      else foundFiles.push(rel);  // 链接/特殊文件也记进来，下面对不上就拒
    }
  };
  const skillsStat = lstat(skillsDir);
  if (!skillsStat || !skillsStat.isDirectory()) bad.push('skills/');
  else walk(skillsDir, '');
  for (const rel of foundFiles) {
    if (!expectedFiles.has(rel)) bad.push(`多余文件 ${rel}`);
  }
  for (const rel of expectedFiles) {
    if (!foundFiles.includes(rel)) bad.push(`缺 ${rel}`);
  }
  const expectedDirs = new Set([...EXPECTED, 'android-audit/templates']);
  for (const rel of foundDirs) {
    if (!expectedDirs.has(rel)) bad.push(`多余目录 ${rel}`);
  }
  if (bad.length) {
    preflightErrors.push(`✗ 这个包不完整，缺/对不上: ${[...new Set(bad)].join(', ')}。\n  包坏了就不装，免得把已装好的 skill 当残留清掉。重新下载一份再跑。`);
  }
}

function lstat(p) {
  try { return fs.lstatSync(p); } catch { return null; }
}
function isLink(p) {
  const st = lstat(p);
  return !!st && st.isSymbolicLink();
}
function exists(p) { return lstat(p) !== null; }

function markerOkDir(dest, name) {
  const f = path.join(dest, name, MARKER);
  const st = lstat(f);
  if (!st || !st.isFile()) return false;
  let lines;
  try { lines = fs.readFileSync(f, 'utf8').split('\n').map((s) => s.trim()); }
  catch { return false; }  // 读不了按没标记处理，预检会先把权限问题报出来
  return lines.includes(OWNER_ID) && lines.includes(`skill=${name}`);
}

function markerOkMdc(dest, name) {
  const f = path.join(dest, `${name}.mdc`);
  const st = lstat(f);
  if (!st || !st.isFile()) return false;
  try {
    return fs.readFileSync(f, 'utf8').split('\n')
      .some((s) => s.trim() === `<!-- avh-owned: ${OWNER_ID}/${name} -->`);
  } catch { return false; }
}

function markerOk(dest, name, kind) {
  return kind === 'cursor' ? markerOkMdc(dest, name) : markerOkDir(dest, name);
}

// manifest 只当清单读：跳注释/空行，名字不像 skill 名的忽略，最多 200 行。
function manifestEntries(dest) {
  const mf = path.join(dest, MANIFEST);
  const st = lstat(mf);
  if (!st || !st.isFile()) return [];
  const out = [];
  let text;
  try { text = fs.readFileSync(mf, 'utf8'); } catch { return []; }
  for (const raw of text.split('\n').slice(0, 200)) {
    const line = raw.replace(/\r$/, '');
    if (!line || line.startsWith('#')) continue;
    if (!/^[a-z0-9]([a-z0-9-]*[a-z0-9])?$/.test(line)) continue;
    if (!out.includes(line)) out.push(line);
  }
  return out;
}

function mergedManifest(dest, names) {
  // 部分安装别把之前装的从清单里抹掉，不然卸载就找不回它们了
  const keep = manifestEntries(dest).filter((n) => EXPECTED.includes(n));
  return [...new Set([...keep, ...names])];
}
// 临时文件必须随机名 + wx 独占创建。以前是 .avh-manifest.<pid>.tmp
// 这种可预测名字，writeFileSync 还会顺着预埋的符号链接写到别处去
// （install.sh 那边用 mktemp 本来就没这问题，这边补齐）。
function writeFileAtomic(dest, fileName, content) {
  for (let attempt = 0; attempt < 20; attempt++) {
    const tmp = path.join(dest,
      `.avh-tmp.${crypto.randomBytes(8).toString('hex')}`);
    try {
      fs.writeFileSync(tmp, content, { flag: 'wx' });
    } catch (e) {
      if (e.code === 'EEXIST') continue;
      throw e;
    }
    try {
      fs.renameSync(tmp, path.join(dest, fileName));
    } catch (e) {
      try { fs.unlinkSync(tmp); } catch {}
      throw e;
    }
    return;
  }
  throw new Error(`临时文件一直撞名，写不了 ${path.join(dest, fileName)}`);
}
function writeManifest(dest, names) {
  // 先写临时文件再 rename：直接截断写一半被杀，manifest 就成
  // 半截的，卸载找不全；rename 换名也不顺着符号链接写。
  writeFileAtomic(dest, MANIFEST,
    `# ${OWNER_ID} manifest v1\n` + names.join('\n') + '\n');
}

// 挪进 .avh-backups/ 备份，不删。没标记的、改过的、旧版残留都走这儿。
function backupMove(src, dest, base, why) {
  why = why || '没有我们的标记';
  if (dryRun) {
    console.log(`[dry-run] ${src}（${why}），会挪到 ${path.join(dest, '.avh-backups', base + '.<时间戳>')} 备份（不删）`);
    return;
  }
  const dir = path.join(dest, '.avh-backups');
  fs.mkdirSync(dir, { recursive: true });
  const d = new Date();
  const pad = (v) => String(v).padStart(2, '0');
  const ts = `${d.getFullYear()}${pad(d.getMonth() + 1)}${pad(d.getDate())}` +
    `${pad(d.getHours())}${pad(d.getMinutes())}${pad(d.getSeconds())}`;
  let target = path.join(dir, `${base}.${ts}`);
  for (let i = 1; exists(target); i++) target = path.join(dir, `${base}.${ts}.${i}`);
  fs.renameSync(src, target);
  console.log(`⚠ ${src}（${why}），已挪到 ${target}，没删。确认没用了再自己删。`);
}

// ---- 预检：所有目标都查完才动手 ----

function checkLink(p, label) {
  if (isLink(p)) {
    preflightErrors.push(`✗ ${label} 是符号链接，拒绝顺着它写: ${p}\n  先自己确认它指向哪；要装就把它换成真目录/真文件再跑。`);
  }
}
function checkDirSlot(p, label) {
  const st = lstat(p);
  if (st && !st.isDirectory() && !st.isSymbolicLink()) {
    preflightErrors.push(`✗ ${label} 存在但不是目录: ${p}，先挪走再跑。`);
  }
}
// 可写性也预检：以前只查链接/类型，--all 时 ~/.codex/skills
// 只读要等 Claude 装完才失败，装一半留一半。dry-run 不查可写；
// 可读要查，manifest/marker 读不了计划本身就是错的（以前还会
// 直接抛栈崩掉）。
function checkWritableDir(p, label) {
  if (dryRun) return;
  const st = lstat(p);
  if (!st || !st.isDirectory()) return;
  try { fs.accessSync(p, fs.constants.W_OK | fs.constants.X_OK); }
  catch {
    preflightErrors.push(`✗ ${label} 不可写: ${p}，先改权限再跑（预检阶段停，什么都没动）。`);
  }
}
function checkReadableFile(p, label) {
  const st = lstat(p);
  if (!st || !st.isFile()) return;
  try { fs.accessSync(p, fs.constants.R_OK); }
  catch { preflightErrors.push(`✗ ${label} 读不了（权限）: ${p}，先改权限再跑。`); }
}
function checkRmWritable(dir, label) {
  if (dryRun) return;
  const walk = (d) => {
    checkWritableDir(d, label);
    let entries;
    try { entries = fs.readdirSync(d, { withFileTypes: true }); } catch { return; }
    for (const e of entries) if (e.isDirectory()) walk(path.join(d, e.name));
  };
  const st = lstat(dir);
  if (st && st.isDirectory()) walk(dir);
}
function preflightCommon(dest) {
  checkLink(dest, '目标目录');
  checkDirSlot(dest, '目标目录');
  checkWritableDir(dest, '目标目录');
  checkLink(path.join(dest, MANIFEST), 'manifest');
  const mf = lstat(path.join(dest, MANIFEST));
  if (mf && !mf.isFile() && !mf.isSymbolicLink()) {
    preflightErrors.push(`✗ manifest 存在但不是普通文件: ${path.join(dest, MANIFEST)}`);
  }
  checkReadableFile(path.join(dest, MANIFEST), 'manifest');
  checkLink(path.join(dest, '.avh-backups'), '备份目录');
  checkDirSlot(path.join(dest, '.avh-backups'), '备份目录');
  checkWritableDir(path.join(dest, '.avh-backups'), '备份目录');
  if (!dryRun && !exists(dest)) {
    let anc = dest;
    while (!exists(anc) && anc !== path.dirname(anc)) anc = path.dirname(anc);
    checkWritableDir(anc, '目标目录的父目录');
  }
}
function findLinkInside(dir) {
  for (const e of fs.readdirSync(dir, { withFileTypes: true })) {
    const p = path.join(dir, e.name);
    if (e.isSymbolicLink()) return p;
    if (e.isDirectory()) {
      const hit = findLinkInside(p);
      if (hit) return hit;
    }
  }
  return null;
}
function preflightHome(dest) {
  const parent = path.dirname(dest);
  checkLink(parent, '工具目录');
  checkDirSlot(parent, '工具目录');
  preflightCommon(dest);
  const names = uninstall ? manifestEntries(dest) : skillNames();
  for (const name of names) {
    const p = path.join(dest, name);
    checkLink(p, `skill 目录 ${name}`);
    checkReadableFile(path.join(p, MARKER), `skill ${name} 的标记`);
    const st = lstat(p);
    if (!uninstall && st && st.isDirectory()) {
      const link = findLinkInside(p);
      if (link) preflightErrors.push(`✗ skill 目录 ${name} 里有符号链接，拒绝覆盖: ${link}`);
      else if (markerOkDir(dest, name) && sameAsSource(name, p)) {
        checkRmWritable(p, `skill 目录 ${name}`);
      }
    }
    if (uninstall && markerOkDir(dest, name)) checkRmWritable(p, `skill 目录 ${name}`);
  }
}
function preflightCursor(project, dest) {
  checkLink(path.join(project, '.cursor'), '.cursor');
  checkDirSlot(path.join(project, '.cursor'), '.cursor');
  preflightCommon(dest);
  const names = uninstall ? manifestEntries(dest) : skillNames();
  for (const name of names) {
    checkLink(path.join(dest, `${name}.mdc`), `规则文件 ${name}.mdc`);
    checkReadableFile(path.join(dest, `${name}.mdc`), `规则文件 ${name}.mdc`);
  }
}

// 项目目录规范化：相对路径按调用者位置算，不建目录（dry-run 不能落盘）。
// 已存在的部分解析符号链接——用户显式指的项目本身是链接可以，
// 但 .cursor 往里不许是链接，预检会查。
function resolveTarget(p) {
  let abs = path.isAbsolute(p) ? p : path.join(callerPwd, p);
  abs = path.normalize(abs);
  let cur = abs;
  let rest = '';
  while (!exists(cur) && cur !== path.dirname(cur)) {
    rest = path.join(path.basename(cur), rest);
    cur = path.dirname(cur);
  }
  // 已存在的祖先是个文件时（--cursor /tmp/afile/sub），以前
  // realpath 照样成功、拼出个不存在的路径，dry-run 还报计划
  // 成功，真装才在 mkdir 时抛栈。祖先不是目录就预检拦下。
  let curStat = null;
  try { curStat = fs.statSync(cur); } catch { curStat = null; }
  if (curStat && !curStat.isDirectory()) {
    preflightErrors.push(`✗ --cursor 的项目目录不对（'${p}'），路径中间有文件: ${cur}`);
  }
  let real;
  try { real = fs.realpathSync(cur); }
  catch {
    real = cur;
    preflightErrors.push(`✗ --cursor 的项目目录解析不了（'${p}'），先确认它存在且能进。`);
  }
  const proj = rest ? path.join(real, rest) : real;
  // 指到根目录或一个文件，后面 dest 就成了 /.cursor/rules 这种
  // 往根目录写的东西。预检拦下，别真去建。
  if (proj === path.parse(proj).root) {
    preflightErrors.push(`✗ --cursor 的项目目录不对（'${p}'），要给一个真项目目录，别给根目录。`);
  } else if (exists(proj) && !lstat(proj).isDirectory()) {
    preflightErrors.push(`✗ --cursor 指到的不是目录: ${proj}`);
  }
  return proj;
}

// ---- 安装 ----

// 升级清理：manifest 记着、这次名单里没有的旧 skill，带标记的
// 挪去备份（以前直接删，用户改过就没了）；没标记的（可能是伪造
// manifest 想借我们的手删同级目录）留着并提醒。
function cleanStale(dest, suffix, kind) {
  const current = new Set(EXPECTED);  // --only 只装子集时，没选的已装 skill 不是残留
  for (const old of manifestEntries(dest)) {
    if (current.has(old)) continue;
    const p = path.join(dest, old + suffix);
    if (!exists(p)) continue;
    if (markerOk(dest, old, kind)) {
      backupMove(p, dest, old + suffix, '旧版残留，升级清理');
    } else {
      console.log(`⚠ manifest 里记着 ${old}，但 ${p} 没有我们的标记，不删，留着你自己确认。`);
    }
  }
}

// 装好的目录和源头一样吗（标记不算）？一样才直接删了换新，
// 用户改过就备份。文件清单 + 内容逐个比，粗糙但够用。
function sameAsSource(name, installed) {
  const src = path.join(skillsDir, name);
  const walk = (dir, base, out) => {
    for (const e of fs.readdirSync(dir, { withFileTypes: true })) {
      const rel = base ? `${base}/${e.name}` : e.name;
      if (rel === MARKER) continue;
      if (e.isDirectory()) walk(path.join(dir, e.name), rel, out);
      else out.push(rel);
    }
    return out;
  };
  try {
    const a = walk(src, '', []).sort();
    const b = walk(installed, '', []).sort();
    if (a.join('\n') !== b.join('\n')) return false;
    return a.every((rel) => fs.readFileSync(path.join(src, rel))
      .equals(fs.readFileSync(path.join(installed, rel))));
  } catch { return false; }
}

function installHome(tool, dest) {
  const names = skillNames();
  if (dryRun) {
    console.log(`[dry-run] 会把 ${names.length} 个 skill 装到 ${dest}（${tool}）`);
    cleanStale(dest, '', 'home');
    for (const name of names) {
      const p = path.join(dest, name);
      if (!exists(p)) continue;
      if (!markerOkDir(dest, name)) backupMove(p, dest, name);
      else if (!sameAsSource(name, p)) backupMove(p, dest, name, '带我们的标记但你改过');
    }
    console.log(`[dry-run] 会写 manifest: ${path.join(dest, MANIFEST)}`);
    return;
  }
  fs.mkdirSync(dest, { recursive: true });
  cleanStale(dest, '', 'home');
  for (const name of names) {
    const p = path.join(dest, name);
    if (exists(p)) {
      if (markerOkDir(dest, name) && sameAsSource(name, p)) {
        fs.rmSync(p, { recursive: true, force: true });
      } else if (markerOkDir(dest, name)) {
        backupMove(p, dest, name, '带我们的标记但你改过');
      } else backupMove(p, dest, name);
    }
    fs.cpSync(path.join(skillsDir, name), p, { recursive: true });
    // 源包文件集已验过、不该有 marker；万一竞态塞进同名链接，
    // 先删链接本身再写，绝不顺着它写到别处。
    fs.rmSync(path.join(p, MARKER), { force: true });
    // wx: 删完到写之间有人塞一条同名链接进来也不能顺着它写。
    fs.writeFileSync(path.join(p, MARKER),
      `${OWNER_ID}\nskill=${name}\n`, { flag: 'wx' });
  }
  writeManifest(dest, mergedManifest(dest, names));
  console.log(`✓ ${tool}: 已装 ${names.length} 个 skill 到 ${dest}`);
}

// Cursor 的 globs 是逗号分隔的裸字符串，不是 YAML 数组，写成
// ["**/*.java"] 它不认、规则永远不触发还不报错。每个 skill
// 盯的文件也不一样，和 install.sh 的 cursor_globs 保持一致。
const CURSOR_GLOBS = {
  'android-audit': '**/AndroidManifest.xml, **/*.java, **/*.kt, **/*.smali',
  'auth-session': '**/*.java, **/*.kt, **/*.smali, **/AndroidManifest.xml',
  'biometric-auth': '**/*.java, **/*.kt, **/*.smali, **/AndroidManifest.xml',
  'crypto-misuse': '**/*.java, **/*.kt, **/*.kts, **/*.smali',
  'dynamic-code-loading': '**/*.java, **/*.kt, **/*.smali, **/AndroidManifest.xml',
  'intent-redirection': '**/AndroidManifest.xml, **/*.java, **/*.kt, **/*.smali',
  'foreground-service': '**/AndroidManifest.xml, **/*.java, **/*.kt, **/*.smali',
  'clipboard-data': '**/*.java, **/*.kt, **/*.smali, **/AndroidManifest.xml',
  'zip-slip': '**/*.java, **/*.kt, **/*.smali',
  'cert-validation': '**/*.java, **/*.kt, **/*.smali, **/*network*config*.xml',
  'cleartext-traffic': '**/AndroidManifest.xml, **/*network*config*.xml, **/*.java, **/*.kt',
  'content-provider': '**/AndroidManifest.xml, **/*.java, **/*.kt, **/*.smali',
  'deep-link': '**/AndroidManifest.xml, **/assetlinks.json, **/*.java, **/*.kt',
  'exported-components': '**/AndroidManifest.xml, **/*.java, **/*.kt, **/*.smali',
  'fileprovider': '**/*file_paths*.xml, **/*provider_paths*.xml, **/AndroidManifest.xml, **/*.java, **/*.kt',
  'hardcoded-secrets': '**/*.java, **/*.kt, **/*.kts, **/*.properties, **/strings.xml, **/google-services.json, **/*.gradle',
  'ipc-binder': '**/*.aidl, **/*.java, **/*.kt, **/*.smali, **/AndroidManifest.xml',
  'native-so': '**/*.c, **/*.cpp, **/*.cc, **/*.h, **/*.hpp, **/CMakeLists.txt, **/*.mk',
  'pending-intent': '**/*.java, **/*.kt, **/*.smali, **/AndroidManifest.xml',
  'tapjacking-overlay': '**/AndroidManifest.xml, **/*.java, **/*.kt, **/*.xml',
  'plaintext-storage': '**/*.java, **/*.kt, **/*.smali, **/*backup*.xml, **/*data_extraction*.xml, **/AndroidManifest.xml',
  'privacy-permissions': '**/AndroidManifest.xml, **/*.java, **/*.kt, **/*.kts, **/*.gradle',
  'webview-bridge': '**/*.java, **/*.kt, **/*.smali, **/*.html, **/*.js',
  'backup-rules': '**/AndroidManifest.xml, **/*backup*.xml, **/*data_extraction*.xml, **/*.java, **/*.kt',
  'accessibility-service': '**/AndroidManifest.xml, **/*accessibility*.xml, **/*.java, **/*.kt, **/*.smali',
  'notification-listener': '**/AndroidManifest.xml, **/*.java, **/*.kt, **/*.smali',
  'task-hijacking': '**/AndroidManifest.xml, **/*.java, **/*.kt',
  'flag-secure': '**/*.java, **/*.kt, **/*.smali',
  'play-integrity': '**/*.java, **/*.kt, **/*.smali',
  'broadcast-spoofing': '**/AndroidManifest.xml, **/*.java, **/*.kt, **/*.smali',
  'insecure-logging': '**/*.java, **/*.kt, **/*.kts, **/*.smali',
  'vpn-service': '**/AndroidManifest.xml, **/*.java, **/*.kt, **/*.smali',
  'autofill-service': '**/AndroidManifest.xml, **/*.java, **/*.kt, **/*.smali',
  'local-server': '**/*.java, **/*.kt, **/*.smali',
  'ime-keyboard': '**/AndroidManifest.xml, **/*.java, **/*.kt, **/*.smali',
  'media-projection': '**/AndroidManifest.xml, **/*.java, **/*.kt, **/*.smali',
  'account-manager': '**/AndroidManifest.xml, **/*.java, **/*.kt, **/*.smali',
  'device-admin': '**/AndroidManifest.xml, **/*device_admin*.xml, **/*.java, **/*.kt',
  'keystore': '**/*.java, **/*.kt, **/*.smali',
  'sms-otp': '**/AndroidManifest.xml, **/*.java, **/*.kt, **/*.smali',
  'package-installer': '**/AndroidManifest.xml, **/*.java, **/*.kt, **/*.smali',
  'nfc-hce': '**/AndroidManifest.xml, **/*apduservice*.xml, **/*.java, **/*.kt',
  'bluetooth-ble': '**/AndroidManifest.xml, **/*.java, **/*.kt, **/*.smali',
  'play-billing': '**/AndroidManifest.xml, **/*.java, **/*.kt, **/*.smali',
  'nearby-connections': '**/AndroidManifest.xml, **/*.java, **/*.kt, **/*.smali',
};
function buildMdc(name) {
  const raw = fs.readFileSync(path.join(skillsDir, name, 'SKILL.md'), 'utf8');
  const m = raw.match(/^description:\s*(.+)$/m);
  const desc = m ? m[1].trim() : name;
  // 去掉原 frontmatter，换成 Cursor 的 .mdc frontmatter，
  // 末尾加一行所有权标记注释，以后覆盖/卸载靠它认人。
  const body = raw.replace(/^---\n[\s\S]*?\n---\n/, '');
  const globs = CURSOR_GLOBS[name] || '**/*.java, **/*.kt, **/*.kts, **/*.smali';
  return `---\ndescription: ${desc}\nglobs: ${globs}\n` +
    `alwaysApply: false\n---\n${body}\n<!-- avh-owned: ${OWNER_ID}/${name} -->\n`;
}

function installCursor(dest) {
  const names = skillNames();
  if (dryRun) {
    console.log(`[dry-run] 会把 ${names.length} 条 Cursor 规则装到 ${dest}`);
    cleanStale(dest, '.mdc', 'cursor');
    for (const name of names) {
      const p = path.join(dest, `${name}.mdc`);
      if (!exists(p)) continue;
      if (!markerOkMdc(dest, name)) backupMove(p, dest, `${name}.mdc`);
      else if (fs.readFileSync(p, 'utf8') !== buildMdc(name)) {
        backupMove(p, dest, `${name}.mdc`, '带我们的标记但你改过');
      }
    }
    console.log(`[dry-run] 会写 manifest: ${path.join(dest, MANIFEST)}`);
    return;
  }
  fs.mkdirSync(dest, { recursive: true });
  cleanStale(dest, '.mdc', 'cursor');
  for (const name of names) {
    const p = path.join(dest, `${name}.mdc`);
    const mdc = buildMdc(name);
    if (exists(p)) {
      if (!markerOkMdc(dest, name)) backupMove(p, dest, `${name}.mdc`);
      else if (fs.readFileSync(p, 'utf8') !== mdc) {
        backupMove(p, dest, `${name}.mdc`, '带我们的标记但你改过');
      }
    }
    writeFileAtomic(dest, `${name}.mdc`, mdc);  // 别直写，崩一半留半截 .mdc
  }
  writeManifest(dest, mergedManifest(dest, names));
  console.log(`✓ Cursor: 已装 ${names.length} 条规则到 ${dest}`);
}

// ---- 卸载：只删 manifest 记着、且带我们标记的 ----

function uninstallGeneric(tool, dest, suffix, kind) {
  const mf = path.join(dest, MANIFEST);
  const seen = new Set();
  if (!exists(mf)) {
    console.log(`${tool}: 没找到 manifest（${mf}），不删任何东西。`);
    for (const name of EXPECTED) {
      if (markerOk(dest, name, kind)) {
        console.log(`  注意: ${path.join(dest, name + suffix)} 带我们的标记但不在 manifest 里，留着没删。`);
      }
    }
    return;
  }
  const remaining = [];
  for (const old of manifestEntries(dest)) {
    seen.add(old);
    if (selected && !selected.includes(old)) { remaining.push(old); continue; }
    const p = path.join(dest, old + suffix);
    if (!exists(p)) { console.log(`  ${old}${suffix} 已经不在了，跳过`); continue; }
    if (markerOk(dest, old, kind)) {
      if (dryRun) console.log(`[dry-run] 会删 ${p}`);
      else { fs.rmSync(p, { recursive: true, force: true }); console.log(`  已删 ${old}${suffix}`); }
    } else {
      console.log(`⚠ ${p} 没有我们的标记，不删（manifest 里写了也不算数）。`);
      remaining.push(old);
    }
  }
  for (const name of EXPECTED) {
    if (!seen.has(name) && markerOk(dest, name, kind)) {
      console.log(`  注意: ${path.join(dest, name + suffix)} 带我们的标记但不在 manifest 里，留着没删。`);
    }
  }
  if (dryRun) {
    console.log(remaining.length
      ? `[dry-run] manifest 会保留没删掉的: ${remaining.join(' ')}`
      : `[dry-run] 会删 manifest: ${mf}`);
  } else if (remaining.length) {
    writeManifest(dest, remaining);
    console.log(`${tool}: 卸了一部分，没标记的留下了，manifest 已更新。`);
  } else {
    fs.rmSync(mf, { force: true });
    console.log(`✓ ${tool}: 已卸载（${dest}）`);
  }
}

// ---- 参数解析（先验完再装，别装一半才发现参数打错） ----

const args = process.argv.slice(2);
let targets = [];  // {kind, arg}
function addTarget(kind, arg) {
  if (!targets.some((t) => t.kind === kind && t.arg === (arg || ''))) {
    targets.push({ kind, arg: arg || '' });
  }
}
function usage() {
  console.log('用法: android-vuln-hunter-skills [--claude] [--codex] [--cursor [项目目录]] [--all]');
  console.log('      android-vuln-hunter-skills --uninstall [--claude|--codex|--cursor 项目目录|--all]');
  console.log('      android-vuln-hunter-skills --dry-run --all');
  console.log('  --all 只装 Claude Code + Codex；Cursor 请显式 --cursor /path/to/project');
  console.log('  --uninstall 不带目标时卸 Claude Code + Codex；--dry-run 只打印不落盘');
  console.log('  --list 列出 45 个 skill；--only a,b 只装这几个；--agents claude,codex 等于 --claude --codex');
  console.log('  npx -y github:nocoe-ohayo/android-vuln-hunter-skills --all');
}
for (let i = 0; i < args.length; i++) {
  const a = args[i];
  if (a === '--claude') addTarget('claude');
  else if (a === '--codex') addTarget('codex');
  else if (a === '--all') { addTarget('claude'); addTarget('codex'); }
  else if (a === '--cursor' || a.startsWith('--cursor=')) {
    let target = '';
    if (a.startsWith('--cursor=')) {
      target = a.slice(9);
      if (!target) { console.error('--cursor= 后面是空的'); process.exit(1); }
    } else if (args[i + 1] && !args[i + 1].startsWith('--')) target = args[++i];
    addTarget('cursor', target);
  } else if (a === '--list') {
    for (const name of EXPECTED) {
      let desc = '';
      try { desc = (fs.readFileSync(path.join(skillsDir, name, 'SKILL.md'), 'utf8').match(/^description:\s*(.+)$/m) || [])[1] || ''; } catch {}
      console.log(desc ? `${name} — ${desc.trim()}` : name);
    }
    process.exit(0);
  } else if (a === '--version' || a === '-v') {
    console.log(require(path.join(repoDir, 'package.json')).version); process.exit(0);
  } else if (a === '--only' || a.startsWith('--only=')) {
    const v = a === '--only' ? args[++i] : a.slice(7);
    if (`,${v || ''},`.includes(',,')) { console.error(`--only 里有空名字: ${v}`); process.exit(1); }
    const names = (v || '').split(',').map((x) => x.trim()).filter(Boolean);
    const bad = names.filter((n) => !EXPECTED.includes(n));
    if (!names.length || bad.length) { console.error(`--only 不对: ${bad.join(',') || '(空)'}，先 --list 看名字`); process.exit(1); }
    // --only 可以重复给，取并集；以前后一个覆盖前一个。
    selected = [...new Set([...(selected || []), ...names])];
  } else if (a === '--agents' || a.startsWith('--agents=')) {
    const v = a === '--agents' ? args[++i] : a.slice(9);
    // 空 --agents 必须报错：以前一个 target 都不加，配 --uninstall
    // 就落进默认卸 claude+codex，打错空参数全卸了。
    if (`,${v || ''},`.includes(',,')) {
      console.error(`--agents 是空的/有空名字: '${v || ''}'（claude/codex/cursor）`);
      process.exit(1);
    }
    for (const ag of (v || '').split(',').map((x) => x.trim()).filter(Boolean)) {
      if (ag === 'claude' || ag === 'codex') addTarget(ag);
      else if (ag === 'cursor') addTarget('cursor', '');
      else { console.error(`不认识的 agent: ${ag}（claude/codex/cursor）`); process.exit(1); }
    }
  } else if (a === '--uninstall') uninstall = true;
  else if (a === '--dry-run') dryRun = true;
  else if (a === '--help' || a === '-h') { usage(); process.exit(0); }
  else { console.error(`不认识的参数: ${a}`); usage(); process.exit(1); }
}
// --agents cursor 是没写目录的占位目标；同命令里有显式
// --cursor <项目> 时占位让位，不然当前目录和项目各装一份。
if (targets.some((t) => t.kind === 'cursor' && t.arg)) {
  targets = targets.filter((t) => t.kind !== 'cursor' || t.arg);
}
// --only 全选 45 个（不管顺序）就是全量，卸载时旧残留也该清。
if (selected && selected.length === EXPECTED.length) selected = null;
if (targets.length === 0) {
  if (uninstall) { addTarget('claude'); addTarget('codex'); }
  else { usage(); process.exit(1); }
}

// 解析目标 + 预检，全部通过才执行。装之前先验包完整，包不完整
// 就停，免得 cleanStale 把已装好的当残留清了。
if (!uninstall) validatePackage();
for (const t of targets) {
  if (t.kind === 'claude' || t.kind === 'codex') {
    const home = os.homedir();
    if ((process.platform !== 'win32' && !process.env.HOME) ||
        !home || home === path.parse(home).root || !path.isAbsolute(home)) {
      preflightErrors.push(`✗ HOME 不正常（'${home}'），没法确定装到哪，停。`);
    }
    t.dest = path.join(home || '/', t.kind === 'claude' ? '.claude' : '.codex', 'skills');
  }
  else {
    t.project = resolveTarget(t.arg || callerPwd);
    t.dest = path.join(t.project, '.cursor', 'rules');
    const realRepo = fs.realpathSync(repoDir);
    if (t.project === realRepo) {
      preflightErrors.push('✗ --cursor 要装到你的项目里，不是这个仓库。\n  cd 到项目目录再跑，或指定目录: --cursor /path/to/project');
    } else if (t.project.startsWith(realRepo + path.sep)) {
      preflightErrors.push(`✗ --cursor 目标在本仓库里面（${t.project}），换个项目目录。`);
    }
  }
}
// 同一个目标目录写两遍（--cursor proj --cursor ./proj）只跑一次。
targets = targets.filter((t, i) =>
  targets.findIndex((u) => u.dest === t.dest) === i);
for (const t of targets) {
  if (t.kind === 'cursor') preflightCursor(t.project, t.dest);
  else preflightHome(t.dest);
}
if (preflightErrors.length) {
  for (const e of [...new Set(preflightErrors)]) console.error(e);
  console.error('预检没过，什么都没动。');
  process.exit(1);
}

for (const t of targets) {
  if (t.kind === 'claude') {
    if (uninstall) uninstallGeneric('Claude Code', t.dest, '', 'home');
    else {
      installHome('Claude Code', t.dest);
      if (!dryRun) console.log('  （重启 Claude Code 后生效）');
    }
  } else if (t.kind === 'codex') {
    if (uninstall) uninstallGeneric('Codex', t.dest, '', 'home');
    else installHome('Codex', t.dest);
  } else if (uninstall) uninstallGeneric('Cursor', t.dest, '.mdc', 'cursor');
  else installCursor(t.dest);
}
if (dryRun) console.log('dry-run 结束，没动任何文件。');
else if (uninstall) console.log('卸载完了。备份目录 .avh-backups/（如果有）没动，需要的话自己删。');
else console.log('装完了。把 APK 丢给 Agent，说：用 android-audit 全量审计这个 APK，只报有证据的。');
