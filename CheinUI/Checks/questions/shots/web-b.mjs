/* 网页标准图：选字、选图、选择（竹简 / 圆形句号）。四套主题 × 六个时刻，每张配一份同名 JSON。
   一条命令全部重来：
     node CheinUI/Checks/questions/shots/web-b.mjs --site <proto/run/site 的目录> [--only spell,image,choice] [--theme paper,cyber] [--out 目录]
   原型在 chengyin 仓库的 proto/dice-run 分支。要有 playwright（带 chromium）和 ffmpeg；中文字体用 Noto CJK（见 FONTS）。

   时间全是假的：题自己走 JN.fast / JN.hold / JN.adv，一步 0.0165 秒；网页其余的定时器、逐帧、CSS 动画、随机数也由这里按同一步子推，
   所以跑多少次都停在同一刻。原型一行不改，只在送进浏览器时把 me.after 里「快进就立刻」那句换回原来的秒数。 */
import {createServer} from 'node:http';
import {createRequire} from 'node:module';
import {execFileSync} from 'node:child_process';
import {readFileSync, writeFileSync, mkdirSync, mkdtempSync, existsSync, statSync} from 'node:fs';
import {join, dirname, extname, resolve, normalize} from 'node:path';
import {fileURLToPath} from 'node:url';
import {tmpdir} from 'node:os';

const require = createRequire(import.meta.url), HERE = dirname(fileURLToPath(import.meta.url));
const load = () => { try { return require('playwright'); } catch { return createRequire(join(execFileSync('npm', ['root', '-g']).toString().trim(), 'x.js'))('playwright'); } };
const arg = (k, d) => { const i = process.argv.indexOf('--' + k); return i < 0 ? d : process.argv[i + 1]; };
const SITE = resolve(arg('site', '../chengyin/proto/run/site')), OUT = resolve(arg('out', join(HERE, 'web'))), PROBE = arg('probe', '');
const THEMES = ['stardust', 'paper', 'survival', 'cyber'], MOMENTS = ['open', 'mid', 'sent', 'wrong', 'right', 'read'];
const KINDS = arg('only', 'spell,image,choice').split(','), LOOKS = arg('theme', THEMES.join()).split(',');
if (!existsSync(join(SITE, 'index.html'))) { console.error('找不到原型：' + SITE); process.exit(2); }

/* ---------- 字体：网页点名要苹方、宋体、Helvetica 这些苹果字体，Linux 上没有，换成最接近的 ---------- */
const tmp = mkdtempSync(join(tmpdir(), 'web-b-'));
const FONTS = {'PingFang SC': 'Noto Sans CJK SC', 'Songti SC': 'Noto Serif CJK SC', STSong: 'Noto Serif CJK SC', 'Helvetica Neue': 'Liberation Sans', Helvetica: 'Liberation Sans', Georgia: 'Liberation Serif', 'Times New Roman': 'Liberation Serif', 'sans-serif': 'Noto Sans CJK SC', serif: 'Noto Serif CJK SC'};
writeFileSync(join(tmp, 'fonts.conf'), `<?xml version="1.0"?><!DOCTYPE fontconfig SYSTEM "fonts.dtd"><fontconfig><include ignore_missing="yes">/etc/fonts/fonts.conf</include>${Object.entries(FONTS).map(([a, b]) => `<match target="pattern"><test name="family" qual="any"><string>${a}</string></test><edit name="family" mode="prepend" binding="same"><string>${b}</string></edit></match>`).join('')}</fontconfig>`);

/* ---------- 静态站 ---------- */
const TYPE = {'.html': 'text/html', '.js': 'text/javascript', '.css': 'text/css', '.jpg': 'image/jpeg', '.png': 'image/png', '.webp': 'image/webp', '.svg': 'image/svg+xml', '.woff2': 'font/woff2', '.json': 'application/json'};
const AFTER = 'JN.fast ? 1 : sec * 1000';
const server = createServer((q, s) => {
  const p = normalize(decodeURIComponent(new URL(q.url, 'http://x').pathname)), f = join(SITE, p === '/' ? 'index.html' : p);
  if (!f.startsWith(SITE) || !existsSync(f) || !statSync(f).isFile()) return s.writeHead(404).end();
  let b = readFileSync(f); if (p === '/q.js') { const t = b.toString(); if (t.split(AFTER).length !== 2) throw new Error('q.js 里的 me.after 变了，先看一眼再改这里'); b = t.replace(AFTER, 'sec * 1000'); }
  s.writeHead(200, {'content-type': TYPE[extname(f)] || 'application/octet-stream'}).end(b);
});
await new Promise(r => server.listen(0, '127.0.0.1', r));
const URL0 = `http://127.0.0.1:${server.address().port}/`;

/* ---------- 假时钟（页面脚本之前就装上，freeze() 以前照常走真时间） ---------- */
function clock() {
  const st = setTimeout.bind(window), ct = clearTimeout.bind(window), si = setInterval.bind(window), ci = clearInterval.bind(window), raf = requestAnimationFrame.bind(window), caf = cancelAnimationFrame.bind(window), pn = performance.now.bind(performance), dn = Date.now.bind(Date), rnd = Math.random;
  let on = false, now = 0, d0 = 0, id = 1e7, seed = 1; const T = new Map(), F = new Map(), seen = new WeakMap(), C = window.CLK = {step: .0165, native: {st, raf}};
  window.setTimeout = (f, ms, ...a) => { if (!on) return st(f, ms, ...a); T.set(++id, {f, a, at: now + Math.max(1, +ms || 0)}); return id; };
  window.setInterval = (f, ms, ...a) => { if (!on) return si(f, ms, ...a); T.set(++id, {f, a, at: now + Math.max(4, +ms || 0), ev: Math.max(4, +ms || 0)}); return id; };
  window.clearTimeout = window.clearInterval = i => { if (!T.delete(i)) { ct(i); ci(i); } };
  /* 冻住以前排队的那一帧，到时候也归假时钟管 */
  window.requestAnimationFrame = f => { if (on) { F.set(++id, f); return id; } return raf(t => on ? F.set(++id, f) : f(t)); };
  window.cancelAnimationFrame = i => { if (!F.delete(i)) caf(i); };
  performance.now = () => on ? now : pn(); Date.now = () => on ? d0 + now : dn();
  Math.random = () => { if (!on) return rnd(); seed = seed * 16807 % 2147483647; return seed / 2147483647; };
  /* 没有显卡，着色器一帧要几百毫秒。题的画布先只记「该画了」，到截图或者别人来取画面时再真的画：贴图和参数都还是那一帧的，结果一样 */
  const G = WebGLRenderingContext.prototype, da = G.drawArrays, due = new Map(), di = CanvasRenderingContext2D.prototype.drawImage;
  G.drawArrays = function (...a) { if (on && this.canvas.closest && this.canvas.closest('.jn')) due.set(this.canvas, [this, a]); else da.apply(this, a); };
  C.flush = c => { for (const [k, [g, a]] of [...due]) if (!c || c === k) { due.delete(k); g.clear(g.COLOR_BUFFER_BIT); da.apply(g, a); } };
  CanvasRenderingContext2D.prototype.drawImage = function (c, ...a) { due.has(c) && C.flush(c); return di.call(this, c, ...a); };
  C.freeze = () => { now = 1e5; d0 = 1.7e12; seed = 20261223; on = true; };
  C.tick = () => {
    now += C.step * 1000;
    for (;;) { let k = null, b = null; for (const [i, t] of T) if (t.at <= now && (!b || t.at < b.at)) { k = i; b = t; } if (!b) break; b.ev ? b.at += b.ev : T.delete(k); typeof b.f === 'function' && b.f(...b.a); }
    const q = [...F.values()]; F.clear(); q.forEach(f => { try { f(now); } catch (e) { console.error(e); } });
    if (window.JN && JN.fast) JN.adv(C.step);
    for (const a of document.getAnimations()) { if (!seen.has(a)) { if (a.playState === 'paused' || a.timeline !== document.timeline) { seen.set(a, 0); continue; } seen.set(a, 1); a.pause(); a.currentTime = Math.min(16.5, a.currentTime || 0); continue; } if (!seen.get(a)) continue; const e = a.effect.getComputedTiming().endTime, t = (+a.currentTime || 0) + C.step * 1000; if (t >= e) { a.finish(); } else a.currentTime = t; }
  };
}

/* ---------- 在页面里跑的一局：yield 一次就是停下来截一张 ---------- */
function director() {
  const S9 = window.SHOT = {}, ph = document.getElementById('ph'), R2 = v => Math.round(v * 1000) / 1000, sleep = ms => new Promise(r => CLK.native.st(r, ms));
  let t = 0, live = false, log = [], vd = null, held = null, last = [0, 0], probe = null;
  const deep = v => typeof v === 'number' ? (Number.isFinite(v) ? R2(v) : null) : ArrayBuffer.isView(v) ? [...v].map(deep) : Array.isArray(v) ? v.map(deep) : v && typeof v === 'object' ? Object.fromEntries(Object.entries(v).map(([k, q]) => [k, deep(q)])) : v;
  let nth = 0; const step = async () => { CLK.tick(); if (live) t += CLK.step; if (++nth % 12 === 0) await sleep(0); };
  const wait = async s => { for (let i = Math.round(s / CLK.step); i > 0; i--) await step(); };
  const until = async (f, max = 12) => { for (let i = 0; i < max / CLK.step; i++) { if (f()) return true; await step(); } throw new Error('等不到：' + f); };
  const fire = (el, type, p) => { const r = ph.getBoundingClientRect(); el.setPointerCapture = el.releasePointerCapture = () => {}; el.dispatchEvent(new PointerEvent('pointer' + type, {pointerId: 91, pointerType: 'touch', isPrimary: true, bubbles: true, cancelable: true, button: 0, buttons: type === 'up' ? 0 : 1, clientX: r.left + p[0], clientY: r.top + p[1]})); log.push({t: R2(t), phase: type, x: R2(p[0]), y: R2(p[1])}); last = p; };
  const io = u => u < .5 ? 2 * u * u : 1 - Math.pow(-2 * u + 2, 2) / 2;
  /* 沿一串点走，和原型的演示手指同一条缓动；from~to 是走到整段的几分之几，半路可以停住不松手 */
  const len = P => P.reduce((L, p, i) => (i && L.push(L[i - 1] + Math.hypot(p[0] - P[i - 1][0], p[1] - P[i - 1][1])), L), [0]);
  async function drag(el, P, sec, {from = 0, to = 1} = {}) {
    const L = len(P), n = P.length - 1, at = u => { const s = io(u) * L[n]; let i = 1; while (i < n && L[i] < s) i++; const k = L[i] > L[i - 1] ? (s - L[i - 1]) / (L[i] - L[i - 1]) : 1; return [P[i - 1][0] + (P[i][0] - P[i - 1][0]) * k, P[i - 1][1] + (P[i][1] - P[i - 1][1]) * k]; };
    if (!from) { fire(el, 'down', P[0]); held = el; } const N = Math.round(sec / CLK.step); for (let i = Math.round(from * N) + 1; i <= Math.round(to * N); i++) { await step(); fire(el, 'move', at(i / N)); }
    if (to >= 1) { await wait(.066); fire(el, 'up', last); held = null; } else await step();
  }
  async function tap(el) { const r = JN.u.rect(el), p = [r.x + r.w / 2, r.y + r.h / 2]; fire(el, 'down', p); await wait(.066); fire(el, 'up', p); el.dispatchEvent(new MouseEvent('click', {bubbles: true, cancelable: true, detail: 1})); log[log.length - 1].tap = el.textContent; }

  /* ---- 停下来那一刻的数字 ---- */
  const lines = el => { const o = [], w = document.createTreeWalker(el, 4); let n; while (n = w.nextNode()) for (let i = 0; i < n.data.length; i++) { const g = document.createRange(); g.setStart(n, i); g.setEnd(n, i + 1); const q = JN.u.rect(g); if (!q.w) continue; const l = o[o.length - 1]; if (l && Math.abs(l.y - q.y) < 4) { l.text += n.data[i]; l.w = q.x + q.w - l.x; } else o.push({text: n.data[i], x: q.x, y: q.y, w: q.w, h: q.h}); } return o; };
  const dom = el => { if (!el) return null; const c = getComputedStyle(el); return {...JN.u.rect(el), text: el.textContent, fontSize: parseFloat(c.fontSize), lineHeight: parseFloat(c.lineHeight), fontWeight: c.fontWeight, fontFamily: c.fontFamily, color: c.color, background: c.backgroundColor, radius: c.borderRadius, opacity: +c.opacity, visible: c.visibility !== 'hidden' && +c.opacity > 0, lines: lines(el)}; };
  const shell = () => { const x = JN.X(), r = x.root, o = r.querySelector('.jn-o'); return {phase: x.ph, colors: x.C, y0: x.y0, question: dom(x.q), message: dom(x.msg), hint: dom(r.querySelector('.jn-h')), keepsake: o && {from: x.o.at, now: JN.u.rect(o)}, reply: [...x.txt.children].map(dom), goOn: dom(x.go)}; };
  const petSpot = () => { const x = JN.X(), c = JN.kinds[x.kind.id], p = ph.querySelector('.scr>.pt'); return {classes: [...ph.classList].filter(k => /^by-/.test(k)), rect: p && JN.u.rect(p), scale: p && getComputedStyle(p).scale, bubble: p && p.querySelector('.pt__bub.on') ? dom(p.querySelector('.pt__bub')) : null, kind: c.id}; };

  const base = {
    spell: {
      at: 2, G: () => JN.test.spell.G(), ready: G => !!G && G.pad.isConnected,
      nums() { const G = this.G(), m = G.m, k = .5, y = G.y0; return {note: '单位是 390 宽里的点；原型内部是两倍图像素，这里已经除以 2。board、sheet、cells 的 y 是手机里的，不是画布里的', canvas: {y: G.y0, h: G.RH * k}, cell: [G.cw * k, G.ch * k], glyphSize: G.ch * .9 * k, board: [G.b[0] * k, G.b[1] * k + y, G.b[2] * k, G.b[3] * k], sheet: [G.sh[0] * k, G.sh[1] * k + y, G.sh[2] * k, G.sh[3] * k], cells: G.vs.map(v => ({index: v.i, x: v.x * k, y: v.y * k + y, missOffset: v.o, char: v.ch && v.ch.t, revealed: m.cover((a, b) => G.id[b * G.RW + a] === v.no, 2)})), brushRadius: m.r * k, brush: [m.C[0] * k, m.C[1] * k + y], appear: m.I, sweep: m.W, demoY: G.dy * k + y, sheetColor: m.colors.sheet, neon: m.colors.neon, circuits: m.co.length ? m.co.map(c => ({pixels: c.px.length, startedAgo: c.t0 < 0 ? null : JN.now() - c.t0, length: c.end, bad: c.bad, spent: c.spent})) : undefined, trayOpacity: +getComputedStyle(G.bl[0].e.parentNode).opacity, tiles: G.bl.map(b => ({char: b.t, ...JN.u.rect(b.e), out: b.e.classList.contains('out'), opacity: +getComputedStyle(b.e).opacity})), tileFont: parseFloat(getComputedStyle(G.bl[0].e).fontSize)}; },
      verdict: G => G.won ? {ok: true} : G.said ? {ok: false} : null, open: .6,
      cv: G => G.m.can,
      async fill(G, words) { for (const w of words) { await tap(G.bl.find(b => b.t === w && !b.v).e); await wait(.24); } },
      path(G) { const P = []; G.vs.forEach(v => { const x0 = v.x / 2, y0 = G.y0 + v.y / 2, w = G.cw / 2, e = G.ch / 2; for (let j = 0; j <= 6; j++) P.push([x0 + w * (j % 2 ? .97 : .03), y0 + e * (.04 + .92 * j / 6)]); }); return P; },
      async *play(G, ok) { const need = G.vs.map(v => G.x.data.text[v.i]), bad = G.bl.find(b => !need.includes(b.t)).t; await this.fill(G, ok ? need : [...need.slice(0, -1), bad]); const P = this.path(G), s = 1.1 * G.vs.length; await drag(G.m.can, P, s, {to: .5}); if (ok) yield 'mid'; await drag(G.m.can, P, s, {from: .5}); await wait(.2); if (ok) yield 'sent'; },
      wrong: {stardust: 1.2, paper: 1.2, survival: 1.2, cyber: 1.5}
    },
    image: {
      at: 1, G: () => JN.kinds.image._.G(), ready: G => !!G && G.ph === 'play',
      nums() { const G = this.G(), n = G.n; return {note: 'photos 的 x y 是中心，w h 是半宽半高，a 是歪多少（弧度）', phase: G.ph, photos: G.R.map((r, i) => ({x: r.x, y: r.y, w: r.w, h: r.h, a: r.a, damaged: G.bad[i]})), tone: G.gm.slice(0, n), lens: {x: G.lens.x, y: G.lens.y, r: G.lens.r, focusX: G.lens.fx, focusY: G.lens.fy}, appear: G.inn, inkAlpha: G.inkA, stroke: G.st ? {mode: G.st.m, length: G.st.len, points: G.st.p} : null, loop: G.Q || null, join: G.join, picked: G.pick, won: G.win, wrongFor: G.badT, others: G.oth, camera: G.cam, end: G.end || null, drips: G.drips || undefined, shards: G.shards || undefined, finger: G.fin, touch: G.touch, tube: G.tube}; },
      verdict: G => G.ph === 'win' ? {ok: true} : G.ph === 'bad' ? {ok: false} : null, open: .528,
      cv: G => G.cv,
      async *play(G, ok) { const a = G.x.data.a, P = JN.kinds.image._.path(G, ok ? a : (a + 1) % G.n, 60).map(p => [p[0], p[1]]); await drag(G.cv, P, 1.3, {to: .5}); if (ok) yield 'mid'; const g = this, N = 1.3; for (let u = .5; u < 1 && !vd; u += .0125) await drag(G.cv, P, N, {from: u, to: Math.min(.9999, u + .0125)}); if (!vd) await drag(G.cv, P, N, {from: .9999}); else { fire(G.cv, 'up', last); held = null; } if (ok) yield 'sent'; },
      read: 2.95, /* 阿蓬先原地转一圈，等它转回正脸 */
      wrong: {stardust: .42, paper: .9, survival: .7, cyber: .7}
    },
    choice: {
      at: 6, G: () => JN.test.choice.G(), ready: G => !!G && !!G.pad && G.pad.isConnected,
      nums() { const G = this.G(); return {note: 'slips 的 top height 是现在画在哪；y0 H 是没压时的位置；squash 0 摊开 1 压扁', phase: G.dead ? 'end' : G.st || 'play', intro: !!G.intro, canvas: {y: G.c0, h: G.RH / 2}, stack: {top: G.y0, bottom: G.y1, x: 12, w: 366}, slips: G.it.map(q => ({text: q.o[0], y0: q.y0, H: q.H, top: q.t, height: (11 + (q.H - 11) * (1 - q.s)) * q.k, squash: q.s, press: q.k, failed: q.fail, won: q.win, textWidth: q.w, textHeight: q.h, lines: q.L.map(l => ({text: l[0], size: l[1], brush: !!l[2], width: l[3], height: l[4]})), reply: q.p ? dom(q.p) : null})), centered: G.mid, textX: G.mid ? null : 44, top: G.a, bottomSide: G.b, jaws: [G.ja, G.jb], pressure: G.pr, one: G.one && G.one.i, textScale: G.ts || 1, sweep: G.W, appear: G.I, shock: G.A, crush: G.cr || 0, colors: G.col}; },
      verdict: G => G.st === 'win' ? {ok: true} : G.st === 'crush' ? {ok: false} : null, open: null,
      cv: G => G.x.live.querySelector('canvas'),
      async *play(G, ok) { const q = G.it, n = G.n, i = q.findIndex(o => !!o.o[1] === ok), cv = this.cv(G), len = (a, b) => q.slice(a, b).reduce((s, o) => s + o.H - 11, 5), up = i > 0 ? [[230, q[0].y0 + 14], [230, q[0].y0 + 14 + len(0, i)]] : null, y = q[n - 1].y0 + q[n - 1].H - 14, dn = i < n - 1 ? [[160, y], [160, y - len(i + 1, n)]] : null;
        /* 正好压到剩两句：从上面推掉两句，手不松 */
        if (up) { await drag(cv, up, .42 + .22 * i, {to: .99}); await wait(.4); if (ok) yield 'mid'; await drag(cv, up, .42 + .22 * i, {from: .99}); await wait(.14); } if (dn) await drag(cv, dn, .42 + .22 * (n - 1 - i)); await until(() => G.st === 'hold'); await wait(.4); if (ok) yield 'sent'; },
      wrong: {paper: .55, cyber: .55}
    },
    'choice-dot': {
      at: 7, G: () => JN.play.G(), ready: G => !!G && G.ph === 'play',
      nums() { const G = this.G(), M = JN.play.G().M, S = G.S; return {note: '圆的顺序是原型按题目字数洗过的，source 是题面里的第几项', phase: G.ph, phaseTime: G.t(), ring: {x: 195, y: G.C, radius: G.RH, dot: G.r, turn: G.rot.x}, dots: G.o.map(q => ({text: q.t, source: q.src, angle: q.a0, home: q.a0 + G.rot.x, now: M.pos(G, q), font: q.f.z, lineHeight: q.f.lh, lines: q.f.L, scale: q.s.x, swell: q.sw, dead: !!q.dead})), title: {y: 112, x: 24, w: 342, ...G.lay.q}, reply: G.lay.m ? {y: G.lay.my, ...G.lay.m, dot: G.lay.dot} : null, stage: {titleScaleY: G.hs.x, titleTilt: G.ht.x}, stop: {x: 195, y: 852, r: 30 + (G.held ? 10 : 0)}, held: G.held ? G.held.i : null, atEnd: !!G.at, picked: G.pk ? G.pk.i : null, poster: G.pq ? {title: G.pq, answer: G.pa} : null, outro: G.fe ? {answer: G.fe, y: G.py, h: G.ch} : null, ground: [M.gr(G, 0), M.gr(G, 1), M.gr(G, 2)], fontFamily: S.ff, fontWeight: S.w}; },
      verdict: G => G.ph === 'hit' || G.ph === 'good' ? {ok: true} : G.ph === 'bad' ? {ok: false} : null, open: .55,
      cv: G => G.v,
      async *play(G, ok) { const q = G.o.find(o => o.ok === ok), P = G.M.hand(G, q)[0].map(p => [p[1], p[2]]), s = .4 + Math.abs(G.M.need(q)) * .3; await drag(G.v, P, s, {to: .5}); if (ok) yield 'mid'; await drag(G.v, P, s, {from: .5}); await until(() => G.ph === 'judge'); await wait(G.tt + .5); if (ok) yield 'sent'; },
      wrong: {stardust: .8, survival: .8}
    }
  };

  S9.run = async function* (kind, look, ok, probes) {
    const K = base[kind], g0 = () => { try { return K.G(); } catch { return null; } }; probe = probes;
    const st = document.createElement('style'); st.textContent = '.cap,.qz-f,.pl-f,.twb,.sidebtn{display:none!important}#ph,.fitbox{border-radius:0!important;box-shadow:none!important;outline:0!important}#ph::after,#ph::before{border-radius:0!important}'; document.head.append(st);
    await document.fonts.ready; await Promise.all([...document.fonts].map(f => f.load().catch(() => 0)));
    /* 图先下好，免得等图的那几步每次不一样长 */
    await Promise.all(['clock', 'radio', 'tape-a', 'postcard', 'counter'].map(n => { const i = new Image(); i.src = 'assets/sample/' + n + '.jpg'; return i.decode().catch(() => 0); }));
    JN.snd = false; RP.set(0, look, 'default'); await sleep(300); CLK.freeze(); JN.fast = true; JN.hold = true;
    /* 先让故事页自己站稳（背景、返回键都淡入完），再开题；真玩的时候也是读完故事才到题 */
    const go = JN.start; JN.start = () => {}; RP.q(kind); await wait(4); JN.start = go; RUN.now = 1; JN.start(); RUN.now = 0;
    await until(() => JN.X()); const x = JN.X(), win = x.win; let done = null, G = null; x.win = o => { done = () => win.call(x, o); };
    for (let i = 0; i < 2000 && !(G = g0(), K.ready(G)); i++) { if (x.ph === 'play' && kind === 'image' && !G) { await sleep(10); continue; } if (x.ph === 'play' && kind === 'image' && G && !K.ready(G)) { await sleep(10); continue; } await step(); }
    if (!K.ready(G)) throw new Error('题没打开：' + kind); live = true; t = 0; log = []; vd = null;
    const tick0 = CLK.tick; CLK.tick = () => { tick0(); if (!vd) { const v = K.verdict(G); if (v) vd = {t: R2(t + CLK.step), ...v}; } };
    const info = m => { const s = S.stops[K.at - 1], d = S.stops.find(q => q.n._jn === s.n._jn).n._jn, X = JN.X(); return deep({kind, theme: look, palette: 'default', moment: m, question: {id: '9900001' + K.at, title: x.q.textContent, data: d}, clock: {t, step: CLK.step, zero: 't=0 是这道题能动的那一帧，进场动画不算'}, pointers: log.slice(), verdict: vd, now: {held: !!held, finger: log.length ? last : null, shell: shell(), stage: x.ph === 'read' && m === 'read' ? null : K.nums(), pet: petSpot()}}); };
    if (kind === 'choice') { await until(() => !G.intro); await wait(.25); } else await wait(K.open); if (ok && !probes) yield info('open');
    for await (const m of K.play(G, ok)) if (!probes) yield info(m);
    await until(() => vd); const since = () => t - vd.t;
    if (probes) { for (const p of probes) { await until(() => since() >= p - 1e-6 || done && p > since() + 9); yield {...info('probe'), at: p}; } return; }
    if (!ok) { await until(() => since() >= K.wrong[look] - 1e-6); return yield info('wrong'); }
    await until(() => done); yield info('right'); done(); const tw = t; await until(() => t - tw >= (K.read || 2.4) - 1e-6); const i = info('read'); i.clock.sinceContinueScreen = R2(t - tw); yield i;
  };
  S9.next = async () => { const r = await S9.it.next(); CLK.flush(); await new Promise(q => CLK.native.raf(() => CLK.native.raf(q))); return r; };
}

/* ---------- 截 ---------- */
const {chromium} = load(), browser = await chromium.launch({env: {...process.env, FONTCONFIG_FILE: join(tmp, 'fonts.conf')}, args: ['--font-render-hinting=none', '--disable-lcd-text']});
const real = (kind, look) => kind === 'choice' && (look === 'stardust' || look === 'survival') ? 'choice-dot' : kind;
async function shoot(kind, look, ok, probes) {
  const page = await browser.newPage({viewport: {width: 1500, height: 1000}, deviceScaleFactor: 2}), got = []; page.setDefaultTimeout(180000);
  page.on('pageerror', e => console.log('  网页报错', kind, look, e.message)); await page.addInitScript(clock); await page.goto(URL0); await page.waitForFunction(() => window.RP && window.JN); await page.waitForLoadState('networkidle').catch(() => {});
  await page.evaluate(director); await page.evaluate(([k, l, o, p]) => { SHOT.it = SHOT.run(k, l, o, p); }, [real(kind, look), look, ok, probes || null]);
  const clip = await page.evaluate(() => { const r = document.getElementById('ph').getBoundingClientRect(); return {x: r.x, y: r.y, width: 390, height: 844}; });
  for (;;) {
    const r = await page.evaluate(() => SHOT.next()); if (r.done) break; const d = r.value, dir = join(probes ? join(tmp, 'probe') : OUT, kind), name = join(dir, `${look}-${probes ? (ok ? 'r' : 'w') + String(d.at).padStart(4, '0') : d.moment}`); mkdirSync(dir, {recursive: true});
    const png = await page.screenshot({clip, type: 'png', animations: 'allow'}); writeFileSync(join(tmp, 'x' + kind + look + ok + '.png'), png); let q = 95, buf;
    do { buf = execFileSync('convert', [join(tmp, 'x' + kind + look + ok + '.png'), '-strip', '-interlace', 'JPEG', '-define', 'jpeg:optimize-coding=true', '-sampling-factor', '4:2:0', '-quality', String(q), 'jpg:-'], {maxBuffer: 1 << 26}); q -= 1; } while (buf.length > 250 * 1024 && q >= 88);
    writeFileSync(name + '.jpg', buf); if (!probes) writeFileSync(name + '.json', JSON.stringify({image: `${kind}/${look}-${d.moment}.jpg`, size: [780, 1688], jpegQuality: q + 1, fonts: FONTS, ...d}, null, 1) + '\n'); got.push(name + '.jpg'); console.log(`${kind} ${look} ${probes ? d.at : d.moment} t=${d.clock.t} ${(buf.length / 1024) | 0}KB q${q + 1}`); if (buf.length > 250 * 1024) console.log('  超过 250KB');
  }
  await page.close(); return got;
}
const jobs = []; for (const k of KINDS) for (const l of LOOKS) for (const ok of [true, false]) if (!PROBE || PROBE[0] === (ok ? 'r' : 'w')) jobs.push([k, l, ok]);
const res = []; let fail = 0; await Promise.all(Array.from({length: +arg('jobs', 3)}, async () => { for (let j; j = jobs.shift();) try { res.push(...await shoot(...j, PROBE ? PROBE.slice(1).split(',').map(Number) : null)); } catch (e) { fail++; console.log('失败', j.join(' '), String(e.message).slice(0, 500)); } }));
/* 总图：一行一套主题，一列一个时刻 */
const cell = (f, o) => ['(', f, '-resize', '260x', ')'];
if (PROBE) { for (const k of KINDS) execFileSync('montage', [...res.filter(f => f.includes('/' + k + '/')).sort(), '-tile', PROBE.split(',').length + 'x', '-geometry', '260x+4+4', '-background', '#444', join(arg('out', tmp), `probe-${k}.jpg`)]); }
else for (const k of KINDS) { const f = THEMES.flatMap(l => MOMENTS.map(m => join(OUT, k, `${l}-${m}.jpg`))); if (f.every(existsSync)) execFileSync('montage', [...f, '-tile', '6x4', '-geometry', '260x563+6+6', '-background', '#555', '-quality', '88', join(OUT, k, 'all.jpg')]); else console.log(k, '还缺：', f.filter(q => !existsSync(q)).map(q => q.split('/').pop()).join(' ')); }
await browser.close(); server.close(); process.exit(fail ? 1 : 0);
