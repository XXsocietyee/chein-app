// 着色器逐像素对照：把 QZChoiceBamboo.metal 换成 GLSL，用原型当时的全部输入各画一遍，和原型的画布比。
//   node shader.mjs --proto <chengyin 的 proto/dice-run 检出目录> [--look paper] [--shots <目录>]
// 证明的是算式和原型一样；Metal 本身没编译过，要在 Mac 上看。
import fs from 'node:fs'; import path from 'node:path'; import http from 'node:http'; import { createRequire } from 'node:module'; import { fileURLToPath } from 'node:url';
const { chromium } = createRequire(import.meta.url)('playwright');
const here = path.dirname(fileURLToPath(import.meta.url)), arg = n => { const i = process.argv.indexOf(n); return i < 0 ? null : process.argv[i + 1]; };
const proto = arg('--proto'), shots = arg('--shots'); if (!proto) { console.error('缺 --proto'); process.exit(2); }
const site = path.resolve(proto, 'proto/run/site'), metal = fs.readFileSync(path.join(here, '../../../../Sources/L22StoryRun/Questions/Choice/Bamboo/QZChoiceBamboo.metal'), 'utf8');

const glsl = src => '#version 300 es\nprecision highp float; precision highp int; precision highp sampler2D;\nuniform float u[120]; uniform sampler2D A; uniform vec3 cb,ck,ca,cp,cz; in vec2 at; out vec4 frag;\n#define QZ_TEX(t,v) texture(t,v).r\n'
  + src.slice(src.indexOf('struct QZB'), src.indexOf('// ---- 入口')).replace(/QZ_U /g, '').replace(/QZ_P /g, '').replace(/texture2d<half>/g, 'sampler2D').replace(/\bstatic /g, '').replace(/\bfloat([234])\b/g, 'vec$1')
  + 'void main(){frag=CALL(at*2.0,A,cb,ck,ca,cp,cz);}\n';
const CALL = { paper: 'qzbPaper', cyber: 'qzbNeon', survival: 'qzbStone', stardust: 'qzbPhoto' };

const mime = { '.html': 'text/html', '.js': 'text/javascript', '.css': 'text/css', '.json': 'application/json', '.svg': 'image/svg+xml' };
const server = http.createServer((q, r) => { const f = path.join(site, decodeURIComponent(q.url.split('?')[0])); if (!f.startsWith(site) || !fs.existsSync(f) || fs.statSync(f).isDirectory()) { r.writeHead(404); return r.end(); } r.writeHead(200, { 'content-type': mime[path.extname(f)] || 'application/octet-stream' }); fs.createReadStream(f).pipe(r); });
await new Promise(r => server.listen(0, '127.0.0.1', r)); const url = `http://127.0.0.1:${server.address().port}/index.html`;

// 记下原型每次画的时候给了着色器什么
const spy = () => {
  const P = WebGLRenderingContext.prototype, S = window.SPY = { names: new Map(), all: new Map(), tex: new Map(), unit: new Map(), n: 0 };
  const wrap = (n, f) => { const o = P[n]; P[n] = function (...a) { const r = o.apply(this, a); f.call(this, a, r); return r; }; };
  const bag = c => S.all.get(c) || S.all.set(c, {}).get(c), pics = c => S.tex.get(c) || S.tex.set(c, {}).get(c);
  wrap('getUniformLocation', (a, r) => { if (r) S.names.set(r, a[1]); });
  for (const n of ['uniform1f', 'uniform2f', 'uniform3f', 'uniform4f']) wrap(n, function (a) { const k = S.names.get(a[0]); if (k) bag(this)[k] = a.slice(1); });
  for (const n of ['uniform3fv', 'uniform4fv']) wrap(n, function (a) { const k = S.names.get(a[0]); if (k) bag(this)[k] = [...a[1]]; });
  wrap('activeTexture', function (a) { S.unit.set(this, a[0] - 33984); });
  wrap('texImage2D', function (a) { if (a.length === 9 && a[8]) pics(this)[S.unit.get(this) || 0] = { w: a[3], h: a[4], d: new Uint8Array(a[8]) }; });
  // 不截的那些帧不画：软件渲染一帧要好几百毫秒
  const draw = P.drawArrays; P.drawArrays = function (...a) { if (S.on || !this.canvas.classList.contains('ch-c')) return draw.apply(this, a); };
  wrap('drawArrays', function () { if (!S.on || !this.canvas.classList.contains('ch-c')) return; const w = this.canvas.width, h = this.canvas.height, px = new Uint8Array(w * h * 4); this.readPixels(0, 0, w, h, 6408, 5121, px); S.got = { u: JSON.parse(JSON.stringify(bag(this))), tex: pics(this), px, w, h }; S.n++; });
};
const compare = ({ frag, shot }) => {
  const { u: q, tex, px, w: W, h: H } = window.SPY.got, M = tex[0], B = tex[1], N = tex[2];
  let G = window.MINE; if (!G) { const c = document.createElement('canvas'), gl = c.getContext('webgl2', { premultipliedAlpha: true, antialias: false }), sh = (t, s) => { const o = gl.createShader(t); gl.shaderSource(o, s); gl.compileShader(o); if (!gl.getShaderParameter(o, gl.COMPILE_STATUS)) throw Error(gl.getShaderInfoLog(o)); return o; };
    const p = gl.createProgram(); gl.attachShader(p, sh(gl.VERTEX_SHADER, '#version 300 es\nin vec2 a;uniform vec2 V;out vec2 at;void main(){at=vec2(a.x*.5+.5,.5-a.y*.5)*V/2.;gl_Position=vec4(a,0.,1.);}')); gl.attachShader(p, sh(gl.FRAGMENT_SHADER, frag)); gl.bindAttribLocation(p, 0, 'a'); gl.linkProgram(p); if (!gl.getProgramParameter(p, gl.LINK_STATUS)) throw Error(gl.getProgramInfoLog(p)); gl.useProgram(p); gl.bindBuffer(gl.ARRAY_BUFFER, gl.createBuffer()); gl.bufferData(gl.ARRAY_BUFFER, new Float32Array([-1, -1, 1, -1, -1, 1, 1, 1]), gl.STATIC_DRAW); gl.enableVertexAttribArray(0); gl.vertexAttribPointer(0, 2, gl.FLOAT, false, 0, 0);
    // 照 QZChoiceBambooMap 的摆法拼一张：噪点两块（四边各多一圈）、字、两圈晕并排
    const w = Math.max(1028, M.w), inkY = 515, glowY = inkY + M.h + 1, h = glowY + B.h, a = new Uint8Array(w * h);
    for (let y = 0; y < 514; y++) for (let x = 0; x < 514; x++) { const i = (((y + 511) & 511) * 512 + ((x + 511) & 511)) * 2; a[y * w + x] = N.d[i]; a[y * w + 514 + x] = N.d[i + 1]; }
    for (let y = 0; y < M.h; y++) for (let x = 0; x < M.w; x++) a[(inkY + y) * w + x] = M.d[y * M.w + x];
    for (let y = 0; y < B.h; y++) for (let x = 0; x < B.w; x++) { a[(glowY + y) * w + x] = B.d[(y * B.w + x) * 2]; a[(glowY + y) * w + B.w + x] = B.d[(y * B.w + x) * 2 + 1]; }
    gl.bindTexture(gl.TEXTURE_2D, gl.createTexture()); gl.pixelStorei(gl.UNPACK_ALIGNMENT, 1); gl.texImage2D(gl.TEXTURE_2D, 0, gl.R8, w, h, 0, gl.RED, gl.UNSIGNED_BYTE, a); for (const k of [gl.TEXTURE_MIN_FILTER, gl.TEXTURE_MAG_FILTER]) gl.texParameteri(gl.TEXTURE_2D, k, gl.LINEAR); for (const k of [gl.TEXTURE_WRAP_S, gl.TEXTURE_WRAP_T]) gl.texParameteri(gl.TEXTURE_2D, k, gl.CLAMP_TO_EDGE);
    G = window.MINE = { gl, c, p, w, h, inkY, glowY }; }
  const { gl, c, p } = G, loc = n => gl.getUniformLocation(p, n); c.width = W; c.height = H; gl.viewport(0, 0, W, H); gl.clearColor(0, 0, 0, 0); gl.clear(gl.COLOR_BUFFER_BIT);
  const u = new Float32Array(120); const one = k => q[k] ? q[k][0] : 0; /* 这套材料没用到的量，原型的编译器会去掉 */ u.set([...q.S, ...q.R, q.J[0], q.J[1], one('T'), one('I'), one('lt'), one('sz'), one('W'), one('K'), one('A'), ...q.P, G.w, G.h, G.inkY, G.glowY, B.w, B.h]); u.set(q.sl, 24); u.set(q.st, 56); if (q.dr) u.set(q.dr, 88);
  gl.uniform1fv(loc('u'), u); gl.uniform2f(loc('V'), W, H); for (const k of ['cb', 'ck', 'ca', 'cp', 'cz']) { const l = loc(k); if (l) gl.uniform3fv(l, q[k] || [0, 0, 0]); } gl.drawArrays(gl.TRIANGLE_STRIP, 0, 4);
  const me = new Uint8Array(W * H * 4); gl.readPixels(0, 0, W, H, gl.RGBA, gl.UNSIGNED_BYTE, me); let sum = 0, big = 0, lit = 0; for (let i = 0; i < me.length; i += 4) { let e = 0; for (let j = 0; j < 4; j++) e = Math.max(e, Math.abs(me[i + j] - px[i + j])); if (px[i + 3]) lit++; sum += e; if (e > 8) big++; }
  return { mean: sum / lit, big: big / lit, lit, shot: shot ? c.toDataURL() : null };
};

let bad = 0; const browser = await chromium.launch({ args: ['--use-gl=angle', '--use-angle=swiftshader', '--enable-unsafe-swiftshader'] });
await Promise.all(Object.keys(CALL).filter(l => !arg('--look') || l === arg('--look')).map(async look => {
  const page = await browser.newPage({ viewport: { width: 1200, height: 900 } }), out = []; page.on('pageerror', e => { if (process.env.DEBUG) console.log(look, String(e)); });
  await page.addInitScript(spy); await page.goto(url); await page.waitForFunction(() => window.RP && window.JN && document.getElementById('ph'), null, { timeout: 30000 });
  await page.evaluate(l => { JN.fast = true; for (const f of [() => RP.set(0, l, 'default'), () => RP.q('choice')]) try { f(); } catch {} }, look);
  await page.waitForFunction(() => JN.test.choice.G() && JN.test.choice.G().it, null, { timeout: 30000 });
  const frag = glsl(metal).replace('CALL', CALL[look]);
  // 用虚拟时间一步一步走，截到哪一刻都一样
  const check = async (name, seconds, act) => {
    if (act) await page.evaluate(act);
    const r = await page.evaluate(a => { SPY.on = false; JN.adv(Math.max(0, a.seconds - .0165)); SPY.on = true; SPY.n = 0; { const Q = JN.test.choice, G = Q.G(); if (!G.busy && !G.dead && !Object.keys(G.f).length) { Q.down('z', [195, G.it[0].t + 9]); Q.up('z'); } /* 静下来以后原型不再画，点一下让它再画一帧 */ } JN.adv(.0165); if (!SPY.n) return { error: '没抓到' }; return (0, eval)('(' + a.fn + ')')(a); }, { fn: compare.toString(), frag, seconds, shot: !!shots });
    if (r.shot) { fs.mkdirSync(shots, { recursive: true }); fs.writeFileSync(path.join(shots, `${look}-${name}.png`), Buffer.from(r.shot.split(',')[1], 'base64')); }
    const good = !r.error && r.mean < 0.02 && r.big < 0.0005; if (!good) bad++; out.push(`${good ? 'ok  ' : 'FAIL'} ${look} ${name}：${r.error || `平均差 ${r.mean.toFixed(3)}/255，差超过 8 的像素 ${(r.big * 100).toFixed(3)}%`}`);
  };
  await check('进场展开', .45);
  await check('示范', 1.2);
  await check('推了一句半', .5, () => JN.test.choice.push('a', 1.5, true));
  await check('全部压着', .2, () => { JN.test.choice.up('a'); const G = JN.test.choice.G(); JN.test.choice.auto(G.it.findIndex(q => !q.o[1])); for (let i = 0; i < 200 && G.st !== 'hold'; i++) JN.adv(.0165); });
  await check('压垮', .12, () => { const G = JN.test.choice.G(); for (let i = 0; i < 200 && G.st !== 'crush'; i++) JN.adv(.0165); });
  await check('弹开', .7);
  await check('坏在原地', 2.5);
  await check('站住', 2.2, () => { const G = JN.test.choice.G(); JN.test.choice.auto(G.it.findIndex(q => q.o[1])); });
  console.log(out.join('\n')); await page.close();
}));
await browser.close(); server.close(); console.log(bad ? `有 ${bad} 处不一样` : '着色器和原型一致'); process.exit(bad ? 1 : 0);
