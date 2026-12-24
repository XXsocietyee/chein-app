// 震动表，node 版：毫秒直接从 SRFeelTable.swift 里读，不另抄一份。扣 HP、得幸运怎么演由 Meter.mjs 对。它验的是规则，不等于 Swift 测试通过。
// 用法：node CheinUI/Checks/dice/node/Feel.mjs
//      node …/Feel.mjs --export <proto/run/src>   震动从网页源码里逐处抄
import fs from 'node:fs'; import assert from 'node:assert/strict'; import {fileURLToPath} from 'node:url'; 
const here = q => fileURLToPath(new URL(q, import.meta.url)), file = here('../vectors/Feel.json');

if (process.argv[2] === '--export') {
  const dir = process.argv[3], vibrate = [];
  for (const f of ['dice', 'open', 'run', 'echo', 'stage', 'win', 'ball', 'feel']) fs.readFileSync(`${dir}/${f}.js`, 'utf8').split('\n').forEach((l, i) => { let at = 0; while ((at = l.indexOf('vibrate(', at)) >= 0) { let d = 0, e = at + 7; do { if (l[e] === '(') d++; if (l[e] === ')') d--; e++; } while (d); vibrate.push({at: `${f}.js:${i + 1}`, code: l.slice(at + 8, e - 1)}); at = e; } });
  fs.writeFileSync(file, '{"from": "vibrate()", "vibrate": [\n' + vibrate.map(v => JSON.stringify(v)).join(',\n') + '\n]}\n'); console.log('导出', vibrate.length, '处震动'); process.exit(0);
}

const V = JSON.parse(fs.readFileSync(file, 'utf8')), swift = fs.readFileSync(here('../../../Sources/L22StoryRun/Feel/Logic/SRFeelTable.swift'), 'utf8');
/* ---------- 震动：网页每一处都要在表里，毫秒一样 ---------- */
const MS = Object.fromEntries([...swift.matchAll(/case \.(\w+): \[([\d, ]+)\]/g)].map(m => [m[1], m[2].split(',').map(Number)]));
const WHERE = {'dice.js:60': ['button'], 'dice.js:111': ['sitDown'], 'dice.js:115': ['arriveEnd', 'arrive'], 'dice.js:122': ['grab'], 'dice.js:124': ['shake'], 'dice.js:140': ['settleTwenty', 'settle'], 'dice.js:147': ['bonusLeap', 'bonusIn'], 'dice.js:173': ['luckBurn'],
  'open.js:25': ['clueKeep'], 'open.js:36': ['clueGive'], 'open.js:43': ['clueBack'], 'open.js:48': ['share'], 'open.js:57': ['barStep'], 'open.js:67': ['barDrip'], 'run.js:55': ['sideOpen'], 'run.js:65': ['sideDone'], 'echo.js:81': ['echoTurn'], 'stage.js:109': ['stageLand'],
  'win.js:190': ['reducedWin', 'reducedLose'], 'win.js:204': ['startle'], 'win.js:208': ['petPoke'], 'win.js:217': ['giveWarm'], 'win.js:219': ['flip'], 'win.js:233': ['pull'], 'win.js:234': ['pulled'], 'win.js:237': ['stepLast', 'step'], 'win.js:238': ['snuff'], 'win.js:241': ['winLucky', 'winTwenty', 'winEdge', 'winPlain'], 'win.js:247': ['secondLucky'], 'win.js:248': ['secondTwenty'], 'win.js:252': ['lose'],
  'ball.js:40': ['healKick'], 'ball.js:42': ['healHit', 'healFull'], 'ball.js:44': ['healLand'], 'ball.js:49': ['healWall'], 'ball.js:72': ['healTap'], 'feel.js:34': ['heartHit'], 'feel.js:39': ['heartBreak'], 'feel.js:43': ['gain']};
const used = new Set(), table = []; for (const v of V.vibrate) { const names = WHERE[v.at]; assert.ok(names, v.at + ' 没有对上名字');
  // 源码里写着的几种：方括号是一串，单个数是一下。条件里的数（n === 20、< 2）不算。
  const code = v.code.replace(/[!=]==? *'?\w+'?|< *\w+/g, ''), list = [...code.matchAll(/\[([\d, ]+)\]|(?<![\w.])(\d+)(?![\w.])/g)].map(m => (m[1] || m[2]).split(',').map(Number)); assert.equal(list.length, names.length, v.at + ' ' + v.code);
  names.forEach((n, i) => { assert.deepEqual(MS[n], list[i], `${v.at} ${n}`); used.add(n); table.push([v.at, n, list[i].join('-')]); }); }
// 骰子碎开那一下是新加的（open.js 的 smash：vibrate(24)），标准答案下回能开浏览器时一起重导
assert.deepEqual(MS.dieBreak, [24]); used.add('dieBreak'); assert.deepEqual([...used].sort(), Object.keys(MS).sort()); assert.equal(Object.keys(WHERE).length, V.vibrate.length);
const pulses = ms => ms.filter((_, i) => i % 2 === 0).length; assert.equal(pulses(MS.winEdge), 2); assert.equal(pulses(MS.settleTwenty), 3); if (process.argv[2] === '--table') table.forEach(r => console.log(r.join(' | '), '|', pulses(r[2].split('-')), '下'));
console.log(`震动对上：网页 ${V.vibrate.length} 处，${used.size} 种`);
