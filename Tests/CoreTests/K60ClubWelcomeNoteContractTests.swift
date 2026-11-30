import Foundation
import XCTest
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
@testable import QuestifyCore

/// K60-B API contract pin for `api/club/open-settings/welcome-note-receipt` (club owner welcome-note
/// recovery). Drives the real `ClubWelcomeNoteService.save` (left UNKNOWN by a forwarded timeout) and then the
/// real `recoverOriginal` read through recording dispatchers; approvals are this test's own
/// `OperationEndpointApproval` values, mirroring `ClubWelcomeNoteOriginalRecoveryTests`. Synthetic host and token only.
@MainActor final class K60ClubWelcomeNoteContractTests: XCTestCase {
    private final class K60WelcomeNotePending: OperationPendingJournal {
        var values: [OperationPendingRecord] = []
        func pending(ownerKey: String, targetKey: String) throws -> OperationPendingRecord? {
            values.first { $0.ownerKey == ownerKey && $0.targetKey == targetKey }
        }
        func write(_ record: OperationPendingRecord) throws { values.removeAll { $0.operationID == record.operationID }; values.append(record) }
        func clear(_ record: OperationPendingRecord) throws { values.removeAll { $0.operationID == record.operationID } }
    }
    private final class K60WelcomeNoteDispatch: ClubWelcomeNoteDispatching {
        var isConfigured = true
        var requests: [URLRequest] = []
        var response: (URLRequest) throws -> (Data, Int) = { _ in throw URLError(.timedOut) }
        func send(_ request: URLRequest, authorization: ClubWelcomeNoteDispatchAuthorization) async throws -> (Data, Int) {
            try authorization.forward(request) { requests.append(request) }
            return try response(request)
        }
    }
    private final class K60WelcomeNoteAccess: ClubOperationsAccess {
        var identity: ClubReadIdentity? = .init(accountID: 31, epoch: 1)
        var welcomeNote: ClubWelcomeNoteService?
        var isConfigured: Bool { true }
        var writeAvailability: ClubOperationsWriteAvailability { .approved }
        var note: String? = "欢迎加入黄浦读书会"
        func snapshot(target: ClubOperationsTarget) async throws -> ClubOperationsSnapshot {
            var fields: [String: Any] = ["id": 44, "name": "黄浦读书会", "isOwner": true]
            if let note { fields["welcomeNote"] = note }
            let profile = try JSONDecoder().decode(ClubOperationsProfile.self, from: JSONSerialization.data(withJSONObject: fields))
            return .init(target: target, profile: profile)
        }
        func perform(_ command: ClubOperationsCommand, target: ClubOperationsTarget, expectedIdentity: ClubReadIdentity) async throws -> ClubOperationsReceipt {
            throw APIError.invalidRequest
        }
    }
    @MainActor private final class K60WelcomeNoteFixture {
        let base = URL(string: "https://club.example.test/")!
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent("k60-welcome-" + UUID().uuidString)
        let pending = K60WelcomeNotePending(), write = K60WelcomeNoteDispatch(), read = K60WelcomeNoteDispatch(), access = K60WelcomeNoteAccess()
        var session: ClubOperationsSession?
        var revision: UInt64 = 1
        var writeGrant: OperationEndpointApproval?, readGrant: OperationEndpointApproval?
        let original: ClubWelcomeNoteOriginalJournal
        lazy var service: ClubWelcomeNoteService = makeService()
        init() throws {
            session = try .init(accountID: 31, epoch: 1, token: "synthetic-club-token", storageNamespace: "synthetic-scope")
            original = ClubWelcomeNoteOriginalJournal(directory: directory)
            writeGrant = try .init(baseURL: base, namespace: "synthetic-scope", accountID: 31, paths: [ClubWelcomeNoteService.path])
            readGrant = try .init(baseURL: base, namespace: "synthetic-scope", accountID: 31, paths: [ClubWelcomeNoteService.receiptPath])
            access.welcomeNote = service
        }
        func cleanup() { try? FileManager.default.removeItem(at: directory) }
        func makeService() -> ClubWelcomeNoteService {
            ClubWelcomeNoteService(configuration: try! .init(baseURL: base), runtime: .init(
                transport: write, journal: pending, approval: { [weak self] in self?.writeGrant }, originalJournal: original,
                receiptTransport: read, receiptApproval: { [weak self] in self?.readGrant }),
                currentSession: { [weak self] in self?.session }, revision: { [weak self] in self?.revision ?? 0 })
        }
        func save(_ text: String) async throws -> String {
            try await service.save(clubID: 44, note: text, previous: access.note, identity: access.identity!, access: access, ownerCurrent: { true })
        }
        func recover() async throws -> [ClubWelcomeNoteOriginalHistory] {
            try await service.recoverOriginal(clubID: 44, identity: access.identity!, viewCurrent: { true })
        }
        func receipt(_ request: URLRequest, state: String, note: String) throws -> (Data, Int) {
            let bodyData = try XCTUnwrap(request.httpBody)
            let fields = try XCTUnwrap(try JSONSerialization.jsonObject(with: bodyData) as? [String: Any])
            var data: [String: Any] = ["protocolVersion": 1, "actorMemberId": 31, "clubId": 44,
                "requestId": try XCTUnwrap(fields["requestId"] as? String),
                "sourceSHA256": try XCTUnwrap(fields["sourceSHA256"] as? String), "state": state]
            if state == "APPLIED" { data["welcomeNote"] = note; data["auditId"] = 9101; data["recordedAt"] = 1764489600000 }
            if state == "REJECTED" { data["message"] = "欢迎语包含不允许的联系方式"; data["auditId"] = 9102; data["recordedAt"] = 1764489600000 }
            return (try JSONSerialization.data(withJSONObject: ["code": 200, "msg": "操作成功", "data": data]), 200)
        }
    }

    private func assertWelcomeReceiptRequest(_ request: URLRequest, file: StaticString = #filePath, line: UInt = #line) throws {
        XCTAssertEqual(request.httpMethod, "POST", file: file, line: line)
        XCTAssertEqual(request.url?.path, "/api/club/open-settings/welcome-note-receipt", file: file, line: line)
        XCTAssertNil(request.url?.query, file: file, line: line)
        XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), "application/json", file: file, line: line)
        XCTAssertEqual(request.value(forHTTPHeaderField: "Accept"), "application/json", file: file, line: line)
        XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "synthetic-club-token", file: file, line: line)
        XCTAssertNil(request.value(forHTTPHeaderField: "X-Club-Welcome-Request-Id"), file: file, line: line)
        let bodyData = try XCTUnwrap(request.httpBody, file: file, line: line)
        let body = try XCTUnwrap(try JSONSerialization.jsonObject(with: bodyData) as? [String: Any], file: file, line: line)
        XCTAssertEqual(Set(body.keys), ["clubId", "requestId", "sourceSHA256"], file: file, line: line)
        XCTAssertEqual(body["clubId"] as? Int, 44, file: file, line: line)
        let requestID = try XCTUnwrap(body["requestId"] as? String, file: file, line: line)
        XCTAssertNotNil(UUID(uuidString: requestID), file: file, line: line)
        XCTAssertEqual((body["sourceSHA256"] as? String)?.count, 64, file: file, line: line)
    }

    func testWelcomeNoteReceiptIsJSONPostWithRequestIdentityAndDecodesAppliedNote() async throws {
        let f = try K60WelcomeNoteFixture(); defer { f.cleanup() }
        do { _ = try await f.save("欢迎新朋友，周六上午十点见"); XCTFail("timed-out write must stay unknown") } catch {}
        XCTAssertEqual(f.write.requests.count, 1)
        let writeRequest = try XCTUnwrap(f.write.requests.first)
        XCTAssertEqual(writeRequest.url?.path, "/api/club/open-settings/welcome-note")
        let writeHeaderID = try XCTUnwrap(writeRequest.value(forHTTPHeaderField: "X-Club-Welcome-Request-Id"))
        XCTAssertTrue(f.service.pending(clubID: 44, identity: f.access.identity!))
        f.read.response = { try f.receipt($0, state: "APPLIED", note: "欢迎新朋友，周六上午十点见") }
        let rows = try await f.recover()
        XCTAssertEqual(f.read.requests.count, 1)
        let request = try XCTUnwrap(f.read.requests.first)
        try assertWelcomeReceiptRequest(request)
        let bodyData = try XCTUnwrap(request.httpBody)
        let body = try XCTUnwrap(try JSONSerialization.jsonObject(with: bodyData) as? [String: Any])
        XCTAssertEqual(body["requestId"] as? String, writeHeaderID)
        XCTAssertEqual(body["sourceSHA256"] as? String, writeRequest.value(forHTTPHeaderField: "X-Club-Welcome-Source-SHA256"))
        XCTAssertEqual(rows.count, 1)
        let receipt = try XCTUnwrap(rows.first?.receipt)
        XCTAssertEqual(receipt.protocolVersion, 1)
        XCTAssertEqual(receipt.actorMemberId, 31)
        XCTAssertEqual(receipt.clubId, 44)
        XCTAssertEqual(receipt.state, "APPLIED")
        XCTAssertEqual(receipt.welcomeNote, "欢迎新朋友，周六上午十点见")
        XCTAssertEqual(receipt.auditId, 9101)
        XCTAssertEqual(receipt.recordedAt, 1764489600000)
        XCTAssertNil(receipt.message)
        XCTAssertEqual(rows.first?.entry.state, "UNKNOWN")
        XCTAssertFalse(f.service.pending(clubID: 44, identity: f.access.identity!))
        XCTAssertEqual(f.write.requests.count, 1)
    }

    func testWelcomeNoteReceiptDecodesRejectedMessage() async throws {
        let f = try K60WelcomeNoteFixture(); defer { f.cleanup() }
        do { _ = try await f.save("加我微信 synthetic"); XCTFail("timed-out write must stay unknown") } catch {}
        f.read.response = { try f.receipt($0, state: "REJECTED", note: "") }
        let rows = try await f.recover()
        let request = try XCTUnwrap(f.read.requests.first)
        try assertWelcomeReceiptRequest(request)
        let receipt = try XCTUnwrap(rows.first?.receipt)
        XCTAssertEqual(receipt.state, "REJECTED")
        XCTAssertEqual(receipt.message, "欢迎语包含不允许的联系方式")
        XCTAssertEqual(receipt.auditId, 9102)
        XCTAssertNil(receipt.welcomeNote)
        XCTAssertFalse(f.service.pending(clubID: 44, identity: f.access.identity!))
    }

    func testWithoutReceiptApprovalNoReceiptReadIsSent() async throws {
        let f = try K60WelcomeNoteFixture(); defer { f.cleanup() }
        f.readGrant = nil
        XCTAssertFalse(f.service.canRecover(identity: f.access.identity!))
        do { _ = try await f.recover(); XCTFail("receipt read needs its own approval") } catch {}
        XCTAssertTrue(f.read.requests.isEmpty)
        XCTAssertTrue(f.write.requests.isEmpty)
    }
}
