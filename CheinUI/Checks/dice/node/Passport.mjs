// 护照每一面放什么、摆在哪：把 Passport/Logic 里的 SRPassportBook、SRPassportPlaces 原样取出来跑，看面数、每一站出现几次、东西出没出边、字放不放得下、有没有一面是空的。不等于 Swift 编过、画过。
// 用法：node CheinUI/Checks/dice/node/Passport.mjs [--draw] [--model 小程序的 run-passport/model.js]
//   --draw 照算出来的框画 passport/pages.jpg；--model 拿小程序排页的函数重新记一遍 vectors/PassportPages.json
import fs from 'node:fs'; import assert from 'node:assert/strict'; import {fileURLToPath} from 'node:url'; import {createRequire} from 'node:module'; import {load, lend} from './swift.mjs';
const at = p => fileURLToPath(new URL(p, import.meta.url)), src = n => fs.readFileSync(at('../../../Sources/L22StoryRun/Passport/' + n + '.swift'), 'utf8'), need = createRequire(import.meta.url), VEC = at('../vectors/PassportPages.json');
const env = {...lend(), Double: x => x, $: {up: 'up', down: 'down'}, SRPassportScript: {first: -6, last: 3}};
Object.defineProperty(Number.prototype, 'rounded', {value: function (way) { const v = Number(this); return way === 'up' || way === env.$.up ? Math.ceil(v) : way ? Math.floor(v) : Math.round(v); }, configurable: true});
const book = src('Logic/SRPassportBook'), places = src('Logic/SRPassportPlaces');
for (const n of ['SRPassportSide', 'SRPassportBook']) env[n] = load(book, n, env);
for (const n of ['SRPassportBox', 'SRPassportStopPlace', 'SRPassportLineDot', 'SRPassportLine', 'SRPassportNotes', 'SRPassportLines', 'SRPassportPlaces']) env[n] = load(places, n, env);
const Book = n => env.SRPassportBook({stops: n}), P = env.SRPassportPlaces;

/* ---- 排页，和小程序 model.js 的 spreads 对数 ---- */
const at2 = process.argv.indexOf('--model');
if (at2 > 0) {
  const text = fs.readFileSync(process.argv[at2 + 1], 'utf8'), a = text.indexOf('function spreads('), body = text.slice(a, text.indexOf('\n}\n', a) + 2), spreads = new Function(body + '; return spreads;')();
  fs.writeFileSync(VEC, JSON.stringify({from: '小程序 run-passport/model.js 的 spreads，n 从 0 到 24', pages: Array.from({length: 25}, (_, n) => spreads(Array.from({length: n}, (_, i) => i)).flatMap(p => [p.up, p.down]).map(f => [f.stops, f.wide]))}) + '\n');
}
const want = JSON.parse(fs.readFileSync(VEC, 'utf8')).pages;
for (let n = 0; n <= 24; n++) {
  const all = env.SRPassportBook.arrange(n), flat = all.map(s => [s.stops, s.isWide]); assert.deepEqual(flat, want[n], n + ' 站和小程序不一样');
  assert.equal(all.length, n === 0 ? 0 : n <= 8 ? n + n % 2 : 2 * Math.ceil(n / 4)); assert.equal(all.length % 2, 0);
  const seen = all.filter((s, i) => !(s.isWide && i % 2)).flatMap(s => s.stops); assert.deepEqual(seen, Array.from({length: n}, (_, i) => i), n + ' 站：漏了或者重了');
  const b = Book(n + 1), faces = v => [b.face(v, {low: false}), b.face(v, {low: true})];
  assert.equal(b.count, (all.length || 2) + 4); assert.equal(b.turns.length, all.length / 2 + 2);
  if (n) assert.deepEqual(b.turns.flatMap(faces), Array.from({length: b.count}, (_, i) => i), '手翻从头到尾，一面不漏');
  for (let v = -6; v <= 3; v++) for (const f of faces(v)) { assert(f >= 0 && f < b.count); assert.equal(b.isSeal(f), v === 0); assert.equal(b.isTally(f), v === 3); }
  // 一秒半以内要用的全备着，也不超过四张纸
  const need_ = new Set([-6, -5, -4, -3, -2, -1, 0].flatMap(faces)); assert(need_.size <= 8, `${n} 站开场要 ${need_.size} 面`); assert(new Set([0, 1, 2, 3].flatMap(faces)).size <= 8);
  assert.deepEqual(faces(-6).map(f => b.isRough(f)), [false, false]);
}

/* ---- 每一面 ---- */
const one = c => c.charCodeAt(0) > 127 || 'MW@%mw'.includes(c) ? 1 : .68, stuck = c => '，。、！？…；：」』）》,.!?;:)'.includes(c);
const type = (text, b, most, lead = 1.2) => { const s = [...text], r = P.set(s.map(one), {stuck: s.map(stuck), width: b.width, height: b.height, most, lead}); let i = 0; const rows = r.rows.map(n => s.slice(i, i += n).join('')); assert.equal(rows.join(''), text, '字少了'); return {...b, size: r.size, rows, lead}; };
const NAME = ['旧书店', '失物招领处', '老钟楼', '江边码头', '三号仓库', '邮局', '电车站', '照相馆', '面馆', '修表铺', '灯塔', '尽头的长椅'], LONG = '很久以前关门的临街旧书店', THING = ['雨伞', '铜钥匙', '半张船票', '录音机', '旧怀表', '饭盒', '手电筒', '明信片', '火柴盒', '一只手套', '玻璃弹珠', '车站寄存牌'], SAID = '他把那只箱子推了回来，说这些年一直有人在等，灯没有关，门也没有锁，只是没有人再从江那边走过来，直到今天傍晚的这一班船。';
const CLUE = '录音机底下压着半张船票，日期是十一年前的今天。';
const player = o => ({name: '', stops: 8, long: false, images: 'mine', items: 5, bare: false, clue: true, dice: 3, said: true, time: true, ...o});
const PLAYERS = [player({name: '什么都有'}), player({name: '什么都没拍', images: 'theme'}), player({name: '没有东西', items: 0}), player({name: '没有线索', clue: false}), player({name: '没有结局名', said: false}), player({name: '1 站', stops: 1}), player({name: '2 站', stops: 2}), player({name: '9 站', stops: 9}), player({name: '10 站', stops: 10}), player({name: '12 站', stops: 12, items: 12}), player({name: '名字很长', stops: 12, long: true, items: 12, images: 'theme'}), player({name: '没有骰子', dice: 0}), player({name: '只有线索', dice: 0, said: false, items: 0}), player({name: '全都没有', stops: 0, images: null, items: 0, clue: false, dice: 0, said: false, time: false}), player({name: '一站，别的都没有', stops: 1, images: null, items: 0, clue: false, dice: 0, said: false, time: false}), player({name: '24 站', stops: 24, long: true})];
/** 一面上有什么：picture、text、stamp、dot、die。和四套画的时候用的是同一份框 */
function side(p, b, i, W, H) {
  const out = [], names = Array.from({length: p.stops}, (_, i) => p.long ? LONG : NAME[i % 12]), title = '最后一件失物', nameOf = s => s < 0 ? title : names[s], low = i % 2 === 1;
  const line = () => { const all = p.stops ? names : [title], g = P.line(all.length, {longest: Math.max(...all.map(n => [...n].reduce((a, c) => a + one(c), 0))), hasPicture: p.stops > 0, width: W, height: H}); out.push({kind: 'line', points: g.bends}); g.dots.forEach((d, k) => { out.push({kind: 'dot', ...d}); out.push({kind: 'text', ...type(all[k], d.name, g.most), mid: 1}); }); if (g.picture) out.push({kind: 'picture', ...g.picture, of: names.length - 1}); if (g.caption) out.push({kind: 'text', ...type(all.at(-1), g.caption, W * .045), mid: 1});
    if (g.picture) { const e = g.bends.at(-1); assert.equal(e.x, g.picture.x, '线头没碰到图'); assert(e.y >= g.picture.y && e.y <= g.picture.y + g.picture.height, `线头落在图外面 ${p.name}`); } };
  if (i < b.front.length) for (const q of P.stops(b.front[i], {low, timed: b.front[i].stops.map(() => p.time), width: W, height: H})) {
    if (q.picture) out.push({kind: 'picture', ...(p.images ? P.bleed(q.picture, b.front[i], {width: W, height: H}) : q.picture), of: q.stop}); if (q.name) out.push({kind: 'text', ...type(nameOf(q.stop), q.name, q.most)}); if (q.time) out.push({kind: 'text', ...type('14:05', q.time, W * .034)}); if (q.stamp) out.push({kind: 'stamp', ...q.stamp, turn: q.turn, text: nameOf(q.stop)});
  } else if (b.isSeal(i)) {
    if (low) out.push({kind: 'text', ...type(nameOf(p.stops - 1), {x: W * .045, y: H * .2, width: W * .37, height: H * .5}, W * .071)}, {kind: 'stamp', x: W * .458, y: H * .455 - W * .225, width: W * .45, height: W * .45, turn: 0, text: nameOf(p.stops - 1)});
    else if (p.images === 'mine' && p.stops) for (let k = 0; k < Math.min(2, p.stops); k++) out.push({kind: 'picture', x: W * [.007, .572][k], y: H - W * (.405 + .255) , width: W * .4, height: W * .51, of: k, thing: true}); else line();
  } else if (!low) {
    if (p.items) P.items(p.items, {width: W, height: H}).forEach((q, k) => out.push(k % 2 ? {kind: 'tag', ...type(p.long ? '一只写了名字的旧皮箱' : THING[k % 12], (b => ({...b, x: q.x + b.x, y: q.y + b.y}))(P.label({width: q.width, height: q.height})), q.height * .28), box: q} : {kind: 'picture', x: q.x + (q.width - q.height) / 2, y: q.y, width: q.height, height: q.height, item: 1}));
    else if (p.images) out.push({kind: 'picture', x: W * .1, y: W * .06, width: W * .8, height: H - W * .12, stamps: p.stops}); else line();
  } else {
    const said = p.said ? SAID : p.clue || p.dice ? '' : title, g = P.notes({hasClue: p.clue, dice: p.dice, hasSaid: !!said, width: W, height: H});
    if (g.slip) { out.push({kind: 'slip', ...g.slip}); out.push({kind: 'text', ...type(CLUE, {x: g.slip.x + W * .04, y: g.slip.y + W * .03, width: g.slip.width - W * .08, height: g.slip.height - W * .06}, W * .043, 1.45), on: 'slip'}); }
    g.dice.forEach((d, k) => out.push({kind: 'die', ...d, value: [12, 20, 17][k]})); if (g.said) out.push({kind: 'text', ...type(said, g.said, W * .05, 1.4)});
  }
  return out;
}
const hits = (a, b) => a.x + .01 < b.x + b.width && b.x + .01 < a.x + a.width && a.y + .01 < b.y + b.height && b.y + .01 < a.y + a.height;
let sides = 0, least = 1; const pageOf = (sw, sh) => Math.max(1, Math.min(sw * .92, (sh - 158) / (2 / 1.63 + .1)));
for (const [sw, sh] of [[320, 568], [320, 693], [390, 844], [430, 932]]) for (const p of PLAYERS) {
  const W = pageOf(sw, sh), H = W / 1.63, b = Book(p.stops);
  for (let i = 0; i < b.count; i++) {
    const all = side(p, b, i, W, H), tag = `${p.name} 第 ${i} 面 宽 ${sw}`; sides++;
    assert(all.some(q => q.kind !== 'line'), tag + '：只有底纹');
    for (const q of all.filter(q => q.kind !== 'line' && q.kind !== 'dot' && !q.thing)) {
      const r = q.box || q; assert(r.width > 0 && r.height > 0, tag + ' ' + q.kind); assert(r.x >= -.01 && r.y >= -.01 && r.x + r.width <= W + .01 && r.y + r.height <= H + .01, `${tag} ${q.kind} 出边`);
      if (q.rows) { least = Math.min(least, q.size / W); assert(q.size >= P.least * W - 1e-6, `${tag} 字太小 ${(q.size / W).toFixed(4)} ${q.rows}`); assert(q.rows.every(t => [...t].reduce((a, c) => a + one(c), 0) * q.size <= q.width + .01) && q.rows.length * q.lead * q.size <= q.height + .01, tag + ' 字放不下'); }
    }
    const solid = all.filter(q => ['text', 'tag', 'picture', 'stamp', 'die'].includes(q.kind) && !q.thing);
    if (!b.isSeal(i) || i % 2 === 0) solid.forEach((q, j) => solid.slice(j + 1).forEach(r => { if (q.kind === 'die' && r.kind === 'die') return; assert(!hits(q.box || q, r.box || r), `${tag}：${q.kind} 压到 ${r.kind}`); }));
    // 线不从名字上穿过去
    const line = all.find(q => q.kind === 'line'); if (line) for (let k = 1; k < line.points.length; k++) { const a = line.points[k - 1], c = line.points[k], s = {x: Math.min(a.x, c.x), y: Math.min(a.y, c.y), width: Math.abs(a.x - c.x), height: Math.abs(a.y - c.y)}; for (const t of all.filter(q => q.kind === 'text')) assert(!hits(s, t), tag + '：线穿过名字'); }
  }
}

/* ---- 示意图 ---- */
if (process.argv.includes('--draw')) {
  const {chromium} = need('playwright'), W = 359, H = W / 1.63, sheet = [0, 1, 5, 9, 10, 13].map(i => PLAYERS[i]), svg = q => {
    const text = (rows, x, y, size, lead, anchor = 'start') => rows.map((t, i) => `<text x="${x}" y="${y + (i - (rows.length - 1) / 2) * size * lead + size * .36}" font-size="${size}" text-anchor="${anchor}">${t}</text>`).join('');
    if (q.kind === 'line') return `<polyline points="${q.points.map(p => p.x + ',' + p.y).join(' ')}" fill="none" stroke="#2b3aa8" stroke-width="1.4"/>`; if (q.kind === 'dot') return `<circle cx="${q.x}" cy="${q.y}" r="3.2" fill="#2b3aa8"/>`;
    if (q.kind === 'picture') return `<rect x="${q.x}" y="${q.y}" width="${q.width}" height="${q.height}" fill="${q.item ? '#c9b98f' : '#9fb7c9'}"/><path d="M${q.x} ${q.y + q.height}l${q.width * .35} ${-q.height * .5}l${q.width * .25} ${q.height * .3}l${q.width * .15} ${-q.height * .15}l${q.width * .25} ${q.height * .35}z" fill="#0003"/>${q.stamps ? text([`各站的图 × ${q.stamps}`], q.x + q.width / 2, q.y + q.height / 2, 16, 1, 'middle') : ''}`;
    if (q.kind === 'stamp') { const r = q.width / 2 * .96, x = q.x + q.width / 2, y = q.y + q.height / 2; return `<g transform="rotate(${q.turn * 57.3} ${x} ${y})" fill="none" stroke="#b01d17" stroke-width="${r * .05}"><circle cx="${x}" cy="${y}" r="${r}"/><circle cx="${x}" cy="${y}" r="${r * .72}" stroke-width=".8"/><g stroke="none" fill="#b01d17">${text([q.text], x, y, Math.min(r * .4, r * 1.25 / [...q.text].length), 1, 'middle')}</g></g>`; }
    if (q.kind === 'die') { const x = q.x + q.width / 2, y = q.y + q.height / 2, z = q.width * .43; return `<polygon points="${[...Array(6)].map((_, i) => [x + Math.cos(i / 6 * 6.2832 - 1.5708) * z, y + Math.sin(i / 6 * 6.2832 - 1.5708) * z]).join(' ')}" fill="#eceffb" stroke="#1f2daa" stroke-width="1.6"/>${text([q.value], x, y, z * .8, 1, 'middle')}`; }
    if (q.kind === 'slip') return `<rect x="${q.x}" y="${q.y}" width="${q.width}" height="${q.height}" fill="#f0e7cf" stroke="#c9b98f"/>`;
    if (q.kind === 'tag') return `<rect x="${q.box.x}" y="${q.box.y}" width="${q.box.width}" height="${q.box.height}" rx="4" fill="#fbf6e6" stroke="#8a6b3a"/>${text(q.rows, q.x + q.width / 2, q.y + q.height / 2, q.size, q.lead, 'middle')}`;
    return q.mid ? text(q.rows, q.x + q.width / 2, q.y + q.height / 2, q.size, q.lead, 'middle') : text(q.rows, q.x, q.y + q.height / 2, q.size, q.lead);
  };
  const html = `<style>body{margin:16px;font-family:"Noto Sans CJK SC","WenQuanYi Zen Hei",sans-serif;background:#333;color:#fff;width:1500px}h3{margin:10px 0 4px;font-size:15px}.r{display:flex;flex-wrap:wrap;gap:8px}figure{margin:0}figcaption{font-size:10px;opacity:.7}svg{background:#e9ebf7;display:block}</style>` + sheet.map(p => { const b = Book(p.stops), order = p.stops > 1 ? b.turns.flatMap(v => [b.face(v, {low: false}), b.face(v, {low: true})]) : Array.from({length: b.count}, (_, i) => i); return `<h3>${p.name}</h3><div class="r">` + order.map(i => `<figure><svg width="178" height="${178 / 1.63}" viewBox="0 0 ${W} ${H}">${side(p, b, i, W, H).map(svg).join('')}</svg><figcaption>${b.isSeal(i) ? '盖章' : b.isTally(i) ? '清点' : p.stops > 1 ? '各站' : '开场连翻'} · ${i % 2 ? '下' : '上'}</figcaption></figure>`).join('') + '</div>'; }).join('');
  fs.mkdirSync(at('../passport'), {recursive: true}); const browser = await chromium.launch(), page = await browser.newPage({viewport: {width: 1532, height: 800}}); await page.setContent(html); await page.screenshot({path: at('../passport/pages.jpg'), type: 'jpeg', quality: 72, fullPage: true}); await browser.close();
}
console.log(`排页 0 到 24 站和小程序一样；${PLAYERS.length} 种玩家 × 4 种屏，${sides} 面没有一面是空的，字不出边、不互相压；最小的字是页宽的 ${least.toFixed(4)}`);
