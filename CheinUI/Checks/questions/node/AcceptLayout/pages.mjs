// 接头：把每种题的排版翻成同一种样子（能点的、看得见的字、一整块），再逐条查规矩。
import * as L from './layouts.mjs'; import { Roll } from '../Sorting/board.mjs';
const { rect } = L, max = Math.max, min = Math.min, bad = (s, n) => s.slice(0, n);

// ---- 样例，和 Shared/QuestionSamples.swift 一字不差（check.mjs 会核对）
const LINE = '这一句写得很长很长，长到要在很窄的手机上折成好几行，也一个字都不能被切掉，更不能压到旁边去', TITLE = '这道题的题目写到了允许的最长'.repeat(6);
const many = (n, len) => Array.from({ length: n }, (_, i) => `${i + 1}` + bad(LINE, len - 1)), gaps = s => [...s].map(c => ({ gap: c === '_' }));
export const SAMPLES = {
  short: { choice: { title: '灯是谁关的？', o: ['守门人', '送信的孩子', '住在楼上的画家'] }, image: { title: '哪一张里，猫不止一只？', n: 3 }, spell: { title: '抬头看这块匾，把缺的字补回去。', slots: gaps('振威_军第'), pool: [...'将奖酱浆'] }, order: { title: '这几件事，哪件在前？', o: ['灯又亮了', '她把灯关上', '门铃响了', '楼下有人喊她的名字'], word: '开门' }, match: { title: '这几样东西，原来各是谁的？', l: ['铜钥匙', '断了弦的琴', '半张车票'], r: ['没回来的人', '看门的老周', '送报的小孩', '二楼的林老师'] }, sorting: { title: '哪几句是亲眼看见的，哪几句是听来的？', b: ['亲眼看见', '听人说的'], o: ['门口蹲着一对石狮', '夜里石狮会换位置', '左边那只缺了半个耳朵', '摸过耳朵的人会发财'] }, story: { title: '', text: '前两样是一把椅子，一盏灯。第三样叫墨点盖住了，墨点是脚印的形状', o: ['在墨点旁边写上一个名字', '蹲下来，问它想不想留下'] } },
  long: { choice: { title: bad(TITLE, 80), o: many(6, 42) }, image: { title: bad(TITLE, 60), n: 6 }, spell: { title: bad(TITLE, 60), slots: gaps('______'), pool: [...'甲乙丙丁戊己庚辛壬癸子丑寅卯'] }, order: { title: bad(TITLE, 80), o: many(6, 42), word: '一路平安' }, match: { title: bad(TITLE, 60), l: many(6, 26), r: many(8, 26) }, sorting: { title: bad(TITLE, 60), b: many(4, 12), o: many(8, 38) }, story: { title: '', text: LINE.repeat(4), o: many(4, 42) } },
};
export const KINDS = { bamboo: ['选择·竹简', 'choice', ['paper', 'cyber']], dot: ['选择·句号', 'choice', ['stardust', 'survival']], image: ['选图', 'image', L.LOOKS], spell: ['选字', 'spell', L.LOOKS], order: ['排序', 'order', L.LOOKS], match: ['连线', 'match', L.LOOKS], sorting: ['分类', 'sorting', L.LOOKS], story: ['剧情选择', 'story', L.LOOKS] };
// 屏高定安全区：667 有 Home 键（SE），812 刘海，852、956 灵动岛。
export const HEIGHTS = { 667: [20, 0], 812: [50, 34], 852: [59, 34], 956: [62, 34] }, WIDTHS = [375, 393, 402, 440];
export const REAL = { '375x667': 'SE', '375x812': '13 mini', '393x852': '15、16', '440x956': '16 Pro Max' };   // 402 的真机高 874，这里只当宽度看

const heads = b => [b[0], b.slice(1).join('\n')];
/// 一种题在一块屏上的一页。`box` 是要让位的那几种题这一块在哪，`own` 是题自己先让了多少（连线）。`key` 是拿去和 Swift 对的几个数。
export function page(kind, size, look, width, height) {
  const q = SAMPLES[size][KINDS[kind][1]], [st, sb] = HEIGHTS[height], sh = L.shell(width, height, st, sb), tops = t => L.title(q.title, sh, t); let title = tops(L.TITLE);
  // 句号自己画题面，外壳不该再让出题面的高度（任务书 a5-9 第 1 条），所以按题面上沿算
  const c = { look, width, top: kind === 'dot' ? sh.questionTop : title.bottom, bottom: sh.bodyBottom + ({ match: 12, sorting: 6, order: 4, spell: 4, dot: 4 }[kind] || 0) }, m = L.measure;
  // 分类太满：题面缩成 16.5，题跟着上来
  if (kind === 'sorting' && L.tooFull(L.sorting(heads(q.b), q.o, { ...c, top: c.top + 43.5 }))) { title = tops(L.TIGHT); c.top = title.bottom; }
  const P = { kind, size, look, sh, c, title, taps: [], texts: [], cut: [], limit: c.bottom, top: c.top, font: 0, key: [], pet: null, say: false, box: null, hints: null };
  const text = (name, x, y, w, h) => P.texts.push({ name, ...rect(x, y, w, h) }), same = (name, lines, t) => { if (lines.join('').replace(/\s/g, '') !== t.replace(/\s/g, '')) P.cut.push(`${name}：字少了`); };
  if (kind === 'bamboo') {
    const l = L.bamboo(q.o, c), col = width - 92; P.font = min(...l.slats.flatMap(s => s.lines.map(r => r.size)));
    l.slats.forEach((s, i) => { P.taps.push({ name: `第 ${i + 1} 句`, ...rect(12, s.top, width - 24, s.extent) }); text(`第 ${i + 1} 句`, l.centered ? (width - s.width) / 2 : 44, s.top + (s.extent - s.height) / 2, s.width, s.height); same(`第 ${i + 1} 句`, s.lines.map(r => r.text), q.o[i]); if (s.height > s.extent) P.cut.push(`第 ${i + 1} 句：字比格子高`); if (s.width > col + 14) P.cut.push(`第 ${i + 1} 句：字比格子宽`); });
    // 提示有几行，整叠就从几行下面起
    P.hints = n => L.bamboo(q.o, c, n).slats[0].top;
    P.pet = L.pets.bamboo(); P.key = [l.slats[0].lines[0].size, l.slats[0].top, l.slats.at(-1).top, l.slats.at(-1).extent]; P.keep = l.slats[0].extent + 60;
  } else if (kind === 'dot') {
    const l = L.dot(q.title, q.o, c); P.limit = height; P.top = l.top;
    // 一路答错到只剩两个，每一步的圆都要放得下
    for (let n = q.o.length; n >= 2; n--) { const g = l.ring([...Array(n).keys()]), h = l.head(g), tag = n === q.o.length ? '' : `（剩 ${n} 个）`; if (!tag) { P.key = [g.r, g.centerY, g.headBottom, h.size]; P.font = min(...Object.values(g.labels).map(b => b.size)); text('题目', 24, h.y, h.width, h.height); }
      if (h.y + h.height > g.headBottom + .5) P.cut.push(`题目压到圆上${tag}`);
      // 宠物是答错以后来的，那时已经少了一个圆
      if (n === q.o.length - 1) P.circles = g.spots.map(s => ({ ...s, r: g.r }));
      g.spots.forEach((s, i) => { P.taps.push({ name: `第 ${i + 1} 个圆${tag}`, group: n, round: g.r, ...rect(s.x - g.r, s.y - g.r, g.r * 2, g.r * 2) }); const b = g.labels[i]; if (s.x - b.width / 2 < 0 || s.x + b.width / 2 > width) P.cut.push(`第 ${i + 1} 个圆${tag}：字出屏`); same(`第 ${i + 1} 个圆${tag}`, b.lines, q.o[i]); const k = b.lines.length, far = max(...b.lines.map((t, j) => Math.hypot(m(t, b.size) / 2, max(Math.abs(j - k / 2), Math.abs(j + 1 - k / 2)) * b.height / k))); if (Math.hypot(b.width / 2, b.height / 2) > g.r + b.size * .5 && far > g.r * .945 + .01) P.cut.push(`第 ${i + 1} 个圆${tag}：字出圆`); }); }
    P.pet = L.pets.dot(c, sh); P.keep = 144;
  } else if (kind === 'image') {
    const l = L.image(Array.from({ length: q.n }, () => 4 / 3), c); l.photos.forEach((p, i) => { P.taps.push({ name: `第 ${i + 1} 张`, ...p.bounds }); P.texts.push({ name: `第 ${i + 1} 张`, ...p.bounds }); });
    const ends = l.photos.map(p => p.bounds.y + p.bounds.height), foot = Math.max(...ends); P.box = () => ({ top: min(...l.photos.map(p => p.bounds.y)), bottom: foot, lowest: foot, gap: 8, two: true });
    P.pet = L.pets.image(l, sh); P.key = [l.photos[0].x, l.photos[0].y, l.photos[0].halfWidth, l.photos.at(-1).y]; P.keep = l.photos[0].halfHeight * 2 + 60;
  } else if (kind === 'spell') {
    const l = L.spell(q.slots, q.pool, c); l.tiles.forEach((t, i) => { P.taps.push({ name: `字块 ${i + 1}`, ...t }); P.texts.push({ name: `字块 ${i + 1}`, ...t }); });
    l.cells.forEach((x, i) => { if (x.isGap) P.taps.push({ name: `缺口 ${i + 1}`, ...x.frame }); }); P.texts.push({ name: '匾', ...l.board }); if (l.board.y + l.board.height > l.canvas.y + l.canvas.height + .5 || l.board.y < l.canvas.y - .5) P.cut.push('匾比画布高，被切掉'); if (l.board.width > width) P.cut.push('匾比屏幕宽');
    P.box = () => { const foot = max(...l.tiles.map(t => t.y + t.height)); return { top: l.sheet.y, bottom: foot, lowest: foot, gap: 8, two: true }; };
    P.pet = L.pets.spell(l, sh); P.key = [l.cells[0].frame.width, l.board.y, l.tiles[0].width, l.tiles[0].y]; P.font = l.cells[0].frame.width * .7; P.keep = l.sheet.height;
  } else if (kind === 'order') {
    const l = L.order(q.o, q.word, c); l.lines.forEach((s, i) => { const y = l.top + i * l.row, w = max(...s.map(t => m(t, l.fontSize))), h = s.length * l.lineHeight; P.taps.push({ name: `第 ${i + 1} 条`, ...rect(l.left, y, l.width, l.row) }); text(`第 ${i + 1} 条`, l.left + l.textX, y + (l.row - h) / 2, w, h); same(`第 ${i + 1} 条`, s, q.o[i]); if (h > l.row) P.cut.push(`第 ${i + 1} 条：字比条高`); if (l.textX + w > l.columnX - l.column / 2 + 14) P.cut.push(`第 ${i + 1} 条：字伸进大词那一栏`); });
    P.sag = 7; P.box = () => { const foot = l.top + l.height + 7 * (l.lines.length - 1); return { top: l.top, bottom: foot, lowest: foot, gap: 22 }; }; P.pet = L.pets.order(l, sh); P.font = l.fontSize; P.key = [l.fontSize, l.row, l.top, l.column]; P.keep = l.height + 20;
  } else if (kind === 'match') {
    const l = L.match(q.l, q.r, c); P.font = l.fontSize;
    const side = (cells, name, x, wide, texts) => cells.forEach((s, i) => { const y = l.top + i * l.row, h = s.lines.length * l.lineHeight; P.taps.push({ name: `${name} ${i + 1}`, ...rect(x, y, wide, l.row) }); text(`${name} ${i + 1}`, x + 17, y + (l.row - h) / 2, s.width, h); same(`${name} ${i + 1}`, s.lines, texts[i]); if (h > l.row) P.cut.push(`${name} ${i + 1}：字比条高`); if (s.width > l.columnWidth + l.fontSize * .8 + .01) P.cut.push(`${name} ${i + 1}：字比条宽`); });
    side(l.leftCells, '左', l.left, l.seam - l.left, q.l); side(l.rightCells, '右', l.seam, l.left + l.sheet + 17 - l.seam, q.r); P.pet = L.pets.match();
    P.own = n => L.matchYield(l, Math.round(min(44, n)), height); P.box = n => { const g = P.own(n), rows = max(q.l.length, q.r.length), last = max(l.rightCells.at(-1).lines.length, l.leftCells.length === rows ? l.leftCells.at(-1).lines.length : 0), top = l.top + g.y; return { top, bottom: top + rows * l.row * g.scale, lowest: top + ((rows - .5) * l.row + last * l.lineHeight / 2) * g.scale, gap: 20 }; }; P.base = l.top;
    P.key = [l.fontSize, l.row, l.top, l.seam]; P.keep = l.row * q.l.length + 24;
  } else if (kind === 'sorting') {
    const all = L.sorting(heads(q.b), q.o, { ...c, top: c.top + 43.5 }), l = L.seated(all), roll = new Roll(all); P.font = l.fontSize; P.limit = c.bottom;
    // 长纸：每一句走到它自己露出来的那个位置查一遍；叠不叠在纸上查；让位、宠物照纸走到底时露着的那几句查
    if (all.over > 0) all.rows.forEach((r, i) => { const s = roll.showing(r), y = r.top - s, h = r.bottom - r.top; if (y < all.top - .5 || y + h > all.view + .5) P.cut.push(`第 ${i + 1} 句：走到了也露不全`); if (i && r.top < all.rows[i - 1].bottom) P.cut.push(`第 ${i + 1} 句：和上一句叠了`); });
    // 点一句翻面：上下各收 8，矮的收到 44，两句都够得着时归近的（SortingBoard.up）
    l.rows.forEach((r, i) => { const on = !all.over || r.top >= l.top, lift = all.over ? l.over - roll.showing(all.rows[i]) : 0; const reach = max(8, (44 - (r.bottom - r.top)) / 2), a = i ? min(reach, l.space / 2) : reach, b = i < l.rows.length - 1 ? min(reach, l.space / 2) : reach; P.taps.push({ name: `第 ${i + 1} 句`, group: all.over ? i : undefined, ...rect(l.left, r.top - a + lift, l.right - l.left, r.bottom - r.top + a + b) }); if (on) text(`第 ${i + 1} 句`, l.middle - r.width / 2, r.top, r.width, r.bottom - r.top); same(`第 ${i + 1} 句`, r.lines, q.o[i]); });
    if (l.bottom > c.bottom + .5) P.cut.push('纸的下沿超出'); P.box = () => ({ top: l.top, bottom: l.bottom, lowest: l.rows.at(-1).bottom, gap: 8, two: true }); P.pet = L.pets.sorting(l, sh); P.key = [l.fontSize, l.top, all.rows[0].top, all.rows.at(-1).bottom]; P.keep = (all.over ? max(200, min(560, c.bottom - l.top)) : l.bottom - l.top) + 40;
    // 类名在最上面，左右各一块
    if (!all.over) P.texts.push({ name: '类名', ...rect(l.left, l.top + 19, l.right - l.left, l.headHeight - 28) });
  } else {
    const l = L.story(q.text, q.o, c); P.font = min(l.sizes.option, l.sizes.body);
    text('正文', 28, l.body.y, max(...l.body.widths), l.body.height); l.options.forEach((o, i) => { const h = max(44, o.height + 8); P.taps.push({ name: `第 ${i + 1} 句`, ...rect(18, o.y + o.height / 2 - h / 2, l.inner + 20, h) }); text(`第 ${i + 1} 句`, 28, o.y, max(...o.widths), o.height); if (max(...o.widths) > l.inner + 1) P.cut.push(`第 ${i + 1} 句：字出右边`); });
    P.keep = 200;
  }
  return P;
}

const overlap = (a, b) => ({ w: min(a.x + a.width, b.x + b.width) - max(a.x, b.x), h: min(a.y + a.height, b.y + b.height) - max(a.y, b.y) });
/// 查一页，返回毛病 [{ rule, what, by }]，by 是差多少点。
export function inspect(P) {
  const out = [], { sh } = P, say = (rule, what, by) => out.push({ rule, what, by: Math.round(by * 10) / 10 }), W = sh.width;
  for (const t of [...P.taps, ...P.texts]) {
    // 圆的边原型自己就出屏一点（三个圆时 390 宽出 4），看里面的字出没出，不看圆
    if (!t.round && (t.x < -.5 || t.x + t.width > W + .5)) say('出界', `${t.name} 左右出屏`, max(-t.x, t.x + t.width - W));
    if (t.y < P.top - .5) say('出界', `${t.name} 高过题的上沿`, P.top - t.y);
    if (t.y + t.height > P.limit + (P.kind === 'image' ? 3 : .5)) say('出界', `${t.name} 低过${P.limit === sh.height ? '屏幕底' : '题的下沿'}`, t.y + t.height - P.limit);
    if (t.y < sh.safeTop) say('灵动岛', `${t.name} 进了状态栏`, sh.safeTop - t.y);
  }
  if (!P.title.fits) say('切字', '题面缩到最小还放不下', 0);
  for (const s of P.cut) say('切字', s, 0);
  if (P.font && P.font < 11) say('字小', `最小的字 ${P.font.toFixed(1)} 号`, 11 - P.font);
  for (const t of P.taps) { const short = min(t.width, t.height); if (short < 44 - .05) say('点按', `${t.name} 只有 ${short.toFixed(1)}`, 44 - short); }
  const pairs = (a, label) => a.forEach((p, i) => a.slice(i + 1).forEach(q => { if (p.group !== q.group) return; if (p.round) { const d = p.round + q.round - Math.hypot(p.x - q.x, p.y - q.y); if (d > .5) say('重叠', `${p.name}和${q.name}${label}`, d); return; } const o = overlap(p, q); if (o.w > .5 && o.h > .5) say('重叠', `${p.name}和${q.name}${label}`, min(o.w, o.h)); }));
  pairs(P.taps, '点按区'); pairs(P.texts, '');
  // 外壳在题面底下 10 点写回应、提示，有几行写几行；题该让的让开以后再查：字和题叠不叠、题掉没掉出去、宠物盖没盖字
  const again = (rule, what, by) => { const old = out.find(o => o.rule === rule && o.what.replace(/（.*/, '') === what.replace(/（.*/, '')); if (!old) say(rule, what, by); else if (by > old.by) Object.assign(old, { what, by: Math.round(by * 10) / 10 }); };
  for (const n of P.hints ? [1, 2, 3] : []) { const top = P.hints(n), low = P.c.top + 10 + n * L.WORDS; if (low > top + .5) again('回应压字', `提示压在竹片上（${n} 行）`, low - top); }
  for (const n of P.box ? [0, 1, 2, 3, 4] : [0]) {
    const words = n * L.WORDS, b = P.box?.(words), own = P.own?.(words) ?? L.still, g = b ? L.yields(b, P.c.top, words, sh.height) : L.still, tag = `（话 ${n} 行）`;
    const put = t => { const y = v => b ? L.moved(g, P.own ? P.base + own.y + (v - P.base) * own.scale : v, b) : v; return { ...t, y: y(t.y), height: y(t.y + t.height) - y(t.y) }; }, texts = P.texts.map(put);
    if (n) { const box = rect(28, P.c.top + 10, W - 56, words); let deep = 0, who = ''; for (const t of texts) { const o = overlap(box, t); if (o.w > 1 && o.h > deep) { deep = o.h; who = t.name; } } if (deep > 2) again('回应压字', `回应压在${who}上${tag}`, deep); const foot = max(...texts.map(t => t.y + t.height)); if (foot > sh.height - 17.5 && (g.y || own.y)) again('出界', `让位以后掉到底下${tag}`, foot - sh.height + 18); }
    // 竹简、句号的话不写在这里，宠物照样来
    if (!P.pet || (!n && P.box)) continue;
    const p = L.petBox(L.placed(P.pet, P.kind, b, g, sh.height), sh); let deep = 0, who = '';
    if (P.circles) for (const o of P.circles) { const x = max(p.x, min(o.x, p.x + p.width)), y = max(p.y, min(o.y, p.y + p.height)), d = o.r - Math.hypot(x - o.x, y - o.y); if (d > deep) { deep = d; who = '圆'; } }
    else for (const t of texts) { const drop = P.sag ? P.sag * (Number(t.name.match(/\d+/)?.[0] || 1) - 1) : 0, o = overlap(p, { ...t, y: t.y + drop }), d = min(o.w, o.h); if (d > deep) { deep = d; who = t.name; } }
    if (deep > 4) again('宠物', `答错时压住${who}${tag}`, deep);   // 4 点以内是毛边
  }
  // 看回应：成品缩到最小五成，回应和「继续」都要露出来
  for (const reply of [0, 27, 120]) { const r = sh.reading({ width: W, height: P.keep }, reply), room = sh.height - (sh.safeBottom + 78) - r.replyTop, low = r.y + P.keep * r.scale; if (low > sh.buttonTop + .5) say('继续', '成品压到「继续」', low - sh.buttonTop); if (reply && room < min(reply, 60)) say('继续', `回应只剩 ${room.toFixed(0)} 高`, min(reply, 60) - room); }
  return out;
}
