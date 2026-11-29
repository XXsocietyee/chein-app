import Foundation
import XCTest
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
@testable import QuestifyCore

/// K60-B API contract pin for `api/order-center/detail` (receipt `docs/release/receipts/k60-contracts-c-r3.md`).
/// Drives the real `OrderCenterDetailService` through a recording transport. Read only: the status is the
/// server's own `statusText`, the app never decides an order is paid. No money write.
@MainActor final class K60OrderCenterContractTests: XCTestCase {
    private final class Recorder: HTTPTransport {
        var requests: [URLRequest] = []
        var reply = Data()
        func send(_ request: URLRequest) async throws -> (Data, Int) { requests.append(request); return (reply, 200) }
    }

    private func service(_ t: Recorder, enabled: Bool = true) -> OrderCenterDetailService {
        OrderCenterDetailService(baseURL: URL(string: "https://orders.test/")!, transport: t, token: { "test-token" }, enabled: { enabled })
    }

    private func envelope(_ data: String) -> Data {
        Data(("{\"code\":200,\"msg\":\"ok\",\"data\":" + data + "}").utf8)
    }

    private func urlFormNames(_ request: URLRequest) -> Set<String> {
        let text = String(decoding: request.httpBody ?? Data(), as: UTF8.self)
        return Set(text.split(separator: "&").compactMap { pair in pair.split(separator: "=", maxSplits: 1).first.map(String.init) })
    }

    func testDetailIsPostFormWithOutTradeNoAndDecodesSummary() async throws {
        let t = Recorder()
        t.reply = envelope(#"{"kind":"REGISTRATION","id":"30117","orderNo":"REG20261128000117","title":"西湖夜跑官方赛 · 个人报名","statusText":"已支付","amountText":"68.00","createdAtText":"2026-11-28 19:02"}"#)
        let summary = try await service(t).detail(outTradeNo: "REG20261128000117")
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/order-center/detail")
        XCTAssertNil(request.url?.query)
        XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), "application/x-www-form-urlencoded; charset=utf-8")
        XCTAssertEqual(urlFormNames(request), ["outTradeNo"])
        XCTAssertEqual(summary.kind, .registration)
        XCTAssertEqual(summary.id, "30117")
        XCTAssertEqual(summary.orderNo, "REG20261128000117")
        XCTAssertEqual(summary.title, "西湖夜跑官方赛 · 个人报名")
        XCTAssertEqual(summary.statusText, "已支付")
        XCTAssertEqual(summary.amountText, "68.00")
        XCTAssertEqual(summary.createdAtText, "2026-11-28 19:02")
    }

    func testDetailWithMalformedAmountIsRefused() async throws {
        let t = Recorder()
        t.reply = envelope(#"{"kind":"COMMERCE","id":"9","orderNo":"C1","title":"x","statusText":"待支付","amountText":"¥12"}"#)
        do {
            _ = try await service(t).detail(outTradeNo: "COM000009")
            XCTFail("a non-decimal amount must be refused")
        } catch {
            XCTAssertEqual(error as? OrderCenterIssue, .malformed)
        }
        XCTAssertEqual(t.requests.count, 1)
    }

    func testDisabledOrBadLinkSendsNothing() async throws {
        let t = Recorder()
        do {
            _ = try await service(t, enabled: false).detail(outTradeNo: "REG20261128000117")
            XCTFail("disabled entry must not send")
        } catch {
            XCTAssertEqual(error as? OrderCenterIssue, .disabled)
        }
        do {
            _ = try await service(t).detail(outTradeNo: "a b")
            XCTFail("bad link must not send")
        } catch {
            XCTAssertEqual(error as? OrderCenterIssue, .invalidLink)
        }
        XCTAssertTrue(t.requests.isEmpty)
    }
}
