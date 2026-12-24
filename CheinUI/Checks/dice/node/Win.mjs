// 输赢那一下的光，node 版：和 Dice/Win/Logic/SRWinPlan.swift、SRWinLight.swift 一行对一行，跑同一份考题。它验的是规则，不等于 Swift 测试通过。
// 用法：node CheinUI/Checks/dice/node/Win.mjs
//      node …/Win.mjs --export <proto/run/src>   直接跑 win.js 的 play()，从它自己的着色器参数里读出标准答案
import fs from 'node:fs'; import assert from 'node:assert/strict'; import {fileURLToPath} from 'node:url';
const file = fileURLToPath(new URL('../vectors/Win.json', import.meta.url));
const LOOKS = ['stardust', 'paper', 'survival', 'cyber'], KINDS = {first: 11, mid: 16, end: 22}, TIERS = ['edge', 'win', 'big', 'crit', 'near', 'far', 'lucky'], PASS = t => t !== 'near' && t !== 'far';
const clamp = (v, a, b) => Math.min(b, Math.max(a, v)), sm1 = x => { const u = clamp(x, 0, 1); return u * u * (3 - 2 * u); }, sm = (a, b, x) => sm1((x - a) / (b - a));
const totalOf = (tier, need, i = 0) => ({edge: [need, need + 1], win: [need + 2, need + 5], big: [need + 6, need + 9], crit: [20, 20], near: [need - 1, need - 2], far: [1, need - 3], lucky: [1, 5]})[tier][i];

/* ---------- 标准答案：假的 three.js，只留参数，钟由我拨 ---------- */
if (process.argv[2] === '--export') {
  let now = 0; const none = () => {}, any = new Proxy(function () {}, {get: (t, k) => k === Symbol.toPrimitive ? () => 0 : any, apply: () => any, construct: () => any, set: () => true});
  class Vec { constructor(x = 0, y = 0, z = 0) { Object.assign(this, {x, y, z}); } set(x, y, z) { Object.assign(this, {x, y, z}); return this; } copy(o) { return Object.assign(this, o); } }
  class Color { constructor(c) { this.set(c); } set(c) { const n = parseInt(String(c).slice(1), 16); this.r = (n >> 16 & 255) / 255; this.g = (n >> 8 & 255) / 255; this.b = (n & 255) / 255; return this; } copy(o) { this.r = o.r; this.g = o.g; this.b = o.b; return this; } }
  class Node { constructor(g, m) { this.geometry = g; this.material = m; this.children = []; this.position = new Vec(); this.rotation = new Vec(); this.scale = new Vec(1, 1, 1); this.parent = {remove: none}; } add() {} }
  class Mat { constructor(o) { this.uniforms = o.uniforms; } dispose() {} }
  class Geo { constructor() { return new Proxy(this, {get: (t, k) => k in t ? t[k] : () => t}); } }
  const T3 = {Color, Vector2: Vec, Vector3: Vec, Vector4: Vec, Matrix4: Vec, Mesh: Node, Points: Node, ShaderMaterial: Mat, PlaneGeometry: Geo, BufferGeometry: Geo, BufferAttribute: Vec, Float32BufferAttribute: Vec};
  const src = fs.readFileSync(process.argv[3] + '/win.js', 'utf8');
  const make = (look, still, g1) => {
    const env = {performance: {now: () => now}, clamp, ph: () => ({dataset: {look}}), DICE: {still: () => still, cur: null}, ST: () => ({luck: 0}), SFX: {cue: none}, vibrate: none, setTimeout: none, requestAnimationFrame: none, getComputedStyle: () => ({getPropertyValue: () => '#0f0f10'}), window: {devicePixelRatio: 2}, document: {querySelector: () => null}};
    const WIN = new Function(...Object.keys(env), src + ';return WIN;')(...Object.values(env));
    const X = {T3, sc: new Node(), G: {t: 1, g1}, act: {cv: {isConnected: true}}, toy: {m: {scale: {x: 1}, position: new Vec(0, 1.5, -14), visible: true}, r: 1.8}, sh: {vq: 0, vs: 0}, W: () => 390, H: () => 844, f: () => 603, Y: r => 200 + 494 * r, hz: () => 249, dist: (y, h) => 9.6 * 603 / Math.max(8, y - h), ahead: (d, x) => [x, -d], xOf: () => 0, dOf: () => 28, pos: [0, -28], ct: [0, 0], fw: () => [0, -1], rt: () => [1, 0], yaw: () => 0, proj: (x, y, z) => ({x: 195 + x * 603 / -z, y: 249 + (9.6 - y) * 603 / -z}), view: none, raw: none, squash: none, lean: none, hop: none, puff: none};
    return {WIN, X};
  };
  const read = (WIN, heat) => { const s = WIN.stage, u = s.U, q = s.steps.material.uniforms, c = s.scr, r = {dim: u.dim, mineFloor: u.ka, petFloor: u.kb, since: u.t, reach: u.R, lit: u.lit, core: c.core, rim: c.rim, veil: c.veil, fan: u.glo, fanTime: c.beams, fanSpin: c.spin, gold: u.au, goldReach: u.aR, goldWave: u.aP, head: q.head, back: q.bk, missingFrom: q.tot, ember: q.ember, bright: q.bright, steps: q.op, petLight: s.Pu.on, petWarm: s.Pu.hers}; return {...Object.fromEntries(Object.entries(r).map(([k, v]) => [k, v.value])), dieHeat: heat.v, dust: s.dust ? s.dust.material.uniforms.amp.value : 0}; };
  const cases = [], run = (look, kind, tier, o = {}) => {
    now = 1000; const need = KINDS[kind], total = totalOf(tier, need, o.i || 0), g1 = o.g1 || '#202020', {WIN, X} = make(look, !!o.reduced, g1), heat = {v: 0}, lucky = tier === 'lucky';
    const n = tier === 'crit' ? 20 : PASS(tier) && !lucky && need < 20 ? Math.min(19, total) : Math.min(19, total), p = {X, die: {heat: v => { heat.v = v; }}, rival: null, el: null, ok: PASS(tier), n, total, need, crit: tier === 'crit', lucky, luck: o.full ? 5 : 1, kind, again: !!o.again, landed: 700};
    // landed：落定到这里 0.3 秒；n < need 的赢会被当成「越过门槛」，时间表快三分之一，这里照样记下来。
    WIN.play(p); WIN.stage.alive = 1; const leaped = PASS(tier) && !lucky && n !== 20 && n < need && total > n, m = WIN.last.marks, end = o.reduced ? 1700 : m.tail, rows = [];
    for (let i = 0; i < 26; i++) { const t = o.reduced ? 0 : Math.round(end * (i + .37) / 26); if (WIN.stage.tick) while (now < 1000 + t) { const from = now; now = Math.min(1000 + t, now + 4); WIN.stage.tick(now, (now - from) / 1000); }
      const v = read(WIN, heat); rows.push([t / 1000, ...Object.values(v).map(x => Math.round(x * 1e4) / 1e4)]); if (!cases.fields) cases.fields = ['t', ...Object.keys(v)]; if (o.reduced) break; }
    cases.push({look, kind, tier, need, total, elapsed: .3, again: !!o.again, full: !!o.full, reduced: !!o.reduced, leaped, g1, release: m.free / 1000, tail: m.tail / 1000, rows}); };
  for (const kind of Object.keys(KINDS)) for (const tier of TIERS) run(LOOKS[TIERS.indexOf(tier) % 4], kind, tier);
  for (const kind of Object.keys(KINDS)) { run('survival', kind, 'near', {again: 1, i: 1}); run('stardust', kind, 'far', {again: 1, i: 1}); run('survival', kind, 'lucky', {full: 1, g1: '#c8c8c8'}); run('stardust', kind, 'crit', {}); }
  for (const tier of TIERS) run('paper', 'mid', tier, {reduced: 1, full: tier === 'lucky'});
  fs.writeFileSync(file, '{"from": "win.js play()", "fields": ' + JSON.stringify(cases.fields) + ', "cases": [\n' + cases.map(c => JSON.stringify(c)).join(',\n') + '\n]}\n'); console.log('导出', cases.length, '场', cases.length * 26, '个时刻'); process.exit(0);
}

/* ---------- SRWinPlan ---------- */
const S = v => v / 1000, times = {edge: {run: .42, last: .23, still: .26, stop: .09}, win: {run: .38, last: .09, still: .17, stop: .06}, big: {run: .3, still: .11, stop: .05}, crit: {run: .17, still: .43, stop: .1}, near: {run: .42, last: .23, reach: .46, ebb: .62}, far: {run: .38, reach: .09, ebb: .76}, lucky: {run: .28, lose: .26, pull: .32, still: .2, stop: .11}};
const tails = {first: {edge: 1.625, win: 1.27, big: .88, crit: 2.015, near: 1.25, far: 1.15, lucky: 1.7}, mid: {edge: 1.38, win: 1.15, big: .96, crit: 1.85, near: .88, far: .88, lucky: 1.6}, end: {edge: 2.15, win: 1.7, big: 1.3, crit: 2.5, near: 1.5, far: 1.75, lucky: 2}};
function plan({tier, kind, total, need, elapsed, again, reduced, leaped}) {
  const cells = Math.max(1, need), reached = tier === 'crit' ? cells : Math.min(cells, Math.max(0, total)), p = {tier, cells, reached, keepsGlow: again, reduced, run: 0, last: 0, lose: 0, pull: 0, still: 0, reach: 0, stop: 0, ebb: 0, release: 0, tail: 1.7, duration: 1.7};
  p.touchOf = () => p.run + p.last * Math.min(2, reached); const moving = () => p.touchOf() + p.lose + p.pull + p.still + p.reach + p.stop + p.ebb;
  if (!reduced) { const t = {last: 0, lose: 0, pull: 0, still: 0, reach: 0, stop: 0, ebb: 0, ...times[tier]}, pace = {first: 1, mid: .74, end: .86}[kind] * (leaped ? .66 : 1), tail = again && !PASS(tier) ? .95 : tails[kind][tier];
    const share = tier === 'lucky' ? 1 : t.last > 0 ? (reached - Math.min(2, reached)) / cells + .25 : reached / cells + .15; p.run = t.run * pace * share; ['last', 'lose', 'pull', 'still', 'reach', 'ebb'].forEach(k => { p[k] = t[k] * pace; }); p.stop = t.stop;
    const budget = 3.85 - elapsed, m = moving(); if (m + .5 > budget) { const k = Math.max(.2, (budget - .5) / m); ['run', 'last', 'lose', 'pull', 'still', 'reach', 'stop', 'ebb'].forEach(q => { p[q] *= k; }); }
    p.tail = Math.min(tail, Math.max(.5, budget - moving())); p.release = moving() - (PASS(tier) ? p.stop : p.ebb); p.duration = moving() + p.tail; }
  p.touch = p.touchOf(); return p; }
const headOf = (p, t) => { const slow = p.last > 0 ? Math.min(2, p.reached) : 0, fast = p.reached - slow; if (!slow) { const u = Math.min(1, t / Math.max(p.touch, 1e-6)); return p.reached * (p.tier === 'crit' ? u * u : u); } if (t < p.run) return fast * t / Math.max(p.run, 1e-6); const u = (t - p.run) / p.last, s = Math.floor(u); return Math.min(p.reached, fast + s + sm1((u - s) / .75)); };
function litOf(p, time) { const full = p.reached; if (p.reduced) return p.tier === 'lucky' ? p.cells : full; const t = Math.max(0, time);
  if (p.tier === 'lucky' && t > p.touch) { if (t < p.touch + p.lose) return full * (1 - sm1((t - p.touch) / Math.max(p.lose, 1e-6))); const f = Math.min(1, (t - p.touch - p.lose) / Math.max(p.pull, 1e-6)); return p.cells * f * f * (1.6 - .6 * f); }
  if (t < p.touch) return headOf(p, t); if (PASS(p.tier)) return full;
  if (t < p.release) { if (!(p.last > 0)) return full; const k = (t - p.touch) / Math.max(p.reach, 1e-6); return full + .62 * Math.sin(Math.min(1, k * 1.25) * Math.PI / 2) * (1 - sm1((k - .8) / .2)); }
  return full; }

/* ---------- SRWinLight ---------- */
const BLANK = () => ({dim: 0, mineFloor: 0, petFloor: 0, since: 0, reach: 0, lit: 0, spread: .62, core: 0, rim: 1, veil: 0, ring: 0, ringLit: 0, second: 0, secondLit: 0, afterglow: 0, gold: 0, goldReach: 0, goldWave: -99, isFull: false, head: 0, back: 0, missingFrom: 99, ember: 0, bright: 1, steps: 0, dieHeat: 0, rivalHeat: 0, isRivalOut: false, petLight: 0, petWarm: 0, petSlide: 0, zoom: 1, focus: 0, isGold: false, isRivalLit: false});
/* 漫开的那一圈，三个数从 Swift 源码里读 */
const SWIFT = fs.readFileSync(fileURLToPath(new URL('../../../Sources/L22StoryRun/Dice/Win/Logic/SRWinLight.swift', import.meta.url)), 'utf8'), R = Object.fromEntries(['ringTime', 'ringFar', 'ringGap'].map(k => [k, +SWIFT.match(new RegExp(k + ' = ([\\d.]+)'))[1]]));
const ringOf = (e, loud) => e <= 0 ? [0, 0] : [R.ringFar * (e / R.ringTime) ** 1.6, Math.min(1.3, loud) * sm(0, .07, e) * (1 - sm(R.ringTime * .72, R.ringTime * 1.2, e))];
for (const t of ['pow(e / ringTime, 1.6)', 'smooth(ringTime * 0.72, ringTime * 1.2, e)', 'loud * (tier == .crit ? 0.9 : 1.05)', 'ring(e - ringGap, loud * 0.75)', '0.25 + 0.75 * exp(-max(0, e - 0.6) * 1.1)', 'min(1.1, l.ring.bright) * exp(-near * near)']) assert(SWIFT.includes(t), t);
const spreadOf = p => Math.min(.62, p.tail * .75), loudOf = (p, kind, full) => ({first: .72, mid: .9, end: 1.12})[kind] * ({edge: 1.12, win: .92, big: .86, crit: 1.3, lucky: 1.1}[p.tier] || 1) * (full && p.tier === 'lucky' ? 1.18 : 1);
const giftOf = (p, kind) => { if (kind !== 'end' || PASS(p.tier) || p.keepsGlow || p.reduced) return null; const z = Math.min(1, (p.duration - p.release) / 2.05); return {walks: p.release + 1.29 * z, warms: p.release + 1.72 * z}; };
const zoomOf = (t, p, full) => p.reduced || t >= p.release + p.stop ? 1 : ({edge: 1.17, win: 1.08, big: 1, crit: t > p.touch ? 1.24 * 1.03 : 1.24, lucky: full && t >= p.touch + p.lose ? 1.2 * 1.05 : 1.2, near: 1.13, far: 1.02})[p.tier];
function settled(p, full) { const ok = PASS(p.tier), lucky = p.tier === 'lucky', edge = p.tier === 'edge', l = BLANK(); l.dim = ok ? 0 : .45; l.mineFloor = ok ? .5 : .16; l.petFloor = edge ? .6 : ok ? 0 : .7; l.petWarm = ok ? 0 : .9; l.steps = 1; l.head = p.reached; l.ember = ok ? 0 : 1; l.dieHeat = ok ? 1 : .2; l.rivalHeat = ok ? 0 : .5; l.isRivalOut = ok && !edge; l.isRivalLit = edge; if (ok) { l.since = 9; l.reach = 60; l.lit = .22; l.petLight = .7; l.core = .3; } if (ok) l.afterglow = p.tier === 'crit' ? .2 : .22; if (lucky) { l.isGold = true; l.gold = full ? 1.3 : 1; l.goldReach = 90; l.back = p.cells; } return l; }
function gathering(t, p) { const ok = PASS(p.tier), edge = p.tier === 'edge', u = sm(0, Math.max(.2, p.touch * .8), t), dead = ok ? sm(p.touch, p.touch + .07, t) * (edge ? .25 : 1) : 0, lit = litOf(p, t), share = Math.min(lit, p.reached) / p.cells, l = BLANK();
  l.steps = sm(0, .12, t); l.head = lit; l.bright = 1 - .8 * dead; l.dim = (.5 + .12 * u + (p.tier === 'crit' ? .1 : 0) + .1 * dead) * u; l.mineFloor = (.26 + .3 * share) * (1 - .72 * dead); l.petFloor = .5 * u * (1 - dead); l.petWarm = .55 * u * (1 - dead); l.core = (.3 + .3 * share) * (1 - .62 * dead); l.dieHeat = (.35 + .3 * share) * (1 - .55 * dead); l.rivalHeat = (edge ? .7 + .3 * dead : (.6 + .1 * Math.sin(t / .06)) * (1 - dead)) * .5; l.isRivalOut = dead >= 1;
  if (!ok && p.last > 0 && t > p.touch && (t - p.touch) / Math.max(p.reach, 1e-6) < .85) l.head += .05 * Math.sin((t - p.touch) / .018); l.zoom = zoomOf(t, p, false); return l; }
function pulling(t, p, full) { const flip = p.touch + p.lose, home = flip + p.pull, u = sm(0, .26, t), gone = sm(p.touch, flip, t), f = clamp((t - flip) / Math.max(p.pull, 1e-6), 0, 1), pull = f * f * (1.6 - .6 * f), got = sm(home, home + .09, t), left = 1 - pull, l = BLANK();
  l.steps = u * (1 - .75 * got); l.head = t < flip ? litOf(p, t) : 0; l.back = t < flip ? 0 : litOf(p, t); l.bright = .55 + .75 * sm(0, .1, f); l.dim = (.6 + .1 * gone + .12 * got) * u; l.mineFloor = .2 * (1 - gone) + .62 * pull * (1 - .55 * got); l.core = .16 * (1 - gone) + .62 * pull * (1 - .35 * got); l.dieHeat = .12 * (1 - gone) + .8 * pull; l.petFloor = .72 * left; l.petWarm = .85 * left; l.isRivalOut = f >= 1; l.rivalHeat = f < 1 ? (.6 * left + .02) * .5 : 0; l.isGold = t >= flip; l.zoom = zoomOf(t, p, full); l.focus = sm(flip, flip + .16, t); return l; }
function freed(t, p, kind, full, distance, look, pale) { const lucky = p.tier === 'lucky', edge = p.tier === 'edge', loud = loudOf(p, kind, full), e = t - p.release - p.stop, l = BLANK(); l.isRivalOut = !edge; l.isRivalLit = edge; l.isGold = lucky; l.focus = lucky ? 1 : 0; l.zoom = zoomOf(t, p, full); l.head = lucky ? 0 : p.cells; l.back = lucky ? p.cells : 0; l.bright = lucky ? 1.3 : edge ? .8 : .2;
  if (e < 0) { l.dim = .78; l.rim = .86; l.petFloor = edge ? .375 : 0; l.petWarm = edge ? .4125 : 0; l.core = 1.35 * loud; l.mineFloor = 1; l.dieHeat = 1; l.steps = .6; return l; }
  const spread = spreadOf(p), arrive = spread * Math.pow(Math.max(0, distance) / 150, .4545), life = Math.exp(-Math.max(0, e - .16) * 2.6), keep = .2 + .8 * life; l.since = e; l.reach = Math.min(255, 150 * Math.pow(e / spread, 2.2) * (p.tier === 'big' ? 1.35 : 1)); l.lit = clamp(loud, .7, 1.1) * keep; l.dim = .72 * (1 - sm(.1, .8, e)); l.petLight = sm(arrive - .03, arrive + .05, e) * keep * loud;
  l.core = .62 * ((look === 'stardust' ? .5 - .24 * sm(.25, .9, e) : .5) + 1.15 * Math.exp(-e * 6)) * loud; l.rim = .86 + .14 * sm(.05, .34, e); l.veil = .8 * loud * Math.exp(-(((e - .13) / .1) ** 2)); l.mineFloor = .26 + .5 * life; l.petFloor = edge ? .55 : 0; l.dieHeat = Math.min(1, .8 + .2 * life + .05 * Math.sin(t / .26)); l.steps = lucky ? .85 : 1; l.bright = 1;
  if (lucky) { const q = sm(.5, 1.7, e); l.lit *= full ? .3 : .16; l.dim = .74 + .12 * pale - .2 * q * (1 - .8 * pale); l.gold = (full ? 1.5 : 1.12) * (1 - .22 * q); l.goldReach = (full ? 118 : 74) * (1 - Math.exp(-e * 2.3)) + 2; if (full && e > .5) l.goldWave = 100 * (1 - Math.exp(-(e - .5) * 2.1)); }
  const big = p.tier === 'crit'; [l.ring, l.ringLit] = ringOf(e, loud * (big ? .9 : 1.05)); if (big) [l.second, l.secondLit] = ringOf(e - R.ringGap, loud * .75); l.afterglow = (big ? .16 : .22) * Math.min(1, loud) * sm(.1, .5, e) * (.25 + .75 * Math.exp(-Math.max(0, e - .6) * 1.1)); l.petLight = Math.max(l.petLight, Math.min(1.1, l.ringLit) * Math.exp(-(((e - arrive) / .15) ** 2)));
  const push = clamp((e - arrive) / .26, 0, 1); l.petSlide = 1.7 * loud * (1 - (1 - push) ** 3) * (1 - .35 * sm(.9, 1.5, e)); return l; }
function ebbing(t, p, kind) { const again = p.keepsGlow, u = clamp((t - p.release) / Math.max(p.ebb, 1e-6), 0, 1), b = 1 - sm1(u), hold = again ? .42 : .14, breath = again ? .5 + .5 * Math.sin((t - p.release) / .42 - Math.PI / 2) : 0, l = BLANK(), gift = giftOf(p, kind); let warm = 0; l.steps = 1;
  if (gift && t > gift.walks) { warm = sm(gift.warms, gift.warms + .5, t); l.steps = Math.max(0, 1 - 1.3 * sm1((Math.min(t, gift.warms) - gift.walks) * 2.1)); }
  l.head = litOf(p, t); l.ember = sm(0, .35, u); l.bright = .55 + .45 * b; l.mineFloor = .1 + .3 * b + .16 * breath * (1 - b) + .5 * warm; l.core = .12 + .3 * b + .1 * breath + .3 * warm; l.dieHeat = Math.min(1, hold + (.55 - hold) * b + .1 * breath + .5 * warm); l.rivalHeat = (.7 + .3 * u) * .5; l.petFloor = .5 + .45 * sm(.2, 1, u) + .25 * warm; l.petWarm = .55 + .4 * sm(.2, 1, u); l.dim = .62 - .34 * sm(.3, 1, u) - .1 * warm; return l; }
function softly(t, p) { const T = Math.max(.2, p.touch * .8), dim = x => { const u = sm1(x); return (.5 + .12 * u) * u; }; let a = 0, b = .5; for (let i = 0; i < 24; i++) { const x = (a + b) / 2; if ((.5 + .24 * sm1(x)) * 6 * x * (1 - x) / T < 1.1) a = x; else b = x; } return t <= a * T ? 1 : dim(a) + 1.1 * (t - a * T); }
function at(time, p, kind, full, distance, look = 'stardust', pale = 0) { const t = Math.max(0, time); full = full && p.tier === 'lucky'; let l;
  if (p.reduced) l = settled(p, full); else if (p.tier === 'lucky' && t < p.release) l = pulling(t, p, full); else if (t < p.release) l = gathering(t, p); else if (PASS(p.tier)) l = freed(t, p, kind, full, distance, look, clamp(pale, 0, 1));
  else { l = ebbing(t, p, kind); const k = sm1((t - p.release) / .08); if (k < 1) { const a = gathering(p.release, p); ['dim', 'mineFloor', 'petFloor', 'core', 'dieHeat', 'rivalHeat', 'petWarm'].forEach(q => { l[q] = a[q] + (l[q] - a[q]) * k; }); } }
  l.spread = spreadOf(p); l.isFull = full; if (!PASS(p.tier)) { l.missingFrom = p.reached; if (!p.reduced) l.dim = Math.min(l.dim, softly(t, p)); } return l; }

/* ---------- 着色器：翻成网页认得的写法真的编一遍，赢了那一圈画出来看 ----------
   node …/Win.mjs --shade <存图的目录>   要浏览器（playwright），不进日常那一遍。没有 Metal，编得过不等于 Xcode 编得过 */
if (process.argv[2] === '--shade') {
  const {createRequire} = await import('node:module'), {chromium} = createRequire(import.meta.url)('playwright'), out = process.argv[3];
  const swift = fs.readFileSync(fileURLToPath(new URL('../../../Sources/L22StoryRun/Dice/Win/SRWinShader.swift', import.meta.url)), 'utf8').split('"""')[1], cut = (a, b) => { const i = swift.indexOf(a), j = swift.indexOf(b, i); assert(i >= 0 && j > i, a); return swift.slice(i, j); };
  let mine = cut('static float H(', 'struct WinOut') + cut('static float2 petAt(', '// 空气：') + cut('fragment float4 srWinAir', 'static float4 toClip') + cut('static float4 petLight(', 'fragment float4 srWinPetLight') + cut('static float4 furAt(', 'fragment float4 srWinDye') + cut('fragment float4 srWinStepLight', '\n    }\n').replace('float2 u = in.u', 'float2 u = U').replace('float n = in.n', 'float n = 3.0') + '\n}\n';
  mine = mine.replace(/constexpr sampler[^\n]*\n/, '').replace(/StepOut in \[\[stage_in\]\]/g, '').replace(/, texture2d<float> pet \[\[texture\(0\)\]\]|, texture2d<float> pet/g, '').replace(/,? ?constant float4 \*v( \[\[buffer\(0\)\]\])?/g, '').replace(/WinOut in \[\[stage_in\]\]/g, '').replace(/fragment float4/g, 'vec4').replace(/, v, pet\)/g, ')').replace(/, v\)/g, ')').replace(/, pet, /g, ', ').replace(/static /g, '').replace(/float([234])/g, 'vec$1').replace(/atan2/g, 'atan').replace(/pet\.sample\(petSampler, /g, 'textureLod(pet, ').replace(/level\(/g, '(').replace(/spotOf\(in\.position\)/g, 'PX');
  const head = '#version 300 es\nprecision highp float;precision highp int;uniform sampler2D pet;uniform vec4 v[24];out vec4 O;\n#define PX vec2(gl_FragCoord.x,844.-gl_FragCoord.y)\n#define U (PX/200.-1.)\n', app = {scene: 'O=srWinScene();', air: 'O=srWinAir();', pet: 'O=petLight(PX);', dye: 'O=dyed(PX);', step: 'O=srWinStepLight();'}, rgb = h => [1, 3, 5].map(i => parseInt(h.slice(i, i + 2), 16) / 255), RINGS = Object.fromEntries([...SWIFT.slice(SWIFT.indexOf('static func ring(_ look')).matchAll(/case \.(\w+): SRGroundRGB\(hex: "(#\w+)"\)/g)].map(m => [m[1], rgb(m[2])]));
  const scenes = []; for (const look of LOOKS) for (const [tier, e] of [['win', .25], ['win', .55], ['crit', .75], ['near', 0]]) { const p = plan({tier, kind: 'mid', total: totalOf(tier, 16), need: 16, elapsed: .3, again: false, reduced: false}), l = at(PASS(tier) ? p.release + p.stop + e : p.duration - .05, p, 'mid', false, 14, look, 0);
    scenes.push({name: `${look}-${tier}-${e}`, v: [[l.dim, l.mineFloor, l.petFloor, l.since], [l.reach, l.lit, l.afterglow, .62], [0, 0, -99, 0], [LOOKS.indexOf(look), 3, 390, 844], [0, -14.1, 1.44, 77], [3.6, -23, 1.4, 1.4], [-2.5, -28, 11, 0], [.95, 1, .96, l.spread], [.43, .94, .66, tier === 'crit' ? 1 : 0], [1, .87, .6, l.core], [195, 600, l.veil, l.rim], [0, 0, 0, 0], [249.4, 1, 603, 0], [0, 0, 99, 0], [0, 1, 16, 6], [0, 0, 9.6, 170], [l.ring, l.ringLit, l.second, l.secondLit], [...(tier === 'crit' ? rgb('#ffb21c') : RINGS[look]), 0], [0, 0, 0, 0], [16, 17, 11, 0], [1, 1, 0, 1], [141, 456, 21, 0], [0, 1, 0, 0], [350, 440, 47, .114]].flat()}); }
  const b = await chromium.launch(), page = await b.newPage(), pics = await page.evaluate(async ({head, mine, app, scenes}) => {
    const c = new OffscreenCanvas(390, 844), g = c.getContext('webgl2', {preserveDrawingBuffer: true}), VS = '#version 300 es\nvoid main(){gl_Position=vec4(gl_VertexID==1?3.:-1.,gl_VertexID==2?3.:-1.,0.,1.);}', P = {};
    for (const k in app) { const p = P[k] = g.createProgram(); for (const [t, s] of [[g.VERTEX_SHADER, VS], [g.FRAGMENT_SHADER, head + mine + 'void main(){' + app[k] + '}']]) { const q = g.createShader(t); g.shaderSource(q, s); g.compileShader(q); if (!g.getShaderParameter(q, g.COMPILE_STATUS)) throw Error(k + g.getShaderInfoLog(q)); g.attachShader(p, q); } g.linkProgram(p); if (!g.getProgramParameter(p, g.LINK_STATUS)) throw Error(g.getProgramInfoLog(p)); }
    const pics = []; g.enable(g.BLEND); g.blendFunc(g.ONE, g.ONE_MINUS_SRC_ALPHA); for (const s of scenes) { g.clearColor(.16, .17, .19, 1); g.clear(g.COLOR_BUFFER_BIT); for (const k of ['scene', 'air']) { g.useProgram(P[k]); g.uniform4fv(g.getUniformLocation(P[k], 'v'), s.v); g.drawArrays(g.TRIANGLES, 0, 3); } const buf = new Uint8Array(await (await c.convertToBlob({type: 'image/jpeg', quality: .85})).arrayBuffer()); let t = ''; for (const q of buf) t += String.fromCharCode(q); pics.push(btoa(t)); } return pics; }, {head, mine, app, scenes});
  await b.close(); if (out) { fs.mkdirSync(out, {recursive: true}); pics.forEach((q, i) => fs.writeFileSync(`${out}/${scenes[i].name}.jpg`, Buffer.from(q, 'base64'))); }
  console.log(`着色器 ${Object.keys(app).length} 段编得过，画了 ${pics.length} 幅`); process.exit(0);
}

/* ---------- 对答案 ---------- */
const V = JSON.parse(fs.readFileSync(file, 'utf8')), lum = h => { const n = parseInt(h.slice(1), 16); return (.3 * (n >> 16 & 255) + .59 * (n >> 8 & 255) + .11 * (n & 255)) / 255; }; let checks = 0, moments = 0; const worst = {}, bad = [];
for (const c of V.cases) { const p = plan(c), name = [c.look, c.kind, c.tier, c.again ? '还能重掷' : '', c.full ? '满五颗' : '', c.reduced ? '减弱' : ''].join(' '), pale = sm(.3, .75, lum(c.g1)), shift = c.tier === 'crit' && c.need > 20 ? p.release - c.release : 0;   // 多亮两格，多走十几毫秒
  if (!c.reduced) assert.ok(Math.abs(p.release - c.release - shift) < .0011 && shift < .015, name + ' 放开 ' + p.release + ' ' + c.release);
  for (const row of c.rows) { const t = row[0] + (row[0] >= c.release ? shift : 0), l = at(t, p, c.kind, c.full, 14, c.look, pale); moments++;
    V.fields.forEach((k, i) => { if (!i) return; let want = row[i], got = l[k], tol = .012;
      if (!PASS(c.tier) && !c.reduced && t >= p.release && t < p.release + .08) return;                         // 网页这里会闪一下，App 接上了
      if (k === 'missingFrom' && !c.reduced && !PASS(c.tier) && t < p.release) return;                            // ember 是 0，看不出来
      if ((k === 'goldWave' || k === 'goldReach') && !l.gold) return;                                                // 没有金，走到哪都看不见
      if (['fan', 'fanTime', 'fanSpin', 'dust'].includes(k)) return;                                                 // 碎片、尘照小程序去掉了
      if (k === 'petLight' && PASS(c.tier) && got > want) { const arrive = spreadOf(p) * (14 / 150) ** .4545, e = l.since; want = Math.max(want, Math.min(1.1, l.ringLit) * Math.exp(-(((e - arrive) / .15) ** 2))); }   // 那一圈走到它脚边，它多亮一下
      if (k === 'bright') tol = .05;
      if (k === 'head' && c.tier === 'near') tol = .11;                                                             // 手抖的起点不一样
      if (k === 'head' && c.tier === 'lucky' && t >= p.touch + p.lose) return;                                      // 已经全由 back 画
      if (k === 'back' && c.tier === 'lucky') tol = .06;
      if (k === 'reach' || k === 'goldReach' || k === 'goldWave') tol = .4;
      if (PASS(c.tier) && c.tier !== 'lucky' && k === 'head' && c.total >= c.need && t < p.release) want = Math.min(want, c.need);
      if (c.tier === 'crit' && k === 'head' && c.need > 20) want = t < p.release ? want * c.need / 20 : want + c.need - 20; if (k === 'head' && PASS(c.tier) && c.tier !== 'lucky') want = Math.min(want, c.need);   // 不再往上冲
                                          // 网页门槛 22 只亮 20 格，App 已改对
      if (c.tier === 'crit' && c.need > 20 && t < c.release) tol = k === 'head' ? 1 : .05; if (c.tier === 'crit' && c.need > 20 && k === 'head') tol = Math.max(tol, .05);
      if (c.again && ['mineFloor', 'core', 'dieHeat'].includes(k) && t >= p.release) tol = .2;                      // 一明一暗的起点不一样
      if (k === 'dieHeat' && PASS(c.tier) && t >= p.release) tol = .11;
      if (!PASS(c.tier) && c.kind === 'end' && !c.again && t > giftOf(p, 'end').walks - .02) tol = 1.2;              // 走过来那一段：手机上总时长压过，时刻不完全一样
      if (['petLight', 'petFloor', 'petWarm', 'rim', 'veil'].includes(k)) tol = Math.max(tol, .03);
      checks++; const off = Math.abs(got - want); worst[k] = Math.max(worst[k] || 0, tol < 1 ? off : 0); if (off > tol) bad.push(`${name} t=${t} ${k}: 规则 ${got.toFixed(4)} 网页 ${want}`); }); } }
assert.equal(bad.length, 0, bad.length + ' 个对不上\n' + bad.filter((b, i) => i % Math.ceil(bad.length / 40) === 0).join('\n'));
console.log(`和网页对上：${V.cases.length} 场 ${moments} 个时刻 ${checks} 个数`);

/* ---------- 任务书里的条目 ---------- */
let cells = 0, frames = 0; const JUMPS = {dim: .09, mineFloor: .12, petFloor: .12, core: .2, lit: .1, petLight: .3, petWarm: .12, steps: .14, dieHeat: .12, gold: .1, ringLit: .35, secondLit: .35, afterglow: .05, zoom: .3, ember: .12, petSlide: .25, rivalHeat: .13};
for (const look of LOOKS) for (const [kind, need] of Object.entries(KINDS)) for (const tier of TIERS) for (const i of [0, 1]) for (const again of PASS(tier) ? [false] : [false, true]) for (const full of tier === 'lucky' ? [false, true] : [false]) for (const elapsed of [0, .38, 1, 2]) {
  const p = plan({tier, kind, total: totalOf(tier, need, i), need, elapsed, again, reduced: false}), name = [look, kind, tier, i, again, full, elapsed].join(' '); cells++; let before = null; const go = p.release + p.stop, back = [];
  for (let t = 0; t <= 3.85; t += 1 / 120) { const l = at(t, p, kind, full, 14, look, .5); frames++;
    for (const [k, v] of Object.entries(l)) if (typeof v === 'number') assert.ok(Number.isFinite(v), name + ' ' + k);
    assert.ok(l.dim >= 0 && l.dim <= .92 && l.dieHeat >= 0 && l.dieHeat <= 1 && l.rivalHeat <= .5 && l.steps >= 0 && l.steps <= 1, name + ' 出界');
    const burst = PASS(tier) && (Math.abs(t - p.release) <= 1 / 119 || Math.abs(t - go) <= 1 / 119);   // 放开那一下本来就是一跳
    if (before && !burst) for (const k in JUMPS) assert.ok(Math.abs(l[k] - before[k]) <= JUMPS[k], `${name} t=${t.toFixed(3)} ${k} 突跳 ${before[k]} → ${l[k]}`); before = l; if (!PASS(tier) && t > p.release) back.push(litOf(p, t)); assert.ok(l.isGold === (tier === 'lucky' && t >= p.touch + p.lose), name + ' 金色'); }
  const end = at(p.duration, p, kind, full, 14, look);
  if (PASS(tier)) { assert.ok(end.reach >= 150, name + ' 没铺满 ' + end.reach); assert.equal(Math.max(end.head, end.back), need); assert.equal(end.isRivalOut, tier !== 'edge'); assert.equal(end.isRivalLit, tier === 'edge'); }
  else { assert.equal(end.reach, 0); assert.equal(end.lit, 0); assert.ok(end.ember > .99); assert.equal(end.head, p.reached, name + ' 断在哪儿就停在哪儿'); assert.ok(back.every(b => b === p.reached), name); assert.ok(!end.isRivalOut); } }
console.log(`不突跳、赢的铺满、输的断在那儿：${cells} 场 ${frames} 帧`);
