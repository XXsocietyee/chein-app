// G3: a paused city game holds still and then continues from the same point.
//
// Runs the owner's REAL, unchanged games from proto/games in Chromium at 393 x 852 with the app's user scripts
// (harness.js) and L19GamePause.script, and calls window.__cheinKeep.pause() / resume() the way L19GameKeeper does
// through evaluateJavaScript.
//
//   node Tests/GamesKeep/test_keep_pause.js      (needs Playwright + Chromium: require('playwright'))
'use strict';
const assert = require('assert');
const { chromium } = require('playwright');
const h = require('./harness');

const PAUSE = 'window.__cheinKeep.pause()';
const RESUME = 'window.__cheinKeep.resume()';
const results = [];

async function check(name, fn) {
  try { await fn(); results.push(['ok', name]); console.log('ok   ' + name); }
  catch (e) { results.push(['FAIL', name]); console.log('FAIL ' + name + '\n     ' + (e && e.stack || e).split('\n').slice(0, 4).join('\n     ')); }
}

const probe = page => page.evaluate(() => ({ ran: window.__cheinKeep.ran, now: performance.now(), posts: window.__posts.length, paused: window.__cheinKeep.paused }));

/// Nothing the page scheduled runs while paused, the page clock stands still, nothing vibrates; after resume it runs.
async function holdsStill(page, ms = 3000) {
  await page.waitForTimeout(800);
  const before = await probe(page);
  assert.ok(before.ran > 0, 'the game scheduled timers or frames before the pause');
  await page.evaluate(PAUSE);
  const a = await probe(page);
  await page.waitForTimeout(ms);
  const b = await probe(page);
  assert.strictEqual(b.paused, true);
  assert.strictEqual(b.ran, a.ran, 'no timer or frame callback ran while paused');
  assert.ok(Math.abs(b.now - a.now) < 1, `performance.now() stood still while paused (${a.now} -> ${b.now})`);
  assert.strictEqual(b.posts, a.posts, 'no haptic or nav message while paused');
  await page.evaluate(RESUME);
  const c = await probe(page);
  assert.ok(c.now - b.now < 100, `the clock continues from the paused point, not ${ms} ms later (${b.now} -> ${c.now})`);
  await page.waitForTimeout(600);
  const d = await probe(page);
  assert.ok(d.ran > c.ran, 'callbacks run again after resume');
}

/// A game toast: its removal timer keeps the time it had left. `show` makes the game put the toast up.
async function toastTimerHeld(page, text, life, show) {
  await show();
  const has = () => page.evaluate(t => [...document.querySelectorAll('.toast')].some(n => n.textContent === t), text);
  assert.ok(await has(), 'the game showed its toast');
  await page.waitForTimeout(300);
  await page.evaluate(PAUSE);
  await page.waitForTimeout(life + 1000);
  assert.ok(await has(), 'the toast is still up after more than its life while paused');
  await page.evaluate(RESUME);
  await page.waitForTimeout(200);
  assert.ok(await has(), 'the toast does not vanish at once on resume');
  await page.waitForTimeout(life - 300 + 400);
  assert.ok(!(await has()), 'the toast goes once its remaining time has passed');
}

/// Monopoly: a long press on the map makes the player walk there (the game's demo walk) and says 模拟走过去.
async function monopolyWalk(page) {
  await page.mouse.move(200, 600);
  await page.mouse.down();
  await page.waitForTimeout(800);
  await page.mouse.up();
  await page.waitForTimeout(50);
}

(async () => {
  const browser = await chromium.launch({ args: ['--autoplay-policy=no-user-gesture-required'] });
  const server = await h.serve();
  try {
    for (const id of Object.keys(h.PAGES)) {
      await check(`${id}: the pause script adds no page error`, async () => {
        const plain = await h.open(browser, server, id, { withKeep: false });
        await plain.page.waitForTimeout(2000);
        const base = new Set(plain.errors);
        await plain.context.close();
        const kept = await h.open(browser, server, id);
        await kept.page.waitForTimeout(2000);
        const installed = await kept.page.evaluate(() => !!window.__cheinKeep && document.documentElement.classList.contains('embedded'));
        const extra = kept.errors.filter(e => !base.has(e));
        await kept.context.close();
        assert.ok(installed, 'script installed in the embedded layout');
        assert.deepStrictEqual(extra, []);
      });
      await check(`${id}: holds still while paused and runs again after resume`, async () => {
        const { context, page } = await h.open(browser, server, id);
        try { await holdsStill(page); } finally { await context.close(); }
      });
    }

    await check('city-fog: the 走过的街 count-up stops mid-way and continues from that number', async () => {
      const { context, page } = await h.open(browser, server, 'city-fog');
      try {
        // Pause from inside the page the moment the home number is part-way (MutationObserver on #homePct). Mist
        // renders its home twice right after load, and the second render starts the count again from 0, so wait
        // until the number has passed 0.5 (the second count) before pausing.
        const mid = await page.evaluate(() => new Promise((resolve, reject) => {
          const final = Number(window.__mist.cityPct().toFixed(1));
          const seen = [];
          const watch = () => {
            const el = document.querySelector('#homePct');
            if (!el) return setTimeout(watch, 5);
            const o = new MutationObserver(() => {
              if (!el.isConnected) { o.disconnect(); return watch(); }
              const v = Number(el.textContent);
              seen.push(v);
              if (v >= 0.5 && v < final * 0.75) { o.disconnect(); window.__cheinKeep.pause(); resolve({ v, final }); }
            });
            o.observe(el, { childList: true, characterData: true, subtree: true });
          };
          watch();
          setTimeout(() => reject(new Error('count-up not seen: ' + seen.join(','))), 5000);
        }));
        const text = () => page.evaluate(() => Number(document.querySelector('#homePct').textContent));
        await page.waitForTimeout(3000);
        assert.strictEqual(await text(), mid.v, 'the number did not move while paused');
        // Record every value the game writes after resume.
        await page.evaluate(() => { const el = document.querySelector('#homePct'); window.__after = [];
          new MutationObserver(() => window.__after.push(Number(el.textContent))).observe(el, { childList: true, characterData: true, subtree: true }); });
        await page.evaluate(RESUME);
        await page.waitForTimeout(1800);
        const after = await page.evaluate(() => window.__after);
        assert.ok(after.length >= 2, 'the count-up went on after resume: ' + after.join(','));
        assert.ok(after[0] < mid.final, `the first number after resume (${after[0]}) continues from ${mid.v}; it did not jump to ${mid.final}`);
        assert.ok(after[0] >= mid.v, 'it never goes back: ' + mid.v + ' then ' + after.join(','));
        assert.strictEqual(after[after.length - 1], mid.final, 'and it ends on the final number');
      } finally { await context.close(); }
    });

    await check('monopoly: the demo walk and its toast stop while paused and go on after', async () => {
      const { context, page } = await h.open(browser, server, 'monopoly');
      try {
        await page.waitForTimeout(1500);
        await toastTimerHeld(page, '模拟走过去', 2000, () => monopolyWalk(page));
      } finally { await context.close(); }
    });

    await check('monopoly: the map does not move while paused and moves again after resume', async () => {
      const { context, page } = await h.open(browser, server, 'monopoly');
      try {
        await page.waitForTimeout(1500);
        await monopolyWalk(page);
        await page.waitForTimeout(300);
        await page.evaluate(PAUSE);
        await page.waitForTimeout(100);
        const a = await page.screenshot();
        await page.waitForTimeout(2000);
        const b = await page.screenshot();
        assert.ok(a.equals(b), 'the screen is the same after 2 s paused');
        await page.evaluate(RESUME);
        await page.waitForTimeout(1500);
        const c = await page.screenshot();
        assert.ok(!b.equals(c), 'the walk goes on after resume');
      } finally { await context.close(); }
    });

    await check('orienteering: the game toast keeps its remaining 2.2 s across a pause', async () => {
      const { context, page } = await h.open(browser, server, 'orienteering');
      try { await page.waitForTimeout(800); await toastTimerHeld(page, 'chein-keep-probe', 2200, () => page.evaluate(() => toast('chein-keep-probe'))); } finally { await context.close(); }
    });

    await check('orienteering: music and Web Audio stop while paused and go on from the same point; sound settings untouched', async () => {
      const { context, page } = await h.open(browser, server, 'orienteering');
      try {
        await page.waitForTimeout(1200);
        // Pick the first route the way a player does (选择), then start that route's music with the game's own
        // bgmStart() (the game calls it when a chapter opens).
        await page.getByText('选择', { exact: true }).first().click();
        await page.waitForFunction(() => !!S, null, { timeout: 5000 });
        await page.evaluate(() => bgmStart());
        await page.waitForFunction(() => BGM.a && !BGM.a.paused && BGM.a.currentTime > 0.3, null, { timeout: 15000 });
        await page.evaluate(() => sndCtx());
        await page.waitForFunction(() => AC && AC.state === 'running', null, { timeout: 5000 });
        const settings = () => page.evaluate(() => JSON.stringify({ music: SND.music, muted: SND.muted, vol: BGM.vol, store: Object.keys(localStorage).sort().map(k => k + '=' + localStorage.getItem(k)) }));
        const before = await settings();
        await page.evaluate(PAUSE);
        const p = await page.evaluate(() => ({ paused: BGM.a.paused, t: BGM.a.currentTime, ac: AC.state, act: AC.currentTime }));
        await page.waitForTimeout(150);
        const p2 = await page.evaluate(() => ({ ac: AC.state, act: AC.currentTime }));
        assert.strictEqual(p.paused, true, 'music paused');
        assert.strictEqual(p2.ac, 'suspended', 'Web Audio suspended');
        await page.waitForTimeout(2500);
        const q = await page.evaluate(() => ({ paused: BGM.a.paused, t: BGM.a.currentTime, act: AC.currentTime }));
        assert.strictEqual(q.paused, true);
        assert.ok(Math.abs(q.t - p.t) < 0.05, 'music did not advance while paused');
        assert.ok(Math.abs(q.act - p2.act) < 0.05, 'Web Audio clock did not advance while paused');
        await page.evaluate(RESUME);
        await page.waitForFunction(() => !BGM.a.paused && AC.state === 'running', null, { timeout: 5000 });
        const r = await page.evaluate(() => BGM.a.currentTime);
        assert.ok(r >= q.t && r - q.t < 1, `music goes on from ${q.t.toFixed(2)} s (now ${r.toFixed(2)} s)`);
        assert.strictEqual(await settings(), before, 'the game\'s own sound settings and storage are unchanged');
      } finally { await context.close(); }
    });
  } finally {
    await browser.close();
    server.close();
  }
  const failed = results.filter(r => r[0] !== 'ok').length;
  console.log(`\n${results.length - failed} passed, ${failed} failed`);
  process.exit(failed ? 1 : 0);
})();
