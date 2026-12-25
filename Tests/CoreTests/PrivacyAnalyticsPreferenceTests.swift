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

    /// Any host that is not the production one is a fixture and offers every switch.
    private let fixture = URL(string: "https://fixture.invalid")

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

    /// QA-443: the server's real answer has the time as text. `/state` and `/set` answer the same way.
    func testDateTextForTheTimeIsStillAnAnswer() {
        let real = #"{"msg":"操作成功","code":200,"data":{"enabled":true,"changedAt":"2026-12-24T22:39:45.000+08:00","source":"MEMBER"}}"#
        XCTAssertEqual(PrivacyAnalyticsReply.classify(envelope: envelope(real), status: 200),
                       .state(.init(enabled: true, changedAt: nil, source: .member)))
        for odd in [#""""#, "-1", "{}", "true"] {
            let json = #"{"code":200,"data":{"enabled":false,"changedAt":"# + odd + #","source":"MEMBER"}}"#
            XCTAssertEqual(PrivacyAnalyticsReply.classify(envelope: envelope(json), status: 200),
                           .state(.init(enabled: false, changedAt: nil, source: .member)), odd)
        }
    }

    func testAFailedOffNeverBringsAnEarlierOnBack() {
        let gate = PrivacyAnalyticsGate(defaults: defaults())
        gate.recordServer(.init(enabled: true, changedAt: nil, source: .member), accountID: 7)
        gate.recordServer(.init(enabled: false, changedAt: nil, source: .member), accountID: 7) // off stops at once
        gate.setFailed(wanted: false, previous: true, accountID: 7)
        XCTAssertFalse(gate.mayTrack(accountID: 7, baseURL: fixture)); XCTAssertFalse(gate.mayFlush(accountID: 7, baseURL: fixture))
        gate.setFailed(wanted: true, previous: false, accountID: 7)
        XCTAssertFalse(gate.mayTrack(accountID: 7, baseURL: fixture))
        gate.setFailed(wanted: true, previous: nil, accountID: 7)
        XCTAssertNil(gate.memberChoice(7))
        gate.setFailed(wanted: true, previous: true, accountID: 7)
        XCTAssertTrue(gate.mayTrack(accountID: 7, baseURL: fixture))
    }

    func testErrorCodes() {
        XCTAssertEqual(PrivacyAnalyticsReply.classify(envelope: envelope(#"{"code":401,"errorCode":"ANALYTICS_LOGIN_REQUIRED"}"#), status: 200), .loginRequired)
        XCTAssertEqual(PrivacyAnalyticsReply.classify(envelope: envelope(#"{"code":400,"errorCode":"ANALYTICS_PREFERENCE_UNAVAILABLE"}"#), status: 200), .tryAgain)
        XCTAssertEqual(PrivacyAnalyticsReply.classify(envelope: envelope(#"{"code":400,"errorCode":"ANALYTICS_ENABLED_REQUIRED"}"#), status: 200), .tryAgain)
        XCTAssertEqual(PrivacyAnalyticsReply.classify(envelope: nil, status: 503), .tryAgain)
    }

    func testMemberChoiceStaysWithThatMember() {
        let gate = PrivacyAnalyticsGate(defaults: defaults())
        XCTAssertFalse(gate.mayTrack(accountID: 7, baseURL: fixture)); XCTAssertFalse(gate.mayFlush(accountID: 7, baseURL: fixture)) // no choice = off
        gate.recordServer(.init(enabled: true, changedAt: 1, source: .member), accountID: 7)
        XCTAssertTrue(gate.mayTrack(accountID: 7, baseURL: fixture)); XCTAssertTrue(gate.mayFlush(accountID: 7, baseURL: fixture))
        XCTAssertFalse(gate.mayTrack(accountID: 8, baseURL: fixture)) // the next member does not inherit it
        gate.recordServer(.init(enabled: false, changedAt: 2, source: .member), accountID: 7)
        XCTAssertFalse(gate.mayTrack(accountID: 7, baseURL: fixture)); XCTAssertFalse(gate.mayFlush(accountID: 7, baseURL: fixture))
        gate.recordServer(.init(enabled: true, changedAt: 3, source: .member), accountID: 7)
        gate.forgetMember(7)
        XCTAssertNil(gate.memberChoice(7)); XCTAssertFalse(gate.mayTrack(accountID: 7, baseURL: fixture))
    }

    /// The server answers `enabled: true, source: DEFAULT` for a member who never chose. That is not this person's choice.
    func testAServerDefaultNeverTurnsItOn() {
        let gate = PrivacyAnalyticsGate(defaults: defaults())
        gate.recordServer(.init(enabled: true, changedAt: nil, source: .default), accountID: 7)
        XCTAssertNil(gate.memberChoice(7)); XCTAssertFalse(gate.mayTrack(accountID: 7, baseURL: fixture)); XCTAssertFalse(gate.mayFlush(accountID: 7, baseURL: fixture))
        gate.recordServer(.init(enabled: true, changedAt: 1, source: .member), accountID: 7)
        gate.recordServer(.init(enabled: true, changedAt: nil, source: .default), accountID: 7)
        XCTAssertFalse(gate.mayTrack(accountID: 7, baseURL: fixture)) // the choice is gone on the server, so it is gone here
    }

    /// Turned on while signed out, signed in, then turned off before the first choice was sent: off stands.
    func testAChoiceAfterSignInReplacesAnUnsentOne() {
        let gate = PrivacyAnalyticsGate(defaults: defaults())
        gate.recordSignedOut(true)
        gate.forgetDevice()
        gate.recordServer(.init(enabled: false, changedAt: nil, source: .member), accountID: 7)
        XCTAssertFalse(gate.deviceUnsent); XCTAssertNil(gate.deviceChoice)
        XCTAssertFalse(gate.mayTrack(accountID: 7, baseURL: fixture)); XCTAssertFalse(gate.mayFlush(accountID: 7, baseURL: fixture))
    }

    /// chengyin #469 is on master (12-24): Release offers the switch, for members and for signed-out people, without the
    /// TEST host. Nothing is offered without an API host.
    func testTheSwitchIsOfferedInRelease() throws {
        let base = try XCTUnwrap(URL(string: ReviewedMarketLaunch.chinaProductionBaseURL))
        TestHostOnlyRouteAdmission.testHostActive = false
        defer { TestHostOnlyRouteAdmission.testHostActive = false }
        XCTAssertTrue(PlayerGapService.offersPrivacyAnalytics(baseURL: base))
        XCTAssertFalse(PlayerGapService.offersPrivacyAnalytics(baseURL: nil))
        XCTAssertTrue(TestHostOnlyRouteAdmission.signedInRawRoutes.isEmpty)
        XCTAssertTrue(Set(PlayerGapService.privacyAnalyticsPaths.map { "POST /" + $0 })
            .isSubset(of: Set(ReleaseReviewedRouteAdmission.signedInRawRoutes)))
    }

    /// Offered in Release, the switch is still off until the person's own "on": a server `DEFAULT` with `enabled: true`
    /// never turns it on there, and without an API host a stored "on" does not count.
    func testReleaseStaysOffUntilThePersonSaysYes() throws {
        let store = try XCTUnwrap(URL(string: ReviewedMarketLaunch.chinaProductionBaseURL))
        TestHostOnlyRouteAdmission.testHostActive = false
        defer { TestHostOnlyRouteAdmission.testHostActive = false }
        let gate = PrivacyAnalyticsGate(defaults: defaults())
        XCTAssertFalse(gate.mayTrack(accountID: 7, baseURL: store)); XCTAssertFalse(gate.mayFlush(accountID: 7, baseURL: store))
        gate.recordServer(.init(enabled: true, changedAt: nil, source: .default), accountID: 7)
        XCTAssertNil(gate.memberChoice(7))
        XCTAssertFalse(gate.mayTrack(accountID: 7, baseURL: store)); XCTAssertFalse(gate.mayFlush(accountID: 7, baseURL: store))
        gate.recordServer(.init(enabled: true, changedAt: 1, source: .member), accountID: 7)
        XCTAssertTrue(gate.mayTrack(accountID: 7, baseURL: store)); XCTAssertTrue(gate.mayFlush(accountID: 7, baseURL: store))
        XCTAssertFalse(gate.mayTrack(accountID: 7, baseURL: nil)); XCTAssertFalse(gate.mayFlush(accountID: 7, baseURL: nil))
        // A signed-out "on" is queued only, never sent, until /set is confirmed for the member.
        gate.recordSignedOut(true)
        XCTAssertFalse(gate.mayFlush(accountID: 7, baseURL: store))
    }

    func testSignedOutChoiceGoesOutBeforeAnyWaitingEvent() {
        let gate = PrivacyAnalyticsGate(defaults: defaults())
        gate.recordSignedOut(true)
        XCTAssertTrue(gate.mayTrack(accountID: 7, baseURL: fixture))
        XCTAssertFalse(gate.mayFlush(accountID: 7, baseURL: fixture)) // queued, not sent, until /set confirmed
        gate.deviceChoiceSent(.init(enabled: true, changedAt: 1, source: .member), accountID: 7)
        XCTAssertTrue(gate.mayFlush(accountID: 7, baseURL: fixture)); XCTAssertNil(gate.deviceChoice)
        gate.recordSignedOut(false)
        XCTAssertFalse(gate.mayTrack(accountID: 7, baseURL: fixture))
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
