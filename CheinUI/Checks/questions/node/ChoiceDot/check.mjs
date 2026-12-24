// 选择·圆形句号的考题：期望值直接跑原型 kinds/choice/play/7-dot.js、kit/play.js、kit/core.js 得到，不手抄。
//   node check.mjs --proto <chengyin 的 proto/dice-run 检出目录>            核对
//   node check.mjs --proto <目录> --write                                    重新生成 cases.json 并写进 XCTest
// 证明的是：考题 = 原型；XCTest 里的考题 = cases.json；layout.mjs（ChoiceDotLayout.swift 照抄的一份）= 原型，而且在四个宽度放得下；源码里没有本地判对错。
// 不证明 Swift 能编译、能跑，那要另跑 XCTest。
import fs from 'node:fs'; import path from 'node:path'; import vm from 'node:vm'; import { fileURLToPath } from 'node:url'; import { Layout, m, leastLabel, edge } from './layout.mjs';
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
  createImageData: (w, h) => ({ data: new Uint8ClampedArray(w * h * 4) }), putImageData: d => { log.image = d.data; }, measureText: t => ({ width: m(t, +(/([\d.]+)px/.exec(c.font) || [0, 10])[1]) }) }; return c; };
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
// 排版：标题、圆里的字、回应、海报、收尾，全让原型自己排（390 宽，题面从 112 起，圆压到 834）
const line = '这一句写得很长很长，长到要在很窄的手机上折成好几行，也一个字都不能被切掉，更不能压到旁边去', longest = ['这道题的题目写到了允许的最长'.repeat(6).slice(0, 80), Array.from({ length: 6 }, (_, i) => (i + 1) + line.slice(0, 41))];
const asks = [['两行', '哪一样，只有她认得？', ['带子里的那句话', '大狗的尾巴', '窗边的灯', '登记簿'], '这个谁都认得。'], ['短', '灯是谁关的？', ['守门人', '送信的孩子', '住在楼上的画家'], '他那天根本不在楼里。'], ['有括号', '信封上写的「她」，说的是（或者像是）谁？', ['守门人（老周，看了三十年门）', '「送信的孩子」', 'No.12 room·二楼'], '「别回头」是另一个人写的'], ['两项', '走吗？', ['留下来，等到天亮再说', '走'], '再等等。'], ['最长', ...longest, line + '。']];
const b4 = f => ({ lines: f.L.map(l => l[0]), widths: f.L.map(l => r4(l[1])), size: r4(f.z) }), survival = { k: '#e4e7e9', bg: '#0e1012', lt: false };
cases.layouts = asks.map(([name, title, options, reply]) => { const g = { S: JN.pack(survival, 'survival'), d: { q: title }, rot: {}, o: options.map((t, i) => ({ t, i, dead: false })), sx: 0, sy: 0 }, quiet = Object.assign(Object.create(M), { ground() {}, rise() {}, disc() {} }), rings = [];
  for (let n = options.length; n >= 1; n--) { g.o.forEach((q, i) => { q.dead = i >= n; }); M.ring(g); rings.push({ count: n, centerY: r4(g.C), r: r4(g.r), headBottom: r4(g.hy1), angles: g.o.slice(0, n).map(q => r4(q.a0)), labels: g.o.slice(0, n).map(q => b4(q.f)), title: b4(M.lay(g, '').q), ...(({ q, m, my, dot }) => ({ small: b4(q), note: b4(m), noteY: r4(my), dot: dot.map(r4) }))(M.lay(g, reply, 1)) }); }
  const ends = options.map(t => { g.pk = { t }; g.pq = g.pa = g.fe = null; quiet.poster(g, pad(), g.S, M.gr(g, 1), M.gr(g, 2), 9); quiet.outro(g, pad(), g.S, 9); return { title: b4(g.pq), answer: b4(g.pa), stopY: r4(g.sy), seal: b4(g.fe) }; });
  return { name, title, options, reply, rings, ends }; });
// 示范：什么时候开始、走到哪、整圈带多少
const beat = 'g.tz = g.idle % 5.2 > 3.4 && !x.rm ? (g.idle % 5.2 - 3.4) / 1.8 : 0', play = read('kit/play.js'); if (!play.includes(beat)) throw new Error('示范的节奏换了写法');
cases.demo = [0, 1, 3.39, 3.5, 4.3, 5.1, 5.3, 8.5, 9.5, 14].map(idle => { const g = { idle }; vm.runInNewContext(beat, { g, x: { rm: 0 } }); return [idle, r4(g.tz)]; });
// 颜色：五种配色的底、字先过 core.js 的 theme()，再问 gr()
{ const rows = fs.readFileSync(path.join(run, 'StoryRunLogic/Sources/SRSkins/SkinRows.swift'), 'utf8'), rgb = c => [...U.hx(U.mx(c, c, 0))].map(v => Math.round(v)); cases.pages = ['stardust', 'survival'].flatMap(look => ['standard', 'red', 'yellow', 'blue', 'white'].map(palette => { const v = rows.slice(rows.indexOf(`case (.${look}, .${palette})`)), h = k => '#' + v.match(new RegExp(`${k}: 0x([0-9a-f]+)`))[1], bg = h('ground'), ink = h('ink'), lt = U.lum(bg) > .5, S = JN.pack({ bg, lt, k: lt ? U.mx(ink, '#0c0a08', .55) : U.mx(ink, '#ffffff', .25) }, look), g = { S }, [a, b] = [0, 1].map(k => M.gr(g, k)); return { look, palette: palette === 'standard' ? 'default' : palette, first: [rgb(a.b), rgb(a.f)], second: [rgb(b.b), rgb(b.f)] }; })); }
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
ok('没有写死宠物名', all.every(([, s]) => !/阿蓬|豆芽|咕嘟|麻薯|绵绵/.test(s))); ok('颜色只从主题取；末世自己的七个写在 ChoiceDotPaint.swift，和 kit/play.js 一样', product.every(([f, s]) => f === 'ChoiceDotPaint.swift' || !/RGBA\(0x/.test(s)) && (src(logic, 'ChoiceDotPaint.swift').match(/RGBA\(0x[0-9A-F]+/g) || []).every(c => play.includes('#' + c.slice(7))));
ok('示范的节奏', src(logic, 'ChoiceDotRing.swift').includes('demoEvery = 5.2, demoAfter = 3.4')); ok('圆里放不下时照弦长排，下限和镜像一样', layoutSrc.includes(`leastLabel = ${leastLabel}.0`) && layoutSrc.includes(`edge = ${edge}`)); ok('圆里的字缩到 9.5 就停一停，不跳过去', layoutSrc.includes('z = max(least, z - 1)') && !/z -= z <= least/.test(layoutSrc));
ok('没做对就结束：照答错演，再停住', src(logic, 'ChoiceDotRing.swift').includes('v.outcome != .wrong, v.outcome != .ended') && src(logic, 'ChoiceDotRing.swift').includes('isLast ? .over : .play'));
ok('纯逻辑只引 Foundation、SRCore、SRSkins', fs.readdirSync(logic).every(f => [...src(logic, f).matchAll(/^import (\w+)/gm)].every(m => ['Foundation', 'SRCore', 'SRSkins'].includes(m[1]))));

// ---------- 五种配色的对比度 ----------
const lum = c => c.map(v => v / 255).map(v => v <= .04045 ? v / 12.92 : ((v + .055) / 1.055) ** 2.4).reduce((a, v, i) => a + v * [.2126, .7152, .0722][i], 0), ratio = ([a, b]) => { const [x, y] = [lum(a), lum(b)].sort((p, q) => q - p); return (x + .05) / (y + .05); };
for (const look of ['stardust', 'survival']) { const all = cases.pages.filter(p => p.look === look).flatMap(p => [[ratio(p.first), p.palette], [ratio(p.second), p.palette]]).sort((a, b) => a[0] - b[0]); ok(`${look} 五种配色，写成字的都看得清`, all[0][0] >= 3, `最低 ${all[0][0].toFixed(2)}:1（${all[0][1]}）`); }

// ---------- 排版 ----------
const near = (a, b) => Math.abs(a - b) < .01, same = (f, w) => f.L.join('|') === w.lines.join('|') && near(f.z, w.size) && f.ws.every((x, i) => near(x, w.widths[i]));
for (const c of cases.layouts) { const l = Layout(c.title, c.options, 390, 122, 804), off = [], held = []; const cmp = (what, f, w, room, least) => { if (same(f, w)) return; const deep = w.lines.length * w.size * 1.26 > room + .01, low = w.size < least; (deep || low ? held : off).push(what + (deep ? '（原型放不下，接着缩）' : low ? '（原型越过下限）' : ` ${f.z} ${f.L.join('/')} ≠ ${w.size} ${w.lines.join('/')}`)); };
  for (const w of c.rings) { const g = l.ring(Array.from({ length: w.count }, (_, i) => i)), h = l.head(g), t = l.head(g, c.reply, true); if (![[g.c, w.centerY], [g.r, w.r], [g.head, w.headBottom], ...g.angles.map((a, i) => [a, w.angles[i]])].every(([a, b]) => near(a, b))) off.push('圆的位置'); g.L.forEach((f, i) => cmp(`${w.count} 个圆第 ${i + 1} 个`, f, w.labels[i], g.r * 1.2, leastLabel)); cmp(`${w.count} 个圆的题目`, h.q, w.title, g.head - 112, 16); cmp(`${w.count} 个圆的小题目`, t.q, w.small, Math.min(110, (g.head - 112) * .4), 13); const over = w.dot[0] + w.dot[2] > 386; if (over) held.push('句号顶出屏幕，字小一点'); else cmp(`${w.count} 个圆的回应`, t.m, w.note, g.head - w.noteY, 13); if (!over && same(t.m, w.note) && !t.dot.every((v, i) => near(v, w.dot[i]))) off.push('回应的句号'); }
  c.ends.forEach((w, i) => { const p = l.poster(i); cmp('海报题目', p.q, w.title, 78, 13); cmp('海报答案', p.a, w.answer, 500 - 0, 24); if (same(p.a, w.answer) && same(p.q, w.title) && !near(p.stop[1], w.stopY)) off.push('海报的句号'); cmp('收尾', l.seal(i).f, w.seal, 132, 14); });
  ok(`照抄的排版 = 原型：${c.name}`, !off.length, [...new Set(off.concat(held))].join('；') || `${c.rings.length} 种圈、${c.ends.length} 种海报和收尾都一样`); }
for (const c of cases.layouts) for (const [W, high, safeTop, safeBottom] of [[375, 667, 20, 0], [375, 812, 50, 34], [390, 844, 47, 34], [393, 852, 59, 34], [402, 874, 62, 34], [440, 956, 62, 34]]) { const bottom = high - Math.max(20, safeBottom + 10), l = Layout(c.title, c.options, W, safeTop + 75, bottom), why = new Set(), right = 24 + l.inner + .01, plain = s => s.replace(/\s/g, ''); let small = 99, title = 99;
  const text = (f, x0 = 24) => f.L.every((s, i) => x0 - ('「『（《【'.includes(s[0]) ? .5 : '“‘'.includes(s[0]) ? .1 : 0) * f.z + f.ws[i] <= right + (('」』）'.includes(s.at(-1))) ? f.z * .5 : 0)), full = (f, t) => plain(f.L.join('')) === plain(t);
  for (let N = 1; N <= c.options.length; N++) { const g = l.ring(Array.from({ length: N }, (_, i) => i)), h = l.head(g), t = l.head(g, c.reply, true); small = Math.min(small, ...g.L.map(f => f.z)); title = Math.min(title, h.q.z);
    const checks = { 题目出右边: text(h.q), 回应出右边: text(t.m), 句号出屏: t.dot[0] + t.dot[2] <= W, 题目压到圆: h.q.y + h.q.h <= g.head + .01, 回应压到圆: t.m.y + t.m.h <= g.head + .01, 字少了: full(h.q, c.title) && full(t.q, c.title) && g.L.every((f, i) => full(f, c.options[i])), 字出圆: g.L.every(f => Math.hypot(f.w, f.h) / 2 <= g.r * 1.03 || f.ws.every((x, i) => Math.hypot(x / 2, Math.max(Math.abs(i - f.L.length / 2), Math.abs(i + 1 - f.L.length / 2)) * f.z * 1.26) <= g.r * edge + .01)), 圆里字小: g.L.every(f => f.z >= leastLabel), 圆叠着: g.at.every((a, i) => g.at.every((b, j) => i >= j || Math.hypot(a[0] - b[0], a[1] - b[1]) >= g.r * 2 - 2)), 圆出屏: g.at.every(a => a[0] - g.r >= -14 * W / 390 && a[0] + g.r <= W + 14 * W / 390 && a[1] + g.r <= high), 圆里的字出屏: g.L.every((f, i) => g.at[i][0] - f.w / 2 >= 0 && g.at[i][0] + f.w / 2 <= W), 点按不够: g.r * 2 >= 44 }; for (const k in checks) if (!checks[k]) why.add(`${N} 个圆：${k}`); }
  c.options.forEach((t, i) => { const p = l.poster(i), e = l.seal(i); if (!text(p.a)) why.add('海报出右边'); if (p.a.y + p.a.h > bottom) why.add('海报出底'); if (!full(p.a, t) || !full(e.f, t)) why.add('收尾字少了'); if (24 + e.f.w > e.x - e.r + e.f.z) why.add('收尾压到句号'); if (e.f.h > 144) why.add('留下来的那件装不下'); });
  ok(`${c.name} ${W}×${high}：不出界、不重叠`, !why.size, `题目最小 ${title.toFixed(1)}，圆里最小 ${small.toFixed(1)}${why.size ? ' ' + [...why].join('、') : ''}`); }
// 放得下的一个数都不变：原型圆里的字够 11 号的，断行、字宽、圆的位置都要和原型一样；只有小过 11 号的才换排法。
{ let kept = 0, moved = 0; for (const c of cases.layouts) { const l = Layout(c.title, c.options, 390, 122, 804); for (const w of c.rings) { const g = l.ring(Array.from({ length: w.count }, (_, i) => i)); g.L.forEach((f, i) => { if (Math.min(...w.labels.map(b => b.size)) >= leastLabel) { if (same(f, w.labels[i])) kept++; else kept = NaN; } else moved++; }); } } ok('原型够 11 号的圆，一个数都没变', kept > 0, `${kept} 个照旧，${moved} 个换了排法`); }
console.log(`\n${n - bad}/${n} 过`); process.exit(bad ? 1 : 0);
