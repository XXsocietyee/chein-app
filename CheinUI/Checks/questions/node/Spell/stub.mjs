// SpellStub.swift、SpellPlate.swift 里残字那几段的 js 抄本：摆放、奇偶填充、缺口、切掉的那块、拼成一张。shader.mjs 在页面里用它，check.mjs 拿它和考题比。
export const KEEP = .94;
export function place(s, w, h, stretch) {
  const em = h * .9 / 1000, gw = (s.box[2] - s.box[0]) * em, gh = (s.box[3] - s.box[1]) * em, k = Math.min(1.25, w * .84 / gw, h * .84 / gh);
  return { em, k, kx: stretch ? Math.min(k * 1.06, w * .88 / gw) : k, ky: stretch ? Math.min(k * 1.06, h * .9 / gh) : k, bx: (s.box[0] + s.box[2]) / 2, by: (s.box[1] + s.box[3]) / 2 };
}
export function ink(s, w, h, stretch) {
  const f = place(s, w, h, stretch), L = 8, out = new Float32Array(w * h), hits = Array.from({ length: h * L }, () => []), sx = f.em * f.kx, sy = f.em * f.ky;
  for (const r of s.d) for (let n = r.length / 2, k = 0; k < n; k++) {
    const m = (k + 1) % n; let x0 = w / 2 + (r[k * 2] - f.bx) * sx, y0 = (h / 2 + (r[k * 2 + 1] - f.by) * sy) * L, x1 = w / 2 + (r[m * 2] - f.bx) * sx, y1 = (h / 2 + (r[m * 2 + 1] - f.by) * sy) * L;
    if (y0 === y1) continue; if (y0 > y1) [x0, x1, y0, y1] = [x1, x0, y1, y0];
    for (let row = Math.max(0, Math.ceil(y0 - .5)), to = Math.min(h * L, Math.ceil(y1 - .5)); row < to; row++) hits[row].push(x0 + (x1 - x0) * (row + .5 - y0) / (y1 - y0));
  }
  hits.forEach((xs, row) => { xs.sort((a, b) => a - b); const base = (row / L | 0) * w; for (let k = 0; k + 1 < xs.length; k += 2) { const a = Math.min(w, Math.max(0, xs[k])), b = Math.min(w, Math.max(0, xs[k + 1])); if (b <= a) continue; for (let x = a | 0; x <= Math.min(w - 1, b | 0); x++) { const c = Math.min(b, x + 1) - Math.max(a, x); if (c > 0) out[base + x] += c / L; } } });
  for (let i = 0; i < out.length; i++) if (out[i] > 1) out[i] = 1; return out;
}
export function isCut(s, x, y, w, h, stretch) { const f = place(s, w, h, stretch), dx = (x + .5 - w / 2) / (w * f.kx / f.k) - s.o[0], dy = (y + .5 - h / 2) / (h * f.ky / f.k) - s.o[1]; return dx * dx / .152 + dy * dy / .14 < KEEP * KEEP; }
// v：{x, y, i} 画面里的两倍像素和第几格；fb：原型的 U.fb
export function far(v, px, py, w, h, o, fb) { const dx = (px - v.x) / w - .5 - o[0], dy = (py - v.y) / h - .5 - o[1]; return Math.sqrt(dx * dx / .152 + dy * dy / .14) + (fb(px * 1.1 + v.i * 97, py * 1.1) - .5) * .62; }
export const source = [`const KEEP = ${KEEP};`, place, ink, isCut, far].map(String).join('\n');
