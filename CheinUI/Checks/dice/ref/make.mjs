// 标准答案：直接执行原型源码里的那几段，导出 ref/*.json。检查时不需要它，原型改了才重跑。
// 用法：node make.mjs <原型目录（含 proto/）> <合同目录 contract/dice-run>
import fs from 'node:fs'; import path from 'node:path'; import vm from 'node:vm'; import { fileURLToPath } from 'node:url';
const [, , proto, contract] = process.argv, here = path.dirname(fileURLToPath(import.meta.url));
const src = f => fs.readFileSync(path.join(proto, 'proto/run', f), 'utf8');
const run = (code, ctx = {}) => vm.runInNewContext(code, { Math, console, Float32Array, performance, ...ctx });
const must = (s, a, b) => { const i = s.indexOf(a), j = s.indexOf(b, i); if (i < 0 || j < 0) throw new Error('原型里找不到：' + a + ' … ' + b); return s.slice(i, j); };
const out = (n, d) => { fs.writeFileSync(path.join(here, n + '.json'), JSON.stringify(d, null, 1) + '\n'); console.log(n, JSON.stringify(d).length); };
const clamp = (v, a, b) => Math.min(b, Math.max(a, v)), r6 = v => typeof v === 'number' ? Math.round(v * 1e6) / 1e6 : Array.isArray(v) ? v.map(r6) : v;

{ // 骰子的几何：从 PHI 到 pose、facing 那几行
  const s = must(src('src/die.js'), 'const PHI', '/* o: {p,v,q,w,R,g'), g = run(s.replace(/\bfunction sim[\s\S]*$/, '') + '\n;({VX, FC, INR, READ, TILT, pose, facing: typeof facing === "undefined" ? null : facing})', { clamp });
  const eye = [0, Math.sin(g.READ), Math.cos(g.READ)];
  out('die', { inradius: r6(g.INR), eye: r6(eye), vertices: r6(g.VX), faces: g.FC.map(f => ({ number: f.num, corners: f.v, normal: r6(f.n), up: r6(f.up) })).sort((a, b) => a.number - b.number),
    rest: Array.from({ length: 20 }, (_, i) => { const q = g.pose(i + 1, 0); return { face: i + 1, rotation: r6([...q]), facing: [...g.facing(q, eye)].slice(0, 2) }; }) });
}
{ // 颜色
  const s = src('src/skin.js'), T = run(must(s, 'const T = {', ', OK =').replace('const T =', '(') + ')'), L = run(must(s, 'const LUCK = ', ';\n').replace(/const /, 'var ') + ';({LUCK, LGLOW: typeof LGLOW === "undefined" ? null : LGLOW})');
  const P = ['default', 'red', 'yellow', 'blue', 'white'], K = ['stardust', 'paper', 'survival', 'cyber'];
  out('skin', { source: Object.fromEntries(K.map(k => [k, Object.fromEntries(P.map(p => [p, { body: T[k][p][0], ink: T[k][p][1], edge: T[k][p][2] }]))])), luck: Object.fromEntries(K.map((k, i) => [k, [...L.LUCK[i]]])) });
}
{ // 输赢
  const s = src('src/win.js'), w = run(must(s, 'const TIME = {', '/* 放开以后留多久') .replace('const ', 'var ') + must(s, 'const TAIL = {', ';').replace('const ', 'var ') + ';({TIME, TAIL, PACE, LIMIT, AGAIN, STILL})');
  out('win', w);
}
{ // 宠物动作
  const c = run('(' + must(src('site/pet.js'), 'CLIP = {', '}, CW').slice(7) + '})');
  out('pet', { cell: [480, 508], columns: 8, clips: Object.fromEntries(Object.entries(c).map(([k, v]) => [k, { frames: v[0], fps: v[1], pingpong: !!v[2] }])) });
}
{ // 恢复球
  const s = src('src/ball.js'), b = run(must(s, 'const DEF = ', ';').replace('const ', 'var ') + ';' + must(s, 'const POS = ', ', NOTE').replace('const ', 'var ') + ';({DEF, X0, X1, Y0, Y1, R, G, POS})');
  out('heal', { stage: [390, 844], fastest: 1650, ...b });
}
{ // 分点：以合同为准，不用原型的（原型允许生命、体力为 0）
  const c = JSON.parse(fs.readFileSync(path.join(contract, 'dice-run-cases.json'), 'utf8')); out('contract', { from: 'contract/dice-run/dice-run-cases.json', suggest: c.suggest, points: c.points, bonus: c.bonus, judge: c.judge });
}
