#if DEBUG
import XCTest
@testable import Questify

@MainActor private final class ChannelCheckpointStorage: ProjectEditDataStorage {
    var rows = [String: Data]()
    var discardWrites = false
    func read(_ key: String) throws -> Data? { rows[key] }
    func write(_ data: Data, key: String) throws { if !discardWrites { rows[key] = data } }
    func remove(_ key: String) throws { rows[key] = nil }
}

@MainActor final class StudioChannelRecoveryTests: XCTestCase {
    private let backend = ChannelCheckpointStorage()
    private let room = UUID()
    private let release = UUID()
    private let time = Date(timeIntervalSince1970: 1_800_000_000)

    private func journal(namespace: String = "TEST-1", host: String = "realm-A", account: Int = 1,
                         team: Int = 2, conversation: Int = 3) throws -> StudioChannelRecovery {
        try .init(namespace: namespace, host: host, account: account, team: team,
                  conversation: conversation, storage: backend)
    }

    private func state(_ revision: Int = 3, scene: Int = 1, id: UUID? = nil,
                       options: [String] = ["秘文一", "秘文二"]) -> StudioChannelState {
        .init(roomId: id ?? room, revision: revision, scene: scene, game: "order",
              prompt: "按顺序", options: options, clue: nil, waiting: false, finished: false,
              feedback: nil, field: nil, mySlot: 2, peers: [.init(slot: 1, role: "A")], signals: [],
              releaseId: release)
    }

    private func answer() -> StudioRemoteRoute.Answer {
        .init(teamId: 2, roomId: room, revision: 3, requestId: UUID(), answer: "秘文二\n秘文一")
    }

    func testRelaunchReadsOnlySameDeploymentOwnerTeamConversationAndOriginalCommandBytes() async throws {
        let first = try journal(), command = answer()
        let progress = StudioChannelRecovery.Progress(order: ["秘文二", "秘文一"])
        let generation = try first.save(progress, pending: command, for: state(), replacing: nil, now: time)
        XCTAssertNotNil(generation)
        for (key, data) in backend.rows {
            XCTAssertFalse(key.contains("TEST-1"))
            XCTAssertFalse(key.contains(command.requestId.uuidString))
            XCTAssertNil(data.range(of: Data("秘文一".utf8)))
            XCTAssertNil(data.range(of: Data(command.requestId.uuidString.utf8)))
        }
        for other in try [journal(namespace: "TEST-2"), journal(host: "realm-B"), journal(account: 2),
                          journal(team: 3), journal(conversation: 4)] {
            XCTAssertEqual(try other.recover(state(), now: time).outcome, .none)
        }
        let rebooted = try journal().recover(state(), now: time.addingTimeInterval(1))
        XCTAssertEqual(rebooted.generation, generation)
        XCTAssertEqual(rebooted.progress, progress)
        XCTAssertEqual(rebooted.outcome, .restored)
        XCTAssertEqual(try XCTUnwrap(rebooted.pending).encoded(), try command.encoded())
        XCTAssertThrowsError(try first.save(progress, pending: answer(), for: state(), replacing: generation, now: time))
    }

    func testOnlyMyReceiptAndAnAdvancedRevisionConfirmSubmission() async throws {
        let first = try journal(), pending = answer()
        _ = try first.save(.init(), pending: pending, for: state(), replacing: nil, now: time)
        var impossible = state()
        impossible.lastAnswerRequestId = pending.requestId
        XCTAssertThrowsError(try first.recover(impossible, now: time))
        XCTAssertThrowsError(try first.recover(state(2), now: time))
        var accepted = state(4, scene: 2)
        accepted.lastAnswerRequestId = pending.requestId
        XCTAssertEqual(try first.recover(accepted, now: time).outcome, .confirmed)
        XCTAssertEqual(try first.recover(accepted, now: time).outcome, .none)
        _ = try first.save(.init(), pending: pending, for: state(), replacing: nil, now: time)
        accepted.lastAnswerRequestId = UUID()
        let advanced = try first.recover(accepted, now: time)
        XCTAssertEqual(advanced.outcome, .changed)
        XCTAssertNil(advanced.pending)
    }

    func testNewRoomVersionSlotQuestionOrExpiryNeverOffersReplay() async throws {
        let store = try journal(), input = answer()
        var otherRelease = state()
        otherRelease.releaseId = UUID()
        var otherSlot = state()
        otherSlot.mySlot = 3
        for changed in [state(id: UUID()), state(scene: 2), otherRelease, otherSlot, state(options: ["甲", "乙"])] {
            _ = try store.save(.init(), pending: input, for: state(), replacing: nil, now: time)
            let result = try store.recover(changed, now: time)
            XCTAssertNil(result.pending)
            XCTAssertEqual(result.outcome, .changed)
        }
        _ = try store.save(.init(), pending: input, for: state(), replacing: nil, now: time)
        XCTAssertEqual(try store.recover(state(), now: time.addingTimeInterval(7200)).outcome, .changed)
    }

    func testSiteInputRequiresSameEvidenceAndBindingRevision() async throws {
        var site = StudioChannelState(roomId: room, revision: 1, scene: 1, game: "field", prompt: "请观察",
            options: nil, clue: "河畔\n测试档案", waiting: false, finished: false, feedback: nil,
            field: "site", releaseId: release)
        site.visit = .init(landmark: "河畔", address: "测试地址", observation: "看线索", alternative: "查档", revision: 1)
        let original = StudioChannelRecovery.Progress(entry: "未完成的文字", field: false)
        _ = try journal().save(original, pending: nil, for: site, replacing: nil, now: time)
        XCTAssertEqual(try journal().recover(site, now: time).progress, original)
        site.visit = .init(landmark: "河畔", address: "测试地址", observation: "看线索", alternative: "查档", revision: 2)
        XCTAssertEqual(try journal().recover(site, now: time).progress, .init())
    }

    func testGestureCheckpointsCannotCompleteOrSubstituteAnotherPuzzle() async throws {
        let shake = StudioChannelState(roomId: room, revision: 1, scene: 1, game: "shake", prompt: "摇一摇",
            options: [], clue: nil, waiting: false, finished: false, feedback: nil, field: nil)
        let scratch = StudioChannelState(roomId: room, revision: 2, scene: 2, game: "scratch", prompt: "揭开",
            options: [], clue: "测试线索", waiting: false, finished: false, feedback: nil, field: nil)
        let store = try journal()
        XCTAssertFalse(StudioChannelRecovery.Progress(pulses: 3).fits(shake))
        XCTAssertFalse(StudioChannelRecovery.Progress(revealed: true).fits(shake))
        XCTAssertFalse(StudioChannelRecovery.Progress(order: ["秘文一", "秘文一"]).fits(state()))
        _ = try store.save(.init(pulses: 2), pending: nil, for: shake, replacing: nil, now: time)
        XCTAssertEqual(try store.recover(shake, now: time).progress.pulses, 2)
        XCTAssertEqual(try store.recover(scratch, now: time).outcome, .none)
        _ = try store.save(.init(revealed: true), pending: nil, for: scratch, replacing: nil, now: time)
        let restored = try store.recover(scratch, now: time)
        XCTAssertTrue(restored.progress.revealed)
        XCTAssertNil(restored.pending)
    }

    func testRejectTamperingLostWritesAndStaleWindowsBeforeDispatch() async throws {
        let store = try journal()
        backend.discardWrites = true
        XCTAssertThrowsError(try store.save(.init(), pending: answer(), for: state(), replacing: nil, now: time))
        backend.discardWrites = false
        let progress = StudioChannelRecovery.Progress(order: ["秘文一"])
        let generation = try store.save(progress, pending: nil, for: state(), replacing: nil, now: time)
        XCTAssertThrowsError(try store.save(.init(), pending: answer(), for: state(), replacing: nil, now: time))
        XCTAssertThrowsError(try store.recover(state(id: UUID()), readStarted: time.addingTimeInterval(-1), now: time))
        XCTAssertEqual(try store.recover(state(), now: time).generation, generation)
        let key = try XCTUnwrap(backend.rows.keys.first { !$0.hasSuffix(".seal") })
        backend.rows[key]?.append(42)
        XCTAssertThrowsError(try store.recover(state(), now: time))
    }
}
#endif
