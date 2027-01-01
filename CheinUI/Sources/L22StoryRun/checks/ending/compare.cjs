// 在本地以同一份输入调用指定小程序分支。只输出数、枚举和测试下标。
const path = require('node:path')
const fs = require('node:fs')
const mini = file => require(path.resolve(process.argv[2], file))
const pass = mini('subpackagePass/run-passport/lib/model.js')
const times = mini('subpackagePass/run-passport/times.js')
const panel = mini('pages/playrun/components/panel-run/index.js')
const ending = mini('pages/playrun/components/story-ending/model.js')
const samples = JSON.parse(fs.readFileSync(process.argv[3], 'utf8'))
const rows = []
for (const look of ['paper', 'cyber', 'survival', 'stardust']) {
  for (const kind of ['圆满', '遗憾', '归零', '幸运']) {
    const run = structuredClone(samples[kind === '遗憾' ? '遗憾' : '圆满'])
    if (kind === '归零') run.heals.hp = 1
    if (kind === '幸运') run.end.lucky = true
    run.start.n = 3
    run.start.total = 9
    run.mid.total = 18
    run.end.total = 27
    for (let n = 1; n <= 32; ++n) {
      const nodes = Array.from({ length: n }, (_, i) => ({ name: String(i + 1), done: true, usedHints: [] }))
      run.swaps = n % 5 === 1 ? 1 : 0
      run.side.hints = n % 5 === 2 ? ['1'] : []
      if (n % 5 === 3) delete nodes[0].usedHints
      if (n % 5 === 4) nodes[0].usedHints = ['1']
      // 人工等距点，只传距离结果。
      const distance = pass.kmOf({ nodes: nodes.map((node, i) =>
        ({ ...node, latitude: Math.PI + i / 100, longitude: Math.PI })) })
      const trip = pass.passport(run, { nodes, sum: { km: n / 4 } })
      const result = panel.sheet('recap', { stamps: '', facts: [] }, run, { nodes, endings: [] })
      const spreads = pass.spreads(nodes.slice(0, -1)).map(({ up, down }) =>
        (up.wide ? up.stops : up.stops.concat(down.stops)).map(s => nodes.indexOf(s)))
      rows.push({ look, kind, n, distance, spreads, km: trip.km, dice: trip.dice.map(d => d.n),
        noHint: result.chips.includes('没用一条提示'), whole: ending.fromRun(run).version === 'whole',
        ms: times.long(look, false).home, still: times.long(look, true).home })
    }
  }
}
process.stdout.write(JSON.stringify(rows))
