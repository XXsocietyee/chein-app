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
        _ = run(&m, SRDieLoop.patience)
        XCTAssertEqual(m.mode, .looping)
        m.comeBack()
        XCTAssertTrue(run(&m, 1).contains(.home))
        XCTAssertEqual(m.mode, .idle)
        XCTAssertEqual(m.position, m.home)
        m.toss(velocityX: 0, velocityY: 0, seed: 3)     // 可以再扔
        XCTAssertEqual(m.mode, .looping)
        // 外面忘了收，也不会永远滚下去。
        XCTAssertTrue(run(&m, 14).contains(.home))
    }

    func testReducedMotionKeepsEveryStep() {
        var m = fresh()
        m.reduced = true
        m.appear(falling: true)
        XCTAssertEqual(m.mode, .idle)
        _ = run(&m, 1.5)
        XCTAssertEqual(m.position, m.home)
        XCTAssertGreaterThan(m.body[.seam], 0.4)      // 静止的高亮代替示范
        m.place(face: 17, avoid: [])
        XCTAssertEqual(m.drainBeats().last, .settled(face: 17))
        XCTAssertEqual(m.body[.lit], 1)
        XCTAssertEqual(SRDieGeometry.facing(m.rotation, eye: SRDieGeometry.eye(from: m.position, camera: m.camera))[0], 17)
        XCTAssertEqual(m.tempo, .still)
    }

    /// 一进来示范一次，五秒没动再来一次；手一碰就停。
    func testBeckons() {
        var m = idle(), lifted: [Double] = [], t = 0.0, up = false
        m.inviting = false; m.inviting = true
        while t < 13 { m.step(frame); t += frame; let now = m.position.y > SRDieMotion.floor + 0.5; if now && !up { lifted.append(t) }; up = now }
        XCTAssertEqual(lifted.count, 3, "\(lifted)")
        XCTAssertLessThan(lifted[0], 0.5)
        while m.position.y < SRDieMotion.floor + 0.5 { m.step(frame) }
        m.grab()
        XCTAssertEqual(m.position.y, SRDieMotion.floor)
        var quiet = fresh(), high = 0.0
        quiet.appear(falling: false)
        t = 0
        while t < 0.8 { quiet.step(frame, demo: false); t += frame }
        while t < 7 { quiet.step(frame, demo: false); high = max(high, quiet.position.y); t += frame }
        XCTAssertEqual(high, SRDieMotion.floor)   // 旁白开着：进场那次以后不再动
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

    func testStopsTheClockWhenNothingMoves() {
        var m = idle()
        m.place(face: 5, avoid: [])
        _ = run(&m, 3)
        XCTAssertEqual(m.tempo, .shimmer)
        _ = run(&m, 20)
        XCTAssertEqual(m.tempo, .still)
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
