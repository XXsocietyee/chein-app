// 版面验收：八种画面 × 四种宽 × 四种高 × 主题 × 短题和最长题，逐页查规矩。约三秒。
//   node check.mjs [--proto <chengyin 的 proto/dice-run 检出目录>] [--write] [--all]
// --write 重写 cases.json 和 XCTest 里的同一份；--all 把每一页的毛病都列出来；--proto 再拿原型的排版源码对一遍竹简。
// 数字由 layouts.mjs 这份镜像算，字宽用估的（中文一格、英文 0.55 格）。node 过了不等于 Swift 过了。
import fs from 'node:fs'; import path from 'node:path'; import crypto from 'node:crypto';
import * as L from './layouts.mjs'; import { page, inspect, KINDS, HEIGHTS, WIDTHS, REAL, SAMPLES } from './pages.mjs'; import { here, ui, logic, read, loc, line, tally } from './lib.mjs';
const has = n => process.argv.includes(n), arg = n => { const i = process.argv.indexOf(n); return i < 0 ? null : process.argv[i + 1]; };
const SRC = { text: 'Shared/QuestionText.swift', shell: 'Shell/ShellLayout.swift', pet: 'Shell/ShellPet.swift', bamboo: 'Choice/Bamboo/ChoiceBambooLayout.swift', dot: 'Choice/Dot/ChoiceDotLayout.swift', image: 'Image/ImageLayout.swift', spell: 'Spell/SpellLayout.swift', order: 'Order/OrderLayout.swift', match: 'Match/MatchLayout.swift', sorting: 'Sorting/SortingLayout.swift', story: 'Story/StoryChoiceLayout.swift' };
const src = k => path.join(logic, SRC[k]), print = k => { const s = read(src(k)); return s && crypto.createHash('sha256').update(s).digest('hex').slice(0, 12); };

// ---- 每种毛病改哪、怎么改
const FIX = {
  'bamboo 回应压字': ['bamboo', 'context.bottom - context.top - Self.cap * 2', '叠起来的那张从题面底下 28 点起、到屏底上 36 点止，有提示时起点改成 22 + 22 × 提示行数（原型 kinds/choice/kind.js:82），现在从 0 起、到 44 止；试算改完四种真机都不压'],
  'dot 宠物': ['pet', 'case .choice: QZPetSpot', '没有底部横条的屏（SE）题的下沿低了 24 点，宠物没跟着低：句号这版 bottom 再减 (screen - context.bottom - 44)'],
  'dot 字小': ['dot', 'z -= z <= least ? 0.5 : 1', '每次缩 1 点会从 9.9 跳到 8.9，越过下限 9.5：先夹到 least 再继续缩，写成 z = z > least ? max(least, z - 1) : z - 0.5'],
  'image 宠物': [path.join(logic, 'Image/ImageScene.swift'), 'sink: 50 - min(50', 'petSpot 默认图下面有 44 点空，SE 只有 20：加一个屏高参数，sink 再加 (44 - (screen - layout.bottom)) / 0.72，图底下露不出头就只露一点'],
  'match 字小': ['match', 'height = row - (context.look', '只在 SE 上，八条 26 字：10 号字一个不切。能接受就记着，不接受就把右边的条做成可以往上推着看'],
  'match 回应压字': ['match', 'let start = context.top + 46', '网页遇到两行回应时整张往下让（kinds/match/kind.js:150 的 place），App 没让；起点改 54 最省事'],
  'sorting 点按': [path.join(logic, 'Sorting/SortingBoard.swift'), 'f.last.y > $0.top - 8', '点一句翻面只收上下各 8 点，一行的句子只有 41：改成上下各 max(8, (44 - 行高) / 2)，两句都够得着时取近的'],
  'sorting 出界': ['sorting', 'size <= 8 { break }', '四类八句三十八字在 SE 上缩到 8 号还放不下，最后一句掉出去：类名左 2 行右 6 行占了 154 点。放不下时类名先从 15 缩到 12 号，省 25 点，够它回来'],
  'sorting 切字': ['sorting', 'bottom = y - space', '同「出界」，一起改'],
  'sorting 字小': ['sorting', 'size -= 0.5', 'SE、13 mini 8 号，15、16 是 9.5 号。类名缩小能还回来一点（试算多 50 点：13 mini 到 10，15、16 到 11.5），再大就要允许这一题上下推着看'],
  'sorting 宠物': [path.join(logic, 'Sorting/SortingMaterial.swift'), 'spot(bottom: Double', '同「出界」：纸的下沿收回来就不压了；SE 上再把 screen - 50 - bottom 允许到负数，宠物往下藏'],
};

// ---- 源码在不在、镜像过没过期
const saved = JSON.parse(read(path.join(here, 'cases.json')) || '{}'), prints = Object.fromEntries(Object.keys(SRC).map(k => [k, print(k)]));
for (const k in SRC) if (!prints[k]) line('未到', `排版源码 ${SRC[k]}`); else if (!has('--write') && saved.prints?.[k] !== prints[k]) line('不过', `镜像过期：${SRC[k]} 改过了`, '照新源码改 layouts.mjs，再 node check.mjs --write');
{ const s = read(path.join(logic, 'Shared/QuestionSamples.swift')), all = [SAMPLES.short.choice.o, SAMPLES.short.order.o, SAMPLES.short.match.l, SAMPLES.short.match.r, SAMPLES.short.sorting.o, SAMPLES.short.story.o, [SAMPLES.short.story.text, SAMPLES.long.story.text.slice(0, SAMPLES.long.story.text.length / 4)]].flat(), miss = all.filter(t => !s.includes(`"${t}"`)), sizes = ['many(6, "o", 42)', 'many(6, "s", 42)', 'many(6, "l", 26)', 'many(8, "r", 26)', 'many(4, "b", 12)', 'many(8, "i", 38)', 'many(4, "o", 42)'].filter(t => !s.includes(t)); line(miss.length + sizes.length ? '不过' : '过', '样例和 QZSamples 一致', [...miss, ...sizes].join('、')); }

// ---- 镜像对不对：竹简拿原型算出来的考题对（node/ChoiceBamboo/cases.json，期望值是原型跑出来的）
{ const truth = JSON.parse(read(path.join(here, '../ChoiceBamboo/cases.json'))).layouts; let far = 0; for (const x of truth) L.bamboo(x.texts, { look: 'paper', width: 390, top: x.top, bottom: x.bottom }).slats.forEach((s, i) => { far = Math.max(far, Math.abs(s.top - x.slats[i].top), Math.abs(s.extent - x.slats[i].extent)); if (s.lines.map(l => l.text).join('|') !== x.slats[i].lines.join('|')) far = 99; }); line(far < .01 ? '过' : '不过', '竹简的镜像和原型考题一样', `${truth.length} 组，最多差 ${far.toFixed(3)}`);
  const pets = JSON.parse(read(path.join(here, '../Order/cases.json'))).spots.filter(s => !s.reduced), off = pets.filter(s => { const p = L.pets.order({ top: s.top, height: s.height, width: 358, lines: Array(s.count) }, { height: 844 }); return p.right !== s.right || (s.sag === 7 * (s.count - 1) && p.bottom !== s.bottom); }); line(off.length ? '不过' : '过', '排序的宠物站位和原型考题一样', `${pets.length} 组`); }

// ---- 逐页查
const found = {}, cases = []; let pages = 0;
for (const kind in KINDS) {
  if (!prints[kind]) { line('未到', `${KINDS[kind][0]} 的版面`); continue; }
  let n = 0, font = 99, worst = {};
  for (const size of ['short', 'long']) for (const look of KINDS[kind][2]) for (const w of WIDTHS) for (const h in HEIGHTS) {
    const P = page(kind, size, look, w, +h), at = `${w}x${h}`; n++; pages++; if (P.font) font = Math.min(font, P.font);
    if (kind !== 'story' && REAL[at]) cases.push([kind, size, look, w, +h, +P.c.top.toFixed(4), +P.c.bottom.toFixed(4), ...P.key.map(v => +v.toFixed(4))]);
    for (const i of inspect(P)) { const f = found[`${kind} ${i.rule}`] ??= { n: 0, by: -1, real: new Set, at: new Set, sizes: new Set }; f.n++; f.sizes.add(size); f.at.add(h); if (REAL[at]) f.real.add(REAL[at]); if (i.by > f.by) { f.by = i.by; f.ex = `${at} ${look} ${size === 'short' ? '短题' : '最长题'}：${i.what}${i.by ? `，差 ${i.by} 点` : ''}`; } worst[i.rule] = 1; if (has('--all')) console.log(`   ${kind} ${size} ${look} ${at} ${i.rule} ${i.what} ${i.by}`); }
  }
  const rules = Object.keys(worst); line(rules.length ? '不过' : '过', `${KINDS[kind][0]} ${n} 页`, `最小字 ${font === 99 ? '无' : +font.toFixed(1)}${rules.length ? '；' + rules.join('、') : '，不出界、不重叠、够点、不进灵动岛、宠物和「继续」不压'}`);
}
if (Object.keys(found).length) console.log('\n毛病（按题）：');
for (const k in found) { const f = found[k], [file, needle, how] = FIX[k] || []; console.log(`- ${KINDS[k.split(' ')[0]][0]} ${k.split(' ')[1]}：${f.ex}。共 ${f.n} 处，真机上：${[...f.real].join('、') || '无（只在拼出来的宽高上）'}\n    ${file ? loc(SRC[file] ? src(file) : file, needle) : '改法还没写'} · ${how || ''}`); }

// ---- 考题：node 和 XCTest 同一份
const json = JSON.stringify({ prints, cases, known: Object.keys(found).sort() }), swift = `// 由 CheinUI/Checks/questions/node/AcceptLayout/check.mjs --write 生成，不手改。和那里的 cases.json 是同一份。\nenum AcceptLayoutCases {\n    static let json = #"""\n${json}\n"""#\n}\n`, xct = path.join(ui, 'StoryRunLogic/Tests/SRQuestionsTests/AcceptLayout/AcceptLayoutCases.swift');
if (has('--write')) { fs.writeFileSync(path.join(here, 'cases.json'), json + '\n'); fs.mkdirSync(path.dirname(xct), { recursive: true }); fs.writeFileSync(xct, swift); }
line(read(path.join(here, 'cases.json'))?.trim() === json && read(xct) === swift ? '过' : '不过', 'cases.json、XCTest 里的考题和现在算的一样', `${cases.length} 题`);

// ---- 查得出坏样本吗：故意改坏，每条规矩都要报
{ const make = () => page('match', 'short', 'paper', 393, 852), rules = P => new Set(inspect(P).map(i => i.rule)), bad = { 出界: P => { P.taps[0].y = 900; }, 重叠: P => { P.taps[1].y = P.taps[0].y; }, 点按: P => { P.taps[0].height = 40; }, 灵动岛: P => { P.texts[0].y = 20; }, 宠物: P => { P.texts.at(-1).y = 810; P.texts.at(-1).x = 280; P.limit = 852; }, 继续: P => { P.keep = 1600; }, 切字: P => { P.cut.push('坏样本'); }, 字小: P => { P.font = 9; }, 回应压字: P => { P.texts[0].y = P.c.top + 20; } }, miss = Object.keys(bad).filter(r => { const P = make(); bad[r](P); return !rules(P).has(r); }); line(miss.length || rules(make()).size ? '不过' : '过', '九条规矩都抓得到坏样本', miss.join('、')); }

if (arg('--proto')) { const k = read(path.join(arg('--proto'), 'proto/kinds/choice/kind.js')); line(k?.includes('x.y0 + (hl ? 22 + hl * 22 : 28), bot = JN.H - 36') ? '过' : '不过', '原型竹简的上下沿还是 28 和 36（毛病里引的那行）'); }
console.log(`\n版面：${pages} 页；过 ${tally.过}，不过 ${tally.不过}，未到 ${tally.未到}`); process.exitCode = tally.不过 ? 1 : 0;
