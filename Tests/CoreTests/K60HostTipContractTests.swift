import Foundation
import XCTest
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
@testable import QuestifyCore

/// K60-B API contract pins for the host-tip routes (receipt `docs/release/receipts/k60-contracts-c-r3.md`).
/// Money-adjacent: only the request shape and the read decoders are pinned. No pay step exists for host
/// tips, no switch is changed here, and `prepare` never reports a payment success.
final class K60HostTipContractTests: XCTestCase {
    private final class Recorder: HTTPTransport {
        var requests: [URLRequest] = []
        var reply = Data()
        var status = 200
        func send(_ request: URLRequest) async throws -> (Data, Int) { requests.append(request); return (reply, status) }
    }

    private let token = "test-token"

    private func source(_ t: Recorder) throws -> HostTipSource {
        try HostTipSource(configuration: APIConfiguration(baseURL: URL(string: "https://tip.test/")!), transport: t,
                          nowMillis: { 1_800_000_000_000 }, entropy: { "abcd1234" })
    }

    private func bodyObject(_ request: URLRequest) throws -> [String: Any] {
        let body = try XCTUnwrap(request.httpBody)
        return try XCTUnwrap(try JSONSerialization.jsonObject(with: body) as? [String: Any])
    }

    private func envelope(_ data: String) -> Data {
        Data(("{\"code\":200,\"msg\":\"ok\",\"data\":" + data + "}").utf8)
    }

    func testConfigMineIsGetWithoutBodyAndDecodesClubConfigs() async throws {
        let t = Recorder()
        t.reply = envelope(#"[{"clubId":7,"enabled":true,"minAmount":5,"currency":"CNY","channelFeeBearer":1},{"clubId":8,"enabled":false,"minAmount":"2.5","currency":"USD","channelFeeBearer":3,"reasonCode":"CHANNEL_NOT_ENABLED"}]"#)
        let envelope = try await source(t).configs(token: token)
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/api/host-tip/config/mine")
        XCTAssertNil(request.url?.query)
        XCTAssertNil(request.httpBody)
        XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), token)
        let rows = try XCTUnwrap(HostTipSource.configs(in: envelope))
        XCTAssertEqual(rows.count, 2)
        XCTAssertEqual(rows[0].clubID, "7")
        XCTAssertTrue(rows[0].enabled)
        XCTAssertEqual(rows[0].minAmountText, "¥5.00")
        XCTAssertEqual(rows[0].currency, "CNY")
        XCTAssertEqual(rows[0].channelFeeBearer, 1)
        XCTAssertFalse(rows[0].channelClosed)
        XCTAssertEqual(rows[1].minAmountText, "¥2.50")
        XCTAssertNil(rows[1].channelFeeBearer)
        XCTAssertTrue(rows[1].channelClosed)
    }

    func testSaveConfigIsPostJSONWithExactFieldsAndNoShareOrPayout() async throws {
        let t = Recorder()
        t.reply = envelope("null")
        let envelope = try await source(t).saveConfig(clubID: "7", enabled: true, minAmount: "5", currency: "CNY", channelFeeBearer: 0, token: token)
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/host-tip/config")
        XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), "application/json")
        let body = try bodyObject(request)
        XCTAssertEqual(Set(body.keys), ["clubId", "enabled", "minAmount", "currency", "channelFeeBearer"])
        XCTAssertEqual(body["clubId"] as? Int, 7)
        XCTAssertEqual(body["currency"] as? String, "CNY")
        XCTAssertEqual(body["channelFeeBearer"] as? Int, 0)
        XCTAssertNil(body["hostSharePercent"])
        XCTAssertTrue(envelope.ok)
    }

    func testPrepareIsPostJSONWithHostAmountRequestIDClubNoteAndIsNeverAPayment() async throws {
        let t = Recorder()
        t.reply = envelope(#"{"id":9,"payable":true,"status":"AWAITING_PAYMENT","amount":12.5,"currency":"CNY"}"#)
        let envelope = try await source(t).prepare(hostMemberID: "42", clubID: "7", amount: "12.5", note: "谢谢带队", token: token)
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/host-tip/prepare")
        let body = try bodyObject(request)
        XCTAssertEqual(Set(body.keys), ["hostMemberId", "amount", "requestId", "clubId", "note"])
        XCTAssertEqual(body["hostMemberId"] as? Int, 42)
        XCTAssertEqual(body["clubId"] as? Int, 7)
        XCTAssertEqual(body["note"] as? String, "谢谢带队")
        let requestID = try XCTUnwrap(body["requestId"] as? String)
        XCTAssertTrue(requestID.hasPrefix("htip-"))
        XCTAssertTrue(requestID.hasSuffix("-abcd1234"))
        for refused in ["hostSharePercent", "payChannel", "payAmount", "price", "payableAmount"] {
            XCTAssertNil(body[refused], refused)
        }
        let fact = try XCTUnwrap(HostTipSource.prepareFact(envelope))
        XCTAssertTrue(fact.payable)
        XCTAssertFalse(fact.paymentSucceeded)
        XCTAssertEqual(fact.intentID, "9")
        XCTAssertEqual(fact.status, "AWAITING_PAYMENT")
        XCTAssertEqual(fact.amountText, "¥12.50")
    }

    func testPrepareWithoutClubOrNoteSendsOnlyHostAmountRequestIDAndChannelOffIsUnavailable() async throws {
        let t = Recorder()
        t.status = 501
        t.reply = Data(#"{"code":501,"reasonCode":"CHANNEL_NOT_ENABLED","msg":"未开通","data":{"id":10,"payable":false,"status":"CHANNEL_UNSUPPORTED","amount":8}}"#.utf8)
        let envelope = try await source(t).prepare(hostMemberID: "42", clubID: "0", amount: "8", note: "  ", token: token)
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.url?.path, "/api/host-tip/prepare")
        let body = try bodyObject(request)
        XCTAssertEqual(Set(body.keys), ["hostMemberId", "amount", "requestId"])
        XCTAssertTrue(envelope.confirmed)
        let fact = try XCTUnwrap(HostTipSource.prepareFact(envelope))
        XCTAssertTrue(fact.unavailable)
        XCTAssertFalse(fact.payable)
        XCTAssertFalse(fact.paymentSucceeded)
        XCTAssertEqual(fact.reasonCode, "CHANNEL_NOT_ENABLED")
    }

    func testIntentMineIsGetWithoutBodyAndDecodesStatusAmountAndCancelFlag() async throws {
        let t = Recorder()
        t.reply = envelope(#"[{"id":9,"status":"AWAITING_PAYMENT","amount":"12.5","currency":"CNY"},{"id":"11","status":"CANCELLED","amount":3,"currency":"USD"},{"id":0,"status":"CREATED"}]"#)
        let envelope = try await source(t).intents(token: token)
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/api/host-tip/intent/mine")
        XCTAssertNil(request.httpBody)
        let rows = try XCTUnwrap(HostTipSource.intents(in: envelope))
        XCTAssertEqual(rows.count, 2)
        XCTAssertEqual(rows[0].id, "9")
        XCTAssertEqual(rows[0].amountText, "¥12.50")
        XCTAssertTrue(rows[0].canCancel)
        XCTAssertEqual(rows[1].id, "11")
        XCTAssertEqual(rows[1].status, "CANCELLED")
        XCTAssertEqual(rows[1].amountText, "USD 3.00")
        XCTAssertFalse(rows[1].canCancel)
    }

    func testCancelIsBodilessPostToIntentAndABadIDIsNotSent() async throws {
        let t = Recorder()
        t.reply = envelope("null")
        let envelope = try await source(t).cancel(intentID: "9", token: token)
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/host-tip/intent/9/cancel")
        XCTAssertNil(request.httpBody)
        XCTAssertTrue(envelope.ok)
        do {
            _ = try await source(t).cancel(intentID: "9/../pay", token: token)
            XCTFail("bad intent id sent")
        } catch {
            XCTAssertEqual(error as? HostTipRefusal, .invalidRequest)
        }
        XCTAssertEqual(t.requests.count, 1)
    }
}
