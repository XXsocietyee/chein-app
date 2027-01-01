// 原型参考图。先起原型：python3 -m http.server 8811 --bind 127.0.0.1 --directory <proto/dice-run 检出>/proto/run/site
// 再跑：node shoot.js <输出目录> [主题…]。每张等到前后两帧几乎不动、且字已显完才存；等不到就报错，不存半截的。
const { chromium } = require('playwright');
const fs = require('fs'), path = require('path');
const out = process.argv[2] || '.', looks = process.argv.length > 3 ? process.argv.slice(3) : ['stardust', 'paper', 'survival', 'cyber'];
const URL0 = process.env.PROTO_URL || 'http://127.0.0.1:8811/index.html';
const go = `const go = s => { try { RP.set(0, LOOK, 'default'); } catch (_) {} try { RP.go(s, ''); } catch (_) {} };`; // 精简过的原型里面板会抛错，局面本身已切好
const run = `Object.assign(ST(), {hp: 4, sta: 4, luck: 3}); S.run = {start: {n: 12, ok: true, v: {hp: 3, sta: 6, luck: 3}}, mid: {n: 14, total: 20, ok: true}, side: 1};`;
const allDone = `S.stops.forEach(s => { s.done = true; s.result = s.i === 7 ? '结局 · 她自己来拿' : '已完成'; }); S.si = S.stops.length; S.ci = S.route.length - 1;`;
const ending = ok => `go('snd'); ${allDone} ${run} S.run.end = {n: ${ok ? 15 : 7}, total: ${ok ? 23 : 15}, ok: ${ok}}; S.ending = RUN.tail(S.g.chapters.find(x => x.end), ${ok}); S.inEnding = true;`;
const toEl = (sel, y) => `(() => { const rd = SCR.querySelector('.rd'), a = [...rd.querySelectorAll('${sel}')], e = a[a.length - 1], k = rd.getBoundingClientRect().height / rd.clientHeight; rd.dispatchEvent(new Event('wheel')); rd.scrollTop += (e.getBoundingClientRect().top - rd.getBoundingClientRect().top) / k - ${y}; })()`;
const hold = `SCR.querySelector('.rd').dispatchEvent(new Event('wheel'))`; // 碰一下，写完就不会自己往下带；然后等它写完
const STATES = [
  { id: '01-open', act: `go('snd')`, wait: 5000 },
  { id: '02-dice', act: `go('mid')`, wait: 5000, need: '.dz-dot' },
  { id: '01b-image', act: `go('snd')`, wait: 2500, then: toEl('.hero', 330), wait2: 5000, need: '.hero .lens--on' },
  { id: '03-side', act: `go('side')`, wait: 5000, need: '.nx[data-i="-1"]' },
  { id: '04-stop', act: `go('side')`, wait: 2500, then: toEl('.nx.ec[data-i="0"]', 330), wait2: 3000, need: '.nx.ec .ec-m' },
  { id: '05-said', act: `go('snd'); ${allDone} ${run} openChapter()`, wait: 2500, then: toEl('.nx.ec-said', 400), wait2: 5000, need: '.ec-said .ec-ink canvas' },
  { id: '06-won-line', act: `${ending(true)} openChapter()`, wait: 1500, then: hold, wait2: 18000, need: '.ec-solo canvas' },
  { id: '07-won-end', act: `${ending(true)} openChapter()`, wait: 3500, then: toEl('.ec-last .dz-die', 560), wait2: 5000, need: '.ec-last .dz-die' },
  { id: '08-lost-line', act: `${ending(false)} openChapter()`, wait: 1500, then: hold, wait2: 18000, need: '.ec-solo canvas' },
  { id: '09-lost-end', act: `${ending(false)} openChapter()`, wait: 3500, then: toEl('.ec-last .dz-die', 560), wait2: 5000, need: '.ec-last .dz-die' },
  { id: '10-card-front', act: `${ending(true)} finale()`, wait: 6000, need: '.sc__front .ec-w img' },
  { id: '11-card-back', act: `${ending(true)} finale()`, wait: 5000, then: `['pointerdown', 'pointerup'].forEach(n => document.querySelector('#ph .sc').dispatchEvent(new PointerEvent(n, {bubbles: true, pointerId: 1, clientX: 650, clientY: 400})))`, wait2: 5000, need: '.sc__back .ec-n, .sc__back .sc__note' },
];
const only = (process.env.ONLY || '').split(',').filter(Boolean);
(async () => {
  const b = await chromium.launch({ args: ['--use-gl=angle', '--use-angle=swiftshader', '--enable-unsafe-swiftshader', '--ignore-gpu-blocklist'] });
  let bad = 0; fs.mkdirSync(out, { recursive: true });
  await Promise.all(looks.map(async look => {
    const p = await b.newPage({ viewport: { width: 1300, height: 960 }, deviceScaleFactor: 2 });
    await p.goto(URL0); await p.waitForTimeout(2500);
    const diff = (a, c) => p.evaluate(async ([a, c]) => { const px = async s => { const i = new Image(); i.src = 'data:image/png;base64,' + s; await i.decode(); const k = document.createElement('canvas'); k.width = 98; k.height = 211; const g = k.getContext('2d'); g.drawImage(i, 0, 0, 98, 211); return g.getImageData(0, 0, 98, 211).data; }; const x = await px(a), y = await px(c); let n = 0; for (let i = 0; i < x.length; i += 4) if (Math.abs(x[i] - y[i]) + Math.abs(x[i + 1] - y[i + 1]) + Math.abs(x[i + 2] - y[i + 2]) > 60) n++; return n / (x.length / 4); }, [a, c]);
    const light = a => p.evaluate(async a => { const i = new Image(); i.src = 'data:image/png;base64,' + a; await i.decode(); const k = document.createElement('canvas'); k.width = 40; k.height = 86; const g = k.getContext('2d'); g.drawImage(i, 0, 0, 40, 86); const x = g.getImageData(0, 0, 40, 86).data; let n = 0; for (let j = 0; j < x.length; j += 4) n += x[j] + x[j + 1] + x[j + 2]; return n; }, a);
    for (const s of STATES) {
      if (only.length && !only.includes(s.id)) continue;
      const js = `(() => { const LOOK = '${look}'; ${go} ${s.act}; })()`;
      await p.evaluate(js); await p.waitForTimeout(s.wait);
      if (s.then) { await p.evaluate(s.then); await p.waitForTimeout(s.wait2); }
      const clip = await p.evaluate(() => { const r = document.querySelector('#ph').getBoundingClientRect(); return { x: r.x, y: r.y, width: r.width, height: r.height }; });
      // 连着两次几乎不动才算停稳。末世一直在下雨、会打闪：放宽到 4%，再从几张里挑最暗的（没在打闪的）那张
      const lim = look === 'survival' ? 0.04 : 0.01, grab = async () => (await p.screenshot({ clip })).toString('base64');
      let prev = await grab(), d = 1, calm = 0, kept = [];
      for (let n = 0; n < 24 && calm < 2 + (look === 'survival' ? 4 : 0); n++) { await p.waitForTimeout(450); const cur = await grab(); d = await diff(prev, cur); prev = cur; if (d < lim) { calm++; kept.push(cur); } else if (look !== 'survival') calm = 0; }
      const ok = calm >= 2; if (look === 'survival' && kept.length) { const l = []; for (const k of kept) l.push(await light(k)); prev = kept[l.indexOf(Math.min(...l))]; }
      const has = await p.evaluate(q => !q || !!document.querySelector('#ph ' + q), s.need), look1 = await p.evaluate(() => document.querySelector('#ph').dataset.look);
      if (!ok || !has || look1 !== look) { bad++; console.log(`没截成 ${look} ${s.id} 变动 ${d.toFixed(3)} 元素 ${has} 主题 ${look1}`); }
      fs.writeFileSync(path.join(out, `${s.id}-${look}.png`), Buffer.from(prev, 'base64')); console.log(look, s.id, clip.width, d.toFixed(4));
    }
  }));
  await b.close(); process.exit(bad ? 1 : 0);
})();
