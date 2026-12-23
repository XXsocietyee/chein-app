import XCTest
import SRCore
@testable import SRStory

final class StopFaceTests: XCTestCase {
    private func face(_ s: StoryStop.State, _ d: StoryStopDelivery = .none) -> StoryStopFace? { StoryStopFace(state: s, delivery: d) }

    func testEachStateHasItsOwnFaceAndTap() {
        let table: [(StoryStop.State, StoryStopDelivery, StoryStopFace.Kind, Bool)] = [
            (.locked("先把上一件送走"), .none, .locked, false), (.open, .none, .open, true), (.arrived, .none, .arrived, true),
            (.checking, .none, .checking, false), (.arrived, .waiting, .waiting, false), (.arrived, .failed("信号不好"), .failed, true),
            (.open, .waiting, .waiting, false), (.open, .failed(""), .failed, true),
        ]
        for (state, delivery, kind, tap) in table {
            XCTAssertEqual(face(state, delivery)?.kind, kind, "\(state) \(delivery)")
            XCTAssertEqual(face(state, delivery)?.canOpen, tap, "\(state) \(delivery)")
        }
        let symbols = [face(.locked("")), face(.open), face(.arrived), face(.checking), face(.open, .waiting), face(.open, .failed(""))].compactMap { $0?.symbol }
        XCTAssertEqual(Set(symbols).count, StoryStopFace.Kind.allCases.count)
    }
    func testDoneStopDrawsNothing() {
        XCTAssertNil(face(.done(.none)))
        XCTAssertNil(face(.done(.text("两个字")), .failed("旧的")))
    }
    func testServerReasonIsShownAsGiven() {
        XCTAssertEqual(face(.locked(" 先把上一件送走\n"))?.reason, "先把上一件送走")
        XCTAssertNil(face(.locked("  "))?.reason)
        XCTAssertEqual(face(.arrived, .failed("信号不好"))?.reason, "信号不好")
    }
    func testServerCheckingOverridesOldDelivery() {
        XCTAssertEqual(face(.checking, .failed("旧的"))?.kind, .checking)
        XCTAssertEqual(face(.locked("x"), .waiting)?.kind, .locked)
    }
    func testOnlyATappableCuedStopDemonstrates() {
        XCTAssertEqual(face(.open)?.demonstrates(cued: true), true)
        XCTAssertEqual(face(.open)?.demonstrates(cued: false), false)
        XCTAssertEqual(face(.checking)?.demonstrates(cued: true), false)
        XCTAssertEqual(face(.arrived, .waiting)?.demonstrates(cued: true), false)
    }
    func testOfflineNeverSubmitsAgain() {
        var gate = StoryTapGate(), sent = 0
        for i in 0..<20 where face(.arrived, .waiting)!.canOpen && gate.pass(at: Double(i)) { sent += 1 }
        XCTAssertEqual(sent, 0)
    }
    func testFastTapsOpenOnce() {
        var gate = StoryTapGate()
        XCTAssertEqual([0, 0.05, 0.2, 0.79].filter { gate.pass(at: 100 + $0) }.count, 1)
        XCTAssertTrue(gate.pass(at: 100.81))
    }
    func testNudgeComesBackFiveSecondsAfterItEnds() {
        let a = StoryStopNudgeRhythm.start(of: 0), b = StoryStopNudgeRhythm.start(of: 1)
        XCTAssertEqual(b - (a + StoryStopNudgeRhythm.beat), 5, accuracy: 1e-9)
    }
}

final class StopLayoutTests: XCTestCase {
    private let widths: [CGFloat] = [375, 393, 402, 440].map { $0 - 32 }
    private let scales: [CGFloat] = [0.82, 1, 1.35, 2, 3.12]

    func testMapAndBodyNeverOverlapAndAreTappable() {
        for w in widths { for s in scales {
            let l = StoryStopLayout(width: w, scale: s, hasMap: true)
            XCTAssertGreaterThanOrEqual(l.mapArea!.height, 44)
            XCTAssertEqual(l.mapArea!.maxY, l.bodyTop)
        } }
    }
    func testNoMapLeavesNoHole() {
        let l = StoryStopLayout(width: 343, scale: 1, hasMap: false)
        XCTAssertNil(l.mapArea); XCTAssertEqual(l.bodyTop, 0); XCTAssertEqual(l.bodyPadding, 18)
    }
    func testActionRowFitsOrStacks() {
        for w in widths {
            for (a, b) in [("我到了", "怎么走"), ("I’m here", "Directions"), ("还有 1.2 公里", "怎么走")] {
                XCTAssertFalse(StoryStopLayout(width: w, scale: 1, hasMap: true).stacks(action: a, aside: b), a)
            }
            XCTAssertTrue(StoryStopLayout(width: w, scale: 3.12, hasMap: true).stacks(action: "Try again", aside: "Directions"))
            // 最长的原因、最大字号也不会硬挤在一行
            XCTAssertTrue(StoryStopLayout(width: w, scale: 1, hasMap: true).stacks(action: String(repeating: "长", count: 40), aside: "怎么走"))
        }
    }
    func testObjectGivesWayToLargeType() {
        XCTAssertTrue(StoryStopLayout(width: 343, scale: 1, hasMap: true).showsObjectBeside)
        XCTAssertFalse(StoryStopLayout(width: 343, scale: 3.12, hasMap: true).showsObjectBeside)
    }
    func testBeforeFirstLayoutNothingIsNegative() {
        XCTAssertEqual(StoryStopLayout(width: -5, scale: 0, hasMap: true).mapArea?.width, 0)
    }
    func testFourLooksDiffer() {
        let all = Look.allCases.map(StoryStopSurface.of)
        for i in all.indices { for j in all.indices where j > i { XCTAssertNotEqual(all[i], all[j]) } }
    }
}
