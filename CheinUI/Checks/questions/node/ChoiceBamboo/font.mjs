// 从 ttf 里读每个字多宽（占字号的几成）。只认 cmap 格式 4、12，够 MaShanZheng-Regular.ttf 用。
import fs from 'node:fs';
export function advances(file) {
  const b = fs.readFileSync(file), at = {}, n = b.readUInt16BE(4); for (let i = 0; i < n; i++) at[b.toString('latin1', 12 + i * 16, 16 + i * 16)] = b.readUInt32BE(20 + i * 16);
  const em = b.readUInt16BE(at.head + 18), count = b.readUInt16BE(at.hhea + 34), wide = g => b.readUInt16BE(at.hmtx + 4 * Math.min(g, count - 1)) / em, maps = [];
  for (let i = 0; i < b.readUInt16BE(at.cmap + 2); i++) maps.push(at.cmap + b.readUInt32BE(at.cmap + 8 + i * 8));
  const glyph = c => { for (const m of maps) { const kind = b.readUInt16BE(m);
    if (kind === 12) for (let i = 0; i < b.readUInt32BE(m + 12); i++) { const p = m + 16 + i * 12, a = b.readUInt32BE(p), z = b.readUInt32BE(p + 4); if (c >= a && c <= z) return b.readUInt32BE(p + 8) + c - a; }
    if (kind === 4 && c < 65536) { const s = b.readUInt16BE(m + 6), end = m + 14, start = end + s + 2, delta = start + s, range = delta + s;
      for (let i = 0; i < s; i += 2) if (c <= b.readUInt16BE(end + i)) { const a = b.readUInt16BE(start + i); if (c < a) break; const r = b.readUInt16BE(range + i), d = b.readUInt16BE(delta + i), g = r ? b.readUInt16BE(range + i + r + 2 * (c - a)) : c; if (g) return (g + d) % 65536; break; } } }
    return 0; };
  /** 字体里没有的字回 null，由调用的人按后备字体估 */
  return ch => { const g = glyph(ch.codePointAt(0)); return g ? wide(g) : null; };
}
