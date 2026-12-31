// 排序的手感：真开原型，用真的鼠标捋、松手、挪条，看它什么时候交、交几次。
//   node live.mjs --proto <chengyin 的 proto/dice-run 检出目录>
// 证明的是原型怎么做；App 的同一套规矩在 XCTest 的 OrderFeelTests 里，那要另跑。
import fs from 'node:fs'; import path from 'node:path'; import http from 'node:http'; import { createRequire } from 'node:module';
const { chromium } = createRequire(import.meta.url)('playwright'), i = process.argv.indexOf('--proto');
if (i < 0) { console.error('缺 --proto'); process.exit(2); }
const site = path.resolve(process.argv[i + 1], 'proto/run/site'), type = { html: 'text/html', js: 'text/javascript', css: 'text/css', json: 'application/json', svg: 'image/svg+xml', wasm: 'application/wasm' };
const server = http.createServer((q, s) => { const f = path.join(site, decodeURIComponent(q.url.split('?')[0]).replace(/\/$/, '/index.html')); if (!f.startsWith(site) || !fs.existsSync(f)) { s.writeHead(404); return s.end(); } s.writeHead(200, { 'content-type': type[f.split('.').pop()] || 'application/octet-stream' }); fs.createReadStream(f).pipe(s); });
await new Promise(r => server.listen(0, '127.0.0.1', r));
let n = 0, bad = 0; const ok = (name, yes, more = '') => { n++; if (!yes) bad++; console.log((yes ? '过  ' : '错  ') + name + (more ? ' · ' + more : '')); };
const browser = await chromium.launch();
async function open(look, reduced) {
  const page = await browser.newPage({ viewport: { width: 500, height: 900 }, reducedMotion: reduced ? 'reduce' : 'no-preference' });
  await page.goto(`http://127.0.0.1:${server.address().port}/index.html`, { waitUntil: 'domcontentloaded' }); await page.waitForFunction('window.RP && window.JN');
  await page.evaluate(l => RP.set(0, l, 'default'), look); await page.waitForTimeout(400); await page.evaluate(() => RP.q('order')); await page.waitForFunction('JN._od.G()');
  await page.evaluate(() => { const x = JN._od.G().x, w = x.wrong; window.wrongs = 0; x.wrong = function () { window.wrongs++; return w.apply(this, arguments); }; });
  return page;
}
const at = page => page.evaluate(() => { const g = JN._od.G(), r = g.can.getBoundingClientRect(), k = r.width / 390; return { k, l: r.left, t: r.top, x: g.tool.x, y: g.tool.y, rest: g.rest, top: g.top, h: g.h, H: g.H, front: g.front, over: !!g.over, ph: g.ph, xph: g.x.ph, faults: Object.keys(g.fault).length, wrongs, ys: g.s.map(s => [s.y - g.top - s.slot * g.h, s.x, s.r, s.lift || 0]), slots: g.s.map(s => s.slot) }; });
async function drag(page, x0, y0, x1, y1, up = true) { const g = await at(page), p = (x, y) => [g.l + x * g.k, g.t + y * g.k]; await page.mouse.move(...p(x0, y0)); await page.mouse.down(); for (let j = 1; j <= 12; j++) { await page.mouse.move(...p(x0 + (x1 - x0) * j / 12, y0 + (y1 - y0) * j / 12)); await page.waitForTimeout(25); } if (up) { await page.waitForTimeout(500); await page.mouse.up(); } }
const play = page => page.waitForFunction("JN._od.G().ph === 'play' && !JN._od.G().clr");
try {
  await Promise.all(['paper', 'stardust'].map(async look => {
    const page = await open(look, false); await play(page);
    let g = await at(page); ok(`${look} 十个字 21 号，网页画 210 点，没有字距`, await page.evaluate(() => { const g = JN._od.G(), c = document.createElement('canvas').getContext('2d'); c.font = g.font; return g.fs === 21 && c.letterSpacing === '0px' && g.L.flat().filter(t => [...t].length === 10).every(t => Math.abs(c.measureText(t).width - 210) < .1); }));
    await drag(page, g.x, g.y, g.x, g.top + g.H / 2); await page.waitForTimeout(700); g = await at(page);
    ok(`${look} 捋到一半松手：停在原处，不交，不算错`, Math.abs(g.y - (g.top + g.H / 2)) < 12 && !g.over && g.wrongs === 0, `工具离一半 ${(g.y - g.top - g.H / 2).toFixed(1)} 点，裂了 ${g.faults} 条，算错 ${g.wrongs} 次`);
    await drag(page, g.x, g.y, g.x, g.top + g.H + 40); await page.waitForTimeout(900); g = await at(page);
    ok(`${look} 接着捋到底：交一次`, g.over && g.wrongs === 1, `算错 ${g.wrongs} 次`);
    await drag(page, 60, g.top + g.h / 2, 60, g.top + g.h * 1.5); await page.waitForTimeout(700); g = await at(page); ok(`${look} 交过以后去挪条：不再算`, g.wrongs === 1 && g.faults === 0);
    // 裂了缝，没到底就去挪条
    await page.evaluate(() => JN._od.solve([3, 2, 1, 0])); await page.waitForTimeout(500); g = await at(page); await drag(page, g.x, g.y, g.x, g.top + g.H * .6); g = await at(page); const cracked = g.faults, before = g.wrongs;
    await drag(page, 60, g.top + g.h / 2, 60, g.top + g.h * 1.5); g = await at(page); ok(`${look} 看见裂缝又去挪条：算一次`, cracked > 0 && before === 1 && g.wrongs === 2, `${before} → ${g.wrongs}`);
    await page.close();
  }).concat(['paper', 'stardust', 'survival', 'cyber'].map(async look => {
    const page = await open(look, true), first = await at(page); await page.waitForTimeout(1500); const later = await at(page), neat = g => g.ph === 'play' && g.ys.flat().every(v => Math.abs(v) < .01);
    ok(`${look} 减弱动态：一打开每条都摆整齐`, neat(first) && neat(later)); await page.close();
  })));
} finally { await browser.close(); server.close(); }
console.log(`\n${n - bad}/${n} 过`); process.exit(bad ? 1 : 0);
