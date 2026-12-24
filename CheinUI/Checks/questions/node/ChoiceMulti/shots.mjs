// 把小程序的多选画出来当标准图：真的外壳、真的题组件、真的故事页背景，假时钟走到同一刻。780×1688。
//   node shots.mjs --chengyin <dice/q-next 的检出目录> --proto <proto/dice-run 的检出目录> [--looks paper,cyber]
// 存到 shots/same/<主题>/multi/。题是小程序自测里那个虚构主题《最后一件失物》。
import fs from 'node:fs'; import os from 'node:os'; import path from 'node:path'; import { createRequire } from 'node:module'; import { fileURLToPath } from 'node:url';
const need = createRequire(import.meta.url), { chromium } = need('playwright'), arg = (n, d) => { const i = process.argv.indexOf(n); return i < 0 ? d : process.argv[i + 1]; };
const here = path.dirname(fileURLToPath(import.meta.url)), X = path.resolve(arg('--chengyin'), 'chengyinhub-xcx'), site = path.resolve(arg('--proto'), 'proto/run/site'), out = path.resolve(here, '../../shots/same');
const { buildPage } = need(path.join(X, 'scripts/dice-shot/page.js')), { back } = need(path.join(X, 'tests/playrun/m5-0/back.js')), built = buildPage(path.join(X, 'tests/playrun/v-1')), html = path.join(os.tmpdir(), `multi-${process.pid}.html`); fs.writeFileSync(html, built.html || built);
// 场景在小程序 tests/playrun/v-1/demo.js：三秒时开始点，每个隔 0.45 秒，再过半秒按「提交」，再过 0.3 秒来回执
const SHOTS = [['open', 2800, '1-刚打开'], ['half', 5000, '2-选好两个'], ['wait', 5300, '3-交了在等'], ['wrong', 5300, '4-答错那一下'], ['wrong', 7500, '5-答错以后'], ['right', 5900, '6-答对那一下'], ['right', 10500, '7-答对以后'], ['off', 6500, '8-没送到'], ['long', 5000, '9-最长的题']];
const f64 = n => fs.readFileSync(path.join(site, 'assets/fonts', n)).toString('base64');
const common = () => { const G = WebGLRenderingContext.prototype, draw = G.drawArrays, read = G.readPixels, all = new Set(); G.drawArrays = function (...a) { if (this.getParameter(this.FRAMEBUFFER_BINDING)) { draw.apply(this, a); return; } this._last = a; all.add(this); }; const now = g => { if (g._last) draw.apply(g, g._last); }; G.readPixels = function (...a) { now(this); return read.apply(this, a); }; window.DRAW = () => all.forEach(now);
  window.PUMP = ms => document.getAnimations().forEach(a => { try { if (a.playState === 'finished') return; if (a.playState !== 'paused') { a.pause(); a.currentTime = a.currentTime > 40 ? 0 : a.currentTime || 0; } const t = Number(a.currentTime) + ms, e = a.effect.getComputedTiming().endTime; if (Number.isFinite(e) && t >= e) a.finish(); else a.currentTime = t; } catch {} }); };
const b = await chromium.launch({ args: ['--use-gl=angle', '--use-angle=swiftshader', '--enable-unsafe-swiftshader', '--disable-web-security'] }); let bad = 0;
for (const look of arg('--looks', 'stardust,survival,paper,cyber').split(',')) for (const act of [...new Set(SHOTS.map(s => s[0]))]) {
  const p = await b.newPage({ viewport: { width: 390, height: 844 }, deviceScaleFactor: 2 }); p.on('pageerror', e => { bad++; console.log(look, act, String(e).slice(0, 200)); });
  await p.route(/pets5-1\//, r => { const m = /pets5-1\/\w+\/(\w+)@/.exec(r.request().url()), f = path.join(site, 'pet', m[1] + '.webp'); return fs.existsSync(f) ? r.fulfill({ path: f, headers: { 'access-control-allow-origin': '*' } }) : r.abort(); });
  await p.goto('file://' + html); await p.evaluate(common); await p.evaluate(back(look, 'default'));
  await p.addStyleTag({ content: [['CyMaShan', 'mashan.woff2'], ['CyWenKai', 'wenkai-sub.woff2']].map(([n, f]) => `@font-face{font-family:${n};src:url(data:font/woff2;base64,${f64(f)}) format('woff2')}`).join('') });
  await p.evaluate(() => Promise.all(['CyMaShan', 'CyWenKai'].map(n => document.fonts.load('20px ' + n, '末班船她'))));
  await p.evaluate(async o => { await SHOT.open(o); BACK(document.getElementById('phone')); }, { scene: `multi-${act}`, look, pal: 'default', reduced: false, w: 390, h: 844 });
  for (const [, at, name] of SHOTS.filter(s => s[0] === act)) {
    await p.evaluate(async ms => { while (SHOT.t < ms) { const d = Math.min(33, ms - SHOT.t); await SHOT.to(SHOT.t + d); PUMP(d); } }, at); await p.evaluate(() => DRAW());
    const dir = path.join(out, look, 'multi'); fs.mkdirSync(dir, { recursive: true }); await p.screenshot({ path: path.join(dir, name + '.png') });
  }
  await p.close();
}
await b.close(); fs.unlinkSync(html); console.log('画好了' + (bad ? `，报错 ${bad} 处` : '')); process.exit(bad ? 1 : 0);
