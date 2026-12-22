#if DEBUG
import CryptoKit
import XCTest
@testable import Questify

@MainActor private final class ChannelCheckpointStorage: ProjectEditDataStorage {
    var rows = [String: Data]()
    var discardWrites = false
    var failReads = false
    func read(_ key: String) throws -> Data? {
        guard !failReads else { throw ProjectEditError.persistenceUnavailable }
        return rows[key]
    }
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
        site.visit?.verifiedUntil = 1_900_000_000_000
        site.visit?.safetyNotice = "远离车道"
        site.visit?.indoorAlternative = "室内查档"
        _ = try journal().save(original, pending: nil, for: site, replacing: nil, now: time)
        XCTAssertEqual(try journal().recover(site, now: time).progress, original)
        site.visit?.verifiedUntil = 1_900_000_001_000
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

    private func kit(_ kind: String, _ cards: [String], id: UUID = UUID(), number: Int = 0) -> StudioChannelState {
        let board = StudioKitBoard(kind: kind, cards: cards, prompt: "观察题板", number: number, challengeId: id)
        return StudioChannelState(roomId: room, revision: 3, scene: 1, game: "kit", prompt: board.prompt,
            options: [], clue: "", waiting: false, finished: false, feedback: nil, field: "", kit: board)
    }

    func testSameRevisionReplacementNeverInheritsKitSelectionOrRequest() async throws {
        let store = try journal(), challenge = UUID()
        let cards = ["秘文一", "秘文二", "秘文三"]
        let original = kit("hiddenObject", cards, id: challenge, number: 1)
        let board = try XCTUnwrap(original.kit)
        let command = StudioRemoteRoute.Answer(teamId: 2, roomId: room, revision: 3, requestId: UUID(),
            answer: try XCTUnwrap(StudioKitProjection.answer(board, values: ["1"])))
        let input = StudioChannelRecovery.Progress(kit: .choice(1))
        for replacement in [kit("hiddenObject", cards, number: 1),
                            kit("hiddenObject", cards, id: challenge, number: 0),
                            kit("hiddenObject", Array(cards.reversed()), id: challenge, number: 1)] {
            _ = try store.save(input, pending: command, for: original, replacing: nil, now: time)
            let restored = try journal().recover(original, now: time)
            XCTAssertEqual(restored.progress, input)
            XCTAssertEqual(try XCTUnwrap(restored.pending).encoded(), try command.encoded())
            for data in backend.rows.values {
                XCTAssertNil(data.range(of: Data(challenge.uuidString.utf8)))
                XCTAssertNil(data.range(of: Data(cards[0].utf8)))
            }
            let new = try journal().recover(replacement, now: time)
            XCTAssertEqual(new.outcome, .changed)
            XCTAssertNil(new.pending)
            XCTAssertNil(new.progress.kit)
        }
        XCTAssertNotEqual(StudioChannelRecovery.Binding(kit("qa", cards, id: challenge)),
                          StudioChannelRecovery.Binding(kit("predict", cards, id: challenge)))
    }

    func testReasoningRestoresLegalPositionsWithoutSubmittingOrRestoringReview() async throws {
        let store = try journal()
        let state = kit("match", ["甲", "乙", "蓝", "红"])
        let board = try XCTUnwrap(state.kit)
        var round = try XCTUnwrap(StudioKitReasoningRound(board: board))
        for i in [1, 2, 0] { round.apply(.select(i)) }
        _ = try store.save(.init(kit: round.checkpoint), pending: nil, for: state, replacing: nil, now: time)
        let saved = try journal().recover(state, now: time)
        XCTAssertNil(saved.pending)
        var resumed = try XCTUnwrap(StudioKitReasoningRound(board: board, restoring: XCTUnwrap(saved.progress.kit)))
        XCTAssertNil(resumed.submission)
        XCTAssertEqual(resumed.pendingLeft, 0)
        resumed.apply(.select(3))
        XCTAssertEqual(resumed.submission, ["3", "2"])
        XCTAssertFalse(StudioKitSelection.reasoning(.init(pairs: [0: 2, 1: 2]), nil).fits(board))

        let compare = try XCTUnwrap(kit("compare", ["甲", "乙", "丙"]).kit)
        var pairing = try XCTUnwrap(StudioKitReasoningRound(board: compare))
        pairing.apply(.select(2))
        pairing.apply(.select(1))
        pairing.apply(.review)
        XCTAssertEqual(pairing.submission, ["1", "2"])
        let editing = try XCTUnwrap(StudioKitReasoningRound(board: compare, restoring: XCTUnwrap(pairing.checkpoint)))
        XCTAssertTrue(editing.canReview)
        XCTAssertNil(editing.submission)
    }

    func testIndexOnlyDraftsSupportMixerAndVisualWithoutPrivateOrTimedInputs() async throws {
        let store = try journal()
        let mixer = kit("mixer", ["甲", "乙", "丙"])
        let partial = StudioChannelRecovery.Progress(kit: .levels([0: 2, 2: 0]))
        _ = try store.save(partial, pending: nil, for: mixer, replacing: nil, now: time)
        XCTAssertEqual(try store.recover(mixer, now: time).progress, partial)
        XCTAssertFalse(StudioChannelRecovery.Progress(kit: .levels([0: 4])).fits(mixer))
        XCTAssertFalse(StudioChannelRecovery.Progress(kit: .levels([3: 1])).fits(mixer))
        for kind in ["note", "diyName", "typeIn", "estimate", "quietHold", "timeWindow", "steps", "scan", "photoCheck"] {
            XCTAssertFalse(StudioChannelRecovery.Progress(kit: .choice(0)).fits(kit(kind, ["甲", "乙"])))
        }
        let puzzle = try XCTUnwrap(kit("jigsaw", ["moon"]).kit)
        var game = try XCTUnwrap(StudioKitVisualGame(board: puzzle))
        game.tapPiece(at: 0)
        game.tapPiece(at: 4)
        let arrangement = try XCTUnwrap(game.checkpoint)
        XCTAssertTrue(arrangement.fits(puzzle))
        var restored = try XCTUnwrap(StudioKitVisualGame(board: puzzle))
        restored.restore(arrangement)
        XCTAssertEqual(restored.order, game.order)
        XCTAssertNil(restored.selectedPiece)
        XCTAssertFalse(StudioKitSelection.tiles(Array(repeating: 2, count: 9)).fits(puzzle))
        let legacy = Data(#"{"order":["甲"],"entry":"","pulses":0,"revealed":false}"#.utf8)
        let old = try JSONDecoder().decode(StudioChannelRecovery.Progress.self, from: legacy)
        XCTAssertNil(old.kit)
        XCTAssertEqual(old.order, ["甲"])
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

    private func damageEvidence(_ store: StudioChannelRecovery) throws -> StudioChannelRecovery.DamagedRecord {
        var evidence: StudioChannelRecovery.DamagedRecord?
        XCTAssertThrowsError(try store.recover(state(), now: time)) {
            evidence = $0 as? StudioChannelRecovery.DamagedRecord
        }
        return try XCTUnwrap(evidence)
    }

    func testDiscardRequiresSameOwnerRoomRevisionSlotAndOnlyRemovesDamagedRecord() async throws {
        let store = try journal()
        _ = try store.save(.init(order: ["秘文一"]), pending: nil, for: state(), replacing: nil, now: time)
        let key = try XCTUnwrap(backend.rows.keys.first { !$0.hasSuffix(".seal") })
        backend.rows[key]?.append(42)
        let other = try journal(account: 2), command = answer()
        _ = try other.save(.init(), pending: command, for: state(), replacing: nil, now: time)
        let original = backend.rows
        let evidence = try damageEvidence(store)
        var differentSlot = state()
        differentSlot.mySlot = 3
        for changed in [state(id: UUID()), state(4), differentSlot, state(options: ["甲", "乙"])] {
            XCTAssertThrowsError(try store.discardDamaged(evidence, verified: changed))
        }
        XCTAssertThrowsError(try other.discardDamaged(evidence, verified: state()))
        XCTAssertTrue(backend.rows == original)
        try store.discardDamaged(evidence, verified: state())
        XCTAssertTrue(backend.rows == original.filter { $0.key != key })
        XCTAssertEqual(try store.recover(state(), now: time).outcome, .none)
        XCTAssertEqual(try other.recover(state(), now: time).pending?.requestId, command.requestId)
        _ = try store.save(.init(order: ["秘文二"]), pending: nil, for: state(), replacing: nil, now: time)
        XCTAssertEqual(try store.recover(state(), now: time).progress.order, ["秘文二"])
    }

    func testDiscardPreservesReadFailuresMissingKeysUnknownSchemasAndConcurrentWrites() async throws {
        let store = try journal(), command = answer()
        _ = try store.save(.init(), pending: command, for: state(), replacing: nil, now: time)
        let key = try XCTUnwrap(backend.rows.keys.first { !$0.hasSuffix(".seal") })
        let secret = try XCTUnwrap(backend.rows[key + ".seal"])
        let valid = backend.rows
        backend.rows[key] = Data([1, 2])
        let evidence = try damageEvidence(store)
        func expectProtected() {
            let before = backend.rows
            XCTAssertThrowsError(try store.recover(state(), now: time)) {
                XCTAssertFalse($0 is StudioChannelRecovery.DamagedRecord)
            }
            XCTAssertThrowsError(try store.discardDamaged(evidence, verified: state()))
            XCTAssertTrue(before == backend.rows)
        }
        backend.failReads = true
        expectProtected()
        backend.failReads = false
        backend.rows[key + ".seal"] = nil
        expectProtected()
        backend.rows[key + ".seal"] = secret
        backend.rows[key]?.append(3)
        XCTAssertThrowsError(try store.discardDamaged(evidence, verified: state()))
        XCTAssertTrue(backend.rows[key] == Data([1, 2, 3]))
        let future = try AES.GCM.seal(Data(#"{"version":2}"#.utf8), using: SymmetricKey(data: secret),
                                      authenticating: Data(key.utf8))
        backend.rows[key] = try XCTUnwrap(future.combined)
        expectProtected()

        // An authenticated record can decode successfully but contain a now-unsupported draft.
        let box = try AES.GCM.SealedBox(combined: XCTUnwrap(valid[key]))
        let material = SymmetricKey(data: secret), scope = Data(key.utf8)
        let data = try AES.GCM.open(box, using: material, authenticating: scope)
        var decoded = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
        decoded["progress"] = ["order": ["旧选项"], "entry": "", "pulses": 0, "revealed": false] as [String: Any]
        let changed = try JSONSerialization.data(withJSONObject: decoded)
        backend.rows[key] = try XCTUnwrap(AES.GCM.seal(changed, using: material, authenticating: scope).combined)
        expectProtected()
        backend.rows = valid
        XCTAssertThrowsError(try store.discardDamaged(evidence, verified: state()))
        XCTAssertEqual(try store.recover(state(), now: time).pending?.requestId, command.requestId)
    }
}
#endif
