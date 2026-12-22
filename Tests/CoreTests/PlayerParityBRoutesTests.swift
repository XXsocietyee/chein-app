import XCTest
@testable import QuestifyCore

/// Parity package P-B: one stub reply per new request; method, path, and body match the mini-program call.
@MainActor final class PlayerParityBRoutesTests: XCTestCase {
    private final class Stub: HTTPTransport, @unchecked Sendable {
        var requests: [URLRequest] = []
        var replies: [String: (String, Int)] = [:]
        func send(_ request: URLRequest) async throws -> (Data, Int) {
            requests.append(request)
            let path = request.url!.path
            guard let reply = replies.first(where: { path.hasSuffix($0.key) })?.value else { throw URLError(.notConnectedToInternet) }
            return (Data(reply.0.utf8), reply.1)
        }
        var last: URLRequest { requests.last! }
        var lastJSON: [String: Any] { (try? JSONSerialization.jsonObject(with: last.httpBody ?? Data())) as? [String: Any] ?? [:] }
        var lastForm: String { String(data: last.httpBody ?? Data(), encoding: .utf8) ?? "" }
    }
    private let base = URL(string: "https://example.test/native")!
    private func make(_ stub: Stub) -> PlayerGapService {
        PlayerGapService(baseURL: base, accountID: 7, token: { "synthetic-token" }, transport: stub)
    }
    private func ok(_ data: String, msg: String = "done") -> (String, Int) { (#"{"code":200,"msg":"\#(msg)","data":\#(data)}"#, 200) }
    private let hashA = String(repeating: "a", count: 64), hashB = String(repeating: "b", count: 64)

    func testEveryParityBPathIsGrantedAndMoneyIsNot() {
        for path in PlayerGapService.parityBPaths {
            XCTAssertTrue(ChinaReviewedRouteCapability.admitsChinaProductionCall("/" + path), path)
        }
        for money in ["/api/registration/pay", "/api/registration/payment-readiness", "/api/wallet/withdraw", "/api/club/settlement/withdraw"] {
            XCTAssertFalse(ChinaReviewedRouteCapability.admitsChinaProductionCall(money), money)
        }
    }

    func testSharedControlReadValidatesTheStaffView() async throws {
        let stub = Stub()
        stub.replies["api/game/session/shared/control"] = ok(#"{"revision":3,"run":{"authorityEpoch":2,"operationStatus":"RUNNING","authorityMode":"ONLINE"},"teams":[{}],"stations":[{},{}],"availableActions":["OFFLINE_ANCHOR"],"offlineAnchorAvailable":true}"#)
        let read = await make(stub).sharedControl(activityID: 5)
        XCTAssertEqual(stub.last.httpMethod, "GET")
        XCTAssertEqual(stub.last.url?.query, "activityId=5")
        guard case .ready(let data) = read else { return XCTFail("\(read)") }
        let summary = try XCTUnwrap(SharedRunControlSummary(data))
        XCTAssertEqual(summary.teamCount, 1); XCTAssertEqual(summary.stationCount, 2); XCTAssertTrue(summary.offlineAnchorAvailable)
        XCTAssertNil(summary.anchoredAt)
        // An epoch below 1 or a non-string action is invalid data, not a ready panel.
        stub.replies["api/game/session/shared/control"] = ok(#"{"revision":3,"run":{"authorityEpoch":0},"teams":[],"stations":[]}"#)
        let awaited1 = await make(stub).sharedControl(activityID: 5)
        XCTAssertEqual(awaited1, .invalid)
        stub.replies["api/game/session/shared/control"] = (#"{"code":403,"msg":"仅活动所属俱乐部主理人可执行","data":{"reasonCode":"GAME_FORBIDDEN"}}"#, 200)
        let awaited2 = await make(stub).sharedControl(activityID: 5)
        XCTAssertEqual(awaited2, .businessError(message: "仅活动所属俱乐部主理人可执行", reasonCode: "GAME_FORBIDDEN"))
        stub.replies["api/game/session/shared/control"] = ("", 502)
        let awaited3 = await make(stub).sharedControl(activityID: 5)
        XCTAssertEqual(awaited3, .networkError)
    }

    func testSharedExportRead() async throws {
        let stub = Stub()
        stub.replies["api/game/session/shared/export"] = ok(#"{"revision":3,"authorityEpoch":2,"activityId":5,"sessionId":41,"configHash":"\#(hashA)","highWaterHash":"\#(hashB)","manual":{"needsReview":true,"nextSequence":4}}"#)
        guard case .ready(let data) = await make(stub).sharedExport(activityID: 5) else { return XCTFail() }
        XCTAssertEqual(stub.last.url?.path, "/native/api/game/session/shared/export")
        let summary = try XCTUnwrap(SharedRunExportSummary(data))
        XCTAssertEqual(summary.sessionID, 41); XCTAssertTrue(summary.manualNeedsReview); XCTAssertEqual(summary.manualNextSequence, 4)
        stub.replies["api/game/session/shared/export"] = ok(#"{"revision":3,"authorityEpoch":2,"activityId":6,"sessionId":41,"configHash":"\#(hashA)","highWaterHash":"\#(hashB)"}"#)
        let awaited4 = await make(stub).sharedExport(activityID: 5)
        XCTAssertEqual(awaited4, .invalid)
    }

    func testAnchorOnlyAGameReasonRefuses() async {
        let stub = Stub()
        stub.replies["api/game/session/shared/export/anchor"] = ok(#"{"activityId":5,"sessionId":41,"authorityEpoch":2,"configHash":"\#(hashA)","highWaterHash":"\#(hashB)","anchor":{"epoch":2,"at":1700000000000,"configHash":"\#(hashA)","highWaterHash":"\#(hashB)"}}"#)
        let anchored = await make(stub).anchorSharedRun(activityID: 5)
        XCTAssertEqual(stub.last.httpMethod, "POST")
        XCTAssertEqual(stub.lastJSON["activityId"] as? Int, 5)
        if case .anchored = anchored {} else { XCTFail("\(anchored)") }
        stub.replies["api/game/session/shared/export/anchor"] = (#"{"code":500,"msg":"离线记录未开始","data":{"reasonCode":"GAME_STATE_CONFLICT"}}"#, 200)
        let awaited5 = await make(stub).anchorSharedRun(activityID: 5)
        XCTAssertEqual(awaited5, .refused(message: "离线记录未开始"))
        stub.replies["api/game/session/shared/export/anchor"] = (#"{"code":500,"msg":"x"}"#, 200)
        let awaited6 = await make(stub).anchorSharedRun(activityID: 5)
        XCTAssertEqual(awaited6, .unknown)
        stub.replies["api/game/session/shared/export/anchor"] = ok(#"{"activityId":5,"sessionId":41,"authorityEpoch":2,"anchor":{"epoch":1}}"#)
        let awaited7 = await make(stub).anchorSharedRun(activityID: 5)
        XCTAssertEqual(awaited7, .unknown)
    }

    func testLeadTicketResolveAndSeatTarget() {
        XCTAssertEqual(LeadMemberTicket.resolve("  dyn.code "), .code("dyn.code"))
        XCTAssertEqual(LeadMemberTicket.resolve(#"{"code":"abc","type":"topic"}"#), .code("abc"))
        XCTAssertEqual(LeadMemberTicket.resolve(#"{"code":"abc","type":"activity"}"#), .notTopic)
        XCTAssertEqual(LeadMemberTicket.resolve("{bad"), .malformed)
        XCTAssertEqual(LeadMemberTicket.resolve(""), .malformed)
        let seat = RegistrationSeatTarget(code: "v1.88.topic_seat_2.x.y.z", activityID: 5)
        XCTAssertEqual(seat?.registrationID, "88"); XCTAssertEqual(seat?.seatNo, 2); XCTAssertEqual(seat?.activityID, "5")
        XCTAssertNil(RegistrationSeatTarget(code: "v1.88.topic_seat_0.x.y.z", activityID: 5))
        XCTAssertNil(RegistrationSeatTarget(code: "v1.88.group_v2_1_2.x.y", activityID: 5))
    }

    func testScanGroupMemberTicketFormAndClassification() async throws {
        let stub = Stub()
        stub.replies["api/registration/scan_group_member_ticket"] = ok("null", msg: "核销成功")
        let plain = await make(stub).scanGroupMemberTicket(code: "dyn+1", activityID: 5)
        XCTAssertEqual(stub.last.httpMethod, "POST")
        XCTAssertEqual(stub.lastForm, "activityId=5&code=dyn%2B1")
        XCTAssertEqual(LeadTicketScanOutcome.classify(plain, seat: nil), .verified(message: "核销成功"))
        XCTAssertEqual(LeadTicketScanOutcome.classify(nil, seat: nil), .failed(message: nil))
        let seat = try XCTUnwrap(RegistrationSeatTarget(code: "v1.88.topic_seat_2.x.y.z", activityID: 5))
        let receipt = #"{"seatId":3,"registrationId":88,"activityId":5,"verifierMemberId":7,"seatNo":2,"replayed":false,"verifiedAt":"2026-11-13 10:00:00"}"#
        stub.replies["api/registration/scan_group_member_ticket"] = ok(receipt)
        let awaited8 = await make(stub).scanGroupMemberTicket(code: "v1.88.topic_seat_2.x.y.z", activityID: 5)
        XCTAssertEqual(LeadTicketScanOutcome.classify(awaited8, seat: seat), .verified(message: "done"))
        // A 200 for another seat, a business 500, or no reply leaves the seat UNKNOWN.
        stub.replies["api/registration/scan_group_member_ticket"] = ok(#"{"seatId":3,"registrationId":89,"activityId":5,"verifierMemberId":7,"seatNo":2,"replayed":false,"verifiedAt":"x"}"#)
        let awaited9 = await make(stub).scanGroupMemberTicket(code: "c", activityID: 5)
        XCTAssertEqual(LeadTicketScanOutcome.classify(awaited9, seat: seat), .unknown)
        stub.replies["api/registration/scan_group_member_ticket"] = (#"{"code":500,"msg":"err"}"#, 200)
        let awaited10 = await make(stub).scanGroupMemberTicket(code: "c", activityID: 5)
        XCTAssertEqual(LeadTicketScanOutcome.classify(awaited10, seat: seat), .unknown)
        XCTAssertEqual(LeadTicketScanOutcome.classify(nil, seat: seat), .unknown)
        // MP wave2 90eaaebb: code + stable errorCode decide; the msg wording does not.
        func reply(_ body: String) -> (envelope: PlayWireValue?, status: Int)? {
            (try? JSONDecoder().decode(PlayWireValue.self, from: Data(body.utf8))).map { ($0, 200) }
        }
        XCTAssertEqual(LeadTicketScanOutcome.classify(reply(#"{"code":500,"msg":"这张票已经核销过了","data":{"alreadyVerified":true}}"#), seat: seat), .failed(message: "这张票已经核销过了"))
        XCTAssertEqual(LeadTicketScanOutcome.classify(reply(#"{"code":500,"msg":"x","errorCode":"VERIFIED","data":{"alreadyVerified":true}}"#), seat: seat), .unknown)
        XCTAssertEqual(LeadTicketScanOutcome.classify(reply(#"{"code":200,"msg":"ok","errorCode":"NOT_REDEEMED","data":"# + receipt + "}"), seat: seat), .unknown)
        XCTAssertEqual(LeadTicketScanOutcome.classify(reply(#"{"code":200,"msg":"ok","errorCode":"SOMETHING_NEW","data":"# + receipt + "}"), seat: seat), .unknown)
        XCTAssertEqual(LeadTicketScanOutcome.classify(reply(#"{"code":200,"msg":"ok","errorCode":"VERIFIED","data":"# + receipt + "}"), seat: seat), .verified(message: "ok"))
        stub.replies["api/registration/scan_group_member_ticket"] = (#"{"code":409,"msg":"已在别处核销"}"#, 200)
        let awaited11 = await make(stub).scanGroupMemberTicket(code: "c", activityID: 5)
        XCTAssertEqual(LeadTicketScanOutcome.classify(awaited11, seat: seat), .review(message: "已在别处核销"))
        // The recovery read: form of the original seat; only a replayed receipt settles it.
        stub.replies["api/verify/seat/receipt"] = ok(receipt.replacingOccurrences(of: #""replayed":false"#, with: #""replayed":true"#))
        let recovered = await make(stub).seatReceipt(seat)
        XCTAssertEqual(stub.lastForm, "activityId=5&registrationId=88&seatNo=2")
        XCTAssertTrue(LeadTicketScanOutcome.recovered(recovered, seat: seat))
        stub.replies["api/verify/seat/receipt"] = ok(receipt)
        let awaited12 = await make(stub).seatReceipt(seat)
        XCTAssertFalse(LeadTicketScanOutcome.recovered(awaited12, seat: seat))
    }

    func testPendingSeatStoreHoldsUntilCleared() throws {
        let defaults = try XCTUnwrap(UserDefaults(suiteName: "parityB.seat.\(UUID().uuidString)"))
        let store = LeadTicketPendingStore(defaults: defaults)
        let seat = try XCTUnwrap(RegistrationSeatTarget(code: "v1.88.activity_seat_1.x.y.z", activityID: 5))
        let key = LeadTicketPendingStore.key(accountID: 7, target: seat)
        XCTAssertFalse(store.isHeld(key))
        XCTAssertTrue(store.hold(key, target: seat)); XCTAssertTrue(store.isHeld(key))
        store.clear(key); XCTAssertFalse(store.isHeld(key))
    }

    func testOrientAlternativeSaveAndReadback() async throws {
        let stub = Stub()
        stub.replies["api/orient/task/alternative"] = ok("null")
        let row = OrientAlternativeRow(type: .quiz, on: true, prompt: "Which door?", answer: "red")
        let reply = await make(stub).saveOrientAlternative(topicID: 12, taskID: 34, row: row)
        if case .ok = reply {} else { XCTFail("\(reply)") }
        XCTAssertEqual(stub.last.value(forHTTPHeaderField: "Content-Type"), "application/json")
        XCTAssertEqual(stub.lastJSON["alternativeTaskType"] as? String, "QUIZ")
        XCTAssertEqual(stub.lastJSON["answer"] as? String, "red")
        XCTAssertEqual(stub.lastJSON["taskId"] as? Int, 34)
        _ = await make(stub).saveOrientAlternative(topicID: 12, taskID: 34, row: .init(type: .photo, on: false, prompt: "", answer: "x"))
        XCTAssertNil(stub.lastJSON["answer"])
        stub.replies["api/topic/author-saved-detail"] = ok(#"{"topic":{"id":12},"chapters":[{"cmsTopicNodeList":[{"id":34}]}],"nodeAlternativeConfigsLoaded":true,"nodeAlternativeConfigs":{"34":[{"type":"QUIZ","enabled":true,"promptText":"Which door?","answerConfigured":true},{"type":"PHOTO","enabled":false,"promptText":null,"answerConfigured":true}]}}"#)
        let read = await make(stub).orientAlternatives(topicID: 12, taskID: 34)
        let back = try XCTUnwrap(read)
        XCTAssertEqual(stub.lastForm, "id=12")
        XCTAssertEqual(back[.quiz]?.answerConfigured, true)
        XCTAssertEqual(back[.photo]?.answerConfigured, false)
        XCTAssertTrue(OrientAlternativeRow.confirms(back, dirty: [row]))
        XCTAssertEqual(OrientAlternativeRow.issue([.init(type: .quiz, on: true, prompt: "q")]), .quizNeedsPromptAndAnswer)
        XCTAssertEqual(OrientAlternativeRow.issue([.init(type: .scan, on: true)]), .scanNotConfigured)
        stub.replies["api/topic/author-saved-detail"] = ok(#"{"topic":{"id":12},"chapters":[],"nodeAlternativeConfigsLoaded":false}"#)
        let unloaded = await make(stub).orientAlternatives(topicID: 12, taskID: 34)
        XCTAssertNil(unloaded)
        // G2-api-ops: a merchant-owned topic reads back under scope=MERCHANT (MP theme-runtime-structure.js:338).
        _ = await make(stub).orientAlternatives(topicID: 12, taskID: 34, merchantScope: true)
        XCTAssertEqual(stub.lastForm, "id=12&scope=MERCHANT")
    }

    func testCircleHostReadAndConfigure() async throws {
        let stub = Stub()
        stub.replies["api/project/home"] = ok(#"{"host":{"recruit":{}},"topic":{"circleThemeCode":"FITNESS","circleReviewedAt":"2026-11-01 09:00:00"}}"#)
        let topic = await make(stub).circleHostTopic(topicID: 12)
        XCTAssertEqual(stub.lastJSON["scope"] as? String, "")
        XCTAssertEqual(topic?.themeCode, "FITNESS"); XCTAssertEqual(topic?.reviewedOn, "2026-11-01")
        stub.replies["api/project/home"] = ok(#"{"join":{},"topic":{"circleThemeCode":"FITNESS"}}"#)
        let notHost = await make(stub).circleHostTopic(topicID: 12)
        XCTAssertNil(notHost)
        XCTAssertNil(CircleThemeCatalog.validate(themeCode: "fitness", codes: ["F1", "F3", "F5"]))
        XCTAssertEqual(CircleThemeCatalog.validate(themeCode: "FITNESS", codes: ["F1", "F2"]), .count)
        XCTAssertEqual(CircleThemeCatalog.validate(themeCode: "FITNESS", codes: ["F1", "F2", "F4"]), .missing([.rest, .expression]))
        XCTAssertEqual(CircleThemeCatalog.validate(themeCode: "FITNESS", codes: ["F1", "F3", "M2"]), .foreign)
        XCTAssertEqual(CircleThemeCatalog.validate(themeCode: "NOPE", codes: ["F1"]), .unknownTheme)
        stub.replies["api/circle-theme/instance/configure"] = ok("null")
        let reply = await make(stub).configureCircleInstance(topicID: 12, candidateCodes: ["F1", "F3", "F5"])
        if case .ok = reply {} else { XCTFail("\(reply)") }
        XCTAssertEqual(stub.lastJSON["candidateCodes"] as? [String], ["F1", "F3", "F5"])
        XCTAssertEqual(stub.lastJSON["topicId"] as? Int, 12)
    }

    /// r17-L04 self-check: deploy order cannot stall the queue. An app that ships before the server meets an older
    /// server that refuses a whole batch for a newer event name, or has no endpoint; neither may block other events.
    func testAnalyticsQueueToleratesOlderServerAndMissingEndpoint() async throws {
        final class Memory: AnalyticsQueueStoring {
            var queue: [AnalyticsQueuedEvent] = []
            func load(accountID: Int) -> [AnalyticsQueuedEvent]? { queue }
            func save(_ queue: [AnalyticsQueuedEvent], accountID: Int) -> Bool { self.queue = queue; return true }
        }
        XCTAssertEqual(AnalyticsBatchOutcome.classify(envelope: nil, status: 404, count: 1), .refused(unsupportedEvent: nil))
        XCTAssertEqual(AnalyticsBatchOutcome.classify(envelope: nil, status: 502, count: 1), .unknown)
        XCTAssertEqual(AnalyticsBatchOutcome.classify(envelope: nil, status: 429, count: 1), .unknown)
        XCTAssertEqual(AnalyticsBatchOutcome.unsupportedEvent("不支持的埋点事件：chapter_enter"), "chapter_enter")
        XCTAssertNil(AnalyticsBatchOutcome.unsupportedEvent("行为采集需要登录"))

        // 1. Older server: a whole-batch refusal that names a newer event drops that class; the rest goes again uncounted.
        let stub = Stub()
        let service = make(stub)
        let memory = Memory()
        final class Script { var replies: [String] = [] }
        let script = Script()
        script.replies = [#"{"code":500,"msg":"不支持的埋点事件：chapter_enter"}"#]
        let accepted = ok(#"{"accepted":1}"#)
        let client = AnalyticsEventClient(accountID: 7, store: memory, isCurrent: { true }, send: { batch in
            // The first batch meets the older server; the retry (one event left) is accepted.
            stub.replies["api/analytics/events/batch"] = script.replies.isEmpty ? accepted : (script.replies.removeFirst(), 200)
            return await service.sendAnalyticsBatch(batch)
        })
        XCTAssertTrue(client.track("content_view", pagePath: "/pages/topic/index", idempotencyKey: "a"))
        XCTAssertTrue(client.track("chapter_enter", bizType: "topic_chapter", bizID: 7, pagePath: "/pages/play/index", idempotencyKey: "b"))
        await client.flush()
        XCTAssertTrue(memory.queue.isEmpty, "chapter_enter dropped, content_view delivered on the retry")
        XCTAssertFalse(client.track("chapter_enter", pagePath: "/pages/play/index", idempotencyKey: "c"), "not queued again this process")
        let sent = try XCTUnwrap(stub.lastJSON["events"] as? [[String: Any]])
        XCTAssertNil(sent.first?["tries"], "the local retry count is never sent")

        // 2. Missing endpoint (HTTP 404): counted per event, dropped after maxRefusedTries flushes.
        let gone = Stub()
        gone.replies["api/analytics/events/batch"] = ("", 404)
        let goneService = make(gone)
        let goneMemory = Memory()
        let goneClient = AnalyticsEventClient(accountID: 7, store: goneMemory, isCurrent: { true }, send: { await goneService.sendAnalyticsBatch($0) })
        XCTAssertTrue(goneClient.track("content_view", pagePath: "/pages/topic/index", idempotencyKey: "a"))
        for _ in 0..<AnalyticsEventClient.maxRefusedTries { await goneClient.flush() }
        XCTAssertTrue(goneMemory.queue.isEmpty, "a refused event cannot sit in the queue forever")

        // 3. Offline / 5xx: not counted, kept.
        let down = Stub()
        down.replies["api/analytics/events/batch"] = ("", 502)
        let downService = make(down)
        let downMemory = Memory()
        let downClient = AnalyticsEventClient(accountID: 7, store: downMemory, isCurrent: { true }, send: { await downService.sendAnalyticsBatch($0) })
        XCTAssertTrue(downClient.track("content_view", pagePath: "/pages/topic/index", idempotencyKey: "a"))
        for _ in 0..<5 { await downClient.flush() }
        XCTAssertEqual(downMemory.queue.count, 1)
        XCTAssertNil(downMemory.queue.first?.tries)

        // 4. Events past the server's 14-day window leave a full queue so new events are accepted again.
        let old = AnalyticsQueuedEvent(eventName: "content_view", anonymousId: "", actorScope: "member:7", sessionId: "s", source: "ios_app",
            pagePath: "/", bizType: "", bizId: nil, cityCode: "", propertiesJson: "{}", idempotencyKey: "old", occurredAt: "2020-01-01T00:00:00.000Z")
        downMemory.queue = Array(repeating: old, count: AnalyticsEventClient.maxQueue)
        XCTAssertTrue(downClient.track("content_view", pagePath: "/pages/topic/index", idempotencyKey: "new"))
        XCTAssertEqual(downMemory.queue.map(\.idempotencyKey), ["new"])
    }

    /// r17 L04: a newer server names each bad event; those leave the queue with the good ones and nothing is sent twice.
    func testPerEventRejectionSettlesTheBatchAndCarriesTheSendTime() async throws {
        let stub = Stub()
        stub.replies["api/analytics/events/batch"] = ok(#"{"accepted":1,"rejected":[{"index":1,"idempotencyKey":"b","eventName":"roam_start","code":"TIME_WINDOW"}]}"#)
        let service = make(stub)
        func event(_ key: String) -> AnalyticsQueuedEvent {
            AnalyticsQueuedEvent(eventName: "roam_start", anonymousId: "", actorScope: "member:7", sessionId: "s", source: "ios_app",
                pagePath: "/", bizType: "", bizId: nil, cityCode: "", propertiesJson: "{}", idempotencyKey: key, occurredAt: "2026-12-22T00:00:00.000Z")
        }
        let outcome = await service.sendAnalyticsBatch([event("a"), event("b")], sentAt: Date(timeIntervalSince1970: 1_800_000_000))
        XCTAssertEqual(outcome, .settled)
        XCTAssertEqual(stub.lastJSON["clientNowAtSend"] as? Int, 1_800_000_000_000)
        let short = await service.sendAnalyticsBatch([event("a"), event("b"), event("c")])
        XCTAssertEqual(short, .refused(unsupportedEvent: nil))
    }

    /// r17 L04: in a refused batch only an event refused alone is counted, so one bad event never costs the good ones.
    func testOnlyAnEventRefusedAloneIsDropped() async {
        final class Memory: AnalyticsQueueStoring {
            var queue: [AnalyticsQueuedEvent] = []
            func load(accountID: Int) -> [AnalyticsQueuedEvent]? { queue }
            func save(_ queue: [AnalyticsQueuedEvent], accountID: Int) -> Bool { self.queue = queue; return true }
        }
        let memory = Memory()
        var delivered = Set<String>()
        let client = AnalyticsEventClient(accountID: 7, store: memory, isCurrent: { true }, send: { batch in
            guard !batch.contains(where: { $0.idempotencyKey == "bad" }) else { return .refused(unsupportedEvent: nil) }
            delivered.formUnion(batch.map(\.idempotencyKey)); return .settled
        })
        for key in ["bad", "g1", "g2", "g3", "g4", "g5"] { client.track("roam_start", pagePath: "/p", idempotencyKey: key) }
        for _ in 0..<12 { await client.flush() }
        XCTAssertEqual(delivered, ["g1", "g2", "g3", "g4", "g5"])
        XCTAssertTrue(memory.queue.isEmpty)
    }

    func testAnalyticsBatchQueueAndFlush() async throws {
        let stub = Stub()
        stub.replies["api/analytics/events/batch"] = ok(#"{"accepted":1}"#)
        let service = make(stub)
        final class Memory: AnalyticsQueueStoring {
            var queue: [AnalyticsQueuedEvent] = []
            func load(accountID: Int) -> [AnalyticsQueuedEvent]? { queue }
            func save(_ queue: [AnalyticsQueuedEvent], accountID: Int) -> Bool { self.queue = queue; return true }
        }
        let memory = Memory()
        let client = AnalyticsEventClient(accountID: 7, store: memory, isCurrent: { true }, post: { await service.postAnalyticsBatch($0) })
        XCTAssertFalse(client.track("not_allowed", pagePath: "/pages/play/index"))
        let source = FinishRouteAnalyticsSource(activityID: 5, topicID: 12, runID: nil)
        XCTAssertTrue(client.track("finish_route_recommendation_click", bizType: "activity", bizID: 9, pagePath: "/pages/play/index",
                                   properties: source.properties(mode: 1).merging(["phone": .string("13800138000")]) { $1 }, idempotencyKey: "k1"))
        XCTAssertFalse(client.track("finish_route_recommendation_click", pagePath: "/pages/play/index", idempotencyKey: "k1"))
        await client.flush()
        XCTAssertEqual(stub.last.url?.path, "/native/api/analytics/events/batch")
        let events = try XCTUnwrap(stub.lastJSON["events"] as? [[String: Any]])
        XCTAssertEqual(events.count, 1)
        XCTAssertEqual(events.first?["actorScope"] as? String, "member:7")
        XCTAssertEqual(events.first?["bizId"] as? Int, 9)
        let properties = try XCTUnwrap((events.first?["propertiesJson"] as? String).flatMap { try JSONSerialization.jsonObject(with: Data($0.utf8)) as? [String: Any] })
        XCTAssertNil(properties["phone"]); XCTAssertNil(properties["sourceRunId"])
        XCTAssertEqual(properties["placement"] as? String, "play_finish")
        XCTAssertTrue(memory.queue.isEmpty)
        // A short acknowledgement keeps the batch queued.
        stub.replies["api/analytics/events/batch"] = ok(#"{"accepted":0}"#)
        XCTAssertTrue(client.track("roam_start", pagePath: "/pages/roam/index"))
        await client.flush()
        XCTAssertEqual(memory.queue.count, 1)

        // Secrets/tokens are stripped from queued properties and generated idempotencyKeys use random UUIDs.
        XCTAssertTrue(client.track("content_view", pagePath: "/pages/topic/index", properties: [
            "secret": .string("s3cr3t"),
            "password": .string("hunter2"),
            "authorization": .string("Bearer abc"),
            "misc": .string("Bearer secret-value"),
            "safeFlag": .string("ok")
        ]))
        let queued = try XCTUnwrap(memory.queue.last)
        XCTAssertFalse(queued.propertiesJson.contains("s3cr3t"))
        XCTAssertFalse(queued.propertiesJson.contains("hunter2"))
        XCTAssertFalse(queued.propertiesJson.contains("Bearer"))
        XCTAssertTrue(queued.propertiesJson.contains("safeFlag"))
        XCTAssertEqual(queued.idempotencyKey.count, "content_view_".count + 32)
    }
}
