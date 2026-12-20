import XCTest
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
@testable import QuestifyCore

@available(macOS 14.0, *)
@MainActor final class PlayExperienceTests: XCTestCase {
    private func session(_ account: Int = 9001, epoch: UInt64 = 1, namespace: String = "synthetic-cn") throws -> PlayExperienceSession { try .init(accountID: account, epoch: epoch, namespace: namespace, token: "synthetic-token") }
    private func service(_ transport: any HTTPTransport, enabled: Set<PlayExperienceCapability> = [.reads, .classicCompletion, .runPersistence, .hints, .leader, .advanced, .playerCommands, .circle, .directorCommands]) throws -> PlayExperienceService {
        .init(configuration: try APIConfiguration(baseURL: URL(string: "https://example.com/fixture/")!), transport: transport, enabled: enabled)
    }
    private func model(_ transport: any HTTPTransport, current: @escaping () -> PlayExperienceSession?) throws -> PlayExperienceCoordinator {
        .init(scope: .activity(41), service: try service(transport), recovery: PlayMemoryCompletionRecovery(), pausedStorage: PlayMemoryPausedStorage(), currentSession: current)
    }
    func testDefaultServiceCapabilitiesNeverDispatch() async throws {
        let transport = PlayExperienceTestTransport { _ in XCTFail("Dormant service sent a request"); return (Data(), 200) }
        let api = PlayExperienceService(configuration: try APIConfiguration(baseURL: URL(string: "https://example.com")!), transport: transport)
        do { _ = try await api.nodes(scope: .activity(41), token: "synthetic"); XCTFail() } catch { XCTAssertEqual(error as? PlayExperienceError, .disabled) }
        XCTAssertEqual(transport.requests.count, 0)
    }
    func testBranchAnswerCarriesOnlySourceTokenAndOneScope() async throws {
        let transport = PlayRecoveryRecordingTransport(); for path in ["answer", "checkin", "sensor-result"] { transport.responses["/fixture/api/play/" + path] = .reply(PlayExperienceSyntheticFixtures.envelope(#"{"nodeId":701}"#), 200) }
        _ = try await service(transport).complete(scope: .topic(71), nodeID: 701, evidence: .answer("A & + 中文"), advance: .init(actionID: "same-action", expectedVersion: 2), token: "synthetic")
        let request = try XCTUnwrap(transport.requests.first), body = String(decoding: request.httpBody!, as: UTF8.self)
        XCTAssertEqual(request.httpMethod, "POST"); XCTAssertEqual(request.url?.path, "/fixture/api/play/answer")
        XCTAssertTrue(request.value(forHTTPHeaderField: "Content-Type")!.hasPrefix("multipart/form-data"))
        for field in ["topicId", "nodeId", "answer", "routeActionId", "expectedRouteVersion"] { XCTAssertTrue(body.contains("name=\"\(field)\"")) }
        for field in ["activityId", "outcomeCode", "targetNodeId", "latitude", "longitude"] { XCTAssertFalse(body.contains("name=\"\(field)\"")) }
    }
    /// A5: the backend scopes every checkin by `nodeId`; the QR code alone is refused with "参数有误".
    func testQRCarriesReviewedNodeID() async throws {
        let transport = PlayRecoveryRecordingTransport(); for path in ["answer", "checkin", "sensor-result"] { transport.responses["/fixture/api/play/" + path] = .reply(PlayExperienceSyntheticFixtures.envelope(#"{"nodeId":701}"#), 200) }
        _ = try await service(transport).complete(scope: .activity(41), nodeID: 701, evidence: .scan("synthetic-code"), advance: nil, token: "synthetic")
        let body = String(decoding: transport.requests[0].httpBody!, as: UTF8.self)
        XCTAssertTrue(body.contains("name=\"nodeId\"\r\n\r\n701\r\n")); XCTAssertTrue(body.contains("name=\"code\""))
    }
    func testWrongCoordinateSystemRejectedBeforeDispatch() async throws {
        let transport = PlayExperienceTestTransport { _ in XCTFail(); return (Data(), 200) }
        do { _ = try await service(transport).complete(scope: .activity(41), nodeID: 701, evidence: .location(longitude: 121, latitude: 31, coordinateSystem: "WGS84"), advance: nil, token: "synthetic"); XCTFail() } catch {}
        XCTAssertEqual(transport.requests.count, 0)
    }
    func testSensorBodyUsesJSONAndNumericRouteVersion() async throws {
        let transport = PlayRecoveryRecordingTransport(); for path in ["answer", "checkin", "sensor-result"] { transport.responses["/fixture/api/play/" + path] = .reply(PlayExperienceSyntheticFixtures.envelope(#"{"nodeId":701}"#), 200) }
        _ = try await service(transport).complete(scope: .topic(71), nodeID: 701, evidence: .sensor(type: "still", payload: ["heldSec": .int(5)]), advance: .init(actionID: "same", expectedVersion: 2), token: "synthetic")
        let request = transport.requests[0], json = try JSONDecoder().decode(PlayWireValue.self, from: request.httpBody!)
        XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), "application/json")
        XCTAssertEqual(json["expectedRouteVersion"], .int(2)); XCTAssertEqual(json["payload"]["heldSec"], .int(5)); XCTAssertEqual(json["activityId"], .null)
    }
    func testMerchantModeNeverTreatsPhotoProofAsCompletion() throws {
        var raw = try PlayExperienceSyntheticFixtures.wire(PlayExperienceSyntheticFixtures.mode2).object!
        let document: PlayExperienceDocument = try PlayWireValue.object(raw).decoded()
        XCTAssertEqual(PlayNodeTask.resolve(mode: 2, node: document.base.nodes[0]), .merchantVerify)
        XCTAssertFalse(try PlaySnapshot(scope: .activity(41), result: document.base).isDone(document.base.nodes[0]))
        var node = raw["nodes"]!.array![0].object!; node["arrived"] = .bool(false); node["selfReported"] = .bool(false)
        raw["nodes"] = .array([.object(node)]); let fresh: PlayExperienceDocument = try PlayWireValue.object(raw).decoded()
        XCTAssertEqual(PlayNodeTask.resolve(mode: 2, node: fresh.base.nodes[0]), .merchantScan)
    }
    func testUnknownValidationMethodHasNoFallback() throws {
        let node: PlayNode = try PlayExperienceSyntheticFixtures.wire(#"{"nodeId":1,"validationMethod":999,"needGps":true}"#).decoded()
        XCTAssertEqual(PlayNodeTask.resolve(mode: 1, node: node), .unsupported)
    }
    func testUnknownCompletionRemainsLockedAfterUnchangedReadback() async throws {
        let current = try session()
        let transport = PlayRecoveryRecordingTransport()
        transport.responses["/fixture/api/play/nodes"] = .reply(PlayExperienceSyntheticFixtures.envelope(PlayExperienceSyntheticFixtures.classic), 200)
        transport.responses["/fixture/api/play/answer"] = .failure(.unknownResult)
        let coordinator = try model(transport, current: { current }); await coordinator.load()
        let review = try coordinator.review(nodeID: 701, evidence: .answer("synthetic")); await coordinator.submit(review); await coordinator.load()
        XCTAssertTrue(coordinator.unresolved); XCTAssertFalse(coordinator.canWrite)
        XCTAssertThrowsError(try coordinator.review(nodeID: 701, evidence: .answer("again")))
        XCTAssertEqual(transport.requests.filter { $0.httpMethod == "POST" }.count, 1)
    }
    func testReadbackDoneReconcilesWithoutInventingReward() async throws {
        let current = try session(), transport = PlayRecoveryRecordingTransport()
        transport.queues["/fixture/api/play/nodes"] = [.reply(PlayExperienceSyntheticFixtures.envelope(PlayExperienceSyntheticFixtures.classic), 200), .reply(PlayExperienceSyntheticFixtures.envelope(PlayExperienceSyntheticFixtures.complete), 200)]
        transport.responses["/fixture/api/play/answer"] = .failure(.unknownResult)
        let coordinator = try model(transport, current: { current }); await coordinator.load()
        await coordinator.submit(try coordinator.review(nodeID: 701, evidence: .answer("synthetic"))); await coordinator.load()
        XCTAssertFalse(coordinator.unresolved); XCTAssertNil(coordinator.reward); XCTAssertEqual(coordinator.snapshot?.availability, .completed)
    }
    func testReviewInvalidatedByAccountEpochChange() async throws {
        var current: PlayExperienceSession? = try session()
        let transport = PlayExperienceTestTransport { _ in (PlayExperienceSyntheticFixtures.envelope(PlayExperienceSyntheticFixtures.classic), 200) }
        let coordinator = try model(transport, current: { current }); await coordinator.load()
        let review = try coordinator.review(nodeID: 701, evidence: .answer("synthetic")); current = try session(epoch: 2)
        await coordinator.submit(review); XCTAssertEqual(transport.requests.count, 1); XCTAssertFalse(coordinator.canWrite)
    }
    func testStaleReadCannotClearNewerSnapshot() async throws {
        let current = try session(); var calls = 0; var coordinator: PlayExperienceCoordinator!
        let transport = PlayExperienceTestTransport { _ in
            calls += 1
            if calls == 1 { await coordinator.load(); return (PlayExperienceSyntheticFixtures.envelope(PlayExperienceSyntheticFixtures.classic), 200) }
            return (PlayExperienceSyntheticFixtures.envelope(PlayExperienceSyntheticFixtures.complete), 200)
        }
        coordinator = try model(transport, current: { current }); await coordinator.load()
        XCTAssertEqual(coordinator.snapshot?.availability, .completed)
    }
    /// OWN-OPT-042.c: a nodes reply that lands after the player switched session (epoch) is dropped; it never
    /// becomes the new session's snapshot.
    func testLateReplyAfterSessionSwitchDoesNotOverwriteNewSession() async throws {
        var current: PlayExperienceSession? = try session()
        let transport = PlayExperienceTestTransport { _ in
            current = try self.session(epoch: 2)
            return (PlayExperienceSyntheticFixtures.envelope(PlayExperienceSyntheticFixtures.complete), 200)
        }
        let coordinator = try model(transport, current: { current }); await coordinator.load()
        XCTAssertNil(coordinator.snapshot)
        XCTAssertFalse(coordinator.canWrite)
    }
    /// OWN-10.3.b: an unsupported verdict refuses this content's run start; an unconfirmed one does not.
    func testUnsupportedCompatibilityRefusesRunStart() async throws {
        XCTAssertTrue(try XCTUnwrap(PlayContentCompatibility(raw: PlayExperienceSyntheticFixtures.wire(#"{"requiredCapabilities":[{"key":"game.x","minVersion":2}],"declared":true,"missingCapabilities":[{"key":"game.x","minVersion":2,"declaredVersion":1}],"supported":false,"source":"DECLARED"}"#))).blocksStart)
        XCTAssertFalse(try XCTUnwrap(PlayContentCompatibility(raw: PlayExperienceSyntheticFixtures.wire(#"{"requiredCapabilities":[],"declared":false,"missingCapabilities":[],"supported":null,"source":"UNDECLARED"}"#))).blocksStart)
    }
    func testPausedReconciliationHonorsNewerRemoteAndTombstone() throws {
        let local = try PlayPausedRecord(elapsedSeconds: 20, savedAt: 100)
        let remote = try PlayPausedRecord(elapsedSeconds: 10, savedAt: 200)
        XCTAssertEqual(PlayPausedRecord.reconcile(local: local, remote: .init(record: remote)), remote)
        XCTAssertNil(PlayPausedRecord.reconcile(local: local, remote: .init(endedAt: 100)))
        XCTAssertEqual(PlayPausedRecord.reconcile(local: local, remote: nil), local)
        XCTAssertEqual(PlayRunElapsedText.format(59), "00:59")
        XCTAssertEqual(PlayRunElapsedText.format(3599), "59:59")
        XCTAssertEqual(PlayRunElapsedText.format(3600), "1:00:00")
        XCTAssertEqual(PlayRunElapsedText.format(118 * 60 + 41), "1:58:41")
        XCTAssertEqual(PlayRunElapsedText.format(-4), "00:00")
        XCTAssertThrowsError(try PlayPausedRecord(elapsedSeconds: 604801, savedAt: 100))
        XCTAssertThrowsError(try JSONDecoder().decode(PlayPausedRecord.self, from: Data(#"{"elapsedSeconds":-1,"savedAt":20}"#.utf8)))
    }
    func testRunClockDoesNotCountBackgroundTime() throws {
        var clock = PlayRunClock(); try clock.start(monotonicNow: 10)
        let paused = try clock.pause(monotonicNow: 20, savedAt: 100); XCTAssertEqual(paused.elapsedSeconds, 10)
        try clock.start(monotonicNow: 1000); XCTAssertEqual(clock.elapsed(monotonicNow: 1001), 11)
    }
    func testPackSkipHonorsPlayingStateAnd300msGuard() {
        let start = Date(timeIntervalSince1970: 100)
        XCTAssertFalse(PlayPackSkipPolicy.canSkip(isPlaying: false, isOpen: false, startedAt: start, now: start.addingTimeInterval(1)))
        XCTAssertFalse(PlayPackSkipPolicy.canSkip(isPlaying: true, isOpen: true, startedAt: start, now: start.addingTimeInterval(1)))
        XCTAssertFalse(PlayPackSkipPolicy.canSkip(isPlaying: true, isOpen: false, startedAt: start, now: start.addingTimeInterval(0.299)))
        XCTAssertTrue(PlayPackSkipPolicy.canSkip(isPlaying: true, isOpen: false, startedAt: start, now: start.addingTimeInterval(0.300)))
    }
    func testRunStorageSeparatesAccountNamespaceAndActivityTopic() throws {
        let a = PlayRunStorageKey.make(session: try session(), scope: .activity(41))
        XCTAssertNotEqual(a, PlayRunStorageKey.make(session: try session(9002), scope: .activity(41)))
        XCTAssertNotEqual(a, PlayRunStorageKey.make(session: try session(namespace: "synthetic-us"), scope: .activity(41)))
        XCTAssertNotEqual(a, PlayRunStorageKey.make(session: try session(), scope: .topic(41)))
        XCTAssertEqual(a, PlayRunStorageKey.make(session: try session(epoch: 2), scope: .activity(41)))
    }
    func testLeaderboardRejectsUnmatchedRankAndDoesNotInferMissingScores() throws {
        let board = try PlayCompanionLeaderboard(PlayExperienceSyntheticFixtures.wire(PlayExperienceSyntheticFixtures.board))
        XCTAssertEqual(board.me.score, 1)
        XCTAssertThrowsError(try PlayCompanionLeaderboard(PlayExperienceSyntheticFixtures.wire(#"{"list":[],"me":{"memberId":1,"rank":1,"score":0}}"#)))
        XCTAssertThrowsError(try PlayCompanionLeaderboard(PlayExperienceSyntheticFixtures.wire(#"{"list":[],"me":{"memberId":1}}"#)))
    }
    /// G8 tools_popups #23: the board row keeps an https avatar only.
    func testLeaderboardRowKeepsHttpsAvatarOnly() throws {
        let board = try PlayCompanionLeaderboard(PlayExperienceSyntheticFixtures.wire(#"{"list":[{"memberId":1,"rank":1,"score":3,"avatar":"https://img.test/a.png"},{"memberId":2,"rank":2,"score":2,"avatar":"http://img.test/b.png"}],"me":{"memberId":1,"rank":1,"score":3}}"#))
        XCTAssertEqual(board.entries.first?.avatar, "https://img.test/a.png")
        XCTAssertNil(board.entries.last?.avatar)
        XCTAssertNil(board.me.avatar)
    }
    func testLeaderIdentityAndAllArrivedAreRequired() throws {
        let progress = try PlayLeadProgress(PlayExperienceSyntheticFixtures.wire(PlayExperienceSyntheticFixtures.lead))
        XCTAssertTrue(progress.allArrived); XCTAssertTrue(progress.allows(.unlockChapter, accountID: 9001))
        XCTAssertFalse(progress.allows(.broadcast, accountID: 9002))
        let empty = try PlayLeadProgress(PlayExperienceSyntheticFixtures.wire(#"{"exists":false}"#))
        XCTAssertFalse(empty.exists); XCTAssertFalse(empty.allArrived)
    }
    func testLeadBarFollowsTheMPTopBannerRule() throws {
        func lead(_ text: String) throws -> PlayLeadProgress { try PlayLeadProgress(PlayExperienceSyntheticFixtures.wire(text)) }
        let going = try lead(#"{"exists":true,"status":2,"arrived":3,"total":12}"#)
        XCTAssertTrue(going.showsLeadBar); XCTAssertEqual(going.total, 12); XCTAssertFalse(going.ended)
        XCTAssertFalse(try lead(#"{"exists":true,"status":1}"#).showsLeadBar)
        XCTAssertFalse(try lead(#"{"exists":true,"status":2,"freeEntry":true}"#).showsLeadBar)
        XCTAssertTrue(try lead(#"{"exists":true,"status":2,"freeEntry":true,"sessionEnded":true}"#).showsLeadBar)
        XCTAssertFalse(try lead(#"{"exists":false,"sessionEnded":true}"#).showsLeadBar)
    }
    /// MP index.wxml:1103 (`leadStart`): the leader starts from the gathering screen too; never a member, never after it.
    func testLeaderStartsWhileTheTeamGathers() throws {
        func lead(_ text: String) throws -> PlayLeadProgress { try PlayLeadProgress(PlayExperienceSyntheticFixtures.wire(text)) }
        let gathering = try lead(#"{"exists":true,"status":1,"isLeader":true,"leaderMemberId":7}"#)
        XCTAssertTrue(gathering.isGathering); XCTAssertTrue(gathering.allows(.start, accountID: 7))
        XCTAssertFalse(gathering.allows(.start, accountID: 8))
        XCTAssertFalse(try lead(#"{"exists":true,"status":2,"isLeader":true,"leaderMemberId":7}"#).allows(.start, accountID: 7))
        XCTAssertFalse(try lead(#"{"exists":true,"status":1,"freeEntry":true,"isLeader":true,"leaderMemberId":7}"#).allows(.start, accountID: 7))
        XCTAssertTrue(try lead(#"{"exists":false,"isLeader":true,"leaderMemberId":7}"#).allows(.start, accountID: 7))
    }
    /// mp-journey-b r3: MP 集合屏 `lg-members` shows `item.avatar` only when the server sent one.
    func testGatherMembersCarryTheMPAvatar() throws {
        let progress = try PlayLeadProgress(PlayExperienceSyntheticFixtures.wire(
            #"{"exists":true,"status":1,"total":3,"members":[{"memberId":1,"avatar":"https://img.example/a.png","arrived":true},{"memberId":2,"avatar":""},{"memberId":3}]}"#))
        XCTAssertEqual(progress.members.map(\.avatar), ["https://img.example/a.png", nil, nil])
        XCTAssertEqual(progress.total, 3)
    }
    func testLeaderEditOpsIsJSONNotMultipart() async throws {
        let transport = PlayExperienceTestTransport { _ in (PlayExperienceSyntheticFixtures.envelope("null"), 200) }
        try await service(transport).lead(activityID: 41, action: .editTime, text: "2026-10-02 10:00", token: "synthetic")
        let request = transport.requests[0], body = try JSONDecoder().decode(PlayWireValue.self, from: request.httpBody!)
        XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), "application/json")
        XCTAssertEqual(Set(body.object!.keys), ["activityId", "startDate"])
    }
    func testAdvancedConversionsAndCrossKitActions() throws {
        XCTAssertEqual(try PlayKitActionCatalog.payload(kind: "reaction", action: "SUBMIT_REACTION", detail: ["times": .array([.int(200)])]), ["roundsMs": .array([.int(200)])])
        XCTAssertEqual(try PlayKitActionCatalog.payload(kind: "quietHold", action: "SUBMIT_QUIET_HOLD", detail: ["heldSeconds": .number(1.5)]), ["heldMs": .int(1500)])
        XCTAssertEqual(try PlayKitActionCatalog.payload(kind: "coinFlip", action: "FLIP_COIN", detail: ["result": .string("heads")]), [:])
        XCTAssertThrowsError(try PlayKitActionCatalog.payload(kind: "qa", action: "FLIP_COIN", detail: [:]))
        XCTAssertThrowsError(try PlayKitActionCatalog.payload(kind: "silentOrder", action: "SUBMIT", detail: [:]))
    }
    func testAdvancedForeignIdentityAndVersionAreRejected() async throws {
        let transport = PlayExperienceTestTransport { _ in (PlayExperienceSyntheticFixtures.envelope(PlayExperienceSyntheticFixtures.advanced), 200) }
        do { _ = try await service(transport).startAdvanced(activityID: 99, topicID: 71, nodeID: 701, token: "synthetic"); XCTFail() } catch { XCTAssertEqual(error as? PlayExperienceError, .malformed) }
        do { _ = try await service(transport).advancedAction(.init(sessionID: 601, version: 2, key: "stable", action: "DRAW", payload: [:]), token: "synthetic"); XCTFail() } catch { XCTAssertEqual(error as? PlayExperienceError, .malformed) }
    }
    func testPlayerTextEvidenceUsesCanonicalPercentEncoding() throws {
        let evidence = try PlayPlayerCommand.textEvidence("hello & 中文")
        XCTAssertTrue(evidence.hasPrefix("text:")); XCTAssertFalse(evidence.contains(" "))
        XCTAssertNoThrow(try PlayPlayerCommand(activityID: 41, nodeID: 701, expectedRevision: 2, action: .submit, payload: ["taskCode": .string("OBSERVE"), "evidenceUrls": .array([.string(evidence)])]))
        XCTAssertThrowsError(try PlayPlayerCommand(activityID: 41, nodeID: 701, expectedRevision: 2, action: .submit, payload: ["taskCode": .string("OBSERVE"), "evidenceUrls": .array([.string("file:///tmp/photo.jpg")])]))
    }
    func testPlayerReceiptBindsAllIdentityAndTerminalReceiptID() throws {
        let command = try PlayPlayerCommand(activityID: 41, nodeID: 701, requestID: "synthetic-request", expectedRevision: 2, action: .choice, payload: ["choiceId": .string("LEFT")])
        let valid = try PlayExperienceSyntheticFixtures.wire(#"{"activityId":41,"requestId":"synthetic-request","action":"PLAYER_CHOICE","outcome":"PENDING","revision":2}"#)
        XCTAssertEqual(try PlayGameReceipt(valid, command: command).outcome, "PENDING")
        XCTAssertThrowsError(try PlayGameReceipt(PlayExperienceSyntheticFixtures.wire(#"{"activityId":41,"requestId":"synthetic-request","action":"PLAYER_CHOICE","outcome":"APPLIED","revision":3}"#), command: command))
        XCTAssertThrowsError(try PlayGameReceipt(PlayExperienceSyntheticFixtures.wire(#"{"activityId":42,"requestId":"synthetic-request","action":"PLAYER_CHOICE","outcome":"APPLIED","receiptId":1,"revision":3}"#), command: command))
    }
    func testPlayerChoiceRequiresServerCandidateAndRevision() throws {
        let projection = try PlayPlayerGameProjection(PlayExperienceSyntheticFixtures.wire(PlayExperienceSyntheticFixtures.player))
        let valid = try PlayPlayerCommand(activityID: 41, nodeID: 701, expectedRevision: 2, action: .choice, payload: ["choiceId": .string("LEFT")])
        let forged = try PlayPlayerCommand(activityID: 41, nodeID: 701, expectedRevision: 2, action: .choice, payload: ["choiceId": .string("FORGED")])
        XCTAssertTrue(projection.allows(valid)); XCTAssertFalse(projection.allows(forged))
    }
    func testCircleReadbackRequiresExactRecordOrAnswer() throws {
        let card = try PlayCircleCard(PlayExperienceSyntheticFixtures.wire(#"{"sessionId":801,"themeCode":"FITNESS","records":[{"offerId":2}],"answers":[{"answerStage":"PRE_CHOICE","answerValue":"A"}]}"#), expectedSessionID: "801")
        XCTAssertTrue(card.confirms(.record(offerID: "2", note: "ignored by source readback")))
        XCTAssertTrue(card.confirms(.answer(stage: "PRE_CHOICE", value: " A ")))
        XCTAssertFalse(card.confirms(.answer(stage: "PRE_CHOICE", value: "B")))
        XCTAssertFalse(card.stages.contains("PRE_CHOICE")); XCTAssertFalse(card.stages.contains("POST_CHOICE"))
    }
    func testCircleRejectsPathInjectionBeforeNetwork() async throws {
        let transport = PlayExperienceTestTransport { _ in XCTFail(); return (Data(), 200) }
        do { _ = try await service(transport).circleCard(sessionID: "../other", token: "synthetic"); XCTFail() } catch {}
        XCTAssertTrue(transport.requests.isEmpty)
    }
    func testStillnessRequiresFiveSamplesAndExcludesPausedAndLargeGaps() throws {
        var machine = PlayStillnessMachine(configuration: try .init(durationSeconds: 1))
        for index in 0...4 { machine.ingest(.init(x: 0, y: 0, z: 1, timestamp: Double(index) * 0.1)) }
        XCTAssertEqual(machine.stableSeconds, 0)
        machine.ingest(.init(x: 0, y: 0, z: 1, timestamp: 0.5)); XCTAssertEqual(machine.stableSeconds, 0.1, accuracy: 0.0001)
        machine.ingest(.init(x: 0, y: 0, z: 1, timestamp: 50)); XCTAssertEqual(machine.stableSeconds, 0.1, accuracy: 0.0001)
        machine.pause(); machine.ingest(.init(x: 0, y: 0, z: 1, timestamp: 51)); XCTAssertEqual(machine.phase, .paused)
        machine.resume(); XCTAssertNil(machine.sourcePayload)
    }
    func testStillnessMovementResetsAndCompletionIsOnce() throws {
        var machine = PlayStillnessMachine(configuration: try .init(durationSeconds: 1))
        for index in 0...7 { machine.ingest(.init(x: 0, y: 0, z: 1, timestamp: Double(index) / 10)) }
        machine.ingest(.init(x: 20, y: 0, z: 1, timestamp: 0.8)); XCTAssertEqual(machine.resetCount, 1); XCTAssertEqual(machine.stableSeconds, 0)
        for index in 9...40 { machine.ingest(.init(x: 0, y: 0, z: 1, timestamp: Double(index) / 10)) }
        XCTAssertEqual(machine.completionCount, 1); XCTAssertEqual(machine.sourcePayload, ["heldSec": .int(1)])
    }
    func testStopwatchClampsAndBackgroundVoidsRound() {
        var machine = PlayStopwatchMachine(target: 0)
        XCTAssertEqual(machine.target, 3); machine.begin(now: 10); XCTAssertNil(machine.visibleElapsed(now: 11))
        machine.interrupt(); XCTAssertEqual(machine.phase, .idle); XCTAssertEqual(machine.rounds, 0)
        machine.begin(now: 20); machine.stop(now: 23); XCTAssertEqual(machine.result?.stars, 3); XCTAssertEqual(machine.bestDifference, 0)
    }
    func testDeviceProviderNeverReturnsEvidenceAfterSessionReplacement() async throws {
        let first = try PlayDeviceContext(session: session(), scope: .activity(41), nodeID: 701)
        var context: PlayDeviceContext? = first
        let provider = PlaySyntheticDeviceProvider(supported: [.scan]) { _, _ in context = nil; return .scan("synthetic") }
        let capture = PlayDeviceCaptureCoordinator(provider: provider, current: { context }); await capture.capture(.scan)
        XCTAssertNil(capture.output); capture.cancel(); XCTAssertFalse(capture.busy)
    }
    func testEmptyEndingIsSuccessfulNoStoryState() throws {
        let ending: PlayEndingDocument = try PlayExperienceSyntheticFixtures.wire(#"{"opener":"","fragments":[]}"#).decoded()
        XCTAssertFalse(ending.hasStory)
    }
    func testDirectorNotPreparedShellAndReadinessGates() throws {
        let raw = try PlayExperienceSyntheticFixtures.wire(#"{"perspective":"CLUB","activityId":41,"status":"NOT_PREPARED","revision":0,"availableActions":["PREPARE"]}"#)
        let projection = try PlayDirectorProjection(raw, activityID: 41)
        XCTAssertNil(projection.sessionID); XCTAssertFalse(projection.canStart)
        XCTAssertTrue(projection.allows(try .init(activityID: 41, nodeID: nil, expectedRevision: 0, action: .prepare, payload: [:])))
        XCTAssertThrowsError(try PlayDirectorProjection(raw, activityID: 42))
    }
    func testDirectorCommandsRejectWrongNodeAndPayloadShape() {
        XCTAssertThrowsError(try PlayDirectorCommand(activityID: 41, nodeID: 701, expectedRevision: 2, action: .broadcast, payload: ["targetType": .string("ALL"), "content": .string("Synthetic")]))
        XCTAssertThrowsError(try PlayDirectorCommand(activityID: 41, nodeID: nil, expectedRevision: 2, action: .visibility, payload: ["visible": .string("true")]))
        XCTAssertNoThrow(try PlayDirectorCommand(activityID: 41, nodeID: 701, expectedRevision: 2, action: .pause, payload: ["reasonCode": .string("WEATHER"), "reason": .string("Synthetic reason"), "resumeEta": .string("Synthetic time")]))
    }
}
private final class PlayExperienceTestTransport: HTTPTransport {
    var requests: [URLRequest] = []
    let operation: @MainActor (URLRequest) async throws -> (Data, Int)
    init(_ operation: @escaping @MainActor (URLRequest) async throws -> (Data, Int)) { self.operation = operation }
    func send(_ request: URLRequest) async throws -> (Data, Int) { requests.append(request); return try await operation(request) }
}

@available(macOS 14.0, *)
@MainActor final class PlayLocationFidelityTests: XCTestCase {
    private let now = Date(timeIntervalSince1970: 1_800_000_000)
    private func api() throws -> PlayExperienceService {
        .init(configuration: try APIConfiguration(baseURL: XCTUnwrap(URL(string: "https://example.com/fixture/"))),
              transport: PlayExperienceTestTransport { _ in XCTFail("No live dispatch"); return (Data(), 200) })
    }
    private func request(_ evidence: PlayCompletionEvidence, boundary: String = "stable-intent") throws -> URLRequest {
        try api().completionRequest(scope: .topic(71), nodeID: 701, evidence: evidence, advance: nil, token: "synthetic", boundary: boundary)
    }
    private func evidence(_ accuracy: Double?, time: Date?) -> PlayCompletionEvidence {
        .location(longitude: 116.4, latitude: 39.9, coordinateSystem: "GCJ02", accuracyMeters: accuracy, measuredAt: time)
    }
    func testLegacyThreeArgumentConstructionKeepsAbsentMetadata() throws {
        let output = PlayDeviceOutput.location(116.4, 39.9, coordinateSystem: "GCJ02")
        guard case .location(_, _, _, let accuracy, let time) = output else { return XCTFail() }
        XCTAssertNil(accuracy); XCTAssertNil(time)
        let legacy = PlayCompletionEvidence.location(longitude: 116.4, latitude: 39.9, coordinateSystem: "GCJ02")
        XCTAssertEqual(legacy, evidence(nil, time: nil))
        XCTAssertEqual(try request(legacy).httpBody, try request(evidence(nil, time: nil)).httpBody)
    }
    func testMeasurementRejectsInvalidAndIncompleteMetadataWithoutOmission() throws {
        for accuracy in [-1.0, .infinity, -.infinity, .nan] {
            XCTAssertThrowsError(try request(evidence(accuracy, time: now)))
        }
        XCTAssertThrowsError(try request(evidence(nil, time: now)))
        XCTAssertThrowsError(try request(evidence(5, time: nil)))
        XCTAssertThrowsError(try request(evidence(5, time: Date(timeIntervalSinceReferenceDate: .infinity))))
        XCTAssertThrowsError(try request(.location(longitude: 116, latitude: 39, coordinateSystem: "WGS84", accuracyMeters: 5, measuredAt: now)))
    }
    func testNewMeasurementFreshnessBoundaries() throws {
        for age in [0.0, 30.0] {
            XCTAssertNoThrow(try evidence(0, time: now.addingTimeInterval(-age)).validateNewLocationMeasurement(now: now))
        }
        for age in [-0.001, -31.0, 30.001, 31.0] {
            XCTAssertThrowsError(try evidence(5, time: now.addingTimeInterval(-age)).validateNewLocationMeasurement(now: now))
        }
        XCTAssertThrowsError(try evidence(5, time: now).validateNewLocationMeasurement(now: Date(timeIntervalSinceReferenceDate: .nan)))
    }
    func testProposedServerBoundaryPreservesBoth80And81RatherThanDroppingPoorAccuracy() throws {
        for accuracy in [0.0, 80.0, 81.0] {
            let body = String(decoding: try XCTUnwrap(request(evidence(accuracy, time: now)).httpBody), as: UTF8.self)
            XCTAssertTrue(body.contains("name=\"accuracy\"\r\n\r\n\(accuracy)\r\n"))
            XCTAssertFalse(body.contains("measuredAt")); XCTAssertFalse(body.contains("timestamp"))
        }
    }
    func testProjectionRetainsAccuracyAndTimeAndConvertsWGS84ExactlyOnce() throws {
        let original = try RoamDeviceFix(coordinate: XCTUnwrap(RoamCoordinate(latitude: 39.916527, longitude: 116.397128)), accuracyMeters: 81, measuredAt: now, datum: .wgs84)
        let projected = try RuntimeLocationProjection.gcj02(original, now: now)
        XCTAssertEqual(projected.accuracyMeters, 81); XCTAssertEqual(projected.measuredAt, now)
        XCTAssertEqual(projected.datum, .gcj02); XCTAssertNotEqual(projected.coordinate, original.coordinate)
        XCTAssertEqual(try RuntimeLocationProjection.gcj02(projected, now: now), projected)
    }
    func testLegacyStoredEvidenceDecodesWithoutInventingAccuracyAndKeepsBody() throws {
        let bytes = Data(#"{"location":{"longitude":116.4,"latitude":39.9,"coordinateSystem":"GCJ02"}}"#.utf8)
        let decoded = try JSONDecoder().decode(PlayCompletionEvidence.self, from: bytes)
        let legacy = evidence(nil, time: nil)
        XCTAssertEqual(decoded, legacy)
        XCTAssertEqual(try request(decoded).httpBody, try request(legacy).httpBody)
        let body = String(decoding: try XCTUnwrap(request(decoded).httpBody), as: UTF8.self)
        XCTAssertFalse(body.contains("accuracy")); XCTAssertFalse(body.contains("measuredAt"))
        XCTAssertNoThrow(try decoded.validateNewLocationMeasurement(now: now))
    }
    func testUnknownJournalRoundTripKeepsMeasurementIdentityAndRequestBytes() throws {
        let session = try PlayExperienceSession(accountID: 9001, epoch: 1, namespace: "synthetic-cn", token: "synthetic")
        let review = PlayCompletionReview(nodeID: 701, evidence: evidence(81, time: now),
            advance: try .init(actionID: "stable-route-action", expectedVersion: 2), session: session,
            generation: 1, routeSessionID: 22, gameplayMode: .cityOrientation)
        let pending = PlayPendingCompletion(intent: .init(review: review), state: .unknown, dispatchProcess: UUID())
        let decoded = try JSONDecoder().decode(PlayPendingCompletion.self, from: JSONEncoder().encode(pending))
        XCTAssertEqual(decoded, pending); XCTAssertEqual(decoded.intent.id, pending.intent.id)
        XCTAssertEqual(decoded.intent.advance, pending.intent.advance)
        let first = try api().completionRequest(scope: .topic(71), nodeID: 701, evidence: pending.intent.evidence,
            advance: pending.intent.advance, token: "synthetic", boundary: pending.intent.id.uuidString)
        let replay = try api().completionRequest(scope: .topic(71), nodeID: 701, evidence: decoded.intent.evidence,
            advance: decoded.intent.advance, token: "synthetic", boundary: decoded.intent.id.uuidString)
        XCTAssertEqual(first, replay)
        // A new command is stale, but encoding the original UNKNOWN command is
        // independent of elapsed wall-clock time and never acquires a new sample.
        XCTAssertThrowsError(try decoded.intent.evidence.validateNewLocationMeasurement(now: now.addingTimeInterval(60)))
        XCTAssertEqual(try request(decoded.intent.evidence).httpBody, try request(pending.intent.evidence).httpBody)
    }
    /// QA-091: the server's start fence refuses an answer without the player's location (开局前请先开启定位).
    /// Like the mini-program, an answer sends the GCJ-02 fix it has, and nothing when there is none.
    func testAnswerCarriesTheCurrentFixAndOmitsItWithoutOne() throws {
        let fix = try XCTUnwrap(PlayAnswerFix(longitude: 113.259055, latitude: 23.131789, accuracyMeters: 12))
        let located = String(decoding: try XCTUnwrap(request(.answer("1921", fix: fix)).httpBody), as: UTF8.self)
        XCTAssertTrue(located.contains("name=\"answer\"\r\n\r\n1921\r\n"))
        XCTAssertTrue(located.contains("name=\"longitude\"\r\n\r\n113.259055\r\n"))
        XCTAssertTrue(located.contains("name=\"latitude\"\r\n\r\n23.131789\r\n"))
        XCTAssertTrue(located.contains("name=\"accuracy\"\r\n\r\n12.0\r\n"))
        let bare = String(decoding: try XCTUnwrap(request(.answer("1921")).httpBody), as: UTF8.self)
        XCTAssertFalse(bare.contains("longitude")); XCTAssertFalse(bare.contains("latitude")); XCTAssertFalse(bare.contains("accuracy"))
        XCTAssertNil(PlayAnswerFix(longitude: .nan, latitude: 23, accuracyMeters: 5))
        XCTAssertNil(PlayAnswerFix(longitude: 113, latitude: 91, accuracyMeters: 5))
        XCTAssertNil(try XCTUnwrap(PlayAnswerFix(longitude: 113, latitude: 23, accuracyMeters: -1)).accuracyMeters)
    }
    func testAnswerJournalKeepsItsFixAndOldJournalsStillDecode() throws {
        let fix = try XCTUnwrap(PlayAnswerFix(longitude: 113.25, latitude: 23.13, accuracyMeters: 8))
        let evidence = PlayCompletionEvidence.answer("1921", fix: fix)
        let decoded = try JSONDecoder().decode(PlayCompletionEvidence.self, from: JSONEncoder().encode(evidence))
        XCTAssertEqual(decoded, evidence)
        XCTAssertEqual(try request(decoded).httpBody, try request(evidence).httpBody)
        let legacy = try JSONDecoder().decode(PlayCompletionEvidence.self, from: Data(#"{"answer":{"_0":"1921"}}"#.utf8))
        XCTAssertEqual(legacy, .answer("1921"))
        XCTAssertEqual(try JSONEncoder().encode(PlayCompletionEvidence.answer("1921")), Data(#"{"answer":{"_0":"1921"}}"#.utf8))
    }
    /// A1 (acceptance-r3): a checkin bound to the server action context carries the reviewed nodeId
    /// plus routeActionId, expectedRouteVersion and routeSessionId; the backend refuses it otherwise.
    func testContextBoundScanCarriesNodeAndRunIdentity() throws {
        let advance = try PlayRouteAdvance(actionID: "bound-scan", expectedVersion: 4, routeSessionID: 993803, runtimeInstance: nil, authorityEpoch: nil)
        let req = try api().completionRequest(scope: .topic(71), nodeID: 701, evidence: .scan("synthetic-qr"), advance: advance, token: "synthetic", boundary: "stable-intent")
        XCTAssertEqual(req.url?.path, "/fixture/api/play/checkin")
        let body = String(decoding: try XCTUnwrap(req.httpBody), as: UTF8.self)
        XCTAssertTrue(body.contains("name=\"nodeId\"\r\n\r\n701\r\n"))
        XCTAssertTrue(body.contains("name=\"code\"\r\n\r\nsynthetic-qr\r\n"))
        XCTAssertTrue(body.contains("name=\"routeActionId\"\r\n\r\nbound-scan\r\n"))
        XCTAssertTrue(body.contains("name=\"expectedRouteVersion\"\r\n\r\n4\r\n"))
        XCTAssertTrue(body.contains("name=\"routeSessionId\"\r\n\r\n993803\r\n"))
    }
    /// A5 (acceptance-r3 wave 6): the exact door check-in body the backend contract
    /// (`ApiPlayProgressController.checkin` → `executeBasicIntent`) requires: scope, `nodeId`, `code`
    /// and the full run identity from the action context, shared-runtime fields included.
    func testDoorCheckinBodyMatchesBackendContract() throws {
        let advance = try PlayRouteAdvance(actionID: "door-scan", expectedVersion: 7, routeSessionID: 992021, runtimeInstance: "inst-9", authorityEpoch: 3)
        let req = try api().completionRequest(scope: .activity(9940001), nodeID: 992021, evidence: .scan("QA992021"), advance: advance, token: "synthetic", boundary: "a5")
        XCTAssertEqual(req.httpMethod, "POST"); XCTAssertEqual(req.url?.path, "/fixture/api/play/checkin")
        XCTAssertEqual(req.value(forHTTPHeaderField: "Content-Type"), "multipart/form-data; boundary=a5")
        let body = String(decoding: try XCTUnwrap(req.httpBody), as: UTF8.self)
        let expected = ["activityId": "9940001", "nodeId": "992021", "code": "QA992021", "routeActionId": "door-scan",
                        "expectedRouteVersion": "7", "routeSessionId": "992021", "runtimeInstance": "inst-9", "authorityEpoch": "3"]
        var parsed: [String: String] = [:]
        for part in body.components(separatedBy: "--a5\r\n").dropFirst() {
            guard let nameStart = part.range(of: "name=\""), let nameEnd = part.range(of: "\"\r\n\r\n", range: nameStart.upperBound..<part.endIndex),
                  let valueEnd = part.range(of: "\r\n", range: nameEnd.upperBound..<part.endIndex) else { continue }
            parsed[String(part[nameStart.upperBound..<nameEnd.lowerBound])] = String(part[nameEnd.upperBound..<valueEnd.lowerBound])
        }
        XCTAssertEqual(parsed, expected, "no field missing and no field invented (topicId, answer, coordinates)")
        XCTAssertTrue(body.hasSuffix("--a5--\r\n"))
    }
    func testScanRouteAndDormantCapabilitiesAreUnchanged() throws {
        let req = try request(.scan("synthetic-qr"))
        XCTAssertEqual(req.url?.path, "/fixture/api/play/checkin")
        let body = String(decoding: try XCTUnwrap(req.httpBody), as: UTF8.self)
        XCTAssertFalse(body.contains("accuracy")); XCTAssertFalse(body.contains("latitude"))
        XCTAssertTrue(body.contains("name=\"nodeId\"\r\n\r\n701\r\n"), "A5: checkin always names the reviewed node")
        XCTAssertTrue(try api().enabled.isEmpty)
    }
    func testStaleNewSubmitDoesNotCreatePendingOrDispatch() async throws {
        let session = try PlayExperienceSession(accountID: 9001, epoch: 1, namespace: "synthetic-cn", token: "synthetic")
        let transport = PlayRecoveryRecordingTransport()
        let nodes = PlayExperienceSyntheticFixtures.classic.replacingOccurrences(of: "\"validationMethod\":1", with: "\"validationMethod\":0")
        transport.responses["/fixture/api/play/nodes"] = .reply(PlayExperienceSyntheticFixtures.envelope(nodes), 200)
        let service = PlayExperienceService(configuration: try APIConfiguration(baseURL: XCTUnwrap(URL(string: "https://example.com/fixture/"))),
            transport: transport, enabled: [.reads, .classicCompletion])
        let store = PlayMemoryCompletionRecovery()
        let model = PlayExperienceCoordinator(scope: .topic(71), service: service, recovery: store,
            pausedStorage: PlayMemoryPausedStorage(), currentSession: { session })
        await model.load()
        let review = try model.review(nodeID: 701, evidence: evidence(5, time: Date().addingTimeInterval(-60)))
        await model.submit(review)
        XCTAssertEqual(model.issue, .invalidAction); XCTAssertFalse(model.unresolved)
        XCTAssertFalse(transport.requests.contains { $0.httpMethod == "POST" })
        let pending = try await store.read(PlayRunStorageKey.make(session: session, scope: .topic(71)))
        XCTAssertNil(pending)
    }
    /// QA-095: a confirmed review that can no longer be sent says so and frees the screen, instead of sitting in review.
    func testRefusedSubmitLeavesReviewWithAVisibleIssue() async throws {
        let session = try PlayExperienceSession(accountID: 9001, epoch: 1, namespace: "synthetic-cn", token: "synthetic")
        let other = try PlayExperienceSession(accountID: 9002, epoch: 1, namespace: "synthetic-cn", token: "synthetic-2")
        final class Box { var session: PlayExperienceSession?; init(_ s: PlayExperienceSession) { session = s } }
        let box = Box(session)
        let transport = PlayRecoveryRecordingTransport()
        let nodes = PlayExperienceSyntheticFixtures.classic.replacingOccurrences(of: "\"validationMethod\":1", with: "\"validationMethod\":0")
        transport.responses["/fixture/api/play/nodes"] = .reply(PlayExperienceSyntheticFixtures.envelope(nodes), 200)
        let service = PlayExperienceService(configuration: try APIConfiguration(baseURL: XCTUnwrap(URL(string: "https://example.com/fixture/"))),
            transport: transport, enabled: [.reads, .classicCompletion])
        let model = PlayExperienceCoordinator(scope: .topic(71), service: service, recovery: PlayMemoryCompletionRecovery(),
            pausedStorage: PlayMemoryPausedStorage(), currentSession: { box.session })
        await model.load()
        let review = try model.review(nodeID: 701, evidence: evidence(5, time: Date()))
        XCTAssertEqual(model.phase, .reviewing)
        box.session = other
        await model.submit(review)
        XCTAssertEqual(model.phase, .ready)
        XCTAssertEqual(model.issue, .staleSession)
        XCTAssertFalse(transport.requests.contains { $0.httpMethod == "POST" })
    }
    func testLegacyUnknownJournalKeepsItsIDAndAbsentMeasurementAfterRestart() throws {
        // Fixed pre-I01 schema fixture, not bytes emitted by the new encoder.
        let fixture = Data(#"{"intent":{"id":"11111111-2222-3333-4444-555555555555","owner":{"namespace":"synthetic-cn","accountID":9001,"role":"player"},"originEpoch":7,"nodeID":701,"evidence":{"location":{"longitude":116.4,"latitude":39.9,"coordinateSystem":"GCJ02"}},"advance":{"actionID":"legacy-route-action","expectedVersion":2},"routeSessionID":22,"gameplayMode":1},"state":"unknown","dispatchProcess":"AAAAAAAA-BBBB-CCCC-DDDD-EEEEEEEEEEEE"}"#.utf8)
        let restored = try JSONDecoder().decode(PlayPendingCompletion.self, from: fixture)
        XCTAssertEqual(restored.state, .unknown)
        XCTAssertEqual(restored.intent.id.uuidString, "11111111-2222-3333-4444-555555555555")
        XCTAssertEqual(restored.intent.advance?.actionID, "legacy-route-action")
        XCTAssertEqual(restored.intent.advance?.expectedVersion, 2)
        XCTAssertEqual(restored.intent.originEpoch, 7); XCTAssertEqual(restored.intent.routeSessionID, 22)
        XCTAssertEqual(restored.intent.owner.accountID, 9001); XCTAssertEqual(restored.intent.owner.namespace, "synthetic-cn")
        XCTAssertEqual(restored.dispatchProcess?.uuidString, "AAAAAAAA-BBBB-CCCC-DDDD-EEEEEEEEEEEE")
        XCTAssertEqual(restored.intent.evidence, evidence(nil, time: nil))
        let req = try api().completionRequest(scope: .topic(71), nodeID: restored.intent.nodeID,
            evidence: restored.intent.evidence, advance: restored.intent.advance, token: "synthetic",
            boundary: restored.intent.id.uuidString)
        // Fixed legacy multipart bytes: no timestamp/accuracy, unchanged ordering,
        // action ID, node/scope and boundary. Do not derive this using the encoder.
        let expected = [
            "--11111111-2222-3333-4444-555555555555",
            "Content-Disposition: form-data; name=\"expectedRouteVersion\"", "", "2",
            "--11111111-2222-3333-4444-555555555555",
            "Content-Disposition: form-data; name=\"latitude\"", "", "39.9",
            "--11111111-2222-3333-4444-555555555555",
            "Content-Disposition: form-data; name=\"longitude\"", "", "116.4",
            "--11111111-2222-3333-4444-555555555555",
            "Content-Disposition: form-data; name=\"nodeId\"", "", "701",
            "--11111111-2222-3333-4444-555555555555",
            "Content-Disposition: form-data; name=\"routeActionId\"", "", "legacy-route-action",
            "--11111111-2222-3333-4444-555555555555",
            "Content-Disposition: form-data; name=\"topicId\"", "", "71",
            "--11111111-2222-3333-4444-555555555555--", ""
        ].joined(separator: "\r\n")
        XCTAssertEqual(req.httpBody, Data(expected.utf8))
        let reopened = try JSONDecoder().decode(PlayPendingCompletion.self, from: JSONEncoder().encode(restored))
        XCTAssertEqual(reopened, restored)
        XCTAssertEqual(try api().completionRequest(scope: .topic(71), nodeID: reopened.intent.nodeID,
            evidence: reopened.intent.evidence, advance: reopened.intent.advance, token: "synthetic",
            boundary: reopened.intent.id.uuidString).httpBody, Data(expected.utf8))
    }
    func testPrefabInvalidMeasurementNeverCreatesPendingArrivalOrPOST() async throws {
        for measurement in [evidence(5, time: Date().addingTimeInterval(-60)), evidence(-1, time: Date()), evidence(nil, time: Date())] {
            let session = try PlayExperienceSession(accountID: 9001, epoch: 1, namespace: "synthetic-prefab", token: "synthetic")
            let transport = PlayRecoveryRecordingTransport()
            let nodes = #"{"topicId":71,"topicName":"预制人生","mode":1,"playable":true,"nodes":[{"nodeId":701,"name":"Synthetic hall","done":false,"arrived":false,"validationMethod":0}]}"#
            transport.responses["/fixture/api/play/nodes"] = .reply(PlayExperienceSyntheticFixtures.envelope(nodes), 200)
            let service = PlayExperienceService(configuration: try APIConfiguration(baseURL: XCTUnwrap(URL(string: "https://example.com/fixture/"))), transport: transport, enabled: [.reads, .classicCompletion])
            let store = PlayPrefabRuntimeStore(storage: PlayLocationJournalMemory())
            let model = PlayPrefabRuntimeCoordinator(scope: .topic(71), service: service, provider: PlayLocationJournalProvider(measurement), store: store, currentSession: { session })
            await model.load(); XCTAssertEqual(model.phase, "ready")
            await model.arriveAndCaptureHallPhoto()
            XCTAssertNil(model.record?.pendingArrivalNodeID)
            XCTAssertNil(try store.load(session: session, scope: .topic(71))?.pendingArrivalNodeID)
            XCTAssertNotEqual(model.phase, "unknown")
            XCTAssertFalse(transport.requests.contains { $0.httpMethod == "POST" })
        }
    }
    func testPrefabPreparationChecksClockOnceBeforeJournalAndKeepsTransportUnknown() async throws {
        let transport = PlayRecoveryRecordingTransport()
        transport.responses["/fixture/api/play/arrive"] = .failure(.unknownResult)
        let service = PlayExperienceService(configuration: try APIConfiguration(baseURL: XCTUnwrap(URL(string: "https://example.com/fixture/"))), transport: transport, enabled: [.classicCompletion])
        var clock = now, checks = 0, pending = false
        do {
            _ = try await service.completePreparingJournal(scope: .topic(71), nodeID: 701, evidence: evidence(81, time: now.addingTimeInterval(-30)), token: "synthetic", measurementNow: { checks += 1; return clock }) {
                pending = true
                clock = self.now.addingTimeInterval(60) // Simulate a slow synchronous durable write.
            }
            XCTFail("Unknown transport must remain unknown")
        } catch { XCTAssertEqual(error as? PlayExperienceError, .unknownResult) }
        XCTAssertEqual(checks, 1); XCTAssertTrue(pending)
        XCTAssertEqual(transport.requests.count, 1)
        XCTAssertTrue(String(decoding: try XCTUnwrap(transport.requests.first?.httpBody), as: UTF8.self).contains("81.0"))
    }
    func testPrefabPreparationFailureDoesNotDispatchOrBypassAuthority() async throws {
        for enabled in [Set<PlayExperienceCapability>(), Set<PlayExperienceCapability>([.classicCompletion])] {
            let transport = PlayRecoveryRecordingTransport()
            let service = PlayExperienceService(configuration: try APIConfiguration(baseURL: XCTUnwrap(URL(string: "https://example.com/fixture/"))), transport: transport, enabled: enabled)
            var writes = 0
            do {
                _ = try await service.completePreparingJournal(scope: .topic(71), nodeID: 701, evidence: evidence(5, time: now), token: "synthetic", measurementNow: { self.now }) {
                    writes += 1; throw PlayExperienceError.persistenceUnavailable
                }
                XCTFail("No dispatch allowed")
            } catch {}
            XCTAssertEqual(writes, enabled.isEmpty ? 0 : 1); XCTAssertTrue(transport.requests.isEmpty)
        }
        let network = PlayExperienceTestTransport { _ in XCTFail("Protected transport must remain blocked"); return (Data(), 200) }
        let guarded = PlayExperienceService(configuration: try APIConfiguration(baseURL: XCTUnwrap(URL(string: "https://example.com/fixture/"))), transport: network, enabled: [.classicCompletion])
        do {
            _ = try await guarded.completePreparingJournal(scope: .topic(71), nodeID: 701, evidence: evidence(5, time: now), token: "synthetic", measurementNow: { self.now }) { XCTFail("Journal must not precede authority gate") }
            XCTFail()
        } catch { XCTAssertEqual(error as? PlayExperienceError, .persistenceUnavailable) }
    }
    func testStaleDirectCompletionNeverReachesTransport() async throws {
        do {
            _ = try await api().complete(scope: .topic(71), nodeID: 701,
                evidence: evidence(5, time: Date().addingTimeInterval(-60)), advance: nil, token: "synthetic")
            XCTFail("Stale new evidence accepted")
        } catch { XCTAssertEqual(error as? APIError, .invalidRequest) }
    }
}

@MainActor private final class PlayLocationJournalMemory: TemplateAuthoringStorage {
    var values: [String: Data] = [:]
    func read(_ key: String) throws -> Data? { values[key] }
    func write(_ data: Data, key: String) throws { values[key] = data }
    func remove(_ key: String) throws { values.removeValue(forKey: key) }
}
@MainActor private final class PlayLocationJournalProvider: PlayDeviceProviding {
    let supported: Set<PlayDeviceKind> = [.location, .photo]
    let evidence: PlayCompletionEvidence
    init(_ evidence: PlayCompletionEvidence) { self.evidence = evidence }
    func capture(_ kind: PlayDeviceKind, context: PlayDeviceContext) async throws -> PlayDeviceOutput {
        guard kind == .location, case .location(let x, let y, let datum, let accuracy, let time, _) = evidence else { throw PlayExperienceError.unsupported }
        return .location(x, y, coordinateSystem: datum, accuracyMeters: accuracy, measuredAt: time)
    }
    func cancel() {}
}

/// I01 / BK-GPS arrive-accuracy matrix through the real service send path. The
/// recording transport stands in for the server; the 80 m verdict below is the
/// frozen PR12 contract text, not a deployed response.
@available(macOS 14.0, *)
@MainActor final class PlayArriveAccuracyContractTests: XCTestCase {
    private let lowAccuracyMessage = "定位精度不足，请到开阔处或扫码完成"
    private func service(_ transport: PlayRecoveryRecordingTransport) throws -> PlayExperienceService {
        .init(configuration: try APIConfiguration(baseURL: XCTUnwrap(URL(string: "https://example.com/fixture/"))),
              transport: transport, enabled: [.classicCompletion])
    }
    private func location(_ accuracy: Double?, time: Date?, system: String = "GCJ02") -> PlayCompletionEvidence {
        .location(longitude: 116.4, latitude: 39.9, coordinateSystem: system, accuracyMeters: accuracy, measuredAt: time)
    }
    private func body(_ request: URLRequest?) throws -> String {
        String(decoding: try XCTUnwrap(request?.httpBody), as: UTF8.self)
    }
    func testMissingAccuracyStaysLegacyAndInsideThresholdIsSentExactly() async throws {
        for accuracy in [nil, 0.0, 30.0, 80.0] as [Double?] {
            let transport = PlayRecoveryRecordingTransport()
            transport.responses["/fixture/api/play/arrive"] = .reply(Data(#"{"code":200,"data":{"nodeId":701}}"#.utf8), 200)
            let receipt = try await service(transport).complete(scope: .topic(71), nodeID: 701,
                evidence: location(accuracy, time: accuracy == nil ? nil : Date()), advance: nil, token: "synthetic")
            XCTAssertEqual(receipt["nodeId"].tolerantInteger, 701)
            XCTAssertEqual(transport.requests.count, 1)
            XCTAssertEqual(transport.requests.first?.url?.path, "/fixture/api/play/arrive")
            let text = try body(transport.requests.first)
            if let accuracy { XCTAssertTrue(text.contains("name=\"accuracy\"\r\n\r\n\(accuracy)\r\n"), text) }
            else { XCTAssertFalse(text.contains("accuracy")) }
            XCTAssertFalse(text.contains("measuredAt")); XCTAssertFalse(text.contains("timestamp"))
        }
    }
    func testOutsideThresholdIsStillSentAndServerVerdictIsARejectionNotUnknown() async throws {
        for accuracy in [80.5, 81.0, 500.0] {
            let transport = PlayRecoveryRecordingTransport()
            let envelope = try JSONSerialization.data(withJSONObject: ["code": 500, "msg": lowAccuracyMessage])
            transport.responses["/fixture/api/play/arrive"] = .reply(envelope, 200)
            do {
                _ = try await service(transport).complete(scope: .topic(71), nodeID: 701, evidence: location(accuracy, time: Date()), advance: nil, token: "synthetic")
                XCTFail("Poor accuracy must reach the server and come back rejected")
            } catch let error as PlayExperienceError {
                XCTAssertEqual(error, .rejected(500, lowAccuracyMessage))
                XCTAssertTrue(PlayArrivalAccuracy.isLowAccuracyRejection(error))
            }
            XCTAssertEqual(transport.requests.count, 1, "No silent retry without accuracy")
            XCTAssertTrue(try body(transport.requests.first).contains("name=\"accuracy\"\r\n\r\n\(accuracy)\r\n"))
        }
    }
    func testInvalidIncompleteStaleAndWGS84EvidenceNeverReachesTransport() async throws {
        let now = Date()
        let rejected: [PlayCompletionEvidence] = [
            location(-1, time: now), location(-0.001, time: now), location(.nan, time: now),
            location(.infinity, time: now), location(-.infinity, time: now),
            location(nil, time: now), location(5, time: nil),
            location(5, time: now.addingTimeInterval(-31)), location(5, time: now.addingTimeInterval(5)),
            location(5, time: now, system: "WGS84")
        ]
        for evidence in rejected {
            let transport = PlayRecoveryRecordingTransport()
            do {
                _ = try await service(transport).complete(scope: .topic(71), nodeID: 701, evidence: evidence, advance: nil, token: "synthetic")
                XCTFail("\(evidence) must fail before dispatch")
            } catch { XCTAssertEqual(error as? APIError, .invalidRequest) }
            XCTAssertTrue(transport.requests.isEmpty)
        }
    }
    func testScanCompletionCarriesNoLocationMetadata() async throws {
        let transport = PlayRecoveryRecordingTransport()
        transport.responses["/fixture/api/play/checkin"] = .reply(Data(#"{"code":200,"data":{"nodeId":701}}"#.utf8), 200)
        _ = try await service(transport).complete(scope: .topic(71), nodeID: 701, evidence: .scan("synthetic-qr"), advance: nil, token: "synthetic")
        let text = try body(transport.requests.first)
        XCTAssertEqual(transport.requests.first?.url?.path, "/fixture/api/play/checkin")
        for field in ["accuracy", "latitude", "longitude", "measuredAt"] { XCTAssertFalse(text.contains(field), field) }
        // A5: the reviewed nodeId is not location metadata; the backend scopes every checkin by it.
        XCTAssertTrue(text.contains("name=\"nodeId\"\r\n\r\n701\r\n"), "nodeId")
    }
    func testProjectionBoundaryKeepsMeasurementOrStaysUnavailable() throws {
        let now = Date(timeIntervalSince1970: 1_800_000_000)
        let point = try XCTUnwrap(RoamCoordinate(latitude: 39.916527, longitude: 116.397128))
        for (accuracy, age) in [(0.0, 0.0), (81.0, 0.0), (100.0, 30.0)] {
            let raw = try RoamDeviceFix(coordinate: point, accuracyMeters: accuracy, measuredAt: now.addingTimeInterval(-age), datum: .wgs84)
            let projected = try RuntimeLocationProjection.gcj02(raw, now: now)
            XCTAssertEqual(projected.datum, .gcj02); XCTAssertNotEqual(projected.coordinate, point)
            XCTAssertEqual(projected.accuracyMeters, accuracy); XCTAssertEqual(projected.measuredAt, raw.measuredAt)
        }
        for (accuracy, age) in [(100.001, 0.0), (5.0, 30.001), (5.0, -30.001)] {
            let raw = try RoamDeviceFix(coordinate: point, accuracyMeters: accuracy, measuredAt: now.addingTimeInterval(-age), datum: .wgs84)
            XCTAssertThrowsError(try RuntimeLocationProjection.gcj02(raw, now: now))
        }
        for accuracy in [-1.0, .nan, .infinity] {
            XCTAssertThrowsError(try RoamDeviceFix(coordinate: point, accuracyMeters: accuracy, measuredAt: now, datum: .wgs84))
        }
    }
    func testAdvisoryLabelNeverTreatsMissingOrInvalidAsLow() {
        for accuracy in [nil, -1, .nan, .infinity, 0, 30, 80] as [Double?] { XCTAssertFalse(PlayArrivalAccuracy.isLow(accuracy), "\(String(describing: accuracy))") }
        for accuracy in [80.001, 81, 500] as [Double] { XCTAssertTrue(PlayArrivalAccuracy.isLow(accuracy)) }
        XCTAssertFalse(PlayArrivalAccuracy.isLowAccuracyRejection(.rejected(500, "还没到这一站附近")))
        XCTAssertFalse(PlayArrivalAccuracy.isLowAccuracyRejection(.rejected(500, nil)))
        XCTAssertFalse(PlayArrivalAccuracy.isLowAccuracyRejection(.unknownResult))
        XCTAssertFalse(PlayArrivalAccuracy.isLowAccuracyRejection(nil))
    }
}
