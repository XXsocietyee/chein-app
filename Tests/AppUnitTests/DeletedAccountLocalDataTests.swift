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
        let chats = NPCChatRecordsAnswer(defaults: defaults)
        chats.save(true, namespace: "cn", accountID: 7)
        DeletedAccountLocalData.remove(7, root: try temporaryRoot(), defaults: defaults)
        XCTAssertNil(chats.last(namespace: "cn", accountID: 7))
        XCTAssertNil(defaults.object(forKey: key))
        XCTAssertTrue(defaults.bool(forKey: "unrelated"))
    }

    /// 账号注销 › 预计执行时间: the page's own form in China time, never the server's raw text.
    func testTheExecutionTimeIsWrittenInChinaTime() {
        XCTAssertEqual(L15SettingsLive.executeAfterText("2027-01-15T16:00:00Z"), "2027-01-16 00:00")
        XCTAssertEqual(L15SettingsLive.executeAfterText("2027-01-15 16:00:00"), "2027-01-15 16:00")
        XCTAssertEqual(L15SettingsLive.executeAfterText("soon"), "—")
    }
}
