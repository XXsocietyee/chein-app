import XCTest
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
@testable import QuestifyCore

/// Acceptance r2, F-05 (flow 03): station 1 (typed answer) refused its submit on the device with no message,
/// and only one station could be tried. The refusal is now a named, visible reason; the server's done flag
/// decides a stop's state; and the station list keeps every visible stop.
@available(macOS 14.0, *)
@MainActor final class AcceptanceR2PlayAnswerTests: XCTestCase {
    // MARK: Fixtures (synthetic; activity 41, topic 71)

    private func node(_ id: Int, _ extra: String = "") -> String {
        #"{"nodeId":\#(id),"name":"Synthetic stop \#(id)","done":false,"arrived":true,"validationMethod":1,"question":"Synthetic question"\#(extra)}"#
    }
    private func nodes(_ rows: [String], doneCount: Int = 0, routeState: String? = nil) -> String {
        let route = routeState.map { #","routeState":"# + $0 } ?? ""
        return #"{"topicId":71,"topicName":"Synthetic journey","mode":1,"registered":true,"playable":true,"total":\#(rows.count),"doneCount":\#(doneCount),"nodes":[\#(rows.joined(separator: ","))]\#(route)}"#
    }
    private func snapshot(_ json: String) throws -> PlaySnapshot {
        try PlaySnapshot(scope: .activity(41), result: JSONDecoder().decode(PlayNodesResult.self, from: Data(json.utf8)))
    }
    private func coordinator(_ json: String) async throws -> (PlayExperienceCoordinator, PlayRecoveryRecordingTransport) {
        let owner = try PlayExperienceSession(accountID: 9001, epoch: 1, namespace: "synthetic-cn", token: "synthetic-token")
        let wire = PlayRecoveryRecordingTransport()
        wire.responses["/fixture/api/play/nodes"] = .reply(PlayExperienceSyntheticFixtures.envelope(json), 200)
        let service = PlayExperienceService(configuration: try APIConfiguration(baseURL: XCTUnwrap(URL(string: "https://example.com/fixture/"))),
                                            transport: wire, enabled: [.reads, .classicCompletion, .runPersistence, .hints, .advanced])
        let model = PlayExperienceCoordinator(scope: .activity(41), service: service, recovery: PlayMemoryCompletionRecovery(),
                                              pausedStorage: PlayMemoryPausedStorage(), currentSession: { owner })
        await model.load()
        return (model, wire)
    }
    private func posts(_ wire: PlayRecoveryRecordingTransport) -> Int { wire.requests.filter { $0.httpMethod == "POST" }.count }

    // MARK: Server done flag

    func testServerDoneFlagMakesStopCompletedInEveryPresentation() throws {
        let forms = [
            nodes([node(701).replacingOccurrences(of: #""done":false"#, with: #""done":true"#), node(702)], doneCount: 1),
            nodes([node(701, #","routeNodeState":"COMPLETED""#), node(702)], doneCount: 1),
            nodes([node(701), node(702)], doneCount: 1, routeState: #"{"routeMode":"LINEAR","nodeStates":{"701":"COMPLETED"}}"#),
        ]
        for json in forms {
            let read = try snapshot(json)
            let done = try XCTUnwrap(read.visibleNodes.first { $0.id == 701 })
            XCTAssertTrue(read.isDone(done), json)
            XCTAssertEqual(PlayTaskStatusPresentation(node: done, snapshot: read), .completed, json)
            XCTAssertEqual(PlayReviewRefusal.station(nodeID: 701, in: read, mode: .cityOrientation, advancedReady: true), .completed, json)
            XCTAssertEqual(PlayStationListPresentation.rows(read).first { $0.id == 701 }?.state, .completed, json)
            // The next stop stays open once the earlier one is done.
            XCTAssertNil(PlayReviewRefusal.station(nodeID: 702, in: read, mode: .cityOrientation, advancedReady: false), json)
            XCTAssertEqual(PlayStationListPresentation.rows(read).first { $0.id == 702 }?.state, .current, json)
        }
    }

    func testDoneStopIsRefusedWithCompletedReasonAndSendsNothing() async throws {
        let (model, wire) = try await coordinator(nodes([node(701).replacingOccurrences(of: #""done":false"#, with: #""done":true"#), node(702)], doneCount: 1))
        XCTAssertEqual(model.reviewRefusal(nodeID: 701), .completed)
        XCTAssertThrowsError(try model.review(nodeID: 701, evidence: .answer("1921")))
        XCTAssertEqual(model.reviewRefusal(nodeID: 701, evidence: .answer("1921")), .completed)
        XCTAssertEqual(model.phase, .ready)
        XCTAssertEqual(posts(wire), 0)
    }

    // MARK: Review refusal -> visible reason

    func testAdvancedPrerequisiteRefusalIsNamedNotSilent() async throws {
        // Station 1 on TEST: a typed answer whose node carries an advanced (qa) section.
        let (model, wire) = try await coordinator(nodes([node(701, #","advancedConfigJson":{"qa":{"enabled":true}}"#)]))
        XCTAssertEqual(model.reviewRefusal(nodeID: 701), .advancedRequired)
        do { _ = try model.review(nodeID: 701, evidence: .answer("1921")); XCTFail("review must refuse") }
        catch {
            let reason = model.reviewRefusal(nodeID: 701, evidence: .answer("1921")) ?? PlayReviewRefusal(error: error)
            XCTAssertEqual(reason, .advancedRequired)
            XCTAssertEqual(reason.messageKey, "playReview.refusal.advancedRequired")
        }
        XCTAssertEqual(posts(wire), 0)
    }

    // MARK: QA-449, which stop has a special game

    private func arriveStop(_ extra: String) -> String {
        #"{"nodeId":701,"name":"Synthetic stop","done":false,"arrived":false,"validationMethod":0\#(extra)}"#
    }

    func testOnlyAnEnabledGameSectionComesBeforeTheBasicTask() throws {
        func first(_ extra: String) throws -> Bool {
            try XCTUnwrap(snapshot(nodes([arriveStop(extra)])).visibleNodes.first).hasAdvancedPrerequisite
        }
        // As the server sends it: every section, most of them off, plus plain settings.
        let settings = #""schemaVersion":1,"present":"INLINE","mistakeCooldownSec":5,"corridorBeats":[],"coinFlip":{"enabled":false},"qa":{"enabled":false}"#
        XCTAssertFalse(try first(#","advancedConfigJson":{\#(settings)}"#))
        XCTAssertFalse(try first(#","advancedConfigJson":{\#(settings),"check":{"enabled":true,"tier":"easy"}}"#), "a check of the journey")
        XCTAssertFalse(try first(#","advancedConfigJson":{\#(settings),"hintChallenge":{"enabled":true}}"#))
        XCTAssertFalse(try first(#","advancedConfigJson":" ""#))
        XCTAssertFalse(try first(#","advancedConfigJson":null"#))
        // The server names a check with its own results by sending the state.
        XCTAssertTrue(try first(#","advancedConfigJson":{"check":{"enabled":true}},"advancedGameState":"NOT_STARTED""#))
        XCTAssertTrue(try first(#","advancedConfigJson":{\#(settings),"estimate":{"enabled":true}}"#))
        XCTAssertTrue(try first(#","advancedConfigJson":{"laterGame":{"enabled":true}}"#))
        XCTAssertTrue(try first(#","advancedConfigJson":"{broken""#), "unreadable settings never open the basic task")
    }

    func testCheckOnlyStopSendsTheArrival() async throws {
        let (model, wire) = try await coordinator(nodes([node(702).replacingOccurrences(of: #""done":false"#, with: #""done":true"#),
            arriveStop(#","advancedConfigJson":{"schemaVersion":1,"check":{"enabled":true}}"#)], doneCount: 1))
        wire.responses["/fixture/api/play/arrive"] = .reply(PlayExperienceSyntheticFixtures.envelope(#"{"nodeId":701,"firstTime":true,"done":2,"total":2}"#), 200)
        let arrival = PlayArrivalService(runtime: model, location: nil)
        XCTAssertEqual(arrival.offer(for: 701), .stationTap)
        await arrival.arrive(nodeID: 701, context: model.interactionContext)
        XCTAssertEqual(wire.requests.filter { $0.url?.path.hasSuffix("/api/play/arrive") == true }.count, 1)
    }

    func testArrivalBeforeTheSpecialGameSaysWhatComesFirst() async throws {
        let (model, wire) = try await coordinator(nodes([arriveStop(#","advancedConfigJson":{"qa":{"enabled":true}}"#)]))
        // No location provider: the reason comes before any location is asked for.
        let arrival = PlayArrivalService(runtime: model, location: nil)
        await arrival.arrive(nodeID: 701, context: model.interactionContext)
        guard case .rejected(let reason) = arrival.phase else { return XCTFail("the arrival must name its reason") }
        XCTAssertEqual(reason.message, "请先完成这一站的任务，再记录到达。")
        XCTAssertEqual(posts(wire), 0)
    }

    func testAdvancedReadyStopOpensTheConfirmation() async throws {
        let (model, _) = try await coordinator(nodes([node(701, #","advancedConfigJson":{"qa":{"enabled":true}}"#)]))
        let ready = try PlayAdvancedState(PlayExperienceSyntheticFixtures.wire(
            #"{"sessionId":601,"activityId":41,"topicId":71,"nodeId":701,"version":2,"status":"RUNNING","readyForBase":true,"config":{}}"#))
        try model.acceptAdvanced(ready, context: model.interactionContext)
        XCTAssertNil(model.reviewRefusal(nodeID: 701, evidence: .answer("1921")))
        XCTAssertNoThrow(try model.review(nodeID: 701, evidence: .answer("1921")))
        XCTAssertEqual(model.phase, .reviewing)
    }

    func testValidNotDoneStopOpensConfirmationAndSubmits() async throws {
        let (model, wire) = try await coordinator(nodes([node(701), node(702)]))
        wire.responses["/fixture/api/play/answer"] = .reply(PlayExperienceSyntheticFixtures.envelope(#"{"nodeId":701,"firstTime":true,"done":1,"total":2}"#), 200)
        XCTAssertNil(model.reviewRefusal(nodeID: 701))
        XCTAssertNil(model.reviewRefusal(nodeID: 701, evidence: .answer("1921")))
        let review = try model.review(nodeID: 701, evidence: .answer("1921"))
        XCTAssertEqual(model.phase, .reviewing)
        await model.submit(review)
        XCTAssertEqual(wire.requests.filter { $0.httpMethod == "POST" && $0.url?.path == "/fixture/api/play/answer" }.count, 1)
    }

    // MARK: QA-091, the answer that starts the run

    private static let position = #","longitude":113.259055,"latitude":23.131789"#
    private func answered(_ json: String, node id: Int = 701, fix: PlayAnswerFix?) async throws -> (body: String, asked: Int) {
        let (model, wire) = try await coordinator(json)
        wire.responses["/fixture/api/play/answer"] = .reply(PlayExperienceSyntheticFixtures.envelope(#"{"nodeId":\#(id),"firstTime":true,"done":1,"total":2}"#), 200)
        var asked = 0
        model.answerFix = { asked += 1; return fix }
        await model.submit(try model.review(nodeID: id, evidence: .answer("1921")))
        let sent = wire.requests.filter { $0.httpMethod == "POST" && $0.url?.path == "/fixture/api/play/answer" }
        XCTAssertEqual(sent.count, 1)
        return (String(decoding: try XCTUnwrap(sent.first?.httpBody), as: UTF8.self), asked)
    }

    func testAnswerThatStartsTheRunCarriesTheFixWhicheverScreenReviewedIt() async throws {
        let fix = try XCTUnwrap(PlayAnswerFix(longitude: 113.259, latitude: 23.1317, accuracyMeters: 12))
        let sent = try await answered(nodes([node(701, Self.position), node(702, Self.position)]), fix: fix)
        XCTAssertEqual(sent.asked, 1)
        XCTAssertTrue(sent.body.contains("name=\"answer\"\r\n\r\n1921\r\n"))
        XCTAssertTrue(sent.body.contains("name=\"longitude\"\r\n\r\n113.259\r\n"))
        XCTAssertTrue(sent.body.contains("name=\"latitude\"\r\n\r\n23.1317\r\n"))
        XCTAssertTrue(sent.body.contains("name=\"accuracy\"\r\n\r\n12.0\r\n"))
    }

    func testAnswerWithoutAFixIsStillSentOnceWithoutALocation() async throws {
        let sent = try await answered(nodes([node(701, Self.position), node(702)]), fix: nil)
        XCTAssertEqual(sent.asked, 1)
        XCTAssertFalse(sent.body.contains("longitude")); XCTAssertFalse(sent.body.contains("accuracy"))
    }

    func testLocationIsNotReadOnceTheRunStartedOrForAStopWithoutAPosition() async throws {
        let fix = try XCTUnwrap(PlayAnswerFix(longitude: 113.259, latitude: 23.1317, accuracyMeters: 12))
        let done = node(701, Self.position).replacingOccurrences(of: #""done":false"#, with: #""done":true"#)
        for (json, id) in [(nodes([done, node(702, Self.position)], doneCount: 1), 702), (nodes([node(701), node(702)]), 701)] {
            let sent = try await answered(json, node: id, fix: fix)
            XCTAssertEqual(sent.asked, 0, json)
            XCTAssertFalse(sent.body.contains("longitude"), json)
        }
    }

    func testEvidenceLevelRefusalsAreNamed() async throws {
        let (model, _) = try await coordinator(nodes([node(701), node(702, #","options":{"A":"North","B":"South"}"#).replacingOccurrences(of: #""validationMethod":1"#, with: #""validationMethod":3"#),
                                                       node(703, #","arrived":false,"needGps":true"#).replacingOccurrences(of: #""arrived":true,"#, with: "")]))
        XCTAssertEqual(model.reviewRefusal(nodeID: 701, evidence: .answer("   ")), .emptyAnswer)
        XCTAssertEqual(model.reviewRefusal(nodeID: 702, evidence: .answer("C")), .invalidChoice)
        XCTAssertNil(model.reviewRefusal(nodeID: 702, evidence: .answer("A")))
        XCTAssertEqual(model.reviewRefusal(nodeID: 703, evidence: .answer("1921")), .arrivalRequired)
        XCTAssertEqual(model.reviewRefusal(nodeID: 999), .notVisible)
        for (id, text) in [(701, "   "), (702, "C"), (703, "1921")] {
            XCTAssertThrowsError(try model.review(nodeID: id, evidence: .answer(text)))
        }
    }

    func testThrownErrorsMapToVisibleReasons() {
        XCTAssertEqual(PlayReviewRefusal(error: PlayExperienceError.staleSession), .sessionChanged)
        XCTAssertEqual(PlayReviewRefusal(error: PlayExperienceError.unauthorized), .sessionChanged)
        XCTAssertEqual(PlayReviewRefusal(error: PlayExperienceError.unsupported), .unsupported)
        XCTAssertEqual(PlayReviewRefusal(error: PlayExperienceError.disabled), .disabled)
        XCTAssertEqual(PlayReviewRefusal(error: PlayExperienceError.invalidAction), .invalidEvidence)
        XCTAssertEqual(PlayReviewRefusal(error: CancellationError()), .invalidEvidence)
        for reason in PlayReviewRefusal.allCases { XCTAssertEqual(reason.messageKey, "playReview.refusal." + reason.rawValue) }
    }

    func testEveryRefusalHasEnglishAndChineseCopy() throws {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        let data = try Data(contentsOf: root.appendingPathComponent("Resources/\(PlayReviewRefusal.table).xcstrings"))
        let catalog = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
        let strings = try XCTUnwrap(catalog["strings"] as? [String: Any])
        for reason in PlayReviewRefusal.allCases {
            let entry = try XCTUnwrap(strings[reason.messageKey] as? [String: Any], reason.messageKey)
            let localizations = try XCTUnwrap(entry["localizations"] as? [String: Any])
            XCTAssertNotNil(localizations["en"], reason.messageKey); XCTAssertNotNil(localizations["zh-Hans"], reason.messageKey)
        }
    }

    // MARK: Station list

    func testStationListKeepsEveryVisibleStopInServerOrder() throws {
        let read = try snapshot(nodes([
            node(701).replacingOccurrences(of: #""done":false"#, with: #""done":true"#),
            node(702), node(703, #","locked":true"#), node(704, #","routeNodeState":"HIDDEN""#), node(705, #","routeNodeState":"PLAYABLE""#),
        ], doneCount: 1))
        let rows = PlayStationListPresentation.rows(read)
        XCTAssertEqual(rows.map(\.id), [701, 702, 703, 705])
        XCTAssertEqual(rows.map(\.position), [1, 2, 3, 4])
        // Two open stops: neither is promoted to "current", both stay openable.
        XCTAssertEqual(rows.map(\.state), [.completed, .available, .locked, .available])
        XCTAssertNil(PlayReviewRefusal.station(nodeID: 705, in: read, mode: .cityOrientation, advancedReady: false))
        XCTAssertEqual(PlayReviewRefusal.station(nodeID: 703, in: read, mode: .cityOrientation, advancedReady: false), .locked)
        XCTAssertEqual(PlayReviewRefusal.station(nodeID: 704, in: read, mode: .cityOrientation, advancedReady: false), .notVisible)
    }

    // QA-454: the order of an ordinary route is only in the route's nodeStates.
    func testOrdinaryRouteLocksLaterStopsAndNamesTheFirst() async throws {
        let rows = [node(701).replacingOccurrences(of: #""done":false"#, with: #""done":true"#), node(702, #","locked":false"#), node(703, #","locked":false"#)]
        let route = #"{"routeMode":"LINEAR","status":"ACTIVE","version":0,"currentNodeId":702,"nodeStates":{"701":"COMPLETED","702":"PLAYABLE","703":"DISCOVERED_LOCKED"}}"#
        let read = try snapshot(nodes(rows, doneCount: 1, routeState: route))
        XCTAssertEqual(PlayStationListPresentation.rows(read).map(\.state), [.completed, .current, .locked])
        let last = try XCTUnwrap(read.visibleNodes.last)
        XCTAssertTrue(try XCTUnwrap(read.lockReason(last)).contains("Synthetic stop 702"))
        XCTAssertNil(read.lockReason(read.visibleNodes[1]))
        let (model, wire) = try await coordinator(nodes(rows, doneCount: 1, routeState: route))
        XCTAssertEqual(model.reviewRefusal(nodeID: 703), .locked)
        XCTAssertNil(PlayArrivalService(runtime: model, location: nil).offer(for: 703))
        XCTAssertEqual(posts(wire), 0)
        // No open current stop in the list: nothing is locked by the order.
        let open = try snapshot(nodes(rows, doneCount: 1, routeState: route.replacingOccurrences(of: #""currentNodeId":702"#, with: #""currentNodeId":799"#)))
        XCTAssertFalse(open.isLocked(try XCTUnwrap(open.visibleNodes.last)))
    }

    /// A stop is locked only by the server's own word, never by its place in the list.
    func testStopsInAnyOrderShowNoFalseLock() throws {
        let rows = [node(701, #","locked":false"#), node(702, #","locked":false"#), node(703, #","locked":false"#)]
        let states = #""nodeStates":{"701":"PLAYABLE","702":"DISCOVERED_LOCKED","703":"DISCOVERED_LOCKED"}"#
        let free = nodes(rows, routeState: #"{"routeMode":"LINEAR","status":"ACTIVE","version":0,"currentNodeId":701,\#(states)}"#)
            .replacingOccurrences(of: #""mode":1"#, with: #""mode":2"#)
        let forms = [
            nodes(rows), // no route state at all
            nodes(rows, routeState: #"{"routeMode":"LINEAR","status":"ACTIVE","version":0,"currentNodeId":701,"nodeStates":{"701":"PLAYABLE","702":"PLAYABLE","703":"PLAYABLE"}}"#),
            // A run with its own session (themed play): the server may accept a later stop.
            nodes(rows, routeState: #"{"routeMode":"LINEAR","status":"ACTIVE","sessionId":99,"version":3,"currentNodeId":701,\#(states)}"#),
            free,
        ]
        for json in forms {
            let read = try snapshot(json)
            XCTAssertEqual(read.visibleNodes.count, 3, json)
            for stop in read.visibleNodes { XCTAssertFalse(read.isLocked(stop), json); XCTAssertNil(read.lockReason(stop), json) }
        }
    }

    func testStationListChapterFilterAndSingleOpenStopIsCurrent() throws {
        let read = try snapshot(nodes([node(701, #","chapterId":11"#), node(702, #","chapterId":12,"locked":true"#), node(703, #","chapterId":12"#).replacingOccurrences(of: #""done":false"#, with: #""done":true"#)], doneCount: 1))
        XCTAssertEqual(PlayStationListPresentation.rows(read).map(\.state), [.current, .locked, .completed])
        let chapter = PlayStationListPresentation.rows(read, chapterID: 12)
        XCTAssertEqual(chapter.map(\.id), [702, 703]); XCTAssertEqual(chapter.map(\.position), [1, 2])
    }
}
