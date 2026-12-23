// 连线的数字考题：期望值直接跑原型源码得到，不手抄。
//   node check.mjs --proto <chengyin 的 proto/dice-run 检出目录> [--write]
// --write 重新生成 cases.json 并写进 XCTest。只证明「考题 = 原型」和「XCTest 里的 = cases.json」，不证明 Swift 对。
import fs from 'node:fs'; import path from 'node:path'; import vm from 'node:vm'; import { fileURLToPath } from 'node:url';
const here = path.dirname(fileURLToPath(import.meta.url)), arg = n => { const i = process.argv.indexOf(n); return i < 0 ? null : process.argv[i + 1]; };
const root = arg('--proto'), write = process.argv.includes('--write'); if (!root) { console.error('缺 --proto'); process.exit(2); }
const read = f => fs.readFileSync(path.join(root, 'proto', f), 'utf8'), r4 = v => Math.round(v * 1e4) / 1e4 + 0, app = path.join(here, '../../../../Sources/L22StoryRun');
const xctest = path.join(app, 'StoryRunLogic/Tests/SRQuestionsTests/Match/MatchCases.swift'), file = path.join(here, 'cases.json');

// ---------- 原型：core.js 的噪点和混色，kind.js 的撕口和一行的状态 ----------
const core = read('kit/core.js'), U = vm.runInNewContext(`(function(){${core.slice(core.indexOf('var U = JN.u = {'), core.indexOf('// ---- 声音')).replace('var U = JN.u =', 'var P,JN={},U=')};return U;})()`, { Math, Float32Array });
const N = U.noise(), src = read('kinds/match/kind.js').replace('JN.test = JN.test || {};', 'JN.probe={look:look,edges:edges,set:function(g,l){G=g;gl=l;}};JN.test = JN.test || {};'); if (!src.includes('JN.probe')) throw Error('原型变了，接不进去');
const JN = { u: U, kind: k => { JN.k = k; } }; vm.runInNewContext(src, { JN, Math, Uint8Array, Float32Array, document: {}, window: {} });

const pick = [[0, 0], [1, 0], [511, 511], [40, 77], [200, 3], [9, 300], [333, 128]];
const grain = pick.map(([x, y]) => [x, y, Math.trunc(N.fb[y * 512 + x] * 255), Math.trunc(N.wn[y * 512 + x] * 255)]);
let sums = [0, 0]; for (let i = 0; i < N.fb.length; i++) { sums[0] += Math.trunc(N.fb[i] * 255); sums[1] += Math.trunc(N.wn[i] * 255); }
const at = [0, 60, 128, 260, 300, 440, 512, 700, 740, 900, 1023], looks = ['paper', 'survival', 'stardust', 'cyber'];
const edges = looks.flatMap(m => [126, 77].map(H => { let got; const gl = new Proxy({ texImage2D: (...a) => { got = a[8]; } }, { get: (o, k) => o[k] || (() => ({})) }); JN.probe.set({ m, H }, gl); JN.probe.edges(); return { look: m, row: H, seam: at.map(i => got[i * 2]), across: at.map(i => got[i * 2 + 1]), sum: [0, 1].map(j => { let s = 0; for (let i = 0; i < 1024; i++) s += got[i * 2 + j]; return s; }) }; }));

// 揭晓以后第几秒是什么样：对、贴着吃不住、弹开以后
const hold = { paper: .40, survival: .14, stardust: .44, cyber: .30 }, ts = [.05, .12, .2, .3, .45, .7, 1, 1.6, 2.4], z4 = z => [z.R, z.near, z.bad, z.wet, z.ts, z.fl, z.mode].map(r4);
const marks = looks.flatMap(m => { JN.probe.set({ m, x: { rm: false } }, null); const s = { x: 0 }; return [
  { look: m, kind: 'right', at: ts.map(t => [t, ...z4(JN.probe.look({ s, t: 100, ok: true, off: 0, cy: 63, near: 0 }, 100 + hold[m] + t))]) },
  { look: m, kind: 'waiting', at: [hold[m] * .5, hold[m] * .99].map(t => [t, ...z4(JN.probe.look({ s, t: 100, ok: false, off: 0, cy: 63, near: 0 }, 100 + t))]) },
  { look: m, kind: 'stuck', at: [.05, .1, .2].map(t => [t, ...z4(JN.probe.look({ s, t: 100, ok: false, off: 0, cy: 63, near: 0 }, 100 + hold[m] + t))]) }]; });

// 颜色：kind.js 的 open() 里那两句，直接拿来算
const body = src.match(/G\.pp = (k === 'paper'.*?);\s*G\.ci = (k === 'cyber'.*?);/s); if (!body) throw Error('原型里找不到颜色');
const ink = looks.flatMap(k => [['#141210', '#f2ece0', '#e0b050'], ['#f4efe2', '#1c1a18', '#a04030']].map(([bg, fg, acc]) => { const lt = U.lum(bg) > .5, C = { bg, ink: fg, acc, lt }; const v = vm.runInNewContext(`[${body[1]}, ${body[2]}]`, { U, C, k }); return { look: k, ground: bg, ink: fg, body: v[0], text: v[1] }; }));

const cue = {}; vm.runInNewContext(read('kinds/match/pet.js'), { BUDDY: { set: (_, o) => { cue.o = o; } }, QUIZ: { DO: {} }, JN: { test: {} }, PET: {}, DICE: {} }); const pet = { ok: [...cue.o.ok], ok2: [...cue.o.ok2], bad: [...cue.o.bad], wait: [cue.o.wait.ok, cue.o.wait.bad] };

const text = JSON.stringify({ at, grain, sums, edges, marks, ink, pet }), swift = `// 由 CheinUI/Checks/questions/node/Match/check.mjs --write 生成，不手改。和同目录的 cases.json 是同一份。\nenum MatchCases {\n    static let json = #"""\n${text}\n"""#\n}\n`;
if (write) { fs.writeFileSync(file, text + '\n'); fs.writeFileSync(xctest, swift); console.log('已写入 cases.json 和 MatchCases.swift'); }

let bad = 0; const ok = (n, v) => { console.log((v ? 'ok   ' : 'FAIL ') + n); if (!v) bad++; }, load = f => fs.existsSync(f) ? fs.readFileSync(f, 'utf8') : '';
console.log(`考题：噪点 ${grain.length} 处加总和，撕口 ${edges.length} 组，状态 ${marks.length} 段，颜色 ${ink.length} 组，台词 ${pet.ok.length + pet.ok2.length + pet.bad.length} 句`);
ok('cases.json = 原型源码现跑的结果', load(file) === text + '\n'); ok('MatchCases.swift = cases.json', load(xctest) === swift);
const dir = d => fs.readdirSync(path.join(app, d)).filter(f => f.endsWith('.swift')).map(f => [f, load(path.join(app, d, f))]), logic = dir('StoryRunLogic/Sources/SRQuestions/Match'), ui = dir('Questions/Match'), code = s => s.replace(/\/\/.*$/gm, '');
ok('纯逻辑只引 Foundation、SRCore、SRSkins', logic.every(([, s]) => [...s.matchAll(/^import (\w+)/gm)].every(m => ['Foundation', 'SRCore', 'SRSkins'].includes(m[1]))));
ok('界面不联网、不直接震动、不放声音', ui.every(([, s]) => !/URLSession|UIImpact|UINotificationFeedback|CoreHaptics|sensoryFeedback|AVAudio/.test(s)));
ok('没有写死宠物名', [...logic, ...ui].every(([, s]) => !/阿蓬|豆芽|咕嘟|麻薯|绵绵/.test(s)));
// 判对错的结论只能来自回执：产品代码里不许自己造一个「对」「错」，也不许拿左右两边的编号互相比
const product = [...logic, ...ui.filter(([f]) => f !== 'QZMatchPreviews.swift')];
ok('源码里没有本地判对错', product.every(([, s]) => !/QZVerdict\(\.(right|wrong)|\.left\s*==\s*\$?\w*\.right|\.right\s*==\s*\$?\w*\.left/.test(code(s))) && product.flatMap(([, s]) => code(s).match(/QZVerdict\(/g) || []).length === 1);
// 着色器的名字和格数
const metal = load(path.join(app, 'Questions/Match/QZMatch.metal')); ok('四套主题各有一个着色器', ['paper', 'survival', 'cyber', 'stardust'].every(l => metal.includes(`half4 qz_match_${l}(`)));
console.log(bad ? `有 ${bad} 处不对` : '全部通过'); process.exit(bad ? 1 : 0);
