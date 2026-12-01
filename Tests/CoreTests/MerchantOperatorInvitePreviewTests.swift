import XCTest
@testable import QuestifyCore
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

private final class InvitePreviewWire: HTTPTransport {
    var requests: [URLRequest] = []
    var reply = #"{"code":200,"msg":"操作成功","data":{"merchantName":"测试门店","roleCode":"CLERK","roleName":"店员"}}"#
    func send(_ request: URLRequest) async throws -> (Data, Int) {
        requests.append(request)
        return (Data(reply.utf8), 200)
    }
}

/// G2-wp-money WP-03: `POST /api/merchant/operators/invite/preview {token}` (MP pages/merchant/team loadInvitePreview).
final class MerchantOperatorInvitePreviewTests: XCTestCase {
    private let base = URL(string: "https://example.com/prod-api/")!
    private let invite = try! MerchantOperatorAcceptance(token: "synthetic-invite-token-0001")

    func testRequestShapeMatchesTheMiniProgram() async throws {
        let wire = InvitePreviewWire()
        let result = await MerchantOpsWp03Client(baseURL: base, transport: wire).invitePreview(invite, token: "synthetic-token")
        XCTAssertEqual(result, .ready(merchantName: "测试门店", roleName: "店员"))
        let request = try XCTUnwrap(wire.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/prod-api/api/merchant/operators/invite/preview")
        XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), "application/json")
        let body = try XCTUnwrap(request.httpBody.flatMap { try JSONSerialization.jsonObject(with: $0) as? [String: String] })
        XCTAssertEqual(body, ["token": "synthetic-invite-token-0001"])
    }

    func testSignedOutSendsNothing() async {
        let wire = InvitePreviewWire()
        let result = await MerchantOpsWp03Client(baseURL: base, transport: wire).invitePreview(invite, token: nil)
        XCTAssertEqual(result, .withheld)
        XCTAssertTrue(wire.requests.isEmpty)
    }

    func testFailuresUseServerSentenceOrMiniProgramFallback() {
        func decode(_ json: String, _ status: Int = 200) -> MerchantOperatorInvitePreview {
            MerchantOperatorInvitePreview.decode(data: Data(json.utf8), status: status)
        }
        XCTAssertEqual(decode(#"{"code":500,"msg":"邀请已过期"}"#), .invalid(message: "邀请已过期"))
        XCTAssertEqual(decode(#"{"code":500,"msg":"INVITE_EXPIRED"}"#), .invalid(message: nil), "machine codes are never shown")
        XCTAssertEqual(decode(#"{"code":200,"data":{"merchantName":"店"}}"#), .invalid(message: nil), "both names are required")
        XCTAssertEqual(decode(#"{"code":200,"msg":"操作成功","data":null}"#), .invalid(message: nil))
        XCTAssertEqual(decode("<html>", 502), .invalid(message: nil))
    }
}
