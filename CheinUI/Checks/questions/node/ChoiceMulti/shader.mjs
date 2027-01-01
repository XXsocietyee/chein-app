// 竹简多选的材质逐像素对照：小程序真的 multi.js 加 draw.js 画一张，QZChoiceBamboo.metal 换成 GLSL、用 App 自己算的那 120 个数画一张。
//   node shader.mjs --chengyin <dice/q-next 的检出目录> [--shots <目录>]
// 证明的是算式和喂进去的数一样；Metal 本身没编译过，要在 Mac 上看。
import fs from 'node:fs'; import path from 'node:path'; import { createRequire } from 'node:module'; import { fileURLToPath } from 'node:url';
const need = createRequire(import.meta.url), { chromium } = need('playwright'), arg = n => { const i = process.argv.indexOf(n); return i < 0 ? null : process.argv[i + 1]; };
const here = path.dirname(fileURLToPath(import.meta.url)), X = path.resolve(arg('--chengyin'), 'chengyinhub-xcx'), { bundle } = need(path.join(X, 'scripts/dice-shot/bundle.js')), P = path.join(X, 'pages/playrun/components'), shots = arg('--shots');
const metal = fs.readFileSync(path.join(here, '../../../../Sources/L22StoryRun/Questions/Choice/Bamboo/QZChoiceBamboo.metal'), 'utf8');
const glsl = '#version 300 es\nprecision highp float; precision highp int; precision highp sampler2D;\nuniform float u[120]; uniform sampler2D A; uniform vec3 cb,ck,ca,cp,cz; in vec2 at; out vec4 frag;\n#define QZ_TEX(t,v) texture(t,v).r\n'
  + metal.slice(metal.indexOf('struct QZB'), metal.indexOf('// ---- 入口')).replace(/QZ_U /g, '').replace(/QZ_P /g, '').replace(/texture2d<half>/g, 'sampler2D').replace(/\bstatic /g, '').replace(/\bfloat([234])\b/g, 'vec$1') + 'void main(){frag=CALL(at*2.0,A,cb,ck,ca,cp,cz);}\n';
const b = await chromium.launch({ args: ['--use-gl=angle', '--use-angle=swiftshader', '--enable-unsafe-swiftshader'] }); let bad = 0;
const port = fs.readFileSync(path.join(here, 'port.mjs'), 'utf8').replace(/^export /gm, '');
const page1 = async (look, pal) => {
  const p = await b.newPage({ viewport: { width: 400, height: 900 } }); p.on('pageerror', e => { bad++; console.log(look, String(e).slice(0, 300)); }); await p.setContent('<body></body>');
  for (const [f, n] of [['q-choice/engine/multi.js', 'MU'], ['q-choice/engine/draw.js', 'DR']]) await p.addScriptTag({ content: bundle(path.join(P, f), n) });
  await p.addScriptTag({ content: port + ';window.Bamboo=Bamboo;window.values=values;' });
  return p.evaluate(({ look, pal, glsl, want }) => {
    const names = new Map(), bag = {}, tex = {}; let unit = 0; const G = WebGLRenderingContext.prototype, wrap = (n, f) => { const o = G[n]; G[n] = function (...a) { const r = o.apply(this, a); f(a, r); return r; }; };
    wrap('getUniformLocation', (a, r) => { if (r) names.set(r, a[1]); }); for (const n of ['uniform1f', 'uniform2f', 'uniform3f', 'uniform4f']) wrap(n, a => { bag[names.get(a[0])] = a.slice(1); }); for (const n of ['uniform1fv', 'uniform2fv', 'uniform3fv', 'uniform4fv']) wrap(n, a => { bag[names.get(a[0])] = [...a[1]]; });
    let bound = null; const ids = new Map(); wrap('activeTexture', a => { unit = a[0] - 33984; }); wrap('bindTexture', a => { bound = a[1]; if (a[1]) { tex[unit] = ids.get(a[1]) ?? tex[unit]; } }); wrap('texImage2D', a => { if (a.length === 9 && a[8]) { const v = { w: a[3], h: a[4], fmt: a[6], d: new Uint8Array(a[8].buffer ? a[8].slice() : a[8]) }; ids.set(bound, v); } });
    const list = ['那盘录音带', '一只旧手套', '半张末班船票，背面写着字', '登记簿'], W = 390, make2d = (w, h) => { const canvas = Object.assign(document.createElement('canvas'), { width: w, height: h }); return { canvas, ctx: canvas.getContext('2d') }; }, c1 = make2d(4, 4).ctx, font = DR.fontOf('serif'), measure = (t, z, big) => { c1.font = font(z, big); return c1.measureText(t).width; };
    const cues = [], opt = { options: list.map((t, i) => ({ id: 'o' + i, label: t })), mat: look, W, top: 194, bottom: 736, measure, answer: a => cues.push(a), ready() {}, changed() {}, settle() {}, feel() {} }, mini = MU.createMulti(opt); mini.step(0, 0);
    // 画布上沿凑到和 App 的差四的倍数，两圈晕才落在同一格
    const c0 = Math.floor(mini.g.rows[0].y0 - 16 - 26), top = c0 - 40, H = top + 760, cv = document.createElement('canvas'); cv.width = W * 2; cv.height = 760 * 2; const gl = cv.getContext('webgl', { premultipliedAlpha: true, antialias: false, preserveDrawingBuffer: true }); gl.viewport(0, 0, cv.width, cv.height);
    const draw = DR.createDraw({ gl, make2d, look, pal, W, top, H, k: 2 }); draw.ink(mini.g); draw.paint(mini.g, mini.height);
    const app = new Bamboo(mini.g.rows.map(r => ({ top: r.y0, extent: r.H })), look), [M, B, N] = [tex[0], tex[1], tex[2]], Z = 80, inkW = M.w, inkH = M.h - Z, glowW = B.w, glowH = B.h - Z / 4;
    // 照 QZChoiceBambooMap 拼那张灰图
    const inkY = 515, glowY = inkY + inkH + 1, w = Math.max(1028, inkW), h = glowY + glowH, a = new Uint8Array(w * h);
    for (let y = 0; y < 514; y++) for (let x = 0; x < 514; x++) { const i = (((y + 511) & 511) * 512 + ((x + 511) & 511)) * 2; a[y * w + x] = N.d[i]; a[y * w + 514 + x] = N.d[i + 1]; }
    for (let y = 0; y < inkH; y++) for (let x = 0; x < inkW; x++) a[(inkY + y) * w + x] = M.d[((y + Z) * inkW + x) * 4 + 3];
    for (let y = 0; y < glowH; y++) for (let x = 0; x < glowW; x++) { const i = ((y + Z / 4) * glowW + x) * 2; a[(glowY + y) * w + x] = B.d[i]; a[(glowY + y) * w + glowW + x] = B.d[i + 1]; }
    const c = document.createElement('canvas'); c.width = inkW; c.height = inkH; const g2 = c.getContext('webgl2', { premultipliedAlpha: true, antialias: false, preserveDrawingBuffer: true }), sh = (t, s) => { const o = g2.createShader(t); g2.shaderSource(o, s); g2.compileShader(o); if (!g2.getShaderParameter(o, g2.COMPILE_STATUS)) throw Error(g2.getShaderInfoLog(o)); return o; }, pr = g2.createProgram();
    g2.attachShader(pr, sh(g2.VERTEX_SHADER, '#version 300 es\nin vec2 a;uniform vec2 V;out vec2 at;void main(){at=vec2(a.x*.5+.5,.5-a.y*.5)*V/2.;gl_Position=vec4(a,0.,1.);}')); g2.attachShader(pr, sh(g2.FRAGMENT_SHADER, glsl.replace('CALL', look === 'cyber' ? 'qzbNeon' : 'qzbPaper'))); g2.bindAttribLocation(pr, 0, 'a'); g2.linkProgram(pr); if (!g2.getProgramParameter(pr, g2.LINK_STATUS)) throw Error(g2.getProgramInfoLog(pr)); g2.useProgram(pr);
    g2.bindBuffer(g2.ARRAY_BUFFER, g2.createBuffer()); g2.bufferData(g2.ARRAY_BUFFER, new Float32Array([-1, -1, 1, -1, -1, 1, 1, 1]), g2.STATIC_DRAW); g2.enableVertexAttribArray(0); g2.vertexAttribPointer(0, 2, g2.FLOAT, false, 0, 0); g2.bindTexture(g2.TEXTURE_2D, g2.createTexture()); g2.pixelStorei(g2.UNPACK_ALIGNMENT, 1); g2.texImage2D(g2.TEXTURE_2D, 0, g2.R8, w, h, 0, g2.RED, g2.UNSIGNED_BYTE, a);
    for (const k of [g2.TEXTURE_MIN_FILTER, g2.TEXTURE_MAG_FILTER]) g2.texParameteri(g2.TEXTURE_2D, k, g2.LINEAR); for (const k of [g2.TEXTURE_WRAP_S, g2.TEXTURE_WRAP_T]) g2.texParameteri(g2.TEXTURE_2D, k, g2.CLAMP_TO_EDGE); g2.viewport(0, 0, inkW, inkH); g2.uniform2f(g2.getUniformLocation(pr, 'V'), inkW, inkH);
    const map = { width: W, origin: c0, inkW, inkH, imageW: w, imageH: h, inkY, glowY, glowW, glowH, centered: mini.g.mid, size: mini.g.plan.z }, out = []; let at = 0; const run = s => { for (let i = 0; i < s * 64; i++) { at += 1 / 64; mini.step(1 / 64, at); app.step(1 / 64); } };
    const look1 = name => {
      gl.clearColor(0, 0, 0, 0); draw.paint(mini.g, mini.height); const A = new Uint8Array(cv.width * cv.height * 4), E = new Uint8Array(inkW * inkH * 4); gl.readPixels(0, 0, cv.width, cv.height, 6408, 5121, A);
      g2.uniform1fv(g2.getUniformLocation(pr, 'u'), new Float32Array(values(app, map, (bag.lt ?? [0])[0] > 0.5))); for (const k of ['cb', 'ck', 'ca', 'cp', 'cz']) { const l = g2.getUniformLocation(pr, k); if (l) g2.uniform3fv(l, bag[k] || [0, 0, 0]); } g2.clearColor(0, 0, 0, 0); g2.clear(16384); g2.drawArrays(5, 0, 4); g2.readPixels(0, 0, inkW, inkH, 6408, 5121, E);
      // 都从最下面一行数起：两张的下沿对齐
      let sum = 0, big = 0, lit = 0; for (let i = 0; i < E.length; i += 4) { let e = 0; for (let j = 0; j < 4; j++) e = Math.max(e, Math.abs(E[i + j] - A[i + j])); if (A[i + 3]) lit++; sum += e; if (e > 8) big++; } out.push({ name, mean: sum / lit, big: big / lit, shot: want ? [c.toDataURL(), cv.toDataURL()] : null });
    };
    const tap = i => { mini.choose(i); app.toggle(i); }; run(0.6); look1('摊开一半'); run(2.4); look1('打开'); tap(0); run(0.08); look1('正往外抽'); tap(2); run(1); look1('抽着两根'); mini.submit(); app.submit(); run(1); look1('交了在等');
    mini.receive({ kind: 'wrong', over: false, answers: [] }); app.receive('wrong'); run(0.3); look1('撞回去'); run(2); look1('错了以后'); tap(1); run(1); mini.submit(); app.submit(); mini.receive({ kind: 'win', picks: ['o1'] }); app.receive('right'); run(1); look1('站住一半'); run(2.5); look1('答对以后'); return out;
  }, { look, pal, glsl, want: !!shots });
};
const all = await Promise.all([['paper', 'default'], ['paper', 'blue'], ['cyber', 'default'], ['cyber', 'yellow']].map(async ([l, p]) => (await page1(l, p)).map(r => ({ l, p, ...r }))));
for (const r of all.flat()) { /* 小程序收场前 0.2 秒把材质的钟停住去存成品图，App 不用存图，所以最后那一刻的纸纹差一点点 */ const good = r.mean < (r.name === '答对以后' ? 0.2 : 0.01) && r.big < 0.0005; if (!good) bad++; console.log(`${good ? '过  ' : '错  '}${r.l} ${r.p} ${r.name}：平均差 ${r.mean.toFixed(3)}/255，差超过 8 的像素 ${(r.big * 100).toFixed(3)}%`); if (shots) { fs.mkdirSync(shots, { recursive: true }); r.shot.forEach((s, i) => fs.writeFileSync(path.join(shots, `${r.l}-${r.p}-${r.name}-${i ? '小程序' : 'App'}.png`), Buffer.from(s.split(',')[1], 'base64'))); } }
await b.close(); console.log(bad ? `有 ${bad} 处不一样` : '多选的材质和小程序一致'); process.exit(bad ? 1 : 0);
