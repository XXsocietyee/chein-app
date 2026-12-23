import XCTest
@testable import L22StoryRun

/// 答题以后各题多做的那一下，和身子新加的三样：看着手指、飞着、星尘里轻。
final class SRPetFlourishTests: XCTestCase {
    private func near(_ a: SRPetFlourish, x: Double = 0, y: Double = 0, sx: Double = 1, sy: Double = 1, deg: Double = 0, line: UInt = #line) {
        for (p, q) in [(a.x, x), (a.y, y), (a.scaleX, sx), (a.scaleY, sy), (a.degrees, deg)] { XCTAssertEqual(p, q, accuracy: 1e-6, line: line) }
    }
    func testChoiceIsPressedFlatThenSprings() {
        near(.at(0.62 * 0.2, .press, first: true), sx: 1.2, sy: 0.6); near(.at(0.62 * 0.4, .press, first: true), sx: 1.2, sy: 0.6)
        near(.at(0.62 * 0.7, .press, first: true), y: 26, sx: 0.94, sy: 1.08); near(.at(3, .press, first: true)); near(.at(0.2, .press, first: false))
    }
    func testSortingTugs() {
        near(.at(0.4, .tug, first: false)); near(.at(0.42 + 0.18, .tug, first: false), x: 9, deg: 4.5); near(.at(0.42 + 0.54, .tug, first: false), x: 11, deg: 5.5); near(.at(1.4, .tug, first: false))
    }
    func testImageSpinsTheWayYouDrew() {
        for clockwise in [true, false] { for i in 0..<9 {
            let f = SRPetFlourish.at(1.25 + (Double(i) + 0.5) * 0.105, .spin(clockwise: clockwise), first: true)
            XCTAssertEqual(f.clip, SRPetFlourish.turns[i]); XCTAssertEqual(f.isFlipped, i == 0 || i == 8 ? false : clockwise == (i > 4))
        } }
        XCTAssertNil(SRPetFlourish.at(1.2, .spin(clockwise: true), first: true).clip); XCTAssertNil(SRPetFlourish.at(2.3, .spin(clockwise: true), first: true).clip); XCTAssertNil(SRPetFlourish.at(1.5, .spin(clockwise: true), first: false).clip)
    }
    func testVisitsPlayThem() {
        var w = SRPetVisit.Words(); w.waitOK = 0; w.cheerAt = 1.5; w.right = .glance
        var v = SRPetVisit(); v.open(words: w); v.solved(firstTry: true, now: 0)
        XCTAssertEqual(v.pose(now: 0.3).clip, .walk); XCTAssertEqual(v.pose(now: 1).clip, .idle, "走到了先站着"); XCTAssertEqual(v.pose(now: 1.6).clip, .cheer); XCTAssertNil(v.pose(now: 1.4).line)
        XCTAssertEqual(v.pose(now: 1.5 + 3).clip, .walkq); XCTAssertFalse(v.isSettled(now: 5)); XCTAssertTrue(v.isSettled(now: 6))
        w.wrong = .tug; v.open(words: w); v.missed(livesLeft: 3, hasHint: false, now: 0)
        XCTAssertGreaterThan(v.pose(now: 0.52 + 0.6).flourish.x, 5); XCTAssertEqual(v.pose(now: 1.12, reduced: true).flourish, SRPetFlourish())
        v.missed(livesLeft: 1, hasHint: false, now: 10); XCTAssertEqual(v.pose(now: 11.12).flourish, SRPetFlourish(), "只剩一颗心就不闹了")
        v.missed(livesLeft: 3, hasHint: false, now: 20); XCTAssertEqual(v.pose(now: 21).clip, .sad); v.lookUp(now: 21); XCTAssertEqual(v.pose(now: 21.1).clip, .idle)
        v.open(); v.keepCompany(now: 0); XCTAssertEqual(v.pose(now: 1).clip, .walk); XCTAssertEqual(v.pose(now: 2).clip, .sniff); XCTAssertEqual(v.pose(now: 3).clip, .idle); XCTAssertNil(v.pose(now: 2).line); XCTAssertTrue(v.isSettled(now: 3)); XCTAssertTrue(v.pose(now: 9).isIn)
    }
    func testSpotsFollowTheRoomLeft() {
        XCTAssertEqual(SRPetVisitSpot.image(spare: 38).sink, 36, accuracy: 1e-9); XCTAssertEqual(SRPetVisitSpot.image(spare: 200).sink, 0, accuracy: 1e-9)
        XCTAssertEqual(SRPetVisitSpot.match(spare: 45).scale, 0.54); XCTAssertEqual(SRPetVisitSpot.match(spare: 46).scale, 0.9)
        XCTAssertTrue(SRPetVisitSpot.order(spare: 69).hidesBubble); XCTAssertFalse(SRPetVisitSpot.order(spare: 70).hidesBubble)
        XCTAssertEqual(SRPetVisitSpot.sorting(spare: 0).bottom, 0); XCTAssertEqual(SRPetVisitSpot.sorting(spare: 400).bottom, 40)
    }

    func testLooksAtTheFingerAndBack() {
        var b = SRPetBody()
        b.look(toward: 0.4); for _ in 0..<240 { b.step(1 / 60) }
        XCTAssertEqual(b.shear, 0.064, accuracy: 0.002); XCTAssertFalse(b.isResting)
        b.look(toward: 90); XCTAssertEqual(b.gaze, 0.07); b.look(toward: .nan); XCTAssertEqual(b.gaze, 0)
        b.look(toward: -0.4); b.release(); for _ in 0..<300 { b.step(1 / 60) }
        XCTAssertTrue(b.isResting); XCTAssertEqual(SRPetMesh.points(b), SRPetMesh.rest)
    }
    func testFlyingSwingsBackByItself() {
        var b = SRPetBody()
        b.fly(height: 3); XCTAssertEqual(b.height, 0, "没拎着就不会飞")
        b.lift(); for _ in 0..<12 { b.carry(height: 5, sideSpeed: 12, dt: 1 / 60); b.step(1 / 60) }
        var held = b; b.fly(height: 6); XCTAssertEqual(b.height, 6); XCTAssertTrue(b.isFlying)
        var far = (0.0, 0.0); for _ in 0..<60 { b.step(1 / 60); held.step(1 / 60) }
        for _ in 0..<30 { b.step(1 / 60); held.step(1 / 60); far = (max(far.0, abs(b.swing)), max(far.1, abs(held.swing))) }
        XCTAssertLessThan(far.0, far.1); XCTAssertEqual(b.height, 6)
        b.land(); XCTAssertFalse(b.isFlying); XCTAssertFalse(b.isHeld)
    }
    func testStarsAreLight() {
        func air(_ light: Bool) -> Int { var b = SRPetBody(), n = 0; b.isLight = light; b.hop(3); b.step(1 / 60); while b.height > 0, n < 600 { b.step(1 / 60); n += 1 }; return n }
        XCTAssertGreaterThan(Double(air(true)), Double(air(false)) * 1.6)
        var b = SRPetBody(); b.isLight = true; b.settle(); XCTAssertTrue(b.isLight)
        let c = DGCamera(width: 393, height: 852), at = DGGround(distance: 20, x: 0), low = SRPetPlace.make(camera: c, spot: at, tall: 5, body: SRPetBody(), shape: .of(.peng)), up = SRPetPlace.make(camera: c, spot: at, tall: 5, body: SRPetBody(), shape: .of(.peng), hover: 0.7)
        XCTAssertLessThan(up.cell.y, low.cell.y); XCTAssertLessThan(up.head.y, low.head.y); XCTAssertEqual(up.shadowAlpha, 0); XCTAssertEqual(up.ground.y, low.ground.y)
    }
}
