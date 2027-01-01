// node station-place.cjs path/to/chengyinhub-xcx path/to/StationPlaceParity
const { liftPlan } = require(require('node:path').resolve(process.argv[2], 'pages/play/utils/kit-aim.js'))
const cases = []
for (const height of [320, 375, 393, 568, 667, 852]) {
  for (const dock of [0, 34, 74, 150, 184]) {
    const fade = Math.max(dock + 44, dock ? dock + 37 : 80)
    for (const line of [136, 172.5, 214]) {
      if (height <= line + fade + 8) continue
      for (const top of [line, line + 48, 913.5]) {
        const room = height - line - fade - 8
        for (const card of [room / 2, room, room + 1, 360, 805.25]) {
          const bottom = top + card
          const { by } = liftPlan({ bottom: bottom - line }, top - line, height - line, fade)
          cases.push({ height, dock, line, top, card, content: bottom + fade + 8, by })
        }
      }
    }
  }
}
require('node:child_process').execFileSync(process.argv[3], [], {
  input: JSON.stringify(cases), stdio: ['pipe', 'inherit', 'inherit']
})
