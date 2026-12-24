// 一颗心加「HP 4/5」：把 Swift 里每条动作、每个时刻、字、宽窄，和小程序 run-hp、run-feel、core/hp.js 逐项对。它验的是源码里的数和规则，不等于 Swift 编译通过。
// 用法：node …/Meter.mjs [--table]                   和 vectors/Meter.json 比；--table 打出 PR 里那张表
//       node …/Meter.mjs --export <chengyinhub-xcx>   真的跑一遍小程序的排期和播放，重新导出
import fs from 'node:fs'; import path from 'node:path'; import assert from 'node:assert/strict'; import {createRequire} from 'node:module'; import {fileURLToPath} from 'node:url';
const here = q => fileURLToPath(new URL(q, import.meta.url)), file = here('../vectors/Meter.json'), L22 = here('../../../Sources/L22StoryRun/'), read = f => fs.readFileSync(L22 + f, 'utf8'), r6 = v => Math.round(v * 1e6) / 1e6;
const EVENTS = {'扣 4→3': ['lose', 'hp', 4, 3], '最后一点 2→1': ['lose', 'hp', 2, 1], '加 2→3': ['gain', 'hp', 2, 3], '回来 0→2': ['gain', 'hp', 0, 2], '得幸运 2→3': ['gain', 'luck', 2, 3], '已经满了 5→5': ['gain', 'luck', 5, 5], '一次扣三点 4→1': ['lose', 'hp', 4, 1]};
const NAMES = [null, '', ' ', '生命', '生命值', ' 生命值 ', '保温储备', ' 体温 '], LINES = ['{hp}归零', '没{hp}了。', '把{hp}撞满', '{hp}已经是满的', '{hp}全满', '{hp}还剩 3'], WIDE = ['HP', '幸运', '保温储备', '二十个字的名字也只露前面这几个字而已啊'];

if (process.argv[2] === '--export') {
  const root = path.resolve(process.argv[3]), need = createRequire(import.meta.url), P = f => path.join(root, 'pages/playrun', f), css = fs.readFileSync(P('components/run-hp/index.wxss'), 'utf8'), feel = fs.readFileSync(P('components/run-feel/index.wxss'), 'utf8');
  const {plan, rowBox, BYE, GAP} = need(P('components/run-feel/engine/plan.js')), {makePlayer} = need(P('components/run-feel/engine/player.js')), hp = need(P('core/hp.js')), size = need(P('components/run-hp/size.js'));
  const slab = fs.readFileSync(path.join(root, 'style/tokens.wxss'), 'utf8').match(/--cy-ease-slab:\s*cubic-bezier\(([^)]*)\)/)[1].split(',').map(Number), CURVE = {'ease-in-out': [.42, 0, .58, 1], 'ease-out': [0, 0, .58, 1], 'var(--cy-ease-slab)': slab};
  const tracks = {}; for (const [, name, frames] of (css + feel).matchAll(/@keyframes ((?:hp|rf-in)[\w-]*) \{ (.*) \}\n?/g)) {
    const use = (css + feel).match(new RegExp(`animation: (?:hp-spin [^,]*, )?${name} ([\\d.]+)s ([\\w-]+(?:\\([^)]*\\))?)`)); const num = t => +(t.match(/(?:scale|scaleX|rotate|translateY)\(([-\d.]+)/) || t.match(/opacity: ([\d.]+)/))[1];
    tracks[name] = {seconds: +use[1], curve: CURVE[use[2]], keys: [...frames.matchAll(/([\d.]+)% \{ ([^}]*)\}/g)].map(m => [+m[1] / 100, num(m[2])])}; }
  // 真的走一遍播放：假时钟，1 毫秒一格。
  const play = ([type, k, from, to]) => { let now = 0, n = 0; const Q = new Map(), log = [], add = (fn, ms) => { Q.set(++n, {at: now + ms, fn}); return n; }, note = t => (...a) => log.push([t, now, ...a]);
    const p = makePlayer({clock: {now: () => now, raf: f => add(f, 1), caf: i => Q.delete(i)}, view: {H: 844, right: 106, top: 63}, skin: {look: 'stardust'}, out: {row: r => log.push(['row', now, r && r.n, r && r.say]), icon: m => log.push(['icon', now, m.n]), last: v => log.push(['last', now, v]), bye: note('bye'), hit: note('hit'), feel: note('feel'), done: () => log.push(['done', now]), open: (b, cb) => cb(null), close: () => {}}});
    p.set({show: true}); p.push({id: 1, type, k, from, to}); while (now < 9000) { now++; for (const [i, q] of [...Q]) if (q.at <= now) { Q.delete(i); q.fn(); } } const at = t => log.filter(e => e[0] === t);
    return {steps: at('icon').map(e => [e[1], e[2]]), done: at('done')[0][1], bye: at('bye')[0]?.[1] ?? null, gone: at('row').find(e => e[2] === null)?.[1] ?? null, last: at('last').some(e => e[2]), feel: at('feel').map(e => e[2]), say: at('row')[0][3], plan: plan({type, k, from, to}, {view: {H: 844}, skin: {look: 'stardust'}}).ms}; };
  const events = Object.fromEntries(Object.entries(EVENTS).map(([n, e]) => [n, play(e)]));
  const out = {from: '小程序 run-hp、run-feel、core/hp.js，原样跑出来', tracks, events, bye: BYE, between: GAP, names: NAMES.map(n => hp.hpName(null, n)), lines: [undefined, '体温'].map(n => LINES.map(t => hp.hpLine(t, n))), width: WIDE.map(n => size.width(n, 5)), origin: WIDE.map(n => { const b = rowBox('hp', {right: 106, top: 63}, n, 5); return [b.x, b.y]; }), crack: fs.readFileSync(P('components/run-hp/index.js'), 'utf8').match(/GAP = 'M([^z]*)z'/)[1].split(' ').map(Number), rest: +css.match(/\.hp__at \{[^}]*scale\(([\d.]+)\)/)[1]};
  fs.writeFileSync(file, JSON.stringify(out).replace(/("(?:tracks|events|names|lines|width|origin|crack)":|"(?:hp|rf)-[\w-]+":)/g, '\n$1') + '\n'); console.log('导出了'); process.exit(0);
}

const web = JSON.parse(fs.readFileSync(file, 'utf8')), M = read('Feel/Logic/SRFeelMeter.swift'), R = read('Feel/Logic/SRFeelRow.swift'), N = read('StoryRunLogic/Sources/SRStory/Bar/StoryHPName.swift'), O = read('Feel/SRFeelOverlay.swift');
const CURVES = Object.fromEntries([...M.match(/private var points[\s\S]*?\n    \}/)[0].matchAll(/case \.(\w+): \(([^)]*)\)/g)].map(m => [m[1], m[2].split(',').map(Number)]));
const REST = +M.match(/static let rest = ([\d.]+)/)[1], tracks = Object.fromEntries([...M.matchAll(/static let (\w+) = SRFeelTrack\(([\d.]+), \.(\w+), \[(.*)\]\)/g)].map(m => [m[1], {seconds: +m[2], curve: CURVES[m[3]], keys: [...m[4].matchAll(/\(([\d.]+), (-?[\d.]+)\)/g)].map(k => [+k[1], +k[2]])}]));
let n = 0; const table = [], ok = (what, got, want) => { assert.deepEqual(got, want, what); n++; table.push([what, JSON.stringify(want), JSON.stringify(got)]); };
const NAME = {beat: 'hp-beat', last: 'hp-last', turn: 'hp-turn', blink: 'hp-blink', spin: 'hp-spin', lose: 'hp-lose', gain: 'hp-gain', gap: 'hp-gap', lit: 'hp-lit', down: 'hp-down', up: 'hp-up'};
// 裂口那一条里不透明度和横着的宽窄写在一起，导出的是宽窄；一条不多一条不少
assert.deepEqual(Object.keys(tracks).sort(), Object.keys(NAME).sort()); assert.deepEqual(Object.keys(web.tracks).sort(), [...Object.values(NAME), 'rf-in'].sort());
for (const [a, b] of Object.entries(NAME)) { ok(`${b}：多久`, tracks[a].seconds, web.tracks[b].seconds); ok(`${b}：快慢`, tracks[a].curve, web.tracks[b].curve); ok(`${b}：每一格`, tracks[a].keys, web.tracks[b].keys); }
ok('平时多大', REST, web.rest);

/* ---- 时刻：和 SRFeelPlan、SRFeelRow 一行对一行 ---- */
const T = Object.fromEntries([...M.match(/static let lead = .*/)[0].matchAll(/(\w+) = ([\d.]+)/g)].map(m => [m[1], +m[2]]));
for (const q of ['/ Double(max(1, count)).squareRoot()', 'SRFeelBeat.lead + Double(i) * each', 'SRFeelBeat.lead + Double(max(1, count)) * each', 'hold = e.isLoss ? SRFeelBeat.holdLose : SRFeelBeat.holdGain', 'isLast = e.stat == .hp && e.to == 1', 'leavesAt = end + plan.hold', 'now >= at + SRFeelBeat.bye']) assert.ok(R.includes(q), 'SRFeelRow 里没有：' + q);
const LINE = (t, name = 'HP') => t.replace('{hp}', (/^\w/.test(name) ? ' ' : '') + name + (/\w$/.test(name) ? ' ' : '')).trim();
for (const [what, w] of Object.entries(web.events)) { const [type, k, a, b] = EVENTS[what], c = Math.abs(a - b), each = (type === 'lose' ? tracks.lose : tracks.gain).seconds / Math.sqrt(Math.max(1, c)), ms = v => Math.ceil(r6(v * 1000));
  ok(`${what}：换数的时刻和数`, Array.from({length: Math.max(1, c)}, (_, i) => [ms(T.lead + i * each), c ? a + Math.sign(b - a) * (i + 1) : b]), w.steps); const end = T.lead + Math.max(1, c) * each;
  ok(`${what}：演完`, ms(end), w.done); const last = k === 'hp' && b === 1; ok(`${what}：留着跳`, last, w.last);
  if (!last) { const bye = end + (type === 'lose' ? T.holdLose : T.holdGain); assert.ok(Math.abs(bye * 1000 - w.bye) <= 1 && Math.abs((bye + T.bye) * 1000 - w.gone) <= 2, what); table.push([`${what}：开始淡、收走`, `${w.bye}、${w.gone}`, `${Math.round(bye * 1000)}、${Math.round((bye + T.bye) * 1000)}`]); n += 2; }
  const FEEL = {loss: 'loss', crack: 'crack', gain: 'gain', last: 'last'}, cues = [...(type === 'lose' ? ['loss'] : []), ...Array(Math.max(1, c)).fill(type === 'lose' ? 'crack' : 'gain'), ...(last ? ['last'] : [])]; ok(`${what}：震动的先后`, cues.map(q => FEEL[q]), w.feel);
  assert.ok(O.includes('StoryHPName.line("{hp}还剩 \\(e.to)", called) : "\\(called) \\(e.to)"')); const name = k === 'hp' ? 'HP' : '幸运'; ok(`${what}：念什么`, type === 'lose' ? LINE('{hp}还剩 ' + b, name) : `${name} ${b}`, w.say); }
ok('淡掉多久收走', T.bye * 1000, web.bye); ok('减弱动态时两件隔多久', T.between * 1000, web.between); ok('进来多久', T.enter, web.tracks['rf-in'].seconds);

/* ---- 名字、句子、宽窄 ---- */
const plain = N.match(/static let plain = "(.*)"/)[1], filled = [...N.match(/filled: Set<String> = \[(.*)\]/)[1].matchAll(/"([^"]*)"/g)].map(m => m[1]), called = s => { const t = (s || '').trim(); return filled.includes(t) ? plain : t; };
ok('名字：没起、起过、起了空格', NAMES.map(called), web.names); ok('句子里空一格', [undefined, '体温'].map(x => LINES.map(t => LINE(t, x))), web.lines);
const S = Object.fromEntries([...M.match(/static let box = .*/)[0].matchAll(/(\w+) = ([\d.]+)/g)].map(m => [m[1], +m[2]])), wide = t => Array.from(t).reduce((w, c) => w + (c.codePointAt(0) < 256 ? .68 : 1), 0) * S.font, width = t => Math.ceil(r6(S.box - S.side + Math.min(wide(t), S.most * S.font) + S.gap + wide('5/5')));
ok('多宽', WIDE.map(width), web.width); ok('摆在哪', WIDE.map(t => [390 - S.right - width(t), S.middle - S.box / 2]), web.origin);
ok('裂开的那一道', [...M.match(/static let crack[^=]*= \[(.*)\]/)[1].matchAll(/\(([\d.]+), ([\d.]+)\)/g)].flatMap(m => [+m[1], +m[2]]), web.crack);
if (process.argv[2] === '--table') { console.log('| 对什么 | 小程序 | App |\n|---|---|---|'); table.forEach(r => console.log('| ' + r.join(' | ') + ' |')); }
console.log(`Meter：${n} 项都和小程序一样`);

/* ---- 不抖、不让开只对开了掷骰的局：没开的照旧抖那一下 ---- */
const V = read('Feel/SRFeelMeterView.swift'); assert.ok(V.includes('SRFeelIsDiceKey: EnvironmentKey { static let defaultValue = false }')); assert.ok(O.includes('trigger: reduced || isDice ? 0 : hits')); assert.ok(read('Story/Page/StoryPageView.swift').includes('cover.environment(\\.feelIsDice, snapshot.vitals != nil)'));
for (const q of ['LinearKeyframe(-1, duration: 0.038)', 'LinearKeyframe(0, duration: 0.115)', 'x: v * 8, y: -abs(v) * 2.4']) assert.ok(O.includes(q), '没开掷骰的抖法变了：' + q);

/* ---- 查全：掷骰这一局的源码里不再写死旧名字。和 HPNameTests 同一份名单 ---- */
const OTHERS = {'Dice/Duel/Logic/SRDuelLines.swift': 'b10-points', 'Dice/Duel/SRDuelDealView.swift': 'b10-points'}, PLAIN = ['Story/Tools/StoryToolsPreviews.swift'], ONLY = 'StoryRunLogic/Sources/SRStory/Bar/StoryHPName.swift', bad = []; let seen = 0; const left = [];
const walk = d => fs.readdirSync(L22 + d, {withFileTypes: true}).forEach(e => { const f = d + e.name; if (e.isDirectory()) return f === 'StoryRunLogic/Tests' || e.name === '.build' ? 0 : walk(f + '/'); if (!f.endsWith('.swift') || PLAIN.includes(f)) return; seen++;
  read(f).split('\n').forEach((l, i) => { if (l.replace(/\/\/.*$/, '').includes('生命') && f !== ONLY) (OTHERS[f] ? left : bad).push(`${f}:${i + 1}`); }); }); walk('');
assert.deepEqual(bad, []); assert.ok(seen > 200); console.log(`查全：${seen} 个 Swift 文件里没有写死的旧名字；别的代理那边还剩 ${left.length} 处：${left.join('、')}`);
