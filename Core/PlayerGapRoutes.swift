import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

/// G7/G8 capability gaps: player routes the mini-program calls that the app did not.
/// Each method is one request with no retry. Shapers port the mini-program helpers named beside them.
/// Money routes (payment readiness, payout receiver, settlement) and club host-only routes are not here.
public enum PlayerGapReply: Equatable, Sendable {
    case ok(PlayWireValue, message: String?)
    case refused(code: Int, message: String?)
    case unauthorized
    case unknown
    /// The server sent a sentence, and this is not a proven 4xx refusal. Show it and let the player try again.
    case retryable(message: String)

    /// A non-empty trimmed server sentence. Blank and missing sentences stay nil.
    public static func sentence(_ text: String?) -> String? {
        let trimmed = text?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return trimmed.isEmpty ? nil : trimmed
    }

    /// Only a 4xx business code proves the server did not apply the request.
    /// Any other outcome that still carries `msg` stays retryable instead of dropping the sentence.
    public static func classify(data: Data, status: Int) -> PlayerGapReply {
        let envelope = try? JSONDecoder().decode(PlayWireValue.self, from: data)
        let code = envelope?["code"].tolerantInteger
        let raw = envelope?["msg"].text
        if status == 401 || code == 401 { return .unauthorized }
        guard (200..<300).contains(status), let envelope, let code else {
            if let sentence = sentence(raw) { return .retryable(message: sentence) }
            return .unknown
        }
        if code == 200 { return .ok(envelope["data"], message: raw) }
        guard (400..<500).contains(code) else {
            if let sentence = sentence(raw) { return .retryable(message: sentence) }
            return .unknown
        }
        return .refused(code: code, message: raw)
    }

    public var data: PlayWireValue? { if case .ok(let value, _) = self { return value }; return nil }
    public var message: String? {
        switch self {
        case .ok(_, let m), .refused(_, let m): return m
        case .retryable(let m): return m
        default: return nil
        }
    }

    /// A player write that did not succeed can be tried again. Sign-in and a completed write are not retries.
    public var offersRetry: Bool {
        switch self {
        case .ok, .unauthorized: return false
        case .refused, .unknown, .retryable: return true
        }
    }
}

@MainActor public final class PlayerGapService {
    /// Every route this service may build, relative to the API base.
    public static let paths: Set<String> = [
        "api/official/active-for-roam", "api/official/signup-command", "api/official/signup-command/query",
        "api/official/signup-command/cancel", "api/team/invite-qrcode", "api/team/area/state",
        "api/team/area/consent", "api/team/area/sync", "api/registration/join_info", "api/city/nodes/favorites",
        "api/city/nodes/merchant/{}", "api/activity/publish_precheck", "api/media/asset/attribution",
        "api/object-card/rename", "api/user/player-code", "api/club/event-ops/host/request",
        "api/club/lead/arrive", "api/club/lead/broadcast", "api/club/post/like-state"
    ]

    public let baseURL: URL
    public let accountID: Int?
    private let token: () -> String?
    let transport: any HTTPTransport

    public init(baseURL: URL, accountID: Int? = nil, token: @escaping () -> String?, transport: any HTTPTransport) {
        self.baseURL = baseURL; self.accountID = accountID; self.token = token; self.transport = transport
    }

    // MARK: request shapes

    func makeRequest(_ path: String, method: String, query: [String: String] = [:],
                     json: [String: PlayWireValue]? = nil, form: [String: String]? = nil) throws -> URLRequest {
        let segments = path.split(separator: "/", omittingEmptySubsequences: false)
        guard segments.first == "api", segments.allSatisfy({ !$0.isEmpty && $0.utf8.allSatisfy {
                  (48...57).contains($0) || (65...90).contains($0) || (97...122).contains($0) || $0 == 45 || $0 == 95
              } }), let token = token(), AuthRequestBuilder.isValidToken(token) else { throw APIError.invalidRequest }
        var url = baseURL.appendingPathComponent(path)
        if !query.isEmpty {
            guard var components = URLComponents(url: url, resolvingAgainstBaseURL: false) else { throw APIError.invalidConfiguration }
            components.queryItems = query.sorted { $0.key < $1.key }.map { URLQueryItem(name: $0.key, value: $0.value) }
            guard let built = components.url else { throw APIError.invalidRequest }
            url = built
        }
        var request = URLRequest(url: url)
        request.httpMethod = method
        request.timeoutInterval = 20; request.cachePolicy = .reloadIgnoringLocalCacheData
        request.setValue(token, forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        if let json {
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
            let encoder = JSONEncoder(); encoder.outputFormatting = [.sortedKeys]
            request.httpBody = try encoder.encode(json)
        } else if let form {
            request.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
            var components = URLComponents()
            components.queryItems = form.sorted { $0.key < $1.key }.map { URLQueryItem(name: $0.key, value: $0.value) }
            let encoded = (components.percentEncodedQuery ?? "").replacingOccurrences(of: "+", with: "%2B")
            request.httpBody = Data(encoded.utf8)
        }
        return request
    }

    /// Multipart POST. The appeal image upload uses this so the file bytes are not passed through the JSON encoder.
    func makeMultipart(_ path: String, body: Data, boundary: String, timeout: TimeInterval) throws -> URLRequest {
        let segments = path.split(separator: "/", omittingEmptySubsequences: false)
        guard segments.first == "api", segments.allSatisfy({ !$0.isEmpty && $0.utf8.allSatisfy {
                  (48...57).contains($0) || (65...90).contains($0) || (97...122).contains($0) || $0 == 45 || $0 == 95
              } }), let token = token(), AuthRequestBuilder.isValidToken(token),
              !body.isEmpty, (1.0...120.0).contains(timeout),
              !boundary.isEmpty, boundary.utf8.allSatisfy({ $0 >= 33 && $0 != 34 && $0 < 127 }) else { throw APIError.invalidRequest }
        var request = URLRequest(url: baseURL.appendingPathComponent(path))
        request.httpMethod = "POST"
        request.httpBody = body
        request.timeoutInterval = timeout
        request.cachePolicy = .reloadIgnoringLocalCacheData
        request.httpShouldHandleCookies = false
        request.setValue(token, forHTTPHeaderField: "Authorization")
        request.setValue("multipart/form-data; boundary=\(boundary)", forHTTPHeaderField: "Content-Type")
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        return request
    }

    func send(_ request: URLRequest) async -> PlayerGapReply {
        do {
            let (data, status) = try await transport.send(request)
            return PlayerGapReply.classify(data: data, status: status)
        } catch { return .unknown }
    }

    private func get(_ path: String, query: [String: String] = [:]) async -> PlayerGapReply {
        guard let request = try? makeRequest(path, method: "GET", query: query) else { return .unknown }
        return await send(request)
    }
    private func post(_ path: String, json: [String: PlayWireValue]) async -> PlayerGapReply {
        guard let request = try? makeRequest(path, method: "POST", json: json) else { return .unknown }
        return await send(request)
    }
    private func postForm(_ path: String, form: [String: String]) async -> PlayerGapReply {
        guard let request = try? makeRequest(path, method: "POST", form: form) else { return .unknown }
        return await send(request)
    }

    // MARK: official events

    /// `utils/roam-official-active.js`: GET with no parameters.
    public func activeOfficialForRoam() async -> OfficialRoamActiveCard? {
        guard case .ok(let data, _) = await get("api/official/active-for-roam") else { return nil }
        return OfficialRoamActiveCard.make(data["list"].array ?? data.array)
    }

    /// `utils/team-event-command.js` domain SIGNUP: submit sends the frozen command, query sends `{requestId}`.
    public func signupCommand(_ mode: OfficialSignupCommandMode, command: OfficialSignupCommand) async -> OfficialSignupReceipt? {
        guard case .ok(let data, _) = await signupExchange(mode, command: command) else { return nil }
        return OfficialSignupReceipt(data, requestID: command.requestID)
    }

    /// The signup write itself, including a refusal or a retryable server sentence. `signupCommand` keeps the ok-only receipt.
    public func signupExchange(_ mode: OfficialSignupCommandMode, command: OfficialSignupCommand) async -> PlayerGapReply {
        let path: String
        let body: [String: PlayWireValue]
        switch mode {
        case .submit: path = "api/official/signup-command"; body = command.body
        case .cancel: path = "api/official/signup-command/cancel"; body = command.body
        case .query: path = "api/official/signup-command/query"; body = ["requestId": .string(command.requestID)]
        }
        return await post(path, json: body)
    }

    // MARK: team

    /// `pages/team/utils/team-invite-qr.js` load + viewOf.
    public func teamInviteQRCode(teamID: Int) async -> TeamInviteQRView {
        guard teamID > 0 else { return .error(message: nil) }
        return TeamInviteQRView.make(await post("api/team/invite-qrcode", json: ["teamId": .int(teamID)]))
    }

    public func teamTrailState(activityID: Int) async -> PlayerGapReply {
        await get("api/team/area/state", query: ["activityId": String(activityID)])
    }
    public func teamTrailConsent(activityID: Int, share: Bool) async -> PlayerGapReply {
        await post("api/team/area/consent", json: ["activityId": .string(String(activityID)), "share": .bool(share)])
    }
    public func teamTrailSync(activityID: Int, points: [TeamTrailPoint], done: Int, finished: Bool = false) async -> PlayerGapReply {
        var body: [String: PlayWireValue] = [
            "activityId": .string(String(activityID)),
            "pts": .array(points.map { .array([.number($0.latitude), .number($0.longitude)]) }),
            "done": .int(done)
        ]
        if finished { body["finished"] = .bool(true) }
        return await post("api/team/area/sync", json: body)
    }

    // MARK: registration / club ops

    /// Profile `loadJoinData`: `{member_id}`; a 200 without data is `{id:0}`.
    public func joinInfo(memberID: Int) async -> RegistrationJoinInfo? {
        guard memberID > 0, case .ok(let data, _) = await postForm("api/registration/join_info", form: ["member_id": String(memberID)]) else { return nil }
        return RegistrationJoinInfo(data)
    }

    /// Baoming `requestHost`: JSON `{activityId, ticketId}`. The result is the reread reservation state, not this reply.
    public func requestHost(activityID: Int, ticketID: Int) async -> PlayerGapReply {
        guard activityID > 0, ticketID > 0 else { return .unknown }
        return await post("api/club/event-ops/host/request", json: ["activityId": .int(activityID), "ticketId": .int(ticketID)])
    }

    /// Activity publish `guardPublisherRole`: 200 allows, 401 is sign-in, 403 is a denial with the server text.
    public func publishPrecheck(merchantHost: Bool) async -> ActivityPublishPrecheck {
        ActivityPublishPrecheck.make(await postForm("api/activity/publish_precheck", form: merchantHost ? ["scope": "MERCHANT"] : [:]))
    }

    // MARK: club lead (member actions only)

    /// `leadArrive`: one GCJ-02 fix the player approved for this check-in.
    public func leadArrive(activityID: Int, latitude: Double, longitude: Double) async -> PlayerGapReply {
        guard activityID > 0, latitude.isFinite, longitude.isFinite, abs(latitude) <= 90, abs(longitude) <= 180 else { return .unknown }
        return await postForm("api/club/lead/arrive", form: ["activityId": String(activityID),
            "latitude": String(latitude), "longitude": String(longitude)])
    }
    public func leadBroadcast(activityID: Int, text: String) async -> PlayerGapReply {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard activityID > 0, !trimmed.isEmpty else { return .unknown }
        return await postForm("api/club/lead/broadcast", form: ["activityId": String(activityID), "text": text])
    }

    /// Club detail like readback after an unknown like outcome.
    public func clubPostLikeState(postID: Int, clubID: Int) async -> ClubPostLikeState? {
        guard postID > 0, clubID > 0,
              case .ok(let data, _) = await post("api/club/post/like-state", json: ["id": .int(postID), "clubId": .int(clubID)]) else { return nil }
        return ClubPostLikeState(data, postID: postID, clubID: clubID)
    }

    // MARK: city, media, cards, profile

    /// `pages/mylike`: one full read, no paging. Rows keyed by `poiId`.
    public func favoriteCityNodes() async -> [CityFavoriteNode]? {
        guard case .ok(let data, _) = await get("api/city/nodes/favorites"), let rows = data.array else { return nil }
        guard rows.allSatisfy({ $0.object != nil }) else { return nil }
        return rows.compactMap(CityFavoriteNode.init)
    }

    /// `merchant-node-favorite.js` shapeMerchantNode: nil hides the block.
    public func merchantCityNode(merchantID: Int) async -> CityMerchantNode? {
        guard merchantID > 0, case .ok(let data, _) = await get("api/city/nodes/merchant/\(merchantID)") else { return nil }
        return CityMerchantNode(data)
    }

    /// The same read as `merchantCityNode`, with the reply kept: an answer without a node (or a 4xx refusal) is a shop
    /// without a place, while no answer is a failed read the page retries (native poi-detail `merchantId`).
    public func merchantCityNodeRead(merchantID: Int) async -> CityMerchantNodeRead {
        guard merchantID > 0 else { return .none }
        return CityMerchantNodeRead(await get("api/city/nodes/merchant/\(merchantID)"))
    }

    /// BL-69 toggle: only a 200 with a boolean `favorited` counts; anything else leaves local state unchanged.
    public func toggleCityNodeFavorite(poiID: Int) async -> Bool? {
        guard case .ok(let data, _) = await postCityNodeFavorite(poiID: poiID) else { return nil }
        return data["favorited"].bool
    }

    /// The favorite write, so a refusal or a retryable sentence is not dropped on the way to `Bool?`.
    public func postCityNodeFavorite(poiID: Int) async -> PlayerGapReply {
        guard poiID > 0 else { return .unknown }
        return await post("api/city/nodes/\(poiID)/favorite", json: [:])
    }

    /// `topic-adoption.js` creditText: only the attribution line, at most 40 characters.
    public func assetCredit(reference: String) async -> String? {
        let reference = reference.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !reference.isEmpty, case .ok(let data, _) = await get("api/media/asset/attribution", query: ["reference": reference]) else { return nil }
        return MediaAssetCredit.text(data)
    }

    /// Object cards `onRenameSubmit` (chengyin `de13d8e3` `index.js`).
    /// A saved title comes back in `data.title`. HTTP other than 200 is `successStatusAbnormal`
    /// (the body is ignored). A transport failure is `fail` (`.dropped`). An HTTP 200 that did not
    /// save keeps the server sentence, or nil when there is none (`renameErrorText`).
    public func renameObjectCard(id: Int, title: String) async -> ObjectCardRenameResult {
        guard id > 0 else { return .failed(message: nil) }
        guard let request = try? makeRequest("api/object-card/rename", method: "POST", form: ["id": String(id), "title": title]) else {
            return .failed(message: nil)
        }
        let data: Data
        let status: Int
        do { (data, status) = try await transport.send(request) } catch { return .dropped }
        if status != 200 { return .failed(message: nil) }
        let reply = PlayerGapReply.classify(data: data, status: status)
        if case .ok(let body, _) = reply, let saved = body["title"].text { return .renamed(saved) }
        return .failed(message: PlayerGapReply.sentence(reply.message))
    }

    /// `player-code.js` readPlayerCode: only an http(s) `data.qr`.
    public func playerCode() async -> URL? {
        guard case .ok(let data, _) = await post("api/user/player-code", json: [:]) else { return nil }
        return PlayerCode.read(data)
    }
}

// MARK: - Shapers

public struct OfficialRoamActiveCard: Equatable {
    public let firstTitle: String
    public let count: Int
    public let cover: String
    /// Set only when one event is open, so the card opens its detail; several go to the list.
    public let eventID: Int?

    static func make(_ list: [PlayWireValue]?) -> OfficialRoamActiveCard? {
        guard let list else { return nil }
        let rows = list.filter { row in
            guard row["id"].tolerantInteger != nil, let title = row["title"].text else { return false }
            return !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        }
        guard let first = rows.first, let title = first["title"].text else { return nil }
        return .init(firstTitle: title.trimmingCharacters(in: .whitespacesAndNewlines), count: rows.count,
                     cover: (first["coverImg"].text ?? "").trimmingCharacters(in: .whitespacesAndNewlines),
                     eventID: rows.count == 1 ? first["id"].tolerantInteger : nil)
    }
}

public enum OfficialSignupCommandMode { case submit, query, cancel }

/// One frozen signup intention. The 32-hex request id is persisted before dispatch.
public struct OfficialSignupCommand: Codable, Equatable {
    public let eventID: Int
    public let requestID: String
    public let action: String
    public init?(eventID: Int, requestID: String, action: String = "signup") {
        guard eventID > 0, OfficialSignupCommand.validRequestID(requestID) else { return nil }
        self.eventID = eventID; self.requestID = requestID; self.action = action
    }
    var body: [String: PlayWireValue] {
        ["targetId": .string(String(eventID)), "action": .string(action), "requestId": .string(requestID)]
    }
    public static func validRequestID(_ value: String) -> Bool {
        value.count == 32 && value.allSatisfy { ("0"..."9").contains($0) || ("a"..."f").contains($0) }
    }
    public static func newRequestID() -> String { UUID().uuidString.replacingOccurrences(of: "-", with: "").lowercased() }
}

public struct OfficialSignupReceipt: Equatable {
    public enum State: String { case applied = "APPLIED", rejected = "REJECTED", cancelled = "CANCELLED" }
    public let state: State
    public let message: String?
    public let errorCode: String?
    /// A receipt for another request id, or a non-terminal state, is not a result.
    init?(_ raw: PlayWireValue, requestID: String) {
        guard raw["requestId"].text == requestID, let state = raw["state"].text.flatMap(State.init(rawValue:)) else { return nil }
        self.state = state; message = raw["message"].text
        errorCode = raw["errorCode"].text ?? raw["data"]["errorCode"].text
    }
    public var safetyBlocked: Bool { state == .rejected && errorCode == "ORIENT_SAFETY_BLOCKED" }
}

/// Persisted signup intentions per account and event. Absence from the server never clears one.
public protocol OfficialSignupCommandStoring: AnyObject {
    func load(key: String) -> OfficialSignupCommand?
    func save(_ command: OfficialSignupCommand, key: String) -> Bool
    func clear(key: String) -> Bool
}

public final class OfficialSignupCommandDefaultsStore: OfficialSignupCommandStoring {
    private let defaults: UserDefaults
    public init(defaults: UserDefaults = .standard) { self.defaults = defaults }
    public func load(key: String) -> OfficialSignupCommand? {
        defaults.data(forKey: key).flatMap { try? JSONDecoder().decode(OfficialSignupCommand.self, from: $0) }
    }
    public func save(_ command: OfficialSignupCommand, key: String) -> Bool {
        guard let data = try? JSONEncoder().encode(command) else { return false }
        defaults.set(data, forKey: key)
        return load(key: key) == command
    }
    public func clear(key: String) -> Bool { defaults.removeObject(forKey: key); return defaults.data(forKey: key) == nil }
}

/// Port of `createRecovery` for domain SIGNUP with `settle` on.
@MainActor @Observable public final class OfficialSignupCommandFlow {
    public enum Phase: Equatable { case idle, busy, unknown, settled(OfficialSignupReceipt.State, message: String?), storageError }
    public private(set) var phase: Phase = .idle
    /// The kept request id while recovery is on screen. Cleared only by `acknowledge`.
    public private(set) var requestID: String?
    /// The server sentence from the last write that did not settle. Nil when the body had none.
    public private(set) var failureMessage: String?
    public private(set) var safetyBlocked = false
    private let service: PlayerGapService
    private let store: any OfficialSignupCommandStoring
    private let key: String
    private let eventID: Int

    public init(service: PlayerGapService, store: any OfficialSignupCommandStoring, accountID: Int, eventID: Int) {
        self.service = service; self.store = store; self.eventID = eventID
        key = "cy-team-event-command-v1:\(accountID):SIGNUP:\(eventID)"
        if let saved = store.load(key: key) {
            phase = .unknown
            requestID = saved.requestID
        }
    }

    public var hasPending: Bool { store.load(key: key) != nil || phase == .busy }

    /// Persistence precedes dispatch. An open intention is never replaced by a new one.
    public func start() async -> OfficialSignupReceipt.State? {
        guard phase != .busy, store.load(key: key) == nil, AgeSessionGate.shared.enter(.eventRegistration) else { return nil }
        guard let command = OfficialSignupCommand(eventID: eventID, requestID: OfficialSignupCommand.newRequestID()),
              store.save(command, key: key) else { phase = .storageError; return nil }
        return await send(.submit, command)
    }
    public func query() async -> OfficialSignupReceipt.State? { await resume(.query) }
    public func retry() async -> OfficialSignupReceipt.State? {
        guard AgeSessionGate.shared.enter(.eventRegistration) else { return nil }
        return await resume(.submit)
    }
    public func cancel() async -> OfficialSignupReceipt.State? { await resume(.cancel) }

    /// Terminal recovery only (`APPLIED` / `REJECTED` / `CANCELLED`). Drops the card so a new signup can start.
    public func acknowledge() {
        guard case .settled = phase else { return }
        requestID = nil
        safetyBlocked = false
        failureMessage = nil
        phase = .idle
    }

    private func resume(_ mode: OfficialSignupCommandMode) async -> OfficialSignupReceipt.State? {
        guard phase != .busy, let command = store.load(key: key) else { return nil }
        return await send(mode, command)
    }

    private func send(_ mode: OfficialSignupCommandMode, _ command: OfficialSignupCommand) async -> OfficialSignupReceipt.State? {
        phase = .busy
        requestID = command.requestID
        failureMessage = nil
        let reply = await service.signupExchange(mode, command: command)
        guard case .ok(let data, _) = reply, let receipt = OfficialSignupReceipt(data, requestID: command.requestID) else {
            failureMessage = PlayerGapReply.sentence(reply.message)
            phase = .unknown
            return nil
        }
        // A terminal receipt is a definite result: archive the slot and keep a plain outcome.
        guard store.clear(key: key) else { phase = .storageError; return nil }
        safetyBlocked = receipt.safetyBlocked
        phase = .settled(receipt.state, message: receipt.state == .rejected ? receipt.message : nil)
        return receipt.state
    }
}

public enum TeamInviteQRView: Equatable {
    case ready(qr: URL, code: String)
    case code(String)
    case error(message: String?)

    /// `viewOf`: the code comes only from the reply; the image only when `qrState` is READY with a URL.
    static func make(_ reply: PlayerGapReply) -> TeamInviteQRView {
        // MP team-invite-qr.js `load` fail(): 网络不太好，稍后再试.
        if case .unknown = reply { return .error(message: W8Text.t("网络不太好，稍后再试", "The network is weak. Try again later.")) }
        guard case .ok(let data, _) = reply, data.object != nil else { return .error(message: reply.message) }
        let code = (data["inviteCode"].text ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        // MP viewOf: a reply without a join code is 邀请已失效.
        guard !code.isEmpty else { return .error(message: W8Text.t("邀请已失效", "This invitation has expired")) }
        if data["qrState"].text == "READY", let raw = data["qrcodeUrl"].text?.trimmingCharacters(in: .whitespacesAndNewlines),
           PlayExperienceService.validHTTPS(raw), let url = URL(string: raw) {
            return .ready(qr: url, code: code)
        }
        return .code(code)
    }

    /// `normalizeJoinCode`: six-character codes are case-insensitive; two legacy forms still pass.
    public static func normalizeJoinCode(_ text: String) -> String? {
        let code = text.filter { !$0.isWhitespace }
        let six = Set("23456789ABCDEFGHJKMNPQRSTUVWXYZ")
        if code.count == 6, code.uppercased().allSatisfy({ six.contains($0) }) { return code.uppercased() }
        if code.count == 22, code.allSatisfy({ $0.isASCII && ($0.isLetter || $0.isNumber || $0 == "_" || $0 == "-") }) { return code }
        if code.count == 32, code.allSatisfy({ $0.isHexDigit }) { return code.lowercased() }
        return nil
    }
}

public struct TeamTrailPoint: Equatable {
    public let latitude: Double, longitude: Double
    public init(latitude: Double, longitude: Double) { self.latitude = latitude; self.longitude = longitude }
}

public struct TeamTrailTeam: Equatable, Identifiable {
    public let id: String
    public let name: String
    public let avatar: String
    public let colorIndex: Int
    public let done: Int
    public let points: [TeamTrailPoint]
    public var last: TeamTrailPoint { points[points.count - 1] }
    /// `initialOf`: the first character of the name when there is no avatar.
    public var initial: String { avatar.isEmpty ? name.trimmingCharacters(in: .whitespaces).first.map(String.init) ?? "" : "" }
}

public struct TeamTrailState: Equatable {
    public var available = false, share = false, decided = false
}

/// Team area sharing on an activity run: teammates only (`api/team/area/*`; the old `api/team/trail/*` routes
/// also showed the player to other teams in the session). Only while the player shares.
/// About 12 s per sync, backing off to 60 s.
///
/// O9 (wave-1224) location privacy, on top of the MP port:
/// - What leaves the phone is one coarse area (`CoarseArea`, 500 m cell centre), never fixes or a route.
/// - Sharing is two-sided: the server's `mutual` flag must say a teammate also consented before my area uploads
///   (a missing flag is no); teammates' areas show only while I share too.
/// - Sharing expires (`TeamAreaShareSession.defaultTTL`, or the server's `expiresAt` when that is sooner);
///   renewing is an explicit tap on the row that comes back.
/// - Stop means stop: player stop, run end, leaving, permission revoke, account change and expiry all end local
///   recording and sharing synchronously, purge local data, and revoke on the server (retried until confirmed;
///   after the page is gone `TeamAreaStopRetry` keeps trying a few times).
@MainActor @Observable public final class TeamTrailModel {
    public static let interval: TimeInterval = 12, maxInterval: TimeInterval = 60, maxUpload = 40
    public private(set) var state = TeamTrailState()
    public private(set) var teams: [TeamTrailTeam] = []
    public private(set) var session: TeamAreaShareSession
    private let service: PlayerGapService
    private let activityID: Int
    private let now: () -> Date
    private let access: () -> LocationAccess
    private var colorByKey: [String: Int] = [:]
    private let stopRetryWaits: [TimeInterval]
    private var stopped = false
    /// Counts local stops (`stopSharing`, `finish`). A yes compares it across its awaits: a stop that came while
    /// the yes was in flight wins, whatever the reply says.
    private var stopEpoch = 0
    /// Set by `purgeLocal`; the host clears its sampler buffer when it sees a new value.
    public private(set) var purgeGeneration = 0
    /// The player has made a choice at least once on this entry. After that the consent sheet never opens by
    /// itself again (mid-run the row asks; the player taps it).
    public private(set) var decidedThisEntry = false

    public init(service: PlayerGapService, activityID: Int, ttl: TimeInterval = TeamAreaShareSession.defaultTTL,
                now: @escaping () -> Date = Date.init, access: @escaping () -> LocationAccess = { .precise },
                stopRetryWaits: [TimeInterval] = TeamAreaStopRetry.waits) {
        self.service = service; self.activityID = activityID
        self.session = TeamAreaShareSession(ttl: ttl); self.now = now; self.access = access
        self.stopRetryWaits = stopRetryWaits
    }

    public func load() async {
        defer { noteDecided() }
        let reply = await service.teamTrailState(activityID: activityID)
        guard let data = reply.data, data.object != nil, data["available"].bool == true else { state = .init(); return }
        let serverShares = data["share"].bool == true
        guard serverShares, !session.isRecording else {
            state = .init(available: true, share: serverShares, decided: data["decided"].bool == true)
            return
        }
        // The server still has sharing on but this session is not sharing (relaunch, crash, a stop that never
        // arrived, or a server default — L01-039: a default is not consent). Show it off, ask again, and tell the
        // server to stop so the two sides agree.
        state = .init(available: true, share: false, decided: false)
        // A stop still retrying from an earlier visit already covers this. Otherwise one try, as before, but
        // through `TeamAreaStopRetry` so a yes tapped meanwhile waits for it instead of being undone by it.
        guard !TeamAreaStopRetry.isRunning(service: service, activityID: activityID) else { return }
        await TeamAreaStopRetry.run(service: service, activityID: activityID, waits: [0]) { [self] in await serverStop() }
    }

    /// When the server does not confirm, the player's own choice wins locally: off stays off.
    @discardableResult public func consent(_ share: Bool) async -> Bool {
        guard share else { return await stopSharing(.playerStopped) }
        defer { noteDecided() }
        // Without location permission nothing could be shared: never tell the server sharing is on.
        guard access().isGranted else { return false }
        let epoch = stopEpoch
        // A stop from an earlier visit may still be retrying: end it (and let a request in flight land) first,
        // so it can never arrive after this yes and undo it.
        let stopOwed = await TeamAreaStopRetry.cancel(service: service, activityID: activityID)
        if stopped || stopEpoch != epoch {
            // The run ended, the player left or turned it off while we waited: send no yes. The earlier stop is
            // still owed unless a newer one already runs.
            if stopOwed && !TeamAreaStopRetry.isRunning(service: service, activityID: activityID) { startServerStop() }
            return false
        }
        let reply = await service.teamTrailConsent(activityID: activityID, share: true)
        if stopped || stopEpoch != epoch {
            // A stop came while the yes was in flight. The off wins: never start sharing, and since the server
            // may have stored the yes, send the stop (through the retry, so it does not need the view).
            state.share = false
            teams = []
            let service = service, activityID = activityID
            await TeamAreaStopRetry.run(service: service, activityID: activityID, waits: stopRetryWaits) {
                await Self.serverStop(service: service, activityID: activityID)
            }
            return false
        }
        guard let data = reply.data, data.object != nil else {
            state = .init(available: state.available, share: false, decided: false)
            teams = []
            // The outcome is unknown (the server may have stored the yes), and an earlier stop may still be owed:
            // send the stop in the background. A new yes cancels it and waits for it first.
            startServerStop()
            return false
        }
        let shares = data["share"].bool == true
        // A confirmed yes is a decision; a refused one keeps what the server says (missing: decided).
        state = .init(available: data["available"].bool == true, share: shares,
                      decided: shares ? true : (data["decided"].bool ?? true))
        if state.share {
            // Saying yes again starts a new 30 minutes (`optIn`); the server's `expiresAt` may only shorten it.
            apply(session.optIn(now: now(), access: access(), peerConsented: Self.mutual(data)))
            applyEnding(session.serverExpiry(Self.expiresAt(data), now: now()))
            if !session.isRecording {
                // Permission went away while the request was in flight: turn it off on the server too.
                state.share = false
                let off = await service.teamTrailConsent(activityID: activityID, share: false)
                return off.data?.object != nil
            }
        } else {
            teams = []
        }
        return true
    }

    /// Ends sharing now. Local effects (sampler off, buffer purged, peers hidden) happen before any await;
    /// the server revoke follows and is retried by `tick` until it is confirmed.
    @discardableResult public func stopSharing(_ reason: TeamShareStopReason) async -> Bool {
        defer { noteDecided() }
        stopEpoch &+= 1
        let wasShared = session.isRecording
        apply(session.stop(reason))
        state = .init(available: state.available, share: false, decided: reason == .playerStopped ? true : state.decided)
        teams = []
        if wasShared || session.revokePending { return await revoke() }
        // Never shared this entry: still send the player's own off choice.
        let reply = await service.teamTrailConsent(activityID: activityID, share: false)
        // A yes tapped after this off has landed meanwhile: it is the newer choice, so leave its state alone.
        guard !session.isRecording else { return false }
        guard let data = reply.data, data.object != nil else { state.decided = false; return false }
        state = .init(available: data["available"].bool == true, share: false, decided: data["decided"].bool ?? true)
        return true
    }

    public var needsConsent: Bool { state.available && !state.decided }
    public var canRun: Bool { !stopped && state.available && state.share && session.isRecording }
    /// The host keeps its loop alive while sharing or while a revoke still has to reach the server.
    public var wantsTick: Bool { canRun || session.revokePending }
    /// The visible "sharing my area" indicator.
    public var showsSharingIndicator: Bool { session.showsIndicator }
    public func remaining() -> TimeInterval? { session.remaining(now: now()) }

    /// One sync. Returns false on failure so the caller backs off. `points` are the sampler's fixes (GCJ-02);
    /// only the coarse area of the newest one is ever sent.
    @discardableResult public func tick(points all: [TeamTrailPoint], done: Int) async -> Bool {
        defer { noteDecided() }
        applyEnding(session.tick(now: now(), access: access()))
        if session.revokePending { return await revoke() }
        guard !stopped, canRun else { return true }
        var area: [TeamTrailPoint] = []
        var others: [TeamShareEffect] = []
        for effect in session.sample(all, now: now(), access: access()) {
            if case .upload(let cell) = effect { area = [cell.centre] } else { others.append(effect) }
        }
        applyEnding(others)
        if session.revokePending { return await revoke() }
        guard session.isRecording else { return true }
        let sent = session.lastUploaded
        let reply = await service.teamTrailSync(activityID: activityID, points: session.isUploading ? area : [], done: done)
        guard !stopped, session.isRecording else { return true }
        guard let data = reply.data, data.object != nil else {
            // Not stored: send the same area again next time.
            if !area.isEmpty, session.lastUploaded == sent { session.forgetLastUpload() }
            return false
        }
        let decided = data["decided"].bool
        if data["available"].bool != true || data["share"].bool != true {
            // `decided` false (the server's 30 minutes ran out, or a finished run) brings the row back.
            state = .init(available: data["available"].bool == true, share: false, decided: decided ?? state.decided)
            apply(session.stop(.serverEnded))
            teams = []
            return true
        }
        if decided == false {
            // The server no longer holds a yes: end here as an expiry, ask again with the row, and make the
            // server agree.
            apply(session.stop(.expired))
            state = .init(available: true, share: false, decided: false)
            teams = []
            return await revoke()
        }
        applyEnding(session.serverExpiry(Self.expiresAt(data), now: now()))
        applyEnding(session.peerConsent(Self.mutual(data), now: now()))
        if session.revokePending { return await revoke() }
        teams = session.showsPeers ? Self.shapeTeams(data["teams"].array, colors: &colorByKey) : []
        return true
    }

    /// The player ended the run or left: sharing stops and the server drops their area; polling stops.
    /// Local effects happen at once; the stop then goes to the server through `TeamAreaStopRetry`, which keeps
    /// trying a few times after the page is gone. Returns when the stop is confirmed, given up, or replaced by a
    /// new yes.
    public func finish(_ reason: TeamShareStopReason = .runEnded) async {
        guard !stopped else { return }
        stopped = true
        stopEpoch &+= 1
        let shared = session.isRecording || session.revokePending
        apply(session.stop(reason))
        state.share = false
        teams = []
        guard shared else { return }
        await TeamAreaStopRetry.run(service: service, activityID: activityID, waits: stopRetryWaits) { [self] in
            await revoke()
        }
    }

    /// Starts the server stop in the background without waiting. It is registered before this returns, so a yes
    /// tapped right after still cancels it and waits for it.
    private func startServerStop() {
        let service = service, activityID = activityID
        TeamAreaStopRetry.start(service: service, activityID: activityID, waits: stopRetryWaits) {
            await Self.serverStop(service: service, activityID: activityID)
        }
    }

    private func revoke() async -> Bool {
        guard await serverStop() else { return false }
        session.revokeConfirmed()
        return true
    }

    /// Consent off and my area dropped. True only when the server confirmed both: a failed consent call with a
    /// successful sync would leave sharing on server-side, so it is not a confirmed stop.
    private func serverStop() async -> Bool { await Self.serverStop(service: service, activityID: activityID) }

    /// Only a data object whose `share` is not true confirms the consent-off; an error reply never does.
    private static func serverStop(service: PlayerGapService, activityID: Int) async -> Bool {
        let consent = await service.teamTrailConsent(activityID: activityID, share: false)
        let consentOff = consent.data?.object != nil && consent.data?["share"].bool != true
        let sync = await service.teamTrailSync(activityID: activityID, points: [], done: 0, finished: true)
        let dropped = sync.data?.object != nil
        return consentOff && dropped
    }

    /// `apply`, and when these effects just ended sharing because time ran out, show the row to share again.
    private func applyEnding(_ effects: [TeamShareEffect]) {
        apply(effects)
        if effects.contains(.stopSampling), case .ended(.expired) = session.phase {
            state = .init(available: state.available, share: false, decided: false)
        }
    }

    private func noteDecided() { if state.decided { decidedThisEntry = true } }

    private func apply(_ effects: [TeamShareEffect]) {
        for effect in effects {
            switch effect {
            case .purgeLocal: purgeGeneration &+= 1; colorByKey = [:]
            case .hidePeers: teams = []
            case .startSampling, .stopSampling, .revokeOnServer, .upload: break // host reads `canRun`; revoke runs in the caller
            }
        }
    }

    /// `mutual`: the server says at least one teammate also consented. Missing means no: nothing uploads until
    /// the server says a teammate agreed (backend checklist: the server must send it).
    static func mutual(_ data: PlayWireValue) -> Bool {
        data["mutual"].bool ?? false
    }

    /// `expiresAt`: epoch milliseconds, or null when not sharing. Anything else is treated as missing.
    static func expiresAt(_ data: PlayWireValue) -> Date? {
        guard let ms = data["expiresAt"].double, ms.isFinite, ms > 0 else { return nil }
        return Date(timeIntervalSince1970: ms / 1000)
    }

    static func shapeTeams(_ rows: [PlayWireValue]?, colors: inout [String: Int]) -> [TeamTrailTeam] {
        var teams: [TeamTrailTeam] = []
        for row in rows ?? [] {
            guard let key = row["key"].text ?? row["key"].integer.map(String.init), !key.isEmpty, let raw = row["pts"].array else { continue }
            let points = raw.compactMap { pair -> TeamTrailPoint? in
                guard let p = pair.array, p.count >= 2, let lat = p[0].double ?? p[0].text.flatMap(Double.init),
                      let lng = p[1].double ?? p[1].text.flatMap(Double.init), lat.isFinite, lng.isFinite else { return nil }
                return TeamTrailPoint(latitude: lat, longitude: lng)
            }
            guard !points.isEmpty else { continue }
            if colors[key] == nil { colors[key] = colors.count }
            teams.append(.init(id: key, name: row["name"].text ?? "", avatar: row["avatar"].text ?? "",
                               colorIndex: colors[key]!, done: max(0, row["done"].tolerantInteger ?? 0), points: points))
        }
        return teams
    }
}

/// A team area stop that must reach the server even after the page is gone (leaving the run page or the team).
/// One per service and activity. It sends nothing but the stop (consent off and the finished drop), with short
/// growing waits, and gives up after `waits.count` tries. A new yes cancels it and waits for it to end before
/// sending, so an old retry never undoes a new yes.
@MainActor public enum TeamAreaStopRetry {
    /// Wait before each try: 5 tries within about a minute.
    public static let waits: [TimeInterval] = [0, 3, 7, 15, 30]

    private struct Key: Hashable { let service: ObjectIdentifier; let activityID: Int }
    private struct Entry { let token: UUID; let task: Task<Bool, Never> }
    private static var running: [Key: Entry] = [:]

    /// Starts the retry (replacing an earlier one for the same activity) and waits for it. True when confirmed.
    @discardableResult
    static func run(service: PlayerGapService, activityID: Int, waits: [TimeInterval],
                    attempt: @escaping @MainActor @Sendable () async -> Bool) async -> Bool {
        await start(service: service, activityID: activityID, waits: waits, attempt: attempt).value
    }

    /// Starts the retry (replacing an earlier one for the same activity) without waiting for it. It is registered
    /// before this returns, so `isRunning` and `cancel` see it at once.
    @discardableResult
    static func start(service: PlayerGapService, activityID: Int, waits: [TimeInterval],
                      attempt: @escaping @MainActor @Sendable () async -> Bool) -> Task<Bool, Never> {
        let key = Key(service: ObjectIdentifier(service), activityID: activityID)
        let previous = running[key]?.task
        previous?.cancel()
        let token = UUID()
        let task = Task { @MainActor () -> Bool in
            _ = await previous?.value
            var confirmed = false
            for wait in waits.isEmpty ? [0] : waits {
                if wait > 0 { try? await Task.sleep(nanoseconds: UInt64(wait * 1_000_000_000)) }
                if Task.isCancelled { break }
                if await attempt() { confirmed = true; break }
            }
            if Self.running[key]?.token == token { Self.running[key] = nil }
            return confirmed
        }
        running[key] = Entry(token: token, task: task)
        return task
    }

    /// Cancels a pending stop for this activity and waits until it has ended (a request in flight lands first).
    /// True when a stop was pending and did not get confirmed, so it is still owed.
    @discardableResult
    static func cancel(service: PlayerGapService, activityID: Int) async -> Bool {
        let key = Key(service: ObjectIdentifier(service), activityID: activityID)
        guard let entry = running.removeValue(forKey: key) else { return false }
        entry.task.cancel()
        let confirmed = await entry.task.value
        return !confirmed
    }

    static func isRunning(service: PlayerGapService, activityID: Int) -> Bool {
        running[Key(service: ObjectIdentifier(service), activityID: activityID)] != nil
    }
}

public struct RegistrationJoinInfo: Equatable {
    public let id: Int
    public let raw: PlayWireValue
    init(_ data: PlayWireValue) {
        raw = data.object == nil ? .object(["id": .int(0)]) : data
        id = raw["id"].tolerantInteger ?? 0
    }
    public var hasJoin: Bool { id > 0 }
    public var title: String? { raw["title"].text ?? raw["activityTitle"].text ?? raw["name"].text }
}

public enum ActivityPublishPrecheck: Equatable {
    case allowed, signInRequired, denied(String?), failed(String?)
    static func make(_ reply: PlayerGapReply) -> ActivityPublishPrecheck {
        switch reply {
        case .ok: return .allowed
        case .unauthorized: return .signInRequired
        case .refused(let code, let message): return code == 403 ? .denied(message) : .failed(message)
        case .retryable(let message): return .failed(message)
        case .unknown: return .failed(nil)
        }
    }
}

public struct ClubPostLikeState: Equatable {
    public let isLiked: Bool
    public let likeCount: Int?
    init?(_ raw: PlayWireValue, postID: Int, clubID: Int) {
        guard raw.object != nil, raw["id"].tolerantInteger == postID, raw["clubId"].tolerantInteger == clubID,
              let liked = raw["isLiked"].bool else { return nil }
        if case .null = raw["likeCount"] { likeCount = nil }
        else { guard let count = raw["likeCount"].integer else { return nil }; likeCount = count }
        isLiked = liked
    }
}

public struct CityFavoriteNode: Equatable, Identifiable {
    public let id: Int
    public let name: String
    public let address: String?
    public let cover: String?
    init?(_ raw: PlayWireValue) {
        guard let id = raw["poiId"].tolerantInteger, id > 0 else { return nil }
        self.id = id; name = raw["name"].text ?? ""; address = raw["address"].text
        cover = raw["cover"].text ?? raw["coverImg"].text
    }
}

public struct CityMerchantNode: Equatable {
    public let poiID: Int
    public let name: String
    public let favorited: Bool
    init?(_ raw: PlayWireValue) {
        guard raw.object != nil, let id = raw["poiId"].integer, id > 0 else { return nil }
        poiID = id; name = raw["name"].text ?? ""; favorited = raw["favorited"].bool == true
    }
}

/// `api/city/nodes/merchant/{merchantId}` with the reply told apart: the shop's node, no node, signed out, no answer.
public enum CityMerchantNodeRead: Equatable {
    case node(CityMerchantNode)
    case none
    case signedOut
    case failed

    public init(_ reply: PlayerGapReply) {
        switch reply {
        case .ok(let data, _): self = CityMerchantNode(data).map { .node($0) } ?? .none
        case .refused: self = .none
        case .unauthorized: self = .signedOut
        case .unknown, .retryable: self = .failed
        }
    }
}

public enum MediaAssetCredit {
    static func text(_ raw: PlayWireValue) -> String? {
        guard raw.object != nil else { return nil }
        return MediaAttributionCredit.text(attribution: raw["attribution"].text, aiGenerated: raw["aiGenerated"].bool == true)
    }
}

public enum ObjectCardRenameResult: Equatable {
    case renamed(String)
    /// The server answered and did not save. `message` is the server sentence, or nil when there is none
    /// and on HTTP status other than 200 (`successStatusAbnormal`).
    case failed(message: String?)
    /// The request never completed (`fail`).
    case dropped
}

public enum PlayerCode {
    static func read(_ raw: PlayWireValue) -> URL? {
        guard let qr = raw["qr"].text?.trimmingCharacters(in: .whitespacesAndNewlines),
              qr.hasPrefix("https://") else { return nil }
        return URL(string: qr)
    }
}
