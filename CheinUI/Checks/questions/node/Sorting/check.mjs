// 分类的考题：期望值直接跑原型 kinds/sorting/kind.js、pet.js、kit/core.js 得到，不手抄。
//   node check.mjs --proto <chengyin 的 proto/dice-run 检出目录>            核对
//   node check.mjs --proto <目录> --write                                    重新生成 cases.json 并写进 XCTest
// 证明的是：考题 = 原型；XCTest 里的考题 = cases.json；照 Swift 抄的一份 JS 排版 = 原型，且四个宽度放得下；源码里没有本地判对错。
// 不证明 Swift 能编译、能跑，那要另跑 XCTest。着色器另见 shader.mjs。
import fs from 'node:fs'; import path from 'node:path'; import vm from 'node:vm'; import { fileURLToPath } from 'node:url'; import { sorting } from '../AcceptLayout/layouts.mjs'; import { Board, Roll, HIGH, LOW, FASTEST, PULL } from './board.mjs';
const here = path.dirname(fileURLToPath(import.meta.url)), arg = n => { const i = process.argv.indexOf(n); return i < 0 ? null : process.argv[i + 1]; };
const root = arg('--proto'), write = process.argv.includes('--write'); if (!root) { console.error('缺 --proto'); process.exit(2); }
const read = f => fs.readFileSync(path.join(root, 'proto', f), 'utf8'), r3 = v => Math.round(v * 1e3) / 1e3 + 0;
const run = path.join(here, '../../../../Sources/L22StoryRun'), logic = path.join(run, 'StoryRunLogic/Sources/SRQuestions/Sorting'), ui = path.join(run, 'Questions/Sorting');
const xctest = path.join(run, 'StoryRunLogic/Tests/SRQuestionsTests/Sorting/SortingCases.swift'), file = path.join(here, 'cases.json');
let n = 0, bad = 0; const ok = (name, yes, more = '') => { n++; if (!yes) bad++; console.log((yes ? '过  ' : '错  ') + name + (more ? ' · ' + more : '')); };
const near = (a, b, e = 2e-3) => Math.abs(a - b) <= e;

// ---------- 跑原型 ----------
const measure = (t, s) => [...t].reduce((a, c) => a + (c.charCodeAt(0) < 128 ? .55 : 1) * s, 0);
const nothing = new Proxy(function () {}, { get: (t, k) => k === Symbol.toPrimitive ? () => 0 : nothing, apply: () => nothing, set: () => true });
const pen = { font: '', measureText(t) { return { width: measure(t, +this.font.match(/([\d.]+)px/)[1]) }; } }, doc = new Proxy({}, { get: (t, k) => k === 'createElement' ? () => ({ getContext: () => pen, setAttribute() {}, style: {} }) : nothing });
const win = { matchMedia: () => ({ matches: false }), document: doc, MessageChannel: class { constructor() { this.port1 = {}; this.port2 = {}; } }, performance: { now: () => 0 }, addEventListener() {}, playStop: null, Math, Float32Array, Uint8Array, Array, Object, parseInt, setTimeout() {} };
win.window = win; vm.createContext(win); vm.runInContext(read('kit/core.js'), win);
const kind = read('kinds/sorting/kind.js'), hook = 'JN.test.sorting = { G:'; if (kind.split(hook).length !== 2) throw new Error('kind.js 换了写法');
// 配色只问灯管色用，考题里不比它；沙箱里查 window.OVR 会卡住，换成常数
const ask = "window.OVR && OVR.pal || 'default'"; if (!kind.includes(ask)) throw new Error('kind.js 换了写法');
vm.runInContext(kind.replace(ask, "'default'").replace(hook, `JN._t = { layout: layout, colors: colors, room: room, sig: sig, pathOf: pathOf, strips: function (x, top) { var kept = {}; setup = function (x, L, H, oy) { return kept.g = { L: L, now: 0 }; }; tex = draw = paintText = function () {}; crop = function () { return {}; }; G = { top: top }; strips(x); return kept.g; } }; ` + hook), win);
const T = win.JN._t, U = win.JN.u; let pet; const G = {};
vm.runInNewContext(read('kinds/sorting/pet.js'), { JN: { test: { sorting: { G: () => G.v } } }, BUDDY: { set: (_, o) => { pet = o; } }, QUIZ: { DO: {} }, clamp: (v, a, b) => Math.max(a, Math.min(b, v)), Math });

const looks = ['stardust', 'paper', 'survival', 'cyber'], cases = {}, hex = h => U.hx(h).map(v => r3(v / 255));
cases.pet = { right: [...pet.ok], again: [...pet.ok2], wrong: [...pet.bad], waitRight: pet.wait.ok, waitWrong: pet.wait.bad };
cases.spots = [600, 760, 780.4, 806].map(bot => { G.v = { L: { bot } }; return { bottom: bot, want: pet.spot().bottom }; });
cases.room = r3(T.room({ no: '再看一眼。' }, 'x'));
cases.inks = [['paper', '#F4EFE2', '#2A2520'], ['paper', '#1E1B18', '#ECE6D6'], ['survival', '#101A28', '#EEF2F6'], ['survival', '#E8ECEF', '#202428'], ['cyber', '#05070B', '#F2F2F0'], ['cyber', '#EEF2F6', '#101418'], ['stardust', '#0A0A0A', '#F2F2F0']].map(([look, bg, ink]) => {
  const lt = U.lum(bg) > .5, c = T.colors({ mat: look, C: { bg, ink, lt, k: lt ? U.mx(ink, '#0c0a08', .55) : U.mx(ink, '#ffffff', .25), gold: lt ? '#B8842B' : '#EDBB5C' } });
  return { look, bg, ink, sheet: hex(c.cp), text: hex(c.ck), warm: look === 'cyber' ? null : hex(c.ca), wash: look === 'paper' ? hex(c.ct) : null, boost: look === 'paper' ? c.tb : null }; });
const line = '这一句写得很长很长，长到要在很窄的手机上折成好几行，也一个字都不能被切掉，更不能压到旁边去', many = (k, len) => Array.from({ length: k }, (_, i) => (i + 1) + line.slice(0, len - 1));
const wave = (a, b) => Array.from({ length: 61 }, (_, i) => r3(195 + a * Math.sin(i / b)));
const sets = [
  { bins: ['亲眼看见', '听人说的', '梦里的'], items: ['门口蹲着一对石狮', '夜里石狮会换位置', '左边那只缺了半个耳朵', '摸过耳朵的人会发财'], at: [0, 1, 2, 1], traces: [wave(90, 7), wave(-70, 11)] },
  { bins: ['甲', '乙', '丙', '丁'], items: many(6, 30), at: [0, 1, 2, 3, 0, 1], traces: [wave(90, 7), wave(3, 5), wave(-120, 9)] },
  { bins: ['甲', '乙', '丙'], items: ['一', '二'], at: [0, 2], traces: [wave(90, 7), wave(-40, 3)] },
];
cases.strips = sets.flatMap(s => ['paper', 'cyber'].map(look => { const g = T.strips({ mat: look, C: { face: 'x' }, data: { b: s.bins, o: s.items.map((t, i) => [t, s.at[i]]) }, sig: s.traces }, 168);
  return { look, ...s, top: 168, bottom: r3(g.L.bot), size: g.L.s, rows: g.L.rows.map(r => [r3(r.y0), r3(r.y1)]), lines: g.lines.map(l => [0, 17, 30, 60].map(i => [i, r3(l[i][0]), r3(l[i][1])])) }; }));
{ const L = { top: 180, hh: 49, bot: 420, rows: [{ side: 1, gx: 320, y0: 240, y1: 265, tb: 0 }, { side: -1, gx: 60, y0: 300, y1: 325, tb: 0 }] }, g = { L, tip: [195, 432], full: true, now: 1 }, Q = T.pathOf(g); cases.sig = { top: 180, bottom: 420, path: Q.map(p => [r3(p[0]), r3(p[1])]), want: T.sig(g).map(r3) }; }

const json = JSON.stringify(cases);
const swift = `// 由 CheinUI/Checks/questions/node/Sorting/check.mjs --write 生成，和 cases.json 同一份，不手改。\nenum SortingCases {\n    static let json = #"""\n${json}\n"""#\n}\n`;
if (write) { fs.writeFileSync(file, json + '\n'); fs.writeFileSync(xctest, swift); console.log('已重写 cases.json 和 SortingCases.swift'); }
ok('cases.json 就是原型现在的数', fs.readFileSync(file, 'utf8').trim() === json); ok('XCTest 里的考题就是 cases.json', fs.readFileSync(xctest, 'utf8') === swift);

// ---------- 源码里的数字 ----------
const src = f => fs.readFileSync(path.join(logic, f), 'utf8'), material = src('SortingMaterial.swift'), picture = src('SortingPicture.swift'), strip = s => s.replace(/\/\/.*$/gm, '');
ok('宠物台词', cases.pet.right.concat(cases.pet.again, cases.pet.wrong).every(l => material.includes(`"${l}"`)));
ok('题面和纸之间留的地方', +material.match(/c\.top \+= ([\d.]+)/)[1] === cases.room, String(cases.room));
ok('洇开多远、分条图让开多少', kind.includes("40 + 330 * U.cl((G.fy - G.L.top) / (G.L.bot - G.L.top)) + G.W * 260 : 26 + 210") && /40 \+ 330 \* p : 26 \+ 210 \* p\) \+ win \* 260/.test(picture) && kind.includes('{ paper: 9, survival: 10 }') && /\.paper \? 9 : context\.look == \.survival \? 10 : 0/.test(picture));

// ---------- 不判对错 ----------
const uiFiles = fs.readdirSync(ui).map(f => [f, fs.readFileSync(path.join(ui, f), 'utf8')]);
for (const [f, s] of [...uiFiles, ['SortingMaterial.swift', material], ['SortingPicture.swift', picture]]) if (!/Previews/.test(f)) ok(`${f} 没有本地判对错`, !/isCorrect|QZVerdict\(\.(right|wrong)/.test(strip(s)));
const model = strip(uiFiles.find(f => f[0] === 'QZSortingModel.swift')[1]);
ok('「这一轮对了」只在服务器多认下以后', (model.match(/QZVerdict\(/g) || []).length === 1 && /question\.rounds > before\.rounds \|\| question\.confirmed != before\.confirmed \{\s*accept\(QZVerdict\(\.step\)\)/.test(model));
ok('界面不发请求、不震动、不出声', uiFiles.every(([, s]) => !/URLSession|UIImpactFeedback|sensoryFeedback|CHHaptic|AVAudio/.test(s)));

// ---------- 排版：SortingLayout.swift、SortingPicture.swift 照抄一份 ----------
const never = new Set('，。、：；！？」』）》”’…→·%,.;:!?)'), lastSet = new Set('「『（《“‘(');
const fold = (t, w, s) => { const out = []; let l = ''; for (const c of t.match(/[A-Za-z0-9.%+#&'\-:/]+|[\s\S]/g) || []) { if (c === '\n') { out.push(l); l = ''; continue; } if (l && !never.has(c[0]) && measure(l + c, s) > w) { const e = l.at(-1); if (lastSet.has(e) && l.length > 1) { out.push(l.slice(0, -1)); l = e + c; } else { out.push(l); l = c.trim() ? c : ''; } } else l += c; } if (l.trim()) out.push(l); return out; };
const wrap = (t, w, s) => { let L = fold(t, w, s); const k = L.length; if (k === 2 && !t.includes('\n') && t.length > 5) { let best = Math.min(w, measure(t, s) * .64), cut = null; for (let i = 3; i < t.length - 2; i++) if ('，。；：！？、,;'.includes(t[i - 1]) && !never.has(t[i])) { const z = Math.max(measure(t.slice(0, i), s), measure(t.slice(i), s)); if (z <= best) { best = z; cut = [t.slice(0, i), t.slice(i)]; } } if (cut) return { L: cut, w: best }; } for (let m = w - 8; k > 1 && m > w * .5; m -= 8) { const q = fold(t, m, s); if (q.length > k) break; L = q; } return { L, w: Math.min(w + 20, Math.max(...L.map(x => measure(x.trim(), s)))) }; };
// 画线那张的排版只留一份镜像，在 AcceptLayout/layouts.mjs（那边按源码指纹查过没过期）
const layout = (heads, texts, width, top, bottom) => { const l = sorting(heads, texts, { width, top, bottom }); return { ...l, hh: l.headHeight, hl: l.headLines, hs: l.headFont, s: l.fontSize, rows: l.rows.map(r => ({ L: r.lines, w: r.width, y0: r.top, y1: r.bottom })), raw: l }; };
function strips(bins, items, at, traces, look, width, top0, bottom) {
  const top = top0 + 18, left = 24, right = width - 24, room = Math.max(200, Math.min(560, bottom - top)), paper = look === 'paper'; let s = 17, tight = false, y, rows, cuts, labels;
  for (;;) { y = top + 17; rows = []; cuts = []; labels = []; const before = paper ? (tight ? 14 : 17) : tight ? 11 : 13, all = paper ? (tight ? 42 : 48) : tight ? 36 : 41, under = tight ? 22 : 27, between = tight ? 4 : 11; bins.forEach((b, k) => { const mine = items.filter((_, i) => at[i] === k); if (!mine.length) return; if (labels.length) { cuts.push([y + before, Math.max(0, k - 1)]); y += all; } const name = wrap(b, width - 88, 15).L; name.forEach((t, i) => labels.push([t, y + 11 + i * 21, 15])); y += under + (name.length - 1) * 21; mine.forEach((t, i) => { const c = wrap(t, width - 98, s).L, h = c.length * s * 1.4; c.forEach((x, j) => labels.push([x, y + (j + .5) * s * 1.4, s])); rows.push([y, y + h]); y += h + (i < mine.length - 1 ? between : 0); }); }); if (y + 18 - top < room || s <= 8) break; if (s <= 12 && !tight) tight = true; else s -= .5; }
  const lines = cuts.map(([cy, k]) => { const v = traces[k], m = [...v].sort((a, b) => a - b), lo = m[2], wide = Math.max(40, m[58] - lo); return v.map((x, i) => [left - 16 + (right - left + 32) * i / 60, cy + 4 + Math.min(1, Math.max(0, (x - lo) / wide)) * 18 - 9]); });
  return { top, bottom: y + 18, rows, s, lines, labels, right };
}
cases.strips.forEach((c, i) => { const g = strips(c.bins, c.items, c.at, c.traces, c.look, 390, 150, 800); ok(`分条图 ${i + 1} ${c.look} 和原型一样`, near(g.bottom, c.bottom) && g.s === c.size && g.rows.every((r, j) => near(r[0], c.rows[j][0]) && near(r[1], c.rows[j][1])) && g.lines.length === c.lines.length && c.lines.every((l, j) => l.every(([k, x, y]) => near(g.lines[j][k][0], x) && near(g.lines[j][k][1], y))), `字号 ${g.s}，高 ${r3(g.bottom - g.top)}`); });

const short = { heads: ['亲眼看见', '听人说的'], texts: sets[0].items, bins: ['亲眼看见', '听人说的', '梦里的'], at: sets[0].at, top: 150 + 43.5 }, long = { heads: [many(4, 12)[0], many(4, 12).slice(1).join('\n')], texts: many(8, 38), bins: many(4, 12), at: [0, 1, 2, 3, 0, 1, 2, 3], top: 220 + 43.5 };
for (const [name, q] of [['最短', short], ['最长', long]]) for (const w of [375, 393, 402, 440]) {
  const l = layout(q.heads, q.texts, w, q.top, 800), half = (w - 48) / 2, why = [];
  if (l.rows.at(-1).y1 > 800) why.push('出底'); if (l.rows.some((r, i) => i && r.y0 <= l.rows[i - 1].y1)) why.push('行重叠'); if (!l.rows.every((r, i) => r.L.join('') === q.texts[i])) why.push('字少了');
  // 挪开以后：字不出纸，线走的那边留得下
  if (l.rows.some(r => { const g = Math.min(62, half - 17 - r.w / 2); return r.w / 2 + g > half - 4 || half - (r.w / 2 - g + 13) < 16; })) why.push('挪出纸或线没地方走');
  if (l.hl.flat().some(t => measure(t, l.hs) > w / 2 - 63 + 16)) why.push('类名太宽'); const pitch = Math.min(...l.rows.map((r, i) => i ? r.y0 - l.rows[i - 1].y0 : 99)); if (pitch < 44) why.push('点按不够 ' + r3(pitch));
  ok(`${name} ${w} 宽，画线那张不出界、不重叠、点按够大`, !why.length, `字号 ${l.s}，最近两句隔 ${r3(pitch)} ${why.join(' ')}`);
  for (const look of ['paper', 'survival']) { const g = strips(q.bins, q.texts, q.at, sets[1].traces, look, w, q.top, 800), no = []; if (g.bottom > 800) no.push('出底'); if (g.labels.some((t, i) => i && t[1] - g.labels[i - 1][1] < (t[2] + g.labels[i - 1][2]) / 2)) no.push('行重叠'); if (g.labels.some(t => 44 + measure(t[0], t[2]) > g.right - 6)) no.push('出右边');
    if (g.lines.some(L => L.some(([, y]) => g.labels.some(t => Math.abs(t[1] - y) < t[2] / 2)))) no.push('线压到字'); ok(`${name} ${w} 宽 ${look} 分条图不出界、不重叠`, !no.length, `字号 ${g.s} ${no.join(' ')}`); }
}
// ---------- A5-13 ----------
// 四类八句，每句 38 字，小屏：SE（375 × 667）和 13 mini 题面最长时，缩到底也不够 11 号、44 高，就按平时的大小排，纸往上走
const phones = [['SE', 375, 191, 653], ['SE 题面没缩小时', 375, 226.6, 647], ['13 mini 题面没缩小时', 375, 262.2, 768]];
for (const [name, w, top, bottom] of phones) { const l = layout(long.heads, long.texts, w, top + 43.5, bottom), L = l.raw;
  ok(`${name} 最长题按平时的大小排，露着的那截不超出去`, L.over > 0 && L.view <= bottom && l.s === 18 && l.hs === 15 && l.rows.every((r, i) => r.L.join('') === long.texts[i] && r.y1 - r.y0 >= 44), `句子 ${l.s} 号，每句最矮 ${r3(Math.min(...l.rows.map(r => r.y1 - r.y0)))}，看得见 ${r3(L.view - L.top)}，藏着 ${r3(L.over)}`); }
ok('13 mini 真机最长题一屏放得下，不走纸', layout(long.heads, long.texts, 375, 221 + 43.5, 774).raw.over === 0);
ok('放得下时类名还是 15 号', layout(short.heads, short.texts, 393, short.top, 800).hs === 15);
// 点一句换边：SortingBoard.row(at:) 照抄一份
{ const row = (rows, y) => { let b = null; rows.forEach(([t, e], i) => { const reach = Math.max(8, (44 - (e - t)) / 2), far = Math.max(t - y, y - e, 0), mid = Math.abs(y - (t + e) / 2); if (far > reach) return; if (b && (b.far < far || (b.far === far && b.mid <= mid))) return; b = { i, far, mid }; }); return b?.i ?? null; };
  const one = [[100, 125.2]]; ok('一行字的点按区是 44', row(one, 90.7) === 0 && row(one, 134.5) === 0 && row(one, 90.5) === null && row(one, 134.7) === null);
  const two = [[100, 125.2], [131, 156.2]]; ok('两句都够得着时取近的', row(two, 127) === 0 && row(two, 129.5) === 1); }
// ---------- A5-19：一屏放不下时纸跟着线走（board.mjs 是 SortingBoard.swift 那几个函数照抄的一份） ----------
{ const dt = 1 / 60, code = strip(src('SortingLayout.swift') + src('SortingBoard.swift'));
  ok('走纸的几个数，镜像和 Swift 一样', [`high = ${HIGH}, low = ${LOW}`, `fastest = ${FASTEST}.0, pull = ${PULL}`, 'tall * 0.45', 'exp(-dt * rate)', 'rate: asked ? 16 : 8'].every(t => code.includes(t)));
  const seen = (b, r, e = .5) => r.top - b.roll.y >= b.sheet.top - e && r.bottom - b.roll.y <= b.sheet.view + e;
  // 一根手指按住线头往下划，左右绕着走；reach 是手最多到看得见的几成，speed 是手一秒走多少
  const stroke = (b, reach, speed, seconds, log) => { const L = b.sheet, w = L.view - L.top; let x = b.tip[0], y = Math.min(L.view - 2, b.tip[1] - b.roll.y); b.down(x, y); for (let t = 0; t < seconds && !b.full; t += dt) { const next = b.rows.find(r => r.bottom + 5 > b.raw[1]), i = b.rows.indexOf(next), to = i % 2 ? L.right - 30 : L.left + 30; x += Math.max(-12, Math.min(12, to - x)); y = Math.min(L.top + w * (b.roll.y > L.over - 1 ? .98 : reach), y + speed * dt); b.move(x, y + (Math.floor(t / dt) % 2 ? .6 : 0)); b.step(dt); log(b); } b.up(); for (let k = 0; k < 90; k++) { b.step(dt); log(b); } };
  for (const [name, w, top, bottom] of phones) for (const reduced of [false, true]) { const L = layout(long.heads, long.texts, w, top + 43.5, bottom).raw, tag = `${name}${reduced ? ' 减弱动态' : ''}`, why = [];
    // 三种手法：手划到六成八就停住等纸走，纸到底了再划完；一口气划到屏幕底边；划得很快
    const runs = [[.68, 150], [.98, 150], [.98, 1500]].map(([reach, speed]) => { const b = new Board(L, { reduced }); let far = 0, jump = 0, was = 0, n = 0; const log = b => { far = Math.max(far, L.top - (b.raw[1] - b.roll.y), b.raw[1] - b.roll.y - L.view, L.top - (b.tip[1] - b.roll.y), Math.min(b.tip[1], L.bottom) - b.roll.y - L.view); jump = Math.max(jump, Math.abs(b.roll.y - was)); was = b.roll.y; }; while (b.stage === 'draw' && n++ < 30) stroke(b, reach, speed, 12, log);
      if (b.stage !== 'pull') why.push(`${reach} 划不到底`); if (far > 2) why.push(`${reach}/${speed} 线头出去了 ${r3(far)}`); if (!b.rows.every((r, i) => r.side === (i % 2 ? 1 : -1)) && speed < 1000) why.push('绕的边不对'); if (b.rows.some(r => !r.side)) why.push('漏了句子'); if (Math.abs(b.roll.y - L.over) > .5) why.push('划完没停在底'); if (!seen(b, b.rows.at(-1))) why.push('最后一句没露全'); if (!reduced && jump > 40) why.push(`纸跳了 ${r3(jump)}`); return { b, n, jump }; });
    ok(`${tag} 划线：线头一直在屏上，划到底最后一句露全`, !why.length, `三种划法各 ${runs.map(r => r.n).join('、')} 笔，纸一帧最多走 ${r3(Math.max(...runs.map(r => r.jump)))} ${why.join(' ')}`);
    { // 往回看：竖着拖是看纸，不交；看到第一句；停手不弹回；再往上推回到底
      const b = runs[0].b, no = [], drag = (x0, y0, x1, y1) => { b.down(x0, y0); for (let i = 1; i <= 20; i++) { b.move(x0 + (x1 - x0) * i / 20, y0 + (y1 - y0) * i / 20); b.step(dt); } b.up(); }, mid = (L.top + L.view) / 2; let n = 0;
      while (b.roll.y > 0 && n++ < 9) drag(80, L.top + 60, 90, L.view - 20); for (let k = 0; k < 60; k++) b.step(dt); if (b.roll.y !== 0 || !seen(b, b.rows[0])) no.push('看不到第一句'); if (b.asked || b.stage !== 'pull') no.push('拖着拖着交了'); const sides = b.rows.map(r => r.side).join(); drag(80, mid + 60, 84, mid - 60); if (b.roll.y < 60) no.push('推不回去');
      // 点一下还是翻面
      const i = b.row(mid + b.roll.y); b.down(100, mid); b.up(); if (i !== null && b.rows.map(r => r.side).join() === sides) no.push('点不到'); if (i !== null) { b.down(100, mid); b.up(); }
      // 旁白：每一句聚焦了都露全
      b.rows.forEach((r, i) => { b.reveal(i); for (let k = 0; k < 90; k++) b.step(dt); if (!seen(b, r)) no.push(`旁白第 ${i + 1} 句没露全`); });
      ok(`${tag} 往回看、点一句、旁白：都够得着，不会误交`, !no.length, no.join(' ')); 
      // 横着拉：撕开。裂口到哪纸到哪，错在哪句哪句就在屏上
      const un = []; for (const bad of [6, null]) { b.looked = null; drag(L.left + 60, mid, L.left - 200, mid + 6); if (!b.asked) un.push('横着拉没交'); for (let k = 0; k < 60; k++) b.step(dt); if (b.frontY - b.roll.y < L.top - 40 || b.frontY - b.roll.y > L.view) un.push('没回到裂口'); b.receive(bad === null ? {} : { bad }); let lost = 0; for (let k = 0; k < 400 && (b.stage === 'pull' || b.stage === 'held'); k++) { b.step(dt); if (b.stage === 'pull' || b.stage === 'held') lost = Math.max(lost, b.frontY - b.roll.y - L.view); } if (lost > 2) un.push(`裂口跑出去 ${r3(lost)}`);
        if (bad !== null) { for (let k = 0; k < 120; k++) b.step(dt); if (b.stage !== 'draw' || b.raw[1] - b.roll.y < L.top || b.raw[1] - b.roll.y > L.view) un.push('退回去的线头不在屏上'); let n = 0; while (b.stage === 'draw' && n++ < 30) stroke(b, .9, 300, 12, () => {}); if (b.stage !== 'pull') un.push('接着划不到底'); } else if (b.stage !== 'parted' && b.stage !== 'settled') un.push('没分开'); }
      ok(`${tag} 撕开：裂口走到哪纸跟到哪，错了以后线头还在屏上`, !un.length, un.join(' ')); } }
  // 放得下的：同样这套手势走一遍，偏移一直是 0
  { let most = 0; for (const q of [short, long]) for (const w of [375, 393, 402, 440]) { const L = layout(q.heads, q.texts, w, q.top, 800).raw, b = new Board(L), log = b => { most = Math.max(most, Math.abs(b.roll.y)); }; stroke(b, 1, 400, 12, log); b.reveal(0); b.down(80, L.top + 60); b.move(82, L.top + 200); b.up(); b.step(dt); log(b); if (L.over) most = 1e9; } ok('放得下的题偏移一直是 0', most === 0); }
  // 收尾的分条图：小屏上也是一屏放得下
  { const g = strips(long.bins, long.texts, long.at, sets[1].traces, 'paper', 375, 191 + 43.5, 653); console.log('记着  SE 最长题收尾的分条图：字号', g.s, '，下沿', r3(g.bottom), '，看得见的下沿 653（A5-19 之前就这样）'); const two = strips(long.bins.slice(0, 2), long.texts, long.at.map(v => v % 2), sets[1].traces, 'paper', 375, 191 + 43.5, 653); ok('两类八句的长纸收成分条图也放得下', two.bottom <= 653, `字号 ${two.s}`); }
}
// 原型的示范：打开以后 2.4 秒才动，一边 2.5 秒
ok('示范什么时候动、一边多久，和原型一样', kind.includes('now - G.dm - 2.4') && kind.includes('t < 2.5 ? 1 : t < 5 ? -1') && src('SortingBoard.swift').includes('time < 5 && round == 0 ? 2.4 : 5') && src('SortingBoard.swift').includes('side = t < 2.5 ? 1 : -1'));
ok('题里不念外壳念过的', !/say\(QZSortingVoice/.test(model) && /follow\(QZSortingVoice\.wrong/.test(model));
{ const judge = fs.readFileSync(path.join(run, 'StoryRunLogic/Sources/SRQuestions/Shared/QuestionJudge.swift'), 'utf8'); ok('轮数先看 done.rounds', /if let n = done\["rounds"\]\.whole \{ return max\(0, min\(bins\.count, n\)\) \}/.test(judge)); }
console.log(`\n${n - bad}/${n} 过`); process.exit(bad ? 1 : 0);
