// 回故事、句号题、饼干、点头像这几处的 node 版：能照源码取的数和算式直接从 Swift 里取，取不了的一段对一段抄。它验的是规则，不等于 Swift 编译通过。
// 用法：node CheinUI/Checks/dice/node/Walk.mjs
import fs from 'node:fs'; import assert from 'node:assert/strict'; import {fileURLToPath} from 'node:url'; import {load, lend} from './swift.mjs';
const src = n => fs.readFileSync(fileURLToPath(new URL('../../../Sources/L22StoryRun/' + n, import.meta.url)), 'utf8'), Q = 'StoryRunLogic/Sources/SRQuestions/', num = (s, k) => { const m = s.match(new RegExp(`\\b${k} = ([\\d.]+)`)); assert(m, '没有 ' + k); return +m[1]; };
const {PI, cos, sin, hypot, min, max, abs, ceil, floor} = Math; let passed = 0; const test = (name, run) => { const note = run(); passed++; console.log('过 ' + name + (note ? '：' + note : '')); };

test('饼干：远处先欠着，走到了吃一块；数字先减', () => {
  const env = {...lend(), hypot}; const Snack = load(src('Pet/Mode/Logic/SRPetModeSnack.swift'), 'SRPetModeSnack', env); env.SRPetModeSnack = Snack;
  const home = {distance: 11, x: 0}, far = {distance: 40, x: 9}, s = Snack();
  assert.equal(s.fed({at: far, home, atMouth: false, isInHand: false}), false); assert.equal(s.owed, 1); assert.equal(s.arrived(), true); assert.equal(s.arrived(), false);
  assert.equal(s.fed({at: {distance: 12, x: .5}, home, atMouth: false, isInHand: false}), true); assert.equal(s.fed({at: far, home, atMouth: true, isInHand: false}), true); assert.equal(s.fed({at: home, home, atMouth: false, isInHand: true}), false); assert.equal(s.owed, 1);
});

/* ---- 选满了没擦：时刻表照 SpellBoard ---- */
test('选字：停 2 秒示范一次，1.2 秒收掉；手一碰 0.25 秒合上', () => {
  const b = src(Q + 'Spell/SpellBoard.swift'), after = num(b, 'tipAfter'), span = num(b, 'tipFor'), back = num(b, 'tipBack'), smooth = (a, c, x) => { const t = min(1, max(0, (x - a) / (c - a))); return t * t * (3 - 2 * t); };
  assert.deepEqual([after, span, back], [2, 1.2, .25]);
  const run = (touch) => { let time = 0, idle = 0, tip = null, tipped = false, off = null, times = [], open = 0; for (let i = 0; i < 60 * 12; i++) { time += 1 / 60; if (tip != null) { const u = time - tip; if (u >= span) tip = null; else if (off) { const q = (time - off.at) / back; if (q >= 1) tip = null; else open = off.from * (1 - smooth(0, 1, q)); } else open = smooth(0, .42, u) * (1 - smooth(.72, span, u)); } idle += 1 / 60; if (touch && abs(time - touch) < 1 / 120) { idle = 0; if (tip != null) off = {from: open, at: time}; } if (!tipped && idle >= after - 1e-6) { tipped = true; tip = time; times.push(time); } if (tip != null && !off && time - tip > .45 && time - tip < .7) assert(open > .99); } assert.equal(tip, null); return times; };
  assert.equal(run().length, 1); assert(abs(run()[0] - 2) < .02); assert.equal(run(2.5).length, 1);
});

/* ---- 句号题：ChoiceDotLayout 的排字、一圈圆 ---- */
const D = src(Q + 'Choice/Dot/ChoiceDotLayout.swift'), table = [...D.match(/static let table[^=]*= \[(.*?)\]\n/s)[1].matchAll(/\((\d+), (\d+), (\d+)\)/g)].map(m => m.slice(1).map(Number)), edge = num(D, 'safeEdge'), touch = num(D, 'touch');
const noHead = new Set('，。、；：？！）」』》”’…—,.;:?!)'), openers = new Set('（「『“‘《〈【('), tails = new Set('）」』。，？！'), measure = k => (t, z) => [...t].reduce((a, c) => a + (c.charCodeAt(0) < 128 ? .55 : 1) * z * k, 0);
function typeset(me) {
  const flow = (p, w, z) => { const rows = []; let s = '', q = 0; for (const k of p) { const a = me(k, z); if (s && q + a > w && !noHead.has(k)) { rows.push([s, q]); s = ''; q = 0; } s += k; q += a; } if (s || !rows.length) rows.push([s, q]); return rows; };
  const even = (p, w, h, most, least) => { let z = most, rows = flow(p, w, z); while (z > least && (rows.length * z * 1.26 > h || rows.some(r => r[1] > w + z * .6))) { z = max(least, z - 1); rows = flow(p, w, z); } const n = rows.length; if (n < 2) return [rows, z]; const all = rows.reduce((a, r) => a + r[1], 0); let nar = min(w, max(all / n * 1.08 + z * .5, z * 3)), best = rows; while (nar <= w + 1) { best = flow(p, nar, z); if (best.length <= n) break; nar += z * .5; } return [best.length === n ? best : rows, z]; };
  const blk = (rows, z) => ({w: rows.map(r => r[1]), t: rows.map(r => r[0]), z, h: z * 1.26 * rows.length, W: max(...rows.map(r => r[1]))});
  return (t, w, h, most, least) => { const p = [...t]; let z = most; while (true) { const e = even(p, w, h, z, least), rows = e[0]; z = e[1]; let good = true; if (rows.length > 1 && z > most * .72 && [...rows.at(-1)[0]].filter(c => !tails.has(c)).length < 2) good = false; const b = blk(rows, z); if (good && b.W <= w + z * .35 && b.h <= h) return b; if (z <= least) { if (!(z > 7 && (b.h > h || b.W > w + z * .35))) return b; break; } z = max(least, z - 1); } while (true) { z = max(7, z - .5); const b = blk(flow(p, w, z), z); if (z <= 7 || b.h <= h && b.W <= w + z * .35) return b; } };
}
function ring(texts, W, top, low, multi, rim, letter) {
  const n = texts.length, [a, b, size] = table[min(6, n)], up = n % 2 ? 1 : cos(PI / n), all = a * (1 + up) + b * 2, k = max(.4, min(W / 390, (low - 14 - top - 120) / all)), reach = a * k, whole = b * k, lim = W / 2 - rim - (multi ? 3.2 * W / 390 : 0), hold = (q, r) => rim > 0 ? max(-max(0, lim - r), min(max(0, lim - r), cos(q) * reach)) : cos(q) * reach;
  const gap = (r, f) => { const p = texts.map((_, i) => { const q = f + 2 * PI / n * i; return [hold(q, r), sin(q) * reach]; }); return min(...p.map((v, i) => hypot(v[0] - p[(i + 1) % n][0], v[1] - p[(i + 1) % n][1]))) - r * 2; };
  let r = rim > 0 ? min(whole, lim) : whole; if (rim > 0) while (n > 1 && r > whole * .8 && min(gap(r, PI / 2), gap(r, PI / 2 + PI / n)) < touch * W / 390) r -= .25;
  const fit = typeset(measure(letter)), out = (b, r) => max(...b.w.map((w, i) => hypot(w / 2, abs(i - (b.w.length - 1) / 2) * b.z * 1.26 + b.z / 2))) - r, label = (t, most) => { const q = fit(t, whole * 1.46, whole * 1.2, most, 9.5); return r < whole && out(q, r) > 0 ? fit(t, r * 1.46, r * 1.2, most, 9.5) : q; };
  let L = texts.map(t => label(t, size * k)); const most = Math.round(min(...L.map(b => b.z)) * 1.35); L = L.map((b, i) => b.z > most ? label(texts[i], most) : b);
  return {r, whole, reach, hold, gap, L, out: max(...L.map(b => out(b, r))), n};
}
test('句号题：停稳以后每个圆离屏边不少于 6，圆不碰圆，字还在圆里、不缩', () => {
  const T = ['守门人', '送信的孩子', '住在楼上的画家', '昨晚最后一个离开的人', '没有人', '灯自己灭的']; let side = 99, near = 99, word = -99, keep = 9, was = 99;
  for (const W of [320, 375, 390, 430]) for (let n = 1; n <= 6; n++) for (const multi of [false, true]) for (const long of [false, true]) for (const letter of [1, 1.25]) {
    const texts = T.slice(0, n).map(t => long ? t + '，他说他什么都没有看见，也没有听见' : t), bottom = W * 2.1 - 40, low = multi ? bottom - 4 - 52 - 24 : bottom + 30, x = ring(texts, W, 112, low, multi, edge, letter), o = ring(texts, W, 112, low, multi, 0, letter);
    for (let t = 0; t < 6.28; t += .2) for (let i = 0; i < n; i++) side = min(side, W / 2 - abs(x.hold(PI / 2 + 2 * PI / n * (i + .5) + t, x.r)) - x.r);
    if (n > 1) near = min(near, x.gap(x.r, PI / 2 + PI / n)); word = max(word, x.out); keep = min(keep, ...x.L.map((b, i) => b.z / o.L[i].z)); for (let i = 0; i < n; i++) was = min(was, W / 2 - abs(cos(PI / 2 + 2 * PI / n * (i + .5)) * o.reach) - o.r);
  }
  assert(side > 5.99); assert(near > 2, '圆间 ' + near); assert(word <= 1, '字出圆 ' + word); assert(keep >= .8, '字缩了 ' + keep);
  return `离边 ${side.toFixed(1)}（原来 ${was.toFixed(1)}），圆间 ${near.toFixed(1)}，字最多出圆 ${word.toFixed(1)}，字号最少剩 ${keep.toFixed(2)}`;
});

/* ---- 做完一站回故事停在哪：StoryPageBack.offset ---- */
test('回故事：新的一段在屏里；最后一站骰子在眼前，又不滑到底', () => {
  const B = src('StoryRunLogic/Sources/SRStory/Page/StoryPageBack.swift'), nearly = num(B, 'nearly'), P = src('StoryRunLogic/Sources/SRStory/Page/StoryPageLayout.swift'), back = num(P, 'backTop'), line0 = 40;
  for (const [W, H, safe] of [[320, 568, 20], [375, 667, 20], [390, 844, 47], [430, 932, 59]]) for (const type of [1, 3.12]) for (const dock of [0, 150]) {
    const hud = max(46 + 5 + 12 * min(1.4, type), 0), fs0 = safe + 6 + 47 + hud + 3, line = fs0 + 34, fe = dock ? dock + 3 : 0, fb = dock ? fe + 34 : 80, tail = H * 720 / 844, nb = H * 392 / 844;
    for (const mh of [40, 500]) for (const h of [80, 300, 2000]) { const mark = 3000, top = mark + mh, y = max(mark - back, min(top + h - (H - fb), top - line)); assert(y >= mark - back); assert(top - y >= line - .01, `${W} ${type} ${dock} ${mh} ${h} 开头被顶栏盖住`); if (h <= H - fb - line) assert(top + h - y <= H - fb + .01); else assert(top - y < H - fb); }
    for (const st of [100, 1500]) { const mark = 2000, die = mark + 40 + st + tail - nb - 64, end = die + 64 + nb - H, from = H - line0, y = max(mark - back, die - (from - (from - (die - end)) * nearly)); assert(y < end - 3); assert(die + 64 - y < H - fe); assert(die - y > line - 34 + 34 - .01, `${W} ${type} 骰子被顶栏盖住`); }
  }
});
console.log(`一共 ${passed} 条，都过`);
