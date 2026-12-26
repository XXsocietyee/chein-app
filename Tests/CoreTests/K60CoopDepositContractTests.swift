import Foundation
import XCTest
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
@testable import QuestifyCore

/// K60-B API contract pins (receipt `docs/release/receipts/k60-contracts-r3.md`): merchant-side cooperation
/// deposit writes (`api/coop/deposit/create/app`, `api/coop/deposit/refund/retry`). MONEY routes: request shape only.
/// The senders are `MerchantGapOperationsClient` and `MerchantRound4Client`, opened only through their own
/// `allowsMoneyWrite:` argument (TEST-only); no release switch is touched. Closed gates must send nothing.
/// `/api/coop/deposit/create` (no `/app`) appears in the MP coop list spec but has no native sender.
private final class K60CoopDepositRecorder: HTTPTransport {
    var requests: [URLRequest] = []
    var reply = #"{"code":200,"msg":"操作成功","data":null}"#
    func send(_ request: URLRequest) async throws -> (Data, Int) {
        requests.append(request)
        return (Data(reply.utf8), 200)
    }
}

final class K60CoopDepositContractTests: XCTestCase {
    private let base = URL(string: "https://coop.example.test/prod-api/")!
    private let depositToken = "k60-coop-deposit-token"

    private func configuration() throws -> APIConfiguration { try APIConfiguration(baseURL: base) }

    private func onlyRequest(_ recorder: K60CoopDepositRecorder) throws -> URLRequest {
        XCTAssertEqual(recorder.requests.count, 1)
        return try XCTUnwrap(recorder.requests.first)
    }

    private func bodyText(_ request: URLRequest) throws -> String {
        String(decoding: try XCTUnwrap(request.httpBody), as: UTF8.self)
    }

    private func assertPost(_ request: URLRequest, path: String, contentTypePrefix: String) {
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/prod-api/" + path)
        XCTAssertNil(request.url?.query)
        XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), depositToken)
        let contentType = request.value(forHTTPHeaderField: "Content-Type") ?? ""
        XCTAssertTrue(contentType.hasPrefix(contentTypePrefix))
    }

    // MARK: api/coop/deposit/create/app

    func testDepositCreateAppFromInviteIsJSONPostWithInviteID() async throws {
        let recorder = K60CoopDepositRecorder()
        let client = MerchantGapOperationsClient(configuration: try configuration(), transport: recorder)
        let sent = try await client.createDeposit(inviteID: 318, token: depositToken, allowsMoneyWrite: true)
        XCTAssertTrue(sent)
        let request = try onlyRequest(recorder)
        assertPost(request, path: "api/coop/deposit/create/app", contentTypePrefix: "application/json")
        XCTAssertEqual(try bodyText(request), #"{"inviteId":318}"#)
        XCTAssertEqual(CoopFlowFinancialContract.depositCreatePath, "api/coop/deposit/create/app")
    }

    func testDepositCreateAppFromCoopIsJSONPostWithInviteID() async throws {
        let recorder = K60CoopDepositRecorder()
        let client = MerchantRound4Client(configuration: try configuration(), transport: recorder)
        let sent = try await client.createCoopDepositApp(coopID: 52, token: depositToken, allowsMoneyWrite: true)
        XCTAssertTrue(sent)
        let request = try onlyRequest(recorder)
        assertPost(request, path: "api/coop/deposit/create/app", contentTypePrefix: "application/json")
        let object = try JSONSerialization.jsonObject(with: try XCTUnwrap(request.httpBody)) as? [String: Any]
        let body = try XCTUnwrap(object)
        XCTAssertEqual(body.keys.sorted(), ["inviteId"])
        XCTAssertEqual(body["inviteId"] as? Int, 52)
    }

    func testDepositCreateClosedGatesSendNothing() async throws {
        let recorder = K60CoopDepositRecorder()
        let config = try configuration()
        let operations = MerchantGapOperationsClient(configuration: config, transport: recorder)
        let round4 = MerchantRound4Client(configuration: config, transport: recorder)
        let createdFromInvite = try await operations.createDeposit(inviteID: 318, token: depositToken, allowsMoneyWrite: false)
        let createdFromCoop = try await round4.createCoopDepositApp(coopID: 52, token: depositToken, allowsMoneyWrite: false)
        XCTAssertFalse(createdFromInvite)
        XCTAssertFalse(createdFromCoop)
        XCTAssertTrue(recorder.requests.isEmpty)
    }

    // MARK: api/coop/deposit/refund/retry

    func testDepositRefundRetryIsJSONPostWithInviteIDAndReceiptKeepsServerMessage() async throws {
        let recorder = K60CoopDepositRecorder()
        recorder.reply = #"{"code":200,"msg":"退款已重新提交","data":{"refundState":"PENDING"}}"#
        let client = MerchantGapOperationsClient(configuration: try configuration(), transport: recorder)
        let sent = try await client.retryDepositRefund(inviteID: 318, token: depositToken, allowsMoneyWrite: true)
        XCTAssertTrue(sent)
        let request = try onlyRequest(recorder)
        assertPost(request, path: "api/coop/deposit/refund/retry", contentTypePrefix: "application/json")
        XCTAssertEqual(try bodyText(request), #"{"inviteId":318}"#)
        XCTAssertEqual(CoopFlowFinancialContract.refundRetryPath, "api/coop/deposit/refund/retry")
        let envelope = try JSONDecoder().decode(CoopFlowJSON.self, from: Data(recorder.reply.utf8))
        XCTAssertEqual(try CoopFlowFinancialContract.refundReceipt(envelope), "退款已重新提交")
    }

    func testDepositRefundRetryClosedGateSendsNothing() async throws {
        let recorder = K60CoopDepositRecorder()
        let client = MerchantGapOperationsClient(configuration: try configuration(), transport: recorder)
        let sent = try await client.retryDepositRefund(inviteID: 318, token: depositToken, allowsMoneyWrite: false)
        XCTAssertFalse(sent)
        XCTAssertTrue(recorder.requests.isEmpty)
    }

    /// The mini-program's seven `refundState` values; anything else is no state, never a success.
    func testDepositRefundReceiptReadsTheServerState() async throws {
        let recorder = K60CoopDepositRecorder()
        let client = MerchantGapOperationsClient(configuration: try configuration(), transport: recorder)
        for state in CoopDepositRefundState.allCases {
            recorder.reply = #"{"code":200,"msg":"ok","data":{"depositStatus":2,"refundState":"\#(state.rawValue)","channelConfirmed":false}}"#
            let receipt = try await client.requestDepositRefund(inviteID: 42, token: depositToken, allowsMoneyWrite: true)
            XCTAssertEqual(receipt?.state, state)
        }
        XCTAssertEqual(CoopDepositRefundState.allCases.count, 7)
        let request = try XCTUnwrap(recorder.requests.first)
        assertPost(request, path: "api/coop/deposit/refund/retry", contentTypePrefix: "application/json")
        XCTAssertEqual(try bodyText(request), #"{"inviteId":42}"#)
        for data in ["{}", #"{"refundState":"NEW_ONE"}"#, #"{"refundState":7}"#] {
            recorder.reply = #"{"code":200,"msg":"操作成功","data":\#(data)}"#
            let receipt = try await client.requestDepositRefund(inviteID: 42, token: depositToken, allowsMoneyWrite: true)
            XCTAssertNotNil(receipt)
            XCTAssertNil(receipt?.state)
        }
        let sent = recorder.requests.count
        let withheld = try await client.requestDepositRefund(inviteID: 42, token: depositToken, allowsMoneyWrite: false)
        XCTAssertNil(withheld)
        XCTAssertEqual(recorder.requests.count, sent)
    }
}
