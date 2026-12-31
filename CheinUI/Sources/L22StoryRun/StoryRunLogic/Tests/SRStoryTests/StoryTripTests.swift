import SRCore
import SRSamples
import XCTest
@testable import SRStory

final class StoryTripTests: XCTestCase {
    private func read(_ hints: [[String]?] = [[], []]) -> StoryToolsRead {
        StoryToolsRead(scope: "test", topic: "最后一件失物", stops: hints.enumerated().map { i, seen in
            StoryToolsStop(id: i + 1, name: String(i + 1), done: true, hints: seen)
        })
    }

    func testServerDecidesEvenAfterRecoveryOrLuckyRoll() throws {
        for look in Look.allCases {
            for situation in ["圆满", "遗憾", "归零", "幸运"] {
                var run = Samples.run(situation == "遗憾" ? "遗憾" : "圆满")
                if situation == "归零" { run.heals.hp = 1 }
                if situation == "幸运" { run.end?.lucky = true }
                run.start?.n = 3
                run.start?.total = 9
                run.mid?.total = 18
                run.end?.total = 27
                var data = read()
                data.kilometres = "3.24"
                let trip = try XCTUnwrap(StoryTrip(data, finished: true, run: run) { _ in nil })
                XCTAssertEqual(trip.recap.dice.map(\.shown), [3, 18, 27])
                XCTAssertEqual(trip.recap.dice.last?.lucky, situation == "幸运")
                XCTAssertEqual(trip.read.kilometres, "3.2")
                XCTAssertTrue(trip.recap.facts.contains(.kilometres("3.2")))
                let end = StoryWeave.ending(StoryEnding(id: "", name: "", blocks: [], perfect: nil), run: run)
                XCTAssertEqual(end.perfect, situation != "遗憾")
                XCTAssertEqual(StoryPassportFlow.duration(look, reduced: false), 1890)
                XCTAssertEqual(StoryPassportFlow.duration(look, reduced: true), look == .stardust ? 500 : 320)
            }
        }
    }

    func testUnavailableIsNotAPlainTrip() {
        var run = Samples.run("圆满")
        func trip(_ data: StoryToolsRead?, _ finished: Bool = true) -> StoryTrip? {
            StoryTrip(data, finished: finished, run: run) { _ in nil }
        }
        XCTAssertNil(trip(nil))
        XCTAssertNil(trip(read([])))
        XCTAssertNil(trip(read(), false))
        XCTAssertNil(StoryTrip(read(), finished: true, run: run, completedStops: [1]) { _ in nil })
        var other = read()
        other.run = run
        other.run?.sessionId = "other"
        XCTAssertNil(trip(other))
        run.end?.final = false
        XCTAssertNil(trip(read()))
        XCTAssertFalse(StoryTrip.dice(run).contains { $0.kind == .end })
        run.end?.final = true
        run.card = nil
        XCTAssertNil(trip(read()))
        run = Samples.run("圆满")
        run.ending = nil
        XCTAssertNil(trip(read()))
        let plain = StoryTrip(read(), finished: true, run: nil) { _ in nil }
        XCTAssertEqual(plain?.recap.dice, [])
        XCTAssertNil(plain?.read.kilometres)
    }

    func testHintEvidence() {
        var run = Samples.run("圆满")
        func awarded(_ stops: [[String]?]) -> Bool {
            var data = read(stops)
            data.run = run
            return StoryRecapView(data).chips.contains(.noHint)
        }
        XCTAssertFalse(awarded([]))
        XCTAssertFalse(awarded([nil, []]))
        XCTAssertFalse(awarded([[], ["1"]]))
        XCTAssertTrue(awarded([[], []]))
        run.swaps = 1
        XCTAssertFalse(awarded([[], []]))
        run.swaps = 0
        run.side?.hints = ["1"]
        XCTAssertFalse(awarded([[], []]))
    }

    func testLegacyEmptyArraysAreNotProofAndSkippedStopsDoNotCount() throws {
        var data = read([[], [], []])
        let run = Samples.run("圆满")
        func load() throws -> StoryTrip {
            try XCTUnwrap(StoryTrip(data, finished: true, run: run) { _ in nil })
        }
        XCTAssertFalse(try load().recap.chips.contains(.noHint))
        data.tripNodes = [1: .init(usedHints: [], doneAt: 2), 2: .init(usedHints: [], doneAt: 1),
                          3: .init(usedHints: nil, completionMode: "SKIPPED")]
        XCTAssertEqual(try load().stamps.map(\.id), [2, 1])
        XCTAssertEqual(try load().arrival(2), "08:00")
        XCTAssertTrue(try load().recap.chips.contains(.noHint))
        data.tripNodes[1] = .init(usedHints: nil)
        XCTAssertEqual(try load().stamps.map(\.id), [1, 2])
        XCTAssertFalse(try load().recap.chips.contains(.noHint))
    }

    func testSpreadsAndOneShotReturn() {
        for count in 1...32 {
            let book = StoryPassportBook(stops: count, medals: true, summary: true, route: true)
            let indices = book.pages.flatMap { page -> [Int] in
                if case .stops(let i) = page { return i }
                return []
            }
            XCTAssertEqual(indices, Array(0..<(count - 1)))
            XCTAssertEqual(Array(book.pages.suffix(5)), [.seal, .medals, .summary, .route, .inventory])
            var flow = StoryPassportFlow(book: book, hasMap: true, sealed: false)
            XCTAssertEqual(flow.stage, .map)
            flow.advance()
            XCTAssertEqual(flow.stage, .card)
            flow.advance()
            flow.turn(1)
            flow.close(at: 0)
            XCTAssertEqual(flow.stage, .book)
            XCTAssertEqual(flow.page, book.seal)
            XCTAssertTrue(flow.stamp(at: 1))
            XCTAssertFalse(flow.stamp(at: 1.1))
            flow.close(at: 1.2)
            XCTAssertEqual(flow.stage, .book)
            flow.turn(1)
            XCTAssertEqual(flow.page, book.seal + 1)
            flow.close(at: 2)
            XCTAssertTrue(flow.finish())
            XCTAssertFalse(flow.finish())
            XCTAssertEqual(StoryPassportFlow(book: book, hasMap: true, sealed: true).stage, .book)
        }
    }

    func testMissingNumbersAndEmptyPages() {
        for value in ["", "0", "0.01", "-1", "NaN", "inf", "2km"] {
            XCTAssertNil(StoryTrip.kilometres(value))
        }
        XCTAssertEqual(StoryTrip.kilometres("10.0"), "10")
        XCTAssertEqual(StoryTrip.kilometres("2.25"), "2.3")
        XCTAssertNil(StoryTrip.distance([]))
        let book = StoryPassportBook(stops: 1, medals: false, summary: false, route: false)
        XCTAssertEqual(book.pages, [.seal, .inventory])
        XCTAssertEqual(StoryPassportFlow(book: book, hasMap: false, sealed: false).stage, .card)
    }
}
