import CheinRoute
import XCTest
@testable import Questify

/// Account deletion removes what the studio pages keep on the phone for that account, and nothing of another account.
final class StudioLocalFilesDeletionTests: XCTestCase {
    private var root: URL!

    override func setUpWithError() throws {
        root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: root)
    }

    private func file(_ folder: String, _ account: Int) throws -> URL {
        let directory = root.appendingPathComponent(folder, isDirectory: true).appendingPathComponent(String(account), isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let url = directory.appendingPathComponent("kept.json")
        try Data("{}".utf8).write(to: url)
        return url
    }

    func testOnlyTheDeletedAccountLosesItsFiles() throws {
        let gone = try L18StudioLocalFiles.folders.map { try file($0, 7) }
        let kept = try L18StudioLocalFiles.folders.map { try file($0, 70) }
        L18StudioLocalFiles.accountDeleted(7, root: root)
        for url in gone { XCTAssertFalse(FileManager.default.fileExists(atPath: url.deletingLastPathComponent().path), url.path) }
        for url in kept { XCTAssertTrue(FileManager.default.fileExists(atPath: url.path), url.path) }
    }

    /// The draft store decides the folder name; this fails when the two drift apart.
    func testADraftSavedByTheStoreIsRemoved() throws {
        let store = try Studio2DraftStore(accountID: "7", root: root)
        try store.save(Studio2Draft(id: "a", title: "t"))
        XCTAssertNotNil(try store.load("a"))
        L18StudioLocalFiles.accountDeleted(7, root: root)
        XCTAssertNil(try store.load("a"))
    }
}
