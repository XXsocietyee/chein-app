// Usage: node Tests/StoryEditorParity/compare.cjs /path/to/chengyinhub-xcx
// Run the real Swift source and the read-only mini-program modules on one fixture.
const assert = require('node:assert/strict')
const { spawnSync } = require('node:child_process')
const { readFileSync } = require('node:fs')
const path = require('node:path')
const publish = path.resolve(process.argv[2], 'pages/publish/utils/publish')
const story = require(path.join(publish, 'pro-editor-story.js'))
const voices = require(path.join(publish, 'story-corridor.js'))
const cast = require(path.join(publish, 'story-cast.js'))
const { previewD20Result } = require(path.resolve(process.argv[2], 'utils/game-preview-action.js'))
const input = {
  rolls: ['normal', 'advantage', 'disadvantage'].map(rollMode => ({ rollMode, dc: 11, modifier: -1 })),
  layouts: [-1, 0, 1, 2, 3, 4, 5, 6, 8, 9, 10],
  replies: ['一', '二', '三', '四'],
  rows: [
    { text: '', radius: 4, station: 0 },
    { text: '   ', radius: 1001, station: 2 },
    { text: '《最后一件失物》', radius: 5, station: 1 },
    { text: '😀'.repeat(250), radius: 1000, station: 2 },
    { text: '😀'.repeat(250) + '一', radius: 35, station: 1 },
  ],
}
const expected = {
  rolls: input.rolls.map(kit => {
    const { values, kept, total, success } = previewD20Result(kit)
    return { values, kept, total, success }
  }),
  castLimit: cast.MAX_CAST,
  layouts: input.layouts.map(story.galleryLayoutOf),
  replies: cast.lineFields({ replies: input.replies }).replies,
  issues: input.rows.map(row => voices.issues([{ text: row.text, radiusM: row.radius, nodeId: row.station }]).map(e => e.field)),
  max: voices.MAX,
  colors: cast.COLORS,
}
const run = spawnSync('swift', ['-'], {
  input: readFileSync(path.resolve(__dirname, '../../CheinUI/Sources/L18Publish/L18StoryEditing.swift'), 'utf8')
    + '\nlet fixture = Data("' + Buffer.from(JSON.stringify(input)).toString('base64') + '".utf8)\n'
    + readFileSync(path.join(__dirname, 'Checks.swift'), 'utf8'),
  encoding: 'utf8',
})
if (run.error) throw run.error
assert.equal(run.status, 0, run.stderr)
assert.deepEqual(JSON.parse(run.stdout), expected)
console.log('A7 Swift and mini-program results match. Character, chapter, preview and recovery assertions passed.')
