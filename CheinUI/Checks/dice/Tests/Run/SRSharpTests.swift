import XCTest
@testable import L22StoryRun

/// 画几倍清楚：默认真倍数，连着掉帧才降，降到两倍为止。
final class SRSharpTests: XCTestCase {
    /// 按这个帧数走这么多秒，返回降了几回。
    private func run(_ s: inout SRSharp, fps: Double, seconds: Double, from: Double = 100) -> Int {
        (0...Int(fps * seconds)).filter { s.frame(at: from + Double($0) / fps) }.count
    }
    func testStartsAtTheRealScale() {
        let s = SRSharp()
        XCTAssertEqual(s.scale(3), 3); XCTAssertEqual(s.scale(2), 2, "两倍的屏不多画")
        XCTAssertEqual(SRSharp(step: 1).scale(3), 2.4); XCTAssertEqual(SRSharp(step: 9).scale(3), 2); XCTAssertEqual(SRSharp(step: -4).scale(3), 3)
    }
    func testSmoothNeverDrops() {
        for fps in [52.0, 60, 120] { var s = SRSharp(); XCTAssertEqual(run(&s, fps: fps, seconds: 20), 0); XCTAssertEqual(s.step, 0) }
    }
    func testSlowDropsOneStepAtATimeAndStopsAtTwo() {
        var s = SRSharp()
        XCTAssertEqual(run(&s, fps: 40, seconds: 1.5), 0, "慢一秒不算")
        s = SRSharp(); XCTAssertEqual(run(&s, fps: 40, seconds: 2.5), 1); XCTAssertEqual(s.scale(3), 2.4)
        s = SRSharp(); XCTAssertEqual(run(&s, fps: 40, seconds: 30), 2); XCTAssertEqual(s.scale(3), 2)
    }
    func testAPauseStartsOver() {
        var s = SRSharp()
        for i in 0..<8 { XCTAssertEqual(run(&s, fps: 40, seconds: 1.4, from: 100 + Double(i) * 60), 0, "切到后台那段不算掉帧") }
        XCTAssertEqual(s.step, 0)
    }
}
