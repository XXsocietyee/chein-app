import XCTest
@testable import QuestifyCore

/// r17-L21 (cloud-5 P1-6): city orientation keeps a read-only copy for offline reloads,
/// matching the mini program's `route-offline-cache.js`.
final class R17L21OrientationArchiveTests: XCTestCase {
    private func wire(_ source: String) throws -> PlayWireValue { try JSONDecoder().decode(PlayWireValue.self, from: Data(source.utf8)) }
    private func snapshot(mode: Int, nodes: String, chapters: String) throws -> PlaySnapshot {
        let data = "{\"topicId\":9,\"topicName\":\"Route\",\"mode\":\(mode),\"playable\":true,\"registered\":true,\"nodes\":\(nodes),\"chapters\":\(chapters)}"
        return try PlaySnapshot(scope: .topic(9), result: wire(data).decoded())
    }
    private func owner() throws -> PlayRecoveryOwner {
        PlayRecoveryOwner(session: try .init(accountID: 7, epoch: 1, namespace: "fixture", token: "synthetic-token"))
    }

    func testOrientationArchiveKeepsReachedStopsAndOpenedChaptersOnly() throws {
        let snap = try snapshot(mode: 1,
            nodes: #"[{"nodeId":1,"chapterId":8,"name":"A","storyText":"Seen","done":true},{"nodeId":2,"chapterId":9,"name":"B","storyText":"Not yet","done":false},{"nodeId":3,"chapterId":10,"name":"C","done":false}]"#,
            chapters: #"[{"chapterId":8,"name":"One","description":"First"},{"chapterId":9,"name":"Two","description":"Second"},{"chapterId":10,"name":"Three","description":"Third","chapterLocked":true}]"#)
        let archive = try XCTUnwrap(FreeExplorationStoryArchive(orientationSnapshot: snap, chapterStories: [:], owner: try owner()))
        XCTAssertEqual(archive.places.map(\.id), [1])
        XCTAssertEqual(archive.places.first?.paragraphs, ["Seen"])
        XCTAssertEqual(Set(archive.lockedPlaces.map(\.id)), [2, 3], "unreached stops keep only their names")
        XCTAssertEqual(archive.chapters.map(\.id), [8], "only the first chapter and chapters with a reached stop open")
        XCTAssertFalse(archive.isEmpty)
    }

    func testFreeExplorationIsNotArchivedAsOrientation() throws {
        let snap = try snapshot(mode: 2, nodes: #"[{"nodeId":1,"chapterId":8,"done":true}]"#, chapters: #"[{"chapterId":8,"name":"One"}]"#)
        XCTAssertNil(FreeExplorationStoryArchive(orientationSnapshot: snap, chapterStories: [:], owner: try owner()))
    }

    func testCoordinatorWritesOrientationArchiveAndViewShowsItOffline() throws {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        let coordinator = try String(contentsOf: root.appendingPathComponent("Core/PlayExperienceCoordinator.swift"), encoding: .utf8)
        XCTAssertTrue(coordinator.contains("FreeExplorationStoryArchive(orientationSnapshot: snapshot"))
        let view = try String(contentsOf: root.appendingPathComponent("App/PlayExperienceView.swift"), encoding: .utf8)
        XCTAssertTrue(view.contains("PlayOrientationOfflineArchiveList(model: model)"))
    }

    /// r17 self-check 8: the read-only copy keeps the load-error retry, and the copy is one encrypted slot per run
    /// replaced on every live read (bounded by `PlayEncryptedSlot.limit`), never an append-only cache.
    func testOfflineArchiveKeepsRetryAndStaysBounded() throws {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        let views = try String(contentsOf: root.appendingPathComponent("App/FreeExplorationViews.swift"), encoding: .utf8)
        let list = try XCTUnwrap(views.range(of: "struct PlayOrientationOfflineArchiveList").map { String(views[$0.lowerBound...].prefix(2_000)) })
        XCTAssertTrue(list.contains("Button(\"playx.refresh\")"))
        XCTAssertTrue(list.contains("await model.load()"))
        let recovery = try String(contentsOf: root.appendingPathComponent("Core/PlayDurableRecovery.swift"), encoding: .utf8)
        XCTAssertTrue(recovery.contains("storyArchiveSlot.write(encode(archive), replacing: current)"))
        XCTAssertTrue(recovery.contains("private static let limit = 262_144"))
    }
}
