// G1/G2 page script on the owner's real, unchanged games (proto/games), in Chromium at 393 × 852 inside an iframe so
// the games take their `embedded` layout. The script text is read from L19GamePicture.swift and injected at
// DOMContentLoaded of the game frame, as WKUserScript(.atDocumentEnd, forMainFrameOnly) does. The app side is a stub
// of window.webkit.messageHandlers that records messages; the test plays the app: it takes a screenshot of the posted
// rectangle (the WKWebView snapshot stand-in) and answers __cheinPicture.done(id).
//
// Run: node Tests/GamePictureWeb/game_picture_page.test.js
// Needs: Node 18+, Playwright with Chromium (require('playwright')). PICTURE_OUT=<dir> also writes the pictures there
// for a look; do not commit them.
'use strict';
const fs = require('fs');
const http = require('http');
const path = require('path');
const assert = require('assert');
const { chromium } = require('playwright');

const ROOT = path.resolve(__dirname, '../..');
const GAMES = path.join(ROOT, 'proto/games');
const THREE = path.join(ROOT, 'CheinUI/Sources/CheinAssets/assets/vendor/three/three.min.js');
const SWIFT = path.join(ROOT, 'CheinUI/Sources/L19Games/L19GamePicture.swift');
const OUT = process.env.PICTURE_OUT || '';
const LIMIT = 12 * 1024 * 1024;

function pageScript() {
  const text = fs.readFileSync(SWIFT, 'utf8');
  const m = text.match(/static let page = #"""\n([\s\S]*?)\n    """#/);
  assert(m, 'page script not found in L19GamePicture.swift');
  // Swift strips the closing delimiter's indentation (4 spaces) from every line.
  return m[1].split('\n').map(l => l.replace(/^ {4}/, '')).join('\n');
}

function serve() {
  const types = { '.html': 'text/html; charset=utf-8', '.js': 'application/javascript', '.png': 'image/png', '.jpg': 'image/jpeg', '.jpeg': 'image/jpeg', '.webp': 'image/webp', '.json': 'application/json', '.css': 'text/css', '.svg': 'image/svg+xml', '.mp3': 'audio/mpeg', '.m4a': 'audio/mp4', '.woff2': 'font/woff2' };
  const server = http.createServer((req, res) => {
    const rel = decodeURIComponent(new URL(req.url, 'http://x').pathname);
    const file = path.normalize(path.join(GAMES, rel));
    if (!file.startsWith(GAMES + path.sep) || !fs.existsSync(file) || !fs.statSync(file).isFile()) { res.writeHead(404); return res.end(); }
    res.writeHead(200, { 'content-type': types[path.extname(file).toLowerCase()] || 'application/octet-stream' });
    fs.createReadStream(file).pipe(res);
  });
  return new Promise(done => server.listen(0, '127.0.0.1', () => done(server)));
}

const BODY = pageScript();
let base = '';
let browser;
const results = [];
const reached = [];

async function open(file, game, { handler = true } = {}) {
  const ctx = await browser.newContext({ viewport: { width: 393, height: 852 }, deviceScaleFactor: 3, hasTouch: true });
  await ctx.route('https://cdnjs.cloudflare.com/**', r => r.fulfill({ path: THREE, contentType: 'application/javascript' }));
  const stub = handler
    ? `window.webkit = {messageHandlers: {cheinPicture: {postMessage: function (m) { window.__posts.push(JSON.parse(JSON.stringify(m))); }}}};`
    : '';
  await ctx.addInitScript({ content: `(function () { if (window === top) return; window.__posts = []; ${stub}
    document.addEventListener('DOMContentLoaded', function () { (${BODY})('${game}'); }); })();` });
  const page = await ctx.newPage();
  const errors = [];
  page.on('pageerror', e => errors.push(String(e)));
  await page.setContent(`<style>body{margin:0;background:#000}</style><iframe src="${base}/${file}" style="border:0;width:393px;height:852px;display:block"></iframe>`);
  const frame = await (await page.waitForSelector('iframe')).contentFrame();
  await frame.waitForLoadState('load');
  await page.waitForTimeout(2500);
  return { ctx, page, frame, errors };
}

const posts = frame => frame.evaluate(() => window.__posts || []);
async function nextPost(frame, count) {
  for (let i = 0; i < 40; i++) { const p = await posts(frame); if (p.length >= count) return p[count - 1]; await new Promise(r => setTimeout(r, 50)); }
  throw new Error('no message posted');
}
const toasts = frame => frame.$$eval('.toast, .mtoast', ns => ns.map(n => n.textContent));

// Checks a message against the app's contract (L19GamePicture.decode) and plays the app's part.
async function answer(frame, page, m, expect) {
  assert.strictEqual(m.v, 1);
  assert.strictEqual(m.button, expect.button);
  assert.strictEqual(m.kind, expect.kind);
  if (expect.image) {
    assert(/^data:image\/(png|jpeg);base64,/.test(m.image), 'data URL');
    assert(m.image.length <= LIMIT, 'data URL under 12 MB');
    assert(!('rect' in m));
    if (OUT) fs.writeFileSync(path.join(OUT, `${expect.button}.${m.image.startsWith('data:image/png') ? 'png' : 'jpg'}`), Buffer.from(m.image.split(',')[1], 'base64'));
  } else {
    const r = m.rect;
    assert.deepStrictEqual(m.viewport, { width: 393, height: 852 });
    assert(r.x >= 0 && r.y >= 0 && r.width >= 8 && r.height >= 8 && r.x + r.width <= 393.5 && r.y + r.height <= 852.5, 'rect inside the view: ' + JSON.stringify(r));
    // Taken before done(id), while the card is open and its buttons are hidden, as the app does.
    const shot = await page.screenshot({ clip: { x: r.x, y: r.y, width: r.width, height: r.height } });
    if (OUT) fs.writeFileSync(path.join(OUT, `${expect.button}.png`), shot);
    if (expect.hidden) for (const sel of expect.hidden) {
      const vis = await frame.$$eval(sel, ns => ns.map(n => getComputedStyle(n).visibility));
      assert(vis.length && vis.every(v => v === 'hidden'), `${sel} hidden during the snapshot`);
    }
  }
  await frame.evaluate(id => window.__cheinPicture.done(id), m.id);
  await page.waitForTimeout(150);
}

async function test(name, how, body) {
  try { await body(); results.push(['ok', name]); reached.push([name, how]); }
  catch (e) { results.push(['FAIL', name, e && e.stack || String(e)]); }
}

async function main() {
  const server = await serve();
  base = `http://127.0.0.1:${server.address().port}`;
  if (OUT) fs.mkdirSync(OUT, { recursive: true });
  browser = await chromium.launch();
  try {
    await test('monopoly: 分享地契 on the shop screen shares the deed card', 'card opened with the game\'s own review hook (tap-mine); 详情 and 分享地契 tapped for real', async () => {
      const { ctx, page, frame, errors } = await open('monopoly.html', 'monopoly');
      await frame.evaluate(() => document.querySelector('[data-p="tap-mine"]').click());
      await page.waitForTimeout(1500);
      await frame.click('#ovl .gcard .pc-name');
      await page.waitForTimeout(900);
      await frame.locator('#ovl .gcard [data-a="shop"]').click();
      await page.waitForTimeout(1200);
      const share = frame.locator('#phone .grbtns [data-a="share"]');
      await share.scrollIntoViewIfNeeded();
      const before = (await share.boundingBox()).y;
      await share.click();
      const m = await nextPost(frame, 1);
      await answer(frame, page, m, { button: 'monopoly.deed', kind: 'share' });
      assert.deepStrictEqual(await toasts(frame), [], 'demo message not shown');
      assert(Math.abs((await share.boundingBox()).y - before) < 1, 'scroll restored');
      // the game keeps working: the shop screen still closes
      await frame.locator('#phone .psheet__x').first().click();
      await page.waitForTimeout(600);
      assert.strictEqual(await frame.$$eval('.gscreen', n => n.length), 0, 'shop screen closed');
      assert.deepStrictEqual(errors, []);
      await ctx.close();
    });

    await test('monopoly: 分享地契 in the long-press menu shares the place card without its buttons', 'card opened with tap-mine; long press, 分享地契 tapped for real', async () => {
      const { ctx, page, frame, errors } = await open('monopoly.html', 'monopoly');
      await frame.evaluate(() => document.querySelector('[data-p="tap-mine"]').click());
      await page.waitForTimeout(1500);
      const box = await frame.locator('#ovl .gcard .pc-deal').boundingBox();
      await page.mouse.move(box.x + 20, box.y + 10); await page.mouse.down(); await page.waitForTimeout(700); await page.mouse.up();
      await page.waitForTimeout(600);
      await frame.locator('[data-a="ctx-share"]').click();
      const m = await nextPost(frame, 1);
      await answer(frame, page, m, { button: 'monopoly.card', kind: 'share', hidden: ['#ovl .gcard .pc-front .pc-x', '#ovl .gcard .pc-tag', '#ovl .gcard .pc-main'] });
      assert.deepStrictEqual(await toasts(frame), []);
      assert.strictEqual(await frame.$$eval('.gctx-host', n => n.length), 0, 'menu closed by the game');
      assert(await frame.$$eval('#ovl .gcard .pc-main', ns => ns.every(n => getComputedStyle(n).visibility === 'visible')), 'buttons back');
      assert.deepStrictEqual(errors, []);
      await ctx.close();
    });

    await test('monopoly: without the app the share button behaves as before', 'same real taps, no message handler', async () => {
      const { ctx, page, frame, errors } = await open('monopoly.html', 'monopoly', { handler: false });
      await frame.evaluate(() => document.querySelector('[data-p="tap-mine"]').click());
      await page.waitForTimeout(1500);
      await frame.click('#ovl .gcard .pc-name'); await page.waitForTimeout(900);
      await frame.locator('#ovl .gcard [data-a="shop"]').click(); await page.waitForTimeout(1200);
      await frame.locator('#phone .grbtns [data-a="share"]').click(); await page.waitForTimeout(150);
      assert.deepStrictEqual(await toasts(frame), ['地契图已生成 · 原型未接分享']);
      assert.strictEqual(await frame.evaluate(() => typeof window.__cheinPicture), 'undefined');
      assert.deepStrictEqual(errors, []);
      await ctx.close();
    });

    await test('monopoly: when the app never answers, the tap finishes as before after 4 s', 'real taps, no done()', async () => {
      const { ctx, page, frame } = await open('monopoly.html', 'monopoly');
      await frame.evaluate(() => document.querySelector('[data-p="tap-mine"]').click());
      await page.waitForTimeout(1500);
      await frame.click('#ovl .gcard .pc-name'); await page.waitForTimeout(900);
      await frame.locator('#ovl .gcard [data-a="shop"]').click(); await page.waitForTimeout(1200);
      await frame.locator('#phone .grbtns [data-a="share"]').click();
      await nextPost(frame, 1);
      assert.deepStrictEqual(await toasts(frame), []);
      await page.waitForTimeout(4300);
      assert.deepStrictEqual(await toasts(frame), ['地契图已生成 · 原型未接分享']);
      await ctx.close();
    });

    await test('mist: 分享 on the walk result shares the result without its buttons', 'walk started (出发) and ended (hold the centre button 3 s), 分享 tapped, all for real', async () => {
      const { ctx, page, frame, errors } = await open('mist.html', 'mist');
      await frame.locator('#phone [data-a="go"]').click();
      await page.waitForTimeout(2500);
      const c = await frame.locator('#centre').boundingBox();
      await page.mouse.move(c.x + c.width / 2, c.y + c.height / 2); await page.mouse.down(); await page.waitForTimeout(3500); await page.mouse.up();
      await page.waitForTimeout(2500);
      await frame.locator('#phone .mset [data-a="share"]').click();
      const m = await nextPost(frame, 1);
      await answer(frame, page, m, { button: 'mist.walk', kind: 'share', hidden: ['.mset .ms-acts'] });
      const acts = await frame.locator('.mset .ms-acts').boundingBox();
      assert(m.rect.y + m.rect.height <= acts.y + 24.5, 'cut above the buttons');
      assert.deepStrictEqual(await toasts(frame), []);
      await frame.locator('#phone .mset [data-a="home"]').click(); await page.waitForTimeout(800);
      assert.strictEqual(await frame.$$eval('.mset', n => n.length), 0, 'back to the passport');
      assert.deepStrictEqual(errors, []);
      await ctx.close();
    });

    await test('orienteering: 存到相册 on the souvenir card saves the card', 'theme chosen and started for real; finale() called; 存到相册 tapped for real', async () => {
      const { ctx, page, frame, errors } = await open('world/index.html', 'world');
      await frame.locator('button', { hasText: '选择' }).first().click(); await page.waitForTimeout(1500);
      await frame.locator('button', { hasText: '看路线，出发' }).click(); await page.waitForTimeout(2500);
      await frame.evaluate(() => finale()); await page.waitForTimeout(3000);
      await frame.locator('.sc__acts button', { hasText: '存到相册' }).click();
      const m = await nextPost(frame, 1);
      await answer(frame, page, m, { button: 'world.souvenir', kind: 'save' });
      assert.deepStrictEqual(await toasts(frame), []);
      // shareCard() is only reachable in the mini-program build (P.mp); the app build is 'app'
      await frame.evaluate(() => shareCard()); await page.waitForTimeout(800);
      await frame.locator('.sheet .sbtn', { hasText: '保存图片' }).click();
      const m2 = await nextPost(frame, 2);
      await answer(frame, page, m2, { button: 'world.share-card', kind: 'save' });
      assert.deepStrictEqual(await toasts(frame), []);
      assert.strictEqual(await frame.$$eval('.sheetw', n => n.length), 0, 'the game closed its sheet');
      await frame.locator('.sc__acts button', { hasText: '再走一条线' }).click(); await page.waitForTimeout(1200);
      assert.strictEqual(await frame.$$eval('.sc__card', n => n.length), 0, 'back home');
      assert.deepStrictEqual(errors, []);
      await ctx.close();
    });

    await test('orienteering: the Christmas card shares a snapshot and saves the game\'s own picture', 'route started with xmStart(); 开始阅读 tapped; xmCard() called; 发给朋友, 保存到相册 and 收好了 tapped for real', async () => {
      const { ctx, page, frame, errors } = await open('world/index.html', 'world');
      await frame.evaluate(() => { const c = XM.trees.cities[0]; xmStart(c, c.routes[0]); }); await page.waitForTimeout(2500);
      await frame.locator('button', { hasText: '开始阅读' }).click(); await page.waitForTimeout(2500);
      await frame.evaluate(() => { xmCard(); }); await page.waitForTimeout(3500);
      await frame.locator('.xcard .xcard__go--2').click();
      const m = await nextPost(frame, 1);
      await answer(frame, page, m, { button: 'world.xmas-share', kind: 'share' });
      assert.deepStrictEqual(await toasts(frame), []);
      await frame.locator('.xcard .xcard__go:not(.xcard__go--2)').click();
      const m2 = await nextPost(frame, 2);
      await answer(frame, page, m2, { button: 'world.xmas-save', kind: 'save', image: true });
      assert.strictEqual(await frame.$$eval('.popw', n => n.length), 0, 'no long-press pop-up');
      await frame.locator('.xcard .xcard__lnk').click(); await page.waitForTimeout(1500);
      assert.strictEqual(await frame.$$eval('.xcard', n => n.length), 0, 'card put away by the game');
      assert.deepStrictEqual(errors, []);
      await ctx.close();
    });

    await test('orienteering: 保存到相册 in the daily sign game saves the game\'s sign canvas', 'opened with tryGame(\'dailySign\') from 组件库; 撕不下来, 直接揭示, 收下这张签 tapped for real; 保存到相册 clicked from the test (the game hides it in this host)', async () => {
      const { ctx, page, frame, errors } = await open('world/index.html', 'world');
      await frame.locator('button', { hasText: '组件库' }).click(); await page.waitForTimeout(1200);
      await frame.evaluate(() => tryGame('dailySign')); await page.waitForTimeout(3000);
      const step = async loc => {
        for (let i = 0; i < 20; i++) {
          const x = frame.locator('.shw.on .sh__x');
          if (await x.count() && await x.first().isVisible()) { await x.first().click(); await page.waitForTimeout(700); }
          if (await loc.isVisible()) { try { await loc.click({ timeout: 1500 }); return; } catch (e) { /* covered, retry */ } }
          await page.waitForTimeout(400);
        }
        throw new Error('not reached');
      };
      await step(frame.locator('.mg-ds__alt')); await page.waitForTimeout(800);
      await step(frame.locator('.mg-scr__direct')); await page.waitForTimeout(800);
      await step(frame.locator('button', { hasText: '收下这张签' })); await page.waitForTimeout(800);
      await frame.evaluate(() => [...document.querySelectorAll('button')].find(b => b.textContent.trim() === '保存到相册').click());
      const m = await nextPost(frame, 1);
      assert.strictEqual(await frame.$$eval('.mg-demo', n => n.length), 1, 'demo line stays until the app answers');
      await answer(frame, page, m, { button: 'world.sign', kind: 'save', image: true });
      assert.strictEqual(await frame.$$eval('.mg-demo', n => n.length), 0, 'demo line gone');
      await frame.locator('.mg-poster button', { hasText: '收起' }).click(); await page.waitForTimeout(800);
      assert.strictEqual(await frame.$$eval('.mg-popw', n => n.length), 0, 'pop-up closed by the game');
      assert.deepStrictEqual(errors, []);
      await ctx.close();
    });
  } finally {
    await browser.close();
    server.close();
  }
  for (const r of results) console.log(r[0] === 'ok' ? `ok   ${r[1]}` : `FAIL ${r[1]}\n${r[2]}`);
  console.log('\nHow each button was reached:');
  for (const [name, how] of reached) console.log(`- ${name}: ${how}`);
  const failed = results.filter(r => r[0] !== 'ok').length;
  console.log(`\n${results.length - failed} passed, ${failed} failed`);
  process.exit(failed ? 1 : 0);
}

main().catch(e => { console.error(e); process.exit(1); });
