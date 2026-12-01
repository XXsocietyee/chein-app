import Foundation
import XCTest
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
@testable import QuestifyCore

/// K60-B API contract pins (receipt `docs/release/receipts/k60-contracts-r3.md`, slice 27): merchant coupon
/// management (`subpackageMember/coupon/coupon` `getList` / `publish` / `stopCoupon`), the v1 command receipt
/// read, and the coupon verification request. Publish and stop are sent only on a test transport with its own
/// dormant grant opened; the shipped default sends nothing. Synthetic host and token only.
@MainActor final class K60CouponManagementContractTests: XCTestCase {
    @MainActor private final class CouponRecorder: CouponManagementConfirmedHTTPTransport {
        var requests: [URLRequest] = []
        var replies: [String] = []
        func send(_ request: URLRequest) async throws -> (Data, Int) {
            requests.append(request)
            let next = replies.isEmpty ? "{\"code\":500}" : replies.removeFirst()
            return (Data(next.utf8), 200)
        }
        func sendConfirmed(_ request: URLRequest, authorization: CouponManagementDispatchAuthorization) async throws -> (Data, Int) {
            requests.append(request)
            return (Data("{\"code\":500}".utf8), 200)
        }
    }

    private let couponBase = URL(string: "https://coupon.example.test/native")!

    private func couponSession() throws -> CouponManagementSession {
        try CouponManagementSession(accountID: 7002, namespace: "k60-coupon", epoch: 1, authorizationRevision: "k60-lease-1")
    }

    private func couponCredentials() throws -> CouponManagementReadCredentials {
        try CouponManagementReadCredentials(session: try couponSession(), token: "synthetic-coupon-token")
    }

    private func couponBody(_ request: URLRequest) -> String {
        String(decoding: request.httpBody ?? Data(), as: UTF8.self)
    }

    private func couponFieldNames(_ request: URLRequest) -> Set<String> {
        var out = Set<String>()
        let parts = couponBody(request).components(separatedBy: "name=\"")
        for part in parts.dropFirst() {
            if let end = part.firstIndex(of: "\"") { out.insert(String(part[..<end])) }
        }
        return out
    }

    // MARK: api/coupon/mypublishlist

    func testPublishListIsMultipartPostWithIsSelectScopeKeywordAndDecodesRows() async throws {
        let wire = CouponRecorder()
        wire.replies = [##"{"code":200,"msg":"操作成功","data":[{"id":710,"name":"到店饮品券","description":"限门店使用","status":1,"couponType":0,"publishCount":100,"receiveCount":37,"useCount":12,"startTime":"2026-12-01 00:00:00","endTime":"2026-12-31 23:59:59","amount":"18.50","currency":"CNY","perLimit":1,"code":"B-710"},{"id":711,"name":"体验券","status":4,"couponType":3,"publishCount":10,"receiveCount":12,"code":"—"}]}"##]
        let credentials = try couponCredentials()
        let session = try couponSession()
        let reader = CouponManagementHTTPReadTransport(configuration: try APIConfiguration(baseURL: couponBase), http: wire, credentials: { credentials })
        let rows = try await CouponManagementAdapter(transport: reader).published(session: session, keyword: "饮品")
        XCTAssertEqual(wire.requests.count, 1)
        let request = try XCTUnwrap(wire.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/native/api/coupon/mypublishlist")
        XCTAssertNil(request.url?.query)
        XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "synthetic-coupon-token")
        XCTAssertTrue(request.value(forHTTPHeaderField: "Content-Type")?.hasPrefix("multipart/form-data") == true)
        XCTAssertEqual(couponFieldNames(request), ["is_select", "scope", "keyword"])
        XCTAssertTrue(couponBody(request).contains("name=\"is_select\"\r\n\r\n0\r\n"))
        XCTAssertTrue(couponBody(request).contains("name=\"scope\"\r\n\r\nMERCHANT\r\n"))
        XCTAssertEqual(rows.map(\.id.value), [710, 711])
        XCTAssertEqual(rows[0].name, "到店饮品券")
        XCTAssertEqual(rows[0].description, "限门店使用")
        XCTAssertEqual(rows[0].couponType, 0)
        XCTAssertEqual(rows[0].useCount, 12)
        XCTAssertEqual(rows[0].remaining, 63)
        XCTAssertEqual(rows[0].amount, Decimal(string: "18.50"))
        XCTAssertEqual(rows[0].perLimit, 1)
        XCTAssertEqual(rows[0].publishedBatchCode, "B-710")
        XCTAssertEqual(rows[0].startTime, "2026-12-01 00:00:00")
        XCTAssertEqual(rows[1].remaining, 0)
        XCTAssertNil(rows[1].publishedBatchCode)
    }

    func testPlayerPublishListOmitsScopeAndDuplicateRowsAreMalformed() async throws {
        let player = CouponManagementContract.published(keyword: nil, scope: .player)
        XCTAssertEqual(player.path, "/api/coupon/mypublishlist")
        XCTAssertEqual(player.body, .multipart(["is_select": "0"]))
        XCTAssertFalse(player.mutates)
        let wire = CouponRecorder()
        wire.replies = [#"{"code":200,"data":[{"id":710},{"id":710}]}"#]
        let credentials = try couponCredentials()
        let reader = CouponManagementHTTPReadTransport(configuration: try APIConfiguration(baseURL: couponBase), http: wire, credentials: { credentials })
        do {
            _ = try await CouponManagementAdapter(transport: reader).published(session: try couponSession())
            XCTFail("duplicate coupon rows accepted")
        } catch let error as CouponManagementError {
            XCTAssertEqual(error, .malformed)
        }
    }

    // MARK: api/coupon/publish

    func testPublishIsJSONPostWithMPFieldsAndDecodesNewCouponID() async throws {
        var draft = CouponManagementDraft()
        draft.name = "  到店饮品券 "
        draft.description = "限门店使用"
        draft.startTime = CouponValidityTime.parse("2026-12-01 00:00:00")
        draft.endTime = CouponValidityTime.parse("2026-12-31 23:59:59")
        draft.quantity = "100"
        draft.couponType = 0
        let publish = try CouponManagementContract.publish(draft)
        XCTAssertTrue(publish.mutates)
        let wire = CouponRecorder()
        wire.replies = [#"{"code":200,"msg":"发布成功","data":{"id":910}}"#]
        let credentials = try couponCredentials()
        let transport = CouponManagementHTTPDormantTransport(configuration: try APIConfiguration(baseURL: couponBase), http: wire, dormantWritesEnabled: true, credentials: { credentials })
        let outcome = await CouponManagementAdapter(transport: transport, dormantWritesEnabled: true).submit(publish, session: try couponSession())
        XCTAssertEqual(outcome, .receipt(try CouponDefinitionID(910), "发布成功"))
        let request = try XCTUnwrap(wire.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/native/api/coupon/publish")
        XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), "application/json")
        let body = try XCTUnwrap(JSONSerialization.jsonObject(with: try XCTUnwrap(request.httpBody)) as? [String: Any])
        XCTAssertEqual(Set(body.keys), ["scope", "name", "description", "startTime", "endTime", "couponType", "publishCount"])
        XCTAssertEqual(body["scope"] as? String, "MERCHANT")
        XCTAssertEqual(body["name"] as? String, "到店饮品券")
        XCTAssertEqual(body["startTime"] as? String, "2026-12-01 00:00:00")
        XCTAssertEqual(body["endTime"] as? String, "2026-12-31 23:59:59")
        XCTAssertEqual(body["couponType"] as? Int, 0)
        XCTAssertEqual(body["publishCount"] as? Int, 100)
    }

    func testShippedDefaultSendsNoCouponWrite() async throws {
        let wire = CouponRecorder()
        let credentials = try couponCredentials()
        let closed = CouponManagementHTTPDormantTransport(configuration: try APIConfiguration(baseURL: couponBase), http: wire, credentials: { credentials })
        let stop = CouponManagementContract.stop(try CouponDefinitionID(710))
        let notSent = await CouponManagementAdapter(transport: closed).submit(stop, session: try couponSession())
        XCTAssertEqual(notSent, .notSent)
        do {
            _ = try await closed.send(stop, session: try couponSession())
            XCTFail("closed dormant transport sent a stop")
        } catch let error as CouponManagementError {
            XCTAssertEqual(error, .unavailable)
        }
        XCTAssertTrue(wire.requests.isEmpty)
    }

    // MARK: api/coupon/stop

    func testStopIsMultipartPostWithCouponIDAndMerchantScopeOnly() async throws {
        let wire = CouponRecorder()
        wire.replies = [#"{"code":200,"msg":"已停止发放"}"#]
        let credentials = try couponCredentials()
        let transport = CouponManagementHTTPDormantTransport(configuration: try APIConfiguration(baseURL: couponBase), http: wire, dormantWritesEnabled: true, credentials: { credentials })
        let outcome = await CouponManagementAdapter(transport: transport, dormantWritesEnabled: true).submit(CouponManagementContract.stop(try CouponDefinitionID(710)), session: try couponSession())
        XCTAssertEqual(outcome, .acknowledged("已停止发放"))
        let request = try XCTUnwrap(wire.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/native/api/coupon/stop")
        XCTAssertTrue(request.value(forHTTPHeaderField: "Content-Type")?.hasPrefix("multipart/form-data; boundary=") == true)
        XCTAssertEqual(couponFieldNames(request), ["couponId", "scope"])
        XCTAssertTrue(couponBody(request).contains("name=\"couponId\"\r\n\r\n710\r\n"))
        XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "synthetic-coupon-token")
    }

    func testStopRefusalKeepsServerSentenceAsUnknown() async throws {
        let wire = CouponRecorder()
        wire.replies = [#"{"code":500,"msg":"优惠券已结束"}"#]
        let credentials = try couponCredentials()
        let transport = CouponManagementHTTPDormantTransport(configuration: try APIConfiguration(baseURL: couponBase), http: wire, dormantWritesEnabled: true, credentials: { credentials })
        let outcome = await CouponManagementAdapter(transport: transport, dormantWritesEnabled: true).submit(CouponManagementContract.stop(try CouponDefinitionID(710)), session: try couponSession())
        XCTAssertEqual(outcome, .unknownWithMessage("优惠券已结束"))
    }

    // MARK: api/coupon/command-receipt

    private func commandContext() throws -> RuntimeDependencyContext {
        RuntimeDependencyContext(market: .china, baseURL: couponBase, role: "merchant", session: try .init(accountID: 7002, epoch: 1, namespace: "k60-coupon", token: "synthetic-coupon-token"))
    }

    private func commandPermission() -> CouponPublisherPermission {
        CouponPublisherPermission(revision: "k60-authority", mayPublish: true, merchantID: 11, ownerMemberID: 9001)
    }

    private func stopRecord() throws -> CouponManagementPending {
        let request = CouponManagementContract.stop(try CouponDefinitionID(710))
        var value = CouponManagementPending(operationID: UUID(uuidString: "22222222-2222-4222-8222-222222222222")!, ownerKey: try couponSession().ownerKey, resource: "stop:710", request: request, createdAt: Date())
        value.wire = try CouponManagementWire(request: request)
        value.command = try CouponCommandIdentity(record: value, session: try couponSession(), permission: commandPermission())
        return value
    }

    func testCommandReceiptIsMultipartPostWithMerchantRequestIDAndScopeAndDecodesStopReceipt() async throws {
        let record = try stopRecord()
        let command = try XCTUnwrap(record.command)
        let wire = CouponRecorder()
        wire.replies = ["{\"code\":200,\"msg\":\"已停止发放\",\"data\":{\"commandReceipt\":{\"version\":1,\"requestId\":\"\(command.requestID)\",\"operation\":\"STOP\",\"scope\":\"MERCHANT\",\"merchantId\":11,\"ownerMemberId\":9001,\"actorMemberId\":7002,\"payloadHash\":\"\(command.payloadHash)\",\"outcome\":\"SUCCEEDED\",\"reasonCode\":\"STOPPED\",\"couponId\":710,\"couponStatusAtExecution\":4,\"completedAt\":\"2026-11-30T02:00:00.123Z\"}}}"]
        let credentials = try couponCredentials()
        let approval = try CouponCommandProtocolApproval(context: try commandContext(), merchantID: 11, verifiedVersion: 1, expiresAt: Date().addingTimeInterval(600))
        let runtime = CouponManagementRuntimeTransport(configuration: try APIConfiguration(baseURL: couponBase), http: wire, commandProtocol: approval, credentials: { credentials })
        let outcome = try await runtime.readCommand(record, session: try couponSession(), permission: commandPermission())
        XCTAssertEqual(outcome, .receipt(try CouponDefinitionID(710), "已停止发放"))
        XCTAssertEqual(wire.requests.count, 1)
        let request = try XCTUnwrap(wire.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/native/api/coupon/command-receipt")
        XCTAssertNil(request.url?.query)
        XCTAssertEqual(couponFieldNames(request), ["merchantId", "requestId", "scope"])
        XCTAssertTrue(couponBody(request).contains("name=\"merchantId\"\r\n\r\n11\r\n"))
        XCTAssertTrue(couponBody(request).contains("name=\"requestId\"\r\n\r\n22222222-2222-4222-8222-222222222222\r\n"))
        XCTAssertTrue(couponBody(request).contains("name=\"scope\"\r\n\r\nMERCHANT\r\n"))
        XCTAssertNil(request.value(forHTTPHeaderField: "X-Coupon-Command-Id"))
    }

    func testCommandReceiptForAnotherHashIsUnknownAndNoApprovalSendsNothing() async throws {
        let record = try stopRecord()
        let command = try XCTUnwrap(record.command)
        let wire = CouponRecorder()
        wire.replies = ["{\"code\":200,\"data\":{\"commandReceipt\":{\"version\":1,\"requestId\":\"\(command.requestID)\",\"operation\":\"STOP\",\"scope\":\"MERCHANT\",\"merchantId\":11,\"ownerMemberId\":9001,\"actorMemberId\":7002,\"payloadHash\":\"\(String(repeating: "0", count: 64))\",\"outcome\":\"SUCCEEDED\",\"reasonCode\":\"STOPPED\",\"couponId\":710,\"couponStatusAtExecution\":4,\"completedAt\":\"2026-11-30T02:00:00.123Z\"}}}"]
        let credentials = try couponCredentials()
        let approval = try CouponCommandProtocolApproval(context: try commandContext(), merchantID: 11, verifiedVersion: 1, expiresAt: Date().addingTimeInterval(600))
        let runtime = CouponManagementRuntimeTransport(configuration: try APIConfiguration(baseURL: couponBase), http: wire, commandProtocol: approval, credentials: { credentials })
        let outcome = try await runtime.readCommand(record, session: try couponSession(), permission: commandPermission())
        XCTAssertEqual(outcome, .unknown)
        let closedWire = CouponRecorder()
        let closed = CouponManagementRuntimeTransport(configuration: try APIConfiguration(baseURL: couponBase), http: closedWire, credentials: { credentials })
        do {
            _ = try await closed.readCommand(record, session: try couponSession(), permission: commandPermission())
            XCTFail("receipt read without the command approval")
        } catch let error as CouponManagementError {
            XCTAssertEqual(error, .unavailable)
        }
        XCTAssertTrue(closedWire.requests.isEmpty)
    }

    // MARK: api/coupon/verification

    func testCouponVerificationIsMultipartPostWithCodeOnlyFromBothBuilders() throws {
        let staff = try OrderLifecycleRequestContract.verifyCoupon(code: "cq1.a.b.c", baseURL: couponBase, token: "synthetic-coupon-token")
        XCTAssertEqual(staff.httpMethod, "POST")
        XCTAssertEqual(staff.url?.path, "/native/api/coupon/verification")
        XCTAssertNil(staff.url?.query)
        XCTAssertTrue(staff.value(forHTTPHeaderField: "Content-Type")?.hasPrefix("multipart/form-data") == true)
        XCTAssertEqual(couponFieldNames(staff), ["code"])
        XCTAssertTrue(couponBody(staff).contains("name=\"code\"\r\n\r\ncq1.a.b.c\r\n"))
        XCTAssertEqual(staff.value(forHTTPHeaderField: "Authorization"), "synthetic-coupon-token")
        let scanned = try MerchantRedemptionContext.parse(#"{"type":"coupon","code":"C-7731"}"#)
        XCTAssertEqual(scanned.kind, .coupon)
        // MP pages/merchant/index/index.js:1586-1587: a scanned coupon is redeemed with scope MERCHANT.
        XCTAssertEqual(scanned.request(), MerchantBusinessRequest.form("api/coupon/verification", ["code": "C-7731", "scope": "MERCHANT"]))
        let signed = try MerchantRedemptionContext.parse("cq1.a.b.c")
        XCTAssertEqual(signed.request(), MerchantBusinessRequest.form("api/coupon/verification", ["code": "cq1.a.b.c", "scope": "MERCHANT"]))
        XCTAssertTrue(MerchantVerificationHTTPTransport.paths.contains("api/coupon/verification"))
    }

    func testCouponVerificationResultDecodesRedeemedFailedAndDenied() throws {
        func object(_ raw: String) throws -> MerchantBusinessObject {
            try XCTUnwrap(try JSONDecoder().decode(MerchantBusinessValue.self, from: Data(raw.utf8)).object)
        }
        let ok = try MerchantRedemptionResult(body: try object(#"{"code":200,"msg":"核销成功","data":{"chapterId":31}}"#), kind: .coupon)
        XCTAssertEqual(ok.outcome, .redeemed)
        XCTAssertEqual(ok.message, "核销成功")
        XCTAssertEqual(ok.chapterID?.rawValue, 31)
        XCTAssertTrue(ok.choices.isEmpty)
        let failed = try MerchantRedemptionResult(body: try object(#"{"code":500,"msg":"券已使用"}"#), kind: .coupon)
        XCTAssertEqual(failed.outcome, .failed)
        XCTAssertEqual(failed.message, "券已使用")
        XCTAssertThrowsError(try MerchantRedemptionResult(body: try object(#"{"code":403,"msg":"无权核销"}"#), kind: .coupon))
    }
}
