// 选字的数字考题：期望值直接跑原型源码得到，不手抄。
//   node check.mjs --proto <chengyin 的 proto/dice-run 检出目录> [--write]
// --write 重新生成 cases.json 并写进 XCTest。只证明「考题 = 原型」和「XCTest 里的 = cases.json」，不证明 Swift 对。
import fs from 'node:fs'; import path from 'node:path'; import vm from 'node:vm'; import { fileURLToPath } from 'node:url';
const here = path.dirname(fileURLToPath(import.meta.url)), arg = n => { const i = process.argv.indexOf(n); return i < 0 ? null : process.argv[i + 1]; };
const root = arg('--proto'), write = process.argv.includes('--write'); if (!root) { console.error('缺 --proto'); process.exit(2); }
const read = f => fs.readFileSync(path.join(root, 'proto', f), 'utf8'), r4 = v => Math.round(v * 1e4) / 1e4 + 0, app = path.join(here, '../../../../Sources/L22StoryRun');
const xctest = path.join(app, 'StoryRunLogic/Tests/SRQuestionsTests/Spell/SpellCases.swift'), file = path.join(here, 'cases.json');

// ---------- 原型 ----------
const core = read('kit/core.js'), U = vm.runInNewContext(`(function(){${core.slice(core.indexOf('var U = JN.u = {'), core.indexOf('// ---- 声音')).replace('var U = JN.u =', 'var P,JN={},U=')};return U;})()`, { Math, Float32Array });
const N = U.noise(), JN = { u: U, kind() {} }, mat = read('kit/mat.js').replace('JN.blur = blur;', 'JN.blur = blur; JN.skeleton = skeleton;'); if (!mat.includes('JN.skeleton')) throw Error('原型变了，接不进去');
vm.runInNewContext(mat, { JN, Math, Uint8Array, Float32Array, Int32Array, document: {}, window: {} });

const grain = [[0, 0], [1, 0], [511, 511], [40, 77], [200, 3], [9, 300], [333, 128]].map(([x, y]) => [x, y, Math.trunc(N.fb[y * 512 + x] * 255), Math.trunc(N.wn[y * 512 + x] * 255)]);
// 假字：几个方块拼的笔画 [x, y, 宽, 高]，一格 120 像素
const side = 120, glyphs = { 十: [[20, 52, 80, 16], [52, 20, 16, 80]], 二: [[30, 30, 60, 14], [20, 80, 80, 14]], 口: [[24, 24, 72, 14], [24, 82, 72, 14], [24, 24, 14, 72], [82, 24, 14, 72]] };
const paint = b => { const a = new Float32Array(side * side); for (const [x, y, w, h] of b) for (let j = y; j < y + h; j++) for (let i = x; i < x + w; i++) a[j * side + i] = 1; return a; };
const tube = Object.entries(glyphs).map(([char, bars]) => { const a = paint(bars), o = JN.tube(a, side, side, Math.max(5, Math.min(8.5, side * .03))); let sum = 0, on = 0; for (const v of o) { sum += v; if (v > .12) on++; } return { char, bars, sum: r4(sum), on, at: [[60, 60], [60, 30], [30, 60], [30, 36], [60, 87]].map(([x, y]) => [x, y, r4(o[y * side + x])]) }; });
const src = mat.match(/var m = x\.measureText[^;]*?k = (Math\.min\([^;]*?\)), kx = k, ky = k; if \(st\) \{ kx = ([^;]*); ky = ([^;]*); \}/); if (!src) throw Error('原型里找不到撑字的算式');
const fit = [[180, 200, 216, 216], [60, 210, 216, 216], [190, 12, 216, 216], [300, 180, 200, 216], [40, 40, 336, 336]].map(([gw, gh, w, h]) => { const k = vm.runInNewContext(src[1], { Math, gw, gh, w, h }), e = { Math, gw, gh, w, h, k, st: 1.06 }; return [gw, gh, w, h, r4(k), r4(vm.runInNewContext(src[2], e)), r4(vm.runInNewContext(src[3], e))]; });
const impulse = new Float32Array(15 * 9); impulse[4 * 15 + 2] = 1; const blur = [...JN.blur(impulse, 15, 9, 2, 2)].map(r4);
const pp = mat.match(/pp = (K === 'paper'.*?), pal = /); if (!pp) throw Error('原型里找不到底色');
const ink = ['paper', 'survival', 'stardust', 'cyber'].flatMap(K => ['#141210', '#f4efe2'].map(bg => ({ look: K, ground: bg, plate: vm.runInNewContext(pp[1], { U, K, C: { bg, lt: U.lum(bg) > .5 } }) })));
const cue = {}; vm.runInNewContext(read('kinds/spell/pet.js'), { BUDDY: { set: (_, o) => { cue.o = o; } }, JN }); const buddy = read('run/src/buddy.js'), rest = k => { const m = buddy.match(new RegExp(`wait\\.${k} != null \\? cfg\\(x\\)\\.wait\\.${k} : (\\.\\d+)`)); if (!m) throw Error('原型里找不到等待'); return +m[1]; };
const pet = { ok: [...cue.o.ok], ok2: [...cue.o.ok2], bad: [...cue.o.bad], wait: [rest('ok'), rest('bad')] };

const text = JSON.stringify({ grain, side, tube, fit, blur, ink, pet }), swift = `// 由 CheinUI/Checks/questions/node/Spell/check.mjs --write 生成，不手改。和同目录的 cases.json 是同一份。\nenum SpellCases {\n    static let json = #"""\n${text}\n"""#\n}\n`;
if (write) { fs.writeFileSync(file, text + '\n'); fs.writeFileSync(xctest, swift); console.log('已写入 cases.json 和 SpellCases.swift'); }

let bad = 0; const ok = (n, v) => { console.log((v ? 'ok   ' : 'FAIL ') + n); if (!v) bad++; }, load = f => fs.existsSync(f) ? fs.readFileSync(f, 'utf8') : '';
console.log(`考题：噪点 ${grain.length} 处，灯管字 ${tube.length} 个，撑字 ${fit.length} 组，底色 ${ink.length} 组，台词 ${pet.ok.length + pet.ok2.length + pet.bad.length} 句`);
ok('cases.json = 原型源码现跑的结果', load(file) === text + '\n'); ok('SpellCases.swift = cases.json', load(xctest) === swift);

// ---------- 排版：把 SpellLayout.swift 的算式照抄成 js，四个宽度走一遍。只查算式，Swift 那份由 XCTest 查 ----------
function layout(n, p, look, W, bottom, top = 150) {
  const across = p <= 4 ? p : p <= 8 ? 4 : p <= 10 ? 5 : 6, down = Math.ceil(p / across), tile = Math.min(across >= 6 ? 48 : across === 5 ? 58 : 66, (W - 24 - (across - 1) * 10) / across), tx = (W - across * tile - (across - 1) * 10) / 2, ty = bottom - down * tile - (down - 1) * 10;
  const T = top + 46, H = Math.max(80, ty - 12 - T), co = n <= 5 ? n : (n + 1) >> 1, ro = Math.ceil(n / co), cell = Math.max(20, Math.min(Math.floor(Math.min(168, (W - 28 - (look === 'paper' || look === 'stardust' ? 58 : 36)) / co)), Math.floor(Math.min(190, (H - 84) / ro)))), bx = Math.round((W - co * cell - 36) / 2), by = Math.round(T + (H - ro * cell - 26) / 2);
  return { tiles: Array.from({ length: p }, (_, i) => [tx + i % across * (tile + 10), ty + (i / across | 0) * (tile + 10), tile, tile]), cells: Array.from({ length: n }, (_, i) => [bx + 18 + i % co * cell, by + 13 + (i / co | 0) * cell, cell, cell]) };
}
const apart = (a, b) => a[0] + a[2] <= b[0] + .01 || b[0] + b[2] <= a[0] + .01 || a[1] + a[3] <= b[1] + .01 || b[1] + b[3] <= a[1] + .01;
for (const [name, n, p] of [['最短', 5, 4], ['最长', 6, 14]]) for (const W of [375, 393, 402, 440]) {
  let good = true, small = 99; for (const look of ['paper', 'survival', 'stardust', 'cyber']) for (const bottom of [580, 680, 800]) { const l = layout(n, p, look, W, bottom), all = [...l.cells, ...l.tiles]; for (const t of l.tiles) small = Math.min(small, t[2]); all.forEach((a, i) => { if (a[0] < 0 || a[0] + a[2] > W || a[1] < 196 || a[1] + a[3] > bottom + .01) good = false; for (const b of all.slice(i + 1)) if (!apart(a, b)) good = false; }); }
  ok(`${name} ${W} 宽，四套主题不出界、不重叠，字块最小 ${small}`, good && small >= 44);
}

// ---------- 源码 ----------
const dir = d => fs.readdirSync(path.join(app, d)).filter(f => f.endsWith('.swift')).map(f => [f, load(path.join(app, d, f))]), logic = dir('StoryRunLogic/Sources/SRQuestions/Spell'), ui = dir('Questions/Spell'), code = s => s.replace(/\/\/.*$/gm, '');
ok('纯逻辑只引 Foundation、SRCore、SRSkins', logic.every(([, s]) => [...s.matchAll(/^import (\w+)/gm)].every(m => ['Foundation', 'SRCore', 'SRSkins'].includes(m[1]))));
ok('界面不联网、不直接震动、不放声音', ui.every(([, s]) => !/URLSession|UIImpact|UINotificationFeedback|CoreHaptics|sensoryFeedback|AVAudio/.test(s)));
ok('没有写死宠物名', [...logic, ...ui].every(([, s]) => !/阿蓬|豆芽|咕嘟|麻薯|绵绵/.test(s)));
ok('源码里没有本地判对错：产品代码不自己造回执', [...logic, ...ui.filter(([f]) => f !== 'QZSpellPreviews.swift')].every(([, s]) => !/QZVerdict\(/.test(code(s))));
const metal = load(path.join(app, 'Questions/Spell/QZSpell.metal')); ok('四套主题各有一个着色器', ['paper', 'survival', 'cyber', 'stardust'].every(l => metal.includes(`half4 qz_spell_${l}(`)));
console.log(bad ? `有 ${bad} 处不对` : '全部通过'); process.exit(bad ? 1 : 0);
