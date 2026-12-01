import Foundation
import XCTest
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
@testable import QuestifyCore

/// K60-B API contract pins for the player coupon pass (MP `subpackageMember/coupon-qr/index`):
/// `api/coupon/qr-token` and `api/coupon/status`. Drives the real `CouponCodeHTTPService` (the client behind
/// `CouponCodeApprovedService`) and `OrderLifecycleService.couponStatus` through a recording transport.
/// Issuance/status reads only; no verification or redemption is sent. Synthetic host and token only.
@MainActor final class K60CouponPassContractTests: XCTestCase {
    private final class K60CouponPassRecorder: HTTPTransport {
        var requests: [URLRequest] = []
        var replies: [String] = []
        func send(_ request: URLRequest) async throws -> (Data, Int) {
            requests.append(request)
            let next = replies.isEmpty ? "{\"code\":500}" : replies.removeFirst()
            return (Data(next.utf8), 200)
        }
    }

    private func couponConfiguration() throws -> APIConfiguration {
        try APIConfiguration(baseURL: URL(string: "https://coupon.example.test/")!)
    }

    private func couponService(_ t: K60CouponPassRecorder, enabled: Bool = true) throws -> CouponCodeHTTPService {
        CouponCodeHTTPService(configuration: try couponConfiguration(), transport: t, enabled: enabled)
    }

    private func couponSession() throws -> CouponCodeSession {
        try CouponCodeSession(accountID: 31, epoch: 1, namespace: "synthetic-cn", role: "player", token: "synthetic-coupon-token")
    }

    private func couponFormNames(_ request: URLRequest) -> Set<String> {
        guard let body = request.httpBody, let text = String(data: body, encoding: .utf8) else { return [] }
        let pattern = try? NSRegularExpression(pattern: "name=\"([A-Za-z0-9_]+)\"")
        let range = NSRange(text.startIndex..., in: text)
        let matches = pattern?.matches(in: text, range: range) ?? []
        return Set(matches.compactMap { Range($0.range(at: 1), in: text).map { String(text[$0]) } })
    }

    private func assertCouponForm(_ request: URLRequest, _ path: String, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertEqual(request.httpMethod, "POST", file: file, line: line)
        XCTAssertEqual(request.url?.path, path, file: file, line: line)
        XCTAssertNil(request.url?.query, file: file, line: line)
        XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "synthetic-coupon-token", file: file, line: line)
        let contentType = request.value(forHTTPHeaderField: "Content-Type") ?? ""
        XCTAssertTrue(contentType.hasPrefix("multipart/form-data; boundary="), file: file, line: line)
        XCTAssertEqual(couponFormNames(request), ["couponHistoryId"], file: file, line: line)
        let text = String(decoding: request.httpBody ?? Data(), as: UTF8.self)
        XCTAssertTrue(text.contains("name=\"couponHistoryId\"\r\n\r\n7301\r\n"), file: file, line: line)
    }

    func testQRTokenIsFormPostWithCouponHistoryIDAndDecodesPassFields() async throws {
        let t = K60CouponPassRecorder()
        t.replies = [#"{"code":200,"msg":"操作成功","data":{"useStatus":0,"expiresIn":60,"token":"SYNTHETIC-NOT-REDEEMABLE","qrcodeUrl":"https://cdn.example.test/qr/7301.png","couponName":"梧桐咖啡 满30减8","description":"到店出示二维码，店员扫码核销","startTime":"2026-11-01 00:00:00","endTime":"2026-12-31 23:59:59"}}"#]
        let receipt = try await couponService(t).issue(historyID: 7301, session: try couponSession())
        XCTAssertEqual(t.requests.count, 1)
        let request = try XCTUnwrap(t.requests.first)
        assertCouponForm(request, "/api/coupon/qr-token")
        XCTAssertEqual(receipt.useStatus, 0)
        XCTAssertEqual(receipt.expiresIn, 60)
        XCTAssertEqual(receipt.expiresInText, "60")
        XCTAssertEqual(receipt.token, "SYNTHETIC-NOT-REDEEMABLE")
        XCTAssertEqual(receipt.imageURL?.absoluteString, "https://cdn.example.test/qr/7301.png")
        XCTAssertEqual(receipt.couponName, "梧桐咖啡 满30减8")
        XCTAssertEqual(receipt.description, "到店出示二维码，店员扫码核销")
        XCTAssertEqual(receipt.startTime, "2026-11-01 00:00:00")
        XCTAssertEqual(receipt.endTime, "2026-12-31 23:59:59")
    }

    func testQRTokenTerminalUsedReceiptNeedsNoCredential() async throws {
        let t = K60CouponPassRecorder()
        t.replies = [#"{"code":200,"data":{"useStatus":2,"couponName":"梧桐咖啡 满30减8","endTime":"2026-10-31 23:59:59"}}"#]
        let receipt = try await couponService(t).issue(historyID: 7301, session: try couponSession())
        assertCouponForm(try XCTUnwrap(t.requests.first), "/api/coupon/qr-token")
        XCTAssertEqual(receipt.useStatus, 2)
        XCTAssertNil(receipt.token)
        XCTAssertNil(receipt.imageURL)
        XCTAssertEqual(receipt.expiresInText, "—")
        XCTAssertEqual(receipt.endTime, "2026-10-31 23:59:59")
    }

    func testStatusIsFormPostWithCouponHistoryIDAndDecodesUseStatusAndUseTime() async throws {
        let t = K60CouponPassRecorder()
        t.replies = [#"{"code":200,"msg":"操作成功","data":{"useStatus":1,"useTime":"2026-11-30 15:20:00"}}"#]
        let status = try await couponService(t).status(historyID: 7301, session: try couponSession())
        XCTAssertEqual(t.requests.count, 1)
        let request = try XCTUnwrap(t.requests.first)
        assertCouponForm(request, "/api/coupon/status")
        XCTAssertEqual(status.useStatus, 1)
        XCTAssertEqual(status.useTime, "2026-11-30 15:20:00")
        XCTAssertEqual(status.stateKey, "used")
    }

    func testOrderLifecycleCouponStatusUsesSameContract() async throws {
        let t = K60CouponPassRecorder()
        t.replies = [#"{"code":200,"data":{"useStatus":0,"useTime":null}}"#]
        let service = OrderLifecycleService(configuration: try couponConfiguration(), transport: t)
        let status = try await service.couponStatus(historyID: 7301, token: "synthetic-coupon-token")
        let request = try XCTUnwrap(t.requests.first)
        assertCouponForm(request, "/api/coupon/status")
        XCTAssertEqual(status.useStatus, 0)
        XCTAssertNil(status.useTime)
        XCTAssertEqual(status.stateKey, "available")
    }

    func testNotMineMessageMapsToNotMine() async throws {
        let t = K60CouponPassRecorder()
        t.replies = [#"{"code":500,"msg":"无权查看该券"}"#]
        do {
            _ = try await couponService(t).status(historyID: 7301, session: try couponSession())
            XCTFail("another member's coupon must not decode as a status")
        } catch {
            XCTAssertEqual(error as? CouponCodeFailure, .notMine)
        }
        XCTAssertEqual(t.requests.first?.url?.path, "/api/coupon/status")
    }

    func testDisabledServiceSendsNothing() async throws {
        let t = K60CouponPassRecorder()
        do {
            _ = try await couponService(t, enabled: false).issue(historyID: 7301, session: try couponSession())
            XCTFail("disabled coupon service must not dispatch qr-token")
        } catch {
            XCTAssertEqual(error as? CouponCodeFailure, .disabled)
        }
        do {
            _ = try await couponService(t, enabled: false).status(historyID: 7301, session: try couponSession())
            XCTFail("disabled coupon service must not dispatch status")
        } catch {
            XCTAssertEqual(error as? CouponCodeFailure, .disabled)
        }
        XCTAssertTrue(t.requests.isEmpty)
    }

    func testPassRouteConstantsMatchSenders() {
        XCTAssertEqual(OrderPassSourceOperation.issueCoupon.path, "api/coupon/qr-token")
        XCTAssertEqual(RewardPledgeRoutes.couponQRToken, "api/coupon/qr-token")
        XCTAssertEqual(RewardPledgeRoutes.couponStatus, "api/coupon/status")
    }
}
