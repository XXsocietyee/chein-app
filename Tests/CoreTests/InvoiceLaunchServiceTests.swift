import XCTest
import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
@testable import QuestifyCore

@MainActor enum InvoiceLaunchTestSupport {
    static func session(account: Int64 = 7, epoch: UInt64 = 1, namespace: String = "synthetic-cn",
                        role: String = "player", token: String = "synthetic-invoice-token") throws -> InvoiceLaunchSession {
        try .init(baseURL: URL(string: "https://example.com/native")!, namespace: namespace,
                  accountID: account, role: role, epoch: epoch, token: token)
    }
    static func data(_ object: Any) throws -> Data { try JSONSerialization.data(withJSONObject: object, options: [.sortedKeys]) }
    static func success(_ object: Any) throws -> (Data, Int) { (try data(["code": 200, "data": object]), 200) }
    static func failure(_ code: String) throws -> (Data, Int) { (try data(["code": 500, "errorCode": code]), 200) }
    static var title: [String: Any] {
        ["id": 11, "titleType": "PERSONAL", "titleName": "Synthetic title", "isDefault": false, "taxNoMasked": NSNull()]
    }
    static func application(id: Int64 = 51, status: String = "SUBMITTED", orders: [Int64] = [21, 22]) -> [String: Any] {
        ["id": id, "applicationNo": "SYNTHETIC-51", "status": status, "titleType": "PERSONAL",
         "titleName": "Synthetic title", "taxNoMasked": NSNull(), "totalAmount": 14.25,
         "orderCount": orders.count, "provider": "MANUAL", "invoiceNo": NSNull(), "rejectReason": NSNull(),
         "issuedAt": NSNull(), "createTime": "2026-11-04 00:00:00", "replayed": false,
         "orders": orders.map { ["orderId": $0, "orderSource": "registration", "amount": 7.125,
                                  "orderTitle": "Synthetic order", "ticketName": NSNull(), "paymentTime": 1_794_000_000_000] }]
    }
    @MainActor final class Memory: InvoiceLaunchStorage {
        var values: [String: Data] = [:]
        var failWrite = false, ignoreWrite = false, failRemove = false
        var writeCount = 0
        func read(_ key: String) throws -> Data? { values[key] }
        func write(_ data: Data, key: String) throws {
            writeCount += 1
            if failWrite { throw InvoiceLaunchIssue.storageUnavailable }
            if !ignoreWrite { values[key] = data }
        }
        func remove(_ key: String) throws {
            if failRemove { throw InvoiceLaunchIssue.storageUnavailable }
            values.removeValue(forKey: key)
        }
    }
    @MainActor final class Wire: HTTPTransport {
        var requests: [URLRequest] = []
        var responses: [(Data, Int)] = []
        var beforeSend: (() throws -> Void)?
        var afterSend: (() -> Void)?
        var failNext = false
        var suspended: CheckedContinuation<(Data, Int), Never>?
        var suspendNext = false
        func send(_ request: URLRequest) async throws -> (Data, Int) {
            requests.append(request); try beforeSend?()
            if failNext { failNext = false; throw URLError(.timedOut) }
            if suspendNext { suspendNext = false; return await withCheckedContinuation { suspended = $0 } }
            guard !responses.isEmpty else { throw URLError(.notConnectedToInternet) }
            let response = responses.removeFirst(); afterSend?(); return response
        }
    }
    @MainActor final class Harness {
        let captured: InvoiceLaunchSession
        var current: InvoiceLaunchSession?
        var enabled = true, mutations = true, originalReceipts = false, unauthorized = 0
        let memory: Memory, wire = Wire()
        lazy var service = InvoiceLaunchService(session: captured, transport: wire,
            enabled: { [unowned self] in enabled }, mutationsEnabled: { [unowned self] in mutations },
            originalReceiptsEnabled: { [unowned self] in originalReceipts },
            current: { [unowned self] in current }, unauthorized: { [unowned self] in unauthorized += 1 })
        lazy var store = InvoiceLaunchPendingStore(session: captured, storage: memory)
        init(memory: Memory? = nil, captured: InvoiceLaunchSession? = nil) throws {
            self.captured = try captured ?? session(); current = self.captured; self.memory = memory ?? Memory()
        }
        func coordinator() throws -> InvoiceLaunchCoordinator { try .init(service: service, store: store) }
        func command() throws -> InvoiceLaunchApply { try .init(requestId: "synthetic-original-request", titleId: 11, orderIds: [21, 22]) }
    }
    static func expect(_ expected: InvoiceLaunchIssue, _ operation: () async throws -> Void,
                       file: StaticString = #filePath, line: UInt = #line) async {
        do { try await operation(); XCTFail("Expected \(expected)", file: file, line: line) }
        catch { XCTAssertEqual(error as? InvoiceLaunchIssue, expected, file: file, line: line) }
    }
}

@MainActor final class InvoiceLaunchServiceTests: XCTestCase {
    private typealias S = InvoiceLaunchTestSupport
    func testFrozenRouteInventoryAndDefaultClosed() async throws {
        XCTAssertEqual(InvoiceLaunchRoute.allCases.count, 11)
        XCTAssertEqual(InvoiceLaunchRoute.allCases.filter { !$0.needsOriginalReceipts }.count, 8)
        XCTAssertEqual(Set(InvoiceLaunchRoute.allCases.filter(\.needsOriginalReceipts).map(\.rawValue)), ["request", "titles/request", "titles/save-request"])
        let wire = S.Wire(), session = try S.session()
        let service = InvoiceLaunchService(session: session, transport: wire, current: { session })
        await S.expect(.disabled) { _ = try await service.titles() }
        XCTAssertTrue(wire.requests.isEmpty)
    }
    func testTitleRequestUsesFrozenJSONRawAuthorizationAndMaskOnly() async throws {
        let h = try S.Harness(); h.wire.responses = [try S.success([S.title])]
        let titles = try await h.service.titles(); XCTAssertEqual(titles.first?.id, 11)
        let request = try XCTUnwrap(h.wire.requests.first)
        XCTAssertEqual(request.url?.path, "/native/api/invoice/titles")
        XCTAssertEqual(request.httpMethod, "POST"); XCTAssertEqual(request.httpBody, Data("{}".utf8))
        XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "synthetic-invoice-token")
        XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), "application/json; charset=utf-8")
        var unsafe = S.title; unsafe["taxNoMasked"] = "913456789012345678"
        h.wire.responses = [try S.success([unsafe])]
        await S.expect(.malformed) { _ = try await h.service.titles() }
    }
    func testServerAmountsRemainExactAndSummaryMayHaveNoLines() async throws {
        let h = try S.Harness(); var summary = S.application(); summary["orders"] = []
        h.wire.responses = [try S.success(S.application()), try S.success([summary])]
        let app = try await h.service.detail(id: 51)
        XCTAssertEqual(app.totalAmount, Decimal(string: "14.25"))
        XCTAssertEqual(app.orders[0].amount, Decimal(string: "7.125"))
        XCTAssertEqual(app.orders[0].paymentTime, .epochMilliseconds(1_794_000_000_000))
        let rows = try await h.service.applications(); XCTAssertTrue(rows[0].orders.isEmpty)
    }
    func testMismatchedIDsAndFutureStatusFailClosed() async throws {
        let h = try S.Harness(); h.wire.responses = [try S.success(S.application(id: 52)), try S.success(S.application(status: "SYNTHETIC_FUTURE_STATUS"))]
        await S.expect(.malformed) { _ = try await h.service.detail(id: 51) }
        do { _ = try await h.service.detail(id: 51); XCTFail("Future contract must not be silently enabled") } catch {}
    }
    func testSessionChangesBeforeAndDuringReadFenceResults() async throws {
        let h = try S.Harness(); h.current = try S.session(account: 8)
        await S.expect(.staleSession) { _ = try await h.service.titles() }; XCTAssertTrue(h.wire.requests.isEmpty)
        h.current = h.captured
        await S.expect(.staleSession) { _ = try await h.service.titles() }
        let other = try S.Harness(); other.wire.responses = [try S.success([S.title])]
        other.wire.afterSend = { other.current = nil }
        await S.expect(.staleSession) { _ = try await other.service.titles() }
    }
    func testAuthenticationFailureIsReportedOnlyToMatchingSession() async throws {
        let h = try S.Harness(); h.wire.responses = [(Data("{}".utf8), 401)]
        await S.expect(.unauthorized) { _ = try await h.service.titles() }; XCTAssertEqual(h.unauthorized, 1)
        h.wire.responses = [(Data("{}".utf8), 401)]; h.wire.afterSend = { h.current = nil }
        await S.expect(.staleSession) { _ = try await h.service.titles() }; XCTAssertEqual(h.unauthorized, 1)
    }
    func testEverySessionDimensionInvalidatesRetainedService() async throws {
        for replacement in [try S.session(epoch: 2), try S.session(role: "merchant"),
                            try S.session(token: "synthetic-rotated-token"), try S.session(namespace: "synthetic-us")] {
            let h = try S.Harness(); h.current = replacement
            await S.expect(.staleSession) { _ = try await h.service.eligibleOrders() }
            XCTAssertTrue(h.wire.requests.isEmpty)
        }
    }
    func testIssuedInvoiceNumberNeverFabricatesDownloadableDocument() async throws {
        let h = try S.Harness(); var issued = S.application(status: "ISSUED"); issued["invoiceNo"] = "SYNTHETIC-INVOICE-51"
        h.wire.responses = [try S.success(issued)]
        let application = try await h.service.detail(id: 51)
        XCTAssertEqual(application.invoiceNo, "SYNTHETIC-INVOICE-51")
        XCTAssertEqual(application.documentStatus, .unknown)
        XCTAssertEqual(h.wire.requests.count, 1)
    }
    func testFrozenDeletionAcknowledgementPermitsAbsentOrNullDataOnly() async throws {
        let h = try S.Harness()
        h.wire.responses = [(try S.data(["code": 200]), 200), try S.success(NSNull())]
        try await h.service.deleteTitle(id: 11); try await h.service.deleteTitle(id: 11)
        XCTAssertEqual(h.wire.requests.map { $0.url!.lastPathComponent }, ["delete", "delete"])
    }
    func testMismatchedSavedTitleIDCannotBecomeCheckpointEvidence() async throws {
        let h = try S.Harness(); var other = S.title; other["id"] = 12
        h.wire.responses = [try S.success(other)]
        let draft = try InvoiceLaunchTitleDraft(id: 11, titleType: "PERSONAL", titleName: "Synthetic title")
        await S.expect(.outcomeUnknown) { _ = try await h.coordinator().saveTitle(draft) }
        XCTAssertNil(try h.store.load()?.acknowledgedTitleID)
        XCTAssertEqual(h.wire.requests.count, 1)
    }
    func testC6StringIDsDecodeWithoutPrecisionLoss() async throws {
        let h = try S.Harness(); var title = S.title; title["id"] = "9223372036854775807"
        h.wire.responses = [try S.success([title])]
        let titles = try await h.service.titles(); XCTAssertEqual(titles.first?.id, Int64.max)
        var app = S.application(); app["id"] = "51"; app["requestId"] = "original"
        app["orders"] = [["orderId": "21", "amount": 7.125], ["orderId": "22", "amount": 7.125]]
        h.wire.responses = [try S.success(app)]
        let value = try await h.service.detail(id: 51)
        XCTAssertEqual(value.orders.map(\.orderId), [21, 22]); XCTAssertEqual(value.requestId, "original")
    }
    func testMalformedStringIDsNeverBecomeAnotherEntity() async throws {
        let values: [Any] = ["0", "-1", "01", "+1", " 11", "11.0", "1e1", "9223372036854775808", true, 11.5]
        for value in values {
            let h = try S.Harness(); var title = S.title; title["id"] = value
            h.wire.responses = [try S.success([title])]
            do { _ = try await h.service.titles(); XCTFail("Expected invalid ID rejection") } catch {}
        }
    }
    func testEligibleIssuerProjectionIsOptionalAndExact() async throws {
        let h = try S.Harness()
        h.wire.responses = [try S.success([["orderId": "21", "issuerId": "9007199254740993", "issuerName": "Synthetic issuer", "amount": 7.125],
                                          ["orderId": "22", "issuerId": NSNull(), "amount": 1]])]
        let orders = try await h.service.eligibleOrders()
        XCTAssertEqual(orders[0].issuerId, 9_007_199_254_740_993); XCTAssertEqual(orders[0].issuerName, "Synthetic issuer")
        XCTAssertNil(orders[1].issuerId)
    }
    func testOriginalReadsAreSeparatelyClosedByDefault() async throws {
        let h = try S.Harness()
        await S.expect(.originalReadUnavailable) { _ = try await h.service.originalApplication(requestId: "original") }
        await S.expect(.originalReadUnavailable) { _ = try await h.service.titleReceipt(requestId: "original") }
        XCTAssertTrue(h.wire.requests.isEmpty)
    }
    func testOriginalReadRequiresExactRequestIdentity() async throws {
        let h = try S.Harness(); h.originalReceipts = true
        for request: String? in [nil, "other"] {
            var app = S.application(); app["requestId"] = request
            h.wire.responses = [try S.success(app)]
            await S.expect(.malformed) { _ = try await h.service.originalApplication(requestId: "original") }
        }
    }
    func testTitleReceiptRejectsWrongIdentityStatusAndTarget() async throws {
        let h = try S.Harness(); h.originalReceipts = true
        for receipt in [["requestId": "other", "titleId": "11", "status": "SAVED"],
                        ["requestId": "original", "titleId": "12", "status": "SAVED"],
                        ["requestId": "original", "titleId": "11", "status": "PENDING"]] {
            h.wire.responses = [try S.success(receipt)]
            await S.expect(.malformed) { _ = try await h.service.titleReceipt(requestId: "original", targetID: 11) }
        }
    }
    func testOriginalNotFoundIsUnknownNotRollback() async throws {
        let h = try S.Harness(); h.originalReceipts = true
        h.wire.responses = [try S.failure("INVOICE_NOT_FOUND"), try S.failure("INVOICE_NOT_FOUND")]
        await S.expect(.notFound) { _ = try await h.service.originalApplication(requestId: "original") }
        await S.expect(.notFound) { _ = try await h.service.titleReceipt(requestId: "original") }
    }
    func testOriginalReadGrantRevokedDuringResponseCannotBeAccepted() async throws {
        let h = try S.Harness(); h.originalReceipts = true
        h.wire.responses = [try S.success(["requestId": "original", "titleId": "11", "status": "SAVED"])]
        h.wire.afterSend = { h.originalReceipts = false }
        await S.expect(.originalReadUnavailable) { _ = try await h.service.titleReceipt(requestId: "original") }
    }

}

/// QA-180: 发票详情 showed the network-style 发票申请加载失败 although `POST api/invoice/detail` answered 200.
/// The reply is `UserInvoiceServiceImpl.applicationView` (+ order lines from `selectOrderLines`), read in the
/// mini-program by `subpackageMember/utils/user-invoice.js` `application()` / `order()`, which accepts a decimal-text
/// amount, a null or missing title snapshot and an unreadable issuer id. Those failed the native decode, and the
/// decode error left `read` as `.unavailable` (the transport bucket).
@MainActor final class InvoiceLaunchDetailLiveShapeTests: XCTestCase {
    private typealias S = InvoiceLaunchTestSupport
    private func reply(_ body: String) -> (Data, Int) { (Data(body.utf8), 200) }
    /// One live-shaped detail: string ids, Jackson ISO dates, amounts as the MP-accepted decimal text, no title
    /// snapshot, a blank issuer id, an order without a title, and fields the snapshot server does not send yet.
    private let liveDetail = #"""
    {"code":200,"msg":"操作成功","data":{"id":"880051","requestId":"E621E1F8-C36C-495A-93FC-0C247A3E6E5F",
    "applicationNo":"INV20261220000051","status":"SUBMITTED","titleType":null,"titleName":null,"taxNoMasked":null,
    "totalAmount":"0.01","orderCount":1,"provider":"MANUAL","invoiceNo":null,"rejectReason":null,"issuedAt":null,
    "createTime":"2026-12-20T10:31:05.000+08:00","orders":[{"orderSource":"registration","orderId":"7300117",
    "amount":"0.01","orderTitle":null,"ticketName":"个人票","paymentTime":"2026-12-20T10:30:00.000+08:00","issuerId":""}],
    "issuerName":"开票单位一"}}
    """#

    func testLiveShapedDetailReplyDecodesInsteadOfFailingAsNetwork() async throws {
        let h = try S.Harness(); h.wire.responses = [reply(liveDetail)]
        let detail = try await h.service.detail(id: 880_051)
        let body = try JSONSerialization.jsonObject(with: XCTUnwrap(h.wire.requests.first?.httpBody)) as? [String: Any]
        XCTAssertEqual(h.wire.requests.first?.url?.path, "/native/api/invoice/detail")
        XCTAssertEqual(body?["id"] as? Int, 880_051)
        XCTAssertEqual(detail.id, 880_051)
        XCTAssertEqual(detail.status, .submitted)
        XCTAssertEqual(detail.totalAmount, Decimal(string: "0.01"))
        XCTAssertEqual(detail.titleType, ""); XCTAssertEqual(detail.titleName, "")
        XCTAssertEqual(detail.createTime, .text("2026-12-20T10:31:05.000+08:00"))
        XCTAssertEqual(detail.issuerName, "开票单位一")
        let order = try XCTUnwrap(detail.orders.first)
        XCTAssertEqual(order.orderId, 7_300_117)
        XCTAssertEqual(order.amount, Decimal(string: "0.01"))
        XCTAssertNil(order.orderTitle); XCTAssertEqual(order.ticketName, "个人票")
        XCTAssertNil(order.issuerId)
    }

    /// QA-180 (round 15): the reply exactly as `ApiUserInvoiceController.detail` → `UserInvoiceServiceImpl
    /// .memberApplicationView` writes it: string ids (`toString()`), BigDecimal amounts as JSON numbers, Jackson
    /// dates in Asia/Shanghai, no application `titleId` / `issuerName` and no per-line `issuerId` / `issuerName`
    /// (applicationView does not put them), a masked company tax number and the member reconciliation status.
    private let capturedDetail = #"""
    {"msg":"操作成功","code":200,"data":{"id":"2009","requestId":"inv-req-1734660000-7f3a","applicationNo":"UI20261220103105AB12",
    "status":"ISSUED","titleType":"COMPANY","titleName":"上海城瘾文化有限公司","taxNoMasked":"91******5X0Q",
    "totalAmount":168.00,"orderCount":2,"provider":"MANUAL","invoiceNo":"25312000000123456789","rejectReason":null,
    "issuedAt":"2026-12-20T14:02:11.000+08:00","createTime":"2026-12-20T10:31:05.000+08:00",
    "orders":[{"orderSource":"registration","orderId":"7300117","amount":88.00,"orderTitle":"外滩夜行","ticketName":"双人票",
    "paymentTime":"2026-12-19T21:10:00.000+08:00"},{"orderSource":"registration","orderId":"7300121","amount":80,
    "orderTitle":null,"ticketName":null,"paymentTime":null}],"reconciliationStatus":"REQUIRED"}}
    """#

    func testCapturedBackendDetailShapeDecodes() async throws {
        let h = try S.Harness(); h.wire.responses = [reply(capturedDetail)]
        let detail = try await h.service.detail(id: 2009)
        XCTAssertEqual(detail.id, 2009)
        XCTAssertEqual(detail.status, .issued)
        XCTAssertEqual(detail.status.playerState, .issued)
        XCTAssertEqual(detail.totalAmount, Decimal(string: "168"))
        XCTAssertEqual(detail.orderCount, 2)
        XCTAssertEqual(detail.titleType, "COMPANY"); XCTAssertEqual(detail.titleName, "上海城瘾文化有限公司")
        XCTAssertEqual(detail.taxNoMasked, "91******5X0Q")
        XCTAssertNil(detail.titleId); XCTAssertNil(detail.issuerName)
        XCTAssertEqual(detail.invoiceNo, "25312000000123456789")
        XCTAssertEqual(detail.issuedAt, .text("2026-12-20T14:02:11.000+08:00"))
        XCTAssertEqual(detail.reconciliationStatus, "REQUIRED")
        XCTAssertEqual(detail.orders.map(\.orderId), [7_300_117, 7_300_121])
        XCTAssertEqual(detail.orders.map(\.amount), [Decimal(string: "88"), Decimal(string: "80")].compactMap { $0 })
        XCTAssertEqual(detail.orders[0].ticketName, "双人票")
        XCTAssertNil(detail.orders[1].orderTitle); XCTAssertNil(detail.orders[1].paymentTime)
        XCTAssertNil(detail.orders[0].issuerId); XCTAssertNil(detail.orders[0].issuerName)
    }

    func testCapturedShapeWithEpochDatesAndPersonalTitleDecodes() async throws {
        // Jackson with WRITE_DATES_AS_TIMESTAMPS writes epoch milliseconds; a personal title has no tax number.
        var object = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(capturedDetail.utf8)) as? [String: Any])
        var data = try XCTUnwrap(object["data"] as? [String: Any])
        data["status"] = "SUBMITTED"; data["titleType"] = "PERSONAL"; data["titleName"] = "张三"; data["taxNoMasked"] = NSNull()
        data["issuedAt"] = NSNull(); data["invoiceNo"] = NSNull(); data["createTime"] = 1_766_197_865_000
        data.removeValue(forKey: "reconciliationStatus")
        object["data"] = data
        let h = try S.Harness(); h.wire.responses = [(try JSONSerialization.data(withJSONObject: object), 200)]
        let detail = try await h.service.detail(id: 2009)
        XCTAssertEqual(detail.status, .submitted)
        XCTAssertNil(detail.taxNoMasked); XCTAssertNil(detail.invoiceNo); XCTAssertNil(detail.issuedAt)
        XCTAssertEqual(detail.createTime, .epochMilliseconds(1_766_197_865_000))
        XCTAssertNil(detail.reconciliationStatus)
    }

    func testEachMiniProgramToleratedFieldAloneNoLongerFailsTheDetail() async throws {
        let variants: [(String, (inout [String: Any]) -> Void)] = [
            ("text total", { $0["totalAmount"] = "14.25" }),
            ("text line amount", { $0["orders"] = [["orderId": "21", "orderSource": "registration", "amount": "7.12"],
                                                    ["orderId": "22", "orderSource": "registration", "amount": "7.13"]] }),
            ("null title snapshot", { $0["titleType"] = NSNull(); $0["titleName"] = NSNull() }),
            ("missing title snapshot", { $0.removeValue(forKey: "titleType"); $0.removeValue(forKey: "titleName") }),
            ("numeric invoice number", { $0["invoiceNo"] = 25_330_000_000_012 }),
            ("epoch double time", { $0["issuedAt"] = 1_795_000_000_000.0 }),
            ("blank issuer id", { $0["orders"] = [["orderId": 21, "amount": 7, "issuerId": ""], ["orderId": 22, "amount": 7.25, "issuerId": 0]] }),
            ("text code", { _ in }),
        ]
        for (name, change) in variants {
            var app = S.application(); change(&app)
            let code: Any = name == "text code" ? "200" : 200
            let h = try S.Harness(); h.wire.responses = [(try S.data(["code": code, "data": app]), 200)]
            do { let detail = try await h.service.detail(id: 51); XCTAssertEqual(detail.id, 51, name) }
            catch { XCTFail("\(name): \(error)") }
        }
    }

    func testUnreadableReplyIsMalformedNotNetworkAndUnknownAmountsStillFail() async throws {
        let h = try S.Harness()
        h.wire.responses = [reply("<html>gateway</html>")]
        await S.expect(.malformed) { _ = try await h.service.detail(id: 51) }
        for bad: Any in [NSNull(), "", "UNKNOWN", "1e3", "7.125"] {
            var app = S.application(); app["totalAmount"] = bad
            h.wire.responses = [try S.success(app)]
            await S.expect(.malformed) { _ = try await h.service.detail(id: 51) }
        }
        var app = S.application(); app["orders"] = [["orderId": 21, "amount": NSNull()], ["orderId": 22, "amount": 7]]
        h.wire.responses = [try S.success(app)]
        await S.expect(.malformed) { _ = try await h.service.detail(id: 51) }
        h.wire.failNext = true
        await S.expect(.unavailable) { _ = try await h.service.detail(id: 51) }
    }
}
