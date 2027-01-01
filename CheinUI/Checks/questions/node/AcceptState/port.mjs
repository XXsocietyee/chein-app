// Shared/ 和 Shell/ 里那几份 Swift 照抄成的 JS，一个分支对一个分支，只为在没有 Swift 的地方先把流程走一遍。
// 它证明不了 Swift 能编译、能跑。源文件一改，check.mjs 就报「照抄的这份旧了」，不会拿旧的说过。
// 作答：{t:'pick',index,id} {t:'picks',ids} {t:'slots',map} {t:'order',ids} {t:'pairs',list:[[左,右]]} {t:'placement',map} {t:'round',bin,rows,inside} {t:'branch',index,id}
const has = (o, k) => Object.prototype.hasOwnProperty.call(o, k), uniq = a => new Set(a).size === a.length, clone = v => (v === undefined ? undefined : JSON.parse(JSON.stringify(v)));
export const same = (a, b) => JSON.stringify(sort(a)) === JSON.stringify(sort(b));
function sort(v) { return Array.isArray(v) ? v.map(sort) : v && typeof v === 'object' ? Object.fromEntries(Object.keys(v).sort().map(k => [k, sort(v[k])])) : v ?? null; }

// ---------- QuestionContracts.swift ----------
export const fillable = s => s.kind === 'BLANK' || s.kind === 'FILLED';
export const payloadJSON = p => ({
  pick: () => ({ mode: 'pick', index: p.index, optionId: p.id }), picks: () => ({ mode: 'pick', optionIds: p.ids }), slots: () => ({ slots: p.map }), order: () => ({ order: p.ids }), pairs: () => ({ pairs: p.list }),
  placement: () => ({ placement: p.map }), round: () => ({ cat: p.bin, rows: p.rows, in: p.inside }), branch: () => ({ index: p.index, optionId: p.id }),
})[p.t]();

// ---------- QuestionJudge.swift ----------
export const STEPWISE = ['match', 'sorting', 'order', 'spell'];
export const text = (map, slots) => slots.map(s => map[s.index] ?? s.char).join('');
export function checkOf(p, body) {
  if (p.t === 'pairs' && body.kind === 'match') return p.list.length === 1 ? { pair: p.list[0] } : null;
  if (p.t === 'round' && body.kind === 'sorting') return { cat: p.bin, rows: p.rows, in: p.inside };
  if (p.t === 'order' && body.kind === 'order') return { order: p.ids };
  if (p.t === 'slots' && body.kind === 'spell') return { text: text(p.map, body.slots) };
  return null;
}
export function confirmedOf(j, body) {
  const d = j.done; if (!d || typeof d !== 'object') return null;
  if (body.kind === 'match') return d.pairs?.length ? { t: 'pairs', list: clone(d.pairs) } : null;
  if (body.kind === 'sorting') return d.placement && Object.keys(d.placement).length ? { t: 'placement', map: { ...d.placement } } : null;
  if (body.kind === 'order') return d.order?.length ? { t: 'order', ids: [...d.order] } : null;
  if (body.kind === 'spell') {
    const c = [...(d.text ?? '')]; if (!c.length || c.length !== body.slots.length) return null;
    const map = {}; body.slots.forEach((s, i) => { if (fillable(s)) map[s.index] = c[i]; }); return { t: 'slots', map };
  }
  return null;
}
/** 选字的残字：个数不对、有不是数的、框是反的，当没有 */
export function stubOf(s) {
  const num = v => Array.isArray(v) && v.every(x => typeof x === 'number' && Number.isFinite(x)), fine = v => num(v) && v.every(x => Math.abs(x) < 1e5);
  if (!s || !Array.isArray(s.d) || !num(s.box) || !num(s.o) || !s.d.every(num)) return null;
  return s.box.length === 4 && s.o.length === 2 && fine(s.box) && s.box[2] > s.box[0] && s.box[3] > s.box[1] && s.o.every(x => Math.abs(x) < .5) && s.d.every(r => r.length >= 6 && r.length % 2 === 0 && fine(r)) ? { box: s.box, o: s.o, d: s.d } : null;
}
/** 分类做完了几轮，空的也算：服务器给了 done.rounds 就用它；老服务器只给 placement，看认下的条目里排得最后的那一类 */
function roundsOf(j, body) {
  if (body.kind !== 'sorting') return null; const given = whole(j.done?.rounds); if (given != null) return Math.max(0, Math.min(body.bins.length, given));
  let prefix = 0; while (prefix < body.bins.length && j.done?.cats?.[body.bins[prefix].id] != null) prefix++; if (prefix) return prefix;
  const c = body.kind === 'sorting' ? confirmedOf(j, body) : null; if (!c) return null;
  const n = body.bins.map(b => Object.values(c.map).includes(b.id)).lastIndexOf(true); return n < 0 ? null : n + 1;
}
export function slips(j, body) {
  if (j.kind !== body.kind) return 0; const solved = j.result === 'solved';
  return Math.max(0, j.seq - (body.kind === 'match' ? j.done?.pairs?.length ?? 0 : body.kind === 'sorting' ? (solved ? body.bins.length - 1 : roundsOf(j, body) ?? 0) : solved ? 1 : 0));
}
function shown(j, body, tried) {
  const t = txt(j.peek?.text); if (body.kind !== 'order' || t == null) return null;
  const ids = body.items.map(x => x.id), at = {}; for (const id of ids) { const n = whole(j.peek.at?.[id]); if (n != null) at[id] = n; }
  if (tried && tried.length === ids.length && same([...tried].sort(), [...ids].sort())) { let n = null; for (const id of tried) { n = at[id] ?? (n == null ? null : n + 1); if (n != null) at[id] = n; } }
  return t.trim() && ids.every(id => at[id] >= 0 && at[id] < ids.length) && uniq(Object.values(at)) ? { text: t, at } : null;
}
export function judgeVerdict(j, body, { word = null, tried = null } = {}) {
  if (j.kind !== body.kind) return null;
  const ids = body.kind === 'spell' ? j.bad.filter(n => Number.isInteger(n) && body.slots[n]).map(n => String(body.slots[n].index)) : j.bad.filter(x => typeof x === 'string');
  const base = { rule: 0, reply: '', cooldown: 0, seq: j.seq, confirmed: confirmedOf(j, body), rounds: roundsOf(j, body), peek: null, word: null };
  return j.result === 'step' ? { o: 'step', ...base } : j.result === 'solved' ? { o: 'right', ...base, word } : j.result === 'wrong' ? { o: 'wrong', wrongIDs: ids, ...base, reply: saidOf(j.text), peek: shown(j, body, tried) } : null;
}
export const V = (o, x = {}) => ({ o, reply: '', wrongIDs: null, cooldown: 0, seq: null, confirmed: null, rounds: null, peek: null, word: null, rule: 0, ...x });

// ---------- QuestionSession.swift ----------
/** 连同是不是多选一起看 */
export const fitsQ = (p, q) => (!['choice', 'image'].includes(q.body.kind) || (p.t === 'picks') === (q.isMulti === true)) && fits(p, q.body);
export function fits(p, b) {
  const ids = l => l.map(x => x.id);
  if (p.t === 'pick' && (b.kind === 'choice' || b.kind === 'image')) return b.items[p.index]?.id === p.id;
  if (p.t === 'picks' && ['choice', 'image'].includes(b.kind)) return p.ids.length > 0 && uniq(p.ids) && p.ids.every(x => ids(b.items).includes(x));
  if (p.t === 'slots' && b.kind === 'spell') { const open = b.slots.filter(fillable).map(s => String(s.index)), k = Object.keys(p.map); return k.length > 0 && k.every(i => open.includes(i) && p.map[i] !== ''); }
  if (p.t === 'order' && b.kind === 'order') return p.ids.length === b.items.length && same([...new Set(p.ids)].sort(), [...new Set(ids(b.items))].sort());
  if (p.t === 'round' && b.kind === 'sorting') return ids(b.bins).includes(p.bin) && uniq(p.rows) && p.rows.every(x => ids(b.items).includes(x)) && uniq(p.inside) && p.inside.every(x => p.rows.includes(x));
  if (p.t === 'pairs' && b.kind === 'match') return p.list.length > 0 && uniq(p.list.map(x => x[0])) && uniq(p.list.map(x => x[1])) && p.list.every(x => ids(b.left).includes(x[0]) && ids(b.right).includes(x[1]));
  if (p.t === 'placement' && b.kind === 'sorting') { const k = Object.keys(p.map); return k.length > 0 && k.every(x => ids(b.items).includes(x)) && k.every(x => ids(b.bins).includes(p.map[x])); }
  if (p.t === 'branch' && b.kind === 'story') return b.step.options[p.index]?.id === p.id;
  return false;
}
export function added(p, confirmed) {
  if (p.t === 'pairs' && confirmed?.t === 'pairs') return { t: 'pairs', list: [...confirmed.list, ...p.list] };
  if (p.t === 'round') { const map = Object.fromEntries(p.inside.map(x => [x, p.bin])); if (confirmed?.t === 'placement') for (const k in confirmed.map) if (!has(map, k)) map[k] = confirmed.map[k]; return { t: 'placement', map }; }
  return p;
}
export class Session {
  constructor(question, { missedBefore = false, passed = null } = {}) {
    this.question = { confirmed: null, rounds: 0, ...clone(question) }; this.missedBefore = missedBefore; this.pending = null; this.misses = 0; this.readyAt = 0; this.seq = 0; this.final = null;
    this.phase = passed ? (passed.o === 'ended' ? 'ended' : 'right') : 'entering'; this.verdict = passed;
  }
  get body() { return this.question.body; }
  get canTouch() { return this.phase === 'playing' || this.phase === 'wrong'; }
  get isOver() { return this.phase === 'right' || this.phase === 'ended'; }
  get canContinue() { return this.isOver && !this.final; }
  get firstTry() { return this.misses === 0 && !this.missedBefore; }
  go(p, v = null) { this.phase = p; this.verdict = v; }
  restore(j, id = 'restored') {
    if (this.phase !== 'entering' || j.kind !== this.body.kind) return;
    this.seq = j.seq; if (slips(j, this.body) > 0) this.missedBefore = true;
    const v = judgeVerdict(j, this.body); if (!v) return;
    this.question.confirmed = v.confirmed; this.question.rounds = v.rounds ?? 0; this.keep(v);
    if (v.o === 'wrong') this.missedBefore = true;
    if (v.o === 'right') this.finish(v, id);
  }
  entered() { if (this.phase === 'entering') this.go('playing'); }
  touched() { if (this.phase === 'wrong') this.go('playing'); }
  submit(p, now, id) {
    if (!this.canTouch || now < this.readyAt || !fitsQ(p, this.question) || this.overlaps(p)) return null;
    this.pending = { id, questionID: this.question.id, payload: clone(p), seq: this.question.checkSteps !== false && STEPWISE.includes(this.body.kind) ? this.seq : null }; this.go('sending'); return this.pending;
  }
  resend() { if (this.phase !== 'unsent' || !this.pending) return null; this.go('sending'); return this.pending; }
  /** 限时到了：没送到的不算，收题；还在等回执的先等 */
  expire(v) { if (this.isOver || this.phase === 'sending') return false; this.pending = null; this.misses += 1; this.go('ended', v); return true; }
  offline(id) { if (this.phase === 'sending' && this.pending?.id === id) this.go('unsent'); }
  refused(id, retryAt = 0) { if (this.pending?.id !== id || !['sending', 'unsent'].includes(this.phase)) return; this.pending = null; this.go('playing'); this.readyAt = Math.max(this.readyAt, retryAt); }
  receive(v, id, now) {
    const r = this.pending; if (!r || r.id !== id || !['sending', 'unsent'].includes(this.phase)) return false;
    const sent = r.payload; this.pending = null;
    if (v.seq != null) this.seq = v.seq;
    if (v.confirmed) this.question.confirmed = v.confirmed;
    if (sent.t === 'round' && v.o !== 'wrong') this.question.rounds = Math.max(this.question.rounds + 1, v.rounds ?? 0); else if (v.rounds != null) this.question.rounds = Math.max(this.question.rounds, v.rounds);
    this.keep(v);
    if (v.o === 'right') { if (!v.confirmed) this.confirm(sent); if (r.seq == null) this.go('right', v); else this.finish(v, id + '-all'); }
    else if (v.o === 'step') { if (!v.confirmed) this.confirm(sent); this.go('playing'); }
    else if (v.o === 'ended') { if (this.body.kind !== 'story') this.misses += 1; this.go('ended', v); }
    else if (v.o === 'wrong') { this.misses += 1; this.readyAt = now + Math.max(0, v.cooldown); this.go('wrong', v); }
    else if (v.o === 'next' && this.body.kind !== 'story') this.go('playing');
    else if (v.o === 'next') { this.question.body = { kind: 'story', step: v.step }; if (v.step.terminal) this.go('ended', v); else this.go('playing'); }
    return true;
  }
  finalAccepted(id, reply = '', word = null) { if (this.final?.id !== id) return; this.final = null; if (this.phase !== 'right') return; this.verdict = { ...this.verdict, reply: reply || this.verdict.reply, word: word ?? this.verdict.word }; this.keep(this.verdict); }
  finalRejected(id, v, now) {
    if (this.final?.id !== id || !['wrong', 'ended'].includes(v.o)) return;
    this.final = null; this.question.confirmed = null; this.question.rounds = 0; this.misses += 1; this.readyAt = now + Math.max(0, v.cooldown); this.go(v.o, v);
  }
  keep(v) { if (this.body.kind !== 'order') return; if (v.peek) this.question.peek = v.peek; if (v.o === 'right' && v.word?.trim()) this.body.word = v.word; }
  finish(v, id) { this.go('right', v); this.final = this.question.confirmed ? { id, questionID: this.question.id, payload: this.question.confirmed, seq: null } : null; }
  overlaps(p) {
    const c = this.question.confirmed; if (!c) return false;
    if (p.t === 'pairs' && c.t === 'pairs') return p.list.some(x => c.list.some(y => y[0] === x[0] || y[1] === x[1]));
    if (p.t === 'placement' && c.t === 'placement') return Object.keys(p.map).some(k => has(c.map, k));
    if (p.t === 'round' && c.t === 'placement') return p.rows.some(k => has(c.map, k));
    return false;
  }
  confirm(p) {
    const c = this.question.confirmed;
    if (p.t === 'pairs' && c?.t === 'pairs') this.question.confirmed = { t: 'pairs', list: [...c.list, ...p.list] };
    else if (p.t === 'placement' && c?.t === 'placement') this.question.confirmed = { t: 'placement', map: { ...c.map, ...p.map } };
    else if (p.t === 'round') this.question.confirmed = added({ ...p, rows: [] }, c);
    else if (['pairs', 'placement', 'order', 'slots'].includes(p.t)) this.question.confirmed = p;
  }
}

// ---------- ShellCore.swift（只抄和状态、数据有关的；动静用一句话代表） ----------
export function standing(saved, question, scope, passed = false, seq = 0) {
  const p = saved.payload, c = question.confirmed;
  if (saved.scope !== scope || saved.questionID !== question.id || !p) return 'unknown';
  if (passed) return 'delivered';
  if (saved.seq != null && seq > saved.seq) return 'delivered';
  if (question.body.kind === 'story' && saved.stepID != null && saved.stepID !== question.body.step.id) return 'delivered';
  if (p.t === 'pairs' && c?.t === 'pairs' && p.list.every(x => c.list.some(y => same(x, y)))) return 'delivered';
  if (p.t === 'placement' && c?.t === 'placement' && Object.keys(p.map).every(k => c.map[k] === p.map[k])) return 'delivered';
  return fitsQ(p, question) ? 'waiting' : 'unknown';
}
export class Shell {
  constructor(question, { scope = '局', missedBefore = false, passed = null, answer = null, judge = null, saved = null, endingWritten = false } = {}) {
    this.scope = scope; const s = this.s = new Session(question, { missedBefore, passed }); if (judge) {
      s.restore(judge);
      if (s.final && saved && saved.scope === scope && saved.questionID === question.id && saved.seq == null && same(saved.payload, s.final.payload)) s.final.id = saved.requestID;
    }
    this.answered = clone(s.question); this.answer = answer ?? s.question.confirmed; this.stage = s.isOver ? 'reading' : 'entering'; this.message = null; this.refusals = 0; this.finalState = 'none'; this.isRestored = false; this.lastPick = null; this.lastPicks = []; this.path = []; this.box = saved; this.deadline = null; this.heldUntil = null; this.isEndingWritten = endingWritten && s.isOver && s.body.kind === 'story';
    if (s.isOver || !saved || standing(saved, s.question, scope, false, s.seq) !== 'waiting') return;
    s.entered(); if (s.submit(saved.payload, 0, saved.requestID)) { s.offline(saved.requestID); this.answer = added(saved.payload, s.question.confirmed); this.isRestored = true; if (saved.payload.t === 'pick') this.lastPick = saved.payload.index; if (saved.payload.t === 'picks') this.lastPicks = saved.payload.ids; this.stage = 'live'; }
  }
  get canContinue() { return this.stage === 'reading' && this.s.canContinue && this.heldUntil == null; }
  secondsLeft(now) { return this.stage === 'live' && !this.s.isOver && this.deadline != null ? Math.ceil(Math.max(0, this.deadline - now)) : null; }
  startClock(now) { if (this.deadline == null && this.stage === 'live' && !this.s.isOver && this.s.question.limit != null) this.deadline = now + this.s.question.limit; }
  /** 到点就收题，再等 7 秒才放开「继续」 */
  tick(now) {
    if (this.heldUntil != null && now >= this.heldUntil) this.heldUntil = null;
    if (this.stage !== 'live' || this.deadline == null || now < this.deadline) return [];
    const id = this.s.pending?.id; if (!this.s.expire(V('ended', { reply: '时间到' }))) return [];
    this.stage = 'reading'; this.message = null; this.isRestored = false; this.lastPick = null; this.lastPicks = []; this.answer = this.s.question.confirmed; this.heldUntil = this.deadline + 7;
    if (id) this.box = null; return [...(id ? [['erase', id]] : []), ['announce', '时间到']];
  }
  get isLost() { return this.s.phase === 'ended' && this.s.body.kind !== 'story'; }
  /** 做完以后写在回应那里的话：画面自己写过了就是空的 */
  get closing() { if (this.isEndingWritten) return ''; const r = this.s.verdict?.reply ?? ''; return words(r) || !this.s.isOver || this.s.body.kind !== 'story' ? r : ending(this.s.body.step); }
  /** 题面底下写什么；竹简坏掉那句里已经写着，剧情选择交给画面 */
  get feedback() { return this.s.body.kind === 'story' || (this.s.body.kind === 'choice' && !this.s.question.isMulti && !this.s.question.table && this.s.phase === 'wrong') ? '' : this.message ?? ''; }
  get storyHint() { return this.s.body.kind === 'story' ? this.message ?? '' : ''; }
  opened() { return this.sendFinal(); }
  sendFinal() { if (!this.s.final || this.finalState === 'sending') return []; this.finalState = 'sending'; const r = this.s.final;
    this.box = { scope: this.scope, questionID: r.questionID, requestID: r.id, payload: clone(r.payload), seq: null, stepID: null };
    return [['save', this.box], ['send', r]]; }
  entered() { if (this.stage === 'entering') { this.stage = 'live'; this.s.entered(); } }
  touched() { if (this.stage === 'live') { this.s.touched(); this.message = null; } }
  submit(p, now, id) {
    if (this.stage !== 'live') return [];
    const asked = clone(this.s.question), r = this.s.submit(p, now, id);
    if (!r) { if (this.s.canTouch) this.refusals += 1; return this.s.canTouch && now < this.s.readyAt ? [['announce', '还要等']] : []; }
    this.answered = asked; this.answer = p; this.message = null; this.isRestored = false; this.lastPick = null; this.lastPicks = [];
    this.box = { scope: this.scope, questionID: r.questionID, requestID: r.id, payload: clone(p), seq: r.seq, stepID: asked.body.kind === 'story' ? asked.body.step.id : null };
    return [['save', this.box], ['send', r]];
  }
  resend() { if (this.finalState === 'unsent') return this.sendFinal(); const r = this.stage === 'live' ? this.s.resend() : null; return r ? [['send', r]] : []; }
  receive(res, id, now) {
    const s = this.s;
    if (s.final?.id === id) {
      if (this.finalState !== 'sending') return [];
      if (res.verdict && res.verdict.o !== 'wrong') { this.finalState = 'none'; this.box = null; s.finalAccepted(id, res.verdict.reply, res.verdict.word); if (this.answered.body.kind === 'order') this.answered = clone(s.question); return []; }
      this.finalState = 'unsent'; return [['announce', '没送到']];
    }
    if (s.pending?.id !== id) return [];
    if (res.offline) { if (s.phase !== 'sending') return []; s.offline(id); return [['announce', '没送到']]; }
    if (res.refused) { s.refused(id, res.retryAt ?? 0); this.isRestored = false; this.lastPick = null; this.lastPicks = []; this.refusals += 1; this.box = null; return [['erase', id]]; }
    const v = res.verdict, sent = s.pending.payload; if (!s.receive(v, id, now)) return [];
    const fx = [['erase', id]], restored = this.isRestored; this.box = null; this.isRestored = false;
    if (sent.t === 'branch' && v.o !== 'wrong' && this.answered.body.kind === 'story') this.path.push({ stepID: this.answered.body.step.id, option: this.answered.body.step.options[sent.index].id });
    if (v.o === 'wrong') { this.message = v.reply || null; fx.push(['missed', s.misses], ['petWrong']); }
    else if (v.o === 'step') { this.answer = s.question.confirmed; this.message = v.reply || null; }
    else if (s.isOver) {
      this.message = null; if (this.answered.body.kind !== 'story') { this.answered = clone(s.question); this.answer = s.question.confirmed ?? this.answer; }
      if (v.o === 'next' && !restored && !words(v.reply)) this.isEndingWritten = ending(v.step) !== '';
      fx.push(...this.sendFinal(), ...(restored && this.answered.body.kind !== 'choice' ? this.settle() : [['watchSettle']]));
    } else this.message = v.reply || null;
    return fx;
  }
  /** 等太久：外壳自己往下走，最后一段改由外壳写 */
  overdue() { if (this.stage !== 'live' || !this.s.isOver) return []; this.isEndingWritten = false; return this.settle(); }
  settle() {
    if (this.stage !== 'live' || !this.s.isOver) return []; this.stage = 'reading'; this.message = null;
    if (this.isLost) return [];
    if (this.s.body.kind === 'story') return [['petRight', false]];
    return this.s.firstTry ? [['petRight', true], ['star']] : [['petRight', false]];
  }
}

// ---------- QuestionKit.swift ----------
const txt = v => (typeof v === 'string' ? v : typeof v === 'number' && Number.isInteger(v) && Math.abs(v) < 1e15 ? String(v) : null), list = v => (Array.isArray(v) ? v : []), texts = v => list(v).filter(x => typeof x === 'string' && x), whole = v => (typeof v === 'number' && Number.isInteger(v) ? v : null);
const filled = v => !(v == null || v === '' || v === false || (typeof v === 'object' && !Object.keys(v).length));
const rows = l => list(l).map(x => ({ id: txt(x?.id) ?? '', text: txt(x?.label) ?? txt(x?.t) ?? '' })), sound = (l, n) => l.length >= n && l.every(x => x.id) && uniq(l.map(x => x.id));
const stepOf = s => ({ id: txt(s?.id) ?? '', title: txt(s?.title) ?? '', text: txt(s?.body) ?? '', options: rows(s?.options), terminal: s?.terminal === true });
const saidOf = v => { const s = (txt(v) ?? '').trim(); return s.startsWith('[手写]') ? s.slice(4).trim() : s; };
export function verdictOf(c) {
  const right = c.passed === true || c.solved === true, reply = saidOf(c.solved === true ? c.feedback : txt(c.lastFeedback) ?? c.feedback);
  if (right) return V('right', { reply }); const rule = Math.max(0, whole(c.lastRule) ?? 0); if (c.finished === true || c.terminal === true) return V('ended', { reply, rule }); if (!((whole(c.attempts) ?? 0) > 0)) return null;
  return V('wrong', { reply: !reply && many(c) ? '还不对，可以再选一次。' : reply, rule, cooldown: Math.min(30, Math.max(0, whole(c.mistakeCooldownSec) ?? 0)) });
}
/** 不判对错的题服务器只收一项，照旧当单选 */
const many = c => c.multi === true && c.judge !== false;
const words = t => (t ?? '').split('\n').some(l => l.trim()), ending = s => [s.title, s.text].filter(words).join('\n');
export function nextOf(c) { const s = stepOf(c.currentStep); return !s.id ? null : s.terminal ? V('ended', { reply: ending(s) }) : V('next', { step: s }); }
function tableOf(c, items) {
  const t = c.table ?? {}, columns = list(t.columns).map(x => txt(x) ?? ''), rs = list(t.rows); if (c.multi === true || columns.length < 2 || rs.length < 2 || !same(rs.map(r => txt(r?.id) ?? ''), items.map(o => o.id))) return null;
  const missed = (whole(c.attempts) ?? 0) > 0 && c.passed !== true, wrong = missed ? txt(c.lastOptionId) ?? null : null;
  return { columns, rows: rs.map(r => ({ id: txt(r.id) ?? '', cells: columns.map((_, i) => txt(list(r.cells)[i]) ?? '') })), rules: list(c.rules).map(r => ({ k: txt(r?.k) ?? '', t: txt(r?.t) ?? '' })), wrongID: wrong, wrongRule: wrong == null ? 0 : Math.max(0, whole(c.lastRule) ?? 0) };
}
export function kitOf(kit, c, { id = 'q', title = '', fallbackTitle = '' } = {}) {
  const first = keys => keys.map(k => txt(c[k])).find(t => t?.trim()) ?? '';
  if (filled(c.referenceUrl)) return null;
  let typed = false, asked = first(['prompt', 'title']), body = null, table = null; const https = u => (u && u.startsWith('https://') ? u : null);
  if (kit === 'qa') {
    const mode = (txt(c.mode) ?? '').toUpperCase();
    if (mode === 'TYPE') { const pool = texts(c.letterPool?.chars), n = whole(c.letterPool?.answerLength) ?? 0; if (!pool.length || n < 1 || n > pool.length) return null; typed = true; body = { kind: 'spell', slots: Array.from({ length: n }, (_, i) => ({ index: i, kind: 'BLANK', char: '' })), pool }; }
    else {
      if (mode !== 'PICK' || filled(c.audioUrl) || filled(c.imageUrl)) return null;
      const items = list(c.options).map(o => ({ id: txt(o.id) ?? '', text: txt(o.label) ?? '', image: https(txt(o.img) ?? txt(o.imageUrl)) })); if (!sound(items, 2)) return null;
      const pics = items.filter(x => x.image).length; table = tableOf(c, items);
      if (table) body = { kind: 'choice', items }; else if (pics === items.length && items.length <= 4) body = { kind: 'image', items }; else if (!pics && items.length <= 6 && items.every(x => x.text)) body = { kind: 'choice', items }; else return null;
    }
  } else if (kit === 'hangman') {
    const pool = texts(c.pool), slots = list(c.slots).map((s, i) => { const k = ['BLANK', 'FILLED', 'PREFILLED', 'SEPARATOR'].includes(s.kind) ? s.kind : 'BLANK'; return { index: whole(s.i) ?? i, kind: k, char: k === 'BLANK' ? '' : txt(s.ch) ?? '', ...(k === 'BLANK' && stubOf(s.stub) ? { stub: stubOf(s.stub) } : {}) }; });
    if (c.inputMode !== 'pool' || !pool.length || !slots.some(fillable) || !uniq(slots.map(s => s.index))) return null; body = { kind: 'spell', slots, pool };
  } else if (kit === 'sort') { const items = rows(c.items); if (!sound(items, 2) || items.length > 8 || list(c.items).some(x => filled(x.img))) return null; body = { kind: 'order', items, word: null }; }
  else if (kit === 'match') { const left = rows(c.left), right = rows(c.right); if (!sound(left, 2) || !sound(right, left.length) || right.length > 8) return null; body = { kind: 'match', left, right }; }
  else if (kit === 'classify') { const bins = rows(c.bins), items = rows(c.items); if (!sound(bins, 2) || !sound(items, 1)) return null; body = { kind: 'sorting', bins, items }; }
  else if (kit === 'branch') { const s = stepOf(filled(c.currentStep) ? c.currentStep : list(c.steps)[0]); if (!s.id || !(s.terminal || sound(s.options, 1))) return null; asked = ''; body = { kind: 'story', step: s }; }
  else return null;
  if (body.kind === 'spell') asked = first(['prompt', 'title', 'question']) || (fallbackTitle.trim() ? fallbackTitle : title);
  const out = { question: { id, title: asked.trim(), body, confirmed: null, rounds: 0 }, passed: null, typed, missedBefore: kit !== 'branch' && (whole(c.attempts) ?? 0) > 0 && c.passed !== true };
  if (kit === 'qa' && ['choice', 'image'].includes(body.kind) && many(c)) out.question.isMulti = true;
  out.question.lead = txt(c.lead) ?? '';
  if (body.kind === 'spell' && c.title && c.title !== asked) {
    out.question.title = c.title;
    out.question.lead = [out.question.lead, asked].filter(Boolean).join('\n');
  }
  if (table) out.question.table = table;
  if (body.kind === 'order') out.question.hasWord = c.hasWord === true; if (whole(c.limitSeconds) > 0) out.question.limit = c.limitSeconds;
  if (body.kind === 'story') out.passed = body.step.terminal ? V('ended', { reply: ending(body.step) }) : null; else { const v = verdictOf(c); if (v && v.o !== 'wrong') out.passed = v; }
  return out;
}
export function wholeOf(k, p) {
  const b = k.question.body; if (!fitsQ(p, k.question)) return null; const w = (action, payload) => ({ action, payload });
  if (p.t === 'picks') return w('SUBMIT_QA', { optionIds: b.items.map(x => x.id).filter(x => p.ids.includes(x)) });
  if (p.t === 'pick') return w('SUBMIT_QA', { optionId: p.id }); if (p.t === 'branch') return w('CHOOSE', { optionId: p.id }); if (p.t === 'order') return w('SUBMIT_SORT', { order: p.ids });
  if (p.t === 'slots') { if (!b.slots.every(s => !fillable(s) || p.map[s.index] != null)) return null; return k.typed ? w('SUBMIT_QA', { input: text(p.map, b.slots) }) : w('SUBMIT_HANGMAN', { slots: p.map }); }
  if (p.t === 'pairs') return p.list.length === b.left.length ? w('SUBMIT_MATCH', { pairs: p.list }) : null;
  if (p.t === 'placement') return Object.keys(p.map).length === b.items.length ? w('SUBMIT_CLASSIFY', { placement: p.map }) : null;
  return null;
}
