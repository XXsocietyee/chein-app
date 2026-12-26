// The frame around the owner's unchanged games: the sample phone's bars stay hidden when the phone is turned
// (L19GameBars), and a phone call (L19GameKeeper: pause when the app is inactive) stops the page's clock, also when
// pause or resume is called twice. Run: node Tests/GamesKeep/test_app_state.js
'use strict';
const assert = require('assert');
const fs = require('fs');
const path = require('path');
const { chromium } = require('playwright');
const H = require('./harness.js');

const src = fs.readFileSync(path.join(H.ROOT, 'CheinUI/Sources/L19Games/L19GameBars.swift'), 'utf8');
const names = src.match(/static let hidden = "([^"]+)"/)[1];
const shim = src.match(/static let shim = """\n([\s\S]*?)\n {4}"""/)[1].replace(/\\\n\s*/g, '').replace('\\(hidden)', names).trim();
const seen = names => [...document.querySelectorAll(names)].filter(e => getComputedStyle(e).visibility !== 'hidden').length;

async function bars(browser, server) {
  const { context, page, errors } = await H.open(browser, server, 'orienteering');
  await page.waitForSelector('.sb', { state: 'attached' });
  assert.strictEqual(await page.evaluate(seen, names), 0, 'upright: the game hides its bars itself');
  await page.setViewportSize({ width: 852, height: 393 });
  assert.ok(await page.evaluate(seen, names) > 0, 'sideways the game shows them: without that the app rule is not needed');
  await page.evaluate(shim);
  assert.strictEqual(await page.evaluate(seen, names), 0, 'sideways: hidden by the app');
  assert.ok(await page.evaluate(() => getComputedStyle(document.querySelector('.di')).visibility === 'visible'), 'the island stays');
  assert.deepStrictEqual(errors, []);
  await context.close();
}

async function call(browser, server, game) {
  const { context, page, errors } = await H.open(browser, server, game);
  await page.waitForTimeout(500);
  const spent = await page.evaluate(async () => {
    const k = window.__cheinKeep, wait = ms => new Promise(r => { const c = new MessageChannel(), end = Date.now() + ms;
      c.port1.onmessage = () => (Date.now() < end ? c.port2.postMessage(0) : r()); c.port2.postMessage(0); });
    k.pause(); k.pause();
    const at = performance.now(), ran = k.ran;
    await wait(700);
    const still = performance.now() - at, calls = k.ran - ran;
    k.resume(); k.resume();
    await wait(300);
    return { still, calls, after: performance.now() - at };
  });
  assert.strictEqual(spent.still, 0, game + ': the clock stands still');
  assert.strictEqual(spent.calls, 0, game + ': nothing runs');
  assert.ok(spent.after >= 250 && spent.after < 650, game + ': goes on from the same point, got ' + spent.after);
  assert.deepStrictEqual(errors, []);
  await context.close();
}

(async () => {
  const server = await H.serve();
  const browser = await chromium.launch();
  try {
    await bars(browser, server);
    for (const game of Object.keys(H.PAGES)) await call(browser, server, game);
    console.log('ok: bars, 3 games paused and continued');
  } finally { await browser.close(); server.close(); }
})().catch(e => { console.error(e); process.exit(1); });
