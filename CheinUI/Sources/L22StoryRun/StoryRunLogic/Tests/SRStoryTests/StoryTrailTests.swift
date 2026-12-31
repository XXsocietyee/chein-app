import Foundation
import XCTest
import SRCore
import SRSamples
@testable import SRStory

final class StoryTrailTests: XCTestCase {
    private func chapter(_ id: Int, _ states: [StoryStop.State]) -> StoryChapter {
        StoryChapter(id: String(id), number: id, name: "最后一件失物", blocks: states.enumerated().map { index, state in
            StoryBlock(id: "\(id)/\(index).stop", kind: .stop(StoryStop(id: index + 1, name: "", state: state)))
        })
    }

    func testOnlyCompletedChaptersCanBeReviewed() {
        let done = chapter(1, [.done(.none)])
        var held = chapter(2, [.done(.none)])
        held.readable = false
        let list = [done, held, chapter(3, [.open]), chapter(4, [.arrived]), chapter(5, [.locked("")])]
        let trail = StoryTrail(list, current: "4")
        XCTAssertEqual(trail.index, 4)
        XCTAssertEqual(trail.prior, [done])
        XCTAssertEqual(trail.entries.map(\.selection), [.review("1"), .locked, .locked, .close, .locked])
        XCTAssertEqual(trail.entries.last?.name, "")
        XCTAssertTrue(StoryTrail(list, current: "missing").prior.isEmpty)
    }

    func testLiveCardEndsAtFirstUnfinishedStop() {
        for state in [StoryStop.State.open, .arrived, .checking, .locked("")] {
            var input = chapter(1, [.done(.none), state, .open])
            input.blocks.append(.init(id: "p", kind: .text("")))
            XCTAssertEqual(StoryTrail.visible(input).blocks, Array(input.blocks.prefix(2)))
        }
        let complete = chapter(1, [.done(.none), .done(.none)])
        XCTAssertEqual(StoryTrail.visible(complete), complete)
    }

    func testServerRoadSkipsUnusedBranchWithoutOpeningIt() {
        let input = chapter(1, [.locked(""), .open, .open])
        let live = StoryTrail.visible(input, road: .init(now: 2, over: false))
        XCTAssertEqual(live.blocks, [input.blocks[1]])
        XCTAssertTrue(StoryTrail.visible(input, road: .init(now: 3, over: true)).blocks.isEmpty)
    }

    func testDiceInsideCompletedStopTextStaysOutsideReview() {
        var input = chapter(1, [.done(.none)])
        input.blocks += [.init(id: "1/0.story", kind: .text("最后一件失物")),
                         .init(id: StoryWeave.rollID, kind: .rollEntry(label: "")),
                         .init(id: "1/0.story#2", kind: .text("")),
                         .init(id: "1/0.passed", kind: .text(""))]
        let folded = StoryTrail.folded(input)
        XCTAssertEqual(folded.blocks.map(\.id), ["1/0.stop", StoryWeave.rollID])
        XCTAssertEqual(folded.blocks.first?.stop?.review.count, 3)
    }

    func testCompletedStopOwnsOnlyItsOwnLines() {
        var input = chapter(1, [.done(.none)])
        input.blocks += [.init(id: "1/0.story", kind: .text("最后一件失物")),
                         .init(id: "1/0.passed", kind: .text("")),
                         .init(id: "1/p", kind: .text("")),
                         .init(id: "1/1.story", kind: .text(""))]
        let folded = StoryTrail.folded(input)
        XCTAssertEqual(folded.blocks.map(\.id), ["1/0.stop", "1/p", "1/1.story"])
        XCTAssertEqual(folded.blocks.first?.stop?.review, ["最后一件失物", ""])
        XCTAssertEqual(StoryTrail.folded(folded), folded)
    }

    func testStopActionsAreNotReplayable() {
        for state in [StoryStop.State.done(.none), .locked(""), .checking] {
            XCTAssertEqual(StoryHost.step(1, in: [chapter(1, [state])]), .none)
        }
        XCTAssertEqual(StoryHost.step(1, in: [chapter(1, [.open])]), .arrive)
        XCTAssertEqual(StoryHost.step(1, in: [chapter(1, [.arrived])]), .open)
    }

    func testResumeBeforeLiveStopNeverSkipsAhead() {
        let list = [chapter(1, [.done(.none)]), chapter(2, []), chapter(3, [.open]), chapter(4, [.locked("")])]
        for (saved, index) in [("1", 0), ("2", 1), ("3", 2), ("4", 2), ("missing", 2)] {
            var host = StoryHost()
            host.landed(.off, chapters: list, finished: false, hasOpened: true, savedChapter: saved)
            XCTAssertEqual(host.stage, .story)
            XCTAssertEqual(host.chapter, index)
        }
    }

    func testDeskHasNoWalkingEstimateAndMissingFixDoesNotGrantAnywhere() {
        let n = Double("最后一件失物".count)
        let point = StoryGeo(latitude: n, longitude: n)
        func card(_ meters: Int, mode: String? = nil) -> StoryDestination {
            StoryDestination(name: "", address: nil, hidden: false, point: point, meters: meters, runStartMode: mode)
        }
        XCTAssertNil(card(1, mode: " desk ").minutes)
        XCTAssertEqual(card(80, mode: "ALT").minutes, 1)
        XCTAssertEqual(card(81).minutes, 2)
        XCTAssertEqual(card(4800).minutes, 60)
        XCTAssertNil(card(4801).minutes)
        XCTAssertNil(card(Int.max).minutes)
        XCTAssertNil(card(0).minutes)
        let missing = StoryDestination(name: "", address: nil, hidden: true, point: nil, meters: 1)
        XCTAssertFalse(missing.anywhere)
        XCTAssertNil(missing.pin)
    }

    func testPickupUsesConfirmedItemIDsOncePerRun() {
        var run = LocalRun().run
        run.sessionId = "one"
        let title = "最后一件失物"
        var item = RunItem(stop: 1, id: "a", in: .bag, name: title, stat: nil, d: 0)
        run.items = [item]
        var gains = StoryItemGains()
        var read = StoryToolsRead(scope: "one", topic: title, stops: [], run: run)
        gains.takeConfirmed(read)
        item.id = "b"; item.in = .wait
        run.items.append(item)
        item.in = .bag; item.id = "c"; item.from = "mid"
        run.items.append(item)
        read.run = run
        read.bag = StoryThemeBag(items: [.init(source: .theme("c"), name: title)])
        gains.takeConfirmed(read)
        XCTAssertNil(gains.showing)
        read.run?.items[1].in = .bag
        gains.takeConfirmed(read)
        XCTAssertEqual(gains.queue.count, 1)
        gains.next()
        read.run?.items[1].stop = 2
        gains.takeConfirmed(read)
        XCTAssertNil(gains.showing)
        read.run?.sessionId = "two"
        read.bag?.items.append(.init(source: .theme("d"), name: title))
        gains.takeConfirmed(read)
        XCTAssertNil(gains.showing)
    }

    func testBranchOnlyAcceptsCurrentOptionsAndExactRetries() {
        func act(_ option: String?, pending: Bool = false, busy: Bool = false, current: Bool = true) -> StoryChoiceAction? {
            StoryChoiceAction.resolve(option, options: ["a", "b"], pending: pending, busy: busy, current: current)
        }
        XCTAssertEqual(act("b"), .choose("b"))
        XCTAssertNil(act("c"))
        XCTAssertNil(act("a", busy: true))
        XCTAssertNil(act("a", current: false))
        XCTAssertNil(act("b", pending: true))
        XCTAssertEqual(act(nil, pending: true), .retry)
        XCTAssertNil(act(nil, pending: true, busy: true))
        XCTAssertNil(act(nil))
    }
}
