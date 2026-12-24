// 手里那颗的镜头和大小：App（lens.mjs，数从 SRDieHand.swift 读）和小程序（直接跑 view.js、die.js、body.js）逐项对。
// 用法：node hand.mjs <chengyin 的 chengyinhub-xcx 目录> [--export]    --export 把小程序算出来的数写成 Tests/Die/DieLensTruth.swift，给 Swift 用例对
import fs from 'node:fs'; import path from 'node:path'; import assert from 'node:assert/strict'; import {createRequire} from 'node:module'; import {fileURLToPath} from 'node:url'; import * as L from './lens.mjs'; import {make, contrast, LOOKS, PALS} from './skin.mjs';
const MINI = process.argv[2], need = createRequire(path.resolve(MINI) + '/'), D = './pages/playrun/components/run-die/', {createView, PULL} = need(D + 'engine/view.js'), {sink} = need(D + 'engine/body.js'), {hand, makeDie} = need(D + 'engine/die.js'), {createScene} = need(D + 'engine/scene.js'), F = need(D + 'test/fake.js'), {VX, qv, pose} = need(D + 'engine/geom.js'), {skin} = need(D + 'engine/skin.js');
const SIZES = [[375, 812], [390, 844], [430, 932]], T = [], close = (a, b, e, m) => assert.ok(Math.abs(a - b) < e, `${m} ${a} ≠ ${b}`), r6 = v => +v.toFixed(9), span = a => Math.max(...a) - Math.min(...a); let n = 0;
assert.equal(L.PULL, PULL);
for (const [W, H] of SIZES) for (const [push, pan] of [[0, 0], [2.5, .8], [-6, -1.4]]) for (const y of [L.INNER * L.RADIUS, 3, 7]) { const v = createView(W, H); v.dz = push; v.dx = pan; const c = L.camera(W, H, {push, pan}), z = -c.distance(c.line(.93)) - push, p = [.7, y, z];
  close(c.focal, v.f, 1e-9, '焦距'); close(c.horizon, v.hz, 1e-9, '地平线');
  const B = {near: 1}, step = hand({view: v, reduced: false}, B, () => z); close(L.small(c, z), B.small(), 1e-12, '画多大'); close(L.sink(L.small(c, z), y), sink(L.RADIUS, B.small(), y), 1e-12, '往下挪'); n += 4;
  let m = 1; for (const away of [true, false]) for (let i = 0; i < 60; i++) { step(1 / 60, away); m = L.step(m, 1 / 60, away); close(L.ease(m), B.near, 1e-12, '用几成'); n++; }
  for (const near of [0, .25, .5, .8, 1]) { const mine = L.matrix(c, p, near), theirs = v.matrix(new Float64Array(16), {p, u: near}), at = (q, m2) => m2.map((l, j) => l); for (let i = 0; i < 4; i++) for (const j of [0, 1, 3]) { close(mine[i][j], theirs[i * 4 + j], 1e-9, '矩阵'); n++; }
    const q = [p[0] + 1.3, p[1] - .4, p[2] + .9], s = L.project(mine, q, c), o = L.project(mine, p, c), e = v.proj(...p); close(o[0], e.x, 1e-6, '中心横'); close(o[1], e.y, 1e-6, '中心竖'); if (W !== 430 || push) T.push([W, H, push, pan, ...p, near, L.small(c, z), ...s]); n += 2; } }
/* 接回场景的那 0.7 秒：真的扔一把，屏幕上的位置、大小一格一格连着；停稳就是场景里的样子 */
const flush = async () => { for (let i = 0; i < 8; i++) await null; }; const report = [];
for (const [W, H] of SIZES) { const S = createScene({canvas: null, W, H, dpr: 2, look: 'stardust', pal: 'default', clock: F.clock()}), d = makeDie(S, {}), c = L.camera(W, H); for (let i = 0; i < 90; i++) S.tick(1000 / 60); let near = 1;
  const draw = () => { const k = L.size(c, d.body.p[2], L.ease(near)), p = [d.body.p[0], d.body.p[1] - L.sink(k, d.body.p[1]), d.body.p[2]], m = L.matrix(c, p, L.ease(near)), q = d.body.q, back = v => qv([-q[0], -q[1], -q[2], q[3]], v), put = v => L.project(m, qv(q, v).map((x, i) => p[i] + x * L.RADIUS * k), c), o = put([0, 0, 0]), a = put(back([1, 0, 0])), b = put(back([-1, 0, 0])), t = put(back([0, 1, 0])), l = put(back([0, -1, 0])), f = c.focal / -d.body.p[2]; return {o, wide: (a[0] - b[0]) / 2 / f / L.RADIUS, tall: (l[1] - t[1]) / 2 / f / L.RADIUS, all: VX.map(put), k, up: (() => { const e = L.eye(c, p, 0).map((v, i) => v - p[i]), far = Math.hypot(e[1], e[2]), u = [0, e[2] / far, -e[1] / far]; return [put(back(u))[1], put(back(u.map(v => -v)))[1]]; })()}; };
  const w = draw(), share = span(w.all.map(q => q[0])) / W; assert.ok(share > .32 && share < .34, `${W} 宽占 ${share}`); report.push(`${W}×${H} 占屏宽 ${(share * 100).toFixed(1)}%，高宽比 ${(span(w.all.map(q => q[1])) / span(w.all.map(q => q[0]))).toFixed(3)}`);
  { const up = w.o[1] - w.up[0], low = w.up[1] - w.o[1]; close(up / low, 1, .01, '上半和下半一样大'); close((up + low) / (w.wide * 2 * c.focal / -d.body.p[2] * L.RADIUS), 1, .12, '横竖一样长'); report[report.length - 1] += `，上半 ÷ 下半 ${(up / low).toFixed(3)}，竖 ÷ 横 ${((up + low) / (w.wide * 2 * c.focal / -d.body.p[2] * L.RADIUS)).toFixed(3)}`; } d.throw([.3, -1.4]); let was = draw(), most = 0; for (let i = 0; i < 90; i++) { S.tick(1000 / 60); await flush(); near = L.step(near, 1 / 60, true); const now = draw(); most = Math.max(most, Math.abs(now.wide - was.wide), Math.abs(now.tall - was.tall)); close(now.k, d.body.size, 1e-9, '和小程序同一格的大小'); was = now; n++; }
  assert.ok(most < .035, '一格换太多 ' + most); close(was.k, 1, 1e-12, '最后是场景里的大小'); report[report.length - 1] += `，接回去一格最多变 ${(most * 100).toFixed(1)}%`; }
/* 颜色：配色表、影子和小程序同一份；数字对面够清楚 */
let lows = [9, 9]; for (const l of LOOKS) for (const p of PALS) { const a = make(l, p), b = skin(l, p), up = s => s.toLowerCase(); for (const [x, y] of [[a.base, b.base], [a.web, b.ink], [a.edge, b.edge], [a.glow, b.glow], [a.passed, b.ok], [a.failed, b.no], [a.critical, b.crit], [a.gold, b.gold], [a.luckGlow, b.lglow], [a.shade, b.ground.sh], [a.dim, b.dk], [a.kind, b.kind], [a.shadeStrength, b.ground.so], [a.floorLift, b.ground.lt], ...a.luck.map((v, i) => [v, b.luck[i]])]) { assert.equal(typeof x === 'string' ? up(x) : x, typeof y === 'string' ? up(y) : y, `${l} ${p}`); n++; }
  lows[0] = Math.min(lows[0], contrast(a.body, a.ink)); assert.ok(contrast(a.body, a.ink) >= 3, `${l} ${p} 没亮`); for (const g of [a.glow, a.passed, a.failed, a.critical]) { lows[1] = Math.min(lows[1], contrast(a.lit, g)); assert.ok(contrast(a.lit, g) >= 4.5, `${l} ${p} 亮 ${g} ${contrast(a.lit, g)}`); } }
console.log(`和小程序对了 ${n} 个数，全一样`); report.forEach(q => console.log(' ', q)); console.log(`  按表算的对比度：没亮的最低 ${lows[0].toFixed(2)}，亮的最低 ${lows[1].toFixed(2)}`);
if (process.argv.includes('--export')) fs.writeFileSync(fileURLToPath(new URL('../Tests/Die/DieLensTruth.swift', import.meta.url)), `/// 小程序 run-die/engine 的 view.js、die.js 算出来的数，solid/hand.mjs --export 写的，只用来对照。
/// 屏宽、屏高、往前压、横着挪、骰子 x y z、用几成手里的镜头、手里画多大、骰子旁边 (1.3, −0.4, 0.9) 那一点画在屏幕哪里。
enum DieLensTruth {
    static let rows: [[Double]] = [
${T.filter((_, i) => i % 3 === 0).map(q => '        [' + q.map(r6).join(', ') + '],').join('\n')}
    ]
}
`);
