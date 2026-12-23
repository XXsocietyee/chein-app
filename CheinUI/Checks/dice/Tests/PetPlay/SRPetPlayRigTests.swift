import XCTest
@testable import L22StoryRun

/// 标准答案是真跑网页 props.js 量出来的，全份在 vectors/PetPlay.json。
final class SRPetPlayRigTests: XCTestCase {
    private func spun(_ thing: SRPetModeThing) -> SRPetPlayRig {
        var r = SRPetPlayRig(thing)
        for _ in 0..<90 { r.turn(5, 1 / 60.0); r.step(1 / 60.0) }
        return r
    }
    func testTurningMatchesTheWeb() {
        XCTAssertEqual(spun(.gramo).turned, 7.5, accuracy: 1e-6); XCTAssertEqual(spun(.gramo).disc, -5.25, accuracy: 1e-6)
        XCTAssertEqual(spun(.safe).pose(.dial).angle, -7.5, accuracy: 1e-6); XCTAssertEqual(spun(.safe).pose(.handle).angle, 2.25, accuracy: 1e-6)
        XCTAssertEqual(spun(.meter).disc, 7.5, accuracy: 1e-6)
        XCTAssertEqual(spun(.radio).pose(.needle).x, sin(-3.75) * 1.7, accuracy: 1e-6)
        XCTAssertEqual(spun(.projector).pose(.reel).angle, -7.5, accuracy: 1e-6); XCTAssertEqual(spun(.projector).pose(.reelBack).angle, -7.5, accuracy: 1e-6)
        XCTAssertEqual(spun(.projector).beam, 0.34 * 5 / 8, accuracy: 1e-3)
        XCTAssertEqual(spun(.robot).eyes, 0.15 + 5 / 7.0 * 1.1, accuracy: 1e-3)
    }
    func testThingsWithoutASpinStayStill() {
        for thing in SRPetModeThing.allCases where thing.size.spin == nil { XCTAssertEqual(spun(thing).turned, 0, thing.rawValue) }
    }
    func testHitAndRelease() {
        var t = SRPetPlayRig(.telegraph)
        XCTAssertEqual(t.pose(.lever).angle, 0.05); t.hit(true); XCTAssertEqual(t.pose(.lever).angle, -0.075); XCTAssertEqual(t.pose(.lamp).alpha, 1)
        t.release(); XCTAssertEqual(t.pose(.lever).angle, 0.05)
        var r = SRPetPlayRig(.radio); r.hit(true); XCTAssertEqual(r.pose(.cloth).scaleX, 1.1)
        var p = SRPetPlayRig(.projector); p.hit(true); XCTAssertEqual(p.beam, 0.34); p.hit(false); XCTAssertEqual(p.beam, 0)
    }
    func testLiftAndOpen() {
        var w = SRPetPlayRig(.well); w.lift(1); XCTAssertEqual(w.pose(.bucket).y, 4.4, accuracy: 1e-9); w.lift(9); XCTAssertEqual(w.lifted, 1)
        var g = SRPetPlayRig(.gate); g.open(1 / 3.0); XCTAssertEqual(g.pose(.doorLeft).scaleX, cos(1.3 / 3), accuracy: 1e-9)
    }
    func testSealFallsAndComesBack() {
        var s = SRPetPlayRig(.seal)
        s.hit(true)
        for (at, y) in [(0.05, 2.4725), (0.1, 3.3601), (0.25, 2.1929), (0.5, 0.5296)] {
            while s.time < at - 1e-9 { s.step(1 / 60.0) }
            XCTAssertEqual(s.pose(.stamp).y, y, accuracy: 0.01, "\(at)")
        }
    }
    func testReducedMotionDoesNotSway() {
        for thing in SRPetModeThing.allCases {
            var r = SRPetPlayRig(thing)
            r.hit(true); r.bump(); r.talk(2); for _ in 0..<30 { r.step(1 / 60.0, still: true) }
            XCTAssertEqual(r.whole, SRPetPlayPose(), thing.rawValue)
        }
    }
    func testClockShowsRealTime() {
        var c = SRPetPlayRig(.clock)
        c.point(clock: 15); XCTAssertEqual(c.minute, 0, accuracy: 1e-9); XCTAssertEqual(c.hour, .pi / 2, accuracy: 1e-9)
        c.point(clock: 6.5); XCTAssertEqual(c.minute, .pi, accuracy: 1e-9); c.point(clock: .nan); XCTAssertEqual(c.minute, .pi, accuracy: 1e-9)
    }
    func testEveryThingIsDrawnAndEveryPoseIsFinite() {
        for thing in SRPetModeThing.allCases {
            let art = SRPetPlayArt.of(thing)
            XCTAssertFalse(art.layers.isEmpty, thing.rawValue)
            for l in art.layers {
                XCTAssertFalse(l.art.strokes.isEmpty, "\(thing) \(l.part)")
                let p = spun(thing).pose(l.part)
                for v in [p.x, p.y, p.angle, p.scaleX, p.scaleY, p.alpha] { XCTAssertTrue(v.isFinite) }
            }
            // 写了几笔就画出几笔，没有认不出被跳过的。
            for row in SRPetPlayArt.rows(thing) { XCTAssertEqual(SRPetModeArt(row.3).strokes.count, row.3.split(separator: ";").count, "\(thing) \(row.0)") }
        }
    }
}
