import XCTest
import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
@testable import QuestifyCore

/// K60-B contract pins for the bank-withdrawal preflight (`BankWithdrawalAdapter`), money path:
/// request shape only. `POST api/fund/preflight/bank-withdrawal`, `POST api/fund/preflight/{challengeId}/confirm`
/// and `POST api/fund/preflight/{challengeId}/reject`. Synthetic transport and dummy values only; no
/// switch is changed and `api/withdrawal/create` is never answered successfully here.
private final class K60FundPreflightWire: HTTPTransport {
    var requests: [URLRequest] = []
    var answer: (URLRequest) throws -> (Data, Int) = { _ in throw URLError(.timedOut) }
    func send(_ request: URLRequest) async throws -> (Data, Int) { requests.append(request); return try answer(request) }
}

@MainActor final class K60FundPreflightContractTests: XCTestCase {
    private let base = URL(string: "https://fund.example.test")!

    private func session() -> BankWithdrawalSession {
        BankWithdrawalSession(scope: WalletCommerceScope(namespace: "k60-fund", accountID: 7, epoch: UUID()), token: "k60-dummy-token")
    }

    private func draft() -> BankWithdrawalDraft {
        var value = BankWithdrawalDraft(); value.amount = "12.30"; value.realname = "SYNTHETIC_NAME"
        value.bankName = "SYNTHETIC_BANK"; value.bankAccount = "SYNTHETIC_ACCOUNT_1234"; value.mobilephone = "SYNTHETIC_PHONE_5678"
        return value
    }

    private func consent(_ session: BankWithdrawalSession) throws -> BankWithdrawalConsentEvidence {
        let data = Data(#"{"docType":"bank_account_collection","docVersion":"synthetic-v1","scene":"withdrawal","eventType":"AGREE"}"#.utf8)
        return BankWithdrawalConsentEvidence(scope: session.scope, currentDocumentVersion: "synthetic-v1",
            consent: try JSONDecoder().decode(ComplianceConsent.self, from: data))
    }

    private func challenge(_ state: String) -> Data {
        let token = state == "PENDING" ? "\"SYNTHETIC_CHALLENGE_TOKEN\"" : "null"
        return Data("{\"code\":200,\"data\":{\"challengeId\":71,\"challengeToken\":\(token),\"state\":\"\(state)\",\"serverTime\":\"2026-11-29 12:00:00\",\"expiresAt\":\"2026-11-29 12:02:00\",\"expiresInSeconds\":120,\"question\":\"确认提现到尾号1234的银行卡？\",\"consequence\":\"提交后可用余额减少，审核通过前不会到账。\",\"riskLevel\":\"WARNING\",\"canProceed\":true,\"amount\":12.30,\"currency\":\"CNY\",\"accountMask\":\"****1234\",\"phoneMask\":\"***5678\",\"safetyMessages\":[\"请勿向他人透露验证信息\"]}}".utf8)
    }

    private func adapter(_ wire: K60FundPreflightWire, _ current: BankWithdrawalSession) throws -> BankWithdrawalAdapter {
        let evidence = try consent(current)
        let grant = try OperationEndpointApproval(baseURL: base, namespace: current.scope.namespace, accountID: current.scope.accountID,
            paths: ["api/fund/preflight/bank-withdrawal", "api/fund/preflight/71/confirm", "api/fund/preflight/71/reject", "api/withdrawal/create"])
        let defaults = UserDefaults(suiteName: "K60FundPreflightContractTests." + UUID().uuidString)!
        return BankWithdrawalAdapter(configuration: try APIConfiguration(baseURL: base), transport: wire,
            journal: OperationDefaultsJournal(defaults: defaults), approval: grant, enableReviewedWrites: true,
            consentEvidence: { evidence }, currentSession: { current })
    }

    private func body(_ request: URLRequest) throws -> [String: Any] {
        let data = try XCTUnwrap(request.httpBody)
        let object = try JSONSerialization.jsonObject(with: data)
        return try XCTUnwrap(object as? [String: Any])
    }

    func testPreflightIsPostJSONWithAmountAndBankFieldsAndDecodesTheChallenge() async throws {
        let current = session(); let wire = K60FundPreflightWire()
        wire.answer = { _ in (self.challenge("PENDING"), 200) }
        let value = try adapter(wire, current)
        let review = try value.review(draft())
        let proof = try await value.prepare(review)
        let request = try XCTUnwrap(wire.requests.first)
        XCTAssertEqual(wire.requests.count, 1)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/fund/preflight/bank-withdrawal")
        XCTAssertNil(request.url?.query)
        let sent = try body(request)
        XCTAssertEqual(Set(sent.keys), ["requestId", "amount", "realname", "bankName", "bankAccount", "mobilephone"])
        XCTAssertEqual(sent["requestId"] as? String, review.id.uuidString)
        XCTAssertEqual(proof.challengeID, 71); XCTAssertEqual(proof.amount, Decimal(string: "12.3")); XCTAssertEqual(proof.currency, "CNY")
        // The app re-masks the server's mask (BankWithdrawalDraft.mask, Core/BankWithdrawalContracts.swift:30-33, 107-108),
        // so only the last 4 digits ever show, in the app's own "•••• " form (same as WalletCommerceTests).
        XCTAssertEqual(proof.maskedAccount, "•••• 1234"); XCTAssertEqual(proof.maskedPhone, "•••• 5678")
        XCTAssertEqual(proof.question, "确认提现到尾号1234的银行卡？"); XCTAssertEqual(proof.riskLevel, "WARNING")
        XCTAssertEqual(proof.safetyMessages, ["请勿向他人透露验证信息"])
        XCTAssertTrue(value.hasUnresolvedOutcome)
    }

    func testConfirmIsPostOnChallengePathWithTokenOnlyAndUnconfirmedAnswerNeverCreates() async throws {
        let current = session(); let wire = K60FundPreflightWire()
        wire.answer = { request in
            if request.url?.path == "/api/fund/preflight/bank-withdrawal" { return (self.challenge("PENDING"), 200) }
            return (self.challenge("PENDING"), 200)
        }
        let value = try adapter(wire, current)
        let proof = try await value.prepare(value.review(draft()))
        do { _ = try await value.submit(proof); XCTFail("A still-PENDING confirm answer must not lead to create") }
        catch { XCTAssertEqual(error as? BankWithdrawalFailure, .malformed) }
        let paths = wire.requests.map { $0.url?.path ?? "" }
        XCTAssertEqual(paths, ["/api/fund/preflight/bank-withdrawal", "/api/fund/preflight/71/confirm"])
        let confirm = try XCTUnwrap(wire.requests.last)
        XCTAssertEqual(confirm.httpMethod, "POST")
        let sent = try body(confirm)
        XCTAssertEqual(Set(sent.keys), ["challengeToken"])
        XCTAssertEqual(sent["challengeToken"] as? String, "SYNTHETIC_CHALLENGE_TOKEN")
        XCTAssertTrue(value.hasUnresolvedOutcome)
    }

    func testRejectIsPostOnChallengePathWithTokenOnlyAndClearsThePendingRecord() async throws {
        let current = session(); let wire = K60FundPreflightWire()
        wire.answer = { request in
            if request.url?.path == "/api/fund/preflight/71/reject" { return (self.challenge("REJECTED"), 200) }
            return (self.challenge("PENDING"), 200)
        }
        let value = try adapter(wire, current)
        let proof = try await value.prepare(value.review(draft()))
        try await value.reject(proof)
        let reject = try XCTUnwrap(wire.requests.last)
        XCTAssertEqual(reject.httpMethod, "POST")
        XCTAssertEqual(reject.url?.path, "/api/fund/preflight/71/reject")
        let sent = try body(reject)
        XCTAssertEqual(Set(sent.keys), ["challengeToken"])
        XCTAssertEqual(sent["challengeToken"] as? String, "SYNTHETIC_CHALLENGE_TOKEN")
        XCTAssertFalse(value.hasUnresolvedOutcome)
        XCTAssertFalse(wire.requests.contains { $0.url?.path == "/api/withdrawal/create" })
    }

    func testRejectedBusinessCodeIsSurfacedOnlyWhenRecognized() async throws {
        let current = session(); let wire = K60FundPreflightWire()
        wire.answer = { _ in (Data(#"{"code":400,"businessCode":"PREFLIGHT_INPUT_INVALID","msg":"卡号 6222 无效"}"#.utf8), 200) }
        let value = try adapter(wire, current)
        do { _ = try await value.prepare(value.review(draft())); XCTFail("Business rejection must throw") }
        catch { XCTAssertEqual(error as? BankWithdrawalFailure, .rejected("PREFLIGHT_INPUT_INVALID")) }
    }
}
