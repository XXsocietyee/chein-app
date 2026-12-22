#if canImport(QuestifyCore)
import XCTest
@testable import QuestifyCore

/// QA-097: play/nodes names the special game's recorded state per stop. Decoding is tolerant: anything
/// missing, null or unknown is "not told" and never fails the read.
final class QA097AdvancedRecordedStateDecodingTests: XCTestCase {
    private func node(_ extra: String) throws -> PlayNode {
        let json = "{\"nodeId\":701" + extra + "}"
        return try JSONDecoder().decode(PlayNode.self, from: Data(json.utf8))
    }

    func testEachStateValueDecodes() throws {
        let cases: [(String, PlayAdvancedGameState)] = [
            ("NOT_STARTED", .notStarted), ("STARTED", .started), ("COMPLETED", .completed),
            ("FAILED", .failed), ("TIMED_OUT", .timedOut),
        ]
        for (raw, expected) in cases {
            let decoded = try node(",\"advancedGameState\":\"\(raw)\",\"advancedGameSessionId\":601")
            XCTAssertEqual(decoded.advancedGameState, expected, raw)
            XCTAssertEqual(decoded.advancedGameSessionID, 601, raw)
        }
    }

    func testMissingFieldsAreNotTold() throws {
        let decoded = try node("")
        XCTAssertNil(decoded.advancedGameState)
        XCTAssertNil(decoded.advancedGameSessionID)
        XCTAssertNil(decoded.recordedAdvancedSessionID)
    }

    func testNullFieldsAreNotTold() throws {
        let decoded = try node(",\"advancedGameState\":null,\"advancedGameSessionId\":null")
        XCTAssertNil(decoded.advancedGameState)
        XCTAssertNil(decoded.advancedGameSessionID)
        XCTAssertNil(decoded.recordedAdvancedSessionID)
    }

    func testUnknownOrMalformedValuesAreNotToldAndKeepTheNode() throws {
        let decoded = try node(",\"name\":\"站\",\"advancedGameState\":\"PAUSED\",\"advancedGameSessionId\":\"abc\"")
        XCTAssertEqual(decoded.id, 701)
        XCTAssertEqual(decoded.name, "站")
        XCTAssertNil(decoded.advancedGameState)
        XCTAssertNil(decoded.advancedGameSessionID)
        let wrongTypes = try node(",\"advancedGameState\":3,\"advancedGameSessionId\":{\"id\":1}")
        XCTAssertNil(wrongTypes.advancedGameState)
        XCTAssertNil(wrongTypes.advancedGameSessionID)
        let notPositive = try node(",\"advancedGameState\":\"COMPLETED\",\"advancedGameSessionId\":0")
        XCTAssertNil(notPositive.advancedGameSessionID)
        XCTAssertNil(notPositive.recordedAdvancedSessionID)
    }

    func testListWithOneBadStopStillDecodes() throws {
        let json = #"[{"nodeId":1,"advancedGameState":"WHATEVER"},{"nodeId":2,"advancedGameState":"COMPLETED","advancedGameSessionId":"602"}]"#
        let nodes = try JSONDecoder().decode([PlayNode].self, from: Data(json.utf8))
        XCTAssertEqual(nodes.count, 2)
        XCTAssertNil(nodes[0].advancedGameState)
        XCTAssertEqual(nodes[1].recordedAdvancedSessionID, 602)
    }

    func testOnlyARecordedStateNamesASessionToRead() throws {
        XCTAssertNil(try node(",\"advancedGameState\":\"NOT_STARTED\",\"advancedGameSessionId\":601").recordedAdvancedSessionID)
        XCTAssertNil(try node(",\"advancedGameSessionId\":601").recordedAdvancedSessionID, "id without a state is not told")
        XCTAssertNil(try node(",\"advancedGameState\":\"STARTED\"").recordedAdvancedSessionID)
        XCTAssertEqual(try node(",\"advancedGameState\":\" started \",\"advancedGameSessionId\":601").recordedAdvancedSessionID, 601)
    }
}

/// QA-097: the stop page reads the recorded session back through the existing state read. Never start.
@available(macOS 14.0, *)
@MainActor final class QA097AdvancedRecordedRestoreTests: XCTestCase {
    private let statePath = "/fixture/api/play/advanced/state"
    private let startPath = "/fixture/api/play/advanced/start"

    private func view(_ status: String, readyForBase: Bool, nodeID: Int = 701) -> Data {
        let ready = readyForBase ? "true" : "false"
        return PlayExperienceSyntheticFixtures.envelope(#"{"sessionId":601,"activityId":41,"topicId":71,"nodeId":\#(nodeID),"ownerType":1,"version":3,"status":"\#(status)","readyForBase":\#(ready),"config":{}}"#)
    }

    private func make(_ transport: PlayRecoveryRecordingTransport, recovery: (any PlayAdvancedRecovery)? = nil) throws -> PlayAdvancedCoordinator {
        let owner = try PlayExperienceSession(accountID: 9001, epoch: 1, namespace: "synthetic", token: "synthetic")
        let service = PlayExperienceService(configuration: try .init(baseURL: URL(string: "https://example.com/fixture/")!),
                                            transport: transport, enabled: [.reads, .advanced])
        return PlayAdvancedCoordinator(activityID: 41, topicID: 71, nodeID: 701, service: service, recovery: recovery, currentSession: { owner })
    }

    private func count(_ transport: PlayRecoveryRecordingTransport, _ path: String) -> Int {
        transport.requests.filter { $0.url?.path == path }.count
    }

    func testNotStartedOrNotToldSendsNoRequest() async throws {
        let transport = PlayRecoveryRecordingTransport()
        transport.responses[statePath] = .reply(view("COMPLETED", readyForBase: true), 200)
        let model = try make(transport)
        let notStarted = try JSONDecoder().decode(PlayNode.self, from: Data(#"{"nodeId":701,"advancedGameState":"NOT_STARTED"}"#.utf8))
        let notTold = try JSONDecoder().decode(PlayNode.self, from: Data(#"{"nodeId":701}"#.utf8))
        let first = await model.restoreRecorded(sessionID: notStarted.recordedAdvancedSessionID)
        let second = await model.restoreRecorded(sessionID: notTold.recordedAdvancedSessionID)
        XCTAssertNil(first)
        XCTAssertNil(second)
        XCTAssertTrue(transport.requests.isEmpty)
        XCTAssertEqual(model.phase, "idle")
        XCTAssertNil(model.state)
    }

    func testCompletedReadsStateOnceAndNeverStarts() async throws {
        let transport = PlayRecoveryRecordingTransport()
        transport.responses[statePath] = .reply(view("COMPLETED", readyForBase: true), 200)
        transport.responses[startPath] = .reply(view("COMPLETED", readyForBase: true), 200)
        let model = try make(transport)
        let restored = await model.restoreRecorded(sessionID: 601)
        XCTAssertEqual(count(transport, statePath), 1)
        XCTAssertEqual(count(transport, startPath), 0)
        XCTAssertEqual(transport.requests.count, 1)
        XCTAssertEqual(transport.requests.first?.httpMethod ?? "GET", "GET")
        XCTAssertEqual(transport.requests.first?.url?.query, "sessionId=601")
        XCTAssertEqual(model.state?.status, "COMPLETED")
        XCTAssertEqual(model.phase, "ready")
        XCTAssertNil(model.issue)
        XCTAssertTrue(PlayAdvancedRecordedRestore.opensBaseTask(told: .completed, restored: restored))
        // Already showing a state: a second open does not read again.
        _ = await model.restoreRecorded(sessionID: 601)
        XCTAssertEqual(count(transport, statePath), 1)
    }

    func testStartedContinuesTheRunningGame() async throws {
        let transport = PlayRecoveryRecordingTransport()
        transport.responses[statePath] = .reply(view("RUNNING", readyForBase: false), 200)
        let model = try make(transport)
        let restored = await model.restoreRecorded(sessionID: 601)
        XCTAssertEqual(model.state?.status, "RUNNING")
        XCTAssertEqual(model.phase, "ready")
        XCTAssertTrue(model.canInteract)
        XCTAssertEqual(count(transport, startPath), 0)
        XCTAssertFalse(PlayAdvancedRecordedRestore.opensBaseTask(told: .started, restored: restored))
    }

    func testFailedAndTimedOutShowTheRecordedResult() async throws {
        for status in ["FAILED", "EXPIRED"] {
            let transport = PlayRecoveryRecordingTransport()
            transport.responses[statePath] = .reply(view(status, readyForBase: false), 200)
            let model = try make(transport)
            let restored = await model.restoreRecorded(sessionID: 601)
            XCTAssertEqual(model.state?.status, status)
            XCTAssertEqual(model.phase, "ready", status)
            XCTAssertEqual(count(transport, startPath), 0, status)
            XCTAssertFalse(PlayAdvancedRecordedRestore.opensBaseTask(told: status == "FAILED" ? .failed : .timedOut, restored: restored))
        }
    }

    func testCompletedWithoutReadyForBaseKeepsThePlainQuestionClosed() async throws {
        let transport = PlayRecoveryRecordingTransport()
        transport.responses[statePath] = .reply(view("COMPLETED", readyForBase: false), 200)
        let model = try make(transport)
        let restored = await model.restoreRecorded(sessionID: 601)
        XCTAssertNotNil(restored)
        XCTAssertFalse(PlayAdvancedRecordedRestore.opensBaseTask(told: .completed, restored: restored))
        XCTAssertFalse(PlayAdvancedRecordedRestore.opensBaseTask(told: .completed, restored: nil))
    }

    func testFailedReadFallsBackToTodaysStartScreen() async throws {
        let transport = PlayRecoveryRecordingTransport()
        transport.responses[statePath] = .failure(.unknownResult)
        transport.responses[startPath] = .reply(view("RUNNING", readyForBase: false), 200)
        let model = try make(transport)
        let restored = await model.restoreRecorded(sessionID: 601)
        XCTAssertNil(restored)
        XCTAssertNil(model.state)
        XCTAssertNil(model.issue, "a failed read is not an error page")
        XCTAssertEqual(model.phase, "idle")
        XCTAssertFalse(model.startOutcomeUnknown)
        XCTAssertEqual(count(transport, startPath), 0)
        // Today's way in still works.
        await model.start()
        XCTAssertEqual(count(transport, startPath), 1)
        XCTAssertEqual(model.state?.status, "RUNNING")
    }

    func testReadForAnotherStopFallsBack() async throws {
        let transport = PlayRecoveryRecordingTransport()
        transport.responses[statePath] = .reply(view("COMPLETED", readyForBase: true, nodeID: 702), 200)
        let model = try make(transport)
        let restored = await model.restoreRecorded(sessionID: 601)
        XCTAssertNil(restored)
        XCTAssertNil(model.state)
        XCTAssertNil(model.issue)
        XCTAssertEqual(model.phase, "idle")
    }

    func testUnreadableRecoveryStoreKeepsPrecedenceAndSendsNothing() async throws {
        let transport = PlayRecoveryRecordingTransport()
        transport.responses[statePath] = .reply(view("COMPLETED", readyForBase: true), 200)
        let model = try make(transport, recovery: PlayUnavailableAdvancedRecovery())
        let restored = await model.restoreRecorded(sessionID: 601)
        XCTAssertNil(restored)
        XCTAssertTrue(transport.requests.isEmpty)
        XCTAssertEqual(model.phase, "idle")
    }
}
#endif
