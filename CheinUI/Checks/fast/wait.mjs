#!/usr/bin/env node
// 要等服务器的三件事怎么等：0.1 秒、3 秒、30 秒、断网、等的时候点五下、换局以后才回来。
// 规则和 StoryRunLogic/Sources/SRStory/Host/StoryErrand.swift 一条一条相同，情形和 StoryErrandTests.swift 相同，改一边就改另一边。
// 这里跑的是照着写的 JS，不是 Swift 本身。
import assert from 'node:assert/strict'
import { test } from 'node:test'

const QUIET = 0.6, LIMIT = 8
class Clock {
  now = 0; sleepers = []
  pause(s) { return new Promise((wake) => this.sleepers.push({ at: this.now + s, wake })) }
  settle() { return new Promise((r) => setImmediate(r)) }
  async go(to) {
    await this.settle()
    for (;;) {
      const due = this.sleepers.filter((x) => x.at <= to + 1e-9)
      if (!due.length) break
      this.now = Math.min(...due.map((x) => x.at))
      const wake = this.sleepers.filter((x) => x.at <= this.now); this.sleepers = this.sleepers.filter((x) => x.at > this.now)
      wake.forEach((x) => x.wake()); await this.settle()
    }
    this.now = to
  }
}
class Desk {
  trips = new Map(); last = 0; waiters = new Map(); looks = new Map(); timers = new Map()
  constructor(clock) { this.clock = clock }
  run(key, place, keeps, look, work) {
    let ticket
    const trip = this.trips.get(key)
    if (trip && trip.run === place()) {
      if ('value' in trip) { this.trips.delete(key); look(null); return Promise.resolve(trip.value) }
      if (this.clock.now - trip.askedAt >= LIMIT) trip.askedAt = this.clock.now
      ticket = trip.ticket
    } else {
      ticket = ++this.last; this.trips.set(key, { ticket, run: place(), askedAt: this.clock.now })
      work().then((v) => this.arrived(ticket, v, place(), keeps(v)))
    }
    this.looks.set(ticket, look)
    if (!this.timers.has(ticket)) { look('sent'); this.watch(ticket) }
    return new Promise((r) => this.waiters.set(ticket, [...(this.waiters.get(ticket) ?? []), r]))
  }
  isOut(ticket) { return [...this.trips.values()].some((t) => t.ticket === ticket && !('value' in t)) }
  async watch(ticket) {
    const mine = {}; this.timers.set(ticket, mine)
    const alive = () => this.timers.get(ticket) === mine && this.isOut(ticket)
    await this.clock.pause(QUIET); if (!alive()) return
    this.looks.get(ticket)?.('waiting')
    await this.clock.pause(LIMIT - QUIET); if (!alive()) return
    this.timers.delete(ticket); this.looks.get(ticket)?.('again'); this.give(ticket, null)
  }
  arrived(ticket, value, run, keeps) {
    const isWaited = !!this.waiters.get(ticket)?.length, hit = [...this.trips].find(([, t]) => t.ticket === ticket)
    if (hit && hit[1].run === run && !isWaited && keeps) { hit[1].value = value; this.looks.delete(ticket); return }
    const isMine = hit && hit[1].run === run
    if (hit) this.trips.delete(hit[0])
    this.settle(ticket, isMine && isWaited ? value : null)
  }
  leave() { this.trips.clear(); for (const t of new Set([...this.waiters.keys(), ...this.looks.keys()])) this.settle(t, null) }
  settle(ticket, value) { this.timers.delete(ticket); const look = this.looks.get(ticket); this.looks.delete(ticket); look?.(null); this.give(ticket, value) }
  give(ticket, value) { const all = this.waiters.get(ticket) ?? []; this.waiters.delete(ticket); all.forEach((r) => r(value)) }
}
function rig() {
  const clock = new Clock(), desk = new Desk(clock), r = { clock, desk, run: '甲', sent: 0, looks: [], got: [] }
  r.tap = (after, value = '对', key = '第一份') => { desk.run(key, () => r.run, (v) => v !== '', (l) => r.looks.push(l), async () => { r.sent++; await clock.pause(after); return value }).then((v) => r.got.push(v)) }
  return r
}

test('0.1 秒', async () => { const d = rig(); d.tap(0.1); await d.clock.go(20); assert.deepEqual([d.got, d.looks], [['对'], ['sent', null]]) })
test('3 秒', async () => { const d = rig(); d.tap(3); await d.clock.go(0.59); assert.deepEqual(d.looks, ['sent']); await d.clock.go(3); assert.deepEqual([d.got, d.looks, d.sent], [['对'], ['sent', 'waiting', null], 1]) })
test('30 秒', async () => {
  const d = rig(); d.tap(30); await d.clock.go(8); assert.deepEqual([d.got, d.looks], [[null], ['sent', 'waiting', 'again']])
  await d.clock.go(10); d.tap(30); await d.clock.go(18); assert.deepEqual([d.sent, d.got, d.looks.at(-1)], [1, [null, null], 'again'])
  await d.clock.go(31); assert.equal(d.got.length, 2); d.tap(30); await d.clock.go(31.1); assert.deepEqual([d.got, d.sent, d.looks.at(-1)], [[null, null, '对'], 1, null])
})
test('断网', async () => {
  const d = rig(); d.tap(0.1, ''); await d.clock.go(0.2); assert.deepEqual([d.got, d.sent], [[''], 1])
  d.tap(0.1); await d.clock.go(0.5); assert.deepEqual([d.got, d.sent], [['', '对'], 2])
  d.tap(9, '', '第二份'); await d.clock.go(20); d.tap(0.1, '对', '第二份'); await d.clock.go(21); assert.deepEqual([d.sent, d.got.at(-1)], [4, '对'])
})
test('等的时候点五下', async () => { const d = rig(); for (let i = 0; i < 5; i++) { d.tap(3); await d.clock.go(i * 0.4) } await d.clock.go(3.1); assert.deepEqual([d.sent, d.got, d.looks], [1, Array(5).fill('对'), ['sent', 'waiting', null]]) })
test('换局、离开以后才回来', async () => {
  const d = rig(); d.tap(3); await d.clock.go(1); d.run = '乙'; await d.clock.go(4); assert.deepEqual([d.got, d.looks.at(-1)], [[null], null])
  d.tap(3); await d.clock.go(5); d.desk.leave(); await d.clock.settle(); assert.deepEqual(d.got, [null, null]); await d.clock.go(9); assert.equal(d.got.length, 2)
  d.tap(0.1); await d.clock.go(10); assert.deepEqual([d.got, d.sent], [[null, null, '对'], 3])
})
