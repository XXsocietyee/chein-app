import XCTest
import SRCore
@testable import SRStory

/// 出发页、封面、开场大字、顶栏和网页对过的数（CheinUI/Checks/story/WEB-A2-M.md）。
final class FrontWebTests: XCTestCase {
    private let lines = ["跟我摇骰子", "决定你的点数"]

    func testOpeningLettersComeOneByOne() {
        XCTAssertEqual(StoryOpeningMove.start(line: 0, index: 0), 0.45, accuracy: 1e-9)
        XCTAssertEqual(StoryOpeningMove.start(line: 1, index: 0), 0.66, accuracy: 1e-9)
        XCTAssertEqual(StoryOpeningMove.end(lines), 0.45 + 10 * 0.042 + 0.96, accuracy: 1e-9)
        XCTAssertEqual(StoryOpeningMove.end([]), 0)
    }

    func testOpeningGoesFromBlurToClear() {
        let first = StoryOpeningMove.pose(0, line: 0, index: 0)
        XCTAssertEqual(first.opacity, 0); XCTAssertEqual(first.blur, 12); XCTAssertEqual(first.rise, 1.08)
        let middle = StoryOpeningMove.pose(0.45 + 0.58 * 0.96, line: 0, index: 0)
        XCTAssertEqual(middle.blur, 1.6, accuracy: 1e-3); XCTAssertEqual(middle.rise, -0.09, accuracy: 1e-3); XCTAssertEqual(middle.opacity, 1, accuracy: 1e-3)
        XCTAssertEqual(StoryOpeningMove.pose(StoryOpeningMove.end(lines), line: 1, index: 5), .still)
        XCTAssertEqual(StoryOpeningMove.pose(.infinity, line: 0, index: 0), .still)
        let blur = (0...60).map { StoryOpeningMove.pose(Double($0) / 40, line: 0, index: 0).blur }
        XCTAssertTrue(zip(blur, blur.dropFirst()).allSatisfy { $0 + 1e-9 >= $1 })
    }

    func testPetTypesAndRestsAtStops() {
        let text = "我叫。好"
        XCTAssertEqual(StoryGreetPace.shown(text, at: 0.34), 0)
        XCTAssertEqual(StoryGreetPace.shown(text, at: 0.35), 1)
        XCTAssertEqual(StoryGreetPace.shown(text, at: 0.35 + 0.084), 3)
        XCTAssertEqual(StoryGreetPace.shown(text, at: 0.35 + 0.084 + 0.13), 3)
        XCTAssertEqual(StoryGreetPace.shown(text, at: 0.35 + 0.084 + 0.14), 4)
        XCTAssertEqual(StoryGreetPace.end(text), 0.35 + 0.042 * 3 + 0.14, accuracy: 1e-9)
    }

    /// 390 × 844 的屏，安全区上 47 下 34：画的位置和网页一样。
    func testGateArtSitsWhereTheWebPutsIt() {
        let layout = StoryGateLayout(width: 390, height: 763, largeType: false)
        func middle(_ look: Look) -> Double { 47 + layout.stageTop + layout.stageHeight / 2 + layout.lift(look) }
        XCTAssertEqual(layout.pyramidEdge, 250)
        XCTAssertEqual(middle(.stardust) - StoryPyramid().drawnHeight / 2, 150, accuracy: 2)
        XCTAssertEqual(middle(.paper) - 128, 150, accuracy: 2)
        XCTAssertEqual(middle(.survival), 273, accuracy: 2)
        XCTAssertEqual(middle(.cyber), 310, accuracy: 2)
        XCTAssertEqual(StoryFrontLayout.top(largeType: false) + 47, 140)
    }

    func testFogIsWrittenAtTheWebSpeed() {
        let strokes = StoryGateFog.strokes(width: 60, height: 60) { $0.x < 30 }
        XCTAssertEqual(strokes.count, 5 * 11)
        XCTAssertTrue(zip(strokes, strokes.dropFirst()).allSatisfy { $0.y * 0.6 + $0.x * 0.4 <= $1.y * 0.6 + $1.x * 0.4 })
        let writing = StoryGateFog.writing(strokes: 297)
        XCTAssertEqual(writing, 0.3536, accuracy: 1e-3)
        let line = StoryGateTimeline(look: .survival, chapterIndex: 1, glyphs: 1, writing: writing)
        XCTAssertEqual(line.caption, 0.5 + writing + 0.5 + 0.4, accuracy: 1e-9)
    }

    func testSealOvershoots() {
        let low = (0...60).map { StoryGateBrush.press(Double($0) / 100).scale }.min()!
        XCTAssertLessThan(low, 0.96)
        for step in 0...100 { XCTAssertTrue((0...1).contains(StoryGateBrush.press(Double(step) / 100).opacity)) }
    }

    func testVitalsMoveLikeTheWeb() {
        XCTAssertEqual(StoryVitalMove.kick(up: true).x, 1.18); XCTAssertEqual(StoryVitalMove.kick(up: false).y, 0.9)
        XCTAssertEqual(StoryVitalMove.float(0).opacity, 0); XCTAssertEqual(StoryVitalMove.float(0.2).opacity, 1, accuracy: 1e-6)
        XCTAssertEqual(StoryVitalMove.float(1).opacity, 0); XCTAssertEqual(StoryVitalMove.float(1).rise, 1.5)
        XCTAssertTrue(StoryVitalsTint.low(.luck, RunStats(hp: 5, sta: 10, luck: 1)))
        XCTAssertFalse(StoryVitalsTint.low(.luck, RunStats(hp: 5, sta: 10, luck: 2)))
    }
}
