// Render every prototype page (normal state) at 402x874@2x.
const { chromium } = require('playwright-core');
const fs = require('fs');
const path = require('path');
const OUT = process.argv[2];
const ONLY = process.argv[3] ? process.argv[3].split(',') : null;
const EXE = process.env.HOME + '/Library/Caches/ms-playwright/chromium_headless_shell-1217/chrome-headless-shell-mac-arm64/chrome-headless-shell';
(async () => {
  fs.mkdirSync(OUT, { recursive: true });
  const browser = await chromium.launch({ executablePath: EXE });
  const ctx = await browser.newContext({ viewport: { width: 402, height: 874 }, deviceScaleFactor: 2, isMobile: true, hasTouch: true });
  const page = await ctx.newPage();
  await page.goto('http://127.0.0.1:8870/index.html', { waitUntil: 'load' });
  await page.waitForTimeout(1500);
  const pages = await page.evaluate(() => window.Proto.order.map((id) => ({ id, title: (window.Proto.pages[id].title || ''), states: window.Proto.pages[id].states.map((s) => s.id || s.key || s.name || s) })));
  fs.writeFileSync(path.join(OUT, 'index.json'), JSON.stringify(pages, null, 1));
  for (const p of pages) {
    if (ONLY && !ONLY.includes(p.id)) continue;
    await page.goto('http://127.0.0.1:8870/index.html#/' + p.id, { waitUntil: 'load' });
    await page.waitForTimeout(1200);
    await page.screenshot({ path: path.join(OUT, p.id + '.png') });
  }
  await browser.close();
  console.log('pages', pages.length);
})().catch((e) => { console.error(e); process.exit(1); });
