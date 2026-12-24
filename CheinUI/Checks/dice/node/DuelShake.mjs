// 摇手机算不算一掷、松手算不算放回去、「认了 / 再掷」那一排多大，node 版：和 Dice/Duel/Logic/SRDuelShakeRule.swift、Dice/Die/Logic/SRDieHand.swift、
// SRDieMotion.slosh、SRDuelStage.swift 的 SRDuelAskType 一行对一行，数从 Swift 源码里读。它验的是规则，不等于 Swift 测试通过。
// 用法：node CheinUI/Checks/dice/node/DuelShake.mjs
//   node …/DuelShake.mjs --mini <小程序 pages/playrun>   真跑小程序的 shake.js：先拿三种快慢、几百段读数逐格对，再记成 vectors/DuelShake.json 里的 waves
//   node …/DuelShake.mjs --export <原型 proto/run/src>   把网页 dice.js 的 g.up 原样拿出来跑，灯直接跑 die.js，记成 vectors/DuelShake.json（waves 不动）
import fs from 'node:fs'; import assert from 'node:assert/strict'; import {fileURLToPath} from 'node:url'; import {createRequire} from 'node:module';
const VEC = fileURLToPath(new URL('../vectors/DuelShake.json', import.meta.url)), SRC = fileURLToPath(new URL('../../../Sources/L22StoryRun/Dice/', import.meta.url)), read = f => fs.readFileSync(SRC + f, 'utf8');
const clamp = (v, a, b) => Math.min(b, Math.max(a, v)), r6 = v => Math.round(v * 1e6) / 1e6;

/* ---------- 造出来的读数：带重力和杂音，单位 g。做法照小程序 test/shake.test.js；一格一行 [x, y, z, 毫秒] ---------- */
const {sin, cos, PI, exp, abs, hypot} = Math, g0 = 9.80665, bump = (t, at, w, h) => abs(t - at) < w ? h * cos((t - at) / w * PI / 2) : 0;
let seed = 7; const rnd = () => (seed = seed * 16807 % 2147483647) / 2147483647 - .5, r4 = v => Math.round(v * 1e4) / 1e4;
const heldAt = (deg, up, x, y) => { const c = cos(deg * PI / 180), s = sin(deg * PI / 180), v = g0 + up; return [(x || 0) / g0 + rnd() * .06, (-v * s + (y || 0)) / g0 + rnd() * .06, -v * c / g0 + rnd() * .06]; };
/* 前面先拿稳半秒，摇完再拿稳 1.2 秒；每次的间隔有快有慢，和真机一样不准 */
const record = (f, sec, step = 20) => { seed = 7; const rows = []; for (let t = 1e6; t < 1e6 + sec * 1000 + 1700; t += Math.round((step + rnd() * step * .4) * 10) / 10) { const u = (t - 1e6) / 1000 - .5; rows.push([...(u < 0 || u > sec ? heldAt(50, 0) : f(u)).map(r4), r4(t - 1e6)]); } return rows; };
const run = (hz, peak) => { const air = v => -g0 * .95 * Math.min(1, sin(v * PI) * 1.6), mean = d => { let s = 0; for (let i = 0; i < 400; i++) { const p = (i + .5) / 400; s += p < d ? peak * sin(p / d * PI) : air((p - d) / (1 - d)); } return s; }; let lo = .05, hi = .8; for (let i = 0; i < 20; i++) { const m = (lo + hi) / 2; if (mean(m) < 0) lo = m; else hi = m; } return u => { const p = u * hz % 1; return p < lo ? peak * sin(p / lo * PI) : air((p - lo) / (1 - lo)); }; };
const wag = (hz, amp, n, axis) => { const q = u => u < n / hz ? amp * sin(2 * PI * hz * u) : 0; return u => heldAt(50, 0, axis === 'y' ? 0 : q(u), axis === 'x' ? 0 : q(u)); }, jog = run(2.7, 22);
/* 名字、几秒、怎么动、该掷几次 */
const WAVES = [
  ['走路一颠一颠', 6, u => heldAt(50, 3.5 * sin(2 * PI * 1.9 * u) + 1.2 * sin(2 * PI * 3.8 * u), 1.5 * sin(2 * PI * .95 * u)), 0],
  ['小跑', 6, u => heldAt(50, jog(u), 5 * sin(2 * PI * 1.35 * u)), 0],
  ['上下楼', 6, u => heldAt(45, 6.5 * sin(2 * PI * 1.7 * u) + bump(u % .59, .1, .05, 6), 2 * sin(2 * PI * .85 * u)), 0],
  ['放进口袋', 2, u => heldAt(50 + 130 * Math.min(1, u / .6), bump(u, .25, .12, 9) + bump(u, .75, .06, -14), bump(u, .45, .1, 13), 0), 0],
  ['慢慢倾斜', 5, u => { const a = 1.3 * sin(u * 1.6); return [sin(a) + rnd() * .05, -.7 * cos(a) + rnd() * .05, -.7 * cos(a)]; }, 0],
  ['桌上放下', 2, u => heldAt(50 - 50 * Math.min(1, u / .5), bump(u, .52, .02, 38) + (u > .54 ? 30 * exp(-(u - .54) * 28) * sin(2 * PI * 21 * (u - .54)) : 0), u > .52 ? 18 * exp(-(u - .52) * 30) : 0), 0],
  ['轻晃一次', 1, wag(2.5, 13, 1, 'x'), 0], ['使劲晃一次', 1, wag(3, 26, 1, 'x'), 0], ['轻轻晃好几次', 3.4, wag(2.5, 7, 8, 'x'), 0],
  ...[['慢', 2, 17], ['平常', 3.5, 22], ['快', 6, 34]].flatMap(([k, hz, amp]) => [['x', '横着'], ['y', '竖着'], ['xy', '斜着']].map(([axis, name]) => [`来回摇，${k}，${name}`, 4 / hz, wag(hz, amp, 4, axis), 1])),
  ['一直摇，停了才掷', 3, wag(3.5, 22, 10.5, 'x'), 1], ['摇完歇一下再摇', 3, u => heldAt(50, 0, u < 1 || u > 2 ? 22 * sin(2 * PI * 3 * u) : 0), 2],
  ['边走边摇，停不干净', 3, u => heldAt(50, 5.5 * sin(2 * PI * 1.9 * u), u < 1.2 ? 24 * sin(2 * PI * 3.3 * u) : 0), 1],
  ['往右那下最猛', 1, u => heldAt(50, 0, 18 * sin(2 * PI * 3 * u) + bump(u, .75, .08, 20)), 1], ['往左那下最猛', 1, u => heldAt(50, 0, 18 * sin(2 * PI * 3 * u) - bump(u, .58, .08, 20)), 1]];
/* 松手：按了几毫秒、离按下的地方几点、最后那一段多快（点/毫秒），每样取边界两侧 */
const UPS = []; for (const ms of [40, 319, 321, 900]) for (const far of [0, 69.9, 70.1, 200]) for (const speed of [0, .119, .121, 1.5]) UPS.push([ms, far, speed]);
const SHOVES = [[.3, 0], [0, -.4], [1.6, 1.1], [-4, 3]];
const FROM = 'waves：读数 x y z（g，手往哪边推哪边正）和第几毫秒，真跑小程序 run-duel/engine/shake.js，heard 是第几格、听出什么、横、竖。up：网页 dice.js 的 g.up 原样取出来跑，按了几毫秒、多远、多快、算什么；灯是 die.js make() 里那盏';

if (process.argv[2] === '--export') {
  const dir = process.argv[3], dice = fs.readFileSync(dir + '/dice.js', 'utf8'), cut = (a, b) => { const i = dice.indexOf(a), j = dice.indexOf(b, i); assert(i >= 0 && j > i, a); return dice.slice(i, j); };
  const up = cut('g.up = p => {', 'const lay = () =>'), waves = JSON.parse(fs.readFileSync(VEC, 'utf8')).waves;
  const ups = UPS.map(([ms, far, speed]) => { let did = ''; const end = 5000, p = {x: 100 + far, y: 300}, held = {l: {x: 100, y: 300}, t: end - ms, h: [[p.x - speed * 100, 300, end - 100], [p.x, 300, end]]};
    const g = {}; new Function('g', 'held', 'now', 'SHAKE', 'lay', 'cast', up)(g, held, () => end, {ask: false}, () => { did = 'back'; }, () => { did = 'throw'; }); g.up(p); return [ms, far, speed, did]; });
  // 灯：骰子站着不动，晃它一下，看灯怎么荡
  const T3 = createRequire(import.meta.url)(dir + '/../site/lib/three.min.js'), pen = new Proxy({}, {get: (t, k) => k === 'getImageData' ? (x, y, w, h) => ({data: new Uint8ClampedArray(w * h * 4)}) : k === 'measureText' ? () => ({width: 50}) : k === 'canvas' ? {} : () => {}, set: () => true}), skin = {kind: 0, dk: .8, base: '#e6e9ef', ink: '#fff', edge: '#fff', glow: '#cfe0ff', ok: '#3dff86', no: '#ff4a3d', crit: '#ffc233', luck: ['#b98a7c', '#d28d6c', '#ea9358', '#ff9c4a', '#ffd257'], gold: '#ffd257', lglow: '#ffd766'};
  const env = {clamp, DSKIN: {look: () => skin}, document: {createElement: () => ({getContext: () => pen})}, requestAnimationFrame: () => 0, cancelAnimationFrame() {}, window: {}}, DIE = new Function(...Object.keys(env), fs.readFileSync(dir + '/die.js', 'utf8') + ';return DIE;')(...Object.values(env));
  const lamps = SHOVES.map(([x, y]) => { const sc = new T3.Object3D(), X = {T3, ct: [0, 0], yaw: () => 0, V: (a, b, c) => new T3.Vector3(a, b, c), sc, add: m => sc.add(m), del: m => sc.remove(m), G: {t: 0, sh: '#000000'}, still: () => false, f: () => 603, hz: () => 249.4, W: () => 390, Y: r => 200 + 494 * r, ahead: (d, q) => [q, -d], proj: () => ({x: 0, y: 0}), spawn() { X.toy = {m: new T3.Object3D(), sh: {}}; }}, K = DIE.make(X, {D: 14, hidden: true}), rows = [], at = () => { const v = K.body.U.lp.value.clone().applyQuaternion(K.body.m.quaternion); return [v.x, v.y, v.z].map(r6); };
    for (let k = 0; k < 120; k++) K.step(1 / 120); const from = at(); K.slosh(x, y); for (let k = 1; k <= 96; k++) { K.step(1 / 120); if (k % 4 === 0) rows.push(at()); } return {x, y, from, rows}; });
  const ask = JSON.parse(fs.readFileSync(VEC, 'utf8')).ask;   // 浏览器里量的，不从算式来，重新导出时原样留着
  fs.writeFileSync(VEC, '{"from": "' + FROM + '", "waves": [\n' + waves.map(v => JSON.stringify(v)).join(',\n') + '\n], "up": ' + JSON.stringify(ups) + ', "lamps": [\n' + lamps.map(v => JSON.stringify(v)).join(',\n') + '\n],\n"ask": [\n' + ask.map(v => JSON.stringify(v)).join(',\n') + '\n]}\n');
  console.log('导出', waves.length, '段晃动', ups.length, '种松手', lamps.length, '下灯'); process.exit(0);
}

/* ---------- 数从 Swift 源码里读：那边改了一个，这边就红 ---------- */
const rule = read('Duel/Logic/SRDuelShakeRule.swift'), hand = read('Die/Logic/SRDieHand.swift'), motion = read('Die/Logic/SRDieMotion.swift'), body = read('Die/Logic/SRDieBody.swift'), stage = read('Duel/SRDuelStage.swift'), director = read('Duel/SRDuelDirector.swift');
const has = (s, t) => assert(s.includes(t), '源码里没有：' + t), num = (s, name) => { const m = s.match(new RegExp('\\b' + name + ' = (-?[\\d.]+)')); assert(m, '找不到 ' + name); return +m[1]; };
const K = Object.fromEntries(['hit', 'flip', 'near', 'far', 'on', 'need', 'calm', 'rest', 'long'].map(k => [k, num(rule, k)])), H = Object.fromEntries(['still', 'near', 'long'].map(k => [k, num(hand, k)]));
/* ---------- SRDuelShakeRule：一行对一行。bad 是故意改坏哪一条 ---------- */
class Rule { constructor(bad) { this.bad = bad; this.g = null; this.last = this.loud = 0; this.reset(); }
  reset() { this.n = 0; this.now = this.best = null; }
  keep() { if (this.now && this.now.m > (this.best ? this.best.m : 0) && !(this.bad === '只认头一下' && this.best)) this.best = {...this.now}; }
  shed([x, y, z], ms) { const g = this.g; if (!g) { this.g = [x, y, z]; this.last = ms; return null; } const k = 1 - Math.exp(-clamp(ms - this.last, 5, 60) / 1000 * 5); this.last = ms; [x, y, z].forEach((v, i) => { g[i] += (v - g[i]) * k; }); const a = (x - g[0]) * 9.80665, b = (y - g[1]) * 9.80665; return [a, b, Math.hypot(a, b)]; }
  feed(a, ms) { const q = this.shed(a, ms); if (!q) return null; const m = q[2], x = m > 1.5 ? q[0] : 0, y = m > 1.5 ? q[1] : 0, was = this.n >= K.on, hit = this.bad === '门槛低了' ? 6 : K.hit, need = this.bad === '一下就算' ? 1 : K.need;
    if (m > K.calm) this.loud = ms; if (this.now && this.n < need && ms - this.now.at > (this.bad === '断了也接着数' ? 1e9 : K.far)) { this.reset(); if (was) return ['end', 0, 0]; }
    if (m > hit) { const s = this.now, turned = s ? (x * s.x + y * s.y) / (m * s.m) < K.flip : false; if (!s || turned && ms - s.first >= K.near) { this.keep(); this.n++; this.now = {x, y, m, at: ms, first: ms}; } else if (!turned) { if (m > s.m) Object.assign(s, {x, y, m}); s.at = ms; } }
    if (this.n >= need && (this.bad === '不等停手' || ms - this.loud >= K.rest || ms - this.now.at >= K.long)) { this.keep(); const b = this.best, p = clamp(b.m / 14, .8, 2.2); this.reset(); return ['toss', b.x / b.m * p * .8, -Math.max(.5, Math.abs(b.y / b.m)) * p]; }
    return this.n < K.on ? null : [was ? 'move' : 'begin', x, y]; } }
for (const t of ['ms - s.at > Self.far { reset(); if was { return .end } }', '(m * $0.force) < Self.flip', 'turned && ms - now!.first >= Self.near', 'ms - loud >= Self.rest || ms - s.at >= Self.long', 'min(2.2, max(0.8, force / 14))', 'x / force * power * 0.8, y: -max(0.5, abs(y / force)) * power', 'min(60, max(5, ms - last)) / 1000 * 5', '* 9.80665', 'q.force > 1.5 ? q.x : 0', '{ (-x, -y, -z) }']) has(rule, t);
const near = (a, b, e, m) => assert(Math.abs(a - b) <= e, `${m}：${a} ≠ ${b}`);
const replay = (rows, bad) => { const r = new Rule(bad), out = []; rows.forEach((q, i) => { const e = r.feed(q, q[3]); if (e) out.push([i, ...e]); }); return out; };
const same = (mine, theirs, name) => { assert.equal(mine.length, theirs.length, name + ' 几格有动静'); mine.forEach((q, i) => { assert.equal(q[0] + q[1], theirs[i][0] + theirs[i][1], name); near(q[2], theirs[i][2], 1e-3, name + ' 横'); near(q[3], theirs[i][3], 1e-3, name + ' 竖'); }); };

if (process.argv[2] === '--mini') {
  const {createShaker, RULE} = createRequire(import.meta.url)(fs.realpathSync(process.argv[3]) + '/components/run-duel/engine/shake.js'), KIND = {on: 'begin', move: 'move', off: 'end', go: 'toss'};
  assert.deepEqual([K.hit, K.flip, [K.near, K.far], K.on, K.need, K.calm, K.rest, K.long], [RULE.hit, RULE.flip, RULE.gap, RULE.on, RULE.need, RULE.calm, RULE.rest, RULE.long], '门槛和小程序的 RULE');
  const theirs = rows => { const s = createShaker(), out = []; rows.forEach(([x, y, z, ms], i) => { const e = s.feed({x, y, z}, ms + 1e6); if (e) out.push([i, KIND[e.k], ...(e.k === 'go' ? e.v : e.k === 'off' ? [0, 0] : [e.x, e.y])]); }); return out; };
  let cells = 0, n = 0; const check = (name, rows) => { same(replay(rows), theirs(rows), name); cells += rows.length; n++; };
  for (const [name, sec, f] of WAVES) for (const step of [16, 20, 40]) check(`${name} ${step}`, record(f, sec, step));
  for (let i = 0; i < 400; i++) { const hz = 1.5 + i % 9 * .7, amp = 8 + i % 23 * 1.4, a = i * .37; check('随便摇 ' + i, record(u => heldAt(20 + i % 60, 3 * sin(12 * u), amp * cos(a) * sin(2 * PI * hz * u), amp * sin(a) * sin(2 * PI * hz * u + i % 3)), 1.5, 14 + i % 30)); }
  const old = JSON.parse(fs.readFileSync(VEC, 'utf8')), waves = WAVES.map(([name, sec, f, times]) => { const rows = record(f, sec); return {name, times, rows, heard: theirs(rows).map(q => [q[0], q[1], r4(q[2]), r4(q[3])])}; });
  fs.writeFileSync(VEC, `{"from": "${FROM}", "waves": [\n` + waves.map(v => JSON.stringify(v)).join(',\n') + '\n], "up": ' + JSON.stringify(old.up) + ', "lamps": [\n' + old.lamps.map(v => JSON.stringify(v)).join(',\n') + '\n], "ask": [\n' + old.ask.map(v => JSON.stringify(v)).join(',\n') + '\n]}\n');
  console.log(`和小程序 shake.js 逐格对上：${n} 段，${cells} 格；记下 ${waves.length} 段`); process.exit(0);
}

const web = JSON.parse(fs.readFileSync(VEC, 'utf8'));
const putsBack = (speed, far, held, bad) => speed < H.still && far < (bad === '拎远了也放回' ? 1e9 : H.near) && (held > H.long || bad === '点一下也放回');
const upMatches = bad => { for (const [ms, far, speed, did] of web.up) assert.equal(putsBack(speed, far, ms / 1000, bad) ? 'back' : 'throw', did, `${ms} 毫秒 ${far} 点 ${speed}`); };

let checks = 0; const test = (name, fn) => { fn(); checks++; console.log('过', name); };
test(`摇：${web.waves.length} 段，哪一格开始、停、掷，往哪边、多大力，和小程序 shake.js 逐格一样`, () => { for (const w of web.waves) same(replay(w.rows), w.heard, w.name); });
test('该掷几次就几次：走路、上下楼、放进口袋、轻晃都是 0', () => { for (const w of web.waves) assert.equal(replay(w.rows).filter(q => q[1] === 'toss').length, w.times, w.name); });
test('没停手不掷：一直摇着的三秒里一次都没有，停了以后 0.18～0.4 秒掷', () => { const w = web.waves.find(q => q.name.startsWith('一直摇')), at = w.rows[replay(w.rows).find(q => q[1] === 'toss')[0]][3] / 1000 - .5; assert(at > 3 + .08 && at < 3 + .4, String(at)); });
test('方向取最猛那一下，总往前滚', () => { const v = s => replay(web.waves.find(w => w.name === s).rows).find(q => q[1] === 'toss'); assert(v('往右那下最猛')[2] > 0 && v('往左那下最猛')[2] < 0); for (const w of web.waves) for (const q of replay(w.rows)) if (q[1] === 'toss') assert(q[3] < -.3 && Math.abs(q[2]) <= 1.76, w.name); });
test(`松手：${web.up.length} 种，和网页一样；真放回去的有 ${web.up.filter(u => u[3] === 'back').length} 种`, () => { upMatches(); has(hand, 'speed < still && distance < near && held > long'); });
test('反例：规则改坏任何一条都会红', () => { for (const bad of ['门槛低了', '一下就算', '断了也接着数', '不等停手', '只认头一下']) assert.throws(() => web.waves.forEach(w => same(replay(w.rows, bad), w.heard, w.name)), {name: 'AssertionError'}, bad); for (const bad of ['拎远了也放回', '点一下也放回']) assert.throws(() => upMatches(bad), {name: 'AssertionError'}, bad); });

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
test('接线：晃和手扔走同一条路，星星从按钮里起飞', () => { has(stage, 'shaker.stop(); director.leave()'); has(stage, 'scenePhase == .active && director.wantsShake, initial: true'); has(stage, 'director.shakenOutside()'); has(stage, '再掷一次，花光 \\(luck) 颗幸运，剩 0 颗'); has(director, 'starFrames[$0] ?? SRDuelAskType.star('); has(director, 'send(.release(vx: v.x, vy: v.y))'); has(director, 'var wantsShake: Bool { phase == .waiting'); has(director, 'guard !hasSensor else { return }'); });
console.log(`共 ${checks} 组全过`);
