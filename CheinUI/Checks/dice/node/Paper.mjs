// 纸本的地：网页 stage.js 的纸城几何、纤维，和 Swift 那份是不是同一座城、同一张纸。
//   node Paper.mjs --export <proto/run/src>   从 stage.js 抽出 town()、fibreTex() 跑一遍，存成标准答案
//   node Paper.mjs                            下面照 SRGroundTown.swift 重写的一遍，和标准答案逐个比；再核对着色器里的数
import fs from 'node:fs'; import assert from 'node:assert/strict'; import {fileURLToPath} from 'node:url';
const here = p => fileURLToPath(new URL(p, import.meta.url)), file = here('../vectors/Paper.json');
const web = s => () => { s |= 0; s = s + 0x6D2B79F5 | 0; let t = Math.imul(s ^ s >>> 15, 1 | s); t = t + Math.imul(t ^ t >>> 7, 61 | t) ^ t; return ((t ^ t >>> 14) >>> 0) / 4294967296; };
if (process.argv[2] === '--export') {
  const s = fs.readFileSync(process.argv[3] + '/stage.js', 'utf8'), a = s.indexOf('const r = rng(41)'), b = s.indexOf('const g = new T3.BufferGeometry()', a), f = s.indexOf("for (let i = 0; i < 620; i++)"), e = s.indexOf('const t = new T3.CanvasTexture', f);
  const town = new Function('rng', s.slice(a, b) + 'return {pos, nm, uv, sz};')(web), lines = {};
  for (const light of [true, false]) { const out = []; let p = null; const x = {set strokeStyle(v) { p = {c: v}; }, set lineWidth(v) { p.w = v; p.n = 0; }, beginPath() {}, moveTo(x, y) { if (!p.n) p.at = [x, y]; }, bezierCurveTo(...q) { if (!p.n++) p.q = q; }, stroke() { if (p.n === 1) out.push(p); }};
    new Function('x', 'r', 'n', 'up', 'P', s.slice(f, e))(x, web(77), 1024, ['A', 'B'], {light}); lines[light] = out; }
  fs.writeFileSync(file, JSON.stringify({from: 'stage.js town() fibreTex()', town, lines})); console.log('导出', town.nm.length, '个角', lines.true.length, '根纤维'); process.exit(0);
}
const V = JSON.parse(fs.readFileSync(file, 'utf8')), near = (a, b, n) => assert.ok(Math.abs(a - b) < 1e-9, `${n} ${a} ${b}`);
/* SRGroundDice：全用无符号 32 位 */
const dice = seed => { let s = seed >>> 0; const u = x => x >>> 0, mul = (a, b) => Number(BigInt(a) * BigInt(b) & 0xffffffffn); return () => { s = u(s + 0x6D2B79F5); let t = mul(u(s ^ s >>> 15), u(1 | s)); t = u(u(t + mul(u(t ^ t >>> 7), u(61 | t))) ^ t); return u(t ^ t >>> 14) / 4294967296; }; };
/* SRGroundTown.corners */
{ const r = dice(41), out = [], wall = (a, b, lit, id, row) => { for (const [p, up] of [[a, 0], [b, 0], [b, 1], [a, 0], [b, 1], [a, 1]]) out.push([p[0], up ? p[2] : 0, p[1], lit, p[3], p[2], id, row]); };
  [[96, 5, 15, 21], [74, 4.4, 9, 16], [55, 3.6, 5, 10.5]].forEach(([far, wide, low, high], row) => { let x = -far * .42; while (x < far * .42) { const left = wide * (.6 + r() * .6), right = wide * (.6 + r() * .6), shape = r(), middle = Math.abs(x + left) / far, share = Math.min(1.15, row === 2 ? .45 + 1.7 * middle : .7 + .9 * middle), top = (low + (high - low) * r()) * share, side = shape < .4 ? top * .8 : shape < .7 ? top : top * .9, back = far - r() * 3, front = back - (1.4 + r() * 2.2), id = r() * 99, fold = [x + left, front, top, left];
    wall([x, back, side, 0], fold, 1, id, row); wall(fold, [x + left + right, back, shape < .7 ? side : top * .72, left + right], 0, id + 1, row); x += left + right + (r() < .3 ? wide * .5 : -.4); } });
  const T = V.town; assert.equal(out.length, T.nm.length); out.forEach((c, i) => [T.pos[i * 3], T.pos[i * 3 + 1], -T.pos[i * 3 + 2], T.nm[i], T.uv[i * 2], T.sz[i * 3], T.sz[i * 3 + 1], T.sz[i * 3 + 2]].forEach((w, k) => near(c[k], w, `角 ${i}.${k}`))); console.log('纸城对上：', out.length, '个角'); }
/* SRGroundStrand.all */
for (const light of [true, false]) { const r = dice(77), L = V.lines[light]; assert.equal(L.length, 620); for (const w of L) { const long = r() < .3, len = long ? 70 + r() * 150 : 14 + r() * 40, a = r() * 6.28, b = (r() - .5) * 1.5, x = r() * 1024, y = r() * 1024, pale = r() >= .6, al = .22 + r() * (light ? .4 : .34), wd = long ? 1 + r() * 1.3 : .9 + r() * .9, at = (g, k) => [x + Math.cos(g) * len * k, y + Math.sin(g) * len * k];
  near(x, w.at[0], 'x'); near(y, w.at[1], 'y'); near(wd, w.w, '粗'); assert.equal(w.c, `rgba(${pale ? 'B' : 'A'},${al.toFixed(2)})`); [...at(a + b, .35), ...at(a - b, .7), ...at(a, 1)].forEach((v, i) => near(v, w.q[i], '弯')); } }
console.log('纤维对上：两种纸各 620 根');
/* 着色器里写死的数一个不少：把网页那一支里的数排个序，和 Swift 那一支比 */
if (process.argv[2]) { const nums = s => [...new Set((s.replace(/\/\*[^]*?\*\/|\/\/.*/g, '').match(/(?<![\w])(\d*\.\d+|\d+\.)(?:e-?\d+)?/g) || []).map(Number))].sort((a, b) => a - b), js = fs.readFileSync(process.argv[2] + '/stage.js', 'utf8'), sw = fs.readFileSync(here('../../../Sources/L22StoryRun/Pet/Ground/SRGroundShader.swift'), 'utf8'), cut = (s, a, b) => { const i = s.indexOf(a), j = s.indexOf(b, i); assert.ok(i > 0 && j > i, a); return s.slice(i, j); };
  for (const [name, w, m] of [['地', cut(js, 'vec2 u=vec2(c.x*62.2/410.', 'else if(k<2.5)'), cut(sw, 'bool pale = light > 0.5;', '} else if (k < 2.5)')], ['城', cut(js, 'void main(){float top=z.x-q.y', 'gl_FragColor=vec4(c*(1.-dim)'), cut(sw, 'float top = in.paper.z', 'return float4(c * (1.0 - v[19].w)')]]) { const a = nums(w), b = nums(m), miss = a.filter(x => !b.includes(x)), more = b.filter(x => !a.includes(x)); console.log(name, '网页有、这里没有：', miss.join(' ') || '无', '｜ 这里多：', more.join(' ') || '无'); } }
