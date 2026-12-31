// 竹简的考题：期望值直接跑原型 kinds/choice/kind.js、pet.js、kit/mat.js 得到，不手抄。
//   node check.mjs --proto <chengyin 的 proto/dice-run 检出目录>            核对
//   加 --xcx <chengyin 的 dice/questions-integ 检出目录>：「坏掉的几句要不要复原」真的跑一遍小程序的 machine.js
//   node check.mjs --proto <目录> --write                                    重新生成 cases.json 并写进 XCTest
// 证明的是：考题 = 原型；XCTest 里的考题 = cases.json；源码里的数字 = 原型；排版在四个宽度放得下（按 Swift 照抄的一份 JS）；源码里没有本地判对错。
// 不证明 Swift 能编译、能跑，那要另跑 XCTest。着色器的算式另见 shader.mjs。
import fs from 'node:fs'; import path from 'node:path'; import vm from 'node:vm'; import { createRequire } from 'node:module'; import { fileURLToPath } from 'node:url'; import { advances } from './font.mjs';
const here = path.dirname(fileURLToPath(import.meta.url)), arg = n => { const i = process.argv.indexOf(n); return i < 0 ? null : process.argv[i + 1]; };
const root = arg('--proto'), write = process.argv.includes('--write'); if (!root) { console.error('缺 --proto'); process.exit(2); }
const read = f => fs.readFileSync(path.join(root, 'proto', f), 'utf8'), r5 = v => Math.round(v * 1e5) / 1e5 + 0;
const run = path.join(here, '../../../../Sources/L22StoryRun'), logic = path.join(run, 'StoryRunLogic/Sources/SRQuestions/Choice/Bamboo'), ui = path.join(run, 'Questions/Choice/Bamboo');
const xctest = path.join(run, 'StoryRunLogic/Tests/SRQuestionsTests/ChoiceBamboo/ChoiceBambooCases.swift'), file = path.join(here, 'cases.json');
let n = 0, bad = 0; const ok = (name, yes, more = '') => { n++; if (!yes) bad++; console.log((yes ? '过  ' : '错  ') + name + (more ? ' · ' + more : '')); };

// ---------- 跑原型 ----------
// 小字估字宽，和 XCTest 里的一样：汉字一个字号，半角 0.55。大字是马善政楷书，从 App 包里那份 ttf 量（网页那份是同一个字体裁出来的）
const brush = advances(path.join(run, '../CheinAssets/assets/story-run/fonts/MaShanZheng-Regular.ttf')), used = {};
const wide = c => used[c] ??= r5(brush(c) ?? (c.charCodeAt(0) < 128 ? .55 : 1)), measureBig = (t, s) => [...t].reduce((a, c) => a + wide(c) * s, 0);
const measure = (t, s) => [...t].reduce((a, c) => a + (c.charCodeAt(0) < 128 ? .55 : 1) * s, 0);
const nothing = new Proxy(function () {}, { get: (t, k) => k === Symbol.toPrimitive ? () => 0 : nothing, apply: () => nothing, set: () => true });
const pen = { font: '', measureText(t) { return { width: (/Rub/.test(this.font) ? measureBig : measure)(t, +this.font.match(/([\d.]+)px/)[1]) }; } };
const doc = new Proxy({}, { get: (t, k) => k === 'createElement' ? tag => tag === 'canvas' ? { getContext: () => pen } : nothing : nothing });
const win = { matchMedia: () => ({ matches: false }), document: doc, MessageChannel: class { constructor() { this.port1 = {}; this.port2 = {}; } }, performance: { now: () => 0 }, addEventListener() {}, setTimeout() {}, playStop: null, Math, Float32Array, Uint8Array, Array, Object, parseInt };
win.window = win; vm.createContext(win); vm.runInContext(read('kit/core.js'), win); vm.runInContext(read('kit/mat.js'), win);
const kind = read('kinds/choice/kind.js'), hook = '(JN.test = JN.test || {}).choice = {'; if (kind.split(hook).length !== 2) throw new Error('kind.js 换了写法');
vm.runInContext(kind.replace(hook, 'JN._t = { SP: SP, layout: layout, tov: tov, set: function (g) { G = g; } }; ' + hook), win);
const T = win.JN._t, U = win.JN.u; let pet; vm.runInNewContext(read('kinds/choice/pet.js'), { BUDDY: { set: (_, o) => { pet = o; } }, QUIZ: { DO: {} }, JN: {}, DICE: {} });

const line = '这一句写得很长很长，长到要在很窄的手机上折成好几行，也一个字都不能被切掉，更不能压到旁边去', two = '回'.repeat(30); // 两行的回应：App 事先不知道多长，就按两行留地方
const lists = { 短: ['守门人', '送信的孩子', '住在楼上的画家'], 两项: ['左', '右'], 带说明: ['守门人（老周）', '送信的孩子——那位', '住在楼上的画家'], 断在标点: ['先敲门，再等灯亮起来，然后走', '直接推门进去', '转身就走'], 最长: Array.from({ length: 6 }, (_, i) => (i + 1) + line.slice(0, 41)) };
ok('大字是毛笔楷书、小字 600 粗', kind.includes(`big ? '400 ' + s + 'px Rub,"STKaiti",'`) && kind.includes("'600 ' + s + 'px ' + G.x.C.face"));
const edge = 'top = x.y0 + (hl ? 22 + hl * 22 : 28), bot = JN.H - 36'; ok('上下沿和原型 build 一样', kind.includes(edge));
// y0 是题面底边；App 的 context.bottom 在屏底上 44
const lay = (texts, y0, hl, bodyBottom) => { const [top, bottom] = vm.runInNewContext(`var ${edge}; [top, bot]`, { x: { y0 }, hl, JN: { H: bodyBottom + 44 } }); const x = { data: { o: texts.map(t => [t, 0, two]) }, C: { face: 'F' }, root: { classList: { add() {}, remove() {} } } }; T.set({ x }); const it = T.layout(x, bottom - top - 32), ex = Math.max(0, Math.min(bottom - top - 32 - it.sum, it.sum * .42)), hh = it.sum + ex; let y = top + 16 + (bottom - top - 32 - hh) * .55;
  const start = y, slats = it.map(q => { const H = q.nd + ex * q.nd / it.sum, o = { top: r5(y), extent: r5(H), lines: q.L.map(l => l[0]), sizes: q.L.map(l => l[1]) }; y += H; return o; }); return { slats, centered: it.every(q => q.L.length < 3 && q.w < 220 && !!q.L[0][2]), origin: Math.floor(start - 16 - 26), sum: it.sum }; };
ok('上面算位置的那几句和原型 build 一样', ['(bot - top - PL * 2 - hh) * .55', 'c0 = Math.floor(y - PL - 26)', 'it.sum * .42', 'q.H = q.nd + ex * q.nd / it.sum', 'q.L.length < 3 && q.w < 220 && q.L[0][2]'].every(s => kind.includes(s)));
const cases = { layouts: Object.keys(lists).flatMap(k => [0, 1, 2].map(hints => ({ name: `${k}，提示 ${hints} 行`, texts: lists[k], top: 150, bottom: 800, hints, ...lay(lists[k], 150, hints, 800) }))).filter(c => c.sum <= 658 - 32 - (c.hints ? 22 + 22 * c.hints : 28)).map(({ sum, ...c }) => c) }; cases.brush = used;
ok('五种题面都有考题', Object.keys(lists).every(k => cases.layouts.some(c => c.name.startsWith(k))), cases.layouts.length + ' 组');
const palette = (M, bg, ink, pal) => { const lt = U.lum(bg) > .5, C = { bg, lt, k: lt ? U.mx(ink, '#0c0a08', .55) : U.mx(ink, '#ffffff', .25), gold: lt ? '#B8842B' : '#EDBB5C' }; const NEON = eval('(' + kind.match(/var NEON = (\{[^}]+\})/)[1] + ')'), WIRE = kind.match(/WIRE = '([^']+)'/)[1];
  return eval('(' + kind.match(/G\.col = (\{.+?\});\n/)[1] + ')'); };
const hex = h => U.hx(h).map(v => r5(v / 255));
cases.inks = [['paper', '#F4EFE2', '#2A2520', 'default'], ['paper', '#1E1B18', '#ECE6D6', 'red'], ['cyber', '#05070B', '#F2F2F0', 'default'], ['cyber', '#05070B', '#F2F2F0', 'yellow'], ['cyber', '#F0F2F6', '#101010', 'blue'], ['survival', '#101A28', '#EEF2F6', 'white'], ['stardust', '#0A0A0A', '#F2F2F0', 'default'], ['stardust', '#F4F4F6', '#101010', 'default']].map(([look, bg, ink, pal]) => { const k = palette(look, bg, ink, pal); return { look, bg, ink, palette: pal, sheet: hex(k.cp), glow: hex(k.ca), wire: hex(k.cz) }; });
// 晕：小图过一遍原型的缩小和两次糊
{ const w = 64, h = 46, ink = Array.from({ length: w * h }, (_, i) => { const x = i % w, y = i / w | 0; return x > 20 && x < 44 && y > 10 && y < 30 && (x * 7 + y * 3) % 5 ? 255 : 0; }), qw = w >> 2, qh = Math.ceil(h / 4), a = new Float32Array(qw * qh);
  for (let y = 0; y < qh; y++) for (let x = 0; x < qw; x++) { let s = 0; for (let v = 0; v < 4; v++) for (let u = 0; u < 4; u++) s += ink[Math.min(h - 1, y * 4 + v) * w + x * 4 + u]; a[y * qw + x] = s / 4080; }
  const b1 = win.JN.blur(a, qw, qh, 2, 2).slice(), b2 = win.JN.blur(b1.slice(), qw, qh, 8, 2); ok('晕的算法和原型 build 一样', kind.includes('JN.blur(a, qw, qh, 2, 2)') && kind.includes('qw, qh, 8, 2)') && kind.includes('b1[i] * 330') && kind.includes('b2[i] * 480') && kind.includes('s / 4080'));
  cases.glow = { width: w, height: h, near: [...b1].map(v => Math.min(255, v * 330) | 0), far: [...b2].map(v => Math.min(255, v * 480) | 0) }; }
cases.pet = { right: [...pet.ok], again: [...pet.ok2], wrong: [...pet.bad], waitRight: pet.wait.ok, waitWrong: pet.wait.bad, spot: pet.spot({ kind: { id: 'choice' } }) };
cases.margins = Object.entries(eval('(' + kind.match(/m = \((\{ paper: 18[^}]+\})\)/)[1] + ')')).map(([look, margin]) => ({ look, margin }));

// 坏掉的几句要不要复原：让小程序的外壳真的走一遍。复原 = 错的次数归零、又从进场开始
const xcx = arg('--xcx'), old = write && !xcx ? JSON.parse(fs.readFileSync(file, 'utf8')).again : null;
if (xcx) { const { Machine } = createRequire(import.meta.url)(path.resolve(xcx, 'chengyinhub-xcx/pages/playrun/components/q-shell/machine.js'));
  const kit = o => ({ type: 'qa', mode: 'pick', title: '哪一样？', sessionId: 1, nodeId: 'n', attempts: 0, passed: false, options: [{ id: 'a', t: '甲' }, { id: 'b', t: '乙' }], ...o }), miss = { attempts: 1, lastOptionId: 'a', feedback: '不是' };
  const go = (first, then) => { const m = Machine({ look: 'paper' }); m.open({ kit: kit(), stop: 1 }, 0); m.entered(1); m.answer({ index: 0 }, 2); m.update({ kit: kit(first) }, 100); if (m.view().wrongs !== 1) throw new Error('这一次没算错'); m.settle({ seq: m.view().receipt.seq }, 2000); const from = m.view().ph; if (then) m.update({ kit: kit(then) }, 3000); return { from, to: m.view().ph, clears: m.view().wrongs === 0 }; };
  cases.again = [{ name: '答错以后接着做', ...go(miss) }, { name: '次数用完就结束', ...go({ ...miss, finished: true }) }, { name: '结束以后重新来过', ...go({ ...miss, finished: true }, { sessionId: 2 }) }, { name: '换了一道题', ...go(miss, { title: '哪一个？', nodeId: 'm' }) }];
} else cases.again = old ?? JSON.parse(fs.readFileSync(file, 'utf8')).again;
ok('坏掉的几句：接着做就留着，重新来过、换了题才复原' + (xcx ? '（跑了 machine.js）' : '（没给 --xcx，用上次跑出来的）'), JSON.stringify(cases.again?.map(a => a.clears)) === '[false,false,true,true]', (cases.again || []).map(a => `${a.name} ${a.from}→${a.to}`).join('，'));

const json = JSON.stringify(cases), swift = `// 由 CheinUI/Checks/questions/node/ChoiceBamboo/check.mjs --write 生成，和 cases.json 同一份，不手改。\nenum ChoiceBambooCases {\n    static let json = #"""\n${json}\n"""#\n}\n`;
if (write) { fs.writeFileSync(file, json + '\n'); fs.writeFileSync(xctest, swift); console.log('已重写 cases.json 和 ChoiceBambooCases.swift'); }
ok('cases.json 就是原型现在的数', fs.readFileSync(file, 'utf8').trim() === json, `排版 ${cases.layouts.length} 组，颜色 ${cases.inks.length} 组`); ok('XCTest 里的考题就是 cases.json', fs.readFileSync(xctest, 'utf8') === swift);

// ---------- 源码里的数字 ----------
const src = f => fs.readFileSync(path.join(logic, f), 'utf8'), stack = src('ChoiceBambooStack.swift'), paint = src('ChoiceBambooPaint.swift'), layoutSrc = src('ChoiceBambooLayout.swift');
for (const m of Object.keys(T.SP)) ok(`${m} 的弹簧`, stack.includes(`.${m}: (${T.SP[m][0]}, ${T.SP[m][1]})`), T.SP[m].join(' '));
const pairs = [['收尾一秒 / 一秒三五', "M === 'cyber' ? 1.0 : 1.35", 'look == .cyber ? 1.0 : 1.35', paint], ['压垮那一下 0.12 秒', 'U.cl(t / .12)', 'age / 0.12', paint], ['弹开时退掉 0.5 秒', 'U.sm(0, .5, t)', 'age / 0.5', paint], ['显出来 0.8 / 1.5 秒', "x.mat === 'stardust' ? 1.5 : .8", 'look == .stardust ? 1.5 : 0.8', paint],
  ['坏到 0.86 写回应', 'q.fail >= .86', 'fail >= 0.86', paint], ['回应随压扁淡掉', '1 - q.s * 5', 'squash * 5', paint], ['字号换成粗细', '(G.it.z - 12) / 24', '(size - 12) / 24', paint], ['绕哪放大', '(G.mid ? W / 2 : 44) * D', '(layout.centered ? map.width / 2 : 44) * d', paint], ['字的基线', '(l[2] ? .80 : .74)', '(line.font.big ? 0.80 : 0.74)', paint], ['边框', '12 * D, (G.y0 - c0) * D, (W - 24) * D', 'u[2] = 12 * d; u[3] = y(stack.top + dip); u[4] = (map.width - 24) * d', paint],
  ['绷 0.62 秒', '.15 : .62', '0.15 : 0.62', stack], ['抖', 'Math.sin(t * 90) * .006', 'sin(t * 90) * 0.006', stack]];
for (const [name, a, b, where] of pairs) ok(name, kind.includes(a) && where.includes(b));
ok('App 的上下沿就是原型的数', layoutSrc.includes('hintLines > 0 ? 22 + 22 * Double(hintLines) : 28') && layoutSrc.includes('below = 8.0'));
{ const art = fs.readFileSync(path.join(ui, 'QZChoiceBambooArt.swift'), 'utf8'), story = fs.readFileSync(path.join(ui, '../../Story/QZStoryArt.swift'), 'utf8'); ok('App 的大字先取马善政，再退文楷；小字中粗', art.includes('font.big ? QZStoryFace.hand(font.size) : QZStoryFace.printed(look, font.size, .semibold)') && story.includes('named(["MaShanZheng-Regular", "CYWenKai-Regular"')); }
ok('没做对就结束：照答错演，再停住', stack.includes('v.outcome == .wrong || v.outcome == .ended') && stack.includes('isLast ? .over : .free'));
ok('压垮那一下掉灰 1.6，收成 1', kind.includes('G.kA = 1.6') && stack.includes('glow = 1.6') && paint.includes('min(1, stack.glow)'));
ok('废层 16、压扁剩 11', /H0 = 11, PL = 16/.test(kind) && /cap = 16\.0, flat = 11\.0/.test(layoutSrc));

// ---------- 不判对错、不越界 ----------
const files = [...fs.readdirSync(ui).map(f => [f, fs.readFileSync(path.join(ui, f), 'utf8')]), ['ChoiceBambooPaint.swift', paint]], strip = s => s.replace(/\/\/.*$/gm, '');
// 自己造的回执只许有两处，都不往外说：重新摆一叠时把服务器说过不对的坏回去、画成品
for (const [f, s] of files) if (!/Previews/.test(f)) { const made = (strip(s).match(/QZVerdict\(/g) || []).length; ok(`${f} 没有本地判对错`, !/isCorrect|answerIndex|correctOption|wrongIDs/.test(strip(s)) && made === (f === 'ChoiceBambooPaint.swift' ? 2 : 0)); }
ok('界面不发请求、不震动、不放声音', files.every(([, s]) => !/URLSession|FeedbackGenerator|sensoryFeedback|CHHaptic|AVAudio/.test(s)));
ok('没有写死宠物名', files.every(([, s]) => !/阿蓬|豆芽|咕嘟|麻薯|绵绵/.test(s)));
ok('界面没用逻辑模块里不公开的东西', files.filter(f => f[0].startsWith('QZ')).every(([, s]) => !/stack\.(look|reduced|layout|above|below|verdict|fingers)\b/.test(strip(s))));
const metal = files.find(f => f[0].endsWith('.metal'))[1]; ok('四套主题各有一个着色器入口', Object.keys(T.SP).every(m => metal.includes(`QZ_ENTRY(qz_choice_bamboo_${m},`)));

// ---------- 排版：ChoiceBambooLayout.swift 照抄一份 ----------
const never = new Set('，。、：；！？」』）》”’…→·%,.;:!?)'), last = new Set('「『（《“‘('), group = c => /[A-Za-z0-9.%+#&'\-:/]/.test(c) ? 1 : c === '—' ? 2 : c === '…' ? 3 : /\s/.test(c) ? 4 : 0;
const tokens = t => { const o = []; let l = 0; for (const c of t) { const g = group(c); if (g && g === l) o[o.length - 1] += c; else o.push(c); l = g; } return o; };
const gauge = big => big ? measureBig : measure, wrap = (t, w, s, big) => { const o = []; let l = ''; for (const c of tokens(t)) { if (l && !never.has(c[0]) && gauge(big)(l + c, s) > w) { const e = l.at(-1); if (last.has(e) && l.length > 1) { o.push(l.slice(0, -1)); l = e + c; } else { o.push(l); l = c.trim() ? c : ''; } } else l += c; } if (l.trim()) o.push(l); return o; };
const clauses = t => t.split(/(?<=[→，；。：])/).filter(Boolean), stops = new Set('，。；：→！？');
const balance = (t, w, s, big) => { const measure = gauge(big); let best = wrap(t, w, s, big); const c = best.length; if (c < 2) return best; const p = clauses(t); if (p.length > 1) { const rows = []; let l = ''; for (const q of p) if (l && measure(l + q, s) > w) { rows.push(l); l = q; } else l += q; rows.push(l); if (rows.length === c && rows.every(r => measure(r, s) <= w + 1)) return rows; } for (let b = w; b > w * .4; b -= 6) { const m = wrap(t, b, s, big); if (m.length > c) break; best = m; } return best; };
const split = t => { const c = [...t]; for (let i = 1; i <= Math.min(14, c.length - 1); i++) { const r = c.slice(i).join(''); if ((r[0] === '（' && r.at(-1) === '）' && r.length > 2) || (r.length > 2 && r.startsWith('——'))) return [c.slice(0, i).join(''), r]; } return [t, '']; };
const steps = [50, 46, 42, 38, 34, 31, 28, 25].map(s => [s, 1, 0]).concat([20, 18.5, 17, 16, 15, 14].map(s => [s, 0, 0]), [[14, 0, 1], [13, 0, 1]]);
function layout(texts, width, from, to, hints = 0) {
  const top = from + (hints ? 22 + 22 * hints : 28), bottom = to + 8, column = width - 92, room = bottom - top - 32; let its, tight;
  for (const [k, [z, big, tg]] of steps.entries()) { let fits = true; tight = tg; its = texts.map(t => { const [a, b] = split(t), sm = big ? Math.max(15.5, z * .54) : z * .88, f = balance(a, column, z, big), r = b ? balance(b, column, sm) : [], L = f.map(x => [x, z, z * (big ? 1.16 : 1.38), big]).concat(r.map(x => [x, sm, sm * 1.38, 0]));
      if (big) { if (f.length > (z > 30 ? 1 : 2) || L.length > 3) fits = false; if (z > 25 && f.slice(0, -1).some(x => !stops.has(x.at(-1)))) { const p = clauses(a); if (p.length > 1 && p.every(x => measureBig(x, 25) <= column)) fits = false; } }
      const w = Math.max(...L.map(l => gauge(l[3])(l[0], l[1]))), h = L.reduce((s, l) => s + l[2], 0); return { L, w, h, big, need: Math.max(h + (tg ? 16 : 40), tg ? 46 : 65, tg ? 44 : 52) }; });
    if ((fits && its.reduce((s, q) => s + q.need, 0) <= room) || k === steps.length - 1) break; }
  const sum = its.reduce((s, q) => s + q.need, 0), sq = Math.min(1, room / sum), extra = Math.max(0, Math.min(room - sum, sum * .42)); let y = top + 16 + (room - sum * sq - extra) * .55;
  for (const q of its) { q.top = y; q.extent = q.need * sq + extra * q.need / sum; y += q.extent; } return { its, tight, centered: its.every(q => q.L.length < 3 && q.w < 220 && q.big) };
}
for (const c of cases.layouts) { const l = layout(c.texts, 390, 150, 800, c.hints); ok(`照抄的排版 = 原型：${c.name}`, l.centered === c.centered && l.its.every((q, i) => Math.abs(q.top - c.slats[i].top) < .01 && Math.abs(q.extent - c.slats[i].extent) < .01 && q.L.map(x => x[0]).join('|') === c.slats[i].lines.join('|')), `首行 ${c.slats[0].sizes[0]} 点`); }
// 四种宽度配真机的高：题面底边 y0，最长题的题面占到四行
const phones = [[375, 812, 50, 34], [393, 852, 59, 34], [402, 874, 62, 34], [440, 956, 62, 34]];
for (const k of ['短', '两项', '带说明', '最长']) for (const [w, high, safeTop, safeBottom] of phones) for (const hints of [0, 1, 2]) { const y0 = safeTop + 75 + (k === '最长' ? 137 : 28), body = high - safeBottom - 10, l = layout(lists[k], w, y0, body, hints), why = [], first = l.its[0], e = l.its.at(-1);
  if (first.top - 16 < y0 + (hints ? 22 + 22 * hints : 28) - .01) why.push('上沿高了'); if (hints && first.top + (first.extent - first.h) / 2 < y0 + 10 + 20 * hints) why.push('提示压着第一句'); if (e.top + e.extent + 16 > high - 36 + .01) why.push('下沿低了');
  l.its.forEach((q, i) => { if (q.L.map(x => x[0]).join('') !== lists[k][i]) why.push('字少了'); if (q.h > q.extent + .01) why.push(`第 ${i + 1} 句比自己那格高 ${(q.h - q.extent).toFixed(1)}`); if (q.extent < 44) why.push(`第 ${i + 1} 句点按不够 ${q.extent.toFixed(1)}`); if (44 + q.w > w - 12 - 14) why.push('出右边'); });
  ok(`${k} ${w} 宽，提示 ${hints} 行：不出界、不重叠、点按够大`, !why.length, `字 ${first.L[0][1]}，最矮一句 ${Math.min(...l.its.map(q => q.extent)).toFixed(0)}` + (why.length ? ' ' + why.join('、') : '')); }
console.log(`\n${n - bad}/${n} 过`); process.exit(bad ? 1 : 0);
