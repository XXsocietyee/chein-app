import XCTest
@testable import Questify

@MainActor final class PlayExperiencePresentationMountTests: XCTestCase {
    private final class Owner { var value: PlayExperienceSession? }
    private func make(_ owner: Owner, wire: PlayRecoveryRecordingTransport) throws -> PlayExperienceCoordinator {
        PlayExperienceCoordinator(scope: .activity(41), service: .init(configuration: try APIConfiguration(baseURL: URL(string: "https://example.com/native")!), transport: wire, enabled: [.reads]), recovery: PlayMemoryCompletionRecovery(), pausedStorage: PlayMemoryPausedStorage(), currentSession: { owner.value })
    }
    private func owner() throws -> Owner { let o = Owner(); o.value = try .init(accountID: 7, epoch: 1, namespace: "synthetic", token: "synthetic"); return o }
    func testSameFreeRuntimeReturnAndRefreshPreservePresentationMount() async throws {
        let owner = try owner(), wire = PlayRecoveryRecordingTransport(), mount = PlayExperiencePresentationMount()
        wire.responses["/native/api/play/nodes"] = .reply(PlayExperienceSyntheticFixtures.envelope(PlayExperienceSyntheticFixtures.mode2), 200)
        let model = try make(owner, wire: wire)
        XCTAssertTrue(mount.enter(model)); await model.load(); XCTAssertEqual(model.gameplayMode, .freeExploration)
        let key = PlayExperiencePresentationKey(model: model)
        XCTAssertFalse(mount.enter(model), "Back must not reset presentedMode and destroy the free pack host")
        await model.load()
        XCTAssertEqual(key, PlayExperiencePresentationKey(model: model)); XCTAssertFalse(mount.enter(model))
        XCTAssertEqual(model.gameplayMode, .freeExploration); XCTAssertFalse(model.canManageRun)
        XCTAssertEqual(wire.requests.map { $0.url!.path }, ["/native/api/play/nodes", "/native/api/play/nodes"])
    }
    func testSameSessionReplacementCoordinatorIsNewPresentationOwner() throws {
        let owner = try owner(), wire = PlayRecoveryRecordingTransport(), mount = PlayExperiencePresentationMount()
        let first = try make(owner, wire: wire), second = try make(owner, wire: wire)
        XCTAssertEqual(first.identity, second.identity)
        XCTAssertNotEqual(PlayExperiencePresentationKey(model: first), PlayExperiencePresentationKey(model: second))
        XCTAssertTrue(mount.enter(first)); XCTAssertTrue(mount.enter(second)); XCTAssertFalse(mount.enter(second))
        XCTAssertTrue(wire.requests.isEmpty)
    }
    func testAccountEpochAndGuestTransitionsResetRatherThanBorrowingPriorPack() throws {
        let owner = try owner(), wire = PlayRecoveryRecordingTransport(), mount = PlayExperiencePresentationMount()
        let model = try make(owner, wire: wire)
        XCTAssertTrue(mount.enter(model)); let original = PlayExperiencePresentationKey(model: model)
        owner.value = try .init(accountID: 8, epoch: 2, namespace: "synthetic", token: "synthetic-8")
        XCTAssertNotEqual(original, PlayExperiencePresentationKey(model: model)); XCTAssertTrue(mount.enter(model))
        owner.value = nil; XCTAssertTrue(mount.enter(model)); XCTAssertFalse(mount.enter(model))
        owner.value = try .init(accountID: 7, epoch: 3, namespace: "synthetic", token: "synthetic")
        XCTAssertTrue(mount.enter(model)); XCTAssertNotEqual(original, PlayExperiencePresentationKey(model: model))
        XCTAssertTrue(wire.requests.isEmpty)
    }
    /// G8 tools_popups #8, #9, #14: 游玩工具 reads (本局读数 counts stations, 还有游戏 counts game stations not done).
    func testPlayToolsFactsCountStationsGamesThoughtsAndMusic() throws {
        let json = #"{"topicId":9,"mode":1,"playable":true,"registered":true,"topicAudioUrl":"https://media.test/a.mp3","nodes":[{"nodeId":1,"name":"A","chapterId":8,"done":true,"validationMethod":2},{"nodeId":2,"name":"B","chapterId":8,"done":false,"validationMethod":1},{"nodeId":3,"name":"C","chapterId":8,"done":false,"validationMethod":5}],"chapters":[{"chapterId":8,"name":"Chapter"}]}"#
        let result = try JSONDecoder().decode(PlayNodesResult.self, from: Data(json.utf8))
        let snapshot = try PlaySnapshot(scope: .topic(9), result: result)
        let counts = PlayToolsFacts.stationCounts(snapshot)
        XCTAssertEqual(counts.done, 1)
        XCTAssertEqual(counts.remainingGames, 1, "only the unfinished stop with a game template counts")
        XCTAssertTrue(PlayToolsFacts.musicAvailable(snapshot))
        XCTAssertFalse(PlayToolsFacts.narrationAvailable(extras: [:], stories: [:]))
        let thoughts = PlayToolsFacts.thoughts([
            .object(["key": .string("k"), "name": .string("伏笔"), "progress": .integer(1), "need": .integer(3)]),
            .object(["key": .string("hidden")]),
        ])
        XCTAssertEqual(thoughts.map(\.name), ["伏笔"])
        XCTAssertEqual(thoughts.first?.needed, 3)
    }
}
