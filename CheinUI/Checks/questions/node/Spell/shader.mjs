// 着色器逐像素对照：把 QZSpell.metal 换成 GLSL，用原型当时的字、痕迹和灯管各画一遍，和原型的画布比。
//   node shader.mjs --proto <chengyin 的 proto/dice-run 检出目录> [--shots <目录>]
// 每一步比两遍：一遍用原型画好的字，只看着色器；一遍照 App 的做法用服务器给的残字（stub.json）自己拼，看整件事和原型差多少。
// 第二遍放宽到 2/255、2%：浏览器量字的框会取整，字边差不到一个像素；灯管从切过的残字收中线，断口形状也不完全一样。
// 证明的是算式和原型一样；Metal 本身没编译过，要在 Mac 上看。
import fs from 'node:fs'; import path from 'node:path'; import http from 'node:http'; import { createRequire } from 'node:module'; import { fileURLToPath } from 'node:url'; import { source } from './stub.mjs';
const { chromium } = createRequire(import.meta.url)('playwright');
const here = path.dirname(fileURLToPath(import.meta.url)), arg = n => { const i = process.argv.indexOf(n); return i < 0 ? null : process.argv[i + 1]; };
const proto = arg('--proto'), shots = arg('--shots'); if (!proto) { console.error('缺 --proto'); process.exit(2); }
const site = path.resolve(proto, 'proto/run/site'), metal = fs.readFileSync(path.join(here, '../../../../Sources/L22StoryRun/Questions/Spell/QZSpell.metal'), 'utf8');
const slots = JSON.parse(fs.readFileSync(path.join(here, 'stub.json'), 'utf8')).slots.map(s => s.stub);

function glsl(src, call) {
  const body = src.slice(src.indexOf('struct QZSp '), src.indexOf('// ---- 入口'));
  return `#version 300 es
precision highp float; precision highp int; precision highp sampler2D;
uniform float u[172]; uniform sampler2D A, F, L, G; uniform vec3 ck, ca, cp, cz; out vec4 frag;
#define QZ_TEX(v) texture(A, v).r
#define QZ_RUB(p) texture(F, (p) / vec2(u[0], u[1])).rg
#define QZ_LIT(p) texture(L, (p) / vec2(u[0], u[1])).r
#define QZ_GLOW(p) texture(G, (p) / vec2(u[0], u[1])).rg
` + body.replace(/QZ_A /g, '').replace(/QZ_G /g, '').replace(/\bstatic /g, '').replace(/\bfloat([234])\b/g, 'vec$1')
    + `void main(){vec2 p=vec2(gl_FragCoord.x,u[1]-gl_FragCoord.y);frag=${call};}\n`;
}
const CALL = { survival: 'qzSpStone(p,ck,ca)', paper: 'qzSpPaper(p,ck,cp)', stardust: 'qzSpPhoto(p,cp)', cyber: 'qzSpNeon(p,ca,cp,cz)' };

const mime = { '.html': 'text/html', '.js': 'text/javascript', '.css': 'text/css', '.json': 'application/json', '.svg': 'image/svg+xml' };
const server = http.createServer((q, r) => { const f = path.join(site, decodeURIComponent(q.url.split('?')[0])); if (!f.startsWith(site) || !fs.existsSync(f) || fs.statSync(f).isDirectory()) { r.writeHead(404); return r.end(); } r.writeHead(200, { 'content-type': mime[path.extname(f)] || 'application/octet-stream' }); 
  // 缺口偏哪边以服务器给的为准：城市那套原型是看灯管挑的，和服务器看字形挑的不一定一样
  if (path.basename(f) === 'q.js') { const s = fs.readFileSync(f, 'utf8'), k = 'G.vs.push(v)'; if (s.split(k).length !== 2) throw Error('原型变了，接不进去'); return r.end(s.replace(k, `v.o=${JSON.stringify(slots.map(s => s.o))}[v.i],${k}`)); }
  fs.createReadStream(f).pipe(r); });
await new Promise(r => server.listen(0, '127.0.0.1', r)); const url = `http://127.0.0.1:${server.address().port}/index.html`;

// 记下原型每次画的时候给了着色器什么
const spy = () => {
  const P = WebGLRenderingContext.prototype, S = window.SPY = { names: new Map(), u: {}, tex: {}, unit: 0 };
  const wrap = (n, f) => { const o = P[n]; P[n] = function (...a) { const r = o.apply(this, a); f.call(this, a, r); return r; }; };
  wrap('getUniformLocation', (a, r) => { if (r) S.names.set(r, a[1]); });
  for (const n of ['uniform1f', 'uniform2f']) wrap(n, a => { const k = S.names.get(a[0]); if (k) S.u[k] = a.slice(1); });
  for (const n of ['uniform3fv', 'uniform4fv']) wrap(n, a => { const k = S.names.get(a[0]); if (k) S.u[k] = [...a[1]]; });
  wrap('activeTexture', a => { S.unit = a[0] - 33984; });
  wrap('texImage2D', a => { if (a.length === 9 && a[8]) S.tex[S.unit] = { w: a[3], h: a[4], d: new Uint8Array(a[8]) }; });
  wrap('drawArrays', function () { const G = window.JN && JN.test && JN.test.spell && JN.test.spell.G(); if (!S.on || !G || this.canvas !== G.m.can) return; const w = this.canvas.width, h = this.canvas.height; S.px = new Uint8Array(w * h * 4); this.readPixels(0, 0, w, h, 6408, 5121, S.px); S.w = w; S.h = h; S.on = false; S.shot = JSON.parse(JSON.stringify(S.u)); S.T = { ...S.tex }; });
};
const compare = ({ frag, look, shot, extra, app }) => {
  const S = window.SPY, G = JN.test.spell.G(), q = S.shot, W = S.w, H = S.h, px = S.px; if (!px) return { error: '没抓到' };
  const c = document.createElement('canvas'); c.width = W; c.height = H; const gl = c.getContext('webgl2', { premultipliedAlpha: true, antialias: false }), sh = (t, s) => { const o = gl.createShader(t); gl.shaderSource(o, s); gl.compileShader(o); if (!gl.getShaderParameter(o, gl.COMPILE_STATUS)) throw Error(gl.getShaderInfoLog(o)); return o; };
  const p = gl.createProgram(); gl.attachShader(p, sh(gl.VERTEX_SHADER, '#version 300 es\nin vec2 a;void main(){gl_Position=vec4(a,0.,1.);}')); gl.attachShader(p, sh(gl.FRAGMENT_SHADER, frag)); gl.linkProgram(p); if (!gl.getProgramParameter(p, gl.LINK_STATUS)) throw Error(gl.getProgramInfoLog(p)); gl.useProgram(p);
  gl.bindBuffer(gl.ARRAY_BUFFER, gl.createBuffer()); gl.bufferData(gl.ARRAY_BUFFER, new Float32Array([-1, -1, 1, -1, -1, 1, 1, 1]), gl.STATIC_DRAW); gl.enableVertexAttribArray(0); gl.vertexAttribPointer(0, 2, gl.FLOAT, false, 0, 0); gl.pixelStorei(gl.UNPACK_ALIGNMENT, 1);
  // 照 QZSpellPlate 的摆法拼一张：噪点两块（四边各多一圈）、字、晕
  const n = G.x.data.text.length, co = n <= 5 ? n : Math.ceil(n / 2), ro = Math.ceil(n / co), ix = G.b[0] + 36, iy = G.b[1] + 26, iw = co * G.cw, ih = ro * G.ch, inkY = 516, stubY = inkY + ih + 2, bloomY = stubY + (app ? ih + 2 : 0), bw = Math.floor(iw / 4) + 24, bh = Math.floor(ih / 4) + 24, w = Math.max(1030, iw + 2), h = bloomY + bh + 2, a = new Uint8Array(w * h), N = S.T[2];
  for (let y = 0; y < 514; y++) for (let x = 0; x < 514; x++) { const i = (((y + 511) & 511) * 512 + ((x + 511) & 511)) * 2; a[y * w + x] = N.d[i]; a[y * w + 514 + x] = N.d[i + 1]; }
  if (app) { // 照 QZSpellPlate.write：放上去的字一块，残字一块，晕按拼好的样子糊
    const T = new Function(app.source + '; return { ink, isCut, far };')(), neon = look === 'cyber', cw = G.cw, ch = G.ch, all = new Float32Array(iw * ih), tube = k => neon ? JN.tube(k, cw, ch, Math.max(5, Math.min(8.5, cw * .03))) : k;
    G.vs.forEach((v, n) => { const s = app.slots[n], rest = tube(T.ink(s, cw, ch, neon)), l = v.ch ? tube(JN.glyph(v.ch.t, cw, ch, neon ? 1.06 : 0)) : new Float32Array(cw * ch);
      for (let y = 0; y < ch; y++) for (let x = 0; x < cw; x++) { const p = y * cw + x, X = v.x - ix + x, Y = v.y - iy + y, o = G.won ? l[p] : T.isCut(s, x, y, cw, ch, neon) ? Math.max(rest[p], l[p]) : rest[p]; a[(inkY + Y) * w + X] = l[p] * 255; a[(stubY + Y) * w + X] = o * 255; all[Y * iw + X] = T.far(v, v.x + x, v.y + y, cw, ch, s.o, JN.u.fb) < 1 ? l[p] : o; } });
    if (look === 'stardust') { const q = new Float32Array(bw * bh); for (let y = 0; y < ih >> 2; y++) for (let x = 0; x < iw >> 2; x++) q[(y + 12) * bw + x + 12] = all[y * 4 * iw + Math.min(iw - 1, x * 4 + 1)]; JN.blur(q, bw, bh, 4, 3).forEach((v, i) => { a[(bloomY + (i / bw | 0)) * w + i % bw] = Math.min(1, Math.max(0, v)) * 255; }); }
  } else for (let y = 0; y < ih; y++) for (let x = 0; x < iw; x++) a[(inkY + y) * w + x] = G.m.g[(iy + y) * W + ix + x] * 255;
  if (look === 'stardust' && !app) for (let y = 0; y < bh; y++) for (let x = 0; x < bw; x++) { const X = ix + (x - 12) * 4, Y = iy + (y - 12) * 4; if (X >= 0 && Y >= 0 && X < W && Y < H) a[(bloomY + y) * w + x] = G.m.l[Y * W + X] * 255; }
  const tex = (unit, name, w, h, fi, f, d) => { gl.activeTexture(gl.TEXTURE0 + unit); gl.bindTexture(gl.TEXTURE_2D, gl.createTexture()); gl.texImage2D(gl.TEXTURE_2D, 0, fi, w, h, 0, f, gl.UNSIGNED_BYTE, d); for (const k of [gl.TEXTURE_MIN_FILTER, gl.TEXTURE_MAG_FILTER]) gl.texParameteri(gl.TEXTURE_2D, k, gl.LINEAR); for (const k of [gl.TEXTURE_WRAP_S, gl.TEXTURE_WRAP_T]) gl.texParameteri(gl.TEXTURE_2D, k, gl.CLAMP_TO_EDGE); gl.uniform1i(gl.getUniformLocation(p, name), unit); };
  tex(0, 'A', w, h, gl.R8, gl.RED, a); const F = S.T[1], L = S.T[3], O = S.T[4]; tex(1, 'F', F.w, F.h, gl.RG8, gl.RG, F.d); tex(2, 'L', L.w, L.h, gl.R8, gl.RED, L.d); tex(3, 'G', O.w, O.h, gl.RG8, gl.RG, O.d);
  const u = new Float32Array(172), one = k => q[k] ? q[k][0] : 0; u.set([W, H, ...(q.C || [0, 0])]); u.set(q.B || G.b, 4); u.set(q.R || G.sh, 8); u.set([one('T'), one('W'), one('I'), one('lt'), 0, G.vs.length, w, h, ix, iy, iw, ih, inkY, bloomY, G.cw, G.ch, F.w, F.h, app ? 0.5 : 0, stubY], 12); if (app) G.vs.forEach((v, i) => { u[160 + i] = 1; }); if (q.dr) u.set(q.dr, 32);
  G.vs.forEach((v, i) => u.set([v.x, v.y, v.o[0], v.o[1], v.i, v.ch ? 1 : 0, 0, 0], 64 + i * 8));
  if (extra) { u[13] = 0; u[16] = extra.pulse || 0; G.vs.forEach((v, i) => { if (extra.bad) { u[70 + i * 8] = G.cw * 0.14; u[71 + i * 8] = -G.ch * 0.1; } }); }
  gl.uniform1fv(gl.getUniformLocation(p, 'u'), u); for (const k of ['ck', 'ca', 'cp', 'cz']) { const l = gl.getUniformLocation(p, k); if (l && q[k]) gl.uniform3fv(l, q[k]); }
  gl.viewport(0, 0, W, H); gl.clearColor(0, 0, 0, 0); gl.clear(gl.COLOR_BUFFER_BIT); gl.drawArrays(gl.TRIANGLE_STRIP, 0, 4);
  const me = new Uint8Array(W * H * 4); gl.readPixels(0, 0, W, H, gl.RGBA, gl.UNSIGNED_BYTE, me); let sum = 0, big = 0, lit = 0; for (let i = 0; i < me.length; i += 4) { let e = 0; for (let j = 0; j < 4; j++) e = Math.max(e, Math.abs(me[i + j] - px[i + j])); if (px[i + 3]) lit++; sum += e; if (e > 24) big++; }
  let other = null; if (shot) { const z = document.createElement('canvas'); z.width = W; z.height = H; const im = new ImageData(W, H); for (let y = 0; y < H; y++) for (let x = 0; x < W * 4; x++) im.data[y * W * 4 + x] = px[(H - 1 - y) * W * 4 + x]; z.getContext('2d').putImageData(im, 0, 0); other = z.toDataURL(); }
  const out = { mean: sum / lit, big: big / lit, shot: shot ? c.toDataURL() : null, other }; gl.getExtension('WEBGL_lose_context').loseContext(); return out;
};

let bad = 0; const browser = await chromium.launch({ args: ['--use-gl=angle', '--use-angle=swiftshader', '--enable-unsafe-swiftshader'] });
await Promise.all(Object.keys(CALL).map(async look => {
  const page = await browser.newPage({ viewport: { width: 1200, height: 900 } }), out = []; page.on('pageerror', e => { if (process.env.DEBUG) console.log(look, String(e)); });
  await page.addInitScript(spy); await page.goto(url); await page.waitForFunction(() => window.RP && window.JN && document.getElementById('ph'), null, { timeout: 30000 });
  await page.evaluate(l => { for (const f of [() => RP.set(0, l, 'default'), () => RP.q('spell')]) try { f(); } catch {} }, look); await page.waitForFunction(() => JN.test.spell && JN.test.spell.G() && JN.test.spell.G().m, null, { timeout: 30000 });
  const frag = glsl(metal, CALL[look]);
  const check = async (name, wait, act, extra) => {
    if (act) await page.evaluate(act); await page.waitForTimeout(wait);
    await page.evaluate(() => { SPY.px = null; SPY.on = true; const G = JN.test.spell.G(); if (G) { if (G.won) G.m.W = .5; G.m.dirty = true; G.m.draw(JN.now()); } });
    for (const app of extra ? [{ slots, source }] : [null, { slots, source }]) {
      const tag = name + (app ? '·残字' : ''), r = await page.evaluate(a => (0, eval)('(' + a.fn + ')')(a), { fn: compare.toString(), frag, look, shot: !!shots, extra, app });
      if (r.shot) { fs.mkdirSync(shots, { recursive: true }); for (const [k, v] of [['', r.shot], ['-原型', r.other]]) if (app || k) fs.writeFileSync(path.join(shots, `${look}-${name}${k}.png`), Buffer.from(v.split(',')[1], 'base64')); }
      const good = !r.error && (extra || (app ? r.mean < 2 && r.big < 0.02 : r.mean < 1.2 && r.big < 0.01)); if (!good) bad++;
      out.push(`${good ? 'ok  ' : 'FAIL'} ${look} ${tag}：${r.error || (extra ? '原型没有，只画出来看' : `平均差 ${r.mean.toFixed(3)}/255，差超过 24 的像素 ${(r.big * 100).toFixed(3)}%`)}`);
    }
  };
  await check('示范过后', 2600);
  await check('全摸一遍', 1500, () => { JN.test.spell.all(); JN.test.spell.all(); });
  await check('填上还没摸', 700, () => { const G = JN.test.spell.G(); G.vs.forEach((v, i) => { const b = G.bl.find(b => !b.v && b.t === G.x.data.text[v.i]); if (b) JN.test.spell.put(b.t, i); }); });
  await check('长合到一半', 900, () => { const G = JN.test.spell.G(); G.vs.forEach((v, i) => JN.test.spell.scrub(i)); G.idle = JN.now() - 1; G.won = JN.now() - .1; G.x.kick(); });
  // 原型没有的几种样子：不比，只画出来看
  await check('等回执', 50, null, { pulse: 1 }); await check('答错错开', 50, null, { bad: 1 });
  console.log(out.join('\n')); await page.close();
}));
await browser.close(); server.close(); console.log(bad ? `有 ${bad} 处不一样` : '着色器和原型一致'); process.exit(bad ? 1 : 0);
