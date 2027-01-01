// scan.sh 的正文。注释不查（先涂掉），预览文件不查颜色和对错。规则出处写在每条的 from 里。
import fs from 'node:fs'; import path from 'node:path'; import { execFileSync } from 'node:child_process'; import { fileURLToPath } from 'node:url';
const here = path.dirname(fileURLToPath(import.meta.url)), ui = path.resolve(here, '../../../..'), repo = path.dirname(ui), args = process.argv.slice(2), arg = n => { const i = args.indexOf(n); return i < 0 ? null : args[i + 1]; };
const LOGIC = 'Sources/L22StoryRun/StoryRunLogic/Sources/SRQuestions/', VIEW = 'Sources/L22StoryRun/Questions/', INTEG = 'origin/dice/app-questions-integ';
const git = (...a) => execFileSync('git', ['-C', repo, ...a], { encoding: 'utf8', stdio: ['ignore', 'pipe', 'pipe'] }).trim(), hex3 = h => (h.length === 3 ? [...h].map(c => c + c).join('') : h).toLowerCase();
const colorsFile = path.join(here, 'colors.json');
if (args.includes('--colors')) { // 原型里写死的颜色，连同出处：node scan.mjs --colors <proto/dice-run 检出目录>
  const root = arg('--colors'), out = {}, walk = d => fs.readdirSync(d, { withFileTypes: true }).flatMap(e => (e.isDirectory() ? walk(path.join(d, e.name)) : [path.join(d, e.name)]));
  for (const f of walk(path.join(root, 'proto')).filter(f => /\.(js|css)$/.test(f) && !/\/site\/|\/assets\//.test(f)).sort()) fs.readFileSync(f, 'utf8').split('\n').forEach((l, i) => {
    const put = h => { out[h] ??= path.relative(root, f) + ':' + (i + 1); }; for (const m of l.matchAll(/(?:#|0x)([0-9a-f]{6}|[0-9a-f]{3})\b/gi)) put(hex3(m[1]));
    for (const m of l.matchAll(/rgba?\((\d+)[, ]+(\d+)[, ]+(\d+)/g)) put([m[1], m[2], m[3]].map(n => Number(n).toString(16).padStart(2, '0')).join(''));
  });
  fs.writeFileSync(colorsFile, JSON.stringify(out) + '\n'); console.log(Object.keys(out).length + ' 种'); process.exit(0);
}
const proto = JSON.parse(fs.readFileSync(colorsFile, 'utf8'));

/** 涂掉注释，行号和列不变；strings=false 时字符串里的字也涂掉。 */
export function blank(s, strings = true) {
  let out = '', i = 0, mode = '', depth = 0;
  while (i < s.length) {
    const c = s[i], d = s.slice(i, i + 2);
    if (mode === '') { if (d === '//') { mode = '/'; } else if (d === '/*') { mode = '*'; depth = 1; out += '  '; i += 2; continue; } else if (s.startsWith('"""', i)) { mode = 'm'; out += '"""'; i += 3; continue; } else if (c === '"') { mode = 's'; out += c; i++; continue; } }
    else if (mode === '/' && c === '\n') mode = '';
    else if (mode === '*') { if (d === '/*') depth++; if (d === '*/' && --depth === 0) { mode = ''; out += '  '; i += 2; continue; } }
    else if (mode === 'm' && s.startsWith('"""', i)) { mode = ''; out += '"""'; i += 3; continue; }
    else if (mode === 's') { if (c === '\\') { out += strings ? d : '  '; i += 2; continue; } if (c === '"' || c === '\n') { mode = ''; out += c; i++; continue; } }
    out += c === '\n' ? c : mode === '/' || mode === '*' || (mode && !strings) ? ' ' : c; i++;
  }
  return out;
}
const code = re => ({ re, strings: false }), words = re => ({ re, strings: true });
const RULES = [
  { name: '本地判对错', from: '第三节「对错由服务器定」', skip: /Previews\.swift$|\/Shared\//, ...words(/\b(answerIds?|answerText|answerKey|isCorrect|correct(Answer|Index|Option|ID)?|rightAnswer|rightIndex|solution|isAnswer)\b|\.(ok|isRight)\b|QZVerdict\(\.right|== *[\w.]*\b(answer|truth)\b/) },
  { name: '日志', from: '第三节「题面、日志、旁白里都不能透露答案」', ...code(/\b(print|debugPrint|dump|NSLog|os_log|Logger)\(/) },
  { name: '网络请求', from: '第三节「题的画面不发请求」', ...code(/\b(URLSession|URLRequest|NWConnection|NWPathMonitor|AsyncImage|WKWebView)\b|\bimport +(Network|WebKit)\b|\b(CheinAPI|APIClient)\b/) },
  { name: '直接震动、出声', from: '第三节「不震动」「不用音效」', ...code(/\bUI\w*FeedbackGenerator\b|\bCHHaptic\w*|\bAudioServices\w*|\.sensoryFeedback\b|\.impactOccurred\b|\bAVAudio\w+|\bimport +CoreHaptics\b/) },
  { name: '自己管返回', from: '第三节「不管返回」', skip: /\/Shell\//, ...words(/\\\.dismiss\b|\\\.presentationMode\b|\bnavigationDestination\b/) },
  { name: '写死宠物、示例文字', from: 'RULES 第 8 节第 4 条、第三节', ...words(/阿蓬|豆芽|咕嘟|麻薯|绵绵|示例文字/) },
  { name: '写死颜色', from: '第三节「颜色只从 context.skin 取」；原型自己写死的（colors.json 有出处）、纯白纯黑不算', skip: /Previews\.swift$|\/Shared\//, colors: true, ...code(/RGBA\(0x([0-9a-fA-F]{6})|\bColor\(red:[^)]*\)|\bCGColor\(srgbRed:[^)]*\)|\bUIColor\b|\bColor\.(red|green|blue|orange|yellow|gray|purple|pink|brown|mint|teal|cyan|indigo|primary|secondary|accentColor)\b|\bColor\("/) },
  { name: '纯逻辑引了别的', from: '第三节「只能引 Foundation、SRCore、SRSkins」', only: /SRQuestions\//, ...code(/^\s*(?:@\w+(?:\([^)]*\))?\s+)*import\s+(?:(?:struct|class|enum|func|protocol)\s+)?(?!Foundation\b|SRCore\b|SRSkins\b)\w+/) },
  { name: '界面引了别的', from: '第三节「模块只能依赖 CheinDesign、CheinRoute、CheinAssets」', only: /L22StoryRun\/Questions\//, ...code(/^\s*import\s+(L\d+\w*|Chein(?!Design\b|Route\b|Assets\b)\w+|App)\b/) },
];
/** 纯白、纯黑、原型里就有的颜色放过。 */
function fine(m) {
  if (m[1]) return m[1] === 'ffffff' || m[1] === '000000' || !!proto[m[1].toLowerCase()];
  const n = m[0].match(/^CGColor\(srgbRed: *([\d.]+), *green: *([\d.]+), *blue: *([\d.]+)/); if (!n) return false; const h = n.slice(1).map(x => Math.round(Number(x) * 255).toString(16).padStart(2, '0')).join(''); return h === 'ffffff' || h === '000000' || !!proto[h];
}
export function scan(files) {
  const hits = [];
  for (const { file, text } of files) {
    const kept = blank(text).split('\n'), bare = blank(text, false).split('\n'), raw = text.split('\n');
    for (const r of RULES) if (!r.skip?.test(file) && (!r.only || r.only.test(file))) (r.strings ? kept : bare).forEach((l, i) => { for (const m of l.matchAll(new RegExp(r.re.source, 'g'))) if (!(r.colors && fine(m))) { hits.push({ rule: r.name, file, line: i + 1, text: raw[i].trim().slice(0, 120) }); break; } });
  }
  return hits;
}
/** 查过没有问题的，一条一条写明原因；换了写法就又会报。 */
const ALLOW = [{ rule: '本地判对错', file: /ChoiceBambooPaint\.swift$/, text: 'if stack.stage == .hold { stack.receive(QZVerdict(.right)) }', why: '成品是静态的：服务器说对以后才画，借这条路停到最后一格' }];
const walk = d => (fs.existsSync(d) ? fs.readdirSync(d, { withFileTypes: true }).flatMap(e => (e.isDirectory() ? walk(path.join(d, e.name)) : [path.join(d, e.name)])) : []);

// ---------- 改了不该改的文件 ----------
/** 每份任务书里：分支名、反引号里「只能写」和「可以改」的路径。 */
function briefs() {
  const dir = path.join(ui, 'Checks/questions/briefs');
  return Object.fromEntries(fs.readdirSync(dir).filter(f => f.endsWith('.md')).map(f => {
    const s = fs.readFileSync(path.join(dir, f), 'utf8'), branch = s.match(/从它拉分支 `([^`]+)`/)?.[1], own = s.slice(s.indexOf('二、只能写'), s.indexOf('三、写法')).split('其他文件一律不动')[0], more = s.split('\n').filter(l => l.startsWith('可以改')).join('\n'), ticks = (t, bare) => [...t.matchAll(/`([^`]+)`/g)].map(m => m[1]).filter(x => x.includes('/') || (bare && /\.swift$/.test(x)));
    return [branch, { brief: f, own: ticks(own).filter(x => x !== 'briefs/'), more: ticks(more, true) }];
  }).filter(([b]) => b));
}
const COMMON = [/\/Package\.swift$/, /\.xcodeproj\//, /project\.yml$/, /^CheinUI\/Sources\/(CheinDesign|CheinRoute|L19Games|L20Play)\//, /^App\//, /\/SRQuestions\/Shared\//, /\/StoryRunLogic\/Sources\/(SRCore|SRSkins|SRSamples)\//, /^CheinUI\/Checks\/questions\/briefs\//];
export function strangers(branch, changed, all = briefs()) {
  const b = all[branch.replace(/^origin\//, '')];
  return changed.flatMap(f => {
    if (b && [...b.own].some(o => f.startsWith(o.replace(/\/?$/, '/')) || f.includes('/' + o.replace(/\/?$/, '/')))) return /questions\/briefs\//.test(f) ? [{ rule: '共用文件被改', file: f }] : [];
    if (b && b.more.some(o => f.includes('/' + o) || f.includes(o))) return [];
    if (COMMON.some(r => r.test(f))) return [{ rule: '共用文件被改', file: f }];
    return b ? [{ rule: '别人目录被改', file: f }] : [];
  });
}
function changedBy(ref) {
  const base = git('merge-base', ref, INTEG), out = git('diff', '--name-only', '--no-renames', base + '..' + ref).split('\n').filter(Boolean);
  return ref === 'HEAD' ? [...new Set([...out, ...git('status', '--porcelain', '-uall', '--no-renames').split('\n').filter(Boolean).map(l => l.trim().replace(/^\S+\s+/, ''))])] : out;
}

// ---------- 自测：每行末尾写着「抓：规则」的都要抓到，没写的一条都不许报 ----------
function selfTest() {
  const root = path.join(here, 'bad'), files = walk(root).filter(f => f.endsWith('.txt')).map(f => ({ file: path.relative(root, f).replace(/\.txt$/, ''), text: fs.readFileSync(f, 'utf8') })), got = scan(files).map(h => `${h.rule} ${h.file}:${h.line}`), want = files.flatMap(({ file, text }) => text.split('\n').flatMap((l, i) => [...l.matchAll(/抓：([^；]+)/g)].map(m => `${m[1].trim()} ${file}:${i + 1}`)));
  const fake = { 'dice/x': { own: ['CheinUI/Sources/L22StoryRun/Questions/Order/', 'CheinUI/Checks/questions/'], more: ['Shared/QuestionJudge.swift', 'QuestionText.swift'] } }, S = 'CheinUI/Sources/L22StoryRun/';
  const moved = strangers('origin/dice/x', [S + 'Questions/Order/A.swift', S + 'StoryRunLogic/Sources/SRQuestions/Shared/QuestionJudge.swift', S + 'StoryRunLogic/Sources/SRQuestions/Shared/QuestionText.swift', S + 'StoryRunLogic/Sources/SRQuestions/Shared/QuestionKit.swift', S + 'StoryRunLogic/Package.swift', S + 'Questions/Match/B.swift', 'CheinUI/Checks/questions/briefs/a5-1.md', 'App/Main.swift'], fake).map(h => h.rule + ' ' + path.basename(h.file)), wantMoved = ['共用文件被改 QuestionKit.swift', '共用文件被改 Package.swift', '别人目录被改 B.swift', '共用文件被改 a5-1.md', '共用文件被改 Main.swift'];
  let bad = 0; const line = (ok, t) => { if (!ok) bad++; console.log((ok ? '过' : '不过') + '\t' + t); };
  for (const r of RULES) { const w = want.filter(x => x.startsWith(r.name + ' ')), miss = w.filter(x => !got.includes(x)); line(w.length > 0 && !miss.length, `坏样本「${r.name}」${w.length} 处\t[${r.from}]\t${miss.length ? '漏了 ' + miss.join('、') : '都抓到'}`); }
  const extra = got.filter(x => !want.includes(x)); line(!extra.length, `没犯错的行一条不报\t[第六节第 3 条]\t${extra.join('、')}`); line(JSON.stringify(moved) === JSON.stringify(wantMoved), `坏样本「共用文件被改、别人目录被改」\t[第二节「其他文件一律不动」]\t${moved.join('、')}`);
  process.exit(bad ? 1 : 0);
}
if (args.includes('--self-test')) selfTest();

let bad = 0; const report = (rule, from, hits, none = '') => { if (hits.length) bad++; console.log(`${hits.length ? '不过' : '过'}\t${rule}\t[${from}]\t${hits.length ? hits.length + ' 处' : none}`); for (const h of hits) console.log(`  不过 ${rule} ${h.file}${h.line ? ':' + h.line + '\t' + h.text : ''}`); };
const only = arg('--branch');
if (!only) { const files = [...walk(path.join(ui, LOGIC)), ...walk(path.join(ui, VIEW))].filter(f => f.endsWith('.swift')).map(f => ({ file: 'CheinUI/' + path.relative(ui, f), text: fs.readFileSync(f, 'utf8') })), all = scan(files), let_ = all.filter(h => ALLOW.some(a => a.rule === h.rule && a.file.test(h.file) && a.text === h.text)), hits = all.filter(h => !let_.includes(h)); for (const h of let_) console.log(`  放过 ${h.rule} ${h.file}:${h.line}\t${ALLOW.find(a => a.text === h.text).why}`); for (const r of RULES) report(r.name, r.from, hits.filter(h => h.rule === r.name), files.length + ' 个文件'); }
try {
  const ref = only ?? 'HEAD', name = only ?? git('rev-parse', '--abbrev-ref', 'HEAD'), changed = changedBy(ref), hits = strangers(name, changed), b = briefs()[name.replace(/^origin\//, '')];
  if (only && !changed.length) { console.log(`未到\t${name} 改了哪些文件\t[第二节]\t没有比集成分支多的提交（已经合进去了，或者还没写），没东西可查`); process.exit(0); }
  for (const r of ['共用文件被改', '别人目录被改']) report(r, '第二节「其他文件一律不动」', hits.filter(h => h.rule === r), `${name} 改了 ${changed.length} 个文件${b ? '，按 ' + b.brief : r === '别人目录被改' ? '，没有对应的任务书，这条没查' : ''}`);
} catch (e) { console.log(`未到\t共用文件、别人目录有没有被改\t[第二节]\t取不到 ${INTEG}，先 git fetch`); }
process.exitCode = bad ? 1 : 0;
