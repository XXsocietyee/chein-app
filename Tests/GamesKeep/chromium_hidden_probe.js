// What keeps running in a HIDDEN page in Chromium? (G3: why hiding the game web view is not enough to pause it.)
//
// Playwright keeps its pages "visible" (focus emulation), so this drives a real Chromium over raw CDP instead: it
// opens a page with a rAF loop, a 100 ms setInterval, a chained 100 ms setTimeout and a running AudioContext, hides
// it by opening another tab in front, and prints the counters. Needs a display:
//
//   xvfb-run -a node Tests/GamesKeep/chromium_hidden_probe.js
//
// Result on 2026-12-22 (Chromium 1243 from Playwright, Xvfb), 4 s hidden:
//   visible 2 s  raf 123  interval 20  timeout 21  audio running 2.0 s
//   hidden  4 s  raf 124  interval 24  timeout 25  audio running 6.1 s   (rAF stopped; timers ~1/s; audio went on)
// performance.now() kept running throughout. WKWebView is not Chromium: this shows what a page can NOT rely on.
'use strict';
const { spawn } = require('child_process');
const os = require('os');
const path = require('path');
const fs = require('fs');
const { chromium } = require('playwright');

const sleep = ms => new Promise(r => setTimeout(r, ms));
const PORT = 9334;

(async () => {
  const profile = fs.mkdtempSync(path.join(os.tmpdir(), 'chein-probe-'));
  const proc = spawn(chromium.executablePath(), [`--remote-debugging-port=${PORT}`, '--no-first-run', '--no-default-browser-check',
    `--user-data-dir=${profile}`, '--autoplay-policy=no-user-gesture-required', '--no-sandbox', 'about:blank'], { stdio: 'ignore' });
  try {
    await sleep(2500);
    const list = await (await fetch(`http://127.0.0.1:${PORT}/json`)).json();
    const tab = list.find(t => t.type === 'page');
    const ws = new WebSocket(tab.webSocketDebuggerUrl);
    await new Promise(r => { ws.onopen = r; });
    let id = 0;
    const pending = {};
    ws.onmessage = m => { const d = JSON.parse(m.data); if (d.id && pending[d.id]) { pending[d.id](d); delete pending[d.id]; } };
    const send = (method, params = {}) => new Promise(r => { const i = ++id; pending[i] = r; ws.send(JSON.stringify({ id: i, method, params })); });
    const ev = async expr => (await send('Runtime.evaluate', { expression: expr, returnByValue: true })).result.result.value;
    await ev(`window.c = { raf: 0, int: 0, to: 0 };
      (function f() { c.raf++; requestAnimationFrame(f); })();
      setInterval(() => c.int++, 100);
      (function t() { c.to++; setTimeout(t, 100); })();
      window.ac = new AudioContext(); const o = ac.createOscillator(); const g = ac.createGain(); g.gain.value = 0;
      o.connect(g).connect(ac.destination); o.start(); 1`);
    const snap = () => ev(`JSON.stringify({ raf: c.raf, interval: c.int, timeout: c.to, visibility: document.visibilityState,
      audio: ac.state, audioTime: +ac.currentTime.toFixed(1), now: Math.round(performance.now()) })`);
    await sleep(2000);
    console.log('visible 2 s', await snap());
    await fetch(`http://127.0.0.1:${PORT}/json/new?about:blank`, { method: 'PUT' });
    await sleep(4000);
    console.log('hidden 4 s ', await snap());
    await fetch(`http://127.0.0.1:${PORT}/json/activate/${tab.id}`);
    await sleep(1000);
    console.log('visible 1 s', await snap());
    ws.close();
  } finally {
    proc.kill();
  }
})();
