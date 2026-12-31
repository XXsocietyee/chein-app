// Pipe the mini-program's projections and their inputs into StoryParity.swift.
const path = require('node:path')
const util = name => require(path.resolve(process.argv[2], 'pages/play/utils', name + '.js'))
const lead = util('dice-lead')
const start = util('run-start-mode')
const flow = util('story-continuous')
const name = '最后一件失物'
const inputs = []
for (const on of [true, false]) {
  for (const topicId of [1, 9920001]) {
    for (const [point, addressHidden, required, vm] of [
      [true, true, true, 1], [true, false, true, 1], [false, false, true, 1],
      [false, false, false, 1], [false, false, false, 4], [false, false, false, 5]
    ]) {
      const n = { nodeId: 1, chapterId: 1, name, address: '柜台', addressHidden, vm }
      if (point) n.lat = n.lng = name.length
      const chapter = { id: 1, blocks: [{ type: 'node', nodeId: 1, locationRequired: required }] }
      const data = { topicId, carol: false, modern: true, dice: { on }, nodes: [n], nextNode: n,
        chapter, chapterParas: [{ kind: 'game', nodeId: 1 }] }
      const m = lead.cards({ data })[1]
      inputs.push({ on, topicId, point, addressHidden, required, vm, name, address: n.address,
        active: lead.active(data), pin: !!m?.pin, anywhere: m?.place === false, title: m?.mapTitle || name })
    }
  }
}
const history = []
for (const done of [true, false]) for (const held of [true, false]) {
  const cards = [{ id: 1, chapterLocked: held, blocks: [{ type: 'node', nodeId: 1 }] }, { id: 2 }]
  const nodes = [{ nodeId: 1, chapterId: 1, done }]
  history.push({ done, held, prior: flow.priorCards(cards, 2, nodes, [], true).map(c => String(c.id)) })
}
const modes = ['', 'desk', ' ALT ', 'other'].map(raw => ({ raw, value: start.normalizeRunStartMode(raw) }))
process.stdout.write(JSON.stringify({inputs, modes, history}))
