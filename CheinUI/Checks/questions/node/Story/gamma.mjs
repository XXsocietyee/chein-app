// 选项的字为什么网页粗一点、亮一点：真的浏览器用同一种字、不同颜色各画一遍，看灰边差多少，和 port.mjs 的 inkTable 对。
//   node gamma.mjs
// 只要求「按算法推」比「当作不提」近：红字反推原来的灰有取整误差，黑字还差 2/255 左右，不是逐个像素相等。
// 这里是 Linux 版 Chrome（1.2、0.2），证明的是「按颜色提灰边」这条算法；App 用的是 Mac 版的数（sRGB、0），出处 chromium/skia/BUILD.gn。
import { createRequire } from 'node:module'; import { inkTable, toneOf } from './port.mjs';
const { chromium } = createRequire(import.meta.url)('playwright'), b = await chromium.launch(), p = await b.newPage();
const colors = { 红: [1, 0, 0], 绿: [0, 1, 0], 白: [1, 1, 1], 黑: [0, 0, 0] };
const got = await p.evaluate(colors => Object.fromEntries(Object.entries(colors).map(([k, c]) => { const e = document.createElement('canvas'); e.width = 1200; e.height = 300; const g = e.getContext('2d', { willReadFrequently: true }); g.setTransform(2, 0, 0, 2, 0, 0); g.font = '400 28px sans-serif'; g.fillStyle = `rgb(${c.map(v => v * 255)})`; g.fillText('在墨点旁边写上一个名字蹲下来问它想不想', 10, 50); g.fillText('把门留着等她自己来拿抱上录音机给她送过河', 10, 110); const d = g.getImageData(0, 0, 1200, 300).data; return [k, Array.from({ length: 360000 }, (_, i) => d[i * 4 + 3])]; })), colors); await b.close();
const linux = { exponent: 1.2, contrast: 0.2 }, T = Object.fromEntries(Object.entries(colors).map(([k, c]) => [k, inkTable(toneOf(c, linux), linux)])), raw = got.红.map(v => { let best = 0; T.红.forEach((w, i) => { if (Math.abs(w - v) < Math.abs(T.红[best] - v)) best = i; }); return best; });
let bad = 0; for (const k of ['绿', '白', '黑']) { let n = 0, far = 0, off = 0, miss = 0; raw.forEach((r, i) => { if (!got.红[i] || got.红[i] === 255) return; n++; miss += Math.abs(T[k][r] - got[k][i]); far = Math.max(far, Math.abs(T[k][r] - got[k][i])); off += got[k][i] - got.红[i]; }); const good = n > 1000 && miss < Math.abs(off) && miss / n < 2.5; if (!good) bad++; console.log(`${good ? 'ok  ' : 'FAIL'} ${k}字的灰边比红字平均差 ${(off / n).toFixed(1)}/255，按算法推的平均差 ${(miss / n).toFixed(2)}、最多差 ${far}（${n} 个像素）`); }
const mac = [[0, 1, 0], [1, 1, 1], [1, 0, 0]].map(c => inkTable(toneOf(c))[128]); console.log(`Mac 版：半灰 128 → 选项 ${mac[0]}、手写 ${mac[1]}、正文 ${mac[2]}`); process.exit(bad ? 1 : 0);
