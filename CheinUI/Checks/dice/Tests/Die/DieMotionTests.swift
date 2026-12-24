import Foundation
import XCTest
@testable import L22StoryRun

final class DieMotionTests: XCTestCase {
    typealias M = SRDieMath
    private let frame = 1 / 120.0

    private func fresh(_ width: Double = 393, _ height: Double = 852, luck: Int = 0) -> SRDieMotion {
        SRDieMotion(skin: .make(look: .stardust, palette: .standard), camera: DGCamera(width: width, height: height), luck: luck)
    }
    private func run(_ m: inout SRDieMotion, _ seconds: Double) -> [SRDieBeat] {
        var out: [SRDieBeat] = [], t = 0.0
        while t < seconds { m.step(frame); out += m.drainBeats(); t += frame }
        return out
    }
    private func idle(luck: Int = 0) -> SRDieMotion { var m = fresh(luck: luck); m.appear(falling: true); _ = run(&m, 1.6); return m }

    func testDropsInThenWaits() {
        var m = fresh()
        XCTAssertEqual(m.tempo, .still)
        m.appear(falling: true)
        let beats = run(&m, 1.6)
        XCTAssertTrue(beats.contains { if case .landed(let s) = $0 { return s > 0.5 }; return false })
        XCTAssertEqual(m.mode, .idle)
        XCTAssertEqual(m.position.x, 0)
    }

    /// 拎 → 甩 → 等点数 → 落定；全程画面上的位置和外形不断。
    func testWholeThrow() {
        for (i, wait) in [0.0, 0.3, 1.1, 3.0].enumerated() {
            var m = idle(), hand = SRDieHand(), t = 0.0
            let c = m.camera, start = c.project(DGGround(distance: -m.position.z, x: 0), height: m.position.y)
            m.grab()
            XCTAssertEqual(m.mode, .held)
            hand.begin(x: start.x, y: start.y, at: 0)
            for k in 1...20 {
                t += 1 / 60.0
                let y = start.y - Double(k) * 14, d = hand.move(x: start.x + Double(k) * 3, y: y, at: t)
                m.hold(x: start.x + Double(k) * 3, y: y, dx: d.dx, dy: d.dy)
                _ = run(&m, 1 / 60.0)
            }
            XCTAssertGreaterThan(m.body[.heat], 0.05)
            let v = hand.velocity(at: t)
            XCTAssertLessThan(v.y, -0.5)
            m.toss(velocityX: v.x, velocityY: v.y, seed: UInt64(i + 3))
            XCTAssertEqual(m.mode, .looping)
            var last = m.position
            func follow(_ s: Double) -> [SRDieBeat] {
                var out: [SRDieBeat] = [], u = 0.0
                while u < s && m.flying {
                    m.step(frame); out += m.drainBeats(); u += frame
                    XCTAssertLessThan(M.length(M.sub(m.position, last)), 0.6, "位置断开")
                    last = m.position
                }
                return out
            }
            _ = follow(wait)
            let got = m.loop!.land(on: 13, after: m.flight + 0.05, avoid: [], tense: 1, seed: 8)
            XCTAssertTrue(m.join(at: got.at, plan: got.plan))
            let beats = follow(6)
            XCTAssertEqual(m.mode, .resting)
            XCTAssertEqual(beats.last, .settled(face: 13))
            XCTAssertEqual(beats.filter { if case .slow = $0 { return true }; return false }.count, 1)
            XCTAssertTrue(beats.contains { if case .bounce = $0 { return true }; return false })
            XCTAssertEqual(SRDieGeometry.facing(m.rotation, eye: SRDieGeometry.eye(from: m.position, camera: c))[0], 13)
            _ = run(&m, 1.5)
            XCTAssertGreaterThan(m.body[.lit], 0.9)
        }
    }

    func testLateSeamIsRefused() {
        var m = idle()
        m.toss(velocityX: 0, velocityY: 0, seed: 1)
        let got = m.loop!.land(on: 4, after: 0.1, avoid: [], tense: 0, seed: 1)
        _ = run(&m, 1)
        XCTAssertFalse(m.join(at: got.at, plan: got.plan))
        XCTAssertEqual(m.mode, .looping)
    }

    /// 点数还没到就点了快进：点数一到直接落定，不再多滚。
    func testSkipBeforeAndAfterTheNumber() {
        var m = idle()
        m.toss(velocityX: 1, velocityY: -1, seed: 2)
        m.finish()
        XCTAssertEqual(m.mode, .looping)
        let got = m.loop!.land(on: 9, after: 0.2, avoid: [], tense: 0, seed: 1)
        XCTAssertTrue(m.join(at: got.at, plan: got.plan))
        XCTAssertEqual(m.mode, .resting)
        XCTAssertEqual(m.drainBeats().last, .settled(face: 9))
        m.reset()
        m.toss(velocityX: 1, velocityY: -1, seed: 5)
        let two = m.loop!.land(on: 2, after: 0.05, avoid: [], tense: 0, seed: 1)
        XCTAssertTrue(m.join(at: two.at, plan: two.plan))
        _ = run(&m, 1)
        m.finish()
        XCTAssertEqual(m.face, 2)
        XCTAssertEqual(m.mode, .resting)
    }

    func testReturnsToHand() {
        var m = idle()
        m.inviting = false
        m.toss(velocityX: 1, velocityY: -2, seed: 2)
        _ = run(&m, 8)
        XCTAssertEqual(m.mode, .looping)
        m.comeBack()
        XCTAssertTrue(run(&m, 1).contains(.home))
        XCTAssertEqual(m.mode, .idle)
        XCTAssertEqual(m.position, m.home)
        m.toss(velocityX: 0, velocityY: 0, seed: 3)     // 可以再扔
        XCTAssertEqual(m.mode, .looping)
        // 结果没来就一直滚，自己不回手里；外面叫了才回。
        XCTAssertFalse(run(&m, 40).contains(.home))
        XCTAssertEqual(m.mode, .looping)
        m.comeBack()
        XCTAssertTrue(run(&m, 1).contains(.home))
    }

    func testReducedMotionKeepsEveryStep() {
        var m = fresh()
        m.reduced = true
        m.appear(falling: true)
        XCTAssertEqual(m.mode, .idle)
        _ = run(&m, 1.5)
        XCTAssertEqual(m.position, m.home)
        m.place(face: 17, avoid: [])
        XCTAssertEqual(m.drainBeats().last, .settled(face: 17))
        XCTAssertEqual(m.body[.lit], 1)
        XCTAssertEqual(SRDieGeometry.facing(m.rotation, eye: SRDieGeometry.eye(from: m.position, camera: m.camera))[0], 17)
        XCTAssertEqual(m.tempo, .still)
    }

    /// 等着的时候骰子站着不动，只有里面的光慢慢呼吸；网页就是这样，叫人动手的是那支箭头。
    func testStandsStillWhileWaiting() {
        var m = idle(), t = 0.0, low = 1.0, high = 0.0
        while t < 13 { m.step(frame); t += frame; XCTAssertEqual(m.position, m.home); if t > 2 { low = min(low, m.body[.heat]); high = max(high, m.body[.heat]) } }
        XCTAssertEqual(low, 0.05, accuracy: 0.02); XCTAssertEqual(high, 0.15, accuracy: 0.02); XCTAssertEqual(m.body[.seam], 0, accuracy: 1e-6)
        XCTAssertEqual(m.tempo, .shimmer)
    }

    func testTurnNeverSinks() {
        var m = idle(luck: 3)
        m.inviting = false
        for n in [1, 2, 3, 4, 5, 0] {
            m.turn(toLuck: n, duration: 0.32)
            var t = 0.0
            while t < 0.5 {
                m.step(frame); t += frame
                XCTAssertGreaterThanOrEqual(m.position.y - SRDieGeometry.drop(m.rotation) * SRDieMotion.radius, -1e-6)
            }
            XCTAssertEqual(m.drainBeats().filter { $0 == .turned }.count, 1)
            if n < 5 { XCTAssertEqual(SRDieGeometry.facing(m.rotation, eye: DGVec3(0, sin(0.36), cos(0.36)))[0], n == 0 ? 20 : n) }
        }
    }

    // MARK: 落地还在弹的时候

    /// 掉下来的每一刻都抓得到，抓的那一下不跳。
    func testGrabsWhileStillBouncing() {
        for k in stride(from: 0, to: 200, by: 5) {
            var m = fresh()
            m.appear(falling: true)
            for _ in 0..<k { m.step(frame) }
            XCTAssertTrue(m.canGrab)
            m.grab()
            XCTAssertEqual(m.mode, .held, "第 \(k) 格")
            let y = m.position.y
            m.step(frame)
            XCTAssertEqual(m.position.y, y, accuracy: 0.02)
        }
        var m = fresh()
        m.appear(falling: true)
        _ = run(&m, 0.2)
        m.toss(velocityX: 0, velocityY: -1, seed: 4)   // 不拎，直接掷也行
        XCTAssertEqual(m.mode, .looping)
        m.comeBack()
        XCTAssertFalse(m.canGrab, "飞回手里的路上不行")
    }

    /// 从故事里放下，弹着就转到第三面。高度是网页 die.js 每秒 120 步跑出来的，见 vectors/Die.json 第一段。
    func testTurnsWhileStillBouncing() {
        var m = fresh(390, 844, luck: 3), beats: [SRDieBeat] = []
        m.inviting = false
        m.appear(falling: false)
        let web: [Int: Double] = [16: 2.388892, 32: 2.11731, 48: 1.89835, 64: 1.63101, 80: 1.629042]
        for k in 1...130 {
            if k == 11 { m.turn(toLuck: 3, duration: 0.46); XCTAssertTrue(m.isTurning, "不能丢") }
            m.step(frame)
            beats += m.drainBeats()
            XCTAssertGreaterThan(m.position.y - SRDieGeometry.drop(m.rotation) * SRDieMotion.radius, -1e-6, "第 \(k) 格钻地")
            if let y = web[k] { XCTAssertEqual(m.position.y, y, accuracy: 2e-4, "第 \(k) 格") }
        }
        XCTAssertEqual(beats.filter { $0 == .turned }.count, 1)
        XCTAssertEqual(m.mode, .idle)
        XCTAssertEqual(m.position, m.home)
        XCTAssertLessThan(m.rotation.angle(to: SRDieGeometry.rest(face: 3, azimuth: 0)), 1e-6)
        // 转到一半抓走：转身算完了，等着它的人不会被挂住。
        var n = fresh(luck: 2)
        n.appear(falling: false)
        n.step(frame)
        n.turn(toLuck: 2, duration: 0.46)
        n.step(frame)
        n.grab()
        XCTAssertFalse(n.isTurning)
        XCTAssertTrue(n.drainBeats().contains(.turned))
        XCTAssertEqual(n.mode, .held)
    }

    /// 拎着晃：头一下 40 点，以后每 46 点报一次；摇得越凶 charge 越大，不晃就落。
    func testShakesEvery46Points() {
        var m = idle(), at: [Int] = []
        m.grab()
        _ = m.drainBeats()
        for d in 1...300 {
            m.hold(x: 190, y: 500, dx: 1, dy: 0)
            if m.drainBeats().contains(where: { if case .shaken = $0 { true } else { false } }) { at.append(d) }
        }
        XCTAssertEqual(at, [41, 88, 135, 182, 229, 276])
        XCTAssertEqual(m.charge, 300 / 620.0, accuracy: 1e-9)
        _ = run(&m, 1)
        XCTAssertEqual(m.charge, 300 / 620.0 * exp(-1.1), accuracy: 0.01)
        m.hold(x: 190, y: 500, dx: .nan, dy: 0)
        XCTAssertTrue(m.charge.isFinite)
        m.comeBack()
        _ = run(&m, 1)
        m.grab()
        XCTAssertEqual(m.charge, 0, "重新拎起来从零算")
    }

    /// 九十毫秒换一个字：下一颗到之前上一个字已经长好。
    func testFastFaceIsDoneInTime() {
        var b = SRDieBody(skin: .make(look: .stardust, palette: .standard))
        b.setText("12", duration: 0.09)
        for _ in 0..<10 { b.tick(frame) }
        XCTAssertNotNil(b.oldText)
        func mix(_ b: SRDieBody) -> Float { b.uniform(position: DGVec3(0, 1.6, -13), rotation: .identity, scale: 2.05, camera: DGCamera(width: 393, height: 852)) { Int($0) ?? 0 }.text.y }
        XCTAssertLessThan(mix(b), 1)
        b.tick(frame)
        XCTAssertEqual(mix(b), 1)
        var slow = SRDieBody(skin: .make(look: .stardust, palette: .standard))
        slow.setText("12", duration: 0.24)
        for _ in 0..<11 { slow.tick(frame) }
        XCTAssertLessThan(mix(slow), 0.5)
    }

    /// 它那颗被推着挪：先慢后快再慢，正好到，脚不离地，路上还能蹦；减弱动态直接到。
    func testRivalSlides() {
        let cam = DGCamera(width: 390, height: 844), start = DGGround(distance: 34, x: 5), goal = DGGround(distance: 26, x: 3)
        var r = SRDieRivalMotion(skin: .make(look: .paper, palette: .red), camera: cam, number: 22, spot: start)
        let floor = r.position.y, facing = r.rotation
        r.slide(to: goal, seconds: 0.5)
        XCTAssertTrue(r.isSliding)
        XCTAssertEqual(r.tempo, .lively)
        var last = r.position.z, half = 0.0
        for k in 1...60 {
            r.step(frame)
            XCTAssertGreaterThanOrEqual(r.position.z, last - 1e-9)
            last = r.position.z
            if k == 30 { half = r.spot.distance }
        }
        r.step(frame)
        XCTAssertEqual(half, 30, accuracy: 0.05)
        XCTAssertFalse(r.isSliding)
        XCTAssertEqual(r.spot, goal)
        XCTAssertEqual(r.position, DGVec3(3, floor, -26))
        XCTAssertEqual(r.rotation, facing)
        r.slide(to: start, seconds: 0.5)
        r.hop(9)
        for _ in 0..<12 { r.step(frame) }
        XCTAssertGreaterThan(r.position.y, floor)
        XCTAssertLessThan(r.position.z, -26)
        r.slide(to: goal, seconds: 0)
        XCTAssertEqual(r.spot, goal)
        r.reduced = true
        r.slide(to: start, seconds: 0.5)
        XCTAssertFalse(r.isSliding)
        XCTAssertEqual(r.spot, start)
        r.slide(to: DGGround(distance: .nan, x: 0), seconds: 0.5)
        XCTAssertEqual(r.spot, start)
    }

    func testStopsTheClockWhenNothingMoves() {
        var m = idle()
        m.place(face: 5, avoid: [])
        _ = run(&m, 3)
        XCTAssertEqual(m.tempo, .shimmer)
        _ = run(&m, 20)
        XCTAssertEqual(m.tempo, .still)
    }

    /// 另外三套停稳前数字先亮：剩半秒开始，剩 0.1 秒点满，停稳那一刻不再换；末世自己烧，宠物那颗一直亮着，都不管。
    func testResultFaceLightsBeforeItStops() {
        for look in [DGLook.paper, .stardust, .cyber] {
            var b = SRDieBody(skin: .make(look: look, palette: .standard), isOwn: true)
            b.early(left: 0.6, number: 7); XCTAssertEqual(b.face, 20); XCTAssertEqual(b[.lit], 0)
            b.early(left: 0.3, number: 7); XCTAssertEqual(b.face, 7); XCTAssertEqual(b[.lit], 0.5, accuracy: 0.01)
            b.early(left: 0.1, number: 7); XCTAssertEqual(b[.lit], 1, accuracy: 1e-9)
            b.early(left: 0, number: 7); b.settle(quick: false)
            for _ in 0..<30 { b.tick(frame); XCTAssertEqual(b[.lit], 1, accuracy: 1e-6) }
        }
        var fire = SRDieBody(skin: .make(look: .survival, palette: .standard), isOwn: true), his = SRDieBody(skin: .make(look: .paper, palette: .standard))
        fire.early(left: 0.1, number: 7); his.early(left: 0.1, number: 7)
        XCTAssertEqual(fire[.lit], 0); XCTAssertEqual(his.face, 20)
    }

    /// 末世滚动：出手 0.15 秒烧起来；停稳以前别的面已经暗好，只剩要停的那一面。别的三套不烧。
    func testRollingDigitsBurnDownToOne() {
        func pack(_ b: SRDieBody) -> SIMD4<Float> { b.uniform(position: DGVec3(0, 1.6, -13), rotation: .identity, scale: 2.05, camera: DGCamera(width: 390, height: 844)) { Int($0) ?? 0 }.blaze }
        var b = SRDieBody(skin: .make(look: .survival, palette: .red), isOwn: true)
        b.blaze(age: 0, left: nil, number: nil); XCTAssertEqual(pack(b).x, 0)
        b.blaze(age: 0.2, left: 6, number: 13); XCTAssertEqual(pack(b), SIMD4(1, 1, 13, 0))
        b.blaze(age: 1.5, left: 0.28, number: 13); XCTAssertEqual(pack(b).x, 1); XCTAssertEqual(pack(b).y, 0.5, accuracy: 0.01)
        b.blaze(age: 1.8, left: 0.05, number: 13); XCTAssertEqual(pack(b).x, 1); XCTAssertEqual(pack(b).y, 0)
        b.settle(quick: false)
        for _ in 0..<75 { b.tick(frame) }
        XCTAssertLessThan(pack(b).x, 0.01)
        var c = SRDieBody(skin: .make(look: .paper, palette: .red), isOwn: true)
        c.blaze(age: 1, left: 6, number: 13); XCTAssertEqual(pack(c).x, 0)
        let p = SRDiePlan.make(face: 7, throwing: SRDieThrow(velocityX: 120, velocityY: -1500, start: DGVec3(0, 1.6, -11), rotation: .identity), camera: DGCamera(width: 390, height: 844), avoid: [], tense: 0.4, seed: 5)
        var last = Double.infinity
        for i in 0...40 { let a = p.left(at: p.duration * Double(i) / 40); XCTAssertLessThanOrEqual(a, last + 1e-9); last = a }
        XCTAssertEqual(last, 0, accuracy: 1e-9); XCTAssertGreaterThan(p.left(at: 0), 6)
    }

    func testLuckLights() {
        var b = SRDieBody(skin: .make(look: .paper, palette: .red))
        b.setLuck(5, duration: 0.5, burn: false)
        for _ in 0..<80 { b.tick(frame) }
        func pack(_ b: SRDieBody) -> SRDieUniform { b.uniform(position: DGVec3(0, 1.6, -13), rotation: .identity, scale: 2.05, camera: DGCamera(width: 393, height: 852)) { Int($0) ?? 0 } }
        XCTAssertEqual(pack(b).luck.x, 5)
        XCTAssertEqual(pack(b).luck.z, 1)      // 满五颗才是金
        b.setLuck(4, duration: 0, burn: false)
        XCTAssertEqual(pack(b).luck.z, 0)
        b.setLuck(0, duration: 0.6, burn: true)
        for _ in 0..<36 { b.tick(frame) }
        XCTAssertGreaterThan(pack(b).luck.w, 0.4)
        for _ in 0..<60 { b.tick(frame) }
        XCTAssertEqual(pack(b).luck, SIMD4(0, 0, 0, 0))
        // 换字：先两格一起，换完只剩新的；还原成点数以后不再占格子。
        b.setText("23", duration: 0.24)
        XCTAssertEqual(pack(b).text.z, 20); XCTAssertEqual(pack(b).text.w, 23)
        for _ in 0..<60 { b.tick(frame) }
        XCTAssertEqual(pack(b).text.z, 23)
        b.setText(nil, duration: 0.24)
        for _ in 0..<60 { b.tick(frame) }
        XCTAssertEqual(pack(b).text.w, -1)
    }

    func testOutcomeLights() {
        for o in DGDieLight.allCases {
            var b = SRDieBody(skin: .make(look: .cyber, palette: .blue))
            b.settle(quick: false)
            b.light(o, quick: false)
            for _ in 0..<480 { b.tick(frame) }
            XCTAssertEqual(b[.ash], 0, accuracy: 0.01)
            if o != .none { XCTAssertGreaterThan(b[.lit], 0.95) }
            XCTAssertEqual(b[.gold] > 0.5, o == .critical || o == .lucky)
            XCTAssertFalse(b.moving)
        }
    }

    func testRival() {
        for (w, h) in DiePlanTests.widths {
            let cam = DGCamera(width: w, height: h), d = cam.distance(atScreenY: cam.line(0.40)) - 5
            var r = SRDieRivalMotion(skin: .make(look: .survival, palette: .red), camera: cam, number: 16, spot: DGGround(distance: d, x: w * d / cam.focal * 0.25))
            XCTAssertEqual(SRDieGeometry.facing(r.rotation, eye: SRDieGeometry.eye(from: r.position, camera: cam))[0], 16)
            let y = r.position.y
            r.hop(9)
            r.step(0.05)
            XCTAssertGreaterThan(r.position.y, y)
            for _ in 0..<200 { r.step(frame) }
            XCTAssertEqual(r.position.y, y, accuracy: 1e-9)
            r.roll(to: 22, plan: r.rollPlan(to: 22, seed: 4))
            for _ in 0..<400 { r.step(frame) }
            XCTAssertFalse(r.rolling)
            XCTAssertEqual(r.number, 22)
            XCTAssertEqual(r.body.text, "22")
            XCTAssertEqual(r.drainBeats().last, .settled(face: 20))
        }
    }

    func testDistanceField() {
        var c = [UInt8](repeating: 0, count: 128 * 160)
        for y in 40..<120 { for x in 44..<84 { c[y * 128 + x] = 255 } }
        let f = SRDieDistance.field(c)
        XCTAssertGreaterThan(f[80 * 128 + 64], 190)
        XCTAssertLessThan(f[80 * 128 + 20], 60)
        XCTAssertEqual(Int(f[80 * 128 + 44]) + Int(f[80 * 128 + 43]), 255, accuracy: 3)   // 边正好在中间
        XCTAssertEqual(Set(SRDieDistance.field([UInt8](repeating: 0, count: 128 * 160))), [0])
        XCTAssertEqual(SRDieMesh.count, 60 + 30 * 12 + 12 * 30)
    }
}
