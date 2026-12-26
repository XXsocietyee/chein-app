/* Plays every screen with real pointer input. Needs playwright with chromium.
   node tools/check.js            all checks
   node tools/check.js peek       one group
   node tools/check.js --shots    the six screenshots */
const { chromium } = require('playwright'), http = require('http'), fs = require('fs'), path = require('path');
const root = path.join(__dirname, '..'), shots = path.join(root, 'shots'), FILE = 'file://' + root + '/index.html';
const TYPES = { '.html': 'text/html', '.css': 'text/css', '.js': 'text/javascript' };
const SHOTS = process.argv.includes('--shots');
let bad = 0; const ok = (c, name) => { if (!c) bad++; console.log((c ? 'ok    ' : 'FAIL  ') + name); };

(async () => {
  const browser = await chromium.launch();
  async function page(hash, opt) {
    const ctx = await browser.newContext({ viewport: { width: 393, height: 852 }, deviceScaleFactor: SHOTS ? 2 : 1, colorScheme: 'light', ...opt }), p = await ctx.newPage();
    p.setDefaultTimeout(20000);
    p.on('pageerror', e => ok(false, hash + ' page error: ' + e.message));
    p.on('request', r => { if (!/^(file|data|blob):|^http:\/\/localhost/.test(r.url())) ok(false, 'outside request ' + r.url()); });
    await p.goto(FILE + '#' + hash); await p.waitForTimeout(900); return p;
  }
  const drag = async (p, x, y, dx, dy, n = 8) => { await p.mouse.move(x, y); await p.mouse.down(); for (let i = 1; i <= n; i++) await p.mouse.move(x + dx * i / n, y + dy * i / n); await p.mouse.up(); };
  const wait = (p, f, arg) => p.waitForFunction(f, arg).then(() => true, () => false);
  const shot = (p, n) => p.screenshot({ path: path.join(shots, n + '.png') });

  const jobs = {
    async creator() {
      const p = await page('capture');
      await p.click('#shutter'); ok(await wait(p, () => location.hash === '#relief'), 'capture opens relief');
      await p.fill('#depth', '80'); ok(await p.textContent('#depth-out') === '80', 'depth slider');
      await drag(p, 200, 350, 900, 900); let v = await p.evaluate(() => [__proto.view.ty, __proto.view.tp]);
      ok(v[0] === 32 && v[1] === 20, 'orbit stops at 32 / 20');
      await p.evaluate(() => __proto.setView(-24, 9)); 
      await p.click('text=下一步'); await p.waitForTimeout(1200);
      await p.mouse.click(146, 300); ok(await p.isVisible('#edit'), 'tap on the relief opens the clue sheet');
      await p.click('#edit .cta:not(.quiet)'); ok(await p.textContent('#edit-err') === '请填写提示', 'empty clue is refused');
      await p.fill('#edit-q', '柱身的凹槽'); await p.fill('#edit-a', '7'); await p.click('[data-l=band]'); await p.click('[data-l=angle]');
      ok(/±9°/.test(await p.textContent('#edit-range')), 'angle limit'); 
      await p.click('[data-l=band]'); await p.click('#edit .cta:not(.quiet)');
      ok(await p.textContent('#pin-count') === '3 / 3', 'third clue placed');
      await p.mouse.click(250, 260); ok(!(await p.isVisible('#edit')), 'no fourth clue');
      await p.click('#pins-next'); ok((await p.textContent('#s-save')).includes('约 0.5–1.2 MB(估算)'), 'size label');
      await p.click('#save'); await p.reload(); await p.waitForTimeout(700);
      ok(await p.textContent('#f-pins') === '3' && await p.textContent('#f-depth') === '80', 'saved work survives a reload');
      await p.goto(FILE + '#artifact'); ok(await p.isVisible('#scrub'), 'depth clue brings the scrubber');
      const d = await p.evaluate(() => __proto.work.pins[2].d), b = await p.locator('#scrub').boundingBox();
      ok(await p.locator('.pin').nth(2).evaluate(e => e.classList.contains('off')), 'depth clue starts hidden');
      await p.mouse.click(b.x + 22, b.y + b.height * (1 - d)); ok(await wait(p, () => !document.querySelectorAll('.pin')[2].classList.contains('off')), 'depth clue shows on its band');
    },
    async imported() {
      const p = await page('capture'), png = await p.locator('#finder').screenshot();
      await p.setInputFiles('#file', { name: 'x.txt', mimeType: 'image/png', buffer: Buffer.from('no') });
      ok(await wait(p, () => document.getElementById('import-err').textContent), 'broken picture is refused');
      await p.setInputFiles('#file', { name: 'x.png', mimeType: 'image/png', buffer: png });
      ok(await wait(p, () => location.hash === '#relief' && __proto.work.scene === 'import'), 'import opens relief');
    },
    async artifact() {
      const p = await page('artifact', { hasTouch: true }); 
      const c = await p.context().newCDPSession(p), t = (type, pts) => c.send('Input.dispatchTouchEvent', { type, touchPoints: pts.map(([x, y], id) => ({ x, y, id })) });
      await t('touchStart', [[170, 420], [230, 420]]); for (let i = 1; i < 8; i++) await t('touchMove', [[170 - i * 8, 420], [230 + i * 8, 420]]); await t('touchEnd', []);
      ok(await p.evaluate(() => __proto.view.tz) > 1.5, 'pinch zooms');
      await p.click('#s-artifact .tilt');
      await p.evaluate(() => [[0, 40], [20, 50]].forEach(([gamma, beta]) => dispatchEvent(new DeviceOrientationEvent('deviceorientation', { alpha: 0, beta, gamma }))));
      ok(Math.round(await p.evaluate(() => __proto.view.ty)) === 22, 'tilt turns the relief');
    },
    async peek() {
      const p = await page('peek'); const off = () => p.locator('.ring').evaluate(e => e.classList.contains('off'));
      ok(await off(), 'peek clue hidden from the front');
      await drag(p, 250, 360, -60, 0); await p.waitForTimeout(700); ok(await off(), 'still closed at 13 degrees');
      await drag(p, 250, 360, -54, 0); ok(await wait(p, () => !document.querySelector('.ring').classList.contains('off') && __proto.peek.blend > .97), 'clear at the target angle');
      
      await p.click('.ring'); await p.fill('#ask-a', '1'); await p.keyboard.press('Enter'); ok(await p.textContent('#ask-err') === '答案不对', 'wrong answer');
      await p.fill('#ask-a', '1926'); await p.keyboard.press('Enter'); ok(await p.isVisible('#done'), 'peek solved');
    },
    async slice() {
      const p = await page('slice'), b = await p.locator('#scrub').boundingBox(); ok(await p.isDisabled('#slice-answer'), 'slice starts closed');
      await drag(p, b.x + 22, b.y + b.height * .88, 0, -b.height * .5, 10); ok(await p.isEnabled('#slice-answer'), 'clue lights on its band');
      
      await drag(p, b.x + 22, b.y + b.height * .38, 0, -b.height * .2); ok(await p.isDisabled('#slice-answer'), 'dark again off the band');
      await drag(p, b.x + 22, b.y + b.height * .18, 0, b.height * .2); await p.click('#slice-answer'); await p.fill('#ask-a', '７'); await p.keyboard.press('Enter'); ok(await p.isVisible('#done'), 'slice solved');
    },
    async ghost() {
      const p = await page('ghost'); 
      const g = await p.evaluate(() => { const a = __proto.ghost, b = __proto.goal; return { x: b.cx - a.cx, y: b.cy - a.cy, w: (b.yaw - a.yaw) / .22, p: (b.pitch - a.pitch) / .2 }; });
      await drag(p, 180, 400, g.x, g.y); await p.waitForTimeout(700); ok(!(await p.isVisible('#done')), 'position alone is not enough');
      await p.click('[data-m=turn]'); await drag(p, 120, 400, g.w, g.p); ok(await wait(p, () => !document.getElementById('done').hidden), 'ghost aligned');
      await p.click('#ghost-reset'); ok(!(await p.isVisible('#done')), 'reset');
    },
    async small() {
      const p = await page('index', { viewport: { width: 375, height: 667 } });
      for (const h of ['capture', 'relief', 'pins', 'save', 'artifact', 'peek', 'slice', 'ghost']) {
        await p.evaluate(x => { location.hash = x; }, h); await p.waitForTimeout(200);
        const out = await p.evaluate(() => [...document.querySelectorAll('.screen.on button,.screen.on a,.screen.on input[type=range]')].filter(e => { const r = e.getBoundingClientRect(); return r.width && (r.bottom > innerHeight || r.right > innerWidth || r.left < 0 || r.height < 43); }).map(e => e.id || e.textContent));
        ok(!out.length, `375x667 ${h} ${out}`);
      }
    },
    async offline() {
      const srv = http.createServer((q, r) => { const f = path.join(root, q.url.split('?')[0].replace(/\/$/, '/index.html')); fs.readFile(f, (e, d) => { r.writeHead(e ? 404 : 200, { 'content-type': TYPES[path.extname(f)] || 'text/plain' }); r.end(d); }); }).listen(0);
      const url = `http://localhost:${srv.address().port}/`, ctx = await browser.newContext(), p = await ctx.newPage(); p.setDefaultTimeout(20000);
      await p.goto(url); await p.evaluate(() => navigator.serviceWorker.ready); await p.waitForFunction(() => navigator.serviceWorker.controller);
      srv.closeAllConnections(); await new Promise(r => srv.close(r));
      await p.goto(url + '#peek'); await p.reload(); ok(await wait(p, () => window.__proto && document.querySelector('#s-peek.on')), 'works with the server gone');
    }
  };
  const settle = ms => p => p.waitForTimeout(ms);
  const orbit = (y, q) => async p => { await p.evaluate(a => __proto.setView(...a), [y, q]); await p.waitForTimeout(1800); };
  const frames = {
    '1-relief': ['relief', orbit(-24, 9)], '3-artifact': ['artifact', settle(1800)], '4-peek': ['peek', orbit(-25, 3)], '6-ghost': ['ghost', settle(600)],
    '2-pins': ['pins', async p => { await orbit(-18, 6)(p); await p.mouse.click(130, 300); await p.fill('#edit-q', '柱身的凹槽'); await p.fill('#edit-a', '7'); await p.click('[data-l=angle]'); await p.waitForTimeout(500); }],
    '5-slice': ['slice', async p => { const b = await p.locator('#scrub').boundingBox(); await p.mouse.click(b.x + 22, b.y + b.height * .38); await p.waitForTimeout(1500); }]
  };
  if (SHOTS) for (const k in jobs) delete jobs[k];
  if (SHOTS) for (const k in frames) jobs[k] = async () => { const p = await page(frames[k][0]); await frames[k][1](p); await shot(p, k); ok(true, k); };
  const only = process.argv.slice(2).filter(a => a !== '--shots'), names = Object.keys(jobs).filter(n => !only.length || only.includes(n));
  const run = async n => { try { await jobs[n](); } catch (e) { ok(false, n + ': ' + e.message); } };
  const queue = [...names]; await Promise.all([0, 1, 2].map(async () => { while (queue.length) await run(queue.shift()); }));
  await browser.close(); console.log(bad ? bad + ' failed' : 'all passed'); process.exit(bad ? 1 : 0);
})();
