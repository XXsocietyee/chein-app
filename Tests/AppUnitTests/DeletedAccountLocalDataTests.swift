import CheinRoute
import L09ClubOffice
import XCTest
@testable import Questify

/// Account deletion removes what the new pages keep on the phone for that account, and no files of another account.
@MainActor
final class DeletedAccountLocalDataTests: XCTestCase {
    private func temporaryRoot() throws -> URL {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        addTeardownBlock { try? FileManager.default.removeItem(at: root) }
        return root
    }

    private func suite() throws -> UserDefaults {
        let name = "deleted-account-" + UUID().uuidString
        addTeardownBlock { UserDefaults.standard.removePersistentDomain(forName: name) }
        return try XCTUnwrap(UserDefaults(suiteName: name))
    }

    private func file(_ folder: String, _ account: Int, in root: URL) throws -> URL {
        let directory = root.appendingPathComponent(folder, isDirectory: true).appendingPathComponent(String(account), isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let url = directory.appendingPathComponent("kept.json")
        try Data("{}".utf8).write(to: url)
        return url
    }

    func testOnlyTheDeletedAccountLosesItsFiles() throws {
        let root = try temporaryRoot()
        let gone = try DeletedAccountLocalData.studioFolders.map { try file($0, 7, in: root) }
        let kept = try DeletedAccountLocalData.studioFolders.map { try file($0, 70, in: root) }
        DeletedAccountLocalData.remove(7, root: root, defaults: try suite())
        for url in gone { XCTAssertFalse(FileManager.default.fileExists(atPath: url.deletingLastPathComponent().path), url.path) }
        for url in kept { XCTAssertTrue(FileManager.default.fileExists(atPath: url.path), url.path) }
    }

    /// The draft store decides the folder name; this fails when the two drift apart.
    func testADraftSavedByTheStoreIsRemoved() throws {
        let root = try temporaryRoot()
        let store = try Studio2DraftStore(accountID: "7", root: root)
        try store.save(Studio2Draft(id: "a", title: "t"))
        XCTAssertNotNil(try store.load("a"))
        DeletedAccountLocalData.remove(7, root: root, defaults: try suite())
        XCTAssertNil(try store.load("a"))
    }

    func testWaitingHeadCountsAreRemoved() throws {
        let defaults = try suite(), key = LeadGroupOutboxStore.prefix + "7.1"
        defaults.set(Data("[]".utf8), forKey: key)
        defaults.set(true, forKey: "unrelated")
        DeletedAccountLocalData.remove(7, root: try temporaryRoot(), defaults: defaults)
        XCTAssertNil(defaults.object(forKey: key))
        XCTAssertTrue(defaults.bool(forKey: "unrelated"))
    }

    // MARK: Phone linking closed account 7 and kept account 9

    private func put(_ path: String, _ text: String = "x", in root: URL) throws {
        let url = root.appendingPathComponent(path)
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data(text.utf8).write(to: url)
    }

    private func text(_ path: String, in root: URL) -> String? {
        (try? Data(contentsOf: root.appendingPathComponent(path))).map { String(decoding: $0, as: UTF8.self) }
    }

    func testStoriesOfTheClosedAccountMoveToTheKeptOne() throws {
        let root = try temporaryRoot()
        try Studio2DraftStore(accountID: "7", root: root).save(Studio2Draft(id: "a", title: "雨夜的来信"))
        try put("Studio2Drafts/7/a-media/p.jpg", "picture", in: root)
        try put("Studio2Results/7/a.json", "[]", in: root)
        try put("Studio2Site/7/a/site.json", "{}", in: root)
        try put("Studio2Site/7/a/door.jpg", "door", in: root)
        DeletedAccountLocalData.moveStories(from: 7, to: 9, root: root)
        XCTAssertEqual(try Studio2DraftStore(accountID: "9", root: root).load("a")?.title, "雨夜的来信")
        XCTAssertEqual(text("Studio2Drafts/9/a-media/p.jpg", in: root), "picture")
        XCTAssertEqual(text("Studio2Results/9/a.json", in: root), "[]")
        XCTAssertEqual(text("Studio2Site/9/a/site.json", in: root), "{}")
        XCTAssertEqual(text("Studio2Site/9/a/door.jpg", in: root), "door")
        for name in DeletedAccountLocalData.studioFolders {
            XCTAssertFalse(FileManager.default.fileExists(atPath: root.appendingPathComponent(name + "/7").path), name)
        }
        let site = try root.appendingPathComponent("Studio2Site/9").resourceValues(forKeys: [.isExcludedFromBackupKey])
        XCTAssertEqual(site.isExcludedFromBackup, true)
    }

    func testAStoryWhoseIdIsTakenKeepsBothStories() throws {
        let root = try temporaryRoot()
        let closed = try Studio2DraftStore(accountID: "7", root: root), kept = try Studio2DraftStore(accountID: "9", root: root)
        try closed.save(Studio2Draft(id: "a", title: "closed"))
        try put("Studio2Drafts/7/a-media/p.jpg", "closed picture", in: root)
        try kept.save(Studio2Draft(id: "a", title: "kept"))
        try put("Studio2Drafts/9/a-media/p.jpg", "kept picture", in: root)
        DeletedAccountLocalData.moveStories(from: 7, to: 9, root: root)
        XCTAssertEqual(try kept.load("a")?.title, "kept")
        XCTAssertEqual(text("Studio2Drafts/9/a-media/p.jpg", in: root), "kept picture")
        let names = try FileManager.default.contentsOfDirectory(atPath: root.appendingPathComponent("Studio2Drafts/9").path)
        let fresh = try XCTUnwrap(names.first { $0.hasSuffix(".json") && $0 != "a.json" }).dropLast(5)
        let moved = try XCTUnwrap(try kept.load(String(fresh)))
        XCTAssertEqual(moved.title, "closed"); XCTAssertEqual(moved.id, String(fresh), "the editor saves under the id inside the draft")
        XCTAssertEqual(text("Studio2Drafts/9/\(fresh)-media/p.jpg", in: root), "closed picture")
        XCTAssertNil(try closed.load("a"))
    }

    /// A draft that cannot be read has no new id to save under, so it stays and the other story is not touched.
    func testAnUnreadableStoryWithATakenIdStaysWhereItIs() throws {
        let root = try temporaryRoot()
        try put("Studio2Drafts/7/a.json", "not a draft", in: root)
        try put("Studio2Drafts/9/a.json", "kept", in: root)
        DeletedAccountLocalData.moveStories(from: 7, to: 9, root: root)
        XCTAssertEqual(text("Studio2Drafts/7/a.json", in: root), "not a draft")
        XCTAssertEqual(text("Studio2Drafts/9/a.json", in: root), "kept")
    }

    func testMovingWithNothingOnThePhoneMakesNoFolders() throws {
        let root = try temporaryRoot()
        DeletedAccountLocalData.moveStories(from: 7, to: 9, root: root)
        DeletedAccountLocalData.moveStories(from: 7, to: 7, root: root)
        XCTAssertEqual(try FileManager.default.contentsOfDirectory(atPath: root.path), [])
    }
}
