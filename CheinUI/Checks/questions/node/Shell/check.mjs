// 外壳的数字考题：期望值直接跑原型源码得到，不手抄。
//   node check.mjs --proto <chengyin 的 proto/dice-run 检出目录>            核对
//   node check.mjs --proto <目录> --write                                    重新生成 cases.json 并写进 XCTest
// 只证明「考题 = 原型」和「XCTest 里的考题 = cases.json」，不证明 Swift 对；Swift 要另跑 XCTest。
import fs from 'node:fs'; import path from 'node:path'; import vm from 'node:vm'; import { fileURLToPath } from 'node:url';
const here = path.dirname(fileURLToPath(import.meta.url)), arg = n => { const i = process.argv.indexOf(n); return i < 0 ? null : process.argv[i + 1]; };
const root = arg('--proto'), write = process.argv.includes('--write'); if (!root) { console.error('缺 --proto'); process.exit(2); }
const read = f => fs.readFileSync(path.join(root, 'proto', f), 'utf8'), r4 = v => Math.round(v * 1e4) / 1e4 + 0;
const xctest = path.join(here, '../../../../Sources/L22StoryRun/StoryRunLogic/Tests/SRQuestionsTests/Shell/ShellCases.swift'), file = path.join(here, 'cases.json');

// ---------- 假画布：记下每个字、每条线最后落在哪 ----------
function canvas() {
  let m = [1, 0, 0, 1, 0, 0], g = 1, st = [], p = [], arc = null; const out = { glyphs: [], strokes: [], rects: [], frames: [], arcs: [] };
  const at = (x, y) => [m[0] * x + m[2] * y + m[4], m[1] * x + m[3] * y + m[5]], mul = n => { m = [m[0] * n[0] + m[2] * n[1], m[1] * n[0] + m[3] * n[1], m[0] * n[2] + m[2] * n[3], m[1] * n[2] + m[3] * n[3], m[0] * n[4] + m[2] * n[5] + m[4], m[1] * n[4] + m[3] * n[5] + m[5]]; };
  const c = { out, lineWidth: 1, save() { st.push([m.slice(), g]); }, restore() { [m, g] = st.pop(); }, setTransform() { m = [1, 0, 0, 1, 0, 0]; }, clearRect() {}, translate(x, y) { mul([1, 0, 0, 1, x, y]); }, scale(x, y) { mul([x, 0, 0, y, 0, 0]); }, rotate(a) { mul([Math.cos(a), Math.sin(a), -Math.sin(a), Math.cos(a), 0, 0]); },
    beginPath() { p = []; arc = null; }, moveTo(x, y) { p.push(at(x, y)); }, lineTo(x, y) { p.push(at(x, y)); }, rect() {}, clip() {}, arc(x, y, r) { arc = [x, y, r]; }, stroke() { if (arc) out.arcs.push([...arc, g]); else out.strokes.push({ p, w: c.lineWidth, a: g }); },
    fillRect(x, y, w, h) { out.rects.push([...at(x, y), w, h, g]); }, strokeRect(x, y, w, h) { out.frames.push([...at(x, y), w, h, g]); },
    fillText(t, x, y) { const q = c.q; out.glyphs.push({ i: q.i, c: at(x + q.w / 2, y - q.z * .36), sx: Math.hypot(m[0], m[1]), sy: Math.hypot(m[2], m[3]), r: Math.atan2(m[1], m[0]), a: g }); } };
  Object.defineProperty(c, 'globalAlpha', { get: () => g, set: v => { g = v; } }); return c;
}

// ---------- 跑 entry.js ----------
const JN = { u: { cl: x => x < 0 ? 0 : x > 1 ? 1 : x, mix: (a, b, t) => a + (b - a) * t, el: () => ({ getContext: () => cur, remove() {} }) } }; let cur, frame, clock = 0;
vm.runInNewContext(read('kit/entry.js'), { JN, Math });
const chr = JN.chr; JN.chr = (c, q, ...a) => { c.q = q; chr(c, q, ...a); };
// 四行字，长短不一，每行间隔 34；虚构主题
const LINES = ['灯灭了以后街上', '只剩下脚步声', '她把钥匙放回了', '那扇旧木门上'], glyphs = [];
LINES.forEach((l, ln) => [...l].forEach((ch, j) => glyphs.push({ c: ch, x: 28 + j * 18, w: 18, y: 416 + ln * 34, t: 400 + ln * 34, h: 24, z: 18, ln, a: 1, col: '#fff', f: '18px x', i: glyphs.length })));
const kinds = { spell: [.1, .25, .5, .7, .9, 1.16, 1.21], order: [.1, .3, .5, .8, 1, 1.31], match: [.1, .3, .5, .7, .9, 1.11], sorting: [.1, .3, .6, .8, 1, 1.26], story: [.1, .3, .5, .8, 1, 1.26], choice: [.1, .3, .5, .7, .85, 1.01], image: [.02, .1, .4, .72, .95, 1.21] };
const Y0 = 190, AVOID = '门', enter = {};
const pick = (a, n) => a.length <= n ? a : Array.from({ length: n }, (_, i) => a[Math.round(i * (a.length - 1) / (n - 1))]);
for (const k in kinds) enter[k] = kinds[k].map(t => {
  cur = canvas(); let opened = 0, alive = true; clock = 0; const me = { mat: 'stardust', story: glyphs, y0: Y0, data: { ans: AVOID }, C: { ink: '#fff', acc: '#fff' }, root: { append() {} }, now: () => clock, kick: f => { frame = f; } };
  JN.enter(me, JN.entry[k], () => { opened = 1; }); clock = t; alive = frame(0, clock); const o = cur.out; let gl = o.glyphs, lens = null;
  if (k === 'image') { gl = gl.slice(0, glyphs.length); const a = o.arcs[0], z = o.glyphs[glyphs.length]; lens = [a[0], a[1], a[2], z ? z.sx : null, a[3]].map(v => v == null ? null : r4(v)); }
  gl = gl.filter(q => q.a > .005).sort((a, b) => a.i - b.i); const strokes = o.strokes.map(s => ({ n: s.p.length, w: s.w, a: r4(s.a), p: pick(s.p, 5).map(q => q.map(r4)) }));
  return { t, stage: alive ? opened : 2, n: gl.length, glyphs: pick(gl, 6).map(q => [q.i, ...q.c.map(r4), r4(q.sx), r4(q.sy), r4(q.r), r4(q.a)]), strokes, bars: o.rects.map(q => q.map(r4)), hole: o.frames[0] ? o.frames[0].map(r4) : null, lens };
});
const gait = ['stardust', 'paper', 'survival', 'cyber'].map(m => { const Z = JN.gait(m); return { look: m, t: [.1, .31, .5].map(t => r4(Z.t(t))), blink: !!Z.blink, shake: !!Z.shake }; });

// ---------- core.js 的 read()：成品停在哪 ----------
const core = read('kit/core.js'), grab = (re, s) => { const m = s.match(re); if (!m) throw Error('原型里找不到 ' + re); return m[1]; };
const expr = grab(/top = 112, (rm_ = 844 .*?);\s*void m\.offsetWidth/s, core), replyTop = grab(/me\.txt\.style\.top = (\(o\.text \? top \+ at\.h \* k \+ 24 : top\))/, core);
const reading = [[60, 300, 270, 180, 60], [12, 200, 366, 560, 120], [0, 180, 390, 620, 0], [40, 260, 310, 150, 0], [12, 190, 366, 600, 400]].map(([x, y, w, h, th]) => { const o = { text: th ? 'x' : '' }, at = { x, y, w, h }, W = 390, top = 112; const v = Function('at', 'th', 'top', 'W', 'o', `var ${expr}; return [at.x + dx, at.y + dy, k, ${replyTop}];`)(at, th, top, W, o); return { item: [x, y, w, h], reply: th, x: r4(v[0]), y: r4(v[1]), k: r4(v[2]), top: th ? r4(v[3]) : null }; });

// ---------- buddy.js 的 good()：站在按钮上还是右边 ----------
const buddy = read('run/src/buddy.js'), pe = grab(/const (by0 = clamp\(.*?by = low \? \.5: by0|by0 = clamp\(.*?by = low \? \.5 : by0);/s, buddy);
const pet = [null, 300, 600, 628, 640, 700, 900].map(b => { const y = b == null ? 560 : Math.min(732, b), v = Function('y', 'clamp', `const ${pe}; return [by, low];`)(y, (x, a, c) => Math.min(c, Math.max(a, x))); return { reply: b, scale: r4(v[0]), aside: v[1] }; });

// ---------- 台词和等待：真的跑一遍各题的 pet.js ----------
const cues = {}; for (const k of ['choice', 'image', 'spell', 'order', 'match', 'sorting']) {
  const got = {}, x = { st: { _missed: false } }; vm.runInNewContext(read(`kinds/${k}/pet.js`), { BUDDY: { set: (id, o) => { got.o = o; } }, QUIZ: { DO: {} }, JN: { test: {}, kinds: {}, X: () => x }, PET: {}, DICE: {}, document: {}, ph: () => 0 });
  const w = got.o.wait || {}, ok = w.ok == null ? .64 : w.ok; x.st._missed = true; cues[k] = { ok: [...got.o.ok], ok2: [...got.o.ok2], bad: [...got.o.bad], waitOK: ok, waitOK2: w.ok == null ? .64 : w.ok, waitBad: w.bad == null ? .52 : w.bad }; }

// ---------- core.css、core.js 里的时间 ----------
const css = read('kit/core.css'), num = (re, s) => +grab(re, s), time = { lift: num(/\.jn-o\{[^}]*transition:transform (\.?\d+)s/, css), replyFade: num(/\.jn-r p\{[^}]*transition:opacity (\.\d+)s/, css), buttonFade: num(/\.jn-go\{[^}]*transition:opacity (\.\d+)s/, css), buttonDelay: num(/\.jn-go\{[^}]*transition:opacity \.\d+s (\.\d+)s/, css), endFade: num(/\.jn\.end>:not\(\.jn-o\)\{[^}]*opacity (\.\d+)s/, css), fade: num(/animation:jnin (\.\d+)s/, css), fadeDelay: num(/animation:jnin \.\d+s (\.\d+)s/, css), reply0: num(/transitionDelay = \((\.\d+) \+/, core), replyStep: num(/transitionDelay = \(\.\d+ \+ i \* (\.\d+)\)/, core), wrong: num(/delay == null \? (\.\d+)/, core), landed: num(/JN\.fast \|\| rm\.matches \? 1 : (\d+)\)/, core) / 1000, leave: num(/me\.root\.remove\(\); \}, JN\.fast \? 1 : (\d+)\)/, core) / 1000 };

// ---------- 圆形句号：什么时候换底色、状态栏反不反、「提示」在哪。真的跑 7-dot.js 的 step() 和 tint() ----------
const cover = (() => {
  const any = new Proxy(function () {}, { get: (t, k) => k === Symbol.toPrimitive ? () => 0 : any, apply: () => any, set: () => true }), cls = {}, ph = { classList: { toggle: (n, v) => { cls[n] = !!v; }, remove() {} }, style: { setProperty() {} } };
  const hx = h => [1, 3, 5].map(i => parseInt(h.substr(i, 2), 16)), mx = (a, b, t) => { a = hx(a); b = hx(b); return '#' + a.map((v, i) => ('0' + Math.round(v + (b[i] - v) * t).toString(16)).slice(-2)).join(''); };
  let M; const cl = x => Math.min(1, Math.max(0, x)), T = { sg: (t, a, b) => cl((t - a) / (b - a)), mix: (a, b, k) => a + (b - a) * k, cl, eo: v => 1 - (1 - cl(v)) ** 3, spring() {} };
  vm.runInNewContext(read('kinds/choice/play/7-dot.js'), { JN: { pt: T, u: { el: () => ({ getContext: () => any }), mx, vib() {} }, a: any }, PLAY: m => { M = m; }, document: { getElementById: () => ph }, Math, parseInt });
  // 走一遍：进场换第 0 张；胀破换第 1 张；缩回句号换回主题
  const seen = [], me = Object.assign(Object.create(M), { tint: (g, no) => seen.push(no ? null : g.k), draw() {} }), S = { k: 1, c: 1, mat: 'stardust' }, base = { S, o: [], hs: {}, ht: {}, x: { msg: { textContent: '' } }, mt: '', full: 0, k: 0, lay: {}, rot: { x: 0, v: 0 }, ready: 0 };
  const run = (g, until, setup) => { for (let i = 0; i <= until * 1000; i++) { const t = i / 1000, n = seen.length; setup(g, t); M.step.call(me, g, .001); if (seen.length > n) return t; } return null; };
  const enterAt = run({ ...base, ph: 'in', t: () => 0 }, 2, (g, t) => { g.now = g.T = t; });
  const hit = { ...base, tn: 1, ph: 'hit', pk: { sw: 0 }, good() { this.ph = 'good'; }, finish() {} }; let clock = 0; hit.t = () => clock;
  const burstAt = run(hit, 2, (g, t) => { clock = g.now = t; }), backAt = run(hit, 2, (g, t) => { clock = g.now = t; });
  const bars = []; for (const lt of [false, true]) for (const b of ['#f2f2f0', '#0a0a0a', '#e8531f', '#808080', '#a0a0a0', '#5a5a5a', '#c8b400', '#1d3cff']) { M.tint({ k: 0, S: { mat: 'stardust', ink: b, bg: '#000000', lt }, x: { root: { style: {} } }, v: { style: {} } }); bars.push({ ground: parseInt(b.slice(1), 16), light: lt, flip: cls['cd-inv'] }); }
  const hint = read('kit/core.css').match(/\.jn-h\{position:absolute;left:(\d+)px;top:(\d+)px;min-height:(\d+)px/).slice(1).map(Number), top = +read('kinds/choice/play/7-dot.js').match(/QY = (\d+)/)[1];
  return { enterAt: Math.round(enterAt * 100) / 100, burstAt: Math.round(burstAt * 100) / 100, backAt: Math.round(backAt * 100) / 100, pages: seen, bars, hint, titleTop: top };
})();

// ---------- 三种字和题面底边：core.css 的 font、core.js 的 y0 ----------
const font = re => { const m = css.match(re); if (!m) throw Error('原型里找不到 ' + re); return { size: +m[1], leading: +m[2] }; };
const type = { title: font(/\.jn-q\{[^}]*font:500 ([\d.]+)px\/([\d.]+)/), message: font(/\.jn-m\{[^}]*font:400 ([\d.]+)px\/([\d.]+)/), reply: font(/\.jn-r p\{[^}]*font:400 ([\d.]+)px\/([\d.]+)/), hint: font(/\.jn-h\{[^}]*font:500 ([\d.]+)px\/([\d.]+)/), top: num(/\.jn-q\{[^}]*top:(\d+)px/, css) };
type.replyGap = r4(type.reply.size * num(/\.jn-r p\{margin:0 0 (\.\d+)em/, css));
const y0 = Function('U', 'q', `return ${grab(/me\.y0 = (Math\.ceil\([^;]*\));/, core)};`);
type.bottoms = [1, 2, 3, 4, 5].map(rows => ({ rows, y0: y0({ rect: q => q }, { y: type.top, h: Math.floor(rows * type.title.size * type.title.leading * 64) / 64 }) }));  // 浏览器的长度按 1/64 点往下取

// ---------- 剧情选择的宠物坐哪：真的跑 pet.js 的 floor() ----------
const floors = (() => {
  const body = grab(/(const G = \[748[\s\S]*?return best;)/, read('kinds/story/pet.js')), run = Function('L', 'TALL', 'WIDE', body);
  const row = (x, y, w, h = 20) => [x, y, w, h], page = (n, w, from = 130, step = 28) => Array.from({ length: n }, (_, i) => row(28, from + i * step, w));
  return [[], page(6, 330), page(22, 330), page(22, 200), [...page(14, 330), ...page(8, 120, 522)], [row(28, 700, 334)], [...page(10, 330), row(28, 640, 334)]].map(lines => { const b = run(lines.map(([x, y, w, h]) => [x, x + w, y, y + h]), 112, 114); return { lines, y: b ? r4(b.y) : null, by: b ? r4(b.by) : null }; });
})();

// ---------- 题往下让、宠物缩小、抬头、转身、题面缩小（任务书 a5-18 第一部分）。让位和宠物真的跑原型那几段 ----------
const web = (() => {
  const place = grab(/function place\(\) \{([\s\S]*?)\n/, read('kinds/match/kind.js')).replace(/\}\s*$/, ''), run = Function('G', 'JN', 'can', place);
  const yields = []; for (const [y0, top, row, n] of [[187, 233, 126, 3], [220, 300, 60, 6], [252, 298, 66, 8], [187, 260, 90, 4]]) for (const message of [0, 22, 44, 65, 87]) { const G = { x: { y0, rm: true, msg: { textContent: message ? 'x' : '', offsetHeight: message }, after() {} }, SN: n, H: row, top, dy: 0, oy: 0, sc: 1 }; run(G, {}, { style: {} }); yields.push({ y0, top, row, n, message, y: r4(G.oy), scale: r4(G.sc) }); }
  // 排序、分类：话有几行，题面底边到题要空多少
  const o = read('kinds/order/kind.js'), s = read('kinds/sorting/kind.js'), num1 = grab(/G\.top = Math\.round\((y0 \+ Math\.max\(52, mh \+ 22\))/, o), base = grab(/var y0 = (x\.y0 \+ 10), room/, o), sort = grab(/left, (x\.y0 \+ 18 \+ room\(d, x\.C\.face\)), 806/, s), line = +grab(/L\.length; \}\)\)\) \* ([\d.]+); \}/, s);
  const spare = [3, 4].map(rows => { const mh = rows * line, x = { y0: 200, C: {} }; return { rows, message: mh, order: Function('x', 'mh', `var y0 = ${base}; return ${num1};`)(x, mh) - 200, sorting: Function('x', 'd', 'room', `return ${sort};`)(x, null, () => mh) - 200 }; });
  // 连线的 pet.js：真的跑 spot() 和 onok()
  const waits = []; let small = null, kind = null, g = null; const sets = [], P = { p: { el: { classList: { toggle: (c, v) => { small = v; } } }, a: { set: (...a) => sets.push(a) } } }, x = { ph: 'read' };
  vm.runInNewContext(read('kinds/match/pet.js'), { BUDDY: { set: (id, v) => { kind = v; } }, QUIZ: { DO: {} }, PET: P, DICE: { still: () => false }, JN: { X: () => x, test: { match: { G: () => g } } }, setTimeout: (f, ms) => { waits.push(ms); f(); } });
  const spots = [[1, 590], [3, 590], [3, 625], [3, 640], [2, 660]].map(([lines, top]) => { g = { S: [{ slot: 2, i: 2 }], N: 3, SN: 3, F: { l: [[], [], ['x'], [], [], Array(lines).fill('x')], lh: 22 }, H: 70, sc: 1, top, oy: 0 }; const v = kind.spot(), lowest = top + 2.5 * 70 + lines * 11; return { lowest, right: v.right, bottom: v.bottom, scale: small ? +grab(/\.pt\.mt-s\{scale:(\.\d+)\}/, read('kinds/match/pet.css')) : +grab(/by-bad \.scr>\.pt\{--by:(\.\d+)/, read('run/src/run.css')) }; });
  kind.onok(P.p, x, true); kind.onok(P.p, x, false);
  const good = n => +grab(new RegExp(`p\\.a\\.set\\('${n}', (\\d+)\\)`), buddy) / 1000, look = read('kinds/order/pet.js');
  return { yields, spare, spots, turn: { first: waits[0] / 1000, again: waits[1] / 1000, act: sets[0][0], seconds: sets[0][1] / 1000 }, walk: good('walk'), cheer: good('cheer'), talk: good('talk'), lookEvery: +grab(/set\('idle', 1500\); \} \}, (\d+)\)/, look) / 1000, lookOnly: /!g\.over \|\| tight\(g\)\) return/.test(look),
    tight: { size: +grab(/\.so-q\{font-size:([\d.]+)px/, read('kinds/sorting/pet.css')), leading: +grab(/\.so-q\{[^}]*line-height:([\d.]+)/, read('kinds/sorting/pet.css')), space: +grab(/tight = L\.gap < (\d+)/, s) }, origin: grab(/transform-origin:(\d+)% 100%/, read('run/site/pet.css')) / 100, shift: +grab(/\.pt__cv\{[^}]*left:-(\d+)px/, read('run/site/pet.css')) };
})();

const text = JSON.stringify({ questionBottom: Y0, avoid: AVOID, lines: LINES, enter, gait, reading, pet, cues, time, cover, type, floors, web }), swift = `// 由 CheinUI/Checks/questions/node/Shell/check.mjs --write 生成，不手改。和同目录的 cases.json 是同一份。\nenum ShellCases {\n    static let json = #"""\n${text}\n"""#\n}\n`;
if (write) { fs.writeFileSync(file, text + '\n'); fs.writeFileSync(xctest, swift); console.log('已写入 cases.json 和 ShellCases.swift'); }
let bad = 0; const ok = (n, v) => { console.log((v ? 'ok   ' : 'FAIL ') + n); if (!v) bad++; };
for (const k in enter) ok(`进场 ${k}：${enter[k].length} 个时刻，阶段 ${enter[k].map(f => f.stage).join('')}`, enter[k].at(-1).stage === 2 && enter[k].some(f => f.n > 0));
ok(`停放 ${reading.length} 组、站位 ${pet.length} 组、台词 ${Object.keys(cues).length} 种、时间 ${Object.keys(time).length} 个`, Object.values(time).every(Number.isFinite) && reading.every(q => Number.isFinite(q.x + q.y + q.k)));
ok(`句号换底色：进场 ${cover.enterAt} 秒、胀破 ${cover.burstAt} 秒、换回 ${cover.backAt} 秒；状态栏 ${cover.bars.length} 种底`, JSON.stringify(cover.pages) === '[0,1,null]' && cover.enterAt === .9 && cover.burstAt === .3 && cover.backAt === 1.75 && cover.bars.some(b => b.flip) && cover.bars.some(b => !b.flip));
ok('cases.json = 原型源码现跑的结果', fs.readFileSync(file, 'utf8') === text + '\n'); ok('ShellCases.swift = cases.json', fs.readFileSync(xctest, 'utf8') === swift);
// ---------- 源码里的守则 ----------
const app = path.join(here, '../../../../Sources/L22StoryRun'), src = d => fs.existsSync(d) ? fs.readdirSync(d).filter(f => f.endsWith('.swift')).map(f => [f, fs.readFileSync(path.join(d, f), 'utf8')]) : [];
const logic = src(path.join(app, 'StoryRunLogic/Sources/SRQuestions/Shell')), ui = src(path.join(app, 'Questions/Shell'));
ok('纯逻辑只引 Foundation、SRCore、SRSkins', logic.every(([, s]) => [...s.matchAll(/^import (\w+)/gm)].every(m => ['Foundation', 'SRCore', 'SRSkins'].includes(m[1]))));
ok('界面不联网、不直接震动', ui.every(([, s]) => !/URLSession|UIImpactFeedback|UINotificationFeedback|sensoryFeedback/.test(s)));
ok(`字：题面 ${type.title.size}/${type.title.leading}，一行到五行题从 ${type.bottoms.map(b => b.y0).join('、')} 起`, type.bottoms[0].y0 === 155 && type.bottoms[1].y0 === 187);
ok(`剧情选择的宠物 ${floors.length} 组：${floors.map(f => f.y == null ? '不来' : `${f.y}×${f.by}`).join('，')}`, floors.some(f => f.y == null) && floors.some(f => f.y === 748) && floors.some(f => f.y != null && f.y !== 748));
// 各题自己的台词就是 pet.js 那几句；外壳不再另抄一份
{ const dir = path.join(app, 'StoryRunLogic/Sources/SRQuestions'), where = { choice: ['Choice/Bamboo/ChoiceBambooPaint.swift', 'Choice/Dot/ChoiceDotPaint.swift'], image: ['Image/ImageScene.swift'], spell: ['Spell/SpellDesk.swift'], order: ['Order/OrderMaterial.swift'], match: ['Match/MatchDesk.swift'], sorting: ['Sorting/SortingMaterial.swift'] }, list = a => '[' + a.map(x => JSON.stringify(x)).join(', ') + ']';
  for (const k in where) for (const f of where[k]) { const s = fs.readFileSync(path.join(dir, f), 'utf8'), q = cues[k]; ok(`${f} 的台词和等待 = kinds/${k}/pet.js`, s.includes('right: ' + list(q.ok)) && s.includes('rightAfterMiss: ' + list(q.ok2)) && s.includes('wrong: ' + list(q.bad)) && s.includes(`waitRight: ${q.waitOK}, waitWrong: ${q.waitBad}`)); }
  ok('外壳没有另抄台词', [...logic, ...ui].every(([, s]) => !Object.values(cues).some(q => [...q.ok, ...q.ok2, ...q.bad].some(t => s.includes(t))))); }
const has = (f, ...words) => { const s = [...logic, ...ui].find(q => q[0] === f)[1]; return words.every(w => s.includes(w)); }, ring = fs.readFileSync(path.join(app, 'StoryRunLogic/Sources/SRQuestions/Choice/Dot/ChoiceDotRing.swift'), 'utf8');
ok('ShellCover.swift 用的就是这几个数', has('ShellCover.swift', `enterAt = ${cover.enterAt}, burstAt = ${cover.burstAt}`, 'l > 0.62', 'l < 0.4') && ring.includes(`? 0.1 : ${cover.backAt}) { stage = .seal`));
ok('句号那版外壳不画题面和回应，上沿不加题面高度', has('QZQuestionScreen.swift', 'if !isCovered { title }', '!text.isEmpty, !isCovered', 'isCovered ? layout.questionTop : layout.questionBottom'));
for (const w of [375, 393, 402, 440]) { const safe = 47, hint = [62, safe + 3, 44], line = safe + 75 - 18, title = safe + 65, retry = 28 + 16 * 2 + 16 * 5.4; ok(`${w} 宽：提示、再交一次、冷却线、题面不叠`, cover.hint.join() === hint.join() && cover.titleTop === title && hint[1] + 44 <= line && line + 2 <= title && hint[0] + 48 <= w - retry); }
// ---------- a5-18 第一部分：同一套算法在 node 里再走一遍，和原型跑出来的比 ----------
const logicFile = f => logic.find(q => q[0] === f)[1];
{ const target = (b, asked, message, screen) => { if (!(message > 0) || (b.two && message <= 44.5)) return { y: 0, scale: 1 }; const y = Math.max(0, asked + 10 + message + b.gap - b.top); if (y <= .5) return { y: 0, scale: 1 }; const tall = b.bottom - b.top, room = screen - 18 - b.top - y; return { y, scale: tall > room ? Math.max(.7, room / Math.max(1, tall)) : 1 }; };
  const off = web.yields.filter(c => { const t = target({ top: c.top, bottom: c.top + c.n * c.row, gap: 20 }, c.y0, c.message, 844); return Math.abs(t.y - c.y) > .01 || Math.abs(t.scale - c.scale) > .001; });
  ok(`题往下让 = 连线的 place()：${web.yields.length} 组，最多让 ${Math.max(...web.yields.map(c => c.y))}，最小缩到 ${Math.min(...web.yields.map(c => c.scale))}`, !off.length && web.yields.some(c => c.y > 0) && web.yields.some(c => c.scale < 1));
  ok(`排序、分类空出来的和网页一样：${web.spare.map(c => `${c.rows} 行 ${c.order}、${c.sorting}`).join('；')}`, web.spare.every(c => c.order === 10 + c.message + 22 && c.sorting === 10 + c.message + 8) && has('ShellYield.swift', 'gap: 22, hasRoomForTwo: false', 'gap: 8)', 'gap: 20, hasRoomForTwo: false', 'screen - 18 - box.top - y', 'max(0.7,'));
  const clear = (lowest, screen) => { const s = { bottom: 0, scale: .9, sink: 46 }; if (screen - lowest < 46) s.scale = .54; const over = lowest - (screen - s.bottom - (96 - s.sink) * s.scale); if (over > 0) s.sink += over / s.scale; return s; }, top = (s, h) => h - s.bottom - (96 - s.sink) * s.scale;
  ok(`宠物缩小：${web.spots.map(s => `底下 ${844 - s.lowest} → ${s.scale}`).join('，')}；头顶都不过最后一行字`, web.spots.every(s => clear(s.lowest, 844).scale === s.scale && top(clear(s.lowest, 844), 844) >= s.lowest - 1e-9 && s.right === 4 && s.bottom === 0) && has('ShellPet.swift', 'tightRoom = 46.0, tightScale = 0.54'));
  ok(`宠物站的那一点和网页一样（绕 ${web.origin * 100}% 缩，图往左 ${web.shift}）`, [.44, .54, .72, .9, 1].every(k => Math.abs((150 * (1 - web.origin) + (web.shift - 150 * (1 - web.origin)) * k) - (18 + 8 * k)) < 1e-9) && has('ShellPet.swift', 'right + 18 + 8 * scale') && has('QZQuestionScreen.swift', 'x: dx - spot.edge')); }
ok(`抬头：排序才有，每 ${web.lookEvery} 秒看一眼`, web.lookOnly && has('ShellPet.swift', `lookUpDelay = ${web.lookEvery}`) && has('QZQuestionModel.swift', 'if event == .touched { petLooksUp() }', 'canLookUp: question.body.kind == .order && !place.isTight'));
ok(`转身：欢呼 ${web.cheer} 秒，开始后 ${web.turn.first} 秒（试过才对的 ${web.turn.again}）换 ${web.turn.act}，看 ${web.turn.seconds} 秒`, web.turn.act === 'walkq' && Math.abs(web.turn.first - web.cheer - .1) < 1e-9 && Math.abs(web.turn.again - web.talk - .1) < 1e-9 && web.turn.seconds === 1.3 && has('ShellPet.swift', `first ? ${web.cheer} : ${web.talk}`, 'sayAt + long + 0.1, act: .walkq', 'sayAt + long + 1.4, act: .idle', `at: ${web.walk}, act: .idle`));
ok(`分类太满（不到 ${web.tight.space} 点）题面 ${web.tight.size}/${web.tight.leading}`, has('ShellType.swift', `tightTitle = QZShellType(size: ${web.tight.size}, leading: ${web.tight.leading})`, `< ${web.tight.space} - 1e-6`) && has('QZQuestionScreen.swift', 'type: titleType'));
ok('答错的话写全，不垫底色，手按着时不动', (() => { const v = ui.find(q => q[0] === 'QZQuestionScreen.swift')[1], fb = v.slice(v.indexOf('private var feedback'), v.indexOf('private var hintButton')), words = fb.slice(fb.indexOf('QZShellText(text: text')); return !fb.includes('lineLimit') && !/\.background\((?!GeometryReader)/.test(words) && v.includes('isHeld: (isPressing || shell.isDragging)') && logicFile('ShellYield.swift').includes('isHeld || now == goal ? nil'); })());
// ---------- 接线：只看源码写没写，不证明能编译 ----------
const view = f => fs.readFileSync(path.join(app, 'Questions', f), 'utf8');
for (const f of ['Spell/QZSpellView.swift', 'Image/QZImageView.swift', 'Story/QZStoryView.swift']) ok(`${f} 能动了才报准备好`, /onChange\(of: model\.isReady\) \{[^}]*if model\.isReady \{ ready\?\(\) \}/.test(view(f)));
ok('选图还在下载也算准备好', view('Image/QZImageView.swift').includes('isDownloading { ready?() }'));
ok('没报准备好就算坏，找回来的那一份先不等', has('QZQuestionBody.swift', 'case .choice, .image, .spell, .story: return false') && has('QZQuestionModel.swift', '!shell.isRestored || QZShell.putsBack'));
ok('剧情选择的字走环境值，外壳不写', has('QZQuestionScreen.swift', '.environment(\\.qzStoryHint, shell.storyHint(model.now))', 'shell.feedback(model.now)'));
ok('外壳的字号都从 ShellType.swift 来', has('ShellType.swift', ...['title', 'message', 'reply', 'hint'].map(k => `${k} = QZShellType(size: ${type[k].size}, leading: ${type[k].leading})`)) && !/font\((20|14\.5|16\.5|14),/.test(view('Shell/QZQuestionScreen.swift')));
// 小屏上宠物压不压最底下那个圆：照验收二量的宠物外框算
{ const spot = (screen, bottom) => -6 + Math.min(0, screen - bottom - 44); ok('667 高的屏宠物低 24，别的屏不变', spot(667, 647) === -30 && [812, 844, 852, 956].every(h => spot(h, h - 44) === -6) && has('ShellPet.swift', 's.bottom += min(0, screen - bottom - 44)')); }
ok('没有写死宠物名', [...logic, ...ui].every(([, s]) => !s.replace(/\/\/.*$/gm, '').includes('阿蓬')));
console.log(bad ? `${bad} 项没过` : '全部通过'); process.exit(bad ? 1 : 0);
