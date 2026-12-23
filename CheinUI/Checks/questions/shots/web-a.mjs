// 网页标准图：连线 match、排序 order、分类 sorting、剧情选择 story，四套主题 × 六个时刻。
// 用法（一条命令全部重来）：
//   PROTO=<proto/dice-run 的检出目录> node CheinUI/Checks/questions/shots/web-a.mjs            全部
//   PROTO=… node …/web-a.mjs match order       只截这几种
//   PROTO=… node …/web-a.mjs match:paper       只截一套主题
//   PROTO=… node …/web-a.mjs sheets            只重拼总图
//   PROTO=… OUT=/tmp/again node …/web-a.mjs    存到别处（查能不能重来）
// 要有 playwright 和它的 chromium；拼总图用 ImageMagick 的 convert；FONTS=装着 @fontsource 的 node_modules，不给就用 npm 装到临时目录。
//
// 时间：整页换成一只假钟（performance.now / Date / requestAnimationFrame / setTimeout / CSS 动画），每步 1/60 秒，随机数定种子。
// 没用 JN.fast：它会把 x.after 的等待都缩成 1 毫秒，示范、判定、宠物会提前到，截出来不是玩家看到的那一刻。
import { createRequire } from 'node:module';
import { execFileSync } from 'node:child_process';
import http from 'node:http';
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const HERE = path.dirname(fileURLToPath(import.meta.url)), OUT = process.env.OUT || path.join(HERE, 'web');
const SITE = path.join(process.env.PROTO || '.', 'proto/run/site');
if (!fs.existsSync(path.join(SITE, 'index.html'))) { console.error('PROTO 要指到 proto/dice-run 的检出目录'); process.exit(1); }
const need = createRequire(import.meta.url), { chromium } = (() => { try { return need('playwright'); } catch { return createRequire(execFileSync('npm', ['root', '-g']).toString().trim() + '/')('playwright'); } })();
let FONTS = process.env.FONTS; if (!FONTS) { const d = path.join(os.tmpdir(), 'web-a-fonts'); FONTS = path.join(d, 'node_modules'); if (!fs.existsSync(FONTS)) { fs.mkdirSync(d, { recursive: true }); execFileSync('npm', ['i', '--prefix', d, '@fontsource/noto-sans-sc@5', '@fontsource/noto-serif-sc@5'], { stdio: 'inherit' }); } }

const KINDS = ['match', 'order', 'sorting', 'story'], LOOKS = ['stardust', 'paper', 'survival', 'cyber'], MOMENTS = ['open', 'mid', 'sent', 'wrong', 'right', 'read'];
const args = process.argv.slice(2), jobs = [];
for (const k of KINDS) for (const l of LOOKS) if (!args.length || args.includes(k) || args.includes(k + ':' + l)) { jobs.push([k, l, 'right']); if (k !== 'story') jobs.push([k, l, 'wrong']); }

const MIME = { html: 'text/html', js: 'text/javascript', css: 'text/css', webp: 'image/webp', jpg: 'image/jpeg', woff2: 'font/woff2' };
const srv = http.createServer((q, r) => { const p = decodeURIComponent(q.url.split('?')[0]), f = p.startsWith('/__fonts/') ? path.join(FONTS, '@fontsource', path.normalize(p.slice(9))) : path.join(SITE, path.normalize(p)); fs.readFile(f, (e, b) => { if (e) { r.writeHead(404); return r.end(); } r.writeHead(200, { 'content-type': MIME[f.split('.').pop()] || 'application/octet-stream' }); r.end(b); }); }).listen(0, '127.0.0.1');
await new Promise(r => srv.on('listening', r)); const BASE = `http://127.0.0.1:${srv.address().port}/index.html`;

/* ---------- 假钟：在页面自己的脚本之前装好 ---------- */
function clock() {
  const RD = Date, T0 = 1766448000000, rt = setTimeout.bind(window); let now = 0, n0 = 0, last = -1, id = 1, timers = [], frames = [], seed = 1;
  window.__C = {
    get now() { return now; }, get last() { return last; }, only: null, seed: s => { seed = s; }, real: ms => new Promise(r => rt(r, ms)),
    async step() { now = ++n0 * 1000 / 60;
      for (let n = 0; n < 500; n++) { const d = timers.filter(t => t.at <= now + 1e-6).sort((a, b) => a.at - b.at || a.id - b.id)[0]; if (!d) break; if (d.every != null) d.at += Math.max(1, d.every); else timers = timers.filter(t => t !== d); try { d.fn(...d.a); } catch (e) { console.error(e); } }
      const f = frames; frames = []; f.forEach(q => { if (!q.off) try { q.fn(now); } catch (e) { console.error(e); } });
      for (const a of document.getAnimations()) { if (a.timeline !== document.timeline) continue; if (a._v == null) { a._v = now; a.pause(); } const t = now - a._v, e = a.effect.getComputedTiming().endTime; if (t >= e) try { a.finish(); } catch (_) { a.currentTime = t; } else a.currentTime = t; }
      await new Promise(r => { const m = new MessageChannel(); m.port1.onmessage = () => { m.port1.close(); r(); }; m.port2.postMessage(0); }); }
  };
  /* 显卡是软件算的，一帧要几百毫秒：先空走一遍记下哪几帧要截（only 为空就一帧不画），第二遍只真画那几帧 */
  const gl = WebGLRenderingContext.prototype; for (const k of ['drawArrays', 'clear']) { const f = gl[k]; gl[k] = function () { last = n0; if (window.__C.only && window.__C.only.includes(n0)) return f.apply(this, arguments); }; }
  Object.defineProperty(performance, 'now', { value: () => now });
  window.Date = class extends RD { constructor(...a) { a.length ? super(...a) : super(T0 + now); } static now() { return T0 + now; } };
  window.setTimeout = (fn, ms, ...a) => { timers.push({ id: ++id, at: now + Math.max(1, +ms || 0), fn, a }); return id; };
  window.setInterval = (fn, ms, ...a) => { timers.push({ id: ++id, at: now + Math.max(1, +ms || 0), every: +ms || 1, fn, a }); return id; };
  window.clearTimeout = window.clearInterval = i => { timers = timers.filter(t => t.id !== i); };
  window.requestAnimationFrame = fn => { frames.push({ id: ++id, fn }); return id; };
  window.cancelAnimationFrame = i => { const f = frames.find(q => q.id === i); if (f) f.off = 1; };
  Math.random = () => { seed = seed * 48271 % 2147483647; return (seed - 1) / 2147483646; };
}

/* ---------- 在网页里照着玩 ---------- */
async function play([kind, look, mode, only]) {
  window.__C.only = only; const frames = [];
  const C = window.__C, S0 = (0, eval)('S'), G_ = (0, eval)('GAMES'), log = [], marks = [], r2 = v => Math.round(v * 100) / 100, r4 = v => Math.round(v * 1e4) / 1e4, ph = () => document.getElementById('ph');
  JN.snd = false; C.seed(20261223);
  const gi = G_.findIndex(g => g.id === '9900001'); /* 故事页先站稳 2 秒再开题：不然底和返回键还在浮出来，会截到转场 */
  const start = JN.start; let ready = 0; JN.start = () => { ready = 1; }; RP.set(gi, look, 'default'); RP.q(kind); while (!ready) await C.step(); for (let i = 0; i < 120; i++) await C.step();
  JN.start = start; (0, eval)('RUN').now = 1; JN.start(); (0, eval)('RUN').now = 0;
  for (let i = 0; !(JN.X() && JN.X().ph === 'play'); i++) { if (i > 1200) throw new Error('题没打开'); await C.step(); }
  const x = JN.X(), t0 = C.now, T = () => r4((C.now - t0) / 1000), G = () => kind === 'match' ? JN.test.match.G() : kind === 'order' ? JN._od.G() : kind === 'sorting' ? JN.test.sorting.G() : JN.story.z();
  const mark = (name, o) => marks.push({ t: T(), name, ...o });
  let tick = () => {}; const step = async () => { await C.step(); tick(); }, till = async (f, max = 12) => { const a = C.now; while (!f()) { if (C.now - a > max * 1000) throw new Error('等不到：' + f); await step(); } }, wait = s => { const a = C.now; return till(() => C.now - a >= s * 1000 - 1); };
  /* 收尾演完那一帧先停住截图，下一步才进「看回应」 */
  let won = null; const win = x.win; x.win = o => { won = o; mark('settled'); };
  /* 手指：坐标取两位小数再发，和 JSON 里的一模一样 */
  const send = (el, type, p) => { p = p.map(r2); const b = ph().getBoundingClientRect(); el.setPointerCapture = el.releasePointerCapture = () => {}; log.push({ t: T(), type, x: p[0], y: p[1] }); el.dispatchEvent(new PointerEvent('pointer' + type, { pointerId: 91, pointerType: 'touch', isPrimary: true, bubbles: true, cancelable: true, button: 0, buttons: type === 'up' ? 0 : 1, clientX: b.left + p[0], clientY: b.top + p[1] })); return p; };
  const io = t => t < .5 ? 2 * t * t : 1 - Math.pow(-2 * t + 2, 2) / 2;
  /* 沿折线走 sec 秒；at(u) 每一步问一次，可以在半路停下来截图；hold() 为真以后才抬手 */
  async function drag(el, P, sec, o = {}) { const L = [0]; for (let i = 1; i < P.length; i++) L[i] = L[i - 1] + Math.hypot(P[i][0] - P[i - 1][0], P[i][1] - P[i - 1][1]); let p = send(el, 'down', P[0]); const n = Math.round(sec * 60);
    for (let k = 1; k <= n; k++) { await step(); if (o.stop && o.stop()) break; const s = (o.line ? k / n : io(k / n)) * L[L.length - 1]; let i = 1; while (i < P.length - 1 && L[i] < s) i++; const f = (s - L[i - 1]) / (L[i] - L[i - 1] || 1); p = send(el, 'move', [P[i - 1][0] + (P[i][0] - P[i - 1][0]) * f, P[i - 1][1] + (P[i][1] - P[i - 1][1]) * f]); if (o.at) await o.at(k / n, p); }
    if (o.hold) await till(o.hold, 3); await step(); send(el, 'up', p); }

  /* ---------- 这道题此刻的主要数字 ---------- */
  const rect = e => { const q = JN.u.rect(e); return { x: r2(q.x), y: r2(q.y), w: r2(q.w), h: r2(q.h) }; }, txt = e => { const c = getComputedStyle(e); return { text: e.textContent, ...rect(e), size: parseFloat(c.fontSize), line: parseFloat(c.lineHeight), weight: c.fontWeight, family: c.fontFamily, color: c.color, opacity: r2(+c.opacity) }; };
  const J = x.now, since = v => v ? r4(J() - v) : null;
  const numbers = () => {
    const g = G(); if (!g) return null;
    if (kind === 'match') return { grid: { left: 8, width: 356, seamX: 186, loose: 17, top: g.top, row: g.H, rows: g.N, strips: g.SN, canvasTop: g.ct }, font: { size: g.F.z, line: g.F.lh, left: g.F.l.slice(0, g.N), right: g.F.l.slice(g.N) }, sheet: { x: r4(g.lx), shiftX: r4(g.ox), shiftY: r4(g.oy), scale: r4(g.sc), alpha: r4(g.al), finale: r2(g.fa), finaleFor: since(g.fin) },
      strips: g.S.map(s => ({ id: s.i, text: s.t, slot: s.slot, x: r4(s.x), y: r4(s.y), turn: r4(s.r), lift: r4(s.up), alpha: r4(s.al), done: !!s.done, held: g.dr_ === s, restX: r4(17 + s.jx), restTurn: r4(s.rj) })), rows: g.R.map(r => ({ row: r.k, text: g.d.o[r.k][0], strip: r.s ? r.s.i : null, near: r4(r.near), touchingFor: r.t > 0 ? since(r.t) : null, judged: !!r.said, right: r.said ? r.ok : null, sprungFor: since(r.off) })) };
    if (kind === 'order') return { stage: g.ph, grid: { left: 12, top: g.top, row: r4(g.h), height: r4(g.H), columnX: r4(g.cx), columnWidth: r4(g.cw), rubLeft: g.rx, rubWidth: g.rw, end: r4(g.end), rest: r4(g.rest) }, font: { list: g.L }, word: g.w, front: r4(g.front), tool: { x: r4(g.tool.x), y: r4(g.tool.y), held: !!(g.hold && g.hold.t) }, over: !!g.over, clearing: r4(+g.clr || 0), faults: Object.fromEntries(Object.entries(g.fault).map(([k, v]) => [k, since(v)])), fusingFor: since(g.go), sag: r4(g.sag || 0),
      strips: g.s.map(s => ({ id: s.i, text: x.data.o[s.i], slot: s.slot, x: r4(s.x), y: r4(s.y), turn: r4(s.r), lift: r4(s.lift || 0), dropX: r4(s.ox), dropY: r4(s.oy), alpha: r4(s.a == null ? 1 : s.a), tornTop: r4(s.bt || 0), tornBottom: r4(s.bb || 0), dead: !!s.dead, held: !!(g.hold && g.hold.s === s) })) };
    if (kind === 'sorting') return { stage: g.ph, round: g.round, grid: { top: r4(g.L.top), bottom: r4(g.L.bot), head: r4(g.L.hh), gap: r4(g.L.gap), canvasTop: g.oy, canvasHeight: g.H }, font: { size: g.L.s, headSize: g.L.hs, heads: g.L.hl.map(h => h.L), family: g.L.F }, line: { raw: g.raw.map(r4), tip: g.tip.map(r4), full: !!g.full, length: r4(g.len || 0), path: (g.path || []).map(q => [r2(q[0]), r2(q[1])]) }, torn: r4(g.k), tearY: r4(g.fy), strain: r4(g.strain), jam: g.jam, lock: g.lock, alpha: r4(g.I), wash: r4(g.W), gold: r4(g.gold), left: g.dl.map(r4), right: g.dr.map(r4), dot: g.dot.map(r4), dotRadius: r4(g.dr_), seed: null,
      rows: g.L.rows.map(r => ({ text: r.t, lines: r.L, width: r4(r.w), y0: r4(r.y0), y1: r4(r.y1), side: r.side, push: r4(r.off), lineX: r4(r.gx), hot: r4(r.hot) })) };
    return { stage: g.st, page: g.id, size: g.z, scroll: r4(g.S), glow: { x: r4(g.C[0]), y: r4(g.C[1]), spread: r4(g.G) }, exploring: !g.touched && g.st === 'go' && J() - g.tg > 1.4, since: { opened: since(g.t0), ready: since(g.tg), written: since(g.tc), ending: since(g.tf) },
      runs: g.runs.map(r => ({ kind: { t: 'title', b: 'body', o: 'option', p: 'written', h: 'hint' }[r.k], text: r.text, y: r4(r.y), h: r4(r.h), size: r.fs, line: r4(r.lh), length: r4(r.L), written: r4(Math.min(r.s, r.L)), head: r.s0 == null ? null : r4(r.s0), gone: r4(r.gone), lines: r.lines.map(l => ({ x: l.x, y: r4(l.y), w: r4(l.w), text: l.cs.map(q => q.c).join('') })) })) };
  };
  const data = JSON.parse(JSON.stringify(x.data)), screen = kind === 'match' ? G().S.slice().sort((a, b) => a.slot - b.slot).map(s => s.t) : kind === 'order' ? G().s.slice().sort((a, b) => a.slot - b.slot).map(s => data.o[s.i]) : kind === 'sorting' ? G().L.rows.map(r => r.t) : G().m.o.map(r => r.text);
  const shot = async (name, note) => { frames.push(C.last); const pet = document.querySelector('#ph .scr>.pt'), pc = pet && getComputedStyle(pet), bub = pet && pet.querySelector('.pt__bub');
    await window.__shot(name, { kind, look, palette: 'default', moment: name, note, question: { id: x.st.nid, stop: x.st.i + 1, name: x.data.n || x.st.n.name, title: data.q, data, onScreen: screen }, t: T(), step: 1 / 60, touches: log.slice(), marks: marks.slice(),
      title: txt(x.q), message: x.msg.textContent ? txt(x.msg) : null, colors: { ink: x.C.ink, strong: x.C.k, ground: x.C.bg, accent: x.C.acc, gold: x.C.gold, light: x.C.lt }, numbers: numbers(), reply: x.ph === 'read' ? { lines: [...x.txt.children].map(txt), button: { ...txt(x.go), radius: getComputedStyle(x.go).borderRadius }, picture: x.out ? rect(x.out) : null, pictureFrom: x.o.at } : null,
      pet: pet && +pc.opacity > .01 ? { ...rect(pet), says: bub && bub.classList.contains('on') ? bub.textContent : null } : null }); };
  const read = async () => { await till(() => won, 15); await shot('right', '收尾演完、还没往上走的那一帧'); await step(); mark('read'); win(won); const a = C.now; await till(() => C.now - a >= 2200); await shot('read', '进「看回应」以后 2.2 秒，字和「继续」都出齐'); };

  const DO = {
    async match() {
      const g = G(), cv = x.live.querySelector('canvas'), px = (a, b) => [(a + g.ox - 195) * g.sc + 195, b * g.sc + g.top + g.oy], hold = { paper: .40, survival: .14, stardust: .44, cyber: .30 }[look];
      const seen = new Set(); tick = () => g.R.forEach(r => { if (r.t > 0) { if (!seen.has(r.t + 'b')) { seen.add(r.t + 'b'); mark('submit', { left: g.d.o[r.k][0], right: r.s.t }); } if (r.said && !seen.has(r.t + 's')) { seen.add(r.t + 's'); mark('verdict', { left: g.d.o[r.k][0], right: r.s.t, ok: r.ok }); } if (r.off && !seen.has(r.t + 'o')) { seen.add(r.t + 'o'); mark('spring back'); } } });
      const push = (s, k, at) => { const y0 = (s.slot + .5) * g.H, y1 = (k + .5) * g.H, a = 300; return drag(cv, [px(a + s.x, y0), px(a + s.x, y0 + (y1 - y0) * .8), px(a - 6, y1)], .62, { at, hold: () => s.on }); };
      if (mode === 'wrong') { await wait(2.1); const s = g.S.find(s => s.slot !== 0 && s.i !== 0), r = g.R[0]; await push(s, 0); await till(() => r.said); const a = r.t; await till(() => x.now() - a > hold + (look === 'cyber' ? .165 : .22 - 1 / 60 - .001) || r.off); return shot('wrong', look === 'cyber' ? '判错以后 0.17 秒，弹开之前：灯管一闪一灭，取亮着的那一帧' : '判错以后、弹开之前最后一帧：茬口的反应最足，那条还绷着'); }
      await wait(2.1); await shot('open', '散开停稳，第一次示范在 2.2 秒'); let first = 1; const todo = g.S.filter(s => s.i < g.N).sort((a, b) => (b.slot !== b.i) - (a.slot !== a.i) || a.i - b.i);
      for (const s of todo) { let hit = 0; await push(s, s.i, first && (async u => { if (u >= .5 && !hit) { hit = 1; await shot('mid', '手按着，正把一条推向它那一行，走了一半'); } })); const r = g.R[s.i]; if (first) { await till(() => x.now() - r.t > hold - 1 / 60 - .001); await shot('sent', '碰上茬口、揭晓前最后一帧；网页自己判，等的就是这一小段'); first = 0; } await till(() => r.said); await wait(.26); }
      await read(); },
    async order() {
      const g = G(), can = g.can; let o = 0, f = 0, w = 0, s0 = 0; tick = () => { if (g.ph !== 'play' && g.ph !== 'win') return; if (!s0 && g.hold && g.hold.t && g.front > g.top + g.h * .45) { s0 = 1; mark('submit', { order: g.s.slice().sort((a, b) => a.slot - b.slot).map(s => data.o[s.i]) }); } const n = Object.keys(g.fault).length; if (n !== f) { f = n; if (n) mark('crack', { seam: Math.max(...Object.keys(g.fault).map(Number)) }); } if (g.over && !o) { o = 1; mark('verdict', { ok: !n }); } if (g.go && !w) { w = 1; mark('fuse'); } };
      const wipe = at => { const t = g.tool; return drag(can, [[t.x, t.y - 8], [t.x, g.end + 30]], 1.5, { at, stop: () => g.over }); };
      if (mode === 'right') { await till(() => x.now() - g.t > .75 - 1 / 60 - .001); await shot('open', '几条刚落位；网页在 0.75 秒接着就示范一遍捋，示范完才能动'); }
      await till(() => g.ph === 'play' && !g.clr); await wait(.35);
      if (mode === 'wrong') { if (g.s.every(s => s.slot === s.i)) throw new Error('开局就是对的'); await wipe(); await till(() => g.over); const a = C.now, l = Math.max(...Object.values(g.fault)); await till(() => C.now - a >= 100 && x.now() - l >= .95); return shot('wrong', '捋到底，接不上的几处都裂开到头'); }
      let first = 1; for (let k = 0; k < g.n; k++) { const s = g.s.find(s => s.i === k); if (s.slot === k) continue; const y = g.top + g.h * (s.slot + .5); let hit = 0; await drag(can, [[250, y], [258, y - g.h * (s.slot - k)]], .46, { at: first && (async u => { if (u >= .5 && !hit) { hit = 1; await shot('mid', '手按着，正拖着一条，走了一半'); } }) }); first = 0; await wait(.24); }
      await wait(.5); let hit = 0; await wipe(async () => { const y = g.top + g.h; if (!hit && g.front + 12 >= y) { hit = 1; await shot('sent', '捋过半条就算交了，墨走到第一条缝跟前；网页自己判，不停，App 在这里等'); } }); await read(); },
    async sorting() {
      const g = G(), can = x.live.querySelector('canvas'), R = g.L.rows, V = JN.test.sorting.right(); if (mode === 'wrong') V[V.length - 1] *= -1; let p = '', s0 = 0, v0 = 0; tick = () => { if (g.ph !== p) { p = g.ph; mark('stage ' + p); } if (!s0 && g.k > 0) { s0 = 1; mark('submit', { inside: R.filter(r => r.side > 0).map(r => r.t), outside: R.filter(r => r.side < 0).map(r => r.t) }); } if (!v0 && g.k >= 1) { v0 = 1; mark('verdict', { ok: mode === 'right' }); } };
      await wait(2.2); if (mode === 'right') await shot('open', '纸铺开停稳，线自己探路在 2.4 秒');
      const P = [g.raw.slice()], X = V.map(v => 195 + v * 105); R.forEach((r, i) => { P.push([X[i], r.y0 - 9.5], [X[i], r.y1 + 7.5]); }); P.push([X[X.length - 1], R[R.length - 1].y1 + 18]); let hit = 0;
      await drag(can, P, 3.2, { line: 1, at: async (u, q) => { if (mode === 'right' && !hit && q[1] >= (R[2].y0 + R[2].y1) / 2) { hit = 1; await shot('mid', '手按着，线画到第三句中间'); } } });
      if (R.some((r, i) => r.side !== V[i]) || g.ph !== 'pull') throw new Error('线没画对 ' + R.map(r => r.side) + ' ' + g.ph); await wait(.6);
      const y = g.L.top + 60; hit = 0; await drag(can, [[270, y], [318, y + 235]], 1.2, { stop: () => g.ph !== 'pull', at: async () => { if (mode === 'right' && !hit && g.k >= .75) { hit = 1; await shot('sent', '开始往两边拉就算交了，裂口快到第一句；网页自己判，不停，App 在这里等'); } } });
      if (mode === 'wrong') { await till(() => g.ph === 'held'); await wait(.4); return shot('wrong', '错的那句拽着不松，绷到头，0.5 秒时弹回'); } await read(); },
    async story() {
      const z = G(); let p = ''; tick = () => { if (z.st !== p) { p = z.st; mark('stage ' + p); } }; await till(() => z.st === 'go'); await wait(1.3); await shot('open', '字都长出来了，几句轮流往前探在能动以后 1.4 秒');
      const r = z.m.o[0], five = r.lines[0].cs[4]; let hit = 0; for (const l of r.lines) { if (z.st !== 'go') break; await drag(z.pad, [[l.x + 4, l.y + r.lh / 2], [l.x + l.w + 6, l.y + r.lh / 2]], Math.max(.5, l.w * .0042), { line: 1, stop: () => z.st !== 'go', hold: () => z.st !== 'go' || r.s >= l.a0 + l.w - 6, at: async () => { if (!hit && r.s >= five.x + five.w) { hit = 1; await shot('mid', '手按着，第五个字刚写完'); } } }); }
      await till(() => z.st === 'set'); mark('submit', { option: 0, text: r.text }); const a = z.tc; await till(() => x.now() - a >= .5); await shot('sent', '写完 0.5 秒：别的几句快退完，正文还没退；剧情没有对错，不等判定');
      await till(() => won, 15); await step(); mark('read'); win(won); const b = C.now; await till(() => C.now - b >= 2200); await shot('read', '进「看回应」以后 2.2 秒，字和「继续」都出齐'); }
  };
  await DO[kind](); return { sec: T(), frames };
}

/* ---------- 跑 ---------- */
const launch = () => chromium.launch({ args: ['--use-angle=swiftshader', '--enable-unsafe-swiftshader', '--ignore-gpu-blocklist', '--font-render-hinting=none'] });
/* 焦点框也藏掉：合成的手指不算触摸，浏览器会给「继续」画键盘焦点框，真人用手点不会有 */
const HIDE = '.jn-go:focus-visible{outline:none!important}.cap,.qz-f,.twp,.twb{display:none!important}#ph{border-radius:0!important;-webkit-mask-image:none!important;mask-image:none!important}';
async function run(kind, look, mode, only, onShot) {
  const browser = await launch(), page = await browser.newPage({ viewport: { width: 1100, height: 900 }, deviceScaleFactor: 2 }); page.setDefaultTimeout(0);
  try {
    page.on('pageerror', e => console.error(kind, look, mode, '页面报错', e.message)); await page.addInitScript(clock); await page.goto(BASE, { waitUntil: 'load' });
    for (const f of ['noto-sans-sc', 'noto-serif-sc']) for (const w of [400, 500, 600, 700]) await page.addStyleTag({ url: `/__fonts/${f}/${w}.css` }); await page.addStyleTag({ content: HIDE });
    await page.evaluate(async () => { const s = [...new Set(JSON.stringify((0, eval)('GAMES').find(g => g.id === '9900001')) + '继续提示答对错全部连上选择分清条，。、；：？！「」·—…0123456789' + document.body.innerText)].join(''); await Promise.all(['"Noto Sans SC"', '"Noto Serif SC"', '"CY WenKai"', 'Rub'].flatMap(f => [400, 500, 600, 700].map(w => document.fonts.load(`${w} 20px ${f}`, s)))); await document.fonts.ready;
      await Promise.all(['idle', 'walk', 'cheer', 'sad', 'talk', 'sniff'].map(n => { const i = new Image(); i.src = 'pet/' + n + '.webp'; return i.decode().catch(() => {}); })); for (let i = 0; i < 30; i++) await window.__C.step(); });
    await page.exposeFunction('__shot', (name, info) => onShot(name, info, page)); return await page.evaluate(play, [kind, look, mode, only]);
  } finally { await browser.close(); }
}
async function job([kind, look, mode]) {
  const t = Date.now(), dir = path.join(OUT, kind), dry = {}; fs.mkdirSync(dir, { recursive: true });
  try {
    const plan = await run(kind, look, mode, null, (n, i) => { dry[n] = JSON.stringify(i); });
    const res = await run(kind, look, mode, plan.frames, async (name, info, page) => {
      if (dry[name] !== JSON.stringify(info)) { process.exitCode = 1; console.error('✗ 两遍走得不一样', kind, look, name); }
      const c = await page.evaluate(() => { const r = document.getElementById('ph').getBoundingClientRect(); return { x: r.left, y: r.top, width: r.width, height: r.height }; }); if (Math.abs(c.width - 390) > .01 || Math.abs(c.height - 844) > .01) throw new Error('手机不是 390×844：' + JSON.stringify(c));
      let q = 92, b; do { b = await page.screenshot({ type: 'jpeg', quality: q, clip: c, animations: 'allow', scale: 'device' }); q--; } while (b.length > 250 * 1024 && q >= 88); if (b.length > 250 * 1024) { process.exitCode = 1; console.error('✗ 超过 250 KB', kind, look, name, b.length); }
      fs.writeFileSync(path.join(dir, `${look}-${name}.jpg`), b); fs.writeFileSync(path.join(dir, `${look}-${name}.json`), JSON.stringify(info, null, 1).replace(/\{\s+"t": ([\d.]+),\s+"type": "(\w+)",\s+"x": ([-\d.]+),\s+"y": ([-\d.]+)\s+\}/g, '{"t": $1, "type": "$2", "x": $3, "y": $4}').replace(/\[\s+(-?[\d.]+),\s+(-?[\d.]+)\s+\]/g, '[$1, $2]') + '\n'); console.log(`${kind} ${look} ${name} t=${info.t}s ${(b.length / 1024).toFixed(0)}KB q${q + 1}`); });
    console.log(`— ${kind} ${look} ${mode} 走了 ${res.sec}s，用时 ${((Date.now() - t) / 1000).toFixed(0)}s`);
  } catch (e) { process.exitCode = 1; console.error('✗', kind, look, mode, e.message); }
  if (kind === 'story') for (const n of ['wrong', 'right']) fs.writeFileSync(path.join(dir, `${look}-${n}.json`), JSON.stringify({ kind, look, palette: 'default', moment: n, none: true, note: '没有这个时刻：剧情选择没有对错，写完就往下讲' }, null, 1) + '\n');
}
/* 每种题一张 4×6 总图：一行一套主题，一列一个时刻；没有的时刻是灰格 */
function sheet(k) {
  const d = path.join(OUT, k), row = l => ['(', ...MOMENTS.flatMap(m => { const f = path.join(d, `${l}-${m}.jpg`); return fs.existsSync(f) ? ['(', f, '-resize', '260x563!', ')'] : ['(', '-size', '260x563', 'xc:#777', ')']; }), '+append', ')'];
  execFileSync('convert', [...LOOKS.flatMap(row), '-append', '-quality', '88', path.join(d, 'all.jpg')]); console.log('总图', k);
}
const q = args.includes('sheets') ? [] : jobs.slice(), left = {}, N = +process.env.JOBS || 3; q.forEach(j => { left[j[0]] = (left[j[0]] || 0) + 1; });
if (args.includes('sheets')) KINDS.filter(k => fs.existsSync(path.join(OUT, k))).forEach(sheet);
await Promise.all(Array.from({ length: N }, async () => { while (q.length) { const j = q.shift(); await job(j); if (!--left[j[0]]) sheet(j[0]); } }));
srv.close();
