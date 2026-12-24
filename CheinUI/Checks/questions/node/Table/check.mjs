// 证据表：排版、手和状态、节奏。期望值从小程序的真代码现算：
//   node check.mjs [--chengyin <目录>] [--write]     没有 chengyin 就用存下的 cases.json
// 走的是 port.mjs（照 Swift 抄的 JS）；同一份期望值也写进 XCTest（Tests/SRQuestionsTests/Table/TableCases.swift），Swift 要另跑。
import fs from 'node:fs'; import path from 'node:path'; import crypto from 'node:crypto'; import { createRequire } from 'node:module'; import { fileURLToPath } from 'node:url';
import * as P from './port.mjs';
const here = path.dirname(fileURLToPath(import.meta.url)), logic = path.resolve(here, '../../../../Sources/L22StoryRun/StoryRunLogic'), arg = n => { const i = process.argv.indexOf(n); return i < 0 ? null : process.argv[i + 1]; };
const home = path.resolve(arg('--chengyin') ?? path.resolve(here, '../../../../../../chengyin')), write = process.argv.includes('--write'), file = path.join(here, 'cases.json');
let bad = 0, n = 0; const say = (ok, name, why = '') => { n++; if (!ok) bad++; console.log(`${ok ? '过' : '不过'}\t${name}${why ? '\t' + why : ''}`); };
const measure = (t, z) => [...String(t)].reduce((s, c) => s + (c.charCodeAt(0) < 128 ? .55 : 1) * z, 0), near = (a, b) => Math.abs(a - b) < 1e-6;
/** 逐项比，数字差在百万分之一以内；回第一处不一样的 */
function diff(a, b, at = '') { if (typeof a === 'number' && typeof b === 'number') return near(a, b) ? '' : `${at} ${a} / ${b}`; if (a && b && typeof a === 'object' && typeof b === 'object') { const ks = new Set([...Object.keys(a), ...Object.keys(b)]); for (const k of ks) { const d = diff(a[k], b[k], `${at}.${k}`); if (d) return d; } return ''; } return a === b ? '' : `${at} ${JSON.stringify(a)} / ${JSON.stringify(b)}`; }
const near6 = v => JSON.parse(JSON.stringify(v, (_, x) => (typeof x === 'number' ? Math.round(x * 1e7) / 1e7 : x)));

const S = [...'那天夜里最后一班船靠岸的时候码头上只剩下一个抱着录音机等人的姑娘灯还亮着没有人答应'], cut = (c, k) => Array.from({ length: c }, (_, i) => S[(i + k) % S.length]).join('');
const TABLES = {
  short: { columns: ['来的人', '哪天', '说丢了什么'], rows: [['守桥人', '周一', '一只手套'], ['卖花的', '周三', '半张船票'], ['画家', '周四', '一把伞'], ['阿禾', '周六', '一盘录音带'], ['送信的', '周日', '一枚邮票']].map((cells, i) => ({ id: 'r' + (i + 1), cells })), rules: [{ k: '①', t: '周一闭馆，没人来过' }, { k: '②', t: '她坐的是周六的末班船' }, { k: '③', t: '她丢的东西会出声' }] },
  long: { columns: [0, 1, 2, 3, 4].map(i => cut(12, i * 3)), rows: Array.from({ length: 12 }, (_, r) => ({ id: 'r' + (r + 1), cells: [0, 1, 2, 3, 4].map(i => cut(24, r * 5 + i * 7)) })), rules: Array.from({ length: 6 }, (_, i) => ({ k: `规${i + 1}`, t: cut(30, i * 4) })) },
  bare: { columns: ['「什么」', '12:30 的船'], rows: [{ id: 'a', cells: ['', '2026-12-24，有；没有——也许'] }, { id: 'b', cells: ['（他说）“不是”', 'x'] }], rules: [] },
};
const SIZES = [[375, 667, 20, 0], [390, 844, 47, 34], [393, 852, 59, 34], [402, 874, 62, 34], [440, 956, 62, 34]];
/** 外壳给的那一块：题面短的一行、长的顶到屏高两成 */
const rooms = (w, h, safeTop, safeBottom, name) => { const top = Math.ceil(safeTop + 75 + (name === 'long' ? h * .2 : 32.4)) + 52, bottom = h - Math.max(20, safeBottom + 10) - 66; return { top, bottom }; };
const LAYOUTS = Object.keys(TABLES).flatMap(name => SIZES.map(([w, h, a, b]) => ({ table: name, width: w, ...rooms(w, h, a, b, name) })));
// 手：[做什么, …]。step 是走几帧（一帧 1/60 秒）。行号写成 row，按那一行的正中按下去
const press = (row, dx, dy = 0) => [['down', 60, row], ...[1, 2, 3, 4, 5].map(k => ['move', 60 + dx * k / 5, row, dy * k / 5]), ['up']], tap = row => [['down', 60, row], ['step', 2], ['up']], IN = [['step', 170]];
const RUNS = [
  { name: '打开：显出来，自己示范划一下', table: 'short', ops: [['step', 20], ['step', 40], ['step', 40], ['step', 40], ['step', 40]] },
  { name: '划掉、再划一次恢复、划得太短不算、全部恢复', table: 'short', ops: [...IN, ...press(0, 200), ['step', 30], ...press(1, 60), ['step', 30], ...press(2, -200), ...press(0, 200), ['step', 30], ['all'], ['step', 30]] },
  { name: '划到一半：跟着手，松开弹回', table: 'short', ops: [...IN, ['down', 60, 1], ['move', 100, 1, 0], ['step', 6], ['move', 140, 1, 0], ['step', 6], ['up'], ['step', 20]] },
  { name: '选中、换一行、划掉选着的那行、点划掉的行就恢复并选中', table: 'short', ops: [...IN, ...tap(1), ['step', 30], ...tap(3), ['step', 10], ...press(3, 200), ['step', 20], ...tap(3), ['step', 20]] },
  { name: '交、等、对：收成一行', table: 'short', ops: [...IN, ...press(0, 200), ...tap(3), ['submit'], ['step', 10], ['down', 60, 1], ['up'], ['step', 60], ['right', 3], ['step', 10], ['step', 30], ['step', 30], ['step', 30], ['step', 60]] },
  { name: '错：那一行划两道、规则亮起来，选错的不能再选，再选再对', table: 'short', ops: [...IN, ...press(0, 200), ...tap(1), ['submit'], ['step', 5], ['wrong', 1, 2, false], ['step', 20], ['step', 20], ['step', 60], ...tap(1), ['step', 10], ...tap(3), ['submit'], ['right', 3], ['step', 150]] },
  { name: '错了、没有下一次：停住', table: 'short', ops: [...IN, ...tap(2), ['submit'], ['wrong', 2, 0, true], ['step', 130], ...tap(3), ['step', 10]] },
  { name: '没送到：选着的还在，写重试，再交', table: 'short', ops: [...IN, ...tap(2), ['submit'], ['step', 10], ['back'], ['step', 60], ['submit'], ['step', 10], ['right', 2], ['step', 140]] },
  { name: '没送到以后回执才来：照样演完', table: 'short', ops: [...IN, ...tap(2), ['submit'], ['back'], ['step', 60], ['wrong', 2, 1, false], ['step', 100]] },
  { name: '最长：上下拖、甩一下、点最后一行', table: 'long', ops: [...IN, ['down', 100, 0], ['move', 100, 0, -30], ['move', 100, 0, -60], ['step', 2], ['up'], ['step', 20], ['step', 60], ['choose', 11], ['step', 60], ['submit'], ['step', 40], ['wrong', 11, 5, false], ['step', 100]] },
  { name: '最长：点规则展开、收起、换一条', table: 'long', ops: [...IN, ['rule', 0], ['step', 10], ['rule', 3], ['step', 20], ['rule', 3], ['step', 20]] },
  { name: '小屏最长：规则收成一排编号，点开盖在表上，点行就收', table: 'long', at: 0, ops: [...IN, ['rule', 2], ['step', 20], ...tap(1), ['step', 20]] },
  { name: '减弱动态：直接到结果', table: 'short', reduced: true, ops: [['strike', 0], ['step', 1], ['choose', 1], ['step', 1], ['submit'], ['step', 1], ['wrong', 1, 2, false], ['step', 7], ['step', 8], ['choose', 3], ['submit'], ['right', 3], ['step', 7], ['step', 5]] },
  { name: '手势被系统收走不算', table: 'short', ops: [...IN, ['down', 60, 1], ['move', 260, 1, 0], ['cancel'], ['step', 30], ['down', 60, 1], ['cancel'], ['step', 10]] },
];
const L1 = LAYOUTS.filter(l => l.width === 390);
const roomOf = r => LAYOUTS.find(l => l.table === r.table && l.width === SIZES[r.at ?? 1][0]);

let need = null; try { const at = createRequire(path.join(home, 'chengyinhub-xcx/x.js')), X = './pages/playrun/components/q-table/engine/'; need = { ...at(X + 'layout.js'), ...at(X + 'model.js'), draw: at(X + 'draw.js') }; } catch (e) { if (arg('--chengyin') || write) { console.error('取不到小程序的代码：' + e.message.split('\n')[0]); process.exit(2); } }
const faceMini = L => ({ size: L.z, lineHeight: L.lh, headSize: L.hz, headLineHeight: L.hlh, columnX: L.cx, columnWidth: L.cw, head: L.head, headHeight: L.headH, rows: L.rows.map(r => ({ id: r.id, cells: r.cells, y: r.y, height: r.h })), rules: L.rules.map(r => ({ key: r.k, lines: r.full, short: r.short, x: r.x ?? 0, width: r.w ?? 0 })), ruleSize: L.rz, ruleLineHeight: L.rlh, keyWidth: L.kw, isFolded: L.fold, isChips: L.chip, tableTop: L.y0, body: L.body, viewHeight: L.view, total: L.sum, most: L.max });
const facePort = L => Object.fromEntries(Object.keys(faceMini({ rows: [], rules: [] })).map(k => [k, L[k]]));
const miniLayout = c => need.layout({ ...TABLES[c.table], W: c.width, top: c.top, bottom: c.bottom, measure }), portLayout = c => P.layout(TABLES[c.table], c.width, c.top, c.bottom, measure);

/** 同一串手，两边各走一遍，每一步记一张 */
function drive(ops, L, scroll, still, h) {
  const out = []; if (!still) h.step(0);   // 减弱动态的静态示范是 App 加的，碰过才开始比
  for (const [what, a, b, c] of ops) {
    const y = i => { const r = L.rows[i]; return L.body + r.y - scroll() + Math.min(r.h ?? r.height, 60) / 2; };
    if (what === 'step') for (let i = 0; i < a; i++) h.step(1 / 60); else if (what === 'down') { h.y0 = y(b); h.down(a, h.y0); } else if (what === 'move') h.move(a, h.y0 + (c ?? 0)); else h[what](a, b, c);
    out.push(h.snap());
  }
  return out;
}
let memo = 0;
function miniRun(r) {
  const L = miniLayout(roomOf(r)), cues = []; memo += 1; let now = 0;
  const m = need.createModel({ L, memo: 'm' + memo, reduced: !!r.reduced, answer: i => cues.push('answer ' + i), settle: d => { if (d.ok || m.g.ph === 'end') cues.push('settle'); }, ready() {}, feel: f => cues.push(f), changed() {} }), g = m.g, id = i => TABLES[r.table].rows[i].id;
  return drive(r.ops, L, () => g.y, r.reduced, { step: d => { now += d; m.step(d, now); }, down: (x, y) => m.down(1, x, y), move: (x, y) => m.move(1, x, y), up: () => m.up(1), cancel: () => m.cancel(), choose: i => { m.choose(i); const q = L.rows[i]; g.y = Math.max(0, Math.min(L.max, q.y < g.y ? q.y : q.y + q.h > g.y + L.view ? q.y + q.h - L.view : g.y)); }, strike: i => m.strike(i), rule: i => m.toggle(i), all: () => m.restoreAll(), submit: () => m.submit(), right: i => m.receive({ kind: 'win', pick: id(i) }), wrong: (i, rule, over) => m.receive({ kind: 'wrong', pick: id(i), rule, over }), back: () => m.receive({ kind: 'back' }),
    snap: () => ({ stage: g.ph, selected: g.sel, struck: g.rows.map(x => x.struck), bad: g.rows.map(x => x.bad), cut: g.rows.map(x => x.cut), on: g.rows.map(x => x.on), wrong: g.rows.map(x => x.b), scroll: g.y, hot: g.hot, open: g.open, ruleHot: g.rules.map(x => x.hot), ruleOpen: g.rules.map(x => x.open), shown: g.shown, win: g.win, wait: g.wait, shake: g.shake, button: g.ph !== 'play' || g.sel < 0 ? '' : g.lost ? '重试' : '确认', cues: cues.splice(0) }) });
}
function portRun(r) {
  const L = portLayout(roomOf(r)), b = new P.Board(L, { reduced: !!r.reduced });
  return drive(r.ops, L, () => b.scroll, r.reduced, { step: d => b.step(d), down: (x, y) => b.down(x, y), move: (x, y) => b.move(x, y), up: () => b.up(), cancel: () => b.up(true), choose: i => { b.choose(i); b.scroll = b.goal; }, strike: i => b.strike(i), rule: i => b.toggle(i), all: () => b.restoreAll(), submit: () => b.submit(), right: i => b.receive({ o: 'win' }, i), wrong: (i, rule, over) => b.receive({ o: 'wrong', rule, over }, i), back: () => b.receive({ o: 'back' }, b.selected),
    snap: () => ({ stage: b.stage, selected: b.selected ?? -1, struck: b.rows.map(x => x.isStruck), bad: b.rows.map(x => x.isBad), cut: b.rows.map(x => x.cut), on: b.rows.map(x => x.on), wrong: b.rows.map(x => x.wrong), scroll: b.scroll, hot: b.hot, open: b.open ?? -1, ruleHot: b.rules.map(x => x.hot), ruleOpen: b.rules.map(x => x.open), shown: b.shown, win: b.win, wait: b.wait, shake: b.shake, button: b.button, cues: b.cues.splice(0) }) });
}
const WATCH = ['Table/TableLayout.swift', 'Table/TableBoard.swift'], print = f => crypto.createHash('sha256').update(fs.readFileSync(path.join(logic, 'Sources/SRQuestions', f))).digest('hex').slice(0, 16), prints = Object.fromEntries(WATCH.map(f => [f, print(f)]));
let cases = fs.existsSync(file) ? JSON.parse(fs.readFileSync(file, 'utf8')) : null;
if (need) {
  const fresh = near6({ tables: TABLES, layouts: LAYOUTS.map(c => ({ ...c, want: faceMini(miniLayout(c)) })), runs: RUNS.map(r => ({ ...r, room: roomOf(r), want: miniRun(r) })) });
  if (write) {
    cases = { prints, ...fresh }; fs.writeFileSync(file, JSON.stringify(cases) + '\n'); const dir = path.join(logic, 'Tests/SRQuestionsTests/Table'); fs.mkdirSync(dir, { recursive: true });
    fs.writeFileSync(path.join(dir, 'TableCases.swift'), `// 由 CheinUI/Checks/questions/node/Table/check.mjs --write 生成，不手改。期望值是小程序 q-table 的真代码跑出来的。\nenum TableCases {\n    static let json = #"""\n${JSON.stringify(fresh)}\n"""#\n}\n`);
  } else { const { prints: _, ...rest } = cases ?? {}; say(!diff(rest, fresh), '存下的期望值和小程序现在的代码一样', diff(rest, fresh)); }
}
if (!cases) { console.error('没有 cases.json，加 --chengyin <目录> --write'); process.exit(2); }
for (const f of WATCH) say(cases.prints[f] === prints[f], 'port.mjs 跟得上 ' + f, cases.prints[f] === prints[f] ? '' : '照着改 port.mjs，再 --write');
for (const c of cases.layouts) { const L = portLayout(c), d = diff(near6(facePort(L)), c.want); say(!d, `排版 ${c.table} 宽 ${c.width}`, d || `字 ${L.size}，${L.isChips ? '规则一排编号' : L.isFolded ? '规则折一行' : '规则全展开'}，行露 ${L.viewHeight.toFixed(0)} / ${L.total.toFixed(0)}`); }
for (const r of cases.runs) { const mine = near6(portRun(r)), i = mine.findIndex((s, k) => diff(s, r.want[k])); say(i < 0, `手 ${r.name}`, i < 0 ? `${mine.length} 步都一样` : `第 ${i + 1} 步 ${JSON.stringify(r.ops[i])}：${diff(mine[i], r.want[i])}`); }

// 放得下、够点、不出格。最长的题在每种宽、矮屏都查
for (const c of cases.layouts) {
  const L = portLayout(c), t = TABLES[c.table], no = [];
  if (L.columnX.at(-1) + L.columnWidth.at(-1) > L.x + L.width - 12.9) no.push('最后一列出边'); if (L.rows.some(r => r.height < 44)) no.push('行不够 44'); if (L.body + L.viewHeight > c.bottom - 30 + .01) no.push('压到「全部恢复」'); if (L.viewHeight < Math.min(100, L.total)) no.push('行露得太少');
  L.rows.forEach((r, i) => r.cells.forEach((cell, k) => { if (cell.join('').replace(/\s/g, '') !== t.rows[i].cells[k].replace(/\s/g, '')) no.push('少字 ' + r.id); if (cell.some(s => measure(s, L.size) > L.columnWidth[k] + L.size * 1.05)) no.push('字出格 ' + r.id); if (cell.length * L.lineHeight > r.height) no.push('上下叠 ' + r.id); }));
  say(!no.length, `放得下 ${c.table} 宽 ${c.width}`, no.join('、'));
}
{ // 比一列还宽的一串英文数字，从中间断开，不伸到旁边（小程序会伸出去，这里有意不同）
  const t = { columns: ['编号', '说明'], rows: [{ id: 'a', cells: ['ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZ', '很长很长很长很长很长很长很长很长……很长很长的一段说明……'] }, { id: 'b', cells: ['B', '短'] }], rules: [] }, L = P.layout(t, 375, 200, 581, measure);
  say(L.rows.every(r => r.cells.every((c, k) => c.every(s => measure(s, L.size) <= L.columnWidth[k] + .01))), '一长串英文数字、省略号也不出格');
}
{ const b = new P.Board(portLayout(L1[0]), {}); for (let i = 0; i < 170; i++) b.step(1 / 60); b.down(60, b.l.body + 20); b.up(); let seen = 0; for (let i = 0; i < 60 * 7; i++) { b.step(1 / 60); if (b.demo) seen++; } say(seen > 40 && seen < 80, '停手五秒示范一次', `${seen} 帧`); }
{ const b = new P.Board(portLayout(L1[0]), { reduced: true }); b.step(1 / 60); const a = b.rows[0].cut; b.strike(2); b.step(1 / 60); say(a === .5 && b.rows[0].cut === 0 && b.rows[2].cut === 1, '减弱动态：示范是静的，碰过就没了'); }
if (need) { // 收尾时成品停在哪：和 draw.js 的 boxes、box 一样
  const L = miniLayout(L1[0]), l = portLayout(L1[0]), D = need.draw.createDraw({ ctx: {}, make2d: () => null, dpr: 2, look: 'paper', pal: 'default', W: 390, y0: 0, H: 800 }), far = [];
  for (const sel of [0, 3]) for (const win of [0, .3, 1]) for (const y of [0]) { const M = D.boxes({ L, win, sel, y }), b = P.Board.finished(sel, l); b.win = win; b.scroll = y; const d = diff(near6(P.boxes(b)), near6({ top: M.y0, height: M.h, rows: M.rows.map(r => [r.y, r.h]) })); if (d) far.push(d); }
  say(!far.length, '答对以后收成一行：每一步的位置', far[0]);
}
console.log(`\n证据表：过 ${n - bad}，不过 ${bad}。Swift 未跑。`); process.exitCode = bad ? 1 : 0;
