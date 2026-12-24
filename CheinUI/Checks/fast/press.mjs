#!/usr/bin/env node
// 掷骰一局里的按钮，按下去都要看得见、有轻震。
//   node press.mjs                 查这份源码，有一条不过就返回 1
//   node press.mjs --root <目录>   查别处的 L22StoryRun
//   node press.mjs --self-test     拿故意犯错的样本证明每条都抓得到
// 认的样式：`CheinPressStyle`（写明震不震），或者里面就是它的（`StoryPress.swift` 那几个）。
// 不震的要在同一行写明白谁来震。系统弹窗、旁白动作里的按钮，预览、`#if DEBUG` 不查。
// `Enter/`、`Passport/` 归别的代理，只列出来，不算不过。
import { readdirSync, readFileSync, statSync } from 'node:fs'
import { dirname, join, relative } from 'node:path'
import { fileURLToPath } from 'node:url'

const here = dirname(fileURLToPath(import.meta.url))
const OTHERS = /^(Enter|Passport)\//
const SKIP = /(^|\/)(StoryRunLogic|checks|Preview)\/|Previews?\.swift$/
/** App 公用的一行：有底色变化，外面另有一下震。它在「我的」那一页，不在这一局里 */
const SHARED = ['CheinPaperA1RowPress']

/** 注释、字符串换成等长的空白，位置不变 */
function blank(src) {
  const out = [...src]
  const wipe = (a, b) => { for (let k = a; k < b; k++) if (out[k] !== '\n') out[k] = ' ' }
  const text = (i) => { // 从引号后面开始，返回结束引号后面
    while (i < src.length && src[i] !== '"' && src[i] !== '\n') {
      if (src[i] === '\\' && src[i + 1] === '(') { let d = 1; i += 2; while (d && i < src.length) { if (src[i] === '"') { i = text(i + 1); continue } d += src[i] === '(' ? 1 : src[i] === ')' ? -1 : 0; i++ } } else i += src[i] === '\\' ? 2 : 1
    }
    return i + 1
  }
  for (let i = 0; i < src.length;) {
    if (src.startsWith('//', i)) { let j = src.indexOf('\n', i); if (j < 0) j = src.length; wipe(i, j); i = j }
    else if (src.startsWith('/*', i)) { let j = src.indexOf('*/', i); j = j < 0 ? src.length : j + 2; wipe(i, j); i = j }
    else if (src.startsWith('"""', i)) { let j = src.indexOf('"""', i + 3); j = j < 0 ? src.length : j + 3; wipe(i, j); i = j }
    else if (src[i] === '"') { const j = text(i + 1); wipe(i, j); i = j }
    else i++
  }
  return out.join('')
}
/** 成对的括号后面 */
function close(code, i) {
  let depth = 0
  for (; i < code.length; i++) { if ('([{'.includes(code[i])) depth++; else if (')]}'.includes(code[i]) && --depth === 0) return i + 1 }
  return code.length
}
const space = (code, i) => { while (/\s/.test(code[i] ?? '')) i++; return i }

/** 不画出来的一段：预览、DEBUG、系统弹窗、旁白动作 */
function hidden(code) {
  const spans = [], stack = []
  for (const m of code.matchAll(/^[ \t]*#(if|elseif|else|endif)\b(.*)$/gm)) {
    if (m[1] === 'if') stack.push({ from: m.index, isDebug: /\bDEBUG\b/.test(m[2]) && !/!\s*DEBUG/.test(m[2]) })
    else if (stack.length) { const top = stack.at(-1); if (top.isDebug) spans.push([top.from, m.index]); if (m[1] === 'endif') stack.pop(); else top.isDebug = false }
  }
  for (const m of code.matchAll(/#Preview\b|\.(alert|confirmationDialog|accessibilityActions|accessibilityRepresentation)\b/g)) {
    let i = space(code, m.index + m[0].length)
    if (code[i] === '(') i = space(code, close(code, i))
    // 弹窗后面可能还有 `actions:`、`message:` 几段
    while (code[i] === '{') { i = close(code, i); const next = /^\s*\w+\s*:\s*(?=\{)/.exec(code.slice(i)); if (!next) break; i += next[0].length }
    spans.push([m.index, i])
  }
  return (at) => spans.some(([a, b]) => at >= a && at < b)
}

/** 按钮那一整句：自己的参数、尾巴上的几段，后面一串修饰里找 buttonStyle */
function styleOf(code, i) {
  i = space(code, i)
  if (code[i] === '(') i = close(code, i)
  for (;;) {
    let j = space(code, i)
    const label = /^\w+\s*:\s*(?=\{)/.exec(code.slice(j))
    if (label) j += label[0].length
    if (code[j] !== '{') break
    i = close(code, j)
  }
  for (;;) {
    let j = space(code, i)
    while (code.startsWith('#', j)) j = space(code, code.indexOf('\n', j)) // 修饰中间夹着 #if os(iOS)
    const m = /^\.(\w+)/.exec(code.slice(j))
    if (!m) return null
    let k = j + m[0].length
    const at = k
    if (code[k] === '(') k = close(code, k)
    if (m[1] === 'buttonStyle') return { text: code.slice(at + 1, k - 1).trim(), end: k }
    for (;;) { const n = space(code, k); if (code[n] !== '{') break; k = close(code, n) }
    i = k
  }
}

/** 这一块自己起的名字，里面是不是 `CheinPressStyle` */
function names(files) {
  const good = new Map()
  for (const { code } of files) {
    for (const m of code.matchAll(/static (?:var|let) (\w+)\s*:\s*CheinPressStyle\s*\{/g)) good.set('.' + m[1], code.slice(m.index, close(code, m.index + m[0].length - 1)))
    for (const m of code.matchAll(/struct (\w+)(?:<[^>]*>)?\s*:\s*ButtonStyle\s*\{/g)) {
      const body = code.slice(m.index, close(code, m.index + m[0].length - 1))
      if (/CheinPressStyle\(/.test(body)) good.set(m[1], body)
    }
  }
  return good
}
/** 一种写法行不行，不行说为什么 */
function judge(style, good, note) {
  // 两种里挑一种的，两种都要行
  const pick = /^(?!\()[^?]*\?\s*(.+?)\s*:\s*(\.?\w.*)$/s.exec(style)
  if (pick) return judge(pick[1], good, note) ?? judge(pick[2], good, note)
  const name = /^\.?\w+/.exec(style)?.[0] ?? style
  if (SHARED.includes(name)) return null
  const body = name === 'CheinPressStyle' ? style : good.get(name)
  if (!body) return ['.cheinRow', '.cheinCard'].includes(name) ? `${style} 按下去不震` : `${style} 按下去看不出来，或者不是 App 那一套`
  if (/haptic:\s*false/.test(body) && !/震/.test(note)) return `${style} 不震，同一行没写谁来震`
  if (!/haptic:/.test(body)) return `${style} 没写明震不震`
  return null
}

function scan(sources) {
  const files = sources.map(({ file, src }) => ({ file, src, code: blank(src) })), good = names(files), out = []
  let count = 0
  for (const { file, src, code } of files) {
    if (SKIP.test(file)) continue
    const skip = hidden(code), rows = src.split('\n')
    for (const m of code.matchAll(/(?<![\w.])(Button|ShareLink)(?=\s*[({])/g)) {
      if (skip(m.index)) continue
      count++
      const line = code.slice(0, m.index).split('\n').length, style = styleOf(code, m.index + m[0].length)
      const why = style ? judge(style.text, good, rows[code.slice(0, style.end).split('\n').length - 1]) : '没有给样式'
      if (why) out.push({ file, line, why, text: rows[line - 1].trim().slice(0, 90) })
    }
  }
  return { count, bad: out.filter((x) => !OTHERS.test(x.file)), others: out.filter((x) => OTHERS.test(x.file)) }
}
function walk(dir) {
  return readdirSync(dir).flatMap((n) => { const p = join(dir, n); return statSync(p).isDirectory() ? walk(p) : p.endsWith('.swift') ? [p] : [] })
}

function selfTest() {
  const kit = `extension ButtonStyle where Self == CheinPressStyle {
    static var storyPress: CheinPressStyle { CheinPressStyle(.pill, haptic: true) }
    static var storyPressSilent: CheinPressStyle { CheinPressStyle(.pill, haptic: false) }
}
struct Good: ButtonStyle { func makeBody(configuration: Configuration) -> some View { CheinPressStyle(.row, haptic: true).makeBody(configuration: configuration) } }
struct Flat: ButtonStyle { func makeBody(configuration: Configuration) -> some View { configuration.label } }`
  const cases = [
    ['Button(action: go) { Text("好") }.buttonStyle(.storyPress)', 0],
    ['Button { go() } label: { Text("好 // {") }\n    .frame(width: 4)\n    #if os(iOS)\n    .padding()\n    #endif\n    .buttonStyle(Good())', 0],
    ['Button { go() } label: { Text("\\(a("b"))") }.buttonStyle(.plain)', 1],
    ['Button("好") { go() }', 1],
    ['Button("好") { go() }.buttonStyle(Flat())', 1],
    ['Button("好") { go() }.buttonStyle(.cheinCard)', 1],
    ['Button("好") { go() }.buttonStyle(CheinPressStyle(.pill))', 1],
    ['Button("好") { go() }.buttonStyle(.storyPressSilent)', 1],
    ['Button("好") { go() }.buttonStyle(.storyPressSilent)  // 点了自己会震', 0],
    ['Button("好") { go() }.buttonStyle(a == .b ? .storyPress : .plain)', 1],
    ['Button("好") { go() }.buttonStyle(a == .b ? .storyPress : Good())', 0],
    ['ShareLink(item: a) { Text("好") }.buttonStyle(.plain)', 1],
    ['x.alert("问", isPresented: $a) {\n Button("好") {}\n} message: { Text("话") }', 0],
    ['x.accessibilityActions { Button("好") {} }', 0],
    ['// Button("好") {}\nlet a = "Button(x) {}"', 0],
    ['#if DEBUG\nButton("好") {}\n#endif', 0],
    ['#if canImport(UIKit)\nButton("好") {}\n#endif', 1],
    ['VStack { Button("好") { go() } }.buttonStyle(.storyPress)', 1],
  ]
  let failed = 0
  for (const [src, want] of cases) {
    const got = scan([{ file: 'StoryPress.swift', src: kit }, { file: 'A.swift', src }]).bad.length
    if (got !== want) { failed++; console.log(`样本不对：该报 ${want}，报了 ${got}\n${src}`) }
  }
  const line = scan([{ file: 'A.swift', src: '\n\nButton("好") {}' }]).bad[0]?.line
  if (line !== 3) { failed++; console.log(`行号不对：${line}`) }
  console.log(failed ? `自查 ${failed} 条不对` : `自查 ${cases.length + 1} 条都对`)
  return failed
}

const args = process.argv.slice(2)
if (args.includes('--self-test')) process.exit(selfTest() ? 1 : 0)
const at = args.indexOf('--root'), root = at < 0 ? join(here, '../../Sources/L22StoryRun') : args[at + 1]
const { count, bad, others } = scan(walk(root).map((p) => ({ file: relative(root, p), src: readFileSync(p, 'utf8') })))
for (const x of bad) console.log(`不过 ${x.file}:${x.line} ${x.why}　${x.text}`)
for (const x of others) console.log(`另一组的，不算 ${x.file}:${x.line} ${x.why}`)
console.log(`查了 ${count} 个按钮，${bad.length} 个不过${others.length ? `，另一组 ${others.length} 个` : ''}`)
process.exit(bad.length || !count ? 1 : 0)
