import Foundation

// City Orienteering's own channel (owner, 12-22; docs/ui1 BRIEF-5 lane city-channel): who else is in this game, invites,
// and the team of up to four. Every value here comes from the server's answer; nothing is invented. A `personRef` lives
// ten minutes and only for this viewer: it is kept in memory for the open channel and never stored or logged.

/// What the presence call is about: this game, in the app's current city when there is one.
public struct L19CityScope: Equatable, Hashable, Sendable {
    public static let kind = "CITY_GAME"
    /// The game, always `orienteering` (also for the `orient-world` page, which is the same game).
    public let id: String
    /// The app's current city code; left out of the call when there is none.
    public let city: String?

    public init(id: String = "orienteering", city: String?) {
        self.id = id
        let trimmed = city?.trimmingCharacters(in: .whitespacesAndNewlines)
        self.city = (trimmed?.isEmpty ?? true) ? nil : trimmed
    }

    /// The JSON object the server expects, `{kind, id, city?}`.
    public var json: [String: String] {
        var value = ["kind": Self.kind, "id": id]
        if let city { value["city"] = city }
        return value
    }
}

/// The player's team for this game (`/api/play/crew/*`, `/api/play/invites/{id}/accept`).
public struct L19CityTeam: Equatable, Sendable {
    public static let seats = 4

    public let teamID: Int
    public let conversationID: Int
    public let isLeader: Bool
    public let count: Int
    /// Only the leader gets the code. Never written to a log.
    public let code: String?
    public let expiresAt: Date

    public init(teamID: Int, conversationID: Int, isLeader: Bool, count: Int, code: String?, expiresAt: Date) {
        self.teamID = teamID
        self.conversationID = conversationID
        self.isLeader = isLeader
        self.count = count
        self.code = code
        self.expiresAt = expiresAt
    }

    /// Whole minutes left, rounded up, never below zero. Read from `expiresAt` only, never from an assumed length.
    public func minutesLeft(now: Date = Date()) -> Int {
        max(0, Int((expiresAt.timeIntervalSince(now) / 60).rounded(.up)))
    }

    public func ended(now: Date = Date()) -> Bool { expiresAt <= now }
}

public enum L19CityRelation: String, Sendable, CaseIterable {
    case team = "TEAM", friend = "FRIEND", club = "CLUB", unrelated = "NONE"

    /// Friends first, then the same club, then everybody else (team mates are shown in the seats, not the orbit).
    var order: Int {
        switch self {
        case .team: return 0
        case .friend: return 1
        case .club: return 2
        case .unrelated: return 3
        }
    }
}

public enum L19CityInviteState: String, Sendable, CaseIterable {
    case canInvite = "CAN_INVITE", sent = "SENT", inYourTeam = "IN_YOUR_TEAM", unavailable = "UNAVAILABLE"
}

/// Somebody the presence answer returned: in this game now. No place, distance, station or progress.
public struct L19CityPerson: Identifiable, Equatable, Sendable {
    public let personRef: String
    public let nickname: String
    public let avatar: URL?
    public let relation: L19CityRelation
    public let invite: L19CityInviteState

    public var id: String { personRef }

    public init(personRef: String, nickname: String, avatar: URL?, relation: L19CityRelation, invite: L19CityInviteState) {
        self.personRef = personRef
        self.nickname = nickname
        self.avatar = avatar
        self.relation = relation
        self.invite = invite
    }
}

/// An invite somebody sent to this player.
public struct L19CityInvite: Identifiable, Equatable, Sendable {
    public let inviteID: String
    public let fromNickname: String
    public let fromAvatar: URL?
    public let title: String?
    public let expiresAt: Date
    /// The game of the invite's `scope` (`kind` is always `CITY_GAME`: other kinds are left out when decoding). The
    /// channel keeps only invites of its own game; another city of the same game is fine.
    public let gameID: String

    public var id: String { inviteID }

    public init(inviteID: String, fromNickname: String, fromAvatar: URL?, title: String?, expiresAt: Date,
                gameID: String = "orienteering") {
        self.inviteID = inviteID
        self.fromNickname = fromNickname
        self.fromAvatar = fromAvatar
        self.title = title
        self.expiresAt = expiresAt
        self.gameID = gameID
    }
}

/// An invite this player sent. Declined and expired look the same to the sender: 已过期, never "declined".
public struct L19CitySentInvite: Equatable, Sendable {
    public enum State: Equatable, Sendable {
        case waiting, accepted, expired
        /// The answer to a send: this person already has an open invite to this player, and `inviteID` is that invite.
        /// Nothing was sent; the row offers accept instead.
        case received
    }

    public let inviteID: String
    public let state: State
    public let expiresAt: Date

    public init(inviteID: String, state: State, expiresAt: Date) {
        self.inviteID = inviteID
        self.state = state
        self.expiresAt = expiresAt
    }

    /// The server's state word, as the sender may see it. Anything not clearly waiting or accepted is 已过期.
    public static func state(_ raw: String?, expiresAt: Date, now: Date = Date()) -> State {
        switch raw?.uppercased() {
        case "ACCEPTED": return .accepted
        case "RECEIVED": return .received
        case "PENDING", "SENT", "WAITING": return expiresAt > now ? .waiting : .expired
        default: return .expired
        }
    }
}

/// `POST /api/play/presence` answer.
public struct L19CityPresence: Equatable, Sendable {
    /// False: the player was never asked (C1 shows when the channel opens).
    public let asked: Bool
    public let visible: Bool
    /// When to ask again; clamped so a missing or odd value never polls hard.
    public let nextInSeconds: Int
    /// How many are in this game now, when the server says.
    public let count: Int?
    public let people: [L19CityPerson]
    public let invites: [L19CityInvite]

    public init(asked: Bool, visible: Bool, nextInSeconds: Int, count: Int?, people: [L19CityPerson], invites: [L19CityInvite]) {
        self.asked = asked
        self.visible = visible
        self.nextInSeconds = nextInSeconds
        self.count = count
        self.people = people
        self.invites = invites
    }
}

/// One invite this player sent; `personRef` only when the server returns it.
public struct L19CitySentRow: Equatable, Sendable {
    /// The server sends no `personRef` here (`to {nickname, avatar}` only), so a row is never matched to a person by it.
    public let toNickname: String?
    public let toAvatar: URL?
    public let invite: L19CitySentInvite

    public init(toNickname: String?, toAvatar: URL?, invite: L19CitySentInvite) {
        self.toNickname = toNickname
        self.toAvatar = toAvatar
        self.invite = invite
    }
}

/// The answer to `cancel` and `decline`: `{state}`.
public enum L19CityInviteEnd: Equatable, Sendable {
    case cancelled, expired
    /// The other person accepted before the cancel arrived.
    case accepted
    case declined
    case unknown

    public static func from(_ raw: String?) -> L19CityInviteEnd {
        switch raw?.uppercased() {
        case "CANCELLED", "CANCELED": return .cancelled
        case "EXPIRED": return .expired
        case "ACCEPTED": return .accepted
        case "DECLINED": return .declined
        default: return .unknown
        }
    }
}

/// `GET /api/play/invites`.
public struct L19CityInviteLists: Equatable, Sendable {
    public let received: [L19CityInvite]
    public let sent: [L19CitySentRow]

    public init(received: [L19CityInvite], sent: [L19CitySentRow]) {
        self.received = received
        self.sent = sent
    }
}

/// Why a call did not give an answer. `errorCode` from the server where it sends one.
public enum L19CityPlayFailure: Error, Equatable, Sendable {
    /// 401.
    case signedOut
    /// The switch `playTogether` is off, `CREW_OFF`, or the route answers 404 without a known code: hide everything.
    case off
    /// `CREW_GONE`, `INVITE_GONE`.
    case gone
    /// `CREW_FULL`, `TEAM_FULL`.
    case full
    /// `ALREADY_IN_CREW`, `ALREADY_IN_TEAM`.
    case alreadyInTeam
    /// `CREW_CHANGED` or another 409: read again.
    case changed
    /// `CREW_BAD_REQUEST` or 400.
    case badRequest
    /// `INVITE_LIMIT` (429).
    case limit
    /// `PERSON_UNAVAILABLE`.
    case personUnavailable
    /// No answer in time: read the state first, then retry with the same request id.
    case timeout
    /// No network.
    case offline
    /// Anything else (5xx, an answer that does not decode).
    case failed

    /// Maps an HTTP status and the answer's `errorCode` (nil when it has none).
    public static func from(status: Int, errorCode: String?) -> L19CityPlayFailure {
        switch errorCode?.uppercased() {
        case "CREW_OFF", "PLAY_TOGETHER_OFF": return .off
        case "CREW_GONE", "INVITE_GONE": return .gone
        case "CREW_FULL", "TEAM_FULL": return .full
        case "ALREADY_IN_CREW", "ALREADY_IN_TEAM": return .alreadyInTeam
        case "CREW_CHANGED": return .changed
        case "CREW_BAD_REQUEST", "INVITE_BAD_REQUEST": return .badRequest
        case "INVITE_LIMIT": return .limit
        case "PERSON_UNAVAILABLE": return .personUnavailable
        default: break
        }
        switch status {
        case 401: return .signedOut
        case 404: return .off
        case 409: return .changed
        case 400: return .badRequest
        case 429: return .limit
        default: return .failed
        }
    }
}

public typealias L19CityResult<Value> = Result<Value, L19CityPlayFailure>

/// The switch `playTogether` as one read saw it. `unknown`: the read itself failed (no network, no answer), which is not
/// the same as off: the channel reads it again when the game opens and once more 30 s later.
public enum L19CitySwitch: Equatable, Sendable {
    case on, off, unknown
}

/// The server routes of the channel, one async function per route. The app registers the live version
/// (`App/CheinDataL19CityPlayLive.swift`) with `CheinData.register((any L19CityPlayData).self, …)`; DEBUG builds without it
/// use `L19CityPlaySample`. Only `L19CityPlay` calls these.
@MainActor
public protocol L19CityPlayData: AnyObject {
    /// `GET /api/config/features` → `playTogether`. Off, missing or failed is false.
    func l19PlayTogetherOn() async -> Bool
    /// The same read, telling a real off from a read that failed. Clients that cannot tell keep the default (on / off).
    func l19PlayTogether() async -> L19CitySwitch
    /// The app's current city code, nil when there is none.
    func l19CityCode() -> String?

    /// `POST /api/play/crew/create {requestId}`.
    func l19CrewCreate(requestID: UUID) async -> L19CityResult<L19CityTeam>
    /// `POST /api/play/crew/join {code}`; `code` is already normalised.
    func l19CrewJoin(code: String) async -> L19CityResult<L19CityTeam>
    /// `GET /api/play/crew/status?teamId=` (0 = the player's current team). nil = no team (`CREW_GONE`).
    func l19CrewStatus(teamID: Int) async -> L19CityResult<L19CityTeam?>
    /// `POST /api/play/crew/leave {teamId}` → `{left}`.
    func l19CrewLeave(teamID: Int) async -> L19CityResult<Bool>

    /// `POST /api/play/presence {scope, visible?}`. `visible` only in the call right after the player answered or changed it.
    func l19Presence(scope: L19CityScope, visible: Bool?) async -> L19CityResult<L19CityPresence>
    /// `POST /api/play/presence/leave {scope}`.
    func l19PresenceLeave(scope: L19CityScope) async

    /// `POST /api/play/invites {requestId, scope, personRef}`.
    func l19InviteSend(requestID: UUID, scope: L19CityScope, personRef: String) async -> L19CityResult<L19CitySentInvite>
    /// `GET /api/play/invites`.
    func l19Invites() async -> L19CityResult<L19CityInviteLists>
    /// `POST /api/play/invites/{id}/accept` (answers like a team).
    func l19InviteAccept(inviteID: String) async -> L19CityResult<L19CityTeam>
    /// `POST /api/play/invites/{id}/decline` → `{state}`. Nothing is shown from it.
    func l19InviteDecline(inviteID: String) async -> L19CityResult<L19CityInviteEnd>
    /// `POST /api/play/invites/{id}/cancel` → `{state}`: `CANCELLED` / `EXPIRED`, or `ACCEPTED` when the other was faster.
    func l19InviteCancel(inviteID: String) async -> L19CityResult<L19CityInviteEnd>

    /// `POST /api/play/people/{personRef}/block {scope}`. A `personRef` is not a member id, so the app's own block route
    /// is not used. `scope` is the one the list was read with.
    func l19PersonBlock(personRef: String, scope: L19CityScope) async -> L19CityResult<Bool>
    /// `POST /api/play/people/{personRef}/report {scope, reason, note?}`; `reason` is a `CheinReportReason` code.
    func l19PersonReport(personRef: String, scope: L19CityScope, reason: String, note: String?) async -> L19CityResult<Bool>
}

public extension L19CityPlayData {
    func l19PlayTogether() async -> L19CitySwitch {
        await l19PlayTogetherOn() ? .on : .off
    }
}

// MARK: - Request bodies

/// Bodies the live client sends where the contract asks for more than one value. Tested in L19GamesTests.
public enum L19CityPlayRequest {
    /// `POST /api/play/people/{personRef}/block`: `{scope}`. Without it the server answers `400 INVITE_BAD_REQUEST`.
    public static func block(scope: L19CityScope) -> [String: Any] {
        ["scope": scope.json]
    }

    /// `POST /api/play/people/{personRef}/report`: `{scope, reason, note?}`. An empty note is left out; at most 200
    /// characters.
    public static func report(scope: L19CityScope, reason: String, note: String?) -> [String: Any] {
        var body: [String: Any] = ["scope": scope.json, "reason": reason]
        if let note = note?.trimmingCharacters(in: .whitespacesAndNewlines), !note.isEmpty { body["note"] = String(note.prefix(200)) }
        return body
    }
}

// MARK: - Reading the answers

/// Decodes every answer of the contract. Missing required values make the answer unusable (nil); unknown enum words fall
/// back to the safe value (`NONE`, `UNAVAILABLE`); unknown fields are ignored. Shared by the live client and the tests.
public enum L19CityPlayDecode {
    /// The code: 10 characters from `[2-9A-HJ-NP-Z]`. Paste works: spaces, dashes and lower case are fixed; anything else
    /// (I, O, 0, 1, other letters) makes it no code.
    public static let codeAlphabet = Set("23456789ABCDEFGHJKLMNPQRSTUVWXYZ")
    public static let codeLength = 10

    public static func normalizedCode(_ input: String) -> String? {
        let kept = input.uppercased().filter { !$0.isWhitespace && $0 != "-" && $0 != "_" && $0 != "·" }
        guard kept.count == codeLength, kept.allSatisfy({ codeAlphabet.contains($0) }) else { return nil }
        return String(kept)
    }

    /// The JSON object of an answer. Unwraps the app's `{code, data}` envelope when the server sends one.
    public static func object(_ data: Data) -> [String: Any]? {
        guard let root = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] else { return nil }
        if let inner = root["data"] as? [String: Any], root["code"] != nil { return inner }
        return root
    }

    /// `errorCode` of a failed answer, at the top or inside `data`.
    public static func errorCode(_ data: Data) -> String? {
        guard let root = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] else { return nil }
        if let code = root["errorCode"] as? String { return code }
        return (root["data"] as? [String: Any])?["errorCode"] as? String
    }

    static func int(_ value: Any?) -> Int? {
        if let number = value as? NSNumber, CFGetTypeID(number) != CFBooleanGetTypeID() {
            let double = number.doubleValue
            guard double.isFinite, double == double.rounded(), abs(double) < 9e15 else { return nil }
            return Int(double)
        }
        if let text = value as? String { return Int(text) }
        return nil
    }

    static func bool(_ value: Any?) -> Bool? {
        if let number = value as? NSNumber, CFGetTypeID(number) == CFBooleanGetTypeID() { return number.boolValue }
        return nil
    }

    static func text(_ value: Any?) -> String? {
        guard let text = value as? String else { return nil }
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }

    /// Milliseconds since 1970.
    static func date(_ value: Any?) -> Date? {
        guard let ms = int(value), ms > 0 else { return nil }
        return Date(timeIntervalSince1970: TimeInterval(ms) / 1000)
    }

    static func url(_ value: Any?) -> URL? {
        guard let text = text(value), let url = URL(string: text), url.scheme == "https" else { return nil }
        return url
    }

    static func id(_ value: Any?) -> String? {
        if let number = int(value), number > 0 { return String(number) }
        return text(value)
    }

    /// `{teamId, conversationId, leader, count, code, expiresAt}`. The rules of the older engine (StudioCrewState.valid):
    /// positive ids, 1 to 4 people, not ended, the leader has a well-formed code and nobody else has one.
    public static func team(_ object: [String: Any]?, now: Date = Date()) -> L19CityTeam? {
        guard let object, let teamID = int(object["teamId"]), teamID > 0,
              let conversationID = int(object["conversationId"]), conversationID > 0,
              let leader = bool(object["leader"]), let count = int(object["count"]), (1...L19CityTeam.seats).contains(count),
              let expiresAt = date(object["expiresAt"]), expiresAt > now else { return nil }
        let raw = text(object["code"])
        let code: String?
        if leader {
            guard let raw, let normal = normalizedCode(raw), normal == raw else { return nil }
            code = normal
        } else {
            guard raw == nil else { return nil }
            code = nil
        }
        return L19CityTeam(teamID: teamID, conversationID: conversationID, isLeader: leader, count: count, code: code,
                           expiresAt: expiresAt)
    }

    public static func team(_ data: Data, now: Date = Date()) -> L19CityTeam? { team(object(data), now: now) }

    /// `{left:true}`.
    public static func left(_ data: Data) -> Bool? { bool(object(data)?["left"]) }

    static func person(_ object: Any?) -> L19CityPerson? {
        guard let object = object as? [String: Any], let ref = text(object["personRef"]), ref.count <= 256,
              let nickname = text(object["nickname"]) else { return nil }
        return L19CityPerson(
            personRef: ref, nickname: String(nickname.prefix(40)), avatar: url(object["avatar"]),
            relation: L19CityRelation(rawValue: text(object["relation"])?.uppercased() ?? "") ?? .unrelated,
            invite: L19CityInviteState(rawValue: text(object["invite"])?.uppercased() ?? "") ?? .unavailable
        )
    }

    /// An invite of any game reads only with a readable `scope` of kind `CITY_GAME`: an `EVENT` invite would join an
    /// event team, whose answer is not a team of this channel. The game id is kept for the channel to match.
    static func invite(_ object: Any?, now: Date) -> L19CityInvite? {
        guard let object = object as? [String: Any], let id = id(object["inviteId"]),
              let from = object["from"] as? [String: Any], let nickname = text(from["nickname"]),
              let scope = object["scope"] as? [String: Any], text(scope["kind"])?.uppercased() == L19CityScope.kind,
              let game = text(scope["id"]),
              let expiresAt = date(object["expiresAt"]), expiresAt > now else { return nil }
        return L19CityInvite(inviteID: id, fromNickname: String(nickname.prefix(40)), fromAvatar: url(from["avatar"]),
                             title: text(object["title"]), expiresAt: expiresAt, gameID: game)
    }

    /// `{state}` of cancel and decline.
    public static func inviteEnd(_ data: Data) -> L19CityInviteEnd {
        L19CityInviteEnd.from(text(object(data)?["state"]))
    }

    /// `{asked, visible, nextInSeconds, count, people, invites}`. `asked` and `visible` are required; a person or invite
    /// that does not read is left out, never half shown. At most 20 people, the same person once.
    public static func presence(_ data: Data, now: Date = Date()) -> L19CityPresence? {
        guard let object = object(data), let asked = bool(object["asked"]), let visible = bool(object["visible"]) else { return nil }
        var seen = Set<String>()
        let people = ((object["people"] as? [Any]) ?? []).compactMap(person).filter { seen.insert($0.personRef).inserted }
        let invites = ((object["invites"] as? [Any]) ?? []).compactMap { invite($0, now: now) }
        let next = int(object["nextInSeconds"]).map { min(max($0, L19CityPlayRules.minimumPoll), L19CityPlayRules.maximumPoll) }
            ?? L19CityPlayRules.fallbackPoll
        let count = int(object["count"]).flatMap { $0 >= 0 ? $0 : nil }
        return L19CityPresence(asked: asked, visible: visible, nextInSeconds: next, count: count,
                               people: Array(people.prefix(L19CityPlayRules.maximumPeople)), invites: invites)
    }

    /// `{inviteId, state, expiresAt}`.
    public static func sentInvite(_ object: [String: Any]?, now: Date = Date()) -> L19CitySentInvite? {
        guard let object, let id = id(object["inviteId"]), let expiresAt = date(object["expiresAt"]) else { return nil }
        return L19CitySentInvite(inviteID: id, state: L19CitySentInvite.state(text(object["state"]), expiresAt: expiresAt, now: now),
                                 expiresAt: expiresAt)
    }

    public static func sentInvite(_ data: Data, now: Date = Date()) -> L19CitySentInvite? { sentInvite(object(data), now: now) }

    /// `{received, sent}`.
    public static func inviteLists(_ data: Data, now: Date = Date()) -> L19CityInviteLists? {
        guard let object = object(data) else { return nil }
        let received = ((object["received"] as? [Any]) ?? []).compactMap { invite($0, now: now) }
        let sent = ((object["sent"] as? [Any]) ?? []).compactMap { item -> L19CitySentRow? in
            guard let row = item as? [String: Any], let invite = sentInvite(row, now: now) else { return nil }
            let to = row["to"] as? [String: Any]
            return L19CitySentRow(toNickname: text(to?["nickname"]).map { String($0.prefix(40)) }, toAvatar: url(to?["avatar"]), invite: invite)
        }
        return L19CityInviteLists(received: received, sent: sent)
    }
}

// MARK: - Sample data (DEBUG only)

#if DEBUG
/// On-device sample for previews, CheinHost and the DEBUG fixture world. Never talks to a server. `scene` picks which
/// phone of the design it plays: C2 people, C3 nobody, C4 an invite, C5 a team, or one of the failure states.
@MainActor
public final class L19CityPlaySample: L19CityPlayData {
    public enum Scene: String, CaseIterable, Sendable {
        case people, nobody, invite, team, ask, failed, signedOut, offline, off
    }

    public var scene: Scene
    private var asked: Bool
    private var visible = true
    private var team: L19CityTeam?
    private var sent: [String: L19CitySentInvite] = [:]

    public init(scene: Scene = .people) {
        self.scene = scene
        asked = scene != .ask
        if scene == .team {
            team = L19CityTeam(teamID: 7, conversationID: 70, isLeader: true, count: 3, code: "7K2M9QX4HB",
                               expiresAt: Date().addingTimeInterval(102 * 60))
        }
    }

    private var failure: L19CityPlayFailure? {
        switch scene {
        case .failed: return .failed
        case .signedOut: return .signedOut
        case .offline: return .offline
        case .off: return .off
        default: return nil
        }
    }

    public func l19PlayTogetherOn() async -> Bool { scene != .off }
    public func l19CityCode() -> String? { "310100" }

    public func l19CrewCreate(requestID: UUID) async -> L19CityResult<L19CityTeam> {
        if let failure { return .failure(failure) }
        let made = L19CityTeam(teamID: 7, conversationID: 70, isLeader: true, count: 1, code: "7K2M9QX4HB",
                               expiresAt: Date().addingTimeInterval(120 * 60))
        team = made
        return .success(made)
    }

    public func l19CrewJoin(code: String) async -> L19CityResult<L19CityTeam> {
        if let failure { return .failure(failure) }
        let joined = L19CityTeam(teamID: 8, conversationID: 80, isLeader: false, count: 2, code: nil,
                                 expiresAt: Date().addingTimeInterval(90 * 60))
        team = joined
        return .success(joined)
    }

    public func l19CrewStatus(teamID: Int) async -> L19CityResult<L19CityTeam?> {
        if let failure { return .failure(failure) }
        return .success(team)
    }

    public func l19CrewLeave(teamID: Int) async -> L19CityResult<Bool> {
        if let failure { return .failure(failure) }
        team = nil
        return .success(true)
    }

    public func l19Presence(scope: L19CityScope, visible: Bool?) async -> L19CityResult<L19CityPresence> {
        if let failure { return .failure(failure) }
        if let visible {
            asked = true
            self.visible = visible
        }
        let soon = Date().addingTimeInterval(10 * 60)
        let people: [L19CityPerson]
        switch scene {
        case .nobody: people = []
        case .team:
            people = [Self.person("k", "Kiki", .club), Self.person("n", "南风", .unrelated)]
        default:
            people = [Self.person("s", "阿树", .friend), Self.person("m", "木木", .friend),
                      Self.person("k", "Kiki", .club), Self.person("n", "南风", .unrelated),
                      L19CityPerson(personRef: "sample-q", nickname: "青禾", avatar: nil, relation: .unrelated, invite: .unavailable)]
        }
        let invites = scene == .invite
            ? [L19CityInvite(inviteID: "41", fromNickname: "木木", fromAvatar: nil, title: nil, expiresAt: soon)] : []
        return .success(L19CityPresence(asked: asked, visible: self.visible, nextInSeconds: 30, count: people.count + 1,
                                        people: people, invites: invites))
    }

    public func l19PresenceLeave(scope: L19CityScope) async {}

    public func l19InviteSend(requestID: UUID, scope: L19CityScope, personRef: String) async -> L19CityResult<L19CitySentInvite> {
        if let failure { return .failure(failure) }
        let invite = L19CitySentInvite(inviteID: "s-\(personRef)", state: .waiting, expiresAt: Date().addingTimeInterval(10 * 60))
        sent[personRef] = invite
        return .success(invite)
    }

    public func l19Invites() async -> L19CityResult<L19CityInviteLists> {
        if let failure { return .failure(failure) }
        return .success(L19CityInviteLists(received: [], sent: sent.values.map { L19CitySentRow(toNickname: nil, toAvatar: nil, invite: $0) }))
    }

    public func l19InviteAccept(inviteID: String) async -> L19CityResult<L19CityTeam> {
        if let failure { return .failure(failure) }
        let joined = L19CityTeam(teamID: 9, conversationID: 90, isLeader: false, count: 2, code: nil,
                                 expiresAt: Date().addingTimeInterval(100 * 60))
        team = joined
        return .success(joined)
    }

    public func l19InviteDecline(inviteID: String) async -> L19CityResult<L19CityInviteEnd> {
        failure.map { .failure($0) } ?? .success(.declined)
    }

    public func l19InviteCancel(inviteID: String) async -> L19CityResult<L19CityInviteEnd> {
        if let failure { return .failure(failure) }
        sent = sent.filter { $0.value.inviteID != inviteID }
        return .success(.cancelled)
    }

    public func l19PersonBlock(personRef: String, scope: L19CityScope) async -> L19CityResult<Bool> {
        failure.map { .failure($0) } ?? .success(true)
    }

    public func l19PersonReport(personRef: String, scope: L19CityScope, reason: String, note: String?) async -> L19CityResult<Bool> {
        failure.map { .failure($0) } ?? .success(true)
    }

    private static func person(_ ref: String, _ name: String, _ relation: L19CityRelation) -> L19CityPerson {
        L19CityPerson(personRef: "sample-\(ref)", nickname: name, avatar: nil, relation: relation, invite: .canInvite)
    }
}
#endif
