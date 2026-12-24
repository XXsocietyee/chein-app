// 晃手机算不算一掷、松手算不算放回去、「认了 / 再掷」那一排多大，node 版：和 Dice/Duel/Logic/SRDuelShakeRule.swift、Dice/Die/Logic/SRDieHand.swift、
// SRDieMotion.slosh、SRDuelStage.swift 的 SRDuelAskType 一行对一行，数从 Swift 源码里读。它验的是规则，不等于 Swift 测试通过。
// 用法：node CheinUI/Checks/dice/node/DuelShake.mjs
//   node …/DuelShake.mjs --export <原型 proto/run/src>   把网页 dice.js 的 hear、fire、g.up 原样拿出来跑，灯直接跑 die.js，记成 vectors/DuelShake.json
import fs from 'node:fs'; import assert from 'node:assert/strict'; import {fileURLToPath} from 'node:url'; import {createRequire} from 'node:module';
const VEC = fileURLToPath(new URL('../vectors/DuelShake.json', import.meta.url)), SRC = fileURLToPath(new URL('../../../Sources/L22StoryRun/Dice/', import.meta.url)), read = f => fs.readFileSync(SRC + f, 'utf8');
const clamp = (v, a, b) => Math.min(b, Math.max(a, v)), r6 = v => Math.round(v * 1e6) / 1e6, HZ = 60, G = 9.81;

/* ---------- 几段晃动：每秒 60 次，单位是 g，正负照系统报的 ---------- */
const pulse = (at, long, [x, y, z], size) => t => { const u = (t - at) / long; return u <= 0 || u >= 1 ? [0, 0, 0] : [x, y, z].map(v => v * size * Math.sin(u * Math.PI)); };
const wave = (at, long, hz, [x, y, z], size) => t => { if (t < at || t > at + long) return [0, 0, 0]; const k = size(t - at) * Math.sin((t - at) * hz * 2 * Math.PI); return [x * k, y * k, z * k]; };
const noise = size => { let s = 7; const r = () => { s = (s * 16807) % 2147483647; return s / 2147483647 - .5; }; return () => [r() * size, r() * size, r() * size]; };
const add = (...f) => t => f.reduce((a, q) => q(t).map((v, i) => v + a[i]), [0, 0, 0]), flick = (at, v) => t => Math.abs(t - at) < .004 ? v : [0, 0, 0], always = () => true;
const WAVES = [
  ['轻晃，不到掷的力气', 1, wave(.1, .8, 3, [.8, .6, 0], () => .9), always], ['手抖、走路的噪声', 2, noise(.5), always], ['一下猛的，往右上', .6, pulse(.1, .1, [-.8, -.6, 0], 3), always], ['一下猛的，往左', .6, pulse(.1, .1, [1, 0, 0], 2.2), always], ['一下猛的，往下', .6, pulse(.1, .1, [0, 1, 0], 2.6), always], ['用尽力气', .6, pulse(.1, .12, [-.5, -.8, .3], 7), always],
  ['来回甩，回来那下更重', .6, wave(.1, .2, 10, [-.9, -.4, .1], t => t < .05 ? 1.6 : 4), always], ['同方向越来越重，取最重的', .6, add(pulse(.1, .03, [-1, 0, 0], 1.6), pulse(.12, .05, [-.7, -.7, 0], 3)), always], ['连着两下，隔得近，只算一下', 1.4, add(pulse(.1, .1, [-1, 0, 0], 3), pulse(.5, .1, [1, 0, 0], 3)), always], ['连着两下，隔得远，算两下', 1.8, add(pulse(.1, .1, [-1, 0, 0], 3), pulse(1.1, .1, [1, 0, 0], 3)), always],
  ['正拎着时晃', .6, pulse(.1, .1, [-1, 0, 0], 3), () => false], ['刚晃就把骰子拎起来了', .6, pulse(.1, .1, [-1, 0, 0], 3), t => t < .14], ['晃到一半才轮到你', .8, wave(.05, .5, 4, [-1, 0, 0], () => 3), t => t > .22], ['只是磕了一下屏幕', .6, pulse(.1, .05, [0, 0, 1], 2), always],
  ['刚好不到门槛', .4, flick(.1, [-11.99 / G, 0, 0]), always], ['刚好过门槛', .4, flick(.1, [-12.01 / G, 0, 0]), always], ['刚好不到灯晃的门槛', .2, flick(.1, [0, 1.199 / G, 0]), always], ['刚好过灯晃的门槛', .2, flick(.1, [0, 1.201 / G, 0]), always],
  ...Array.from({length: 8}, (_, i) => ['朝第 ' + i + ' 个方向', .4, pulse(.1, .1, [Math.cos(i * Math.PI / 4), Math.sin(i * Math.PI / 4), .2], 2.4), always])];
/* 松手：按了几毫秒、离按下的地方几点、最后那一段多快（点/毫秒），每样取边界两侧 */
const UPS = []; for (const ms of [40, 319, 321, 900]) for (const far of [0, 69.9, 70.1, 200]) for (const speed of [0, .119, .121, 1.5]) UPS.push([ms, far, speed]);
const SHOVES = [[.3, 0], [0, -.4], [1.6, 1.1], [-4, 3]];

if (process.argv[2] === '--export') {
  const dir = process.argv[3], dice = fs.readFileSync(dir + '/dice.js', 'utf8'), cut = (a, b) => { const i = dice.indexOf(a), j = dice.indexOf(b, i); assert(i >= 0 && j > i, a); return dice.slice(i, j); };
  const src = cut('const fire = (x, y, m) =>', 'const listen = () =>'), up = cut('g.up = p => {', 'const lay = () =>');
  const waves = WAVES.map(([name, long, f, open]) => { let now = 0, Q = [], toss = [], slosh = [], held = false, st = 'wait'; const cur = {get st() { return st; }, busy: () => held, slosh: (x, y) => slosh.push([r6(now), r6(x), r6(y)]), shake: v => { if (!held) { toss.push([r6(now), r6(v[0]), r6(v[1])]); st = 'roll'; } }};
    const hear = new Function('cur', 'clamp', 'performance', 'setTimeout', 'let ios = true, g = [0, 0, 0], best = null, quiet = 0; ' + src + '; return hear;')(cur, clamp, {now: () => now * 1000 + 1e4}, (fn, ms) => Q.push([now + ms / 1000, fn])), rows = [];
    for (let k = 0; k <= long * HZ; k++) { const t = k / HZ, v = f(t).map(r6); while (Q.length && Q[0][0] <= t + 1e-9) { const q = Q.shift(); now = q[0]; q[1](); } now = t; held = !open(t); rows.push([...v, held ? 0 : 1]); hear({acceleration: {x: v[0] * G, y: v[1] * G, z: v[2] * G}}); st = 'wait'; /* 掷出去那一格不听，下一格就当又轮到你，才量得出歇的那 0.7 秒 */ } return {name, rows, toss, slosh}; });
  const ups = UPS.map(([ms, far, speed]) => { let did = ''; const end = 5000, p = {x: 100 + far, y: 300}, held = {l: {x: 100, y: 300}, t: end - ms, h: [[p.x - speed * 100, 300, end - 100], [p.x, 300, end]]};
    const g = {}; new Function('g', 'held', 'now', 'SHAKE', 'lay', 'cast', up)(g, held, () => end, {ask: false}, () => { did = 'back'; }, () => { did = 'throw'; }); g.up(p); return [ms, far, speed, did]; });
  // 灯：骰子站着不动，晃它一下，看灯怎么荡
  const T3 = createRequire(import.meta.url)(dir + '/../site/lib/three.min.js'), pen = new Proxy({}, {get: (t, k) => k === 'getImageData' ? (x, y, w, h) => ({data: new Uint8ClampedArray(w * h * 4)}) : k === 'measureText' ? () => ({width: 50}) : k === 'canvas' ? {} : () => {}, set: () => true}), skin = {kind: 0, dk: .8, base: '#e6e9ef', ink: '#fff', edge: '#fff', glow: '#cfe0ff', ok: '#3dff86', no: '#ff4a3d', crit: '#ffc233', luck: ['#b98a7c', '#d28d6c', '#ea9358', '#ff9c4a', '#ffd257'], gold: '#ffd257', lglow: '#ffd766'};
  const env = {clamp, DSKIN: {look: () => skin}, document: {createElement: () => ({getContext: () => pen})}, requestAnimationFrame: () => 0, cancelAnimationFrame() {}, window: {}}, DIE = new Function(...Object.keys(env), fs.readFileSync(dir + '/die.js', 'utf8') + ';return DIE;')(...Object.values(env));
  const lamps = SHOVES.map(([x, y]) => { const sc = new T3.Object3D(), X = {T3, ct: [0, 0], yaw: () => 0, V: (a, b, c) => new T3.Vector3(a, b, c), sc, add: m => sc.add(m), del: m => sc.remove(m), G: {t: 0, sh: '#000000'}, still: () => false, f: () => 603, hz: () => 249.4, W: () => 390, Y: r => 200 + 494 * r, ahead: (d, q) => [q, -d], proj: () => ({x: 0, y: 0}), spawn() { X.toy = {m: new T3.Object3D(), sh: {}}; }}, K = DIE.make(X, {D: 14, hidden: true}), rows = [], at = () => { const v = K.body.U.lp.value.clone().applyQuaternion(K.body.m.quaternion); return [v.x, v.y, v.z].map(r6); };
    for (let k = 0; k < 120; k++) K.step(1 / 120); const from = at(); K.slosh(x, y); for (let k = 1; k <= 96; k++) { K.step(1 / 120); if (k % 4 === 0) rows.push(at()); } return {x, y, from, rows}; });
  const ask = JSON.parse(fs.readFileSync(VEC, 'utf8')).ask;   // 浏览器里量的，不从算式来，重新导出时原样留着
  fs.writeFileSync(VEC, '{"from": "dice.js SHAKE 的 hear、fire 和 g.up 原样取出来跑；灯是 die.js make() 里那盏。rows：系统读数 x y z（g）和这时听不听；toss：第几秒、横、竖（点/毫秒）；up：按了几毫秒、多远、多快、算什么", "waves": [\n' + waves.map(v => JSON.stringify(v)).join(',\n') + '\n], "up": ' + JSON.stringify(ups) + ', "lamps": [\n' + lamps.map(v => JSON.stringify(v)).join(',\n') + '\n],\n"ask": [\n' + ask.map(v => JSON.stringify(v)).join(',\n') + '\n]}\n');
  console.log('导出', waves.length, '段晃动', ups.length, '种松手', lamps.length, '下灯'); process.exit(0);
}

/* ---------- 数从 Swift 源码里读：那边改了一个，这边就红 ---------- */
const rule = read('Duel/Logic/SRDuelShakeRule.swift'), hand = read('Die/Logic/SRDieHand.swift'), motion = read('Die/Logic/SRDieMotion.swift'), body = read('Die/Logic/SRDieBody.swift'), stage = read('Duel/SRDuelStage.swift'), director = read('Duel/SRDuelDirector.swift');
const has = (s, t) => assert(s.includes(t), '源码里没有：' + t), num = (s, name) => { const m = s.match(new RegExp('\\b' + name + ' = (-?[\\d.]+)')); assert(m, '找不到 ' + name); return +m[1]; };
const K = Object.fromEntries(['sway', 'gate', 'gather', 'rest', 'lean'].map(k => [k, num(rule, k)])), H = Object.fromEntries(['still', 'near', 'long'].map(k => [k, num(hand, k)]));
/* ---------- SRDuelShakeRule。bad 是故意改坏哪一条 ---------- */
const push = (x, y, z, bad) => { has(rule, '(-x * 9.81, -y * 9.81, -z * 9.81)'); const s = bad === '方向没反过来' ? G : -G; return [x * s, y * s, z * s]; };
const tossOf = (x, y, force) => { const flat = Math.hypot(x, y), l = flat > 0 ? flat : 1, power = Math.min(1, Math.max(.12, (force - 10) / 24)); return [x / l * (.35 + 1.35 * power) * Math.min(1, Math.abs(x) / l + .15), -(.75 + 1.75 * power)]; };
class Rule { constructor(bad) { this.bad = bad; this.best = null; this.quiet = -Infinity; }
  hear(v, now, listening) { if (!listening && this.bad !== '拎着也听') { this.best = null; return {}; }
    if (this.best && now >= this.best[3] + K.gather - 1e-9) { const b = this.best; this.best = null; this.quiet = this.bad === '掷完不歇' ? -Infinity : b[3] + K.gather + K.rest; return {toss: tossOf(b[0], b[1], b[2])}; }
    const force = Math.hypot(...v), out = {slosh: force > K.sway ? [-v[0] * K.lean, -v[1] * K.lean] : null}; if (now < this.quiet) return out;
    if (this.best) { const b = this.best; if (force > b[2] && (v[0] * b[0] + v[1] * b[1] > 0 || this.bad === '往回甩的也算')) this.best = [v[0], v[1], force, b[3]]; } else if (force > (this.bad === '门槛低了' ? 8 : K.gate)) this.best = [v[0], v[1], force, now];
    return out; } }
const near = (a, b, e, m) => assert(Math.abs(a - b) <= e, `${m}：${a} ≠ ${b}`), web = JSON.parse(fs.readFileSync(VEC, 'utf8'));
const replay = (w, bad) => { const r = new Rule(bad), toss = [], slosh = []; w.rows.forEach(([x, y, z, open], k) => { const t = k / HZ, h = r.hear(push(x, y, z, bad), t, !!open); if (h.slosh) slosh.push([t, ...h.slosh]); if (h.toss) toss.push([t, ...h.toss]); }); return {toss, slosh}; };
const matches = (w, bad) => { const m = replay(w, bad); assert.equal(m.toss.length, w.toss.length, `${w.name} 掷了几次`); m.toss.forEach((q, i) => { const p = w.toss[i]; assert(q[0] >= p[0] - 1e-5 && q[0] < p[0] + 1 / HZ, `${w.name} 早晚 ${q[0]} ${p[0]}`); near(q[1], p[1], 2e-5, w.name + ' 横'); near(q[2], p[2], 2e-5, w.name + ' 竖'); }); assert.equal(m.slosh.length, w.slosh.length, `${w.name} 灯晃了几下`); m.slosh.forEach((q, i) => q.forEach((v, j) => near(v, w.slosh[i][j], 2e-5, w.name + ' 灯'))); };
const putsBack = (speed, far, held, bad) => speed < H.still && far < (bad === '拎远了也放回' ? 1e9 : H.near) && (held > H.long || bad === '点一下也放回');
const upMatches = bad => { for (const [ms, far, speed, did] of web.up) assert.equal(putsBack(speed, far, ms / 1000, bad) ? 'back' : 'throw', did, `${ms} 毫秒 ${far} 点 ${speed}`); };

let checks = 0; const test = (name, fn) => { fn(); checks++; console.log('过', name); };
test(`晃：${web.waves.length} 段，掷没掷、方向、力气、灯晃多少，和网页一样`, () => { for (const w of web.waves) matches(w); const n = s => web.waves.find(w => w.name.startsWith(s)).toss.length; assert.deepEqual(['轻晃', '手抖', '一下猛的，往右上', '来回甩', '连着两下，隔得近', '连着两下，隔得远', '正拎着', '刚晃就', '刚好不到门槛', '刚好过门槛'].map(n), [0, 0, 1, 1, 1, 2, 0, 0, 0, 1]); });
test('手往右上甩，系统报的是负的，骰子往右前飞', () => { const v = replay(web.waves.find(w => w.name === '一下猛的，往右上')).toss[0]; assert(v[1] > 0 && v[2] < -.75, String(v)); });
test(`松手：${web.up.length} 种，和网页一样；真放回去的有 ${web.up.filter(u => u[3] === 'back').length} 种`, () => { upMatches(); has(hand, 'speed < still && distance < near && held > long'); });
test('反例：规则改坏任何一条都会红', () => { for (const bad of ['方向没反过来', '拎着也听', '掷完不歇', '往回甩的也算', '门槛低了']) assert.throws(() => web.waves.forEach(w => matches(w, bad)), {name: 'AssertionError'}, bad); for (const bad of ['拎远了也放回', '点一下也放回']) assert.throws(() => upMatches(bad), {name: 'AssertionError'}, bad); });

/* ---------- SRDieBody.Swing 和 SRDieMotion.slosh ---------- */
class Swing { constructor() { this.at = [0, 0, 0]; this.v = [0, 0, 0]; this.was = null; }
  step(dt, p) { const gap = Math.max(.004, dt), old = this.was || {p: p.slice(), v: [0, 0, 0]}; let now = p.map((v, i) => (v - old.p[i]) / gap); if (Math.hypot(...now) > 160) now = [0, 0, 0]; else [.09, .075, .09].forEach((k, i) => { this.v[i] -= (now[i] - old.v[i]) * k; }); this.was = {p: p.slice(), v: now};
    const g = [0, -.1, 0], n = Math.max(1, Math.ceil(dt / .008)), s = dt / n; for (let i = 0; i < n; i++) for (let k = 0; k < 3; k++) { this.v[k] += ((g[k] - this.at[k]) * 95 - this.v[k] * 6.5) * s; this.at[k] += this.v[k] * s; } const l = Math.hypot(...this.at); if (l > .66) { this.at = this.at.map(v => v * .66 / l); this.v = this.v.map(v => v * .6); } }
  slosh(p, x, y) { const dx = clamp(x, -8, 8) * .004 / .09, dy = clamp(y, -8, 8) * .004 / .075; for (const q of [[p[0] - dx, p[1] - dy, p[2]], [p[0], p[1] + 1000, p[2]], p]) this.step(1e-6, q); } }
test('灯被晃一下：荡开、荡回来，和网页那盏逐格对', () => { has(motion, 'SRDieMath.clamp(x, -8, 8) * frame / 0.09, dy = SRDieMath.clamp(y, -8, 8) * frame / 0.075'); has(motion, 'position.y + 1000'); has(motion, 'blink = 1e-6, frame = 0.004'); has(body, 'M.length(now) > 160'); has(body, '- old.speed.x) * 0.09'); has(body, '- old.speed.y) * 0.075'); let far = 0;
  for (const c of web.lamps) { const s = new Swing(), p = [0, 1.63, -14]; for (let k = 0; k < 121; k++) s.step(1 / 120, p); c.from.forEach((v, i) => near(s.at[i], v, 2e-3, '晃之前')); s.slosh(p, c.x, c.y); let k = 0; for (const w of c.rows) { for (let i = 0; i < 4; i++) s.step(1 / 120, p); k++; w.forEach((v, i) => { far = Math.max(far, Math.abs(v - s.at[i])); near(s.at[i], v, 2e-3, `晃 ${c.x} ${c.y} 第 ${k * 4} 格`); }); } assert(Math.max(...c.rows.map(r => Math.hypot(r[0], r[1] + .1))) > .01, '灯没动'); } console.log('   差得最多 ' + far.toFixed(5)); });

/* ---------- SRDuelAskType ---------- */
const A = Object.fromEntries(['height', 'gap', 'side', 'inset', 'word', 'wordGap', 'costGap', 'starGap', 'arrow'].map(k => [k, num(stage.slice(stage.indexOf('enum SRDuelAskType')), k)]));
const widths = W => { const one = Math.max(0, W - A.side * 2 - A.gap - A.inset * 2) / 3.2; return [one + A.inset * 2, one * 2.2]; }, edge = n => n > 3 ? 17 : 20, costWide = n => 2 * (n * edge(n) + (n - 1) * A.starGap) + 2 * A.costGap + A.arrow, star = (i, n, W, bottom) => { const [q, a] = widths(W), e = edge(n); return [A.side + q + A.gap + (a - costWide(n)) / 2 + i * (e + A.starGap), bottom - A.height + (A.height - A.word - A.wordGap - e) / 2 + A.word + A.wordGap, e, e]; };
test('「认了」「再掷」：每一样的位置和浏览器里量的一样', () => { has(stage, 'luck > 3 ? 17 : 20'); has(stage, 'RoundedRectangle(cornerRadius: 26)'); has(stage, '(one + inset * 2, one * 2.2)'); let n = 0; const same = (a, b, m) => { n++; b.forEach((v, i) => near(a[i], v, .3, m)); };
  for (const v of web.ask) { const W = v.width, b = v.height - 34, [q, a] = widths(W), L = v.luck, e = edge(L), s0 = star(0, L, W, b), id = `${W} ${L} 颗`; same([A.side, b - A.height, q, A.height], v.quit, id + ' 认了'); same([A.side + q + A.gap, b - A.height, a, A.height], v.again, id + ' 再掷'); v.stars.forEach((r, i) => same(star(i, L, W, b), r, id + ' 星')); const to = s0[0] + L * (e + 1) - 1 + A.costGap; same([to, s0[1] + e / 2 - 7, 8, 14], v.to, id + ' 尖角'); v.no.forEach((r, i) => same([to + 8 + A.costGap + i * (e + 1), s0[1], e, e], r, id + ' 空位')); } console.log(`   ${web.ask.length} 屏，${n} 样`); });
test('375 宽、五颗星、最大字号：装得下', () => { for (const W of [375, 390, 393, 402, 440]) for (let L = 1; L <= 5; L++) { const [q, a] = widths(W); assert(q >= 44 && costWide(L) <= a, `${W} ${L}: ${costWide(L)} > ${a}`); assert(A.side + q + A.gap + a <= W - A.side + 1e-9); } has(stage, '.dynamicTypeSize(...DynamicTypeSize.accessibility3)'); assert(17 * 40 / 17 + A.wordGap + 20 <= A.height, '最大字号高出去了'); });
test('接线：晃和手扔走同一条路，星星从按钮里起飞', () => { has(stage, 'shaker.stop(); director.leave()'); has(stage, 'scenePhase == .active && director.mayStillThrow, initial: true'); has(stage, 'director.shakenOutside()'); has(stage, '再掷一次，花光 \\(luck) 颗幸运，剩 0 颗'); has(director, 'starFrames[$0] ?? SRDuelAskType.star('); has(director, 'send(.release(vx: vx, vy: vy))'); });
console.log(`共 ${checks} 组全过`);
