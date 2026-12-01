import Foundation
import XCTest
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
@testable import QuestifyCore

/// G2-api-ops: the deployed `api/club/badge/create` returns `{id, badgeCode}` and `api/club/badge/grant` only the message
/// `已颁发` / `已颁发过` (ApiClubController.badgeCreate/badgeGrant). Those code-200 answers confirm the original request.
@MainActor final class ClubBadgeSourceReceiptTests: XCTestCase {
    private typealias Fixture = ClubBadgeOriginalConsumerRecoveryTests.Fixture

    private func body(_ value: [String: Any]) throws -> Data { try JSONSerialization.data(withJSONObject: value) }

    func testBackendCreateShapeConfirmsCreatedAndPersists() async throws {
        let f = try Fixture(), entry = try f.entry()
        f.wire.response = (try body(["code": 200, "msg": "已创建", "data": ["id": 11, "badgeCode": "CLUB7_1"]]), 200)
        guard case .confirmed(let receipt) = try await f.send(entry) else { return XCTFail("Backend create success must confirm") }
        XCTAssertEqual(receipt.state, "CREATED")
        XCTAssertEqual(receipt.badgeId, 11)
        XCTAssertEqual(receipt.badgeCode, "CLUB7_1")
        XCTAssertNil(receipt.auditId)
        XCTAssertEqual(receipt.requestId, entry.requestID)
        XCTAssertNoThrow(try receipt.validate(entry))
    }

    func testBackendCreateWithoutCodeStaysUnknown() async throws {
        let f = try Fixture(), entry = try f.entry()
        f.wire.response = (try body(["code": 200, "msg": "已创建", "data": ["id": 11]]), 200)
        guard case .unknown = try await f.send(entry) else { return XCTFail("A create answer without badgeCode cannot confirm") }
    }

    func testBackendGrantMessagesConfirmGrantedAndAlreadyGranted() async throws {
        for (message, state) in [("已颁发", "GRANTED"), ("已颁发过", "ALREADY_GRANTED")] {
            let f = try Fixture()
            let fields: [String: Any] = ["clubId": 7, "memberId": 42, "badgeCode": "CLUB7_1"]
            let entry = try ClubBadgeManagementEntry(context: f.context, clubID: 7, operation: "GRANT", fields: fields)
            f.wire.response = (try body(["code": 200, "msg": message]), 200)
            let journal = f.journal, context = f.context
            let outcome = try await f.service.mutate(entry, fields: fields, isCurrentView: { true },
                                                     reserve: { try journal.reserve(entry, context: context) })
            guard case .confirmed(let receipt) = outcome else { return XCTFail("\(message) must confirm") }
            XCTAssertEqual(receipt.state, state)
            XCTAssertEqual(receipt.memberId, 42)
            XCTAssertEqual(receipt.badgeCode, "CLUB7_1")
        }
    }

    func testUnrecognisedGrantMessageStaysUnknown() async throws {
        let f = try Fixture()
        let fields: [String: Any] = ["clubId": 7, "memberId": 42, "badgeCode": "CLUB7_1"]
        let entry = try ClubBadgeManagementEntry(context: f.context, clubID: 7, operation: "GRANT", fields: fields)
        f.wire.response = (try body(["code": 200, "msg": "操作成功"]), 200)
        let journal = f.journal, context = f.context
        let outcome = try await f.service.mutate(entry, fields: fields, isCurrentView: { true },
                                                 reserve: { try journal.reserve(entry, context: context) })
        guard case .unknown = outcome else { return XCTFail("Only the backend's exact grant messages confirm") }
    }

    func testSourceReceiptMustMatchEntryIdentity() throws {
        let f = try Fixture(), entry = try f.entry(), other = try f.entry()
        let receipt = try XCTUnwrap(ClubBadgeOriginalReceipt.source(entry, message: "已创建", data: ["id": 11, "badgeCode": "CLUB7_1"], appliedAt: 1))
        XCTAssertThrowsError(try receipt.validate(other))
    }
}
