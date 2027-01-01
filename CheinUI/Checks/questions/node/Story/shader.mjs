// 着色器逐像素对照：把 QZStory.metal 换成 GLSL，用原型当时的字、每段写到哪、停了多久各画一遍，和原型的画布比。
//   node shader.mjs --proto <chengyin 的 proto/dice-run 检出目录> [--look paper] [--shots <目录>]
// 那份小数据（StoryChoiceField）也一起对：拼回去的每一格和原型 field() 画的那张图比。
// 证明的是算式和原型一样；Metal 本身没编译过，要在 Mac 上看。
import fs from 'node:fs'; import path from 'node:path'; import http from 'node:http'; import { createRequire } from 'node:module'; import { fileURLToPath } from 'node:url';
import { mapOf, fieldOf, cellOf, SOFT, WET } from './port.mjs';
const { chromium } = createRequire(import.meta.url)('playwright');
const here = path.dirname(fileURLToPath(import.meta.url)), arg = n => { const i = process.argv.indexOf(n); return i < 0 ? null : process.argv[i + 1]; };
const proto = arg('--proto'), shots = arg('--shots'); if (!proto) { console.error('缺 --proto'); process.exit(2); }
const site = path.resolve(proto, 'proto/run/site'), metal = fs.readFileSync(path.join(here, '../../../../Sources/L22StoryRun/Questions/Story/QZStory.metal'), 'utf8');
function glsl(src, call) {
  const body = src.slice(src.indexOf('struct QZSt '), src.indexOf('// ---- 入口'));
  return `#version 300 es
precision highp float; precision highp int; precision highp sampler2D;
uniform float u[50]; uniform sampler2D A, D; uniform vec3 cb, ci, ck, ca, cn, ch; out vec4 frag;
#define QZ_TEX(v) texture(A, v).r
#define QZ_B(i) (texelFetch(D, ivec2((i) % 1024, (i) / 1024), 0).r * 255.0)
` + body.replace(/QZ_A /g, '').replace(/QZ_G /g, '').replace(/\bstatic /g, '').replace(/\bfloat([234])\b/g, 'vec$1') + `void main(){vec2 p=vec2(gl_FragCoord.x,1688.0-gl_FragCoord.y)/2.0;frag=${call};}\n`;
}
const CALL = { paper: 'qzStPaper(p,cb,ci,ck,ch)', survival: 'qzStStone(p,ci,ck,ca,ch)', cyber: 'qzStNeon(p,ci,cn,ch)', stardust: 'qzStPhoto(p,ci,ck,ch)' };
const mime = { '.html': 'text/html', '.js': 'text/javascript', '.css': 'text/css', '.json': 'application/json', '.svg': 'image/svg+xml' };
const server = http.createServer((q, r) => { const f = path.join(site, decodeURIComponent(q.url.split('?')[0])); if (!f.startsWith(site) || !fs.existsSync(f) || fs.statSync(f).isDirectory()) { r.writeHead(404); return r.end(); } r.writeHead(200, { 'content-type': mime[path.extname(f)] || 'application/octet-stream' }); fs.createReadStream(f).pipe(r); });
await new Promise(r => server.listen(0, '127.0.0.1', r)); const url = `http://127.0.0.1:${server.address().port}/index.html`;

// 记下原型每次画的时候给了着色器什么
const spy = () => {
  const P = WebGLRenderingContext.prototype, S = window.SPY = { names: new Map(), u: {}, tex: {}, unit: 0, want: [], got: [] };
  const wrap = (n, f) => { const o = P[n]; P[n] = function (...a) { const r = o.apply(this, a); f.call(this, a, r); return r; }; }, mine = c => c.canvas.classList.contains('st-c');
  wrap('getUniformLocation', (a, r) => { if (r) S.names.set(r, a[1]); });
  for (const n of ['uniform1f', 'uniform2f']) wrap(n, a => { const k = S.names.get(a[0]); if (k) S.u[k] = a.slice(1); });
  for (const n of ['uniform3fv', 'uniform4fv']) wrap(n, a => { const k = S.names.get(a[0]); if (k) S.u[k] = [...a[1]]; });
  wrap('activeTexture', a => { S.unit = a[0] - 33984; });
  wrap('texImage2D', function (a) { if (!mine(this)) return; if (a.length === 9 && a[8]) S.tex[S.unit] = { w: a[3], h: a[4], d: a[8] }; else if (a.length === 6) S.tex[S.unit] = { w: a[5].width, h: a[5].height, d: a[5].getContext('2d').getImageData(0, 0, a[5].width, a[5].height).data }; });
  wrap('drawArrays', function (a) { if (!S.want.length || a[0] !== 5 || !mine(this)) return; const z = JN.story.z(); if (!z || !S.want[0](z)) return; S.want.shift(); const w = this.canvas.width, h = this.canvas.height, px = new Uint8Array(w * h * 4); this.readPixels(0, 0, w, h, 6408, 5121, px);
    S.got.push({ px, w, h, u: JSON.parse(JSON.stringify(S.u)), F: new Uint8Array(S.tex[2].d), T: S.tex[0], B: S.tex[1], N: S.tex[3], now: S.u.t ? S.u.t[0] + z.t0 : null, late: z.x.now(), ex: z.ex, st: z.st, runs: z.runs.map(r => ({ k: r.k, y: r.y, h: r.h, lh: r.lh, L: r.L, s: r.s, gone: r.gone, dw: [...r.dw], tw: [...r.tw], lines: r.lines.map(l => ({ y: l.y, x: l.x, w: l.w, a0: l.a0 })) })) }); });
};
const compare = ({ frag, look, shot, fns, soft, dry }) => {
  const S = window.SPY, G = S.got.shift(); if (!G) return { error: '没抓到' }; const { mapOf, fieldOf, cellOf } = (0, eval)('(' + fns + ')')(), m = mapOf(G.runs, 390, 2), q = G.u, one = k => q[k] ? q[k][0] : 0;
  // 小数据拼回去 = 原型那张图。t 传给着色器时是单精度，「有多湿」会差一点点
  const at0 = now => { const f = fieldOf(G.runs, m, look, now, G.ex || 11, soft, dry); let far = 0; for (let y = 0; y < m.rows; y++) { const Y = y + m.top / 2; if (Y < 0 || Y >= 422) continue; for (let x = 0; x < 195; x++) { const c = cellOf(f, x, y); for (let j = 0; j < 4; j++) far = Math.max(far, Math.abs(c[j] - G.F[(Y * 195 + x) * 4 + j])); } } return { f, far }; };
  // 纸和石的着色器用不到时间，原型那边就查不到这一帧是几点：往回找到对得上的那一毫秒
  let best = at0(G.now ?? G.late); for (let k = 1; G.now == null && best.far > 1.3 && k < 400; k++) { const v = at0(G.late - k / 1000); if (v.far < best.far) best = v; } const f = best.f, field = best.far;
  const w = m.width, h = m.height, a = new Uint8Array(w * h), at = (d, W, H, x, y, j, s) => y < 0 || y >= H ? 0 : d[(y * W + x) * s + j];
  for (let y = 0; y < 514; y++) for (let x = 0; x < 514; x++) { const i = (((y + 511) & 511) * 512 + ((x + 511) & 511)) * 2; a[y * w + x] = G.N.d[i]; a[y * w + 514 + x] = G.N.d[i + 1]; }
  for (let y = 0; y < m.rows; y++) for (let j = 0; j < 3; j++) for (let x = 0; x < 195; x++) a[(516 + y) * w + j * 197 + x] = at(G.B.d, 195, 422, x, y + m.top / 2, j, 4);
  for (let y = 0; y < m.rows * 4; y++) for (let x = 0; x < 780; x++) { const Y = y + m.top * 2; a[(m.printY + y) * w + x] = Math.max(at(G.T.d, 780, 1688, x, Y, 0, 4), at(G.T.d, 780, 1688, x, Y, 1, 4)); a[(m.handY + y) * w + x] = at(G.T.d, 780, 1688, x, Y, 2, 4); }
  const c = document.createElement('canvas'); c.width = 780; c.height = 1688; const gl = c.getContext('webgl2', { premultipliedAlpha: true, antialias: false }), sh = (t, s) => { const o = gl.createShader(t); gl.shaderSource(o, s); gl.compileShader(o); if (!gl.getShaderParameter(o, gl.COMPILE_STATUS)) throw Error(gl.getShaderInfoLog(o)); return o; };
  const p = gl.createProgram(); gl.attachShader(p, sh(gl.VERTEX_SHADER, '#version 300 es\nin vec2 a;void main(){gl_Position=vec4(a,0.,1.);}')); gl.attachShader(p, sh(gl.FRAGMENT_SHADER, frag)); gl.bindAttribLocation(p, 0, 'a'); gl.linkProgram(p); if (!gl.getProgramParameter(p, gl.LINK_STATUS)) throw Error(gl.getProgramInfoLog(p)); gl.useProgram(p);
  gl.bindBuffer(gl.ARRAY_BUFFER, gl.createBuffer()); gl.bufferData(gl.ARRAY_BUFFER, new Float32Array([-1, -1, 1, -1, -1, 1, 1, 1]), gl.STATIC_DRAW); gl.enableVertexAttribArray(0); gl.vertexAttribPointer(0, 2, gl.FLOAT, false, 0, 0); gl.pixelStorei(gl.UNPACK_ALIGNMENT, 1); const loc = n => gl.getUniformLocation(p, n);
  const tex = (unit, W, H, d, mode) => { gl.activeTexture(gl.TEXTURE0 + unit); gl.bindTexture(gl.TEXTURE_2D, gl.createTexture()); gl.texImage2D(gl.TEXTURE_2D, 0, gl.R8, W, H, 0, gl.RED, gl.UNSIGNED_BYTE, d); for (const k of [gl.TEXTURE_MIN_FILTER, gl.TEXTURE_MAG_FILTER]) gl.texParameteri(gl.TEXTURE_2D, k, mode); for (const k of [gl.TEXTURE_WRAP_S, gl.TEXTURE_WRAP_T]) gl.texParameteri(gl.TEXTURE_2D, k, gl.CLAMP_TO_EDGE); };
  tex(0, w, h, a, gl.LINEAR); const dh = Math.ceil(f.bytes.length / 1024), db = new Uint8Array(1024 * dh); db.set(f.bytes); tex(1, 1024, dh, db, gl.NEAREST); gl.uniform1i(loc('A'), 0); gl.uniform1i(loc('D'), 1);
  const u = new Float32Array(50); u.set([390, m.rows * 2, w, h, m.top, m.split, 2, m.printY, 2, m.handY, 516, 195, m.rows, f.lines, one('t'), one('S'), one('Y'), one('G'), one('lt'), 0, q.C ? q.C[0] : 0, q.C ? q.C[1] : 0, ...(q.hy || [-9, -9]), ...(q.gp || [-99, -99])]); u.set(q.rp || [], 26); gl.uniform1fv(loc('u'), u);
  const mix = q.ca && q.ci ? q.ca.map((v, i) => v + (q.ci[i] - v) * 0.25) : [0, 0, 0]; for (const k of ['cb', 'ci', 'ck', 'ca', 'cn', 'ch']) { const l = loc(k); if (l) gl.uniform3fv(l, k === 'ch' ? mix : q[k] || [0, 0, 0]); }
  gl.viewport(0, 0, 780, 1688); gl.drawArrays(gl.TRIANGLE_STRIP, 0, 4); const me = new Uint8Array(780 * 1688 * 4); gl.readPixels(0, 0, 780, 1688, gl.RGBA, gl.UNSIGNED_BYTE, me);
  let sum = 0, big = 0, max = 0, lit = 0; for (let i = 0; i < me.length; i += 4) { let e = 0; for (let j = 0; j < 4; j++) e = Math.max(e, Math.abs(me[i + j] - G.px[i + j])); if (G.px[i + 3] || me[i + 3]) lit++; sum += e; if (e > 8) big++; max = Math.max(max, e); }
  const url = shot ? c.toDataURL() : null; gl.getExtension('WEBGL_lose_context').loseContext(); return { mean: sum / Math.max(1, lit), big: big / Math.max(1, lit), max, lit, field, st: G.st, shot: url };
};
const fns = `function(){${[mapOf, fieldOf, cellOf].join('\n')};return {mapOf,fieldOf,cellOf};}`;
let bad = 0; const browser = await chromium.launch({ args: ['--use-gl=angle', '--use-angle=swiftshader', '--enable-unsafe-swiftshader'] });
await Promise.all(Object.keys(CALL).filter(l => !arg('--look') || l === arg('--look')).map(async look => {
  const page = await browser.newPage({ viewport: { width: 1200, height: 900 } }), out = []; page.on('pageerror', e => { if (process.env.DEBUG) console.log(look, String(e)); });
  await page.addInitScript(spy); await page.goto(url); await page.waitForFunction(() => window.RP && window.JN && document.getElementById('ph'), null, { timeout: 30000 });
  await page.evaluate(l => { for (const f of [() => RP.set(0, l, 'default'), () => RP.q('story')]) try { f(); } catch {} /* 面板要的样例路线被清掉了，会报错，题照开 */ }, look); await page.waitForFunction(() => JN.story.z() && JN.story.z().runs.length, null, { timeout: 30000 });
  const frag = glsl(metal, CALL[look]);
  // 样例只有一段：给它接上第二段，才看得到往上走和收尾
  await page.evaluate(() => { const z = JN.story.z(), s = z.x.data.s, to = z.m.o[0].to; s[to] = { t: '第二样', b: '它往旁边挪了半步，墨点跟着挪了半步。', e: 0, o: [['“坐一会儿吧”，把椅子推过去', '末'], ['不看它，先把灯拨亮', '末']] }; s['末'] = { t: '', b: '灯亮着。', e: 1, o: [] }; });
  const check = async (steps, act) => { const names = Object.keys(steps);
    if (act) await page.evaluate(act);
    // 画到那一刻当场抓，不靠掐时间；挨得近的几刻一起排着抓
    await page.evaluate(f => { SPY.got = []; SPY.want = f.map(v => (0, eval)('(' + v + ')')); const z = JN.story.z(); z.act = z.x.now() + 60; z.dirty = true; z.x.kick(); }, Object.values(steps).map(String)); await page.waitForFunction(() => !SPY.want.length, null, { timeout: 12000, polling: 30 }).catch(() => {});
    for (const name of names) {
      const r = await page.evaluate(a => (0, eval)('(' + a.fn + ')')(a), { fn: compare.toString(), frag, look, fns, soft: SOFT[look], dry: WET[look], shot: !!shots });
      if (r.shot) { fs.mkdirSync(shots, { recursive: true }); fs.writeFileSync(path.join(shots, `${look}-${name}.png`), Buffer.from(r.shot.split(',')[1], 'base64')); }
      const good = !r.error && r.mean < 0.8 && r.big < 0.006 && r.field <= 2; if (!good) bad++; out.push(`${good ? 'ok  ' : 'FAIL'} ${look} ${name}：${r.error || `平均差 ${r.mean.toFixed(3)}/255，差超过 8 的像素 ${(r.big * 100).toFixed(3)}%，最大 ${r.max}；小数据最多差 ${r.field.toFixed(2)}`}`);
    }
  };
  await check({ 进场: z => z.m.b.s > z.m.b.L * 0.4 });
  await check({ 示范: z => z.st === 'go' && z.m.o.some(r => r.s > r.s0 + 20) });
  await check({ 写到一半: z => z.m.o[0].s > z.m.o[0].L * 0.5, 停着: z => Math.max(...z.m.o[0].dw) > 0.7 }, () => { const z = JN.story.z(), r = z.m.o[0], l = r.lines[0]; z.touched = true; z.cur = r; z.dn = true; z.mv = 1e5; z.sd = r.s; z.fx = l.x + l.w * 0.6; z.fy = l.y + r.lh / 2; if (z.mat === 'stardust') z.rp.set([l.x + 60, l.y + 20, z.x.now() - z.t0, 1], 0); });
  await check({ 提示: z => z.runs.some(r => r.k === 'h') }, () => { const z = JN.story.z(); z.dn = false; z.up = z.x.now() + 60; z.x.msg.textContent = '再看看窗台边上'; });
  await check({ 写完: z => z.st === 'set' && z.x.now() - z.tc > 0.3, 往上走: z => z.st === 'set' && z.S > 20, 接上: z => z.st === 'in' && z.prev && z.x.now() - z.ti > 0.15 }, () => { const z = JN.story.z(); z.x.msg.textContent = ''; z.cur = z.m.o[0]; z.auto = z.m.o[0]; });
  await check({ 下一段: z => z.st === 'go' && z.prev });
  await check({ 收尾: z => z.st === 'fin' && z.x.now() - z.tf > 0.3 }, () => { const z = JN.story.z(); z.cur = z.m.o[0]; z.auto = z.m.o[0]; });
  console.log(out.join('\n')); await page.close();
}));
await browser.close(); server.close(); console.log(bad ? `有 ${bad} 处不一样` : '着色器和原型一致'); process.exit(bad ? 1 : 0);
