#if canImport(QuestifyCore)
import XCTest
@testable import QuestifyCore

/// r17 L23 (city review c7 reliability) mirrors of the mini program fixes.
final class R17L23ReliabilityTests: XCTestCase {
    override func tearDown() { W8Text.languageOverride = nil; super.tearDown() }

    /// c7-P2-1: a transport failure is "confirming", never "retry" next to "do not resubmit".
    func testTransportUnknownCopyDoesNotAskForARetry() {
        W8Text.languageOverride = "zh-Hans"
        XCTAssertEqual(ChallengePOIWriteOutcome.transportUnknownMessage, "网络不稳，提交结果确认中，先别重复提交")
        XCTAssertFalse(ChallengePOIWriteOutcome.transportUnknownMessage.contains("请重试"))
    }

    /// c7-P2-3: a reading older than 60 s no longer drives distance or the station highlight.
    func testLocationFreshnessUsesSixtySeconds() {
        let now = Date(timeIntervalSince1970: 1_000_000)
        XCTAssertFalse(PlayLocationFreshness.isStale(measuredAt: now.addingTimeInterval(-60), now: now))
        XCTAssertTrue(PlayLocationFreshness.isStale(measuredAt: now.addingTimeInterval(-61), now: now))
        XCTAssertFalse(PlayLocationFreshness.isStale(measuredAt: nil, now: now))
    }

    /// c7-P2-2: English infrastructure text never reaches the player; Chinese business sentences do.
    func testPlayerSafeMessageIsAnAllowlist() {
        for leak in ["Unable to connect to Redis", "No value present", "Cannot parse null string: null", "Required request body is missing", "ORDER_NOT_FOUND"] {
            XCTAssertNil(PlayerSafeMessage.display(leak), leak)
        }
        XCTAssertNil(PlayerSafeMessage.display("java.lang.IllegalStateException: 失败"))
        XCTAssertEqual(PlayerSafeMessage.display(" 活动已结束 "), "活动已结束")
        XCTAssertEqual(PlayerSafeMessage.display("请先完成本站 D20 检定"), "请先完成本站 D20 检定")
        XCTAssertNil(PlayerSafeMessage.display(nil))
    }
}
/// r17 L23 self-check P1: the server keeps a 5 s receipt grace past a timed deadline, so the read at zero can still be
/// RUNNING. The coordinator must read again until the end state arrives, never stay on an expired RUNNING view.
@available(macOS 14.0, *)
@MainActor final class R17L23DeadlineSettleTests: XCTestCase {
    private func view(_ status: String, deadline: Int64, serverNow: Int64) -> Data {
        PlayExperienceSyntheticFixtures.envelope(#"{"sessionId":601,"activityId":41,"topicId":71,"nodeId":701,"ownerType":1,"version":1,"status":"\#(status)","deadlineAt":\#(deadline),"serverNow":\#(serverNow),"config":{}}"#)
    }
    private func make(_ transport: PlayRecoveryRecordingTransport) throws -> (PlayAdvancedCoordinator, PlayExperienceSession) {
        let owner = try PlayExperienceSession(accountID: 9001, epoch: 1, namespace: "synthetic", token: "synthetic")
        let service = PlayExperienceService(configuration: try .init(baseURL: URL(string: "https://example.com/fixture/")!), transport: transport, enabled: [.reads, .advanced])
        return (PlayAdvancedCoordinator(activityID: 41, topicID: 71, nodeID: 701, service: service, currentSession: { owner }), owner)
    }
    private var now: Int64 { Int64(Date().timeIntervalSince1970 * 1000) }
    private let statePath = "/fixture/api/play/advanced/state"

    func testFirstDelayFollowsServerClockAndIgnoresFinishedViews() throws {
        func state(_ status: String, deadline: Int64, serverNow: Int64?) throws -> PlayAdvancedState {
            let clock = serverNow.map { ",\"serverNow\":\($0)" } ?? ""
            return try PlayAdvancedState(JSONDecoder().decode(PlayWireValue.self, from: Data(#"{"sessionId":601,"activityId":41,"topicId":71,"nodeId":701,"version":1,"status":"\#(status)","deadlineAt":\#(deadline)\#(clock)}"#.utf8)), receivedAtMilliseconds: 1_000)
        }
        // Phone clock 30 s slow: server says 20 s left.
        XCTAssertEqual(PlayAdvancedDeadlineCheck.firstDelayMilliseconds(try state("RUNNING", deadline: 50_000, serverNow: 30_000), nowMilliseconds: 1_000), 20_000)
        XCTAssertEqual(PlayAdvancedDeadlineCheck.firstDelayMilliseconds(try state("RUNNING", deadline: 50_000, serverNow: 30_000), nowMilliseconds: 40_000), 0)
        XCTAssertEqual(PlayAdvancedDeadlineCheck.firstDelayMilliseconds(try state("RUNNING", deadline: 50_000, serverNow: nil), nowMilliseconds: 45_000), 5_000, "older backend: device clock, like the mini program")
        XCTAssertNil(PlayAdvancedDeadlineCheck.firstDelayMilliseconds(try state("FAILED", deadline: 50_000, serverNow: 60_000), nowMilliseconds: 1_000))
    }

    func testRunningReadInsideGraceIsReadAgainUntilTheEndState() async throws {
        let transport = PlayRecoveryRecordingTransport()
        let deadline = now - 100
        transport.responses["/fixture/api/play/advanced/start"] = .reply(view("RUNNING", deadline: deadline, serverNow: now), 200)
        transport.queues[statePath] = [.reply(view("RUNNING", deadline: deadline, serverNow: now), 200), .reply(view("FAILED", deadline: deadline, serverNow: now + 6_000), 200)]
        let (model, _) = try make(transport)
        await model.start()
        var sleeps: [Int64] = []
        model.deadlineSleep = { sleeps.append($0) }
        await model.settleDeadline()
        XCTAssertEqual(transport.requests.filter { $0.url?.path == statePath }.count, 2)
        XCTAssertEqual(sleeps, [2_000])
        XCTAssertEqual(model.state?.status, "FAILED")
    }

    func testFailedReadsRetryAtMostThreeTimes() async throws {
        let transport = PlayRecoveryRecordingTransport()
        let deadline = now - 100
        transport.responses["/fixture/api/play/advanced/start"] = .reply(view("RUNNING", deadline: deadline, serverNow: now), 200)
        transport.responses[statePath] = .failure(.unknownResult)
        let (model, _) = try make(transport)
        await model.start()
        var sleeps = 0
        model.deadlineSleep = { _ in sleeps += 1 }
        await model.settleDeadline()
        XCTAssertEqual(transport.requests.filter { $0.url?.path == statePath }.count, 1 + PlayAdvancedDeadlineCheck.maxRetries)
        XCTAssertEqual(sleeps, PlayAdvancedDeadlineCheck.maxRetries)
    }

    func testCancelledWaitDoesNotRead() async throws {
        let transport = PlayRecoveryRecordingTransport()
        transport.responses["/fixture/api/play/advanced/start"] = .reply(view("RUNNING", deadline: now + 60_000, serverNow: now), 200)
        let (model, _) = try make(transport)
        await model.start()
        model.deadlineSleep = { _ in throw CancellationError() }
        await model.settleDeadline()
        XCTAssertTrue(transport.requests.filter { $0.url?.path == statePath }.isEmpty)
    }
}
#endif