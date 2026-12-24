import XCTest
@testable import L22StoryRun

/// 怎么掷那一句：什么时候出、写什么、什么时候退、示范几次。数和小程序 run-duel/engine/guide.js 一样，node/Guide.mjs 拿那边真跑一遍对。
final class SRDuelGuideTests: XCTestCase {
    private let dt = 1.0 / 60
    @discardableResult private func run(_ g: inout SRDuelGuide, _ seconds: Double, mine: Bool = true, held: Bool = false, reduced: Bool = false) -> [Double] {
        var starts: [Double] = []
        for i in 0..<Int((seconds * 60).rounded()) where g.step(dt, mine: mine, held: held, reduced: reduced) { starts.append(Double(i) * dt) }
        return starts
    }

    func testWords() {
        var g = SRDuelGuide(canShake: true, isOpen: true)
        XCTAssertEqual(g.text, "摇一摇手机"); g.canShake = false
        XCTAssertEqual(g.text, "往上划，掷出去"); g.isRetry = true
        XCTAssertEqual(g.text, "再试一次")
    }

    /// 0.6 秒示范一次，停 4 秒再一次，最多两次；晃完回原位。
    func testRemindsAfterFourSeconds() {
        var g = SRDuelGuide(canShake: true, isOpen: true)
        let starts = run(&g, 20)
        XCTAssertEqual(starts.count, 2)
        XCTAssertEqual(starts[0], 0.6, accuracy: 0.03); XCTAssertEqual(starts[1] - starts[0] - SRDuelGuide.swing, 4, accuracy: 0.05)
        XCTAssertTrue(g.isOn); XCTAssertEqual(g.lean, 0)
        var still = SRDuelGuide(canShake: true, isOpen: true); XCTAssertEqual(run(&still, 20, reduced: true), [], "减弱动态不晃"); XCTAssertTrue(still.isOn)
        var swipe = SRDuelGuide(canShake: false, isOpen: true); XCTAssertEqual(run(&swipe, 20), []); XCTAssertTrue(swipe.isOn)
    }

    func testLeavesAtOnceWhenTouched() {
        var g = SRDuelGuide(canShake: true, isOpen: true); run(&g, 1); XCTAssertTrue(g.isOn)
        g.touch(byShake: false); run(&g, dt, held: true); XCTAssertFalse(g.isOn); XCTAssertEqual(g.lean, 0)
        run(&g, 0.6); XCTAssertFalse(g.isOn, "先别急着出来"); run(&g, 0.2); XCTAssertTrue(g.isOn)
        XCTAssertEqual(run(&g, 12), [], "碰过就不再示范")
        g.touch(byShake: true); run(&g, dt, held: true); run(&g, 0.85); XCTAssertFalse(g.isOn); run(&g, 0.1); XCTAssertTrue(g.isOn)
        run(&g, dt, mine: false); XCTAssertFalse(g.isOn, "掷出去就收")
    }

    /// 开局等两行大字读完；一直没说读完，六秒也出。
    func testWaitsForTheLead() {
        var g = SRDuelGuide(canShake: true, isOpen: false); run(&g, 3); XCTAssertFalse(g.isOn)
        g.isOpen = true; XCTAssertEqual(run(&g, 0.1).count, 1, "一出来马上示范"); XCTAssertTrue(g.isOn)
        var late = SRDuelGuide(canShake: true, isOpen: false); run(&late, 5.9); XCTAssertFalse(late.isOn); run(&late, 0.2); XCTAssertTrue(late.isOn)
        let lead = ["跟我摇骰子", "决定你的点数"]
        XCTAssertEqual(SRDuelGuide.reading(lead, reduced: false), 0.45 + 10 * 0.042 + 0.96 + 1.2, accuracy: 1e-9); XCTAssertEqual(SRDuelGuide.reading(lead, reduced: true), 2.1, accuracy: 1e-9)
    }

    /// 四种屏：那一句不压骰子和加成那一排，不出屏。
    func testPlaceIsClear() {
        for (w, h, bottom) in [(320.0, 568.0, 0.0), (375, 667, 0), (390, 844, 34), (430, 932, 34)] {
            let middle = SRDuelGuidePlace.middle(height: h, bottom: bottom), top = middle - SRDuelGuidePlace.half, perch = SRDuelRowRule.perch(height: h, bottom: bottom)
            XCTAssertLessThanOrEqual(middle + SRDuelGuidePlace.half, h - bottom); XCTAssertLessThanOrEqual(perch + SRDuelRowRule.height, top)
            var camera = DGCamera(width: w, height: h); camera.push = -SRDuelRowRule.shy(camera: camera, bottom: bottom)
            let d = camera.distance(atScreenY: camera.line(0.93)), foot = camera.horizon + 10.02 * camera.scale(at: d)
            XCTAssertLessThanOrEqual(foot, perch - 8 + 1e-6, "骰子压着加成 \(w)"); XCTAssertGreaterThan(camera.push, -12, "退得太远 \(w)")
            let type = SRDuelGuidePlace.size(width: w)
            XCTAssertLessThanOrEqual(Double(SRDuelGuide.shake.count) * type + 52, w - 48); XCTAssertLessThanOrEqual(Double(SRDuelGuide.swipe.count) * type, w - 48)
        }
    }
}
