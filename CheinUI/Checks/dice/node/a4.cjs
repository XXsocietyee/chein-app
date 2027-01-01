// node a4.cjs <chengyin> > ../ref/a4.json
const path = require("node:path")
const root = path.resolve(process.argv[2])
const rules = require(path.join(root, "contract/dice-run/rules.js"))
const pages = path.join(root, "chengyinhub-xcx/pages")
const { lastRollLine } = require(path.join(pages, "play/utils/dice-upgrades.js"))
const { job } = require(path.join(pages, "playrun/components/run-ball/engine/fields.js"))
const { ACTIONS } = require(path.join(pages, "playrun/core/contract.js"))
const { createBounce } = require(path.join(pages, "playrun/components/run-ball/engine/bounce.js"))
const assert = require("node:assert/strict")

const run = {mid: {rerolls: 2, nudges: 1}}
assert.deepEqual(ACTIONS.reroll.params(run,"mid"), {at:"mid",seq:2})
assert.deepEqual(ACTIONS.nudge.params(run,"mid"), {at:"mid",seq:1,rerolls:2})
assert.deepEqual(ACTIONS.accept.params(run,"mid"), {at:"mid",rerolls:2})
assert.equal(ACTIONS.reroll.landed(run,{at:"mid",seq:2}), false)

// 重发不抽新的面，不多扣体力或幸运。补过点以后重掷，上一颗的加点不带过去。
const session = rules.create({afterStop:1},2)
const faces = [12,6,9,10,2]
function twice(params) {
  rules.step(session,params,()=>faces.shift())
  const saved = JSON.stringify(session)
  rules.step(session,params,()=>faces.shift())
  assert.equal(JSON.stringify(session),saved)
}
twice({op:"start",pet:"peng"})
twice({op:"points",hp:3,sta:6,luck:3})
rules.step(session,{op:"stop",stop:1})
twice({op:"roll",at:"mid"})
twice({op:"reroll",at:"mid",seq:0})
twice({op:"nudge",at:"mid",seq:0,rerolls:1})
twice({op:"reroll",at:"mid",seq:1})
assert.equal(session.mid.total,15)
assert.deepEqual(session.stat,{hp:3,sta:3,luck:2})
twice({op:"accept",at:"mid",rerolls:2})
rules.step(session,{op:"stop",stop:2})
twice({op:"roll",at:"end"})
assert.equal(session.end.lucky,true)
assert.equal(faces.length,0)

const deals = [], verdicts = [], heals = []
for (let n = 1; n <= 20; n++) {
  const { hp, sta, luck } = rules.suggest(rules.base(n))
  deals.push([hp, sta, luck])
  for (const l of [0, 1, 3, 5]) {
    const v = rules.judge(n,16,3,l)
    verdicts.push([n,l,v.total,+v.ok,+v.crit,+v.lucky])
  }
}
for (const fresh of [true,false]) for (const want of ["hp","sta"]) {
  const b = job({enabled:true,zero:["hp","sta"],heals:{hp:2,sta:3},healTo:fresh?{ball:{wait:12}}:{}},want)
  heals.push([b.what, String(b.seq), String(b.wait)])
}
const won = {mid:{ok:true,final:true}}, lost = {mid:{ok:false,final:true}}
const nodes = [{nodeId:"1",done:true,name:"最后一件失物"}]
function record(misses) {
  return lastRollLine({...won, answers:[{stop:1, nodeId:"1", kind:"choice", payload:{}, misses}]}, {}, nodes)
}
const lines = [lastRollLine(lost),lastRollLine(won),record(2),record(0)]
const b = createBounce({box:{X0:0,X1:360,Y0:0,Y1:480,R:15},start:{x:180,y:336},pet:{x:800,y:800,r:10},need:60,rnd:()=>0.1})
b.tap()
b.advance(80)
const motion = [b.b.x,b.b.y,b.b.vx,b.b.vy]
console.log(JSON.stringify({deals,verdicts,heals,lines,motion},null,0))
