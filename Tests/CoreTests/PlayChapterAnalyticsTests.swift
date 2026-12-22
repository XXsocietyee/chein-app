import XCTest
@testable import QuestifyCore

/// r17-L04: chapter events match the mini program (`chapter-events.js`) in names, fields and dedupe.
final class PlayChapterAnalyticsTests: XCTestCase {
    private func tracker() -> PlayChapterAnalyticsTracker {
        PlayChapterAnalyticsTracker(topicID: 12, runID: 88, chapterID: 302, chapterIndex: 2)
    }

    func testEnterAndEndShownCarryIdsOnlyAndSendOncePerRunAndChapter() {
        var t = tracker()
        let enter = t.enter(look: "XMAS")
        XCTAssertEqual(enter?.event, .chapterEnter)
        XCTAssertEqual(enter?.idempotencyKey, "chapter_enter:88:302:1")
        XCTAssertEqual(enter?.properties, ["topicId": .string("12"), "runId": .string("88"), "chapterIdx": .integer(2), "look": .string("XMAS")])
        XCTAssertNil(t.enter(look: "XMAS"))
        XCTAssertEqual(t.shown(end: true)?.event, .chapterEndShown)
        XCTAssertNil(t.shown(end: true))
        XCTAssertEqual(t.shown(end: true, isFinal: true)?.properties["isFinal"], .bool(true))
        XCTAssertNil(t.shown(end: false))
    }

    func testBlockedTapsProduceOneDeadTapAndScreenCapsAtTen() {
        var t = tracker()
        let start = Date(timeIntervalSince1970: 1_000)
        _ = t.shown(end: false, at: start)
        var events: [PlayChapterAnalyticsTracker.Emission] = []
        for i in 0..<12 { events += t.tap(blocked: .readCursor, endScreen: false, at: start.addingTimeInterval(Double(i) * 0.1)) }
        XCTAssertEqual(events.filter { $0.event == .chapterContinueTap }.count, 10)
        let dead = events.filter { $0.event == .tapDead }
        XCTAssertEqual(dead.count, 1)
        XCTAssertEqual(dead.first?.properties["control"], .string("chapter_continue"))
        XCTAssertEqual(dead.first?.properties["taps"], .integer(3))
        XCTAssertEqual(events.first?.properties["blocked"], .string("read_cursor"))
        XCTAssertEqual(events[1].properties["msSinceShown"], .integer(100))
    }

    func testUnblockedTapsAreNotDead() {
        var t = tracker()
        var events: [PlayChapterAnalyticsTracker.Emission] = []
        for _ in 0..<4 { events += t.tap(blocked: .none, endScreen: true) }
        XCTAssertEqual(events.count, 4)
        XCTAssertEqual(events.first?.properties["screen"], .string("end"))
    }

    func testEventsAreOnTheClientAllowList() {
        for event in PlayChapterEvent.allCases { XCTAssertTrue(AnalyticsEventClient.allowedEvents.contains(event.rawValue), event.rawValue) }
    }

    @MainActor
    func testAOncePerRunEventIsQueuedOnceAcrossVisitsAndNeverWithoutAClientOrGate() throws {
        final class Memory: AnalyticsQueueStoring {
            var queue: [AnalyticsQueuedEvent] = []
            func load(accountID: Int) -> [AnalyticsQueuedEvent]? { queue }
            func save(_ queue: [AnalyticsQueuedEvent], accountID: Int) -> Bool { self.queue = queue; return true }
        }
        let suite = "r17-port-a-chapter-events"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite)); defaults.removePersistentDomain(forName: suite)
        defer { defaults.removePersistentDomain(forName: suite) }
        let memory = Memory()
        let client = AnalyticsEventClient(accountID: 7, store: memory, isCurrent: { true }, post: { _ in false })
        var first = tracker(), again = tracker()
        XCTAssertFalse(PlayChapterAnalyticsTracker.send(tracker().enterEmission, via: nil, chapterID: 302, defaults: defaults))
        XCTAssertFalse(PlayChapterAnalyticsTracker.send(tracker().enterEmission, via: client, chapterID: 302, gate: false, defaults: defaults))
        XCTAssertTrue(PlayChapterAnalyticsTracker.send(first.enter(look: nil), via: client, chapterID: 302, defaults: defaults))
        XCTAssertFalse(PlayChapterAnalyticsTracker.send(again.enter(look: nil), via: client, chapterID: 302, defaults: defaults), "reopened chapter")
        XCTAssertEqual(memory.queue.map(\.idempotencyKey), ["ios_chapter_enter:88:302:1"])
        XCTAssertEqual(memory.queue.first?.bizType, "topic_chapter")
        XCTAssertEqual(memory.queue.first?.bizId, 302)
    }
}

private extension PlayChapterAnalyticsTracker {
    var enterEmission: Emission? { var copy = self; return copy.enter(look: nil) }
}
