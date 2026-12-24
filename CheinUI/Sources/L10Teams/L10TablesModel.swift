import CheinDesign
import CheinRoute
import Combine
import Foundation

// MARK: - pickup-teams · round tables (spec handoff/ui2-1222/r5-phones.html #tm) — the rules, free of SwiftUI
//
// Every team is a round table seen from above. The number of seats is the size (2…4). Joining a public team is a
// request: my seat stays black and white until the server says the leader agreed. Only what is certain has colour.

/// One team as a table. Live: title, leader name, people, size and distance only (/api/team/nearby) —
/// no faces, no tags, no verified mark.
struct L10TablesTeam: Identifiable, Equatable {
    let id: Int
    var title: String
    var leader: String
    var taken: Int
    var size: Int
    var distance: String?
    /// The server says I already asked to join (/api/team/my-applications or `applied` on the nearby row).
    var applied = false
    /// The server lets me ask now. A full table never can.
    var canApply = true
    /// Why I can't ask: I hold no ticket for the session (else I already have a relationship with the team).
    var needsTicket = false
    /// False: the server sent no count or no size. The leader's seat is drawn, and no 剩余 N 位 is said.
    var countKnown = true

    init(id: Int, title: String, leader: String, taken: Int, size: Int, distance: String? = nil,
         applied: Bool = false, canApply: Bool = true, needsTicket: Bool = false, countKnown: Bool = true) {
        self.id = id
        self.title = title
        self.leader = leader
        self.size = L10TablesLayout.clamp(size)
        self.taken = min(max(taken, 0), self.size)
        self.distance = distance
        self.applied = applied
        self.canApply = canApply
        self.needsTicket = needsTicket
        self.countKnown = countKnown
    }

    var full: Bool { taken >= size }

    /// The line over a greyed 加入: why it can't be asked (nil when it can, or the table is full).
    var refusal: CheinCopy? {
        guard !full, !canApply else { return nil }
        return needsTicket
            ? CheinCopy(zh: "持本场票才能加入", en: "A ticket for this session is needed to join")
            : CheinCopy(zh: "无法申请这支队伍", en: "You can't apply to this team")
    }
    var missing: Int { max(0, size - taken) }
    /// A full table cannot be opened or asked.
    var askable: Bool { !full && canApply }
}

/// Where I am with one table. Only `.joined` has colour.
enum L10TablesMine: Equatable {
    case none
    /// The request is with the leader: my face sits down black and white with a dashed ring.
    case asking
    /// The server said yes.
    case joined
    /// The leader said no.
    case refused

    /// Whether my own seat is drawn at the table.
    var seated: Bool { self == .asking || self == .joined }
}

/// A unit vector from the middle of the table to a seat (x to the right, y down).
struct L10TablesPoint: Equatable {
    let x: Double
    let y: Double
}

enum L10TablesLayout {
    static let sizes: ClosedRange<Int> = 2...L10TeamLimits.maxMembers

    static func clamp(_ size: Int) -> Int { min(max(size, sizes.lowerBound), sizes.upperBound) }

    /// The one seat function. 4: the four corners · 3: a triangle with one seat on top · 2: opposite, top and bottom.
    static func seats(size: Int) -> [L10TablesPoint] {
        let count = clamp(size)
        let start: Double = count == 4 ? -135 : -90
        let step = 360 / Double(count)
        return (0..<count).map { index in
            let radians = (start + Double(index) * step) * .pi / 180
            return L10TablesPoint(x: (cos(radians) * 1000).rounded() / 1000, y: (sin(radians) * 1000).rounded() / 1000)
        }
    }
}

/// A face around the table, as the server allows it to be known.
struct L10TablesMember: Equatable {
    let name: String
    /// Prototype picture path, or (live, once I am in) the member's picture address from /api/team/info.
    var picture: String?
    /// This member is me (/api/team/info lists me among the members; I am not one more).
    var isMe = false
}

enum L10TablesSeat: Equatable {
    /// White, with the first letter of the leader's name.
    case leader(initial: String)
    /// Grey: somebody sits here; who it is is known only once I am in.
    case taken
    /// A face, shown only to people at this table.
    case member(name: String, picture: String?)
    /// My own seat. `waiting` = black and white with a dashed ring.
    case me(waiting: Bool)
    /// The next free seat, with a plus.
    case next
    /// An empty ring.
    case free
}

extension L10TablesTeam {
    /// What every seat shows. Faces of the others appear only when `mine == .joined`; never before the yes.
    /// Joined with the member list from /api/team/info: the list already contains me, so nobody is counted twice.
    func seats(mine: L10TablesMine, members: [L10TablesMember] = []) -> [L10TablesSeat] {
        if mine == .joined, !members.isEmpty {
            return (0..<size).map { index in
                guard index < members.count else { return .free }
                let member = members[index]
                return member.isMe ? .me(waiting: false) : .member(name: member.name, picture: member.picture)
            }
        }
        return (0..<size).map { index in
            if mine.seated && index == taken { return .me(waiting: mine == .asking) }
            if index < taken {
                if mine == .joined, index < members.count { return .member(name: members[index].name, picture: members[index].picture) }
                return index == 0 ? .leader(initial: String(leader.prefix(1))) : .taken
            }
            return !mine.seated && index == taken ? .next : .free
        }
    }

    /// Free seats as the page says them. Joined with /info: size minus the members (me among them).
    /// Joined before /info answered: my seat is drawn after the taken ones, so one fewer.
    func spotsLeft(mine: L10TablesMine, members: [L10TablesMember] = []) -> Int {
        guard mine.seated else { return missing }
        if mine == .joined, !members.isEmpty { return max(0, size - members.count) }
        return max(0, size - taken - 1)
    }
}

// MARK: - words (zh-Hans from the spec, en alongside)

enum L10TablesWords {
    /// 剩余 N 位 / 已满.
    static func missing(_ count: Int) -> CheinCopy {
        count < 1 ? full : CheinCopy(zh: "剩余 \(count) 位", en: count == 1 ? "1 spot left" : "\(count) spots left")
    }

    static func leads(_ leader: String) -> CheinCopy { CheinCopy(zh: "队长 \(leader)", en: "Captain \(leader)") }
    static let pending = CheinCopy(zh: "待确认", en: "Pending")
    static let joined = CheinCopy(zh: "已加入", en: "Joined")
    static let refused = CheinCopy(zh: "未通过", en: "Not approved")
    static let full = CheinCopy(zh: "已满", en: "Full")
    static let failed = CheinCopy(zh: "未成功，请重试", en: "Failed. Try again")
    static let unconfirmed = CheinCopy(zh: "未确认", en: "Not confirmed")
    static let refresh = CheinCopy(zh: "刷新", en: "Refresh")
    static let myTeam = CheinCopy(zh: "我的队伍", en: "My team")
    static let create = CheinCopy(zh: "创建队伍", en: "Create team")
    static let withdraw = CheinCopy(zh: "撤回申请", en: "Withdraw")
    static let invite = CheinCopy(zh: "邀请好友", en: "Invite")
    static let back = CheinCopy(zh: "返回", en: "Back")
    static let ended = CheinCopy(zh: "已结束", en: "Ended")
    static let noSpots = CheinCopy(zh: "暂无空位", en: "No spots")
    static let noTeams = CheinCopy(zh: "暂无队伍", en: "No teams")
    static let ticketValid = CheinCopy(zh: "票仍有效", en: "Your ticket stays valid")
    static let leave = CheinCopy(zh: "退出队伍", en: "Leave team")
    static let disband = CheinCopy(zh: "解散队伍", en: "Disband team")
    static let chat = CheinCopy(zh: "群聊", en: "Group chat")
    static let chatOpening = CheinCopy(zh: "正在打开群聊", en: "Opening group chat")
    static let chatFailed = CheinCopy(zh: "群聊暂时无法打开", en: "Can't open the group chat")
    static let offline = CheinCopy(zh: "网络未连接", en: "No connection")
    static let signIn = CheinCopy(zh: "请先登录", en: "Sign in first")
    static func applicant(_ name: String) -> CheinCopy { CheinCopy(zh: "申请人 \(name)", en: "Applicant \(name)") }

    /// What VoiceOver reads for a table (the picture itself is hidden). VoiceOver labels stay complete.
    static func sentence(_ team: L10TablesTeam, mine: L10TablesMine) -> CheinCopy {
        var zh = "\(team.title)，队长 \(team.leader)，\(team.taken) 人，一共 \(team.size) 个位子"
        var en = "\(team.title), captain \(team.leader), \(team.taken) of \(team.size) seats taken"
        if team.full {
            zh += "，已满"
            en += ", full"
        } else if let distance = team.distance {
            zh += "，离你 \(distance)"
            en += ", \(distance) away"
        }
        switch mine {
        case .asking:
            zh += "，待确认"
            en += ", pending"
        case .joined:
            zh += "，已加入"
            en += ", joined"
        case .refused, .none:
            break
        }
        return CheinCopy(zh: zh, en: en)
    }
}

// MARK: - server answers → what the page shows

enum L10TablesAnswer: Equatable {
    /// The request is with the leader.
    case asking
    /// Back to no request (withdrawn).
    case cleared
    case failed(CheinCopy)
    /// The request was sent and its outcome is not known: /api/team/my decides, never a second tap.
    case unconfirmed
    case signedOut

    /// /api/team/apply. `.done` only means the request arrived; nothing has colour yet.
    static func afterApply(_ result: L10TeamWriteResult) -> L10TablesAnswer {
        switch result {
        case .done: return .asking
        case .signedOut: return .signedOut
        case .unknown: return .unconfirmed
        case .rejected, .notSent: return .failed(L10LiveCopy.writeFailure(result))
        }
    }

    /// /api/team/withdraw. Whatever it says, /api/team/my is read afterwards: the leader may have said yes meanwhile.
    static func afterWithdraw(_ result: L10TeamWriteResult) -> L10TablesAnswer {
        switch result {
        case .done: return .cleared
        case .signedOut: return .signedOut
        case .unknown: return .unconfirmed
        case .rejected, .notSent: return .failed(L10LiveCopy.writeFailure(result))
        }
    }

    /// Where I am with `teamID`. Order: /api/team/my, then the answer to my own last write (`local`), then the nearby
    /// row's `applied` (which can be older than my withdrawal).
    static func mine(teamID: Int, rows: [L10TeamRowData], local: L10TablesMine? = nil, applied: Bool) -> L10TablesMine {
        guard let row = rows.first(where: { $0.id == teamID }) else { return local ?? (applied ? .asking : .none) }
        switch row.group {
        case .lead, .ok: return .joined
        case .wait: return .asking
        case .bad: return .refused
        }
    }

    /// After a refused apply: the nearby list now shows the table full (someone took the last seat).
    /// A team missing from the list is not known to be full.
    static func nowFull(teamID: Int, rows: [L10NearbyTeamData]) -> Bool {
        guard let row = rows.first(where: { $0.id == teamID }), let joined = row.joinedCount else { return false }
        return joined >= (row.maxMembers ?? L10TeamLimits.maxMembers)
    }

    /// The one team I lead, if the server says so.
    static func leading(_ rows: [L10TeamRowData]) -> L10TeamRowData? {
        rows.first { $0.group == .lead }
    }
}

/// One request at a time, never to a full table, and never while I wait for or sit at another table.
struct L10TablesGate: Equatable {
    private(set) var sending: Int?

    mutating func begin(_ team: L10TablesTeam, mine: [Int: L10TablesMine]) -> Bool {
        guard sending == nil, team.askable else { return false }
        let elsewhere = mine.contains { $0.key != team.id && $0.value.seated }
        guard !elsewhere, !(mine[team.id] ?? .none).seated else { return false }
        sending = team.id
        return true
    }

    /// Leaving the table I sit at goes through the same gate: one call at a time, never twice.
    mutating func beginLeave(_ teamID: Int, mine: [Int: L10TablesMine]) -> Bool {
        guard sending == nil, mine[teamID] == .joined else { return false }
        sending = teamID
        return true
    }

    /// Withdrawing goes through the same gate: one call at a time.
    mutating func beginWithdraw(_ teamID: Int, mine: [Int: L10TablesMine]) -> Bool {
        guard sending == nil, mine[teamID] == .asking else { return false }
        sending = teamID
        return true
    }

    mutating func end() { sending = nil }

    /// Opens the gate only for the request that closed it (a reset may have started a new one meanwhile).
    mutating func end(_ teamID: Int) {
        if sending == teamID { sending = nil }
    }
}

/// Answers that started before the last write are dropped: a slow read never puts an old state back.
struct L10TablesFreshness: Equatable {
    private(set) var writes = 0

    mutating func wrote() { writes += 1 }

    /// The stamp a read takes when it starts.
    var stamp: Int { writes }

    func isCurrent(_ stamp: Int) -> Bool { stamp == writes }
}

/// The team name typed on the table: counted in characters (an emoji is one), never cut while it is typed.
enum L10TablesName {
    static let limit = 12

    /// The name as it is sent: line breaks dropped, spaces trimmed.
    static func clean(_ raw: String) -> String {
        raw.replacingOccurrences(of: "\n", with: "").trimmingCharacters(in: .whitespacesAndNewlines)
    }

    static func count(_ raw: String) -> Int { clean(raw).count }

    /// 发起 is on only for 1…12 characters.
    static func fits(_ raw: String) -> Bool { (1...limit).contains(count(raw)) }
}

enum L10TablesCode {
    /// Capitals and digits only; spaces and dashes are dropped; at most six.
    static func clean(_ raw: String) -> String {
        String(raw.uppercased().filter { $0.isASCII && ($0.isLetter || $0.isNumber) }.prefix(6))
    }

    /// What the six-cell field keeps of typed or pasted text: when the text holds exactly one six-character run of
    /// letters and digits (a code inside a message), that one; otherwise capitals and digits only, at most six.
    static func typed(_ raw: String) -> String {
        let runs: [Substring] = raw.split(whereSeparator: { (c: Character) -> Bool in !(c.isASCII && (c.isLetter || c.isNumber)) })
        let sixes: [Substring] = runs.filter { $0.count == 6 }
        if runs.count > 1, sixes.count == 1, let only = sixes.first { return only.uppercased() }
        return clean(raw)
    }

    /// Exactly six letters or digits (spaces and dashes allowed between them).
    static func exact(_ raw: String) -> String? {
        let bare = raw.uppercased().filter { $0 != " " && $0 != "-" }
        guard bare.count == 6, bare.allSatisfy({ $0.isASCII && ($0.isLetter || $0.isNumber) }) else { return nil }
        return bare
    }

    /// A scanned QR code: exactly six characters, or our own join link (`…pages/team/join/index?code=` or
    /// `https://www.chengyinhub.com/team/join?code=`). Any other code or web address is not recognised.
    static func fromScan(_ value: String) -> String? {
        let text = value.trimmingCharacters(in: .whitespacesAndNewlines)
        if let code = exact(text) { return code }
        guard let parts = URLComponents(string: text) else { return nil }
        let path = parts.path.hasPrefix("/") ? parts.path : "/" + parts.path
        // Our hosts exactly (a suffix would also take evilchengyinhub.com); the mini-program path also as a bare path.
        let host = parts.host?.lowercased()
        let ourHost = host == "chengyinhub.com" || host == "www.chengyinhub.com"
        let ours = (path == "/pages/team/join/index" && (host == nil || ourHost)) || (path == "/team/join" && ourHost)
        guard ours, let raw = parts.queryItems?.first(where: { $0.name == "code" })?.value else { return nil }
        return exact(raw)
    }
}

// MARK: - 群聊: the team's real conversation

enum L10TeamChatAnswer: Equatable {
    /// `channel-chat` with `conversation`, `team` and `name`.
    case open([String: String])
    /// The viewer is not in this team any more: the page reads the team again.
    case notMember
    case failed(CheinCopy)
}

/// One ask for the team's conversation at a time: while it runs, another tap asks nothing.
@MainActor
final class L10TeamChatOpener: ObservableObject {
    @Published private(set) var asking: Int?

    /// Whether 群聊 is offered: always on the sample pages, live only where the chat can open as a real conversation.
    static func offered(sample: Bool, live: L10TeamsData?) -> Bool {
        sample || live?.opensTeamChat == true
    }

    /// Nil when an ask is already running (nothing is asked again).
    func open(live: L10TeamsData, teamID: Int, name: String) async -> L10TeamChatAnswer? {
        guard asking == nil else { return nil }
        asking = teamID
        defer { asking = nil }
        return Self.answer(await live.teamConversationID(teamID: teamID), teamID: teamID, name: name)
    }

    nonisolated static func answer(_ load: CheinLoad<Int>, teamID: Int, name: String) -> L10TeamChatAnswer {
        switch load {
        case .loaded(let id) where id > 0 && teamID > 0:
            return .open(L10TeamChat.params(conversationID: id, teamID: teamID, name: name))
        case .failed(let message) where message == L10TeamsDataMessage.offline:
            return .failed(L10TablesWords.offline)
        case .failed(let message) where message == L10TeamsDataMessage.notMember:
            return .notMember
        case .failed(let message) where message == L10TeamsDataMessage.signedOut:
            return .failed(L10TablesWords.signIn)
        default:
            return .failed(L10TablesWords.chatFailed)
        }
    }
}

// MARK: - calls L10TeamsData does not have yet

/// One person who asked to join my team.
public struct L10TablesApplicant: Sendable, Equatable, Identifiable {
    public let id: Int
    public let name: String

    public init(id: Int, name: String) {
        self.id = id
        self.name = name
    }
}

/// /api/team/applications, /api/team/handle and /api/team/disband. Nothing in the app registers this yet, so the
/// request row and 解散 stay out of a live build until a data source adopts it (see the PR's Needs from the server).
@MainActor
public protocol L10TablesLeaderData: AnyObject {
    func tablesApplicants(teamID: Int) async -> CheinLoad<[L10TablesApplicant]>
    func tablesHandle(teamID: Int, applicantID: Int, accept: Bool) async -> L10TeamWriteResult
    func tablesDisband(teamID: Int) async -> L10TeamWriteResult
}

extension L10TeamsData {
    /// Nil (not available) until the live source adopts `L10TablesLeaderData`.
    var tablesLeader: L10TablesLeaderData? { self as? L10TablesLeaderData }
}
