// 骰子的分量：照 Dice/Die/Logic 的 Swift 源码在 Node 里真跑 200 把，照任务书「怎么算好」逐格量。没有编译 Swift。
// 用法：node CheinUI/Checks/dice/node/Heft.mjs            全部检查，打一张表
//       node CheinUI/Checks/dice/node/Heft.mjs --film 图.jpg   画一把从出手到停，每 60 毫秒一格
import assert from 'node:assert/strict'; import {Worker, isMainThread, parentPort, workerData} from 'node:worker_threads'; import {fileURLToPath} from 'node:url';
import {G, V, M, Quat, Random, Seek, Plan, Track, Push, camera, heft, read, run, Scratch, front, overlap, FRAME} from './heft-swift.mjs';
const R = G.radius, DIE = 2 * R, FLOOR = G.inner * R, I = .2894 * R * R, KINDS = ['点', '轻甩', '用力甩', '斜甩'], SCREENS = [[320, 693], [390, 844], [430, 932]];
// 甩的：手推的那 70 毫秒里四条线程在后台找。手机上这一会儿能试多少把没量过，这里按 1600 把算；点按钮的提前在后台算，SRDieMotion.Wish 里是 4000。
const TRIES = {flick: 1600, button: 4000};
export function setup(i) {
  const [w, h] = SCREENS[i % 3], c = camera(w, h), kind = Math.floor(i / 3) % 4, rival = Math.floor(i / 12) % 2 === 1, r = new Random(i * 31 + 7), u = () => r.unit() * 2 - 1, d0 = c.distance(c.line(.93));
  const v = [() => [.15, -1.3], () => [u() * .3, -.45 - r.unit() * .3], () => [u() * .5, -2.2 - r.unit()], () => [(u() < 0 ? -1 : 1) * (1 + r.unit()), -.9 - r.unit() * .8]][kind](), held = kind > 0;
  const start = V(held ? u() * 2 : 0, held ? FLOOR + r.unit() * 3.5 : FLOOR, -d0), rotation = held ? new Quat(u(), u(), u(), u()).normalized : Quat.turn(G.faces[i % 20].normal, V(0, -1, 0)), rd = c.distance(c.line(.4)) - 5, rx = w * rd / c.focal * .25, p = c.project(rd, rx, G.inner * R * 1.34);
  // 手里那一刻：拎着的带着手的速度和转速。
  const avoid = rival ? [{x: p.x, y: p.y, radius: R * 1.34 * p.scale + 52}] : [], thrown = {velocityX: v[0], velocityY: v[1], start, rotation}, k = held ? 1 : 0, push = new Push({position: start, rotation, velocity: V(v[0] * 9 * k, -v[1] * 9 * k, 0), spin: V(u() * 5 * k, u() * 5 * k, u() * 5 * k)}, thrown, new Seek(thrown, c, avoid).yard), at = push.pose(push.seconds);
  return {kind, w, h, c, push, seed: i * 1_000_003 + 5, seek: new Seek({...thrown, start: at.position, rotation: at.rotation}, c, avoid)};
}
/** 一格一格量：空中、磕地、停稳 */
export function measure(t, o, face, now) {
  const m = t.motion, n = t.count, bad = [], e = k => { const a = k * 6; return (m[a] ** 2 + m[a + 1] ** 2 + m[a + 2] ** 2 + (m[a + 3] ** 2 + m[a + 4] ** 2 + m[a + 5] ** 2) * I) / 2 + heft.g * t.track[k * 7 + 1]; }, fly = Math.floor(t.firstHit / FRAME) - 1; let gain = 0, sink = 0, spin = 0, arc = 0;
  for (let k = 1; k < n; k++) gain = Math.max(gain, (e(k) - e(k - 1)) / e(0));
  for (let k = Math.round(.1 / FRAME); k < n; k++) sink = Math.max(sink, G.drop(t.quat(k)) * R - t.track[k * 7 + 1]);
  // 空中：从画出来的朝向反推转速，从画出来的位置反推重力。
  const w0 = t.quat(0).angle(t.quat(1)); for (let k = 1; k < fly; k++) { spin = Math.max(spin, Math.abs(t.quat(k).angle(t.quat(k + 1)) / w0 - 1)); arc = Math.max(arc, Math.abs((2 * t.track[k * 7 + 1] - t.track[k * 7 - 6] - t.track[k * 7 + 8]) / FRAME ** 2 / heft.g - 1)); }
  if (gain > .001) bad.push('能量涨了 ' + gain); if (sink > .02) bad.push('陷进地里 ' + sink); if (spin > .01) bad.push('空中转速变了 ' + spin); if (arc > .01) bad.push('抛物线不对 ' + arc);
  t.peaks.forEach((p, i) => { if (i && p.height >= t.peaks[i - 1].height) bad.push(`第 ${i + 1} 下 ${p.height} 不比前一下 ${t.peaks[i - 1].height} 低`); }); t.hits.forEach((h, i) => { if (i && h.strength > t.hits[i - 1].strength || h.strength > 1 || h.strength <= 0) bad.push('力没有越来越小'); });
  if (!t.calm) bad.push('没停稳'); const last = t.pose(t.duration), late = t.pose(t.duration + 3); if (JSON.stringify(last) !== JSON.stringify(late)) bad.push('停稳以后还动');
  const near = t.pose(t.duration - 1 / 60); if (near.rotation.angle(last.rotation) > .002 || M.length(M.sub(near.position, last.position)) > .004) bad.push('停下来那一格跳了');
  const ys = G.vertices.map(v => last.position.y + last.rotation.rotate(v).y * R), low = Math.min(...ys); if (ys.filter(y => y < .006).length !== 3 || low < -.005) bad.push('没放平 ' + low);
  // 手能把它拎到贴着边、露出去一点，所以从整颗进到画面里那一刻起算。
  let top = 1e9, inside = false; for (let k = 0; k < n; k += 2) { const x = t.track[k * 7], y = t.track[k * 7 + 1], d = -t.track[k * 7 + 2], s = o.c.project(d, x, y), r = R * s.scale; const out = s.x - r * .98 < 0 || s.x + r * .98 > o.w || s.y + r > o.h; if (!out) inside = true; if (out && inside) { bad.push('出屏 ' + [s.x, s.y, r]); break; } top = Math.min(top, s.y - r); } if (top < heft.brow - 2) bad.push('压到顶栏 ' + top);
  if (overlap(o.seek, last.position.x, -last.position.z) > 0) bad.push('压到对手那颗');
  // 点数：换编号以后正对着玩家的就是 face；外形一丝不差。
  const p = new Plan(t, face, now), q = p.pose(t.duration); if (front(q.rotation, q.position) !== face) bad.push('朝人的不是 ' + face); const a = t.pose(p.since).rotation, b = p.pose(p.since).rotation; for (const v of G.vertices) { const s = b.rotate(v); if (!G.vertices.some(w => M.length(M.sub(a.rotate(w), s)) < 1e-6)) { bad.push('换编号外形变了'); break; } }
  // 弹完以后贴着地滚的每一格，触地的角滑得多快；翻过棱那一下真的会蹭一点。
  const slip = [], from = (t.peaks[2] ?? t.peaks.at(-1)).time + .15; for (let k = Math.ceil(from / FRAME); k < n; k++) { const q = t.quat(k), a = k * 6; for (const v of G.vertices) { const c = M.scale(q.rotate(v), R); if (t.track[k * 7 + 1] + c.y < .003) slip.push(Math.hypot(m[a] + m[a + 4] * c.z - m[a + 5] * c.y, m[a + 2] + m[a + 3] * c.y - m[a + 4] * c.x)); } }
  return {bad, gain, spin, slip, top};
}
/** SRDieMotion.stepFlight 的等法：第一次磕地没结果就立起来转，快倒了还没有就由宠物拨起来再抛 */
export function wait(o, arrive, tries = 1600) {
  const flick = t => t.fall > 0 ? t.fall : Math.max(t.firstHit, t.duration - .25), parts = []; let t = o.seek.toss(o.seed, tries), at = 0, n = 0, seek = o.seek;
  while (true) {
    if (arrive <= at + t.firstHit) { parts.push({t, at, end: t.duration, now: arrive - at}); break; }
    const air = t; t = seek.standing(t, o.seed + 11, 200); for (let k = 0; k * FRAME < air.firstHit - FRAME; k++) for (let j = 0; j < 7; j++) assert.equal(t.track[k * 7 + j], air.track[k * 7 + j], '空中这一段变了');
    const f = flick(t); if (arrive <= at + f) { parts.push({t, at, end: t.duration, now: arrive - at}); break; }
    parts.push({t, at, end: f}); at += f; n++; const p = t.pose(f); seek = new Seek({velocityX: 0, velocityY: 0, start: p.position, rotation: p.rotation}, o.c, o.seek.avoid); t = seek.toss(o.seed + n * 7368787, 2000);
  }
  return parts;
}
if (!isMainThread) {
  const {part, of, jobs} = workerData, out = [];
  for (let j = part; j < jobs.length; j += of) { const job = jobs[j], o = setup(job.i);
    if (job.arrive == null) { const t = o.seek.toss(o.seed, o.kind ? TRIES.flick : TRIES.button), r = measure(t, o, job.i % 20 + 1, 0); out.push({i: job.i, kind: o.kind, fits: t.fits, tries: t.tries, peaks: t.peaks.map(p => p.height), air: t.firstHit + heft.push, time: t.duration + heft.push, step: M.length(M.sub(t.launch.velocity, o.push.velocity)), skew: t.skew, ...r}); }
    else { const face = job.i % 20 + 1, parts = wait(o, job.arrive), bad = []; let last = null; for (const p of parts) { const s = {...o, seek: o.seek}; const m = measure(p.t, s, face, p.now ?? 0); bad.push(...m.bad.filter(b => p.end === p.t.duration || !/朝人|压到对手|停/.test(b))); if (last) { const a = last.t.pose(last.end), b = p.t.pose(0); if (M.length(M.sub(a.position, b.position)) > .01 || a.rotation.angle(b.rotation) > .001) bad.push('拨起来那一下跳了'); } last = p; }
      out.push({i: job.i, arrive: job.arrive, flicks: parts.length - 1, stop: last.at + last.end, spin: parts.filter(p => p.t.fall).map(p => p.t.fall - p.t.firstHit), bad}); } }
  parentPort.postMessage(out);
} else if (process.argv[1] !== fileURLToPath(import.meta.url)) {} else if (process.argv[2] === '--film') { const {film} = await import('../die/film.mjs'); await film(process.argv[3], setup, G, FRAME, front); }
else {
  const jobs = [...Array.from({length: 200}, (_, i) => ({i})), ...[.2, .9, 1.5, 4, 9, 26].flatMap((arrive, a) => Array.from({length: 8}, (_, i) => ({i: a * 8 + i, arrive})))], of = 4;
  const all = (await Promise.all(Array.from({length: of}, (_, part) => new Promise((ok, no) => { const w = new Worker(fileURLToPath(import.meta.url), {workerData: {part, of, jobs}}); w.on('message', ok); w.on('error', no); })))).flat(), rolls = all.filter(r => r.arrive == null), waits = all.filter(r => r.arrive != null);
  let bad = 0; const test = (name, f) => { try { const s = f(); console.log('过', name + (s ? '：' + s : '')); } catch (e) { bad++; console.log('不过', name, e.message.slice(0, 900)); } }, faults = (l, re) => l.flatMap(r => r.bad.filter(b => re.test(b)).map(b => `第 ${r.i} 把 ${b}`)), none = (l, re) => { const f = faults(l, re); assert.equal(f.length, 0, f.length + ' 处 ' + f.slice(0, 4).join('；')); };
  const mid = a => { a = a.slice().sort((x, y) => x - y); return [a[a.length >> 1], a[0], a.at(-1)].map(v => v.toFixed(2)); }, row = (n, l, f, want) => console.log(`| ${n} | ${mid(l.map(f)).join(' | ')} | ${want} |`);
  console.log('\n| 200 把 | 中间数 | 最小 | 最大 | 任务书 |\n|---|---|---|---|---|'); KINDS.forEach((k, j) => row(`最高点，${k}（几颗高）`, rolls.filter(r => r.kind === j), r => r.peaks[0], ['2.5～3.2', '不低于 2', '3.5 封顶', '2～3.5'][j]));
  row('第二下（几颗高）', rolls, r => r.peaks[1] ?? 0, '0.3～0.6'); row('第三下（几颗高）', rolls, r => r.peaks[2] ?? 0, '0.1～0.2'); row('空中（秒）', rolls, r => r.air, '约 1'); row('从出手到停（秒）', rolls, r => r.time, '2～2.8'); row('朝人那面偏（度）', rolls, r => r.skew * 57.3, '少'); row('最高那一刻离屏顶（点）', rolls, r => r.top, '不压顶栏'); row('试了几把', rolls, r => r.tries, ''); console.log('');
  const inside = rolls.filter(r => r.fits).length;
  test('一把也没有出毛病', () => none(rolls, /./)); test('后一下都比前一下低', () => { none(rolls, /不比前一下/); return '200/200'; }); test('总能量不增', () => { none(rolls, /能量/); return '一格里最多涨 ' + (Math.max(...rolls.map(r => r.gain)) * 100).toFixed(5) + '%'; }); test('空中角速度不变、抛物线对得上重力', () => { none(rolls, /空中|抛物线/); return '最多差 ' + (Math.max(...rolls.map(r => r.spin)) * 100).toFixed(6) + '%'; });
  test('停稳以后一格都不动，最后一格就是平的', () => none(rolls, /停稳|停下来|放平/)); test('不出屏、不压顶栏、不穿地、不碰对手那颗', () => none(rolls, /出屏|顶栏|陷|对手/)); test('20 个点数都掷得到', () => { none(rolls, /朝人|外形/); assert.equal(new Set(rolls.map(r => r.i % 20)).size, 20); });
  test('滚稳以后触地点滑动接近 0', () => { const s = rolls.flatMap(r => r.slip).sort((a, b) => a - b), still = s.filter(v => v < .1).length / s.length; assert(s[s.length >> 1] < .05 && still > .7, s[s.length >> 1] + ' ' + still); return `贴地的 ${s.length} 个触点里 ${(still * 100).toFixed(0)}% 一点不滑，中间数 ${s[s.length >> 1].toFixed(3)}，最快 ${s.at(-1).toFixed(1)}（出手往前是 ${heft.fwd}）`; });
  test('最高点在范围里', () => { for (const r of rolls) { const p = r.peaks[0], [a, b] = [[2.5, 3.2], [2, 3.5], [2, 3.5], [2, 3.5]][r.kind]; assert(p >= a - .02 && p <= b, `第 ${r.i} 把 ${KINDS[r.kind]} ${p}`); } }); test('第二下、第三下、总时长、停在哪样样都在范围里', () => { assert(inside >= 170, inside + '/200 ' + KINDS.map((k, j) => k + rolls.filter(r => r.kind === j && r.fits).length + '/' + rolls.filter(r => r.kind === j).length)); return inside + '/200（' + KINDS.map((k, j) => k + ' ' + rolls.filter(r => r.kind === j && r.fits).length + '/' + rolls.filter(r => r.kind === j).length).join('，') + '）'; });
  for (const a of [.2, .9, 1.5, 4, 9, 26]) test(`结果第 ${a} 秒才到`, () => { const l = waits.filter(r => r.arrive === a); none(l, /./); const s = l.flatMap(r => r.spin); return `宠物拨了 ${Math.min(...l.map(r => r.flicks))}～${Math.max(...l.map(r => r.flicks))} 回，第 ${mid(l.map(r => r.stop)).join('、')} 秒停稳` + (s.length ? `，立着转 ${mid(s).join('、')} 秒` : ''); });
  test('数只在 SRDieHeft 一处', () => { const s = read('Die/Logic/SRDieRigid.swift') + read('Die/Logic/SRDieMotion.swift') + read('Die/Logic/SRDiePlan.swift'); for (const t of ['keepAlive', 'gravity =', 'bounce =', '? 16', 'smooth[', 'fixAngle', 'yaw =']) assert(!s.includes(t), '还留着 ' + t); });
  // 原来 Loop.mjs 查的接线：自己不收，掷骰没有时限，别的照旧 8 秒。那一段「磕地补力一直滚」已经没有了，跟着撤掉。
  test('接线：自己不收，掷骰没有时限，别的照旧 8 秒', () => { const d = read('Duel/SRDuelDirector.swift'), m = read('Die/Logic/SRDieMotion.swift'); for (const t of ['case .requestRoll: ask(limit: nil)', 'case .requestReroll: ask(limit: nil)', 'case .acceptResult: ask(limit: 8)', 'ask(limit: 8) { .dealAccepted', 'ask(limit: phase == .rolling ? nil : 4)']) assert(d.includes(t), '源码里没有：' + t); assert(!/longest|patience/.test(m)); });
  if (bad) { console.log(bad + ' 组不过'); process.exit(1); } console.log('全过。Swift 未编译');
}
