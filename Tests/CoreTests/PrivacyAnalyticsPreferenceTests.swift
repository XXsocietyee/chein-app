import XCTest
@testable import QuestifyCore

/// 使用数据: answer parsing, the one gate in front of usage events (off until the person turns it on), and the signed-out
/// choice that must go out before any waiting event.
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
        XCTAssertFalse(gate.mayTrack(accountID: 7)); XCTAssertFalse(gate.mayFlush(accountID: 7)) // no choice = off
        gate.recordServer(.init(enabled: true, changedAt: 1, source: .member), accountID: 7)
        XCTAssertTrue(gate.mayTrack(accountID: 7)); XCTAssertTrue(gate.mayFlush(accountID: 7))
        XCTAssertFalse(gate.mayTrack(accountID: 8)) // the next member does not inherit it
        gate.recordServer(.init(enabled: false, changedAt: 2, source: .member), accountID: 7)
        XCTAssertFalse(gate.mayTrack(accountID: 7)); XCTAssertFalse(gate.mayFlush(accountID: 7))
        gate.recordServer(.init(enabled: true, changedAt: 3, source: .member), accountID: 7)
        gate.forgetMember(7)
        XCTAssertNil(gate.memberChoice(7)); XCTAssertFalse(gate.mayTrack(accountID: 7))
    }

    /// The server answers `enabled: true, source: DEFAULT` for a member who never chose. That is not this person's choice.
    func testAServerDefaultNeverTurnsItOn() {
        let gate = PrivacyAnalyticsGate(defaults: defaults())
        gate.recordServer(.init(enabled: true, changedAt: nil, source: .default), accountID: 7)
        XCTAssertNil(gate.memberChoice(7)); XCTAssertFalse(gate.mayTrack(accountID: 7)); XCTAssertFalse(gate.mayFlush(accountID: 7))
        gate.recordServer(.init(enabled: true, changedAt: 1, source: .member), accountID: 7)
        gate.recordServer(.init(enabled: true, changedAt: nil, source: .default), accountID: 7)
        XCTAssertFalse(gate.mayTrack(accountID: 7)) // the choice is gone on the server, so it is gone here
    }

    /// Turned on while signed out, signed in, then turned off before the first choice was sent: off stands.
    func testAChoiceAfterSignInReplacesAnUnsentOne() {
        let gate = PrivacyAnalyticsGate(defaults: defaults())
        gate.recordSignedOut(true)
        gate.forgetDevice()
        gate.recordServer(.init(enabled: false, changedAt: nil, source: .member), accountID: 7)
        XCTAssertFalse(gate.deviceUnsent); XCTAssertNil(gate.deviceChoice)
        XCTAssertFalse(gate.mayTrack(accountID: 7)); XCTAssertFalse(gate.mayFlush(accountID: 7))
    }

    /// Release has no server for the switch yet: not offered, so it is hidden for members and for signed-out people.
    func testTheSwitchIsOfferedOnTheTestHostOnly() throws {
        let base = try XCTUnwrap(URL(string: ReviewedMarketLaunch.chinaProductionBaseURL))
        TestHostOnlyRouteAdmission.testHostActive = false
        defer { TestHostOnlyRouteAdmission.testHostActive = false }
        XCTAssertFalse(PlayerGapService.offersPrivacyAnalytics(baseURL: base))
        TestHostOnlyRouteAdmission.testHostActive = true
        XCTAssertTrue(PlayerGapService.offersPrivacyAnalytics(baseURL: base))
        XCTAssertEqual(Set(TestHostOnlyRouteAdmission.signedInRawRoutes),
                       Set(PlayerGapService.privacyAnalyticsPaths.map { "POST /" + $0 }))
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
