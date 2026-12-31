// node checks/a6-bag.cjs /path/to/chengyin/chengyinhub-xcx
// References for ToolsBagParityTests. No copies of the mini-program code.
const assert = require('node:assert/strict')
const path = require('node:path')
const pages = path.resolve(process.argv[2], 'pages')
const cast = require(path.join(pages, 'play/utils/cast-play.js'))
const story = require(path.join(pages, 'play/utils/story-continuous.js'))
const panel = require(path.join(pages, 'playrun/components/panel-items/index.js'))
const walk = require(path.join(pages, 'play/utils/walking-sync.js'))

const entries = ['1', '2', '3'].map((chapterId, i) => ({
  id: i ? chapterId + ':k' : 'k', chapterId, chapterName: chapterId,
  castId: i === 2 ? 'b' : 'a', text: ' X ', storyLine: ' P ', read: true, replies: ['A', 'B', 'C']
}))
let queue = cast.createToastQueue()
for (const i of [0, 0, 1, 2]) queue = cast.enqueueDialogueToast(queue, entries[i], { at: 1 })
assert.deepEqual([queue.active, ...queue.queue].map(e => e.id), ['k', '2:k', '3:k'])
assert.equal(cast.advanceDialogueToast(queue).active.id, '2:k')
const groups = cast.chapterConversations(entries, { castId: 'a' })
assert.deepEqual(groups.map(g => g.chapterName), ['1', '2'])
assert.equal(groups[0].items[0].precedingLine, 'P')
assert.deepEqual(cast.chapterConversations(entries, { carol: true }), [])
assert.equal(cast.recordPlayerReply(entries, 'k', 'D'), entries)
const once = cast.recordPlayerReply(entries, 'k', 'B')
assert.equal(cast.recordPlayerReply(once, 'k', 'A'), once)
assert.deepEqual(once.map(x => x.playerReply).filter(Boolean), ['B'])

const member = { id: 'a', name: 'A', clues: [{ text: 'x' }, { text: 'x' },
  { text: 'y', chapterId: '1' }, { text: 'z', chapterId: '3' }] }
assert.equal(cast.rosterCards({ cast: [member] }, [])[0].displayName, '？？？')
assert.deepEqual(cast.clueView(member, ['1']).open, ['x', 'y'])
assert.deepEqual(cast.clueView(member, ['1', '3']).open, ['x', 'y', 'z'])

const images = [' ', ...Array.from({ length: 11 }, (_, i) => 'p' + i)].map(url => ({ url }))
assert.equal(story.storyGrid({ type: 'gallery', layout: '9', images }), null)
const grid = story.storyGrid({ type: 'gallery', layout: 9, images })
assert.deepEqual(grid.urls, images.slice(1, 10).map(i => i.url))
assert.deepEqual(grid.slots.map(x => x.k), [0, 1, 2, 3, 4, 5, 6, 7, 8])
const album = story.storyAlbum({ type: 'dream', images: ['p', 'q', 'p'].map(url => ({ url })) })
assert.deepEqual(album.strip.map(x => x.k % album.images.length), [0, 1, 2, 0])

const run = {
  road: { chapterId: 'a', nodeId: '3' }, zero: [],
  items: ['mid', 'end', 'ask'].map(from => ({ stop: 1, name: 'X', in: 'bag', from })),
  answers: [{ stop: 1, nodeId: '1', kind: 'photo', payload: { imageUrl: 'https://example.test/p' } }]
}
const nodes = [1, 2, 3, 4].map(nodeId => ({ nodeId, chapterId: nodeId === 4 ? 'b' : 'a', name: 'X' }))
const bag = panel.bag({ names: {} }, run, { nodes, art: () => '' })
assert.deepEqual(bag.taskRows.map(task => task.id), [3, 2, 1])
assert.equal(bag.used, 1)
assert.equal(bag.capacity, 6)
assert.equal(bag.items[0].canDiscard, false)
assert.equal(panel.photos(run, nodes).length, 1)
assert.equal(walk.cueMs('X'), 4000)
assert.equal(walk.cueMs('X'.repeat(100)), 15000)
const config = cast.normalizeCast('{"enabled":true,"cast":[{"id":"a","name":"A","identity":"R","avatarUrl":"media-asset:7","lockedCount":1,"clues":[{"text":"Z","chapterId":3}]}]}')
assert.deepEqual(cast.clueView(config.cast[0], []).open, ['Z'])
assert.equal(cast.rosterCards(config, ['a'])[0].face.url, '')
console.log('A6 mini-program references passed')
