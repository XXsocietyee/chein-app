import Foundation
import XCTest
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
@testable import QuestifyCore

/// K60-B API contract pins (receipt `docs/release/receipts/k60-contracts-d-r3.md`, slice 23) for the player side of
/// `api/verify/*`: the ticket dynamic code and the city voucher code (`VerificationCodeHTTPService`, MP
/// `pages/play/ticket` / roam city node), and the team-lead seat receipt read (`PlayerGapService.seatReceipt`,
/// MP `registration-seat.js seatRecovery.readReceipt`). Merchant redemption paths stay deferred-merchant.
@MainActor final class K60VerifyContractTests: XCTestCase {
    private final class VerifyRecorder: HTTPTransport {
        var requests: [URLRequest] = []
        var reply = Data()
        func send(_ request: URLRequest) async throws -> (Data, Int) { requests.append(request); return (reply, 200) }
    }

    private let verifyBase = URL(string: "https://verify.test/")!
    private let verifySignature = String(repeating: "Q", count: 43)

    private func verifyContext() throws -> RuntimeDependencyContext {
        .init(market: .china, baseURL: verifyBase, role: "player",
              session: try .init(accountID: 7, epoch: 1, namespace: "k60-verify", token: "k60-verify-test-token", role: "player"))
    }

    private func verifyService(_ c: RuntimeDependencyContext, _ t: VerifyRecorder, kind: VerificationCodeKind) throws -> VerificationCodeHTTPService {
        let endpoints = try OperationEndpointApproval(baseURL: c.baseURL, namespace: c.session.namespace, accountID: c.session.accountID,
                                                      paths: ["api/verify/dyncode/issue", "api/registration/info", "api/verify/citynode/issue"])
        let approval = VerificationCodeApproval(market: .china, endpoints: endpoints, kinds: [.ticket, .cityVoucher])
        return VerificationCodeHTTPService(configuration: try APIConfiguration(baseURL: c.baseURL), approval: approval, kind: kind,
                                           transport: t, current: { c })
    }

    private func verifyMultipartNames(_ request: URLRequest) throws -> Set<String> {
        let text = String(decoding: try XCTUnwrap(request.httpBody), as: UTF8.self)
        let regex = try NSRegularExpression(pattern: "name=\"([A-Za-z0-9_]+)\"")
        let range = NSRange(text.startIndex..<text.endIndex, in: text)
        return Set(regex.matches(in: text, range: range).compactMap { match in
            Range(match.range(at: 1), in: text).map { String(text[$0]) }
        })
    }

    // MARK: api/verify/dyncode/issue

    func testDyncodeIssueIsMultipartPostWithRegistrationIDOnlyAndDecodesSignedTicketCode() async throws {
        let c = try verifyContext(), t = VerifyRecorder()
        let code = "v1.31.topic.1300000.9." + verifySignature
        t.reply = Data(("{\"code\":200,\"msg\":\"ok\",\"data\":{\"code\":\"" + code + "\",\"expiresAt\":1300000,\"ttlMs\":300000,\"type\":\"topic\"}}").utf8)
        let target = VerificationCodeTarget(kind: .ticket, id: 31)
        XCTAssertEqual(target.issuePath, "api/verify/dyncode/issue")
        let receipt = try await verifyService(c, t, kind: .ticket).issue(target, context: c)
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(t.requests.count, 1)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/verify/dyncode/issue")
        XCTAssertNil(request.url?.query)
        XCTAssertEqual(try verifyMultipartNames(request), ["registrationId"])
        XCTAssertTrue(String(decoding: request.httpBody ?? Data(), as: UTF8.self).contains("name=\"registrationId\"\r\n\r\n31"))
        XCTAssertEqual(receipt.expiresAtMilliseconds, 1_300_000)
        XCTAssertEqual(receipt.ttlMilliseconds, 300_000)
        XCTAssertEqual(receipt.ttl, 300)
        let issuedAt = Date(timeIntervalSince1970: 1000)
        let shown = try receipt.validatedCode(target: target, accountID: 7, requestedAt: issuedAt, now: issuedAt)
        XCTAssertEqual(shown, code)
    }

    // MARK: api/verify/citynode/issue

    func testCitynodeIssueIsMultipartPostWithPoiIDOnlyAndDecodesOwnerBoundVoucher() async throws {
        let c = try verifyContext(), t = VerifyRecorder()
        let code = "v1.44.citynode_7.1300000.9." + verifySignature
        t.reply = Data(("{\"code\":200,\"msg\":\"ok\",\"data\":{\"code\":\"" + code + "\",\"expiresAt\":1300000,\"ttlMs\":120000,\"type\":\"citynode_7\",\"poiId\":44}}").utf8)
        let target = VerificationCodeTarget(kind: .cityVoucher, id: 44)
        XCTAssertEqual(target.issuePath, "api/verify/citynode/issue")
        let receipt = try await verifyService(c, t, kind: .cityVoucher).issue(target, context: c)
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/verify/citynode/issue")
        XCTAssertNil(request.url?.query)
        XCTAssertEqual(try verifyMultipartNames(request), ["poiId"])
        XCTAssertTrue(String(decoding: request.httpBody ?? Data(), as: UTF8.self).contains("name=\"poiId\"\r\n\r\n44"))
        XCTAssertEqual(receipt.ttlMilliseconds, 120_000)
        let issuedAt = Date(timeIntervalSince1970: 1180)
        let shown = try receipt.validatedCode(target: target, accountID: 7, requestedAt: issuedAt, now: issuedAt)
        XCTAssertEqual(shown, code)
        XCTAssertThrowsError(try receipt.validatedCode(target: target, accountID: 8, requestedAt: issuedAt, now: issuedAt))
    }

    // MARK: api/verify/seat/receipt

    func testSeatReceiptIsFormPostWithOriginalSeatAndOnlyAReplayedReceiptSettles() async throws {
        let t = VerifyRecorder()
        let service = PlayerGapService(baseURL: verifyBase, accountID: 7, token: { "k60-verify-test-token" }, transport: t)
        let seat = try XCTUnwrap(RegistrationSeatTarget(code: "v1.88.activity_seat_2.x.y.z", activityID: 5))
        t.reply = Data(#"{"code":200,"msg":"ok","data":{"seatId":3,"registrationId":88,"activityId":5,"verifierMemberId":7,"seatNo":2,"replayed":true,"verifiedAt":"2026-11-29 10:00:00"}}"#.utf8)
        let replayed = await service.seatReceipt(seat)
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertTrue(PlayerGapService.parityBPaths.contains("api/verify/seat/receipt"))
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/verify/seat/receipt")
        XCTAssertNil(request.url?.query)
        XCTAssertEqual(String(decoding: request.httpBody ?? Data(), as: UTF8.self), "activityId=5&registrationId=88&seatNo=2")
        XCTAssertEqual(replayed?.status, 200)
        XCTAssertTrue(LeadTicketScanOutcome.recovered(replayed, seat: seat))
        t.reply = Data(#"{"code":200,"msg":"ok","data":{"seatId":3,"registrationId":88,"activityId":5,"verifierMemberId":7,"seatNo":2,"replayed":false,"verifiedAt":"2026-11-29 10:00:00"}}"#.utf8)
        let fresh = await service.seatReceipt(seat)
        XCTAssertFalse(LeadTicketScanOutcome.recovered(fresh, seat: seat))
        t.reply = Data(#"{"code":200,"msg":"ok","data":{"seatId":3,"registrationId":89,"activityId":5,"verifierMemberId":7,"seatNo":2,"replayed":true,"verifiedAt":"2026-11-29 10:00:00"}}"#.utf8)
        let other = await service.seatReceipt(seat)
        XCTAssertFalse(LeadTicketScanOutcome.recovered(other, seat: seat))
    }
}
