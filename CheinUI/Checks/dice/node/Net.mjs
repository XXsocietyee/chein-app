// 断网、慢网：QuestionSession、ShellCore 里交答案那几段，StoryNetWatch，StoryErrand 的规则，照源码一行对一行，再把断、通、手点、回话随机排在一起跑。
// 它验的是规则，不等于 Swift 测试通过。用法：node CheinUI/Checks/dice/node/Net.mjs
import fs from 'node:fs'; import assert from 'node:assert/strict'; import {fileURLToPath} from 'node:url';
const read = f => fs.readFileSync(fileURLToPath(new URL('../../../Sources/' + f, import.meta.url)), 'utf8'), L = 'L22StoryRun/StoryRunLogic/Sources/';
const session = read(L + 'SRQuestions/Shared/QuestionSession.swift'), core = read(L + 'SRQuestions/Shell/ShellCore.swift'), watchSrc = read(L + 'SRStory/Host/StoryNetWatch.swift'), errand = read(L + 'SRStory/Host/StoryErrand.swift'), view = read('L22StoryRun/Host/StoryRunView.swift'), monitor = read('L22StoryRun/Host/StoryNetMonitor.swift'), screen = read('L22StoryRun/Questions/Shell/QZQuestionScreen.swift'), host = read('L19Games/L19StoryRunHost.swift'), duel = read('L22StoryRun/Host/StoryHostDuel.swift');
const has = (s, ...t) => t.forEach(x => assert(s.includes(x), '源码里没有：' + x)), eq = assert.deepEqual;
has(session, 'guard phase == .unsent, let pending else { return nil }', 'if phase == .sending, pending?.id == id { phase = .unsent }');
has(core, 'if isUnsent { return resend() }', 'isOwed = finalState == .sending || session.phase == .sending', 'owed = isOwed && isCurrent', 'if isCurrent { isOwed = false }', 'return owed && result == .offline && isUnsent ? resend() : effects');
has(watchSrc, 'return isOn == false && now', 'isOn = now; return now', 'if case .off? = snapshot { return .none }', 'return isBlank ? .enter : .answer');
has(errand, 'quiet: Double { 0.6 }', 'limit: Double { 8 }');
/* ---- 一道题 ---- */
class Shell { constructor() { this.phase = 'playing'; this.pending = null; this.owed = false; }
  submit(id) { if (this.phase !== 'playing') return []; this.pending = id; this.phase = 'sending'; return [id]; }
  resend() { if (this.phase !== 'unsent') return []; this.phase = 'sending'; return [this.pending]; }
  netBack() { if (this.phase === 'unsent') return this.resend(); this.owed = this.phase === 'sending'; return []; }
  receive(r, id) { if (this.pending !== id) return []; const owed = this.owed; this.owed = false; if (r === 'offline') { if (this.phase === 'sending') this.phase = 'unsent'; } else { this.pending = null; this.phase = 'right'; } return owed && r === 'offline' && this.phase === 'unsent' ? this.resend() : []; } }
class Watch { constructor() { this.on = null; } heard(n) { const was = this.on; this.on = n; return was === false && n; } returned(n) { this.on = n; return n; } }
/* ---- 桌子：同一个编号在路上时只等，不发 ---- */
class Desk { constructor(send) { Object.assign(this, {trips: new Map(), send, here: true}); }
  run(id, now) { const t = this.trips.get(id); if (t) { if (t.value) { this.trips.delete(id); return {have: t.value}; } if (now - t.at >= 8) t.at = now; t.waited = true; return {}; } this.trips.set(id, {at: now, waited: true, value: null}); this.send(id); return {}; }
  tick(now, give) { for (const [id, t] of this.trips) if (t.waited && now - t.at >= 8 - 1e-9) { t.waited = false; give('offline', id); } }
  back(id, value, give) { const t = this.trips.get(id); if (!t) return; if (!t.waited && value !== 'offline') { t.value = value; return; } const w = t.waited; this.trips.delete(id); if (w) give(value, id); } leave() { this.trips.clear(); this.here = false; } }
let n = 0; const test = (name, f) => { const said = f(); n++; console.log('过', name, said || ''); };
/** script：[第几秒, 'on'|'off'|'tap'|'front'|'leave']；net 通着时服务器 delay 秒后回，断着时 fail 秒后报断。 */
function play(script, {delay = .3, fail = .2, until = 60} = {}) {
  const shell = new Shell(), watch = new Watch(), wires = [], log = {sent: 0, judged: new Set(), left: false, sentAfterLeaving: 0, onRoad: 0, most: 0}; let now = 0, on = false; watch.heard(false);
  const desk = new Desk(id => { log.sent++; log.onRoad++; log.most = Math.max(log.most, log.onRoad); if (log.left) log.sentAfterLeaving++; wires.push({at: now + (on ? delay : fail), id, value: on ? 'right' : 'offline'}); });
  const go = ids => ids.forEach(id => { const got = desk.run(id, now); if (got.have) go(shell.receive(got.have, id)); }), give = (v, id) => { if (!log.left) go(shell.receive(v, id)); };
  go(shell.submit('a'));
  for (let i = 0; i <= until * 20; i++) { now = i / 20;
    for (const [at, what] of script) if (Math.round(at * 20) === i && !log.left) { if (what === 'on' || what === 'off') { on = what === 'on'; if (watch.heard(on)) go(shell.netBack()); } if (what === 'front' && watch.returned(on)) go(shell.netBack()); if (what === 'tap') go(shell.resend()); if (what === 'leave') { desk.leave(); log.left = true; } }
    for (const w of wires.filter(w => w.at <= now + 1e-9)) { wires.splice(wires.indexOf(w), 1); log.onRoad--; if (w.value === 'right') log.judged.add(w.id); desk.back(w.id, w.value, give); }
    desk.tick(now, give); }
  return {...log, phase: shell.phase}; }
test('断 → 通：自己交一次，只一次', () => { const r = play([[5, 'on']]); eq([r.sent, r.phase], [2, 'right']); });
test('断、通、断、通来回跳：每通一回最多一次，编号一个', () => { const r = play([[3, 'on'], [3.1, 'off'], [3.2, 'on'], [3.3, 'off'], [6, 'on']], {delay: 1}); assert(r.most === 1 && r.judged.size === 1 && r.phase === 'right'); });
test('自动交和手点撞在一起，谁先谁后都只发一份', () => { for (const s of [[[5, 'on'], [5, 'tap']], [[5, 'tap'], [5, 'on']], [[5, 'on'], [5.1, 'tap'], [5.15, 'tap'], [5.2, 'front']]]) { const r = play(s, {fail: 0}); assert(r.most === 1 && r.phase === 'right', JSON.stringify([s, r])); } });
test('切回前台：网通着就交一次', () => { const r = play([[4, 'on'], [4.1, 'front'], [4.2, 'front']]); eq([r.sent, r.phase], [2, 'right']); });
test('通了以后服务器慢：8 秒给「再交一次」，点了还是等同一份', () => { const r = play([[2, 'on'], [11, 'tap'], [19.5, 'tap']], {delay: 30}); eq([r.sent, r.most], [2, 1]); });
test('离开以后不再发', () => { for (const at of [1, 4.9, 5, 5.1]) { const r = play([[at, 'leave'], [5, 'on'], [5.5, 'tap'], [6, 'front']]); eq(r.sentAfterLeaving, 0); } });
test('随机两万局：同时在路上最多一份，服务器只见过一个编号，最后通着就交得成', () => { let s = 7; const u = () => (s = (s * 48271) % 2147483647) / 2147483647; for (let k = 0; k < 20000; k++) { const script = [], flips = 1 + Math.floor(u() * 6); let on = false, t = .5; for (let i = 0; i < flips; i++) { t += u() * 3; on = !on; script.push([t, on ? 'on' : 'off']); if (u() < .5) script.push([t + u(), 'tap']); if (u() < .3) script.push([t + u(), 'front']); } const r = play(script, {delay: u() * 2, fail: u() * 1.5, until: 25}); assert(r.most <= 1 && r.judged.size <= 1); if (on) assert.equal(r.phase, 'right', JSON.stringify(script)); } });
test('接线：没开掷骰的不听网；离开就关；收起来的题不替他交；同一掷不多发', () => {
  has(view, '.onChange(of: store.snapshot == .off, initial: true) { _, isPlain in if isPlain { net.stop() } else { net.start() } }', '.onDisappear { net.stop(); posts.leave()', 'private var isCut: Bool { run != nil &&', 'case .enter: if isReading { isEnterOwed = true } else { Task { await enter() } }', '.environment(\\.storyNetBacks, netBacks)', 'net.look()');
  has(monitor, 'monitor?.cancel()', 'new.start(queue: .main)', 'guard monitor != nil else { return }'); has(screen, '.onChange(of: netBacks) { if shown, !returning { model.netBack() } }');
  has(host, 'guard said == .unknown, let ask, L19StoryRunHost.Memory.read(ask.key) == nil else { return }', '.onDisappear { net.stop() }'); has(duel, 'let isOut = store.busy == act', 'if let receipt { return receipt }'); });
console.log(`共 ${n} 组全过`);
