import Foundation
import XCTest
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
@testable import QuestifyCore

/// K60-B API contract pins for the wallet and withdrawal routes (`api/wallet/stages`, `api/withdrawal/list`,
/// `api/withdrawal/create`, `api/wallet/withdraw`). Receipt `docs/release/receipts/k60-contracts-d-r3.md`, slice 13.
/// Money writes are request shape only: a recording transport answers, nothing is sent, and no switch is changed.
@MainActor final class K60WalletContractTests: XCTestCase {
    private final class WalletK60Recorder: HTTPTransport {
        var requests: [URLRequest] = []
        var handler: (URLRequest) -> (Data, Int) = { _ in (Data(#"{"code":200,"data":null}"#.utf8), 200) }
        func send(_ request: URLRequest) async throws -> (Data, Int) {
            requests.append(request)
            return handler(request)
        }
    }

    private let walletK60Base = URL(string: "https://wallet.test")!

    private func walletK60Service(_ recorder: WalletK60Recorder) throws -> WalletCommerceService {
        WalletCommerceService(configuration: try APIConfiguration(baseURL: walletK60Base), transport: recorder)
    }

    private func walletK60Reply(_ text: String) -> (URLRequest) -> (Data, Int) {
        let data = Data(text.utf8)
        return { _ in (data, 200) }
    }

    // MARK: api/wallet/stages (pages/wallet earnings overview)

    func testStagesIsJSONPostWithEmptyObjectAndDecodesPendingDisputedWithdrawableAndPeriods() async throws {
        let recorder = WalletK60Recorder()
        recorder.handler = walletK60Reply(#"{"code":200,"msg":"ok","data":{"pendingSettlement":"128.50","disputed":"12.00","withdrawable":"860.25","complaintPeriod":[{"availableDate":"2026-12-03","amount":"40.00"},{"availableDate":"2026-12-05","amount":"0"}],"amountsKnown":true,"currency":"CNY"}}"#)
        let stages = try await walletK60Service(recorder).stages(token: "synthetic-token")
        XCTAssertEqual(recorder.requests.count, 1)
        let request = recorder.requests[0]
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/wallet/stages")
        XCTAssertNil(request.url?.query)
        XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), "application/json")
        XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "synthetic-token")
        XCTAssertEqual(request.httpBody, Data("{}".utf8))
        XCTAssertEqual(WalletHistoryReadRoute(request: request, baseURL: walletK60Base, accountID: 7)?.path, "api/wallet/stages")
        XCTAssertEqual(stages.pendingSettlement.value, Decimal(string: "128.50"))
        XCTAssertEqual(stages.disputed.value, Decimal(12))
        XCTAssertEqual(stages.withdrawable.value, Decimal(string: "860.25"))
        XCTAssertEqual(stages.complaintPeriod.count, 1)
        XCTAssertEqual(stages.complaintPeriod.first?.availableDate, "2026-12-03")
        XCTAssertEqual(stages.complaintPeriod.first?.amount.value, Decimal(40))
        XCTAssertTrue(stages.amountsKnown)
        XCTAssertEqual(stages.currency, "CNY")
    }

    // MARK: api/withdrawal/list (subpackageMember withdraw history)

    func testWithdrawalListHistoryIsURLEncodedPostWithPageNumAndPageSizeAndDecodesRows() async throws {
        let recorder = WalletK60Recorder()
        recorder.handler = walletK60Reply(#"{"code":200,"data":{"rows":[{"id":41,"status":0,"receivedAmount":100,"createTime":"2026-11-20 09:30:00"},{"id":40,"status":1,"receivedAmount":49.5,"createTime":"2026-11-01 18:02:11"},{"id":39,"status":3,"receivedAmount":20,"createTime":"2026-10-20 10:00:00"}],"total":"12"}}"#)
        let page = try await walletK60Service(recorder).withdrawalHistory(pageNum: 2, token: "synthetic-token")
        XCTAssertEqual(recorder.requests.count, 1)
        let request = recorder.requests[0]
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/withdrawal/list")
        XCTAssertNil(request.url?.query)
        XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), "application/x-www-form-urlencoded;")
        XCTAssertEqual(String(data: request.httpBody ?? Data(), encoding: .utf8), "pageNum=2&pageSize=10")
        XCTAssertEqual(WalletHistoryReadRoute(request: request, baseURL: walletK60Base, accountID: 7)?.path, "api/withdrawal/list")
        XCTAssertEqual(page.rows.map(\.id), [41, 40, 39])
        // Server: 1 is approved and not paid yet, 3 is paid (`confirmPayout`).
        XCTAssertEqual(page.rows.map(\.status), [.processing, .processing, .succeeded])
        XCTAssertEqual(page.rows.map(\.amountText), ["-100.00", "-49.50", "-20.00"])
        XCTAssertEqual(page.rows.first?.createTime, "2026-11-20 09:30:00")
        XCTAssertEqual(page.total, 12)
        XCTAssertTrue(page.showsFurtherPage(pageNum: 1))
        XCTAssertFalse(page.showsFurtherPage(pageNum: 2))
    }

    func testWithdrawalListLegacyReadIsBodylessPostAndDecodesRecordSheetFields() async throws {
        let recorder = WalletK60Recorder()
        recorder.handler = walletK60Reply(#"{"code":200,"data":[{"id":41,"withdrawalAmount":"100.00","status":3,"bankAccount":"6222020000001234","createTime":"2026-11-20 09:30:00","currency":"CNY","receivedAmount":"99.00"}]}"#)
        let page = try await walletK60Service(recorder).withdrawals(token: "synthetic-token")
        XCTAssertEqual(recorder.requests.count, 1)
        let request = recorder.requests[0]
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/withdrawal/list")
        XCTAssertNil(request.httpBody)
        XCTAssertNil(request.value(forHTTPHeaderField: "Content-Type"))
        XCTAssertEqual(WalletHistoryReadRoute(request: request, baseURL: walletK60Base, accountID: 7)?.path, "api/withdrawal/list")
        XCTAssertEqual(page.rows.count, 1)
        let row = try XCTUnwrap(page.rows.first)
        XCTAssertEqual(row.id, 41)
        XCTAssertEqual(row.amount.value, Decimal(100))
        XCTAssertEqual(row.status, 3)
        XCTAssertEqual(row.statusKey, "wallet.paid")
        XCTAssertEqual(row.createTime, "2026-11-20 09:30:00")
        XCTAssertEqual(row.currency, "CNY")
        XCTAssertEqual(row.receivedAmount?.value, Decimal(99))
        XCTAssertNotEqual(row.maskedAccount, "6222020000001234")
        XCTAssertNil(page.page)
        XCTAssertNil(page.pageSize)
    }

    // MARK: api/withdrawal/create (bank withdrawal, request shape only)

    private func walletK60Draft() -> BankWithdrawalDraft {
        var value = BankWithdrawalDraft()
        value.amount = "12.30"; value.realname = "SYNTHETIC_NAME"; value.bankName = "SYNTHETIC_BANK"
        value.bankAccount = "SYNTHETIC_ACCOUNT_1234"; value.mobilephone = "SYNTHETIC_PHONE_5678"
        return value
    }

    private func walletK60Challenge(_ state: String) -> Data {
        let token = state == "PENDING" ? "\"SYNTHETIC_CHALLENGE_TOKEN\"" : "null"
        return Data("{\"code\":200,\"data\":{\"challengeId\":71,\"challengeToken\":\(token),\"state\":\"\(state)\",\"serverTime\":\"2026-10-02 12:00:00\",\"expiresAt\":\"2026-10-02 12:02:00\",\"expiresInSeconds\":120,\"question\":\"Synthetic confirmation?\",\"consequence\":\"Synthetic application reduces available funds.\",\"riskLevel\":\"WARNING\",\"canProceed\":true,\"amount\":12.30,\"currency\":\"CNY\",\"accountMask\":\"****1234\",\"phoneMask\":\"***5678\",\"safetyMessages\":[\"Synthetic safety notice\"]}}".utf8)
    }

    func testWithdrawalCreateIsJSONPostWithWithdrawalAmountChallengeAndSameRequestID() async throws {
        let session = BankWithdrawalSession(scope: .init(namespace: "synthetic", accountID: 7, epoch: UUID()), token: "SYNTHETIC_AUTH")
        let consentData = Data(#"{"docType":"bank_account_collection","docVersion":"synthetic-v1","scene":"withdrawal","eventType":"AGREE"}"#.utf8)
        let evidence = BankWithdrawalConsentEvidence(scope: session.scope, currentDocumentVersion: "synthetic-v1",
            consent: try JSONDecoder().decode(ComplianceConsent.self, from: consentData))
        let recorder = WalletK60Recorder()
        let pendingReply = walletK60Challenge("PENDING")
        let confirmedReply = walletK60Challenge("CONFIRMED")
        let createReply = Data(#"{"code":200,"data":301}"#.utf8)
        recorder.handler = { request in
            let path = request.url?.path ?? ""
            if path.hasSuffix("/confirm") { return (confirmedReply, 200) }
            if path.hasSuffix("/create") { return (createReply, 200) }
            return (pendingReply, 200)
        }
        let grant = try OperationEndpointApproval(baseURL: walletK60Base, namespace: "synthetic", accountID: 7,
            paths: ["api/fund/preflight/bank-withdrawal", "api/fund/preflight/71/confirm", "api/withdrawal/create"])
        let storage = UserDefaults(suiteName: "K60WalletContractTests." + UUID().uuidString)!
        let adapter = BankWithdrawalAdapter(configuration: try APIConfiguration(baseURL: walletK60Base), transport: recorder,
            journal: OperationDefaultsJournal(defaults: storage), approval: grant, enableReviewedWrites: true,
            consentEvidence: { evidence }, currentSession: { session })
        let review = try adapter.review(walletK60Draft())
        let proof = try await adapter.prepare(review)
        let receipt = try await adapter.submit(proof)
        XCTAssertEqual(receipt.applicationID, 301)
        XCTAssertEqual(recorder.requests.map { $0.url?.path ?? "" },
                       ["/api/fund/preflight/bank-withdrawal", "/api/fund/preflight/71/confirm", "/api/withdrawal/create"])
        let create = recorder.requests[2]
        XCTAssertEqual(create.httpMethod, "POST")
        XCTAssertNil(create.url?.query)
        XCTAssertEqual(create.value(forHTTPHeaderField: "Content-Type"), "application/json")
        XCTAssertEqual(create.value(forHTTPHeaderField: "Authorization"), "SYNTHETIC_AUTH")
        let createBody = try XCTUnwrap(try JSONSerialization.jsonObject(with: XCTUnwrap(create.httpBody)) as? [String: Any])
        XCTAssertEqual(Set(createBody.keys), ["requestId", "withdrawalAmount", "challengeId", "realname", "bankName", "bankAccount", "mobilephone"])
        XCTAssertNil(createBody["amount"])
        XCTAssertEqual(createBody["challengeId"] as? Int, 71)
        XCTAssertEqual((createBody["withdrawalAmount"] as? NSNumber)?.doubleValue ?? 0, 12.3, accuracy: 0.0001)
        let preBody = try XCTUnwrap(try JSONSerialization.jsonObject(with: XCTUnwrap(recorder.requests[0].httpBody)) as? [String: Any])
        XCTAssertEqual(preBody["requestId"] as? String, createBody["requestId"] as? String)
        XCTAssertEqual(ReleaseMoneyWriteSwitch.kind(for: "/api/withdrawal/create"), .withdrawal)
        XCTAssertEqual(ChinaReviewedRouteCapability.forcedOff("/api/withdrawal/create"), "bank-withdrawal")
    }

    func testWithdrawalCreateIsNeverSentByTheDormantDefaultAdapter() async throws {
        let session = BankWithdrawalSession(scope: .init(namespace: "synthetic", accountID: 7, epoch: UUID()), token: "SYNTHETIC_AUTH")
        let recorder = WalletK60Recorder()
        let storage = UserDefaults(suiteName: "K60WalletContractTests." + UUID().uuidString)!
        let adapter = BankWithdrawalAdapter(configuration: try APIConfiguration(baseURL: walletK60Base), transport: recorder,
            journal: OperationDefaultsJournal(defaults: storage), currentSession: { session })
        XCTAssertFalse(adapter.isAvailable)
        let review = try adapter.review(walletK60Draft())
        var refused = false
        do { _ = try await adapter.prepare(review) } catch { refused = true }
        XCTAssertTrue(refused)
        XCTAssertTrue(recorder.requests.isEmpty)
    }

    // MARK: api/wallet/withdraw (catalog only: no Core sender)

    func testWalletWithdrawIsACatalogOnlyWithdrawalWriteForcedOffInChina() {
        XCTAssertEqual(ReleaseMoneyWriteSwitch.kind(for: "/api/wallet/withdraw"), .withdrawal)
        XCTAssertEqual(ChinaReviewedRouteCapability.forcedOff("/api/wallet/withdraw"), "bank-withdrawal")
        XCTAssertFalse(ChinaReviewedRouteCapability.admitsChinaProductionCall("/api/wallet/withdraw"))
        XCTAssertFalse(WalletHistoryReadRoute.paths.contains("api/wallet/withdraw"))
    }
}
