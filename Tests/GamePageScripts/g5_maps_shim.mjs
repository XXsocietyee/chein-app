// G5 page-script check: the app's `wx.openLocation` shim (CheinUI/Sources/L19Games/L19GameMaps.swift, `shim`) on the
// owner's unchanged world game (proto/games/world/index.html).
//
// Run:  node Tests/GamePageScripts/g5_maps_shim.mjs
// Needs Node 18+ and Playwright with Chromium (`require('playwright')`). It serves proto/games read-only on a local
// port, opens the game at phone size (393 x 852) inside an iframe (the game adds its own `embedded` class there), stubs
// `window.webkit.messageHandlers` and injects the Swift shim at document start, as WKUserScript does.
//
// How the map button is reached:
// - Real taps: the Christmas hunt's city (上海 / 香港), its first route card, 选择这条路线, 出发, 开始阅读, and finally the
//   real 导航去这里 button.
// - By calling the game's own functions: `xmasCities()` opens the city list (the bundled build sets PLATFORM = 'app',
//   which hides the hunt's home ticket, so no tap reaches it), and `showRoute()` opens the leg map between chapters
//   (reaching it by play means walking a whole chapter).
// Exit code 0 when every check passes, 1 otherwise.
import { createServer } from 'node:http';
import { readFile } from 'node:fs/promises';
import { readFileSync } from 'node:fs';
import { createRequire } from 'node:module';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const require = createRequire(import.meta.url);
const { chromium } = require('playwright');
const ROOT = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '..', '..');
const GAMES = path.join(ROOT, 'proto', 'games');

/** The shim exactly as Swift builds it: the `static let shim = """…"""` literal, line continuations joined. */
export function swiftShim() {
  const source = readFileSync(path.join(ROOT, 'CheinUI/Sources/L19Games/L19GameMaps.swift'), 'utf8');
  const limit = Number(/static let nameLimit = (\d+)/.exec(source)[1]);
  const body = /static let shim = """\n([\s\S]*?)\n\s*"""/.exec(source)[1];
  const lines = body.split('\n').map(line => line.replace(/^ {4}/, ''));
  let js = '';
  for (const line of lines) js += line.endsWith('\\') ? line.slice(0, -1) : line + '\n';
  js = js.replace(/\\\(nameLimit\)/g, String(limit));
  if (/\\[^\\]/.test(js.replace(/\\\\/g, ''))) throw new Error('unhandled Swift escape in the shim');
  return { js: js.trim(), limit };
}

const TYPES = { '.html': 'text/html; charset=utf-8', '.js': 'text/javascript', '.json': 'application/json', '.png': 'image/png',
  '.jpg': 'image/jpeg', '.webp': 'image/webp', '.mp3': 'audio/mpeg', '.woff2': 'font/woff2', '.svg': 'image/svg+xml' };

function serve() {
  const server = createServer(async (req, res) => {
    const rel = decodeURIComponent(new URL(req.url, 'http://x').pathname);
    const file = path.join(GAMES, rel);
    if (!file.startsWith(GAMES + path.sep)) { res.writeHead(403).end(); return; }
    try {
      const data = await readFile(file);
      res.writeHead(200, { 'content-type': TYPES[path.extname(file)] || 'application/octet-stream' }).end(data);
    } catch { res.writeHead(404).end(); }
  });
  return new Promise(resolve => server.listen(0, '127.0.0.1', () => resolve(server)));
}

/** Stub handlers + the shim, in the game frame only (WKUserScript forMainFrameOnly: the game is the app's main frame). */
function initScript({ shim, withMaps, presetWx }) {
  return `(() => {
    if (!/\\/world\\/index\\.html$/.test(location.pathname)) return;
    window.__maps = []; window.__haptic = [];
    const handlers = { cheinHaptic: { postMessage(m) { window.__haptic.push(m); } } };
    ${withMaps ? "handlers.cheinMaps = { postMessage(m) { window.__maps.push(JSON.parse(JSON.stringify(m))); } };" : ''}
    window.webkit = { messageHandlers: handlers };
    // Stands in for the app's vibrate shim (L19GameHaptic.shim): the game's vibrate() lands in __haptic.
    try { Object.defineProperty(Navigator.prototype, 'vibrate', { configurable: true, writable: true,
      value(p) { window.__haptic.push(p); return true; } }); } catch (e) {}
    ${presetWx ? "window.wx = { mine: true };" : ''}
    ${shim}
  })();`;
}

const failures = [];
function check(ok, what) {
  console.log(`${ok ? 'ok  ' : 'FAIL'} ${what}`);
  if (!ok) failures.push(what);
}

async function openGame(browser, port, options) {
  const page = await browser.newPage({ viewport: { width: 393, height: 852 } });
  const errors = [];
  page.on('pageerror', e => errors.push(String(e)));
  // The three.js CDN is not needed for these screens; keep the run offline and deterministic.
  await page.route(/^https?:\/\/(?!127\.0\.0\.1)/, route => route.abort());
  await page.addInitScript(initScript(options));
  await page.setContent(`<html><body style="margin:0;background:#000"><iframe src="http://127.0.0.1:${port}/world/index.html"
    style="border:0;width:393px;height:852px"></iframe></body></html>`);
  let frame = null;
  for (let i = 0; i < 100 && !frame; i++) {
    frame = page.frames().find(f => /\/world\/index\.html$/.test(f.url()));
    if (!frame) await page.waitForTimeout(100);
  }
  await frame.waitForFunction(() => typeof xmasCities === 'function' && typeof showRoute === 'function', null, { timeout: 30000 });
  return { page, frame, errors };
}

async function tap(frame, text) {
  await frame.locator('button', { hasText: text }).filter({ visible: true }).first().click({ timeout: 10000 });
  await frame.page().waitForTimeout(1200);
}

/** Real taps from the city list to the first chapter, then the game's own showRoute() for the leg map. */
async function toLegMap(frame, city) {
  await frame.evaluate(() => xmasCities());
  await frame.page().waitForTimeout(800);
  await tap(frame, city);
  // The first route card (button.xr) of the city.
  await frame.locator('button.xr').filter({ visible: true }).first().click({ timeout: 10000 });
  await frame.page().waitForTimeout(1200);
  await tap(frame, '选择这条路线');
  await frame.locator('button', { hasText: '出发' }).filter({ visible: true }).first().waitFor({ timeout: 10000 });
  await tap(frame, '出发');
  await frame.locator('button', { hasText: '开始阅读' }).filter({ visible: true }).first().waitFor({ timeout: 10000 });
  await tap(frame, '开始阅读');
  check(await frame.evaluate(() => !!(S && S.g && S.g.xmas)), `${city}: the hunt is running after real taps`);
  await frame.evaluate(() => showRoute());
  await frame.page().waitForTimeout(800);
  return frame.locator('button', { hasText: '导航去这里' }).filter({ visible: true }).first();
}

async function main() {
  const { js: shim, limit } = swiftShim();
  const server = await serve();
  const port = server.address().port;
  const browser = await chromium.launch();
  try {
    // 1. The app's case, Shanghai (mainland): the page converts to GCJ-02, the shim posts exactly that.
    {
      const { page, frame, errors } = await openGame(browser, port, { shim, withMaps: true });
      check(await frame.evaluate(() => typeof wx === 'object' && Object.keys(wx).join(',') === 'openLocation'),
        'wx exists with openLocation and nothing else');
      check(await frame.evaluate(() => Object.keys(window).includes('wx') === false), 'wx is not enumerable on window');
      const button = await toLegMap(frame, '上海');
      const expected = await frame.evaluate(() => { const st = S.next(), t = st.n.tree || {}, n = st.n;
        const lng = t.lng != null ? t.lng : n.lng, lat = t.lat != null ? t.lat : n.lat; const [gl, ga] = wgsToGcj(lng, lat);
        return { wgs: [lat, lng], gcj: [ga, gl], name: n.name }; });
      await button.click();
      await page.waitForTimeout(600);
      const sent = await frame.evaluate(() => window.__maps);
      check(sent.length === 1, `one cheinMaps message for one tap (got ${sent.length})`);
      const m = sent[0] || {};
      check(JSON.stringify(Object.keys(m).sort()) === '["latitude","longitude","name"]', 'message carries latitude, longitude, name only (no address, no scale)');
      check(Math.abs(m.latitude - expected.gcj[0]) < 1e-9 && Math.abs(m.longitude - expected.gcj[1]) < 1e-9,
        `Shanghai: GCJ-02 as the page converted it (${m.latitude}, ${m.longitude})`);
      check(Math.abs(m.latitude - expected.wgs[0]) > 1e-5, 'Shanghai: differs from the WGS-84 source, so the conversion ran');
      check(typeof m.name === 'string' && m.name.length > 0 && m.name.length <= limit && m.name === String(expected.name).slice(0, limit),
        `name is the stop's name, at most ${limit} characters ("${m.name}")`);
      const text = await frame.evaluate(() => document.body.innerText);
      check(!text.includes('将打开地图 App'), 'the demo notice is not shown when the app takes over');
      check((await frame.evaluate(() => window.__haptic.length)) >= 1, "the game's own vibrate(10) still fires");
      // The game keeps working: the same sheet's own 开始 button still opens the chapter gate.
      check(await frame.evaluate(() => !document.querySelector('.gate')), 'no chapter gate before 开始');
      await frame.locator('button.xcity__go').filter({ visible: true }).first().click();
      await page.waitForTimeout(1500);
      check(await frame.evaluate(() => !!document.querySelector('.gate')), "the leg sheet's own 开始 button still opens the chapter gate");
      check(errors.length === 0, `no page errors (${errors.join(' | ')})`);
      await page.close();
    }
    // 2. Hong Kong stays WGS-84: the shim passes the page's coordinate through unchanged.
    {
      const { page, frame, errors } = await openGame(browser, port, { shim, withMaps: true });
      const button = await toLegMap(frame, '香港');
      const raw = await frame.evaluate(() => { const st = S.next(), t = st.n.tree || {}, n = st.n;
        return [t.lat != null ? t.lat : n.lat, t.lng != null ? t.lng : n.lng]; });
      await button.click();
      await page.waitForTimeout(600);
      const m = (await frame.evaluate(() => window.__maps))[0] || {};
      check(m.latitude === raw[0] && m.longitude === raw[1], `Hong Kong: WGS-84 unchanged (${m.latitude}, ${m.longitude})`);
      check(errors.length === 0, `no page errors (${errors.join(' | ')})`);
      await page.close();
    }
    // 3. Fail safe: without the cheinMaps handler the shim adds nothing and the game shows its own notice.
    {
      const { page, frame, errors } = await openGame(browser, port, { shim, withMaps: false });
      check(await frame.evaluate(() => typeof wx === 'undefined'), 'no handler: wx stays undefined');
      const button = await toLegMap(frame, '上海');
      await button.click();
      await page.waitForTimeout(600);
      check((await frame.evaluate(() => document.body.innerText)).includes('将打开地图 App'), 'no handler: the game shows its demo notice as today');
      check(errors.length === 0, `no page errors (${errors.join(' | ')})`);
      await page.close();
    }
    // 4. A page that already has `wx` keeps its own.
    {
      const { page, frame, errors } = await openGame(browser, port, { shim, withMaps: true, presetWx: true });
      check(await frame.evaluate(() => wx.mine === true && !('openLocation' in wx)), 'an existing wx is left alone');
      check(errors.length === 0, `no page errors (${errors.join(' | ')})`);
      await page.close();
    }
  } finally {
    await browser.close();
    server.close();
  }
  if (failures.length) {
    console.log(`\n${failures.length} check(s) failed`);
    process.exit(1);
  }
  console.log('\nall checks passed');
}

main().catch(e => { console.error(e); process.exit(1); });
