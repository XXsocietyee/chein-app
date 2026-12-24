// App 护照和走过的路线，从 Swift 照抄成 JS。
import {sin, cos, exp, log, pow, min, max, hypot, abs, PI, mix, clamp} from './app-enter.mjs';
export const T = {pass: {ms: 5600, shade: 0, land: 1060, open: [1560, 5500], cover: [1560, 2420], rest: [3820, 5500], flip: [[2260, 640], [2470, 520], [2640, 480], [2790, 470], [2950, 520], [3150, 720]], flipped: 3870}, press: {ms: 1700, hit: k => (k === 'stardust' ? 620 : 560), gone: k => (k === 'stardust' ? 1000 : 860)}, tally: {ms: 3420, turn: [120, 1500], items: [1500, 3200], flip: [[120, 660], [390, 600], [720, 780]]}, home: {ms: 3760, shut: 820, breath: [820, 1500], go: [1860, 2380], rise: [1940, 2660], gone: 2680, hit: 3080, side: [3340, 3720]}, settle: 620, tap: 640}; // SRPassportTimes.swift
const smooth = (a, b, x) => { const u = clamp((x - a) / (b - a)); return u * u * (3 - 2 * u); }, part = (t, a, b) => clamp((t - a) / max(1e-6, b - a)), out2 = u => 1 - (1 - u) * (1 - u), out3 = u => 1 - pow(1 - u, 3), io = u => (u < .5 ? 4 * u * u * u : 1 - pow(2 - 2 * u, 3) / 2), ease5 = u => u * u * u * (u * (u * 6 - 15) + 10), lift = x => { const u = clamp(x); return u < .5 ? 4 * u * u * u : 1 - pow(2 - 2 * u, 2.6) / 2; }, jolt = (t, a, l) => (t > a ? exp(-(t - a) / l) : 0);
const RAD = PI / 180, TILT = 7, TOP = 180 - TILT - .6;
/* ---------- Logic/SRPassportCamera.swift ---------- */
const dot = (a, b) => a[0] * b[0] + a[1] * b[1] + a[2] * b[2], times = (a, b) => a.map(r => [0, 1, 2].map(j => r[0] * b[0][j] + r[1] * b[1][j] + r[2] * b[2][j]));
export const turn = v => { const t = (24 - 5 * v) * RAD, y = (6 - 2.8 * v) * RAD, z = (-4.5 + 3.9 * v) * RAD; return times([[cos(z), -sin(z), 0], [sin(z), cos(z), 0], [0, 0, 1]], times([[1, 0, 0], [0, cos(t), -sin(t)], [0, sin(t), cos(t)]], [[cos(y), 0, -sin(y)], [0, 1, 0], [sin(y), 0, cos(y)]])); };
const project = (p, R, s) => { const v = R.map(r => dot(r, p) * s), w = 1 - v[2] / 1250; return [v[0] / w, v[1] / w]; };
export const fold = (x, v, h, a) => [x, -v * cos(a) + h * sin(a), v * sin(a) + h * cos(a)];
export function camera(sw, sh) {
  const head = 118, foot = 96, small = sh < 700, W = max(1, min(sw * .92, (sh - head - 40) / (2 / 1.63 + .1))), H = W / 1.63, E = W * .013, w = W / 2 + E, h = H + E, a = TILT * RAD, box = (R, P, s = 1) => { const q = P.map(p => project(p, R, s)), X = q.map(p => p[0]), Y = q.map(p => p[1]); return [min(...X), max(...X), min(...Y), max(...Y)]; };
  const low = [[-w, h, -13], [w, h, -13], [w, 0, -13], [-w, 0, -13]], all = [...low, fold(-w, h, 0, a), fold(w, h, 0, a)], ph = [fold(-W * .46, W * .67, 2, a), fold(W * .46, W * .67, 2, a)], flat = turn(1), b1 = box(flat, all), p1 = box(flat, ph)[2];
  const s = min(sw * .955 / (b1[1] - b1[0]), (sh - head - 66 - (small ? 34 : 60)) / (b1[3] - p1), (sh - foot - head - (small ? 42 : 86)) / (b1[3] - p1)), b = box(flat, all, s), top = box(flat, ph, s)[2], y0 = head + (small ? 2 : 46) + 40, room = max(0, sh - y0 - (b[3] - top) - 60) * .12;
  const b0 = box(turn(0), [...low, fold(-w, h, -13, PI), fold(w, h, -13, PI)]), s0 = sw * .84 / (b0[1] - b0[0]), tw = min(300, 300 * sw / 390, (sh - 248) / 1.5), th = tw * 1.5;
  return {sw, sh, W, H, E, open: [s, -(b[0] + b[1]) / 2, y0 + room - top - sh / 2], shut: [s0, -(b0[0] + b0[1]) / 2 * s0, -(b0[2] + b0[3]) / 2 * s0 - sh * .01], title: y0 + room - 46, ticket: {x: (sw - tw) / 2, y: min(max(sh / 2 - th * .478, 148), sh - th - 100), w: tw, h: th}, seal: {x: .683, y: .455, r: .225}};
}
/* ---------- Logic/SRPassportScript.swift ---------- */
export const drop = t => { const from = T.pass.shade + 90, u = clamp((t - from) / (T.pass.land - from)), g = t - T.pass.land, w = min(1, u / .84), p = pow(1 - w, 1.7), s = u < .84 ? 0 : (u - .84) / .16, near = (1 - s) * (u < 1 ? 1 : 0), up = min(1, w * 3), high = g > 0 ? (g < 90 ? 4.5 * sin(g / 90 * PI) : 0) : 700 * p + 74 * (1 - s * s) * up, sh = g > 0 ? .006 * exp(-g / 40) * sin(g / 14) : 0; return [330 * p - 240 * p * (1 - p), -560 * p, .92 * p + .035 * near + sh, high, .5 * p + .1 * near * up]; };
const bend = (b, m) => { const k = min(1.15, 2 * min(m, TOP - m) * RAD); return clamp(b, -k, k); };
export function riffle(t, flips, first, stiff) {
  const all = flips.map(([a, l], n) => { const u = clamp((t - a) / l), m = TOP * lift(u); return {u, i: first + n, m, b: stiff ? 0 : bend(1.15 * sin(2 * PI * pow(u, .9)), m), tw: (n % 2 ? .12 : -.10) * sin(u * PI), rest: u >= 1}; }), mv = all.filter(q => q.u > 0 && q.u < 1 && q.m > .02), done = all.filter(q => q.u >= 1).pop(), k = all.findIndex(q => q.u <= 0 || q.m <= .02);
  return {leaves: [...(done ? [done] : []), ...mv.filter(q => q.m >= 90), ...mv.filter(q => q.m < 90).reverse()].map(q => ({i: q.i, t: q.m - q.b / 2 / RAD, k: q.b, rest: q.rest})), low: first + (k < 0 ? flips.length : k)};
}
const BASE = {view: 1, lid: TILT, bend: 0, x: 0, y: 0, zoom: 1, sweep: .36, shine: .34, rain: .15, flash: 9, dim: 0, dark: 0, lamp: 1, drops: [[0, 0, 0, 0, 1, 1], [0, 0, 0, 0, 1, 1], [0, 0, 0, 0, 1, 1]], wet: 0}; // drops: x y z turn scale opacity
const lid = q => mix(180, TILT, q), HIDE = [0, 0, 0, 0, 1, 0];
const BEATS = {paper: [1140 / 2350, 955 / 2350], stardust: [1480 / 2400, 1288 / 2400], survival: [1090 / 2160, 996 / 2160], cyber: [1220 / 2535, 808 / 2535]}, fallen = (h, o) => [0, -h * .2, h * 260, 0, 1, o];
const open = {
  paper(u) { const t = u * 2350, p = {...BASE, lid: lid(lift((t - 120) / 960)), view: smooth(0, 1, (t - 40) / 1060), drops: [960, 1110, 1300].map(a => { const u = (t - a) / 340, v = (u - .66) / .34; return fallen(u <= 0 ? 1 : u < .66 ? 1 - pow(u / .66, 2) : u < 1 ? .2 * v * (1 - v) : 0, smooth(0, .16, u)); })}; if (t < 620) return {...p, sweep: mix(1.35, -.1, clamp(t / 620)), shine: .3, rain: .3}; const k = smooth(0, 1, (t - 1050) / 1250), f = part(t, 1500, 2450); return {...p, sweep: mix(.95, .36, k), shine: mix(.5, .34, k), rain: mix(.45, .15, k), flash: f > 0 && f < 1 ? mix(.98, -.98, f) : 9, dim: min(1, 4 * f * (1 - f))}; },
  stardust(u) { const t = u * 2400, z = part(t, 1190, 1480), q = part(t, 1330, 2560), up = ease5(part(t, 120, 640)) * (1 - ease5(part(t, 1000, 1460))), first = t < 860, fly = (a, l, x, y, zz, r) => { const u = part(t, a, a + l), w = 1 - (u < .8 ? out3(u / .8) * .94 : .94 + .06 * pow((u - .8) / .2, 2)); return u > 0 ? [x * w, y * w, zz * w, r * w, 1, smooth(0, .13, u)] : HIDE; };
    return {...BASE, lid: mix(180, TILT, smooth(500, 1210, t)) + sin(z * PI) * (1 - z) * 3.2, view: ease5(part(t, 420, 1330)), zoom: (1 + .03 * up) * (1 - .075 * sin(ease5(part(t, 420, 1420)) * PI)), y: -15 * up, drops: [fly(1290, 480, -.16, -.34, 230, .30), fly(1610, 480, .16, -.34, 230, -.32), fly(1960, 420, .20, .06, 170, .4)], sweep: first ? mix(1.05, -.62, smooth(0, 860, t)) : mix(1.45, .3, q * q * (3 - 2 * q)), shine: first ? .95 : mix(1, .62, smooth(.55, 1, q)), rain: 0}; },
  survival(u) { const t = 400 + u * 2160, up = 400, half = 790, hit = 1100, d = max(0, t - hit); let q, b = 0; if (t < half) { const u = part(t, up, half); q = .58 * (u < .5 ? 2 * u * u : 1 - 1.4 * (1 - u) * (1 - u) - .3 * (1 - u)); b = -20 * sin(PI * clamp((t - up) / 130)); } else if (t < hit) { const u = (t - half) / (hit - half); q = .58 + .42 * (.32 * u + .68 * pow(u, 2.2)); } else q = 1 - (d < 380 ? .035 * abs(sin(d / 95 * PI / 2)) * exp(-d / 90) : 0);
    const l = lid(q); if (t > up + 130) b = min(88 * smooth(up + 130, half - 40, t) * (1 - smooth(hit - 130, hit + 80, t)), 176 - l); return {...BASE, lid: l, bend: b, view: smooth(0, 1, (t - up + 40) / (hit - up)) + (d > 0 ? .016 * sin(d / 38) * exp(-d / 80) : 0), drops: [1400, 1570, 2010].map(a => { const n = clamp((t - a) / 170), e = 1 - n * n; return n > 0 ? [0, -e * .05, 0, 0, 1 + e * .42, clamp(n * 4)] : HIDE; }), shine: .16, rain: 0}; },
  cyber(u) { const t = 480 + u * 2535, bell = (a, w) => exp(-pow((t - a) / w, 2)), z = t - 1330, late = t > 1100, b = part(t, 1790, 2060) - 1, pop = b <= -1 ? 0 : 1 + 2.2 * b * b * b + 1.2 * b * b;
    return {...BASE, lid: lid(io(part(t, 520, 1330)) + (z > 0 ? -.022 * exp(-z / 75) * sin(z / 34) : 0)), view: io(part(t, 470, 1360)), lamp: .3 + .7 * smooth(240, 560, t) + .8 * bell(560, 130) + .45 * bell(1400, 120), sweep: late ? mix(-1.15, 1.35, part(t, 2050, 3050)) : t > 760 ? -1.15 : mix(-.7, .95, part(t, 40, 740)), shine: late ? smooth(2050, 2160, t) * (1 - smooth(2840, 3050, t)) * smooth(3015, 2888, t) : 1 - smooth(600, 740, t), rain: 0, drops: [...[[1290, 1620], [1430, 1760]].map(([a, z]) => [0, .14 * (1 - out3(part(t, a, z))), 0, 0, 1, smooth(a, a + 80, t)]), [0, 0, 0, 0, mix(1.28, 1, pop), clamp(pop * 3)]]}; },
};
const rest = k => ({...BASE, ...{paper: {}, stardust: {sweep: .3, shine: .62, rain: 0}, survival: {shine: .16, rain: 0}, cyber: {sweep: 3, shine: 0, rain: 0}}[k]});
export function pass(k, t) {
  const P = T.pass, [su, cu] = BEATS[k]; let p;
  if (t < P.flipped) { p = open[k](su * part(t, ...P.cover)); if (t >= P.cover[1]) { const c = open[k](cu), n = part(t, P.cover[1], P.rest[0]); for (const q of ['sweep', 'shine', 'rain']) p[q] = mix(p[q], c[q], n); } Object.assign(p, riffle(t, P.flip, -P.flip.length, k === 'cyber'), {drops: [HIDE, HIDE, HIDE]}); }
  else { const v = t < P.rest[0] ? cu : mix(cu, 1, part(t, ...P.rest)); p = open[k](v); if (v < su) { const f = open[k](su); for (const q of ['lid', 'bend', 'view', 'zoom', 'y']) p[q] = f[q]; } }
  p.heading = out2(part(t, P.rest[0] - 260, P.rest[0] + 40)); if (t < P.open[0]) { p.fall = drop(t); const j = jolt(t, P.land, 55); p.y += 5 * j * cos((t - P.land) / 22); p.zoom *= 1 - .007 * j; } return p;
}
export function press(k, t, C) {
  const p = rest(k), hit = T.press.hit(k), gone = T.press.gone(k), up = hit + 80, g = t - hit, on = g >= 0, o = p.tool = {x: 0, y: 0, z: 0, size: 1, opacity: 0, shadow: 0, high: 0}; p.ink = 99;
  if (k === 'paper' || k === 'survival') { const small = k === 'paper' ? 1 / 3 : 1.16 / 3, f = pow(part(t, 230, hit), 3), l = part(t, up, gone), aw = l * l * (1.7 - .7 * l), j = jolt(t, hit, 85), c = on ? j * cos(g / 27) : 0; o.high = on ? aw * 1.4 : 1 - pow(part(t, 0, hit), 2);
    if (on) Object.assign(o, {x: 30 * aw, y: 7 * c - 420 * aw, size: small * (1 + .45 * aw), opacity: aw < 1 ? 1 - part(aw, .6, 1) : 0, shadow: t < gone ? .95 * (1 - aw) : 0}); else Object.assign(o, {x: 40 * (1 - f), y: -330 * (1 - f), size: small * mix(1.5, 1, f), opacity: part(t, 230, 300), shadow: part(t, 0, 200) * mix(.62, .95, 1 - o.high)});
    if (on) { p.lid += 5 * abs(j * sin(g / 24)); p.drops = [0, 1, 2].map(i => fallen(.11 * abs(j * sin(g / (30 + i * 5))), 1)); if (k === 'paper') { if (t < gone + 60) p.ink = mix(small, 1.25, out2(part(t, hit + 40, hit + 300))); p.wet = 1 - io(part(t, 1000, 1660)); } else { p.ink = mix(small, 1.35, out2(part(g, 60, 360))); p.wet = 1 - smooth(380, 890, g); } }
    p.y = 8 * c * (k === 'survival' ? 1.5 : 1); p.zoom = 1 - .016 * j; if (k === 'survival' && on) p.x = 2.4 * jolt(t, hit, 70) * sin(g / 15);
  } else if (k === 'stardust') { const f = pow(part(t, 300, hit), 2.2), aw = pow(part(t, hit + 110, gone), 2), j = max(0, g) / 1000, J = on ? exp(-j * 17) : 0, far = C.W * C.open[0], off = on ? aw : 1 - f; Object.assign(o, {x: far * 1.05 * off, y: far * (on ? .2 : .22) * off, z: 1 + 260 * off, opacity: t < 300 || t > gone ? 0 : 1, shadow: on ? 1 - smooth(.2, 1, aw) : smooth(0, 200, t), high: on ? min(1.1, aw * 2.2) : 1 - pow(part(t, 0, hit), 2)}); p.burst = on ? exp(-pow(j / .27, 1.5)) : 0; p.x = sin(j * 95) * 1.6 * J; p.y = cos(j * 80) * 4.2 * J; p.zoom = 1 - .011 * J; }
  else { if (on) { const aw = pow(part(g, 80, 330), 2), left = 1 - smooth(150, 330, g); Object.assign(o, {z: 90 * aw, high: .75 * aw, opacity: left, shadow: left}); p.wet = 1 - smooth(120, 800, g); p.y = 4.5 * exp(-g / 65) * cos(g / 17); } else Object.assign(o, {z: 420 * (1 - pow(part(t, 210, hit), 2.1)), high: .7 * (1 - pow(part(t, 0, hit), 2)), opacity: smooth(210, 330, t), shadow: smooth(0, 150, t)}); }
  return p;
}
export function shut(k, t, C) {
  const H = T.home, p = rest(k), c = part(t, 0, H.shut), q = 1 - pow(c, 2.3) * (1.45 - .45 * c), g = t - H.shut, j = jolt(t, H.shut, 75), go = io(part(t, ...H.go)), tk = C.ticket, s = mix(1, tk.w / C.sw, go);
  p.view = 1 - io(part(t, 0, H.shut + 40)); p.lid = lid(q) - (g > 0 ? 2.2 * sin(part(g, 0, 150) * PI) : 0); let shown = 1 - smooth(12, 70, p.lid);
  if (k === 'survival' && q < 1 && q > 0) { p.bend = -min(p.lid - 3, 58 * sin(PI * clamp(1 - q))) * (1 - smooth(120, 168, p.lid)); shown = 1 - smooth(42, 78, p.lid); }
  p.shown = shown; p.sweep = mix(p.sweep, 1.35 - .9 * go, 1 - q); if (k === 'paper') p.rain = mix(.15, .3, 1 - q);
  if (k === 'cyber') { p.lamp = mix(.45, 1, q) + .8 * exp(-pow((t - H.shut) / 80, 2)); p.sweep = mix(-.9, 1.2, part(t, H.shut - 50, H.go[1])); p.shine = .8 * smooth(H.shut - 50, H.shut + 50, t) * (1 - smooth(H.go[1] - 200, H.go[1], t)); }
  p.x = (tk.x + tk.w / 2 - C.sw / 2 - C.shut[1]) * go; p.y = (tk.y + tk.h * .4 - C.sh / 2 - C.shut[2] * s) * go + 8 * j * cos(max(0, g) / 26); p.zoom = s * (1 - .012 * j); p.dark = go; return p;
}
/* ---------- Logic/SRPassportLayout.swift，清点那两页（位置不含随机的歪度） ---------- */
/* Logic/SRPassportTally.swift：几拍、每样几时落、标题数到几 */
export const SHOWS = 1440, LATEST = 1210, MOST = 12;
export function beatsOf(n, clues, items, dice) {
  const pace = min(110, 620 / max(1, n)), things = min(MOST, items), beats = n ? [['stop', 0, n, pace]] : [], row = (a, k, d) => Array.from({length: k}, (_, i) => a + i * d); let at = n * pace + 130;
  const groups = [clues, things, dice].filter(v => v > 0).length, step = max(150, (SHOWS - at) / max(1, groups)), beat = (kind, count) => { const s = at; beats.push([kind, s, count, min(90, step / 2 / count)]); at += step; return s; };
  const o = {beats, stops: row(0, n, pace), clue: clues ? beat('clue', clues) : null, items: things ? row(beat('item', things), things, min(80, 240 / max(1, things - 1))) : [], dice: dice ? row(beat('die', dice), dice, 80) : []}, last = max(0, ...o.stops, ...o.items, ...o.dice, o.clue ?? 0);
  if (last > LATEST) { const k = LATEST / last; for (const q of ['stops', 'items', 'dice']) o[q] = o[q].map(v => v * k); if (o.clue != null) o.clue *= k; o.beats = beats.map(([a, b, c, d]) => [a, b * k, c, d * k]); }
  return o;
}
export const counting = (T, t) => { if (!(t >= 0 && t < SHOWS)) return null; const b = T.beats.filter(q => t >= q[1]).pop(); return b ? [b[0], min(b[2], 1 + Math.floor((t - b[1]) / b[3]))] : null; };
const STOP = {stardust: n => `走过 ${n} 站`, paper: n => `${n} 枚邮票`, survival: n => `${n} 块站牌`, cyber: n => `${n} 张车票`};
export const line = (kind, n, look, stops, km) => (kind === 'clue' ? `${n} 条线索` : kind === 'item' ? `${n} 件道具` : kind === 'die' ? `${n} 颗骰子` : STOP[look](n) + (km == null ? '' : `\u2002${(km * n / max(1, stops)).toFixed(1)} 公里`));
export const walked = done => done.filter(Boolean).length || done.length;
export const stations = (walked, total) => (total > 0 ? `第 ${min(total, max(0, walked ?? total))} 站 / 共 ${total} 站` : null);
/* Logic/SRPassportGate.swift */
export const gate = isSealed => { let held = false, passed = isSealed, pressed = null; return {get held() { return held; }, get passed() { return passed; }, step(next) { if (passed || next < T.pass.ms) return next; held = true; return T.pass.ms; }, press(now) { if (!held) return false; held = false; passed = true; pressed = now; return true; }, mayLeave: now => pressed == null || now - pressed >= .6}; };
export function tally(n, clues, items, dice, w, h) {
  const pad = Math.round(w * .055), W = w - pad * 2, H = h - pad * 2, when = beatsOf(n, clues, items, dice), all = [], put = (id, a, b, x, y, at) => all.push({id, w: a, h: b, x, y, at});
  if (n && !items) { const big = n > 2, r = big ? n - 1 : n, gap = 9, bw = big ? min(H / 1.2, W * (n > 6 ? .36 : .44)) : 0, left = W - (big ? bw + gap * 1.8 : 0); let best = [-1]; for (let c = 1; c <= r; c++) { const q = Math.ceil(r / c), a = min((left - gap * (c - 1)) / c, (H - gap * (q - 1)) / q / 1.2, W * .3); if (a > best[0]) best = [a, c, q]; }
    const [a, c, q] = best, bh = bw * 1.2, tall = q * a * 1.2 + (q - 1) * gap, bot = pad + H - max(0, (H - max(bh, tall)) / 2), gx = c > 1 ? min(gap * 1.6, (left - c * a) / (c - 1)) : 0, wide = c * a + (c - 1) * gx, x0 = pad + (big ? max(0, W - wide - bw - gap * 1.8) : W - wide) / 2; for (let i = 0; i < r; i++) { const u = q - 1 - Math.floor(i / c); put('stop-' + i, a, a * 1.2, x0 + (i % c) * (a + gx), bot - (u + 1) * a * 1.2 - u * gap, when.stops[i]); } if (big) put('stop-' + (n - 1), bw, bh, x0 + wide + gap * 1.8, bot - bh, when.stops[n - 1]); }
  /* 上页有东西就只放东西，照 SRPassportPlaces.items：有图的是方的 */
  const m = min(MOST, items); if (m) { const gap = w * .025, wide = w - w * .11, high = h - w * .11; let best = [0]; for (let c = 1; c <= m; c++) { const q = Math.ceil(m / c), z = min((wide - gap * (c - 1)) / c, (high - gap * (q - 1)) / q); if (z > best[0] + .001) best = [z, c, q]; } const [z, c, q] = best, long = min((wide - gap * (c - 1)) / c, z * 1.5); for (let i = 0; i < m; i++) { const row = Math.floor(i / c), here = min(c, m - row * c), all_ = here * long + (here - 1) * gap; put('item-' + i, z, z, (w - all_) / 2 + i % c * (long + gap) + (long - z) / 2, w * .055 + (high - q * z - (q - 1) * gap) / 2 + row * (z + gap), when.items[i]); } }
  return all;
}
/* ---------- Route/Logic/SRRouteClock.swift ---------- */
export const ROUTE = {walk: 4000, first: 420, last: 3040, rise: 980, lead: 620, near: 2.25};
export function route(stops) { const dwell = min(110, 700 / max(1, stops.length)), share = stops.slice(1).map((s, i) => .35 + Math.sqrt(s - stops[i])), sum = share.reduce((a, b) => a + b, 0), at = [ROUTE.first]; share.forEach(q => at.push(at[at.length - 1] + (ROUTE.last - ROUTE.first) * q / sum));
  return {at, reach(t) { if (!(t > ROUTE.first)) return stops[0]; const i = at.findIndex(a => t < a); if (i < 0) return stops[stops.length - 1]; const u = clamp((t - at[i - 1] - dwell / 2) / (at[i] - at[i - 1] - dwell)); return stops[i - 1] + (stops[i] - stops[i - 1]) * u * u * (3 - 2 * u); }}; }
