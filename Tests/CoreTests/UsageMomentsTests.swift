import XCTest
@testable import QuestifyCore

/// The moments the native screens report: one event per real action, the agreed name and properties, nothing without
/// consent and nothing personal.
@MainActor final class UsageMomentsTests: XCTestCase {
    private final class Memory: AnalyticsQueueStoring {
        var queue: [AnalyticsQueuedEvent] = []
        func load(accountID: Int) -> [AnalyticsQueuedEvent]? { queue }
        func save(_ queue: [AnalyticsQueuedEvent], accountID: Int) -> Bool { self.queue = queue; return true }
    }
    private final class Rig {
        let memory = Memory()
        var consent = true
        let defaults: UserDefaults
        private let suite = "usage-moments-\(UUID().uuidString)"
        private(set) var client: AnalyticsEventClient!
        private(set) var recorder: UsageMomentRecorder!
        @MainActor init(accountID: Int = 7) {
            defaults = UserDefaults(suiteName: suite)!
            // Never acknowledged, so the queue shows exactly what would be sent.
            client = AnalyticsEventClient(accountID: accountID, store: memory, isCurrent: { true }, post: { _ in false })
            recorder = relaunched()
        }
        @MainActor func relaunched() -> UsageMomentRecorder {
            UsageMomentRecorder(consented: { [unowned self] in consent }, client: { [unowned self] in client }, defaults: defaults)
        }
        deinit { defaults.removePersistentDomain(forName: suite) }
    }

    /// Every moment, with the one line per event the server gets: name|bizType|bizId|properties.
    private let expected: [(UsageMoment, [String])] = [
        (.topicOpened(topicID: 12), ["content_view|topic|12|{}"]),
        (.searchSubmitted(resultCount: 3, categoryID: 4), [#"search_submit|search|-|{"categoryId":4,"resultCount":3}"#]),
        (.searchSubmitted(resultCount: nil, categoryID: nil), ["search_submit|search|-|{}"]),
        (.checkoutOpened(topicID: 12), ["checkout_open|topic|12|{}"]),
        (.paymentStarted(topicID: 12), [#"pay_start|topic|12|{"channel":"wxpay"}"#]),
        (.paymentCancelled(topicID: 12), [#"pay_cancel|topic|12|{"reason":"user_cancel"}"#]),
        (.paymentFailed(topicID: 12, reason: "sdk_fail"), [#"pay_fail|topic|12|{"reason":"sdk_fail"}"#]),
        (.signUpConfirmed(topicID: 12, registrationID: 701), ["solo_ticket_purchase|topic|12|{}"]),
        (.roamStarted, ["roam_start|roam|-|{}"]),
        (.roamPlaceReached(placeID: 31), ["roam_poi_found|roam|31|{}"]),
        (.roamFinished(sessionID: 88, shops: 1, places: 2), [#"roam_finish|roam|88|{"pois":2,"shops":1}"#]),
        (.routeStarted(.topic(12)), ["play_start|topic|12|{}"]),
        (.stopReached(.activity(9), stationID: 5), [#"play_arrive_success|activity|9|{"nodeId":5}"#]),
        (.routeFinished(.activity(9)), ["route_finish|activity|9|{}"]),
        (.topicShared(topicID: 12, channel: "album", done: true), [#"content_share|topic|12|{"channel":"album"}"#]),
        (.postShared(postID: 4021), ["content_share|square|4021|{}", "square_share_complete|square|4021|{}"])
    ]

    private func line(_ e: AnalyticsQueuedEvent) -> String {
        "\(e.eventName)|\(e.bizType)|\(e.bizId.map(String.init) ?? "-")|\(e.propertiesJson)"
    }

    func testEachMomentQueuesExactlyItsEvents() {
        for (moment, lines) in expected {
            let rig = Rig()
            rig.recorder.record(moment)
            XCTAssertEqual(rig.memory.queue.map(line), lines, "\(moment)")
            XCTAssertTrue(rig.memory.queue.allSatisfy { $0.actorScope == "member:7" && $0.anonymousId.isEmpty && $0.cityCode.isEmpty })
        }
    }

    func testNothingIsQueuedWithoutConsentOrAccount() {
        for (moment, _) in expected {
            let rig = Rig(); rig.consent = false
            rig.recorder.record(moment)
            XCTAssertTrue(rig.memory.queue.isEmpty, "\(moment)")
            UsageMomentRecorder(consented: { true }, client: { nil }).record(moment)
        }
        // Refusing later stops the next moment.
        let rig = Rig()
        rig.recorder.record(.roamStarted); rig.consent = false; rig.recorder.record(.checkoutOpened(topicID: 1))
        XCTAssertEqual(rig.memory.queue.map(\.eventName), ["roam_start"])
    }

    func testNamesTheServerLacksAreNeverSent() {
        let rig = Rig()
        rig.recorder.record(.appOpened)
        rig.recorder.record(.topicShared(topicID: 12, channel: "album", done: false))
        XCTAssertTrue(rig.memory.queue.isEmpty)
        XCTAssertTrue(UsageMoment.awaitingServer.isDisjoint(with: AnalyticsEventClient.allowedEvents))
        for (moment, _) in expected {
            XCTAssertTrue(moment.events.allSatisfy { AnalyticsEventClient.allowedEvents.contains($0.name) }, "\(moment)")
        }
    }

    /// G7: the city games' moments, built but never sent until the server lists their names.
    func testCityGameMomentsAreBuiltButWaitForTheServer() {
        let cases: [(UsageMoment, String)] = [
            (.cityGameStarted(.monopoly, resumed: false), #"city_game_start|city_game|-|{"game":"monopoly","resumed":false}"#),
            (.cityGameStarted(.orienteering, resumed: true), #"city_game_start|city_game|-|{"game":"orienteering","resumed":true}"#),
            (.cityGameFinished(.mist), #"city_game_finish|city_game|-|{"game":"mist"}"#),
            (.cityGameFailed(.mist, reason: .load), #"city_game_fail|city_game|-|{"game":"mist","reason":"load"}"#),
            (.cityGameFailed(.monopoly, reason: .crash), #"city_game_fail|city_game|-|{"game":"monopoly","reason":"crash"}"#)
        ]
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        for (moment, expected) in cases {
            let events: [UsageEvent] = moment.events
            XCTAssertEqual(events.count, 1, "\(moment)")
            guard let event = events.first else { continue }
            let data: Data? = try? encoder.encode(PlayWireValue.object(event.properties))
            let json: String = data.flatMap { String(data: $0, encoding: .utf8) } ?? ""
            XCTAssertEqual("\(event.name)|\(event.bizType)|\(event.bizID.map(String.init) ?? "-")|\(json)", expected)
            XCTAssertNil(event.once)
            XCTAssertTrue(UsageMoment.awaitingServer.contains(event.name), event.name)
            XCTAssertFalse(AnalyticsEventClient.allowedEvents.contains(event.name), event.name)
            XCTAssertEqual(AnalyticsEventClient.sanitize(event.properties), event.properties)
            // Nothing reaches the queue while the server lacks the name, also with consent and an account.
            let rig = Rig()
            rig.recorder.record(moment)
            XCTAssertTrue(rig.memory.queue.isEmpty, "\(moment)")
        }
    }

    func testSanitizerKeepsEveryPropertyBecauseNoneIsSensitive() {
        for (moment, _) in expected {
            for event in moment.events { XCTAssertEqual(AnalyticsEventClient.sanitize(event.properties), event.properties) }
        }
    }

    func testAnOrderOrWalkReadBackAgainIsNotCountedTwiceEvenAfterARelaunch() {
        let rig = Rig()
        let moments: [UsageMoment] = [.signUpConfirmed(topicID: 12, registrationID: 701), .roamFinished(sessionID: 88, shops: 0, places: 0)]
        moments.forEach { rig.recorder.record($0) }
        rig.memory.queue = [] // delivered
        moments.forEach { rig.recorder.record($0) }
        let relaunched = rig.relaunched()
        moments.forEach { relaunched.record($0) }
        XCTAssertTrue(rig.memory.queue.isEmpty)
        rig.recorder.record(.signUpConfirmed(topicID: 12, registrationID: 702))
        XCTAssertEqual(rig.memory.queue.map(\.idempotencyKey), ["ios_solo_ticket_purchase_702"])
    }

    // MARK: play tracker

    private let play = UsageMoment.Play.topic(12)

    func testPlayReportsStartStopsAndFinishOnceFromServerReads() {
        var tracker = PlayUsageTracker()
        XCTAssertEqual(tracker.observe(play: play, landed: [], completed: false), [])
        tracker.acting(on: 1)
        XCTAssertEqual(tracker.observe(play: play, landed: [1], completed: false), [.routeStarted(play), .stopReached(play, stationID: 1)])
        // Reload, back, return from the background: the same read again.
        XCTAssertEqual(tracker.observe(play: play, landed: [1], completed: false), [])
        // Arrived, then answered: the same stop is not reached twice.
        tracker.acting(on: 1)
        XCTAssertEqual(tracker.observe(play: play, landed: [1], completed: false), [])
        tracker.acting(on: 2)
        XCTAssertEqual(tracker.observe(play: play, landed: [1, 2], completed: true), [.stopReached(play, stationID: 2), .routeFinished(play)])
        XCTAssertEqual(tracker.observe(play: play, landed: [1, 2], completed: true), [])
    }

    func testAnUnsettledCommandCountsWhenALaterReadConfirmsItAndARefusedOneNever() {
        var tracker = PlayUsageTracker()
        _ = tracker.observe(play: play, landed: [], completed: false)
        tracker.acting(on: 1)
        XCTAssertEqual(tracker.observe(play: play, landed: [], completed: false), [])
        XCTAssertEqual(tracker.observe(play: play, landed: [1], completed: false), [.routeStarted(play), .stopReached(play, stationID: 1)])
        tracker.acting(on: 2); tracker.refused(2)
        XCTAssertEqual(tracker.observe(play: play, landed: [1, 2], completed: false), [])
    }

    func testResumingAFinishedPlayOrATeammatesStopReportsNothing() {
        var resumed = PlayUsageTracker()
        XCTAssertEqual(resumed.observe(play: play, landed: [1, 2], completed: true), [])
        var watching = PlayUsageTracker()
        _ = watching.observe(play: play, landed: [], completed: false)
        XCTAssertEqual(watching.observe(play: play, landed: [1], completed: true), [])
    }

    func testAReplayOfTheSameThemeStartsAgain() {
        var tracker = PlayUsageTracker()
        _ = tracker.observe(play: play, landed: [], completed: false)
        tracker.acting(on: 1); _ = tracker.observe(play: play, landed: [1], completed: true)
        XCTAssertEqual(tracker.observe(play: play, landed: [], completed: false), [])
        tracker.acting(on: 1)
        XCTAssertEqual(tracker.observe(play: play, landed: [1], completed: true),
                       [.routeStarted(play), .stopReached(play, stationID: 1), .routeFinished(play)])
    }

    // MARK: client

    func testRegistrationOutcomesTheServerWouldRefuseAreNotQueued() {
        let rig = Rig()
        XCTAssertFalse(rig.client.track("payment_success", bizType: "activity", pagePath: "/p", properties: ["registrationId": .integer(5)]))
        XCTAssertFalse(rig.client.track("signup_submit", bizType: "activity", bizID: 9, pagePath: "/p"))
        XCTAssertTrue(rig.client.track("signup_submit", bizType: "activity", bizID: 9, pagePath: "/p", properties: ["registrationId": .integer(5)]))
    }

    func testOneRefusedEventDoesNotBlockTheOthers() async {
        let memory = Memory()
        // Like the server: one bad event refuses its whole batch.
        let client = AnalyticsEventClient(accountID: 7, store: memory, isCurrent: { true }, post: { batch in
            !batch.contains { $0.idempotencyKey == "bad" }
        })
        client.track("content_view", bizType: "topic", bizID: 1, pagePath: "/p", idempotencyKey: "bad")
        for id in 2...6 { client.track("content_view", bizType: "topic", bizID: id, pagePath: "/p") }
        for _ in 0..<8 { await client.flush() }
        XCTAssertEqual(memory.queue.map(\.idempotencyKey), ["bad"])
    }

    func testAnEventTooOldForTheServerLeavesTheQueue() async {
        let memory = Memory()
        var date = Date(timeIntervalSince1970: 1_800_000_000)
        var posted: [String] = []
        var online = false
        let client = AnalyticsEventClient(accountID: 7, store: memory, isCurrent: { true }, now: { date }, post: { batch -> Bool in
            guard online else { return false }
            posted += batch.map(\.idempotencyKey); return true
        })
        client.track("roam_start", pagePath: "/p", idempotencyKey: "old")
        await client.flush()
        date += 14 * 24 * 60 * 60; online = true
        client.track("roam_start", pagePath: "/p", idempotencyKey: "new")
        await client.flush()
        await client.flush()
        XCTAssertEqual(posted, ["new"])
        XCTAssertTrue(memory.queue.isEmpty)
    }
}
