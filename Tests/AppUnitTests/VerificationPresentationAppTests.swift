import XCTest
import L13Orders
@testable import Questify

@MainActor final class VerificationPresentationAppTests: XCTestCase {
    func testShippedBusinessPresentationApprovalsRemainNil() {
        let dependencies = NativeRuntimeDependencies.dormant
        XCTAssertNil(dependencies.verificationCodeApproval)
        XCTAssertNil(dependencies.couponCodeApproval)
        XCTAssertNil(dependencies.ownerRefundApproval)
    }
    func testNormalSessionFactoriesRemainUnavailableWithoutApprovedDeployment() async {
        let session = AppSession()
        let ticket = session.makeVerificationCodeCoordinator(target: .init(kind: .ticket, id: 31))
        let city = session.makeVerificationCodeCoordinator(target: .init(kind: .cityVoucher, id: 31))
        await ticket.present(); await city.present()
        XCTAssertNil(ticket.displayCode); XCTAssertNil(city.displayCode)
        XCTAssertFalse(session.makeCouponCodeCoordinator(historyID: 21).enabled)
        XCTAssertFalse(session.clubOwnerRefundCoordinator.canDispatch)
    }
    func testOrdinaryCouponFactoryRejectsQueuedConfirmationAfterActualRoleABA() async throws {
        let wire = CouponViewerRevisionWire(), session = try couponSession(wire)
        await loginCouponSession(session)
        let old = session.makeCouponCodeCoordinator(historyID: 71)
        let presentation = try XCTUnwrap(old.beginPresentation())
        let queued = try XCTUnwrap(old.offerConfirmation(presentation: presentation))
        wire.role = "merchant"; await session.refreshOwnAccount()
        XCTAssertEqual(session.account?.effectiveRole, "merchant")
        wire.role = "player"; await session.refreshOwnAccount()
        XCTAssertEqual(session.account?.effectiveRole, "player")
        await old.confirmPresentation(permit: queued)
        XCTAssertEqual(old.phase, .stale); XCTAssertNil(old.displayToken)
        XCTAssertNil(old.beginPresentation())
        XCTAssertFalse(wire.paths.contains { $0.contains("/coupon/") })
    }
    func testFreshOrdinaryCouponFactoryAfterRoleABAGetsNewReviewWithQRGrantStillClosed() async throws {
        let wire = CouponViewerRevisionWire(), session = try couponSession(wire)
        await loginCouponSession(session)
        let old = session.makeCouponCodeCoordinator(historyID: 71)
        let presentation = try XCTUnwrap(old.beginPresentation())
        wire.role = "merchant"; await session.refreshOwnAccount()
        wire.role = "player"; await session.refreshOwnAccount()
        XCTAssertNil(old.offerConfirmation(presentation: presentation))
        let fresh = session.makeCouponCodeCoordinator(historyID: 71)
        let freshPresentation = try XCTUnwrap(fresh.beginPresentation())
        let offered = try XCTUnwrap(fresh.offerConfirmation(presentation: freshPresentation))
        XCTAssertEqual(fresh.phase, .review)
        await fresh.confirmPresentation(permit: offered)
        XCTAssertFalse(fresh.enabled); XCTAssertEqual(fresh.phase, .disabled)
        XCTAssertFalse(wire.paths.contains { $0.contains("/coupon/") })
    }
    func testUnchangedRoleRefreshKeepsOrdinaryCouponReviewCurrent() async throws {
        let wire = CouponViewerRevisionWire(), session = try couponSession(wire)
        await loginCouponSession(session)
        let current = session.makeCouponCodeCoordinator(historyID: 71)
        let presentation = try XCTUnwrap(current.beginPresentation())
        await session.refreshOwnAccount()
        XCTAssertNotNil(current.offerConfirmation(presentation: presentation))
        XCTAssertFalse(wire.paths.contains { $0.contains("/coupon/") })
    }
    // PR #1088: the ticket page's entry code answer (`L13OrdersLive.entryCode(from:)`). No answer from the
    // server is `.unreachable` (the page keeps a code with time left); a reason it states is `.failed` with it.
    func testTicketCodeWithoutConnectionIsUnreachable() async throws {
        let model = try entryCodeModel(EntryCodeWire(error: URLError(.notConnectedToInternet)))
        await model.present()
        XCTAssertEqual(model.phase, .failed); XCTAssertNil(model.serverMessage)
        guard case .unreachable = L13OrdersLive.entryCode(from: model) else { return XCTFail("expected .unreachable") }
    }
    func testTicketCodeAfterHTTP500IsUnreachable() async throws {
        let model = try entryCodeModel(EntryCodeWire(issueStatus: 500, issueBody: "Internal Server Error"))
        await model.present()
        XCTAssertEqual(model.phase, .failed); XCTAssertNil(model.serverMessage)
        guard case .unreachable = L13OrdersLive.entryCode(from: model) else { return XCTFail("expected .unreachable") }
    }
    func testTicketCodeRefusedByTheServerKeepsItsSentence() async throws {
        let model = try entryCodeModel(EntryCodeWire(issueBody: #"{"code":500,"msg":"该票已退款，入场码不可用"}"#))
        await model.present()
        XCTAssertEqual(model.phase, .failed)
        guard case .failed(let message) = L13OrdersLive.entryCode(from: model) else { return XCTFail("expected .failed") }
        // u3 all-in 2 orderpages 12-26: the sentence on a Chinese page; an English page gets our own line.
        XCTAssertEqual(message, L13LiveText.chinese ? "该票已退款，入场码不可用" : L13LiveText.codeFailed)
    }
    // u3 all-in 2 orderpages 12-26: a refusal that is not a sentence for people is never shown as the toast.
    func testTicketCodeRefusalWithTechnicalTextShowsOurLine() async throws {
        let model = try entryCodeModel(EntryCodeWire(issueBody: #"{"code":500,"msg":"java.lang.NullPointerException"}"#))
        await model.present()
        guard case .failed(let message) = L13OrdersLive.entryCode(from: model) else { return XCTFail("expected .failed") }
        XCTAssertEqual(message, L13LiveText.codeFailed)
    }
    func testTicketCodeForAnAlreadyUsedTicketIsAlreadyUsed() async throws {
        let model = try entryCodeModel(EntryCodeWire(issueBody: #"{"code":500,"msg":"该票已核销"}"#))
        await model.present()
        XCTAssertEqual(model.phase, .failed)
        guard case .alreadyUsed = L13OrdersLive.entryCode(from: model) else { return XCTFail("expected .alreadyUsed") }
    }
    // u3 all-in orders 12-26: a cancel / refund that was sent and got no answer is unknown, never 网络异常.
    func testOrderWriteSentWithoutAnswerIsUnanswered() {
        let id = UUID()
        XCTAssertTrue(L13OrdersLive.unanswered(.submitted(localAttemptID: id)))
        XCTAssertTrue(L13OrdersLive.unanswered(.outcomeUnknown(localAttemptID: id)))
        XCTAssertFalse(L13OrdersLive.unanswered(.acknowledged(localAttemptID: id)))
        // Nothing recorded (a preflight failure removed the reservation): the refusal stays a refusal.
        XCTAssertFalse(L13OrdersLive.unanswered(nil))
    }
    // Review of #1315: a refused refund keeps its lock (attempt unknown), but the player reads the refusal.
    // Read: api/registration/info of a paid order. The refund page shows only the server's figures.
    private func refundDetail(_ amount: String, _ info: String) throws -> OrderLifecycleDetail {
        let json = "{\"id\":77,\"registrationStatus\":2,\"paymentStatus\":2,\"verificationStatus\":0,\"payableAmount\":40,\"cancelRefundAmount\":\(amount),\"refundInfo\":\(info)}"
        return try JSONDecoder().decode(OrderLifecycleDetail.self, from: Data(json.utf8))
    }
    func testRefundQuoteFullShowsTheServersAmountAndNoShare() throws {
        let quote = L13LiveMap.quote(try refundDetail("40", #"{"refundable":true,"reason":"可全额退款,原路退回","ratio":1,"manualReview":false}"#), chinese: true)
        XCTAssertEqual(quote, L13RefundQuote(refundable: true, manualReview: false, amount: 40, percent: nil, reason: "可全额退款,原路退回"))
        XCTAssertTrue(quote.offersRefund)
    }
    func testRefundQuoteHalfSaysFiftyPercentWithTheServersAmount() throws {
        let quote = L13LiveMap.quote(try refundDetail("19.5", #"{"refundable":true,"reason":"开始前24小时内退一半","ratio":0.5,"manualReview":false}"#), chinese: true)
        XCTAssertEqual(quote.amount, 19.5)
        XCTAssertEqual(quote.percent, 50)
        XCTAssertTrue(quote.offersRefund)
    }
    func testRefundQuoteWithoutAmountShowsNoFigureOnlyTheReason() throws {
        let quote = L13LiveMap.quote(try refundDetail("null", #"{"refundable":true,"reason":"可全额退款,原路退回"}"#), chinese: true)
        XCTAssertNil(quote.amount); XCTAssertNil(quote.percent)
        XCTAssertEqual(quote.reason, "可全额退款,原路退回")
        XCTAssertNil(L13LiveMap.quote(try refundDetail("40", #"{"refundable":true,"reason":"可全额退款,原路退回"}"#), chinese: false).reason)
    }
    func testRefundQuoteManualReviewOrNotRefundableOffersNoRefund() throws {
        let manual = L13LiveMap.quote(try refundDetail("null", #"{"refundable":false,"reason":"退款截止时间缺失,需人工核实,请联系客服","ratio":0,"manualReview":true}"#), chinese: true)
        XCTAssertFalse(manual.offersRefund)
        XCTAssertEqual(manual.reason, "退款截止时间缺失,需人工核实,请联系客服")
        let closed = L13LiveMap.quote(try refundDetail("null", #"{"refundable":false,"reason":"已过退款截止时间","ratio":0,"manualReview":false}"#), chinese: true)
        XCTAssertFalse(closed.offersRefund)
    }
    // The share changes between opening the page and confirming: the two reads differ, so the refund is not sent.
    func testRefundQuoteChangesWhenTheShareChanges() throws {
        let opened = L13LiveMap.quote(try refundDetail("40", #"{"refundable":true,"ratio":1}"#), chinese: true)
        let confirmed = L13LiveMap.quote(try refundDetail("20", #"{"refundable":true,"ratio":0.5}"#), chinese: true)
        XCTAssertNotEqual(opened, confirmed)
    }
    // Came back from api/registration/cancel-refund: msg and data. Only SUCCESS is money that arrived.
    func testRefundReceiptKeepsOnlyTheServersFacts() throws {
        func observation(_ data: String) throws -> OrderCancellationObservation {
            try JSONDecoder().decode(OrderCancellationObservation.self, from: Data(data.utf8))
        }
        let arrived = L13LiveMap.receipt(try observation(#"{"registrationId":77,"cancellationStatus":"CANCELLED","cashRefundStatus":"SUCCESS","cashRefundAmount":20}"#), message: "已取消，退款已到账", chinese: true)
        XCTAssertEqual(arrived, L13RefundReceipt(message: "已取消，退款已到账", amount: 20, arrived: true, manualReview: false))
        let manual = L13LiveMap.receipt(try observation(#"{"registrationId":77,"cancellationStatus":"MANUAL_REVIEW","cashRefundStatus":"MANUAL_REVIEW","cashRefundAmount":null}"#), message: "本单已转平台人工评估，尚未退款", chinese: true)
        XCTAssertEqual(manual, L13RefundReceipt(message: "本单已转平台人工评估，尚未退款", amount: nil, arrived: false, manualReview: true))
        let processing = L13LiveMap.receipt(try observation(#"{"registrationId":77,"cancellationStatus":"CANCELLED","cashRefundStatus":"PROCESSING","cashRefundAmount":"20.00"}"#), message: "Refund accepted", chinese: false)
        XCTAssertEqual(processing, L13RefundReceipt(message: nil, amount: nil, arrived: false, manualReview: false))
    }
    // Came back: code 200 with cancellationStatus MANUAL_REVIEW. Not refunded; the case status decides NO_REFUND,
    // from the answer or else from the order read back.
    func testRefundReceiptCodeTwoHundredIsNotRefundedForManualReviewOrNoRefund() throws {
        func observation(_ data: String) throws -> OrderCancellationObservation {
            try JSONDecoder().decode(OrderCancellationObservation.self, from: Data(data.utf8))
        }
        let pending = L13LiveMap.receipt(try observation(#"{"registrationId":77,"cancellationStatus":"MANUAL_REVIEW","cashRefundStatus":"SUCCESS","cashRefundAmount":20}"#), message: nil, chinese: true)
        XCTAssertEqual(pending, L13RefundReceipt(message: nil, amount: 20, arrived: false, manualReview: true, noRefund: false))
        let refused = L13LiveMap.receipt(try observation(#"{"registrationId":77,"cancellationStatus":"MANUAL_REVIEW","cashRefundStatus":"MANUAL_REVIEW","cashRefundAmount":null,"manualRefundCaseStatus":"NO_REFUND"}"#), message: "人工评估结果：不予退款", chinese: true)
        XCTAssertEqual(refused, L13RefundReceipt(message: "人工评估结果：不予退款", amount: nil, arrived: false, manualReview: false, noRefund: true))
        let readBack = L13LiveMap.receipt(try observation(#"{"registrationId":77,"cancellationStatus":"MANUAL_REVIEW","cashRefundStatus":"MANUAL_REVIEW"}"#), message: nil, caseStatus: "NO_REFUND", chinese: false)
        XCTAssertTrue(readBack.noRefund); XCTAssertFalse(readBack.arrived)
    }
    func testRefusedRefundIsRefusedAndTimeoutIsUnknown() {
        let locked = OrderLifecycleAttemptState.outcomeUnknown(localAttemptID: UUID())
        guard case .refused(let said) = L13OrdersLive.outcome(.failure, refused: true, attempt: locked, server: "已超过退款时间") else {
            return XCTFail("expected .refused with a sentence")
        }
        XCTAssertEqual(said, L13LiveText.chinese ? "已超过退款时间" : L13LiveText.refused)
        guard case .refused(let own) = L13OrdersLive.outcome(.failure, refused: true, attempt: locked, server: nil) else {
            return XCTFail("expected .refused without a sentence")
        }
        XCTAssertEqual(own, L13LiveText.refused)
        guard case .unknown = L13OrdersLive.outcome(.network, refused: false, attempt: locked, server: nil) else {
            return XCTFail("expected .unknown after a timeout")
        }
    }
    // u3 all-in orders 12-26: a refusal keeps the server's sentence only on a Chinese page and only as a sentence.
    func testOrderRefusalKeepsOnlyAChineseSentence() {
        XCTAssertEqual(L13LiveText.reason("活动已开始，无法退款", chinese: true), "活动已开始，无法退款")
        XCTAssertNil(L13LiveText.reason("活动已开始，无法退款", chinese: false))
        XCTAssertNil(L13LiveText.reason("Refund not allowed", chinese: true))
        XCTAssertNil(L13LiveText.reason("系统error，请稍后", chinese: true))
        XCTAssertNil(L13LiveText.reason("退款失败 NullPointerException", chinese: true))
        XCTAssertNil(L13LiveText.reason(String(repeating: "退", count: 81), chinese: true))
        XCTAssertNil(L13LiveText.reason(nil, chinese: true))
        guard case .refused(let message) = L13LiveText.result(.ineligible, server: "java.lang.IllegalStateException") else {
            return XCTFail("expected .refused")
        }
        XCTAssertNotEqual(message, "java.lang.IllegalStateException")
    }
    private func entryCodeModel(_ wire: EntryCodeWire) throws -> VerificationCodeCoordinator {
        let base = try XCTUnwrap(URL(string: "https://example.test/entry-code/"))
        let context = RuntimeDependencyContext(market: .china, baseURL: base, role: "PLAYER",
            session: try .init(accountID: 7, epoch: 1, namespace: "fixture", token: "synthetic"))
        let approval = VerificationCodeApproval(market: .china,
            endpoints: try .init(baseURL: base, namespace: "fixture", accountID: 7, paths: ["api/verify/dyncode/issue", "api/registration/info"]),
            kinds: [.ticket])
        let service = VerificationCodeHTTPService(configuration: try .init(baseURL: base), approval: approval, kind: .ticket,
            transport: wire, current: { context })
        XCTAssertTrue(service.enabled)
        return VerificationCodeCoordinator(target: .init(kind: .ticket, id: 31), service: service, current: { context })
    }
    private func loginCouponSession(_ session: AppSession) async {
        session.authChannels.cancel()
        await session.authChannels.loginWithPhone(phone: "10000000000", code: "123456")
        XCTAssertEqual(session.account?.id, 7); XCTAssertEqual(session.account?.effectiveRole, "player")
    }
    private func couponSession(_ wire: CouponViewerRevisionWire) throws -> AppSession {
        let suite = "coupon-viewer-revision-" + UUID().uuidString
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        addTeardownBlock { defaults.removePersistentDomain(forName: suite) }
        let base = "https://example.test/coupon-viewer-revision"
        let deployment = try ReviewedAppDeployment(market: .china, baseURL: base,
            approvedBaseURLs: [.china: [base]], verifiedCapabilities: [.domesticChinaPhone],
            bundleIdentifier: "test.coupon-viewer-revision", realm: "synthetic")
        let vault = CouponViewerRevisionVault()
        return AppCompositionRoot(deployment: .reviewed(deployment),
            storage: .init(defaults: defaults, tokenStore: { _ in vault }), makeTransport: { wire }).makeSession()
    }
}
@MainActor private final class CouponViewerRevisionVault: AppTokenStorage {
    var value: String?
    func read() throws -> String? { value }
    func write(_ token: String) throws { value = token }
    func clear() throws { value = nil }
}
@MainActor private final class CouponViewerRevisionWire: HTTPTransport {
    var role = "player"
    private(set) var paths: [String] = []
    func send(_ request: URLRequest) async throws -> (Data, Int) {
        let path = request.url?.path ?? ""; paths.append(path)
        if path.hasSuffix("/phone") {
            return (try JSONSerialization.data(withJSONObject: ["code": 200, "token": "synthetic-viewer-7", "data": ["id": 7, "role": role]]), 200)
        }
        if path.hasSuffix("/userInfo") {
            return (try JSONSerialization.data(withJSONObject: ["code": 200, "appUser": ["userId": 7, "role": role]]), 200)
        }
        XCTFail("Unreviewed request: \(path)"); throw APIError.notConfigured
    }
}
/// The ticket flow reads the registration first (a paid, valid one here), then asks for the code.
@MainActor private final class EntryCodeWire: HTTPTransport {
    private let error: Error?
    private let issueStatus: Int
    private let issueBody: String
    init(error: Error? = nil, issueStatus: Int = 200, issueBody: String = "{}") {
        self.error = error; self.issueStatus = issueStatus; self.issueBody = issueBody
    }
    func send(_ request: URLRequest) async throws -> (Data, Int) {
        if let error { throw error }
        let path = request.url?.path ?? ""
        if path.hasSuffix("registration/info") {
            let detail = #"{"code":200,"data":{"id":31,"registrationStatus":2,"verificationStatus":0,"purchaseKind":3,"entitlements":[{"id":1,"status":0}]}}"#
            return (Data(detail.utf8), 200)
        }
        XCTAssertTrue(path.hasSuffix("verify/dyncode/issue"), path)
        return (Data(issueBody.utf8), issueStatus)
    }
}
