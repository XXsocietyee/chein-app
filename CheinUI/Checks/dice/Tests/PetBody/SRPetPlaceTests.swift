import XCTest
@testable import L22StoryRun

final class SRPetPlaceTests: XCTestCase {
    func testStandsOnItsSpot() {
        for (w, h) in [(375.0, 667.0), (390, 844), (402, 874), (440, 956)] {
            let camera = DGCamera(width: w, height: h), spot = DGGround(distance: 39, x: -2.5), p = SRPetPlace.make(camera: camera, spot: spot, tall: 11, body: SRPetBody(), shape: .of(.peng)), at = camera.project(spot)
            // 图里脚的那一行正好踩在地上那一点，头顶在 0.98 个身高处。
            XCTAssertEqual(p.cell.y + p.cell.height * (1 - SRPetPlace.foot), at.y, accuracy: 1e-6)
            XCTAssertEqual(p.cell.x + p.cell.width / 2, at.x, accuracy: 1e-6)
            XCTAssertEqual(at.y - p.head.y, 11 * 0.98 * at.scale, accuracy: 1e-6)
            XCTAssertTrue(p.shadow.y < at.y && p.shadow.y + p.shadow.height > at.y)
            XCTAssertGreaterThanOrEqual(p.touch.width, 44); XCTAssertGreaterThanOrEqual(p.touch.height, 44)
        }
    }
    func testHopLeavesShadowBehind() {
        var body = SRPetBody(); let camera = DGCamera(width: 390, height: 844), spot = DGGround(distance: 30, x: 0), low = SRPetPlace.make(camera: camera, spot: spot, tall: 11, body: body, shape: .of(.peng))
        body.hop(3); for _ in 0..<15 { body.step(1 / 60) }
        let high = SRPetPlace.make(camera: camera, spot: spot, tall: 11, body: body, shape: .of(.peng))
        XCTAssertLessThan(high.head.y, low.head.y); XCTAssertLessThan(high.cell.y, low.cell.y)
        XCTAssertEqual(high.ground.y, low.ground.y); XCTAssertLessThan(high.shadow.width, low.shadow.width); XCTAssertEqual(high.shadowAlpha, 0.55); XCTAssertEqual(low.shadowAlpha, 0.55)   // 网页只收小，不变淡
    }
    /// 气泡指着整一个身高的地方：身子歪、压扁它不动，跳起来才跟着走。
    func testSpeechFollowsOnlyTheHop() {
        let camera = DGCamera(width: 390, height: 844), spot = DGGround(distance: 30, x: 0), still = SRPetPlace.make(camera: camera, spot: spot, tall: 11, body: SRPetBody(), shape: .of(.peng))
        XCTAssertEqual(still.ground.y - still.speech.y, 11 * camera.scale(at: 30), accuracy: 0.001); XCTAssertEqual(still.speech.x, still.ground.x)
        var flat = SRPetBody(); flat.squash(-9); for _ in 0..<5 { flat.step(1 / 60) }
        let low = SRPetPlace.make(camera: camera, spot: spot, tall: 11, body: flat, shape: .of(.peng))
        XCTAssertEqual(low.speech.y, still.speech.y, accuracy: 0.001); XCTAssertNotEqual(low.head.y, still.head.y)
        var up = SRPetBody(); up.hop(3); for _ in 0..<15 { up.step(1 / 60) }
        XCTAssertLessThan(SRPetPlace.make(camera: camera, spot: spot, tall: 11, body: up, shape: .of(.peng)).speech.y, still.speech.y)
    }
    func testBubbleStaysOnScreen() {
        for screen in [375.0, 390, 440] { for x in stride(from: -80.0, through: 520, by: 20) { for w in [60.0, 150, 270] {
            let b = SRPetPlace.bubble(head: (x, 30), width: w, height: 48, screen: screen, top: 60)
            XCTAssertGreaterThanOrEqual(b.x - w / 2, 13.9); XCTAssertLessThanOrEqual(b.x + w / 2, screen - 13.9); XCTAssertGreaterThanOrEqual(b.y - 24, 60)
            XCTAssertLessThanOrEqual(abs(b.tail), max(0, w / 2 - 22))
        } } }
        // 窄屏、矮屏缩一号，照网页 is-nar、is-low。
        XCTAssertEqual(SRPetPlace.say(width: 390, height: 844), .init())
        XCTAssertEqual(SRPetPlace.say(width: 320, height: 700), .init(letter: 14, line: 21, above: 9, side: 14, most: 242))
        XCTAssertEqual(SRPetPlace.say(width: 320, height: 568), .init(letter: 13, line: 18, above: 6, side: 14, most: 242, top: 98))
        XCTAssertEqual(SRPetPlace.bubble(head: (190, 400), width: 120, height: 48, screen: 390, top: 60).tail, -18)
    }
    /// 八个单位以内脚不打滑：一秒走多远，正好是脚迈出去那么远。
    func testFeetDoNotSlide() {
        var w = SRPetWalk(at: DGGround(distance: 40, x: 0)); w.go(to: DGGround(distance: 12, x: 0), speed: 7)
        var walked = 0.0, stepped = 0.0
        for _ in 0..<600 where w.isWalking { let from = w.spot.distance, rate = w.rate; w.step(1 / 120); guard w.speed > 1.7 else { continue }; walked += from - w.spot.distance; stepped += rate * SRGroundScroll.clipRate / 120 * SRGroundScroll.unitsPerFrame }
        XCTAssertGreaterThan(walked, 20); XCTAssertEqual(stepped / walked, 1, accuracy: 0.03)
    }
    func testVisitSettles() {
        var v = SRPetVisit(); XCTAssertTrue(v.isSettled(now: 0))
        v.solved(firstTry: true, now: 0); XCTAssertFalse(v.isSettled(now: 2)); XCTAssertTrue(v.isSettled(now: 5)); XCTAssertTrue(v.pose(now: 5).isIn)
        v.missed(livesLeft: 3, hasHint: true, now: 10); XCTAssertFalse(v.isSettled(now: 10.2)); XCTAssertFalse(v.isSettled(now: 12)); XCTAssertTrue(v.isSettled(now: 14)); XCTAssertFalse(v.pose(now: 14).isIn)
    }
    /// 头顶那张纸：五只都露在自己的头顶上，下沿插进毛里；荡过去反着歪。
    func testPaperSitsBehindEachHead() {
        for pet in DGPet.allCases {
            let shape = SRPetShape.of(pet), body = SRPetBody(), high = SRPetPlace.paperHeight(shape: shape, body: body)
            for half in [0.13, 0.17] { XCTAssertGreaterThan(high + half, shape.tall); XCTAssertLessThan(high - half, shape.tall) }
        }
        XCTAssertEqual(SRPetPlace.paperHeight(shape: .of(.peng), body: SRPetBody()), 0.985, accuracy: 1e-9)
        XCTAssertEqual(SRPetPlace.paperTilt(body: SRPetBody(), time: 0), 0)
        XCTAssertEqual(SRPetPlace.shade(.paper), "#4a3110"); XCTAssertEqual(SRPetPlace.shade(.survival), "#2c4664")
    }
}
