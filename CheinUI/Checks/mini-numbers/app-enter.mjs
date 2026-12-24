// App 进场四套的时间函数，从 Swift 照抄成 JS。每段上面写着原文件，行号由 load.mjs 的 app() 按那一行的原文现查，原文变了会报错。
export const {sin, cos, exp, log, pow, min, max, hypot, abs, sqrt, tan, atan2, PI} = Math;
export const mix = (a, b, u) => a + (b - a) * u, clamp = (x, a = 0, b = 1) => min(b, max(a, x));
export const smooth = (a, b, x) => { const u = clamp((x - a) / (b - a)); return u * u * (3 - 2 * u); };
const add = (a, b) => a.map((v, i) => v + b[i]), mul = (a, k) => a.map(v => v * k), dot = (a, b) => a.reduce((s, v, i) => s + v * b[i], 0);

// Dice/Shared/Logic/DiceShared.swift 120-：DGCamera
export class Camera {
  constructor(w, h) { this.width = w; this.height = h; this.push = 0; this.pan = 0; }
  get focal() { return 603 * max(.72, this.height / 844); } line(r) { return 200 + (this.height - 350) * r; } get horizon() { return this.line(.1); }
  distance(y) { return 9.6 * this.focal / max(8, y - this.horizon); } scale(d) { return this.focal / max(.5, d - this.push); }
  project(s, h = 0) { const k = this.scale(s.d); return {x: this.width / 2 + (s.x - this.pan) * k, y: this.horizon + (9.6 - h) * k, k}; }
}
// Dice/Duel/Logic/SRDuelLayout.swift home
export const home = c => { const d = c.distance(c.line(.40)); return {d, x: -c.width * d / c.focal * .1}; };
// Dice/Run/Logic/SRRunRules.swift petTall，只抄开局这一种
export const petTall = c => 186 * clamp(c.height / 844, .62, 1.05) * home(c).d / c.focal;

/* ---------- Enter/SREntranceStardustPath.swift ---------- */
function curve(P) {
  const n = P.length, rise = P.slice(1).map((q, i) => (q[1] - P[i][1]) / (q[0] - P[i][0]));
  const S = P.map((_, i) => { if (!i) return rise[0]; if (i === n - 1) return rise[n - 2]; if (!(rise[i - 1] * rise[i] > 0)) return 0; const a = P[i][0] - P[i - 1][0], b = P[i + 1][0] - P[i][0]; return 3 * (a + b) / ((2 * b + a) / rise[i - 1] + (b + 2 * a) / rise[i]); });
  return t => { if (!(t > P[0][0])) return P[0][1]; const k = P.findIndex(q => q[0] >= t); if (k < 0) return P[n - 1][1]; const a = P[k - 1], b = P[k], h = b[0] - a[0], s = (t - a[0]) / h, q = s * s, c = q * s; return (2 * c - 3 * q + 1) * a[1] + (c - 2 * q + s) * h * S[k - 1] + (3 * q - 2 * c) * b[1] + (c - q) * h * S[k]; };
}
export const star = (() => {
  const hand = 3400, touch = 4880, K = {
    open: curve([[0, 2.6], [120, .9], [450, 0]]), inc: curve([[0, 0], [300, 2], [900, 16], [1500, 42], [2000, 67], [2500, 80], [2900, 82], [3400, 72]]), roll: curve([[0, 0], [500, -2], [1200, -10], [1900, -24], [2600, -35], [3400, -46]]),
    look: curve([[0, 0], [2000, 0], [2600, 3], [3400, 0]]), az: curve([[0, 0], [1200, 8], [2000, 32], [2700, 76], [3400, 140]]), F: curve([[0, 900], [1200, 860], [2200, 700], [3000, 590], [3400, 540]]),
    eat: curve([[0, 0], [430, .034], [680, .016], [1000, .075], [1400, .2], [1800, .46], [2200, .78], [2600, .95]]), tw: curve([[0, 0], [430, .10], [680, .08], [1100, .34], [1600, 1], [2100, 2], [2600, 3.2]]),
    shred: curve([[650, 0], [1050, .2], [1500, .56], [2100, 1]]), gone: curve([[1150, -.6], [1700, .02], [2150, .6], [2600, 1.75]]), disc: curve([[0, 0], [160, .7], [700, 1]])};
  const summed = (a, f) => { const s = [a]; for (let i = 0; i <= hand; i++) s.push(s[i] + f(i + .5) / 1000); return s; }, value = (s, t) => { const i = Math.trunc(t); return mix(s[i], s[i + 1], t - i); };
  const spin = summed(0, curve([[0, 2.5], [800, 3.4], [1600, 5.4], [2600, 9.5], [3400, 17]])), fall = summed(4.57, curve([[0, -.25], [800, -.5], [1600, -.88], [2400, -1.35], [3000, -2.1], [3400, -3.6]]));
  const shot = ms => { const s = min(hand, max(0, ms)), o = {}; for (const k in K) o[k] = K[k](s); o.spin = value(spin, s); o.x = value(fall, s); o.R = 1 + exp(o.x + o.open); return o; };
  const lens = (ms, tk, W, H) => K.F(min(hand, max(0, ms))) * mix(1, hypot(W / 2, max(tk.y, H - tk.y)) / 474, smooth(1500, 3000, ms));
  const tempo = curve([[0, 5400], [.38, 5060], [1.115, 4800], [2.374, 4450], [3.36, 4150], [4.1, 3700]]);
  const line = (w, h) => { const t = min(300, 300 * w / 390, (h - 248) / 1.5) * 1.5; return min(max(h / 2 - t * .478, 148), h - t - 100) + t / 2; };
  const drop = (ms, W, H) => {
    const c = new Camera(W, H), p = home(c), st = c.project(p), left = 3.8 * pow(1 - min(1, max(0, (ms - hand) / (touch - hand))), 2.3), scale = exp(-left), ahead = p.d * (exp(left) - 1);
    const y = mix(st.y, line(W, H) + 8, smooth(0, 420, ahead)), eye = 9.6 + min(120, ahead * .16), tall = petTall(c) * st.k * 508 / 330 * scale, foot = {x: W / 2 + (st.x - W / 2) * scale, y};
    return {left, scale, ahead, tempo: tempo(left), foot, tall, horizon: y - c.focal * eye / (p.d + ahead), eye, known: smooth(11, 26, tall), lamp: {x: foot.x, y: y - tall * .42}, r: 26 + tall * .8};
  };
  const hole = (ms, tk, W, H) => { const to = drop(hand, W, H).lamp, u = smooth(1600, 2800, ms); return {x: mix(tk.x, to.x, u), y: mix(tk.y, to.y, u)}; };
  return {hand, touch, length: touch, hold: hand, shot, lens, drop, hole, line};
})();

/* ---------- Enter/SREntranceCyberPath.swift ---------- */
export const cyber = (() => {
  const open = 440, rise = 880, step = 210, stand = 640, pass = 2070, door = 2250, join = 2370, back = 2460, stride = 2900, rest = 4274, end = 4660, eye = 1.6, wall = 36, near = 2.2, thick = 30;
  const toDoor = (t, s) => { const q = clamp((t - 760) / (door - 760)); return mix(s, near, q * q * (1.6 - .6 * q)); }, toRest = t => (.18 - wall - near) * pow(1 - pow(clamp((t - back) / (rest - back)), 1.9), 2.9);
  const gap = t => t < open ? 1.7 * smooth(0, open, t) + .25 * smooth(0, 90, t) : 1.95 + 110 * pow(smooth(open - 60, 1980, t), 1.25);
  const glare = t => { if (t <= 0) return 0; if (t <= 70) return .35 * t / 70; if (t <= 130) return mix(.35, .2, (t - 70) / 60); if (t <= open) { const u = 1 - (t - 130) / (open - 130); return mix(.2, 1, 1 - u * u); } if (t <= 1300) return mix(1, 1.2, (t - open) / (1300 - open)); return mix(1.2, 1.3, min(1, (t - 1300) / 800)); };
  const walk = (W, H, k, scale = 2) => {
    const snap = v => Math.round(v * scale) / scale, focal = 603 * max(.72, H / 844), top = snap(k.y) - H / 2, bottom = top + snap(k.h), meter = bottom / eye, start = focal / meter, out = min(-2 * top / H, 2 * bottom / H, 224 / W) * start - thick / meter - .01;
    const far = t => toDoor(t, start), s = join - pass, l = stride - join, e = stride, p0 = -wall - far(pass), v0 = -(far(pass + 1) - far(pass - 1)) / 2, p1 = -wall - out, pull = 2 * (p1 - p0 - v0 * s) / s / s, v1 = v0 + pull * s;
    const p2 = toRest(e), v2 = (toRest(e + 1) - toRest(e - 1)) / 2, a2 = toRest(e + 1) - 2 * p2 + toRest(e - 1), dp = p2 - p1 - v1 * l - pull * l * l / 2, dv = (v2 - v1 - pull * l) * l, da = (a2 - pull) * l * l, k3 = 10 * dp - 4 * dv + da / 2, k4 = -15 * dp + 7 * dv - da, k5 = 6 * dp - 3 * dv + da / 2;
    return {focal, top, bottom, meter, start, out, at(t) { if (t <= pass) return -wall - toDoor(t, start); if (t <= join) { const x = t - pass; return p0 + v0 * x + pull * x * x / 2; } if (t >= stride) return toRest(t); const x = t - join, u = x / (stride - join); return p1 + v1 * x + pull * x * x / 2 + u * u * u * (k3 + u * (k4 + u * k5)); }};
  };
  const air = (t, w, c) => {
    const y = w.at(t), a = {y, bob: 0, rise: 0, far: 1, calm: 0, slant: 0};
    if (t < join) return Object.assign(a, {glow: .5, spread: mix(.24, .34, smooth(500, 2000, t)), night: .95, clear: -wall - y + 10, fog: .011, wet: 1, rain: .9 * smooth(250, 800, t)});
    const far = clamp(-y / wall), k = smooth(join, stride, t), calm = 1 - smooth(0, .26, far); Object.assign(a, {far, calm});
    a.rise = (c.height / 2 - c.horizon) * (1 - smooth(0, .92, far)); a.bob = k * .016 * sin(y * .42) * smooth(.02, .2, far) * smooth(1, .8, far); a.glow = mix(.5, .46 * (1 - calm), k); a.spread = mix(.2, .34, smooth(.3, 1, far)); a.night = mix(.95, 1 - .3 * calm, k);
    a.clear = mix(-wall - y + 10, 5, k); a.fog = mix(.011, .026, k); a.wet = smooth(0, .17, far); a.rain = mix(.9, smooth(.02, .2, far) * mix(.8, 1.5, smooth(.5, 1, far)), k); a.slant = k * .75 * smooth(.25, .85, far); a.shown = smooth(join, join + 380, t); a.lamp = smooth(.03, .22, far) * a.shown; return a;
  };
  const tilt = (t, turn) => { const q = clamp((t - rise - turn * step) / stand, 0, 1.5); if (q >= 1.5) return 0; if (q >= 1) { const v = (q - 1) / .5; return .045 * sin(v * PI) * (1 - v); } const l = (1 - q) / .55; return (1 - (q < .45 ? 2.2 * q * q : 1 - l * l * .5545)) * -1.56; };
  return {open, rise, step, stand, pass, door, join, back, stride, rest, end, length: end, hold: join, gap, glare, walk, air, tilt};
})();

/* ---------- Enter/SREntrancePaperPath.swift ---------- */
export const paper = (() => {
  const fall = 440, stand = 1400, inside = 2050, hand = 3000, open = 4240, length = 4500, unit = 7, sm = (x, a, b) => smooth(a, b, x);
  const fold = t => t < fall ? 17 * (1 - pow(1 - clamp(t / 320), 3)) : t < stand ? 17 + 73 * pow((t - fall) / (stand - fall), 2.7) : (b => 90 - 5 * b * b * exp(-(t - stand) / 170))(sin(clamp((t - stand) / 150, 0, 2) * PI));
  const spring = (sp, da, pl) => { const w = sp * 6.2832, st = 1 / 240, d = 1000 / 240, out = [0]; let x = 0, v = 0; for (let i = 1; i <= 640; i++) { const t = i * d, bend = fold(t + d) - 2 * fold(t) + fold(t - d), push = t < fall ? 0 : clamp(bend * PI / 180 / st / st, -900, 60); v += (-w * w * x - 2 * da * w * v - push * pl) * st; x += v * st; out.push(x); } return out; };
  const trees = spring(2.3, .24, .55), clouds = spring(1.45, .26, .22), sway = t => { const u = clamp(t * .24, 0, 639), i = Math.trunc(u); return [trees, clouds].map(s => mix(s[i], s[i + 1], u - i)); };
  const camera = (t, W, H, k_) => {
    const c = new Camera(W, H), f = c.focal, hz = c.horizon, pt = k_.w / 10, far = f / pt, up = (k_.y + k_.h - 170) / pt, end = -2, n = log(10.4 / (2 * f / W - 1.74 - end)) / log((length - inside) / (length - hand)), z = t => end + 10.4 * pow(1 - (t - inside) / (length - inside), n), row = (t, y, l) => [t, y, z(t), 0, l];
    const k = [[0, up, far, 0, 170], [fall, up, far + .1, 0, 170], [1000, 13.6, 20.3, -3, 243], [1420, 7.9, 17.8, -5, 335], [1720, 4.7, 13.2, -2, 405], row(inside, 2.95, 455), row(2350, 2.45, 458), row(2650, 2.25, 436), row(hand, 2.08, mix(hz, 436, .66)), row(3350, 1.86, mix(hz, 436, .38)), row(3750, 1.60, mix(hz, 436, .13)), row(4100, 1.44, mix(hz, 436, .03)), [length, 9.6 / unit, end, 0, hz]];
    let i = 0; while (i < k.length - 2 && t > k[i + 1][0]) i++; const a = k[i], b = k[i + 1], h = b[0] - a[0], u = clamp((t - a[0]) / h), q = u * u, e = q * u;
    const at = j => { const m0 = i > 0 ? (b[j] - k[i - 1][j]) / (b[0] - k[i - 1][0]) * h : 0, m1 = i + 2 < k.length ? (k[i + 2][j] - a[j]) / (k[i + 2][0] - a[0]) * h : 0; return (2 * e - 3 * q + 1) * a[j] + (e - 2 * q + u) * m0 + (3 * q - 2 * e) * b[j] + (e - q) * m1; }; return [at(1), at(2), at(3), at(4)];
  };
  return {fall, stand, inside, hand, open, length, hold: stand, fold, sway, camera, lamp: (t, z) => max(1.12 * sm(z, -2.1, .2), .74 * (1 - sm(t, 3650, length - 40))), day: (t, l) => l ? .45 * clamp((t - 2750) / (length - 2790)) + .55 * sm(t, 2750, length - 40) : sm(t, 2850, length - 160), lit: t => sm(t, 0, 260), seen: t => sm(t, 1080, 1380), bare: t => sm(t, open, length - 40)};
})();

/* ---------- Enter/SREntranceSurvivalPath.swift ---------- */
export const surv = (() => {
  const near = 2400, join = 2640, open = 4070, land = 4420, gone = 4770, length = 4910, swap = [2060, 2160], rips = [1330, 1250, 1450, 1390, 1480, 1420], ripping = 720, leaving = 430, left = 1130;
  const line = (x, a, b) => clamp((x - a) / (b - a)), sm = (x, a, b) => smooth(a, b, x), out2 = (x, a, b) => { const u = 1 - line(x, a, b); return 1 - u * u; }, blend = (x, a, b, e) => e * line(x, a, b) + (1 - e) * sm(x, a, b);
  const V = [[0, 0], [.06, 0], [.10, -1.2], [.135, 3], [.19, 36], [.27, 58], [.38, 60], [.48, 26], [.54, 13], [.60, 9], [.67, 7.5], [.745, 5], [.80, 2.2], [.835, .5], [.855, 0], [1, 0]], R = V.slice(1).map((q, i) => (q[1] - V[i][1]) / (q[0] - V[i][0])), S = V.map((_, i) => i > 0 && i < V.length - 1 && R[i - 1] * R[i] > 0 ? 2 * R[i - 1] * R[i] / (R[i - 1] + R[i]) : 0);
  const speed = u => { let i = 0; while (i < V.length - 2 && u > V[i + 1][0]) i++; const a = V[i], b = V[i + 1], h = b[0] - a[0], s = (u - a[0]) / h, q = s * s, c = q * s; return (2 * c - 3 * q + 1) * a[1] + (c - 2 * q + s) * h * S[i] + (3 * q - 2 * c) * b[1] + (c - q) * h * S[i + 1]; };
  const road = [0]; for (let i = 1; i <= 400; i++) road.push(road[i - 1] + speed((i - .5) / 400) * 6.2 / 400);
  const seen = .53, stop = .86, unit = .25, progress = ms => { const r = (stop - seen) / (land - near); return ms >= near ? min(stop, seen + (ms - near) * r) : seen - .25 * (1 - exp((ms - near) * r / .25)); };
  const shot = (ms, W, H) => {
    const c = new Camera(W, H), raw = progress(ms), early = .075 * (1 - exp(-raw / .03)), late = sm(raw, .52, .86), u = raw + early * (1 - late * late * (3 - 2 * late)), st = clamp(u) * 400, i = min(399, Math.trunc(st)), s = {ms, u, camera: c, W, H}; s.z = road[i] + (road[i + 1] - road[i]) * (st - i); s.end = road[400];
    const p = clamp((raw - seen) / (stop - seen)), v = max(0, speed(u)) / 86; s.walked = p; s.dusk = blend(p, .06, .85, .45); s.wet = mix(.10, 1, blend(p, .02, .85, .7)); s.cool = blend(p, .02, .82, .6); s.set = sm(p, .40, .68); s.burn = line(p, .66, 1); s.pet = home(c);
    const bend = 1 - sm(u, .62, .76), beat = s.z / 47, rough = v * v * .022; s.sway = sin(beat) * 1.5 * bend; const low = mix(mix(1.62, 1.02, sm(u, .12, .3)), 9.6 * unit, sm(u, .50, .74)); s.eye = [s.sway + sin(ms * .071) * rough, low + sin(ms * .093 + 1) * rough, s.z];
    const roll = -cos(beat) * .045 * bend * v, yaw = cos(beat) * .03 * bend, dive = (1 - sm(u, .24, .42)) * .035 - sin(line(u, .735, .85) * PI) * .045, side = [cos(yaw), 0, -sin(yaw)], top = [-sin(yaw) * sin(dive), cos(dive), -cos(yaw) * sin(dive)];
    s.right = add(mul(side, cos(roll)), mul(top, sin(roll))); s.up = add(mul(top, cos(roll)), mul(side, -sin(roll))); s.ahead = [sin(yaw) * cos(dive), sin(dive), cos(yaw) * cos(dive)];
    const r = line(u, .70, .835), e = r < .5 ? 4 * r * r * r : 1 - pow(2 - 2 * r, 3) / 2; s.horizon = mix(H * mix(.56, .52, sm(u, .12, .3)), c.horizon, e);
    s.look = q => { const d = q.map((v, i) => v - s.eye[i]), t = [dot(s.right, d), dot(s.up, d), dot(s.ahead, d)], f = c.focal / t[2]; return [W / 2 + f * t[0], s.horizon - f * t[1], t[2]]; }; return s;
  };
  const ticket = s => { const t = s.ms / 1000, nr = sm(s.u, .56, .672), spot = [.7 * unit, .05, s.end + (s.pet.d - 8) * unit], dr = sin(t * 1.9 + 1), fly = [mix(dr * .22 - .05 + s.sway, -.90 + dr * .12, nr), mix(1.62 + sin(t * 2.7) * .10, .74 + sin(t * 2.7) * .06, nr), max(s.eye[2] + .5, s.z + mix(3.3, 6.6, sm(s.u, .50, .672)))]; return [mix(fly[0], spot[0], s.set), mix(fly[1], spot[1], out2(s.walked, .40, .66)), mix(fly[2], spot[2], s.set)]; };
  const rain = t => ({much: (line(t, 180, 900) * .8 + .2) * line(t, 180, 260) * mix(1, .85, line(t, 2700, 3300)) * (1 - line(t, 3320, 4120)), count: Math.trunc(mix(2, 90, sm(t, 250, 1500)))});
  return {near, join, open, land, gone, length, swap, rips, ripping, leaving, left, hold: near, progress, shot, ticket, rain, away: t => sm(t, gone, length), glow: s => .30 * sm(s.walked, .35, .85) * (1 - .6 * sm(s.ms, land, length)), crease: t => [.40 * out2(t, 40, 420) + .24 * sm(t, 520, 1080) + .36 * sm(t, 1000, 1750), mix(-.05, 1.6, out2(t, 20, 900))], lift: t => sm(t, 1150, 1700)};
})();
