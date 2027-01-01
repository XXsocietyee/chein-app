// 手在宠物身上的规则，node 版：和 Pet/Body/Logic/SRPetTouch.swift、SRPetFlight.swift、SRPetRoam.swift 一行对一行，跑同一份考题。它验的是规则，不等于 Swift 测试通过。
// 用法：node CheinUI/Checks/dice/node/PetTouch.mjs
//      node …/PetTouch.mjs --export <proto/run/site>   直接跑 play3d.js 里 down/move/up/touch/lift/land 和每一帧那几行，记下它做了什么
import fs from 'node:fs'; import assert from 'node:assert/strict'; import {fileURLToPath} from 'node:url';
const file = fileURLToPath(new URL('../vectors/PetTouch.json', import.meta.url));
const clamp = (v, a, b) => Math.min(b, Math.max(a, v)), r6 = x => Math.round(x * 1e6) / 1e6;
const CAM = {W: 390, H: 844, f: 603, hor: 298.8, nr: 14.6}, EYE = 9.6;   // 地平线在两成高，脚在九成九

/* ---------- 标准答案：把网页那几行原样取出来，钟由我拨 ---------- */
if (process.argv[2] === '--export') {
  const lines = fs.readFileSync(process.argv[3] + '/play3d.js', 'utf8').split('\n'), line = (head, n = 1) => { const i = lines.findIndex(l => l.trimStart().startsWith(head)); assert(i >= 0, head); return lines.slice(i, i + n).join('\n'); };
  const cut = (text, from, to) => { const a = text.indexOf(from), b = text.indexOf(to, a); assert(a >= 0 && b > a, from); return text.slice(a, b); };
  const body = [
    line('const sf ='), 'let vel = 0, hopY = 0, hopV = 0, job = null, pend = null, wait = 0, view = "idle", idle = 0, swing = 0, swv = 0, part = null, game = null, bst = 0, mode = "", PU = env.PU;',
    'const squash = v => { sf.vq += v; }, hop = n => { log("hop", n); hopV = 8 + Math.min(n, 4) * 1.7; squash(2.2); };',
    line('let dn = null, grab = null'), line('const petBox ='), line('const loc ='), line('const touch ='), line('const lift ='), line('const down ='), line('const move =', 2), line('const up =', 2), line('let toss = null'),
    'const frame = (now, dt) => {', line('if (grab) { const hold'), line('if (grab && grab.up)'), cut(line('else { swv +='), 'else { swv +=', 'if (!grab && !toss && !(game'), '}', cut(line('swing = clamp'), 'swing = clamp', 'flesh(dt);'), 'piv.position.y = hopY; };',
    'const cancel = ' + lines.join('\n').match(/\['pointercancel', (\(\) => \{.*?\})\]\]/)[1] + ';',
    'return {down, move, up, frame, cancel, get s() { return {hopY, hopV, swing, toss, x: pos[0], d: -pos[1], sf}; }, lift0(h) { hopY = h; }};'].join('\n');
  const run = (steps, o = {}) => {
    let now = 1000; const acts = [], log = (...a) => acts.push([r6((now - 1000) / 1000), ...a]), pos = [0, -CAM.nr], G = {t: o.floats ? 3 : 0}, piv = {position: {x: 0, y: 0, z: 0}};
    const env = {PU: 5, log, pos, G, piv, c: [0, 0], A: [0, -1], ...CAM, EYE, clamp, performance: {now: () => now}, proj: (x, y, z) => ({x: CAM.W / 2 + x * CAM.f / -z, y: CAM.hor + (EYE - y) * CAM.f / -z}), cv: {getBoundingClientRect: () => ({left: 0, top: 0, width: CAM.W}), setPointerCapture() {}},
      api: {say: k => log('say', k)}, raw: (n, ms) => log('clip', n, ms ? ms / 1000 : 0), act: {}, vibrate: ms => log('buzz', ms), tone() {}, HANDS: {snd() {}}, puff: (x, z, n, c, y) => log('puff', n, y ? 1 : 0), near: () => [0, -CAM.nr], rt: () => [1, 0], hd: 0, tap: () => log('ground'), take() {}, RM: () => false};
    const w = new Function('env', ...Object.keys(env).filter(k => k !== 'PU'), body)(env, ...Object.keys(env).filter(k => k !== 'PU').map(k => env[k]));
    const ev = (x, y) => ({clientX: x, clientY: y, pointerId: 1, stopPropagation() {}}); let thrown = null; const path = [];
    const tick = ms => { const end = now + ms; while (now < end - 1e-9) { now += 1000 / 240; w.frame(now, 1 / 240); if (w.s.toss || path.on) { path.n = (path.n || 0) + 1; path.on = !!w.s.toss; if (path.n % 24 === 0 && path.on) path.push([path.n, r6(w.s.x), r6(w.s.d), r6(w.s.hopY)]); } } };
    for (const [k, a, b, ms] of steps) {
      if (k === 'down') w.down(ev(a, b)); if (k === 'move') { w.move(ev(a, b)); } if (k === 'cancel') w.cancel();
      if (k === 'up') { const h = w.s.hopY, v = [w.s.x, w.s.d]; w.up(ev(a, b)); if (w.s.toss) { const t = w.s.toss; thrown = {height: r6(h), x: r6(v[0]), distance: r6(v[1]), side: r6(t.vx), away: r6(t.vf), up: r6(w.s.hopV)}; path.on = true; } }
      tick(ms ?? 0); }
    return {steps, floats: !!o.floats, acts, thrown, path: path.map(p => p)}; };
  // 它站在中间：脚在 (195, ~695)，一个身高约 206 点。
  const foot = CAM.hor + EYE * CAM.f / CAM.nr, tall = 5 * CAM.f / CAM.nr, at = (u, v) => [r6(195 + u * tall), r6(foot - v * tall)], cases = {}, add = (name, steps, o) => { cases[name] = run(steps, o); };
  const press = (u, v, ms = 60) => [['down', ...at(u, v), ms], ['up', ...at(u, v), 120]], rub = (n, w = .15, v = .5) => { const s = [['down', ...at(0, v), 16]]; for (let i = 1; i <= n; i++) s.push(['move', ...at(w * Math.sin(i * .7), v), 16]); return s; };
  add('head', press(.02, .9)); add('belly-right', press(.2, .5)); add('belly-left', press(-.2, .5)); add('foot', press(0, .1)); add('edge-of-head', press(0, .728)); add('under-head', press(0, .722)); add('edge-of-foot', press(0, .194));
  add('five-times', [1, 2, 3, 4, 5].flatMap(() => press(.1, .5))); add('too-late', [...press(.1, .5), ['wait', 0, 0, 1700], ...press(.1, .5)]);
  add('rub-short', [...rub(6), ['up', ...at(0, .5), 300]]); add('rub-long', [...rub(60), ['up', ...at(0, .5), 300]]);
  add('drag-13', [['down', ...at(0, .5), 16], ['move', at(0, .5)[0] + 13, at(0, .5)[1], 16], ['up', at(0, .5)[0] + 13, at(0, .5)[1], 200]]);
  add('hold', [['down', ...at(0, .5), 320], ['wait', 0, 0, 40]]); add('hold-moved', [['down', ...at(0, .5), 16], ['move', at(0, .5)[0] + 11, at(0, .5)[1], 500]]);
  const lift = (dx, dy, n = 6, rise = 12) => { const s = [['down', ...at(0, .5), 400]]; let [x, y] = at(0, .5); for (let i = 0; i < 20; i++) { y -= rise; s.push(['move', x, y, 16]); } for (let i = 0; i < n; i++) { x += dx; y += dy; s.push(['move', r6(x), r6(y), 16]); } s.push(['up', r6(x), r6(y), 3500]); return s; };
  add('throw-up', lift(0, -14)); add('throw-side', lift(9, -4)); add('throw-far', lift(-3, -40)); add('drop-down', lift(0, 6)); add('drop-high', lift(0, 0, 12, 17)); add('throw-up-space', lift(2, -14), {floats: true}); add('throw-far-space', lift(-3, -40), {floats: true});
  add('cancel-held', [['down', ...at(0, .5), 400], ['move', at(0, .5)[0], at(0, .5)[1] - 150, 400], ['cancel', 0, 0, 1200]]); add('cancel-rub', [...rub(20), ['cancel', 0, 0, 300]]);
  /* 各题 pet.js 自己加的那一下：假的画布把关键帧记下来 */
  const kinds = {}; for (const k of ['choice', 'sorting', 'image', 'match']) { let o = null; const seen = {waits: []}; let animate = (f, t) => { seen.frames = f; seen.time = t; }, root = {querySelector: q => q === 'canvas' ? {animate} : null, style: {getPropertyValue: () => '.9'}, classList: {toggle() {}}};
    const X = {ph: 'read', kind: {id: k}}, p = {el: root, a: {set: (n, ms) => seen.waits.push(['clip', n, ms])}}, env = {BUDDY: {set: (_, v) => { o = v; }}, JN: {X: () => X, kinds: {image: {_: {G: () => ({Q: seen.cw === false ? [[0, 0], [0, 1], [1, 1]] : [[0, 0], [1, 0], [1, 1]]})}}}, test: {}}, QUIZ: {DO: {}}, PET: {sheet: () => ({complete: true, naturalWidth: 1})}, DICE: {still: () => false}, ST: () => ({hp: 3}), ph: () => ({classList: {contains: () => true}}), setTimeout: (f, ms, ...a) => { seen.waits.push(['after', ms]); f(...a); }};
    new Function(...Object.keys(env), fs.readFileSync(process.argv[3] + '/../../kinds/' + k + '/pet.js', 'utf8'))(...Object.values(env)); k === 'sorting' ? o.onbad(p) : o.onok(p, X, true); kinds[k] = {frames: seen.frames, time: seen.time, calls: seen.waits}; }
  fs.writeFileSync(file, '{"from": "play3d.js", "kinds": ' + JSON.stringify(kinds) + ', "camera": ' + JSON.stringify({...CAM, eye: EYE, tall: 5}) + ', "cases": {\n' + Object.entries(cases).map(([k, v]) => JSON.stringify(k) + ': ' + JSON.stringify(v)).join(',\n') + '\n}}\n'); console.log('导出', Object.keys(cases).length, '段手势'); process.exit(0);
}

/* ---------- SRPetTouch ---------- */
const SHAPES = {peng: {tall: .98, half: .53}, douya: {tall: 1.02, half: .28}, gudu: {tall: .76, half: .44}, mashu: {tall: .73, half: .51}, mian: {tall: .82, half: .41}};
const part = (s, v) => v > .74 * s.tall ? 'head' : v < .2 * s.tall ? 'foot' : 'belly', isInside = (u, v, s) => v > -.05 && v < s.tall * 1.05 && Math.abs(u) < Math.min(.588, s.half * 1.18);
const topicOf = (zone, times) => zone !== 'belly' ? zone : times <= 1 ? 'poke' : times < 4 ? 'again' : 'lots';
const touch = (shape = SHAPES.peng, place = 'stage') => {
  let began = null, last = {x: 0, y: 0, at: 0}, moved = 0, rubbed = 0, next = 200, purred = false, trail = [], times = 0, tappedAt = -9, far = 0, near = 0, turned = false; const o = {lifted: false, rubbing: false, get isDown() { return !!began; }, get point() { return last; },
    down(x, y, now) { if (![x, y, now].every(Number.isFinite)) return; const t = {x, y, at: now}; began = t; last = t; moved = 0; rubbed = 0; next = 200; o.rubbing = false; purred = false; o.lifted = false; trail = [t]; far = x; near = x; turned = false; },
    move(x, y, inside, now) { if (!began || ![x, y, now].every(Number.isFinite)) return []; const t = {x, y, at: now}, d = Math.hypot(x - last.x, y - last.y), b = began; moved = Math.max(moved, Math.hypot(x - b.x, y - b.y)); last = t; trail.push(t); if (trail.length > 6) trail.shift();
      far = Math.max(far, x); near = Math.min(near, x); if (far > b.x + 6 && x < far - 6 || near < b.x - 6 && x > near + 6) turned = true; if (o.lifted || !inside) return []; rubbed += d; const out = [];
      if (rubbed > 90 && !o.rubbing && (place === 'stage' || turned)) { o.rubbing = true; out.push(['rubBegan']); } if (!o.rubbing) return out; if (rubbed > next) { next = rubbed + 150; out.push(['rubbed']); } if (rubbed > 620 && !purred) { purred = true; out.push(['rubPurr']); } return out; },
    hold(now) { if (!began || o.lifted || o.rubbing || moved >= 10 || now - began.at <= .33) return []; o.lifted = true; return [['lifted']]; },
    up(u, v, scale, now) { if (!began) return []; const b = began, was = o.lifted, wasRub = o.rubbing; began = null; o.lifted = false; o.rubbing = false;
      if (was) { const a = trail[0], c = trail[trail.length - 1]; if (now - c.at > .1) return [['dropped', 0, 0, 0]]; const t = Math.max(.03, c.at - a.at), k = Math.max(1, scale), side = (c.x - a.x) / t / k, up = -(c.y - a.y) / t / k; return [['dropped', clamp(side, -14, 14), clamp(up * .9, 0, 26), clamp(up * .7, -4, 22)]]; }
      if (wasRub) return [['rubEnded']]; if (place === 'page' && Math.abs(last.x - b.x) > 26) return [['swiped', last.x > b.x]]; if (moved >= 12) return []; times = now - tappedAt < 1.6 ? times + 1 : 1; tappedAt = now; return [['tap', part(shape, v), times, u > 0]]; },
    cancel() { const was = o.lifted; began = null; o.lifted = false; o.rubbing = false; return was ? [['dropped', 0, 0, 0]] : []; }}; return o; };
const claim = (dx, dy, elapsed, place) => { if (place === 'stage') return 'pet'; const d = Math.hypot(dx, dy); if (d < 8) return elapsed > .33 ? 'pet' : 'waiting'; if (Math.abs(dx) >= Math.abs(dy)) return 'pet'; return d / Math.max(.001, elapsed) >= 120 ? 'page' : 'pet'; };
/* ---------- SRPetFlight ---------- */
const flight = (spot, height, side, away, up, floats) => { const g = floats ? 18 : 34; let left = 0; const o = {spot: {...spot}, height: Math.max(0, height), peak: Math.max(0, height), step(dt) { if (!(dt > 0) || !Number.isFinite(dt)) return false; left += Math.min(dt, .25); const h = 1 / 240; while (left >= h - 1e-12) { left -= h; o.spot.x += side * h; o.spot.distance += away * h; up -= g * h; o.height += up * h; o.peak = Math.max(o.peak, o.height); if (o.height <= 0) { o.height = 0; left = 0; return true; } } return false; }}; return o; };
const landing = (peak, fromHome) => fromHome > 5 ? 'fly' : peak > 6 ? 'drop' : 'land', show = t => t === 'drop' ? ['sad', 1.1] : ['poke', .9];
/* ---------- SRPetRoam ---------- */
const roam = now0 => { let step = 'home', idle = now0, wait = 0; const o = {asleep: false, touched(now) { const was = o.asleep; o.asleep = false; step = 'home'; idle = now; return was; }, busy(t) { wait = Math.max(wait, t); },
  tick(now, dt, spot, home, walking, reduced, rnd) { if (now < wait || walking) return null; if (step === 'going') { step = 'sniffing'; wait = now + 1.3; return ['sniff', 1.3]; } if (step === 'sniffing') step = 'home'; const gap = Math.hypot(spot.x - home.x, spot.distance - home.distance); if (gap > 1.6) return ['walk', home, Math.max(20, gap * 2.6)]; if (o.asleep) return null; if (now - idle > 40) { o.asleep = true; return ['sleep']; } if (reduced || now - idle <= 5 || rnd() >= dt * .12) return null; step = 'going'; return ['walk', {distance: home.distance + 3 + rnd() * 12, x: rnd() * 9 - 4.5}, 24]; }}; return o; };

/* ---------- 考题 ---------- */
const web = JSON.parse(fs.readFileSync(file, 'utf8')); let checks = 0; const ok = (v, m) => { checks++; assert.ok(v, m); }, eq = (a, b, m) => { checks++; assert.deepEqual(a, b, m); };
/* 同一串手势走一遍，记下它做了什么，和网页比。身子跳起来多高也算进去：跳着的时候点到的地方会变。 */
const play = ({steps, floats}) => { let now = 0, hop = 0, hopV = 0, spot = {x: 0, distance: CAM.nr}, air = null; const hand = touch(), acts = [], path = [], say = t => acts.push(['say', t]), clip = (n, s) => acts.push(['clip', n, s]); let thrown = null, n = 0;
  const locate = (x, y) => { const k = CAM.f / spot.distance, h = 5 * .98 * k, tall = 5 * k; return {u: (x - 195 - spot.x * k) / h, v: (CAM.hor + (EYE - hop) * k - y) / h, on: 0, k, tall}; };
  const run = list => list.forEach(([a, ...r]) => { if (a === 'tap') { const [zone, times] = r; if (zone === 'foot') hopV = 8 + 2 * 1.7; if (zone === 'belly') { clip('poke', 1); hopV = 8 + (times > 2 ? 3 : 0) * 1.7; } say(topicOf(zone, times)); } if (a === 'rubBegan') clip('sleep', 0); if (a === 'rubbed') acts.push(['puff', 1, 1]); if (a === 'rubPurr') say('rub'); if (a === 'rubEnded') { clip('cheer', 1.1); hopV = 9.7; } if (a === 'lifted') { clip('cheer', 0); say('lift'); hopV = 0; }
    if (a === 'dropped') { thrown = {height: hop, x: spot.x, distance: spot.distance, side: r[0], away: r[1], up: r[2]}; air = flight(spot, hop, ...r, floats); n = 0; } });
  const tick = ms => { const end = now + ms / 1000; while (now < end - 1e-9) { now += 1 / 240; run(hand.hold(now)); if (hand.lifted) { const k = CAM.f / spot.distance, e = 1 - Math.exp(-16 / 240), y = Math.max(0, EYE - (hand.point.y - CAM.hor) / k - 5 * .82), x = (hand.point.x - 195) / k; spot.x += (x - spot.x) * e; hop += (y - hop) * e; } else if (air) { const down = air.step(1 / 240); spot = {...air.spot}; hop = air.height; if (++n % 24 === 0 && !down) path.push([n, spot.x, spot.distance, hop]); if (down) { const t = landing(air.peak, Math.hypot(spot.x, spot.distance - CAM.nr)), [c, s] = show(t); acts.push(['puff', 6, 0]); clip(c, s); say(t); air = null; hopV = 0; } } else { hopV -= (floats ? 18 : 34) / 240; hop = Math.max(0, hop + hopV / 240); if (!hop) hopV = Math.max(0, hopV); } } };
  for (const [k, x, y, ms] of steps) { const p = locate(x, y); if (k === 'down') { const h = p.v * .98; if (h * p.tall > -8 && h * p.tall < .98 * p.tall + 6 && Math.abs(p.u * .98) * p.tall < Math.max(26, p.tall * .56)) hand.down(x, y, now); } if (k === 'move') run(hand.move(x, y, isInside(p.u * .98, p.v * .98, SHAPES.peng), now)); if (k === 'up') run(hand.up(p.u * .98, p.v * .98, p.k, now)); if (k === 'cancel') run(hand.cancel()); tick(ms ?? 0); }
  return {acts, thrown, path}; };
for (const [name, c] of Object.entries(web.cases)) { const mine = play(c), want = c.acts.map(a => a.slice(1)).filter(a => !['buzz', 'hop', 'ground'].includes(a[0]));
  // 松手那一下网页把同一帧又摆了一次，不算新动作。
  const flat = want.filter((a, i) => !(a[0] === 'clip' && a[1] === 'cheer' && a[2] === 0 && want.slice(0, i).some(b => b[0] === 'clip' && b[1] === 'cheer' && b[2] === 0)));
  eq(mine.acts, flat, name); if (c.thrown) for (const k in c.thrown) ok(Math.abs(mine.thrown[k] - c.thrown[k]) < .02 + Math.abs(c.thrown[k]) * .01, `${name} ${k} ${mine.thrown[k]} ${c.thrown[k]}`); c.path.forEach((p, i) => p.forEach((v, j) => ok(Math.abs(mine.path[i][j] - v) < .06 + Math.abs(v) * .01, `${name} path ${i}.${j} ${mine.path[i][j]} ${v}`))); }
/* 五只都分得清头、肚子、脚；写死 0.74 的话矮的两只几乎点不到头 */
for (const [n, s] of Object.entries(SHAPES)) { eq([.95, .5, .08].map(v => part(s, s.tall * v)), ['head', 'belly', 'foot'], n); ok(isInside(0, s.tall, s) && !isInside(s.half * 1.3, s.tall / 2, s)); }
ok(SHAPES.mashu.tall < .74 && part(SHAPES.mashu, .6) === 'head');
eq([1, 2, 3, 4, 9].map(n => topicOf('belly', n)), ['poke', 'again', 'again', 'lots', 'lots']);
{ const h = touch(); h.down(0, 0, 0); eq(h.hold(.33), []); eq(h.hold(.34), [['lifted']]); eq(h.hold(1), []); h.move(0, -100, true, 1); eq(h.up(0, .5, 40, 2), [['dropped', 0, 0, 0]], '停住再松手是放下'); }
{ const h = touch(); h.down(0, 0, 0); h.move(NaN, 0, true, .1); eq(h.point.x, 0); eq(h.cancel(), []); eq(h.up(0, .5, 40, 1), []); }
{ const h = touch(SHAPES.peng, 'page'); h.down(0, 0, 0); for (let i = 1; i <= 12; i++) eq(h.move(i * 10, 0, true, i * .01), []); eq(h.up(0, .5, 40, .2), [['swiped', true]]); h.down(0, 0, 1); let got = []; for (let i = 1; i < 30; i++) got.push(...h.move(i % 2 ? 20 : -20, 0, true, 1 + i * .02)); eq(got.map(a => a[0]), ['rubBegan', 'rubbed', 'rubbed', 'rubbed', 'rubPurr', 'rubbed', 'rubbed', 'rubbed'], '一下 40 点：220、380、540 各一撮，660 说话'); eq(h.up(0, .5, 40, 2), [['rubEnded']]); }
eq([claim(0, 30, .05, 'stage'), claim(0, 4, .1, 'page'), claim(0, 4, .4, 'page'), claim(9, 3, .05, 'page'), claim(2, 12, .05, 'page'), claim(2, 9, .3, 'page')], ['pet', 'waiting', 'pet', 'pet', 'page', 'pet']);
/* 溜达：五秒前不动，之后平均八秒一次，去了闻一下再回来；四十秒睡，碰一下醒 */
{ let seed = 7; const rnd = () => { seed = (seed * 1103515245 + 12345) % 2147483648; return seed / 2147483648; }, home = {distance: 14.6, x: 0}; let trips = 0, waited = 0; for (let k = 0; k < 400; k++) { const r = roam(0); let t = 0, a = null; while (!a && t < 39) { t += 1 / 30; a = r.tick(t, 1 / 30, home, home, false, false, rnd); } if (!a) continue; trips++; waited += t - 5; ok(t > 5 && a[0] === 'walk' && a[1].distance >= 17.6 && a[1].distance < 29.6 && Math.abs(a[1].x) <= 4.5 && a[2] === 24); eq(r.tick(t, .03, a[1], home, true, false, rnd), null); eq(r.tick(t, .03, a[1], home, false, false, rnd), ['sniff', 1.3]); eq(r.tick(t + 1.2, .03, a[1], home, false, false, rnd), null); const back = r.tick(t + 1.31, .03, a[1], home, false, false, rnd); eq([back[0], back[1]], ['walk', home]); ok(back[2] >= 20); }
  ok(trips > 370 && waited / trips > 6 && waited / trips < 9.5, `${trips} ${waited / trips}`); const r = roam(0); let slept = 0; for (let t = 0; t < 60; t += .1) if (r.tick(t, .1, home, home, false, true, rnd)?.[0] === 'sleep') slept = t; ok(slept > 40 && slept < 40.3); ok(r.touched(61) && !r.touched(62)); }
/* ---------- SRPetFlourish ---------- */
const still0 = {x: 0, y: 0, sx: 1, sy: 1, deg: 0}, F = o => ({...still0, ...o}), keys = (u, list) => { if (!(u > 0 && u < 1)) return F(); let i = 0; while (i + 1 < list.length && list[i + 1][0] <= u) i++; const [ua, a] = list[i], [ub, b] = list[i + 1], k = (u - ua) / (ub - ua); return Object.fromEntries(Object.keys(still0).map(q => [q, a[q] + (b[q] - a[q]) * k])); };
const TURNS = ['walkf', 'walk', 'walks', 'walkq', 'walkb', 'walkq', 'walks', 'walk', 'walkf'], press = t => keys(t / .62, [[0, F()], [.2, F({sx: 1.2, sy: .6})], [.42, F({sx: 1.2, sy: .6})], [.7, F({y: 26, sx: .94, sy: 1.08})], [1, F()]]), tug = t => keys((t - .42) / .9, [0, 9, 1, 11, -3, 0].map((x, i) => [i / 5, F({x, deg: x * .5})])), spin = (t, cw) => { const i = Math.floor((t - 1.25) / .105); return i in TURNS ? [TURNS[i], i === 0 || i === 8 ? false : cw ? i > 4 : i <= 4] : null; };
{ const read = s => { const f = F(); s === 'none' || [...s.matchAll(/(\w+)\(([^)]+)\)/g)].forEach(([, n, v]) => { const a = v.split(',').map(parseFloat); if (n === 'scale') { f.sx = a[0]; f.sy = a[1]; } if (n === 'translateY') f.y = -a[0]; if (n === 'translateX') f.x = a[0]; if (n === 'rotate') f.deg = a[0]; }); return f; }, near = (a, b, m) => { for (const q in still0) ok(Math.abs(a[q] - b[q]) < 1e-6, `${m} ${q} ${a[q]} ${b[q]}`); };
  const c = web.kinds.choice, s = web.kinds.sorting, im = web.kinds.image, ma = web.kinds.match; c.frames.forEach((f, i) => { const u = f.offset ?? (i ? 1 : 0); near(press(u * c.time.duration / 1000 + (u === 1 ? 1e-9 : 0)), read(f.transform), 'press ' + i); });
  s.frames.forEach((f, i) => near(tug((s.time.delay + s.time.duration * i / 5) / 1000 + 1e-12), read(f.transform), 'tug ' + i));
  eq(im.calls.find(a => a[0] === 'after')[1], 1250); eq(im.calls.filter(a => a[0] === 'clip').map(a => a[1]), TURNS); const cw = im.frames[0].scale === '1 1'; for (let i = 0; i < 9; i++) { const ms = (i + .5) * 105 - im.time.delay, u = ms / im.time.duration, web1 = u < 0 || u >= 1 ? '1 1' : (u < .5 ? im.frames[0] : im.frames[1]).scale; if (i !== 4) eq(spin(1.25 + (i + .5) * .105, cw), [TURNS[i], web1 !== '1 1'], 'spin ' + i); }
  eq(ma.calls, [['after', 2700], ['clip', 'walkq', 1300]]); }
console.log(`通过：${Object.keys(web.cases).length} 段手势和网页一致，共 ${checks} 条`);
