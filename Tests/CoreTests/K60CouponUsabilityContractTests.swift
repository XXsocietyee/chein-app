import Foundation
import XCTest
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
@testable import QuestifyCore

/// K60-B API contract pin for `POST /api/coupon/usability` (receipt `docs/release/receipts/k60-contracts-r3.md`, slice 20).
/// Read-only list of the player's coupons with usable / reason / face amount. No deduction, no money write.
final class K60CouponUsabilityContractTests: XCTestCase {
    private final class UsabilityRecorder: HTTPTransport {
        var requests: [URLRequest] = []
        var reply = "{\"code\":500}"
        func send(_ request: URLRequest) async throws -> (Data, Int) {
            requests.append(request)
            return (Data(reply.utf8), 200)
        }
    }

    private func commerce(_ t: UsabilityRecorder) throws -> WP07CommerceClient {
        let configuration = try APIConfiguration(baseURL: URL(string: "https://example.test/")!)
        return WP07CommerceClient(configuration: configuration, transport: t, token: "coupon-token", apiHost: "example.test")
    }

    func testUsabilityIsBodylessPostAndDecodesRowsReasonsAndFace() async throws {
        let t = UsabilityRecorder()
        t.reply = #"{"code":200,"msg":"ok","data":[{"historyId":301,"name":" 老茶馆满50减10 ","usable":true,"reason":"AVAILABLE","amount":10},{"historyId":302,"name":"新茶馆体验券","usable":false,"reason":"EXPIRED","amount":5.5},{"historyId":0,"name":"broken"}]}"#
        let c = try commerce(t)
        let rows = try await c.usability()
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/coupon/usability")
        XCTAssertNil(request.url?.query)
        XCTAssertNil(request.httpBody)
        XCTAssertNil(request.value(forHTTPHeaderField: "Content-Type"))
        XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "coupon-token")
        XCTAssertEqual(rows.count, 2)
        XCTAssertEqual(rows[0].id, "301")
        XCTAssertEqual(rows[0].name, "老茶馆满50减10")
        XCTAssertTrue(rows[0].usable)
        XCTAssertEqual(rows[0].reason, "AVAILABLE")
        XCTAssertEqual(rows[0].faceText, "10")
        XCTAssertEqual(rows[1].id, "302")
        XCTAssertFalse(rows[1].usable)
        XCTAssertEqual(rows[1].reason, "EXPIRED")
        XCTAssertEqual(rows[1].faceText, "5.5")
        XCTAssertEqual(WP07CommerceClient.couponDeductYuan, Decimal.zero)
    }

    func testUsabilityBusinessErrorIsThrownNotEmpty() async throws {
        let t = UsabilityRecorder()
        t.reply = #"{"code":401001,"msg":"login"}"#
        let c = try commerce(t)
        do {
            _ = try await c.usability()
            XCTFail("expected a business error")
        } catch {
            // dbd1766d5: a business refusal is a typed WP07CommerceRejection (MP subpackageMember/market/pass/index.js:100-104).
            XCTAssertEqual(error as? WP07CommerceRejection, WP07CommerceRejection(code: 401001, reasonCode: nil))
        }
        XCTAssertEqual(t.requests.count, 1)
    }
}
