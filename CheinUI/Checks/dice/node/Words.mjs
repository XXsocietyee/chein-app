// 掷骰那一场宠物说的话：Dice/Duel/Logic/SRDuelWords.swift 里每一句和小程序 core/pet-words.js 逐字对。字从 Swift 源码里读，不等于 Swift 测试通过。
// 用法：node CheinUI/Checks/dice/node/Words.mjs [小程序 pages/playrun]   给了目录就直接读那边的原文，并把 vectors/Words.json 更新成它；不给就用记下来的那一份
import fs from 'node:fs'; import assert from 'node:assert/strict'; import {fileURLToPath} from 'node:url'; import {createRequire} from 'node:module';
const at = p => fileURLToPath(new URL(p, import.meta.url)), VEC = at('../vectors/Words.json'), DUEL = '../../../Sources/L22StoryRun/Dice/Duel/Logic/', swift = fs.readFileSync(at(DUEL + 'SRDuelWords.swift'), 'utf8'), lines = fs.readFileSync(at(DUEL + 'SRDuelLines.swift'), 'utf8');
const PETS = ['peng', 'douya', 'gudu', 'mashu', 'mian'], dir = process.argv[2], need = dir && createRequire(import.meta.url);
if (dir) {
  const root = fs.realpathSync(dir), {WORDS} = need(root + '/core/pet-words.js'), {SAY} = need(root + '/components/run-duel/engine/beat.js'), guide = need(root + '/components/run-duel/engine/guide.js').SAY;
  fs.writeFileSync(VEC, JSON.stringify({from: '小程序 core/pet-words.js 的 WORDS，run-duel/engine/beat.js 的 SAY，run-duel/engine/guide.js 的 SAY', words: WORDS, say: {end: SAY.end, wait: SAY.wait, ask: SAY.ask, re: SAY.re, fool: SAY.fool(3)}, guide}, null, 1) + '\n');
}
const {words, say, guide} = JSON.parse(fs.readFileSync(VEC, 'utf8')), mine = {};
for (const [, key, pet, text] of swift.matchAll(/case \(\.(\w+), (\.\w+|_)\): "([^"]*)"/g)) for (const p of pet === '_' ? PETS : [pet.slice(1)]) (mine[key] = mine[key] || {})[p] = text;
let n = 0; assert.deepEqual(Object.keys(mine).sort(), Object.keys(words).sort(), '几个时刻');
for (const key of Object.keys(words)) for (const p of PETS) { assert.equal(mine[key][p], typeof words[key] === 'string' ? words[key] : words[key][p], `${key} ${p}`); n++; }
for (const t of [say.end, say.wait, say.ask, say.re]) { assert(lines.includes(`"${t}"`), t); n++; }
assert(lines.includes('"' + say.fool.replace('3', '\\(natural)') + '"'), say.fool); n++;
const g = fs.readFileSync(at(DUEL + 'SRDuelGuide.swift'), 'utf8'); for (const k of ['shake', 'swipe', 'again']) { assert(new RegExp(`\\b${k} = "${guide[k]}"`).test(g), guide[k]); n++; }
assert(!/生命/.test(lines + swift), '还有「生命」');
console.log(`台词 ${n} 句，和小程序逐字一样`);
