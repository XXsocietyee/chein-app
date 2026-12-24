// 分类走纸的镜像：SortingLayout.swift 的 QZSortingRoll 和 SortingBoard.swift 里和划线、走纸有关的几个函数，一个对一个照抄。改了那边要跟着改这边。
// 只抄手怎么动、线怎么走、纸怎么走；洇开、烫印、磨圆拐角这些画面上的不抄。
const max = Math.max, min = Math.min, abs = Math.abs, exp = Math.exp, hypot = Math.hypot;
export const HIGH = .6, LOW = .25, FASTEST = 160, PULL = 1.4;
export class Roll {
  constructor(l) { this.top = l.top; this.tall = max(1, l.view - l.top); this.over = l.over; this.y = 0; }
  get isOn() { return this.over > 0; }
  get from() { return this.top + this.y; } get to() { return this.top + this.y + this.tall; }
  hold(v) { return min(this.over, max(0, v)); }
  keeping(at) { return this.hold(min(at - this.top - LOW * this.tall, max(at - this.top - HIGH * this.tall, this.y))); }
  showing(r) { return this.hold((r.top + r.bottom) / 2 - this.top - this.tall * .45); }
  step(dt, goal, held, reduced, rate = 8) { if (!this.isOn) return 0; const far = this.hold(goal) - this.y, was = this.y; if (reduced || abs(far) < .3) this.y = this.hold(goal); else if (held) this.y += max(-FASTEST, min(FASTEST, far * PULL)) * dt; else this.y += far * (1 - exp(-dt * rate)); return this.y - was; }
  drag(dy) { this.y = this.hold(this.y - dy); }
}
export class Board {
  constructor(l, { reduced = false } = {}) { Object.assign(this, { sheet: l, reduced, roll: new Roll(l), rows: l.rows.map(r => ({ ...r, side: 0 })), stage: 'draw', time: 0, tip: [l.middle, l.start], raw: [l.middle, l.start], torn: 0, frontY: l.top - 40, lock: 0, full: false, asked: false, verdict: null, owed: 0, finish: 0, looked: null, finger: null, jam: null, wait: 0, backTo: 0, cues: [] }); }
  get isWaiting() { return this.asked && !this.verdict; }
  edge(r, side) { const { left, right, middle } = this.sheet, g = min(62, (right - left) / 2 - 17 - r.width / 2); return side < 0 ? middle - r.width / 2 + g - 13 : middle + r.width / 2 - g + 13; }
  down(x, sy) { if (this.finger || !['draw', 'pull'].includes(this.stage)) return; const y = sy + this.roll.y, near = hypot(x - this.tip[0], y - min(this.tip[1], this.sheet.bottom)); this.finger = { last: [x, y], start: [x, y], far: 0, drawing: this.stage === 'draw', editing: this.stage === 'pull' && !this.asked && near < 56, near: near < 110, looking: this.roll.isOn && this.stage === 'pull' && !this.asked ? null : false, moved: false }; }
  move(x, sy) {
    const f = this.finger; if (!f) return; const y = sy + this.roll.y; let dx = x - f.last[0], dy = y - f.last[1]; if (hypot(dx, dy) < .5) return;
    f.last = [x, y]; const far = hypot(x - f.start[0], y - f.start[1]);
    if (f.editing && far > 7) { f.editing = false; if (y - f.start[1] < -abs(x - f.start[0])) { f.drawing = true; this.stage = 'draw'; f.near = true; f.looking = false; this.looked = null; } }
    if (!f.drawing && !f.editing && f.looking === null && far > 6) f.looking = abs(y - f.start[1]) > abs(x - f.start[0]);
    if (!f.drawing && f.looking === true) { this.roll.drag(dy); this.looked = this.roll.y; f.moved = true; f.last = [x, sy + this.roll.y]; f.start = [x, f.last[1]]; return; }
    if (far > 4) f.moved = true;
    if (f.drawing) { if (f.near && far > 4) { dx += (x - this.raw[0] - dx) * .3; dy += (y - this.raw[1] - dy) * .3; } this.draw(dx, dy); return; }
    if (far > 6 && far > f.far) { const g = far - max(6, f.far); f.far = far; this.pull(g); } else if (far < f.far - 12) { f.start = [x, y]; f.far = 0; }
  }
  up() {
    const f = this.finger; if (!f) return; this.finger = null;
    if (this.full && f.far === 0 && f.looking !== true && hypot(f.last[0] - f.start[0], f.last[1] - f.start[1]) < 7) { const i = this.row(f.last[1]); if (i !== null) this.flip(i); }
    const last = this.rows.at(-1); if (this.stage === 'draw' && last.side && this.raw[1] > (last.top + last.bottom) / 2) this.draw(0, 99, true);
    if (this.stage === 'draw' && this.full) { this.stage = 'pull'; this.looked = null; }
  }
  row(y) { let b = null; this.rows.forEach((r, i) => { const reach = max(8, (44 - (r.bottom - r.top)) / 2), far = max(r.top - y, y - r.bottom, 0), mid = abs(y - (r.top + r.bottom) / 2); if (far > reach || (b && (b.far < far || (b.far === far && b.mid <= mid)))) return; b = { i, far, mid }; }); return b?.i ?? null; }
  flip(i) {
    if (!['draw', 'pull'].includes(this.stage) || this.asked || i < this.lock) return; const R = this.rows; for (let j = this.lock; j < i; j++) R[j].side ||= 1; R[i].side = R[i].side > 0 ? -1 : 1;
    const last = R.findLastIndex(r => r.side), all = R.every(r => r.side); this.raw = [this.sheet.middle, R[last].bottom + (all ? 12 : 6)]; this.full = all; this.stage = all ? 'pull' : 'draw'; if (!all) this.raw[1] = min(this.raw[1], R[last + 1].top - 8);
  }
  reveal(i) { if (!this.roll.isOn || this.finger || this.asked || !['draw', 'pull'].includes(this.stage)) return; this.looked = i === null ? 0 : this.roll.showing(this.sheet.rows[i]); }
  draw(dx, dy, free = false) {
    const l = this.sheet, last = this.rows.at(-1), n = max(1, Math.ceil(hypot(dx, dy) / 5)), low = this.lock > 0 ? this.rows[this.lock - 1].bottom + 8 : l.start - 6, high = last.bottom + 12, kept = this.roll.isOn && !free, ceiling = kept ? min(high, max(this.raw[1], this.roll.to)) : high, floor = kept ? max(low, min(this.raw[1], this.roll.from)) : low;
    for (let k = 0; k < n; k++) { this.raw = [max(l.left + 14, min(l.right - 14, this.raw[0] + dx / n)), max(floor, min(ceiling, this.raw[1] + dy / n))];
      for (let j = this.lock; j < this.rows.length; j++) { const r = this.rows[j]; if (this.raw[1] < r.top - 7) { r.side = 0; continue; } if (this.raw[1] > r.bottom + 5) continue; if (!r.side) r.side = this.raw[0] < l.middle ? -1 : 1; else if ((this.raw[0] - l.middle) * r.side < -30) r.side = -r.side; }
      this.full = this.raw[1] >= high - .5; }
  }
  ask() { if (this.asked) return; this.asked = true; this.verdict = null; this.looked = null; this.cues.push('submit'); }
  pull(d) {
    if (this.stage !== 'pull') return; this.ask(); let left = d / 32; const n = this.rows.length;
    while (left > 0) { const k = Math.floor(this.torn + 1e-6), row = k - 1; if (row >= 0 && row < n && this.isWaiting) { this.owed += left * 32; this.torn = min(k + .2, this.torn + left * .1); return; }
      if (row >= 0 && row < n && row === this.verdict?.bad) { this.jam = row; this.torn = min(k + .3, this.torn + left * .25); this.strain = min(1, (this.strain || 0) + left / 1.5); if (this.strain >= 1) this.stick(); return; }
      if (k > n) return; const step = min(left, k + 1 - this.torn); this.torn += step; left -= step; if (this.torn < k + 1 - 1e-6) continue; this.torn = k + 1; if (this.torn >= n + 1) { this.stage = 'parted'; this.finger = null; this.owed = 0; this.wait = 0; return; } }
  }
  receive(v) { if (!this.isWaiting) return; this.verdict = v; this.strain = 0; this.owed = 9999; }
  release() { if (!this.isWaiting) return; this.asked = false; this.owed = 0; this.torn = 0; this.stage = 'pull'; if (this.roll.isOn) this.looked = this.roll.y; }
  stick() { this.stage = 'held'; this.finger = null; this.owed = 0; this.wait = 0; }
  get goal() {
    const R = this.roll; switch (this.stage) {
      case 'draw': return this.looked ?? (!this.finger && this.lock === 0 && this.raw[1] <= this.sheet.start ? 0 : R.keeping(this.raw[1]));
      case 'pull': return this.looked ?? (this.asked || this.torn > 0 ? R.keeping(this.frontY) : R.over);
      case 'held': return R.keeping(this.frontY); case 'back': return R.keeping(this.backTo);
      case 'parted': return R.over; default: return R.y; }
  }
  rollOn(dt) {
    if (!this.roll.isOn) return; const f = this.finger, moving = !!f && f.drawing && f.moved; if (moving) this.looked = null;
    const held = moving && !this.full && this.raw[1] > this.roll.from - 1 && this.raw[1] < this.roll.to + 1, dy = this.roll.step(dt, this.goal, held, this.reduced, this.asked ? 16 : 8); if (!dy || !f) return;
    f.last[1] += dy; f.start[1] += dy; if (!held) return; if (this.reduced) f.near = false; else { this.draw(0, dy); this.tip[1] += dy; }
  }
  step(dt) {
    if (this.stage === 'settled') return; this.time += dt; const fast = this.reduced ? 1 : 1 - exp(-dt * 16);
    if (this.stage === 'held') { this.wait += dt; if (this.wait > (this.reduced ? .1 : .5)) { const i = this.jam ?? 0; this.lock = i; this.backTo = i > 0 ? this.rows[i - 1].bottom + 8 : this.sheet.start; this.torn = 0; this.jam = null; this.asked = false; this.verdict = null; this.looked = null; this.stage = 'back'; } }
    if (this.stage === 'back') { this.raw[1] = max(this.backTo, this.raw[1] - dt * (this.reduced ? 9999 : 900)); this.full = false; for (let j = this.lock; j < this.rows.length; j++) if (this.raw[1] < this.rows[j].top - 7) this.rows[j].side = 0; if (this.raw[1] <= this.backTo) this.stage = 'draw'; }
    if (this.owed > 0 && this.stage === 'pull' && !this.isWaiting) { const d = this.reduced ? this.owed : min(this.owed, dt * 700); this.owed -= d; this.pull(d); }
    const goal = this.full ? [this.raw[0], this.sheet.bottom + 12] : this.raw; this.tip[0] += (goal[0] - this.tip[0]) * fast; this.tip[1] += (goal[1] - this.tip[1]) * fast;
    const marks = [this.sheet.top - 26, ...this.rows.map(r => r.top - 9), this.sheet.bottom + 250], k = min(marks.length - 1, Math.floor(this.torn)), part = this.torn - k, y = k >= marks.length - 1 ? marks.at(-1) : marks[k] + (marks[k + 1] - marks[k]) * (this.reduced ? part : part ** 1.9);
    this.frontY += (y - this.frontY) * (this.reduced ? 1 : 1 - exp(-dt * 13)); this.rollOn(dt);
    if (this.stage === 'parted') { this.finish = min(1, this.finish + dt / (this.reduced ? .1 : 1.35)); if (this.finish >= 1) { this.wait += dt; if (this.wait > (this.reduced ? .05 : .35)) this.stage = 'settled'; } }
  }
}
