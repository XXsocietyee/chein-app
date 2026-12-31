// Same inputs for the real mini-program builders and live Swift projections.
const path = require('node:path')
const mp = path.resolve(process.argv[2])
const preview = require(path.join(mp, 'pages/publish/utils/publish/advanced-game-preview.js'))
const { applyPreviewAction } = require(path.join(mp, 'utils/game-preview-action.js'))
const { roadPickupState } = require(path.join(mp, 'pages/play/utils/dice-upgrades.js'))
const title = '最后一件失物'
const input = { enabled: true, title, images: [{ url: 'https://example.org/a' }], options: [], items: [], left: [], right: [], bins: [] }
const configs = preview.PREVIEW_PRIORITY.map(k => ({ [k]: input }))
configs.push({ qa: input, match: input, sort: input, classify: input }, { note: input, diceRoll: input },
  { coinFlip: input, qa: input }, { album: { enabled: true, images: [] } }, { qa: { enabled: false } }, {})
const queues = configs.map(config => {
  const kit = preview.buildPreviewKit(config)
  return { config, types: kit ? [kit, ...(kit.queue || [])].map(x => x.type) : [] }
})
const typed = []
for (const caseSensitive of [true, false]) for (const elapsed of [999, 1000, 1001]) {
  const kit = { type: 'typein', target: 'a', caseSensitive, seconds: 1, attempts: 0 }
  const text = ' A '
  const result = applyPreviewAction(kit, { action: 'submit', detail: { text } }, 1, elapsed + 1)
  typed.push({ kit, elapsed, text, passed: result.kit.passed })
}
const tiers = ['easy', 'medium', 'hard', ''].map(tier => ({
  tier, dc: applyPreviewAction({ type: 'journeycheck', tier }, { action: 'roll' }).kit.receipt.dc
}))
let road = {}
const item = { id: '1', name: title }
const steps = [{ type: 'dig', item }, { type: 'tap', id: '2' }, { type: 'tap', id: '1' }, { type: 'dig', item }].map(event => {
  road = roadPickupState(road, event)
  return { event, carrying: !!road.carrying, count: road.bag.length, badge: road.badgeDelta }
})
console.log(JSON.stringify({ priority: preview.PREVIEW_PRIORITY, queues, typed, tiers, steps }))
