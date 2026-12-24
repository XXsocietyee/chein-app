import Foundation
import XCTest
@testable import L22StoryRun

/// 骰子的分量：任务书「怎么算好」那 200 把。同一套检查在 node/Heft.mjs 照源码真跑过，那边出表。
final class DieHeftTests: XCTestCase {
    typealias M = SRDieMath
    private static let screens: [(Double, Double)] = [(320, 693), (390, 844), (430, 932)]
    private let R = SRDieGeometry.radius, floor = SRDieMotion.floor

    private struct Case { var seek: SRDieSeek, kind: Int, camera: DGCamera, avoid: [(x: Double, y: Double, radius: Double)] }

    /// 点、轻甩、用力甩、斜甩 × 三种屏宽 × 有没有对手那颗。
    private func make(_ i: Int) -> Case {
        let (w, h) = Self.screens[i % 3], cam = DGCamera(width: w, height: h), kind = i / 3 % 4, d = cam.distance(atScreenY: cam.line(0.93))
        var r = DGRandom(seed: UInt64(i) &* 31 &+ 7)
        func u() -> Double { Double.random(in: -1...1, using: &r) }
        func p() -> Double { Double.random(in: 0...1, using: &r) }
        let speed: (x: Double, y: Double)
        switch kind {
        case 0: speed = SRDieMotion.button
        case 1: speed = (u() * 0.3, -0.45 - p() * 0.3)
        case 2: speed = (u() * 0.5, -2.2 - p())
        default: speed = ((u() < 0 ? -1 : 1) * (1 + p()), -0.9 - p() * 0.8)
        }
        let start = kind == 0 ? DGVec3(0, floor, -d) : DGVec3(u() * 2, floor + p() * 3.5, -d)
        let turned = kind == 0 ? SRDieGeometry.rest(face: i % 20 + 1, azimuth: 0) : SRQuat(x: u(), y: u(), z: u(), w: u()).normalized
        let avoid = i / 12 % 2 == 1 ? [DiePlanTests.rival(cam)].map { (x: $0.x, y: $0.y, radius: $0.radius + 52) } : []
        // 手推完那一刻才离手，挑的都从那儿出发。
        let thrown = SRDieThrow(velocityX: speed.x, velocityY: speed.y, start: start, rotation: turned), base = SRDieSeek(thrown: thrown, camera: cam, avoid: avoid)
        let hand = kind == 0 ? DGVec3(0, 0, 0) : DGVec3(speed.x * 9, -speed.y * 9, 0)
        let push = SRDiePush(from: SRDieLaunch(position: start, rotation: turned, velocity: hand, spin: DGVec3(0, 0, 0), power: 0), thrown: thrown, yard: base.yard)
        return Case(seek: SRDieSeek(thrown: SRDieSeek.leaving(push, thrown), camera: cam, avoid: avoid), kind: kind, camera: cam, avoid: avoid)
    }

    /// 一把里出的毛病。
    private func faults(_ t: SRDieTrack, _ c: Case, face: Int) -> [String] {
        var out: [String] = []
        let F = SRDieRigid.frame, g = SRDieHeft.standard.g
        for i in 1..<max(1, t.peaks.count) where t.peaks[i].height >= t.peaks[i - 1].height { out.append("第 \(i + 1) 下不比前一下低") }
        for i in 1..<max(1, t.hits.count) where t.hits[i].strength > t.hits[i - 1].strength { out.append("力没有越来越小") }
        if t.hits.first?.strength != 1 { out.append("第一下不是 1") }
        // 空中：转速不变，抛物线和重力对得上。
        let w = t.pose(at: 0).rotation.angle(to: t.pose(at: F).rotation)
        var at = F
        while at + F < t.firstHit - F {
            let a = t.pose(at: at - F), b = t.pose(at: at), d = t.pose(at: at + F)
            if abs(b.rotation.angle(to: d.rotation) / w - 1) > 0.01 { out.append("第 \(at) 秒空中转速变了"); break }
            if abs((2 * b.position.y - a.position.y - d.position.y) / (F * F) / g - 1) > 0.01 { out.append("第 \(at) 秒抛物线不对"); break }
            at += F
        }
        // 手能把它拎到贴着边、露出去一点，所以从整颗进到画面里那一刻起算。
        var time = 0.1, high = 1e9, inside = false
        while time < t.duration {
            let p = t.pose(at: time), s = c.camera.project(DGGround(distance: -p.position.z, x: p.position.x), height: p.position.y), r = R * s.scale
            if p.position.y - SRDieGeometry.drop(p.rotation) * R < -0.02 { out.append("第 \(time) 秒穿地"); break }
            let beyond = s.x - r * 0.98 < 0 || s.x + r * 0.98 > c.camera.width || s.y + r > c.camera.height
            if !beyond { inside = true } else if inside { out.append("第 \(time) 秒出屏"); break }
            high = min(high, s.y - r)
            time += 1 / 60.0
        }
        if high < SRDieHeft.standard.brow - 2 { out.append("压到顶栏 \(high)") }
        // 停稳以后一格都不动，停下来就是平的，朝人的是那个数。
        let end = t.pose(at: t.duration), later = t.pose(at: t.duration + 5)
        if end.position != later.position || end.rotation != later.rotation { out.append("停稳以后还动") }
        if t.pose(at: t.duration - 1 / 60.0).rotation.angle(to: end.rotation) > 0.002 { out.append("停下来那一格跳了") }
        let low = SRDieGeometry.vertices.map { end.position.y + end.rotation.rotate($0).y * R }.filter { $0 < 0.006 }.count
        if low != 3 { out.append("没放平") }
        let plan = SRDiePlan(track: t, face: face), rest = plan.pose(at: t.duration)
        if SRDieJudge.front(rest.rotation, at: rest.position) != face { out.append("朝人的不是 \(face)") }
        let me = c.camera.project(DGGround(distance: -end.position.z, x: end.position.x), height: end.position.y)
        for a in c.avoid where hypot(me.x - a.x, me.y - a.y) < a.radius + R * me.scale { out.append("压到对手那颗") }
        return out
    }

    func testTwoHundredThrows() {
        let lock = NSLock(), cases = (0..<200).map { make($0) }
        var bad: [String] = [], good = 0, tops: [Double] = []
        DispatchQueue.concurrentPerform(iterations: 200) { i in
            let c = cases[i], t = c.seek.toss(seed: UInt64(i) &* 1_000_003 &+ 5, tries: c.kind == 0 ? 4000 : 1600), out = faults(t, c, face: i % 20 + 1), top = t.peaks.first?.height ?? 0
            lock.lock()
            bad += out.map { "第 \(i) 把：\($0)" }
            if top < (c.kind == 0 ? 2.48 : 2) || top > 3.5 { bad.append("第 \(i) 把最高 \(top)") }
            if t.fits { good += 1 }
            tops.append(top)
            lock.unlock()
        }
        XCTAssertEqual(bad.count, 0, bad.prefix(12).joined(separator: "\n"))
        XCTAssertGreaterThanOrEqual(good, 190, "第二下、第三下、总时长样样都在范围里的把数")
    }

    /// 起手、数都一样，滚出来一格不差：磕地那几处没有随机。
    func testNoDiceInTheFloor() {
        let c = make(4), yard = SRDieYard(camera: c.camera)
        var r = DGRandom(seed: 3)
        let launch = SRDieLaunch(c.seek.thrown, yard: yard, random: &r), body = SRDieRigid(launch: launch, walls: yard.walls)
        let one = SRDieScratch(seconds: 4), two = SRDieScratch(seconds: 4), a = body.run(one), b = body.run(two)
        XCTAssertEqual(a.count, b.count)
        XCTAssertEqual(a.position, b.position)
        XCTAssertEqual(a.rotation, b.rotation)
        // 总能量只少不多。
        let I = 0.2894 * R * R, g = SRDieHeft.standard.g
        body.fill(one)
        var last = Double.infinity
        for k in 0..<a.count {
            let m = one.motion + k * 6, go = m[0] * m[0] + m[1] * m[1] + m[2] * m[2], turn = m[3] * m[3] + m[4] * m[4] + m[5] * m[5]
            let e = 0.5 * (go + turn * I) + g * one.track[k * 7 + 1]
            XCTAssertLessThanOrEqual(e, last * 1.0001, "第 \(k) 格")
            last = e
        }
    }

    /// 结果没到换成立着转的那一把：空中这一段一模一样，立住、越转越慢、倒下、停平。
    func testStandingSharesTheAir() {
        for i in 0..<12 {
            let c = make(i), a = c.seek.toss(seed: UInt64(i), tries: 300), b = c.seek.standing(after: a, seed: UInt64(i) &+ 9, tries: 200)
            var t = 0.0
            while t < a.firstHit - SRDieRigid.frame {
                XCTAssertEqual(a.pose(at: t).position, b.pose(at: t).position)
                XCTAssertEqual(a.pose(at: t).rotation, b.pose(at: t).rotation)
                t += 1 / 120.0
            }
            XCTAssertGreaterThan(b.fall, b.firstHit + 0.8)
            XCTAssertLessThan(b.fall, b.duration)
            for k in 1..<b.peaks.count { XCTAssertLessThan(b.peaks[k].height, b.peaks[k - 1].height) }
        }
    }

    /// 结果在 0.2、0.9、1.5、4、9、26 秒才到：后一下都比前一下低，只有宠物拨过才重新高起来，最后停在那个数上。
    func testLateNumbers() {
        for (n, wait) in [0.2, 0.9, 1.5, 4, 9, 26].enumerated() {
            var m = SRDieMotion(skin: .make(look: .stardust, palette: .standard), camera: DGCamera(width: 390, height: 844)), t = 0.0, beats: [SRDieBeat] = [], told = false
            m.appear(falling: true)
            for _ in 0..<200 { m.step(1 / 120.0) }
            _ = m.drainBeats()
            m.toss(velocityX: 0.3, velocityY: -1.4, seed: UInt64(n) &+ 21)
            var last = m.position
            while m.flying && t < 34 {
                if let w = m.wish { m.grant(w, w.work()) }
                m.step(1 / 120.0)
                t += 1 / 120.0
                XCTAssertLessThan(M.length(M.sub(m.position, last)), 0.6, "第 \(t) 秒位置断开")
                last = m.position
                if !told && t >= wait { told = true; m.answer(n * 3 + 2) }
                beats += m.drainBeats()
            }
            XCTAssertEqual(beats.last, .settled(face: n * 3 + 2), "\(wait) 秒")
            XCTAssertEqual(m.flicks == 0, wait < 2, "\(wait) 秒拨了 \(m.flicks) 回")
            // 每一轮里力只会更小，拨过以后从第 0 下重新数。
            var k = 1.0, next = 0
            for b in beats {
                if b == .flick { k = 1; next = 0 }
                if case let .hit(i, force, _, _, _, _) = b { XCTAssertEqual(i, next); XCTAssertLessThanOrEqual(force, k); k = force; next += 1 }
            }
        }
    }

    /// 先算好的那一把，按钮一按就用得上。
    func testButtonUsesTheOneReady() {
        var m = SRDieMotion(skin: .make(look: .paper, palette: .standard), camera: DGCamera(width: 390, height: 844))
        m.appear(falling: false)
        for _ in 0..<200 { m.step(1 / 120.0) }
        guard let w = m.wish else { return XCTFail("没去算") }
        XCTAssertEqual(w.kind, .ready)
        let t = w.work()
        m.grant(w, t)
        XCTAssertNil(m.wish)
        m.toss(velocityX: SRDieMotion.button.x, velocityY: SRDieMotion.button.y, seed: 1)
        for _ in 0..<12 { m.step(1 / 120.0) }
        XCTAssertEqual(m.track?.duration, t.duration)
    }

    /// 从手里那一刻的位置、速度、转速接着推：头上不顿、不跳，离手时正好是出手的速度。
    func testPushStartsFromTheHand() {
        let cam = DGCamera(width: 390, height: 844), d = cam.distance(atScreenY: cam.line(0.93)), e = 1e-4
        let hand = SRDieLaunch(position: DGVec3(0.5, 4, -d), rotation: SRQuat(axis: DGVec3(1, 0, 0), angle: 0.7), velocity: DGVec3(3, 14, 0), spin: DGVec3(-4, 1, 2), power: 0)
        let thrown = SRDieThrow(velocityX: 0.3, velocityY: -1.6, start: hand.position, rotation: hand.rotation), p = SRDiePush(from: hand, thrown: thrown, yard: SRDieYard(camera: cam))
        let a = p.pose(at: 0), b = p.pose(at: e), y = p.pose(at: p.seconds - e), z = p.pose(at: p.seconds)
        XCTAssertEqual(a.position, hand.position)
        XCTAssertLessThan(a.rotation.angle(to: hand.rotation), 1e-9)
        XCTAssertLessThan(M.length(M.sub(M.scale(M.sub(b.position, a.position), 1 / e), hand.velocity)), 0.2)
        XCTAssertLessThan(M.length(M.sub(M.scale(M.sub(z.position, y.position), 1 / e), p.velocity)), 0.2)
        XCTAssertEqual(a.rotation.angle(to: b.rotation) / e, M.length(hand.spin), accuracy: 0.2)
    }

    /// 离地几颗高：贴着地是 0，最高点对得上。
    func testLift() {
        var m = SRDieMotion(skin: .make(look: .paper, palette: .standard), camera: DGCamera(width: 390, height: 844)), high = 0.0
        m.appear(falling: false)
        for _ in 0..<200 { m.step(1 / 120.0) }
        XCTAssertEqual(m.body.lift, 0, accuracy: 1e-9)
        m.toss(velocityX: 0, velocityY: 0, seed: 6)
        m.answer(8)
        while m.flying { m.step(1 / 120.0); high = max(high, m.body.lift) }
        XCTAssertGreaterThan(high, 2.4)
        XCTAssertLessThan(m.body.lift, 0.01)
    }
}
