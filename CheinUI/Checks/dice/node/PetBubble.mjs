// 宠物气泡四套料的 node 版：从 Swift 源码里读数，和网页那一组（ref/bubble.json）逐项对，再算对比、切数字、查源码里没有别的白底气泡。
// 它验的是数和写法，不等于 Swift 编译或测试通过。
// 用法：node CheinUI/Checks/dice/node/PetBubble.mjs [网页的 proto/run/src/bubble.css]。给了 css 就先核对 ref/bubble.json 和它一样。
import fs from 'node:fs'; import path from 'node:path'; import assert from 'node:assert/strict'; import {fileURLToPath} from 'node:url';
const at = p => fileURLToPath(new URL(p, import.meta.url)), read = p => fs.readFileSync(p, 'utf8'), SRC = at('../../../Sources/L22StoryRun/');
const ref = JSON.parse(read(at('../ref/bubble.json'))), LOOKS = ['stardust', 'paper', 'survival', 'cyber'], tone = read(SRC + 'Pet/Body/Logic/SRPetBubbleTone.swift'), skin = read(SRC + 'Pet/Body/SRPetBubbleSkin.swift');
let passed = 0; const test = (name, run) => { const note = run(); passed++; console.log('过 ' + name + (note ? '：' + note : '')); };
const rgb = h => { h = h.replace('#', ''); if (h.length === 3) h = [...h].map(c => c + c).join(''); return [0, 2, 4].map(i => parseInt(h.slice(i, i + 2), 16)); };
const mix = (a, b, t) => a.map((x, i) => x + (b[i] - x) * t), lum = c => { const f = v => (v /= 255) <= .04 ? v / 12.92 : ((v + .055) / 1.055) ** 2.4; return .2126 * f(c[0]) + .7152 * f(c[1]) + .0722 * f(c[2]); };
const contrast = (a, b) => { const [x, y] = [lum(a), lum(b)]; return (Math.max(x, y) + .05) / (Math.min(x, y) + .05); };

/* ---- 从 Swift 里读 ---- */
const cell = look => { const m = new RegExp(`case \\.${look}: // [^\\n]*\\n([\\s\\S]*?)(?=\\n        (?:case \\.|\\}))`).exec(tone); assert.ok(m, look); return m[1]; };
const wash = t => { const m = /Wash\(color: (?:c\("(#\w+)"\)|\.init\((\d+), (\d+), (\d+)\))(?:, alpha: ([\d.]+))?\)/.exec(t); return m && {c: m[1] ? rgb(m[1]) : [+m[2], +m[3], +m[4]], a: +(m[5] ?? 1)}; };
const swift = Object.fromEntries(LOOKS.map(l => { const t = cell(l), hex = k => rgb(new RegExp(`${k}: c\\("(#\\w+)"\\)`).exec(t)[1]), w = k => { const i = t.indexOf(k + ': Wash'); return i < 0 ? null : wash(t.slice(i)); };
  return [l, {top: hex('top'), low: hex('low'), rim: w('rim'), ink: hex('ink'), number: hex('number'), mineBack: hex('mineBack'), mineInk: hex('mineInk'), mineRim: hex('mineRim'), fleck: w('fleck'), rust: w('rust'), bare: /bare: c\("(#\w+)"\)/.exec(t)?.[1]}]; }));
const body = name => { const i = tone.indexOf('func ' + name); return tone.slice(i, tone.indexOf('\n    }', i)); };

if (process.argv[2]) test('ref/bubble.json 和网页 bubble.css 一样', () => {
  const css = read(process.argv[2]), K = {top: 'bb1', low: 'bb2', rim: 'bbe', ink: 'bbt', number: 'bbn', mineBack: 'bbm', mineInk: 'bbmt', mineRim: 'bbme', outer: 'bbo'}; let n = 0;
  for (const l of LOOKS) { const block = new RegExp(l === 'stardust' ? '\\.phone\\{([^}]*)\\}' : `\\.phone\\[data-look=${l}\\]\\{(--bb1[^}]*)\\}`).exec(css)[1];
    for (const [k, v] of Object.entries(K)) { const web = new RegExp(`--${v}:((?:[^;(]|\\([^)]*\\))+)`).exec(block)[1]; assert.equal(ref[l][k], web, l + ' ' + k); n++; } }
  for (const s of ref.inCss) { assert.ok(css.includes(s), '网页里没有 ' + s); n++; } return n + ' 项'; });
test('颜色逐项和网页一样', () => { let n = 0;
  for (const l of LOOKS) { const s = swift[l], w = ref[l]; for (const k of ['top', 'low', 'ink', 'number', 'mineBack', 'mineInk', 'mineRim']) { assert.deepEqual(s[k], rgb(w[k]), l + ' ' + k); n++; }
    const r = /rgba\((\d+),(\d+),(\d+),([\d.]+)\)/.exec(w.rim); assert.deepEqual(s.rim, r ? {c: [+r[1], +r[2], +r[3]], a: +r[4]} : {c: rgb(w.rim), a: 1}, l + ' 边'); n++; }
  assert.deepEqual(swift.paper.fleck.c, rgb(ref.paper.fleck)); assert.deepEqual(swift.survival.fleck, {c: rgb(ref.survival.fleck), a: ref.survival.fleckAlpha}); assert.deepEqual(swift.survival.rust, {c: rgb(ref.survival.rust), a: ref.survival.rustAlpha}); assert.equal(swift.survival.bare, ref.survival.bare); return n + 4 + ' 项'; });
test('影子和边上几圈和网页一样', () => { let n = 0; const casts = body('casts'), rings = body('rings'), part = (t, l) => t.slice(t.indexOf(`case .${l}?`)).split('\n        case .')[0];
  for (const l of LOOKS) for (const m of ref[l].outer.matchAll(/0 (\d+)(?:px)? (\d+)(?:px)? ?(\d+px)? ?rgba\((\d+),(\d+),(\d+),([\d.]+)\)/g)) { const [, y, blur, spread, r, g, b, a] = m, al = String(+a);
    if (spread) { assert.ok(part(rings, l).includes(`.init(${r}, ${g}, ${b}), alpha: ${al}), from: -${parseInt(spread)}, to: 0`), `${l} 圈 ${m[0]}`); }
    else assert.ok(part(casts, l).includes(`dark(${al}, ${blur}, ${y}${r + g + b === '000' ? '' : `, .init(${r}, ${g}, ${b})`})`), `${l} 影子 ${m[0]}`); n++; }
  assert.ok(tone.includes('isActive ? "#c9b800" : "#1fa6c6"') && rings.includes('#fffbd0') && /from: 0, to: 2\.5\)/.test(rings) && rings.includes('from: 0, to: 1.5') && (rings.match(/from: -2\.5, to: 0/g) || []).length === 2); return n + 5 + ' 项'; });

/* 每种配色的天和地，从 SRGroundTone 里读 */
const ground = read(SRC + 'Pet/Ground/Logic/SRGroundTone.swift'), cells = [...ground.matchAll(/case \(\.(\w+), \.(\w+)\): return Cell\(sky: "(#\w+)", ground: "(#\w+)"/g)].map(m => ({look: m[1], palette: m[2], backs: [m[3], m[4]].map(rgb)}));
/* 读 shine：平时、能点的 */
const shine = (l, on) => { const t = body('shine'), i = t.indexOf(`case .${l}?`); if (i < 0) return null; const both = [...t.slice(i).split('\n')[0].matchAll(/Wash\(color: (\.white|\.init\((\d+), (\d+), (\d+)\)), alpha: ([\d.]+)\)/g)].map(m => ({c: m[1] === '.white' ? [255, 255, 255] : [+m[2], +m[3], +m[4]], a: +m[5]})); assert.equal(both.length, 2); return both[on ? 0 : 1]; };
test('对比：四套 × 五种配色 × 浅深 × 能点不能点，字和数字都 ≥ 4.5', () => { assert.equal(cells.length, 20); let low = 99, where = '', n = 0; const table = {};
  for (const {look, palette, backs} of cells) for (const back of [...backs, [255, 255, 255], [0, 0, 0]]) for (const on of [false, true]) { const s = swift[look], all = [s.top, s.low], g = shine(look, on); if (g) all.push(mix(s.top, g.c, g.a)); for (const w of [s.fleck, s.rust]) if (w) all.push(mix(s.top, w.c, w.a), mix(s.low, w.c, w.a));
    // 底是实的，后面是什么颜色都透不上来
    for (const k of ['ink', 'number']) for (const p of all) { const c = contrast(s[k], mix(back, p, 1)); n++; if (c < low) { low = c; where = `${look} ${k}${on ? ' 能点' : ''}`; } table[look] ??= {}; table[look][k] = Math.min(table[look][k] ?? 99, c); assert.ok(c >= 4.5, `${look} ${palette} ${k} ${c.toFixed(2)}`); }
    const m = contrast(s.mineInk, s.mineBack); table[look].mine = m; assert.ok(m >= 4.5, look + ' 玩家那边 ' + m); }
  console.log('   ' + LOOKS.map(l => `${l} 字 ${table[l].ink.toFixed(1)} 数字 ${table[l].number.toFixed(1)} 玩家 ${table[l].mine.toFixed(1)}`).join('；')); return `${n} 次，最低 ${low.toFixed(2)}（${where}）`; });
test('和后面分得开：每种配色的天和地前面，底或边至少差 2 倍', () => { let low = 99, where = ''; for (const {look, palette, backs} of cells) for (const b of backs) { const s = swift[look], c = Math.max(contrast(mix(s.low, s.rim.c, s.rim.a), b), contrast(s.low, b)); if (c < low) { low = c; where = look + ' ' + palette; } assert.ok(c >= 2, `${look} ${palette} ${c}`); } return `最低 ${low.toFixed(1)}（${where}）`; });

const cut = t => { const all = [...t], out = [], digit = c => c >= '0' && c <= '9'; all.forEach((c, i) => { const z = out.at(-1), last = !!z?.n, dot = c === '.' && last && i + 1 < all.length && digit(all[i + 1]) && !z.t.includes('.'), n = digit(c) || dot; if (!z || last !== n) out.push({t: c, n}); else z.t += c; }); return out; };
test('数字切得和网页一样，拼回去一字不差', () => { const web = s => s.split(/(\d+(?:\.\d+)?)/).filter(Boolean).map(t => ({t, n: /^\d/.test(t)})), all = ['掷到 11', '12 比 11', '3 点', '没有数字', '', '7', '还有 1.5 公里。', '第一行 3\n第二行 45！', '3.', '1.2.3'];
  for (const s of all) { assert.deepEqual(cut(s), web(s), s); assert.equal(cut(s).map(x => x.t).join(''), s); } assert.deepEqual(cut('12 比 11').filter(x => x.n).map(x => x.t), ['12', '11']); return all.length + ' 句'; });

/* ---- 源码 ---- */
const walk = d => fs.readdirSync(d, {withFileTypes: true}).flatMap(e => e.isDirectory() ? walk(path.join(d, e.name)) : e.name.endsWith('.swift') ? [path.join(d, e.name)] : []);
test('宠物说话的地方没有别处写死的白底', () => { const files = [...walk(SRC + 'Pet'), ...walk(SRC + 'Heal'), SRC + 'Questions/Shell/QZPetSay.swift', SRC + 'Story/Front/StoryGreetCard.swift'].filter(f => !/SRPetBubbleSkin|Previews/.test(f)); let n = 0;
  for (const f of files) { const s = read(f).replace(/\/\/[^\n]*/g, ''); n++; for (const bad of [/\.background\(\.white/, /Color\(white: 0\.0(7|67)\)\)\.fixedSize/, /RoundedRectangle\([^\n]*\)\.fill\(\.white\)/, /shape\([^\n]*\)\.fill\(\.white\)/, /bubbleFill/, /colors\.panel\.color, in: RoundedRectangle\(cornerRadius: 18/]) assert.ok(!bad.test(s), path.basename(f) + ' ' + bad); }
  for (const f of ['Pet/Body/SRPetController.swift', 'Pet/Body/SRPetVisitView.swift', 'Pet/Mode/SRPetModeView.swift', 'Pet/Play/SRPetPlayView.swift', 'Questions/Shell/QZPetSay.swift', 'Story/Front/StoryGreetCard.swift']) assert.ok(read(SRC + f).includes('SRPetBubblePlate(tone: tone'), f); return n + ' 个文件'; });
test('没开掷骰用旧样子：默认是白底黑字，只有掷骰那一局换', () => { const L19 = at('../../../Sources/L19Games/');
  assert.ok(skin.includes('static let defaultValue = SRPetBubbleTone.plain')); assert.match(tone, /static let plain = SRPetBubbleTone\(look: nil, top: \.white, low: \.white,[^\n]*ink: \.init\(hex: "#111111"\)/);
  assert.ok(!/petBubbles\(|srPetBubble/.test(read(L19 + 'L19QuestionPage.swift') + read(L19 + 'L19LivePlay.swift'))); assert.ok(/StoryRunView\([\s\S]{0,900}\.petBubbles\(look\)/.test(read(L19 + 'L19StoryRunHost.swift')));
  const on = walk(L19).filter(f => read(f).includes('petBubbles(')); assert.equal(on.length, 1); const q = read(SRC + 'Questions/Shell/QZPetSay.swift'); assert.ok(q.includes('.underline(visit.offersHint && tone.isPlain)') && q.includes('shade: .init(alpha: 0.2, radius: 12, y: 8)')); });
console.log(`一共过了 ${passed} 条`);
