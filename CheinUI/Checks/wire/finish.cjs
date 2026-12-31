// Same inputs for the real mini-program builders and live Swift projections.
const path = require('node:path')
const mp = path.resolve(process.argv[2])
const preview = require(path.join(mp, 'pages/publish/utils/publish/advanced-game-preview.js'))
const { applyPreviewAction } = require(path.join(mp, 'utils/game-preview-action.js'))
const { leadProgress, roadPickupState } = require(path.join(mp, 'pages/play/utils/dice-upgrades.js'))
const title = '最后一件失物'
const input = { enabled: true, title, images: [{ url: 'https://example.org/a' }], options: [], items: [], left: [], right: [], bins: [] }
const configs = preview.PREVIEW_PRIORITY.map(k => ({ [k]: input }))
configs.push({ qa: input, match: input, sort: input, classify: input }, { note: input, diceRoll: input },
  { coinFlip: input, qa: input }, { album: { enabled: true, images: [] } }, { qa: { enabled: false } }, {})
const queues = configs.map(config => {
  const kit = preview.buildPreviewKit(config)
  return { config, types: kit ? [kit, ...(kit.queue || [])].map(x => x.type) : [] }
})
const projections = [
  {countdown: input}, {reaction: input}, {stopwatch: input}, {typeIn: input},
  {qa: {enabled: true, mode: 'TYPE', letterPool: {enabled: true, chars: Array.from(title), answerLength: 2}}},
  {sort: {enabled: true, items: Array.from(title).map((label, i) => ({id: String(i), label}))}},
  {testimony: {enabled: true, statements: [{id: '1', text: title}, {id: '2', text: title, hidden: true}]}},
  {hiddenObject: {enabled: true, hotspots: [{id: '1', label: title}]}}
].map(config => ({config, kit: preview.buildPreviewKit(config)}))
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
const { ACTIONS } = require(path.join(mp, 'pages/playrun/core/contract.js'))
const take = { path: ACTIONS.take.url, form: ACTIONS.take.params({}, 1) }
let last, total, prevM
const walk = [[1,null],[1,101],[1,51],[1,50],[1,70],[1,null],[1,90],[2,35],[2,21],[2,20]].map(([stop, meters]) => {
  if (last !== stop) { last = stop; total = prevM = undefined }
  if (meters != null && !total) total = Math.max(meters, 1)
  const progress = leadProgress({ totalM: total, remainM: meters <= 20 ? 0 : meters, prevM, hasLocation: meters != null })
  if (progress.mode === 'live') prevM = progress.remainM
  return {stop, meters, ready: progress.mode === 'live' && progress.progress >= .5}
})
console.log(JSON.stringify({ projections, walk, take, priority: preview.PREVIEW_PRIORITY, queues, typed, tiers, steps }))
