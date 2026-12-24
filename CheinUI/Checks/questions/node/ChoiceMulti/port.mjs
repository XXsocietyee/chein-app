// ChoiceBambooMulti.swift 和 ChoiceDotRing.swift 里多选那一段照抄成的 JS，一个分支对一个分支。改了那边要跟着改这边。
// 它证明不了 Swift 能编译、能跑，只证明这份规则和小程序走出来一样。
const cl = x => Math.min(1, Math.max(0, x)), sm = (a, b, x) => { const t = cl((x - a) / (b - a)); return t * t * (3 - 2 * t); };
const wrong = v => v === 'wrong' || v === 'ended';
export class Bamboo {
  constructor(rows, look, reduced = false, on = []) {
    this.look = look; this.reduced = reduced; this.stage = 'open'; this.cues = []; this.time = 0; this.glow = 0; this.dust = 0; this.isLost = false; this.isUnsent = false; this.isStopped = false; this.stageTime = 0; this.verdict = null; this.hit = []; this.hold = null; this.demo = null; this.turn = 0; this.demoAt = null;
    this.slats = rows.map(r => ({ home: r.top, extent: r.extent, top: r.top, height: r.extent, squash: 0, fail: 0, win: 0, isOn: false, pull: 0, shake: 0, speed: 0, scale: 1 }));
    const e = rows.at(-1); this.centre = (rows[0].top + e.top + e.extent) / 2; this.unroll = reduced ? 1 : 0; this.shown = reduced ? 1 : 0;
    for (const i of on) { this.slats[i].isOn = true; this.slats[i].pull = 1; this.unroll = 1; this.shown = 1; } this.place();
  }
  get picks() { return this.slats.flatMap((s, i) => (s.isOn ? [i] : [])); }
  get canTouch() { return this.stage === 'open' && !this.isUnsent; }
  get button() { return !this.canTouch || !this.picks.length ? '' : this.isLost ? '重试' : '提交'; }
  get jaws() { const on = this.slats.filter(s => s.isOn), a = on[0] ?? this.slats[0], b = on.at(-1) ?? this.slats.at(-1); return [a.top, b.top + b.height]; }
  down(x, y) { if (!this.canTouch || this.hold) return; this.wake(); const i = this.slats.findIndex(s => y >= s.top && y < s.top + s.height); if (i < 0) return; this.hold = { i, x, y, from: this.slats[i].isOn ? 1 : 0, to: 0, drag: false, off: false }; this.cues.push('touch'); }
  move(x, y) { const h = this.hold; if (!h) return; const d = x - h.x, dy = Math.abs(y - h.y); if (!h.drag) { if (dy > 14 && dy > Math.abs(d)) h.off = true; if (Math.abs(d) < 6 || h.off) return; h.drag = true; } h.to = Math.max(-0.12, Math.min(1.3, h.from + d / 48)); }
  up(cancelled = false) { const h = this.hold; if (!h) return; this.hold = null; this.demoAt = this.time + 5; if (!this.canTouch || cancelled) return; if (h.drag) this.set(h.i, h.to > 0.5); else if (!h.off) this.set(h.i, !this.slats[h.i].isOn); }
  toggle(i) { if (!this.canTouch) return; this.wake(); this.set(i, !this.slats[i].isOn); }
  set(i, on) { if (this.slats[i].isOn === on) return; this.slats[i].isOn = on; this.dust = 0.5; this.cues.push('snap', 'changed'); }
  wake() { this.demo = null; this.demoAt = this.time + 5; if (this.unroll < 1) { this.unroll = 1; this.shown = 1; } this.place(); }
  submit() { if (!this.canTouch || !this.picks.length) return; this.hold = null; this.demo = null; this.verdict = null; this.isLost = false; this.dust = 1; this.enter('hold'); this.cues.push('snap', 'submit:' + this.picks); }
  receive(v) { if (this.stage !== 'hold') return; this.verdict = v; this.isUnsent = false; }
  setUnsent(on) { if (on === this.isUnsent) return; if (on) { if (this.stage !== 'hold' || this.verdict) return; this.isUnsent = true; this.isLost = true; this.calm(); } else { this.isUnsent = false; this.isLost = false; this.enter('hold'); } }
  release() { if (this.stage !== 'hold' || this.verdict) return; this.isUnsent = false; this.isLost = true; this.calm(); this.enter('open'); this.demoAt = this.time + 5; }
  calm() { for (const s of this.slats) s.shake = 0; }
  enter(s) { this.stage = s; this.stageTime = 0; }
  step(dt) {
    if (this.isStopped) return; this.time += dt; this.stageTime += dt;
    if (this.shown < 1) this.shown = cl(this.time / 0.8);
    if (this.unroll < 1) { const u = cl((this.time - 0.25) / 0.7); this.unroll = 1 - (1 - u) ** 3; if (u >= 1) { this.unroll = 1; this.demo = { i: 0, at: this.time + 0.5 }; this.turn = 1; this.demoAt = this.time + 0.5 + 6.4; } }
    this.nudge(); if (this.stage !== 'open') this.judge(); this.slats.forEach((_, i) => this.pull(i, dt));
    this.dust *= Math.exp(-dt * 3.4); if (this.dust <= 0.01) this.dust = 0; if (!this.isStopped) this.place();
  }
  nudge() { if (this.reduced || !this.canTouch || this.hold || this.demo || this.unroll < 1) return; if (this.demoAt === null) { this.demoAt = this.time + 5; return; } const off = this.slats.flatMap((s, i) => (s.isOn ? [] : [i])); if (this.time < this.demoAt) return; this.demoAt = this.time + 6.4; if (off.length) { this.demo = { i: off[this.turn % off.length], at: this.time }; this.turn++; } }
  pull(i, dt) {
    const s = this.slats[i]; let to = s.isOn && this.stage !== 'win' && this.stage !== 'done' ? 1 : 0; const h = this.hold; if (h && h.i === i) to = h.drag ? h.to : to > 0 ? 0.92 : 0.1;
    if (this.demo && this.demo.i === i) { const u = (this.time - this.demo.at) / 0.9; if (u >= 1) this.demo = null; else if (u > 0) to = Math.sin(Math.PI * u) * 0.62; }
    if (this.reduced) { s.pull = to; s.speed = 0; return; } const k = this.look === 'cyber' ? 420 : 210, c = this.look === 'cyber' ? 30 : 19, n = Math.max(1, Math.ceil(dt / 0.008)), q = dt / n;
    for (let j = 0; j < n; j++) { s.speed += ((to - s.pull) * k - s.speed * c) * q; s.pull += s.speed * q; } if (Math.abs(to - s.pull) < 0.002 && Math.abs(s.speed) < 0.02) { s.pull = to; s.speed = 0; }
  }
  judge() {
    const t = this.stageTime, r = this.reduced;
    if (this.stage === 'hold') {
      if (this.isUnsent) return; for (const i of this.picks) this.slats[i].shake = r ? 0 : Math.sin(t * 90 + i) * 0.03 * sm(0.15, 0.6, t);
      if (!this.verdict || t < (r ? 0.15 : 0.62)) return; this.calm();
      if (wrong(this.verdict)) { this.hit = this.picks; this.dust = 1.6; for (const i of this.hit) { this.slats[i].isOn = false; this.slats[i].speed = -9; } this.enter('crush'); this.cues.push('crushed'); } else { this.verdict = null; this.enter('win'); this.cues.push('won'); }
    } else if (this.stage === 'crush') {
      const T = r ? 0.02 : 1.1; for (const i of this.hit) this.slats[i].fail = t >= T ? 0 : 0.46 * Math.sin(Math.PI * cl(t / T)); if (t < T) return;
      const last = this.verdict === 'ended'; this.hit = []; this.verdict = null; this.cues.push('changed'); this.demoAt = this.time + 5; this.enter(last ? 'over' : 'open'); if (last) this.stop();
    } else if (this.stage === 'win') {
      const T = r ? 0.02 : this.look === 'cyber' ? 1 : 1.35, e = r ? 1 : 1 - Math.exp(-t * 6.5) * Math.cos(t * 13);
      for (const s of this.slats) if (s.isOn) { s.scale = 1 + 0.1 * e; s.win = sm(0, 0.8, t / T); } else s.squash = sm(0, 0.3, t);
      this.glow = cl(t / T); if (t > T + 0.45) this.finish();
    }
  }
  finish() { for (const s of this.slats) { s.shake = 0; s.pull = 0; s.speed = 0; s.fail = 0; if (s.isOn) { s.scale = 1.1; s.win = 1; s.squash = 0; } else s.squash = 1; } this.glow = 1; this.shown = 1; this.unroll = 1; this.dust = 0; this.enter('done'); this.place(); this.stop(); }
  stop() { this.isStopped = true; this.cues.push('settled'); }
  place() { for (const s of this.slats) { if (this.stage === 'open') s.squash = 1 - this.unroll; s.height = (11 + (s.extent - 11) * (1 - s.squash)) * s.scale; } let y = this.centre - this.slats.reduce((a, s) => a + s.height, 0) / 2; for (const s of this.slats) { s.top = y; y += s.height; } }
}
const FEEL = { stardust: [1, 0.72], survival: [1.5, 1.15] };
const spring = (o, to, k, c, dt) => { const n = Math.max(1, Math.ceil(dt / 0.009)), h = dt / n; for (let i = 0; i < n; i++) { o.v += ((to - o.x) * k - o.v * c) * h; o.x += o.v * h; } };
/** g：圆心高 c、离圆心 reach、圆多大 r、各自的角 angles、屏多宽 */
export class Dots {
  constructor(g, look, reduced = false) { this.g = g; this.look = look; this.reduced = reduced; this.n = g.angles.length; this.isOn = g.angles.map(() => false); this.lit = g.angles.map(() => 0); this.sq = g.angles.map(() => ({ x: 1, v: 0 })); this.hs = { x: 1, v: 0 }; this.ht = { x: 0, v: 0 }; this.state = 'idle'; this.t = 0; this.time = 0; this.since = 0; this.stage = 'play'; this.idle = 0; this.demo = null; this.demoT = 0; this.turn = 0; this.hold = null; this.isLost = false; this.isUnsent = false; this.verdict = null; this.cues = []; this.burst = null; this.isStopped = false; }
  get picks() { return this.isOn.flatMap((v, i) => (v ? [i] : [])); }
  get closed() { return this.state !== 'idle' || this.isUnsent || this.stage !== 'play'; }
  get button() { return this.closed || !this.picks.length ? '' : this.isLost ? '重试' : '提交'; }
  down(x, y) { if (this.closed || this.hold) return; const i = this.g.angles.findIndex((_, j) => { const o = this.place(j); return Math.hypot(o[0] - x, o[1] - y) < o[2] + 4; }); if (i < 0) return; this.demo = null; this.idle = 0; this.hold = { i, x, y }; }
  move(x, y) { if (this.hold && Math.hypot(x - this.hold.x, y - this.hold.y) > 34 * this.g.width / 390) this.up(true); }
  up(cancelled = false) { const h = this.hold; if (!h) return; this.hold = null; this.idle = 0; if (!cancelled) this.toggle(h.i); }
  toggle(i) { if (this.closed || this.hold) return; const on = !this.isOn[i]; this.isOn[i] = on; this.isLost = this.isLost && on; if (this.reduced) this.lit[i] = on ? 1 : 0; this.demo = null; this.idle = 0; this.sq[i].v = on ? 3.4 : -2.6; this.cues.push(on ? 'snap' : 'touch'); }
  submit() { if (this.closed || !this.picks.length) return; this.hold = null; this.verdict = null; this.demo = null; this.isLost = false; this.enter('hold'); this.cues.push('snap', 'submit:' + this.picks); }
  receive(v) { if (this.state === 'hold' && !this.verdict) { this.verdict = v; this.isUnsent = false; } }
  setUnsent(on) { if (on) this.isUnsent = true; else { if (this.isUnsent && this.state === 'hold') this.t = 0; this.isUnsent = false; } }
  release() { if (this.state !== 'hold' || this.verdict) return; this.isUnsent = false; this.isLost = true; this.idle = 0; this.enter('idle'); }
  enter(s) { this.state = s; this.t = 0; }
  step(dt) {
    if (this.isStopped) return; this.time += dt; const T = this.time - this.since, [K, C] = FEEL[this.look];
    this.sq.forEach((q, i) => spring(q, this.hold?.i === i ? 1.05 : 1, 300 * K, 15 * C, dt)); spring(this.hs, 1, 210, 11, dt); spring(this.ht, 0, 170, 9, dt); if (this.reduced) { this.hs.x = 1; this.ht.x = 0; }
    if (this.stage === 'play') this.together(dt); else if (this.stage === 'hit') { if (T > (this.reduced ? 0.1 : 1.75)) { this.stage = 'seal'; this.since = this.time; this.cues.push('right'); } } else if (this.stage === 'seal') { if (T > (this.reduced ? 0.05 : 1.4)) { this.stage = 'settled'; this.isStopped = true; this.cues.push('settled'); } } else if (this.stage === 'over' && T > (this.reduced ? 0 : 0.5)) { this.isStopped = true; this.cues.push('settled'); }
  }
  together(dt) {
    this.t += dt; const r = this.reduced; if (this.demo !== null) { this.demoT += dt; if (this.demoT > 1.1) this.demo = null; }
    if (this.state === 'idle' && !this.hold && !r) { this.idle += dt; const off = this.isOn.flatMap((v, i) => (v ? [] : [i])); if (this.idle >= 3.4) { this.idle -= 5.2; if (off.length) { this.demo = off[this.turn % off.length]; this.demoT = 0; this.turn++; } } }
    const t = this.t;
    if (this.state === 'hold') { if (this.verdict && t >= (r ? 0.05 : 0.62)) { const v = this.verdict; this.verdict = null; if (!wrong(v)) this.enter('win'); else { this.last = v === 'ended'; for (const i of this.picks) { this.isOn[i] = false; this.sq[i].v = -7; } this.hs.v = -5; this.ht.v = 2.2; this.enter('bad'); this.cues.push('wrong'); } } }
    else if (this.state === 'bad') { if (t > (r ? 0.05 : 1.2)) { this.enter('idle'); this.idle = 0; if (this.last) { this.stage = 'over'; this.since = this.time; } } }
    else if (this.state === 'win' && t > (r ? 0.02 : 0.62)) { this.burst = [this.g.width / 2, this.g.c, Math.min(this.g.r * 1.5, 150)]; this.enter('gone'); this.stage = 'hit'; this.since = this.time; this.cues.push('burst'); }
    const k = r ? 1 : 1 - Math.exp(-dt * (this.state === 'win' ? 7 : 13)); this.lit = this.lit.map((l, i) => { const to = this.state === 'win' ? 0 : this.isOn[i] ? 1 : this.demo === i ? Math.sin(Math.PI * Math.min(1, this.demoT / 1.1)) * 0.62 : 0, v = l + (to - l) * k; return Math.abs(to - v) < 0.004 ? to : v; });
  }
  place(i) {
    const g = this.g, a = g.angles[i], io = v => { const x = cl(v); return x < 0.5 ? 4 * x ** 3 : 1 - (-2 * x + 2) ** 3 / 2; }; let x = g.width / 2 + Math.cos(a) * g.reach, y = g.c + Math.sin(a) * g.reach, r = g.r * this.sq[i].x;
    if (this.state === 'win' && this.isOn[i]) { const u = io(this.t / 0.62); x += (g.width / 2 - x) * u; y += (g.c - y) * u; r += (Math.min(g.r * 1.5, 150) - r) * u; } else if (this.state === 'win') r *= 1 - io(this.t / 0.4);
    if (this.state === 'hold' && this.isOn[i] && !this.reduced && !this.isUnsent) r *= 1 + Math.sin(this.time * 70 + i) * 0.012 * Math.min(1, this.t * 3); return [x, y, r];
  }
}
/** `QZChoiceBambooMulti.values`：着色器的 120 个数。map 是 QZChoiceBambooMap 里要用的几样。 */
export function values(m, { width, origin, inkW, inkH, imageW, imageH, inkY, glowY, glowW, glowH, centered, size }, light) {
  const d = 2, u = new Float64Array(120), n = m.slats.length, y = v => (v - origin) * d, first = m.slats[0], last = m.slats[n - 1], end = last.top + last.height, top = first.top - 16, bottom = end + 16;
  u.set([inkW, inkH, 22 * d, y(top), (width - 44) * d, (bottom - top) * d, y(m.jaws[0]), y(m.jaws[1]), m.reduced ? 0 : m.time, m.shown, light ? 1 : 0, cl((size - 12) / 24), m.glow, 0, Math.min(1, m.dust), 1, (centered ? width / 2 : 48) * d, 0, imageW, imageH, inkY, glowY, glowW, glowH]);
  m.slats.forEach((s, i) => { u.set([y(s.top), y(s.top + s.height), y(s.home), s.extent * d], 24 + i * 4); u.set([Math.min(1, s.squash), s.fail, s.win], 56 + i * 4); u[88 + i] = (s.pull + s.shake) * 30 * d; });
  [[first.top - 16, first.top], [end, end + 16]].forEach(([a, b], k) => { const i = 24 + (n + k) * 4; u.set([y(a), y(b), 0, 16 * d], i); u[i + 32] = 2; }); return u;
}
