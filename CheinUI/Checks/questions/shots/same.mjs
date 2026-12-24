// 网页对照图：七种题在同一套主题里的整条路（到了 → 题 → 示范 → 拖 → 对一步 → 错一次 → 做完 → 回应 → 收回故事；另走一遍半路返回）。
//   PROTO=<proto/dice-run 的检出目录> node CheinUI/Checks/questions/shots/same.mjs survival               七种全来
//   PROTO=… node …/same.mjs survival match order            只来这几种
//   PROTO=… OUT=/tmp/x node …/same.mjs survival match       存到别处
// 要 playwright（带 chromium）和 ImageMagick；FONTS=装着 @fontsource/noto-sans-sc、noto-serif-sc 的 node_modules，不给就用 npm 装到临时目录。
// 网页钟就是 clock/vclock.js，原样放进页面最前面；进题的走法照 clock/webflow.py。原型一个字不改，只在送给浏览器时加那一行 <script>。
// 显卡是软件算的，一帧很慢：先空走一遍记下哪几帧要画，再走一遍只画那几帧。两遍逐帧的数对不上会报错。
import { createRequire } from 'node:module';
import { execFileSync } from 'node:child_process';
import http from 'node:http';
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const HERE = path.dirname(fileURLToPath(import.meta.url)), SITE = path.join(process.env.PROTO || '.', 'proto/run/site');
const [LOOK = 'survival', ...only] = process.argv.slice(2), PAL = LOOK === 'paper' ? 'yellow' : 'default', OUT = process.env.OUT || path.join(HERE, 'same', LOOK);
if (!fs.existsSync(path.join(SITE, 'index.html'))) { console.error('PROTO 要指到 proto/dice-run 的检出目录'); process.exit(1); }
const need = createRequire(import.meta.url), { chromium } = (() => { try { return need('playwright'); } catch { return createRequire(execFileSync('npm', ['root', '-g']).toString().trim() + '/')('playwright'); } })();
let FONTS = process.env.FONTS; if (!FONTS) { const d = path.join(os.tmpdir(), 'same-fonts'); FONTS = path.join(d, 'node_modules'); if (!fs.existsSync(FONTS)) { fs.mkdirSync(d, { recursive: true }); execFileSync('npm', ['i', '--prefix', d, '@fontsource/noto-sans-sc@5', '@fontsource/noto-serif-sc@5'], { stdio: 'inherit' }); } }

const KINDS = ['match', 'order', 'sorting', 'choice', 'spell', 'image', 'story'], DOT = LOOK === 'survival' || LOOK === 'stardust', AT = { match: 1, order: .7, sorting: 1, choice: 1.8, spell: 1, image: 1, story: 1.6 };
const MOMENTS = [['00', '到了'], ['01', '点后0.2'], ['02', '点后0.7'], ['03', '开0'], ['04', '开0.2'], ['05', '开0.5'], ['06', '开0.8'], ['07', '打开停住'], ['08', '能玩'], ['09', '示范'], ['10', '拖着'], ['11', '咬上0.5'], ['12', '错1.1'], ['13', '错1.8'], ['14', '做完'], ['15', '回应写完'],
  ['16', '继续0.03'], ['17', '继续0.1'], ['18', '继续0.2'], ['19', '继续0.3'], ['20', '继续0.4'], ['21', '继续0.6'], ['22', '继续0.8'], ['23', '继续1.2'], ['24', '继续3'], ['25', '返回0.05'], ['26', '返回0.15'], ['27', '返回0.3'], ['28', '返回0.45'], ['29', '返回0.6'], ['30', '返回1']];
const NO = Object.fromEntries(MOMENTS.map(([n, m]) => [m, n]));

/* ---------- 本机小站 ---------- */
const MIME = { html: 'text/html', js: 'text/javascript', css: 'text/css', webp: 'image/webp', jpg: 'image/jpeg', png: 'image/png', svg: 'image/svg+xml', woff2: 'font/woff2' };
const srv = http.createServer((q, r) => {
  const p = decodeURIComponent(q.url.split('?')[0]); if (p === '/vclock.js') { r.writeHead(200, { 'content-type': MIME.js }); return r.end(`(${pre})();\n` + fs.readFileSync(path.join(HERE, 'clock/vclock.js'), 'utf8')); }
  const f = p.startsWith('/__fonts/') ? path.join(FONTS, '@fontsource', path.normalize(p.slice(9))) : path.join(SITE, path.normalize(p));
  fs.readFile(f, (e, b) => { if (e) { r.writeHead(404); return r.end(); } r.writeHead(200, { 'content-type': MIME[f.split('.').pop()] || 'application/octet-stream' }); if (p === '/index.html') b = b.toString().replace(/<meta charset/, '<script src="vclock.js"></script>\n<meta charset'); r.end(b); });
}).listen(0, '127.0.0.1');
await new Promise(r => srv.on('listening', r)); const BASE = `http://127.0.0.1:${srv.address().port}/index.html`;

/* ---------- 网页钟之前：让两遍走得一模一样（时间从零起、随机数定种子、等图不占时间），再把显卡的活管起来 ---------- */
function pre() {
  let seed = 1; Math.random = () => { seed = seed * 48271 % 2147483647; return (seed - 1) / 2147483646; };
  const X = window.__X = { seed: v => { seed = v; }, need: null, want: new Set(), wait: 0, n: () => window.V ? V.n : -1 }, D0 = 1766448000000;
  /* 网页钟装好就算「开始」，开页时一拍都不先走：先走几拍要看下载快慢 */ let clock; Object.defineProperty(window, 'V', { configurable: true, get: () => clock, set: v => { v.go = 1; clock = v; } });
  performance.now = () => 0; Date.now = () => D0;
  const hold = p => { X.wait++; let on = 1; const off = () => { if (on) { on = 0; X.wait--; } }; p.then(off, off); setTimeout0(off, 4000); return p; }, setTimeout0 = window.setTimeout.bind(window), raf0 = window.requestAnimationFrame.bind(window); X.frame = () => new Promise(r => raf0(() => raf0(() => raf0(() => raf0(r)))));
  const de = HTMLImageElement.prototype.decode; HTMLImageElement.prototype.decode = function () { return hold(de.call(this)); };
  const fl = FontFaceSet.prototype.load; FontFaceSet.prototype.load = function (...a) { return hold(fl.apply(this, a)); };
  const sd = Object.getOwnPropertyDescriptor(HTMLImageElement.prototype, 'src'); Object.defineProperty(HTMLImageElement.prototype, 'src', { ...sd, set(v) { if (!/^data:/.test(v) && this.loading !== 'lazy') hold(new Promise(r => { this.addEventListener('load', r, { once: true }); this.addEventListener('error', r, { once: true }); })); sd.set.call(this, v); } });
  /* 网页钟第一次看见一段过渡时，会把浏览器真时间已经走掉的几毫秒也算进去，截图那会儿更会自己走完：刚冒出来的先按住（X.still），网页钟来看时再从 0 放开。跟着滚动走的那种不归钟管，照常 */
  const g0 = document.getAnimations.bind(document), ga = () => g0().filter(a => a.timeline === document.timeline), met = new WeakSet(), kept = new Set(); X.still = () => { for (const a of ga()) if (!met.has(a) && !kept.has(a) && a.playState === 'running') { kept.add(a); a.pause(); a.currentTime = 0; } };
  document.getAnimations = () => { for (const a of kept) { kept.delete(a); met.add(a); if (a.playState === 'paused') { a.play(); a.currentTime = 0; } } const l = ga(); for (const a of l) if (!met.has(a)) { met.add(a); if (a.playState === 'running') a.currentTime = 0; } return l; };
  /* 顺滑滚动本来归浏览器的真时间管：换成同一条曲线（时长 √距离/60 秒、最多 0.72 秒、ease-in-out），跟着网页钟走 */
  const st = Element.prototype.scrollTo; Element.prototype.scrollTo = function (o, y) { if (!o || typeof o !== 'object' || o.behavior !== 'smooth') return st.call(this, ...arguments); const a = this.scrollTop, b = Math.max(0, Math.min(this.scrollHeight - this.clientHeight, o.top ?? a)), ms = Math.min(Math.sqrt(Math.abs(b - a)), 43.2) / 60 * 1000, t0 = performance.now(), id = this.__sm = (this.__sm || 0) + 1; if (ms < 1) return;
    const e = x => { let u = x; for (let i = 0; i < 8; i++) { const f = 3 * .42 * u * (1 - u) * (1 - u) + 3 * .58 * u * u * (1 - u) + u * u * u - x, d = 3 * .42 * (1 - u) * (1 - 3 * u) + 3 * .58 * u * (2 - 3 * u) + 3 * u * u; if (Math.abs(d) < 1e-4) break; u -= f / d; } return u * u * (3 - 2 * u); };
    let last = a; const f = () => { if (this.__sm !== id || Math.abs(this.scrollTop - last) > 2) return; const k = Math.min(1, (performance.now() - t0) / ms); this.scrollTop = last = a + (b - a) * e(k); last = this.scrollTop; if (k < 1) requestAnimationFrame(f); }; requestAnimationFrame(f); };
  /* 画布：空走时一笔不画，只记下最后一次画在哪一拍；有人来取画面（截图、drawImage、toDataURL）就把那一拍记进名单 */
  let ids = 0; const key = c => (c.__id ||= ++ids) + ':' + c.__n; X.mark = c => { if (c.__gl && c.__n != null) X.want.add(key(c)); };
  for (const P of [WebGLRenderingContext.prototype, WebGL2RenderingContext.prototype]) for (const k of ['drawArrays', 'drawElements', 'clear', 'drawArraysInstanced', 'drawElementsInstanced']) { const f = P[k]; if (f) P[k] = function (...a) { const c = this.canvas; c.__gl = 1; if (this.getParameter(this.FRAMEBUFFER_BINDING)) return f.apply(this, a); c.__n = X.n(); if (X.need && X.need.has(key(c))) return f.apply(this, a); }; }
  const di = CanvasRenderingContext2D.prototype.drawImage; CanvasRenderingContext2D.prototype.drawImage = function (c, ...a) { if (c.__gl) X.mark(c); return di.call(this, c, ...a); };
  const du = HTMLCanvasElement.prototype.toDataURL; HTMLCanvasElement.prototype.toDataURL = function (...a) { X.mark(this); return du.apply(this, a); };
}

/* ---------- 页面里的手和每种题的走法 ---------- */
function hands() {
  const r1 = v => Math.round(v * 10) / 10, r2 = v => Math.round(v * 100) / 100, X = window.__X;
  window.zz = ms => new Promise(r => setTimeout(r, ms)); window.up = (f, ms = 20000) => new Promise((r, j) => { const t = performance.now(), k = () => { let v = 0; try { v = f(); } catch (e) {} v ? r() : performance.now() - t > ms ? j(new Error('等不到 ' + f)) : setTimeout(k, 40); }; k(); });
  window.LOG = []; window.EV = {}; window.TOUCH = []; window.__rec = ''; window.__t0 = 0; const now = () => performance.now(), T = () => Math.round(now() - __t0), ev = n => { if (EV[n] == null) EV[n] = T(); };
  /* 到某件事之后 sec 秒 */
  window.after = (n, sec) => new Promise(r => { const k = () => EV[n] != null && T() - EV[n] >= sec * 1000 - 17 ? r() : setTimeout(k, 8); k(); });
  const R = e => { if (!e || !e.isConnected) return null; const q = JN.u.rect(e); return [q.x, q.y, q.w, q.h].map(r1); }, op = e => e && e.isConnected ? r2(+getComputedStyle(e).opacity) : null, $ = s => SCR.querySelector(s);
  window.COLS = ['ms', '段', '故事滚到', '正文透明度', '最后一行', '题面', '题面透明度', '话', '话的位置', '话透明度', '提示钮透明度', '进题的字还在', '成品', '成品透明度', '故事里那一行', '故事里的图', '故事里的图透明度', '返回钮透明度', '宠物', '宠物透明度', '心'];
  const tk = V.tick; V.tick = async dt => { await tk(dt); while (X.wait > 0) await V.real(1); X.still(); if (!__rec) return; /* 故事卡的浮出跟着滚动走，浏览器真画一帧才更新 */ const sc = $('.rd').scrollTop, jn_ = !!$('.jn'); if (/返|回/.test(__rec) || sc !== X.sc || jn_ !== X.jn) { X.sc = sc; X.jn = jn_; await X.frame(); } const j = $('.jn'), rd = $('.rd'), x = JN.X();
    if (x) ev('开'); if (x && x.ph === 'play') ev('能动'); if (x && x.ph === 'read') ev('做完'); if (window.__w0 != null && S.wrong > __w0) ev('错');
    const c = $('.nx[data-i="' + __i + '"]'), st = c && c.previousElementSibling, im = c && c.querySelector('.jnim,.ec-ink,.ec-pic'), sh = c && c.style.display !== 'none', pt = document.querySelector('#ph .scr>.pt'), m = j && j.querySelector('.jn-m'), q = j && j.querySelector('.jn-q'), o = j && j.querySelector('.jn-o');
    LOG.push([T(), __rec, r1(rd.scrollTop), op(rd), st && st.matches('.jn-st,.ec-st') ? R(st.lastElementChild) : null, R(q), op(q), m ? m.textContent.trim() : null, m && m.textContent.trim() ? R(m) : null, op(m), op(j && j.querySelector('.jn-h:not([hidden])')), j ? +!!j.querySelector('.jn-e') : null, R(o), op(o), sh ? R(c) : null, sh ? R(im) : null, sh && im ? (getComputedStyle(im).visibility === 'hidden' ? 0 : op(im)) : null, op(document.querySelector('#ph .scr>.tophd .cb')), R(pt), op(pt), ST().hp]); X.still(); };
  /* 一帧一帧推到某件事之后 sec 秒，差不过半帧 */
  window.reach = async (n, sec) => { while (EV[n] == null || T() - EV[n] < sec * 1000 - 17) await V.tick(1000 / 30); await V.show(); };
  /* 按钮：按下、抬起都是指针事件；抬起那一下落在整帧上，后面的时刻才准 */
  window.press = async (el, n, rec) => { const q = JN.u.rect(el), x = q.x + q.w / 2, y = q.y + q.h / 2, e = pe('down', x, y); if (!el.contains(e)) throw new Error('点到的不是它：' + e.className); await V.run(66); pe('up', x, y); __rec = rec; EV[n] = T(); e.dispatchEvent(new MouseEvent('click', { bubbles: true, cancelable: true, detail: 1 })); X.still(); while (X.wait > 0) await V.real(1); X.still(); /* 故事卡的浮出要等浏览器真画一帧才启动；别的过渡先按住，不许趁这会儿自己走 */ await X.frame(); await V.real(0); X.still(); };

  /* 手指。坐标是 390 宽里的；down 找到谁就一直按着谁，move 和 up 都给它，和真的手指一样 */
  window.pe = (k, x, y) => { x = r1(x); y = r1(y); const b = ph().getBoundingClientRect(), z = b.width / 390, cx = b.left + x * z, cy = b.top + y * z, e = window.__el && k !== 'down' ? __el : document.elementFromPoint(cx, cy); e.setPointerCapture = e.releasePointerCapture = () => {}; window.__el = k === 'up' ? null : e; window.__at = [x, y]; TOUCH.push([T(), k, x, y]); e.dispatchEvent(new PointerEvent('pointer' + k, { bubbles: true, cancelable: true, composed: true, pointerId: 1, pointerType: 'touch', isPrimary: true, button: 0, buttons: k === 'up' ? 0 : 1, clientX: cx, clientY: cy })); return e; };
  /* 沿折线走：a~b 是这一段占整条的几分之几，stop() 为真就停 */
  const slide = async (P, ms, a = 0, b = 1, stop) => { const L = [0]; for (let i = 1; i < P.length; i++) L[i] = L[i - 1] + Math.hypot(P[i][0] - P[i - 1][0], P[i][1] - P[i - 1][1]); if (!a) { pe('down', ...P[0]); await zz(16); } const n = Math.max(1, Math.round(ms * (b - a) / 16)); for (let k = 1; k <= n; k++) { if (stop && stop()) return; const s = (a + (b - a) * k / n) * L[L.length - 1]; let i = 1; while (i < P.length - 1 && L[i] < s) i++; const f = (s - L[i - 1]) / (L[i] - L[i - 1] || 1); pe('move', P[i - 1][0] + (P[i][0] - P[i - 1][0]) * f, P[i - 1][1] + (P[i][1] - P[i - 1][1]) * f); await zz(16); } }, lift = () => pe('up', ...__at);
  const fresh = () => { window.__w0 = S.wrong; }, mid = async function* (P, ms, stop, at = .5) { await slide(P, ms, 0, at); await zz(200); yield '拖着'; await slide(P, ms, at, 1, stop); }, wrong = async function* () { await after('错', 1.1); yield '错1.1'; await after('错', 1.8); yield '错1.8'; }, read = () => up(() => JN.X().ph === 'read');
  const jn = { match: () => JN.test.match.G(), order: () => JN._od.G(), sorting: () => JN.test.sorting.G(), spell: () => JN.test.spell.G(), image: () => JN.kinds.image._.G(), story: () => JN.story.z(), choice: () => JN.play.G() };

  /* 竹简（纸本、城市默认的选择）：手放在最上面一句往下推，或放在最下面一句往上推，把别的句子压扁，只剩一句时松手就算选了它 */
  const BAM = { ready: () => up(() => { const G = JN.test.choice.G(); return JN.X().ph === 'play' && !G.intro && !G.nud && !G.busy && EV['示范'] != null; }).then(() => zz(300)), demo: async () => { await up(() => { const G = JN.test.choice.G(); return G && !G.intro && G.nud && G.a.x > .16; }); ev('示范'); }, screen: () => JN.test.choice.G().it.map(q => q.o[0]),
    async *play() { const G = JN.test.choice.G(), n = G.n, full = (i, k) => G.it.slice(i, k).reduce((v, q) => v + q.H - 11, 0), ms = P => 500 + Math.abs(P[1][1] - P[0][1]) * 3, ways = q => [q.i > 0 && [[195, G.it[0].cy], [195, G.it[0].cy + full(0, q.i) + 4]], q.i < n - 1 && [[195, G.it[n - 1].cy], [195, G.it[n - 1].cy - full(q.i + 1, n) - 4]]].filter(Boolean);
      const bad = G.it.find(q => !q.o[1]), ok = G.it.find(q => q.o[1]) || G.it[0]; if (bad && G.it.some(q => q.o[1])) { fresh(); let first = 1; for (const P of ways(bad)) { if (first) { yield* mid(P, ms(P)); first = 0; } else await slide(P, ms(P)); lift(); await zz(120); } if (G.sel !== bad) throw new Error('没压到只剩那一句'); ev('咬上'); await after('咬上', .5); yield '咬上0.5'; yield* wrong(); await up(() => !G.busy && bad.fail >= 1); await zz(800); }
      for (const P of ways(ok)) { await slide(P, ms(P)); lift(); await zz(120); } await read(); } };
  window.KIND = {
    match: { ready: () => after('能动', 1.5), demo: () => after('能动', 2.4), screen: () => jn.match().S.slice().sort((a, b) => a.slot - b.slot).map(s => s.t),
      async *play() { const G = jn.match(), px = (a, b) => [(a + G.ox - 195) * G.sc + 195, b * G.sc + G.top + G.oy], line = (s, k) => { const y0 = (s.slot + .5) * G.H, y1 = (k + .5) * G.H; return [px(300 + s.x, y0), px(300 + s.x, y0 + (y1 - y0) * .85), px(292, y1)]; }, on = s => () => s.on;
        const s0 = G.S.find(s => s.i < G.N && s.slot !== s.i) || G.S.find(s => s.i < G.N); yield* mid(line(s0, s0.i), 900, on(s0)); await up(on(s0)); ev('咬上'); lift(); await after('咬上', .5); yield '咬上0.5'; await after('咬上', 2);
        fresh(); const k = G.R.findIndex(r => !r.ok), b = G.S.find(s => !s.done && s.i !== k); await slide(line(b, k), 700, 0, 1, on(b)); await up(on(b)); lift(); yield* wrong(); await up(() => !G.R[k].t || G.R[k].off && now() / 1000 - G.R[k].off > 1.4); await zz(700);
        for (let i = 0; i < G.N; i++) { if (G.R[i].ok) continue; const s = G.S.find(s => s.i === i); await slide(line(s, i), 700, 0, 1, on(s)); await up(on(s)); lift(); await up(() => G.R[i].said); await zz(700); } await read(); } },
    order: { ready: async () => { await up(() => jn.order().ph === 'play' && !jn.order().clr); await zz(200); }, demo: () => after('能动', 1.3), screen: () => { const G = jn.order(); return G.s.slice().sort((a, b) => a.slot - b.slot).map(s => JN.X().data.o[s.i]); },
      async *play() { const G = jn.order(), line = (s, k) => { const y = G.top + G.h * (s.slot + .5); return [[250, y], [258, y - G.h * (s.slot - k)]]; }, wipe = async () => { const t = G.tool; await slide([[t.x, t.y - 8], [t.x, G.end + 30]], 1500, 0, 1, () => G.over); lift(); }, off = () => G.s.filter(s => s.slot !== s.i).sort((a, b) => a.i - b.i);
        yield* mid(line(off()[0], off()[0].i), 900); lift(); ev('咬上'); await after('咬上', .5); yield '咬上0.5'; if (!off().length) throw new Error('放对一条就全对了，没法故意错');
        await zz(300); fresh(); await wipe(); yield* wrong(); await zz(700); while (off().length) { const s = off()[0]; await slide(line(s, s.i), 600); lift(); await zz(400); } await zz(500); await wipe(); await read(); } },
    sorting: { ready: () => after('能动', 1.5), demo: () => after('能动', 3.5), screen: () => jn.sorting().L.rows.map(r => r.t),
      async *play() { let G = jn.sorting(); const way = (V, a, b) => { const R = G.L.rows, X = V.map(v => 195 + v * 105), P = [G.raw.slice()]; for (let i = a; i < b; i++) P.push([X[i], R[i].y0 - 9.5], [X[i], R[i].y1 + 7.5]); if (b === R.length) P.push([X[b - 1], R[b - 1].y1 + 18], [X[b - 1], R[b - 1].y1 + 170]); /* 多往下带一段：整页认「往左横划超过 70 点」，抬手会弹出宠物那一屏把题盖住 */ return P; }, pull = async () => { for (let n = 0; n < 6 && G.ph === 'pull'; n++) { let p; await up(() => p = [[270, 318, 60], [100, 52, 60], [270, 318, 150], [100, 52, 150]].find(q => { const b = ph().getBoundingClientRect(), e = document.elementFromPoint(b.left + q[0], b.top + G.L.top + q[2]); return e && e.closest('.jn'); })); const y = G.L.top + p[2]; await slide([[p[0], y], [p[1], y + 235]], 1200, 0, 1, () => G.ph !== 'pull'); lift(); await zz(120); } };
        let V = JN.test.sorting.right(); const n = V.length; yield* mid(way(V, 0, 1), 900, null, .75); lift(); ev('咬上'); await after('咬上', .5); yield '咬上0.5'; await zz(300);
        fresh(); const B = V.slice(); B[n - 1] *= -1; await slide(way(B, 1, n), 650 * (n - 1)); lift(); await zz(400); await pull(); yield* wrong(); await up(() => G.ph === 'draw'); await zz(500);
        for (;;) { V = JN.test.sorting.right(); await slide(way(V, G.lock, V.length), 650 * (V.length - G.lock)); lift(); await zz(400); await pull(); const g = G; await up(() => JN.X().ph === 'read' || jn.sorting() !== g); if (JN.X().ph === 'read') return; await zz(900); G = jn.sorting(); } } },
    choice: { ready: async () => { await up(() => jn.choice().ph === 'play'); await zz(400); }, demo: async () => { const G = jn.choice(); await up(() => G.tz > .4); }, screen: () => jn.choice().o.map(o => o.t),
      async *play() { const G = jn.choice(), line = q => G.M.hand(G, q)[0].map(p => [p[1], p[2]]), ms = q => 500 + Math.abs(G.M.need(q)) * 400, bad = G.o.find(o => !o.ok), ok = G.o.find(o => o.ok); if (bad) { fresh(); yield* mid(line(bad), ms(bad)); lift(); ev('咬上'); await after('咬上', .5); yield '咬上0.5'; yield* wrong(); await up(() => G.ph === 'play' && G.now > G.full); await zz(800); }
        await slide(line(ok), ms(ok)); lift(); await read(); } },
    spell: { ready: async () => { await up(() => !jn.spell().demo); await zz(300); }, demo: () => after('能动', 1.4), screen: () => jn.spell().bl.map(b => b.t),
      async *play() { const G = jn.spell(), D = JN.X().data, to = v => [v.x / 2 + G.cw / 4, G.y0 + v.y / 2 + G.ch / 4 + 26], line = (t, v) => { const q = JN.u.rect(G.bl.find(b => b.t === t && !b.v).e); return [[q.x + q.w / 2, q.y + q.h / 2], to(v)]; }, rub = async a => { for (const v of a) { const x = v.x / 2, y = G.y0 + v.y / 2, P = []; for (let j = 0; j <= 7; j++) P.push([x + G.cw / 2 * (j % 2 ? .95 : .05), y + G.ch / 2 * (.05 + .9 * j / 7)]); await slide(P, 1100); lift(); await zz(80); } };
        const need = G.vs.map(v => D.text[v.i]), last = G.vs.length - 1, bad = G.bl.find(b => !need.includes(b.t)).t; let first = 1; for (let i = 0; i <= last; i++) { if (i === last) fresh(); const P = line(i === last ? bad : need[i], G.vs[i]); if (first) { yield* mid(P, 700); lift(); ev('咬上'); await after('咬上', .5); yield '咬上0.5'; first = 0; } else { await slide(P, 500); lift(); } await zz(200); }
        for (let n = 0; n < 3 && !G.said; n++) { await rub(G.vs); await zz(500); } yield* wrong(); await zz(700); await slide(line(need[last], G.vs[last]), 500); lift(); await zz(250); for (let n = 0; n < 3 && !G.won; n++) { await rub([G.vs[last]]); await zz(500); } await read(); } },
    image: { ready: async () => { await up(() => jn.image().ph === 'play' && !jn.image().demo && !jn.image().fade); await zz(100); }, demo: () => after('能动', 3.2), screen: () => jn.image().x.data.im.map(s => s.split('/').pop()),
      async *play() { const G = jn.image(), a = G.x.data.a, line = i => JN.kinds.image._.path(G, i, 60).map(p => [p[0], p[1]]), shut = p => () => G.ph === p; fresh(); yield* mid(line((a + 1) % G.n), 1400, shut('bad')); lift(); await up(shut('bad')); ev('咬上'); await after('咬上', .5); yield '咬上0.5'; yield* wrong(); await up(shut('play')); await zz(800); await slide(line(a), 1400, 0, 1, shut('win')); lift(); await read(); } },
    story: { ready: async () => { await up(() => jn.story().st === 'go'); await zz(500); }, demo: async () => { const z = jn.story(); await up(() => z.st === 'go' && now() / 1000 - z.tg > 2.1); }, screen: () => jn.story().m.o.map(r => r.text),
      async *play() { let first = 1; for (;;) { const z = jn.story(), r = z.m.o[0]; for (const l of r.lines) { if (z.st !== 'go') break; const P = [[l.x + 4, l.y + r.lh / 2], [l.x + l.w + 6, l.y + r.lh / 2]], ms = Math.max(600, l.w * 5), stop = () => z.st !== 'go'; if (first) { yield* mid(P, ms, stop); first = 0; } else await slide(P, ms, 0, 1, stop); await up(() => z.st !== 'go' || r.s >= l.a0 + l.w - 6, 4000).catch(() => {}); lift(); } await up(() => z.st !== 'go'); ev('咬上'); if (!window.__one) { window.__one = 1; await after('咬上', .5); yield '咬上0.5'; } await up(() => JN.X().ph === 'read' || jn.story().st === 'go'); if (JN.X().ph === 'read') return; await zz(400); } } }
  };
  if (!window.__dot) KIND.choice = BAM;
}

/* ---------- 走一遍 ---------- */
const HIDE = '.jn-go:focus-visible,.jn button:focus-visible{outline:none!important}#ph .cap,#ph .sb{visibility:hidden!important}.qz-f,.twp,.twb{display:none!important}#ph{border-radius:0!important;-webkit-mask-image:none!important;mask-image:none!important;box-shadow:none!important;outline:0!important;border:0!important;position:fixed!important;left:20px!important;top:6px!important;margin:0!important;transform-origin:0 0!important;transform:scale(1)!important;z-index:99999!important}#ph::before,#ph::after,#ph>.scr{border-radius:0!important}';
const until = (page, js) => page.evaluate(js => V.until((0, eval)('(async()=>{' + js + '})()')).then(() => V.show()), js);
async function walk(browser, kind, back, list, onShot) {
  const page = await browser.newPage({ viewport: { width: 1100, height: 860 }, deviceScaleFactor: 2 }), id = kind === 'choice' && DOT ? 'choice-dot' : kind; page.setDefaultTimeout(0);
  try {
    page.on('pageerror', e => console.error(kind, '页面报错', e.message)); await page.goto(BASE, { waitUntil: 'load' });
    for (const f of ['noto-sans-sc', 'noto-serif-sc']) for (const w of [400, 500, 600, 700]) await page.addStyleTag({ url: `/__fonts/${f}/${w}.css` }); await page.addStyleTag({ content: HIDE });
    await page.evaluate(async () => { const s = [...new Set(JSON.stringify(GAMES.find(g => g.id === '9900001')) + JSON.stringify(window.FS || '') + '继续提示答对错全部连上选择分清条，。、；：？！「」·—…0123456789' + document.body.innerText)].join(''); await Promise.all(['"Noto Sans SC"', '"Noto Serif SC"', '"CY WenKai"', 'Rub'].flatMap(f => [400, 500, 600, 700].map(w => document.fonts.load(`${w} 20px ${f}`, s)))); await document.fonts.ready; await Promise.all(['idle', 'walk', 'cheer', 'sad', 'talk', 'sniff', 'poke', 'sleep'].map(n => { const i = new Image(); i.src = 'pet/' + n + '.webp'; return i.decode().catch(() => {}); })); });
    await page.evaluate(d => { window.__dot = d; }, DOT); await page.evaluate(hands); await page.evaluate(l => { __X.need = l && new Set(l); }, list);
    const sel = `JN.snd=false;RP.set(GAMES.findIndex(g=>g.id==='9900001'),'${LOOK}','${PAL}');`, shots = [], shot = async name => { const i = await page.evaluate(() => { document.querySelectorAll('#ph canvas').forEach(c => __X.mark(c)); const t = Math.round(performance.now() - __t0); return { ms: __rec ? t : null, ev: { ...EV }, hp: ST().hp }; }); shots.push({ name, ...i }); await onShot(page, name); };
    /* 照 webflow.py：先站到「到了」那一屏，往回滚一点，再点进去 */
    await until(page, `await zz(1500);__X.seed(20261223);${sel}const g=JN.start;JN.start=()=>{};RP.q('${id}');await zz(4000);JN.start=g;const s=S.stops.find(x=>!x.done);window.__st=s;window.__i=s.i;const rd=SCR.querySelector('.rd');rd.scrollTop-=130;await zz(300)`);
    /* 故事里的图先下完，不然半路撑开，滚到的地方会差几十点 */
    await page.evaluate(() => Promise.all([...document.querySelectorAll('#ph img')].map(i => { i.loading = 'eager'; return i.decode().catch(() => {}); }))); await until(page, `await zz(300);__X.seed(7)`); await shot('到了');
    await page.evaluate(() => { __t0 = performance.now(); __rec = '进'; EV['点'] = 0; RUN.now = 0; openStop(__st, null, true); });
    const wait = ms => until(page, `await zz(${ms})`), at = async (ev, l) => { for (const [n, sec] of l) { await page.evaluate(([e, s]) => reach(e, s), [ev, sec]); await shot(n); } };
    await at('点', [['点后0.2', .2], ['点后0.7', .7]]); await at('开', [['开0', 0], ['开0.2', .2], ['开0.5', .5], ['开0.8', .8]]);
    /* 竹简的示范（自己让一下）比打开停住那一刻早，先拍它 */ const bam = kind === 'choice' && !DOT; if (bam) { await until(page, `await KIND.choice.demo()`); await shot('示范'); } await at('能动', [['打开停住', AT[kind]]]); const info = await page.evaluate(async k => ({ data: JSON.parse(JSON.stringify(JN.X().data)), title: JN.X().q.textContent, colors: JN.X().C, screen: await (async () => { await V.until(up(() => { try { return KIND[k].screen(); } catch (e) { return 0; } })); return KIND[k].screen(); })() }), kind);
    for (const [n, f] of (['match', 'sorting', 'story', DOT && 'choice'].includes(kind) ? [['能玩', 'ready'], ['示范', 'demo']] : [['示范', 'demo'], ['能玩', 'ready']])) { if (bam && f === 'demo') continue; await until(page, `await KIND.${kind}.${f}()`); await shot(n); }
    await page.evaluate(k => { __rec = '玩'; window.__hp = ST().hp; window.__run = KIND[k].play(); }, kind);
    /* 半路返回：做对一步以后；没有「做对一步」的（选择、选图）错过一次以后；剧情写到一半松手 */
    const half = { choice: '错1.8', image: '错1.8', story: '拖着' }[kind] || '咬上0.5';
    for (;;) { const r = await page.evaluate(async () => { let r; await V.until(__run.next().then(v => { r = v; })); await V.show(); return { done: r.done, value: r.value }; }); if (r.done) break; if (!back) await shot(r.value); else if (r.value === half) break; }
    if (back) { await until(page, `if(window.__el)pe('up',...__at);await zz(500)`); await page.evaluate(() => press(document.querySelector('#ph .scr>.tophd .cb'), '返回', '返')); await at('返回', [.05, .15, .3, .45, .6, 1].map(v => ['返回' + v, v])); }
    else { await shot('做完'); await at('做完', [['回应写完', kind === 'story' ? 2.4 : 1.9]]); const o = await page.evaluate(() => [...document.querySelectorAll('.jn-r p,.jn-go')].map(e => +getComputedStyle(e).opacity)); if (o.some(v => v < .99)) console.error('回应还没写完', kind, o); await page.evaluate(() => press(SCR.querySelector('.jn-go'), '继续', '回')); await at('继续', [.03, .1, .2, .3, .4, .6, .8, 1.2, 3].map(v => ['继续' + v, v])); }
    return { ...info, shots, ...await page.evaluate(() => ({ cols: COLS, frames: LOG, touches: TOUCH, events: EV, hp: [__hp, ST().hp], want: [...__X.want], err: V.err })) };
  } finally { await page.close(); }
}

/* ---------- 一种题：正着走两遍、返回走两遍 ---------- */
async function job(browser, kind) {
  const t0 = Date.now(), dir = path.join(OUT, kind), sizes = {}; fs.mkdirSync(dir, { recursive: true }); for (const f of fs.readdirSync(dir)) if (/^\d\d-.*\.jpg$|^all\.jpg$|^route\.json$/.test(f)) fs.unlinkSync(path.join(dir, f));
  const save = async (page, name) => { let q = 90, b; do { b = await page.screenshot({ type: 'jpeg', quality: q, clip: { x: 20, y: 6, width: 390, height: 844 }, animations: 'allow', scale: 'device' }); q -= 2; } while (b.length > 300 * 1024 && q > 60); fs.writeFileSync(path.join(dir, `${NO[name]}-${name}.jpg`), b); sizes[name] = [Math.round(b.length / 1024), q + 2]; };
  const pass = async back => { const dry = await walk(browser, kind, back, null, async () => {}), got = await walk(browser, kind, back, dry.want, async (p, n) => { if (!back || n.startsWith('返回')) await save(p, n); }); const a = JSON.stringify([dry.frames, dry.touches]), b = JSON.stringify([got.frames, got.touches]); if (a !== b) { const bad = []; for (let i = 0; i < Math.max(got.frames.length, dry.frames.length); i++) got.cols.forEach((c, k) => { if (JSON.stringify(got.frames[i]?.[k]) !== JSON.stringify(dry.frames[i]?.[k])) bad.push([i, c, dry.frames[i]?.[k], got.frames[i]?.[k]]); }); process.exitCode = 1; console.error('✗ 两遍不一样的格子', kind, back ? '返回' : '正着', bad.length, JSON.stringify(bad.slice(0, 4))); } if (got.err.length) console.error('页面里出过错', kind, got.err); return got; };
  const [go, bk] = await Promise.all([pass(false), pass(true)]), took = new Set(Object.keys(sizes)), why = { '错1.1': '剧情选择没有对错', '错1.8': '剧情选择没有对错' };
  const ref = n => n.startsWith('点后') ? ['点'] : n.startsWith('开') ? ['开'] : n.startsWith('打开') ? ['能动'] : n.startsWith('咬上') ? ['咬上'] : n.startsWith('错') ? ['错'] : n.startsWith('继续') ? ['继续'] : n.startsWith('返回') ? ['返回'] : null;
  const moments = MOMENTS.map(([no, n]) => { if (!took.has(n)) return { no, name: n, none: true, note: why[n] || '没有这个时刻' }; const s = (n.startsWith('返回') ? bk : go).shots.find(s => s.name === n), r = ref(n), z = r && s.ev[r[0]]; return { no, name: n, file: `${no}-${n}.jpg`, ms: s.ms, ...(r && z != null ? { from: r[0], after: s.ms - z } : {}), hearts: s.hp, kb: sizes[n][0], q: sizes[n][1] }; });
  if (kind !== 'story' && go.hp[1] !== go.hp[0] - 1) { process.exitCode = 1; console.error('✗ 错那一次没扣心', kind, go.hp); }
  const row = v => '  ' + JSON.stringify(v), one = w => `{"events":${JSON.stringify(w.events)},"hearts":${JSON.stringify(w.hp)},"touches":[\n${w.touches.map(row).join(',\n')}\n ],"frames":[\n${w.frames.map(row).join(',\n')}\n ]}`;
  fs.writeFileSync(path.join(dir, 'route.json'), `{"kind":"${kind}","look":"${LOOK}","palette":"${PAL}","size":[780,1688],"frameMs":33.3,\n"title":${JSON.stringify(go.title)},\n"onScreen":${JSON.stringify(go.screen)},\n"data":${JSON.stringify(go.data)},\n"colors":${JSON.stringify(go.colors)},\n"note":"ms 从点下去算起；位置是 390×844 里的 [x,y,宽,高]；touches 是 [ms,动作,x,y]",\n"moments":[\n${moments.map(row).join(',\n')}\n],\n"cols":${JSON.stringify(go.cols)},\n"full":${one(go)},\n"back":${one(bk)}}\n`);
  const cells = MOMENTS.flatMap(([no, n]) => took.has(n) ? ['-label', no + ' ' + n, path.join(dir, `${no}-${n}.jpg`)] : ['-label', no + ' ' + n + '（没有）', 'xc:#666[195x422!]']);
  execFileSync('montage', [...(fs.existsSync(CJK) ? ['-font', CJK] : []), '-pointsize', '15', ...cells, '-resize', '195x422', '-tile', '8x', '-geometry', '195x422+5+5', '-background', '#999', '-quality', '86', path.join(dir, 'all.jpg')]);
  console.log(`${kind} 好了：${took.size} 张，心 ${go.hp.join('→')}，用时 ${((Date.now() - t0) / 1000).toFixed(0)}s，最大 ${Math.max(...Object.values(sizes).map(s => s[0]))}KB`);
}
const CJK = '/usr/share/fonts/truetype/wqy/wqy-zenhei.ttc', list = only.length ? only : KINDS, N = +process.env.JOBS || 2, browser = await chromium.launch({ args: ['--use-angle=swiftshader', '--enable-unsafe-swiftshader', '--ignore-gpu-blocklist', '--font-render-hinting=none'] });
await Promise.all(Array.from({ length: N }, async () => { for (let k; k = list.shift();) try { await job(browser, k); } catch (e) { process.exitCode = 1; console.error('✗', k, e.message); } }));
await browser.close(); srv.close();
