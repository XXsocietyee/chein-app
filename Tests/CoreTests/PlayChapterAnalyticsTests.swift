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

    func testKitFailIsBoundedToThreeAttempts() {
        var t = tracker()
        XCTAssertEqual(t.kitFail(nodeID: 5, kitKey: "qa", code: .net, attempt: 1)?.properties["code"], .string("net"))
        XCTAssertNil(t.kitFail(nodeID: 5, kitKey: "qa", code: .net, attempt: 1))
        XCTAssertNil(t.kitFail(nodeID: 5, kitKey: "qa", code: .net, attempt: 4))
    }

    /// Port note (r17 on the preview line): the names wait for the server list (#614 sends only names the server takes).
    func testEventsAreOnTheClientAllowListOrWaitForTheServer() {
        for event in PlayChapterEvent.allCases {
            let allowed = AnalyticsEventClient.allowedEvents.contains(event.rawValue)
            let waiting = AnalyticsEventClient.awaitingServerEvents.contains(event.rawValue)
            XCTAssertTrue(allowed != waiting, event.rawValue)
        }
    }

    @MainActor
    func testSendIsOffWhileTheStageGateIsOff() {
        var t = tracker()
        XCTAssertFalse(PlayChapterAnalyticsTracker.send(t.enter(look: nil), via: nil, chapterID: 302))
    }
}
