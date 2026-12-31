// Step/StepReply.swift、Step/StepRun.swift 照抄成的 JS，一个分支对一个分支。证明不了 Swift 能编译、能跑。
// 源文件一改，check.mjs 就报「照抄的这份旧了」。题面、回执、状态机用隔壁 AcceptState/port.mjs 那一份。
import { judgeVerdict, confirmedOf, checkOf, verdictOf, nextOf, wholeOf, added, slips, V, STEPWISE } from '../AcceptState/port.mjs';
const int = v => (typeof v === 'number' && Number.isInteger(v) ? v : null), text = v => (typeof v === 'string' ? v : int(v) != null ? String(v) : null), list = v => (Array.isArray(v) ? v : []), clone = v => JSON.parse(JSON.stringify(v));
const filled = v => !(v == null || v === '' || v === false || (typeof v === 'object' && !Object.keys(v).length)), said = v => { const s = (text(v) ?? '').trim(); return s.startsWith('[手写]') ? s.slice(4).trim() : s; };

export const OFFLINE = { t: 'offline' };
export function read(status, body) {
  let root = null; try { root = typeof body === 'string' ? JSON.parse(body) : body; } catch { /* 看不懂 */ }
  const code = int(root?.code), w = root?.data?.wait, wait = typeof w === 'number' ? Math.max(0, w) : null;
  if (status === 429 || code === 429) return { t: 'limited', wait };
  if (text(root?.errorCode)) return { t: 'refused', code: text(root.errorCode), wait };
  if (status === 404 || code === 404) return { t: 'missing' };
  if (status >= 500 || code == null) return OFFLINE;
  return code === 200 && status < 400 ? { t: 'ok', data: root.data } : { t: 'refused', code: `HTTP_${code === 200 ? status : code}`, wait };
}
const judgeOf = v => (v && ['choice', 'image', 'story', ...STEPWISE].includes(v.kind) && int(v.seq) != null ? { stop: int(v.stop), kind: v.kind, seq: v.seq, result: text(v.result) ?? '', bad: list(v.bad), done: v.done ?? null, peek: filled(v.peek) ? v.peek : null, left: int(v.left), text: typeof v.text === 'string' ? v.text : null } : null);
const PART = { SUBMIT_QA: 'qa', SUBMIT_HANGMAN: 'hangman', SUBMIT_SORT: 'sort', SUBMIT_MATCH: 'match', SUBMIT_CLASSIFY: 'classify', CHOOSE: 'branch' };
const partOf = (d, action) => { const n = PART[action]; return filled(d?.playKit?.[n]) ? d.playKit[n] : filled(d?.[n]) ? d[n] : d; };

export class Run {
  constructor(kit, nodeId, { isStarted = false } = {}) {
    Object.assign(this, { kit: clone(kit), nodeId, isStarted, isStepwise: STEPWISE.includes(kit.question.body.kind), needsOldScreen: false, judge: null, word: null, isDone: false, walk: null, accepted: null, isClearing: false });
    if (kit.passed?.o === 'right') { this.isDone = true; this.accepted = kit.passed; }
  }
  get body() { return this.kit.question.body; }
  get solved() { return this.judge?.result === 'solved' ? confirmedOf(this.judge, this.body) : null; }
  ask(request) { return this.proceed({ request, stage: 'idle', seq: request.seq ?? null, hasRestarted: false, sent: null, write: null }); }
  take(r, id, now) {
    const w = this.walk; if (!w || w.request.id !== id) return null; const no = t => this.finish({ refused: t });
    if (r.t === 'offline') return this.finish({ offline: 1 });
    if (r.t === 'limited') return no(now + (r.wait ?? 10));
    if (r.t === 'missing') return w.stage === 'checking' ? this.fallBack(w) : no(0);
    if (r.t === 'refused') {
      if (r.code === 'DR_WAIT') return no(now + (r.wait ?? 0));
      if (r.code === 'DR_ENDED') return this.finish({ verdict: V('ended', { reply: said(this.judge?.text) }) });
      if (r.code === 'DR_ORDER' && w.stage !== 'starting' && !w.hasRestarted) { w.hasRestarted = true; this.isStarted = false; return this.proceed(w); }
      if (['DR_OFF', 'DR_BAD_REQUEST'].includes(r.code) && w.stage === 'checking') return this.fallBack(w);
      return no(0);
    }
    if (w.stage === 'starting') { this.isStarted = true; return this.proceed(w); }
    return w.stage === 'checking' ? this.checked(r.data, w) : w.stage === 'whole' ? this.handedIn(r.data, w) : null;
  }
  proceed(old) {
    const w = { ...old }; if (this.isDone && this.accepted) return this.finish({ verdict: this.accepted });
    if (!this.isStarted) { w.stage = 'starting'; this.walk = w; return { start: 1 }; }
    const step = STEPWISE.includes(this.body.kind), isFinal = step && w.request.seq == null, payload = this.isStepwise && w.seq != null ? checkOf(w.request.payload, this.body) : null;
    if (payload) { w.stage = 'checking'; this.walk = w; return { check: [this.nodeId, w.seq, payload] }; }
    const all = isFinal ? this.solved ?? w.request.payload : this.filled(w.request.payload), write = wholeOf(this.kit, all);
    if (!write) { if (!this.isStepwise && step) this.needsOldScreen = true; return this.finish({ refused: 0 }); }
    Object.assign(w, { stage: 'whole', sent: all, write }); this.walk = w; return { whole: [write.action, write.payload] };
  }
  fallBack(w) { this.isStepwise = false; return this.proceed(w); }
  finish(done) { this.walk = null; return { done }; }
  checked(data, old) {
    const w = { ...old }, j = this.adopt(data) ? this.judge : null; if (!j) return this.finish({ offline: 1 });
    if (!j.result && w.seq != null && j.seq > w.seq) { w.seq = j.seq; return this.proceed(w); }
    const v = judgeVerdict(j, this.body, { word: this.word, tried: w.request.payload.t === 'order' ? w.request.payload.ids : null }); return this.finish(v ? { verdict: v } : { offline: 1 });
  }
  handedIn(data, w) {
    if (!w.write) return this.finish({ offline: 1 });
    const part = partOf(data, w.write.action), isStory = this.body.kind === 'story'; this.word = wordOf(data, this.nodeId) ?? this.word;
    let v = isStory ? nextOf(part ?? {}) : verdictOf(part ?? {});
    if (!v && w.write.action === 'SUBMIT_HANGMAN' && filled(part)) v = V('wrong', { reply: said(part.lastFeedback) });
    if (!v) return this.finish({ offline: 1 });
    if (v.o === 'next') this.kit.question.body = { kind: 'story', step: v.step };
    if (v.o === 'right') { if (STEPWISE.includes(this.body.kind)) v.confirmed = w.sent; if (this.body.kind === 'order') v.word = this.word; this.isDone = true; this.accepted = v; }
    if (v.o === 'ended' && isStory) { this.isDone = true; this.accepted = v; }
    return this.finish({ verdict: v });
  }
  open(r) {
    if (r?.t === 'ok') { if (this.adopt(r.data)) this.isStarted = true; } else if (r?.t === 'missing' || ['DR_OFF', 'DR_BAD_REQUEST'].includes(r?.code)) this.isStepwise = false;
    const question = clone(this.kit.question), b = question.body, j = this.judge;
    if (!this.isDone && !this.isStepwise) { if (b.kind === 'match') this.needsOldScreen = true; if (b.kind === 'sorting') this.needsOldScreen = b.bins.length > 2; }
    if (b.kind === 'order' && this.word && (this.isDone || this.solved)) b.word = this.word;
    let passed = this.kit.passed; if (!passed && j && j.kind === b.kind && j.left === 0 && j.result !== 'solved') passed = V('ended', { reply: said(j.text) });
    return { question, judge: j, passed, missedBefore: this.kit.missedBefore || (j ? slips(j, b) : 0) > 0, answer: passed && j ? confirmedOf(j, b) : null, needsOldScreen: this.needsOldScreen };
  }
  again() { const j = this.judge; if (!this.isStepwise || this.isDone || !j || j.result === 'solved') return null; this.isClearing = true; return { check: [this.nodeId, j.seq, { again: true }] }; }
  takeAgain(r, now) {
    if (!this.isClearing) return null; this.isClearing = false;
    if (r.t === 'ok') return !this.adopt(r.data) ? { offline: 1 } : !this.judge.result ? { cleared: this.judge.seq } : { refused: 0 };
    if (r.t === 'offline') return { offline: 1 }; if (r.t === 'limited') return { refused: now + (r.wait ?? 10) };
    if (r.code === 'DR_WAIT') return { refused: now + (r.wait ?? 0) }; return r.code === 'DR_ENDED' ? { ended: 1 } : { refused: 0 };
  }
  adopt(data) { this.word = wordOf(data, this.nodeId) ?? this.word; const j = judgeOf(data?.judges?.[this.nodeId]); if (!j || j.kind !== this.body.kind) return false; this.judge = j; return true; }
  filled(p) {
    const b = this.body, all = added(p, this.judge ? confirmedOf(this.judge, b) : null); if (p.t !== 'round' || b.kind !== 'sorting' || b.bins.at(-2)?.id !== p.bin) return all;
    const map = { ...all.map }; for (const id of p.rows) if (!p.inside.includes(id)) map[id] = b.bins.at(-1).id; return { t: 'placement', map };
  }
}
const wordOf = (d, nodeId) => { const w = list(d?.words).find(x => text(x?.nodeId) === nodeId); return w ? text(w.text) : null; };
