import XCTest
@testable import QuestifyCore

/// ui-1 st-privacy (WIP, not run: no Swift toolchain in the routine). 使用数据: answer parsing, the one gate in front of
/// usage events, and the signed-out choice that must go out before any waiting event.
@MainActor final class PrivacyAnalyticsPreferenceTests: XCTestCase {
    private final class Memory: AnalyticsQueueStoring {
        var queue: [AnalyticsQueuedEvent] = []
        func load(accountID: Int) -> [AnalyticsQueuedEvent]? { queue }
        func save(_ queue: [AnalyticsQueuedEvent], accountID: Int) -> Bool { self.queue = queue; return true }
    }

    private func envelope(_ json: String) -> PlayWireValue? { try? JSONDecoder().decode(PlayWireValue.self, from: Data(json.utf8)) }
    private func defaults() -> UserDefaults {
        let name = "privacy-analytics-\(UUID().uuidString)"
        let d = UserDefaults(suiteName: name)!; d.removePersistentDomain(forName: name); return d
    }

    func testStateParsesOnlyExactShapes() {
        XCTAssertEqual(PrivacyAnalyticsReply.classify(envelope: envelope(#"{"code":200,"data":{"enabled":false,"changedAt":null,"source":"MEMBER"}}"#), status: 200),
                       .state(.init(enabled: false, changedAt: nil, source: .member)))
        XCTAssertEqual(PrivacyAnalyticsReply.classify(envelope: envelope(#"{"code":200,"data":{"enabled":true,"changedAt":1766400000000,"source":"DEFAULT"}}"#), status: 200),
                       .state(.init(enabled: true, changedAt: 1766400000000, source: .default)))
        // "true" as a string, an unknown source or a missing answer are not an answer: hide, never guess.
        XCTAssertEqual(PrivacyAnalyticsReply.classify(envelope: envelope(#"{"code":200,"data":{"enabled":"true","source":"MEMBER"}}"#), status: 200), .notOffered)
        XCTAssertEqual(PrivacyAnalyticsReply.classify(envelope: envelope(#"{"code":200,"data":{"enabled":true,"source":"OTHER"}}"#), status: 200), .notOffered)
        XCTAssertEqual(PrivacyAnalyticsReply.classify(envelope: nil, status: 404), .notOffered)
    }

    func testErrorCodes() {
        XCTAssertEqual(PrivacyAnalyticsReply.classify(envelope: envelope(#"{"code":401,"errorCode":"ANALYTICS_LOGIN_REQUIRED"}"#), status: 200), .loginRequired)
        XCTAssertEqual(PrivacyAnalyticsReply.classify(envelope: envelope(#"{"code":400,"errorCode":"ANALYTICS_PREFERENCE_UNAVAILABLE"}"#), status: 200), .tryAgain)
        XCTAssertEqual(PrivacyAnalyticsReply.classify(envelope: envelope(#"{"code":400,"errorCode":"ANALYTICS_ENABLED_REQUIRED"}"#), status: 200), .tryAgain)
        XCTAssertEqual(PrivacyAnalyticsReply.classify(envelope: nil, status: 503), .tryAgain)
    }

    func testMemberChoiceStaysWithThatMember() {
        let gate = PrivacyAnalyticsGate(defaults: defaults())
        XCTAssertTrue(gate.mayTrack(accountID: 7)) // no choice: server default, app keeps sending
        gate.recordServer(.init(enabled: false, changedAt: nil, source: .member), accountID: 7)
        XCTAssertFalse(gate.mayTrack(accountID: 7)); XCTAssertFalse(gate.mayFlush(accountID: 7))
        XCTAssertTrue(gate.mayTrack(accountID: 8)) // the next member does not inherit it
    }

    func testSignedOutChoiceGoesOutBeforeAnyWaitingEvent() {
        let gate = PrivacyAnalyticsGate(defaults: defaults())
        gate.recordSignedOut(true)
        XCTAssertTrue(gate.mayTrack(accountID: 7))
        XCTAssertFalse(gate.mayFlush(accountID: 7)) // queued, not sent, until /set confirmed
        gate.deviceChoiceSent(.init(enabled: true, changedAt: 1, source: .member), accountID: 7)
        XCTAssertTrue(gate.mayFlush(accountID: 7)); XCTAssertNil(gate.deviceChoice)
        gate.recordSignedOut(false)
        XCTAssertFalse(gate.mayTrack(accountID: 7))
    }

    func testClientRefusesAndDropsWhenOff() async {
        let memory = Memory()
        var on = true
        var posted = 0
        let client = AnalyticsEventClient(accountID: 7, store: memory, isCurrent: { true }, mayTrack: { on }, mayFlush: { on },
                                          post: { _ in posted += 1; return false })
        XCTAssertTrue(client.track("roam_start", pagePath: "/pages/roam/index"))
        await client.flush()
        XCTAssertEqual(memory.queue.count, 1)
        on = false
        XCTAssertFalse(client.track("roam_finish", pagePath: "/pages/roam/index"))
        XCTAssertTrue(client.dropQueued()); XCTAssertTrue(memory.queue.isEmpty)
        let before = posted
        await client.flush()
        XCTAssertEqual(posted, before)
    }
}
