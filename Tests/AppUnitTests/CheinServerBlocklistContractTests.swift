import XCTest
@testable import Questify
import CheinRoute

/// Contract pins for the server blocked list (chengyin PR #385, `feature/native-im-blacklist-1215`,
/// `ApiAuthorWriteReceiptController` + `ApiNativeBlacklistControllerTest`). Every JSON body below is the shape the
/// MockMvc tests assert (`jsonPath("$.data...")`) wrapped in the `AjaxResult` envelope, so a decode failure here means
/// the iOS reader drifted from the backend.
@MainActor final class CheinServerBlocklistContractTests: XCTestCase {
    private struct Envelope<T: Decodable>: Decodable { let code: Int; let data: T }
    private let requestID = UUID(uuidString: "3f2a7c1e-9b4d-4e8a-a1c2-0d5e6f7a8b9c")!

    private func decode<T: Decodable>(_ type: T.Type, _ json: String) throws -> T {
        let envelope = try JSONDecoder().decode(Envelope<T>.self, from: Data(json.utf8))
        XCTAssertEqual(envelope.code, 200)
        return envelope.data
    }

    // listShowsOnlyMyOutgoingEdgesAndPublicNames: viewer 1 sees block 8 (peer 2, 昵称), 5 (peer 4, deleted → ""),
    // 4 (peer 3, no member row → ""); no next_cursor key when has_more is false.
    private let firstPage = """
    {"code":200,"msg":"操作成功","data":{"viewer_id":1,"items":[
      {"block_id":8,"peer_id":2,"nickname":"昵称"},
      {"block_id":5,"peer_id":4,"nickname":""},
      {"block_id":4,"peer_id":3,"nickname":""}
    ],"has_more":false,"write_enabled":true}}
    """

    func testListPageDecodesAndValidates() throws {
        let page = try decode(NativeBlacklistPage.self, firstPage)
        XCTAssertEqual(page.viewerID, 1)
        XCTAssertEqual(page.items.map(\.blockID), [8, 5, 4])
        XCTAssertEqual(page.items.map(\.peerID), [2, 4, 3])
        XCTAssertEqual(page.items.first?.nickname, "昵称")
        XCTAssertFalse(page.hasMore)
        XCTAssertNil(page.nextCursor)
        XCTAssertTrue(page.writeEnabled)
        XCTAssertTrue(page.valid(viewer: 1, cursor: 0))
        XCTAssertFalse(page.valid(viewer: 2, cursor: 0), "a page for another viewer is refused")
    }

    func testEmptyListForAnotherViewer() throws {
        let page = try decode(NativeBlacklistPage.self,
                              #"{"code":200,"msg":"操作成功","data":{"viewer_id":3,"items":[],"has_more":false,"write_enabled":true}}"#)
        XCTAssertTrue(page.items.isEmpty)
        XCTAssertTrue(page.valid(viewer: 3, cursor: 0))
        XCTAssertTrue(CheinServerBlocklist.members(page.items, viewer: 3, names: [:]).isEmpty)
    }

    // cursorIsExclusiveAndOnlyReturnedWithMoreResults: 50 rows (block 59…10), next_cursor 10, has_more true.
    func testFullPageCarriesExclusiveCursor() throws {
        let rows = (10..<60).reversed().map { #"{"block_id":\#($0),"peer_id":\#($0),"nickname":""}"# }.joined(separator: ",")
        let json = #"{"code":200,"msg":"操作成功","data":{"viewer_id":1,"items":["# + rows + #"],"has_more":true,"next_cursor":10,"write_enabled":true}}"#
        let page = try decode(NativeBlacklistPage.self, json)
        XCTAssertEqual(page.items.count, 50)
        XCTAssertEqual(page.nextCursor, 10)
        XCTAssertTrue(page.hasMore)
        XCTAssertTrue(page.valid(viewer: 1, cursor: 0))
        // Second page from cursor 10 starts at block 8 and has no next_cursor.
        let second = try decode(NativeBlacklistPage.self, firstPage)
        XCTAssertTrue(second.valid(viewer: 1, cursor: 10))
        XCTAssertFalse(second.valid(viewer: 1, cursor: 5), "rows must be below the exclusive cursor")
    }

    func testCurrentDecodesBlockedAndClear() throws {
        let blocked = try decode(NativeBlacklistCurrent.self,
                                 #"{"code":200,"msg":"操作成功","data":{"viewer_id":1,"peer_id":2,"blocked":true,"block_id":8}}"#)
        XCTAssertEqual(blocked.blockID, 8)
        XCTAssertTrue(blocked.valid(viewer: 1, peer: 2))
        let clear = try decode(NativeBlacklistCurrent.self,
                               #"{"code":200,"msg":"操作成功","data":{"viewer_id":3,"peer_id":1,"blocked":false}}"#)
        XCTAssertNil(clear.blockID)
        XCTAssertTrue(clear.valid(viewer: 3, peer: 1))
    }

    // replayCannotRemoveNewerBlockAndReceiptIsPrivate: payload_hash of peer 2 / block 8 is pinned by the backend.
    func testUnblockReceiptMatchesBackendFingerprint() throws {
        let command = NativeBlacklistCommand(requestID: requestID, peerID: 2, expectedBlockID: 8)
        XCTAssertEqual(command.fingerprint, "59c9ab0dcdf9d7264dd530fc972fc9cf41b186742378f3575a3b85dd358f32d4")
        let body = try XCTUnwrap(try JSONSerialization.jsonObject(with: command.body()) as? [String: Any])
        XCTAssertEqual(Set(body.keys), ["peer_id", "expected_block_id", "request_id"])
        let applied = try decode(NativeBlacklistReceipt.self, receipt(outcome: "APPLIED", reason: "UNBLOCKED"))
        XCTAssertTrue(applied.matches(command, viewer: 1))
        XCTAssertEqual(CheinServerBlocklist.unblockOutcome(phase: .resolved, receipt: applied), .removed)
    }

    func testRejectedAndUnknownReceipts() throws {
        let command = NativeBlacklistCommand(requestID: requestID, peerID: 2, expectedBlockID: 8)
        let absent = try decode(NativeBlacklistReceipt.self, receipt(outcome: "REJECTED", reason: "BLOCK_ABSENT"))
        XCTAssertTrue(absent.matches(command, viewer: 1))
        XCTAssertEqual(CheinServerBlocklist.unblockOutcome(phase: .resolved, receipt: absent), .removed, "already gone")
        let changed = try decode(NativeBlacklistReceipt.self, receipt(outcome: "REJECTED", reason: "BLOCK_CHANGED"))
        XCTAssertEqual(CheinServerBlocklist.unblockOutcome(phase: .resolved, receipt: changed), .failed, "re-blocked since read")
        let settled = try decode(NativeBlacklistReceipt.self, receipt(outcome: "REJECTED", reason: "FINALIZED_WITHOUT_CHANGE"))
        XCTAssertEqual(CheinServerBlocklist.unblockOutcome(phase: .resolved, receipt: settled), .failed)
        let unknown = try decode(NativeBlacklistReceipt.self, receipt(outcome: "UNKNOWN", reason: nil))
        XCTAssertTrue(unknown.matches(command, viewer: 1))
        XCTAssertEqual(CheinServerBlocklist.unblockOutcome(phase: .unknown, receipt: nil), .failed)
        XCTAssertFalse(applied(viewer: 3).matches(command, viewer: 1), "another viewer's receipt never matches")
    }

    func testErrorEnvelopesAreNotRouteAbsence() {
        for code in [400, 401, 409, 500] {
            let body = Data(#"{"code":\#(code),"msg":"黑名单请求参数无效"}"#.utf8)
            XCTAssertFalse(CheinServerBlocklist.isRouteAbsent(body: body, status: 200), "code \(code)")
        }
        XCTAssertFalse(CheinServerBlocklist.isRouteAbsent(body: Data(firstPage.utf8), status: 200))
        XCTAssertFalse(CheinServerBlocklist.isRouteAbsent(body: Data(), status: 503))
    }

    func testMissingRouteIsAbsence() {
        XCTAssertTrue(CheinServerBlocklist.isRouteAbsent(body: Data("<html>Not Found</html>".utf8), status: 404))
        XCTAssertTrue(CheinServerBlocklist.isRouteAbsent(body: Data(), status: 405))
        XCTAssertTrue(CheinServerBlocklist.isRouteAbsent(body: Data(#"{"code":404,"msg":"not found"}"#.utf8), status: 200))
        XCTAssertTrue(CheinServerBlocklist.isRouteAbsent(body: Data(#"{"code":"404"}"#.utf8), status: 200))
    }

    func testRouteCapabilityGatesTheServerList() {
        XCTAssertFalse(CheinServerBlocklist.routeOffered(baseURL: nil))
        XCTAssertTrue(CheinServerBlocklist.routeOffered(baseURL: URL(string: "https://test.example.com/")!))
        // China production offers the route only once the capability catalog admits it there.
        XCTAssertEqual(CheinServerBlocklist.routeOffered(baseURL: URL(string: ReviewedMarketLaunch.chinaProductionBaseURL)!),
                       ChinaReviewedRouteCapability.admitsChinaProductionCall(CheinServerBlocklist.listRoute))
        // Release route review 12-22 b: chengyin master d498bc17 (server #438) serves the list, so China production offers it.
        XCTAssertTrue(CheinServerBlocklist.routeOffered(baseURL: URL(string: ReviewedMarketLaunch.chinaProductionBaseURL)!))
    }

    func testRowsUseServerNamesThenRememberedNames() throws {
        let page = try decode(NativeBlacklistPage.self, firstPage)
        let members = CheinServerBlocklist.members(page.items, viewer: 1, names: ["4": "旧名字"])
        XCTAssertEqual(members, [
            CheinBlockedMember(id: 2, name: "昵称"),
            CheinBlockedMember(id: 4, name: "旧名字"),
            CheinBlockedMember(id: 3, name: "")
        ])
        let hostile = [NativeBlacklistItem(blockID: 9, peerID: 1, nickname: "self"),
                       NativeBlacklistItem(blockID: 8, peerID: 2, nickname: " a "),
                       NativeBlacklistItem(blockID: 7, peerID: 2, nickname: "dup")]
        XCTAssertEqual(CheinServerBlocklist.members(hostile, viewer: 1, names: [:]), [CheinBlockedMember(id: 2, name: "a")])
    }

    func testIncompleteServerListKeepsDeviceBlocks() {
        let server = [CheinBlockedMember(id: 2, name: "昵称"), CheinBlockedMember(id: 4, name: "")]
        // A later page failed: people blocked on this device that the read pages did not reach stay on the page.
        XCTAssertEqual(CheinServerBlocklist.rows(server: server, complete: false, local: [9, 2, 7], names: ["7": "旧名字"]), [
            CheinBlockedMember(id: 2, name: "昵称"),
            CheinBlockedMember(id: 4, name: ""),
            CheinBlockedMember(id: 7, name: "旧名字"),
            CheinBlockedMember(id: 9, name: "")
        ])
        XCTAssertEqual(CheinServerBlocklist.rows(server: [], complete: false, local: [5], names: [:]),
                       [CheinBlockedMember(id: 5, name: "")], "an incomplete empty read never empties the list")
        // A complete server list is the truth.
        XCTAssertEqual(CheinServerBlocklist.rows(server: server, complete: true, local: [9], names: [:]), server)
        XCTAssertTrue(CheinServerBlocklist.rows(server: [], complete: true, local: [], names: [:]).isEmpty)
    }

    func testCompleteListOnlyClearsBlocksMadeBeforeTheRead() {
        // 9 was blocked here before the read and is not on the server: cleared. 7 was blocked while the list
        // loaded and is missing from it: kept. 2 is on the server: kept. 5 was unblocked meanwhile: nothing to clear.
        XCTAssertEqual(CheinServerBlocklist.staleLocalBlocks(beforeRead: [2, 5, 9], current: [2, 7, 9], server: [2]), [9])
        XCTAssertTrue(CheinServerBlocklist.staleLocalBlocks(beforeRead: [], current: [7], server: []).isEmpty,
                      "a block made during the read is never undone by it")
    }

    func testListIsReadOnceForEachSignIn() {
        var reads = CheinBlocklistReads()
        XCTAssertFalse(reads.starts(for: nil), "a guest has no list")
        XCTAssertTrue(reads.starts(for: 1))
        XCTAssertFalse(reads.starts(for: 1), "one read at a time")
        reads.ended(for: 1, read: false)
        XCTAssertTrue(reads.starts(for: 1), "a failed read is tried again on the next return to the app")
        reads.ended(for: 1, read: true)
        XCTAssertFalse(reads.starts(for: 1), "read once")
        XCTAssertFalse(reads.starts(for: nil))
        XCTAssertTrue(reads.starts(for: 1), "signed in again: someone may have been blocked on another phone")
    }

    func testAnEarlierAccountsReadNeverCountsForTheNextOne() {
        var reads = CheinBlocklistReads()
        XCTAssertTrue(reads.starts(for: 1))
        XCTAssertTrue(reads.starts(for: 2), "another account reads its own list")
        reads.ended(for: 1, read: true)
        XCTAssertFalse(reads.starts(for: 2), "still reading")
        reads.ended(for: 2, read: false)
        XCTAssertTrue(reads.starts(for: 2), "account 1's list is not account 2's")
    }

    private func receipt(outcome: String, reason: String?, viewer: Int = 1) -> String {
        let reasonField = reason.map { #","reason":"\#($0)""# } ?? ""
        return #"{"code":200,"msg":"操作成功","data":{"viewer_id":\#(viewer),"peer_id":2,"expected_block_id":8,"request_id":"\#(requestID.uuidString.lowercased())","action":"UNBLOCK","payload_hash":"59c9ab0dcdf9d7264dd530fc972fc9cf41b186742378f3575a3b85dd358f32d4","outcome":"\#(outcome)""# + reasonField + "}}"
    }

    private func applied(viewer: Int) -> NativeBlacklistReceipt {
        (try? decode(NativeBlacklistReceipt.self, receipt(outcome: "APPLIED", reason: "UNBLOCKED", viewer: viewer)))!
    }
}
