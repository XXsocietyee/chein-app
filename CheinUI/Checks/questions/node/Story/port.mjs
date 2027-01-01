// StoryChoiceField.swift、StoryChoicePlate.swift 的同一套算法，给考题和着色器对照用。改了 Swift 这里要跟着改；XCTest 用同一份考题把两边对住。
// 都写成不依赖外面的函数：shader.mjs 要把它们整个送进浏览器。
export const SOFT = { stardust: 13, paper: 9, survival: 4, cyber: 4 }, WET = { stardust: 1.1, paper: 1.5, survival: 0.2, cyber: 0.3 };
export function mapOf(runs, width, printScale = 3) {
  const low = Math.min(...runs.map(r => r.y)), high = Math.max(...runs.map(r => r.y + r.h)), top = 2 * Math.floor((low - 26) / 2), columns = Math.ceil(width / 2), rows = Math.max(1, Math.ceil((high + 26 - top) / 2));
  let split = high + 99, last = null; for (const r of runs) { if (r.k === 'o') { split = last == null ? top - 1 : (last + r.y) / 2; break; } last = r.y + r.h; }
  const printY = 516 + rows + 2, handY = printY + rows * 2 * printScale + 2;
  return { top, columns, rows, split, printY, handY, width: Math.max(1030, columns * 2 * printScale), height: handY + rows * 4, printScale };
}
export function fieldOf(runs, map, look, now, ex, soft, dry, flicker = true) {
  const R = map.rows, C = map.columns, stone = look === 'survival', cl = v => v < 0 ? 0 : v > 1 ? 1 : v, B = v => Math.min(255, Math.max(0, v)) | 0, hand = k => k === 'o' || k === 'p';
  const count = runs.reduce((n, r) => n + r.lines.length, 0), lineAt = R * 6, cellAt = lineAt + count * 4, out = new Uint8Array(Math.max(1, cellAt + count * C * 3)), beat = Math.floor(now * 22), base = map.top; let n = 0;
  runs.forEach((r, index) => { const hd = hand(r.k), e0 = hd ? (stone ? 0 : ex) : 0; let gone = r.gone;
    if (flicker && look === 'cyber' && r.k === 'o' && gone > 0.02 && gone < 0.99) { let h = Math.sin(beat * 12.9898 + index * 78.2) * 43758.5; gone = h - Math.floor(h) < gone * 0.85 ? 0.9 : gone * 0.55; }
    r.lines.forEach((l, li) => { const first = li === 0, end = li === r.lines.length - 1, y0 = Math.max(0, Math.floor((l.y - (first ? e0 : 0) - base) / 2 + 0.5)), y1 = Math.min(R, Math.floor((l.y + r.lh + (end ? e0 : 0) - base) / 2 + 0.5)), x0 = Math.max(0, hd ? 3 : Math.floor(l.x / 2 - 2)), x1 = Math.min(C, Math.ceil((l.x + l.w) / 2 + (hd ? 9 : 2)));
      if (y0 < y1 && x0 < x1 && l.w > 0) {
        for (let y = y0; y < y1; y++) { let fade = 1; const up = y - y0, down = y1 - 1 - y; if (stone && hd) { if ((first && up < 2) || (end && down < 2)) fade = (Math.min(up, down) + 0.7) / 3; } else if (hd) { if (first) fade *= Math.min(1, (up + 0.5) / 5); if (end) fade *= Math.min(1, (down + 0.5) / 5); }
          const dy = (y * 2 + 1 + base - l.y - r.lh / 2) / (r.lh * 0.72), a = y * 6; out[a + 3] = out[a]; out[a + 4] = out[a + 1]; out[a + 5] = out[a + 2]; out[a] = n + 1; out[a + 1] = B(fade * 255); out[a + 2] = B(Math.max(0, 1 - dy * dy) * 0.96 * 255); }
        const t = lineAt + n * 4; out[t] = x0; out[t + 1] = x1; out[t + 2] = hd ? 1 : 0; out[t + 3] = B(gone * 255);
        for (let x = x0; x < x1; x++) { const px = x * 2 + 1 - l.x, over = px - l.w, a = l.a0 + cl(px / l.w) * l.w; let w = cl(0.5 + (r.s - a) / (2 * soft)); if (r.s >= r.L) w = 1; else if (r.s <= 0.5) w = 0; if (over > 0 && r.s < l.a0 + l.w) w = 0; if (stone && hd) w *= Math.min(cl((px - 1 + 10) / 7), cl((10 - over) / 7));
          const b = Math.min(r.dw.length - 1, Math.floor(a / 4)), age = Math.exp(-Math.max(0, now - r.tw[b]) / dry), c = cellAt + (n * C + x) * 3; out[c] = B(w * 255); out[c + 1] = B(Math.min(1, r.dw[b]) * 255); out[c + 2] = B(age * 255); }
      } n++; }); });
  return { rows: R, columns: C, lines: count, bytes: out };
}
/** 着色器里的 qzStCell：一格的四个数。 */
export function cellOf(f, x, y) {
  if (y < 0 || y >= f.rows) return [0, 0, 0, 0]; const d = f.bytes;
  for (let s = 0; s < 2; s++) { const a = y * 6 + s * 3, n = d[a]; if (!n) break; const l = f.rows * 6 + (n - 1) * 4; if (x < d[l] || x >= d[l + 1]) continue; const c = f.rows * 6 + f.lines * 4 + ((n - 1) * f.columns + x) * 3; return [d[c] * d[a + 1] / 255, d[l + 2] ? 10 + d[c + 1] * d[a + 2] / 255 : 0, d[c + 2], d[l + 3]]; }
  return [0, 0, 0, 0];
}
/** Skia 给字的灰边提亮的那张表（SkMaskGamma.cpp 的 SkTMaskGamma_build_correcting_lut）。`tone` 是字的颜色有多亮（0 到 255，只留三位）。srgb 是 Mac 版 Chrome；{ exponent: 1.2, contrast: 0.2 } 是 Linux 版。 */
export function inkTable(tone, { exponent = 0, contrast = 0 } = {}) {
  const lin = v => exponent ? v ** exponent : v <= 0.04045 ? v / 12.92 : ((v + 0.055) / 1.055) ** 2.4, enc = v => exponent ? v ** (1 / exponent) : v <= 0.0031308 ? v * 12.92 : 1.055 * v ** (1 / 2.4) - 0.055;
  const src = tone / 255, dst = 1 - src, ink = lin(src), ground = lin(dst), k = contrast * ground;
  return Array.from({ length: 256 }, (_, i) => { const raw = i / 255, a = raw + (1 - raw) * k * raw; return Math.min(255, Math.max(0, Math.round(255 * (enc(ink * a + ground * (1 - a)) - dst) / (src - dst)))); });
}
/** 颜色 → 三位的亮度。 */
export function toneOf([r, g, b], { exponent = 0 } = {}) {
  const lin = v => exponent ? v ** exponent : v <= 0.04045 ? v / 12.92 : ((v + 0.055) / 1.055) ** 2.4, enc = v => exponent ? v ** (1 / exponent) : v <= 0.0031308 ? v * 12.92 : 1.055 * v ** (1 / 2.4) - 0.055;
  const t = Math.round(255 * enc(lin(r) * 0.2126 + lin(g) * 0.7152 + lin(b) * 0.0722)) >> 5; return (t << 5) | (t << 2) | (t >> 1);
}
/** StoryChoiceLayout 的 fit 和 arrange（没有提示）。`tall(哪种, 字, 倍数)` 给一段字多高。 */
export function pageOf(step, previous, tall, top, bottom) {
  const sizes = k => { const q = Math.min(1, k), up = v => Math.floor(v + 0.5); return { option: up(20.5 * k * 2) / 2, body: Math.max(k < 0.74 ? 11 : 13.5, up(16 * q * 2) / 2), title: up(20 * q * 2) / 2, gap: 24 * q }; };
  const parts = z => ({ p: previous ? tall('p', previous, z.option) : 0, t: step.t ? tall('t', step.t, z.title) : 0, b: step.b ? tall('b', step.b, z.body) : 0, o: step.o.map(t => tall('o', t, z.option)) }), sum = a => a.reduce((x, y) => x + y, 0);
  let k = 1.36, z, h; for (; ; k -= 0.04) { z = sizes(k); h = parts(z); if (k <= 0.5 || (h.t ? h.t + 6 : 0) + h.b + sum(h.o) + h.o.length * Math.max(k < 0.74 ? 12 : 18, z.gap - 6) + (h.p ? h.p + 26 : 0) <= bottom - top) break; }
  const n = h.o.length + (h.p ? 1 : 0), room = bottom - top - h.p - (h.t ? h.t + 6 : 0) - h.b - sum(h.o), g = Math.max(11, Math.min(40, room / Math.max(1, n + 0.8))), ys = []; let y = top;
  if (h.p) { ys.push(y); y += h.p + Math.min(26, g); } if (h.t) { ys.push(y); y += h.t + 6; } if (h.b) { ys.push(y); y += h.b; }
  y += Math.max(0, Math.min(120, (bottom - y - sum(h.o) - h.o.length * g) * 0.5)); for (const o of h.o) { y += g; ys.push(y); y += o; } return { size: z.option, ys };
}
