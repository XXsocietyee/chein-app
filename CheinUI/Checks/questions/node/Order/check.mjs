// 排序的考题：期望值直接跑原型 kinds/order/kind.js、pet.js、kit/core.js 得到，不手抄。
//   node check.mjs --proto <chengyin 的 proto/dice-run 检出目录>            核对
//   node check.mjs --proto <目录> --write                                    重新生成 cases.json 并写进 XCTest
// 证明的是：考题 = 原型；XCTest 里的考题 = cases.json；源码里的数字 = 原型；排版在四个宽度放得下（按 Swift 照抄的一份 JS）；源码里没有本地判对错。
// 不证明 Swift 能编译、能跑，那要另跑 XCTest。
import fs from 'node:fs'; import path from 'node:path'; import vm from 'node:vm'; import { fileURLToPath } from 'node:url';
const here = path.dirname(fileURLToPath(import.meta.url)), arg = n => { const i = process.argv.indexOf(n); return i < 0 ? null : process.argv[i + 1]; };
const root = arg('--proto'), write = process.argv.includes('--write'); if (!root) { console.error('缺 --proto'); process.exit(2); }
const read = f => fs.readFileSync(path.join(root, 'proto', f), 'utf8'), r5 = v => Math.round(v * 1e5) / 1e5 + 0;
const run = path.join(here, '../../../../Sources/L22StoryRun'), logic = path.join(run, 'StoryRunLogic/Sources/SRQuestions/Order'), ui = path.join(run, 'Questions/Order');
const xctest = path.join(run, 'StoryRunLogic/Tests/SRQuestionsTests/Order/OrderCases.swift'), file = path.join(here, 'cases.json');
let n = 0, bad = 0; const ok = (name, yes, more = '') => { n++; if (!yes) bad++; console.log((yes ? '过  ' : '错  ') + name + (more ? ' · ' + more : '')); };
const near = (a, b, e = 1e-4) => Math.abs(a - b) <= e;

// ---------- 跑原型 ----------
const nothing = new Proxy(function () {}, { get: (t, k) => k === Symbol.toPrimitive ? () => 0 : nothing, apply: () => nothing, set: () => true });
const win = { matchMedia: () => ({ matches: false }), document: nothing, MessageChannel: class { constructor() { this.port1 = {}; this.port2 = {}; } }, performance: { now: () => 0 }, addEventListener() {}, playStop: null, Math, Float32Array, Array, Object, parseInt, setTimeout() {} };
win.window = win; vm.createContext(win);
vm.runInContext(read('kit/core.js'), win); win.JN.u.noise();
const kind = read('kinds/order/kind.js'), hook = 'JN._od = {'; if (kind.split(hook).length !== 2) throw new Error('kind.js 换了写法');
vm.runInContext(kind.replace(hook, 'JN._t = { MAT: MAT, edge: edge, word: word, nz: nz, palette: palette, pick: pickWord, set: function (g) { G = g; } }; ' + hook), win);
const T = win.JN._t, U = win.JN.u; let pet; const G = {};
vm.runInNewContext(read('kinds/order/pet.js'), { JN: { _od: { G: () => G.v }, X: () => ({ st: { _missed: G.missed } }) }, BUDDY: { set: (_, o) => { pet = o; } }, DICE: { still: () => !!G.still }, document: { getElementById: () => ({ classList: { toggle() {} } }) }, Math });

const looks = ['stardust', 'paper', 'survival', 'cyber'], cases = {};
cases.soft = [[0, 0], [3, 40], [17, 91], [511, 511], [140, 7], [260, 333]].map(p => [...p, r5(U.fb(...p))]);
cases.white = [[0, 0], [9, 5], [63, 15], [511, 511]].map(p => [...p, r5(U.wn(...p))]);
cases.edge = ['paper', 'survival', 'cyber'].flatMap(m => { T.set({ mat: m }); const e = T.edge(m); return [0, 1, 60, 133.5, 250, 358].map(x => ({ look: m, x, y: r5(e[x * 2]) })); });
cases.material = looks.map(m => ({ look: m, spread: T.MAT[m].lat, jitter: T.MAT[m].jit }));
cases.words = [['', '先后'], ['一二三四五六', null], ['开 门', null], ['Home', null], ['1998', null], ['OK', null]].map(([w, want]) => { const kept = want || T.pick({ w }); return { word: w, text: kept, sideways: kept.length > 2 && /^[\x20-\x7e’]+$/.test(kept) && !/^\d+$/.test(kept) }; });
cases.pet = { right: [...pet.ok], again: [...pet.ok2], wrong: [...pet.bad], waitRight: (G.missed = false, pet.wait.ok), waitWrong: pet.wait.bad };
cases.spots = [[250, 368, 4, 0, false], [250, 500, 6, 14, false], [250, 540, 6, 35, false], [250, 540, 6, 35, true]].map(([top, H, count, sag, still]) => { G.v = { top, H, n: count, sag }; G.still = still; const s = pet.spot(); return { top, height: H, count, sag, reduced: still, right: s.right, bottom: s.bottom }; });
const hex = h => typeof h === 'string' && h[0] === '#' ? U.hx(h).map(v => v / 255) : typeof h === 'string' ? h.match(/\d+/g).map(v => v / 255) : [...h].map(v => v / 255);
cases.inks = [['paper', '#F4EFE2', '#2A2520', '#B23A2A'], ['paper', '#1E1B18', '#ECE6D6', '#C8A050'], ['survival', '#101A28', '#EEF2F6', '#FFB030'], ['cyber', '#05070B', '#F2F2F0', '#18C8F0'], ['cyber', '#05070B', '#F2F2F0', '#808080'], ['stardust', '#0A0A0A', '#F2F2F0', '#F2F2F0'], ['stardust', '#F4F4F6', '#101010', '#101010']].map(([look, bg, ink, acc]) => {
  const lt = U.lum(bg) > .5, K = T.palette({ mat: look, C: { bg, ink, acc, lt, k: lt ? U.mx(ink, '#0c0a08', .55) : U.mx(ink, '#ffffff', .25) } }), o = { look, bg, ink, acc, sheet: hex(K.sheet), text: hex(K.text) };
  if (look === 'paper') { o.wash = hex(K.wash); o.wet = hex(K.wet); o.fiber = hex(K.fib); } if (look === 'cyber') { o.tube = hex(K.tube); o.rim = hex(K.rim); } for (const k in o) if (Array.isArray(o[k])) o[k] = o[k].map(r5); return o; });

const json = JSON.stringify(cases);
const swift = `// 由 CheinUI/Checks/questions/node/Order/check.mjs --write 生成，和 cases.json 同一份，不手改。\nenum OrderCases {\n    static let json = #"""\n${json}\n"""#\n}\n`;
if (write) { fs.writeFileSync(file, json + '\n'); fs.writeFileSync(xctest, swift); console.log('已重写 cases.json 和 OrderCases.swift'); }
ok('cases.json 就是原型现在的数', fs.readFileSync(file, 'utf8').trim() === json); ok('XCTest 里的考题就是 cases.json', fs.readFileSync(xctest, 'utf8') === swift);

// ---------- 源码里的数字 ----------
const src = f => fs.readFileSync(path.join(logic, f), 'utf8'), board = src('OrderBoard.swift'), material = src('OrderMaterial.swift'), metal = fs.readFileSync(path.join(ui, 'QZOrder.metal'), 'utf8');
for (const m of looks) {
  const f = board.match(new RegExp(`case \\.${m}: Feel\\(k: ([\\d.]+), c: ([\\d.]+), turn: ([\\d.]+), gap: ([\\d.]+), speed: ([\\d.]+), wait: ([\\d.]+)`))?.slice(1).map(Number), q = T.MAT[m];
  ok(`${m} 的弹簧、缝宽、快慢、停多久`, !!f && [q.k, q.c, q.rot, q.gap, q.vmax, q.wait].every((v, i) => v === f[i]), f?.join(' '));
  const s = material.match(new RegExp(`case \\.${m}: QZOrderMaterial\\(spread: ([\\d.]+), jitter: ([\\d.]+)`))?.slice(1).map(Number); ok(`${m} 横着传开的快慢`, !!s && s[0] === q.lat && s[1] === q.jit, s?.join(' '));
}
const code = { stardust: 0, paper: 1, cyber: 3 }, pickIn = (name, m) => { const l = metal.match(new RegExp(`${name} = ([^,;]+)`))[1]; return +(l.match(new RegExp(`look == ${code[m]} \\? ([\\d.]+)`))?.[1] ?? 0); };
for (const m in code) ok(`着色器里 ${m} 传开的快慢`, pickIn('float spread', m) === T.MAT[m].lat && pickIn('jitter', m) === T.MAT[m].jit);
ok('宠物台词', cases.pet.right.concat(cases.pet.again, cases.pet.wrong).every(l => material.includes(`"${l}"`)));

// ---------- 不判对错 ----------
const uiFiles = fs.readdirSync(ui).map(f => [f, fs.readFileSync(path.join(ui, f), 'utf8')]), strip = s => s.replace(/\/\/.*$/gm, '');
for (const [f, s] of [...uiFiles, ['OrderMaterial.swift', material], ['OrderTrace.swift', src('OrderTrace.swift')]]) if (!/Previews/.test(f)) ok(`${f} 没有本地判对错`, !/isCorrect|answerOrder|index \+ 1 ==|== .*index \+ 1|QZVerdict\(/.test(strip(s)));
ok('大词只在服务器说对以后画', /if isWhole \|\| wordAt >= 0/.test(uiFiles.find(f => f[0] === 'QZOrderSheet.swift')[1]) && (strip(uiFiles.find(f => f[0] === 'QZOrderModel.swift')[1]).match(/wordAt = board\.time/g) || []).length === 1);
ok('界面不发请求、不震动', uiFiles.every(([, s]) => !/URLSession|UIImpactFeedback|sensoryFeedback|CHHaptic|AVAudio/.test(s)));

// ---------- 排版：OrderLayout.swift 照抄一份 ----------
const never = new Set('，。、：；！？」』）》”’…→·%,.;:!?)'), last = new Set('「『（《“‘(');
const measure = (t, s) => [...t].reduce((a, c) => a + (c.charCodeAt(0) < 128 ? .55 : 1) * s, 0);
const wrap = (t, w, s) => { const out = []; let l = ''; for (const c of [...t]) { if (l && !never.has(c) && measure(l + c, s) > w) { const e = l.at(-1); if (last.has(e) && l.length > 1) { out.push(l.slice(0, -1)); l = e + c; } else { out.push(l); l = c; } } else l += c; } if (l) out.push(l); return out; };
function layout(texts, word, look, width, top, bottom) {
  const n = texts.length, W = width - 32, start = top + 62, room = bottom - start, most = { 2: 128, 3: 112, 4: 92, 5: 84, 6: 76 }[n] ?? 72, row = Math.floor(Math.max(24, Math.min(most, room / n)) * 2) / 2;
  const margin = look === 'cyber' ? 18 : look === 'stardust' ? 15 : 10, tx = look === 'cyber' || look === 'stardust' ? 18 : 12, widest = Math.min(150, Math.round(row * n / Math.max(1, Math.min(4, word.length)) * 1.12)); let p;
  for (let s = 21; s >= 12.5 && !p; s -= .5) for (let c = Math.max(88, widest); c >= 88 && !p; c -= 6) { const l = texts.map(t => wrap(t, W - c - margin - tx - 14, s)), m = Math.max(...l.map(x => x.length)); if (!(s > 16.5 && m > 1) && !(s > 14.6 && l.some(x => x.length > 1 && x.at(-1).length < 2)) && m * s * 1.42 + 18 <= row && (m <= 3 || s < 14.6)) p = { s, c, l }; }
  for (let s = 12.5; !p; s -= .5) { const l = texts.map(t => wrap(t, W - 88 - margin - tx - 14, s)); if (Math.max(...l.map(x => x.length)) * s * 1.42 + 6 <= row || s <= 7) p = { s, c: 88, l }; }
  return { W, row, H: row * n, top: Math.round(start + Math.max(0, room - row * n) * .3), size: p.s, column: p.c, lines: p.l, tx, cx: W - margin - p.c / 2 };
}
const line = '这一句写得很长很长，长到要在很窄的手机上折成好几行，也一个字都不能被切掉，更不能压到旁边去';
const sets = { 最短: [['灯又亮了', '她把灯关上', '门铃响了', '楼下有人喊她的名字'], '开门', 150], 最长: [Array.from({ length: 6 }, (_, i) => (i + 1) + line.slice(0, 41)), '一路平安', 220] };
for (const k in sets) for (const w of [375, 393, 402, 440]) {
  let good = true, small = 99, rowMin = 99, why = ''; for (const look of looks) { const [t, word, top] = sets[k], l = layout(t, word, look, w, top, 800); small = Math.min(small, l.size); rowMin = Math.min(rowMin, l.row);
    const e = ['paper', 'survival'].includes(look) ? 7 : 0, checks = { 出底: l.top + l.H + e <= 800 + e && l.top + l.H <= 800, 压到题面: l.top - 40 >= top, 字少了: l.lines.every((x, i) => x.join('') === t[i]), 行太高: l.lines.every(x => x.length * l.size * 1.42 <= l.row), 压到大词: l.lines.flat().every(s => l.tx + measure(s, l.size) <= l.cx - l.column / 2 + 14 + l.size), 点按不够: l.row >= 44, 工具不够: l.column + 20 >= 44, 出右边: l.cx + l.column / 2 <= l.W };
    for (const c in checks) if (!checks[c]) { good = false; why += ` ${look}:${c}`; } }
  ok(`${k} ${w} 宽，四套主题不出界、不重叠、点按够大`, good, `最小字号 ${small}，最矮一条 ${rowMin}${why}`);
}
console.log(`\n${n - bad}/${n} 过`); process.exit(bad ? 1 : 0);
