// 震动表、掉心得星，node 版。画法和 Feel/Logic/SRFeelScene.swift 一行对一行；震动的毫秒直接从 SRFeelTable.swift 里读，不另抄一份。它验的是规则，不等于 Swift 测试通过。
// 用法：node CheinUI/Checks/dice/node/Feel.mjs
//      node …/Feel.mjs --export <proto/run/src>   在浏览器里跑 feel.js，记下每一笔画在哪；震动从网页源码里逐处抄
import fs from 'node:fs'; import assert from 'node:assert/strict'; import {fileURLToPath} from 'node:url'; import {createRequire} from 'node:module';
const here = q => fileURLToPath(new URL(q, import.meta.url)), file = here('../vectors/Feel.json'), LOOKS = ['stardust', 'paper', 'survival', 'cyber'], TIMES = [0, .05, .13, .15, .2, .3, .39, .45, .55, .66, .8, .95];

if (process.argv[2] === '--export') {
  const {chromium} = createRequire(import.meta.url)('playwright'), dir = process.argv[3], vibrate = [];
  for (const f of ['dice', 'open', 'run', 'echo', 'stage', 'win', 'ball', 'feel']) fs.readFileSync(`${dir}/${f}.js`, 'utf8').split('\n').forEach((l, i) => { let at = 0; while ((at = l.indexOf('vibrate(', at)) >= 0) { let d = 0, e = at + 7; do { if (l[e] === '(') d++; if (l[e] === ')') d--; e++; } while (d); vibrate.push({at: `${f}.js:${i + 1}`, code: l.slice(at + 8, e - 1)}); at = e; } });
  const b = await chromium.launch(), page = await b.newPage(), got = await page.evaluate(({src, LOOKS, TIMES}) => {
    const h = t => document.createElement(t), clamp = (v, a, b) => Math.min(b, Math.max(a, v)), JN = {onwin: null}, env = {h, clamp, ph: () => ({dataset: {}}), JN, statAdd: () => 0, ST: () => ({}), DICE: {still: () => false}, SFX: {}, vibrate: () => {}, HEAL: {}, SCR: null, STAT_IC: {}};
    const FEEL = new Function(...Object.keys(env), src + ';return FEEL;')(...Object.values(env)), round = v => typeof v === 'number' ? Math.round(v * 1e4) / 1e4 : v;
    // 一块只记账的画布。
    const pen = () => { let m = new DOMMatrix(), st = [], p = [], clip = 0; const out = [], s = {globalAlpha: 1, fillStyle: '', strokeStyle: '', lineWidth: 1, shadowBlur: 0}, pt = (x, y) => { const q = m.transformPoint({x, y}); return [round(q.x), round(q.y)]; };
      const c = new Proxy(s, {get: (t, k) => k in api ? api[k] : t[k], set: (t, k, v) => { t[k] = v; return true; }}), note = (op, o) => out.push({op, a: round(s.globalAlpha), ...o});
      const api = {translate: (x, y) => { m = m.translate(x, y); }, rotate: r => { m = m.rotate(r * 180 / Math.PI); }, scale: (x, y) => { m = m.scale(x, y); }, save: () => st.push([m, {...s}, clip]), restore: () => { const q = st.pop(); m = q[0]; Object.assign(s, q[1]); clip = q[2]; }, beginPath: () => { p = []; }, moveTo: (x, y) => p.push(pt(x, y)), lineTo: (x, y) => p.push(pt(x, y)), closePath: () => {}, clip: () => { clip = 1; }, arc: (x, y, r) => { p = [[...pt(x, y), round(r)]]; },
        fill: path => path ? note('shape', {c: s.fillStyle, m: [m.a, m.b, m.c, m.d, m.e, m.f].map(round)}) : note('dot', {c: s.fillStyle, p: p[0]}), stroke: () => note('line', {c: s.strokeStyle, w: round(s.lineWidth), g: s.shadowBlur, p: [p[0], p[p.length >> 1], p[p.length - 1]], n: p.length}), fillRect: (x, y, w) => note('rect', {c: s.fillStyle, p: [...pt(x, y), w]})};
      return [c, out]; };
    const shapes = {}, mats = []; for (const k of ['hp', 'luck', 'sta']) { const S = FEEL.shape(k); S.fill.length = 12; shapes[k] = {line: S.line.map(q => q.map(round)), fill: S.fill.map(q => Object.fromEntries(Object.entries(q).map(([a, v]) => [a, v])))}; }
    for (const look of LOOKS) for (const k of ['hp', 'luck']) for (const t of TIMES) { const [c, out] = pen(); FEEL.MAT[look](c, k, t, 230, 142, 5, 'TINT', 'INK'); mats.push({look, k, t, out}); }
    return {shapes, mats}; }, {src: fs.readFileSync(dir + '/feel.js', 'utf8'), LOOKS, TIMES});
  await b.close(); fs.writeFileSync(file, '{"from": "feel.js MAT + vibrate()", "vibrate": [\n' + vibrate.map(v => JSON.stringify(v)).join(',\n') + '\n],\n"shapes": ' + JSON.stringify(got.shapes) + ',\n"mats": [\n' + got.mats.map(m => JSON.stringify(m)).join(',\n') + '\n]}\n'); console.log('导出', vibrate.length, '处震动', got.mats.length, '个时刻'); process.exit(0);
}

const V = JSON.parse(fs.readFileSync(file, 'utf8')), swift = fs.readFileSync(here('../../../Sources/L22StoryRun/Feel/Logic/SRFeelTable.swift'), 'utf8');
/* ---------- 震动：网页每一处都要在表里，毫秒一样 ---------- */
const MS = Object.fromEntries([...swift.matchAll(/case \.(\w+): \[([\d, ]+)\]/g)].map(m => [m[1], m[2].split(',').map(Number)]));
const WHERE = {'dice.js:60': ['button'], 'dice.js:111': ['sitDown'], 'dice.js:115': ['arriveEnd', 'arrive'], 'dice.js:122': ['grab'], 'dice.js:124': ['shake'], 'dice.js:140': ['settleTwenty', 'settle'], 'dice.js:147': ['bonusLeap', 'bonusIn'], 'dice.js:173': ['luckBurn'],
  'open.js:25': ['clueKeep'], 'open.js:36': ['clueGive'], 'open.js:43': ['clueBack'], 'open.js:48': ['share'], 'open.js:57': ['barStep'], 'open.js:67': ['barDrip'], 'run.js:55': ['sideOpen'], 'run.js:65': ['sideDone'], 'echo.js:81': ['echoTurn'], 'stage.js:109': ['stageLand'],
  'win.js:190': ['reducedWin', 'reducedLose'], 'win.js:204': ['startle'], 'win.js:208': ['petPoke'], 'win.js:217': ['giveWarm'], 'win.js:219': ['flip'], 'win.js:233': ['pull'], 'win.js:234': ['pulled'], 'win.js:237': ['stepLast', 'step'], 'win.js:238': ['snuff'], 'win.js:241': ['winLucky', 'winTwenty', 'winEdge', 'winPlain'], 'win.js:247': ['secondLucky'], 'win.js:248': ['secondTwenty'], 'win.js:252': ['lose'],
  'ball.js:40': ['healKick'], 'ball.js:42': ['healHit', 'healFull'], 'ball.js:44': ['healLand'], 'ball.js:49': ['healWall'], 'ball.js:72': ['healTap'], 'feel.js:34': ['heartHit'], 'feel.js:39': ['heartBreak'], 'feel.js:43': ['gain']};
const used = new Set(), table = []; for (const v of V.vibrate) { const names = WHERE[v.at]; assert.ok(names, v.at + ' 没有对上名字');
  // 源码里写着的几种：方括号是一串，单个数是一下。条件里的数（n === 20、< 2）不算。
  const code = v.code.replace(/[!=]==? *'?\w+'?|< *\w+/g, ''), list = [...code.matchAll(/\[([\d, ]+)\]|(?<![\w.])(\d+)(?![\w.])/g)].map(m => (m[1] || m[2]).split(',').map(Number)); assert.equal(list.length, names.length, v.at + ' ' + v.code);
  names.forEach((n, i) => { assert.deepEqual(MS[n], list[i], `${v.at} ${n}`); used.add(n); table.push([v.at, n, list[i].join('-')]); }); }
// 骰子碎开那一下是新加的（open.js 的 smash：vibrate(24)），标准答案下回能开浏览器时一起重导
assert.deepEqual(MS.dieBreak, [24]); used.add('dieBreak'); assert.deepEqual([...used].sort(), Object.keys(MS).sort()); assert.equal(Object.keys(WHERE).length, V.vibrate.length);
const pulses = ms => ms.filter((_, i) => i % 2 === 0).length; assert.equal(pulses(MS.winEdge), 2); assert.equal(pulses(MS.settleTwenty), 3); if (process.argv[2] === '--table') table.forEach(r => console.log(r.join(' | '), '|', pulses(r[2].split('-')), '下'));
console.log(`震动对上：网页 ${V.vibrate.length} 处，${used.size} 种`);

const clamp = (v, a, b) => Math.min(b, Math.max(a, v)), out3 = t => 1 - (1 - t) ** 3, io = t => t < .5 ? 2 * t * t : 1 - (-2 * t + 2) ** 2 / 2, MID = {hp: 13.4, luck: 11.6, sta: 12};
/* ---------- SRFeelScene.material ---------- */
function material(look, S, k, t0, ox, oy) { const t = clamp(t0, 0, 1), s = 5, place = q => [ox + q[0] * s, oy + q[1] * s], out = [];
  if (look === 'stardust') { const held = t < .14, u = clamp((t - .14) / .86, 0, 1), e = out3(u); for (const g of S.fill) { const n = held ? 1 - .45 * io(t / .14) : .55 + e * .2, a = g.a + e * 1.4; out.push({op: 'dot', a: (1 - u * u) * (.65 + .35 * Math.sin(g.w + t * 22)), c: g.r > 1.7 ? 'INK' : 'TINT', p: [ox + g.x * s * n + Math.cos(a) * g.v * e, oy + g.y * s * n + Math.sin(a) * g.v * e * .9 + 60 * u * u, g.r * (held ? 1.35 : 1.25 - .6 * u)]}); } }
  if (look === 'paper') { const u = clamp((t - .16) / .84, 0, 1), gap = Math.min(1, t / .16); for (const d of [-1, 1]) { const x = ox + d * (4.5 * gap + 74 * u) + Math.sin(u * 6 + d) * 22 * u, y = oy + 560 * u * u + (d > 0 ? 70 * u : 0), f = Math.cos(u * (d > 0 ? 6 : 4.8)), wide = (f < 0 ? -1 : 1) * Math.max(.12, Math.abs(f)), r = d * (.1 * gap + .9 * u), c = Math.cos(r), n = Math.sin(r);
    out.push({op: 'shape', a: 1, c: f < 0 ? '#a8322a' : 'TINT', at: q => { const px = q[0] * s * wide, py = q[1] * s; return [x + px * c - py * n, y + px * n + py * c]; }}); } }
  if (look === 'survival') { const u = io(Math.min(1, t / .5)), flat = clamp((t - .5) / .22, 0, 1), last = S.line.length - 1, beat = v => { const q = (v - .5) * 14; return Math.abs(q) > 1.6 ? 0 : (q < -.5 ? -.25 * (q + 1.6) : q < .2 ? 1.7 * (q + .5) - .28 : 1 - 1.4 * (q - .2)) * -46; }, line = S.line.map((q, i) => { const v = i / last, p = place(q); return [p[0] * (1 - u) + 390 * v * u, p[1] * (1 - u) + (oy + beat(v) * (1 - flat)) * u]; });
    out.push({op: 'line', a: 1 - clamp((t - .8) / .2, 0, 1), c: 'TINT', w: 4 - 1.6 * u, p: [line[0], line[line.length >> 1], line[last]]}); if (u < .3) out.push({op: 'shape', a: 1 - u / .3, c: 'TINT', at: place}); }
  if (look === 'cyber') { const F = [1, .15, 1, 1, .08, .7, .1, 1, 0], on = t < .4 ? F[Math.min(8, Math.floor(t / .4 * 9))] : 0, u = clamp((t - .4) / .6, 0, 1); [[0, 41], [40, 82], [81, 120]].forEach((g, j) => { const m = S.line[Math.round((g[0] + g[1]) / 2)], d = j - 1, r = (d || .6) * 2.6 * u, c = Math.cos(r), n = Math.sin(r), x0 = ox + m[0] * s + d * 46 * u, y0 = oy + m[1] * s + 640 * u * u - (1 - Math.abs(d)) * 34 * u, line = S.line.slice(g[0], g[1] + 1).map(q => { const x = (q[0] - m[0]) * s, y = (q[1] - m[1]) * s; return [x0 + x * c - y * n, y0 + x * n + y * c]; }), p = [line[0], line[line.length >> 1], line[line.length - 1]];
    out.push({op: 'line', a: 1 - clamp((u - .75) / .25, 0, 1), c: '#6f7480', w: 6, p}); if (on > 0) { out.push({op: 'line', a: on, c: 'TINT', w: 6, g: 26, p}); out.push({op: 'line', a: on, c: '#fff', w: 2.2, p}); } });
    if (u > 0 && u < .5) for (let i = 0; i < 16; i++) { const a = i * 2.4, v = 60 + i * 11 % 90; out.push({op: 'rect', a: 1 - u * 2, c: i % 3 ? '#ffd27a' : '#fff', p: [ox + Math.cos(a) * v * u * 2, oy + Math.sin(a) * v * u * 2 + 260 * u * u, 2.4]}); } }
  return out; }
let marks = 0; for (const c of V.mats) { const S = V.shapes[c.k], got = material(c.look, S, c.k, c.t, 230, 142), name = `${c.look} ${c.k} t=${c.t}`; assert.equal(got.length, c.out.length, name);
  c.out.forEach((w, i) => { const g = got[i]; marks++; assert.equal(g.op, w.op, name); assert.equal(g.c, w.c, name); assert.ok(Math.abs(g.a - w.a) < 1e-3, `${name} 浓淡 ${g.a} ${w.a}`); if (w.w) assert.ok(Math.abs(g.w - w.w) < 1e-3); if (g.g) assert.equal(g.g, w.g);
    const near = (a, b) => a.forEach((x, j) => assert.ok(Math.abs(x - b[j]) < .02, `${name} ${g.op} ${a} ${b}`));
    if (w.op === 'shape') { const [a, b, cc, d, e, f] = w.m; for (const q of S.line.filter((_, j) => j % 20 === 0)) { const x = q[0] + 12, y = q[1] + MID[c.k]; near(g.at(q), [a * x + cc * y + e, b * x + d * y + f]); } } else if (w.op === 'line') w.p.forEach((q, j) => near(g.p[j], q)); else near(g.p, w.p); }); }
console.log(`掉心得星对上：${V.mats.length} 个时刻 ${marks} 笔`);
const src = fs.readFileSync(here('../../../Sources/L22StoryRun/Feel/Logic/SRFeelScene.swift'), 'utf8'); for (const q of ['wait = 0.33, fly = 0.26, land = 0.28, nova = 0.9', 'case .stardust: 1.15; case .paper, .survival: 1.5; case .cyber: 1.4', 'hold = 0.9', 'hold = 1.5', 'made = Self.breaking(look) * 0.62']) assert.ok(src.includes(q), q);
console.log('时长和网页一样：等 330、飞 260、碎 1150/1500/1500/1400、拼 ×0.62、落 280、留 900/1500 毫秒');
