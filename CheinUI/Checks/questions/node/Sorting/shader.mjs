// 着色器逐像素对照：把 QZSorting.metal 换成 GLSL，用原型当时的全部输入画一遍，和原型的画布比。
//   node shader.mjs --proto <chengyin 的 proto/dice-run 检出目录> [--shots <目录>]
// 证明的是算式和原型一样。Metal 本身没编译过，要在 Mac 上看。逐点的细噪点 App 里换了算法，比的时候换回原型那张。
import fs from 'node:fs'; import path from 'node:path'; import http from 'node:http'; import { createRequire } from 'node:module'; import { fileURLToPath } from 'node:url';
const { chromium } = createRequire(import.meta.url)('playwright');
const here = path.dirname(fileURLToPath(import.meta.url)), arg = n => { const i = process.argv.indexOf(n); return i < 0 ? null : process.argv[i + 1]; };
const proto = arg('--proto'), shots = arg('--shots'); if (!proto) { console.error('缺 --proto'); process.exit(2); }
const site = path.resolve(proto, 'proto/run/site'), metal = fs.readFileSync(path.join(here, '../../../../Sources/L22StoryRun/Questions/Sorting/QZSorting.metal'), 'utf8');

function glsl(src) {
  let s = src.slice(src.indexOf('struct QZSortingEnv'));
  s = s.replace(/^\s*constexpr sampler.*\n/gm, '').replace(/noise\.sample\(s, /g, 'texture(noise, ').replace(/layer\.sample\(/g, 'LAY(layer, ').replace(/SwiftUI::Layer/g, 'sampler2D').replace(/texture2d<half>/g, 'sampler2D')
    .replace(/device const float \*data, (int count, )?/g, '').replace(/\bdata\[([^\]]+)\]/g, 'DAT($1)').replace(/\bdata, /g, '').replace('if (count < 64) { return half4(0.0h); }', '')
    .replace(/\[\[ stitchable \]\] /g, '').replace(/\bstatic /g, '').replace(/\b(half|float)([234])\b/g, 'vec$2').replace(/(\d)h\b/g, '$1')
    .replace(/float qz_sorting_w\(vec2 q\) \{[\s\S]*?\n\}/, 'float qz_sorting_w(vec2 q) { return texture(WN, (floor(q) + 0.5) / 512.0).r; }');
  return '#version 300 es\nprecision highp float; precision highp int; precision highp sampler2D;\nuniform sampler2D DT, LY, FB, WN; uniform vec2 S; uniform vec3 info, c0, c1, c2, c3, c4; in vec2 at; out vec4 frag;\n#define saturate(x) clamp(x, 0.0, 1.0)\nfloat DAT(int i) { return texelFetch(DT, ivec2(i, 0), 0).r; }\nvec4 LAY(sampler2D t, vec2 p) { return texture(t, p / S); }\n'
    + s + 'void main() { frag = qz_sorting_draw(at, LY, info, vec4(c0, 1.0), vec4(c1, 1.0), vec4(c2, 1.0), vec4(c3, 1.0), vec4(c4, 1.0), FB); }\n';
}
const HOOK = 'JN.test.sorting = { G:', OPEN = 'JN.test.sorting = { I: { draw: draw, step: step, can: function () { return can; }, strips: strips, paintText: paintText, build: build, set: function (g) { G = g; }, sig: sig, spy: function (f) { var o = setup; setup = function () { var g = o.apply(null, arguments); f(g); return g; }; } }, G:';
// 往前走时间的时候不画，只在要比的那一帧画
const DRAW = 'function draw(G) { ', SKIP = 'if (window.SKIP) { pathOf(G); G.fdirty = false; return; } ';
const mime = { '.html': 'text/html', '.js': 'text/javascript', '.css': 'text/css', '.json': 'application/json', '.svg': 'image/svg+xml' };
const server = http.createServer((q, r) => { const f = path.join(site, decodeURIComponent(q.url.split('?')[0])); if (!f.startsWith(site) || !fs.existsSync(f) || fs.statSync(f).isDirectory()) { r.writeHead(404); return r.end(); }
  r.writeHead(200, { 'content-type': mime[path.extname(f)] || 'application/octet-stream' }); if (f.endsWith('q.js')) { const s = fs.readFileSync(f, 'utf8'); if (s.split(HOOK).length !== 2) throw Error('原型换了写法'); return r.end(s.slice(0, s.lastIndexOf(DRAW, s.indexOf(HOOK))) + s.slice(s.lastIndexOf(DRAW, s.indexOf(HOOK))).replace(DRAW, DRAW + SKIP).replace(HOOK, OPEN)); } fs.createReadStream(f).pipe(r); });
await new Promise(r => server.listen(0, '127.0.0.1', r)); const url = `http://127.0.0.1:${server.address().port}/index.html`;

// 在网页里：拿原型这一帧的状态，照 SortingPicture.packed() 的排法打包，画，比
const compare = ({ frag, shot, strips }) => {
  const T = JN.test.sorting, I = T.I, U = JN.u; let G = T.G(); window.SKIP = false;
  if (strips) { const x = G.x; let g; window.GOT = null; if (!window.SPIED) { window.SPIED = 1; I.spy(v => { window.GOT = v; }); } I.strips(x); g = window.GOT; G = g; } else { G.fdirty = true; I.draw(G); }
  const can = I.can(), W = can.width, H = can.height, grab = c => { const o = document.createElement('canvas'); o.width = W; o.height = H; const g = o.getContext('2d'); g.drawImage(c, 0, 0); return { c: o, d: g.getImageData(0, 0, W, H).data }; }, a = grab(can);
  const L = G.L, oy = G.oy, mat = G.x.mat, across = !!G.lines, lines = G.lines || [G.path], long = G.maxLen || G.len || 1;
  const d = [{ stardust: 0, paper: 1, survival: 2, cyber: 3 }[mat], (G.now - G.t0) % 60, G.I, across ? 1 : 0, 48, (L.top - oy) * 2, 684, (L.bot - L.top) * 2, G.dl[0] * 2, G.dr[0] * 2, G.dl[1] * 2, G.dr[1] * 2, (G.fy - oy) * 2, G.fs / long, G.W, G.gold, G.dr_ * 2, G.reach * 2, G.gap || 0, G.dot[0] * 2, (G.dot[1] - oy) * 2, across ? 0 : L.rows.length, lines.length, 0];
  let from = 0; for (let k = 0; k < 3; k++) { const n = lines[k] ? lines[k].length : 0; d.push(from, n); from += n; } while (d.length < 32) d.push(0);
  for (let k = 0; k < 8; k++) { const r = !across && L.rows[k]; if (r) d.push((r.y0 - 8 - oy) * 2, (r.y1 + 8 - oy) * 2, r.off * 2, r.hot); else d.push(-9, -9, 0, 0); }
  for (const Q of lines) for (const p of Q) d.push(p[0] * 2, (p[1] - oy) * 2, Math.max(0, Math.min(60, G.now - p[2])), p[3] / long);
  const words = I.paintText(L, oy, G.H), wg = words.getContext('2d'), im = wg.getImageData(0, 0, W, H); for (let i = 0; i < im.data.length; i += 4) { const v = Math.max(im.data[i], im.data[i + 1]); im.data[i] = im.data[i + 1] = im.data[i + 2] = v; } wg.putImageData(im, 0, 0);
  let M = window.MINE; if (!M) { const c = document.createElement('canvas'), gl = c.getContext('webgl2', { premultipliedAlpha: true, antialias: false }), sh = (t, s) => { const o = gl.createShader(t); gl.shaderSource(o, s); gl.compileShader(o); if (!gl.getShaderParameter(o, gl.COMPILE_STATUS)) throw Error(gl.getShaderInfoLog(o)); return o; }, p = gl.createProgram();
    gl.attachShader(p, sh(gl.VERTEX_SHADER, '#version 300 es\nin vec2 a;uniform vec2 S;out vec2 at;void main(){at=vec2(a.x*.5+.5,.5-a.y*.5)*S;gl_Position=vec4(a,0.,1.);}')); gl.attachShader(p, sh(gl.FRAGMENT_SHADER, frag)); gl.linkProgram(p); if (!gl.getProgramParameter(p, gl.LINK_STATUS)) throw Error(gl.getProgramInfoLog(p)); gl.useProgram(p);
    gl.bindBuffer(gl.ARRAY_BUFFER, gl.createBuffer()); gl.bufferData(gl.ARRAY_BUFFER, new Float32Array([-1, -1, 1, -1, -1, 1, 1, 1]), gl.STATIC_DRAW); const l = gl.getAttribLocation(p, 'a'); gl.enableVertexAttribArray(l); gl.vertexAttribPointer(l, 2, gl.FLOAT, false, 0, 0);
    const tex = ['DT', 'LY', 'FB', 'WN'].map((n, i) => { const t = gl.createTexture(); gl.activeTexture(gl.TEXTURE0 + i); gl.bindTexture(gl.TEXTURE_2D, t); const f = i ? gl.LINEAR : gl.NEAREST, w = i > 1 ? gl.REPEAT : gl.CLAMP_TO_EDGE; for (const [k, v] of [[gl.TEXTURE_MIN_FILTER, i === 3 ? gl.NEAREST : f], [gl.TEXTURE_MAG_FILTER, i === 3 ? gl.NEAREST : f], [gl.TEXTURE_WRAP_S, w], [gl.TEXTURE_WRAP_T, w]]) gl.texParameteri(gl.TEXTURE_2D, k, v); gl.uniform1i(gl.getUniformLocation(p, n), i); return t; });
    gl.pixelStorei(gl.UNPACK_ALIGNMENT, 1); const n = U.noise(); [n.fb, n.wn].forEach((s, i) => { gl.activeTexture(gl.TEXTURE2 + i); gl.texImage2D(gl.TEXTURE_2D, 0, gl.R8, 512, 512, 0, gl.RED, gl.UNSIGNED_BYTE, Uint8Array.from(s, v => v * 255)); }); M = window.MINE = { c, gl, p }; }
  const { c, gl, p } = M, loc = n => gl.getUniformLocation(p, n), hx = h => U.hx(h).map(v => v / 255), C = G.col; c.width = W; c.height = H; gl.viewport(0, 0, W, H); gl.activeTexture(gl.TEXTURE0); gl.texImage2D(gl.TEXTURE_2D, 0, gl.R32F, d.length, 1, 0, gl.RED, gl.FLOAT, new Float32Array(d)); gl.activeTexture(gl.TEXTURE1); gl.texImage2D(gl.TEXTURE_2D, 0, gl.RGBA, gl.RGBA, gl.UNSIGNED_BYTE, words);
  gl.uniform2f(loc('S'), W / 2, H / 2); const last = across ? 0 : 19 + (Math.max(...L.hl.map(h => h.L.length)) - .5) * L.hs * 1.4 + L.hs * .7 + 2; gl.uniform3f(loc('info'), G.x.C.lt ? 1 : 0, across ? -1 : (L.top - oy + last) * 2, C.tb || 1); ['cp', 'ck', 'ca', 'cb', 'ct'].forEach((n, i) => gl.uniform3fv(loc('c' + i), hx(C[n]))); gl.clearColor(0, 0, 0, 0); gl.clear(gl.COLOR_BUFFER_BIT); gl.drawArrays(gl.TRIANGLE_STRIP, 0, 4);
  const b = grab(c); let sum = 0, big = 0, n = 0; for (let i = 0; i < a.d.length; i += 4) { let e = 0; const A = a.d[i + 3] / 255, B = b.d[i + 3] / 255; for (let j = 0; j < 3; j++) e = Math.max(e, Math.abs(a.d[i + j] * A - b.d[i + j] * B)); e = Math.max(e, Math.abs(A - B) * 255); if (!a.d[i + 3] && !b.d[i + 3]) continue; n++; sum += e; if (e > 40) big++; }
  let out = null; if (shot) { const s = document.createElement('canvas'); s.width = W * 2; s.height = H; const g = s.getContext('2d'); g.fillStyle = G.x.C.bg; g.fillRect(0, 0, W * 2, H); g.drawImage(a.c, 0, 0); g.drawImage(b.c, W, 0); out = s.toDataURL(); }
  window.SKIP = true;
  return { mean: sum / n, big: big / n, shot: out };
};
let bad = 0; const browser = await chromium.launch({ args: ['--use-gl=angle', '--use-angle=swiftshader', '--enable-unsafe-swiftshader'] }), frag = glsl(metal);
const looks = ([['paper', 'default'], ['paper', 'white'], ['survival', 'default'], ['survival', 'white'], ['stardust', 'default'], ['cyber', 'default'], ['cyber', 'blue']]).filter(l => !arg('--look') || l[0] === arg('--look'));
const one = async ([look, pal]) => {
  const page = await browser.newPage({ viewport: { width: 1200, height: 900 } }), out = []; page.on('pageerror', e => { if (process.env.DEBUG) console.log(look, String(e)); });
  await page.goto(url); await page.waitForFunction(() => window.RP && window.JN && document.getElementById('ph'), null, { timeout: 40000 });
  await page.evaluate(([l, p]) => { for (const f of [() => RP.set(0, l, p), () => RP.q('sorting')]) try { f(); } catch {} /* 面板要的样例路线被清掉了，会报错，题照开 */ }, [look, pal]);
  await page.evaluate(() => { window.SKIP = true; }); await page.waitForFunction(() => JN.test.sorting && JN.test.sorting.G() && JN.X().ph === 'play', null, { timeout: 40000 });
  const go = (secs, act) => page.evaluate(([secs, act]) => { const T = JN.test.sorting; if (act) (0, eval)('(' + act + ')')(T); for (let i = 0; i < secs * 60; i++) { const G = T.G(); T.I.step(1 / 60, G.now + 1 / 60); } }, [secs, act && act.toString()]);
  const check = async (name, strips) => { const r = await page.evaluate(a => (0, eval)('(' + a.fn + ')')(a), { fn: compare.toString(), frag, shot: !!shots, strips: !!strips }); if (r.shot) { fs.mkdirSync(shots, { recursive: true }); fs.writeFileSync(path.join(shots, `${look}-${pal}-${name}.png`), Buffer.from(r.shot.split(',')[1], 'base64')); } const good = r.mean < (strips ? 4 : 1.5) && r.big < (strips ? 0.02 : 0.003); /* 城市的光晕按三段并一段算，整片会差一格左右；分条图再放宽：原型的距离图高度不是整格，被拉伸了一点，线会错开不到一点 */ if (!good) bad++; out.push(`${good ? '过  ' : '错  '}${look} ${pal} ${name}：平均差 ${r.mean.toFixed(2)}／255，差得多的点 ${(r.big * 100).toFixed(2)}%`); };
  await go(1); await check('放着');
  await go(1, T => T.draw(null, 2)); await check('画到一半');
  await go(1.5, T => T.draw([1, -1, -1, -1])); await check('画完');
  await go(0.4, T => T.pull(60)); await check('拉开一截');
  await page.evaluate(() => { const T = JN.test.sorting, G = T.G(); G.jam = 2; G.k = 3.25; G.strain = 0.8; }); await go(0.3); await check('拽住');
  await page.evaluate(() => { const T = JN.test.sorting, G = T.G(); G.jam = -1; G.strain = 0; G.k = 6; G.ph = 'done'; G.fin = 1; }); await go(2.5); await check('分开了');
  await page.evaluate(() => { const T = JN.test.sorting, G = T.G(), x = G.x; x.data = { ...x.data, b: ['亲眼看见', '听人说的', '梦里的'], o: x.data.o.map((q, i) => [q[0], [0, 1, 2, 1][i]]) }; x.sig = [T.I.sig(G), T.I.sig(G).map(v => 390 - v)]; }); await check('分条图', true);
  console.log(out.join('\n')); await page.close();
};
// 一次开两个，多了软件渲染跑不动
await Promise.all([0, 1].map(async () => { while (looks.length) await one(looks.shift()); }));
await browser.close(); server.close(); console.log(bad ? `有 ${bad} 处不一样` : '着色器和原型一致'); process.exit(bad ? 1 : 0);
