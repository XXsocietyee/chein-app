// Shared harness for the G3 pause tests: serves the owner's unchanged proto/games, loads a game the way the app's
// WKWebView does (same user scripts in the same order, `embedded` class, stubbed window.webkit.messageHandlers) at
// iPhone size 393 x 852, and gives the test the page.
'use strict';
const fs = require('fs');
const path = require('path');
const http = require('http');

const ROOT = path.resolve(__dirname, '..', '..');
const GAMES = path.join(ROOT, 'proto', 'games');
const THREE = path.join(ROOT, 'CheinUI', 'Sources', 'CheinAssets', 'assets', 'vendor', 'three', 'three.min.js');

function swift(file) { return fs.readFileSync(path.join(ROOT, 'CheinUI', 'Sources', 'L19Games', file), 'utf8'); }

/// The pause script exactly as L19GamePause.script holds it (a raw Swift string: only the 4-space indent is removed).
function keepScript() {
  const src = swift('L19GamePause.swift');
  const m = src.match(/static let script: String = #"""\n([\s\S]*?)\n {4}"""#/);
  if (!m) throw new Error('L19GamePause.script not found');
  return m[1].split('\n').map(l => l.replace(/^ {4}/, '')).join('\n');
}

/// A plain Swift multi-line string literal (`static let shim = """ ... """`) in `file`, the way Swift reads it:
/// indent removed, a trailing backslash joins the next line.
function swiftShim(file, after) {
  const src = swift(file);
  const at = src.indexOf(after);
  if (at < 0) throw new Error(after + ' not found in ' + file);
  const m = src.slice(at).match(/static let shim = """\n([\s\S]*?)\n {4}"""/);
  if (!m) throw new Error('shim not found in ' + file);
  const body = m[1].split('\n').map(l => l.replace(/^ {4}/, '')).join('\n');
  if (/\\[^\n]/.test(body.replace(/\\\n/g, ''))) throw new Error('unexpected escape in shim of ' + file);
  return body.replace(/\\\n/g, '');
}

/// The `embedded` class script as L19WebBox.configuration writes it.
function embeddedSource() {
  const m = swift('L19GameShell.swift').match(/source: "(document\.documentElement\.classList\.add\('embedded'\))"/);
  if (!m) throw new Error('embedded script not found in L19GameShell.swift');
  return m[1];
}

const STUB = `window.__posts = [];
window.webkit = { messageHandlers: {
  cheinHaptic: { postMessage: function (m) { window.__posts.push(['cheinHaptic', m]); } },
  cheinNav: { postMessage: function (m) { window.__posts.push(['cheinNav', m]); } }
} };`;

const EMBEDDED = embeddedSource();

/// The app's document-start scripts in L19WebBox.configuration order, then L19GameKeeper's pause script.
function appScripts(withKeep) {
  const list = [
    STUB,
    // WKUserScript .atDocumentStart runs once the document element exists (Apple: "after the creation of the
    // webpage's document element"); Chromium's init scripts run before it, so wait for it here.
    `(function () { var add = function () { ${EMBEDDED}; };
      if (document.documentElement) return add();
      var o = new MutationObserver(function () { if (document.documentElement) { o.disconnect(); add(); } });
      o.observe(document, { childList: true }); })();`,
    swiftShim('L19GameShell.swift', 'enum L19GameHaptic'),
    swiftShim('L19TurnNav.swift', 'static let channel = "cheinNav"'),
  ];
  if (withKeep) list.push(keepScript());
  return list;
}

function serve() {
  return new Promise(resolve => {
    const types = { '.html': 'text/html', '.js': 'text/javascript', '.png': 'image/png', '.jpg': 'image/jpeg', '.webp': 'image/webp',
      '.mp3': 'audio/mpeg', '.json': 'application/json', '.css': 'text/css', '.svg': 'image/svg+xml', '.glb': 'model/gltf-binary' };
    const server = http.createServer((req, res) => {
      const rel = decodeURIComponent(new URL(req.url, 'http://x').pathname);
      const file = path.join(GAMES, rel);
      if (!file.startsWith(GAMES + path.sep) || !fs.existsSync(file) || fs.statSync(file).isDirectory()) { res.writeHead(404); res.end(); return; }
      res.writeHead(200, { 'content-type': types[path.extname(file)] || 'application/octet-stream' });
      fs.createReadStream(file).pipe(res);
    });
    server.listen(0, '127.0.0.1', () => resolve(server));
  });
}

const PAGES = { monopoly: 'monopoly.html', 'city-fog': 'mist.html', orienteering: 'world/index.html' };

async function open(browser, server, pageID, { withKeep = true } = {}) {
  const context = await browser.newContext({ viewport: { width: 393, height: 852 }, deviceScaleFactor: 1, hasTouch: true, isMobile: true });
  // The app blocks every network load; world/index.html's three.js comes from the bundle (L19GameGuard).
  await context.route(/^https?:\/\/(?!127\.0\.0\.1)/, route => {
    if (/three(\.min)?\.js/.test(route.request().url())) return route.fulfill({ path: THREE, contentType: 'text/javascript' });
    return route.abort();
  });
  const page = await context.newPage();
  const errors = [];
  page.on('pageerror', e => errors.push(String(e && e.message || e)));
  for (const s of appScripts(withKeep)) await page.addInitScript({ content: s });
  await page.goto(`http://127.0.0.1:${server.address().port}/${PAGES[pageID]}`, { waitUntil: 'load' });
  return { context, page, errors };
}

module.exports = { ROOT, GAMES, keepScript, appScripts, serve, open, PAGES };
