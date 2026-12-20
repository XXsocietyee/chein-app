const { chromium } = require('playwright');
const out = process.argv[2]; const ids = process.argv.slice(3);
(async () => {
  const b = await chromium.launch();
  for (const spec of ids) {
    const [id, st] = spec.split(':');
    const p = await b.newPage({ viewport: { width: 402, height: 874 }, deviceScaleFactor: 1 });
    await p.goto(`http://localhost:8765/index.html#/${id}${st ? '?state=' + st : ''}`);
    await p.waitForTimeout(1500);
    const name = id + (st ? '.' + st : '');
    await p.screenshot({ path: `${out}/${name}.png` });
    const h = await p.evaluate(() => { const els = [...document.querySelectorAll('#stack > *')]; const t = els[els.length - 1]; const sc = t && (t.querySelector('.screen-scroll, .scroll') || t); return sc ? [sc.scrollHeight, sc.clientHeight] : [0, 0]; });
    let k = 1;
    for (let y = 760; y < h[0] - 100 && k < 5; y += 760, k++) {
      await p.evaluate((y) => { const els = [...document.querySelectorAll('#stack > *')]; const t = els[els.length - 1]; [t, ...t.querySelectorAll('*')].forEach(e => { if (e.scrollHeight > e.clientHeight + 20 && getComputedStyle(e).overflowY !== 'visible') e.scrollTop = y; }); }, y);
      await p.waitForTimeout(300);
      await p.screenshot({ path: `${out}/${name}@${k}.png` });
    }
    console.log(name, h);
    await p.close();
  }
  await b.close();
})();
