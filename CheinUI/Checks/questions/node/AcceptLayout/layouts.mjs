// 各题排版函数的 node 镜像：逐行照 StoryRunLogic/Sources/SRQuestions/*/…Layout.swift 抄，云端没有 Swift 时靠它算数字。
// 不是原型，也不是产品代码。Swift 那边一改，check.mjs 会按源码指纹报「镜像过期」，要跟着改这里再 --write。
import { Layout as Dot } from '../ChoiceDot/layout.mjs';
export const LOOKS = ['stardust', 'paper', 'survival', 'cyber'];
export const measure = (t, s) => [...t].reduce((n, c) => n + (c.charCodeAt(0) < 128 ? .55 : 1) * s, 0);   // 和 XCTest 用同一把尺
const max = Math.max, min = Math.min, up = x => Math.sign(x) * Math.round(Math.abs(x)), sum = a => a.reduce((x, y) => x + y, 0), chars = t => [...t], blank = s => /^\s*$/.test(s);
export const rect = (x, y, width, height) => ({ x, y, width, height });

// ---- Shared/QuestionText.swift
const NF = new Set('，。、：；！？」』）》”’…→·%,.;:!?)'), NL = new Set('「『（《“‘(');
function tokens(text) {
  const g = c => /[A-Za-z0-9.%+#&'\-:/]/.test(c) ? 1 : c === '—' ? 2 : c === '…' ? 3 : /\s/.test(c) && c !== '\n' ? 4 : 0;
  const out = []; let last = 0;
  for (const c of chars(text)) { const k = g(c); if (k && k === last) out[out.length - 1] += c; else out.push(c); last = k; }
  return out;
}
export function wrap(text, width, m) {
  const lines = []; let s = '';
  for (const t of tokens(text)) {
    if (t === '\n') { lines.push(s); s = ''; continue; }
    if (s && !NF.has(chars(t)[0]) && m(s + t) > width) {
      const a = chars(s), c = a[a.length - 1];
      if (NL.has(c) && a.length > 1) { lines.push(a.slice(0, -1).join('')); s = c + t; } else { lines.push(s); s = blank(t) ? '' : t; }
    } else s += t;
  }
  if (!blank(s)) lines.push(s);
  return lines;
}

// ---- Shell/ShellLayout.swift
export function shell(width, height, safeTop, safeBottom) {
  const buttonBottom = max(20, safeBottom + 10);
  return { width, height, safeTop, safeBottom, buttonBottom, questionTop: safeTop + 75, questionMax: height * .2, buttonTop: height - buttonBottom - 52, bodyBottom: height - buttonBottom, readTop: safeTop + 65,
    reading(item, reply) {
      const has = reply > 0, room = height - (safeBottom + 82) - this.readTop - (has ? reply + 24 : 0), k = max(.5, min(1, room / max(1, item.height), (width - 24) / max(1, item.width)));
      return { scale: k, y: has ? this.readTop : max(this.readTop, (height - (safeBottom + 82) - item.height * k) / 2), replyTop: this.readTop + item.height * k + 24 };
    } };
}
// ---- Shell/ShellType.swift。`type` 是 [字号, 行高]
export const TITLE = [20, 1.62], TIGHT = [16.5, 1.45], WORDS = 14.5 * 1.5;
/// 题面多高、底边在哪。超过屏高两成就缩（minimumScaleFactor 0.6）：字缩了，补在行间的那一点不缩。系统字一行按 1.2 倍算。
export function title(text, sh, type = TITLE) {
  if (!text) return { bottom: sh.questionTop, size: type[0], fits: true };
  const line = type[0] * type[1], gap = line - type[0] * 1.2; let h = 0, size = type[0], fits = false;
  for (let k = 1; k >= .6 && !fits; k -= .02) { size = type[0] * k; const n = wrap(text, sh.width - 56, t => measure(t, size)).length; h = n * (size * 1.2 + gap); fits = h <= sh.questionMax + .01; }
  return { bottom: Math.ceil(sh.questionTop + min(sh.questionMax, h) - .05), size, fits };
}

// ---- Shell/ShellYield.swift。box：{ top, bottom, lowest, gap, two }
export const still = { y: 0, scale: 1 };
export function yields(b, asked, message, screen) {
  if (!(message > 0) || (b.two && message <= 44.5)) return still;
  const y = max(0, asked + 10 + message + b.gap - b.top); if (y <= .5) return still;
  const tall = b.bottom - b.top, room = screen - 18 - b.top - y; return { y, scale: tall > room ? max(.7, room / max(1, tall)) : 1 };
}
export const moved = (g, y, b) => b.top + g.y + (y - b.top) * g.scale;

// ---- Choice/Bamboo/ChoiceBambooLayout.swift
const STOPS = new Set('，。；：→！？'), ENDS = new Set('→，；。：'), SIZES = [[50, 1, 0], [46, 1, 0], [42, 1, 0], [38, 1, 0], [34, 1, 0], [31, 1, 0], [28, 1, 0], [25, 1, 0], [20, 0, 0], [18.5, 0, 0], [17, 0, 0], [16, 0, 0], [15, 0, 0], [14, 0, 0], [14, 0, 1], [13, 0, 1]];
function clauses(t) { const out = []; let s = ''; for (const c of chars(t)) { s += c; if (ENDS.has(c)) { out.push(s); s = ''; } } if (s) out.push(s); return out; }
function balance(text, width, m) {
  let best = wrap(text, width, m); const n = best.length; if (n < 2) return best;
  const parts = clauses(text);
  if (parts.length > 1) {
    const rows = []; let s = ''; for (const p of parts) if (s && m(s + p) > width) { rows.push(s); s = p; } else s += p; rows.push(s);
    if (rows.length === n && rows.every(r => m(r) <= width + 1)) return rows;
  }
  for (let w = width; w > width * .4; w -= 6) { const next = wrap(text, w, m); if (next.length > n) break; best = next; }
  return best;
}
function split(t) {
  const c = chars(t); if (c.length <= 2) return [t, ''];
  for (let i = 1; i <= min(14, c.length - 1); i++) { const r = c.slice(i); if ((r[0] === '（' && r[r.length - 1] === '）' && r.length > 2) || (r.length > 2 && r[0] === '—' && r[1] === '—')) return [c.slice(0, i).join(''), r.join('')]; }
  return [t, ''];
}
export function bamboo(texts, c, hints = 0) {
  const CAP = 16, start = c.top + (hints > 0 ? 22 + 22 * hints : 28), end = c.bottom + 8, column = c.width - 92, room = max(1, end - start - CAP * 2); let chosen, tight;
  const line = (text, size, big) => ({ text, size, big, width: measure(text, size), height: size * (big ? 1.16 : 1.38) });
  for (let step = 0; step < SIZES.length; step++) {
    const [size, big, t] = SIZES[step], pad = t ? 16 : 40, reply = t ? 46 : 65, floor = t ? 44 : 52; let fits = true, total = 0; chosen = []; tight = !!t;
    for (const text of texts) {
      const [head, tail] = split(text), small = big ? max(15.5, size * .54) : size * .88, first = balance(head, column, s => measure(s, size)), rest = tail ? balance(tail, column, s => measure(s, small)) : [];
      const lines = [...first.map(s => line(s, size, !!big)), ...rest.map(s => line(s, small, false))];
      if (big) {
        if (first.length > (size > 30 ? 1 : 2) || lines.length > 3) fits = false;
        if (size > 25 && first.slice(0, -1).some(s => !STOPS.has(chars(s).pop()))) { const p = clauses(head); if (p.length > 1 && p.every(s => measure(s, 25) <= column)) fits = false; }
      }
      const w = max(0, ...lines.map(l => l.width)), h = sum(lines.map(l => l.height)), need = max(h + pad, reply, floor); total += need; chosen.push({ lines, w, h, need });
    }
    if (fits && total <= room) break;
  }
  const all = sum(chosen.map(x => x.need)), squeeze = min(1, room / max(1, all)), extra = max(0, min(room - all, all * .42)), height = all * squeeze + extra; let y = start + CAP + (room - height) * .55;
  const centered = chosen.every(x => x.lines.length < 3 && x.w < 220 && x.lines[0]?.big);
  return { tight, centered, slats: chosen.map(x => { const extent = x.need * squeeze + extra * x.need / max(1, all), top = y; y += extent; return { lines: x.lines, width: x.w, height: x.h, top, extent }; }) };
}

// ---- Choice/Dot/ChoiceDotLayout.swift
// 句号的镜像只有一份，在 node/ChoiceDot/layout.mjs，那边的 check.mjs 拿它和原型比
export function dot(title, options, c) {
  const d = Dot(title, options, c.width, c.top, c.bottom);
  return { top: d.top, ring: alive => { const g = d.ring(alive); return { centerY: g.c, reach: g.reach, r: g.r, headBottom: g.head, labels: g.L.map(b => ({ lines: b.L.map(s => s.trim()), size: b.z, width: b.w, height: b.h })), spots: g.at.map(([x, y]) => ({ x, y })) }; }, head: g => { const q = d.head({ head: g.headBottom }).q; return { size: q.z, width: q.w, height: q.h, y: q.y }; } };
}

// ---- Image/ImageLayout.swift
export function image(ratios, c) {
  const top = c.top + 58, bottom = c.bottom, ar = ratios.map(r => min(2.2, max(.45, r))), n = ar.length, gap = 30, w = c.width - 52, hh = bottom - top; let best, fallback;
  const wide = (q, h) => q.length === 1 ? h * ar[q[0]] : (h - gap) / (1 / ar[q[0]] + 1 / ar[q[1]]);
  const fit = r => { let a = 0, b = 0; for (const q of r) if (q.length === 1) a += ar[q[0]]; else { const z = 1 / (1 / ar[q[0]] + 1 / ar[q[1]]); a += z; b += z * gap; } return min(330 + (r.some(q => q.length > 1) ? 60 : 0), (w - gap * (r.length - 1) + b) / a); };
  const judge = rows => {
    let hs = rows.map(fit); const total0 = sum(hs), k = min(1, (hh - gap * (rows.length - 1)) / total0); if (!(k > 0)) return; hs = hs.map(h => h * k); let least = 1e9, total = 0, bad = false;
    rows.forEach((r, a) => r.forEach(q => { const ww = wide(q, hs[a]); q.forEach(j => { const h = ww / ar[j], z = Math.sqrt(max(0, ww * h)); if (ww < 40 || h < 40) bad = true; least = min(least, z, min(ww, h) * 1.3); total += z; }); }));
    const it = { score: least * 1.7 + total / n, rows, hs, sum: total0 * k + gap * (rows.length - 1) }; if (!bad && (!best || it.score > best.score)) best = it; if (least > 0 && (!fallback || it.score > fallback.score)) fallback = it;
  };
  const go = (i, rows) => { if (i === n) return judge(rows); const row = (j, r) => { if (r.length) go(j, [...rows, r]); if (r.length === 3) return; if (j < n) row(j + 1, [...r, [j]]); if (j + 1 < n && rows.length < 3) row(j + 2, [...r, [j, j + 1]]); }; row(i, []); };
  go(0, []); const b = best || fallback, photos = Array(n), tilts = c.look === 'paper' ? [-1.5, 1.1, .8, -1.2, 1.6, -.7] : c.look === 'cyber' ? [1.1, -.9, -.6, 1.3, -.8, .7] : [0]; let y = top + (hh - b.sum) * .42;
  b.rows.forEach((r, a) => { const h = b.hs[a]; let x = (c.width - gap * (r.length - 1) - sum(r.map(q => wide(q, h)))) / 2; for (const q of r) { const ww = wide(q, h); let yy = y; for (const j of q) { const z = ww / ar[j], t = tilts[j % tilts.length] * Math.PI / 180, C = Math.abs(Math.cos(t)), S = Math.abs(Math.sin(t)), W = ww / 2 * C + z / 2 * S, H = ww / 2 * S + z / 2 * C; photos[j] = { x: x + ww / 2, y: yy + z / 2, halfWidth: ww / 2, halfHeight: z / 2, bounds: rect(x + ww / 2 - W, yy + z / 2 - H, W * 2, H * 2) }; yy += z + gap; } x += ww + gap; } y += h + gap; });
  return { photos, top, bottom };
}

// ---- Spell/SpellLayout.swift
export function spell(all, pool, c) {
  const slots = all.filter(s => !s.sep), n = max(1, slots.length), W = c.width, p = max(1, pool.length), across = p <= 4 ? p : p <= 8 ? 4 : p <= 10 ? 5 : 6, down = Math.floor((p + across - 1) / across), tile = min(across === 4 ? 66 : across === 5 ? 58 : 48, (W - 24 - (across - 1) * 10) / across);
  const trayW = across * tile + (across - 1) * 10, trayH = down * tile + (down - 1) * 10, trayX = (W - trayW) / 2, trayY = c.bottom - trayH, tiles = pool.map((_, i) => rect(trayX + i % across * (tile + 10), trayY + Math.floor(i / across) * (tile + 10), tile, tile));
  const top = c.top + 46, H = max(80, trayY - 12 - top), co = n <= 5 ? n : Math.floor((n + 1) / 2), ro = Math.floor((n + co - 1) / co), framed = c.look === 'paper' || c.look === 'stardust', wide = Math.floor(min(168, (c.isDice && c.look === 'cyber' ? W - 88 : W - 28 - (framed ? 58 : 36)) / co)), room = (H - 84) / ro;
  // 整块匾都是英文数字：格子高 1.75 倍
  const said = slots.map(s => s.char ?? '').join('') + pool.join(''), latin = !!said && /^[\x21-\x7e]+$/.test(said), high = max(20, Math.floor(min(190, latin ? wide * 1.75 : 190, room))), cell = max(20, latin ? wide : min(wide, high)), line = latin ? high : cell;
  const bw = co * cell + 36, bh = ro * line + 26, bx = up((W - bw) / 2), by = up(top + (H - bh) / 2), roomY = by - top; let sheet = rect(bx, by, bw, bh);
  if (c.look === 'paper') { const e = max(0, min(64, roomY - 8)); sheet = rect(15, by - e, W - 30, bh + e * 2); }
  if (c.look === 'stardust') { const e = max(0, min(40, roomY - 10)), s = max(0, min(24, bx - 6)); sheet = rect(bx - s, by - e, bw + s * 2, bh + e * 2); }
  return { canvas: rect(0, top, W, H), board: rect(bx, by, bw, bh), sheet, tiles, cells: slots.map((s, i) => ({ isGap: s.gap, frame: rect(bx + 18 + i % co * cell, by + 13 + Math.floor(i / co) * line, cell, line) })) };
}

// ---- Order/OrderLayout.swift
export function order(texts, word, c) {
  const width = c.width - 32, n = max(1, texts.length), start = c.top + 62, room = c.bottom - start, most = { 2: 128, 3: 112, 4: 92, 5: 84, 6: 76 }[texts.length] || 72, row = Math.floor(max(24, min(most, room / n)) * 2) / 2;
  const framed = c.look === 'cyber' || c.look === 'stardust', margin = c.look === 'cyber' ? 18 : c.look === 'stardust' ? 15 : 10, letters = max(1, min(4, word ? chars(word).length : 2)), widest = min(150, up(row * n / letters * 1.12)), textX = framed ? 18 : 12; let pick;
  const cut = (space, size) => texts.map(t => wrap(t, space, s => measure(s, size)).map(s => s.trim())), many = l => max(1, ...l.map(x => x.length));
  for (let size = 21; size >= 12.5 && !pick; size -= .5) for (let column = max(88, widest); column >= 88 && !pick; column -= 6) { const lines = cut(width - column - margin - textX - 14, size), m = many(lines), orphan = lines.some(x => x.length > 1 && chars(x[x.length - 1]).length < 2); if (!(size > 16.5 && m > 1) && !(size > 14.6 && orphan) && m * size * 1.42 + 18 <= row && (m <= 3 || size < 14.6)) pick = { size, column, lines }; }
  for (let small = 12.5; !pick; small -= .5) { const lines = cut(width - 88 - margin - textX - 14, small); if (many(lines) * small * 1.42 + 6 <= row || small <= 7) pick = { size: small, column: 88, lines }; }
  return { left: 16, width, row, textX, column: pick.column, columnX: width - margin - pick.column / 2, fontSize: pick.size, lineHeight: pick.size * 1.42, lines: pick.lines, height: row * texts.length, top: up(start + max(0, room - row * n) * .3) };
}

// ---- Match/MatchLayout.swift
export const LEAST = 11, GAPS = [40, 34, 28, 22];   // 字不小于 11；平时空 46，只有字要小过 11 时才往上收
export function match(left, right, c) {
  const start = c.top + 46, room = max(1, c.bottom - start), n = max(1, right.length); let row = Math.floor(min(126, room / n)), top = up(start + max(0, room - n * row) * .36); const sheet = c.width - 34, seam = 8 + up(sheet / 2), pad = c.look === 'paper' ? 25 : c.look === 'cyber' ? 20 : 16, web = 178 - pad - 17, width = min(seam - 8 - pad - 17, web), shrink = width / web, height = row - (c.look === 'cyber' || c.look === 'stardust' ? 26 : 14), all = [...left, ...right];
  const even = (t, z) => { const m = s => measure(s, z); let best = wrap(t, width, m); const k = best.length; for (let w = width; k > 1 && w > width * .66 && chars(best[k - 1]).length < 4; w -= 4) { const next = wrap(t, w, m); if (next.length > k) break; best = next; } return best; };
  let best, last = [11.5, []], first = 0;
  for (let s = 0; s <= 15; s++) { const step = 19 - s * .5, z = max(11.5, step * shrink); if (best && step < max(15.5, first - 3)) break; const lines = all.map(t => even(t, z)); last = [z, lines]; const most = max(0, ...lines.map(l => l.length)), total = sum(lines.map(l => l.length)); if (!(most * z * 1.4 <= height && (most < 4 || step < 15.5) && lines.every(l => l.every(q => measure(q, z) <= width + z * .8)))) continue; if (!best) first = step; if (!best || total < best.total) best = { z, lines, total }; }
  let pick = best ? [best.z, best.lines] : last; while (!best && pick[0] > 8 && max(0, ...pick[1].map(l => l.length)) * pick[0] * 1.4 > row - 4) { const z = pick[0] - .5; pick = [z, all.map(t => even(t, z))]; }
  if (pick[0] < LEAST) search: for (const gap of GAPS) { const space = max(1, c.bottom - c.top - gap), tall = Math.floor(min(126, space / n)); for (const z of [12, 11.5, LEAST]) { const lines = all.map(t => even(t, z)); if (max(0, ...lines.map(l => l.length)) * z * 1.4 > tall - 2) continue; pick = [z, lines]; row = tall; top = up(c.top + gap + max(0, space - n * tall) * .36); break search; } }
  const cells = pick[1].map(lines => ({ lines, width: max(0, ...lines.map(q => measure(q, pick[0]))) }));
  return { asked: c.top, top, row, left: 8, seam, sheet, pad, columnWidth: width, fontSize: pick[0], lineHeight: pick[0] * 1.4, leftCells: cells.slice(0, left.length), rightCells: cells.slice(left.length) };
}

/// 连线自己为答错的话让多少（QZMatchYield）
export function matchYield(l, message, screen) { const need = message > 0 ? l.asked + 10 + message + 20 : 0, y = max(0, need - l.top), tall = max(l.leftCells.length, l.rightCells.length) * l.row, room = screen - 18; return tall > 0 && l.top + y + tall > room ? { y, scale: max(.7, (room - l.top - y) / tall) } : { y, scale: 1 }; }

// ---- Sorting/SortingLayout.swift（`c.top` 是 sortingDesk，比外壳给的低 43.5）
export function sorting(heads, items, c) {
  const W = c.width, top = c.top + 18, one = (text, width, m) => {
    let lines = wrap(text, width, m); const n = lines.length, q = chars(text);
    if (n === 2 && !text.includes('\n') && q.length > 5) { let best = min(width, m(text) * .64), cut; for (let i = 3; i < q.length - 2; i++) if ('，。；：！？、,;'.includes(q[i - 1]) && !NF.has(q[i])) { const a = q.slice(0, i).join(''), b = q.slice(i).join(''), w = max(m(a), m(b)); if (w <= best) { best = w; cut = [a, b]; } } if (cut) return { lines: cut, width: best }; }
    for (let w = width - 8; n > 1 && w > width * .5; w -= 8) { const next = wrap(text, w, m); if (next.length > n) break; lines = next; }
    return { lines, width: min(width + 20, max(0, ...lines.map(s => m(s.trim())))) };
  };
  const names = heads.map(h => h.replace(/\s*·\s*/g, '\n')), fold = z => names.map(h => one(h, W / 2 - 63, s => measure(s, z)).lines), tallOf = (l, z) => max(1, ...l.map(x => x.length)) * z * 1.4 + 28, n = max(1, items.length), all = c.bottom - top; let size = items.length < 4 ? 20 : 18, set, total, head = 15, headLines = fold(15), headHeight = tallOf(headLines, 15);
  for (; ;) { total = Infinity; let fits = false; for (const w of [W - 158, W - 149]) { if (fits) break; const next = items.map(t => one(t, w, s => measure(s, size))), s = sum(next.map(x => x.lines.length * size * 1.4)); if (s < total) { set = next; total = s; } fits = headHeight + total + (size > 12 ? 21 : 12) * (n + 1) <= all; } if (fits) break; if (size <= 12 && head > 12) { head -= .5; headLines = fold(head); headHeight = tallOf(headLines, head); } else if (size <= 8) break; else size -= .5; }
  let space = max(6, min(items.length < 4 ? 44 : 32, (all - headHeight - total) / (n + .8)));
  // 放不下：按平时的大小排，纸往上走
  const lean = () => min(...set.map(x => x.lines.length)) * size * 1.4, long = size < 11 || ((size < 12 || head < 15) && lean() + space < 44);
  if (long) { size = items.length < 4 ? 20 : 18; head = 15; headLines = fold(15); headHeight = tallOf(headLines, 15); total = Infinity; for (const w of [W - 158, W - 149]) { const next = items.map(t => one(t, w, s => measure(s, size))), s = sum(next.map(x => x.lines.length)); if (s < total) { set = next; total = s; } } space = max(15, 44 - lean()); }
  let y = top + headHeight + space * .35;
  const rows = set.map(x => { const h = x.lines.length * size * 1.4, r = { lines: x.lines, width: x.width, top: y, bottom: y + h }; y += h + space; return r; });
  return { left: 24, right: W - 24, middle: W / 2, top, start: top + headHeight, headHeight, headLines, headFont: head, fontSize: size, rows, space, long, ...(end => { const bottom = long ? end + 20 : min(end + max(20, space * .7), max(end + 6, c.bottom)), view = long ? min(bottom, c.bottom) : bottom; return { bottom, view, over: max(0, bottom - view) }; })(y - space) };
}
/// 纸走到底时屏幕上的样子（QZSortingLayout.seated）
export const seated = l => l.over > 0 ? { ...l, bottom: l.view, rows: l.rows.map(r => ({ ...r, top: r.top - l.over, bottom: r.bottom - l.over })) } : l;
/// 题面要不要缩成 16.5（QZShellType.isTooFull）
export const tooFull = q => (l => (l.rows[0].top - l.top - l.headHeight) / .35 < 16 - 1e-6)(seated(q));

// ---- Story/StoryChoiceLayout.swift（断词靠系统的分词，node 用 ICU 代替，数字和 Swift 会差一点，只查规矩、不对数）
const SF = new Set('，。、；：！？）」』》】…—·,.;:!?)%”’'), SL = new Set('（「『《【(“‘'), SEG = new Intl.Segmenter('zh', { granularity: 'word' });
export function story(text, options, c) {
  const inner = c.width - 56;
  const breaks = (t, even, z) => {
    const q = chars(t), w = q.map(ch => ch.codePointAt(0) > 0x2e7f ? z : measure(ch, z) + (ch === ' ' ? 0 : .4)), n = q.length, S = [0]; w.forEach(v => S.push(S[S.length - 1] + v)); const word = ch => /[A-Za-z0-9_]/.test(ch), ok = i => i >= n || (!SF.has(q[i]) && !SL.has(q[i - 1]) && !(word(q[i]) && word(q[i - 1]))), out = [];
    if (!even) { let a = 0; while (a < n) { let b = a + 1; while (b < n && S[b + 1] - S[a] <= inner) b++; if (b < n) { let k = b; while (k > a + 1 && !ok(k)) k--; if (k > a + 1) b = k; } out.push(S[b] - S[a]); a = b; } return out; }
    const starts = new Set([...SEG.segment(t)].filter(s => s.isWordLike).map(s => chars(t.slice(0, s.index)).length)), best = [0], from = [0], isWord = ch => /[\p{L}\p{N}_]/u.test(ch);
    if (starts.size) for (let i = 0; i < n; i++) if (!isWord(q[i]) || (i > 0 && !isWord(q[i - 1]))) starts.add(i);
    for (let i = 1; i <= max(1, n); i++) { let low = 1e9, at = i - 1; for (let j = i - 1; j >= 0; j--) { const wide = S[i] - S[j]; if (wide > inner + .5 && i - j > 1) break; const r = (inner - wide) / inner; let cost = best[j] + 1.1 + r * r * (i === n ? .35 : .9); if (i < n) { const p = '，。：；！？—、'.includes(q[i - 1]); if (starts.size && !starts.has(i)) cost += .55; if (p) cost -= .95; } if (!ok(i)) cost += 6; if (cost < low) { low = cost; at = j; } } best.push(low); from.push(at); }
    for (let i = n; i > 0; i = from[i]) out.unshift(S[i] - S[from[i]]); return out;
  };
  const run = (t, z, lead, even) => { const widths = t.split('\n').filter(Boolean).flatMap(p => breaks(p, even, z)); return { widths, height: widths.length * z * lead, size: z }; };
  const sizes = k => { const q = min(1, k); return { option: up(20.5 * k * 2) / 2, body: max(k < .74 ? 11 : 13.5, up(16 * q * 2) / 2), gap: 24 * q }; };
  let k = 1.36, z; for (; k > .5; k -= .04) { z = sizes(k); if (run(text, z.body, 1.68, false).height + sum(options.map(o => run(o, z.option, 1.42, true).height + max(k < .74 ? 12 : 18, z.gap - 6))) <= c.bottom - c.top) break; } if (k <= .5) z = sizes(k);
  const body = run(text, z.body, 1.68, false), os = options.map(o => run(o, z.option, 1.42, true)), room = c.bottom - c.top - body.height - sum(os.map(o => o.height)), g = max(11, min(40, room / max(1, os.length + .8))); let y = c.top + body.height; y += max(0, min(120, (c.bottom - y - sum(os.map(o => o.height + g))) * .5));
  return { inner, sizes: z, body: { y: c.top, ...body }, options: os.map(o => { y += g; const r = { ...o, y }; y += o.height; return r; }) };
}

// ---- 各题的 petSpot 和 Shell/ShellPet.swift 的底数
export const pets = {
  bamboo: () => ({ right: 4, bottom: -6 }), dot: (c, sh) => ({ right: -22, bottom: -6 + min(0, sh.height - c.bottom - 44) }),
  image: (l, sh) => ({ right: 8, bottom: 0, scale: .72, sink: 50 - min(50, max(0, (l.bottom - max(...l.photos.map(p => p.y + p.halfHeight))) / .72)) + max(0, (44 - (sh.height - l.bottom)) / .72) }),
  spell: (l, sh) => ({ right: up(sh.width - max(...l.tiles.map(t => t.x + t.width)) - 8), bottom: up(sh.height - l.tiles[0].y - 1), scale: .44, sink: 0 }),
  match: () => ({ right: 4, bottom: 0 }),   // 大小由外壳按最后一行字定，见 placed
  sorting: (l, sh) => ({ right: 4, bottom: up(min(40, max(0, sh.height - 50 - l.bottom))) }),
  order: (l, sh) => { const foot = l.top + l.height, n = l.lines.length - 1, tight = sh.height - (foot + 7 * n) < 70; return { right: l.width + 32 - 118, bottom: tight ? min(0, sh.height - (foot + 7 * n) - 46) : 0 }; },
};
const full = s => ({ right: s.right, bottom: s.bottom, scale: s.scale ?? .9, sink: s.sink ?? 46 });
export const headTop = (s, screen) => screen - s.bottom - (96 - s.sink) * s.scale;
/// 题让过位、或者连线：不盖住最后一行字（QZShellPet.clear、placed）
export function placed(spot, kind, b, g, screen) {
  const s = full(spot); if (!b || (g.y === 0 && g.scale === 1 && kind !== 'match' && kind !== 'sorting')) return s;
  if (kind === 'spell') return { ...s, bottom: up(screen - moved(g, screen - s.bottom, b)), scale: s.scale * g.scale };
  const lowest = moved(g, b.lowest, b); if (screen - lowest < 46) { s.scale = min(s.scale, .54); s.bottom = min(s.bottom, 0); }
  const over = lowest - headTop(s, screen); if (over > 0) s.sink += over / s.scale; return s;
}
/// 宠物看得见的那一块。原型 pet/sad.webp 十六帧叠起来量的（缩到 150 宽）：横 22.2–128.1，竖 62.8–157.8；画布往左挪 26，绕 88% 处缩放（site/pet.css:1、:5），App 的 QZPetSpot.edge 算的是同一处。
export function petBox(spot, sh) {
  const s = full(spot), axis = sh.width - s.right - 18;
  return rect(axis - 135.8 * s.scale, headTop(s, sh.height), 105.9 * s.scale, 95 * s.scale);
}
