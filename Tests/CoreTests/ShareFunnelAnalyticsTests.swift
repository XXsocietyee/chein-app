import XCTest
@testable import QuestifyCore

final class ShareFunnelAnalyticsTests: XCTestCase {
    func testShareCreatedCarriesKindAndChannelOnlyAndNoAttribution() {
        let payload = ShareFunnelAnalytics.payload(.shareCreated(kind: "topic", publicID: 12, channel: "com.apple.UIKit.activity.Message"),
                                                   attribution: true)
        XCTAssertEqual(payload.eventName, "share_created")
        XCTAssertEqual(payload.bizType, "topic")
        XCTAssertEqual(payload.bizID, 12)
        XCTAssertEqual(payload.pagePath, "/share/topic")
        XCTAssertEqual(payload.properties, ["link_type": .string("topic"), "channel": .string("com.apple.uikit.activity.message")])
        XCTAssertNil(payload.entryChannel)
    }

    func testLinkOpenedForEventAndTeamSendsNoTokenOrCode() {
        for kind in ["event", "team"] {
            let payload = ShareFunnelAnalytics.payload(.linkOpened(kind: kind, publicID: nil, source: "universal_link"), attribution: false)
            XCTAssertEqual(payload.eventName, "link_opened")
            XCTAssertNil(payload.bizID)
            XCTAssertEqual(Set(payload.properties.keys), ["link_type", "open_source", "entry_channel"])
            XCTAssertNil(payload.entryChannel)
        }
        XCTAssertEqual(ShareFunnelAnalytics.payload(.linkOpened(kind: "event", publicID: nil, source: "url"), attribution: false).bizType, "activity")
    }

    func testAttributionAddsEntryChannelOnlyWhenOn() {
        let on = ShareFunnelAnalytics.payload(.detailVisible(page: "topic-detail", id: 9, entryChannel: "share_link"), attribution: true)
        XCTAssertEqual(on.eventName, "detail_visible")
        XCTAssertEqual(on.bizType, "topic")
        XCTAssertEqual(on.bizID, 9)
        XCTAssertEqual(on.entryChannel, "share_link")
        let off = ShareFunnelAnalytics.payload(.detailVisible(page: "topic-detail", id: 9, entryChannel: "share_link"), attribution: false)
        XCTAssertNil(off.entryChannel)
        XCTAssertEqual(off.properties["entry_channel"], .string("share_link"))
    }

    func testRunStartedPrefersActivityAndCarriesEntryChannel() {
        let payload = ShareFunnelAnalytics.payload(.runStarted(topicID: 3, activityID: 501, entryChannel: "share_link"), attribution: true)
        XCTAssertEqual(payload.eventName, "run_started")
        XCTAssertEqual(payload.bizType, "activity")
        XCTAssertEqual(payload.bizID, 501)
        XCTAssertEqual(payload.entryChannel, "share_link")
        let topicOnly = ShareFunnelAnalytics.payload(.runStarted(topicID: 3, activityID: nil, entryChannel: "in_app"), attribution: false)
        XCTAssertEqual(topicOnly.bizType, "topic")
        XCTAssertEqual(topicOnly.bizID, 3)
        XCTAssertNil(topicOnly.entryChannel)
    }

    @MainActor func testPayloadsSurviveTheClientSanitizer() {
        let steps: [ShareFunnelStep] = [
            .shareCreated(kind: "recap", publicID: 4, channel: "copy_link"),
            .linkOpened(kind: "stamp", publicID: 5, source: "url"),
            .detailVisible(page: "activity-detail", id: 6, entryChannel: "share_link"),
            .runStarted(topicID: 7, activityID: nil, entryChannel: "in_app"),
        ]
        for step in steps {
            let payload = ShareFunnelAnalytics.payload(step, attribution: true)
            XCTAssertEqual(AnalyticsEventClient.sanitize(payload.properties), payload.properties, "\(step)")
            XCTAssertTrue(AnalyticsEventClient.allowedEvents.contains(payload.eventName))
        }
    }

    func testChannelCodeMatchesTheB06Rule() {
        XCTAssertEqual(ShareFunnelAnalytics.code("com.tencent.xin.sharetimeline"), "com.tencent.xin.sharetimeline")
        XCTAssertEqual(ShareFunnelAnalytics.code("_Weird Name!"), "weird_name_")
        XCTAssertEqual(ShareFunnelAnalytics.code(""), "unknown")
        XCTAssertEqual(ShareFunnelAnalytics.code(String(repeating: "a", count: 60)).count, 40)
        let rule = try! NSRegularExpression(pattern: "^[a-z0-9][a-z0-9_.:-]{0,39}$")
        for raw in ["com.apple.UIKit.activity.CopyToPasteboard", "微信", "-x", "copy_link"] {
            let code = ShareFunnelAnalytics.code(raw)
            XCTAssertEqual(rule.numberOfMatches(in: code, range: NSRange(code.startIndex..., in: code)), 1, code)
        }
    }

    func testAttributionMatchesTheOpenedScopeOnceWithinTheWindow() {
        var attribution = ShareFunnelAttribution()
        let opened = Date(timeIntervalSince1970: 1_000_000)
        XCTAssertEqual(attribution.runStarted(topicID: 1, activityID: nil, at: opened), "in_app")
        attribution.noteOpened(topicID: 12, activityID: nil, at: opened)
        XCTAssertEqual(attribution.runStarted(topicID: 12, activityID: 99, at: opened.addingTimeInterval(60)), "share_link")
        XCTAssertNil(attribution.runStarted(topicID: 12, activityID: 99, at: opened.addingTimeInterval(120)))
        XCTAssertEqual(attribution.runStarted(topicID: 13, activityID: nil, at: opened.addingTimeInterval(60)), "in_app")
        XCTAssertEqual(attribution.runStarted(topicID: 12, activityID: nil, at: opened.addingTimeInterval(ShareFunnelAttribution.window + 1)), "in_app")
    }

    func testQueuedEventSendsEntryChannelOnlyWhenSet() {
        var event = AnalyticsQueuedEvent(eventName: "run_started", anonymousId: "", actorScope: "member:1", sessionId: "s", source: "ios_app",
                                         pagePath: "/pages/play/index", bizType: "topic", bizId: 3, cityCode: "", propertiesJson: "{}",
                                         idempotencyKey: "k", occurredAt: "2026-12-18T00:00:00.000Z")
        guard case .object(let plain) = event.wire else { return XCTFail() }
        XCTAssertNil(plain["entryChannel"])
        event.entryChannel = "share_link"
        guard case .object(let tagged) = event.wire else { return XCTFail() }
        XCTAssertEqual(tagged["entryChannel"], .string("share_link"))
        let stored = try! JSONDecoder().decode(AnalyticsQueuedEvent.self, from: JSONEncoder().encode(event))
        XCTAssertEqual(stored, event)
    }

    @MainActor func testTrackStoresEntryChannel() {
        final class Memory: AnalyticsQueueStoring {
            var queue: [AnalyticsQueuedEvent] = []
            func load(accountID: Int) -> [AnalyticsQueuedEvent]? { queue }
            func save(_ queue: [AnalyticsQueuedEvent], accountID: Int) -> Bool { self.queue = queue; return true }
        }
        let memory = Memory()
        let client = AnalyticsEventClient(accountID: 7, store: memory, isCurrent: { true }, post: { _ in false })
        XCTAssertTrue(client.track("link_opened", bizType: "topic", bizID: 3, pagePath: "/share/topic", entryChannel: "share_link"))
        XCTAssertEqual(memory.queue.first?.entryChannel, "share_link")
    }
}

final class ClubEventInviteResolverTests: XCTestCase {
    private func data(_ json: String) -> Data { Data(json.utf8) }

    func testRequestIsAnonymousGetOnTheTokenPath() throws {
        let base = URL(string: "https://test.example.com/")!
        let request = try XCTUnwrap(ClubEventInviteResolver.request(baseURL: base, token: "AbCdEfGhIjKlMnOpQrStUv"))
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/api/club/event/invite/AbCdEfGhIjKlMnOpQrStUv")
        XCTAssertNil(request.value(forHTTPHeaderField: "Authorization"))
        XCTAssertNil(ClubEventInviteResolver.request(baseURL: base, token: "short"))
        XCTAssertNil(ClubEventInviteResolver.request(baseURL: base, token: "AbCdEfGhIjKlMnOp/../x"))
    }

    func testDecodeKeepsOnlyThePositiveEventID() {
        let ok = #"{"code":200,"msg":"操作成功","data":{"token":"t","event":{"id":501,"title":"x"},"club":{"id":77}}}"#
        XCTAssertEqual(ClubEventInviteResolver.decode(data(ok), status: 200), .activity(501))
        XCTAssertEqual(ClubEventInviteResolver.decode(data(#"{"code":200,"data":{"event":{"id":0}}}"#), status: 200), .unavailable)
        XCTAssertEqual(ClubEventInviteResolver.decode(data(#"{"code":200,"data":{"event":{"id":true}}}"#), status: 200), .unavailable)
        XCTAssertEqual(ClubEventInviteResolver.decode(data(#"{"code":200,"data":{"event":{"id":1.5}}}"#), status: 200), .unavailable)
    }

    func testNotFoundOnlyForTheContractReasons() {
        XCTAssertEqual(ClubEventInviteResolver.decode(data(#"{"code":404,"data":{"reason":"LINK_NOT_FOUND"}}"#), status: 200), .notFound)
        XCTAssertEqual(ClubEventInviteResolver.decode(data(#"{"code":404,"data":{"reason":"EVENT_NOT_FOUND"}}"#), status: 404), .notFound)
        XCTAssertEqual(ClubEventInviteResolver.decode(data(#"{"code":404,"msg":"活动回复功能暂未开放"}"#), status: 404), .unavailable)
        XCTAssertEqual(ClubEventInviteResolver.decode(data("<html>"), status: 502), .unavailable)
    }

    func testFeatureFlagKeysAreKnown() {
        let json = #"{"code":200,"data":{"shareLinks":true,"clubRsvp":true,"recapStories":false,"platformMetrics":true}}"#
        let flags = try! LaunchFeatureFlags.decode(data(json))
        XCTAssertTrue(flags.isOn("shareLinks"))
        XCTAssertTrue(flags.isOn("clubRsvp"))
        XCTAssertFalse(flags.isOn("recapStories"))
        XCTAssertFalse(flags.isOn("passportSets"))
        XCTAssertTrue(flags.isOn("platformMetrics"))
    }
}
