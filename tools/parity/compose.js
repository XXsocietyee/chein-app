// Compose reference | native side by side: node compose.js <refdir> <nativedir> <outdir> [id@state ...]
const { chromium } = require('playwright-core');
const fs = require('fs');
const path = require('path');
const [REF, NAT, OUT, ...ONLY] = process.argv.slice(2);
const EXE = process.env.HOME + '/Library/Caches/ms-playwright/chromium_headless_shell-1217/chrome-headless-shell-mac-arm64/chrome-headless-shell';
(async () => {
  fs.mkdirSync(OUT, { recursive: true });
  const browser = await chromium.launch({ executablePath: EXE });
  const page = await browser.newPage({ viewport: { width: 828, height: 900 }, deviceScaleFactor: 1 });
  const shots = fs.readdirSync(NAT).filter((f) => f.endsWith('.png')).map((f) => f.slice(0, -4)).filter((k) => !ONLY.length || ONLY.includes(k));
  for (const key of shots) {
    const id = key.split('@')[0];
    const ref = path.join(REF, id + '.png');
    const nat = path.join(NAT, key + '.png');
    const img = (p) => fs.existsSync(p) ? `<img src="data:image/png;base64,${fs.readFileSync(p).toString('base64')}">` : '<div class="none">no reference</div>';
    await page.setContent(`<style>body{margin:0;background:#888;font:12px -apple-system}div.c{display:inline-block;width:402px;margin:4px;vertical-align:top}img{width:402px;height:874px;object-fit:fill;display:block}.none{width:402px;height:874px;background:#fff;display:flex;align-items:center;justify-content:center}p{margin:0 0 2px;color:#fff}</style>
<div class="c"><p>REFERENCE ${id}</p>${img(ref)}</div><div class="c"><p>NATIVE ${key}</p>${img(nat)}</div>`);
    await page.waitForTimeout(150);
    await page.screenshot({ path: path.join(OUT, key + '.png'), fullPage: true });
  }
  await browser.close();
  console.log('composed', shots.length);
})().catch((e) => { console.error(e); process.exit(1); });
