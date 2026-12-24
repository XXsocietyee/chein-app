#!/usr/bin/env node
'use strict';
// 把小程序那份证据表画出来当标准图：真背景、真外壳、真的 q-table，假时钟走到同一刻。780 × 1688。
//   node shots.cjs <chengyin 目录> <proto/dice-run 检出目录>
// 题是小程序自己的样例 tests/playrun/v-1/kits.js（虚构主题《最后一件失物》）。
const fs = require('fs'), os = require('os'), path = require('path');
const [home, proto] = process.argv.slice(2).map((p) => path.resolve(p)), XCX = path.join(home, 'chengyinhub-xcx'), T = path.join(XCX, 'tests/playrun'), SITE = path.join(proto, 'proto/run/site');
const { chromium } = require('playwright'), { buildPage } = require(path.join(XCX, 'scripts/dice-shot/page.js')), { back } = require(path.join(T, 'm5-0/back.js'));
const out = path.resolve(__dirname, '../../shots/same'), W = 390, H = 844;
const LOOKS = ['stardust', 'survival', 'paper', 'cyber'], TAGS = { open: ['open', 2800], half: ['half', 5000], wait: ['wait', 5600], wrong: ['wrong', 5400], 'wrong-after': ['wrong', 7500], right: ['right', 6200], reading: ['right', 10500], over: ['over', 7600], long: ['long', 5000] };
const COMMON = () => {
  const G = WebGLRenderingContext.prototype, draw = G.drawArrays, read = G.readPixels, all = new Set();
  G.drawArrays = function (...a) { if (this.getParameter(this.FRAMEBUFFER_BINDING)) { draw.apply(this, a); return; } this._last = a; all.add(this); };
  const now = (g) => { if (g._last) draw.apply(g, g._last); }; G.readPixels = function (...a) { now(this); return read.apply(this, a); }; window.DRAW = () => all.forEach(now);
  window.PUMP = (ms) => document.getAnimations().forEach((a) => { try { if (a.playState === 'finished') return; if (a.playState !== 'paused') { a.pause(); a.currentTime = a.currentTime > 40 ? 0 : a.currentTime || 0; } const t = Number(a.currentTime) + ms, e = a.effect.getComputedTiming().endTime; if (Number.isFinite(e) && t >= e) a.finish(); else a.currentTime = t; } catch (_) { /* 已经没了 */ } });
};
(async () => {
  const b = await chromium.launch({ args: ['--use-gl=angle', '--use-angle=swiftshader', '--enable-unsafe-swiftshader', '--disable-web-security'] });
  const dir = fs.mkdtempSync(path.join(os.tmpdir(), 'qz-table-')), html = path.join(dir, 'x.html'), built = buildPage(path.join(T, 'v-1')); fs.writeFileSync(html, built.html || built);
  const f64 = (n) => fs.readFileSync(path.join(SITE, 'assets/fonts', n)).toString('base64'), css = [['CyMaShan', 'mashan.woff2'], ['CyWenKai', 'wenkai-sub.woff2']].map(([n, f]) => `@font-face{font-family:${n};src:url(data:font/woff2;base64,${f64(f)}) format('woff2')}`).join(''), errs = [];
  const one = async (look, act, list) => {
    const p = await b.newPage({ viewport: { width: W, height: H }, deviceScaleFactor: 2 }); p.on('pageerror', (e) => errs.push(`${look} ${act}：${e.stack.slice(0, 300)}`));
    await p.route(/pets5-1\//, (r) => { const m = /pets5-1\/\w+\/(\w+)@/.exec(r.request().url()), f = path.join(SITE, 'pet', `${m && m[1]}.webp`); return fs.existsSync(f) ? r.fulfill({ path: f, headers: { 'access-control-allow-origin': '*' } }) : r.abort(); });
    await p.goto('file://' + html); await p.evaluate(COMMON); await p.evaluate(back(look, 'default')); await p.addStyleTag({ content: css });
    await p.evaluate(() => Promise.all(['CyMaShan', 'CyWenKai'].map((n) => document.fonts.load('20px ' + n, '末班船她'))));
    await p.evaluate(async (o) => { await SHOT.open(o); BACK(document.getElementById('phone')); }, { scene: `table-${act}`, look, pal: 'default', reduced: false, w: W, h: H });
    for (const [name, ms] of list.sort((x, y) => x[1] - y[1])) {
      await p.evaluate(async (to) => { while (SHOT.t < to) { const d = Math.min(33, to - SHOT.t); await SHOT.to(SHOT.t + d); PUMP(d); } DRAW(); }, ms);
      const at = path.join(out, look, 'table'); fs.mkdirSync(at, { recursive: true }); await p.screenshot({ path: path.join(at, name + '.jpg'), type: 'jpeg', quality: 86 });
    }
    await p.close();
  };
  const acts = {}; Object.entries(TAGS).forEach(([name, [act, ms]]) => { (acts[act] = acts[act] || []).push([name, ms]); });
  const jobs = LOOKS.flatMap((look) => Object.entries(acts).map(([act, list]) => () => one(look, act, list)));
  await Promise.all([0, 1, 2, 3].map(async () => { while (jobs.length) await jobs.shift()(); }));
  await b.close(); fs.rmSync(dir, { recursive: true }); if (errs.length) { console.log('报错：\n' + [...new Set(errs)].join('\n')); process.exitCode = 1; } else console.log('画好了：' + LOOKS.length * Object.keys(TAGS).length + ' 张 → ' + path.relative(process.cwd(), out));
})().catch((e) => { console.error(e); process.exit(1); });
