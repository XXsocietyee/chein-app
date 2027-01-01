// 宠物模式立体东西的 node 版：和 Pet/Art/Logic/*.swift 一段对一段，函数名一样，跑同一份考题。它验的是规则，不等于 Swift 测试通过。
// 用法：node CheinUI/Checks/dice/node/PetArt.mjs
//      node …/PetArt.mjs --export <小程序 pages/playrun> <网页 proto/run/site> <tools/run-assets/pet-props>   真的跑一遍小程序的 things、parts、move、art、cam，重新导出标准答案
import fs from 'node:fs'; import assert from 'node:assert/strict'; import {createRequire} from 'node:module'; import {fileURLToPath} from 'node:url'; import path from 'node:path';
const here = p => fileURLToPath(new URL(p, import.meta.url)), file = here('../vectors/PetArt.json'), root = '../../../Sources/L22StoryRun/Pet/', src = n => fs.readFileSync(here(root + n), 'utf8');
const {sin, cos, abs, min, max, hypot, atan2, exp, PI} = Math, clamp = (v, a, b) => min(b, max(a, v));

/* ================= 从小程序导出 ================= */
if (process.argv[2] === '--export') {
  const req = createRequire(import.meta.url), run = path.resolve(process.argv[3]), D = run + '/components/run-pet-mode/', site = path.resolve(process.argv[4]), pics = path.resolve(process.argv[5]);
  const T = req(D + 'things.js'), P = req(D + 'parts.js'), M = req(D + 'move.js'), A = req(D + 'art.js'), C = req(D + 'cam.js'), out = {base: A.BASE, set: A.SET, things: {}, layers: P.PARTS, ratio: P.RATIO, held: P.HELD, face: T.O.clock.face};
  for (const k in T.O) { const {face, spin, ...q} = T.O[k]; out.things[k] = {...q, ...(spin ? {axis: spin, spin: T.SPIN[k]} : {})}; }
  out.files = Object.fromEntries(['paper', 'snow', 'night', 'pic'].map(s => [s, fs.readdirSync(pics + '/' + s).filter(f => f.endsWith('.webp')).map(f => f.slice(0, -5)).sort()]));
  out.src = ['paper', 'survival', 'cyber', 'stardust'].flatMap(l => ['o:clock', 'p:rope', 'c:card', 'x:cookie'].map(id => [l, id, A.src({}, id, l)]));
  out.item = [...Object.keys(P.RATIO)].filter(k => !k.startsWith('x:')).map(k => [k.slice(2), T.itemImg(k.slice(2))]);
  const mvs = [{}, {a: 1.1, v: 5}, {a: -2.6, v: 9}, {a: 4.4, v: 2, down: 1}, {hits: 1, hand: .8}, {open: .5}, {open: 1, lift: 1}, {lift: .4, a: .35}, {talk: 1}], seqs = [[], [[1 / 60, 12]], [[1 / 30, 45]]];
  const fill = l => ({pic: l.pic, x: l.x, y: l.y, w: l.w, px: l.px, py: l.py, rot: l.rot || 0, dx: l.dx || 0, dy: l.dy || 0, sx: l.sx ?? 1, sy: l.sy ?? 1, alpha: l.alpha ?? 1}), date = new Date(2026, 0, 1, 15, 20, 30);
  out.hours = 15 + 20 / 60 + 30 / 3600; out.moves = [];
  for (const id in P.PARTS) mvs.forEach((mv, i) => { const m = M.create(); for (const [dt, n] of seqs[i % 3].length ? seqs[i % 3] : [[.05, 1]]) for (let j = 0; j < n; j++) M.step(m, mv, dt); [false, true].forEach(still => { if (still && i % 2) return; const t = .37 + i * .83, r = M.draw(id, m, mv, {t, date, still}); out.moves.push({id, mv, steps: seqs[i % 3].length ? seqs[i % 3][0] : [.05, 1], t, still, m: {...m}, rot: r.rot, k: r.k, layers: r.layers.map(fill)}); }); });
  /* 摆在屏幕哪里：用小程序自己的 put / box，地平线换成 App 的那一行 */
  out.boxes = []; for (const [w, h] of [[375, 667], [393, 852], [402, 874], [440, 956]]) for (const [id, d, x] of [['clock', 27, 1.4], ['tree', 60, 2.4], ['gate', 27, 0], ['mailbox', 157, 2.4]]) { const c = C.make(w, h), o = T.O[id], g = T.fit(o, id); c.hor = 200 + (h - 350) * .1; c.foot = 200 + (h - 350) * .99; c.d1 = C.EYE * c.f / (c.foot - c.hor); const b = C.box(c, C.put(c, d, x + g.dx * o.k, g.y * o.k, g.w * o.k, g.h * o.k)); out.boxes.push({w, h, id, d, x, box: [b.left, b.top, b.w, b.h]}); }
  /* 影子、头顶那张纸：公式从网页源码里抠出来，原样算 */
  const js = fs.readFileSync(site + '/play3d.js', 'utf8'), pick = (re, n) => { const m = js.match(re); assert(m, '网页里找不到 ' + n); return m[1]; };
  out.soft = [...pick(/const soft = \(\) =>(.*?)x\.fillStyle = g/, 'soft').matchAll(/addColorStop\((\S+), '(.*?)'\)/g)].map(m => [+m[1], m[2] === '#fff' ? 1 : +m[2].match(/([\d.]+)\)$/)[1]]);
  out.shade = Object.fromEntries([['paper', 'paper'], ['survival', 'snow'], ['cyber', 'city'], ['stardust', 'space']].map(([l, g]) => [l, new RegExp(`\\n  ${g}: \\{[^\\n]*?so: 0,`).test(js) ? null : js.match(new RegExp(`\\n  ${g}: \\{[^\\n]*?sh: '(#\\w+)'`))[1]]));
  out.sole = new Function('q', 'z', 'return [' + pick(/q\.sh\.scale\.set\((.*?)\);/, '影子') + ']')({o: {w: 10}}, .8); out.soleAlpha = +pick(/prop = \{o, gr, sh: blob\((.*?)\)/, '影子多深');
  const cy = new Function('sf', 'return ' + pick(/card\.position\.y = (.*?);/, '纸多高')), cr = new Function('now', 'swing', 'return ' + pick(/card\.rotation\.z = (.*?);/, '纸歪多少')), top = +pick(/top = PU \* (\.\d+);/, '绕哪儿晃');
  out.cap = []; for (const swing of [0, .3, -.6]) for (const fur of [0, -.07, .1]) for (const time of [0, .9]) { const y = cy({dy: fur}), a = cr(time * 1000, swing); out.cap.push({swing, fur, time, y: y * cos(swing) + top * (1 - cos(swing)), x: -y * sin(swing) + sin(swing) * top, lean: -a, angle: -(a + swing)}); }
  const n = o => JSON.stringify(o, (k, v) => typeof v === 'number' ? +v.toFixed(9) : v);
  fs.writeFileSync(file, '{\n' + Object.entries(out).map(([k, v]) => ` "${k}": ` + (k === 'moves' || k === 'boxes' || k === 'cap' ? '[\n  ' + v.map(n).join(',\n  ') + '\n ]' : n(v))).join(',\n') + '\n}\n'); console.log('导出', out.moves.length, '个动作,', fs.statSync(file).size, '字节'); process.exit(0);
}

/* ================= Swift 里的表，直接从源码读 ================= */
const table = src('Art/Logic/SRPetArtTable.swift'), num = s => +s, things = {}, smalls = {}, heldHeights = {};
for (const m of table.matchAll(/"(\w+)": SRPetArtThing\((.*?), picture: \.init\((.*?)\)(?:, layers: \[(.*?)\n        \])?\)/gs)) { const f = Object.fromEntries(m[2].split(', ').map(q => q.split(': ')).map(([k, v]) => [k, v[0] === '"' ? v.slice(1, -1) : num(v)])); things[m[1]] = {...f, picture: m[3].split(', ').map(num), layers: [...(m[4] || '').matchAll(/\.init\("(\w+)", (.*?)\)/g)].map(l => [l[1], ...l[2].split(', ').map(num)])}; }
for (const m of table.matchAll(/"([pcx]:[\w-]+)": SRPetArtSmall\(ratio: ([\d.]+), height: ([\d.]+)(?:, rise: ([\d.]+))?\)/g)) smalls[m[1]] = {ratio: +m[2], height: +m[3], rise: +(m[4] || 0)};
for (const m of table.split('heldHeights: [String: Double] = [')[1].matchAll(/"(\w+)": ([\d.]+)/g)) heldHeights[m[1]] = +m[2];
const base0 = src('Art/Logic/SRPetArtSource.swift').match(/static let base = "(.*?)"/)[1];

/* ---- SRPetArtSource ---- */
const lighting = l => ({paper: 'paper', survival: 'snow', cyber: 'night', stardust: 'night'})[l], thingOf = c => c.startsWith('o:') ? things[c.slice(2)] : undefined, has = c => !!(smalls[c] || thingOf(c));
const fileOf = (c, l) => !has(c) ? null : l == null ? c.replace(':', '-') : c.replace(':', '-') + '-' + (l === 'reel2' ? 'reel' : l), buttonFile = c => c.startsWith('x:') || !has(c) ? null : thingOf(c)?.layers.length ? fileOf(c) + '-all' : fileOf(c);
const url = (f, s) => `${base0}${s}/${f}.webp`, files = c => has(c) ? [...new Set([fileOf(c), ...(thingOf(c)?.layers || []).map(l => fileOf(c, l[0]))])] : [], itemCode = n => has('c:' + n) ? 'c:' + n : 'p:' + n;

/* ---- SRPetArtMotion / SRPetArtMove ---- */
const Play = (o = {}) => ({turned: 0, speed: 0, isDown: false, hits: 0, minute: null, hour: null, open: 0, lift: 0, isTalking: false, ...o}), Motion = () => ({isDown: false, hits: 0, swing: 0, press: 0, knock: 0, eyes: 0, beam: 0, open: 0});
function step(m, play, dt) {
  if (!(dt > 0)) return; const v = abs(play.speed), fade = (v, r, e) => { const n = v * exp(-dt * r); return n < e ? 0 : n; }, follow = (v, to, r, e) => { const n = v + (to - v) * (1 - exp(-dt * r)); return n < e ? 0 : n; };
  if (play.isDown && !m.isDown || play.hits > m.hits) m.swing = m.press = m.knock = 1; m.isDown = play.isDown; m.hits = play.hits;
  m.swing = fade(m.swing, 1.4, .004); m.press = fade(m.press, 6, .004); m.knock = fade(m.knock, 12, .01);
  if (m.isDown || play.isTalking) { m.eyes = 1; m.beam = .34; } else { m.eyes = follow(m.eyes, max(min(1, v / 7), play.open > 0 ? 1 : 0), 6, .01); m.beam = follow(m.beam, max(min(1, v / 8) * .34, play.open > 0 ? .3 : 0), 5, .005); }
  m.open = follow(m.open, play.open, 9, .002);
}
const YAW = .35, SIDE = sin(YAW), FRONT = cos(YAW), hands = h0 => { const h = h0 % 12, w = Math.floor(h); return {minute: (h - w) * 2 * PI, hour: h * PI / 6}; };
function Input(motion, play, time, hours, still, picture) { const m = {...motion}, p = {...play}; if (still) { m.swing = m.press = m.knock = 0; p.turned = p.speed = 0; } p.speed = abs(p.speed); const c = hands(hours); return {motion: m, play: p, time: still ? 0 : time, still, minute: play.minute ?? c.minute, hour: play.hour ?? c.hour, width: picture[0], height: picture[1]}; }
function whole(id, q) { const scale = id === 'gate' ? 1 - q.motion.knock * .02 : 1; return {angle: q.still ? 0 : id === 'boat' ? sin(q.time * 1.1) * .02 : id === 'doll' ? -sin(q.time * 1.3) * .025 : 0, scale}; }
function poses(id, layer, q) {
  const p = {angle: 0, dx: 0, dy: 0, scaleX: 1, scaleY: 1, alpha: 1}, a = q.play.turned, v = q.play.speed, both = s => { p.scaleX = p.scaleY = s; };
  switch (id + '.' + layer) {
    case 'gramo.arm': case 'well.arm': p.angle = atan2(-SIDE * sin(a), cos(a)); p.scaleY = hypot(SIDE * sin(a), cos(a)); break;
    case 'gramo.grip': case 'well.grip': { const r = id === 'well' ? 1.6 : 1.42; p.dx = SIDE * r * sin(a) / q.width; p.dy = r * (cos(a) - 1) / q.height; break; }
    case 'gramo.horn': both(1 + sin(q.time / .07) * .012 * min(2, v / 4)); break;
    case 'gramo.shine': { const f = -a * .7; p.dx = 1.6 * sin(f) / q.width; p.dy = .16 * (cos(f) - 1) / q.height; break; }
    case 'telegraph.lever': p.angle = q.motion.isDown ? .125 : 0; break; case 'telegraph.lamp': p.alpha = q.motion.isDown ? 1 : 0; break;
    case 'clock.hour': p.angle = q.hour; break; case 'clock.min': p.angle = q.minute; break; case 'clock.bell': p.angle = sin(q.time * 9) * .55 * q.motion.swing; break;
    case 'sign.a': case 'sign.b': { const c = cos(a - YAW); if ((layer === 'a') !== c >= 0) return []; p.scaleX = max(.04, abs(c)); break; }
    case 'gate.left': p.scaleX = cos(YAW + q.motion.open * 1.3) / FRONT; break; case 'gate.right': p.scaleX = cos(YAW - q.motion.open * 1.3) / FRONT; break;
    case 'tree.crown': p.angle = -sin(q.time * .9) * .012; break;
    case 'safe.dial': p.angle = a; break; case 'safe.wheel': p.angle = -a * .3; break;
    case 'well.bucket': p.dy = -min(1, q.play.lift) * 4.4 / q.height; break; case 'well.rope': p.scaleY = max(.02, 1 - min(1, q.play.lift) * 4.4 / 5.1); break;
    case 'meter.knob': case 'radio.knob': p.angle = a; break;
    case 'meter.mark': { const c = cos(a - YAW); if (!(c > .05)) return []; p.dx = 1.75 * (sin(a - YAW) + SIDE) / q.width; p.scaleX = c / FRONT; break; }
    case 'radio.needle': { const x = -1.7 * sin(a * .5) * FRONT; p.dx = x / q.width; p.dy = x * .07 / q.height; break; }
    case 'radio.horn': both(q.motion.isDown ? 1.1 : 1 + sin(q.time / .06) * .03 * min(1, v / 4)); break;
    case 'boat.smoke': return [0, 1, 2].map(i => { const u = (q.time * .3 + i / 3) % 1, s = (.4 + u) * (.7 + i * .3); return {...p, dx: -u * 2.6 / q.width, dy: -u * 3.6 / q.height, scaleX: s, scaleY: s, alpha: .55 * (1 - u)}; }).filter(e => e.alpha > .01);
    case 'seal.stamp': p.dy = -sin(q.motion.press * PI) * 3.4 / q.height; break;
    case 'projector.reel': case 'projector.reel2': p.angle = a; break; case 'projector.beam': p.alpha = q.motion.beam; break;
    default: if (id === 'robot') return robot(layer, q, p);
  }
  return p.alpha > .01 ? [p] : [];
}
function robot(layer, q, p) {
  const u = min(1, q.play.speed / 7), look = sin(q.time / .42) * u * .4, pick = Math.floor(look / .2 + .5) + 2, y = (pick - 2) * .2 - YAW;
  if (layer === 'key') p.scaleY = max(.18, abs(cos(q.play.turned))); else if (layer === 'left') p.scaleY = cos(sin(q.time / .16) * u * .7); else if (layer === 'right') p.scaleY = cos(sin(q.time / .16 + PI) * u * .7);
  else if (layer === 'eye') return q.motion.eyes > .02 ? [-1, 1].map(s => ({...p, dx: (s * cos(y) + 1.85 * sin(y) + FRONT + 1.85 * SIDE) / q.width, scaleX: cos(y), alpha: q.motion.eyes * .8})).filter(e => e.alpha > .01) : []; else if (layer !== 'head' + pick) return [];
  return [p];
}

/* ---- DGCamera、SRPetArtMatrix、SRPetArtPlan ---- */
const Cam = (width, height) => { const focal = 603 * max(.72, height / 844), line = r => 200 + (height - 350) * r, horizon = line(.1); return {width, height, focal, line, horizon, push: 0, distance: y => 9.6 * focal / max(8, y - horizon), project: (d, x, y = 0) => { const k = focal / max(.5, d); return {x: width / 2 + x * k, y: horizon + (9.6 - y) * k, scale: k}; }}; };
const mat = (a, b, c, d, tx, ty) => ({a, b, c, d, tx, ty, moved: (x, y) => mat(a, b, c, d, a * x + c * y + tx, b * x + d * y + ty), scaled: (x, y) => mat(a * x, b * x, c * y, d * y, tx, ty), turned: r => { const s = sin(r), k = cos(r); return mat(a * k + c * s, b * k + d * s, c * k - a * s, d * k - b * s, tx, ty); }, at: (x, y) => [a * x + c * y + tx, b * x + d * y + ty]});
const Shadow = {standing: (t, scale) => ({width: t.width * scale * .62, depth: 3.6 * scale, alpha: .5}), falling: h => { const k = clamp(1.3 - h / 16, .3, 1.2); return {width: k * 1.2, depth: k * .5, alpha: .26}; }, ball: h => { const k = clamp(.9 - h / 12, .3, .9); return {width: k, depth: k, alpha: .4}; }, stops: [[0, 1], [.35, .55], [1, 0]], color: l => ({paper: '#4a3110', survival: '#2c4664', cyber: '#000000', stardust: null})[l]};
const Item = (code, spot, o = {}) => ({code, spot, height: 0, scale: 1, angle: 0, spin: 0, alpha: 1, bump: 0, shadow: null, play: Play(), motion: Motion(), mark: 0, floats: false, ...o});
const settled = p => ({...Motion(), isDown: p.isDown, hits: p.hits, open: clamp(p.open, 0, 1)}), progress = (v, done) => { const u = done ? 1 : clamp(v, 0, 1); return Play({open: u, lift: u}); };
const standing = (name, spot, {size = 1, play = Play(), motion} = {}) => { const t = things[name]; if (!t) return null; const z = t.scale * size; return Item('o:' + name, spot, {scale: z, shadow: Shadow.standing(t, z), play, motion: motion || settled(play), floats: true}); };
const haze = d => 1 - min(.8, max(0, (d - 70) / 230)), order = (items, pet, half) => items.map((_, i) => i).filter(i => (pet == null || items[i].spot.distance >= pet) === (half === 'behind')).sort((a, b) => items[b].spot.distance - items[a].spot.distance || a - b);
const drawable = (it, c) => it.spot.distance - c.push > 1 && it.scale > 0 && it.alpha > .01;
function sheets(it, cam, look, time, hours = 0, still = false) {
  if (!drawable(it, cam) || !has(it.code)) return []; const up = it.height + (it.floats && look === 'stardust' && !still ? sin(time / 1.5) * .4 : 0), foot = cam.project(it.spot.distance, it.spot.x, up), k = foot.scale * it.scale, alpha = min(1, it.alpha) * haze(it.spot.distance), bump = still ? 0 : it.bump, base = fileOf(it.code);
  let m = mat(1, 0, 0, 1, foot.x, foot.y).scaled(1 + bump * .08, 1 - bump * .1); const s = smalls[it.code];
  if (s) { m = m.turned(it.angle).moved(0, -s.rise * k); if (it.spin) { const c = cos(it.spin); m = m.scaled(abs(c) < .12 ? (c < 0 ? -.12 : .12) : c, 1); } return [{file: base, matrix: m, width: s.height * s.ratio * k, pivotX: .5, pivotY: .5, alpha}]; }
  const t = thingOf(it.code), id = it.code.slice(2), q = Input(it.motion, it.play, time, hours, still, t.picture), g = whole(id, q); m = m.scaled(g.scale, g.scale).turned(it.angle + g.angle);
  const w = t.picture[0] * k, h = t.picture[1] * k, left = t.picture[2] * k - w / 2, top = -t.picture[3] * k - h, out = [{file: base, matrix: m.moved(left + w / 2, top + h / 2), width: w, pivotX: .5, pivotY: .5, alpha}];
  t.layers.forEach(([n, x, y, lw, px, py]) => poses(id, n, q).forEach(p => out.push({file: fileOf(it.code, n), matrix: m.moved(left + (x + p.dx) * w, top + (y + p.dy) * h).turned(p.angle).scaled(p.scaleX, p.scaleY), width: lw * w, pivotX: px, pivotY: py, alpha: alpha * p.alpha}))); return out;
}
function shadow(it, cam, look) { const s = it.shadow; if (!s || !Shadow.color(look) || !drawable(it, cam)) return null; const d = it.spot.distance, near = cam.project(d - min(s.depth, max(0, d - cam.push - 1)), it.spot.x), far = cam.project(d + s.depth, it.spot.x), mid = cam.project(d, it.spot.x); return {x: mid.x, y: (near.y + far.y) / 2, halfWidth: max(2, s.width * mid.scale), halfHeight: max(1, (near.y - far.y) / 2), alpha: s.alpha * min(1, it.alpha) * haze(d)}; }

/* ---- SRPetArtCap ---- */
const ABOVE = .985 - .98, cap = ({tall, fur = 0, swing = 0, time = 0, still = false}) => { const high = tall + ABOVE + fur * .3, lean = swing * .3 - (still ? 0 : sin(time / .7) * .04); return {x: (.82 - high) * sin(swing), y: high * cos(swing) + .82 * (1 - cos(swing)), lean, angle: lean - swing}; };
const capItem = (c, code, spot, size, lift = 0, mark = 0) => Item(code, {distance: spot.distance + .02, x: spot.x + c.x * size}, {height: c.y * size + lift, scale: .2 * size, angle: c.angle, mark});
/* ---- SRPetArtDetail、SRPetArtCache ---- */
const need = (px, native) => px <= native / 4 ? 4 : px <= native / 2 ? 2 : 1;
const Cache = () => { const held = new Map(); let bytes = 0; const drop = (before, limit) => { const out = []; for (const [f, o] of [...held].filter(q => q[1].used < before).sort((a, b) => a[1].used - b[1].used || (a[0] < b[0] ? -1 : 1))) { if (bytes <= limit) break; held.delete(f); bytes -= o.bytes; out.push(f); } return out; }; return {held, get bytes() { return bytes; }, use(f, frame) { if (held.has(f)) held.get(f).used = frame; }, add(f, size, frame) { bytes += size - (held.get(f)?.bytes || 0); held.set(f, {bytes: size, used: frame}); return bytes > 12e6 ? drop(frame - 1, 12e6) : []; }, trim: frame => drop(frame - 1, 0)}; };
export {Cam, Item, Play, Motion, Shadow, standing, progress, sheets, shadow, order, cap, capItem, smalls, things, itemCode, buttonFile, lighting, step};

/* ================= 跑考题 ================= */
if (path.resolve(process.argv[1] || '') === fileURLToPath(import.meta.url)) {
  const V = JSON.parse(fs.readFileSync(file, 'utf8')); let n = 0; const near = (a, b, e, why) => { n++; assert(abs(a - b) <= e, `${why}: ${a} ≠ ${b}`); }, eq = (a, b, why) => { n++; assert.deepEqual(a, b, why); }, test = (name, f) => { const was = n; f(); console.log('✓', name, n - was); };
  test('东西的表和小程序逐项一样', () => { eq(Object.keys(things).sort(), Object.keys(V.things).sort(), '少了东西'); for (const k in V.things) { const a = things[k], b = V.things[k]; eq([a.width, a.height, a.shift, a.scale, a.top, a.mouth, a.spin], [b.w, b.h, b.dx, b.k, b.top, b.mouth, b.spin], k); eq(a.picture, V.layers[k].u, k + ' 底图'); eq(a.layers, V.layers[k].l, k + ' 层'); if (b.axis) { const l = a.layers.find(q => q[0] === a.spin); near(a.picture[2] + (l[1] - .5) * a.picture[0], b.axis[0], 1e-6, k); near(a.picture[3] + (1 - l[2]) * a.picture[1], b.axis[1], 1e-6, k); } } });
  test('小东西的表', () => { eq(Object.fromEntries(Object.entries(smalls).map(([k, v]) => [k, v.ratio])), V.ratio, '宽高比'); const {tag, ...h} = V.held; eq(heldHeights, h, '举着多高'); eq(+table.match(/tagHeld = ([\d.]+)/)[1], tag, '吊牌'); for (const k in h) near(smalls['p:' + k].height * 1.15 / 5.58, h[k], 1e-3, k); });
  test('地址和文件：四个文件夹 328 张，一张不缺、一张不多', () => {
    eq(base0, V.base, '前缀'); V.src.forEach(([l, id, u]) => eq(url(fileOf(id), lighting(l)), u, l + id)); V.item.forEach(([k, c]) => eq(itemCode(k), c, k)); const codes = [...Object.keys(things).map(k => 'o:' + k), ...Object.keys(smalls)], all = [...new Set(codes.flatMap(files))].sort(); for (const s of ['paper', 'snow', 'night']) eq(all, V.files[s], s); eq(codes.map(buttonFile).filter(Boolean).sort(), V.files.pic, 'pic'); const late = /windkey|p-needle/, every = Object.values(V.files).flat(); eq([every.length, every.filter(f => !late.test(f)).length], [328, 320], '一共；320 张是第一批上传的，后补的 8 张是发条钥匙和唱针'); eq([fileOf('o:没有'), buttonFile('x:cookie'), files('o:没有').length], [null, null, 0], '认不出的');
    const E = src('Mode/Logic/SRPetModeThings.swift'), names = e => [...E.split(`enum ${e}: String`)[1].split('\n    public')[0].matchAll(/case ([a-z0-9, ]+)/g)].flatMap(m => m[1].split(', ')); eq(names('SRPetModeThing').length, 22, '东西'); eq(names('SRPetModePart').length, 17, '零件'); eq(names('SRPetModePaper').length, 8, '纸'); names('SRPetModeThing').forEach(k => eq(has('o:' + k), true, k)); [...names('SRPetModePart'), ...names('SRPetModePaper')].forEach(k => eq(has(itemCode(k)), true, k)); });
  test('会动的层和小程序 move.js 一样', () => V.moves.forEach((c, i) => { const mv = c.mv, h = hands(V.hours), play = Play({turned: mv.a || 0, speed: mv.v || 0, isDown: !!mv.down, hits: mv.hits || 0, minute: mv.hand ?? null, open: mv.open || 0, lift: mv.lift || 0, isTalking: !!mv.talk}), m = Motion(); for (let j = 0; j < c.steps[1]; j++) step(m, play, c.steps[0]);
    [['swing', 'sw'], ['press', 'd'], ['knock', 'kn'], ['eyes', 'eye'], ['beam', 'beam'], ['open', 'open']].forEach(([a, b]) => near(m[a], c.m[b], 1e-6, `${c.id} ${i} ${a}`)); const t = things[c.id], q = Input(m, play, c.t, V.hours, c.still, t.picture), g = whole(c.id, q); near(g.angle, c.rot, 1e-6, c.id + ' 歪'); near(g.scale, c.k, 1e-6, c.id + ' 缩');
    const mine = t.layers.flatMap(([name, x, y, w, px, py]) => poses(c.id, name, q).map(p => ({pic: 'o:' + c.id + '-' + (name === 'reel2' ? 'reel' : name), x, y, w, px, py, rot: p.angle, dx: p.dx, dy: p.dy, sx: p.scaleX, sy: p.scaleY, alpha: p.alpha}))); eq(mine.map(l => l.pic), c.layers.map(l => l.pic), `${c.id} ${i} 哪几层`); mine.forEach((l, j) => Object.keys(l).forEach(k => k === 'pic' || near(l[k], c.layers[j][k], 1e-6, `${c.id} ${i} ${l.pic} ${k}`))); }));
  test('摆在屏幕哪里，和小程序 put / box 一样', () => V.boxes.forEach(b => { const [s] = sheets(standing(b.id, {distance: b.d, x: b.x}), Cam(b.w, b.h), 'paper', 0, 0, true), t = things[b.id], h = s.width * t.picture[1] / t.picture[0], [x, y] = s.matrix.at(-s.width / 2, -h / 2); [x, y, s.width, h].forEach((v, i) => near(v, b.box[i], 1e-6, b.id + b.w)); }));
  test('影子照网页', () => { eq(Shadow.stops, V.soft, 'soft()'); for (const l in V.shade) eq(Shadow.color(l), V.shade[l], l); const s = Shadow.standing({width: 10}, .8); near(s.width, V.sole[0], 1e-9, '宽'); near(s.depth, V.sole[2], 1e-9, '深'); eq(s.alpha, V.soleAlpha, '多深'); const it = standing('tree', {distance: 27, x: 1}); eq(shadow(it, Cam(393, 852), 'stardust'), null, '星尘没有影子'); const g = shadow(it, Cam(393, 852), 'paper'), foot = Cam(393, 852).project(27, 1); assert(g.y - g.halfHeight < foot.y && g.y + g.halfHeight > foot.y); assert(Shadow.falling(1).width > Shadow.falling(12).width); assert(Shadow.ball(0).width > Shadow.ball(8).width); });
  test('头顶那张纸', () => { V.cap.forEach(c => { const p = cap({tall: .98, ...c}); ['x', 'y', 'lean', 'angle'].forEach(k => near(p[k], c[k], 1e-6, '纸 ' + k)); }); const S = src('Body/Logic/SRPetBody.swift'), talls = Object.fromEntries([...S.matchAll(/case \.(\w+): SRPetShape\(tall: ([\d.]+)/g)].map(m => [m[1], +m[2]])); eq(Object.keys(talls).length, 5, '五只'); for (const k in talls) { const p = cap({tall: talls[k]}); near(p.y, talls[k] + .005, 1e-9, k); assert(p.y - .13 < talls[k] && p.y + .13 > talls[k], '露在头上，下沿插在毛里'); assert(cap({tall: talls[k], fur: -.1}).y < p.y); assert(cap({tall: talls[k], swing: .4}).lean > 0 && cap({tall: talls[k], swing: .4}).angle < 0); } eq(new Set(Object.values(talls)).size, 5, '五只不同'); });
  test('谁前谁后', () => { const at = d => Item('x:cookie', {distance: d, x: 0}), a = [at(14), at(60), at(17), at(27), at(27)]; eq(order(a, 17, 'behind'), [1, 3, 4, 2], '后'); eq(order(a, 17, 'inFront'), [0], '前'); eq(order(a, null, 'behind').length, 5, '不分'); eq(order(a, null, 'inFront'), [], '不分'); eq([haze(27), haze(70), +haze(1000).toFixed(6)], [1, 1, .2], '雾'); });
  test('做完没做完', () => { const c = Cam(393, 852), draw = (id, u) => sheets(standing(id, {distance: 27, x: 0}, {play: progress(u)}), c, 'paper', 0), of = (l, f) => l.find(s => s.file === f).matrix; assert(of(draw('gate', 1), 'o-gate-left').a < of(draw('gate', 0), 'o-gate-left').a * .2, '门开了'); assert(of(draw('well', 1), 'o-well-bucket').ty < of(draw('well', 0), 'o-well-bucket').ty - 50, '桶升上来'); eq(draw('tree', 1).length, draw('tree', 0).length, '树一样'); });
  test('解多大、留多少', () => { eq([need(100, 480), need(200, 480), need(300, 480), need(900, 480)], [4, 2, 1, 1], '解多大'); const c = Cache(); for (let i = 0; i < 13; i++) eq(c.add('f' + i, 9e5, i < 12 ? i : 12), [], '没超'); eq(c.add('g', 9e5, 13), ['f0'], '放最久没画的'); c.use('f1', 14); eq(c.add('h', 9e5, 14), ['f2'], '刚画过的不放'); c.add('大', 13e6, 15); assert(c.held.has('大') && c.held.has('h'), '正画着的绝不放'); c.trim(20); eq([c.bytes, c.held.size], [0, 0], '内存紧'); });
  console.log('全部通过', n, '项。Swift 未跑。');
}
