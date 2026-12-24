// 把 Dice/Die/Logic 里算骰子的几份 Swift 照原样换成 JS，给 Heft.mjs 用。换法在 swift.mjs，这里只补它不认得的几样写法。没有编译过 Swift。
// 照源码换过来真跑的：SRDieHeft（全部的数）、SRDieRigid.run（整段物理）、SRDieLaunch 的起手、SRDieYard。
// 手写的是向量、四元数、二十面体、打分和挑（SRQuat、SRDieGeometry、SRDiePlan.swift 的 SRDieJudge、SRDieSeek、SRDieTrack、SRDiePlan），一行对一行；数都从 SRDieHeft 读。
import fs from 'node:fs'; import {block, body, load, lend, close} from './swift.mjs';
const SRC = new URL('../../../Sources/L22StoryRun/Dice/', import.meta.url);
export const read = f => fs.readFileSync(new URL(f, SRC), 'utf8');
const ranges = s => s.replace(/(\d+\.\d+)\.\.\.(\d+\.\d+)/g, 'span($1, $2)');
/* ---------- 向量、四元数 ---------- */
export const V = (x, y, z) => ({x, y, z}), clamp = (v, a, b) => v < a ? a : v > b ? b : v, ease = t => { const u = clamp(t, 0, 1); return u * u * (3 - 2 * u); };
const dot = (a, b) => a.x * b.x + a.y * b.y + a.z * b.z, cross = (a, b) => V(a.y * b.z - a.z * b.y, a.z * b.x - a.x * b.z, a.x * b.y - a.y * b.x), length = a => Math.sqrt(dot(a, a)), unit = a => { const l = length(a); return l > 0 ? V(a.x / l, a.y / l, a.z / l) : a; };
export const M = {dot, cross, length, unit, clamp, ease, add: (a, b, k = 1) => V(a.x + b.x * k, a.y + b.y * k, a.z + b.z * k), sub: (a, b) => V(a.x - b.x, a.y - b.y, a.z - b.z), scale: (a, k) => V(a.x * k, a.y * k, a.z * k)};
export class Quat {
  constructor(x, y, z, w) { this.x = x; this.y = y; this.z = z; this.w = w; }
  static axis(a, t) { const s = Math.sin(t / 2); return new Quat(a.x * s, a.y * s, a.z * s, Math.cos(t / 2)); }
  static turn(u, v) { const c = cross(u, v), s = length(c), d = dot(u, v); return s < 1e-9 ? d > 0 ? new Quat(0, 0, 0, 1) : Quat.axis(V(1, 0, 0), Math.PI) : Quat.axis(unit(c), Math.atan2(s, d)); }
  times(b) { const a = this; return new Quat(a.w * b.x + a.x * b.w + a.y * b.z - a.z * b.y, a.w * b.y - a.x * b.z + a.y * b.w + a.z * b.x, a.w * b.z + a.x * b.y - a.y * b.x + a.z * b.w, a.w * b.w - a.x * b.x - a.y * b.y - a.z * b.z); }
  get inverse() { return new Quat(-this.x, -this.y, -this.z, this.w); }
  get normalized() { const l = Math.hypot(this.x, this.y, this.z, this.w); return new Quat(this.x / l, this.y / l, this.z / l, this.w / l); }
  rotate(v) { const {x, y, z, w} = this, tx = 2 * (y * v.z - z * v.y), ty = 2 * (z * v.x - x * v.z), tz = 2 * (x * v.y - y * v.x); return V(v.x + w * tx + y * tz - z * ty, v.y + w * ty + z * tx - x * tz, v.z + w * tz + x * ty - y * tx); }
  angle(o) { const d = this.inverse.times(o); return 2 * Math.atan2(Math.hypot(d.x, d.y, d.z), Math.abs(d.w)); }
  slerp(o, t) { let c = this.x * o.x + this.y * o.y + this.z * o.z + this.w * o.w, k = 1; if (c < 0) { k = -1; c = -c; } let p = 1 - t, q = t; if (c < .9995) { const a = Math.acos(c), s = Math.sin(a); p = Math.sin((1 - t) * a) / s; q = Math.sin(t * a) / s; } q *= k; return new Quat(this.x * p + o.x * q, this.y * p + o.y * q, this.z * p + o.z * q, this.w * p + o.w * q).normalized; }
}
/* ---------- 二十面体 ---------- */
const PHI = (1 + Math.sqrt(5)) / 2, VX = []; { const L = Math.hypot(1, PHI); for (const a of [1, -1]) for (const b of [PHI, -PHI]) VX.push(V(0, a / L, b / L), V(a / L, b / L, 0), V(b / L, 0, a / L)); }
const normals = JSON.parse(fs.readFileSync(new URL('../vectors/Die.json', import.meta.url), 'utf8')).normals.map(n => unit(V(...n)));
export const G = {radius: 2.05, gaze: .36, vertices: VX, inner: PHI * PHI / Math.sqrt(3) / Math.sqrt(PHI * PHI + 1), faces: normals.map((normal, i) => ({number: i + 1, normal})),
  drop: q => { let low = 0; for (const v of VX) low = Math.min(low, q.rotate(v).y); return -low; },
  facing(q, {eye}) { const e = q.inverse.rotate(eye); let a = -9, b = -9, i = 0, j = 0; for (const f of G.faces) { const d = dot(f.normal, e); if (d > a) { b = a; j = i; a = d; i = f.number; } else if (d > b) { b = d; j = f.number; } } return [i, j]; }};
export const camera = (width, height) => { const c = {width, height, push: 0, pan: 0, focal: 603 * Math.max(.72, height / 844), line: r => 200 + (height - 350) * r}; c.horizon = c.line(.1); c.distance = y => 9.6 * c.focal / Math.max(8, y - c.horizon); c.project = (d, x, h) => { const k = c.focal / d; return {x: width / 2 + x * k, y: c.horizon + (9.6 - h) * k, scale: k}; }; return c; };
export class Random { constructor(seed) { this.s = BigInt.asUintN(64, BigInt(seed)); } next() { const m = v => BigInt.asUintN(64, v); this.s = m(this.s + 0x9E3779B97F4A7C15n); let z = this.s; z = m((z ^ (z >> 30n)) * 0xBF58476D1CE4E5B9n); z = m((z ^ (z >> 27n)) * 0x94D049BB133111EBn); return z ^ (z >> 31n); } unit() { return Number(this.next() >> 11n) * 2 ** -53; } }
/* ---------- 照源码换过来的 ---------- */
const rigid = ranges(read('Die/Logic/SRDieRigid.swift')), math = {sin: Math.sin, cos: Math.cos, acos: Math.acos, abs: Math.abs, min: Math.min, max: Math.max, PI: Math.PI, Int: Math.trunc, range: (a, b) => Array.from({length: Math.max(0, b - a)}, (_, i) => a + i)};
lend(); Object.defineProperty(Number.prototype, 'squareRoot', {value() { return Math.sqrt(this); }, configurable: true, writable: true});
export const heft = load(ranges(read('Die/Logic/SRDieHeft.swift')), 'SRDieHeft', {span: (a, b) => ({lowerBound: a, upperBound: b}), SRDieHeft: () => null})();
/** 热的那一段：用到的名字当参数传进去，不套 with，跑得快 */
const hot = (code, names, args) => new Function(...Object.keys(names), `return function (${args}) { ${code} }`)(...Object.values(names));
const swap = (s, pairs) => { for (const [a, b] of pairs) { if (!s.includes(a)) throw Error('源码变了，找不到：' + a); s = s.replaceAll(a, b); } return s; };
const RATE = 240, EVERY = 2; export const FRAME = EVERY / RATE;
export class Scratch { constructor(seconds) { const f = n => new Float64Array(n), i = n => new Int32Array(n); this.limit = Math.trunc(seconds * RATE / EVERY) + 4; Object.assign(this, {track: f(this.limit * 7), motion: f(this.limit * 6), x: f(13), was: f(13), corners: Float64Array.from(VX.flatMap(v => [v.x, v.y, v.z])), world: f(36), planes: f(20), open: [], sides: 1, side: i(60), corner: i(60), goal: f(60), gaps: f(60), push: f(60), rubA: f(60), rubB: f(60), hits: [], peaks: []}); } rotation(i) { const t = this.track, o = i * 7; return new Quat(t[o + 3], t[o + 4], t[o + 5], t[o + 6]); } }
/* 物理那一段：每个函数照源码换过来，放在同一个作用域里。$o 是这一把的 launch、radius、walls、heft、seconds、top、guide */
const FNS = {energy: 'x, I, g', turn: 'x, t', fly: 'x, g, t', corners: 's, R', depth: 's, R', damp: 'x, I, g, more', bounce: 'u, plane', solve: 's, n, mu', lay: 'x', skipped: '', load: 'x', note: 's, k', fill: 's', run: 's'};
const plain = t => t.replace(/Self\.(rate|every|frame)\b/g, (_, k) => ({rate: '240.0', every: '2', frame: String(FRAME)})[k]).replace(/Self\./g, '').replace(/\b(launch|heft)\./g, '$o.$1.').replace(/\bwalls\b/g, '$o.walls').replace(/\bradius\b/g, '$o.radius').replace(/\bseconds\b/g, '$o.seconds').replace(/\b(top|guide)( != nil|\?\.)/g, '$o.$1$2').replace(/G\.\$o\./g, 'G.').replace(/Double\(/g, 'Number(').replace(/removeAll\(keepingCapacity: true\)/g, 'splice(0)').replace(/SRDieMath\.ease/g, 'ease').replace(/SRDie(Hit)?(End)?\(/g, '(').replace(/\bEnd\(/g, '(').replace(/DGVec3\(/g, 'V(').replace(/SRDieGeometry/g, 'G');
const LAY = 'x[9] = '; if (!body(rigid, 'lay').includes('SRQuat(from: down, to: DGVec3(0, -1, 0)) * q')) throw Error('lay 改了');
const layJS = `const q = new Quat(x[9], x[10], x[11], x[12]), down = G.faces.map(f => q.rotate(f.normal)).reduce((a, b) => b.y < a.y ? b : a), f = Quat.turn(down, V(0, -1, 0)).times(q).normalized; x[9] = f.x; x[10] = f.y; x[11] = f.z; x[12] = f.w; x[1] = G.inner * $o.radius; for (let i = 3; i < 9; i++) x[i] = 0;`;
const engine = new Function(...Object.keys(math), 'G', 'ease', 'V', 'Quat', 'let $o; ' + Object.entries(FNS).map(([k, a]) => `function ${k}(${a}) { ${k === 'lay' ? layJS : block(plain(body(rigid, k)))} }`).join('\n') + '\nreturn {run(o, s) { $o = o; return run(s); }, fill(o, s) { $o = o; fill(s); }};')(...Object.values(math), G, ease, V, Quat);
const runJS = engine.run, flyJS = engine.fill;
/** o：{launch, radius, walls, heft, seconds, top} */
const whole = o => ({radius: G.radius, heft, seconds: 4, top: null, guide: null, ...o});
export const run = (o, s) => runJS(whole(o), s), fly = (o, s) => flyJS(whole(o), s);

const after = (src, head) => { const i = src.indexOf(head); if (i < 0) throw Error('没有 ' + head); const a = src.indexOf('{', close(src, src.indexOf('(', i))); return src.slice(a + 1, close(src, a)); };
const yardJS = hot(block(swap(after(rigid, 'init(camera: DGCamera, near'), [['self.near', 'o.near'], ['self.far', 'o.far'], ['DGCamera.eye', '9.6'], ['?? eye', '?? eye'], ['Wall(', '('], ['focal = f', 'o.focal = f'], ['        width = ', '        o.width = '], ['horizon = hz', 'o.horizon = hz'], ['walls = [', 'o.walls = [']])), {...math}, 'camera, near, far, o');
export class Yard { constructor(c, near, far) { yardJS(c, near, far, this); this.walls = this.walls.map(w => ({...w})); } get middle() { return (this.near + G.radius + this.far) / 2; } half(d, {radius}) { return this.width / 2 * d / this.focal - radius - 16 * d / this.focal; } ceiling(d, {radius, brow}) { return 9.6 - (brow - this.horizon) * d / this.focal - radius * 1.04; } }
{ const has = t => { if (!rigid.includes(t)) throw Error('SRDieYard 改了：' + t); }; has('{ (near + SRDieGeometry.radius + far) / 2 }'); has('{ width / 2 * d / focal - radius - 16 * d / focal }'); has('{ DGCamera.eye - (brow - horizon) * d / focal - radius * 1.04 }'); }
const launchJS = hot(block(swap(after(rigid, 'init(_ t: SRDieThrow'), [['typealias M = SRDieMath', ''], ['func u() -> Double { Double.random(in: 0..<1, using: &r) * 2 - 1 }', ''], ['SRDieGeometry', 'G'], ['.isFinite', '.finite'], ['DGVec3(', 'V('], ['velocity = V', 'o.velocity = V'], ['spin = M', 'o.spin = M'], ['velocity.z, 0, -velocity.x', 'o.velocity.z, 0, -o.velocity.x'], ['position = p\n', 'o.position = p\n'], ['rotation = t', 'o.rotation = t'], ['power = pw', 'o.power = pw']])), {...math, G, M, V}, 't, yard, heft, u, o');
Object.defineProperty(Number.prototype, 'finite', {get() { return Number.isFinite(+this); }, configurable: true});
export const launch = (t, yard, r, h = heft) => { const o = {}; launchJS({...t, start: {...t.start}}, yard, h, () => r.unit() * 2 - 1, o); return o; };

/* ---------- SRDieJudge ---------- */
const byNumber = [null, ...G.faces], eyeAt = az => V(Math.sin(az) * Math.cos(G.gaze), Math.sin(G.gaze), Math.cos(az) * Math.cos(G.gaze)), wrap = a => Math.atan2(Math.sin(a), Math.cos(a)), off = (v, r) => Math.max(0, r.lowerBound - v, v - r.upperBound);
export const front = (q, p) => G.facing(q, {eye: eyeAt(Math.atan2(-p.x, -p.z))})[0];
export function overlap(o, x, d) { let m = 0; for (const a of o.avoid) { const s = o.camera.project(d, x, G.inner * G.radius); m = Math.max(m, a.radius + G.radius * s.scale + 6 - Math.hypot(s.x - a.x, s.y - a.y)); } return m; }
export function place(o, x, d) { const y = o.yard, near = y.near + G.radius, far = Math.max(near, y.far), half = q => Math.max(0, y.half(q, {radius: G.radius})), d0 = clamp(d, near, far), x0 = clamp(x, -half(d0), half(d0)); if (!(overlap(o, x0, d0) > 0)) return {x: x0, d: d0}; let best = 1e9, out = {x: x0, d: d0}; for (let j = 0; j <= 20; j++) { const q = near + Math.max(0, y.far - near) * j / 20, h = half(q); for (let i = 0; i <= 20; i++) { const p = -h + 2 * h * i / 20, m = Math.hypot(p - x, q - d) + overlap(o, p, q) * 9; if (m < best) { best = m; out = {x: p, d: q}; } } } return out; }
export function look(o, end, s, standing) {
  const x = end.position.x, d = -end.position.z, az = Math.atan2(-x, d), die = 2 * G.radius, h = o.heft, y = o.yard;
  const lap = Math.max(0, overlap(o, x, d)), side = Math.max(0, Math.abs(x) - Math.max(0, y.half(d, {radius: G.radius}))), deep = Math.max(0, y.near + G.inner * G.radius - .1 - d, d - y.far - h.spare); let worse = 0; for (let i = 1; i < s.peaks.length; i++) if (s.peaks[i].height >= s.peaks[i - 1].height) worse++;
  const n = end.rotation.rotate(byNumber[front(end.rotation, end.position)].normal), skew = Math.abs(wrap(Math.atan2(n.x, n.z) - az)); let bad = (lap > 0 ? .5 : 0) + lap * .1 + side + deep * .5 + worse * 6 + (end.calm ? 0 : 9) + Math.max(0, skew - h.skew) * 4 + (Math.abs(n.y - 1 / 3) > .05 ? 3 : 0);
  if (standing) bad += end.fall > 0 ? off(end.fall, h.spell) : 3; else bad += off(end.time + h.push, h.length) * 1.5 + off((s.peaks[1]?.height ?? 0) / die, h.second) * 5 + off((s.peaks[2]?.height ?? 0) / die, h.third) * 5;
  return {score: bad + skew * .4 + s.hits.filter(q => q.plane > 0).length * .1, fits: bad === 0, skew};
}
/* ---------- SRDieTrack ---------- */
export class Track {
  constructor(l, end, s, v) { Object.assign(this, {launch: l, duration: end.time, fall: end.fall, count: end.count, calm: end.calm, score: v.score, fits: v.fits, skew: v.skew}); this.track = s.track.slice(0, end.count * 7); this.motion = s.motion.slice(0, end.count * 6); const real = s.hits.filter(h => h.time > .05 && h.time <= end.time), ground = real.find(h => h.plane === 0), most = Math.max(1, ground?.force ?? 1); let last = 1; this.hits = real.map(h => ({time: h.time, strength: last = Math.min(last, h.force / most), wall: h.plane > 0, speed: h.speed, x: h.x, z: h.z})); this.peaks = s.peaks.map(p => ({time: p.time, height: p.height / 2 / G.radius})); this.firstHit = ground?.time ?? this.duration; this.apex = this.peaks[0]?.time ?? 0; }
  quat(i) { const t = this.track, o = i * 7; return new Quat(t[o + 3], t[o + 4], t[o + 5], t[o + 6]); }
  pose(at) { const x = clamp(at, 0, this.duration) / FRAME, i = Math.max(0, Math.min(this.count - 2, Math.trunc(x))), k = clamp(x - i, 0, 1), t = this.track, a = i * 7, b = a + 7, m = j => t[a + j] + (t[b + j] - t[a + j]) * k; return {position: V(m(0), m(1), m(2)), rotation: this.quat(i).slerp(this.quat(i + 1), k)}; }
}
/* ---------- SRDiePush：手推的那一小会儿 ---------- */
export class Push { constructor(from, thrown, yard, h = heft) { const calm = {...h, stray: 0, vary: 0}, r = new Random(0); let at = {...thrown}, go = launch(at, yard, r, calm); this.seconds = h.push; for (let i = 0; i < 6; i++) { at = {...at, start: M.add(from.position, M.add(from.velocity, go.velocity), h.push / 2)}; go = launch(at, yard, r, calm); } Object.assign(this, {from, velocity: go.velocity, spin: go.spin, power: go.power}); }
  pose(t) { const u = clamp(t, 0, this.seconds), f = this.from; let q = f.rotation, s = 0; while (s < u - 1e-9) { const d = Math.min(1 / RATE, u - s), w = M.add(f.spin, M.sub(this.spin, f.spin), (s + d / 2) / this.seconds), l = length(w); if (l > 1e-9) q = Quat.axis(M.scale(w, 1 / l), l * d).times(q); s += d; } return {position: M.add(M.add(f.position, f.velocity, u), M.sub(this.velocity, f.velocity), u * u / 2 / this.seconds), rotation: q.normalized}; } }
/* ---------- SRDieSeek ---------- */
export class Seek {
  constructor(thrown, c, avoid, h = heft) { Object.assign(this, {thrown, camera: c, avoid, heft: h}); this.yard = new Yard(c); this.yard.walls[2].offset = -this.yard.far - 1.8 - h.spare; this.yard.lane = 1e9; if (avoid.length) this.yard.lane = place(this, 0, this.yard.middle).x; this.paper = new Scratch(4); }
  seed(a, b, k) { return BigInt.asUintN(64, BigInt(a) + BigInt(b) * BigInt(k)); }
  toss(seed, tries) { const h = this.heft, s = this.paper, loose = {second: {lowerBound: h.second.lowerBound * .5, upperBound: h.second.upperBound * 1.3}, third: {lowerBound: h.third.lowerBound * .3, upperBound: h.third.upperBound * 1.5}}; let best = null, i = 0, j = 0;
    const one = (r, guide) => { const l = launch(this.thrown, this.yard, r, h), o = {launch: l, walls: this.yard.walls, heft: h, guide}, end = run(o, s); if (guide && !end.calm) return; const v = look(this, end, s, false); if (!best || v.score < best.score) { fly(o, s); best = new Track(l, end, s, v); } };
    while (i < tries && (!best || !best.fits || best.score > h.fine)) { one(new Random(this.seed(seed, i, 7919)), i % 6 === 5 ? loose : h); i++; }
    while (!best || j < 12 && !best.fits && best.score > 2) one(new Random(this.seed(seed, j++, 104729)), null);
    best.tries = i + j; return best; }
  standing(track, seed, tries) { const at = track.pose(track.firstHit).position, h = this.heft, s = new Scratch(6); let best = null, i = 0; while (i < tries && (!best || !best.fits || best.score > h.fine)) { const r = new Random(this.seed(seed, i, 7919)), u = () => r.unit() * 2 - 1, way = u() < 0 ? -1 : 1, spin = way * h.top * (1 + u() * .08); const top = {spin, turns: 3, x: clamp(-at.x * .4, -1.5, 1.5) + u(), z: clamp(-this.yard.middle - at.z, -2, 2) + u()}, o = {launch: track.launch, walls: this.yard.walls, heft: h, seconds: 6, top}, end = run(o, s), v = look(this, end, s, true); if (!best || v.score < best.score) { fly(o, s); best = new Track(track.launch, end, s, v); } i++; } best.tries = i; return best; }
}

/* ---------- SRDiePlan：换编号 ---------- */
const basis = (r, u, n) => { const t = r.x + u.y + n.z; if (t > 0) { const s = Math.sqrt(t + 1) * 2; return new Quat((u.z - n.y) / s, (n.x - r.z) / s, (r.y - u.x) / s, s / 4); } if (r.x > u.y && r.x > n.z) { const s = Math.sqrt(1 + r.x - u.y - n.z) * 2; return new Quat(s / 4, (u.x + r.y) / s, (n.x + r.z) / s, (u.z - n.y) / s); } if (u.y > n.z) { const s = Math.sqrt(1 + u.y - r.x - n.z) * 2; return new Quat((u.x + r.y) / s, s / 4, (n.y + u.z) / s, (n.x - r.z) / s); } const s = Math.sqrt(1 + n.z - r.x - u.y) * 2; return new Quat((n.x + r.z) / s, (n.y + u.z) / s, s / 4, (r.y - u.x) / s); };
const frame = f => { const c = VX.reduce((a, v) => dot(v, f.normal) > dot(a, f.normal) + 1e-9 ? v : a), u = unit(M.add(c, f.normal, -dot(c, f.normal))); return basis(cross(u, f.normal), u, f.normal); };
export class Plan { constructor(track, face, now = 0) { const end = track.pose(track.duration), f = byNumber[front(end.rotation, end.position)]; this.track = track; this.face = face; this.since = Math.max(track.firstHit, now); const up = V(0, 1, 0), best = [0, 1, 2].map(k => Quat.axis(f.normal, k * 2 * Math.PI / 3).times(frame(f))).reduce((a, b) => end.rotation.times(b).rotate(up).y > end.rotation.times(a).rotate(up).y ? b : a); this.relabel = best.times(frame(byNumber[face]).inverse).normalized; }
  pose(t) { const r = this.track.pose(t); return {position: r.position, rotation: r.rotation.times(this.relabel).normalized}; } shown(t) { return t < this.since ? this.track.pose(t) : this.pose(t); } }
