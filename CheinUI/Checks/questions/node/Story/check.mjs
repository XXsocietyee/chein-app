// 剧情选择的数字考题：期望值直接跑原型源码得到，不手抄。
//   node check.mjs --proto <chengyin 的 proto/dice-run 检出目录> [--write]
// --write 重新生成 cases.json 并写进 XCTest。只证明「考题 = 原型」和「XCTest 里的 = cases.json」，不证明 Swift 对。
import fs from 'node:fs'; import path from 'node:path'; import vm from 'node:vm'; import { fileURLToPath } from 'node:url';
import { mapOf, fieldOf, cellOf, inkTable, toneOf, pageOf, SOFT, WET } from './port.mjs';
const here = path.dirname(fileURLToPath(import.meta.url)), arg = n => { const i = process.argv.indexOf(n); return i < 0 ? null : process.argv[i + 1]; };
const root = arg('--proto'), write = process.argv.includes('--write'); if (!root) { console.error('缺 --proto'); process.exit(2); }
const read = f => fs.readFileSync(path.join(root, 'proto', f), 'utf8'), r4 = v => Math.round(v * 1e4) / 1e4 + 0, app = path.join(here, '../../../../Sources/L22StoryRun'), logic = path.join(app, 'StoryRunLogic');
const xctest = path.join(logic, 'Tests/SRQuestionsTests/Story/StoryDeskCases.swift'), file = path.join(here, 'cases.json');
let bad = 0; const ok = (name, good) => { if (!good) bad++; console.log(`${good ? 'ok  ' : 'FAIL'} ${name}`); };

// ---------- 原型：kind.js 的 hand()（每个字的大小、高低、斜度）和 field() ----------
const core = read('kit/core.js'), U = vm.runInNewContext(`(function(){${core.slice(core.indexOf('var U = JN.u = {'), core.indexOf('// ---- 声音')).replace('var U = JN.u =', 'var P,JN={},U=')};return U;})()`, { Math, Float32Array });
let log = []; const pen = () => { let now = {}; return { canvas: {}, set font(v) { now.font = parseFloat(v.replace(/^\d+ (?=\d)/, '')); }, measureText: t => ({ width: now.font * 0.55 * t.length }), save() { now = {}; }, restore() {}, scale() {}, translate(x, y) { now.x = x; now.y = y; }, rotate(a) { now.turn = a; }, fillText(c) { log.push([c, now.x, now.y - 12, now.font, now.turn]); }, getImageData: () => ({ data: [] }) }; };
U.el = () => { const p = pen(); return { getContext: () => p, classList: {} }; };
const src = read('kinds/story/kind.js').replace('JN.story = {', 'JN.probe = { hand: hand, run: run, place: place, field: function (z, t) { Z = z; gl = new Proxy({}, { get: function () { return function () {}; } }); field(t); return FD; }, use: function (z) { Z = z; }, page: function (s, id, prev) { bake = keys = function () {}; Z = { x: { C: { face: "x" }, data: { s: s } } }; Z.z = fit(); Z.m = make(id, Z.z); Z.prev = prev ? run("p", prev, Z.z.o, Z.z.o * 1.42, "x", 400, 1) : null; lay(""); return { size: Z.z.o, runs: Z.runs }; }, sound: function (z, c, was, p, now) { Z = z; sound(.5, c, was, p, now); } }; JN.story = {'); if (!src.includes('JN.probe')) throw Error('原型变了，接不进去');
const JN = { u: U, a: {}, kind() {}, find: () => null }; vm.runInNewContext(src, { JN, Math, Uint8Array, Float32Array, Array, Object, Intl, Proxy, String, document: {}, window: {} });
const strokes = [['“坐一会儿吧”，把椅子推过去\n再坐 3 分钟', 20.5], ['在墨点旁边写上一个名字', 28]].map(([text, size]) => { JN.probe.use({ cy: false }); const r = JN.probe.run('o', text, size, size * 1.42, 'x', 400, 1); log = []; JN.probe.hand(r); return { text, size, list: log.map(([c, ...n]) => [c, ...n.map(r4)]) }; });

// 一页：两行正文、两行的一句（写到第二行）、另一句（退掉六成）。停顿和时间都取二进制里除得尽的数，两边不会差最后一位
const page = () => { const P = JN.probe, b = P.run('b', '前两样是一把椅子\n一盏灯', 16, 16 * 1.68, 'x', 400), o = P.run('o', '在墨点旁边写上\n一个名字', 20.5, 20.5 * 1.42, 'x', 400, 1), n = P.run('o', '蹲下来，问它想不想留下', 20.5, 20.5 * 1.42, 'x', 400, 1);
  P.place(b, 122); P.place(o, 230.5); P.place(n, 310.25); b.s = 100; o.s = 170; n.s = 24; n.gone = 0.625; for (const r of [b, o, n]) for (let i = 0; i < r.dw.length; i++) { r.dw[i] = (i % 9) / 8; r.tw[i] = (i % 13) / 4; } return [b, o, n]; };
const hash = a => { let s = 0; for (let i = 0; i < a.length; i++) s = (s + a[i] * (i % 251 + 1)) % 1000000007; return s; }, now = 3.25, ex = 11;
let far = 0; const fields = Object.keys(SOFT).map(look => { const runs = page(), map = mapOf(runs, 390), f = fieldOf(runs, map, look, now, ex, SOFT[look], WET[look]), F = JN.probe.field({ mat: look, cy: look === 'cyber', runs, ex }, now);
  for (let y = 0; y < map.rows; y++) for (let x = 0; x < 195; x++) { const c = cellOf(f, x, y), Y = y + map.top / 2; for (let j = 0; j < 4; j++) far = Math.max(far, Math.abs(c[j] - F[(Y * 195 + x) * 4 + j])); }
  const at = [[14, 26], [30, 30], [70, 26], [16, 74], [60, 74], [30, 88], [90, 88], [20, 110], [100, 112], [40, 80]]; return { look, bytes: f.bytes.length, hash: hash(f.bytes), cells: at.map(([x, y]) => [x, y, ...F.slice(((y + map.top / 2) * 195 + x) * 4, ((y + map.top / 2) * 195 + x) * 4 + 4)]) }; });
ok(`小数据拼回去 = 原型 field() 画的那张图，最多差 ${far.toFixed(2)}/255`, far < 1.6);
const { printScale, ...map } = mapOf(page(), 390);
// 一页怎么排：小标题、正文、选项各在哪，直接跑原型的 fit() 和 lay()
const said = '在墨点旁边写上一个名字', two = ['把门留着，等她自己来拿', '抱上录音机，给她送过河去'], car = '搬东西的车就要到了。录音机还放在窗台上，你打算怎么办？', pages = [['有小标题', { t: '还有十分钟', b: car, o: two }, ''], ['只有一个选项', { t: '还有十分钟', b: car, o: [two[0]] }, ''], ['没有小标题', { t: '', b: car, o: two }, ''], ['接着上一句', { t: '第二样', b: car, o: two }, said], ['只有一个选项，接着上一句', { t: '', b: car, o: [two[1]] }, said]].map(([name, s, prev]) => {
  const e = { t: '', b: '', e: 1, o: [] }, all = { b: { ...s, e: 0, o: s.o.map(t => [t, 'e']) }, e }; if (prev) all.a = { t: '', b: '', e: 0, o: [[prev, 'b']] }; const w = JN.probe.page(all, 'b', prev), lead = { t: 1.5, b: 1.68, o: 1.42, p: 1.42 };
  const mine = pageOf(s, prev, (k, t, z) => JN.probe.run(k, t, z, z * lead[k], 'x', 400, k === 'b' ? 0 : 1).h, 122, 800), ys = w.runs.map(r => r4(r.y)); ok(`排版「${name}」= 原型：${ys.join('、')}`, mine.size === w.size && mine.ys.length === ys.length && mine.ys.every((y, i) => Math.abs(y - ys[i]) < 0.001)); return { name, title: s.t, text: s.b, options: s.o, previous: prev, size: w.size, ys, lines: w.runs.map(r => r.lines.map(l => l.cs.map(c => c.c).join(''))) }; });
// 每写一个字震多少：跑原型的 sound()
const buzz = Object.fromEntries(Object.keys(SOFT).map(look => { const hits = []; U.vib = v => hits.push(v); Object.assign(JN.a, { rub() {}, tock() {} }); const r = JN.probe.run('o', said, 28, 28 * 1.42, 'x', 400, 1); r.lines[0].y = 0; for (let s = 0; s < r.L; s += 4) { const was = r.s; r.s = Math.min(r.L, s + 4); JN.probe.sound({ mat: look, cy: look === 'cyber', x: { rm: true } }, r, was, [0, 0], 0); } return [look, hits]; }));
ok(`每写一个字震一下：末世 ${buzz.survival[0]}、城市 ${buzz.cyber[0]}，各 ${said.length} 下；纸本、星尘不震`, buzz.survival.join() === Array(said.length).fill(4).join() && buzz.cyber.join() === Array(said.length).fill(3).join() && !buzz.paper.length && !buzz.stardust.length);
const at = [0, 16, 32, 64, 96, 128, 160, 192, 224, 255], pick = c => { const t = inkTable(toneOf(c)); return at.map(i => t[i]); }, ink = { at, option: pick([0, 1, 0]), hand: pick([1, 1, 1]), body: pick([1, 0, 0]) };
ok(`灰边：选项和手写提亮，正文只薄一点（128 → ${ink.option[5]}、${ink.hand[5]}、${ink.body[5]}）`, ink.hand[5] > ink.option[5] && ink.option[5] > 160 && ink.body[5] < 128);
const made = { strokes, now, spread: ex, map, fields, pages, ink, ticks: Object.fromEntries(Object.entries(buzz).map(([k, v]) => [k, v.length])) };


const text = JSON.stringify(made), swift = `// 由 CheinUI/Checks/questions/node/Story/check.mjs --write 生成，不手改。和同目录的 cases.json 是同一份。\nenum StoryDeskCases {\n    static let json = #"""\n${text}\n"""#\n}\n`;
if (write) { fs.writeFileSync(file, text + '\n'); fs.writeFileSync(xctest, swift); }
ok(`cases.json = 原型源码现跑的结果（${strokes.reduce((n, s) => n + s.list.length, 0)} 个字、${fields.length} 种材料）`, fs.existsSync(file) && fs.readFileSync(file, 'utf8').trim() === text);
ok('StoryDeskCases.swift = cases.json', fs.existsSync(xctest) && fs.readFileSync(xctest, 'utf8') === swift);


const load = f => fs.readFileSync(f, 'utf8'), list = d => fs.readdirSync(d).filter(f => f.endsWith('.swift')).map(f => [f, load(path.join(d, f))]), pure = list(path.join(logic, 'Sources/SRQuestions/Story')), ui = list(path.join(app, 'Questions/Story')), code = s => s.replace(/\/\/.*$/gm, ''), product = [...pure, ...ui.filter(([f]) => f !== 'QZStoryPreviews.swift')];
const metal = load(path.join(app, 'Questions/Story/QZStory.metal')), find = f => pure.find(([n]) => n === f)[1], view = ui.find(([f]) => f === 'QZStoryView.swift')[1], art = ui.find(([f]) => f === 'QZStoryArt.swift')[1];
ok('四套主题各有一个着色器', Object.keys(SOFT).every(l => metal.includes(`half4 qz_story_${l}(`)));
// 着色器读的每一格，Swift 都按同样的次序放
const put = [...find('StoryChoicePlate.swift').matchAll(/put\((\d+), \[(.*)\]\)/g)].map(m => { let n = 1, d = 0; for (const c of m[2]) { if ('([{'.includes(c)) d++; else if (')]}'.includes(c)) d--; else if (c === ',' && !d) n++; } return [+m[1], n]; }), have = new Set(put.flatMap(([a, n]) => Array.from({ length: n }, (_, i) => a + i)));
const want = [...metal.matchAll(/\bu\[(\d+)\]/g)].map(m => +m[1]).filter(i => i < 26); ok(`着色器读的 ${new Set(want).size} 格 Swift 都放了，不重不漏`, want.every(i => have.has(i)) && put.reduce((s, [, n]) => s + n, 0) === have.size && have.size === 26);
ok('颜色的次序：底、字、重墨、金、灯管、提示', /ground.*ink.*deep.*gild.*neon.*gild\.mixed\(skin\.ink, 0\.25\)/.test(art) && Object.keys(SOFT).every(l => new RegExp(`qz_story_${l}\\(float2 at, half4 color, QZ_IN, half4 cb, half4 ci, half4 ck, half4 ca, half4 cn, half4 ch\\)`).test(metal)));
ok('纯逻辑只引 Foundation、SRCore、SRSkins', pure.every(([, s]) => [...s.matchAll(/^import (\w+)/gm)].every(m => ['Foundation', 'SRCore', 'SRSkins'].includes(m[1]))));
ok('界面不联网、不直接震动、不放声音', ui.every(([, s]) => !/URLSession|UIImpact|UINotificationFeedback|CoreHaptics|sensoryFeedback|AVAudio/.test(s)));
ok('没有写死宠物名', product.every(([, s]) => !/阿蓬|豆芽|咕嘟|麻薯|绵绵/.test(s)));
ok('源码里没有本地判对错', product.every(([, s]) => !/QZVerdict\(\.(right|wrong|step|ended)/.test(code(s))) && product.flatMap(([, s]) => code(s).match(/QZVerdict\(/g) || []).length === 1);
ok('自己画字的地方都写明简体中文', (art.match(/kCTFontAttributeName/g) || []).length === (art.match(/kCTLanguageAttributeName as String\): QZStoryPlate\.language/g) || []).length && find('StoryChoicePlate.swift').includes('language = "zh-Hans"'));
ok('字迹的范围从环境里拿，读和存都带着', (view.match(/@Environment\(\\\.qzStoryScope\)/g) || []).length === 2 && !/QZStoryMemory\.record\(question\.id\)/.test(view));
ok('统一的签名和 keepsakeTop 都在', ['public init(question: QZQuestion, phase: QZSession.Phase, context: QZContext, onEvent: @escaping (QZEvent) -> Void)', 'public init(question: QZQuestion, answer: QZPayload, context: QZContext)', 'static func keepsakeTop(question: QZQuestion, context: QZContext, scope: String) -> Double?', 'public static let petCue: QZPetCue'].every(s => view.includes(s)));
console.log(bad ? `有 ${bad} 处不对` : '全部通过'); process.exit(bad ? 1 : 0);
