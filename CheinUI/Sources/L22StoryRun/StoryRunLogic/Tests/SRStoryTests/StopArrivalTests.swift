import XCTest
import SRCore
@testable import SRStory

final class StopArrivalTests: XCTestCase {
    private let line = "架子最下面那一格"   // 8 字

    func testStayFormula() {
        XCTAssertEqual(StoryArrival.stay([]), 1.2, accuracy: 1e-9)
        XCTAssertEqual(StoryArrival.stay([line]), 1.696, accuracy: 1e-9)
        XCTAssertEqual(StoryArrival.stay([line, line]), 2.192, accuracy: 1e-9)
        XCTAssertEqual(StoryArrival.stay(["一\n二"]), 1.324, accuracy: 1e-9)
        XCTAssertEqual(StoryArrival.stay([String(repeating: "字", count: 125)]), 8.95, accuracy: 1e-9)
        XCTAssertEqual(StoryArrival.stay([String(repeating: "字", count: 126)]), 9, accuracy: 1e-9)
        XCTAssertEqual(StoryArrival.stay([String(repeating: "字", count: 9000)]), 9, accuracy: 1e-9)
    }
    func testWaitsThenEntersOnce() {
        var a = StoryArrival()
        XCTAssertEqual(a.begin(stop: 7, lines: [line], at: 10), .telling)
        XCTAssertEqual(a.tick(at: 11.69), .ignored)
        XCTAssertEqual(a.tick(at: 11.70), .enter(7))
        XCTAssertEqual(a.tick(at: 12), .ignored)
        XCTAssertEqual(a.tap(at: 12), .ignored)
    }
    func testTapSkipsAndRepeatedTapsEnterOnce() {
        var a = StoryArrival()
        _ = a.begin(stop: 7, lines: [line], at: 0)
        XCTAssertEqual(a.tap(at: 0.2), .ignored, "点「到了」的那一下不算跳过")
        let entered = [0.5, 0.51, 0.52, 2.0].map { a.tap(at: $0) }.filter { $0 == .enter(7) }
        XCTAssertEqual(entered.count, 1)
        XCTAssertEqual(a.tick(at: 5), .ignored)
    }
    func testSecondBeginIsIgnoredUntilReset() {
        var a = StoryArrival()
        _ = a.begin(stop: 7, lines: [line], at: 0)
        XCTAssertEqual(a.begin(stop: 7, lines: [line], at: 0.1), .ignored)
        XCTAssertEqual(a.begin(stop: 8, lines: [], at: 0.1), .ignored)
        _ = a.tap(at: 1)
        XCTAssertEqual(a.begin(stop: 7, lines: [line], at: 1.1), .ignored)
        a.reset()
        XCTAssertEqual(a.begin(stop: 8, lines: [line], at: 2), .telling)
    }
    func testStopWithNothingToSayEntersAtOnce() {
        var a = StoryArrival()
        XCTAssertEqual(a.begin(stop: 3, lines: ["", " \n"], at: 0), .enter(3))
        XCTAssertEqual(a.tap(at: 1), .ignored)
    }
    func testLeavingBeforeTheEndNeverEnters() {
        var a = StoryArrival()
        _ = a.begin(stop: 7, lines: [line], at: 0)
        a.reset()
        XCTAssertEqual(a.tick(at: 99), .ignored)
        XCTAssertEqual(a.tap(at: 99), .ignored)
    }
    func testVoiceOverWaitsForThePlayer() {
        var a = StoryArrival()
        _ = a.begin(stop: 7, lines: [line], waitsForTap: true, at: 0)
        XCTAssertEqual(a.tick(at: 600), .ignored)
        XCTAssertEqual(a.tap(at: 601), .enter(7))
    }
}
