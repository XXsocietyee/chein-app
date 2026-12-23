// 分类的考题：期望值直接跑原型 kinds/sorting/kind.js、pet.js、kit/core.js 得到，不手抄。
//   node check.mjs --proto <chengyin 的 proto/dice-run 检出目录>            核对
//   node check.mjs --proto <目录> --write                                    重新生成 cases.json 并写进 XCTest
// 证明的是：考题 = 原型；XCTest 里的考题 = cases.json；照 Swift 抄的一份 JS 排版 = 原型，且四个宽度放得下；源码里没有本地判对错。
// 不证明 Swift 能编译、能跑，那要另跑 XCTest。着色器另见 shader.mjs。
import fs from 'node:fs'; import path from 'node:path'; import vm from 'node:vm'; import { fileURLToPath } from 'node:url';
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
function layout(heads, texts, width, top0, bottom) {
  const top = top0 + 18, k = texts.length, fold = z => heads.map(h => wrap(h, width / 2 - 63, z).L), tall = (l, z) => Math.max(...l.map(x => x.length)) * z * 1.4 + 28; let s = k < 4 ? 20 : 18, set, total, hs = 15, hl = fold(15), hh = tall(hl, 15);
  for (;;) { total = Infinity; for (const w of [width - 158, width - 149]) { const q = texts.map(t => wrap(t, w, s)), sum = q.reduce((a, x) => a + x.L.length * s * 1.4, 0); if (sum < total) { set = q; total = sum; } } if (hh + total + (s > 12 ? 21 : 12) * (k + 1) <= bottom - top) break; if (s <= 12 && hs > 12) { hs -= .5; hl = fold(hs); hh = tall(hl, hs); } else if (s <= 8) break; else s -= .5; }
  const room = bottom - top - hh, gap = Math.max(6, Math.min(k < 4 ? 44 : 32, (room - total) / (k + .8))); let y = top + hh + gap * .35; const rows = set.map(q => { const h = q.L.length * s * 1.4, r = { ...q, y0: y, y1: y + h }; y += h + gap; return r; });
  return { top, hh, hl, hs, rows, s, bottom: Math.min(y - gap + Math.max(12, Math.min(20, gap * .7)), Math.max(y - gap + 6, bottom)) };
}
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
// 四类八句，每句 38 字，小屏：SE（375 × 667）题面最长时，外壳给的上沿 226.6、下沿 647；13 mini 262.2、768
for (const [name, w, top, bottom] of [['SE', 375, 226.6, 647], ['13 mini', 375, 262.2, 768]]) { const l = layout(long.heads, long.texts, w, top + 43.5, bottom), end = l.rows.at(-1).y1;
  ok(`${name} 最长题最后一句不掉出去，纸也不超`, end <= bottom && l.bottom <= bottom && l.hs >= 12, `最后一句 ${r3(end)}，纸 ${r3(l.bottom)}，下沿 ${bottom}，类名 ${l.hs} 号，句子 ${l.s} 号`); }
ok('放得下时类名还是 15 号', layout(short.heads, short.texts, 393, short.top, 800).hs === 15);
// 点一句换边：SortingBoard.row(at:) 照抄一份
{ const row = (rows, y) => { let b = null; rows.forEach(([t, e], i) => { const reach = Math.max(8, (44 - (e - t)) / 2), far = Math.max(t - y, y - e, 0), mid = Math.abs(y - (t + e) / 2); if (far > reach) return; if (b && (b.far < far || (b.far === far && b.mid <= mid))) return; b = { i, far, mid }; }); return b?.i ?? null; };
  const one = [[100, 125.2]]; ok('一行字的点按区是 44', row(one, 90.7) === 0 && row(one, 134.5) === 0 && row(one, 90.5) === null && row(one, 134.7) === null);
  const two = [[100, 125.2], [131, 156.2]]; ok('两句都够得着时取近的', row(two, 127) === 0 && row(two, 129.5) === 1); }
// 原型的示范：打开以后 2.4 秒才动，一边 2.5 秒
ok('示范什么时候动、一边多久，和原型一样', kind.includes('now - G.dm - 2.4') && kind.includes('t < 2.5 ? 1 : t < 5 ? -1') && src('SortingBoard.swift').includes('time < 5 && round == 0 ? 2.4 : 5') && src('SortingBoard.swift').includes('side = t < 2.5 ? 1 : -1'));
ok('题里不念外壳念过的', !/say\(QZSortingVoice/.test(model) && /follow\(QZSortingVoice\.wrong/.test(model));
{ const judge = fs.readFileSync(path.join(run, 'StoryRunLogic/Sources/SRQuestions/Shared/QuestionJudge.swift'), 'utf8'); ok('轮数先看 done.rounds', /if let n = done\["rounds"\]\.whole \{ return max\(0, min\(bins\.count, n\)\) \}/.test(judge)); }
console.log(`\n${n - bad}/${n} 过`); process.exit(bad ? 1 : 0);
