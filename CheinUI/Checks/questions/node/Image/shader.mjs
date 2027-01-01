// 着色器逐像素对照：把 QZImage.metal 换成 GLSL，用原型当时的全部输入各画一遍，和原型的画布比。
//   node shader.mjs --proto <chengyin 的 proto/dice-run 检出目录> [--only stardust|paper|survival|cyber] [--shots <目录>]
// 原型的示例图被清掉了，这里现画几张代替。证明的是算式和原型一样；Metal 本身没编译过，要在 Mac 上看。
import fs from 'node:fs'; import path from 'node:path'; import http from 'node:http'; import { createRequire } from 'node:module'; import { fileURLToPath } from 'node:url';
const { chromium } = createRequire(import.meta.url)('playwright');
const here = path.dirname(fileURLToPath(import.meta.url)), arg = n => { const i = process.argv.indexOf(n); return i < 0 ? null : process.argv[i + 1]; };
const proto = arg('--proto'), shots = arg('--shots'), only = arg('--only'); if (!proto) { console.error('缺 --proto'); process.exit(2); }
const site = path.resolve(proto, 'proto/run/site'), metal = fs.readFileSync(path.join(here, '../../../../Sources/L22StoryRun/Questions/Image/QZImage.metal'), 'utf8');

export function glsl(src, paint) {
  const body = src.slice(src.indexOf('struct QZIInk'), src.indexOf('// ---- 入口'));
  return '#version 300 es\nprecision highp float; precision highp int; precision highp sampler2D;\nuniform float u[120]; uniform sampler2D A, S; uniform vec2 view; uniform vec3 bg, ink, k_, acc, gold; out vec4 frag;\n'
    + '#define QZ_FIELD(v) texture(S, (v) / view).r\n#define QZ_TEX(v) texture(A, v).rgb\n#define atan2(y, x) atan(y, x)\n'
    + body.replace(/\bstatic /g, '').replace(/QZ_IN /g, 'QZIInk c, ').replace(/QZ_GO /g, 'c, ').replace(/\bfloat([234])\b/g, 'vec$1')
    + `void main() { vec2 p = vec2(gl_FragCoord.x, 1688.0 - gl_FragCoord.y) * 0.5; QZIInk c = QZIInk(bg, ink, k_, acc, gold); frag = ${paint}(c, p); }\n`;
}
const PAINT = { stardust: 'qziStardust', paper: 'qziPaper', survival: 'qziSurvival', cyber: 'qziCyber' };

const mime = { '.html': 'text/html', '.js': 'text/javascript', '.css': 'text/css', '.json': 'application/json', '.svg': 'image/svg+xml', '.jpg': 'image/jpeg' };
const server = http.createServer((q, r) => { const f = path.join(site, decodeURIComponent(q.url.split('?')[0])); if (!f.startsWith(site) || !fs.existsSync(f) || fs.statSync(f).isDirectory()) { r.writeHead(404); return r.end(); } r.writeHead(200, { 'content-type': mime[path.extname(f)] || 'application/octet-stream' }); fs.createReadStream(f).pipe(r); });
await new Promise(r => server.listen(0, '127.0.0.1', r)); const url = `http://127.0.0.1:${server.address().port}/index.html`;

// 记下原型每次画的时候给了着色器什么
const spy = () => {
  const P = WebGLRenderingContext.prototype, S = window.SPY = { names: new Map(), u: {}, on: false, d: null, unit: 0 }, mine = g => g.canvas.width === 780 && g.canvas.height === 1688;
  const wrap = (n, f) => { const o = P[n]; P[n] = function (...a) { const r = o.apply(this, a); f.call(this, a, r); return r; }; };
  wrap('getUniformLocation', (a, r) => { if (r) S.names.set(r, a[1]); });
  for (const n of ['uniform1i', 'uniform1f', 'uniform3f', 'uniform4f']) wrap(n, function (a) { const k = S.names.get(a[0]); if (k && mine(this)) S.u[k] = a.slice(1); });
  for (const n of ['uniform2fv', 'uniform3fv', 'uniform4fv']) wrap(n, function (a) { const k = S.names.get(a[0]); if (k && mine(this)) S.u[k] = [...a[1]]; });
  wrap('activeTexture', a => { S.unit = a[0] - 33984; });
  wrap('texImage2D', function (a) { if (!mine(this)) return; if (a.length === 6) S.atlas = { w: a[5].width, h: a[5].height, d: a[5].getContext('2d').getImageData(0, 0, a[5].width, a[5].height).data }; else if (a[3] === 512) S.noise = a[8]; else S.F = a[8]; });
  // 不看的那些帧不真画，软件渲染才跑得快
  const draw = P.drawArrays; P.drawArrays = function (...a) { if (!mine(this)) return draw.apply(this, a); if (!S.on) return; draw.apply(this, a); S.on = false; const px = new Uint8Array(780 * 1688 * 4); this.readPixels(0, 0, 780, 1688, 6408, 5121, px); S.d = { u: JSON.parse(JSON.stringify(S.u)), F: S.F.slice(), px }; };
};
const compare = ({ frag, look, shot }) => {
  const S = window.SPY, d = S.d, W = 780, H = 1688; if (!d) return { error: '没抓到' };
  let M = window.MINE; if (!M) { const c = document.createElement('canvas'); c.width = W; c.height = H; const gl = c.getContext('webgl2', { premultipliedAlpha: true, antialias: false }), sh = (t, s) => { const o = gl.createShader(t); gl.shaderSource(o, s); gl.compileShader(o); if (!gl.getShaderParameter(o, gl.COMPILE_STATUS)) throw Error(gl.getShaderInfoLog(o)); return o; };
    const p = gl.createProgram(); gl.attachShader(p, sh(gl.VERTEX_SHADER, '#version 300 es\nin vec2 a;void main(){gl_Position=vec4(a,0.,1.);}')); gl.attachShader(p, sh(gl.FRAGMENT_SHADER, frag)); gl.bindAttribLocation(p, 0, 'a'); gl.linkProgram(p); if (!gl.getProgramParameter(p, gl.LINK_STATUS)) throw Error(gl.getProgramInfoLog(p)); gl.useProgram(p); gl.bindBuffer(gl.ARRAY_BUFFER, gl.createBuffer()); gl.bufferData(gl.ARRAY_BUFFER, new Float32Array([-1, -1, 3, -1, -1, 3]), gl.STATIC_DRAW); gl.enableVertexAttribArray(0); gl.vertexAttribPointer(0, 2, gl.FLOAT, false, 0, 0);
    // 照 QZImageAtlas 的摆法拼：照片在上，噪点两块在下（四边各多一圈）
    const T = S.atlas, N = S.noise, w = T.w, h = T.h + 514, a = new Uint8Array(w * h * 4); a.set(T.d); for (let y = 0; y < 514; y++) for (let x = 0; x < 514; x++) { const i = (((y + 511) & 511) * 512 + ((x + 511) & 511)) * 4; for (const [b, v] of [[0, N[i]], [514, N[i + 1]]]) { const o = ((T.h + y) * w + b + x) * 4; a[o] = a[o + 1] = a[o + 2] = v; } }
    const tex = (u, w, h, f, i, d) => { const t = gl.createTexture(); gl.activeTexture(gl.TEXTURE0 + u); gl.bindTexture(gl.TEXTURE_2D, t); gl.pixelStorei(gl.UNPACK_ALIGNMENT, 1); gl.texImage2D(gl.TEXTURE_2D, 0, i, w, h, 0, f, gl.UNSIGNED_BYTE, d); for (const k of [gl.TEXTURE_MIN_FILTER, gl.TEXTURE_MAG_FILTER]) gl.texParameteri(gl.TEXTURE_2D, k, gl.LINEAR); for (const k of [gl.TEXTURE_WRAP_S, gl.TEXTURE_WRAP_T]) gl.texParameteri(gl.TEXTURE_2D, k, gl.CLAMP_TO_EDGE); };
    tex(0, w, h, gl.RGBA, gl.RGBA, a); M = window.MINE = { gl, c, p, tex, w, h, n: T.h }; }
  const { gl, c, p, tex } = M, q = d.u, F = d.F, plane = new Uint8Array(780 * 1688); for (let y = 0; y < 844; y++) for (let x = 0; x < 390; x++) { const i = (y * 390 + x) * 4; plane[y * 780 + x] = F[i]; plane[y * 780 + 390 + x] = F[i + 1]; plane[(844 + y) * 780 + x] = F[i + 2]; }
  tex(1, 780, 1688, gl.RED, gl.R8, plane); const loc = n => gl.getUniformLocation(p, n), one = k => q[k] ? q[k][0] : 0, all = (k, n) => q[k] || Array(n).fill(0); /* 用不上的，原型那边查不到位置，当 0 */ gl.uniform1i(loc('A'), 0); gl.uniform1i(loc('S'), 1); gl.uniform2f(loc('view'), 390, 844);
  const u = new Float32Array(120), L = all('uL', 4), C = all('uC', 4), J = all('uJ', 3); u.set([one('uT'), one('uInkA'), one('uWin'), one('uBad'), one('uOth'), one('uIn'), ...L.slice(0, 4), ...C.slice(0, 4), J[0], J[1], ...all('uP', 3), one('uPick'), one('uTube'), one('uLt'), 0, 0, 390, 844, 195, 422, M.w, M.h, M.n, 0.5, 6]);
  for (let i = 0; i < 6; i++) u.set([...q.uR.slice(i * 4, i * 4 + 4), ...q.uV.slice(i * 4, i * 4 + 4).map((v, j) => j % 2 ? v * M.n / M.h : v), ...all('uS', 18).slice(i * 3, i * 3 + 3), ...all('uQ', 12).slice(i * 2, i * 2 + 2)], 36 + i * 13);
  gl.uniform1fv(loc('u'), u); for (const [a, b] of [['bg', 'uBg'], ['ink', 'uInk'], ['k_', 'uK'], ['acc', 'uAcc'], ['gold', 'uGold']]) { const l = loc(a); if (l && q[b]) gl.uniform3fv(l, q[b]); }
  gl.viewport(0, 0, W, H); gl.clearColor(0, 0, 0, 0); gl.clear(gl.COLOR_BUFFER_BIT); gl.drawArrays(gl.TRIANGLES, 0, 3); const me = new Uint8Array(W * H * 4); gl.readPixels(0, 0, W, H, gl.RGBA, gl.UNSIGNED_BYTE, me);
  let sum = 0, big = 0, max = 0, lit = 0; for (let i = 0; i < me.length; i += 4) { let e = 0; for (let j = 0; j < 4; j++) e = Math.max(e, Math.abs(me[i + j] - d.px[i + j])); if (d.px[i + 3]) lit++; sum += e; if (e > 12) big++; max = Math.max(max, e); }
  S.d = null; return { mean: sum / lit, big: big / lit, max, lit, shot: shot ? c.toDataURL() : null };
};
// 现画的图：大块颜色、几个圆，长宽各不同
const picture = i => { const [w, h] = [[900, 600], [600, 900], [800, 800], [1000, 560]][i % 4]; return `<svg xmlns="http://www.w3.org/2000/svg" width="${w}" height="${h}"><defs><linearGradient id="g" x2="0" y2="1"><stop stop-color="#e8c48a"/><stop offset="1" stop-color="#3a5a6a"/></linearGradient></defs><rect width="100%" height="100%" fill="url(#g)"/><rect y="${h * .68}" width="100%" height="${h * .32}" fill="#1d2b30"/>${Array.from({ length: i + 2 }, (_, k) => `<circle cx="${w * (k + 1) / (i + 3)}" cy="${h * .6}" r="${w * .07}" fill="#c5482e"/>`).join('')}</svg>`; };

let bad = 0; const browser = await chromium.launch({ args: ['--use-gl=angle', '--use-angle=swiftshader', '--enable-unsafe-swiftshader'] });
await Promise.all(Object.keys(PAINT).filter(l => !only || l === only).map(async look => {
  const page = await browser.newPage({ viewport: { width: 1200, height: 900 } }), out = []; let n = 0; const seen = new Map(); page.on('pageerror', e => { if (process.env.DEBUG) console.log(look, String(e)); });
  await page.route(/assets\/(chapters|refs|covers)\//, r => { const k = r.request().url(); if (!seen.has(k)) seen.set(k, n++); r.fulfill({ contentType: 'image/svg+xml', body: picture(seen.get(k)) }); });
  await page.addInitScript(spy); await page.goto(url); await page.waitForFunction(() => window.RP && window.JN && document.getElementById('ph'), null, { timeout: 30000 });
  await page.waitForTimeout(1200); // 等它自己先把第一屏摆好
  await page.evaluate(l => { for (const f of [() => RP.set(0, l, 'default'), () => RP.q('image')]) try { f(); } catch {} }, look); await page.waitForFunction(() => { const G = JN.kinds.image._.G(); return G && G.R; }, null, { timeout: 30000 });
  // 用虚拟时间，想停在哪一刻就停在哪一刻
  await page.evaluate(() => { JN.fast = true; JN.hold = true; const G = JN.kinds.image._.G(); G.T0 = G.dt0 = JN.now(); });
  const frag = glsl(metal, PAINT[look]);
  const check = async (name, act) => { await page.evaluate(act); const r = await page.evaluate(a => { SPY.on = true; const G = JN.kinds.image._.G(); G.x.kick(G.loop); JN.adv(0.0165); SPY.on = false; return (0, eval)('(' + a.fn + ')')(a); }, { fn: compare.toString(), frag, look, shot: !!shots }); if (r.shot) { fs.mkdirSync(shots, { recursive: true }); fs.writeFileSync(path.join(shots, `${look}-${name}.png`), Buffer.from(r.shot.split(',')[1], 'base64')); } const good = !r.error && r.mean < 1.2 && r.big < 0.012; if (!good) bad++; out.push(`${good ? 'ok  ' : 'FAIL'} ${look} ${name}：${r.error || `平均差 ${r.mean.toFixed(3)}/255，差超过 12 的像素 ${(r.big * 100).toFixed(3)}%，最大 ${r.max}`}`); };
  await check('镜片在看', () => JN.adv(1.4));
  await check('示范画圈', () => JN.adv(1.4));
  await check('放着', () => JN.adv(2.2));
  const shut = i => { const J = JN.kinds.image._, G = J.G(), P = J.path(G, i, 90); J.down(P[0]); G.st.m = 'pen'; G.st.p = P.slice(0, -1); const p = P[P.length - 1]; G.cv.setPointerCapture = () => {}; G.cv.dispatchEvent(Object.assign(new Event('pointermove'), (() => { const b = document.getElementById('ph').getBoundingClientRect(), k = b.width / document.getElementById('ph').offsetWidth; return { pointerId: 1, clientX: b.left + p[0] * k, clientY: b.top + p[1] * k }; })())); };
  await page.evaluate(`window.SHUT = ${shut}`);
  await check('错了 0.3 秒', () => { const G = JN.kinds.image._.G(); SHUT((G.x.data.a + 1) % G.n); JN.adv(0.3); });
  await check('错了 0.8 秒', () => JN.adv(0.5));
  await check('错过的旧样子', () => JN.adv(1.4));
  await check('对了 0.4 秒', () => { const G = JN.kinds.image._.G(); SHUT(G.x.data.a); JN.adv(0.4); });
  await check('对了 1.6 秒', () => JN.adv(1.2));
  console.log(out.join('\n')); await page.close();
}));
await browser.close(); server.close(); console.log(bad ? `有 ${bad} 处不一样` : '着色器和原型一致'); process.exit(bad ? 1 : 0);
