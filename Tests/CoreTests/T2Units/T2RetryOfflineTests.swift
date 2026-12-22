import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
import Testing
@testable import QuestifyCore

/// T2 (wave-1224): bounded retry and the offline idempotent-write route catalog (money writes never replay).
@Suite("T2 media upload retry")
struct T2MediaUploadRetryTests {
    actor Recorder {
        var attempts: [Int] = []
        var sleeps: [TimeInterval] = []
        func attempt(_ n: Int) { attempts.append(n) }
        func slept(_ s: TimeInterval) { sleeps.append(s) }
    }

    @Test("Backoff doubles after each failure and stops at the limit")
    func delays() {
        #expect(MediaUploadRetry.delay(afterFailure: 1) == 0.2)
        #expect(MediaUploadRetry.delay(afterFailure: 2) == 0.4)
        #expect(MediaUploadRetry.delay(afterFailure: 3) == 0)
        #expect(MediaUploadRetry.delay(afterFailure: 0) == 0)
    }

    @Test("Only transport failures retry")
    func retryable() {
        #expect(MediaUploadRetry.isRetryable(MediaUploadRetryError.transport))
        #expect(MediaUploadRetry.isRetryable(URLError(.notConnectedToInternet)))
        #expect(!MediaUploadRetry.isRetryable(MediaUploadRetryError.rejected))
        #expect(!MediaUploadRetry.isRetryable(CancellationError()))
        #expect(!MediaUploadRetry.isRetryable(APIError.malformedResponse))
    }

    @Test("Idempotent: three attempts with backoff, then the last error")
    func exhausts() async {
        let recorder = Recorder()
        await #expect(throws: MediaUploadRetryError.transport) {
            try await MediaUploadRetry.perform(idempotent: true, sleep: { await recorder.slept($0) }) { (n: Int) -> Int in
                await recorder.attempt(n); throw MediaUploadRetryError.transport
            }
        }
        #expect(await recorder.attempts == [1, 2, 3])
        #expect(await recorder.sleeps == [0.2, 0.4])
    }

    @Test("Idempotent: succeeds on a later attempt")
    func recovers() async throws {
        let recorder = Recorder()
        let value = try await MediaUploadRetry.perform(idempotent: true, sleep: { await recorder.slept($0) }) { (n: Int) -> String in
            await recorder.attempt(n)
            if n < 2 { throw URLError(.timedOut) }
            return "ok"
        }
        #expect(value == "ok")
        #expect(await recorder.attempts == [1, 2])
    }

    @Test("Non-idempotent writes and rejections are a single attempt")
    func singleAttempt() async {
        for (idempotent, error) in [(false, MediaUploadRetryError.transport), (true, .rejected)] {
            let recorder = Recorder()
            await #expect(throws: error) {
                try await MediaUploadRetry.perform(idempotent: idempotent, sleep: { await recorder.slept($0) }) { (n: Int) -> Int in
                    await recorder.attempt(n); throw error
                }
            }
            #expect(await recorder.attempts == [1])
            #expect(await recorder.sleeps.isEmpty)
        }
    }

    @Test("A cancelled sleep stops the retry loop")
    func cancelledSleep() async {
        let recorder = Recorder()
        await #expect(throws: CancellationError.self) {
            try await MediaUploadRetry.perform(idempotent: true, sleep: { _ in throw CancellationError() }) { (n: Int) -> Int in
                await recorder.attempt(n); throw MediaUploadRetryError.transport
            }
        }
        #expect(await recorder.attempts == [1])
    }
}

@Suite("T2 offline write route catalog")
struct T2OfflineWriteCatalogTests {
    @Test("Money and cash-adjacent paths are never auto-replayed", arguments: [
        "/api/pay/wechat", "api/withdrawal/apply", "/api/wallet/transfer", "/api/registration/pay", "/api/cart/checkout",
        "/api/coupon/publish", "/api/invoice/apply", "/api/platform-pass/orders", "/api/anything/refund", "/api/club/payout/x",
        "/api/user/withdraw-points",
    ])
    func moneyPaths(_ path: String) {
        #expect(BackendIdempotentWriteRouteCatalog.isMoneyOrCashSensitiveWrite(path))
        #expect(BackendIdempotentWriteRouteCatalog.idempotencySupport(for: "POST", path: path) == nil)
    }

    @Test("Verified non-money routes are found by method and normalized path")
    func idempotentRoutes() throws {
        let spec = try #require(BackendIdempotentWriteRouteCatalog.idempotencySupport(for: " post ", path: "/api/club/join"))
        #expect(spec.mechanism == .requestHeader("X-Club-Admission-Request-Id"))
        #expect(BackendIdempotentWriteRouteCatalog.idempotencySupport(for: "GET", path: "/api/club/join") == nil)
        #expect(BackendIdempotentWriteRouteCatalog.idempotencySupport(for: "DELETE", path: "/api/topic/attribute-author") != nil)
        #expect(BackendIdempotentWriteRouteCatalog.idempotencySupport(for: "POST", path: "/api/not/audited") == nil)
        for spec in BackendIdempotentWriteRouteCatalog.nonMoneyIdempotentSpecs {
            #expect(!BackendIdempotentWriteRouteCatalog.isMoneyOrCashSensitiveWrite(spec.path), "\(spec.path)")
        }
        let keys = BackendIdempotentWriteRouteCatalog.nonMoneyIdempotentSpecs.map { "\($0.method) \($0.path)" }
        #expect(Set(keys).count == keys.count)
    }

    @Test("Production /prod-api/ paths match from the first /api/ segment")
    func prodApiPrefix() {
        #expect(BackendIdempotentWriteRouteCatalog.apiRoutePath("/prod-api/api/pay/order") == "/api/pay/order")
        #expect(BackendIdempotentWriteRouteCatalog.apiRoutePath("/api/club/join") == "/api/club/join")
        let request = URLRequest(url: URL(string: "https://example.invalid/prod-api/api/wallet/transfer")!)
        #expect(BackendIdempotentWriteRouteCatalog.isMoneyOrCashSensitiveRequest(request))
    }

    static func createRequest(_ body: [String: Any]) throws -> URLRequest {
        var request = URLRequest(url: URL(string: "https://example.invalid/api/registration/create")!)
        request.httpMethod = "POST"
        request.httpBody = try JSONSerialization.data(withJSONObject: body)
        return request
    }

    @Test("A registration create is money when it carries a pay channel or a positive amount")
    func paidRegistrationCreate() throws {
        #expect(BackendIdempotentWriteRouteCatalog.isMoneyOrCashSensitiveRequest(try Self.createRequest(["payChannel": "APP", "requestId": "r"])))
        #expect(BackendIdempotentWriteRouteCatalog.isMoneyOrCashSensitiveRequest(try Self.createRequest(["payableAmount": 9.9])))
        #expect(!BackendIdempotentWriteRouteCatalog.isMoneyOrCashSensitiveRequest(try Self.createRequest(["payChannel": "  ", "payAmount": 0])))
        #expect(!BackendIdempotentWriteRouteCatalog.isMoneyOrCashSensitiveRequest(try Self.createRequest(["requestId": "r"])))
    }

    @Test("Queue scopes isolate account, realm and deployment; invalid scopes are refused")
    func scopes() throws {
        let scope = try OfflineWriteQueueScope(accountID: 3, realm: " cn ", baseURL: " HTTPS://API.Example.invalid ")
        #expect(scope.storageKey == "3|cn|https://api.example.invalid")
        #expect(throws: OfflineWriteQueueError.invalidScope) { try OfflineWriteQueueScope(accountID: 0, realm: "cn", baseURL: "x") }
        #expect(throws: OfflineWriteQueueError.invalidScope) { try OfflineWriteQueueScope(accountID: 1, realm: " ", baseURL: "x") }
        #expect(throws: OfflineWriteQueueError.invalidScope) { try OfflineWriteQueueScope(accountID: 1, realm: "cn", baseURL: "") }
    }

    @Test("Queued items survive a JSON round-trip; a corrupt body reads as empty")
    func itemCodable() throws {
        let item = OfflineQueuedWriteItem(id: UUID(), scopeKey: "3|cn|x", method: "POST", path: "/api/club/join", idempotencyKey: "k",
                                          mechanism: .formFieldKey("requestId"), contentType: "application/json",
                                          bodyBase64: Data("{}".utf8).base64EncodedString(), safeHeaders: [:],
                                          createdAt: Date(timeIntervalSince1970: 1_800_000_000), status: .queuedOffline,
                                          attemptCount: 0, lastError: nil)
        let decoded = try JSONDecoder().decode(OfflineQueuedWriteItem.self, from: JSONEncoder().encode(item))
        #expect(decoded == item)
        #expect(decoded.bodyData == Data("{}".utf8))
        var corrupt = item
        corrupt = OfflineQueuedWriteItem(id: item.id, scopeKey: item.scopeKey, method: item.method, path: item.path,
                                         idempotencyKey: item.idempotencyKey, mechanism: item.mechanism, contentType: nil,
                                         bodyBase64: "%%%", safeHeaders: [:], createdAt: item.createdAt, status: .rejected,
                                         attemptCount: 1, lastError: "x")
        #expect(corrupt.bodyData.isEmpty)
        #expect(throws: (any Error).self) {
            try JSONDecoder().decode(OfflineQueuedWriteItem.self, from: Data(#"{"status":"SOMETHING_NEW"}"#.utf8))
        }
    }
}
