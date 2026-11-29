import Foundation
import XCTest
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
@testable import QuestifyCore

/// K60-B API contract pins for `api/invoice/*` (receipt `docs/release/receipts/k60-contracts-c-r3.md`).
/// Drives the real `InvoiceLaunchService` through a recording transport. Every route is POST JSON.
/// Writes open only through the service's own mutation / receipt switches, opened explicitly here.
/// Amounts, tax and eligibility stay server-owned; no payment is started.
@MainActor final class K60InvoiceContractTests: XCTestCase {
    private final class Recorder: HTTPTransport {
        var requests: [URLRequest] = []
        var replies: [Data] = []
        func send(_ request: URLRequest) async throws -> (Data, Int) {
            requests.append(request)
            guard !replies.isEmpty else { throw URLError(.notConnectedToInternet) }
            return (replies.removeFirst(), 200)
        }
    }

    private func session() throws -> InvoiceLaunchSession {
        try InvoiceLaunchSession(baseURL: URL(string: "https://invoice.test/")!, namespace: "k60-cn",
                                 accountID: 7, role: "player", epoch: 1, token: "k60-invoice-token")
    }

    private func service(_ t: Recorder, mutations: Bool = true, original: Bool = false, commands: Bool = false) throws -> InvoiceLaunchService {
        let s = try session()
        return InvoiceLaunchService(session: s, transport: t, enabled: { true }, mutationsEnabled: { mutations },
                                    originalReceiptsEnabled: { original }, commandReceiptsEnabled: { commands },
                                    current: { s })
    }

    private func envelope(_ data: String) -> Data {
        Data(("{\"code\":200,\"msg\":\"ok\",\"data\":" + data + "}").utf8)
    }

    private func jsonBody(_ request: URLRequest) throws -> [String: Any] {
        let object = try JSONSerialization.jsonObject(with: request.httpBody ?? Data())
        return try XCTUnwrap(object as? [String: Any])
    }

    private func assertPostJSON(_ request: URLRequest, _ path: String, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertEqual(request.httpMethod, "POST", file: file, line: line)
        XCTAssertEqual(request.url?.path, path, file: file, line: line)
        XCTAssertNil(request.url?.query, file: file, line: line)
        XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), "application/json; charset=utf-8", file: file, line: line)
        XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "k60-invoice-token", file: file, line: line)
    }

    private let orderRow = #"{"orderId":"30117","issuerId":9,"issuerName":"杭州城隐文化有限公司","orderSource":"registration","amount":68.00,"orderTitle":"西湖夜跑官方赛 · 个人报名","ticketName":"个人票","paymentTime":"2026-11-28 19:02:11"}"#

    private func applicationJSON(status: String = "SUBMITTED", orders: String? = nil, requestId: String = "k60-apply-1") -> String {
        let rows = orders ?? "[" + orderRow + "]"
        let parts: [String] = [
            #"{"id":51,"titleId":11,"requestId":""#, requestId,
            #"","applicationNo":"INV20261129000051","status":""#, status,
            #"","titleType":"COMPANY","titleName":"杭州示例科技有限公司","taxNoMasked":"91******0001","totalAmount":68.00,"orderCount":1,"provider":"MANUAL","invoiceNo":"25330000000012345678","rejectReason":null,"issuedAt":1795000000000,"createTime":"2026-11-29 09:10:00","orders":"#,
            rows,
            #","replayed":false,"issuerName":"杭州城隐文化有限公司","reconciliationStatus":"REQUIRED"}"#
        ]
        return parts.joined()
    }

    func testTitlesIsPostEmptyJSONAndDecodesMaskedTitles() async throws {
        let t = Recorder()
        t.replies = [envelope(#"[{"id":11,"titleType":"COMPANY","titleName":"杭州示例科技有限公司","taxNoMasked":"91******0001","isDefault":true},{"id":"12","titleType":"PERSONAL","titleName":"张三","taxNoMasked":null,"isDefault":false}]"#)]
        let titles = try await service(t).titles()
        let request = try XCTUnwrap(t.requests.first)
        assertPostJSON(request, "/api/invoice/titles")
        let body = try jsonBody(request)
        XCTAssertTrue(body.isEmpty)
        XCTAssertEqual(titles.count, 2)
        XCTAssertEqual(titles[0].id, 11)
        XCTAssertEqual(titles[0].titleType, "COMPANY")
        XCTAssertEqual(titles[0].titleName, "杭州示例科技有限公司")
        XCTAssertEqual(titles[0].taxNoMasked, "91******0001")
        XCTAssertTrue(titles[0].isDefault)
        XCTAssertEqual(titles[1].id, 12)
        XCTAssertNil(titles[1].taxNoMasked)
    }

    func testSaveTitleIsPostJSONWithDraftFieldsAndDecodesTitle() async throws {
        let t = Recorder()
        t.replies = [envelope(#"{"id":11,"titleType":"COMPANY","titleName":"杭州示例科技有限公司","taxNoMasked":"91******0001","isDefault":true}"#)]
        let draft = try InvoiceLaunchTitleDraft(titleType: "COMPANY", titleName: "杭州示例科技有限公司", taxNo: "91330100MA2K000001", isDefault: true)
        let saved = try await service(t).saveTitle(draft)
        let request = try XCTUnwrap(t.requests.first)
        assertPostJSON(request, "/api/invoice/titles/save")
        let body = try jsonBody(request)
        XCTAssertEqual(Set(body.keys), ["titleType", "titleName", "taxNo", "isDefault"])
        XCTAssertEqual(body["taxNo"] as? String, "91330100MA2K000001")
        XCTAssertEqual(body["isDefault"] as? Bool, true)
        XCTAssertEqual(saved.id, 11)
        XCTAssertEqual(saved.taxNoMasked, "91******0001")
    }

    func testDeleteTitleIsPostJSONWithIDAndAcceptsNullData() async throws {
        let t = Recorder()
        t.replies = [Data(#"{"code":200,"msg":"ok","data":null}"#.utf8)]
        try await service(t).deleteTitle(id: 11)
        let request = try XCTUnwrap(t.requests.first)
        assertPostJSON(request, "/api/invoice/titles/delete")
        let body = try jsonBody(request)
        XCTAssertEqual(Set(body.keys), ["id"])
        XCTAssertEqual(body["id"] as? Int, 11)
    }

    func testEligibleOrdersIsPostEmptyJSONAndDecodesIssuerAmountAndTitle() async throws {
        let t = Recorder()
        t.replies = [envelope("[" + orderRow + "]")]
        let orders = try await service(t).eligibleOrders()
        let request = try XCTUnwrap(t.requests.first)
        assertPostJSON(request, "/api/invoice/orders/eligible")
        let body = try jsonBody(request)
        XCTAssertTrue(body.isEmpty)
        let order = try XCTUnwrap(orders.first)
        XCTAssertEqual(order.orderId, 30117)
        XCTAssertEqual(order.issuerId, 9)
        XCTAssertEqual(order.issuerName, "杭州城隐文化有限公司")
        XCTAssertEqual(order.orderSource, "registration")
        XCTAssertEqual(order.amount, Decimal(68))
        XCTAssertEqual(order.orderTitle, "西湖夜跑官方赛 · 个人报名")
        XCTAssertEqual(order.ticketName, "个人票")
        XCTAssertEqual(order.paymentTime, .text("2026-11-28 19:02:11"))
    }

    func testApplyIsPostJSONWithRequestTitleOrderIDsOnlyAndDecodesApplication() async throws {
        let t = Recorder()
        t.replies = [envelope(applicationJSON())]
        let command = try InvoiceLaunchApply(requestId: "k60-apply-1", titleId: 11, orderIds: [30117])
        let result = try await service(t).apply(command)
        let request = try XCTUnwrap(t.requests.first)
        assertPostJSON(request, "/api/invoice/apply")
        let body = try jsonBody(request)
        XCTAssertEqual(Set(body.keys), ["requestId", "titleId", "orderIds"])
        XCTAssertEqual(body["requestId"] as? String, "k60-apply-1")
        XCTAssertEqual(body["titleId"] as? Int, 11)
        XCTAssertEqual(body["orderIds"] as? [Int], [30117])
        XCTAssertEqual(result.id, 51)
        XCTAssertEqual(result.status, .submitted)
        XCTAssertEqual(result.orders.map(\.orderId), [30117])
    }

    func testListIsPostEmptyJSONAndDecodesSummaryWithIssuerAndReconciliation() async throws {
        let t = Recorder()
        t.replies = [envelope("[" + applicationJSON(status: "PAUSED", orders: "[]") + "]")]
        let rows = try await service(t).applications()
        let request = try XCTUnwrap(t.requests.first)
        assertPostJSON(request, "/api/invoice/list")
        let body = try jsonBody(request)
        XCTAssertTrue(body.isEmpty)
        let row = try XCTUnwrap(rows.first)
        XCTAssertEqual(row.applicationNo, "INV20261129000051")
        XCTAssertEqual(row.status, .paused)
        XCTAssertEqual(row.status.playerState, .paused)
        XCTAssertEqual(row.orderCount, 1)
        XCTAssertTrue(row.orders.isEmpty)
        XCTAssertEqual(row.issuerName, "杭州城隐文化有限公司")
        XCTAssertEqual(row.reconciliationStatus, "REQUIRED")
    }

    func testDetailIsPostJSONWithIDAndDecodesEveryMPDetailField() async throws {
        let t = Recorder()
        t.replies = [envelope(applicationJSON(status: "ISSUED"))]
        let detail = try await service(t).detail(id: 51)
        let request = try XCTUnwrap(t.requests.first)
        assertPostJSON(request, "/api/invoice/detail")
        let body = try jsonBody(request)
        XCTAssertEqual(Set(body.keys), ["id"])
        XCTAssertEqual(body["id"] as? Int, 51)
        XCTAssertEqual(detail.titleId, 11)
        XCTAssertEqual(detail.status, .issued)
        XCTAssertEqual(detail.titleType, "COMPANY")
        XCTAssertEqual(detail.titleName, "杭州示例科技有限公司")
        XCTAssertEqual(detail.taxNoMasked, "91******0001")
        XCTAssertEqual(detail.issuerName, "杭州城隐文化有限公司")
        XCTAssertEqual(detail.invoiceNo, "25330000000012345678")
        XCTAssertEqual(detail.issuedAt, .epochMilliseconds(1_795_000_000_000))
        XCTAssertEqual(detail.createTime, .text("2026-11-29 09:10:00"))
        XCTAssertEqual(detail.totalAmount, Decimal(68))
        XCTAssertEqual(detail.orders.first?.orderTitle, "西湖夜跑官方赛 · 个人报名")
        XCTAssertNil(detail.rejectReason)
        XCTAssertEqual(detail.provider, "MANUAL")
    }

    func testCancelIsPostJSONWithIDAndDecodesCancelled() async throws {
        let t = Recorder()
        t.replies = [envelope(applicationJSON(status: "CANCELLED"))]
        let result = try await service(t).cancel(id: 51)
        let request = try XCTUnwrap(t.requests.first)
        assertPostJSON(request, "/api/invoice/cancel")
        let body = try jsonBody(request)
        XCTAssertEqual(Set(body.keys), ["id"])
        XCTAssertEqual(result.status, .cancelled)
    }

    func testOriginalRequestIsPostJSONWithOnlyRequestIDAndDecodesApplication() async throws {
        let t = Recorder()
        t.replies = [envelope(applicationJSON())]
        let result = try await service(t, original: true).originalApplication(requestId: "k60-apply-1")
        let request = try XCTUnwrap(t.requests.first)
        assertPostJSON(request, "/api/invoice/request")
        let body = try jsonBody(request)
        XCTAssertEqual(Set(body.keys), ["requestId"])
        XCTAssertEqual(result.requestId, "k60-apply-1")
        XCTAssertEqual(result.id, 51)
    }

    func testOriginalRequestNotFoundIsAMissNotARollback() async throws {
        let t = Recorder()
        t.replies = [Data(#"{"code":500,"errorCode":"INVOICE_NOT_FOUND"}"#.utf8)]
        do {
            _ = try await service(t, original: true).originalApplication(requestId: "k60-apply-1")
            XCTFail("a not-found original read must be reported")
        } catch {
            XCTAssertEqual(error as? InvoiceLaunchIssue, .notFound)
        }
    }

    func testSaveTitleRequestIsPostJSONWithFlattenedDraftAndRequestIDAndDecodesReceipt() async throws {
        let t = Recorder()
        t.replies = [envelope(#"{"requestId":"k60-title-1","titleId":"11","status":"SAVED"}"#)]
        let draft = try InvoiceLaunchTitleDraft(id: 11, titleType: "PERSONAL", titleName: "张三")
        let receipt = try await service(t, original: true).saveTitleWithRequest(draft, requestId: "k60-title-1")
        let request = try XCTUnwrap(t.requests.first)
        assertPostJSON(request, "/api/invoice/titles/save-request")
        let body = try jsonBody(request)
        XCTAssertEqual(Set(body.keys), ["id", "titleType", "titleName", "isDefault", "requestId"])
        XCTAssertEqual(body["requestId"] as? String, "k60-title-1")
        XCTAssertEqual(receipt.titleId, 11)
        XCTAssertEqual(receipt.status, "SAVED")
    }

    func testTitleRequestIsPostJSONWithOnlyRequestIDAndDecodesReceipt() async throws {
        let t = Recorder()
        t.replies = [envelope(#"{"requestId":"k60-title-1","titleId":11,"status":"SAVED"}"#)]
        let receipt = try await service(t, original: true).titleReceipt(requestId: "k60-title-1", targetID: 11)
        let request = try XCTUnwrap(t.requests.first)
        assertPostJSON(request, "/api/invoice/titles/request")
        let body = try jsonBody(request)
        XCTAssertEqual(Set(body.keys), ["requestId"])
        XCTAssertEqual(receipt.requestId, "k60-title-1")
    }

    func testCommandRoutesSendRequestIDAndStringTargetAndDecodeReceipt() async throws {
        let t = Recorder()
        t.replies = [
            envelope(#"{"requestId":"k60-cancel-1","operation":"CANCEL_APPLICATION","targetId":"51","outcome":"CANCELLED"}"#),
            envelope(#"{"requestId":"k60-delete-1","operation":"DELETE_TITLE","targetId":"11","outcome":"DELETED"}"#),
            envelope(#"{"requestId":"k60-cancel-1","operation":"CANCEL_APPLICATION","targetId":"51","outcome":"CANCELLED"}"#)
        ]
        let s = try service(t, commands: true)
        let cancelled = try await s.sendCommand(requestId: "k60-cancel-1", operation: .cancel, targetID: 51)
        let deleted = try await s.sendCommand(requestId: "k60-delete-1", operation: .deleteTitle, targetID: 11)
        let read = try await s.commandReceipt(requestId: "k60-cancel-1", operation: .cancel, targetID: 51)
        XCTAssertEqual(t.requests.count, 3)
        assertPostJSON(t.requests[0], "/api/invoice/cancel-request")
        assertPostJSON(t.requests[1], "/api/invoice/titles/delete-request")
        assertPostJSON(t.requests[2], "/api/invoice/commands/request")
        let cancelBody = try jsonBody(t.requests[0])
        XCTAssertEqual(Set(cancelBody.keys), ["requestId", "id"])
        XCTAssertEqual(cancelBody["id"] as? String, "51")
        let readBody = try jsonBody(t.requests[2])
        XCTAssertEqual(Set(readBody.keys), ["requestId"])
        XCTAssertEqual(cancelled.outcome, "CANCELLED")
        XCTAssertEqual(deleted.operation, .deleteTitle)
        XCTAssertEqual(read.targetId, 51)
    }

    func testWritesAndReceiptReadsStayOffWithoutTheirSwitches() async throws {
        let t = Recorder()
        let closed = try service(t, mutations: false)
        do {
            _ = try await closed.apply(InvoiceLaunchApply(requestId: "k60-apply-1", titleId: 11, orderIds: [30117]))
            XCTFail("apply must not send while mutations are off")
        } catch {
            XCTAssertNotNil(error as? InvoiceLaunchIssue)
        }
        do {
            _ = try await closed.cancel(id: 51)
            XCTFail("cancel must not send while mutations are off")
        } catch {
            XCTAssertNotNil(error as? InvoiceLaunchIssue)
        }
        let receiptsOff = try service(t)
        do {
            _ = try await receiptsOff.originalApplication(requestId: "k60-apply-1")
            XCTFail("original read must not send while original receipts are off")
        } catch {
            XCTAssertEqual(error as? InvoiceLaunchIssue, .originalReadUnavailable)
        }
        XCTAssertTrue(t.requests.isEmpty)
    }
}
