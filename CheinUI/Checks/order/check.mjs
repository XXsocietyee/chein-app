#!/usr/bin/env node
// 进游戏和结尾的先后。规则和 StoryRunLogic/Sources/SRStory/Host/StoryOrder.swift 一条一条相同，改一边就改另一边。
//   node check.mjs                  自查：情形表、好记录、坏记录
//   node check.mjs <记录文件>...    每行「毫秒 屏名」，文件名是情形，如 stardust-first.txt；退出以前那一段写 stardust-points-back.before.txt
// 任何一格不对退出 1。
import { readFileSync } from 'node:fs'
import { basename, dirname, join } from 'node:path'
import { fileURLToPath } from 'node:url'

const here = dirname(fileURLToPath(import.meta.url))
const book = JSON.parse(readFileSync(join(here, 'cases.json'), 'utf8'))
const zh = Object.fromEntries(book.names.map((n) => [n.id, n.zh]))
const same = (a, b) => JSON.stringify(a) === JSON.stringify(b)

const ENTER = ['wallet', 'entrance', 'dice', 'points', 'fly', 'gate', 'words', 'story']
const ENDING = ['last-roll', 'ending', 'walked', 'passport-in', 'passport-open', 'passport-flip', 'passport-stamp', 'passport-turn', 'passport-drop', 'passport-close', 'wallet']
/** 减弱动态：字不走、书不翻，直接是最后的样子。有就要在该在的地方，没有不算少 */
const STILL = ['words', 'passport-open', 'passport-flip', 'passport-stamp', 'passport-turn', 'passport-drop', 'passport-close']

/** 一格的情形。before：退出以前那一段 */
const situation = (c, before) => ({ part: c.part, from: before ? null : c.from ?? null, until: before ? c.until : null, route: c.route, reduced: c.reduced, dice: c.dice })

function expected(s) {
  if (!s.dice) return ['wallet']
  let line = s.part === 'enter' ? ENTER : ENDING
  if (s.until) line = line.slice(0, line.indexOf(s.until) + 1)
  if (s.from) line = ['wallet', 'entrance', ...line.slice(line.indexOf(s.from))]
  return s.route ? [...line] : line.filter((x) => x !== 'fly' && x !== 'walked')
}

/** 一行一条「毫秒 屏名」，空行和 # 开头的不算 */
function read(text) {
  const rows = [], said = []
  text.split('\n').forEach((raw, i) => {
    const line = raw.trim()
    if (!line || line.startsWith('#')) return
    const m = /^([0-9]+) +([a-z-]+)$/.exec(line)
    if (m && zh[m[2]]) rows.push({ ms: +m[1], screen: m[2] })
    else said.push(`第 ${i + 1} 行看不懂：${line}`)
  })
  return { rows, said }
}

function check(all, s) {
  if (!all.length) return ['记录是空的']
  const want = expected(s), loose = s.reduced ? STILL : [], said = []
  for (let i = 1; i < all.length; i++) if (all[i].ms < all[i - 1].ms) said.push(`第 ${all[i].ms} 毫秒记在第 ${all[i - 1].ms} 毫秒后面，记录的时间倒着走`)
  if (said.length) return said

  let rows = all
  // 结尾从最后一掷算起，前面怎么进来的归进游戏那几格
  if (s.part === 'ending' && !s.from) { let n = 0; while (n < rows.length && ['wallet', 'entrance', 'story'].includes(rows[n].screen)) n++; rows = rows.slice(n) }
  // 退出以前那一段：末了回到票夹、直接杀掉都行
  if (s.until && rows.length > 1 && rows.at(-1).screen === 'wallet') rows = rows.slice(0, -1)

  // 同一毫秒的几行是同时露着。只有进场能叠，叠的只能是它后面那一屏
  const under = want.includes('entrance') ? want[want.indexOf('entrance') + 1] : undefined
  let line = []
  for (let i = 0; i < rows.length;) {
    const group = [], ms = rows[i].ms
    for (; i < rows.length && rows[i].ms === ms; i++) if (!group.some((r) => r.screen === rows[i].screen)) group.push(rows[i])
    if (group.length > 1) {
      if (group.length === 2 && under && group.some((r) => r.screen === 'entrance') && group.some((r) => r.screen === under)) { if (group[0].screen !== 'entrance') group.reverse() }
      else said.push(`第 ${ms} 毫秒 ${group.map((r) => zh[r.screen]).join('、')} 同时露着`)
    }
    for (const r of group) if (line.at(-1)?.screen !== r.screen) line.push(r)
  }
  const seen = line

  // 第一章开场、第一章的字还在后面，故事页就露了
  if (want.includes('story')) {
    line = seen.filter((r, i) => {
      if (r.screen !== 'story' || !seen.slice(i).some((x) => (x.screen === 'gate' || x.screen === 'words') && !seen.slice(0, i).some((y) => y.screen === x.screen))) return true
      said.push(`故事页第 ${r.ms} 毫秒就露了，第一章开场还没放完`)
      return false
    })
  }
  line = line.filter((r) => { if (want.includes(r.screen)) return true; said.push(`多了 ${zh[r.screen]}（第 ${r.ms} 毫秒）`); return false })

  const count = (list, x) => list.filter((y) => y === x).length, names = seen.map((r) => r.screen)
  want.forEach((x, i) => { if (want.indexOf(x) === i && !loose.includes(x) && count(names, x) < count(want, x)) said.push(`少了 ${zh[x]}`) })

  // 该有一次的留头一次；该有两次的（票夹）留头尾两次
  line = line.filter((r, i) => {
    const before = line.slice(0, i).some((x) => x.screen === r.screen), after = line.slice(i + 1).some((x) => x.screen === r.screen)
    if (!before || (count(want, r.screen) > 1 && !after)) return true
    said.push(`${zh[r.screen]} 第二次出现（第 ${r.ms} 毫秒）`)
    return false
  })
  const place = line.map((r, i) => {
    const isFirst = count(want, r.screen) < 2 || i === 0
    return isFirst ? want.indexOf(r.screen) : want.lastIndexOf(r.screen)
  })
  for (let i = 1; i < line.length; i++) if (place[i - 1] > place[i]) said.push(`${zh[line[i - 1].screen]} 跑到 ${zh[line[i].screen]} 前面（第 ${line[i - 1].ms} 毫秒）`)
  return said
}

const judge = (text, s) => { const { rows, said } = read(text); return said.length ? said : check(rows, s) }

function self() {
  let bad = 0
  const no = (what) => { bad++; console.log('✗ ' + what) }
  const ids = new Set()
  for (const c of book.cases) {
    if (ids.has(c.id)) no(`${c.id} 写了两遍`)
    ids.add(c.id)
    for (const [list, isBefore] of [[c.expect, false], [c.before, true]]) {
      if (!list) continue
      const s = situation(c, isBefore)
      if (!same(expected(s), list)) no(`${c.id}${isBefore ? ' 退出以前' : ''}：表里是 ${list.join(' ')}，规则算出来是 ${expected(s).join(' ')}`)
      const text = (l) => l.map((x, i) => `${i * 1000} ${x}`).join('\n')
      const right = judge(text(list), s)
      if (right.length) no(`${c.id}：照表走的也被判错：${right.join('；')}`)
      // 每一格都逐屏去掉、逐对调换：该红的要红，而且说的就是那一屏
      list.forEach((x, i) => {
        const cut = judge(text(list.filter((_, k) => k !== i)), s), isLoose = s.reduced && STILL.includes(x)
        // 去掉以后一屏不剩，或者它本来就可以没有
        if (list.length > 1 && !isLoose && !cut.includes(`少了 ${zh[x]}`)) no(`${c.id}：去掉${zh[x]}没报出来：${cut.join('；')}`)
        if (i + 1 < list.length) {
          const l = [...list]; [l[i], l[i + 1]] = [l[i + 1], l[i]]
          const swapped = judge(text(l), s).join('；')
          if (!swapped.includes(zh[x]) && !swapped.includes(zh[list[i + 1]])) no(`${c.id}：${zh[x]}和${zh[list[i + 1]]}调换没报出来：${swapped}`)
        }
      })
    }
    if ((c.logic === 'eyes') !== !!c.eyes) no(`${c.id}：走不到的要写清楚看什么`)
  }
  let red = 0
  for (const r of book.records) {
    const c = book.cases.find((x) => x.id === r.case)
    const said = c ? judge(r.rows.join('\n'), situation(c, !!r.before)) : ['没有这一格']
    if (!same(said, r.say)) no(`${r.name}：该说「${r.say.join('；')}」，说的是「${said.join('；')}」`)
    if (r.say.length) red++
  }
  // 进场的两个数是从源码抄的，抄错、源码改了都要知道
  const src = (f) => readFileSync(join(here, '../../Sources/L22StoryRun/Enter', f), 'utf8')
  const num = (f, k) => Number(new RegExp(`\\b${k} = ([0-9.]+)`).exec(src(f))?.[1])
  const from = { stardust: ['Stardust', 'touch', 'hand'], paper: ['Paper', 'length', 'stand'], survival: ['Survival', 'length', 'near'], cyber: ['Cyber', 'end', 'join'] }
  for (const [look, [f, length, hold]] of Object.entries(from)) {
    const now = { length: num(`SREntrance${f}Path.swift`, length), hold: num(`SREntrance${f}Path.swift`, hold) }
    if (!same(now, book.entrance[look])) no(`${look} 的进场：表里 ${JSON.stringify(book.entrance[look])}，源码 ${JSON.stringify(now)}`)
  }
  console.log(`${bad ? '没过' : '过'}：${book.cases.length} 格，${book.records.length - red} 条好记录，${red} 条坏记录${bad ? `，${bad} 处不对` : ''}`)
  return bad
}

function files(list) {
  let bad = 0
  for (const file of list) {
    const name = basename(file).replace(/\.[^.]*$/, ''), isBefore = name.endsWith('.before'), id = isBefore ? name.slice(0, -7) : name
    const c = book.cases.find((x) => x.id === id)
    let said
    if (!c) said = [`情形表里没有「${id}」，文件名要写成 cases.json 里的 id`]
    else if (isBefore && !c.before) said = ['这一格没有退出再进，不该有 .before']
    else try { said = judge(readFileSync(file, 'utf8'), situation(c, isBefore)) } catch (e) { said = [`读不了：${e.message}`] }
    if (said.length) bad++
    console.log(`${said.length ? '✗' : '✓'} ${name}${c ? `（${c.scene}）` : ''}${said.map((x) => '\n    ' + x).join('')}`)
  }
  return bad
}

const list = process.argv.slice(2)
process.exit((list.length ? files(list) : self()) ? 1 : 0)
