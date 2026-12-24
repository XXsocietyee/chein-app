// 宠物的话怎么进框的 node 版：和 Dice/Shared/Logic/SRWrap.swift、Pet/Body/Logic/SRPetTalk.swift、SRPetPlace.bubble、ShellPetBubble 一段对一段。
// 它验的是规则，不等于 Swift 测试通过。字宽这里按表估（汉字一个字宽），App 里换成系统字体真的量。
// 用法：node CheinUI/Checks/dice/node/PetSay.mjs
import fs from 'node:fs'; import assert from 'node:assert/strict'; import {fileURLToPath} from 'node:url';
const src = n => fs.readFileSync(fileURLToPath(new URL('../../../Sources/L22StoryRun/' + n, import.meta.url)), 'utf8');
const S = t => new Set(t), sum = a => a.reduce((x, y) => x + y, 0);
let passed = 0; const test = (name, run) => { const note = run(); passed++; console.log('过 ' + name + (note ? '：' + note : '')); };

/* ---- SRWrap ---- */
const stop = S('，。！？、；：…—～」』”’）》,.!?;:)]%'), open = S('「『“‘（《(['), closers = S('」』”’）》)'), ends = S('。！？…!?'), pauses = S('，、；：,;:—'), tails = S('的了吗呢吧啊呀着过们得地么'), counts = S('一二三四五六七八九十百千两半几第'), thin = S(" ilj.,;:!'|"), fat = S('mwMW@');
const wide = c => { const a = c.codePointAt(0); return a < 0x20 || a >= 0x7F ? 1 : thin.has(c) ? .3 : fat.has(c) ? .9 : c === '1' ? .5 : .58; };
const width = t => sum([...t].map(wide)), latin = (c, more) => /^[0-9A-Za-z]$/.test(c) || more.includes(c), trimEnd = t => t.replace(/ +$/, '');
const closes = (t, set) => { const s = [...trimEnd(t)]; while (s.length) { const c = s.at(-1); if (set.has(c)) return true; if (!closers.has(c)) return false; s.pop(); } return false; };
const units = (p, per, w) => { const u = []; let glue = false; for (const c of p) { const z = u.at(-1), e = z && [...z].at(-1); if (z && (glue || stop.has(c) || c === ' ' || latin(c, "'%.:-") && latin(e, "'.:-") && w(z) + 1 <= per)) u[u.length - 1] += c; else u.push(c); glue = open.has(c); } return u; };
function row(p, per, w) {
  if (w(trimEnd(p)) <= per + .01) return [p];
  const u = units(p, per, w), n = u.length, all = w(p), text = (i, j) => trimEnd(u.slice(i, j).join('')), lone = (i, j) => [...u.slice(i, j).join('')].filter(c => c !== ' ' && !stop.has(c) && !open.has(c)).length < 2;
  const cut = t => closes(t, ends) || closes(t, pauses);
  const price = j => { const s = u[j - 1]; if (j === n || closes(s, ends)) return 0; if (closes(s, pauses)) return .12; let c = .5; if (tails.has([...u[j]][0])) c += .3; if (counts.has([...trimEnd(s)].at(-1))) c += .3; if (cut(u[j]) || j > 1 && cut(u[j - 2])) c += .6; return c; };
  if (n <= 1) return [p];
  for (const strict of [true, false]) for (let K = 2; K <= n; K++) {
    const mean = all / K, cost = Array.from({length: K + 1}, () => Array(n + 1).fill(1e9)), from = Array.from({length: K + 1}, () => Array(n + 1).fill(0)); cost[0][0] = 0;
    for (let k = 1; k <= K; k++) for (let j = k; j <= n; j++) for (let i = j - 1; i >= k - 1; i--) { const l = w(text(i, j)); if (l > per + .01 && j - i > 1) break; if (cost[k - 1][i] >= 1e9 || strict && lone(i, j)) continue; const off = (l - mean) / per, c = cost[k - 1][i] + off * off + price(j); if (c < cost[k][j]) { cost[k][j] = c; from[k][j] = i; } }
    if (cost[K][n] >= 1e9) continue;
    const out = []; for (let k = K, j = n; k > 0; k--) { const i = from[k][j]; out.unshift(text(i, j)); j = i; } return out;
  }
  return [p];
}
const lines = (t, per, w = width) => t.split('\n').flatMap(p => row(p, Math.max(2, per), w));

/* ---- SRPetTalk ---- */
const ROWS = 4, SMALL = 13, MARGIN = 14, tEnds = S('。！？…!?；;'), tPauses = S('，、：,:—');
const letterOf = (size, grown) => Math.max(SMALL, size * grown), widestOf = (screen, side) => screen - MARGIN * 2 - side * 2;
function clauses(t) {
  const all = [...t], out = []; let now = '';
  all.forEach((c, i) => { now += c; if (i + 1 >= all.length) return; const next = all[i + 1], before = [...now].at(-2), mark = x => tEnds.has(x) || tPauses.has(x) || closers.has(x);
    if (!(tEnds.has(c) || tPauses.has(c) || closers.has(c) && tEnds.has(before))) return; if (mark(next) || c < '\x7f' && next < '\x7f' && next !== ' ') return; out.push(now); now = ''; });
  if (now) out.push(now); return out;
}
function chunks(t, ls, rows) { const left = [...t], out = []; for (let i = 0; i < ls.length; i += rows) { let need = [...ls.slice(i, i + rows).join('')].filter(c => /\S/.test(c)).length, now = ''; while (left.length && (need > 0 || /\s/.test(left[0]))) { const c = left.shift(); now += c; if (/\S/.test(c)) need--; } out.push(now); } return out; }
function join(bits, fits) {
  const n = bits.length, all = Math.max(1, [...bits.join('')].length), text = (i, j) => bits.slice(i, j).join('').trim(); if (n < 2) return bits;
  const can = Array.from({length: n}, () => Array(n + 1).fill(false)); for (let i = 0; i < n; i++) for (let j = i + 1; j <= n; j++) { can[i][j] = j === i + 1 || fits(text(i, j)); if (!can[i][j]) break; }
  for (let K = 1; K <= n; K++) {
    const cost = Array.from({length: K + 1}, () => Array(n + 1).fill(1e9)), from = Array.from({length: K + 1}, () => Array(n + 1).fill(0)); cost[0][0] = 0;
    for (let k = 1; k <= K; k++) for (let j = k; j <= n; j++) for (let i = k - 1; i < j; i++) if (can[i][j] && cost[k - 1][i] < 1e9) { const s = [...text(i, j)], off = s.length / all - 1 / K, last = s.filter(c => !closers.has(c)).at(-1), c = cost[k - 1][i] + off * off + (j === n || tEnds.has(last) ? 0 : .1); if (c < cost[k][j]) { cost[k][j] = c; from[k][j] = i; } }
    if (cost[K][n] >= 1e9) continue; const out = []; for (let k = K, j = n; k > 0; k--) { const i = from[k][j]; out.unshift(text(i, j)); j = i; } return out;
  }
  return bits;
}
function parts(t, {letter, most, widest, comfy = 13, rows = ROWS, w = width}) {
  const limit = Math.max(letter * 2, widest), usual = Math.min(limit, Math.max(letter * 2, most));
  const fold = x => { for (const s of [Math.min(usual, comfy * letter), usual, limit]) { const l = lines(x, s / letter, w); if (l.length <= rows) return l; } return null; };
  const one = fold(t); if (one) return [one];
  const bits = clauses(t).flatMap(b => fold(b) ? [b] : chunks(b, lines(b, limit / letter, w), rows));
  return join(bits, x => !!fold(x)).map(x => fold(x) ?? lines(x, limit / letter, w));
}
const flow = (ws, room, gap) => { const out = []; let used = 0; ws.forEach((x, i) => { if (out.length && used + gap + x <= room + .01) { out.at(-1).push(i); used += gap + x; } else { out.push([i]); used = x; } }); return out; };
const chipLetter = g => Math.min(21, Math.max(SMALL, 15 * g));
function chips(ws, room, slot) { const long = (a, b) => sum(ws.slice(a, b)) + 8 * Math.max(0, b - a - 1), n = ws.length, seq = (a, b) => Array.from({length: b - a}, (_, i) => a + i); if (long(0, n) <= slot) return {above: [], inside: seq(0, n)};
  for (let k = 1; k < n; k++) if (long(k, n) <= slot) return long(0, k) <= room ? {above: [seq(0, k)], inside: seq(k, n)} : {above: flow(ws, room, 8), inside: []}; return {above: flow(ws, room, 8), inside: []}; }
const lowBottom = (h, floor) => h <= floor - 52 - 7 - 2 ? 7 : floor + 28;
function lead(ls, W, type) { const whole = Math.min(type, 42, W / Math.max(1, ...ls.map(l => [...l].length)) * .98); if (whole >= 24) return {lines: ls, size: whole}; for (let s = 24; s >= SMALL; s -= .5) { const f = ls.flatMap(l => lines(l, W / s * .98)); if (f.length <= ROWS && f.length * s * 1.24 <= 42 * 1.24 * 2 + .5) return {lines: f, size: s}; } return {lines: ls, size: whole}; }
const say = (W, H) => { const narrow = W < 350, low = H < 620, side = narrow || low ? 14 : 18, most = Math.min(270, W - 28) - side * 2; return low ? {letter: 13, line: 18, above: 6, side, most, top: 98} : narrow ? {letter: 14, line: 21, above: 9, side, most, top: 112} : {letter: 16, line: 24, above: 13, side, most, top: 112}; };
const place = (head, w, h, W, top, shift = 18, gap = 12) => ({x: Math.min(Math.max(head.x + shift, w / 2 + 14), Math.max(w / 2 + 14, W - w / 2 - 14)), y: Math.max(top + h / 2, head.y - gap - h / 2)});

/* ---- 五只的全部台词，直接从 Swift 源码里读 ---- */
const pets = {peng: '阿蓬', douya: '豆芽', gudu: '咕嘟', mashu: '麻薯', mian: '绵绵'}, quoted = t => [...t.matchAll(/"((?:[^"\\]|\\.)*)"/g)].map(m => m[1]).filter(t => /[\u4e00-\u9fff]/.test(t));
const between = (t, a, b) => { const i = t.indexOf(a); assert.ok(i >= 0, a); const j = t.indexOf(b, i); return t.slice(i, j < 0 ? undefined : j); };
const code = t => t.replace(/^\s*\/\/\/?.*$/gm, '').replace(/\s\/\/ .*$/gm, '');
const words = src('Pet/Body/Logic/SRPetWords.swift'), own = {};
for (const m of code(words).matchAll(/"([^"]+)": \[((?:\.\w+: "[^"]+",? ?)+)\]/g)) own[m[1]] = Object.fromEntries([...m[2].matchAll(/\.(\w+): "([^"]+)"/g)].map(x => [x[1], x[2]]));
assert.equal(Object.keys(own).length, 6);
const Q = 'StoryRunLogic/Sources/SRQuestions/', cueLines = ['Spell/SpellDesk', 'Sorting/SortingMaterial', 'Match/MatchDesk', 'Image/ImageScene', 'Choice/Dot/ChoiceDotPaint', 'Choice/Bamboo/ChoiceBambooPaint', 'Order/OrderMaterial'].map(f => ({f, all: quoted(between(src(Q + f + '.swift'), 'QZPetCue(right:', 'waitRight'))}));
for (const c of cueLines) assert.ok(c.all.length >= 6, c.f);
const allCue = [...cueLines.flatMap(c => c.all), '我闻到一条线索', 'HP 只剩 1 了，慢慢来。'];
const mode = between(code(src('Pet/Mode/Logic/SRPetModeLines.swift')), 'static func lines', 'static func near(object: String, pet'), fillIn = t => t.replace('{object}', '老式留声机').replace('{verb}', '把它修好').replace('{m}', '1280');
const heal = code(src('Heal/SRHealView.swift')), long40 = '我刚才在抽屉最里面看见一张旧车票，上面的字都快磨没了，你帮我认认，是不是那天的？';
assert.equal([...long40].length, 40);
const author = ['掷到 11，我给你看样东西。', '砸到我了！要不要看看写的什么？', '这回，我可不让你。', '给阿蓬的，拿着。', '我替人看门的。', '记不清了。', '里面好像有人。', long40, '柜台后面那个人说「失物都在这儿了」，可我数来数去，总觉得还差一件，你再看看？'];
const base = [...quoted(mode).filter(t => t.length > 1).map(fillIn), ...quoted(code(between(src('Pet/Body/Logic/SRPetTouch.swift'), 'struct SRPetTouchTalk', 'mutating func line'))), ...quoted(code(between(src('Pet/Body/Logic/SRPetVisit.swift'), 'struct Words', 'private enum Scene'))),
  ...quoted(code(src('Dice/Duel/Logic/SRDuelLines.swift')).split('落定以后')[0]).filter(t => !t.includes('掷出') && !t.includes('HP \\(')).map(t => t.replace(/\\\(\w+\)/g, '12').replace('\\n', '\n')), ...quoted(between(heal, 'static func line(', 'private func handle')), '按住屏幕，来回晃！', '没送到。点一下，再试一次。',
  ...quoted(between(src('Pet/Play/Logic/SRPetPlayAsk.swift'), 'enum SRPetPlayWay', 'struct SRPetPlayReply')), ...allCue, ...author];
const spoken = pet => [...new Set(base)].map(t => (own[t]?.[pet] ?? t).replaceAll('{pet}', pets[pet]));
const looks = ['paper', 'survival', 'cyber', 'stardust'], screens = [360, 390, 407, 430], tall = {360: 780, 390: 844, 407: 880, 430: 932}, types = {标准: {callout: 1, sub: 1}, 最大: {callout: 51 / 16, sub: 49 / 15}};
const measures = {整字: width, '宽 4%': t => width(t) * 1.04};   // 真的字体会差一点，放宽 4% 再查一遍

const same = (ps, t) => assert.equal(ps.flat().join('').replace(/\s/g, ''), t.replace(/\s/g, ''), '字不改');
let boxes = 0, split = 0;
function each(run) { for (const pet of Object.keys(pets)) for (const look of looks) for (const W of screens) for (const [type, g] of Object.entries(types)) for (const [ruler, w] of Object.entries(measures)) for (const t of spoken(pet)) run({pet, look, W, H: tall[W], type, g, w, t, tag: [pet, look, W, type, ruler, t].join(' ')}); }
const cache = new Map(), partsOf = (t, o, key) => { const k = key + '|' + t; if (!cache.has(k)) cache.set(k, parts(t, o)); return cache.get(k); };
function check(ps, t, {letter, line, side, above, w, widest, tag}) {
  same(ps, t); assert.ok(letter >= SMALL, tag); if (ps.length > 1) split++;
  return ps.map(ls => { boxes++; assert.ok(ls.length <= ROWS, tag + ' 行数 ' + ls.length); assert.ok(!ls.join('').includes('…') || t.includes('…'), tag); const wide = Math.max(...ls.map(w)) * letter; assert.ok(wide <= widest + .02 * letter, tag + ` 字宽 ${wide} > ${widest}`); return {w: wide + side * 2, h: ls.length * line + above * 2}; });
}

test('头顶的气泡（掷骰、分点、宠物模式、小游戏）', () => { boxes = split = 0; each(({W, H, g, w, t, tag, type}) => {
  const s = say(W, H), letter = letterOf(s.letter, g.callout), widest = widestOf(W, s.side), ps = partsOf(t, {letter, most: Math.min(widest, s.most * Math.max(1, g.callout)), widest: widest - 1, w}, ['top', W, type, w === width].join());
  for (const b of check(ps, t, {...s, letter, line: s.line * Math.max(1, g.callout), w, widest, tag})) for (const x of [0, W * .29, W / 2, W]) for (const y of [150, 300, 460]) { const at = place({x, y}, b.w, b.h, W, 118, 0, 10); assert.ok(at.x - b.w / 2 >= 13.9 && at.x + b.w / 2 <= W - 13.9, tag); assert.ok(at.y - b.h / 2 >= 117.9, tag); assert.ok(at.y + b.h / 2 <= H - 34 - 14 - 64 - 104, tag + ' 碰到底下的按钮'); }
}); return `${boxes} 个框，拆句 ${split} 次`; });
test('故事角落', () => { boxes = split = 0; each(({W, H, g, w, t, tag, type}) => {
  const s = {...say(390, 844), most: 164}, letter = letterOf(16, g.callout), widest = W - 20 - 14 - 36, ps = partsOf(t, {letter, most: Math.min(widest, 164 * Math.max(1, g.callout)), widest: widest - 1, w}, ['corner', W, type, w === width].join());
  for (const b of check(ps, t, {...s, letter, line: 24 * Math.max(1, g.callout), w, widest, tag})) { assert.ok(W - 20 - b.w >= 13.9, tag); assert.ok(H - 34 - 128 - b.h >= 47, tag); }
}); return `${boxes} 个框，拆句 ${split} 次`; });
test('站在「继续」右边那句（SRPetVisitView）', () => { boxes = split = 0; let strip = 0; each(({W, H, g, w, t, tag, type}) => {
  const letter = letterOf(15, g.sub), widest = W - 26 - 14 - 26, ps = partsOf(t, {letter, most: widest, widest: widest - 1, comfy: Infinity, w}, ['low', W, type, w === width].join());
  for (const b of check(ps, t, {letter, line: letter * 1.2, side: 13, above: 6, w, widest, tag})) { const low = lowBottom(b.h, 96); if (low === 7) { strip++; assert.ok(low + b.h <= 96 - 52, tag + ' 碰到「继续」'); } else assert.ok(low >= 96, tag); assert.ok(W - 26 - b.w >= 13.9 && H - low - b.h >= 47, tag); }
}); assert.ok(strip > 0); return `${boxes} 个框，拆句 ${split} 次`; });
test('聊天框', () => { boxes = split = 0; each(({W, g, w, t, tag, type}) => {
  const letter = letterOf(16, g.callout), rows = Math.min(ROWS, Math.max(1, Math.floor(210 / (letter * 1.3)))), widest = W - 60, ps = partsOf(t, {letter, most: Math.min(widest, 242 * Math.max(1, g.callout)), widest: widest - 1, comfy: Infinity, rows, w}, ['chat', W, type, w === width].join());
  for (const b of check(ps, t, {letter, line: letter * 1.3, side: 14, above: 9, w, widest, tag})) { assert.ok(b.w <= W - 32 + .5, tag); assert.ok(b.h <= 228, tag + ' 比聊天框高'); }
}); return `${boxes} 个框，拆句 ${split} 次`; });
test('题里贴着屏幕底的那条（QZPetSay）', () => { boxes = split = 0;
  const kinds = W => ({选字: {spot: {right: 8, bottom: 300, scale: .44}, right: 106, width: 210, size: 15, px: 15, py: 11, grow: 1 / .44, leading: 1.4}, 排序: {spot: {right: W + 32 - 118, bottom: 0, scale: .9}, left: 6, right: 92, width: 149, size: 15, px: 15, py: 11, grow: 1, leading: 1.4}, 连线: {spot: {right: 4, bottom: 0, scale: .9}, right: 92, size: 15, px: 14, py: 8, grow: 1, leading: 1.4}, 连线挤: {spot: {right: 4, bottom: 0, scale: .54}, right: 98, size: 23, px: 20, py: 8, grow: 1, leading: 1.2},
    分类: {spot: {right: 4, bottom: 0, scale: .9}, right: 92, width: 236, size: 15, px: 15, py: 11, grow: 1, leading: 1.4}, 句号: {spot: {right: -22, bottom: -6, scale: .9}, right: 72, width: 86, size: 14, px: 8, py: 6, grow: 1, leading: 1.35}, 竹简: {spot: {right: 4, bottom: -6, scale: .9}, right: 92, width: 190, size: 15, px: 14, py: 7, grow: 1, leading: 1.4}, 选图: {spot: {right: 8, bottom: 0, scale: .72}, right: 106, size: 19, px: 14, py: 6, grow: 1, leading: 1.4},
    答对: {spot: {right: 4, bottom: 90, scale: .92}, right: 92, width: 190, size: 15, px: 15, py: 11, grow: 1, leading: 1.4}, 答对挤: {spot: {right: 4, bottom: 40, scale: .5}, right: 22 / .5 - 26, width: Math.min(327, W - 63), size: 15, px: 13, py: 6, grow: 2, leading: 1.4}});
  for (const W of screens) for (const [kind, b] of Object.entries(kinds(W))) for (const [type, unit] of [['标准', 1], ['最大', 1.3]]) for (const [ruler, w] of Object.entries(measures)) for (const pet in pets) for (const t of new Set([...allCue, long40].map(t => t.replaceAll('{pet}', pets[pet])))) {
    const k = b.spot.scale * b.grow, scale = unit * Math.max(1, 13 / (b.size * unit * k)), letter = b.size * scale, edge = b.spot.right + 18 + 8 * b.spot.scale, free = b.left != null ? edge - b.left * b.spot.scale : W - edge - b.right * b.spot.scale, widest = (free - 14) / k - b.px * 2, most = b.width ? Math.min(widest, (b.width - b.px * 2) * Math.max(1, scale)) : widest, tag = [kind, W, type, ruler, t].join(' ');
    assert.ok(letter * k >= 12.999, tag); const ps = partsOf(t, {letter, most, widest: widest - 1, comfy: Infinity, w}, ['q', kind, W, type, ruler].join());
    for (const x of check(ps, t, {letter, line: letter * b.leading, side: b.px, above: b.py, w, widest, tag})) { assert.ok(x.w * k <= free - 13.9, tag); assert.ok(tall[W] - b.spot.bottom - x.h * k - 66 >= 47, tag); }
  }
  return `${boxes} 个框，拆句 ${split} 次`; });
test('四十个字的长句：标准字号一框放下；最大字号在标点处拆开', () => {
  const out = []; for (const W of screens) for (const [type, g] of Object.entries(types)) { const s = say(W, tall[W]), letter = letterOf(16, g.callout), widest = widestOf(W, s.side), ps = parts(long40, {letter, most: Math.min(widest, s.most * g.callout), widest: widest - 1}); same(ps, long40); if (type === '标准') assert.equal(ps.length, 1, W + ''); else { assert.ok(ps.length > 1); for (const p of ps.slice(0, -1)) assert.match(p.at(-1), /[，。！？、]$/, '拆在标点处'); } out.push(`${W} ${type} ${ps.map(p => p.length + ' 行').join('＋')}`); } return out.join('；'); });
test('快捷话：两行以内，不出屏，不缩，不横着滑', () => { const all = ['前面是什么？', '还有多远？', '转个圈', '你是谁？', '走累了'], seen = new Set();
  for (const look of looks) for (const W of screens) for (const g of Object.values(types)) for (const mask of [31, 30, 29, 28]) for (const cookie of [0, 62]) for (const part of [0, 74]) { const ws = all.filter((_, i) => mask >> i & 1).map(t => width(t) * chipLetter(g.sub) + 25), room = W - 32, r = chips(ws, room, room - 62 - cookie - part), rows = [...r.above, ...(r.inside.length ? [r.inside] : [])];
    assert.deepEqual(rows.flat(), ws.map((_, i) => i)); assert.ok(rows.length <= 2, `${W} ${mask} ${rows.length} 行`); for (const q of r.above) assert.ok(sum(q.map(i => ws[i])) + 8 * (q.length - 1) <= room + .01); assert.ok(!r.inside.length || sum(r.inside.map(i => ws[i])) + 8 * (r.inside.length - 1) <= room - 62 - cookie - part + .01); seen.add(rows.length); }
  return [...seen].sort().join('、') + ' 行都有'; });
test('开局大字：平常两行不变；作者写到四十个字也不小于 13、不比原来高', () => { for (const W of screens) for (const type of [34, 60]) { const a = ['跟我摇骰子', '决定你的点数'], r = lead(a, W - 48, type); assert.deepEqual(r.lines, a); assert.equal(r.size, Math.min(type, 42, (W - 48) / 6 * .98)); const b = lead([long40], W - 48, type); assert.ok(b.size >= SMALL && b.lines.length <= ROWS && b.lines.length * b.size * 1.24 <= 104.7); assert.equal(b.lines.join(''), long40); for (const l of b.lines) assert.ok(width(l) * b.size <= W - 48); } });
test('拆句：带着标点，字不改；没有标点的也放得下', () => { assert.deepEqual(clauses('他说「再来一次！」我说好，11:45 见。'), ['他说「再来一次！」', '我说好，', '11:45 见。']); const t = '长'.repeat(60), ps = parts(t, {letter: 51, most: 290, widest: 290}); same(ps, t); for (const p of ps) { assert.ok(p.length <= ROWS); for (const l of p) assert.ok(width(l) * 51 <= 290.6); } });
console.log(`${passed} 条全过；台词每只 ${spoken('peng').length} 句，五只 × 四套 × ${screens.join('、')} × 标准和最大`);
