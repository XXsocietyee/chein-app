import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

/// The two server flags from `POST /api/config/features`. Both default to off; off means no request leaves the device.
public enum PassportRecapFeature: String, CaseIterable, Sendable {
    case passportSets
    case recapStories
}

/// One route of the passport / recap contracts. These rows stay outside `ChinaReviewedRouteCapability.marks`
/// (the pinned call-site counts): the backend is a draft PR, so every row is `.newBackendOnly` and is live only
/// while its feature flag is on and the host is not China production.
public struct PassportRecapRoute: Equatable, Sendable {
    public let method: String
    /// Normalized template, `{}` for an id segment.
    public let path: String
    public let feature: PassportRecapFeature
    public let mark: ChinaReviewedRouteMark
    /// Body field that carries the idempotency key, when the contract has one.
    public let idempotencyField: String?
    /// Needs the shop's `merchant:verify` permission.
    public let merchant: Bool

    init(_ method: String, _ path: String, _ feature: PassportRecapFeature, idempotencyField: String? = nil, merchant: Bool = false) {
        self.method = method
        self.path = path
        self.feature = feature
        self.mark = .newBackendOnly
        self.idempotencyField = idempotencyField
        self.merchant = merchant
    }
}

public enum PassportRecapRoutes {
    /// Flip only after the backend PRs are deployed to production and the owner approves the release.
    public static let productionAdmitted = false

    public static let rows: [PassportRecapRoute] = [
        PassportRecapRoute("GET", "/api/passport/sets", .passportSets),
        PassportRecapRoute("GET", "/api/passport/sets/{}", .passportSets),
        PassportRecapRoute("POST", "/api/passport/stamps/earn", .passportSets, idempotencyField: "idemKey"),
        PassportRecapRoute("GET", "/api/passport/stations/{}/merchant-code", .passportSets),
        PassportRecapRoute("GET", "/api/passport/sets/{}/rewards", .passportSets),
        PassportRecapRoute("POST", "/api/passport/sets/{}/rewards/claim", .passportSets, idempotencyField: "idemKey"),
        PassportRecapRoute("GET", "/api/passport/claims/mine", .passportSets),
        PassportRecapRoute("POST", "/api/passport/claims/{}/shop", .passportSets),
        PassportRecapRoute("POST", "/api/passport/claims/{}/forfeit", .passportSets),
        PassportRecapRoute("POST", "/api/passport/claims/{}/gift", .passportSets),
        PassportRecapRoute("POST", "/api/passport/merchant/colour-unlock", .passportSets, merchant: true),
        PassportRecapRoute("POST", "/api/passport/merchant/pickup/lookup", .passportSets, merchant: true),
        PassportRecapRoute("POST", "/api/passport/merchant/pickup/redeem", .passportSets, merchant: true),
        PassportRecapRoute("GET", "/api/recap/games/{}", .recapStories),
        PassportRecapRoute("GET", "/api/recap/games", .recapStories),
        PassportRecapRoute("GET", "/api/recap/week", .recapStories),
        PassportRecapRoute("PUT", "/api/recap/week/photos", .recapStories),
        PassportRecapRoute("GET", "/api/recap/crew", .recapStories),
        PassportRecapRoute("GET", "/api/recap/footprint-consent", .recapStories),
        PassportRecapRoute("POST", "/api/recap/footprint-consent", .recapStories, idempotencyField: "requestId"),
        PassportRecapRoute("POST", "/api/recap/location-history/delete", .recapStories),
        PassportRecapRoute("GET", "/api/recap/year", .recapStories)
    ]

    public static func row(method: String, path: String) -> PassportRecapRoute? {
        let key = ChinaReviewedRouteCapability.normalized(path)
        return rows.first { $0.method == method && $0.path == key }
    }

    /// Live means: the row exists, its flag is on, and the request does not target China production
    /// (unless `productionAdmitted`).
    public static func admits(method: String, path: String, url: URL, flags: LaunchFeatureFlags) -> Bool {
        guard let row = row(method: method, path: path), flags.isOn(row.feature.rawValue) else { return false }
        if ChinaReviewedRouteCapability.targetsChinaProduction(url) { return productionAdmitted }
        return true
    }
}

// MARK: - Idempotency

/// Keeps the key of an operation whose outcome is not yet known, so a retry replays the same request.
public protocol PassportRecapKeyStoring: AnyObject {
    func key(for scope: String) -> String?
    func setKey(_ key: String?, for scope: String)
}

public final class PassportRecapMemoryKeyStore: PassportRecapKeyStoring {
    private var keys: [String: String] = [:]
    private let lock = NSLock()

    public init() {}

    public func key(for scope: String) -> String? {
        lock.lock(); defer { lock.unlock() }
        return keys[scope]
    }

    public func setKey(_ key: String?, for scope: String) {
        lock.lock(); defer { lock.unlock() }
        keys[scope] = key
    }
}

public struct PassportRecapIdempotency {
    private let store: PassportRecapKeyStoring
    private let makeKey: () -> String

    public init(store: PassportRecapKeyStoring, makeKey: @escaping () -> String = { UUID().uuidString.lowercased() }) {
        self.store = store
        self.makeKey = makeKey
    }

    /// The pending key for `scope`, or a fresh one that stays pending until `settle`.
    public func key(for scope: String) -> String {
        if let existing = store.key(for: scope) { return existing }
        let fresh = makeKey()
        store.setKey(fresh, for: scope)
        return fresh
    }

    public func settle(_ scope: String) {
        store.setKey(nil, for: scope)
    }

    public static func earnScope(member: String, stationID: Int64) -> String { "passport.earn:\(member):\(stationID)" }
    public static func claimScope(member: String, setID: Int64) -> String { "passport.claim:\(member):\(setID)" }
    public static func consentScope(member: String, share: Bool) -> String { "recap.consent:\(member):\(share ? "agree" : "revoke")" }
}

// MARK: - Client

/// Every endpoint of docs/api/passport.md and docs/api/recap.md. Nothing is sent while the feature flag is off.
public struct PassportRecapClient {
    private let configuration: APIConfiguration
    private let transport: any HTTPTransport
    private let flags: () async -> LaunchFeatureFlags
    private let token: () -> String?
    private let member: () -> String?
    private let idempotency: PassportRecapIdempotency

    public init(configuration: APIConfiguration, transport: any HTTPTransport,
                flags: @escaping () async -> LaunchFeatureFlags,
                token: @escaping () -> String?, member: @escaping () -> String?,
                keys: PassportRecapKeyStoring) {
        self.configuration = configuration
        self.transport = transport
        self.flags = flags
        self.token = token
        self.member = member
        self.idempotency = PassportRecapIdempotency(store: keys)
    }

    public func isEnabled(_ feature: PassportRecapFeature) async -> Bool {
        await flags().isOn(feature.rawValue)
    }

    // MARK: Passport · player

    public func sets(cityCode: String? = nil) async throws -> PassportSetList {
        try await send("GET", "/api/passport/sets", query: cityCode.map { [("cityCode", $0)] } ?? [])
    }

    public func set(id: Int64) async throws -> PassportSetDetail {
        let id = try positive(id)
        return try await send("GET", "/api/passport/sets/\(id)")
    }

    /// Base stamp by arrival plus the station plate code. A retry after an unknown outcome reuses the same `idemKey`.
    public func earn(stationID: Int64, plateCode: String, lat: Double, lng: Double, coordSystem: PassportCoordSystem,
                     accuracyM: Double?) async throws -> PassportEarnResult {
        let code = plateCode.trimmingCharacters(in: .whitespacesAndNewlines)
        guard stationID > 0, !code.isEmpty, lat.isFinite, lng.isFinite, coordSystem != .unknown else {
            throw PassportRecapError.invalidRequest
        }
        let scope = PassportRecapIdempotency.earnScope(member: try memberID(), stationID: stationID)
        return try await idempotent(scope) { key in
            let body = PassportEarnRequest(stationId: stationID, plateCode: code, lat: lat, lng: lng,
                                           coordSystem: coordSystem, accuracyM: accuracyM, idemKey: key)
            return try await send("POST", "/api/passport/stamps/earn", body: body)
        }
    }

    /// Short-lived signed code the member shows at the partner shop to unlock the colour version.
    public func merchantCode(stationID: Int64) async throws -> PassportMerchantCode {
        let id = try positive(stationID)
        return try await send("GET", "/api/passport/stations/\(id)/merchant-code")
    }

    public func rewards(setID: Int64) async throws -> PassportRewardsPage {
        let id = try positive(setID)
        return try await send("GET", "/api/passport/sets/\(id)/rewards")
    }

    /// One claim per member per set; a repeat (same key or not) returns the existing claim.
    public func claim(setID: Int64, tier: PassportRewardTier, pickupMerchantID: Int64) async throws -> PassportClaimResult {
        guard setID > 0, pickupMerchantID > 0, tier == .white || tier == .gold else { throw PassportRecapError.invalidRequest }
        let scope = PassportRecapIdempotency.claimScope(member: try memberID(), setID: setID)
        return try await idempotent(scope) { key in
            try await send("POST", "/api/passport/sets/\(setID)/rewards/claim",
                           body: PassportClaimRequest(tier: tier, pickupMerchantId: pickupMerchantID, idemKey: key))
        }
    }

    public func myClaims() async throws -> PassportClaimList {
        try await send("GET", "/api/passport/claims/mine")
    }

    public func changeShop(claimID: Int64, pickupMerchantID: Int64) async throws -> PassportClaimResult {
        let id = try positive(claimID)
        guard pickupMerchantID > 0 else { throw PassportRecapError.invalidRequest }
        return try await send("POST", "/api/passport/claims/\(id)/shop", body: ["pickupMerchantId": pickupMerchantID])
    }

    public func forfeit(claimID: Int64) async throws -> PassportClaimResult {
        let id = try positive(claimID)
        return try await send("POST", "/api/passport/claims/\(id)/forfeit", body: [String: Int64]())
    }

    /// Only to a mutual follower, once. A new pickup code is issued to the recipient.
    public func gift(claimID: Int64, toMemberID: Int64) async throws -> PassportClaimResult {
        let id = try positive(claimID)
        guard toMemberID > 0 else { throw PassportRecapError.invalidRequest }
        return try await send("POST", "/api/passport/claims/\(id)/gift", body: ["toMemberId": toMemberID])
    }

    // MARK: Passport · merchant (`merchant:verify`)

    public func colourUnlock(code: String) async throws -> PassportColourUnlockResult {
        try await send("POST", "/api/passport/merchant/colour-unlock", body: ["code": try nonEmpty(code)])
    }

    public func pickupLookup(pickupCode: String) async throws -> PassportPickupView {
        try await send("POST", "/api/passport/merchant/pickup/lookup", body: ["pickupCode": try nonEmpty(pickupCode)])
    }

    public func pickupRedeem(pickupCode: String) async throws -> PassportPickupView {
        try await send("POST", "/api/passport/merchant/pickup/redeem", body: ["pickupCode": try nonEmpty(pickupCode)])
    }

    // MARK: Recaps

    public func game(routeSessionID: Int64) async throws -> RecapGame {
        let id = try positive(routeSessionID)
        return try await send("GET", "/api/recap/games/\(id)")
    }

    public func games(limit: Int? = nil) async throws -> RecapGameList {
        try await send("GET", "/api/recap/games", query: limit.map { [("limit", String(max(1, min(50, $0))))] } ?? [])
    }

    /// nil reads the last finished ISO week.
    public func week(_ week: String? = nil) async throws -> RecapWeek {
        try await send("GET", "/api/recap/week", query: week.map { [("week", $0)] } ?? [])
    }

    public func choosePhotos(week: String, roamStampIDs: [Int64]) async throws -> RecapWeek {
        guard !week.isEmpty, roamStampIDs.count <= 9, roamStampIDs.allSatisfy({ $0 > 0 }) else {
            throw PassportRecapError.invalidRequest
        }
        return try await send("PUT", "/api/recap/week/photos", body: RecapPhotoChoiceRequest(week: week, roamStampIds: roamStampIDs))
    }

    public func crew(groupType: RecapGroupType, groupID: Int64, week: String? = nil) async throws -> RecapCrew {
        guard groupType == .club || groupType == .team else { throw PassportRecapError.invalidRequest }
        var query = [("groupType", groupType.rawValue), ("groupId", String(try positive(groupID)))]
        if let week { query.append(("week", week)) }
        return try await send("GET", "/api/recap/crew", query: query)
    }

    public func footprintConsent() async throws -> RecapFootprintConsent {
        try await send("GET", "/api/recap/footprint-consent")
    }

    /// Opt-in (default off). Idempotent per `requestId`; a pending request for the opposite choice is dropped.
    public func setFootprintConsent(share: Bool) async throws -> RecapFootprintConsent {
        let member = try memberID()
        idempotency.settle(PassportRecapIdempotency.consentScope(member: member, share: !share))
        return try await idempotent(PassportRecapIdempotency.consentScope(member: member, share: share)) { key in
            try await send("POST", "/api/recap/footprint-consent", body: RecapFootprintConsentRequest(share: share, requestId: key))
        }
    }

    /// Clears recap footprints, sets the purge watermark and revokes footprint sharing.
    public func deleteLocationHistory() async throws -> RecapLocationPurge {
        try await send("POST", "/api/recap/location-history/delete", body: [String: Int64]())
    }

    /// Available from 28 December local time; earlier reads fail `NOT_READY` with `readyAt`.
    public func year(_ year: Int? = nil) async throws -> RecapYear {
        try await send("GET", "/api/recap/year", query: year.map { [("year", String($0))] } ?? [])
    }

    // MARK: Transport

    private func idempotent<T>(_ scope: String, _ call: (String) async throws -> T) async throws -> T {
        let key = idempotency.key(for: scope)
        do {
            let value = try await call(key)
            idempotency.settle(scope)
            return value
        } catch let error as PassportRecapError where error.isSettled || error == .notAdmitted || error == .signedOut {
            idempotency.settle(scope)
            throw error
        }
    }

    private func send<T: Decodable>(_ method: String, _ path: String, query: [(String, String)] = []) async throws -> T {
        try await perform(method, path, query: query, body: nil)
    }

    private func send<T: Decodable, B: Encodable>(_ method: String, _ path: String, body: B) async throws -> T {
        let data: Data
        do { data = try JSONEncoder().encode(body) } catch { throw PassportRecapError.invalidRequest }
        return try await perform(method, path, query: [], body: data)
    }

    private func perform<T: Decodable>(_ method: String, _ path: String, query: [(String, String)], body: Data?) async throws -> T {
        guard let token = token(), AuthRequestBuilder.isValidToken(token) else { throw PassportRecapError.signedOut }
        let request = try make(method, path, query: query, body: body, token: token)
        guard let url = request.url, PassportRecapRoutes.admits(method: method, path: path, url: url, flags: await flags()) else {
            throw PassportRecapError.notAdmitted
        }
        let data: Data
        let status: Int
        do {
            (data, status) = try await transport.send(request)
        } catch is CancellationError {
            throw CancellationError()
        } catch {
            throw PassportRecapError.outcomeUnknown
        }
        return try PassportRecapEnvelope.decode(T.self, from: data, httpStatus: status)
    }

    private func make(_ method: String, _ path: String, query: [(String, String)], body: Data?, token: String) throws -> URLRequest {
        let url = path.split(separator: "/").reduce(configuration.baseURL) { $0.appendingPathComponent(String($1)) }
        guard var parts = URLComponents(url: url, resolvingAgainstBaseURL: false) else { throw PassportRecapError.invalidRequest }
        if !query.isEmpty { parts.queryItems = query.map { URLQueryItem(name: $0.0, value: $0.1) } }
        guard let final = parts.url else { throw PassportRecapError.invalidRequest }
        var request = URLRequest(url: final)
        request.httpMethod = method
        request.cachePolicy = .reloadIgnoringLocalCacheData
        request.timeoutInterval = 20
        request.httpShouldHandleCookies = false
        request.setValue(token, forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        if let body {
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
            request.httpBody = body
        }
        return request
    }

    private func memberID() throws -> String {
        guard let member = member(), !member.isEmpty else { throw PassportRecapError.signedOut }
        return member
    }

    private func positive(_ id: Int64) throws -> Int64 {
        guard id > 0 else { throw PassportRecapError.invalidRequest }
        return id
    }

    private func nonEmpty(_ text: String) throws -> String {
        let value = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !value.isEmpty else { throw PassportRecapError.invalidRequest }
        return value
    }
}
