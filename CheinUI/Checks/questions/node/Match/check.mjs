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
const N = U.noise(), src = read('kinds/match/kind.js').replace('JN.test = JN.test || {};', 'JN.probe={look:look,edges:edges,atlas:atlas,place:place,pt:pt,set:function(g,l){G=g;gl=l;can={style:{}};}};JN.test = JN.test || {};'); if (!src.includes('JN.probe')) throw Error('原型变了，接不进去');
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

// ---------- 断行：真的跑原型的 atlas()，字宽用同一把尺（方块字一个字号，英文 0.55） ----------
const ruler = { font: '', measureText(t) { const z = parseFloat(this.font.split(' ')[1]); return { width: [...t].reduce((n, c) => n + (c.charCodeAt(0) < 128 ? .55 : 1) * z, 0) }; }, fillText() {}, getImageData: (x, y, w, h) => ({ data: new Uint8Array(w * h * 4) }) };
JN.blur = a => a; const oldEl = U.el, mute = new Proxy({}, { get: () => () => ({}) }), swiftSamples = fs.readFileSync(path.join(app, 'StoryRunLogic/Sources/SRQuestions/Shared/QuestionSamples.swift'), 'utf8');
const line26 = swiftSamples.match(/let line = "(.*)"/)[1], many = n => Array.from({ length: n }, (_, i) => `${i + 1}${[...line26].slice(0, 25).join('')}`);
const talk = { 登记簿: [['屋里太安静了', '夜里看不成书', '信写好了，寄不出去', '那句话只录过一遍'], ['收音机', '台灯', '邮票', '录音带']], 短题: [['铜钥匙', '断了弦的琴', '半张车票'], ['没回来的人', '看门的老周', '送报的小孩', '二楼的林老师']], 最长题: [many(6), many(8)] };
if (!read('run/src/mock.js').includes('信写好了，寄不出去')) throw Error('原型里没有登记簿那道题了');
// open() 里的行高和上沿，照抄那一句，先确认原型没改
if (!src.includes('T = x.y0 + 46, H = Math.floor(Math.min(126, (844 - 32 - T) / SN))') || !src.includes('top = Math.round(T + Math.max(0, (844 - 32 - T - SN * H) * .36))')) throw Error('原型的行高改了');
const rows = (y0, SN) => { const T = y0 + 46, H = Math.floor(Math.min(126, (812 - T) / SN)); return { H, top: Math.round(T + Math.max(0, (812 - T - SN * H) * .36)) }; };
const breaks = looks.flatMap(m => Object.entries(talk).flatMap(([name, [l, r]]) => [155, 220].map(y0 => { const g = { m, N: l.length, SN: r.length, ...rows(y0, r.length), T: [...l, ...r], x: { C: { face: 'x' } } }; JN.probe.set(g, mute); U.el = () => ({ getContext: () => ruler }); JN.probe.atlas(); U.el = oldEl; return { look: m, name, asked: y0, left: l, right: r, row: g.H, top: g.top, size: g.F.z, lines: g.F.l }; })));
// ---------- 往下让：真的跑原型的 place()、pt() ----------
U.pt = e => e; const yields = []; for (const y0 of [155, 187, 220, 250]) for (const SN of [2, 4, 6, 8]) for (const mh of [0, 22, 44]) { const g = { SN, ...rows(y0, SN), oy: 0, sc: 1, ox: 0, dy: 30, x: { y0, rm: true, after() {}, msg: { textContent: mh ? '话' : '', offsetHeight: mh } } }; JN.probe.set(g, null); JN.probe.place(); const end = [g.oy, g.sc].map(r4), hit = JN.probe.pt([300, g.top + 200]).map(r4); g.x.rm = false; g.oy = 0; g.sc = 1; for (let i = 0; i < 3; i++) JN.probe.place(); yields.push([y0, SN, g.H, g.top, mh, ...end, r4(g.oy), r4(g.sc), ...hit]); }

const text = JSON.stringify({ at, grain, sums, edges, marks, ink, pet, breaks, yields }), swift = `// 由 CheinUI/Checks/questions/node/Match/check.mjs --write 生成，不手改。和同目录的 cases.json 是同一份。\nenum MatchCases {\n    static let json = #"""\n${text}\n"""#\n}\n`;
if (write) { fs.writeFileSync(file, text + '\n'); fs.writeFileSync(xctest, swift); console.log('已写入 cases.json 和 MatchCases.swift'); }

let bad = 0; const ok = (n, v) => { console.log((v ? 'ok   ' : 'FAIL ') + n); if (!v) bad++; }, load = f => fs.existsSync(f) ? fs.readFileSync(f, 'utf8') : '';
console.log(`考题：噪点 ${grain.length} 处加总和，撕口 ${edges.length} 组，状态 ${marks.length} 段，颜色 ${ink.length} 组，台词 ${pet.ok.length + pet.ok2.length + pet.bad.length} 句`);
ok('cases.json = 原型源码现跑的结果', load(file) === text + '\n'); ok('MatchCases.swift = cases.json', load(xctest) === swift);
const dir = d => fs.readdirSync(path.join(app, d)).filter(f => f.endsWith('.swift')).map(f => [f, load(path.join(app, d, f))]), logic = dir('StoryRunLogic/Sources/SRQuestions/Match'), ui = dir('Questions/Match'), code = s => s.replace(/\/\/.*$/gm, '');
ok('纯逻辑只引 Foundation、SRCore、SRSkins', logic.every(([, s]) => [...s.matchAll(/^import (\w+)/gm)].every(m => ['Foundation', 'SRCore', 'SRSkins'].includes(m[1]))));
ok('界面不联网、不直接震动、不放声音', ui.every(([, s]) => !/URLSession|UIImpact|UINotificationFeedback|CoreHaptics|sensoryFeedback|AVAudio/.test(s)));
ok('没有写死宠物名', [...logic, ...ui].every(([, s]) => !/阿蓬|豆芽|咕嘟|麻薯|绵绵/.test(s)));
// ---------- Swift 的镜像（借版面验收那份）和原型一样，四种宽断行也一样 ----------
const { match } = await import('../AcceptLayout/layouts.mjs'), cut = l => [...l.leftCells, ...l.rightCells].map(c => c.lines);
ok(`断行 ${breaks.length} 组：镜像和原型的字号、行高、断行一样`, breaks.every(b => { const l = match(b.left, b.right, { look: b.look, width: 390, top: b.asked, bottom: 812 }); return l.fontSize === b.size && l.row === b.row && l.top === b.top && JSON.stringify(cut(l)) === JSON.stringify(b.lines); }));
// 别的宽：照 MatchLayout.swift 的算法，把字宽和栏宽一起收，等于在 390 上断；这里核它的两句源码
ok('别的屏宽按 390 断行，窄的把字号收一点', ['width = min(seam - left - pad - 17, web), k = width / web', 'size = max(11.5, z * k)'].every(t => logic.map(([, q]) => code(q)).join('\n').includes(t)));
ok('城市、纸本的「信写好了，寄不出去」是两行，星尘、末世是一行', breaks.filter(b => b.name === '登记簿').every(b => b.lines[2].length === (b.look === 'cyber' || b.look === 'paper' ? 2 : 1)));
// 往下让：照 QZMatchYield.target 再写一遍，和原型的 place() 比；常数从 Swift 源码里核
const give = (y0, top, tall, mh, screen) => { const y = Math.max(0, (mh ? y0 + 10 + mh + 20 : 0) - top), room = screen - 18; return [y, top + y + tall > room ? Math.max(.7, (room - top - y) / tall) : 1]; }, near = (a, b, d = 1e-3) => Math.abs(a - b) <= d;
ok(`往下让 ${yields.length} 组（让开 ${yields.filter(y => y[5] > 0).length}，缩小 ${yields.filter(y => y[6] < 1).length}）：和原型的 place() 一样`, yields.some(y => y[5] > 0) && yields.some(y => y[6] < 1) && yields.every(([y0, SN, H, top, mh, y, k]) => { const g = give(y0, top, SN * H, mh, 844); return near(g[0], y) && near(g[1], k, 2e-3); }));
const all = logic.map(([, s]) => code(s)).join('\n'), art = code(ui.find(([f]) => f === 'QZMatchArt.swift')[1]);
ok('Swift 里的常数和上面一样', ['webHalf = 178.0', 'l.asked + QZShellLayout.messageGap + message + 20', 'room = screen - 18', 'max(0.7, (room - l.top - y) / tall)', '1 - pow(0.8, dt * 60)'].every(t => all.includes(t)));
{ const l = match(...talk.最长题, { look: 'paper', width: 375, top: 160.2, bottom: 647 }), first = l.top + (l.row - Math.max(l.leftCells[0].lines.length, l.rightCells[0].lines.length) * l.lineHeight) / 2, [y, k] = give(160.2, l.top, 8 * l.row, 44, 667), clear = l.top + y + (first - l.top) * k - (160.2 + 10 + 44); ok(`小屏最长题：不让时差 ${(first - 214.2).toFixed(1)} 点，让 ${y.toFixed(1)} 点、缩到 ${k.toFixed(3)} 以后空出 ${clear.toFixed(1)} 点，最低 ${(l.top + y + 8 * l.row * k).toFixed(1)}（屏高 667）`, clear > 0); }
ok('字体走 QZStoryFace，说明是简体', art.includes('QZStoryFace.printed(look, size, .semibold)') && art.includes('kCTLanguageAttributeName') && !/withDesign\(\.serif\)/.test(art));
ok('没做对就结束：和答错走同一条路，不再问', /case let \.right\(v\), let \.ended\(v\): answer\(v\)/.test(all) && /if verdict\.outcome == \.ended \{ end\(\) \} else \{ ask\(\) \}/.test(all));
// 判对错的结论只能来自回执：产品代码里不许自己造一个「对」「错」，也不许拿左右两边的编号互相比
const product = [...logic, ...ui.filter(([f]) => f !== 'QZMatchPreviews.swift')];
ok('源码里没有本地判对错', product.every(([, s]) => !/QZVerdict\(\.(right|wrong)|\.left\s*==\s*\$?\w*\.right|\.right\s*==\s*\$?\w*\.left/.test(code(s))) && product.flatMap(([, s]) => code(s).match(/QZVerdict\(/g) || []).length === 1);
// 着色器的名字和格数
const metal = load(path.join(app, 'Questions/Match/QZMatch.metal')); ok('四套主题各有一个着色器', ['paper', 'survival', 'cyber', 'stardust'].every(l => metal.includes(`half4 qz_match_${l}(`)));
console.log(bad ? `有 ${bad} 处不对` : '全部通过'); process.exit(bad ? 1 : 0);
