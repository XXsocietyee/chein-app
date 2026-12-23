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

const text = JSON.stringify({ questionBottom: Y0, avoid: AVOID, lines: LINES, enter, gait, reading, pet, cues, time }), swift = `// 由 CheinUI/Checks/questions/node/Shell/check.mjs --write 生成，不手改。和同目录的 cases.json 是同一份。\nenum ShellCases {\n    static let json = #"""\n${text}\n"""#\n}\n`;
if (write) { fs.writeFileSync(file, text + '\n'); fs.writeFileSync(xctest, swift); console.log('已写入 cases.json 和 ShellCases.swift'); }
let bad = 0; const ok = (n, v) => { console.log((v ? 'ok   ' : 'FAIL ') + n); if (!v) bad++; };
for (const k in enter) ok(`进场 ${k}：${enter[k].length} 个时刻，阶段 ${enter[k].map(f => f.stage).join('')}`, enter[k].at(-1).stage === 2 && enter[k].some(f => f.n > 0));
ok(`停放 ${reading.length} 组、站位 ${pet.length} 组、台词 ${Object.keys(cues).length} 种、时间 ${Object.keys(time).length} 个`, Object.values(time).every(Number.isFinite) && reading.every(q => Number.isFinite(q.x + q.y + q.k)));
ok('cases.json = 原型源码现跑的结果', fs.readFileSync(file, 'utf8') === text + '\n'); ok('ShellCases.swift = cases.json', fs.readFileSync(xctest, 'utf8') === swift);
// ---------- 源码里的守则 ----------
const app = path.join(here, '../../../../Sources/L22StoryRun'), src = d => fs.existsSync(d) ? fs.readdirSync(d).filter(f => f.endsWith('.swift')).map(f => [f, fs.readFileSync(path.join(d, f), 'utf8')]) : [];
const logic = src(path.join(app, 'StoryRunLogic/Sources/SRQuestions/Shell')), ui = src(path.join(app, 'Questions/Shell'));
ok('纯逻辑只引 Foundation、SRCore、SRSkins', logic.every(([, s]) => [...s.matchAll(/^import (\w+)/gm)].every(m => ['Foundation', 'SRCore', 'SRSkins'].includes(m[1]))));
ok('界面不联网、不直接震动', ui.every(([, s]) => !/URLSession|UIImpactFeedback|UINotificationFeedback|sensoryFeedback/.test(s)));
ok('没有写死宠物名', [...logic, ...ui].every(([, s]) => !s.replace(/\/\/.*$/gm, '').includes('阿蓬')));
console.log(bad ? `${bad} 项没过` : '全部通过'); process.exit(bad ? 1 : 0);
