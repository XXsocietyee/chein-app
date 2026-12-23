// 选择·圆形句号的考题：期望值直接跑原型 kinds/choice/play/7-dot.js、kit/play.js、kit/core.js 得到，不手抄。
//   node check.mjs --proto <chengyin 的 proto/dice-run 检出目录>            核对
//   node check.mjs --proto <目录> --write                                    重新生成 cases.json 并写进 XCTest
// 证明的是：考题 = 原型；XCTest 里的考题 = cases.json；排版在四个宽度放得下（按 ChoiceDotLayout.swift 照抄的一份 JS）；源码里没有本地判对错。
// 不证明 Swift 能编译、能跑，那要另跑 XCTest。
import fs from 'node:fs'; import path from 'node:path'; import vm from 'node:vm'; import { fileURLToPath } from 'node:url';
const here = path.dirname(fileURLToPath(import.meta.url)), arg = n => { const i = process.argv.indexOf(n); return i < 0 ? null : process.argv[i + 1]; };
const root = arg('--proto'), write = process.argv.includes('--write'); if (!root) { console.error('缺 --proto'); process.exit(2); }
const read = f => fs.readFileSync(path.join(root, 'proto', f), 'utf8'), r4 = v => Math.round(v * 1e4) / 1e4 + 0;
const run = path.join(here, '../../../../Sources/L22StoryRun'), logic = path.join(run, 'StoryRunLogic/Sources/SRQuestions/Choice/Dot'), ui = path.join(run, 'Questions/Choice/Dot');
const xctest = path.join(run, 'StoryRunLogic/Tests/SRQuestionsTests/ChoiceDot/ChoiceDotCases.swift'), file = path.join(here, 'cases.json');
let n = 0, bad = 0; const ok = (name, yes, more = '') => { n++; if (!yes) bad++; console.log((yes ? '过  ' : '错  ') + name + (more ? ' · ' + more : '')); };
const swap = (s, a, b) => { if (s.split(a).length !== 2) throw new Error('原型换了写法：' + a); return s.replace(a, b); };

// ---------- 跑原型 ----------
const nothing = new Proxy(function () {}, { get: (t, k) => k === Symbol.toPrimitive ? () => 0 : nothing, apply: () => nothing, set: () => true });
// 会记账的画布：矩形、圆、描的线、putImageData 的图
const pad = () => { const log = { rects: [], arcs: [], strokes: [], image: null }, st = {}; let pts = [], dash = []; const c = { log, save() {}, restore() {}, beginPath() { pts = []; }, clip() {}, fill() {}, fillRect() {}, translate() {}, rotate() {}, scale() {}, fillText() {}, strokeText() {},
  rect: (...a) => log.rects.push(a), arc: (...a) => log.arcs.push(a), moveTo: (...a) => pts.push(a), lineTo: (...a) => pts.push(a), setLineDash: d => { dash = [...d]; }, stroke: () => log.strokes.push({ pts, dash, w: c.lineWidth, a: c.globalAlpha }),
  createImageData: (w, h) => ({ data: new Uint8ClampedArray(w * h * 4) }), putImageData: d => { log.image = d.data; }, measureText: t => ({ width: [...t].length * 10 }) }; return c; };
const win = { matchMedia: () => ({ matches: false }), document: nothing, MessageChannel: class { constructor() { this.port1 = {}; this.port2 = {}; } }, performance: { now: () => 0 }, addEventListener() {}, setTimeout() {}, playStop: null, GAMES: nothing };
win.window = win; vm.createContext(win); vm.runInContext(read('kit/core.js'), win); vm.runInContext(read('kit/entry.js'), win); const JN = win.JN, U = JN.u; U.noise();
const el = U.el; U.el = (t, ...a) => { if (t !== 'canvas') return el(t, ...a); const c = pad(); return { getContext: () => c, c }; };
vm.runInContext(swap(read('kit/play.js'), 'var PACK = JN.pack =', 'JN._tex = texture; var PACK = JN.pack ='), win);
let M; win.PLAY = m => { M = m; }; vm.runInContext(swap(read('kinds/choice/play/7-dot.js'), "PLAY({ of: 'choice', id: 'dot'", "JN._cd = { ex: ex, path: path, hang: hang, mid: mid, RING: RING }; PLAY({ of: 'choice', id: 'dot'"), win);
const C = JN._cd, T = JN.pt, cases = {}, ks = [0, .03, .2, .35, .5, .62, .8, .95, 1];
cases.pace = ks.map(k => [k, r4(C.ex(k)), r4(T.eo(k)), r4(T.back(k))]);
cases.rise = [[1, 0], [3, 0], [3, 1], [3, 2], [5, 4]].flatMap(([lines, i]) => [.2, .6, 1].map(k => [k, i, lines, r4(T.eo(T.cl(k * (1 + lines * .16) - i * .16)))]));
cases.bars = [[195, 300, 97, 0, 9], [100, 200, 88, 14, 9], [195, 420, 400, 190, 16], [195, 420, 900, 60, 22]].map(([x, y, r, off, count]) => { const c = pad(); C.path(c, 'survival', x, y, r, off, count); return { x, y, r, off, count, rects: c.log.rects.map(q => q.map(r4)) }; });
cases.center = ['「灯」', '（二楼的）', '她。', '灯', '《信》说'].map(t => [t, r4(C.mid({ z: 40 })(0, [t]))]);
// 进场：让原型自己画，把每个字、那个句号记下来
const story = [...'楼梯上多了一串脚印。往上走的，没有下来'].map((c, i) => ({ c, x: 30 + i % 11 * 28, y: 560 + Math.floor(i / 11) * 40, w: 18, z: 18, a: 1 })), spots = [[90, 520, 97], [300, 520, 97], [195, 700, 97]];
const enter = t => { const c = pad(), marks = [], floods = []; const dot = story.filter(q => q.c === '。').pop(), g = { S: JN.pack({ k: '#e4e7e9', bg: '#0e1012', lt: false }, 'survival'), o: spots.map((_, i) => ({ i, n: i, f: { L: [['字', 10]], z: 20, lh: 25 } })), st: story, dot, dx: dot.x + dot.w * .3, dy: dot.y - dot.z * .12, dz: dot.z * .17, lay: null, end: [] };
  const chr = JN.chr; JN.chr = (_, q, x, y, o) => { if (o.col) marks.push([story.indexOf(q), r4(x + q.w / 2), r4(y - q.z * .36), r4(o.sx), r4(o.r), r4(o.a)]); };
  const me = Object.assign(Object.create(M), { pos: (_, q) => spots[q.i], ground() {}, disc: (...a) => floods.push(['disc', r4(a[6]), r4(a[7]?.off || 0)]), headl: (...a) => { me.k = a[6]; }, stop: (...a) => { me.s = a[4]; }, flood: (_, a, b, d, x, y, r, p, fn) => { me.f = [r4(x), r4(y), r4(r), r4(p)]; fn(); } });
  M.enter.call(me, g, c, g.S, t); JN.chr = chr; return { t, flood: me.f, marks: marks.filter((_, i) => i % 4 === 0), discs: floods.map(f => f.slice(1)), title: r4(me.k), stop: r4(me.s) }; };
cases.story = { chars: story.map(q => q.c).join(''), spots }; cases.enter = [.1, .3, .6, 1, 1.2, 1.45, 1.7, 2].map(enter);
// 做旧
const tex = JN._tex('survival').c.log, W = 390, at = []; for (let i = 0; i < W * 844; i += 7919) at.push([i % W, Math.floor(i / W), tex.image[i * 4 + 3]]);
for (const want of [235, 170]) { let k = 0; for (let i = 0; i < W * 844 && k < 6; i += 53) if (tex.image[i * 4 + 3] === want) { at.push([i % W, Math.floor(i / W), want]); k++; } }
const count = v => { let k = 0; for (let i = 3; i < tex.image.length; i += 4) if (tex.image[i] === v) k++; return k; };
cases.chips = at; cases.chipCount = [count(235), count(170)]; cases.scratches = tex.strokes.slice(0, 5).concat(tex.strokes.slice(-1)).map(s => [...s.pts[0], ...s.pts[1], s.w, s.a, ...s.dash].map(r4)); cases.scratchCount = tex.strokes.length;
let pet; vm.runInNewContext(read('kinds/choice/pet.js'), { BUDDY: { set: (_, o) => { pet = o; } }, QUIZ: { DO: {} }, JN: {}, DICE: {} }); const spot = pet.spot({ kind: { id: 'choice-dot' } });
cases.pet = { right: [...pet.ok], again: [...pet.ok2], wrong: [...pet.bad], wait: [pet.wait.ok, pet.wait.bad], spot: [spot.right, spot.bottom] };

const json = JSON.stringify(cases), swift = `// 由 CheinUI/Checks/questions/node/ChoiceDot/check.mjs --write 生成，和 cases.json 同一份，不手改。\nenum ChoiceDotCases {\n    static let json = #"""\n${json}\n"""#\n}\n`;
if (write) { fs.writeFileSync(file, json + '\n'); fs.writeFileSync(xctest, swift); console.log('已重写 cases.json 和 ChoiceDotCases.swift'); }
ok('cases.json 就是原型现在的数', fs.readFileSync(file, 'utf8').trim() === json, `${cases.enter.length} 个时刻、${cases.bars.length} 组钢闸、${at.length} 处漆`); ok('XCTest 里的考题就是 cases.json', fs.readFileSync(xctest, 'utf8') === swift);

// ---------- 源码 ----------
const src = (d, f) => fs.readFileSync(path.join(d, f), 'utf8'), code = s => s.replace(/\/\/.*$/gm, ''), all = [...fs.readdirSync(logic).map(f => [f, src(logic, f)]), ...fs.readdirSync(ui).map(f => [f, src(ui, f)])], product = all.filter(([f]) => !/Previews/.test(f)), layoutSrc = src(logic, 'ChoiceDotLayout.swift');
const table = [...layoutSrc.match(/table[^=]*= \[(.*)\]/)[1].matchAll(/\((\d+), (\d+), (\d+)\)/g)].map(m => m.slice(1).map(Number)); ok('几个圆怎么围，和原型同一张表', JSON.stringify(table.slice(1)) === JSON.stringify([...C.RING].slice(1).map(v => [...v])));
ok('进场多久', src(logic, 'ChoiceDotRing.swift').includes(`enterTime = ${M.inT}`), M.inT + ' 秒');
ok('源码里没有本地判对错', product.every(([, s]) => !/isCorrect|isRight|\.ok\b|answerIndex|correct|QZVerdict\(\.right/.test(code(s))) && product.flatMap(([f, s]) => (code(s).match(/QZVerdict\(/g) || []).map(() => f)).join() === 'ChoiceDotDesk.swift', '唯一一处自造的回执是重排时把服务器判错过的再摆回去');
ok('界面不发请求、不震动、不放声音', all.every(([, s]) => !/URLSession|UIImpactFeedback|sensoryFeedback|CHHaptic|AVAudio/.test(s)));
ok('没有写死宠物名', all.every(([, s]) => !/阿蓬|豆芽|咕嘟|麻薯|绵绵/.test(s))); ok('颜色只从主题取', product.every(([, s]) => !/RGBA\(0x/.test(s)));
ok('纯逻辑只引 Foundation、SRCore、SRSkins', fs.readdirSync(logic).every(f => [...src(logic, f).matchAll(/^import (\w+)/gm)].every(m => ['Foundation', 'SRCore', 'SRSkins'].includes(m[1]))));

// ---------- 五种配色的对比度（SkinRows.swift 的数，两张底怎么取照 QZChoiceDotPage） ----------
const rows = src(path.join(run, 'StoryRunLogic/Sources/SRSkins'), 'SkinRows.swift'), lum = h => [16, 8, 0].map(s => (h >> s & 255) / 255).map(v => v <= .04045 ? v / 12.92 : ((v + .055) / 1.055) ** 2.4).reduce((a, v, i) => a + v * [.2126, .7152, .0722][i], 0), ratio = (a, b) => { const [x, y] = [lum(a), lum(b)].sort((p, q) => q - p); return (x + .05) / (y + .05); };
for (const look of ['stardust', 'survival']) { let worst = [99, '']; for (const p of ['standard', 'red', 'yellow', 'blue', 'white']) { const v = rows.slice(rows.indexOf(`case (.${look}, .${p})`)), num = k => parseInt(v.match(new RegExp(`${k}: 0x([0-9a-f]+)`))[1], 16), light = /isLight: (true|false)/.exec(v)[1] === 'true', g = num('ground'), i = num('ink'), hot = look === 'survival' ? num('accent') : i, dark = look === 'survival' && light ? i : g; for (const r of [ratio(hot, dark), ratio(i, g)]) if (r < worst[0]) worst = [r, p]; } ok(`${look} 五种配色，写成字的都看得清`, worst[0] >= 3, `最低 ${worst[0].toFixed(2)}:1（${worst[1]}）`); }

// ---------- 排版：ChoiceDotLayout.swift 照抄一份 ----------
const never = new Set('，。、：；！？」』）》”’…→·%,.;:!?)'), last = new Set('「『（《“‘('), m = (t, s) => [...t].reduce((a, c) => a + (c.charCodeAt(0) < 128 ? .55 : 1) * s, 0);
const wrap = (t, w, s) => { const out = []; let l = ''; for (const c of t.match(/[A-Za-z0-9.%+#&'\-:/]+|—+|…+|\s+|[^]/g)) { if (l && !never.has(c[0]) && m(l + c, s) > w) { const e = l.at(-1); if (last.has(e) && l.length > 1) { out.push(l.slice(0, -1)); l = e + c; } else { out.push(l); l = c; } } else l += c; } if (l) out.push(l); return out; };
const set = (t, w, z) => { const L = wrap(t, w, z).map(x => x.trim()), ws = L.map(x => m(x, z)); return { L, ws, z, w: Math.max(...ws), h: L.length * z * 1.26 }; };
const fit = (t, w, h, most, least) => { for (let z = most; ; z -= z <= least ? .5 : 1) { const b = set(t, w, z), tail = b.L.length > 1 && b.L.at(-1).replace(/[）」』。，？！]/g, '').length < 2 && z > Math.max(least, most * .72); if (b.h <= h && b.w <= w + z * .35 && !tail) return b; if (z <= least && ((b.h <= h && b.w <= w + z) || z <= 7)) return b; } };
const ringOf = (o, W, top, bottom) => { const k0 = table[Math.min(6, o.length)], N = o.length, up = N % 2 ? 1 : Math.cos(Math.PI / N), low = bottom + 30, k = Math.max(.4, Math.min(W / 390, (low - 14 - top - 120) / (k0[0] * (1 + up) + k0[1] * 2))), reach = k0[0] * k, r = k0[1] * k, c = low - reach - r; let L = o.map(t => fit(t, r * 1.46, r * 1.2, k0[2] * k, 9.5)); const most = Math.round(Math.min(...L.map(l => l.z)) * 1.35); L = L.map((l, i) => l.z > most ? fit(o[i], r * 1.46, r * 1.2, most, 9.5) : l); return { r, c, reach, L, at: o.map((_, i) => { const a = Math.PI / 2 + 2 * Math.PI / N * (i + .5); return [W / 2 + Math.cos(a) * reach, c + Math.sin(a) * reach]; }), head: c - reach * up - r - 14 }; };
const line = '这一句写得很长很长，长到要在很窄的手机上折成好几行，也一个字都不能被切掉，更不能压到旁边去', sets = { 最短: ['灯是谁关的？', ['守门人', '送信的孩子', '住在楼上的画家']], 最长: ['这道题的题目写到了允许的最长'.repeat(6).slice(0, 80), Array.from({ length: 6 }, (_, i) => (i + 1) + line.slice(0, 41))] };
for (const k in sets) for (const W of [375, 393, 402, 440]) { let why = '', small = 99, touch = 999; const [title, options] = sets[k], top = 112, bottom = 804, inner = W - 48;
  for (let N = 1; N <= options.length; N++) { const o = options.slice(0, N), g = ringOf(o, W, top, bottom), q = fit(title, inner, g.head - top, 84, 13), T0 = fit(title, inner, Math.min(110, (g.head - top) * .4), 22, 11), R = fit(line, inner - 16, g.head - top - T0.h - 18, 40, 11); small = Math.min(small, ...g.L.map(l => l.z)); touch = Math.min(touch, g.r * 2);
    const checks = { 题目压到圆: top + q.h <= g.head + 1, 回应压到圆: top + T0.h + 18 + R.h <= g.head + 1, 字少了: g.L.every((l, i) => l.L.join('') === o[i]) && q.L.join('') === title, 字出圆: g.L.every(l => Math.hypot(l.w, l.h) / 2 <= g.r * 1.03), 圆叠着: g.at.every((a, i) => g.at.every((b, j) => i >= j || Math.hypot(a[0] - b[0], a[1] - b[1]) >= g.r * 2 - 2)), 字出屏: g.L.every((l, i) => g.at[i][0] - l.w / 2 >= 0 && g.at[i][0] + l.w / 2 <= W), 圆出底: g.at.every(a => a[1] + g.r <= 844), 点按不够: g.r * 2 >= 44 }; for (const c in checks) if (!checks[c]) why += ` ${N} 个:${c}`; }
  for (const t of options) { const w = W - 26 - 100 - 24 - 18, one = fit(t, w, 58, 46, 32), f = one.L.length === 1 && one.w <= w ? one : fit(t, w, 132, 46, 11); if (f.h > 144) why += ' 留下来的那件装不下'; }
  ok(`${k} ${W} 宽，从 1 个圆到 ${options.length} 个圆，不出界、不重叠`, !why, `最小字号 ${small.toFixed(1)}，最小的圆 ${touch.toFixed(0)} 点${why}`); }
console.log(`\n${n - bad}/${n} 过`); process.exit(bad ? 1 : 0);
