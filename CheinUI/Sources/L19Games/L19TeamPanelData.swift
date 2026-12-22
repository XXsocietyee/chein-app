import CheinDesign
import CheinRoute
import Foundation

// ui-1 lane live-team (design/ui1-1222 BRIEF-4): real data for the 队伍 panel (#660, phones B1 / B2).
//
// The app already reads, for a running play session:
// - the team: `GET api/club/lead/team-progress` (members, arrived, the captain, the captain's last broadcast);
// - the 同行者榜 rank: `GET api/play/leaderboard` (`me.rank`);
// - 联系主办 / 联系商家: `GET api/play/contact`;
// - team broadcast: `POST api/club/lead/broadcast`, the captain's broadcast to the team.
// The app maps those Core readers into the lane types below (`App/CheinDataL19GamesLive.swift`). Each part is read
// alone and fails alone: no ranking never hides the members. A value the server does not send is left out.
//
// Positions (owner decision: own teammates only, ~500 m coarse, 30 min at most, started by the player) have no
// client in the app yet; the server part is an unfinished draft. `l19TeamPositions` stays nil until it exists.

/// One teammate as `team-progress` sends it. `id` is the member id (the account id).
public struct L19TeamMemberRead: Sendable, Equatable {
    public let id: Int
    public let name: String?
    public let arrived: Bool
    public let isLeader: Bool
    public let isMe: Bool

    public init(id: Int, name: String?, arrived: Bool, isLeader: Bool, isMe: Bool) {
        self.id = id
        self.name = name
        self.arrived = arrived
        self.isLeader = isLeader
        self.isMe = isMe
    }
}

/// The player's own team in this session (`team-progress`). Nil from the provider means no team or no read.
public struct L19TeamRead: Sendable, Equatable {
    /// At most eight, in server order.
    public let members: [L19TeamMemberRead]
    /// The whole team when the server sends it (`members` is capped at eight).
    public let total: Int?
    /// The signed-in player is the team's captain and may send the team broadcast (`allows(.broadcast)`).
    public let canBroadcast: Bool
    /// The captain's latest broadcast line, as the server sends it.
    public let broadcast: String?

    public init(members: [L19TeamMemberRead], total: Int?, canBroadcast: Bool, broadcast: String?) {
        self.members = members
        self.total = total
        self.canBroadcast = canBroadcast
        self.broadcast = broadcast
    }

    public var leader: L19TeamMemberRead? { members.first(where: \.isLeader) }
}

/// `api/play/contact`: a dial number only (never shown on screen).
public struct L19TeamContactRead: Sendable, Equatable {
    public let merchant: Bool
    public let name: String
    public let phone: String

    public init(merchant: Bool, name: String, phone: String) {
        self.merchant = merchant
        self.name = name
        self.phone = phone
    }
}

/// Result of one team broadcast.
public enum L19TeamSendOutcome: Sendable, Equatable {
    /// The server took it.
    case sent
    /// The server refused it; the server's words, verbatim (may be empty).
    case refused(String)
    /// The reply was lost or not settled. The same key is used again on a retry. A server sentence, when one came.
    case unknown(String?)
    /// Nothing was sent (not the captain, no write grant, signed out).
    case unavailable
}

@MainActor
public protocol L19TeamPanelData: AnyObject {
    /// Who the reads belong to (account + session epoch); nil when signed out. A change clears the panel's state.
    var l19TeamOwner: String? { get }
    /// The interval the app already polls team progress at; the panel never polls faster.
    var l19TeamPollSeconds: Double { get }
    /// `team-progress`: `.loaded` — my team; `.empty` — no team (or no activity scope, or signed out);
    /// `.failed` — the read failed, the panel keeps what it showed.
    func l19Team(scope: L19PlayScope) async -> CheinLoad<L19TeamRead>
    /// 同行者榜: my rank, when the server ranks me.
    func l19TeamRank(scope: L19PlayScope) async -> Int?
    /// 联系主办 / 联系商家, when a dial number exists.
    func l19TeamContact(scope: L19PlayScope) async -> L19TeamContactRead?
    /// Coarse distance in metres per teammate id. No client exists yet: nil.
    func l19TeamPositions(scope: L19PlayScope) async -> [Int: Int]?
    /// Sends one team broadcast. `key` stays the same on a retry of the same message.
    func l19TeamBroadcast(scope: L19PlayScope, text: String, key: String) async -> L19TeamSendOutcome
}

extension L19TeamPanelData {
    public func l19TeamPositions(scope: L19PlayScope) async -> [Int: Int]? { nil }
}

// MARK: - Mapping

extension L19TeamPanelInfo {
    /// The panel from the live parts. Each part is optional and stands alone.
    static func live(team: L19TeamRead?, rank: Int?, contact: L19TeamContactRead?, positions: [Int: Int]?, left: Int) -> L19TeamPanelInfo {
        var info = L19TeamPanelInfo(team: nil, contact: contact.map(Self.liveContact), broadcastAllowed: false)
        info.live = true
        info.wholeSession = false
        info.opensSheets = false
        guard let team, !team.members.isEmpty else { return info }
        let mates: [L19TeamPanelMate] = team.members.map { member in
            let name: CheinCopy
            if member.isMe {
                name = L19TeamPanelCopy.me
            } else if let raw = member.name?.trimmingCharacters(in: .whitespacesAndNewlines), !raw.isEmpty {
                name = CheinCopy(zh: raw, en: raw)
            } else {
                name = L19TeamPanelCopy.teammate
            }
            // A distance only for a teammate on the way, and only when a position source sends it.
            let meters = member.isMe || member.arrived ? nil : positions?[member.id]
            return L19TeamPanelMate(id: String(member.id), name: name, isMe: member.isMe, arrived: member.arrived, metersAway: meters)
        }
        info.team = L19TeamPanelTeam(
            name: nil,
            stop: nil,
            mates: mates,
            rank: rank,
            teamReach: Self.othersReached(total: team.total, members: team.members.count),
            sessionReach: nil
        )
        info.broadcastAllowed = team.canBroadcast
        info.senderBlocked = team.canBroadcast ? nil : L19TeamPanelCopy.leaderOnly
        info.broadcastLeft = left
        return info
    }

    /// 已发出 · n 人 counts who gets it: the whole team (`total` when sent, else the members) without the sender, never
    /// below 0. The samples keep their own numbers.
    static func othersReached(total: Int?, members: Int) -> Int {
        max(0, max(total ?? 0, members) - 1)
    }

    static func liveContact(_ read: L19TeamContactRead) -> L19TeamPanelContact {
        let name = read.name.trimmingCharacters(in: .whitespacesAndNewlines)
        let fallback = read.merchant ? L19TeamPanelCopy.shopName : L19TeamPanelCopy.hostName
        return L19TeamPanelContact(
            kind: read.merchant ? .shop : .host,
            name: name.isEmpty ? fallback : CheinCopy(zh: name, en: name),
            phone: read.phone
        )
    }
}

/// The live parts as they land (L19TeamPanelOverlay.refresh). It starts from what is shown: a part keeps its shown
/// value until its own read has finished, then the read replaces it (a read that ends with none removes the row).
/// A failed team read keeps the team that was shown.
struct L19TeamPanelParts {
    var kept: L19TeamPanelInfo?
    private(set) var team: L19TeamRead?
    private(set) var teamFailed = false
    private var teamDone = false
    private var rank: Int??
    private var contact: L19TeamContactRead??
    private var positions: [Int: Int]??

    init(kept: L19TeamPanelInfo? = nil) {
        self.kept = kept
    }

    mutating func take(_ load: CheinLoad<L19TeamRead>) {
        teamDone = true
        switch load {
        case .loaded(let read): team = read; teamFailed = false
        case .empty: team = nil; teamFailed = false
        case .failed, .loading: team = nil; teamFailed = true
        }
    }

    mutating func take(rank read: Int?) { rank = .some(read) }
    mutating func take(contact read: L19TeamContactRead?) { contact = .some(read) }
    mutating func take(positions read: [Int: Int]?) { positions = .some(read) }

    func info(left: Int) -> L19TeamPanelInfo {
        let shownRank: Int? = rank ?? kept?.team?.rank
        var info: L19TeamPanelInfo
        if !teamDone || teamFailed, let kept, kept.team != nil {
            // The team read is still out or failed: the team that is shown stays.
            info = kept
            info.team?.rank = shownRank
            info.broadcastLeft = left
        } else if !teamDone, let kept {
            info = kept
        } else {
            info = L19TeamPanelInfo.live(team: team, rank: shownRank, contact: nil, positions: positions ?? nil, left: left)
            if positions == nil, var fresh = info.team {
                // Distances stay until their own read has finished.
                fresh.mates = fresh.mates.map { mate in
                    var mate = mate
                    if !mate.arrived, !mate.isMe {
                        mate.metersAway = kept?.team?.mates.first(where: { $0.id == mate.id })?.metersAway
                    }
                    return mate
                }
                info.team = fresh
            }
        }
        if let contact {
            info.contact = contact.map(L19TeamPanelInfo.liveContact)
        } else {
            info.contact = kept?.contact
        }
        info.live = true
        info.wholeSession = false
        info.opensSheets = false
        return info
    }

    /// A poll: the new team, with the rank, the contact and the on-the-way distances of `current`.
    static func polled(_ team: L19TeamRead?, keeping current: L19TeamPanelInfo, left: Int) -> L19TeamPanelInfo {
        var parts = L19TeamPanelParts(kept: current)
        parts.take(team.map { CheinLoad<L19TeamRead>.loaded($0) } ?? .empty)
        return parts.info(left: left)
    }
}

/// When the panel polls team progress (as `PlayLeadProgressPollingModifier`: only while the scene is active, and
/// only while the server has not said there is no team). A failed read never stops it.
enum L19TeamPolling {
    struct Key: Equatable {
        let scope: L19PlayScope?
        let polls: Bool
    }

    /// After a team read: whether the server said this player has no team. A failed read changes nothing.
    static func noTeam(after load: CheinLoad<L19TeamRead>, was: Bool) -> Bool {
        switch load {
        case .loaded: return false
        case .empty: return true
        case .failed, .loading: return was
        }
    }

    static func key(scope: L19PlayScope?, live: Bool, active: Bool, noTeam: Bool) -> Key {
        Key(scope: scope, polls: live && scope != nil && active && !noTeam)
    }
}

/// B2 from a live read: a new captain line that someone else sent. The first read only takes note of what is there.
struct L19TeamMessageWatch: Equatable {
    private(set) var seeded = false
    private(set) var last: String?

    init() {}

    mutating func next(_ team: L19TeamRead?) -> L19TeamPanelMessage? {
        let line = team?.broadcast?.trimmingCharacters(in: .whitespacesAndNewlines)
        let current = (line?.isEmpty ?? true) ? nil : line
        defer { seeded = true; last = current ?? last }
        guard seeded, let current, current != last, let team else { return nil }
        // My own line (I am the captain) is not a message to me.
        if team.leader?.isMe == true { return nil }
        let from: CheinCopy
        if let raw = team.leader?.name?.trimmingCharacters(in: .whitespacesAndNewlines), !raw.isEmpty {
            from = CheinCopy(zh: raw, en: raw)
        } else {
            from = L19TeamPanelCopy.captain
        }
        return L19TeamPanelMessage(from: from, text: L19TeamBroadcastRules.clip(current))
    }

    mutating func reset() { self = L19TeamMessageWatch() }
}

/// 5 per player and session, one in flight, the same key on a retry. Kept per owner and play; cleared when the owner
/// changes (sign-out, another account).
@MainActor
final class L19TeamBroadcastLedger {
    static let shared = L19TeamBroadcastLedger()

    struct Pending: Equatable {
        let key: String
        let text: String
    }

    private var owner: String?
    private var sent: [L19PlayScope: Int] = [:]
    private var pending: [L19PlayScope: Pending] = [:]
    private(set) var inFlight: Set<L19PlayScope> = []

    /// Clears everything when the owner is not the one the ledger holds.
    func adopt(owner: String?) {
        guard owner != self.owner else { return }
        self.owner = owner
        sent = [:]
        pending = [:]
        inFlight = []
    }

    func left(_ scope: L19PlayScope) -> Int { max(0, L19TeamBroadcastRules.perSession - (sent[scope] ?? 0)) }

    /// The key for this message: the unsettled one when the text is the same, else a new one.
    func key(for text: String, scope: L19PlayScope, make: () -> String = { UUID().uuidString.lowercased() }) -> String {
        if let held = pending[scope], held.text == text { return held.key }
        let key = make()
        pending[scope] = Pending(key: key, text: text)
        return key
    }

    func pendingMessage(_ scope: L19PlayScope) -> Pending? { pending[scope] }

    /// One at a time: false when a send for this play is already out.
    func begin(_ scope: L19PlayScope) -> Bool { inFlight.insert(scope).inserted }

    func finish(_ scope: L19PlayScope, _ outcome: L19TeamSendOutcome) {
        inFlight.remove(scope)
        switch outcome {
        case .sent:
            sent[scope, default: 0] += 1
            pending[scope] = nil
        case .refused, .unavailable:
            pending[scope] = nil
        case .unknown:
            break
        }
    }
}
