import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

/// Backend-verified idempotency transport mechanism from `hengyin@067da9748`.
public enum BackendIdempotencyMechanism: Equatable, Codable, Sendable {
    /// JSON body string property (e.g. `requestId`, `idempotencyKey`, `request_id`).
    case jsonBodyKey(String)
    /// Form-urlencoded field or query/body field (e.g. `requestId`, `clientSessionKey`, `request_id`).
    case formFieldKey(String)
    /// HTTP request header idempotency key (e.g. `X-Club-Admission-Request-Id`).
    case requestHeader(String)
}

/// Catalog entry describing how a backend endpoint supports safe idempotent writes and optional receipt lookup.
public struct IdempotentWriteRouteSpec: Equatable, Sendable {
    public let method: String
    public let path: String
    public let mechanism: BackendIdempotencyMechanism
    public let receiptReadPath: String?
    public let isMoneyWrite: Bool

    public init(
        method: String = "POST",
        path: String,
        mechanism: BackendIdempotencyMechanism,
        receiptReadPath: String? = nil,
        isMoneyWrite: Bool = false
    ) {
        self.method = method.uppercased()
        self.path = ChinaReviewedRouteCapability.normalized(path)
        self.mechanism = mechanism
        self.receiptReadPath = receiptReadPath.map(ChinaReviewedRouteCapability.normalized)
        self.isMoneyWrite = isMoneyWrite
    }
}

/// Registry of backend write routes audited against `hengyin@067da9748` (`Api*Controller.java`).
/// Separates backend-idempotent non-money writes (eligible for durable offline queueing & replay with the
/// same stable idempotency key) from money/payout/withdrawal/commerce writes (NEVER auto-replayed).
public enum BackendIdempotentWriteRouteCatalog {
    public static let moneyOrCashSensitiveMarkers: [String] = [
        "/api/pay/", "/api/withdrawal/", "/api/asset/withdraw", "/api/wallet/",
        "/api/registration/pay", "/api/merchant/commerce/", "/api/marketing/group-checkout/",
        "/api/marketing/product/activate", "/api/club/settlement/", "/api/club/personal-receiver/",
        "/api/merchant/payout-account/", "/api/cart/", "/api/mod-commerce/", "/api/fund/preflight",
        "/api/coupon/publish", "/api/coupon/stop", "/api/coop/deposit/", "/api/invoice/",
        "/api/platform-pass/orders", "/api/platform-pass/apple/", "/api/rewards/noncash/claims/recover",
        "/api/ai/npc/voice-chat", "/api/video-bounty/accrual"
    ]

    /// True if `path` is a payment, payout, withdrawal, refund, deposit, settlement, coupon-lifecycle,
    /// invoice, or cash-adjacent mutation that MUST NEVER be automatically replayed.
    public static func isMoneyOrCashSensitiveWrite(_ rawPath: String) -> Bool {
        let path = ChinaReviewedRouteCapability.normalized(rawPath)
        if ReleaseMoneyWriteSwitch.kind(for: path) != nil { return true }
        let lower = path.lowercased()
        if moneyOrCashSensitiveMarkers.contains(where: { lower.hasPrefix($0) || lower == $0.dropLast() }) {
            return true
        }
        return lower.contains("/refund") || lower.contains("/payout") || lower.contains("/withdraw")
    }

    /// True when `request` targets a money/cash-sensitive route OR carries paid checkout parameters
    /// (for example `/api/registration/create` with `payChannel` or a positive payment amount).
    /// The route part of a request path: production serves the API under `/prod-api/`, so match from the first
    /// `/api/` segment (core-green 11-29: production money writes were refused only as "not idempotent", and no
    /// production write could match its idempotency rule).
    public static func apiRoutePath(_ urlPath: String) -> String {
        let path = ChinaReviewedRouteCapability.literalKey(urlPath)
        guard !path.hasPrefix("/api/"), let range = path.range(of: "/api/") else { return path }
        return String(path[range.lowerBound...])
    }

    public static func isMoneyOrCashSensitiveRequest(_ request: URLRequest) -> Bool {
        guard let url = request.url else { return false }
        let path = ChinaReviewedRouteCapability.normalized(apiRoutePath(url.path))
        if isMoneyOrCashSensitiveWrite(path) { return true }
        if path == "/api/registration/create",
           let body = request.httpBody, !body.isEmpty,
           let object = (try? JSONSerialization.jsonObject(with: body)) as? [String: Any] {
            if let channel = object["payChannel"] as? String,
               !channel.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                return true
            }
            for key in ["payableAmount", "payAmount", "totalAmount"] {
                if let amount = (object[key] as? NSNumber)?.doubleValue, amount > 0 {
                    return true
                }
            }
        }
        return false
    }

    /// Verified non-money write routes whose backend controllers enforce idempotency on `hengyin@067da9748`.
    public static let nonMoneyIdempotentSpecs: [IdempotentWriteRouteSpec] = [
        // Roam & compliance
        .init(path: "/api/roam/presence-visibility", mechanism: .jsonBodyKey("requestId")),
        .init(path: "/api/roam/stamp/create", mechanism: .formFieldKey("idempotencyKey")),
        .init(path: "/api/roam/reveal", mechanism: .formFieldKey("clientSessionKey"), receiptReadPath: "/api/roam/session"),
        .init(path: "/api/capsules/create", mechanism: .jsonBodyKey("requestId"), receiptReadPath: "/api/capsules/receipt"),
        .init(path: "/api/exploration-goals/create", mechanism: .jsonBodyKey("requestId"), receiptReadPath: "/api/exploration-goals/receipt"),
        .init(path: "/api/compliance/consents", mechanism: .jsonBodyKey("requestId")),
        // Play & Orient
        .init(path: "/api/play/feedback/submit", mechanism: .jsonBodyKey("requestId")),
        .init(path: "/api/play/help/use", mechanism: .jsonBodyKey("requestId")),
        .init(path: "/api/play/help/skip", mechanism: .jsonBodyKey("requestId")),
        .init(path: "/api/play/help/shared", mechanism: .jsonBodyKey("requestId")),
        .init(path: "/api/play/advanced/action", mechanism: .jsonBodyKey("idempotencyKey"), receiptReadPath: "/api/play/advanced/receipt"),
        .init(path: "/api/play/orient/session/prepare", mechanism: .jsonBodyKey("idempotencyKey")),
        .init(path: "/api/play/orient/session/start", mechanism: .jsonBodyKey("idempotencyKey")),
        .init(path: "/api/play/orient/session/abandon", mechanism: .jsonBodyKey("idempotencyKey")),
        .init(path: "/api/orient/scoring/appeal", mechanism: .jsonBodyKey("idempotencyKey")),
        .init(path: "/api/orient/scoring/dispute", mechanism: .jsonBodyKey("idempotencyKey")),
        .init(path: "/api/orient/task/alternative/submit", mechanism: .jsonBodyKey("idempotencyKey")),
        // Club & Governance
        .init(path: "/api/club", mechanism: .jsonBodyKey("requestId")),
        .init(path: "/api/club/events", mechanism: .jsonBodyKey("requestId")),
        .init(path: "/api/club/post/update", mechanism: .jsonBodyKey("requestId")),
        .init(path: "/api/club/roles/assign", mechanism: .jsonBodyKey("requestId"), receiptReadPath: "/api/club/roles/assign-receipt"),
        .init(path: "/api/club/roles/revoke", mechanism: .jsonBodyKey("requestId")),
        .init(path: "/api/club/crm/customers/tag-remark", mechanism: .jsonBodyKey("requestId")),
        .init(path: "/api/club/event-ops/series/create", mechanism: .jsonBodyKey("requestId")),
        .init(path: "/api/club/join", mechanism: .requestHeader("X-Club-Admission-Request-Id")),
        .init(path: "/api/club/quit", mechanism: .requestHeader("X-Club-Admission-Request-Id")),
        .init(path: "/api/club/open-settings/welcome-note", mechanism: .requestHeader("X-Club-Welcome-Request-Id")),
        .init(path: "/api/club/badge/create", mechanism: .requestHeader("X-Club-Badge-Request-Id")),
        .init(path: "/api/club/badge/grant", mechanism: .requestHeader("X-Club-Badge-Request-Id")),
        // Authoring, Topic & Creator (non-money)
        .init(path: "/api/ai/npc/chat", mechanism: .jsonBodyKey("requestId"), receiptReadPath: "/api/ai/npc/chat/request"),
        .init(path: "/api/ai/theme/draft/prepare", mechanism: .jsonBodyKey("requestId"), receiptReadPath: "/api/ai/theme/draft/request"),
        .init(path: "/api/ai/theme/draft/execute", mechanism: .jsonBodyKey("requestId"), receiptReadPath: "/api/ai/theme/draft/request"),
        .init(path: "/api/template/topic-template/use", mechanism: .jsonBodyKey("requestId"), receiptReadPath: "/api/author-write/receipt"),
        .init(path: "/api/template/draft", mechanism: .jsonBodyKey("requestId"), receiptReadPath: "/api/author-write/receipt"),
        .init(path: "/api/template/publish", mechanism: .jsonBodyKey("requestId"), receiptReadPath: "/api/author-write/receipt"),
        .init(path: "/api/template/author-requests/submit", mechanism: .jsonBodyKey("requestId")),
        .init(path: "/api/activity/create-requests/submit", mechanism: .jsonBodyKey("requestId")),
        .init(path: "/api/topic/attribute-author", mechanism: .requestHeader("X-Attribute-Request-Id")),
        .init(method: "DELETE", path: "/api/topic/attribute-author", mechanism: .requestHeader("X-Attribute-Request-Id")),
        .init(path: "/api/creator/maintenance/tickets", mechanism: .jsonBodyKey("requestId")),
        // Profile, Friend, External Game, Merchant Desk
        .init(path: "/api/user/address/action", mechanism: .jsonBodyKey("requestId")),
        .init(path: "/api/friend/metadata/settle", mechanism: .jsonBodyKey("request_id")),
        .init(path: "/api/friend/removal/settle", mechanism: .jsonBodyKey("request_id")),
        .init(path: "/api/external-game/submissions", mechanism: .jsonBodyKey("requestId")),
        .init(path: "/api/registration/create", mechanism: .jsonBodyKey("requestId")),
        .init(path: "/api/merchant/authoring/jobs/cancel", mechanism: .jsonBodyKey("requestId")),
        .init(path: "/api/merchant/authoring/releases", mechanism: .jsonBodyKey("requestId")),
    ]

    public static func idempotencySupport(for method: String, path: String) -> IdempotentWriteRouteSpec? {
        let normalizedPath = ChinaReviewedRouteCapability.normalized(path)
        let normalizedMethod = method.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        if isMoneyOrCashSensitiveWrite(normalizedPath) { return nil }
        return nonMoneyIdempotentSpecs.first { $0.method == normalizedMethod && $0.path == normalizedPath }
    }
}

/// allin10 offline (review 12-26, binding for 35): which writes captured offline may ever go out again.
/// A captured write is replayed only if every condition holds:
/// (a) it states no permission and no legal choice (consents, privacy, location sharing, agreements, account);
/// (b) the person has not repeated or undone it since (a later capture of the same kind supersedes it);
/// (c) it carries the request id it first had (never one the queue made up), and the server code proves that this
///     id makes it happen once: only kinds listed in `replayablePaths`;
/// (d) it belongs to the signed-in account, is at most 24 hours old, and is no money, sign-up, order or cancellation.
/// After reading every path that can enter the queue (PR text), no kind meets (b) on the pages of 1.0: every page
/// shows a pre-send failure as failed and keeps its own retry, so the person repeats it, here or in the mini-program,
/// or lets it go. So `replayablePaths` is empty, nothing new is queued, and what is queued is dropped unsent.
public enum OfflineReplayPolicy {
    public enum DropReason: String, Equatable, Sendable {
        case permissionOrLegalChoice
        case repeatedOrUndone
        case noServerProofOfOnce
        case notItsFirstRequestID
        case otherAccount
        case olderThanOneDay
        case moneySignUpOrderOrCancel
    }

    /// Kinds whose server code proves one effect per request id AND whose pages leave the write to the queue.
    /// Empty on purpose (see the type's comment); a kind may be added only with its server file and line.
    public static let replayablePaths: Set<String> = []

    public static let maxAge: TimeInterval = 24 * 60 * 60

    /// Starts of paths below `/api/`, only compared, never requested.
    static let permissionOrLegalMarkers: [String] = [
        "compliance/", "consent", "privacy", "agreement", "account/",
        "user/deregistration", "roam/presence-visibility", "roam/reveal", "roam/location",
        "notify/subscribe", "user/privacy", "user/setting"
    ]

    static let signUpOrderOrCancelMarkers: [String] = [
        "registration/", "club/join", "club/quit", "order", "official/signup",
        "play/seat-invitations/"
    ]

    /// (a) A consent or another write that states a permission or a legal choice.
    public static func statesPermissionOrLegalChoice(_ rawPath: String) -> Bool {
        let lower: String = routePath(rawPath).lowercased()
        if permissionOrLegalMarkers.contains(where: { lower.hasPrefix("/api/" + $0) }) { return true }
        return lower.contains("consent") || lower.contains("agreement") || lower.contains("privacy")
    }

    /// (d) Money, sign-ups, orders and cancellations.
    public static func isMoneySignUpOrderOrCancel(_ rawPath: String) -> Bool {
        let path: String = routePath(rawPath)
        if BackendIdempotentWriteRouteCatalog.isMoneyOrCashSensitiveWrite(path) { return true }
        let lower: String = path.lowercased()
        if signUpOrderOrCancelMarkers.contains(where: { lower.hasPrefix("/api/" + $0) }) { return true }
        return lower.contains("/cancel") || lower.contains("/order") || lower.contains("/signup")
            || lower.contains("/sign-up") || lower.contains("/join") || lower.contains("/quit")
    }

    /// The `/api/…` part of a path, normalised (production serves the API below a prefix).
    public static func routePath(_ rawPath: String) -> String {
        ChinaReviewedRouteCapability.normalized(BackendIdempotentWriteRouteCatalog.apiRoutePath(rawPath))
    }

    /// Writes that undo or repeat each other count as one kind for (b).
    public static func kind(of rawPath: String) -> String {
        let path: String = routePath(rawPath)
        let pairs: [String: String] = [
            "/api/capsules/delete": "/api/capsules/create",
            "/api/exploration-goals/cancel": "/api/exploration-goals/create",
            "/api/play/help/skip": "/api/play/help/use",
            "/api/orient/scoring/dispute": "/api/orient/scoring/appeal"
        ]
        return pairs[path] ?? path
    }

    /// May this request be stored for a later send at all? Needs its own valid request id (never one made up later).
    public static func mayQueue(_ request: URLRequest) -> Bool {
        guard let url = request.url else { return false }
        let path: String = routePath(url.path)
        if statesPermissionOrLegalChoice(path) { return false }
        if isMoneySignUpOrderOrCancel(path) { return false }
        if BackendIdempotentWriteRouteCatalog.isMoneyOrCashSensitiveRequest(request) { return false }
        guard replayablePaths.contains(path) else { return false }
        return OfflineIdempotentWriteQueue.presentedIdempotencyKey(on: request) != nil
    }

    /// Why `item` must not go out, or nil when it may be replayed now. `queued` is every queued item of the file,
    /// so that a later item of the same kind and account marks the earlier one as repeated or undone.
    public static func dropReason(
        for item: OfflineQueuedWriteItem,
        scope: OfflineWriteQueueScope,
        queued: [OfflineQueuedWriteItem],
        now: Date
    ) -> DropReason? {
        if statesPermissionOrLegalChoice(item.path) { return .permissionOrLegalChoice }
        if isMoneySignUpOrderOrCancel(item.path) { return .moneySignUpOrderOrCancel }
        if item.scopeKey != scope.storageKey { return .otherAccount }
        let age: TimeInterval = now.timeIntervalSince(item.createdAt)
        if age > maxAge || age < -60 { return .olderThanOneDay }
        let itemKind: String = kind(of: item.path)
        let superseded: Bool = queued.contains { other in
            other.id != item.id && other.scopeKey == item.scopeKey
                && kind(of: other.path) == itemKind && other.createdAt > item.createdAt
        }
        if superseded { return .repeatedOrUndone }
        if !replayablePaths.contains(routePath(item.path)) { return .noServerProofOfOnce }
        if storedRequestID(of: item) != item.idempotencyKey { return .notItsFirstRequestID }
        return nil
    }

    /// The request id the stored request itself carries, read the way the server reads it.
    static func storedRequestID(of item: OfflineQueuedWriteItem) -> String? {
        let raw: String?
        switch item.mechanism {
        case .requestHeader(let name):
            raw = item.safeHeaders.first { $0.key.caseInsensitiveCompare(name) == .orderedSame }?.value
        case .jsonBodyKey(let field):
            let type: String = (item.contentType ?? "").lowercased()
            if type.contains("application/x-www-form-urlencoded") {
                raw = formField(item.bodyData, field)
            } else {
                let object: [String: Any]? = (try? JSONSerialization.jsonObject(with: item.bodyData)) as? [String: Any]
                raw = object?[field] as? String
            }
        case .formFieldKey(let field):
            raw = formField(item.bodyData, field)
        }
        guard let raw, HTTPRequestRetrySupport.isValidRequestID(raw) else { return nil }
        return raw
    }

    private static func formField(_ body: Data, _ field: String) -> String? {
        let text: String = String(data: body, encoding: .utf8) ?? ""
        var components = URLComponents()
        components.percentEncodedQuery = text
        return components.queryItems?.first { $0.name == field }?.value
    }
}

public enum OfflineWriteQueueError: Error, Equatable, Sendable {
    case moneyWriteNeverAutoReplayed
    case routeNotIdempotent
    case invalidScope
    case invalidRequest
    case storageCorrupt
    case unauthorized
}

/// Account + realm + deployment scope key for durable offline queue isolation.
public struct OfflineWriteQueueScope: Equatable, Hashable, Codable, Sendable {
    public let accountID: Int
    public let realm: String
    public let baseURL: String

    public init(accountID: Int, realm: String, baseURL: String) throws {
        let trimmedRealm = realm.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedBase = baseURL.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard accountID > 0, !trimmedRealm.isEmpty, !trimmedBase.isEmpty else {
            throw OfflineWriteQueueError.invalidScope
        }
        self.accountID = accountID
        self.realm = trimmedRealm
        self.baseURL = trimmedBase
    }

    public var storageKey: String {
        "\(accountID)|\(realm)|\(baseURL)"
    }
}

public enum OfflineQueuedWriteStatus: String, Codable, Equatable, Sendable {
    /// Failed before reaching the server (offline / DNS / unreachable) and carries a verified non-money idempotency key.
    case queuedOffline
    /// Request may have reached the server (`networkConnectionLost`, timeout, 5xx); locked against silent auto-replay.
    case waitingExplicitConfirmation
    /// Server returned a deterministic 4xx / business rejection; stopped cleanly.
    case rejected
}

public struct OfflineQueuedWriteItem: Codable, Equatable, Identifiable, Sendable {
    public let id: UUID
    public let scopeKey: String
    public let method: String
    public let path: String
    public let idempotencyKey: String
    public let mechanism: BackendIdempotencyMechanism
    public let contentType: String?
    public let bodyBase64: String
    public let safeHeaders: [String: String]
    public let createdAt: Date
    public var status: OfflineQueuedWriteStatus
    public var attemptCount: Int
    public var lastError: String?

    public var bodyData: Data { Data(base64Encoded: bodyBase64) ?? Data() }
}

public struct OfflineWriteQueueFlushReport: Equatable, Sendable {
    public let succeededCount: Int
    public let remainingQueuedCount: Int
    public let lockedUnknownCount: Int
    public let rejectedCount: Int
    public let abortedUnauthorized: Bool
    public let succeededPaths: [String]

    public init(
        succeededCount: Int,
        remainingQueuedCount: Int,
        lockedUnknownCount: Int,
        rejectedCount: Int,
        abortedUnauthorized: Bool,
        succeededPaths: [String] = []
    ) {
        self.succeededCount = succeededCount
        self.remainingQueuedCount = remainingQueuedCount
        self.lockedUnknownCount = lockedUnknownCount
        self.rejectedCount = rejectedCount
        self.abortedUnauthorized = abortedUnauthorized
        self.succeededPaths = succeededPaths
    }
}

/// Captures pre-send unreachable `URLRequest`s from opted-in write actions without altering service return values or adding retries.
public struct OfflinePreSendCaptureBox: Sendable {
    private let recordHandler: @Sendable (URLRequest, Error) -> Void
    private let confirmHandler: @Sendable (URLRequest) -> Void

    public init(
        onPreSendOffline: @escaping @Sendable (URLRequest, Error) -> Void,
        onLiveSuccess: @escaping @Sendable (URLRequest) -> Void = { _ in }
    ) {
        self.recordHandler = onPreSendOffline
        self.confirmHandler = onLiveSuccess
    }

    public func recordIfPreSendOffline(request: URLRequest, error: Error) {
        recordHandler(request, error)
    }

    /// A later live send of the same idempotency key succeeded. The queued copy must not be replayed.
    public func recordIfLiveSuccess(request: URLRequest) {
        confirmHandler(request)
    }
}

/// Task-local scope for screens opting their non-money idempotent write calls into `OfflineIdempotentWriteQueue`.
public enum OfflineWriteCaptureContext {
    @TaskLocal public static var current: OfflinePreSendCaptureBox?
}

/// Pass-through transport wrapper that notifies `OfflineWriteCaptureContext.current` on pre-send unreachable failures.
public struct OfflineWriteCaptureTransport: HTTPTransport {
    private let underlying: any HTTPTransport

    public init(underlying: any HTTPTransport) {
        self.underlying = underlying
    }

    public func send(_ request: URLRequest) async throws -> (Data, Int) {
        do {
            let result = try await underlying.send(request)
            if OfflineIdempotentWriteQueue.isConfirmedLiveWrite(result.0, status: result.1) {
                OfflineWriteCaptureContext.current?.recordIfLiveSuccess(request: request)
            }
            return result
        } catch {
            if OfflineIdempotentWriteQueue.isPreSendUnreachable(error) {
                OfflineWriteCaptureContext.current?.recordIfPreSendOffline(request: request, error: error)
            }
            throw error
        }
    }
}

/// Durable account+realm-scoped queue for non-money backend-idempotent writes (`requestId`/`idempotencyKey`/`X-*-Request-Id`).
/// Money/payout writes are strictly refused and NEVER auto-replayed. No bearer tokens are stored on disk.
@MainActor
public final class OfflineIdempotentWriteQueue {
    private let fileURL: URL
    private let operationIDStore: (any ClientOperationIDStore)?
    private let now: () -> Date
    public private(set) var items: [OfflineQueuedWriteItem] = []
    public private(set) var lastBlockedMoneyRoute: String?

    public init(
        fileURL: URL,
        operationIDStore: (any ClientOperationIDStore)? = nil,
        now: @escaping () -> Date = Date.init
    ) throws {
        self.fileURL = fileURL
        self.operationIDStore = operationIDStore
        self.now = now
        try reload()
    }

    public func queuedItems(for scope: OfflineWriteQueueScope) -> [OfflineQueuedWriteItem] {
        items.filter { $0.scopeKey == scope.storageKey && $0.status == .queuedOffline }
    }

    public func pendingItems(for scope: OfflineWriteQueueScope) -> [OfflineQueuedWriteItem] {
        items.filter { $0.scopeKey == scope.storageKey }
    }

    /// Validates, ensures an idempotency key, and prepares a non-money write `URLRequest`.
    /// Throws `.moneyWriteNeverAutoReplayed` for any money route or `.routeNotIdempotent` if unsupported.
    public func prepareIdempotentRequest(
        _ request: URLRequest,
        scope: OfflineWriteQueueScope,
        explicitKey: String? = nil
    ) throws -> (request: URLRequest, key: String, spec: IdempotentWriteRouteSpec) {
        guard let url = request.url else { throw OfflineWriteQueueError.invalidRequest }
        let path = ChinaReviewedRouteCapability.normalized(BackendIdempotentWriteRouteCatalog.apiRoutePath(url.path))
        let method = (request.httpMethod ?? "POST").trimmingCharacters(in: .whitespacesAndNewlines).uppercased()

        if BackendIdempotentWriteRouteCatalog.isMoneyOrCashSensitiveRequest(request) {
            lastBlockedMoneyRoute = path
            throw OfflineWriteQueueError.moneyWriteNeverAutoReplayed
        }
        guard let spec = BackendIdempotentWriteRouteCatalog.idempotencySupport(for: method, path: path) else {
            throw OfflineWriteQueueError.routeNotIdempotent
        }

        var outgoing = request
        let resolvedKey = try resolveOrInjectIdempotencyKey(on: &outgoing, spec: spec, scope: scope, explicitKey: explicitKey)
        outgoing.setValue(resolvedKey, forHTTPHeaderField: HTTPRequestRetrySupport.requestIDHeader)
        return (outgoing, resolvedKey, spec)
    }

    /// Enqueues a verified non-money idempotent write when offline or pre-flight unreachable.
    /// NEVER accepts money writes; deduplicates by `(scopeKey, method, path, idempotencyKey)`.
    @discardableResult
    public func enqueueOfflineWrite(
        _ request: URLRequest,
        scope: OfflineWriteQueueScope,
        explicitKey: String? = nil,
        status: OfflineQueuedWriteStatus = .queuedOffline
    ) throws -> OfflineQueuedWriteItem {
        let (prepared, key, spec) = try prepareIdempotentRequest(request, scope: scope, explicitKey: explicitKey)
        if let existing = items.first(where: {
            $0.scopeKey == scope.storageKey && $0.method == spec.method && $0.path == spec.path && $0.idempotencyKey == key
        }) {
            return existing
        }

        // Persist non-sensitive headers only; Authorization is NEVER persisted to disk.
        var filteredHeaders: [String: String] = [:]
        for (headerKey, headerValue) in prepared.allHTTPHeaderFields ?? [:] {
            if headerKey.caseInsensitiveCompare("Authorization") == .orderedSame { continue }
            filteredHeaders[headerKey] = headerValue
        }

        let item = OfflineQueuedWriteItem(
            id: UUID(),
            scopeKey: scope.storageKey,
            method: spec.method,
            path: spec.path,
            idempotencyKey: key,
            mechanism: spec.mechanism,
            contentType: prepared.value(forHTTPHeaderField: "Content-Type"),
            bodyBase64: (prepared.httpBody ?? Data()).base64EncodedString(),
            safeHeaders: filteredHeaders,
            createdAt: now(),
            status: status,
            attemptCount: 0,
            lastError: nil
        )
        items.append(item)
        try persist()
        return item
    }

    /// Replays `.queuedOffline` non-money idempotent writes for `scope` when online with the exact saved key & body.
    public func flushPending(
        scope: OfflineWriteQueueScope,
        configuration: APIConfiguration,
        token: String,
        currentScope: () -> OfflineWriteQueueScope?,
        isOnline: () -> Bool,
        transport: any HTTPTransport
    ) async throws -> OfflineWriteQueueFlushReport {
        guard AuthRequestBuilder.isValidToken(token) else { throw OfflineWriteQueueError.unauthorized }
        var succeeded = 0
        var succeededPaths: [String] = []
        var abortedUnauthorized = false

        let candidates = items.filter { $0.scopeKey == scope.storageKey && $0.status == .queuedOffline }
        for item in candidates {
            try Task.checkCancellation()
            guard currentScope() == scope, isOnline() else { break }

            // Belt-and-suspenders money exclusion check on replay even for persisted disk entries.
            if BackendIdempotentWriteRouteCatalog.isMoneyOrCashSensitiveWrite(item.path) ||
                BackendIdempotentWriteRouteCatalog.idempotencySupport(for: item.method, path: item.path) == nil {
                lastBlockedMoneyRoute = item.path
                remove(id: item.id)
                continue
            }

            let targetURL = configuration.baseURL.appendingPathComponent(String(item.path.dropFirst()))
            var request = URLRequest(url: targetURL)
            request.httpMethod = item.method
            request.cachePolicy = .reloadIgnoringLocalCacheData
            request.timeoutInterval = 20
            request.setValue(token, forHTTPHeaderField: "Authorization")
            for (headerKey, headerValue) in item.safeHeaders where headerKey.caseInsensitiveCompare("Authorization") != .orderedSame {
                request.setValue(headerValue, forHTTPHeaderField: headerKey)
            }
            request.setValue(item.idempotencyKey, forHTTPHeaderField: HTTPRequestRetrySupport.requestIDHeader)
            if let contentType = item.contentType, !contentType.isEmpty {
                request.setValue(contentType, forHTTPHeaderField: "Content-Type")
            }
            if !item.bodyData.isEmpty {
                request.httpBody = item.bodyData
            }
            // Kept for later: a closed session does not send it, and the item stays queued.
            if AgeSessionGate.shared.closed, AgeClosedRoutes.match(request) != nil { continue }

            do {
                let (data, status) = try await transport.send(request)
                guard currentScope() == scope else { break }

                if status == 401 || HTTPRequestRetrySupport.isEnvelopeUnauthorized(data) {
                    abortedUnauthorized = true
                    break
                }
                if (200..<300).contains(status), Self.isEnvelopeSuccess(data) {
                    remove(id: item.id)
                    if let store = operationIDStore,
                       let existingID = store.existing(subject: scope.storageKey, object: item.path, body: item.bodyData) {
                        store.complete(existingID)
                    }
                    succeeded += 1
                    if !succeededPaths.contains(item.path) {
                        succeededPaths.append(item.path)
                    }
                } else if (400..<500).contains(status) || Self.isDefiniteBusinessRejection(data, status: status) {
                    update(id: item.id) {
                        $0.status = .rejected
                        $0.attemptCount += 1
                        $0.lastError = "HTTP \(status)"
                    }
                } else {
                    // Ambiguous 5xx / malformed reply after network dispatch: never blindly auto-replay again.
                    update(id: item.id) {
                        $0.status = .waitingExplicitConfirmation
                        $0.attemptCount += 1
                        $0.lastError = "HTTP \(status)"
                    }
                }
            } catch {
                if error is CancellationError { throw error }
                if let urlError = error as? URLError, Self.isPreSendUnreachable(urlError) {
                    update(id: item.id) {
                        $0.attemptCount += 1
                        $0.lastError = urlError.localizedDescription
                    }
                    break
                } else {
                    // Post-dispatch timeout / connection lost: outcome is unknown -> lock against auto-replay.
                    update(id: item.id) {
                        $0.status = .waitingExplicitConfirmation
                        $0.attemptCount += 1
                        $0.lastError = error.localizedDescription
                    }
                }
            }
        }

        try persist()
        let scoped = items.filter { $0.scopeKey == scope.storageKey }
        return OfflineWriteQueueFlushReport(
            succeededCount: succeeded,
            remainingQueuedCount: scoped.filter { $0.status == .queuedOffline }.count,
            lockedUnknownCount: scoped.filter { $0.status == .waitingExplicitConfirmation }.count,
            rejectedCount: scoped.filter { $0.status == .rejected }.count,
            abortedUnauthorized: abortedUnauthorized,
            succeededPaths: succeededPaths
        )
    }

    /// allin10 offline: drops, unsent, every queued write of `scope` that `OfflineReplayPolicy` does not allow.
    /// Entries locked as "may have reached the server" and refused ones are never sent again anyway; they stay.
    @discardableResult
    public func dropUnreplayable(scope: OfflineWriteQueueScope) throws -> [OfflineReplayPolicy.DropReason] {
        let queued: [OfflineQueuedWriteItem] = items.filter { $0.scopeKey == scope.storageKey && $0.status == .queuedOffline }
        let current: Date = now()
        var droppedIDs: Set<UUID> = []
        var reasons: [OfflineReplayPolicy.DropReason] = []
        for item in queued {
            if let reason = OfflineReplayPolicy.dropReason(for: item, scope: scope, queued: queued, now: current) {
                droppedIDs.insert(item.id)
                reasons.append(reason)
            }
        }
        guard !droppedIDs.isEmpty else { return [] }
        items.removeAll { droppedIDs.contains($0.id) }
        try persist()
        return reasons
    }

    /// The only replay the app uses: first drops what `OfflineReplayPolicy` forbids, then sends what is left once,
    /// with its saved request id. With today's empty `replayablePaths` nothing is left, so nothing is sent.
    public func flushReplayable(
        scope: OfflineWriteQueueScope,
        configuration: APIConfiguration,
        token: String,
        currentScope: () -> OfflineWriteQueueScope?,
        isOnline: () -> Bool,
        transport: any HTTPTransport
    ) async throws -> OfflineWriteQueueFlushReport {
        try dropUnreplayable(scope: scope)
        return try await flushPending(
            scope: scope,
            configuration: configuration,
            token: token,
            currentScope: currentScope,
            isOnline: isOnline,
            transport: transport
        )
    }

    public func discardItem(id: UUID, scope: OfflineWriteQueueScope) throws {
        items.removeAll { $0.id == id && $0.scopeKey == scope.storageKey }
        try persist()
    }

    /// Drops every queued copy of a non-money write whose live send already returned `code == 200`.
    /// Money routes are left untouched. A missing item is a no-op.
    @discardableResult
    public func dropConfirmedWrite(scope: OfflineWriteQueueScope, path: String, idempotencyKey: String) throws -> Bool {
        let normalized = ChinaReviewedRouteCapability.normalized(path)
        if BackendIdempotentWriteRouteCatalog.isMoneyOrCashSensitiveWrite(normalized) { return false }
        let before = items.count
        items.removeAll { $0.scopeKey == scope.storageKey && $0.path == normalized && $0.idempotencyKey == idempotencyKey }
        guard items.count != before else { return false }
        try persist()
        return true
    }

    /// The idempotency key already present on a non-money write. Nil for money, unknown routes, and requests that have not been keyed. Never mints a key.
    nonisolated public static func presentedIdempotencyKey(on request: URLRequest) -> (path: String, key: String)? {
        guard let url = request.url else { return nil }
        let path = ChinaReviewedRouteCapability.normalized(url.path)
        let method = (request.httpMethod ?? "POST").trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        if BackendIdempotentWriteRouteCatalog.isMoneyOrCashSensitiveRequest(request) { return nil }
        guard let spec = BackendIdempotentWriteRouteCatalog.idempotencySupport(for: method, path: path) else { return nil }
        let raw: String?
        switch spec.mechanism {
        case .requestHeader(let name):
            raw = request.value(forHTTPHeaderField: name)
        case .jsonBodyKey(let field):
            raw = jsonStringField(request.httpBody, field)
        case .formFieldKey(let field):
            raw = formStringField(request.httpBody, field)
        }
        guard let raw, HTTPRequestRetrySupport.isValidRequestID(raw) else { return nil }
        return (path, raw)
    }

    /// HTTP 2xx whose JSON `code` is 200. Empty bodies and `{success:true}` are not a confirmed write.
    nonisolated public static func isConfirmedLiveWrite(_ data: Data, status: Int) -> Bool {
        (200..<300).contains(status) && isEnvelopeSuccess(data)
    }

    nonisolated private static func jsonStringField(_ body: Data?, _ field: String) -> String? {
        guard let body, !body.isEmpty,
              let object = try? JSONSerialization.jsonObject(with: body) as? [String: Any] else { return nil }
        return object[field] as? String
    }

    nonisolated private static func formStringField(_ body: Data?, _ field: String) -> String? {
        let text = String(data: body ?? Data(), encoding: .utf8) ?? ""
        var components = URLComponents()
        components.percentEncodedQuery = text
        return components.queryItems?.first { $0.name == field }?.value
    }

    // MARK: - Helpers

    private func resolveOrInjectIdempotencyKey(
        on request: inout URLRequest,
        spec: IdempotentWriteRouteSpec,
        scope: OfflineWriteQueueScope,
        explicitKey: String?
    ) throws -> String {
        switch spec.mechanism {
        case .requestHeader(let headerName):
            if let existing = request.value(forHTTPHeaderField: headerName), HTTPRequestRetrySupport.isValidRequestID(existing) {
                return existing
            }
            let key = try mintKey(subject: scope.storageKey, path: spec.path, body: request.httpBody ?? Data(), explicitKey: explicitKey)
            request.setValue(key, forHTTPHeaderField: headerName)
            return key

        case .jsonBodyKey(let field):
            let contentType = (request.value(forHTTPHeaderField: "Content-Type") ?? "").lowercased()
            if contentType.contains("application/x-www-form-urlencoded") {
                return try resolveOrInjectFormFieldKey(on: &request, field: field, path: spec.path, scope: scope, explicitKey: explicitKey)
            }
            var jsonObject: [String: Any] = [:]
            if let body = request.httpBody, !body.isEmpty {
                guard let parsed = try? JSONSerialization.jsonObject(with: body) as? [String: Any] else {
                    throw OfflineWriteQueueError.invalidRequest
                }
                jsonObject = parsed
            }
            if let existing = jsonObject[field] as? String, HTTPRequestRetrySupport.isValidRequestID(existing) {
                if request.value(forHTTPHeaderField: "Content-Type") == nil {
                    request.setValue("application/json", forHTTPHeaderField: "Content-Type")
                }
                return existing
            }
            let key = try mintKey(subject: scope.storageKey, path: spec.path, body: request.httpBody ?? Data(), explicitKey: explicitKey)
            jsonObject[field] = key
            request.httpBody = try JSONSerialization.data(withJSONObject: jsonObject, options: [.sortedKeys])
            if request.value(forHTTPHeaderField: "Content-Type") == nil {
                request.setValue("application/json", forHTTPHeaderField: "Content-Type")
            }
            return key

        case .formFieldKey(let field):
            return try resolveOrInjectFormFieldKey(on: &request, field: field, path: spec.path, scope: scope, explicitKey: explicitKey)
        }
    }

    private func resolveOrInjectFormFieldKey(
        on request: inout URLRequest,
        field: String,
        path: String,
        scope: OfflineWriteQueueScope,
        explicitKey: String?
    ) throws -> String {
        let bodyText = String(data: request.httpBody ?? Data(), encoding: .utf8) ?? ""
        var components = URLComponents()
        components.percentEncodedQuery = bodyText
        var queryItems = components.queryItems ?? []
        if let existing = queryItems.first(where: { $0.name == field })?.value, HTTPRequestRetrySupport.isValidRequestID(existing) {
            return existing
        }
        let key = try mintKey(subject: scope.storageKey, path: path, body: request.httpBody ?? Data(), explicitKey: explicitKey)
        queryItems.append(URLQueryItem(name: field, value: key))
        components.queryItems = queryItems
        request.httpBody = Data((components.percentEncodedQuery ?? "").utf8)
        if request.value(forHTTPHeaderField: "Content-Type") == nil {
            request.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
        }
        return key
    }

    private func mintKey(subject: String, path: String, body: Data, explicitKey: String?) throws -> String {
        if let explicitKey, HTTPRequestRetrySupport.isValidRequestID(explicitKey) {
            return explicitKey
        }
        if let store = operationIDStore {
            let opID = try store.operationID(subject: subject, object: path, body: body)
            return opID.value
        }
        return UUID().uuidString.replacingOccurrences(of: "-", with: "").lowercased()
    }

    /// True ONLY for pre-send unreachable failures where the request never left the device (safe to auto-replay with idempotency key).
    /// Post-dispatch timeouts (`.timedOut`) and connection drops (`.networkConnectionLost`) return false and stay locked.
    nonisolated public static func isPreSendUnreachable(_ error: Error) -> Bool {
        if let urlError = error as? URLError {
            return isPreSendUnreachable(urlError)
        }
        let nsError = error as NSError
        guard nsError.domain == NSURLErrorDomain else { return false }
        return isPreSendUnreachable(URLError(URLError.Code(rawValue: nsError.code)))
    }

    nonisolated private static func isPreSendUnreachable(_ error: URLError) -> Bool {
        switch error.code {
        case .notConnectedToInternet, .cannotFindHost, .cannotConnectToHost, .dnsLookupFailed, .dataNotAllowed, .internationalRoamingOff:
            return true
        default:
            return false
        }
    }

    nonisolated private static func isEnvelopeSuccess(_ data: Data) -> Bool {
        guard let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { return false }
        if let code = object["code"] as? Int { return code == 200 }
        if let code = object["code"] as? String { return code == "200" }
        return false
    }

    private static func isDefiniteBusinessRejection(_ data: Data, status: Int) -> Bool {
        guard (200..<300).contains(status),
              let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let code = object["code"] as? Int else { return false }
        return (400..<500).contains(code)
    }

    private func remove(id: UUID) {
        items.removeAll { $0.id == id }
    }

    private func update(id: UUID, _ mutate: (inout OfflineQueuedWriteItem) -> Void) {
        guard let index = items.firstIndex(where: { $0.id == id }) else { return }
        mutate(&items[index])
    }

    private func reload() throws {
        guard FileManager.default.fileExists(atPath: fileURL.path) else { items = []; return }
        do {
            let data = try Data(contentsOf: fileURL)
            items = try JSONDecoder().decode([OfflineQueuedWriteItem].self, from: data)
        } catch {
            throw OfflineWriteQueueError.storageCorrupt
        }
    }

    private func persist() throws {
        let dir = fileURL.deletingLastPathComponent()
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let data = try JSONEncoder().encode(items)
        try data.write(to: fileURL, options: .atomic)
    }
}
