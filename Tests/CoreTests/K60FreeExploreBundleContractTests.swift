import Foundation
import XCTest
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
@testable import QuestifyCore

/// K60-B API contract pins for `api/free-explore/bundle/*` (receipt `docs/release/receipts/k60-contracts-r3.md`, slice 20).
/// MP page `subpackageMember/free-explore/index` (自由探索权益): reload → order, submitReserve → reservation,
/// cancelReservation → cancel-quote + cancel, loadExitOptions → exit-options, consentSwap → exit-decision,
/// loadQuote → order/refund-quote. Drives the real Core clients through a recording transport.
/// Money: the refund POST is request shape only and stays behind `BundleMoneyWriteGate` (nothing is sent).
@MainActor final class K60FreeExploreBundleContractTests: XCTestCase {
    private final class FXRecorder: HTTPTransport {
        var requests: [URLRequest] = []
        var replies: [String] = []
        func send(_ request: URLRequest) async throws -> (Data, Int) {
            requests.append(request)
            let next = replies.isEmpty ? "{\"code\":500}" : replies.removeFirst()
            return (Data(next.utf8), 200)
        }
    }

    private let credential = "k60-synthetic-credential"

    private func launchSession() throws -> FreeExploreLaunchSession {
        try FreeExploreLaunchSession(baseURL: URL(string: "https://friend.test")!, accountID: 5, market: "CN",
                                     namespace: "test", role: "player", epoch: 1, token: credential)
    }
    private func fx(_ n: Int64) throws -> FreeExploreLaunchID { try FreeExploreLaunchID(n) }
    private func envelope(_ data: String) -> String { "{\"code\":200,\"msg\":\"ok\",\"data\":" + data + "}" }
    private func queryNames(_ request: URLRequest) -> Set<String> {
        guard let url = request.url, let parts = URLComponents(url: url, resolvingAgainstBaseURL: false) else { return [] }
        return Set((parts.queryItems ?? []).map(\.name))
    }
    private func queryValue(_ request: URLRequest, _ name: String) -> String? {
        guard let url = request.url, let parts = URLComponents(url: url, resolvingAgainstBaseURL: false) else { return nil }
        return parts.queryItems?.first(where: { $0.name == name })?.value
    }
    private func jsonBody(_ request: URLRequest) throws -> [String: Any] {
        let body = try XCTUnwrap(request.httpBody)
        return try XCTUnwrap(try JSONSerialization.jsonObject(with: body) as? [String: Any])
    }
    private func service(_ t: FXRecorder, reserve: Bool = false) throws -> FreeExploreLaunchService {
        let s = try launchSession()
        return FreeExploreLaunchService(session: s, transport: t, currentSession: { s }, reservationAllowed: { reserve })
    }
    private func bundleClient(_ t: FXRecorder, write: Bool = false) throws -> BundleAPIClient {
        let s = try launchSession()
        return try BundleAPIClient(session: s, authorization: credential, transport: t, currentSession: { s }, writeAllowed: { write })
    }
    private func appealClient(_ t: FXRecorder, write: Bool = false) throws -> BundleAppealHTTPClient {
        let s = try launchSession()
        return try BundleAppealHTTPClient(session: s, authorization: credential, transport: t, currentSession: { s }, writeAllowed: { write })
    }
    private func refundClient(_ t: FXRecorder) throws -> BundleRefundHTTPClient {
        let s = try launchSession()
        return try BundleRefundHTTPClient(session: s, authorization: credential, transport: t, currentSession: { s }, writeAllowed: { true })
    }

    private let catalogJSON = #"{"topicId":101,"topicName":"老城自由探索","productType":2,"saleEnabled":true,"reservationEnabled":true,"items":[{"chapterId":11,"name":"茶馆一站","termsMode":"UNIT","unitsPerHolder":1,"stores":[{"offerId":7,"merchantName":"老茶馆","validEnd":"2027-11-01 00:00:00","available":true},{"offerId":8,"merchantName":"新茶馆","validEnd":"2027-11-01 00:00:00"}]}]}"#

    private let orderJSON = #"{"registrationId":9001,"registrationNo":"R-9001","parentOrderNo":"P-1","paymentStatus":2,"registrationStatus":2,"bundle":{"order":{"registrationId":9001,"holderMemberId":5,"topicId":101},"units":[{"id":21,"registrationId":9001,"holderMemberId":5,"chapterId":11,"status":"RESERVED","validTo":"2027-11-01 00:00:00"}],"reservations":[{"id":31,"unitId":21,"registrationId":9001,"holderMemberId":5,"chapterId":11,"offerId":7,"merchantId":3,"startAt":"2026-12-01 12:00:00","status":"BOOKED","idempotencyKey":"k-1","requestFingerprint":"fp-r"}],"chapters":[{"chapterId":11,"name":"茶馆一站","content":"到店出示券码","stores":[{"offerId":7,"merchantName":"老茶馆","perkName":"一壶茶"}]}],"refundHold":null,"exitCases":[{"id":1,"decision":"SWAP_CONSENTED","unitId":21,"targetOfferId":8,"idempotencyKey":"x-1"}],"fulfilledMerchants":[{"merchantId":3}]}}"#

    // MARK: FreeExploreLaunchService

    func testCatalogIsGetWithTopicIDAndDecodesChaptersAndStores() async throws {
        let t = FXRecorder()
        t.replies = [envelope(catalogJSON)]
        let value = try await service(t).catalog(topicID: fx(101))
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/api/free-explore/bundle/catalog")
        XCTAssertEqual(queryNames(request), ["topicId"])
        XCTAssertEqual(queryValue(request, "topicId"), "101")
        XCTAssertNil(request.httpBody)
        XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), credential)
        XCTAssertEqual(value.topicId, try fx(101))
        XCTAssertEqual(value.topicName, "老城自由探索")
        XCTAssertEqual(value.productType, 2)
        XCTAssertTrue(value.saleEnabled)
        XCTAssertTrue(value.reservationEnabled)
        let item = try XCTUnwrap(value.items.first)
        XCTAssertEqual(item.chapterId, try fx(11))
        XCTAssertEqual(item.name, "茶馆一站")
        XCTAssertEqual(item.termsMode, "UNIT")
        XCTAssertEqual(item.unitsPerHolder, 1)
        XCTAssertEqual(item.stores.count, 2)
        XCTAssertEqual(item.stores[0].offerId, try fx(7))
        XCTAssertEqual(item.stores[0].merchantName, "老茶馆")
        XCTAssertEqual(item.stores[0].validEnd, "2027-11-01 00:00:00")
        XCTAssertTrue(item.stores[0].available)
        XCTAssertFalse(item.stores[1].available)
    }

    func testOrderIsGetWithRegistrationIDAndDecodesUnitsReservationsChaptersExitCasesAndFulfilledMerchants() async throws {
        let t = FXRecorder()
        t.replies = [envelope(orderJSON)]
        let value = try await service(t).order(registrationID: fx(9001))
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/api/free-explore/bundle/order")
        XCTAssertEqual(queryNames(request), ["registrationId"])
        XCTAssertEqual(queryValue(request, "registrationId"), "9001")
        XCTAssertEqual(value.registrationNo, "R-9001")
        XCTAssertEqual(value.parentOrderNo, "P-1")
        XCTAssertEqual(value.paymentStatus, 2)
        XCTAssertEqual(value.registrationStatus, 2)
        let bundle = try XCTUnwrap(value.bundle)
        XCTAssertEqual(bundle.order.topicId, try fx(101))
        XCTAssertEqual(bundle.units.first?.status, "RESERVED")
        XCTAssertEqual(bundle.units.first?.validTo, "2027-11-01 00:00:00")
        let reservation = try XCTUnwrap(bundle.reservations.first)
        XCTAssertEqual(reservation.merchantId, try fx(3))
        XCTAssertEqual(reservation.startAt, "2026-12-01 12:00:00")
        XCTAssertTrue(reservation.canCancel)
        XCTAssertEqual(bundle.chapterContent(chapterID: try fx(11)), "到店出示券码")
        XCTAssertEqual(bundle.shopName(offerID: try fx(7)), "老茶馆")
        XCTAssertEqual(bundle.chapters.first?.stores.first?.perkName, "一壶茶")
        XCTAssertNil(bundle.refundHold)
        XCTAssertEqual(bundle.exitCases.first?.decision, "SWAP_CONSENTED")
        XCTAssertEqual(bundle.exitCases.first?.targetOfferId, try fx(8))
        // MP 已使用的商家 (detail.fulfilledMerchants → 商家评价): decoded additively in slice 20.
        let merchant = try fx(3)
        XCTAssertEqual(bundle.fulfilledMerchants.map(\.merchantId), [merchant])
    }

    func testOrderWithoutFulfilledMerchantsKeyStillDecodesEmpty() async throws {
        let t = FXRecorder()
        t.replies = [envelope(orderJSON.replacingOccurrences(of: #","fulfilledMerchants":[{"merchantId":3}]"#, with: ""))]
        let value = try await service(t).order(registrationID: fx(9001))
        let bundle = try XCTUnwrap(value.bundle)
        XCTAssertTrue(bundle.fulfilledMerchants.isEmpty)
    }

    func testRefundQuoteIsGetWithRegistrationIDAndDecodesServerDisplayValues() async throws {
        let t = FXRecorder()
        t.replies = [envelope(#"{"route":"ORIGINAL","amount":"99.50","totalValue":"199.00","remainingValue":"99.50","remainingRatio":"0.50","afterSalesForMerchantBreach":false,"reason":"PARTIAL_UNUSED","policyVersion":"F3P1-20261022"}"#)]
        let quote = try await service(t).refundQuote(registrationID: fx(9001))
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/api/free-explore/bundle/order/refund-quote")
        XCTAssertEqual(queryNames(request), ["registrationId"])
        XCTAssertEqual(quote.route, "ORIGINAL")
        XCTAssertEqual(quote.amount.text, "99.50")
        XCTAssertEqual(quote.totalValue.text, "199.00")
        XCTAssertEqual(quote.remainingValue.text, "99.50")
        XCTAssertEqual(quote.remainingRatio.text, "0.50")
        XCTAssertFalse(quote.afterSalesForMerchantBreach)
        XCTAssertEqual(quote.reason, "PARTIAL_UNUSED")
        XCTAssertEqual(quote.policyVersion, "F3P1-20261022")
    }

    private func reservationJSON(_ command: FreeExploreLaunchReservationCommand) -> String {
        "{\"id\":31,\"unitId\":21,\"registrationId\":9001,\"holderMemberId\":5,\"chapterId\":11,\"offerId\":7,\"merchantId\":3,"
            + "\"startAt\":\"2026-12-01 12:00:00\",\"status\":\"BOOKED\",\"idempotencyKey\":\"" + command.idempotencyKey
            + "\",\"requestFingerprint\":\"" + command.fingerprint + "\"}"
    }

    func testReservationReceiptIsGetWithIdempotencyKeyOnlyAndDecodesReservation() async throws {
        let t = FXRecorder()
        let command = try FreeExploreLaunchReservationCommand(registrationId: fx(9001), unitId: fx(21), offerId: fx(7),
                                                              startAt: 1_796_097_600_000, idempotencyKey: "fx-k60-1")
        t.replies = [envelope(reservationJSON(command))]
        let found = try await service(t).receipt(command)
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/api/free-explore/bundle/reservation/receipt")
        XCTAssertEqual(queryNames(request), ["idempotencyKey"])
        XCTAssertEqual(queryValue(request, "idempotencyKey"), "fx-k60-1")
        let value = try XCTUnwrap(found)
        XCTAssertEqual(value.id, try fx(31))
        XCTAssertEqual(value.status, "BOOKED")
        XCTAssertEqual(value.offerId, try fx(7))
        XCTAssertEqual(value.chapterId, try fx(11))
    }

    func testReservationIsJSONPostWithExactKeysWhenDispatchAllowed() async throws {
        let t = FXRecorder()
        let command = try FreeExploreLaunchReservationCommand(registrationId: fx(9001), unitId: fx(21), offerId: fx(7),
                                                              startAt: 1_796_097_600_000, idempotencyKey: "fx-k60-2")
        t.replies = [envelope(reservationJSON(command))]
        let value = try await service(t, reserve: true).reserve(command)
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/free-explore/bundle/reservation")
        XCTAssertNil(request.url?.query)
        XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), "application/json; charset=utf-8")
        let body = try jsonBody(request)
        XCTAssertEqual(Set(body.keys), ["registrationId", "unitId", "offerId", "startAt", "idempotencyKey"])
        XCTAssertEqual((body["startAt"] as? NSNumber)?.int64Value, 1_796_097_600_000)
        XCTAssertEqual(value.status, "BOOKED")
    }

    func testReservationIsNotSentWhileDispatchIsOff() async throws {
        let t = FXRecorder()
        let command = try FreeExploreLaunchReservationCommand(registrationId: fx(9001), unitId: fx(21), offerId: fx(7),
                                                              startAt: 1_796_097_600_000, idempotencyKey: "fx-k60-3")
        do {
            _ = try await service(t).reserve(command)
            XCTFail("expected disabled")
        } catch {
            XCTAssertEqual(error as? FreeExploreLaunchFailure, .disabled)
        }
        XCTAssertTrue(t.requests.isEmpty)
    }

    // MARK: BundleAPIClient

    func testOrderReceiptIsGetWithRequestIDAndDecodesFoundOrderView() async throws {
        let t = FXRecorder()
        t.replies = [envelope(BNDFixtures.receiptFound())]
        let value = try await bundleClient(t).orderReceipt(requestId: "bundle-order:9001")
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/api/free-explore/bundle/order/receipt")
        XCTAssertEqual(queryNames(request), ["requestId"])
        XCTAssertEqual(value.requestId, "bundle-order:9001")
        XCTAssertEqual(value.receipt, .found)
        XCTAssertFalse(value.provesNoWrite)
        let bundle = try XCTUnwrap(value.order?.bundle)
        XCTAssertEqual(bundle.order.paidAmount.text, "199")
        XCTAssertEqual(bundle.units.first?.unitCode, "UC-0001")
        XCTAssertEqual(bundle.balances.first?.counts["AVAILABLE"], 1)
        XCTAssertEqual(bundle.policy.freeCancelHours, 12)
        XCTAssertEqual(bundle.exitCases.first?.exitedOfferId, try fx(7))
    }

    func testCancelQuoteIsGetOnReservationPathWithUseWaiverAndDecodesExpectedOutcome() async throws {
        let t = FXRecorder()
        t.replies = [envelope(BNDFixtures.cancelQuoteWaived)]
        let quote = try await bundleClient(t).cancelQuote(reservationID: fx(31), useWaiver: true)
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/api/free-explore/bundle/reservation/31/cancel-quote")
        XCTAssertEqual(queryNames(request), ["useWaiver"])
        XCTAssertEqual(queryValue(request, "useWaiver"), "true")
        XCTAssertEqual(quote.outcome, "WAIVED")
        XCTAssertEqual(quote.expectedOutcome, "WAIVED:2026-11")
        XCTAssertEqual(quote.waiverMonth, "2026-11")
        XCTAssertTrue(quote.canCancel)
        XCTAssertEqual(quote.status, "BOOKED")
        XCTAssertEqual(quote.asOf.raw, "1767000000000")
    }

    func testCancelIsJSONPostWithUseWaiverAndExpectedOutcomeOnly() async throws {
        let t = FXRecorder()
        t.replies = [envelope(#"{"id":31,"unitId":21,"registrationId":9001,"holderMemberId":5,"chapterId":11,"offerId":7,"merchantId":3,"startAt":"2026-12-01 12:00:00","status":"WAIVED","idempotencyKey":"k-1","requestFingerprint":"fp-r"}"#)]
        let value = try await bundleClient(t, write: true).cancel(reservationID: fx(31), useWaiver: true, expectedOutcome: "WAIVED:2026-11")
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/free-explore/bundle/reservation/31/cancel")
        XCTAssertNil(request.url?.query)
        let body = try jsonBody(request)
        XCTAssertEqual(Set(body.keys), ["useWaiver", "expectedOutcome"])
        XCTAssertEqual(body["expectedOutcome"] as? String, "WAIVED:2026-11")
        XCTAssertEqual(value.status, "WAIVED")
        XCTAssertFalse(value.canCancel)
    }

    func testExitOptionsIsGetWithRegistrationAndUnitAndDecodesTargets() async throws {
        let t = FXRecorder()
        t.replies = [envelope(BNDFixtures.exitOptions)]
        let value = try await bundleClient(t).exitOptions(registrationID: fx(9001), unitID: fx(21))
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/api/free-explore/bundle/exit-options")
        XCTAssertEqual(queryNames(request), ["registrationId", "unitId"])
        XCTAssertTrue(value.merchantExited)
        XCTAssertFalse(value.refundSubmissionAvailable)
        XCTAssertEqual(value.targets.first?.offerId, try fx(8))
        XCTAssertEqual(value.targets.first?.merchantName, "M")
        XCTAssertEqual(value.targets.first?.validEnd?.raw, "1825027200000")
    }

    func testExitDecisionSwapIsJSONPostWithUnitDecisionTargetAndKey() async throws {
        let t = FXRecorder()
        t.replies = [envelope(#"{"id":2,"unitId":21,"registrationId":9001,"holderMemberId":5,"exitedOfferId":7,"reservationId":null,"decision":"SWAP_CONSENTED","targetOfferId":8,"idempotencyKey":"xd-k60","requestFingerprint":"fp-x"}"#)]
        let command = try BundleExitDecisionCommand(unitId: fx(21), decision: .swapConsented, targetOfferId: fx(8), idempotencyKey: "xd-k60")
        let value = try await bundleClient(t, write: true).exitDecision(command)
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/free-explore/bundle/exit-decision")
        let body = try jsonBody(request)
        XCTAssertEqual(Set(body.keys), ["unitId", "decision", "targetOfferId", "idempotencyKey"])
        XCTAssertEqual(body["decision"] as? String, "SWAP_CONSENTED")
        XCTAssertEqual(value.exitedOfferId, try fx(7))
        XCTAssertNil(value.reservationId)
        XCTAssertEqual(value.targetOfferId, try fx(8))
    }

    // MARK: Voucher appeal

    private let appealJSON = #"{"id":61,"registrationId":9001,"unitId":21,"holderMemberId":5,"reasonCode":"MERCHANT_FORGOT_SCAN","status":"SUBMITTED","applyState":"NOT_APPLIED","idempotencyKey":"ap-k60","decisionReason":null,"version":0}"#

    func testVoucherAppealIsJSONPostWithExactKeysAndDecodesAppeal() async throws {
        let t = FXRecorder()
        t.replies = [envelope(appealJSON)]
        let command = try BundleAppealCommand(registrationId: fx(9001), unitId: fx(21), reasonCode: .merchantForgotScan,
                                              note: "店员忘记扫码", evidenceRefs: ["oss-k60-1"], idempotencyKey: "ap-k60")
        let value = try await appealClient(t, write: true).submit(command)
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/free-explore/bundle/voucher/appeal")
        let body = try jsonBody(request)
        XCTAssertEqual(Set(body.keys), ["registrationId", "unitId", "reasonCode", "note", "evidenceRefs", "idempotencyKey"])
        XCTAssertEqual(body["reasonCode"] as? String, "MERCHANT_FORGOT_SCAN")
        XCTAssertEqual(value.id, try fx(61))
        XCTAssertEqual(value.status, "SUBMITTED")
        XCTAssertEqual(value.applyState, "NOT_APPLIED")
        XCTAssertNil(value.decisionReason)
        XCTAssertEqual(value.version, 0)
    }

    func testVoucherAppealListIsGetWithRegistrationIDAndDecodesItems() async throws {
        let t = FXRecorder()
        t.replies = [envelope("{\"items\":[" + appealJSON + "]}")]
        let rows = try await appealClient(t).list(registrationID: fx(9001))
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/api/free-explore/bundle/voucher/appeal")
        XCTAssertEqual(queryNames(request), ["registrationId"])
        XCTAssertEqual(rows.count, 1)
        XCTAssertEqual(rows.first?.reasonCode, "MERCHANT_FORGOT_SCAN")
    }

    func testVoucherAppealReceiptIsGetWithIdempotencyKeyAndDecodesFound() async throws {
        let t = FXRecorder()
        t.replies = [envelope("{\"idempotencyKey\":\"ap-k60\",\"receipt\":\"FOUND\",\"appeal\":" + appealJSON + "}")]
        let value = try await appealClient(t).receipt(idempotencyKey: "ap-k60")
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/api/free-explore/bundle/voucher/appeal/receipt")
        XCTAssertEqual(queryNames(request), ["idempotencyKey"])
        XCTAssertEqual(value.receipt, .found)
        XCTAssertEqual(value.appeal?.id, try fx(61))
        XCTAssertFalse(value.provesNoWrite)
    }

    // MARK: Refund (money: request shape only)

    func testRefundProgressIsGetWithRegistrationIDAndDecodesState() async throws {
        let t = FXRecorder()
        t.replies = [envelope(#"{"registrationId":9001,"state":"PROCESSING","refundNo":"RF-9001"}"#)]
        let value = try await refundClient(t).progress(registrationID: fx(9001))
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/api/free-explore/bundle/order/refund")
        XCTAssertEqual(queryNames(request), ["registrationId"])
        XCTAssertEqual(value.serverState, "PROCESSING")
        XCTAssertEqual(value.refundNo, "RF-9001")
        XCTAssertFalse(value.showsRefunded)
    }

    func testRefundApplyCarriesQuoteVerbatimAndIsNeverSentWhileMoneyGateIsClosed() async throws {
        let quoteJSON = #"{"route":"ORIGINAL","amount":"99.50","totalValue":"199.00","remainingValue":"99.50","remainingRatio":"0.50","afterSalesForMerchantBreach":false,"reason":"PARTIAL_UNUSED","policyVersion":"F3P1-20261022"}"#
        let quote = try JSONDecoder().decode(FreeExploreLaunchRefundQuote.self, from: Data(quoteJSON.utf8))
        let command = try BundleRefundApplyCommand(quote: quote, registrationId: fx(9001), orderUnitIDs: [fx(21)],
                                                   proposedUnitIDs: [fx(21)], idempotencyKey: "rf-k60")
        XCTAssertEqual(command.expectedRoute, "ORIGINAL")
        XCTAssertEqual(command.expectedAmount, "99.50")
        let unit = try fx(21)
        XCTAssertEqual(command.unitIDs, [unit])
        XCTAssertFalse(BundleMoneyWriteGate.allowsRefundApply)
        let t = FXRecorder()
        let client = try refundClient(t)
        XCTAssertFalse(client.permitsWrites)
        do {
            _ = try await client.apply(command)
            XCTFail("refund POST must stay behind the money gate")
        } catch {
            XCTAssertEqual(error as? FreeExploreLaunchFailure, .disabled)
        }
        XCTAssertTrue(t.requests.isEmpty)
    }
}
