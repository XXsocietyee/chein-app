// 赢的光照到真地上用的几条规则：缝怎么找、整张图怎么倒推、远处那颗的光什么时候才换；还有几处着色器和 Swift 的常量组对不对得上。直接跑 Swift 源码，不等于 Swift 测试通过。
// 用法：node CheinUI/Checks/dice/node/Relief.mjs
import fs from 'node:fs'; import assert from 'node:assert/strict'; import {fileURLToPath} from 'node:url'; import {load, lend} from './swift.mjs';
const read = f => fs.readFileSync(fileURLToPath(new URL('../../../Sources/L22StoryRun/' + f, import.meta.url)), 'utf8'), env = () => ({...lend(), Double: Number, zeros: n => new Array(n).fill(0)}), test = (n, f) => { f(); console.log('ok ', n); };
/* Swift 的整数除法、整数数组，换成 JS 认得的 */
export const relief = () => load(read('Pet/Ground/Logic/SRSceneRelief.swift').replace(/\[(?:Int|UInt8)\]\(repeating: 0, count: (.+?)\)([,\n])/g, 'zeros($1)$2').replace(/\bUInt8\(/g, 'Int(').replace(/UInt8/g, 'Int').replace('7 * y / max(1, h)', 'Int(7 * y / max(1, h))'), 'SRSceneRelief', env());
if (process.argv[1] === fileURLToPath(import.meta.url)) {
  const R = relief(), w = 40, h = 40, flat = new Array(w * h).fill(90);
  test('平地没有缝；一道暗线，线上是缝，旁边不是', () => { assert.ok(R.seams(flat, {width: w, height: h}).every(v => v === 0)); const l = flat.map((v, i) => i % w === 20 ? 20 : v), o = R.seams(l, {width: w, height: h}); for (let y = 0; y < h; y++) { assert.ok(o[y * w + 20] > 200); assert.equal(o[y * w + 18], 0); assert.equal(o[y * w + 5], 0); } assert.deepEqual(R.seams([1, 2], {width: 3, height: 3}), []); });
  const light = read('Pet/Ground/Logic/SRGroundLight.swift'), at = light.indexOf('func shine(rival'), body = light.slice(light.indexOf('{', at) + 1, light.indexOf('\n    }', at));
  test('远处那颗：呼吸不换，真亮真灭才换', () => {
    assert.ok(/abs\(now\.shine - next\.shine\) < 0\.12/.test(body) && /next\.shine > 0\.02 \|\| now\.shine == 0/.test(body) && /next\.size > 0\.01/.test(body)); let rival = null;
    const give = s => { if (s == null) { rival = null; return; } s = Math.min(1, Math.max(0, s)); if (rival != null && (s > .02 || rival === 0) && Math.abs(rival - s) < .12) s = rival; rival = s <= .02 ? 0 : s; };
    give(.5); for (let i = 0; i < 60; i++) { give(.5 + .08 * Math.sin(i)); assert.equal(rival, .5); } give(.8); assert.equal(rival, .8); give(.01); assert.equal(rival, 0); give(.05); assert.equal(rival, 0); give(3); assert.equal(rival, 1); });
  const used = (s, k) => Math.max(...[...s.matchAll(new RegExp(`(?<![\\w])${k}\\[(\\d+)\\]`, 'g'))].map(m => +m[1])) + 1;
  test('赢的光：着色器用到第几组，Swift 就备了几组、都填了', () => { const s = read('Dice/Win/SRWinShader.swift'), n = +s.match(/static let slots = (\d+)/)[1], st = read('Dice/Win/SRWinStage.swift'); assert.equal(used(s.split('"""')[1], 'v'), n); for (const i of [11, 15, 18, 24]) assert.ok(st.includes(`slots[${i}] = `), i); });
  test('地：场景那一组也对得上', () => { const s = read('Pet/Ground/SRGroundShader.swift'), n = +s.match(/sceneSlots = (\d+)/)[1], f = s.slice(s.indexOf('fragment float4 srGroundSceneFragment'), s.indexOf('// 纸本远处那座折纸的城')), sf = read('Pet/Ground/SRGroundSurface.swift'); assert.equal(used(f, 's'), n); for (let i = 0; i < n; i++) assert.ok(sf.includes(`sceneSlots[${i}] = `), i); });
  test('骰子：水里那一包两组，一帧四格放得下', () => { const s = read('Dice/Die/Logic/SRDieShader.swift'), r = read('Dice/Die/SRDieRenderer.swift'); assert.ok(s.includes('struct P { float4 box, wet; };')); assert.ok(/slots = 4/.test(r) && !/turn \* 2/.test(r)); assert.ok(+r.match(/slotSize = (\d+)/)[1] >= 384); });
  test('没有场景图就走老画法', () => { assert.ok(read('Dice/Win/SRWinSurface.swift').includes('stage.relief == nil ? kit.scene : kit.real')); assert.ok(read('Dice/Win/SRWinStage.swift').includes('guard let scene, !isReliefWhole')); });
}
