import Foundation
import XCTest
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
@testable import QuestifyCore

/// K60-B API contract pins (receipt `docs/release/receipts/k60-contracts-r3.md`, slice 17): the club badge routes of
/// MP `pages/club/badges/index` (list, create, grant, original receipt). Drives the real `ClubBadgeManagementService`
/// with the approved synthetic fixture of `ClubBadgeOriginalConsumerRecoveryTests` (China context, journal in a
/// temporary directory). Request shape and receipt decoding only; no production approval is created.
@MainActor final class K60ClubBadgeContractTests: XCTestCase {
    private typealias BadgeFixture = ClubBadgeOriginalConsumerRecoveryTests.Fixture

    private func badgeURL(_ f: BadgeFixture, _ path: String) -> URL {
        f.context.baseURL.appendingPathComponent(path)
    }
    private func badgeBody(_ request: URLRequest) throws -> [String: Any] {
        let body = try XCTUnwrap(request.httpBody)
        return try XCTUnwrap(JSONSerialization.jsonObject(with: body) as? [String: Any])
    }
    private func assertBadgePost(_ request: URLRequest, _ f: BadgeFixture, path: String, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertEqual(request.httpMethod, "POST", file: file, line: line)
        XCTAssertEqual(request.url, badgeURL(f, path), file: file, line: line)
        XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), "application/json", file: file, line: line)
        XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), f.context.session.token, file: file, line: line)
    }

    func testBadgeListIsPostJSONWithClubIDAndKeepsNameDescriptionAndIcon() async throws {
        let f = try BadgeFixture()
        let rows = #"{"code":200,"msg":"ok","data":[{"badgeCode":"CLUB7_TRAIL","badgeName":"Night trail","badgeDesc":"Finish three night walks","iconUrl":"https://cdn.example.test/badge/trail.png","clubId":7},{"badgeCode":"CLUB7_HOST","badgeName":"  ","clubId":7},{"badgeName":"Row without code"}]}"#
        f.wire.response = (Data(rows.utf8), 200)
        let badges = try await f.service.badges()
        XCTAssertEqual(f.wire.requests.count, 1)
        let request = try XCTUnwrap(f.wire.requests.first)
        assertBadgePost(request, f, path: "api/club/badge/list")
        XCTAssertEqual(request.httpBody, Data(#"{"id":7}"#.utf8))
        XCTAssertEqual(badges.map(\.badgeCode), ["CLUB7_TRAIL", "CLUB7_HOST"])
        XCTAssertEqual(badges[0].badgeName, "Night trail")
        XCTAssertEqual(badges[0].badgeDesc, "Finish three night walks")
        XCTAssertEqual(badges[0].iconUrl, "https://cdn.example.test/badge/trail.png")
        XCTAssertEqual(badges[0].clubId, 7)
        XCTAssertEqual(badges[1].displayName, "未命名徽章")
    }

    func testBadgeCreateIsPostJSONWithNameAndIdempotencyHeadersAndDecodesCreatedReceipt() async throws {
        let f = try BadgeFixture()
        let entry = try f.entry()
        f.wire.response = (try f.envelope(data: f.receipt(entry, terminal: true)), 200)
        let outcome = try await f.send(entry)
        XCTAssertEqual(f.wire.requests.count, 1)
        let request = try XCTUnwrap(f.wire.requests.first)
        assertBadgePost(request, f, path: "api/club/badge/create")
        XCTAssertEqual(request.value(forHTTPHeaderField: ClubBadgeManagementRoute.requestHeader), entry.requestID)
        XCTAssertEqual(request.value(forHTTPHeaderField: ClubBadgeManagementRoute.sourceHeader), entry.sourceSHA256)
        let body = try badgeBody(request)
        XCTAssertEqual(Set(body.keys), ["clubId", "badgeName"])
        XCTAssertEqual(body["clubId"] as? Int, 7)
        XCTAssertEqual(body["badgeName"] as? String, "Trail")
        guard case .confirmed(let receipt) = outcome else { return XCTFail("Expected a confirmed create receipt, got \(outcome)") }
        XCTAssertEqual(receipt.state, "CREATED")
        XCTAssertEqual(receipt.badgeCode, "CLUB7_1")
        XCTAssertEqual(receipt.badgeId, 11)
        XCTAssertEqual(receipt.auditId, 15)
        XCTAssertEqual(receipt.appliedAt, 1_800_000_000_000)
        XCTAssertNil(receipt.memberId)
        XCTAssertEqual(receipt.message, "徽章已创建。")
    }

    func testBadgeGrantIsPostJSONWithClubMemberAndCodeAndDecodesGrantedReceipt() async throws {
        let f = try BadgeFixture()
        let fields: [String: Any] = ["clubId": 7, "memberId": 42, "badgeCode": "CLUB7_1"]
        let entry = try ClubBadgeManagementEntry(context: f.context, clubID: 7, operation: "GRANT", fields: fields)
        let granted: [String: Any] = [
            "protocolVersion": 1, "clubId": 7, "actorMemberId": f.context.session.accountID,
            "requestId": entry.requestID, "operation": "GRANT", "sourceSHA256": entry.sourceSHA256,
            "state": "GRANTED", "badgeId": 11, "badgeCode": "CLUB7_1", "memberId": 42,
            "appliedAt": 1_800_000_000_000 as Int64, "auditId": 16
        ]
        f.wire.response = (try f.envelope(data: granted), 200)
        let journal = f.journal, context = f.context
        let outcome = try await f.service.mutate(entry, fields: fields, isCurrentView: { true }, reserve: { try journal.reserve(entry, context: context) })
        XCTAssertEqual(f.wire.requests.count, 1)
        let request = try XCTUnwrap(f.wire.requests.first)
        assertBadgePost(request, f, path: "api/club/badge/grant")
        XCTAssertEqual(request.value(forHTTPHeaderField: ClubBadgeManagementRoute.requestHeader), entry.requestID)
        let body = try badgeBody(request)
        XCTAssertEqual(Set(body.keys), ["clubId", "memberId", "badgeCode"])
        XCTAssertEqual(body["memberId"] as? Int, 42)
        XCTAssertEqual(body["badgeCode"] as? String, "CLUB7_1")
        guard case .confirmed(let receipt) = outcome else { return XCTFail("Expected a confirmed grant receipt, got \(outcome)") }
        XCTAssertEqual(receipt.state, "GRANTED")
        XCTAssertEqual(receipt.memberId, 42)
        XCTAssertEqual(receipt.auditId, 16)
        XCTAssertEqual(receipt.memberIDText, "42")
    }

    func testBadgeOriginalReceiptIsPostJSONWithRequestIdentityAndDecodesTerminalState() async throws {
        let f = try BadgeFixture()
        let entry = try f.entry()
        f.wire.response = (try f.envelope(data: f.receipt(entry, terminal: true)), 200)
        let receipt = try await f.service.receipt(entry)
        XCTAssertEqual(f.wire.requests.count, 1)
        let request = try XCTUnwrap(f.wire.requests.first)
        assertBadgePost(request, f, path: "api/club/badge/original-receipt")
        XCTAssertNil(request.value(forHTTPHeaderField: ClubBadgeManagementRoute.requestHeader))
        let body = try badgeBody(request)
        XCTAssertEqual(Set(body.keys), ["clubId", "requestId", "operation", "sourceSHA256"])
        XCTAssertEqual(body["requestId"] as? String, entry.requestID)
        XCTAssertEqual(body["operation"] as? String, "CREATE")
        XCTAssertEqual(body["sourceSHA256"] as? String, entry.sourceSHA256)
        XCTAssertEqual(receipt.requestId, entry.requestID)
        XCTAssertTrue(receipt.isTerminal)
        XCTAssertEqual(receipt.badgeIDText, "11")
        XCTAssertEqual(receipt.auditIDText, "15")
    }

    func testBadgeOriginalReceiptKeepsUnknownAsAnEmDash() async throws {
        let f = try BadgeFixture()
        let entry = try f.entry()
        f.wire.response = (try f.envelope(data: f.receipt(entry, terminal: false)), 200)
        let receipt = try await f.service.receipt(entry)
        XCTAssertEqual(receipt.state, "UNKNOWN")
        XCTAssertFalse(receipt.isTerminal)
        XCTAssertEqual(receipt.badgeIDText, ClubBadgeCountText.unknown)
    }
}
