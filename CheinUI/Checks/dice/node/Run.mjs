// 对掷整场，node 版：Dice/Run/Logic/SRRunRules.swift，加上它用到的 SRDuelMachine、SRDuelTimeline、SRWinPlan、SRDeal，一行对一行；跑 SRRunTests 的同一批条目。
// 它验的是规则，不等于 Swift 测试通过。用法：node CheinUI/Checks/dice/node/Run.mjs [原型 proto/run/src]   给了原型目录就再核对写死的那几段时间。
import fs from 'node:fs'; import assert from 'node:assert/strict'; import {fileURLToPath} from 'node:url';
const web = JSON.parse(fs.readFileSync(fileURLToPath(new URL('../vectors/Run.json', import.meta.url)), 'utf8'));
const {min, max, abs, pow} = Math, KINDS = ['first', 'mid', 'end'], NEED = {first: 11, mid: 16, end: 22}, RANK = {hp: 0, deed: 1, clue: 2, side: 3}, eq = assert.deepEqual;

/* ---- SRDeal、SRDuelMachine ---- */
const initial = p => { const q = Math.floor(p * .25 + .5); let hp = q, luck = q, stamina = p - 2 * q; while (stamina > 10) { stamina--; hp < 5 ? hp++ : luck++; } return {hp, stamina, luck}; };
const valid = (s, p) => s.hp >= 1 && s.hp <= 5 && s.stamina >= 1 && s.stamina <= 10 && s.luck >= 0 && s.luck <= 5 && s.hp + s.stamina + s.luck === p;
class Machine {
  constructor(input) { Object.assign(this, {input, phase: 'enter', receipt: null, waitingServer: false, isReroll: false, banked: null, refetching: false}); }
  copy() { return Object.assign(new Machine(this.input), this); }
  send(e, v) {
    if (this.phase === 'done') return []; if (e === 'leave') { this.phase = 'done'; return [['abandon']]; }
    const r = this.receipt;
    switch (this.phase) {
      case 'enter': if (e === 'stateFetched') { this.receipt = v; return []; } if (e !== 'ready') return []; if (!r) { this.phase = 'waiting'; return [['prompt']]; } if (r.canReroll) return this.ask(r); if (this.input.kind === 'first') return this.open(r); this.phase = 'done'; return [['finish', r]];
      case 'waiting': if (e === 'grab') return [['hold']]; if (e === 'release') { this.phase = 'rolling'; if (this.banked) { const k = this.banked; this.banked = null; this.receipt = k; return [['toss'], ['settle', k]]; } this.receipt = null; this.waitingServer = true; this.refetching = false; return [['toss'], [this.isReroll ? 'requestReroll' : 'requestRoll']]; }
        if ((e === 'receipt' || e === 'stateFetched' && v) && this.answers(v) && !this.banked) this.banked = v; return [];
      case 'rolling': if (e === 'tap') return [['hurry']]; if (e === 'receipt') return this.take(v); if (e === 'stateFetched') { if (!this.waitingServer) return []; return v && this.answers(v) ? this.take(v) : this.back(); }
        if (e === 'rollTimedOut' || e === 'networkFailed') { if (!this.waitingServer) return []; if (e === 'rollTimedOut') { const ask = this.refetching ? [] : [['refetchState']]; return [...ask, ...this.back()]; } if (this.refetching) return this.back(); this.refetching = true; return [['refetchState']]; }
        if (e === 'landed' && r && !this.waitingServer) { this.phase = 'summing'; return [['addBonuses', r]]; } return [];
      case 'summing': if (e === 'tap') return [['hurry']]; if (e !== 'bonusesDone' || !r) return []; this.phase = 'judging'; return [['judge', r]];
      case 'judging': if (e === 'tap') return [['hurry']]; return e === 'verdictDone' && r ? this.judged(r) : [];
      case 'asking': if (this.waitingServer) { if (e === 'receipt' || e === 'stateFetched' && v) { this.waitingServer = this.refetching = false; if (v.canReroll) return [['ask', v.after.luck]]; this.receipt = v; this.phase = 'done'; return [['finish', v]]; } if (e === 'networkFailed' || e === 'stateFetched') { if (this.refetching) { this.waitingServer = this.refetching = false; return [['ask', r.after.luck]]; } this.refetching = true; return [['refetchState']]; } return []; }
        if (e === 'accept') { this.waitingServer = true; this.refetching = false; return [['acceptResult']]; } if (e === 'reroll' || e === 'grab') return this.burn(r.after.luck); if (e === 'stateFetched' && v && v.rerolled) { this.banked = v; return this.burn(v.previous ? v.previous.luck : r.after.luck); } return [];
      case 'spent': if (e !== 'ready') return []; this.phase = 'waiting'; return [['prompt']];
      case 'clue': return e === 'clueTaken' && r ? this.open(r) : [];
      case 'dealing': if (e === 'dealt') { if (this.waitingServer || !valid(v, this.points(r))) return []; this.waitingServer = true; this.refetching = false; return [['submitDeal', v]]; } if (e === 'dealAccepted') { this.receipt = {...r, after: v}; this.phase = 'done'; return [['finish', this.receipt]]; }
        if (e === 'networkFailed' || e === 'stateFetched') { if (!this.waitingServer) return []; if (this.refetching || e !== 'networkFailed') { this.waitingServer = this.refetching = false; return []; } this.refetching = true; return [['refetchState']]; } return [];
    } }
  answers(c) { return !this.isReroll || c.rerolled; }
  take(n) { if (!this.waitingServer || !this.answers(n)) return []; this.waitingServer = this.refetching = false; this.receipt = n; return [['settle', n]]; }
  back() { this.waitingServer = this.refetching = false; this.phase = 'waiting'; return [['returnToHand'], ['prompt']]; }
  judged(r) { if (r.canReroll && !r.rerolled && !this.isReroll) return this.ask(r); const c = this.input.clue; if (this.input.kind !== 'first') { this.phase = 'done'; return [['finish', r]]; } if (r.passed && c) { this.phase = 'clue'; return [['showClue', c]]; } if (r.extra > 0) return [['shareLight', r.extra], ...this.open(r)]; if (r.passed) return this.open(r); return [[c ? 'tuckClue' : 'consoleNoClue'], ...this.open(r)]; }
  ask(r) { this.phase = 'asking'; return [['ask', r.after.luck]]; } burn(l) { this.phase = 'spent'; this.isReroll = true; this.waitingServer = false; return [['burnLuck', l]]; }
  points(r) { return r.base > 0 ? r.base : max(6, r.natural); } open(r) { this.phase = 'dealing'; const p = this.points(r); return [['openDeal', initial(p)]]; }
}

/* ---- SRDuelTimeline.make：只留交给输赢的时刻 ---- */
const close = g => ({0: 1, 1: 1, 2: .85, 3: .4})[abs(g)] || 0, tense = (r, need) => r.critical || r.lucky ? .7 : r.natural >= need ? .5 * close(r.natural - need) : close(r.total - need);
function handoff(r, bonuses, need, kind, reduced) {
  const order = bonuses.map((b, i) => [b, i]).sort((a, b) => RANK[a[0].k] - RANK[b[0].k] || a[1] - b[1]).map(a => a[0]), pause = s => reduced ? min(s, .12) : s, flying = s => reduced ? 0 : s;
  if (r.lucky) return (reduced ? pause(.13) : 0) + pause(.75) + pause(.28);
  const sure = r.natural >= need, gap = r.total - need, near = !sure && abs(gap) < 3, hold = pause(.18 + .12 * (kind === 'first' ? 0 : sure ? .2 : tense(r, need)));
  const pour = sure ? .15 : near || gap >= 0 ? .32 : .22, wing = flying(sure ? .22 : near || gap >= 0 ? .25 : .23), ending = pause(!sure && gap < 0 && near && kind !== 'first' ? .16 : kind === 'first' ? 0 : .06);
  if (r.critical) return hold + (order.length ? pause(.08) : ending);
  if (!order.length) return hold + ending;
  let sum = r.natural, li = -1, end = hold; order.forEach((b, i) => { sum += b.n; if (li < 0 && !sure && sum >= need) li = i; });
  const fly = (n, from, span, w) => { for (let k = 0; k < n; k++) end = max(end, from + pause(span * (n < 2 ? 0 : 1 - pow(1 - k / (n - 1), 1.9))) + w); }, first = li < 0 ? order.length : li;
  fly(first, hold, pour, wing); if (li >= 0) { const arrives = (first === 0 ? hold : end + pause(.03)) + pause(.4) + flying(.32); end = arrives; fly(order.length - li - 1, arrives, .09, flying(.17)); }
  return end + ending; }

/* ---- SRWinPlan.make：表直接从 Swift 源码里读，不另抄一份 ---- */
const plan = fs.readFileSync(fileURLToPath(new URL('../../../Sources/L22StoryRun/Dice/Win/Logic/SRWinPlan.swift', import.meta.url)), 'utf8'), TIMES = {}, TAILS = {};
for (const m of plan.matchAll(/\.(\w+): Times\(([^)]*)\)/g)) TIMES[m[1]] = Object.fromEntries(m[2].split(',').map(p => p.split(':').map(s => s.trim())).map(([k, v]) => [k, +v]));
for (const m of plan.matchAll(/\.(first|mid|end): \[(\.edge[^\]]*)\]/g)) TAILS[m[1]] = Object.fromEntries([...m[2].matchAll(/\.(\w+): ([\d.]+)/g)].map(a => [a[1], +a[2]]));
const LIMIT = +plan.match(/limit = ([\d.]+)/)[1], SHORT = +plan.match(/shortestTail = ([\d.]+)/)[1];
const tierOf = (r, need) => { const g = r.total - need; return !r.passed ? g >= -2 ? 'near' : 'far' : r.lucky ? 'lucky' : r.critical || r.natural === 20 ? 'crit' : g <= 1 ? 'edge' : g <= 5 ? 'win' : 'big'; };
function duration(tier, kind, total, need, elapsed, again, reduced, leaped) { if (reduced) return 1.3; const reached = tier === 'crit' ? need : min(need, max(0, total)), t = {run: 0, last: 0, lose: 0, pull: 0, still: 0, reach: 0, stop: 0, ebb: 0, ...TIMES[tier]}, pace = {first: 1, mid: .74, end: .86}[kind] * (leaped ? .66 : 1), passed = tier !== 'near' && tier !== 'far', tail = again && !passed ? .95 : TAILS[kind][tier];
  const share = tier === 'lucky' ? 1 : t.last > 0 ? (reached - min(2, reached)) / need + .25 : reached / need + .15; let moving = t.run * pace * share + t.last * pace * min(2, reached) + (t.lose + t.pull + t.still + t.reach + t.ebb) * pace + t.stop; const budget = LIMIT - elapsed;
  if (moving + SHORT > budget) moving *= max(.2, (budget - SHORT) / moving); return moving + min(tail, max(SHORT, budget - moving)); }

/* ---- SRRunRules ---- */
const untilReady = (kind, story) => { const settle = {first: .78, mid: .09, end: .14}[kind]; return story ? (kind === 'end' ? .42 : 0) + .6 + settle : settle; };
const parts = (r, bonuses, need, kind, reduced) => { const at = handoff(r, bonuses, need, kind, reduced), tier = tierOf(r, need), leaped = r.passed && tier !== 'lucky' && tier !== 'crit' && r.natural < need && r.total > r.natural; return [at, duration(tier, kind, r.total, need, at, r.canReroll && !r.rerolled, reduced, leaped), tier]; };
/* 大字退干净了才往下走 */
const WORD = fs.readFileSync(fileURLToPath(new URL('../../../Sources/L22StoryRun/Dice/Win/Logic/SRWinWord.swift', import.meta.url)), 'utf8'), LEAST = ['enter', 'rest', 'leave'].reduce((s, k) => s + +WORD.match(new RegExp('\\b' + k + ' = ([\\d.]+)'))[1], 0);
const untilVerdict = (...a) => { const [x, y] = parts(...a); return x + max(y, LEAST); }, untilGone = kind => kind === 'first' ? .72 : .46;
const luckOf = (kind, luck) => kind === 'first' ? 0 : min(5, max(0, luck)), drop = u => { u = min(1, max(0, u)); return 7 * (1 - u * u); };
const petTall = (kind, w, h) => { const f = 603 * max(.72, h / 844), hz = 200 + (h - 350) * .1, y = 200 + (h - 350) * .4, d = 9.6 * f / max(8, y - hz); return (kind === 'end' ? 204 : 186) * Math.min(1.05, max(.62, h / 844)) / (f / d); };
const endOrigin = (x, y, w, h, H) => [x + w / 2, min(max(200, y + h / 2), max(200, H - 64)), 46], mark = r => [r.lucky ? 'lucky' : r.passed ? 'passed' : 'failed', r.total];

/* ---- 假服务器：和合同一样自己认得重复；trouble 依次用在每一次请求上 ---- */
class Server {
  constructor(kind, need, plus, luck, faces, troubles = []) { Object.assign(this, {kind, need, plus, stats: {hp: 3, stamina: 5, luck}, faces: [...faces], troubles: [...troubles], saved: null, dealt: null, rolled: 0, burned: 0, written: 0}); }
  make(luck, previous) { const n = this.faces.shift(), critical = n === 20, lucky = !critical && n <= luck, total = critical || lucky ? n : n + this.plus, passed = critical || lucky || total >= this.need, canReroll = this.kind !== 'first' && !passed && luck > 0 && !previous; return {natural: n, total, passed, lucky, critical, rerolled: !!previous, after: {...this.stats}, canReroll, settled: !canReroll, base: this.kind === 'first' ? max(6, n) : 0, extra: this.kind === 'first' ? max(0, 6 - n) : 0, previous}; }
  change(what, stats) {
    if (what === 'requestRoll' && !this.saved) { this.rolled++; this.saved = this.make(luckOf(this.kind, this.stats.luck), null); }
    if (what === 'requestReroll' && this.saved && this.saved.canReroll) { this.burned++; const o = this.saved, l = this.stats.luck; this.stats.luck = 0; this.saved = this.make(0, {natural: o.natural, total: o.total, luck: l}); }
    if (what === 'acceptResult' && this.saved.canReroll) { this.written++; this.saved = {...this.saved, canReroll: false, settled: true}; }
    if (what === 'submitDeal' && !this.dealt) { this.written++; this.dealt = stats; this.saved = {...this.saved, after: stats}; } }
  /// 返回接下来会发生的事，按先后。
  answer(what, v) { const t = this.troubles.shift() || 'none', reply = () => what === 'refetchState' ? ['stateFetched', this.saved] : what === 'submitDeal' ? ['dealAccepted', this.saved.after] : ['receipt', this.saved];
    if (t === 'offline' || t === 'conflict') return [['networkFailed']]; if (what !== 'refetchState') this.change(what, v); if (t === 'lostReply') return [['networkFailed']]; return t === 'slow' ? [[what === 'requestRoll' || what === 'requestReroll' ? 'rollTimedOut' : 'networkFailed'], reply()] : [reply()]; } }
const ASKS = new Set(['requestRoll', 'requestReroll', 'acceptResult', 'submitDeal', 'refetchState']);
/// 从头走到尾。again：问的时候要不要重掷；stopAt：走到第几步就离开；known：一进来就有的回执。
function walk({kind, server, clue = '半张船票', again = false, stopAt = Infinity, known = null}) {
  const m = new Machine({kind, clue}), todo = [], seen = [], out = {m, seen, finished: [], asks: 0, steps: 0, left: false}; if (known) m.send('stateFetched', known); todo.push(['ready']);
  for (;;) {
    if (out.steps >= stopAt && m.phase !== 'done') { eq(m.send('leave'), [['abandon']]); for (const e of [...todo, ['ready'], ['landed'], ['receipt', server.saved], ['tap']]) eq(m.send(...e), []); out.left = true; return out; }
    if (!todo.length && m.phase === 'dealing' && !m.waitingServer) todo.push(['dealt', initial(m.points(m.receipt))]);   // 没存上，玩家再点一次
    if (!todo.length) return out; assert(++out.steps < 200, '转圈了');
    for (const [e, v] of m.send(...todo.shift())) { seen.push(e);
      if (ASKS.has(e)) { out.asks++; todo.push(...server.answer(e, v)); }
      else if (e === 'prompt') todo.push(['grab'], ['release'], ['release']); else if (e === 'settle') todo.push(['landed']); else if (e === 'addBonuses') todo.push(['tap'], ['bonusesDone']); else if (e === 'judge') todo.push(['tap'], ['verdictDone']);
      else if (e === 'ask') todo.push([again ? 'reroll' : 'accept'], [again ? 'reroll' : 'accept']); else if (e === 'burnLuck') todo.push(['ready']); else if (e === 'showClue') todo.push(['clueTaken'], ['clueTaken']); else if (e === 'openDeal') todo.push(['dealt', v], ['dealt', v]); else if (e === 'finish') out.finished.push(v); } } }
const over = (o, s, why) => { assert.equal(o.finished.length, 1, '没走到头 ' + why); assert.equal(o.m.phase, 'done', why); const f = o.finished[0]; assert.equal(f.natural, s.saved.natural, why); assert.equal(f.total, s.saved.total, why); assert.equal(f.passed, s.saved.passed, why); assert(s.rolled <= 1 && s.burned <= 1 && s.written <= 1, '多掷了 ' + why); };

let groups = 0, count = 0; const test = (name, fn) => { count = 0; fn(); groups++; console.log('过', name, count ? `（${count} 局）` : ''); };
const PLUS = 6, TROUBLES = ['offline', 'slow', 'lostReply', 'conflict'];
/// 每一种结局至少一局：赢、输、幸运面、20、1、重掷过了、重掷没过。
const STORIES = [['赢', [15], 0], ['输', [4], 0], ['幸运面', [2], 3], ['20', [20], 2], ['掷出 1', [1], 0], ['重掷过了', [4, 19], 3], ['重掷没过', [4, 5], 3], ['重掷出 20', [4, 20], 1], ['认了', [4, 19], 3, false]];
const plusOf = k => k === 'first' ? 0 : PLUS, game = (k, [, faces, luck], tr) => new Server(k, NEED[k], plusOf(k), luck, faces, tr);

test('三种场 × 每一种结局走到头', () => { for (const k of KINDS) for (const s of STORIES) for (const clue of ['', '半张船票']) { const v = game(k, s), o = walk({kind: k, server: v, clue, again: s[3] !== false}); over(o, v, k + s[0]); count++;
  const r = o.finished[0], re = k !== 'first' && s[1].length > 1 && s[3] !== false; assert.equal(r.rerolled, re); assert.equal(v.rolled, 1); assert.equal(v.burned, re ? 1 : 0); assert.equal(o.asks, 1 + (k === 'first' || s[1].length > 1 ? 1 : 0), k + s[0]);
  if (k === 'first') assert(valid(r.after, max(6, r.natural))); assert.equal(o.seen.includes('showClue'), k === 'first' && r.passed && !!clue); assert.equal(o.seen.includes('shareLight'), k === 'first' && r.natural < 6); } });
test('点数 1～20 一个不漏', () => { for (const k of KINDS) for (const luck of [0, 1, 5]) for (let n = 1; n <= 20; n++) for (const again of [true, false]) { const v = new Server(k, NEED[k], plusOf(k), luck, [n, 7]), o = walk({kind: k, server: v, again}); over(o, v, `${k} ${n}`); count++; } });
test('断网、超时、回执丢了、同时改：任何一次、连着两次、三次', () => { for (const k of KINDS) for (const s of STORIES) for (let at = 0; at < 6; at++) for (const a of TROUBLES) for (const b of ['none', ...TROUBLES]) for (const c of ['none', ...TROUBLES]) { const v = game(k, s, [...Array(at).fill('none'), a, b, c]), o = walk({kind: k, server: v, again: s[3] !== false}); over(o, v, `${k} ${s[0]} 第 ${at} 次 ${a} ${b} ${c}`); count++; } });
test('任何一步离开，再回来', () => { for (const k of KINDS) for (const s of STORIES) for (const tr of [[], ['lostReply'], ['slow']]) for (const told of [true, false]) for (let i = 0; i < 40; i++) { const v = game(k, s, tr), a = walk({kind: k, server: v, again: s[3] !== false, stopAt: i}); if (!a.left) break; eq(a.finished, []); const n = v.saved && v.saved.natural, was = v.saved && v.saved.canReroll; v.troubles = []; const b = walk({kind: k, server: v, again: s[3] !== false, known: told ? v.saved : null}); over(b, v, `${k} ${s[0]} 第 ${i} 步`); count++; if (n && !was) assert.equal(b.finished[0].natural, n, '结果变了'); if (n && told && !was) assert(!b.seen.includes('requestRoll'), '有结果还去掷'); } });
test('另一台手机先重掷了', () => { const v = game('mid', STORIES[5]), m = new Machine({kind: 'mid', clue: ''}); m.send('ready'); m.send('release'); v.change('requestRoll'); m.send('receipt', v.saved); m.send('landed'); m.send('bonusesDone'); eq(m.send('verdictDone'), [['ask', 3]]); v.change('requestReroll'); eq(m.send('stateFetched', v.saved), [['burnLuck', 3]]); m.send('ready'); eq(m.send('release'), [['toss'], ['settle', v.saved]]); assert.equal(v.burned, 1); });

const bonuses = [...Array(4).fill({k: 'hp', n: 1}), {k: 'side', n: 2}];
test('时间账和网页一拍一拍对', () => { const rows = []; for (const c of web.cases) { const b = c.kind === 'first' ? [] : bonuses, v = new Server(c.kind, NEED[c.kind], b.length ? 6 : 0, c.luck, [c.n]); v.change('requestRoll'); const [x, y, tier] = parts(v.saved, b, NEED[c.kind], c.kind, false); assert.equal(tier, c.tier); rows.push([c.kind, c.n, tier, c.before, Math.round(x * 1000), c.play, Math.round(y * 1000)]); }
  if (process.argv.includes('--table')) for (const r of rows) console.log('  ' + r.join(' | ')); // 量网页时一秒三十来帧，每一拍要等下一帧，最多三拍，所以它可以比我们晚 100；我们比它晚只有一处：开局掷出 20 零件多等 80（写在汇报里）。输赢那一段前面用掉多少后面就补多少，也放同样的量。
  for (const r of rows) { const late = r[4] - r[3]; assert(late <= (r[0] === 'first' && r[2] === 'crit' ? 80 : 0), '我们慢了 ' + r); assert(late >= -100, '我们快了 ' + r); const more = r[0] === 'first' ? {near: 400}[r[2]] || 0 : 0; /* 网页后来让输的那一眼多留一会儿（TAIL.first）；差得远那条已重量，差一点那条还没量过 */ assert(abs(r[6] - r[5] - more) <= 50, '输赢 ' + r); } });
test('落定到能往下走不超过 4 秒', () => { let most = 0; for (const k of KINDS) for (let hp = 0; hp <= 5; hp++) for (let more = 0; more <= 4; more++) for (let n = 1; n <= 20; n++) for (const luck of [0, 1, 5]) for (const reduced of [false, true]) { const b = k === 'first' ? [] : [...Array(hp).fill({k: 'hp', n: 1}), ...Array(min(3, more)).fill({k: 'deed', n: 1}), ...(more > 3 ? [{k: k === 'mid' ? 'clue' : 'side', n: 2}] : [])], v = new Server(k, NEED[k], b.reduce((s, q) => s + q.n, 0), luck, [n]); v.change('requestRoll'); most = max(most, untilVerdict(v.saved, b, NEED[k], k, reduced)); count++; } assert(most <= 4, most); console.log('  最长', most.toFixed(3), '秒'); });
test('起飞、落下、个头、幸运、样子', () => {
  eq(KINDS.map(k => +untilReady(k, true).toFixed(2)), [1.38, .69, 1.16]); assert.equal(untilReady('first', false), .78); assert.equal(untilGone('first'), .72);
  assert.equal(drop(0), 7); assert.equal(drop(1), 0); for (let u = 0; u < 1; u += .1) assert(drop(u) > drop(u + .1)); for (const [w, h] of [[375, 667], [375, 812], [390, 844], [393, 852], [402, 874], [440, 956]]) { assert(petTall('end', w, h) > petTall('mid', w, h)); } assert(abs(petTall('mid', 390, 844) - 12.049) < .001); assert(abs(petTall('end', 390, 844) - 13.215) < .001); assert(abs(petTall('mid', 402, 874) - 11.763) < .001);
  eq(endOrigin(24, 704, 342, 54, 844), [195, 731, 46]); eq(endOrigin(24, 1200, 342, 54, 844), [195, 780, 46]); eq(endOrigin(24, -300, 342, 54, 844), [195, 200, 46]); eq([luckOf('first', 4), luckOf('mid', 9), luckOf('end', -1), luckOf('mid', 3)], [0, 5, 0, 3]);
  eq(mark({lucky: true, passed: true, total: 2}), ['lucky', 2]); eq(mark({passed: true, total: 20}), ['passed', 20]); eq(mark({passed: false, total: 9}), ['failed', 9]); });

if (process.argv[2] && !process.argv[2].startsWith('--')) test('写死的几段时间在网页源码里', () => { const read = f => fs.readFileSync(process.argv[2] + '/' + f, 'utf8'), dice = read('dice.js'), f = web.fixed, has = (s, t) => assert(s.includes(t), '找不到：' + t);
  has(dice, `fly: ${f.flyIn}`); has(dice, `ready: {first: ${f.ready.first}, mid: ${f.ready.mid}, end: ${f.ready.end}}`); has(dice, `later(kind === 'end' ? ${f.sit} : 0, () => arrive(o.from))`); has(dice, `setTimeout(wipe, ${f.fade})`); has(dice, `(n - l) / ${f.flyBack}`); has(read('open.js'), `x.later(${f.farewell}, () => x.close(r))`); has(read('stage.js'), `MS = ${f.fall}`); has(read('stage.js'), `MS - ${f.fall - f.stand}`); has(dice, "kind === 'end' ? 204 : 186"); });
console.log(`共 ${groups} 组全过`);
