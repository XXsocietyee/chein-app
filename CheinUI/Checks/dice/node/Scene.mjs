// 场景图的清单和位置：直接读 Pet/Ground/Logic/SRScenePictures.swift 里的数和算式来算，和小程序 scene-pic/scene.js 跑出来的标准答案比。它不等于 Swift 测试通过。
// 用法：node CheinUI/Checks/dice/node/Scene.mjs
//      node …/Scene.mjs --export <小程序仓库里的 pages/playrun>   用那边的 scene.js 重新导出标准答案
import fs from 'node:fs'; import assert from 'node:assert/strict'; import {createRequire} from 'node:module'; import {fileURLToPath} from 'node:url';
const here = p => fileURLToPath(new URL(p, import.meta.url)), SRC = here('../../../Sources/'), file = here('../vectors/Scene.json'), read = p => fs.readFileSync(SRC + p, 'utf8');
const SIZES = [[375, 667], [393, 852], [440, 956]], EYES = [[0, 0], [.6, 2], [1.2, 4], [5, -9], [-6, 1]], LOOKS = ['survival', 'cyber', 'stardust', 'paper'];

if (process.argv[2] === '--export') {
  const M = createRequire(import.meta.url)(fs.realpathSync(process.argv[3]) + '/components/scene-pic/scene.js'), out = {source: 'scene/mp scene-pic/scene.js 的 fit、boxes、drift；顺序：远、中、近', cases: []};
  for (const [w, h] of SIZES) for (const look of LOOKS) {
    const set = M.setOf(look, 'default'), f = M.fit(w, h, 'duel');
    out.cases.push({look, w, h, fit: [f.z, f.x, f.y, f.cx, f.hor], boxes: M.boxes(set, f).map(b => [b.x, b.y, b.w, b.h]), drift: EYES.map(([dz, dx]) => ({dz, dx, layers: [0, 1, 2].map(i => { const d = M.drift(set, i, f, {dz, dx}); return [d.k, d.x]; })})), sun: [set.sun.x, set.sun.d, set.sun.long, set.sun.a, set.sun.soft], wet: set.wet});
  }
  fs.writeFileSync(file, JSON.stringify(out, null, 1) + '\n'); console.log('导出', out.cases.length); process.exit(0);
}

const V = JSON.parse(fs.readFileSync(file, 'utf8')), swift = read('L22StoryRun/Pet/Ground/Logic/SRScenePictures.swift');
/* ---- 清单 ---- */
const SETS = {}; for (const m of swift.matchAll(/\.(\w+): Look\(\s*layers: \[(.+?)\],\s*sun: Sun\((.+?)\), wet: ([\d.]+),\s*paints: \[([\s\S]+?)\n\s*\]\)/g)) {
  const nums = s => [...s.matchAll(/: (-?[\d.]+)/g)].map(n => +n[1]), paints = {};
  for (const p of m[5].matchAll(/\.(\w+): Paint\(far: "(\w+)", mid: "(\w+)", near: "(\w+)", story: (nil|"(\w+)")/g)) paints[p[1] === 'standard' ? 'default' : p[1]] = {far: p[2], mid: p[3], near: p[4], story: p[6]};
  SETS[m[1]] = {layers: [...m[2].matchAll(/Layer\((.+?)\)/g)].map(l => nums(l[1])), sun: nums(m[3]), wet: +m[4], paints};
}
/* ---- 算式：把 Swift 那一行原样换成 JS 来算 ---- */
const js = s => s.replace(/\bmax\(/g, 'Math.max(').replace(/\bmin\(/g, 'Math.min('), one = r => { const m = swift.match(r); assert.ok(m, '算式找不到了：' + r); return js(m[1]); };
const K = {}; for (const line of swift.matchAll(/^    static let ((?:\w+ = [\d.]+,? ?)+)$/gm)) for (const m of line[1].matchAll(/(\w+) = ([\d.]+)/g)) K[m[1]] = +m[2];
const given = Object.keys(K).filter(k => k !== 'width' && k !== 'height');
const fitOf = new Function('w', 'h', 'horizon', 'width', 'height', ...given, `const k = ${one(/let k = (max\(603.+?\)), z = k \/ grain/)}, z = k / grain; return {zoom: z, x: w / 2 - middle * z, y: horizon - skyline * z, middle: w / 2, horizon, screen: h};`);
const fit = (w, h, hor) => fitOf(w, h, hor, K.width, K.height, ...given.map(k => K[k])), line = h => 200 + (h - 350) * .1;
const boxes = (L, f) => L.map(([top, height]) => [f.x, f.y + top * f.zoom, K.width * f.zoom, height * f.zoom]);
const drift = new Function('layer', 'f', 'push', 'pan', `return [${one(/\((1 \+ layer\.shift .+?), -layer\.shift/)}, ${one(/f\.horizon\), (-layer\.shift \* .+?)\)\n/)}];`);
/* place：和 Swift 一行对一行 */
const place = (L, w, h, c) => { const rest = line(h), f = fit(w, h, rest), low = c.horizon - rest, below = (K.height - K.skyline) * f.zoom, room = Math.max(1, (h - c.horizon + K.edge) / below);
  return boxes(L, f).map((b, i) => { const [k0, x] = drift({shift: L[i][2]}, f, c.push, c.pan), k = k0 * room; return [f.middle + (b[0] - f.middle) * k + x, f.horizon + (b[1] - f.horizon) * k + low, b[2] * k, b[3] * k]; }); };

let n = 0, worst = 0; const near = (a, b, m) => { const d = Math.abs(a - b); worst = Math.max(worst, d); n++; assert.ok(d < .5, `${m}：${a} 和 ${b}`); }, test = (name, f) => { f(); console.log('ok ', name); };
test('fit、boxes 和小程序一样（差不到 0.5 点）', () => { for (const c of V.cases) { const f = fit(c.w, c.h, line(c.h)), m = `${c.look} ${c.w}×${c.h}`; [f.x, f.y, f.middle, f.horizon].forEach((v, i) => near(v, c.fit[i + 1], m)); assert.ok(Math.abs(f.zoom - c.fit[0]) < 1e-9, m); boxes(SETS[c.look].layers, f).forEach((b, i) => b.forEach((v, j) => near(v, c.boxes[i][j], m + ' 第' + i + '层'))); } });
test('停稳时 place 就是 boxes', () => { for (const c of V.cases) place(SETS[c.look].layers, c.w, c.h, {push: 0, pan: 0, horizon: line(c.h)}).forEach((b, i) => b.forEach((v, j) => near(v, c.boxes[i][j], c.look))); });
test('错开多少和小程序一样', () => { for (const c of V.cases) { const f = fit(c.w, c.h, line(c.h)); for (const e of c.drift) e.layers.forEach(([k, x], i) => { const d = drift({shift: SETS[c.look].layers[i][2]}, f, e.dz, e.dx); assert.ok(Math.abs(d[0] - k) < 1e-9 && Math.abs(d[1] - x) < 1e-9); n++; }); } });
test('主光和湿的程度一样', () => { for (const c of V.cases) { assert.deepEqual(SETS[c.look].sun, c.sun); assert.equal(SETS[c.look].wet, c.wet); } });
test('边上不露底：四边、层和层之间', () => { for (const c of V.cases) for (const pan of [-20, -4, 0, 4, 20]) for (const push of [-18, 0, .7, 1.2, 9]) for (const rise of [-90, -30, 0, 40, 160]) {
  const b = place(SETS[c.look].layers, c.w, c.h, {push, pan, horizon: line(c.h) - rise}), m = [c.look, c.w, pan, push, rise].join(' ');
  for (const q of b) assert.ok(q[0] <= 0 && q[0] + q[2] >= c.w, m); assert.ok(b[0][1] - b[0][3] + 1 <= 0, m + ' 上'); assert.ok(b[2][1] + b[2][3] >= c.h, m + ' 下');
  for (const i of [0, 1]) assert.ok(b[i][1] + b[i][3] > b[i + 1][1] + 20, m + ' 缝'); n++; } });
test('五种配色：找得到，或者明确没有', () => { const all = ['default', 'red', 'yellow', 'blue', 'white']; assert.deepEqual(Object.keys(SETS).sort(), ['cyber', 'stardust', 'survival']); for (const l of ['survival', 'cyber']) assert.deepEqual(Object.keys(SETS[l].paints).sort(), [...all].sort()); assert.deepEqual(Object.keys(SETS.stardust.paints), ['default']);
  assert.deepEqual(LOOKS.flatMap(l => Object.entries(SETS[l].paints).filter(([, p]) => !p.story).map(([p]) => l + '-' + p)), ['survival-white']); });
test('包里的小图都在，每张几 KB', () => { for (const l of LOOKS) for (const p of Object.keys(SETS[l].paints)) assert.ok(fs.statSync(`${SRC}CheinAssets/assets/story-run/scene/${l}-${p}.jpg`).size < 6000); for (const l of LOOKS.filter(l => SETS[l].wet)) assert.ok(fs.statSync(`${SRC}CheinAssets/assets/story-run/scene/${l}-wet.webp`).size < 6000); });
test('没开掷骰不取图、不换图', () => {
  const walk = d => fs.readdirSync(d, {withFileTypes: true}).flatMap(e => e.isDirectory() ? walk(d + '/' + e.name) : e.name.endsWith('.swift') ? [d + '/' + e.name] : []), using = r => walk(SRC.replace(/\/$/, '')).filter(f => r.test(fs.readFileSync(f, 'utf8'))).map(f => f.slice(SRC.length)).sort();
  assert.deepEqual(using(/SRSceneStore|SRScenePlate\(/), ['L22StoryRun/Pet/Ground/SRGroundView.swift', 'L22StoryRun/Pet/Ground/SRSceneStore.swift', 'L22StoryRun/Skins/SkinBackdrop.swift']);
  assert.deepEqual(using(/StoryRunScene\b/), ['L19Games/L19StoryRunHost.swift', 'L22StoryRun/Pet/Ground/SRSceneStore.swift']);
  const host = read('L19Games/L19StoryRunHost.swift'), gate = host.indexOf('guard answer == .dice else'), call = host.indexOf('StoryRunScene.early'); assert.ok(gate > 0 && call > gate && call - gate < 1500, '只在答复是开了掷骰以后才取');
  const back = read('L22StoryRun/Skins/SkinBackdrop.swift'); assert.ok(/private var worn[^\n]+\n\s+guard game != nil,/.test(back)); assert.equal((back.match(/SRSceneStore\.shared\.early/g) || []).length, 1); assert.ok(/if let worn, let all/.test(back));
  assert.deepEqual(using(/environment\(\\\.srEntrance/), ['L22StoryRun/Host/StoryRunView.swift'], '只有掷骰这一局的总入口给它'); assert.ok(!/srEntrance|SRScene/.test(read('L22StoryRun/Story/StoryScreenBackdrop.swift') + read('L19Games/L19QuestionPage.swift'))); });
test('地上没有画死的圈：雨圈那一段删了', () => { assert.ok(!/rain \* exp/.test(read('L22StoryRun/Pet/Ground/SRGroundShader.swift'))); });
console.log(`${n} 处，最大差 ${worst.toExponential(2)} 点。Swift 未跑。`);
