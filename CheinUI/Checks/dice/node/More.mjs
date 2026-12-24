// 真机 77 到 87 那十一条里纯算的几条：从 Swift 源码里把函数取出来跑，四种宽都算。
// 用法：node CheinUI/Checks/dice/node/More.mjs
// 它验的是源码里的数和算式，不等于 Swift 编译通过。
import fs from 'node:fs'; import assert from 'node:assert/strict'; import {fileURLToPath} from 'node:url'; import {load, lend, block, close} from './swift.mjs';
const L22 = f => fs.readFileSync(fileURLToPath(new URL('../../../Sources/L22StoryRun/' + f, import.meta.url)), 'utf8'), LOGIC = 'StoryRunLogic/Sources/', WIDE = [[320, 568], [375, 667], [390, 844], [430, 932]];
const env = lend(), clamp = (v, a, b) => Math.min(b, Math.max(a, v)); env.hypot = Math.hypot; env.sin = Math.sin;
/** 取一个函数的函数体，换几处 swift.mjs 不认的写法，参数名照给的来 */
function take(src, name, args, swaps = [], scope = env) {
  const i = src.search(new RegExp(`func ${name}\\(`)); assert.ok(i >= 0, name); const a = src.indexOf('{', close(src, src.indexOf('(', i))); let b = src.slice(a + 1, close(src, a));
  for (const [from, to] of swaps) { assert.ok(b.includes(from), `${name} 里没有「${from}」`); b = b.replaceAll(from, to); }
  return new Function('$env', `with ($env) { return function (${args}) { with (this) { ${block(b, true)} } } }`)(scope);
}

/* 1 抓的范围：整段跳 */
{ const src = L22('Dice/Die/Logic/SRDieHand.swift'), reach = +src.match(/static let reach = ([\d.]+)/)[1], line = src.slice(src.indexOf('跳着的时候从原处')), scope = Object.assign(Object.create(env), {SRDieMath: {clamp}, hypot: Math.hypot, max: Math.max});
  const near = (x, y, o) => Math.hypot(x - o.die[0], y - o.die[1]) < Math.max(reach, o.die[2]);
  const hit = take(line, 'touches', 'x, y, die, foot', [['max(die.radius, foot.radius)', '40'], ['x: x, y: y, die: (', 'x, y, ('], ['return touches(', 'return near(']], Object.assign(scope, {near: (x, y, d) => near(x, y, {die: d})}));
  for (const [w, h] of WIDE) { const f = 603 * Math.max(.72, h / 844), at = r => 200 + (h - 350) * r, hz = at(.1), d = 9.6 * f / (at(.93) - hz), k = f / d, foot = {x: w / 2, y: at(.93) - .7 * k, radius: 40}; let most = 0;
    for (let up = 0; up <= 9; up += .5) { const die = {...foot, y: foot.y - up * k}; most = Math.max(most, up * k); for (let i = 0; i <= 10; i++) assert.ok(hit.call({}, foot.x, foot.y + (die.y - foot.y) * i / 10, die, foot), `${w} ${up}`); assert.ok(!hit.call({}, foot.x + reach + 4, foot.y, die, foot)); assert.ok(!hit.call({}, foot.x, die.y - reach - 4, die, foot)); }
    assert.ok(most > reach, `${w} 跳 ${most.toFixed(0)}`); console.log(`1 宽 ${w}：最高跳 ${most.toFixed(0)}，从原处到半空都抓得到`); } }

/* 2 竹简：点一下、停两秒 */
{ const src = L22(LOGIC + 'SRQuestions/Choice/Bamboo/ChoiceBambooStack.swift'), still = L22(LOGIC + 'SRQuestions/Shared/QuestionStill.swift'), num = k => +still.match(new RegExp(`static let ${k} = ([\\d.]+)`))[1];
  const side = [['hintSide.0', 'hintSide[0]'], ['hintSide.1', 'hintSide[1]']], scope = Object.assign(Object.create(env), {QZStill: {demos: num('demos'), puzzled: num('puzzled')}, Self: {idleSeconds: 5}, PI: Math.PI, sin: Math.sin, $: {free: 'free', intro: 'intro'}});
  const F = {down: take(src, 'down', 'id, y', [['fingers[id] = Finger(start: y, upper: nil)', 'touch(id, y)']], scope), startHint: take(src, 'startHint', 'o', [['time + delay', 'time + o.after'], ['hintBoth = both', 'hintBoth = o.both'], ['hintSide = side', 'hintSide = o.side ?? BOTH']], Object.assign(scope, {BOTH: [true, true]})), stopHint: take(src, 'stopHint', '', [], scope),
    lean: take(src, 'lean', 'o', [['slats.firstIndex { y < $0.top + $0.height } ?? slats.count - 1', 'o.i']], scope), stepHint: take(src, 'stepHint', 'dt', [...side, ['tapped = nil; demos += 1; startHint(', 'demos += 1; last('], ['else if let tap = tapped,', 'else if tapped != nil,'], ['tap.', 'tapped.'], ['fingers.isEmpty', 'fingers.count == 0'], ['Self.idleSeconds', '5.0']], scope)};
  const rig = isDice => { const s = {time: 0, stage: 'free', fingers: [], slats: [{}, {}, {}], above: {nudge: 0}, below: {nudge: 0}, hintAt: null, hintBoth: true, hintSide: [true, true], idle: 0, demos: 1, isTouched: false, tapped: null, isDice, reduced: false, get canTouch() { return true; }, finishIntro() {}, touch() { this.fingers.push(1); }, last(o) { this.startHint(o); this.tapped = null; }}; for (const k in F) s[k] = (...a) => F[k].apply(s, a); s.slats.forEach(q => q.isBroken = false); return s; };
  const tap = (s, i) => { s.down(1, 0); s.fingers.length = 0; s.lean({i}); }, run = (s, sec) => { let top = 0, low = 0; for (let k = 0; k < sec * 60; k++) { s.time += 1 / 60; s.stepHint(1 / 60); top = Math.max(top, s.above.nudge); low = Math.max(low, s.below.nudge); } return [top, low]; };
  let s = rig(true); tap(s, 0); run(s, .6); assert.deepEqual(run(s, 1.3), [0, 0], '不到两秒不演'); const [t, l] = run(s, .8); assert.ok(l > .2 && t === 0, '压的是别的'); assert.equal(s.demos, 2);
  tap(s, 1); run(s, .6); assert.deepEqual(run(s, 10), [0, 0], '最多两次');
  s = rig(true); tap(s, 0); run(s, 2.2); assert.ok(s.below.nudge > 0); s.down(1, 0); assert.equal(s.below.nudge, 0, '手一碰就收');
  s = rig(false); tap(s, 0); run(s, .6); assert.deepEqual(run(s, 10), [0, 0], '没开掷骰照旧'); console.log('2 竹简：点一下、两秒没动示范一次，最多两次，手一碰就收；没开掷骰不多演'); }

/* 2 句号：点一下、停两秒。play 原样跑，弹簧不管 */
{ const src = L22(LOGIC + 'SRQuestions/Choice/Dot/ChoiceDotRing.swift'), Self = {demoEvery: 5.2, demoAfter: 3.4, spring() {}, demo: o => { const u = o.idle % 5.2; return u > 3.4 ? (u - 3.4) / 1.8 : null; }};
  assert.ok(src.includes('demoEvery = 5.2, demoAfter = 3.4')); assert.ok(src.includes('tapped = isDice && !cancelled && abs(h.wound - h.begin) < 0.06 ? h.index : nil'));
  const play = take(src, 'play', 'dt', [['if let h = hold {', 'if hold != nil {'], ['h.goal', 'hold.goal'], ['&turn, &turnV', 'turn, turnV'], ['demo.map { sin(min(1, $0 * 1.1) * .pi) * 0.42 }', '(demo)'], ['(tapped ?? alive.first).map { need($0) < 0 ? -1.0 : 1.0 }', '(tapped)']], Object.assign(Object.create(env), {Self, QZStill: {demos: 2, puzzled: 2, damping: k => 1.9 * Math.sqrt(k)}, exp: Math.exp}));
  const go = (tapped, touched) => ({hold: null, idle: 0, demo: null, reduced: false, alive: [0, 1, 2], isTouched: touched, tapped, shows: 0, turn: 0, turnV: 0, pace: 1, constructor: Self}), run = (s, sec) => { let on = 0, at = 0; for (let k = 0; k < sec * 60; k++) { const was = s.demo; play.call(s, 1 / 60); if (s.demo != null && was == null) { on++; at = s.idle; } } return [on, at]; };
  let s = go(1, true); let [n, at] = run(s, 10); assert.equal(n, 1); assert.ok(Math.abs(at - 2) < .05, String(at)); s.tapped = 1; s.idle = 0; assert.equal(run(s, 10)[0], 1); s.tapped = 1; s.idle = 0; assert.equal(run(s, 20)[0], 0, '最多两次');
  s = go(null, false); assert.equal(run(s, 20)[0], 2, '没碰过照旧两次'); s = go(null, true); assert.equal(run(s, 20)[0], 0, '碰过、没点着：不演'); console.log('2 句号：同一条规则，没碰过的两次不变'); }

/* 4 灯牌左右 */
{ const src = L22(LOGIC + 'SRQuestions/Spell/SpellLayout.swift'), reach = +src.match(/static let reach = ([\d.]+)/)[1], row = src.match(/wide = \(min\(168, isLamp \? \((.*?)\) \/ Double\(co\) : \((.*?)\) \/ Double\(co\)\)\)/); assert.ok(row, '灯牌那一行');
  for (const [W] of WIDE) for (let n = 1; n <= 10; n++) { const co = n <= 5 ? n : Math.ceil(n / 2), lamp = Math.floor(Math.min(168, new Function('W', 'S', 'return ' + row[1].replace('Self.reach', 'S'))(W, reach) / co)), bw = co * lamp + 36, bx = Math.round((W - bw) / 2), first = bx + 18, last = first + co * lamp;
    assert.ok(first >= 43.5 && W - last >= 43.5 && bx > 24 && lamp >= 40, `${W} ${n} 字：左 ${first} 右 ${W - last} 格 ${lamp}`); }
  assert.ok(src.includes('isLamp = context.isDice && context.look == .cyber')); console.log(`4 灯牌：宽 320 到 430、1 到 10 个字，第一个字离左边不少于 ${reach}，一格不小于 40`); }

/* 5 章封面：二十种配色 */
{ const rows = [...L22(LOGIC + 'SRSkins/SkinRows.swift').matchAll(/case \(\.(\w+), \.(\w+)\): Row\(\s*ground: 0x(\w+), ink: 0x(\w+), dim: 0x\w+, mute: 0x(\w+)/g)]; assert.equal(rows.length, 20);
  const veil = L22(LOGIC + 'SRStory/Front/StoryGateVeil.swift'), want = +veil.match(/static let contrast = ([\d.]+)/)[1], step = +veil.match(/step = ([\d.]+)/)[1]; assert.equal(want, 4.5);
  const hex = h => [0, 2, 4].map(i => parseInt(h.slice(i, i + 2), 16) / 255), f = v => v <= .04 ? v / 12.92 : ((v + .055) / 1.055) ** 2.4, lum = c => .2126 * f(c[0]) + .7152 * f(c[1]) + .0722 * f(c[2]), mix = (a, b, t) => a.map((v, i) => v + (b[i] - v) * t);
  const see = (w, dot, c, a) => { const u = mix(dot, c, a), s = mix(u, w.c, w.a), x = lum(s), y = lum(u); return (Math.max(x, y) + .05) / (Math.min(x, y) + .05); }; let low = 9;
  for (const [, look, pal, g, ink, mute] of rows) { const words = look === 'survival' ? [{c: [1, 1, 1], a: 1}, {c: [1, 1, 1], a: .8}] : [{c: hex(ink), a: 1}, {c: hex(mute), a: 1}], c = look === 'survival' ? [0, 0, 0] : hex(g), dot = lum(words[0].c) > .4 ? [1, 1, 1] : [0, 0, 0]; let a = 0;
    while (a < 1 && words.some(w => see(w, dot, c, a) < want)) a += step; a = Math.round(a * 100) / 100; assert.ok(a < 1, look + pal); for (const w of words) for (const d of [[0, 0, 0], [.5, .5, .5], [1, 1, 1], hex(g)]) { const v = see(w, d, c, a); assert.ok(v >= want, `${look} ${pal} ${v}`); low = Math.min(low, v); } }
  console.log('5 章封面：二十种配色、最不利的底，最低', low.toFixed(2)); }

/* 6 配图：停住以后不留半开 */
{ const src = L22(LOGIC + 'SRStory/Text/StoryImageReveal.swift'), line = src.match(/unit\(\(([\d.]+) - top \/ viewport\) \/ ([\d.]+)\)/), rule = src.match(/func finishes\(held: Double\) -> Bool \{ (.*?) \}/)[1]; assert.equal(rule, 'onScreen && held > 0 && held < 1');
  const p = (top, v) => clamp((line[1] - top / v) / line[2], 0, 1); let stuck = 0;
  for (const [w, v] of WIDE) { const h = w * 3 / 4; for (let top = -h; top <= v; top += 3) { const held = p(top, v), on = top < v && top + h > 0, now = on && held > 0 && held < 1 ? 1 : held; if (held > 0 && held < 1 && top + h <= v) stuck++; assert.ok(now === 0 || now === 1); if (top >= 0 && top + h <= v && top < v * .84) assert.equal(now, 1); } }
  console.log(`6 配图：以前整张都在屏里、却停在半开的位置有 ${stuck} 处，现在都翻满`); }
