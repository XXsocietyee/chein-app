import XCTest
@testable import QuestifyCore

final class JoinedAccountLocalWorkTests: XCTestCase {
    private var root: URL!
    override func setUpWithError() throws { root = FileManager.default.temporaryDirectory.appendingPathComponent("joined-" + UUID().uuidString) }
    override func tearDownWithError() throws { try? FileManager.default.removeItem(at: root) }

    private func put(_ path: String, _ text: String) throws {
        let url = root.appendingPathComponent(path)
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data(text.utf8).write(to: url)
    }
    private func text(_ path: String) -> String? { try? String(contentsOf: root.appendingPathComponent(path), encoding: .utf8) }
    private func id(_ path: String) throws -> String? {
        let object = try JSONSerialization.jsonObject(with: Data(contentsOf: root.appendingPathComponent(path))) as? [String: Any]
        return object?["id"] as? String
    }

    func testEveryKindOfUnsentWorkFollowsTheKeptAccount() throws {
        try put("Studio2Drafts/7/a.json", #"{"id":"a"}"#); try put("Studio2Drafts/7/a-media/p.jpg", "picture")
        try put("Studio2Results/7/a.json", "[1]"); try put("Studio2Site/7/a/site.json", "site"); try put("Studio2Drafts/8/z.json", "other member")
        XCTAssertTrue(JoinedAccountLocalWork.move(from: 7, to: 9, root: root))
        XCTAssertEqual(text("Studio2Drafts/9/a.json"), #"{"id":"a"}"#); XCTAssertEqual(text("Studio2Drafts/9/a-media/p.jpg"), "picture")
        XCTAssertEqual(text("Studio2Results/9/a.json"), "[1]"); XCTAssertEqual(text("Studio2Site/9/a/site.json"), "site")
        XCTAssertNil(text("Studio2Drafts/7/a.json")); XCTAssertEqual(text("Studio2Drafts/8/z.json"), "other member")
    }

    func testATakenNameKeepsBothAndKeepsOneDraftTogether() throws {
        try put("Studio2Drafts/7/a.json", #"{"id":"a","title":"old"}"#); try put("Studio2Drafts/7/a-media/p.jpg", "old picture")
        try put("Studio2Results/7/a.json", "[7]"); try put("Studio2Site/7/a/site.json", "old site")
        try put("Studio2Drafts/9/a.json", #"{"id":"a","title":"kept"}"#); try put("Studio2Drafts/9/a-7.json", "taken too")
        XCTAssertTrue(JoinedAccountLocalWork.move(from: 7, to: 9, root: root))
        XCTAssertEqual(text("Studio2Drafts/9/a.json"), #"{"id":"a","title":"kept"}"#); XCTAssertEqual(text("Studio2Drafts/9/a-7.json"), "taken too")
        XCTAssertEqual(try id("Studio2Drafts/9/a-7-2.json"), "a-7-2")
        XCTAssertEqual(text("Studio2Drafts/9/a-7-2-media/p.jpg"), "old picture")
        XCTAssertEqual(text("Studio2Results/9/a-7-2.json"), "[7]"); XCTAssertEqual(text("Studio2Site/9/a-7-2/site.json"), "old site")
    }

    func testAnUnreadableDraftWithATakenNameStaysWhereItIs() throws {
        try put("Studio2Drafts/7/a.json", "not a draft"); try put("Studio2Drafts/9/a.json", #"{"id":"a"}"#)
        XCTAssertFalse(JoinedAccountLocalWork.move(from: 7, to: 9, root: root))
        XCTAssertEqual(text("Studio2Drafts/7/a.json"), "not a draft"); XCTAssertEqual(text("Studio2Drafts/9/a.json"), #"{"id":"a"}"#)
        XCTAssertNil(text("Studio2Drafts/9/a-7.json"))
    }

    func testEveryPostDraftJoinsTheKeptAccount() throws {
        try put("PostComposeDrafts/7/drafts/a.json", "old post"); try put("PostComposeDrafts/7/draft.json", "earlier post")
        try put("PostComposeDrafts/9/drafts/a.json", "kept post"); try put("PostComposeDrafts/8/drafts/b.json", "other member")
        XCTAssertTrue(JoinedAccountLocalWork.move(from: 7, to: 9, root: root))
        XCTAssertEqual(text("PostComposeDrafts/9/drafts/a.json"), "kept post"); XCTAssertEqual(text("PostComposeDrafts/9/drafts/a-7.json"), "old post")
        XCTAssertEqual(text("PostComposeDrafts/9/drafts/earlier-7.json"), "earlier post")
        XCTAssertNil(text("PostComposeDrafts/7/drafts/a.json")); XCTAssertNil(text("PostComposeDrafts/7/draft.json"))
        XCTAssertEqual(text("PostComposeDrafts/8/drafts/b.json"), "other member")
    }

    func testThePostDraftOfEarlierBuildsKeepsItsPlace() throws {
        try put("PostComposeDrafts/7/drafts/earlier.json", "old list"); try put("PostComposeDrafts/9/draft.json", "kept earlier")
        XCTAssertTrue(JoinedAccountLocalWork.move(from: 7, to: 9, root: root))
        XCTAssertEqual(text("PostComposeDrafts/9/draft.json"), "kept earlier"); XCTAssertNil(text("PostComposeDrafts/9/drafts/earlier.json"))
        XCTAssertEqual(text("PostComposeDrafts/9/drafts/earlier-7.json"), "old list")
    }

    func testNothingToMoveAndSameAccountChangeNothing() throws {
        XCTAssertTrue(JoinedAccountLocalWork.move(from: 7, to: 9, root: root))
        try put("Studio2Drafts/7/a.json", "x")
        XCTAssertFalse(JoinedAccountLocalWork.move(from: 7, to: 7, root: root)); XCTAssertEqual(text("Studio2Drafts/7/a.json"), "x")
    }
}
