import XCTest
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
@testable import QuestifyCore

@available(macOS 14.0, *)
@MainActor final class PlayReadCapabilityTests: XCTestCase {
    /// L33: underpass / metro — a reload that cannot reach the server keeps the last good read, read-only.
    func testOfflineReloadKeepsLastGoodReadReadOnlyUntilReadbackSucceeds() async throws {
        let wire = PlayReadCapabilityWire()
        let service = PlayExperienceService(configuration: try APIConfiguration(baseURL: URL(string: "https://example.test/native")!),
            transport: wire, enabled: [.reads, .hints])
        let session = try PlayExperienceSession(accountID: 7, epoch: 1, namespace: "synthetic", token: "synthetic")
        let model = PlayExperienceCoordinator(scope: .activity(41), service: service,
            recovery: PlayMemoryCompletionRecovery(), pausedStorage: PlayMemoryPausedStorage(), currentSession: { session })
        await model.load(); let good = try XCTUnwrap(model.snapshot); XCTAssertTrue(model.canWrite); XCTAssertFalse(model.showsLastGoodRead)
        for code in [URLError.Code.notConnectedToInternet, .timedOut, .networkConnectionLost] {
            wire.failure = URLError(code)
            await model.load()
            XCTAssertEqual(model.snapshot, good); XCTAssertTrue(model.showsLastGoodRead); XCTAssertTrue(model.lastGoodReadOffline)
            XCTAssertEqual(model.phase, .failed); XCTAssertFalse(model.canWrite); XCTAssertFalse(model.hasCurrentMediaSnapshot)
        }
        wire.failure = URLError(.badServerResponse)   // not a connectivity failure: kept too, with another reason
        await model.load(); XCTAssertEqual(model.snapshot, good); XCTAssertTrue(model.showsLastGoodRead); XCTAssertFalse(model.lastGoodReadOffline)
        XCTAssertFalse(model.canWrite); XCTAssertFalse(model.hasCurrentMediaSnapshot); XCTAssertNotNil(model.issue)
        wire.failure = nil; wire.refusal = 403   // the server refused the run: its content goes at once
        await model.load(); XCTAssertNil(model.snapshot); XCTAssertFalse(model.showsLastGoodRead)
        wire.refusal = nil; wire.failure = URLError(.notConnectedToInternet)   // nothing good to keep after a refusal
        await model.load(); XCTAssertNil(model.snapshot); XCTAssertFalse(model.showsLastGoodRead)
        wire.failure = nil
        await model.load(); XCTAssertEqual(model.phase, .ready); XCTAssertTrue(model.canWrite); XCTAssertFalse(model.showsLastGoodRead)
        let writes = wire.requests.filter { $0.httpMethod != "GET" }
        XCTAssertTrue(writes.isEmpty, "an offline reload never sends or replays a write")
    }
    /// games-1226 J: the map and the open stop sheet hang on this snapshot, so a refresh must not take it away.
    func testSameRunStaysOnScreenWhileItIsReadAgain() async throws {
        let wire = PlayReadCapabilityWire()
        let session = try PlayExperienceSession(accountID: 7, epoch: 1, namespace: "synthetic", token: "synthetic")
        let model = try coordinator(wire, current: { session })
        await model.load(); let good = try XCTUnwrap(model.snapshot)
        let oldContext = try XCTUnwrap(model.interactionContext)
        var checked = 0
        wire.onSend = {
            checked += 1
            XCTAssertEqual(model.snapshot, good); XCTAssertTrue(model.isRereading); XCTAssertTrue(model.hasDisplayableRun)
            XCTAssertFalse(model.canWrite); XCTAssertFalse(model.hasCurrentMediaSnapshot); XCTAssertNil(model.interactionContext)
        }
        await model.load()
        XCTAssertEqual(checked, 1); XCTAssertEqual(model.phase, .ready); XCTAssertFalse(model.isRereading)
        XCTAssertNotEqual(model.interactionContext, oldContext, "a reload still retires every earlier context")
    }
    func testAnotherAccountOrAClosedRunClearsAtOnce() async throws {
        let wire = PlayReadCapabilityWire()
        var current: PlayExperienceSession? = try PlayExperienceSession(accountID: 7, epoch: 1, namespace: "synthetic", token: "synthetic")
        let other = try PlayExperienceSession(accountID: 8, epoch: 2, namespace: "synthetic", token: "synthetic-other")
        let model = try coordinator(wire, current: { current })
        await model.load(); XCTAssertNotNil(model.snapshot)
        // Another account before the reload: nothing of the first one is shown, not even while the new read runs.
        current = other; XCTAssertNil(model.snapshot)
        wire.onSend = { XCTAssertNil(model.snapshot); XCTAssertFalse(model.hasDisplayableRun) }
        wire.failure = URLError(.notConnectedToInternet)
        await model.load(); XCTAssertNil(model.snapshot); XCTAssertFalse(model.showsLastGoodRead); XCTAssertTrue(model.extras.isEmpty)
        // Another account while the reload runs.
        wire.failure = nil; wire.onSend = nil
        await model.load(); XCTAssertNotNil(model.snapshot)
        wire.onSend = { current = nil; XCTAssertNil(model.snapshot) }
        await model.load(); XCTAssertNil(model.snapshot); XCTAssertFalse(model.hasDisplayableRun)
        // A closed run.
        wire.onSend = nil; current = other
        await model.load(); XCTAssertNotNil(model.snapshot)
        model.invalidate(); XCTAssertNil(model.snapshot); XCTAssertFalse(model.hasDisplayableRun)
    }
    /// 再玩一次: the finished run leaves the screen at once and the usual read brings the new one.
    func testANewRunClearsTheOldOneBeforeItsReadAnswers() async throws {
        let wire = PlayReadCapabilityWire()
        let session = try PlayExperienceSession(accountID: 7, epoch: 1, namespace: "synthetic", token: "synthetic")
        let model = try coordinator(wire, current: { session })
        await model.load(); XCTAssertNotNil(model.snapshot)
        wire.onSend = { XCTAssertNil(model.snapshot); XCTAssertFalse(model.hasDisplayableRun); XCTAssertTrue(model.extras.isEmpty) }
        await model.loadNewRun()
        XCTAssertEqual(model.phase, .ready); XCTAssertNotNil(model.snapshot)
        XCTAssertTrue(wire.requests.allSatisfy { $0.httpMethod == "GET" }); XCTAssertEqual(wire.requests.count, 2)
        wire.failure = URLError(.timedOut)
        await model.loadNewRun(); XCTAssertNil(model.snapshot); XCTAssertFalse(model.showsLastGoodRead)
    }
    /// An unsettled submission keeps phase `.unknown` through a failed readback; the kept read must not pass for a current one.
    func testKeptReadWithAnUnsettledSubmissionIsNotACurrentRead() async throws {
        let wire = PlayReadCapabilityWire(); wire.branch = true
        let session = try PlayExperienceSession(accountID: 7, epoch: 1, namespace: "synthetic", token: "synthetic")
        let recovery = PlayMemoryCompletionRecovery()
        let review = PlayCompletionReview(nodeID: 701, evidence: .answer("synthetic"),
            advance: try .init(actionID: "original-action", expectedVersion: 2), session: session, generation: 1, routeSessionID: 501)
        let key = PlayRunStorageKey.make(session: session, scope: .activity(41))
        let prepared = try await recovery.prepare(.init(review: review), key: key)
        let dispatching = try await recovery.transition(prepared, to: .dispatching, key: key)
        _ = try await recovery.transition(dispatching, to: .unknown, key: key)
        let model = try coordinator(wire, recovery: recovery, current: { session })
        await model.load(); XCTAssertEqual(model.phase, .unknown); XCTAssertTrue(model.hasCurrentMediaSnapshot)
        wire.failure = URLError(.timedOut)
        await model.load()
        XCTAssertNotNil(model.snapshot); XCTAssertTrue(model.showsLastGoodRead); XCTAssertEqual(model.phase, .unknown)
        XCTAssertFalse(model.hasCurrentMediaSnapshot); XCTAssertFalse(model.canWrite); XCTAssertFalse(model.canRetryExactBranch)
    }
    private func coordinator(_ wire: PlayReadCapabilityWire, recovery: PlayMemoryCompletionRecovery? = nil,
                             current: @escaping () -> PlayExperienceSession?) throws -> PlayExperienceCoordinator {
        let service = PlayExperienceService(configuration: try APIConfiguration(baseURL: URL(string: "https://example.test/native")!),
            transport: wire, enabled: [.reads, .hints])
        return PlayExperienceCoordinator(scope: .activity(41), service: service, recovery: recovery ?? PlayMemoryCompletionRecovery(),
            pausedStorage: PlayMemoryPausedStorage(), currentSession: current)
    }
    func testReadOnlyReadySnapshotCannotEnableCompletionControls() async throws {
        let wire = PlayReadCapabilityWire()
        let service = PlayExperienceService(configuration: try APIConfiguration(baseURL: URL(string: "https://example.test/native")!),
            transport: wire, enabled: [.reads])
        let session = try PlayExperienceSession(accountID: 7, epoch: 1, namespace: "synthetic", token: "synthetic")
        let model = PlayExperienceCoordinator(scope: .activity(41), service: service,
            recovery: PlayMemoryCompletionRecovery(), pausedStorage: PlayMemoryPausedStorage(), currentSession: { session })
        await model.load()
        XCTAssertEqual(model.phase, .ready); XCTAssertNotNil(model.snapshot); XCTAssertTrue(model.available)
        XCTAssertFalse(model.canWrite)
        XCTAssertThrowsError(try model.review(nodeID: 701, evidence: .answer("synthetic")))
        XCTAssertEqual(wire.requests.count, 1)
    }

    func testReadOnlyRunActionsDoNotReadOrMutatePauseStorage() async throws {
        let wire = PlayReadCapabilityWire(), storage = PlayReadPauseRecorder()
        let session = try PlayExperienceSession(accountID: 7, epoch: 1, namespace: "synthetic", token: "synthetic")
        let service = PlayExperienceService(configuration: try APIConfiguration(baseURL: URL(string: "https://example.test/native")!), transport: wire, enabled: [.reads])
        let model = PlayExperienceCoordinator(scope: .activity(41), service: service,
            recovery: PlayMemoryCompletionRecovery(), pausedStorage: storage, currentSession: { session })
        await model.load(); XCTAssertFalse(model.canManageRun)
        model.startRun(now: 10); await model.pauseRun(now: 20, savedAt: 100)
        await model.endRun(now: 30, savedAt: 200); await model.restoreRun()
        XCTAssertEqual(model.clock.phase, .idle); XCTAssertEqual(storage.accesses, 0)
        XCTAssertFalse(model.remoteRunSaveFailed); XCTAssertEqual(wire.requests.count, 1)
    }
    func testHintGrantCannotReviewOrRetryClassicCompletion() async throws {
        let wire = PlayReadCapabilityWire()
        let session = try PlayExperienceSession(accountID: 7, epoch: 1, namespace: "synthetic", token: "synthetic")
        let service = PlayExperienceService(configuration: try APIConfiguration(baseURL: URL(string: "https://example.test/native")!), transport: wire, enabled: [.reads, .hints])
        let model = PlayExperienceCoordinator(scope: .activity(41), service: service,
            recovery: PlayMemoryCompletionRecovery(), pausedStorage: PlayMemoryPausedStorage(), currentSession: { session })
        await model.load(); XCTAssertTrue(model.canWrite)
        XCTAssertThrowsError(try model.review(nodeID: 701, evidence: .answer("synthetic")))
        XCTAssertFalse(model.canRetryExactBranch); await model.retryExactBranchAfterReadback()
        XCTAssertEqual(wire.requests.count, 1)
    }
    func testReadOnlyPendingBranchCannotEnableOrDispatchRetry() async throws {
        let wire = PlayReadCapabilityWire(); wire.branch = true
        let session = try PlayExperienceSession(accountID: 7, epoch: 1, namespace: "synthetic", token: "synthetic")
        let recovery = PlayMemoryCompletionRecovery()
        let review = PlayCompletionReview(nodeID: 701, evidence: .answer("synthetic"),
            advance: try .init(actionID: "original-action", expectedVersion: 2), session: session, generation: 1, routeSessionID: 501)
        let key = PlayRunStorageKey.make(session: session, scope: .activity(41))
        let prepared = try await recovery.prepare(.init(review: review), key: key)
        let dispatching = try await recovery.transition(prepared, to: .dispatching, key: key)
        let pending = try await recovery.transition(dispatching, to: .unknown, key: key)
        let service = PlayExperienceService(configuration: try APIConfiguration(baseURL: URL(string: "https://example.test/native")!), transport: wire, enabled: [.reads])
        let model = PlayExperienceCoordinator(scope: .activity(41), service: service,
            recovery: recovery, pausedStorage: PlayMemoryPausedStorage(), currentSession: { session })
        await model.load(); XCTAssertTrue(model.unresolved); XCTAssertEqual(model.phase, .unknown)
        XCTAssertFalse(model.canRetryExactBranch); await model.retryExactBranchAfterReadback()
        XCTAssertEqual(wire.requests.count, 2); XCTAssertTrue(model.unresolved)
        let retained = try await recovery.read(key)
        XCTAssertNotNil(retained)
        XCTAssertEqual(retained, pending)
    }
    func testServerSpectatorMarkerDoesNotGrantRegistrationOrCompletion() throws {
        for spectator in [false, true] {
            let raw = "{\"topicId\":71,\"registered\":false,\"leadSpectator\":\(spectator),\"playable\":true,\"nodes\":[{\"nodeId\":701,\"done\":false}]}"
            let result = try JSONDecoder().decode(PlayNodesResult.self, from: Data(raw.utf8))
            let snapshot = try PlaySnapshot(scope: .activity(41), result: result)
            XCTAssertEqual(result.leadSpectator, spectator); XCTAssertEqual(result.registered, false)
            // mp-journey r3 2aa6e0341 (MP play/index loadData): a lead spectator (运营身份) is not stopped by 未报名,
            // but the marker still grants no registration and no answer/completion (asserted below).
            XCTAssertEqual(snapshot.availability == .registrationRequired, !spectator)
            XCTAssertThrowsError(try snapshot.validateAnswer(nodeID: 701, answer: "synthetic"))
        }
    }
}
@MainActor private final class PlayReadPauseRecorder: PlayPausedStorage {
    var accesses = 0
    private let storage = PlayMemoryPausedStorage()
    func read(key: String) async throws -> PlayPausedStorageSnapshot {
        accesses += 1
        return try await storage.read(key: key)
    }
    func write(_ value: PlayPausedSnapshot, replacing snapshot: PlayPausedStorageSnapshot, key: String) async throws -> PlayPausedStorageSnapshot {
        accesses += 1
        return try await storage.write(value, replacing: snapshot, key: key)
    }
}
@MainActor private final class PlayReadCapabilityWire: HTTPTransport {
    var requests: [URLRequest] = []
    var branch = false
    var failure: URLError?
    /// Business code of a refused read.
    var refusal: Int?
    /// Runs while a read is under way.
    var onSend: (() -> Void)?
    func send(_ request: URLRequest) async throws -> (Data, Int) {
        requests.append(request)
        onSend?()
        if let refusal { return (Data(#"{"code":\#(refusal),"msg":"refused"}"#.utf8), 200) }
        if let failure { throw failure }
        let body = branch ? (request.url?.lastPathComponent == "route-state" ? PlayExperienceSyntheticFixtures.route : PlayExperienceSyntheticFixtures.branch) : PlayExperienceSyntheticFixtures.classic
        return (PlayExperienceSyntheticFixtures.envelope(body), 200)
    }
}
