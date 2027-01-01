// Run from the app checkout. The other checkout is only read.
const path = require('node:path')
const fs = require('node:fs')
const root = path.resolve(process.argv[2], 'pages')
const view = require(path.join(root, 'play/utils/playkit-view.js'))
const r5 = require(path.join(root, 'play/utils/playkit-r5-segments.js'))
const components = fs.readdirSync(path.join(root, 'playkit/components')).filter(n => n.startsWith('playkit-'))
const documented = Array.from(fs.readFileSync('docs/1231-A3-games.md', 'utf8')
  .matchAll(/^\| (playkit-[a-z-]+) \|/gm), match => match[1])
require('node:assert/strict').deepEqual(documented.sort(), [...components].sort())
const writes = []
function sample(kind, event, detail = {}, native = detail, type = view.TYPE_OF[kind]) {
  const action = view.serverAction(type, event)
  if (!action) throw Error(type + '/' + event)
  writes.push({kind, action, detail: native, payload: view.serverPayload(type, event, detail)})
}
for (const kind of ['ballShake','quietHold','reaction','shout','compass','countdown','stopwatch','typeIn']) {
  sample(kind, 'start')
}
for (const kind of ['ballShake','quietHold','compass','shout','steps']) {
  sample(kind, 'skip')
  sample(kind, 'readfail', {unsupported:true}, {denied:true})
}
sample('reaction', 'submit', {times:[211, 255, 312], attemptId:8})
sample('quietHold', 'submit', {heldSeconds:1.625, attemptId:8})
sample('ballShake', 'submit', {hits:3, attemptId:8})
sample('shout', 'submit', {heldMs:1670, attemptId:8})
sample('compass', 'submit', {bearing:180, attemptId:8})
sample('stopwatch', 'submit', {elapsedMs:2005, attemptId:8}, {stoppedMs:2005, attemptId:8})
sample('countdown','finish')
sample('coinFlip','flip')
sample('diceRoll','roll')
sample('dailySign','accept')
sample('random','draw')
sample('predict','skip')
sample('predict','submit',{key:'x'}, {optionKey:'x'})
sample('estimate','submit',{guess:2},{value:2})
sample('qa','submit',{optionIds:['x','y']})
sample('qa','accuse',{suspectId:'x', slots:{}}, undefined, 'accusation')
sample('hangman','submit',{slots:{}})
sample('branch','choose',{optionId:'x'})
sample('pricePair','submit',{pickId:'x'})
sample('sort','submit',{order:['x','y']})
sample('match','submit',{pairs:[['x','y']]})
sample('classify','submit',{placement:{x:'y'}})
sample('compare','submit',{marked:[0]})
sample('barter','submit',{order:['x']})
sample('mixer','submit',{trackId:'x',unmuted:[]})
sample('casebook','submit',{fills:{}})
sample('testimony','press',{statementId:'x'})
sample('testimony','submit',{statementId:'x',evidenceId:'y'})
sample('streetSeq','submit',{seq:['x','y']})
sample('profile','submit',{answers:{},avatarUrl:''})
sample('note','submit',{text:'最后一件失物'})
sample('typeIn','submit',{text:'最后一件失物',elapsedMs:2048})
sample('scan','scanned',{code:'x'})
sample('photoCheck','textconfirm',{}, {textConfirmed:true})
sample('blindTaste','answer',{key:'x'})

// A second unfinished game exposes segmentComplete through the public dispatcher.
const completion = []
for (const [kind, finished] of Object.entries({
  qa:{finished:true}, branch:{currentStep:{terminal:true}}, predict:{myOptionKey:'x'},
  random:{drawCount:1,drawn:[{}]}, estimate:{submitted:true}, pricePair:{finished:true},
  sort:{finished:true},match:{passed:true},classify:{passed:true},barter:{finished:true},
  compare:{finished:true},mixer:{finished:true},hiddenObject:{total:1,foundIds:['x']},
  scan:{scanned:true},profile:{done:true},photoCheck:{passed:true},note:{done:true},
  typeIn:{attempts:1,tries:1},coinFlip:{flipped:true},diceRoll:{rolled:true},
  reaction:{submitted:true},ballShake:{submitted:true},quietHold:{submitted:true},
  compass:{done:true},shout:{submitted:true},countdown:{submitted:true},stopwatch:{submitted:true},
  blindTaste:{solved:true},steps:{reached:true},dailySign:{claimedDate:'x'}
})) {
  const states = [{total:1,drawCount:1}, finished]
  if (['reaction','countdown','stopwatch','ballShake','quietHold','shout','steps','predict'].includes(kind)) {
    states.push({skipped:true}, {skipped:false})
  }
  for (const segment of states) {
    const result = view.pickPlayKit({playKit:{[kind]:segment, bingo:{}}})
    if (![view.TYPE_OF[kind], 'bingo'].includes(result.type)) throw Error(kind)
    completion.push({kind,segment,complete:result.type === 'bingo'})
  }
}

const branches = []
for (const writable of [true,false,undefined]) for (const terminal of [true,false]) {
  for (const ended of [true,false]) for (const readyForBase of [true,false]) {
    const state = {sessionId:1,nodeId:2,activityId:0,topicId:4,version:3,status:'COMPLETED',
      readyForBase,config:{outcomeRulesVersion:1},playKit:{branch:{}},
      branch:{currentStep:{id:'x',terminal},ended,writable}}
    branches.push({state, proceed:r5.canContinue(state), choose:r5.feedbackWritable(state,{stepId:'x'})})
  }
}
process.stdout.write(JSON.stringify({components,types:view.TYPE_OF,priority:view.KIT_PRIORITY,writes,completion,branches}))
