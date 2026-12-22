// All the app's page scripts together, on the owner's REAL, unchanged games (proto/games).
//
// Each script was tested alone before (Tests/GamesKeep, Tests/GamePictureWeb, Tests/GamePageScripts). The app loads
// them into one web view, so this test loads them the same way: the texts are read from the Swift sources, in the
// order L19WebBox and L19GameKeeper add them, at the same injection time, into the game page as the main frame at
// 393 x 852. window.webkit.messageHandlers is a stub that records every message on every channel; the test plays the
// app (it answers __cheinPicture.done(id), and calls __cheinKeep.pause() / resume() as L19GameKeeper does).
//
// The order (CheinUI/Sources/L19Games/L19GameShell.swift, L19WebBox.makeUIView and configuration):
//   document start: embedded class, vibrate shim (cheinHaptic), nav bridge (cheinNav), wx.openLocation shim
//   (cheinMaps, orienteering only, L19GameMapsRelay.attach), pause script (L19GameKeeper.adopt)
//   document end:   picture script (cheinPicture, L19GamePictureRelay.attach), then the G7 finish watcher
//                   (cheinGameEnd, Mist and Orienteering only, L19GameCounter.attach)
// The first check reads the Swift sources and fails if that order or an injection time changes.
// Not the same as WKWebView: three.js is served for the page's own <script src> instead of being injected as a user
// script, and "document end" is DOMContentLoaded of the page.
//
//   node Tests/GamesTogether/test_games_together.js      (needs Playwright + Chromium: require('playwright'))
'use strict';
const fs = require('fs');
const path = require('path');
const assert = require('assert');
const { chromium } = require('playwright');
const h = require('../GamesKeep/harness');

const SOURCES = path.join(h.ROOT, 'CheinUI', 'Sources', 'L19Games');
const swift = file => fs.readFileSync(path.join(SOURCES, file), 'utf8');
const PAUSE = 'window.__cheinKeep.pause()';
const RESUME = 'window.__cheinKeep.resume()';

/// A plain Swift multi-line literal `static let <name> = """ ... """` after `after` in `file`, as Swift reads it:
/// 4-space indent removed, a trailing backslash joins the next line, `\(key)` replaced from `values`.
function swiftString(file, after, name, values = {}) {
  const src = swift(file);
  const at = src.indexOf(after);
  if (at < 0) throw new Error(after + ' not found in ' + file);
  const m = src.slice(at).match(new RegExp('static let ' + name + ' = """\\n([\\s\\S]*?)\\n {4}"""'));
  if (!m) throw new Error(name + ' not found in ' + file);
  let body = m[1].split('\n').map(l => l.replace(/^ {4}/, '')).join('\n').replace(/\\\n/g, '');
  body = body.replace(/\\\((\w+)\)/g, (_, key) => {
    if (!(key in values)) throw new Error('unknown interpolation ' + key + ' in ' + file);
    return String(values[key]);
  });
  if (/\\[^\\]/.test(body.replace(/\\\\/g, ''))) throw new Error('unexpected escape in ' + name + ' of ' + file);
  return body;
}

/// A raw Swift literal `static let <name> = #""" ... """#` (only the 4-space indent is removed).
function rawSwiftString(file, name) {
  const m = swift(file).match(new RegExp('static let ' + name + '(?:: String)? = #"""\\n([\\s\\S]*?)\\n {4}"""#'));
  if (!m) throw new Error(name + ' not found in ' + file);
  return m[1].split('\n').map(l => l.replace(/^ {4}/, '')).join('\n');
}

const EMBEDDED = (() => {
  const m = swift('L19GameShell.swift').match(/source: "(document\.documentElement\.classList\.add\('embedded'\))"/);
  if (!m) throw new Error('embedded script not found');
  return m[1];
})();
const HAPTIC = swiftString('L19GameShell.swift', 'enum L19GameHaptic', 'shim');
const NAV = swiftString('L19TurnNav.swift', 'static let channel = "cheinNav"', 'shim');
const MAPS = swiftString('L19GameMaps.swift', 'public enum L19GameMaps', 'shim',
  { nameLimit: Number(/static let nameLimit = (\d+)/.exec(swift('L19GameMaps.swift'))[1]) });
const KEEP = h.keepScript();
const PICTURE = rawSwiftString('L19GamePicture.swift', 'page');
const FINISH = rawSwiftString('L19GameCount.swift', 'page');

/// What the app adds for one page id (L19GamePicture.game, L19GameMaps.applies, L19GameKeep.pages, L19GameCount.script).
const GAMES = {
  monopoly: { file: 'monopoly.html', picture: 'monopoly', maps: false, finish: null },
  'city-fog': { file: 'mist.html', picture: 'mist', maps: false, finish: 'mist' },
  orienteering: { file: 'world/index.html', picture: 'world', maps: true, finish: 'world' },
};

function scripts(pageID) {
  const g = GAMES[pageID];
  const channels = ['cheinHaptic', 'cheinNav', 'cheinPicture'].concat(g.maps ? ['cheinMaps'] : [], g.finish ? ['cheinGameEnd'] : []);
  const stub = `window.__posts = []; window.webkit = { messageHandlers: {} };
    ${JSON.stringify(channels)}.forEach(function (name) {
      window.webkit.messageHandlers[name] = { postMessage: function (m) {
        window.__posts.push([name, JSON.parse(JSON.stringify(m === undefined ? null : m))]); } };
    });`;
  // WKUserScript .atDocumentStart runs once the document element exists; Chromium's init scripts run before it.
  const embedded = `(function () { var add = function () { ${EMBEDDED}; };
    if (document.documentElement) return add();
    var o = new MutationObserver(function () { if (document.documentElement) { o.disconnect(); add(); } });
    o.observe(document, { childList: true }); })();`;
  const start = [stub, embedded, HAPTIC, NAV].concat(g.maps ? [MAPS] : []).concat([KEEP]);
  const end = [PICTURE + "('" + g.picture + "');"].concat(g.finish ? [FINISH + "('" + g.finish + "');"] : []);
  const atEnd = `document.addEventListener('DOMContentLoaded', function () {
    ${end.map(s => '(function () {\n' + s + '\n})();').join('\n')}
  });`;
  return start.concat([atEnd]);
}

const server = { s: null };
async function open(browser, pageID) {
  const context = await browser.newContext({ viewport: { width: 393, height: 852 }, deviceScaleFactor: 1, hasTouch: true, isMobile: true });
  const THREE = path.join(h.ROOT, 'CheinUI', 'Sources', 'CheinAssets', 'assets', 'vendor', 'three', 'three.min.js');
  await context.route(/^https?:\/\/(?!127\.0\.0\.1)/, route => {
    if (/three(\.min)?\.js/.test(route.request().url())) return route.fulfill({ path: THREE, contentType: 'text/javascript' });
    return route.abort();
  });
  const page = await context.newPage();
  const errors = [];
  page.on('pageerror', e => errors.push(String(e && e.message || e)));
  for (const s of scripts(pageID)) await page.addInitScript({ content: s });
  await page.goto(`http://127.0.0.1:${server.s.address().port}/${GAMES[pageID].file}`, { waitUntil: 'load' });
  await page.waitForTimeout(2500);
  return { context, page, errors };
}

const posts = (page, channel) => page.evaluate(c => window.__posts.filter(p => !c || p[0] === c).map(p => p[1]), channel || null);
const probe = page => page.evaluate(() => ({ ran: window.__cheinKeep.ran, posts: window.__posts.length, paused: window.__cheinKeep.paused }));
async function waitPosts(page, channel, count, ms = 3000) {
  for (let waited = 0; waited < ms; waited += 50) {
    const list = await posts(page, channel);
    if (list.length >= count) return list;
    await page.waitForTimeout(50);
  }
  return posts(page, channel);
}
const toasts = page => page.$$eval('.toast, .mtoast', ns => ns.map(n => n.textContent));

/// Records every click that reaches `selector`'s element, with whether the page was paused at that moment.
async function watchClicks(page, selector) {
  await page.evaluate(sel => {
    window.__clicks = [];
    const el = document.querySelector(sel);
    if (!el) throw new Error('no ' + sel);
    el.addEventListener('click', () => window.__clicks.push(window.__cheinKeep.paused));
  }, selector);
}

/// One pause long enough to see: nothing is posted on any channel and no timer or frame callback runs; then resume.
async function quietWhilePaused(page, ms = 1500) {
  await page.evaluate(PAUSE);
  const a = await probe(page);
  await page.waitForTimeout(ms);
  const b = await probe(page);
  assert.strictEqual(b.paused, true);
  assert.strictEqual(b.posts, a.posts, 'nothing posted while paused');
  assert.strictEqual(b.ran, a.ran, 'no game callback ran while paused');
  await page.evaluate(RESUME);
  await page.waitForTimeout(400);
  const c = await probe(page);
  assert.ok(c.ran > b.ran, 'the game runs again after resume');
}

/// One tap on the picture button posts exactly one picture message (and the app answers it).
async function onePicture(page, selector, expect, { text } = {}) {
  const before = (await posts(page, 'cheinPicture')).length;
  const button = text ? page.locator(selector, { hasText: text }).first() : page.locator(selector).first();
  await button.click();
  const list = await waitPosts(page, 'cheinPicture', before + 1);
  await page.waitForTimeout(400);
  const after = await posts(page, 'cheinPicture');
  assert.strictEqual(after.length, before + 1, `exactly one picture message (got ${after.length - before})`);
  const m = list[before];
  assert.strictEqual(m.v, 1);
  assert.strictEqual(m.button, expect.button);
  assert.strictEqual(m.kind, expect.kind);
  await page.evaluate(id => window.__cheinPicture.done(id), m.id);
  await page.waitForTimeout(300);
  return m;
}

/// The app is closed (paused) after the page posted its picture and before the app answered; the answer comes while
/// paused. Nothing may run or be posted until resume; then the card is back as it was and the game goes on.
async function pausedAnswer(page, selector, expect, hidden, { text } = {}) {
  const button = text ? page.locator(selector, { hasText: text }).first() : page.locator(selector).first();
  await button.evaluate(el => {
    window.__clicks = [];
    el.addEventListener('click', () => window.__clicks.push(window.__cheinKeep.paused));
  });
  const before = (await posts(page, 'cheinPicture')).length;
  await button.click();
  const list = await waitPosts(page, 'cheinPicture', before + 1);
  assert.strictEqual(list.length, before + 1, 'the tap posted its picture');
  const m = list[before];
  assert.strictEqual(m.button, expect.button);
  await page.evaluate(PAUSE);
  const a = await probe(page);
  await page.evaluate(id => window.__cheinPicture.done(id), m.id);
  await page.waitForTimeout(1500);
  const b = await probe(page);
  assert.strictEqual(b.posts, a.posts, 'nothing posted while paused, also after the answer');
  assert.strictEqual(b.ran, a.ran, 'no timer or frame callback ran while paused');
  assert.deepStrictEqual(await page.evaluate(() => window.__clicks), [], 'the game\'s own button step did not run while paused');
  await page.evaluate(RESUME);
  await page.waitForTimeout(500);
  assert.deepStrictEqual(await page.evaluate(() => window.__clicks), [false], 'the game\'s own button step ran once, after resume');
  for (const sel of hidden) {
    const vis = await page.$$eval(sel, ns => ns.map(n => getComputedStyle(n).visibility));
    assert.ok(vis.length && vis.every(v => v === 'visible'), `${sel} visible again`);
  }
  assert.deepStrictEqual((await toasts(page)).filter(t => t.indexOf(expect.demo) === 0), [], 'the demo message is not shown');
  const c = await probe(page);
  await page.waitForTimeout(400);
  assert.ok((await probe(page)).ran > c.ran, 'the game goes on after resume');
}

/// The app is closed between the tap and the page's post (the page waits two frames before it measures the card).
/// Nothing is posted while paused; after resume exactly one message comes, and the answer restores the card.
async function pausedBeforePost(page, selector, expect, hidden, { text } = {}) {
  const button = text ? page.locator(selector, { hasText: text }).first() : page.locator(selector).first();
  const before = (await posts(page, 'cheinPicture')).length;
  await button.evaluate(el => { el.click(); window.__cheinKeep.pause(); });
  await page.waitForTimeout(1500);
  assert.strictEqual((await posts(page, 'cheinPicture')).length, before, 'no picture message while paused');
  await page.evaluate(RESUME);
  const list = await waitPosts(page, 'cheinPicture', before + 1);
  await page.waitForTimeout(300);
  assert.strictEqual((await posts(page, 'cheinPicture')).length, before + 1, 'exactly one picture message after resume');
  const m = list[before];
  assert.strictEqual(m.button, expect.button);
  await page.evaluate(id => window.__cheinPicture.done(id), m.id);
  await page.waitForTimeout(400);
  for (const sel of hidden) {
    const vis = await page.$$eval(sel, ns => ns.map(n => getComputedStyle(n).visibility));
    assert.ok(vis.length && vis.every(v => v === 'visible'), `${sel} visible again`);
  }
  assert.deepStrictEqual((await toasts(page)).filter(t => t.indexOf(expect.demo) === 0), [], 'the demo message is not shown');
}

// ---- how each button is reached (the same ways as Tests/GamePictureWeb and Tests/GamePageScripts) ----

async function monopolyShop(page) {
  // The card is opened with the game's own review hook (tap-mine); 详情 and the shop button are real taps.
  await page.evaluate(() => document.querySelector('[data-p="tap-mine"]').click());
  await page.waitForTimeout(1500);
  await page.click('#ovl .gcard .pc-name');
  await page.waitForTimeout(900);
  await page.locator('#ovl .gcard [data-a="shop"]').click();
  await page.waitForTimeout(1200);
  await page.locator('#phone .grbtns [data-a="share"]').scrollIntoViewIfNeeded();
}
const MONOPOLY_SHARE = '#phone .grbtns [data-a="share"]';
const MONOPOLY = { button: 'monopoly.deed', kind: 'share', demo: '地契图已生成' };

async function mistResult(page) {
  // A walk started (出发) and ended (hold the centre button 3 s), all real taps.
  await page.locator('#phone [data-a="go"]').click();
  await page.waitForTimeout(2500);
  const c = await page.locator('#centre').boundingBox();
  await page.mouse.move(c.x + c.width / 2, c.y + c.height / 2);
  await page.mouse.down();
  await page.waitForTimeout(3500);
  await page.mouse.up();
  await page.waitForTimeout(2500);
}
const MIST_SHARE = '#phone .mset [data-a="share"]';
const MIST = { button: 'mist.walk', kind: 'share', demo: '分享图已生成' };

async function worldSouvenir(page) {
  // A theme chosen and started for real, then the game's own finale().
  await page.locator('button', { hasText: '选择' }).first().click();
  await page.waitForTimeout(1500);
  await page.locator('button', { hasText: '看路线，出发' }).click();
  await page.waitForTimeout(2500);
  await page.evaluate(() => finale());
  await page.waitForTimeout(3000);
}
const WORLD_SAVE = '.sc__acts button';
const WORLD = { button: 'world.souvenir', kind: 'save', demo: '（演示）已存到“照片”' };

async function worldXmasCard(page) {
  await page.evaluate(() => { const c = XM.trees.cities[0]; xmStart(c, c.routes[0]); });
  await page.waitForTimeout(2500);
  await page.locator('button', { hasText: '开始阅读' }).click();
  await page.waitForTimeout(2500);
  await page.evaluate(() => { xmCard(); });
  await page.waitForTimeout(3500);
}
const WORLD_SHARE = '.xcard .xcard__go--2';
const WORLD_XMAS = { button: 'world.xmas-share', kind: 'share', demo: '已生成分享卡片' };

async function worldLegMap(page) {
  // xmasCities() opens the hunt's city list (the app build hides its ticket); the rest are real taps, then the
  // game's own showRoute() for the leg map.
  const tap = async text => {
    await page.locator('button', { hasText: text }).filter({ visible: true }).first().click({ timeout: 10000 });
    await page.waitForTimeout(1200);
  };
  await page.evaluate(() => xmasCities());
  await page.waitForTimeout(800);
  await tap('上海');
  await page.locator('button.xr').filter({ visible: true }).first().click({ timeout: 10000 });
  await page.waitForTimeout(1200);
  await tap('选择这条路线');
  await tap('出发');
  await tap('开始阅读');
  await page.evaluate(() => showRoute());
  await page.waitForTimeout(800);
  return page.locator('button', { hasText: '导航去这里' }).filter({ visible: true }).first();
}

async function oneMapMessage(page, button) {
  const before = (await posts(page, 'cheinMaps')).length;
  await button.click();
  await page.waitForTimeout(600);
  const list = await posts(page, 'cheinMaps');
  assert.strictEqual(list.length, before + 1, `exactly one map message (got ${list.length - before})`);
  const m = list[before];
  assert.deepStrictEqual(Object.keys(m).sort(), ['latitude', 'longitude', 'name']);
  assert.ok(Number.isFinite(m.latitude) && Number.isFinite(m.longitude));
}

// ---- the checks ----

const results = [];
async function check(name, fn) {
  try { await fn(); results.push(['ok', name]); console.log('ok   ' + name); }
  catch (e) { results.push(['FAIL', name]); console.log('FAIL ' + name + '\n     ' + String(e && e.stack || e).split('\n').slice(0, 5).join('\n     ')); }
}

async function withGame(browser, pageID, body) {
  const g = await open(browser, pageID);
  try { await body(g.page, g); } finally { await g.context.close(); }
}

(async () => {
  await check('the order and injection times in the Swift sources are the ones this test uses', async () => {
    const shell = swift('L19GameShell.swift');
    const config = shell.slice(shell.indexOf('static func configuration(relay:'));
    const order = (text, marks) => marks.map(t => { const i = text.indexOf(t); assert.ok(i >= 0, t + ' not found'); return i; })
      .forEach((i, n, all) => { if (n) assert.ok(i > all[n - 1], marks[n] + ' comes after ' + marks[n - 1]); });
    order(config, ['addUserScript(embedded)', 'addUserScript(vibrate)', 'addUserScript(bridge)', 'relay.picture?.attach(to: configuration)',
      'relay.counter?.attach(to: configuration)']);
    for (const name of ['embedded', 'vibrate', 'bridge']) {
      assert.ok(new RegExp('let ' + name + ' = WKUserScript\\([\\s\\S]*?injectionTime: \\.atDocumentStart').test(config), name + ' at document start');
    }
    const make = shell.slice(shell.indexOf('func makeUIView(context: Context) -> WKWebView {'));
    order(make, ['L19WebBox.configuration(relay:', 'L19GameMapsRelay.attach(', 'L19GameKeeper.shared.adopt(', 'L19GameGuard.install(']);
    assert.ok(/addUserScript\(WKUserScript\(source: L19GameMaps\.shim, injectionTime: \.atDocumentStart/.test(swift('L19GameMaps.swift')), 'maps at document start');
    assert.ok(/WKUserScript\(source: script, injectionTime: \.atDocumentStart/.test(swift('L19GamePause.swift')), 'pause at document start');
    assert.ok(/source: source, injectionTime: \.atDocumentEnd/.test(swift('L19GamePicture.swift')), 'picture at document end');
    assert.ok(/source: source, injectionTime: \.atDocumentEnd/.test(swift('L19GameCount.swift')), 'finish watcher at document end');
    const count = swift('L19GameCount.swift');
    assert.ok(/case "mist": return page \+ "\('mist'\);"/.test(count) && /case "orienteering": return page \+ "\('world'\);"/.test(count)
      && /default: return nil/.test(count.slice(count.indexOf('static func script(game:'))), 'watcher for Mist and Orienteering only');
  });

  const browser = await chromium.launch({ args: ['--autoplay-policy=no-user-gesture-required'] });
  server.s = await h.serve();
  try {
    for (const id of Object.keys(GAMES)) {
      await check(`${id}: every script installs and the load adds no page error`, async () => {
        await withGame(browser, id, async (page, g) => {
          const on = await page.evaluate(() => ({ keep: !!window.__cheinKeep, picture: !!window.__cheinPicture,
            embedded: document.documentElement.classList.contains('embedded'), wx: typeof window.wx }));
          on.finish = await page.evaluate(() => window.__cheinGameEnd === true);
          assert.deepStrictEqual(on, { keep: true, picture: true, embedded: true, wx: GAMES[id].maps ? 'object' : 'undefined', finish: !!GAMES[id].finish });
          assert.deepStrictEqual(g.errors, []);
        });
      });
    }

    // ---- City Monopoly ----
    await check('monopoly: share posts one picture; pause and resume; share posts one again; the shop still closes', async () => {
      await withGame(browser, 'monopoly', async (page, g) => {
        await monopolyShop(page);
        await onePicture(page, MONOPOLY_SHARE, MONOPOLY);
        assert.deepStrictEqual(await toasts(page), [], 'demo message not shown');
        await quietWhilePaused(page);
        await onePicture(page, MONOPOLY_SHARE, MONOPOLY);
        await page.locator('#phone .psheet__x').first().click();
        await page.waitForTimeout(600);
        assert.strictEqual(await page.$$eval('.gscreen', n => n.length), 0, 'shop screen closed');
        assert.deepStrictEqual(g.errors, []);
      });
    });
    await check('monopoly: paused while the picture is taken (answer comes while paused)', async () => {
      await withGame(browser, 'monopoly', async (page, g) => {
        await monopolyShop(page);
        await pausedAnswer(page, MONOPOLY_SHARE, MONOPOLY, []);
        await onePicture(page, MONOPOLY_SHARE, MONOPOLY);
        assert.deepStrictEqual(g.errors, []);
      });
    });
    await check('monopoly: paused between the tap and the post', async () => {
      await withGame(browser, 'monopoly', async (page, g) => {
        await monopolyShop(page);
        await pausedBeforePost(page, MONOPOLY_SHARE, MONOPOLY, []);
        assert.deepStrictEqual(g.errors, []);
      });
    });

    // ---- City Mist ----
    await check('mist: share posts one picture; pause and resume; share posts one again; back to the passport', async () => {
      await withGame(browser, 'city-fog', async (page, g) => {
        await mistResult(page);
        await onePicture(page, MIST_SHARE, MIST);
        await quietWhilePaused(page);
        await onePicture(page, MIST_SHARE, MIST);
        assert.deepStrictEqual(await toasts(page), []);
        await page.locator('#phone .mset [data-a="home"]').click();
        await page.waitForTimeout(800);
        assert.strictEqual(await page.$$eval('.mset', n => n.length), 0, 'back to the passport');
        assert.deepStrictEqual(g.errors, []);
      });
    });
    await check('mist: paused while the picture is taken (answer comes while paused)', async () => {
      await withGame(browser, 'city-fog', async (page, g) => {
        await mistResult(page);
        await pausedAnswer(page, MIST_SHARE, MIST, ['.mset .ms-acts']);
        await onePicture(page, MIST_SHARE, MIST);
        assert.deepStrictEqual(g.errors, []);
      });
    });
    await check('mist: paused between the tap and the post', async () => {
      await withGame(browser, 'city-fog', async (page, g) => {
        await mistResult(page);
        await pausedBeforePost(page, MIST_SHARE, MIST, ['.mset .ms-acts']);
        assert.deepStrictEqual(g.errors, []);
      });
    });

    // ---- City Orienteering (the world game) ----
    await check('orienteering: save posts one picture; pause and resume; save posts one again; back home', async () => {
      await withGame(browser, 'orienteering', async (page, g) => {
        await worldSouvenir(page);
        await onePicture(page, WORLD_SAVE, WORLD, { text: '存到相册' });
        await quietWhilePaused(page);
        await onePicture(page, WORLD_SAVE, WORLD, { text: '存到相册' });
        assert.deepStrictEqual(await toasts(page), []);
        await page.locator('.sc__acts button', { hasText: '再走一条线' }).click();
        await page.waitForTimeout(1200);
        assert.strictEqual(await page.$$eval('.sc__card', n => n.length), 0, 'back home');
        assert.deepStrictEqual(g.errors, []);
      });
    });
    await check('orienteering: the Christmas card shares one picture before and after a pause', async () => {
      await withGame(browser, 'orienteering', async (page, g) => {
        await worldXmasCard(page);
        await onePicture(page, WORLD_SHARE, WORLD_XMAS);
        await quietWhilePaused(page);
        await onePicture(page, WORLD_SHARE, WORLD_XMAS);
        assert.deepStrictEqual(g.errors, []);
      });
    });
    await check('orienteering: paused while the picture is taken (answer comes while paused)', async () => {
      await withGame(browser, 'orienteering', async (page, g) => {
        await worldSouvenir(page);
        await pausedAnswer(page, WORLD_SAVE, WORLD, [], { text: '存到相册' });
        await onePicture(page, WORLD_SAVE, WORLD, { text: '存到相册' });
        assert.deepStrictEqual(g.errors, []);
      });
    });
    await check('orienteering: paused between the tap and the post', async () => {
      await withGame(browser, 'orienteering', async (page, g) => {
        await worldSouvenir(page);
        await pausedBeforePost(page, WORLD_SAVE, WORLD, [], { text: '存到相册' });
        assert.deepStrictEqual(g.errors, []);
      });
    });
    await check('orienteering: the map button posts one message before and after a pause', async () => {
      await withGame(browser, 'orienteering', async (page, g) => {
        const button = await worldLegMap(page);
        await oneMapMessage(page, button);
        // Wait past L19GameMaps.repeatInterval: the app would ignore a second tap sooner (the page still posts).
        await page.waitForTimeout(1600);
        await quietWhilePaused(page);
        await oneMapMessage(page, button);
        assert.ok(!(await page.evaluate(() => document.body.innerText)).includes('将打开地图 App'), 'no demo notice');
        assert.deepStrictEqual(g.errors, []);
      });
    });

    // ---- G7 finish watcher ----
    const ends = page => posts(page, 'cheinGameEnd');
    await check('monopoly: no finish watcher and no end message, also after a share', async () => {
      await withGame(browser, 'monopoly', async (page, g) => {
        await monopolyShop(page);
        await onePicture(page, MONOPOLY_SHARE, MONOPOLY);
        assert.strictEqual(await page.evaluate(() => typeof window.__cheinGameEnd), 'undefined');
        assert.deepStrictEqual(await ends(page), []);
        assert.deepStrictEqual(g.errors, []);
      });
    });
    await check('mist: the walk result posts exactly one end; a second walk posts a second one; nothing while paused', async () => {
      await withGame(browser, 'city-fog', async (page, g) => {
        assert.deepStrictEqual(await ends(page), [], 'nothing at load');
        await mistResult(page);
        assert.deepStrictEqual(await ends(page), ['end'], 'one fixed message for the walk result');
        await onePicture(page, MIST_SHARE, MIST);
        await quietWhilePaused(page);
        await page.locator('#phone .mset [data-a="home"]').click();
        await page.waitForTimeout(1200);
        assert.deepStrictEqual(await ends(page), ['end'], 'share, pause and back to the passport post no end');
        await mistResult(page);
        assert.deepStrictEqual(await ends(page), ['end', 'end'], 'the second walk is a second end');
        assert.deepStrictEqual(g.errors, []);
      });
    });
    await check('mist: a pause during a walk posts no end; the end of that walk after resume posts one', async () => {
      await withGame(browser, 'city-fog', async (page, g) => {
        await page.locator('#phone [data-a="go"]').click();
        await page.waitForTimeout(2500);
        // endWalk() is the game's own function (the hold on the centre button ends in it); paused, nothing runs.
        await page.evaluate(PAUSE);
        await page.waitForTimeout(800);
        assert.deepStrictEqual(await ends(page), []);
        await page.evaluate(RESUME);
        const c = await page.locator('#centre').boundingBox();
        await page.mouse.move(c.x + c.width / 2, c.y + c.height / 2);
        await page.mouse.down();
        await page.waitForTimeout(3500);
        await page.mouse.up();
        await page.waitForTimeout(2500);
        assert.deepStrictEqual(await ends(page), ['end']);
        assert.deepStrictEqual(g.errors, []);
      });
    });
    await check('orienteering: the finale posts exactly one end per run; the souvenir still saves; nothing while paused', async () => {
      await withGame(browser, 'orienteering', async (page, g) => {
        assert.deepStrictEqual(await ends(page), [], 'nothing at load or at the route start');
        await worldSouvenir(page);
        assert.deepStrictEqual(await ends(page), ['end'], 'one fixed message for the finale');
        assert.strictEqual(await page.$$eval('.sc__card', n => n.length), 1, 'the game still shows its souvenir card');
        await page.evaluate(() => finale());
        await page.waitForTimeout(1500);
        assert.deepStrictEqual(await ends(page), ['end'], 'the same run counts once');
        await quietWhilePaused(page);
        await onePicture(page, WORLD_SAVE, WORLD, { text: '存到相册' });
        assert.deepStrictEqual(await ends(page), ['end']);
        // 再走一条线 and a new route: a new run, a new end.
        await page.locator('.sc__acts button', { hasText: '再走一条线' }).first().click();
        await page.waitForTimeout(1500);
        await worldSouvenir(page);
        assert.deepStrictEqual(await ends(page), ['end', 'end'], 'the next run counts again');
        assert.deepStrictEqual(g.errors, []);
      });
    });
    await check('orienteering: the Christmas hunt\'s ending posts one end, once per run', async () => {
      await withGame(browser, 'orienteering', async (page, g) => {
        await page.evaluate(() => { const c = XM.trees.cities[0]; xmStart(c, c.routes[0]); });
        await page.waitForTimeout(2500);
        await page.locator('button', { hasText: '开始阅读' }).click();
        await page.waitForTimeout(2500);
        assert.deepStrictEqual(await ends(page), []);
        await page.evaluate(() => finale());
        await page.waitForTimeout(6000);
        assert.deepStrictEqual(await ends(page), ['end']);
        // The game's own Christmas ending ran (it sets S._xfin and then waits for the player on its baubles).
        assert.strictEqual(await page.evaluate(() => S && S._xfin === true), true, 'the game ran its Christmas ending');
        await page.evaluate(() => finale());
        await page.waitForTimeout(800);
        assert.deepStrictEqual(await ends(page), ['end'], 'the same run counts once');
        assert.deepStrictEqual(g.errors, []);
      });
    });
  } finally {
    await browser.close();
    server.s.close();
  }
  const failed = results.filter(r => r[0] !== 'ok').length;
  console.log(`\n${results.length - failed} passed, ${failed} failed`);
  process.exit(failed ? 1 : 0);
})();
