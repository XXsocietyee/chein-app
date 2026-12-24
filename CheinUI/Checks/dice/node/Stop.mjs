// 40 格停在和网页同一刻：把 checks/shots.json 里每条 web 真的跑一遍（浏览器换成记账的假人），得到「等到什么、再过几毫秒、动什么手」，
// 再读 Swift 里 StoryRunStop.table 那张表，一格一格、一步一步比。只比走法和毫秒数，不等于 Swift 编过、画过。
// 用法：node CheinUI/Checks/dice/node/Stop.mjs [--table]   带 --table 就打出 PR 里那张对照表。
import fs from 'node:fs'; import assert from 'node:assert/strict'; import {fileURLToPath} from 'node:url';
const read = p => fs.readFileSync(fileURLToPath(new URL(p, import.meta.url)), 'utf8'), root = '../../../Sources/L22StoryRun/';
const shots = JSON.parse(read(root + 'checks/shots.json')).shots.filter(s => ['SRRunScene', 'SRHealView', 'SRFeelOverlay'].includes(s.view));
const swift = read(root + 'Preview/StoryRunDuelParts.swift'), draw = read('../Draw/a3-gScenes.swift');

/* ---- 网页等的那一样 → App 的哪个状态。没写在这里的，跑到就报错，不会悄悄漏掉 ---- */
const STATE = {wait: 'waiting', sum: 'summing', done: 'verdict', ask: 'asking'};
const SEEN = [['.dz__lead', 'open'], ['.dz__clue', 'clue'], ['先不给', 'told'], ['我分你', 'told'], ['.dz__pts', 'points'], ['.dz__b.used', 'used'], ['.dz__b.leap', 'leaping'], ['.dz__star.fly', 'spent'], ['!DICE.cur', 'handed'], ['活过来', 'healed']];

/* ---- 跑一条 web ---- */
async function web(shot) {
  const log = [], put = (...a) => { log.push(a); }, hits = {n: 0};
  const zz = async ms => put('ms', ms), up = async f => { const t = String(f); if (/JN\.X/.test(t)) return put('until', 'play'); const m = SEEN.find(x => t.includes(x[0])); assert(m, shot.id + '：不认得网页等的 ' + t); put('until', m[1]); };
  const st = async s => { assert(STATE[s], shot.id + '：不认得状态 ' + s); put('until', STATE[s]); };
  const cast = () => put('hand', 'cast'), die = {at: () => ({x: 0, y: 0})};
  let moved = 0; const g = {down: () => put('hand', 'grab'), move: p => { moved++; assert.deepEqual([p.x, p.y], [moved * 5, moved * -16]); put('hand', 'drag'); }};
  const roll = async (n, s, after) => { await st('wait'); (hits.faces ??= []).push(n); cast(); if (s) { await st(s); if (after) put('ms', after); } };
  // 恢复球：网页把球摆到那一格底下往上撞，三下满一格。
  const slot = () => ({x: 0, y: 0, n: 0, full: 0}), T = [slot(), slot()], ball = {x: 0, y: 0, vx: 0, set vy(v) { const q = T.find(q => !q.full); if (++q.n === 3) q.full = 1; put('kick'); }};
  const HEAL = {cur: {T, b: ball}, open: () => put('open')}, DICE = {cur: {die, g, again: () => put('hand', 'reroll'), cast}};
  const document = {querySelector: q => ({click: () => put(...(q === '.dz-dot' ? ['open'] : q === '.dz__act button' ? ['hand', 'keep'] : assert.fail(q)))}), querySelectorAll: q => (assert.equal(q, '.dz__bar button'), [0, 1].map(j => ({dispatchEvent: e => { assert.deepEqual([j, e.key], [1, 'ArrowLeft']); put('hand', 'less'); }})))};
  const S = {run: {}, get wrong() { return 0; }, set wrong(_) { put('open'); }}, at = (l, p, s) => put('at', s), ph = () => ({classList: {add: c => put('class', c)}});
  const names = {at, ask: () => {}, up, st, zz, roll, S, ST: () => ({}), DICE, HEAL, FEEL: {gain: () => put('open')}, JN: {}, document, ph, KeyboardEvent: class { constructor(_, o) { this.key = o.key; } }, L: '', P: ''};
  await new Function(...Object.keys(names), `return (async () => { ${shot.web} })()`)(...Object.values(names));
  return {log, faces: hits.faces ?? []};
}

/* ---- 从这一场打开的那一刻算起，记成和 Swift 那张表一样的样子 ---- */
function trim(shot, log) {
  let i = log.findIndex(x => x[0] === 'open' || x[0] === 'until' && x[1] === 'open');
  const place = log.find(x => x[0] === 'at')?.[1];
  if (i < 0 && place === 'start') i = log.findIndex(x => x[0] === 'at');
  // 结尾那场由网页自己在 500 毫秒时翻开（panel.js 的 go），1500 走完骰子还在飞，等于只等「可以拎」。
  if (i < 0 && place === 'end') { i = log.findIndex(x => x[0] === 'ms'); assert.equal(log[i][1], 1500); assert(1500 - 500 < 60 + 420 + 600 + 140); }
  assert(i >= 0, shot.id + '：找不到这一场从哪儿打开');
  return log.slice(i + 1).filter(x => x[0] !== 'class');
}
/* 撞球那几下在 App 里是「踢到满为止」：一串 kick、ms 收成一步 */
function fold(id, list) {
  const out = []; for (let i = 0; i < list.length; i++) { if (list[i][0] !== 'kick') { out.push(list[i]); continue; } while (list[i]?.[0] === 'kick') i += 2; i--; out.push(['kick', id === 'heal-done' ? 'finished' : 'full']); } return out;
}

/* ---- Swift 的表 ---- */
const body = swift.slice(swift.indexOf('static let table: [Row] = [')).split('\n    ]\n')[0], again = (n, l) => ({again: n, l});
const flat = l => l.flatMap(x => x.again ? Array.from({length: x.again}, () => flat(x.l)).flat() : [x]);
const table = body.split('\n').slice(1).map(line => {
  const m = line.match(/^ {8}\("([\w-]+)", (\[.*\])\),$/); assert(m, '这一行读不懂：' + line);
  const js = m[2].replace(/\.again\(/g, 'again(').replace(/\.(until|hand|kick)\(\.(\w+)\)/g, "['$1','$2']").replace(/\.ms\((\d+)\)/g, "['ms',$1]");
  return [m[1], flat(new Function('again', 'return ' + js)(again))];
});
const cells = Object.fromEntries([...swift.matchAll(/\.init\(id: "([\w-]+)", start: \.(\w+), faces: \[([\d, ]*)\], seconds: ([\d.]+)\)/g)].map(m => [m[1], {start: m[2], faces: m[3].split(',').filter(x => x.trim()).map(Number)}]));

/* ---- 逐格比 ---- */
assert.equal(shots.length, 40); assert.deepEqual(table.map(x => x[0]).sort(), shots.map(s => s.id).sort(), '有格子漏了或者多了');
assert.equal(new Set(table.map(x => x[0])).size, 40);
assert.deepEqual(Object.keys(cells).sort(), shots.filter(s => s.view === 'SRRunScene').map(s => s.id).sort(), '掷骰那 32 格对不上');
const show = l => l.map(x => x[0] === 'ms' ? x[1] + ' ms' : x[0] === 'until' ? '到 ' + x[1] : x[0] === 'kick' ? '踢到 ' + x[1] : x[1]).join(' → '), rows = [];
let bad = 0;
for (const shot of shots) {
  const app = table.find(x => x[0] === shot.id)[1];
  if (!shot.web) { assert.equal(shot.id, 'dice-offline'); rows.push([shot.id, '网页没有', '—', app]); continue; }
  const {log, faces} = await web(shot), want = fold(shot.id, trim(shot, log));
  try {
    assert.deepEqual(app, want);
    // 掷出几也要一样；只看「在滚」的那格，网页掷的 12。
    if (cells[shot.id]) assert.deepEqual(cells[shot.id].faces, faces, '掷出的点数');
  } catch (e) { bad++; console.error(`✗ ${shot.id}\n  网页 ${show(want)}\n  App  ${show(app)}\n  ${e.message.split('\n')[0]}`); }
  rows.push([shot.id, show(want), want.at(-1)[0] === 'ms' ? want.at(-1)[1] : 0, app]);
}
/* ---- StoryRunWalk.tick，一行对一行。机器一秒画 120 帧还是 20 帧，停下来的那一刻（演出自己的钟）最多差半帧 ---- */
class Walk {
  constructor(steps, met, act) { Object.assign(this, {steps: [...steps], met, act, base: 0, kickedAt: -Infinity}); }
  tick(now, dt) {
    while (this.steps.length) {
      const [k, v] = this.steps[0];
      if (k === 'ms') { const due = this.base + v / 1000; if (now + dt / 2 < due) return false; this.base = due; }
      else if (k === 'until') { if (!this.met(v)) return false; this.base = v === 'leaping' ? now - dt : now; }
      else if (k === 'kick') { if (!this.met(v)) { if (now - this.kickedAt >= 1) { this.kickedAt = now; this.act('kick'); } return false; } this.base = now; }
      else this.act(v);
      this.steps.shift();
    }
    return true;
  }
}
for (const [id, steps] of table) for (const fps of [120, 60, 31, 20]) {
  const dt = 1 / fps; let now = 0, seen = 0, waits = 0, acts = 0, frames = 0;
  // 假的演出：每样要等的，问起来以后再过 0.5 秒才到。
  let asked = null; const met = () => { asked ??= now; if (now - asked < .5) return false; asked = null; seen = now; waits++; return true; };
  const w = new Walk(steps, met, () => { acts++; });
  do { now += dt; assert(++frames < 40000, id + '：停不下来'); } while (!w.tick(now, dt));
  const lastWait = steps.findLastIndex(x => x[0] === 'until' || x[0] === 'kick'), after = steps.slice(lastWait + 1).reduce((s, x) => s + (x[0] === 'ms' ? x[1] / 1000 : 0), 0);
  const back = steps[lastWait]?.[1] === 'leaping' ? dt : 0;
  assert(Math.abs(now - (seen - back + after)) <= dt / 2 + 1e-9, `${id} 在 ${fps} 帧时差了 ${now - seen - after}`);
  assert.equal(waits, steps.filter(x => x[0] === 'until' || x[0] === 'kick').length); assert(acts >= steps.filter(x => x[0] === 'hand').length);
}

/* 停的那几秒只许写在表里 */
assert(!/pause\(|Task\.sleep\(for: \.seconds\(0/.test(swift), '走法里还有写死的秒数');
assert(draw.includes('put.halt?.isReady'), '画图那边没接「好了」');
if (process.argv.includes('--table')) for (const [id, w, ms, app] of rows) console.log(`| ${id} | ${w} | ${ms} | ${show(app)} | ${app.at(-1)[0] === 'ms' ? app.at(-1)[1] : 0} |`);
if (bad) { console.error(`${bad} 格对不上`); process.exit(1); }
console.log(`Stop：40 格都在表里，39 格的每一步和毫秒数与网页一致，1 格（dice-offline）网页没有。每秒 120、60、31、20 帧都停在同一刻，最多差半帧。`);
