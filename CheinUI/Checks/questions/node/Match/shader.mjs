// 着色器逐像素对照：把 QZMatch.metal 换成 GLSL，用原型当时的全部输入各画一遍，和原型的画布比。
//   node shader.mjs --proto <chengyin 的 proto/dice-run 检出目录> [--look paper] [--shots <目录>]
// 证明的是算式和原型一样；Metal 本身没编译过，要在 Mac 上看。
import fs from 'node:fs'; import path from 'node:path'; import http from 'node:http'; import { createRequire } from 'node:module'; import { fileURLToPath } from 'node:url';
const { chromium } = createRequire(import.meta.url)('playwright');
const here = path.dirname(fileURLToPath(import.meta.url)), arg = n => { const i = process.argv.indexOf(n); return i < 0 ? null : process.argv[i + 1]; };
const proto = arg('--proto'), shots = arg('--shots'); if (!proto) { console.error('缺 --proto'); process.exit(2); }
const site = path.resolve(proto, 'proto/run/site'), metal = fs.readFileSync(path.join(here, '../../../../Sources/L22StoryRun/Questions/Match/QZMatch.metal'), 'utf8');

export function glsl(src) {
  const body = src.slice(src.indexOf('struct QZM'), src.indexOf('// ---- 入口'));
  return '#version 300 es\nprecision highp float; precision highp int; precision highp sampler2D;\nuniform float u[120]; uniform sampler2D A; uniform vec3 ck,cp,ci,cg,cr,ca; in vec2 at; out vec4 frag;\n#define QZ_TEX(t,v) texture(t,v).r\n#define atan2(y,x) atan(y,x)\n'
    + body.replace(/QZ_U /g, '').replace(/QZ_P /g, '').replace(/texture2d<half>/g, 'sampler2D').replace(/\bstatic /g, '').replace(/\bfloat([234])\b/g, 'vec$1')
    + 'void main(){vec2 p=at*2.0+vec2(u[22],u[23]);frag=CALL;}\n';
}
const CALL = { paper: 'qzPaper(p,A,ck,cp,cr)', survival: 'qzStone(p,A,ck,cp,ci,cg)', cyber: 'qzNeon(p,A,cp,ci,ca)', stardust: 'qzPhoto(p,A,cp)' };

const mime = { '.html': 'text/html', '.js': 'text/javascript', '.css': 'text/css', '.json': 'application/json', '.svg': 'image/svg+xml' };
const server = http.createServer((q, r) => { const f = path.join(site, decodeURIComponent(q.url.split('?')[0])); if (!f.startsWith(site) || !fs.existsSync(f) || fs.statSync(f).isDirectory()) { r.writeHead(404); return r.end(); } r.writeHead(200, { 'content-type': mime[path.extname(f)] || 'application/octet-stream' }); fs.createReadStream(f).pipe(r); });
await new Promise(r => server.listen(0, '127.0.0.1', r)); const url = `http://127.0.0.1:${server.address().port}/index.html`;

// 记下原型每次画的时候给了着色器什么
const spy = () => {
  const P = WebGLRenderingContext.prototype, S = window.SPY = { names: new Map(), u: {}, tex: {}, on: false, draws: [], px: null, unit: 0 };
  const wrap = (n, f) => { const o = P[n]; P[n] = function (...a) { const r = o.apply(this, a); f.call(this, a, r); return r; }; };
  const mine = c => c.canvas.className === 'mt' || c.canvas.classList.contains('mt') || !c.canvas.className;
  wrap('getUniformLocation', (a, r) => { if (r) S.names.set(r, a[1]); });
  for (const n of ['uniform1f', 'uniform2f', 'uniform4f']) wrap(n, a => { const k = S.names.get(a[0]); if (k) S.u[k] = a.slice(1); });
  for (const n of ['uniform1fv', 'uniform2fv', 'uniform3fv', 'uniform4fv']) wrap(n, a => { const k = S.names.get(a[0]); if (k) S.u[k] = [...a[1]]; });
  wrap('activeTexture', a => { S.unit = a[0] - 33984; });
  wrap('texImage2D', function (a) { if (a.length === 9 && a[2] === 6410 && a[8]) S.tex[S.unit] = { w: a[3], h: a[4], d: new Uint8Array(a[8]) }; });
  wrap('clear', function () { if (S.on && S.draws.length && this.canvas.classList.contains('mt')) S.draws = []; });
  wrap('drawArrays', function () { if (!S.on || !this.canvas.classList.contains('mt')) return; S.draws.push(JSON.parse(JSON.stringify(S.u))); const w = this.canvas.width, h = this.canvas.height; S.px = new Uint8Array(w * h * 4); this.readPixels(0, 0, w, h, 6408, 5121, S.px); S.w = w; S.h = h; });
};
const compare = ({ frag, look, shot, apart }) => {
  const S = window.SPY, d = S.draws.slice(), px = S.px, W = S.w, H = S.h; if (!d.length) return { error: '没抓到' };
  let M = window.MINE; if (!M || M.look !== look || M.apart !== apart) { const c = document.createElement('canvas'), gl = c.getContext('webgl2', { premultipliedAlpha: true, antialias: false }), sh = (t, s) => { const o = gl.createShader(t); gl.shaderSource(o, s); gl.compileShader(o); if (!gl.getShaderParameter(o, gl.COMPILE_STATUS)) throw Error(gl.getShaderInfoLog(o)); return o; };
    const p = gl.createProgram(); gl.attachShader(p, sh(gl.VERTEX_SHADER, '#version 300 es\nin vec2 a;uniform vec2 S;uniform vec4 V;out vec2 at;void main(){at=a*V.zw/2.;vec2 q=(V.xy+a*V.zw)/S*2.-1.;gl_Position=vec4(q.x,-q.y,0.,1.);}')); gl.attachShader(p, sh(gl.FRAGMENT_SHADER, frag)); gl.bindAttribLocation(p, 0, 'a'); gl.linkProgram(p); if (!gl.getProgramParameter(p, gl.LINK_STATUS)) throw Error(gl.getProgramInfoLog(p)); gl.useProgram(p); gl.bindBuffer(gl.ARRAY_BUFFER, gl.createBuffer()); gl.bufferData(gl.ARRAY_BUFFER, new Float32Array([0, 0, 1, 0, 0, 1, 1, 1]), gl.STATIC_DRAW); gl.enableVertexAttribArray(0); gl.vertexAttribPointer(0, 2, gl.FLOAT, false, 0, 0); gl.enable(gl.BLEND); gl.blendFunc(gl.ONE, gl.ONE_MINUS_SRC_ALPHA);
    // 照 QZMatchAtlas 的摆法拼一张：噪点两块（四边各多一圈）、撕口两条、字、晕
    const N = S.tex[0], X = S.tex[1], E = S.tex[2], w = Math.max(1030, X.w), h = 520 + X.h * 2, a = new Uint8Array(w * h);
    for (let y = 0; y < 514; y++) for (let x = 0; x < 514; x++) { const i = (((y + 511) & 511) * 512 + ((x + 511) & 511)) * 2; a[y * w + x] = N.d[i]; a[y * w + 514 + x] = N.d[i + 1]; }
    for (let r = 0; r < 3; r++) for (let x = 0; x < 1024; x++) { a[(514 + r) * w + x] = E.d[x * 2]; a[(517 + r) * w + x] = E.d[x * 2 + 1]; }
    for (let y = 0; y < X.h; y++) for (let x = 0; x < X.w; x++) { a[(520 + y) * w + x] = X.d[(y * X.w + x) * 2]; a[(520 + X.h + y) * w + x] = X.d[(y * X.w + x) * 2 + 1]; }
    // 错开：右边第 i 条的字放到第 i+1 行，等下让着色器去那一行取
    if (apart) { const rh = X.h / apart, b = a.slice(); for (const top of [520, 520 + X.h]) for (let y = 0; y < X.h; y++) { const to = (y + rh) % X.h; for (let x = X.w / 2; x < X.w; x++) a[(top + to) * w + x] = b[(top + y) * w + x]; } }
    gl.bindTexture(gl.TEXTURE_2D, gl.createTexture()); gl.pixelStorei(gl.UNPACK_ALIGNMENT, 1); gl.texImage2D(gl.TEXTURE_2D, 0, gl.R8, w, h, 0, gl.RED, gl.UNSIGNED_BYTE, a); for (const k of [gl.TEXTURE_MIN_FILTER, gl.TEXTURE_MAG_FILTER]) gl.texParameteri(gl.TEXTURE_2D, k, gl.LINEAR); for (const k of [gl.TEXTURE_WRAP_S, gl.TEXTURE_WRAP_T]) gl.texParameteri(gl.TEXTURE_2D, k, gl.CLAMP_TO_EDGE);
    M = window.MINE = { look, apart, gl, c, p, aw: w, ah: h, th: X.h }; }
  const { gl, c, p } = M; c.width = W; c.height = H; gl.viewport(0, 0, W, H); gl.clearColor(0, 0, 0, 0); gl.clear(gl.COLOR_BUFFER_BIT); const loc = n => gl.getUniformLocation(p, n); gl.uniform2f(loc('S'), W, H);
  for (const q of d) { const u = new Float32Array(120), one = k => q[k] ? q[k][0] : 0, [hm] = q.hm;
    u.set([one('H'), one('Nn'), 16, 372, 728, one('cw'), one('T'), one('lt'), one('fa'), one('fc'), q.fc ? q.fc[1] : 0, one('al'), one('side'), hm, apart && one('side') ? (hm + 1) % apart : hm, one('gap'), one('fl'), q.mode ? one('mode') : +(one('side') && one('RR') > 0), q.O[0], q.O[1], one('rot'), one('up'), q.V[0], q.V[1], 780, q.Cc[0], q.Cc[1], M.aw, M.ah, 520, 1, 520 + M.th, 1]);
    for (let i = 0; i < 6; i++) ['RR', 'NR', 'BD', 'BL', 'WT', 'TS', 'CY', 'FL'].forEach((k, j) => { u[40 + i * 8 + j] = q[k] ? q[k][i] : 0; }); if (q.dr) u.set(q.dr, 88);
    gl.uniform1fv(loc('u'), u); gl.uniform4fv(loc('V'), q.V); for (const k of ['ck', 'cp', 'ci', 'cg', 'cr', 'ca']) { const l = loc(k); if (l && q[k]) gl.uniform3fv(l, q[k]); } gl.drawArrays(gl.TRIANGLE_STRIP, 0, 4); }
  const me = new Uint8Array(W * H * 4); gl.readPixels(0, 0, W, H, gl.RGBA, gl.UNSIGNED_BYTE, me); let sum = 0, big = 0, max = 0, lit = 0; for (let i = 0; i < me.length; i += 4) { let e = 0; for (let j = 0; j < 4; j++) e = Math.max(e, Math.abs(me[i + j] - px[i + j])); if (px[i + 3]) lit++; sum += e; if (e > 8) big++; max = Math.max(max, e); }
  return { mean: sum / lit, big: big / lit, max, lit, draws: d.length, shot: shot ? c.toDataURL() : null };
};

let bad = 0; const browser = await chromium.launch({ args: ['--use-gl=angle', '--use-angle=swiftshader', '--enable-unsafe-swiftshader'] });
await Promise.all(Object.keys(CALL).filter(l => !arg('--look') || l === arg('--look')).map(async look => {
  const page = await browser.newPage({ viewport: { width: 1200, height: 900 } }), out = []; page.on('pageerror', e => { if (process.env.DEBUG) console.log(look, String(e)); });
  await page.addInitScript(spy); await page.goto(url); await page.waitForFunction(() => window.RP && window.JN && document.getElementById('ph'), null, { timeout: 30000 });
  await page.evaluate(l => { for (const f of [() => RP.set(0, l, 'default'), () => RP.q('match')]) try { f(); } catch {} /* 面板要的样例路线被清掉了，会报错，题照开 */ }, look); await page.waitForFunction(() => JN.test.match && JN.test.match.G() && JN.test.match.G().split, null, { timeout: 30000 });
  const frag = glsl(metal).replace('CALL', CALL[look]);
  const check = async (name, wait, act, apart) => { if (act) await page.evaluate(act); await page.waitForTimeout(wait); if (!apart) { await page.evaluate(() => { SPY.on = true; SPY.draws = []; const G = JN.test.match.G(); if (G) G.x.kick(); }); await page.waitForFunction(() => SPY.draws.length >= 1 + JN.test.match.G().S.filter(s => s.al >= .01).length, null, { timeout: 5000, polling: 20 }).catch(() => {}); } const r = await page.evaluate(a => { SPY.on = false; return (0, eval)('(' + a.fn + ')')(a); }, { fn: compare.toString(), frag, look, shot: !!shots, apart: apart || 0 }); if (r.shot) { fs.mkdirSync(shots, { recursive: true }); fs.writeFileSync(path.join(shots, `${look}-${name}.png`), Buffer.from(r.shot.split(',')[1], 'base64')); } const good = !r.error && r.mean < 0.6 && r.big < 0.004; if (!good) bad++; out.push(`${good ? 'ok  ' : 'FAIL'} ${look} ${name}：${r.error || `平均差 ${r.mean.toFixed(3)}/255，差超过 8 的像素 ${(r.big * 100).toFixed(3)}%，${r.draws} 块`}`); };
  await check('放着', 900);
  await check('咬上长合', 700, () => { const G = JN.test.match.G(); JN.test.match.bite(0, 0); });
  await check('吃不住', 420, () => { JN.test.match.bite(2, 1); });
  await check('弹开', 250);
  await check('全部合上', 1500, () => { const G = JN.test.match.G(); for (let k = 1; k < G.N; k++) { const r = G.R[k]; if (r.s) r.s.on = null; r.t = 0; r.s = null; r.off = 0; JN.test.match.bite(k, k); } });
  // App 里条的编号和行号没有关系：长合以后也要和左边连成一片，和刚才抓到的那一张一个样
  await check('全部合上，编号和行号错开', 0, null, await page.evaluate(() => JN.test.match.G().SN));
  console.log(out.join('\n')); await page.close();
}));
await browser.close(); server.close(); console.log(bad ? `有 ${bad} 处不一样` : '着色器和原型一致'); process.exit(bad ? 1 : 0);
