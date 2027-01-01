// SRQuestions/Table 的 TableLayout.swift、TableBoard.swift 照抄成的 JS，一个分支对一个分支。
// 云端没有 Swift，先拿它和小程序的真代码比；证明不了 Swift 能编译、能跑。源文件一改，check.mjs 会报「照抄的旧了」。
const max = Math.max, min = Math.min, clamp = x => max(0, min(1, x)), mix = (a, b, t) => a + (b - a) * t, sum = (a, f) => a.reduce((s, x) => s + f(x), 0);
export const smooth = (a, b, x) => { const t = clamp((x - a) / (b - a)); return t * t * (3 - 2 * t); };
const NF = new Set('，。？！、：；」』》）”’…→%'), NL = new Set('「『《（“‘');

export function wrap(text, width, m) {
  let tokens = [], last = 0;
  for (const c of text) { const g = c === '—' ? 2 : c === '…' ? 3 : /[0-9A-Za-z:.-]/.test(c) ? 1 : 0; if (g && g === last) tokens[tokens.length - 1] += c; else tokens.push(c); last = g; }
  tokens = tokens.flatMap(t => ([...t].length > 1 && m(t) > width ? [...t] : [t]));
  const lines = []; let s = '';
  for (const t of tokens) {
    const isLong = [...t].length > 1;
    if (!s || (NF.has([...t][0]) && !isLong) || m(s + t) <= width) { s += t; continue; }
    let next = t; const a = [...s]; if (a.length > 1 && NF.has([...t][0])) { next = a.pop() + t; s = a.join(''); } else if (a.length > 1 && NL.has(a[a.length - 1])) { next = a.pop() + t; s = a.join(''); }
    lines.push(s); s = next.trim() ? next : '';
  }
  if (s) lines.push(s); return lines;
}
function columns(t, z, wide, m) {
  const L = t.columns.map((c, i) => { const w = max(m(c, z, true), z, ...t.rows.map(r => m(r.cells[i], z, false))); return { least: min(z * 3.1, w) + 1, want: w + 1 }; });
  const least = sum(L, l => l.least), over = sum(L, l => l.want - l.least), room = wide - 9 * (L.length - 1);
  if (least >= room) return L.map(l => l.least * room / least); if (least + over <= room) return L.map(l => l.want + (room - least - over) / L.length);
  return L.map(l => l.least + (room - least) * (l.want - l.least) / over);
}
export function layout(t, screen, top, bottom, m) {
  const x = 12, w = screen - 24, inner = w - 26, rz = screen < 350 ? 13 : 14, rlh = Math.round(rz * 1.5), key = t.rules.reduce((a, r) => max(a, m(r.k, rz, true)), 0) + 8, rr = w - 8 - key;
  const rules = t.rules.map(r => { const lines = wrap(r.t, rr, s => m(s, rz, false)); let short = [...r.t]; if (lines.length > 1) { while (short.length && m(short.join('') + '…', rz, false) > rr) short.pop(); short.push('…'); } return { key: r.k, lines, short: short.join(''), x: 0, width: 0 }; });
  const all = sum(rules, r => r.lines.length * rlh + 4), room = bottom - 30 - top, folded = all > room * .34; let rh = rules.length ? (folded ? rules.length * (rlh + 4) : all) + 12 : 0, o;
  for (const z of [17, 16, 15, 14, 13, 12]) {
    const lh = Math.round(z * 1.36), cw = columns(t, z, inner, m), hz = z < 14 ? z - 1 : z, hlh = Math.round(hz * 1.3), head = t.columns.map((c, i) => wrap(c, cw[i], s => m(s, hz, true))), lines = t.rows.map(r => cw.map((_, i) => wrap(r.cells[i], cw[i], s => m(s, z, false))));
    o = { size: z, lineHeight: lh, headSize: hz, headLineHeight: hlh, columnWidth: cw, head, headHeight: max(...head.map(h => h.length)) * hlh + 14, rows: t.rows.map((r, i) => ({ id: r.id, cells: lines[i], height: max(44, max(...lines[i].map(c => c.length)) * lh + 16) })) };
    o.total = sum(o.rows, r => r.height); if (rh + o.headHeight + o.total + 8 <= room && ![...lines, head].some(r => r.some(c => c.length > 2))) break;
  }
  const chips = folded && room - rh - o.headHeight - 8 < min(150, o.total); if (chips) { rh = 38; rules.forEach((r, i) => { r.width = w / rules.length; r.x = x + r.width * i; }); }
  const spare = room - rh - o.headHeight - o.total - 8; if (spare > 0) o.rows.forEach(r => { const more = min(18, spare / o.rows.length); r.height += more; o.total += more; });
  o.columnX = []; let at = x + 13; for (const c of o.columnWidth) { o.columnX.push(at); at += c + 9; } let y = 0; for (const r of o.rows) { r.y = y; y += r.height; }
  const viewHeight = min(o.total, room - rh - o.headHeight - 8);
  return { ...o, x, width: w, top, rules, ruleSize: rz, ruleLineHeight: rlh, keyWidth: key, isFolded: folded, isChips: chips, tableTop: top + rh, viewHeight, most: max(0, o.total - viewHeight), body: top + rh + o.headHeight };
}

export class Board {
  constructor(l, { struck = [], reduced = false } = {}) {
    Object.assign(this, { l, reduced, stage: 'play', selected: null, isLost: false, scroll: 0, hot: 0, open: null, shown: reduced ? 1 : 0, win: 0, wait: 0, shake: 0, shaking: null, time: 0, demo: null, hand: null, showing: null, turn: 0, idle: 0, hasTouched: false, speed: 0, goal: null, t: 0, verdict: null, cues: [] });
    this.rows = l.rows.map(r => { const s = struck.includes(r.id); return { id: r.id, isStruck: s, isBad: false, on: 0, startX: l.x + l.width / 2, cut: s ? 1 : 0, direction: 1, wrong: 0 }; }); this.rules = l.rules.map(() => ({ hot: 0, open: 0 }));
  }
  get isBusy() { return this.stage !== 'play'; } get isStopped() { return this.stage === 'done' || this.stage === 'end'; } get button() { return this.stage !== 'play' || this.selected == null ? '' : this.isLost ? '重试' : '确认'; }
  ruleY(i) { const l = this.l; return l.isChips ? l.top : l.rules.slice(0, i).reduce((y, r) => y + (l.isFolded ? 1 : r.lines.length) * l.ruleLineHeight + 4, l.top); }
  ruleAt(x, y) {
    const l = this.l, find = f => { const i = l.rules.findIndex(f); return i < 0 ? null : i; };
    if (l.isChips) { if (this.open != null && y > l.top + 34 && y < l.top + 44 + l.rules[this.open].lines.length * l.ruleLineHeight) return this.open; return find(r => y > l.top - 8 && y <= l.top + 34 && x >= r.x && x < r.x + r.width); }
    return find((r, i) => y >= this.ruleY(i) - 2 && y < this.ruleY(i) + (l.isFolded && this.open !== i ? 1 : r.lines.length) * l.ruleLineHeight + 3);
  }
  rowAt(y) { const v = y - this.l.body; if (v < 0 || v > this.l.viewHeight) return null; const i = this.l.rows.findIndex(r => v + this.scroll >= r.y && v + this.scroll < r.y + r.height); return i < 0 ? null : i; }
  bound(y) { return max(0, min(this.l.most, y)); }
  touched() { this.showing = null; this.demo = null; this.idle = 0; this.hasTouched = true; }
  down(x, y) { if (this.isBusy || this.hand) return false; this.touched(); this.goal = null; this.speed = 0; if (this.shown < 1) this.shown = 1; const rule = this.ruleAt(x, y), row = rule == null ? this.rowAt(y) : null; this.hand = { x, y, row, rule, scroll: this.scroll, grip: '', x1: x, y1: y }; return row != null || rule != null; }
  move(x, y) { const h = this.hand; if (!h) return; const dx = x - h.x, dy = y - h.y; if (!h.grip && Math.hypot(dx, dy) > 8) h.grip = Math.abs(dx) > Math.abs(dy) && h.row != null ? 'cut' : 'roll'; h.x1 = x; if (h.grip === 'roll') { this.speed = mix(this.speed, (h.y1 - y) * 60, .5); h.y1 = y; this.scroll = this.bound(h.scroll - dy); } }
  up(cancelled = false) {
    const h = this.hand; if (!h) return; this.hand = null; if (cancelled) { this.speed = 0; return; }
    if (h.grip === 'cut') { const far = h.x1 - h.x; if (h.row != null && Math.abs(far) > this.l.width * .26) this.mark(h.row, !this.rows[h.row].isStruck, far < 0 ? -1 : 1); }
    else if (!h.grip) { this.speed = 0; if (h.row != null) { if (this.l.isChips) this.open = null; this.pick(h.row, h.x); } else if (h.rule != null) this.toggle(h.rule); }
  }
  strike(i) { if (this.rows[i]) { this.touched(); this.mark(i, !this.rows[i].isStruck, 1); } }
  mark(i, on, d) { if (this.isBusy || this.rows[i].isStruck === on) return; this.rows[i].isStruck = on; this.rows[i].direction = d; if (on && this.selected === i) this.selected = null; this.cues.push('snap'); }
  choose(i) { if (this.isBusy || !this.rows[i]) return; this.touched(); this.show(i); this.pick(i, null); }
  pick(i, x) { if (this.isBusy) return; const r = this.rows[i]; this.cues.push('touch'); if (r.isBad) { this.shake = .5; this.shaking = i; return; } r.isStruck = false; if (this.selected !== i) { this.selected = i; r.on = 0; r.startX = x ?? this.l.x + 30; this.isLost = false; } }
  restoreAll() { if (this.stage !== 'play' || !this.rows.some(r => r.isStruck)) return; this.touched(); this.rows.forEach(r => { r.isStruck = false; }); this.cues.push('snap'); }
  canOpen(i) { return this.l.isFolded && !!this.l.rules[i] && (this.l.isChips || this.l.rules[i].lines.length > 1); }
  toggle(i) { if (this.canOpen(i)) { this.touched(); this.open = this.open === i ? null : i; } }
  submit() { if (this.isBusy || this.selected == null) return; this.waitAgain(); this.cues.push('snap', 'answer ' + this.selected); }
  resend() { if (this.stage === 'hold') this.verdict = null; else if (this.stage === 'play' && this.selected != null) this.waitAgain(); }
  release() { this.isLost = false; if (this.stage === 'hold') { this.stage = 'play'; this.verdict = null; this.idle = 0; } }
  waitAgain() { this.hand = this.showing = this.demo = this.verdict = null; this.isLost = false; this.stage = 'hold'; this.t = 0; if (this.selected != null) this.show(this.selected); }
  show(i) { const r = this.l.rows[i], v = this.l.viewHeight; this.goal = this.bound(r.y < this.scroll ? r.y : r.y + r.height > this.scroll + v ? r.y + r.height - v : this.scroll); }
  receive(v, pick) { if (!['play', 'hold', 'bad'].includes(this.stage)) return; if (this.stage !== 'hold') { if (v.o === 'back') return; this.hand = null; this.stage = 'hold'; this.t = .62; this.isLost = false; } if (this.rows[pick]) this.selected = pick; this.verdict = v; }
  restore(wrong, rule, id) {
    this.rows.forEach(r => { if (wrong.includes(r.id)) { r.isBad = true; r.wrong = 1; } });
    if (rule > 0 && this.rules[rule - 1]) { this.hot = rule; this.rules[rule - 1].hot = 1; if (this.l.isFolded) { this.open = rule - 1; this.rules[rule - 1].open = 1; } }
    const i = this.rows.findIndex(r => r.id === id); if (i >= 0 && !this.rows[i].isBad && !this.rows[i].isStruck) { this.selected = i; this.rows[i].on = 1; this.show(i); this.scroll = this.goal; }
  }
  static finished(i, l) { const b = new Board(l, { reduced: true }); b.selected = i; b.finish(); b.cues = []; return b; }
  finish() { this.stage = 'done'; this.win = 1; this.wait = 0; this.rows.forEach((r, i) => { r.on = i === this.selected ? 1 : 0; }); this.cues.push('settle'); }
  judge() {
    const t = this.t, still = this.reduced, v = this.verdict;
    if (this.stage === 'hold') {
      if (!v || t < (still ? .1 : .62)) return; this.t = 0;
      if (v.o === 'back') { this.stage = 'play'; this.isLost = true; this.idle = 0; }
      else if (v.o === 'win') { this.stage = 'win'; this.hot = 0; this.open = null; this.rows.forEach(r => { r.isStruck = false; }); this.cues.push('right'); }
      else { this.stage = 'bad'; if (this.selected != null) { this.rows[this.selected].isBad = true; this.shaking = this.selected; } this.selected = null; this.hot = this.rules[v.rule - 1] ? v.rule : 0; if (this.hot && this.l.isFolded) this.open = this.hot - 1; this.shake = 1; this.cues.push('wrong'); }
    } else if (this.stage === 'bad') { if (t > (still ? .1 : 1.15)) { this.idle = 0; if (v.over) { this.stage = 'end'; this.cues.push('settle'); } else this.stage = 'play'; } }
    else if (this.stage === 'win') { this.win = still ? 1 : smooth(.1, .85, t); if (t > (still ? .05 : 1.35)) this.finish(); }
  }
  step(dt) {
    this.time += dt; this.t += dt; let on = false; const l = this.l, still = this.reduced;
    if (this.shown < 1) { this.shown = clamp(this.time / .9); on = true; if (this.shown >= 1) this.showing ??= { row: 0, isCut: true, t: -.5 }; }
    if (this.isBusy && !this.isStopped) { this.judge(); on = true; }
    const go = (v, want, k) => { if (still || Math.abs(want - v) < .004) return want; on = true; return v + (want - v) * (1 - Math.exp(-dt * k)); };
    this.wait = go(this.wait, this.stage === 'hold' ? 1 : 0, 9); this.demonstrate(dt); if (this.showing) on = true;
    this.rows.forEach((r, i) => {
      const h = this.hand, d = this.demo; let want = r.isStruck ? 1 : 0, lit = this.selected === i ? 1 : 0, pace = 14;
      if (h && h.row === i) { if (h.grip === 'cut') { const far = clamp(Math.abs(h.x1 - h.x) / (l.width * .8)); want = r.isStruck ? 1 - far : far; r.direction = h.x1 < h.x ? -1 : 1; pace = 40; } else if (!h.grip && !lit && !r.isStruck) lit = .3; }
      else if (d && d.row === i) { if (d.isCut && !r.isStruck) { want = d.amount * .5; r.direction = 1; } else if (!d.isCut && !lit) lit = d.amount * .5; }
      r.cut = go(r.cut, want, pace); r.on = go(r.on, lit, 10); r.wrong = go(r.wrong, r.isBad ? 1 : 0, 6);
    });
    this.rules.forEach((r, i) => { r.hot = go(r.hot, this.hot === i + 1 ? 1 : 0, 6); r.open = go(r.open, this.open === i ? 1 : 0, 14); });
    if (this.shake > .01) { this.shake = still ? 0 : this.shake * Math.exp(-dt * 5); on = true; } else this.shake = 0;
    if (this.goal != null) { this.scroll = go(this.scroll, this.goal, 10); if (this.scroll === this.goal) this.goal = null; } else if (!this.hand && Math.abs(this.speed) > 6) { this.scroll = this.bound(this.scroll + this.speed * dt); this.speed *= Math.exp(-dt * 4.5); if (this.scroll <= 0 || this.scroll >= l.most) this.speed = 0; on = true; }
    return on || !!this.hand;
  }
  demonstrate(dt) {
    if (this.stage !== 'play' || this.hand || this.shown < 1) { this.showing = this.demo = null; return; }
    if (this.reduced) { this.demo = !this.hasTouched && this.selected == null && !this.rows.some(r => r.isStruck || r.isBad) ? { row: 0, isCut: true, amount: 1 } : null; return; }
    if (!this.showing) { this.idle += dt; if (this.idle >= 5) { this.idle = 0; const free = this.rows.map((_, i) => i).filter(i => { const q = this.l.rows[i], r = this.rows[i]; return !r.isStruck && !r.isBad && i !== this.selected && q.y >= this.scroll && q.y + q.height <= this.scroll + this.l.viewHeight + 1; }); if (free.length) this.showing = { row: free[this.turn % free.length], isCut: this.turn % 2 === 0, t: 0 }; } }
    const s = this.showing; if (s) { s.t += dt; if (s.t > 1.05) { this.turn += 1; this.showing = null; } }
    this.demo = this.showing && this.showing.t > 0 ? { row: this.showing.row, isCut: this.showing.isCut, amount: Math.sin(Math.PI * clamp(this.showing.t / 1.05)) } : null;
  }
}
export function boxes(b) { const l = b.l, u = b.win, all = l.headHeight + l.viewHeight, last = b.selected == null ? 0 : l.rows[b.selected].height + 8, top = mix(l.tableTop, l.tableTop + (all - l.headHeight - last) * .36, u); let y = top + l.headHeight - b.scroll * (1 - u); return { top, height: mix(all, l.headHeight + last, u) + 6, rows: l.rows.map((r, i) => { const h = i === b.selected ? mix(r.height, last, u) : r.height * (1 - u), o = [y, h]; y += h; return o; }) }; }
