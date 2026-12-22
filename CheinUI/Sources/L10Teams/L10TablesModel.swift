import CheinDesign
import CheinRoute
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

    init(id: Int, title: String, leader: String, taken: Int, size: Int, distance: String? = nil,
         applied: Bool = false, canApply: Bool = true) {
        self.id = id
        self.title = title
        self.leader = leader
        self.size = L10TablesLayout.clamp(size)
        self.taken = min(max(taken, 0), self.size)
        self.distance = distance
        self.applied = applied
        self.canApply = canApply
    }

    var full: Bool { taken >= size }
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
    /// Prototype picture path; nil in a live build (the server sends no faces).
    var picture: String?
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
    func seats(mine: L10TablesMine, members: [L10TablesMember] = []) -> [L10TablesSeat] {
        (0..<size).map { index in
            if mine.seated && index == taken { return .me(waiting: mine == .asking) }
            if index < taken {
                if mine == .joined, index < members.count { return .member(name: members[index].name, picture: members[index].picture) }
                return index == 0 ? .leader(initial: String(leader.prefix(1))) : .taken
            }
            return !mine.seated && index == taken ? .next : .free
        }
    }
}

// MARK: - words (zh-Hans from the spec, en alongside)

enum L10TablesWords {
    /// 还差 N 人 / 人齐了.
    static func missing(_ count: Int) -> CheinCopy {
        switch count {
        case ..<1: return CheinCopy(zh: "人齐了", en: "Team is full")
        case 1: return CheinCopy(zh: "还差 1 人", en: "1 more needed")
        default: return CheinCopy(zh: "还差 \(count) 人", en: "\(count) more needed")
        }
    }

    static func leads(_ leader: String) -> CheinCopy { CheinCopy(zh: "\(leader)带队", en: "Led by \(leader)") }
    static func waiting(_ leader: String) -> CheinCopy { CheinCopy(zh: "等\(leader)同意", en: "Waiting for \(leader)") }
    static let joined = CheinCopy(zh: "你在这一队了", en: "You're on this team")
    static let refused = CheinCopy(zh: "这一队没有同意", en: "This team said no")
    static let full = CheinCopy(zh: "满了", en: "Full")
    /// A request that did not reach the server (or came back refused for a reason other than the seat).
    static let failed = CheinCopy(zh: "没成，再试一次", en: "Didn't go through. Try again.")
    /// Someone took the last seat while my request travelled.
    static let justFull = CheinCopy(zh: "刚刚满了", en: "Just filled up")
    static let elsewhere = CheinCopy(zh: "看看别的桌子", en: "Try another table")
    static let myTeam = CheinCopy(zh: "我的这一队", en: "My team")

    /// What VoiceOver reads for a table (the picture itself is hidden).
    static func sentence(_ team: L10TablesTeam, mine: L10TablesMine) -> CheinCopy {
        var zh = "\(team.title)，\(team.leader)带队，\(team.taken) 人，一共 \(team.size) 个位子"
        var en = "\(team.title), led by \(team.leader), \(team.taken) of \(team.size) seats taken"
        if team.full {
            zh += "，满了"
            en += ", full"
        } else if let distance = team.distance {
            zh += "，离你 \(distance)"
            en += ", \(distance) away"
        }
        switch mine {
        case .asking:
            zh += "，等\(team.leader)同意"
            en += ", waiting for \(team.leader)"
        case .joined:
            zh += "，你在这一队"
            en += ", you're on this team"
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
    case signedOut

    /// /api/team/apply. `.done` only means the request arrived; nothing has colour yet.
    static func afterApply(_ result: L10TeamWriteResult) -> L10TablesAnswer {
        switch result {
        case .done: return .asking
        case .signedOut: return .signedOut
        case .rejected, .notSent, .unknown: return .failed(L10LiveCopy.writeFailure(result))
        }
    }

    /// /api/team/withdraw.
    static func afterWithdraw(_ result: L10TeamWriteResult) -> L10TablesAnswer {
        switch result {
        case .done: return .cleared
        case .signedOut: return .signedOut
        case .rejected, .notSent, .unknown: return .failed(L10LiveCopy.writeFailure(result))
        }
    }

    /// Where I am with `teamID`, from /api/team/my (+ my applications) and the nearby row's `applied`.
    static func mine(teamID: Int, rows: [L10TeamRowData], applied: Bool) -> L10TablesMine {
        guard let row = rows.first(where: { $0.id == teamID }) else { return applied ? .asking : .none }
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

    /// Withdrawing goes through the same gate: one call at a time.
    mutating func beginWithdraw(_ teamID: Int, mine: [Int: L10TablesMine]) -> Bool {
        guard sending == nil, mine[teamID] == .asking else { return false }
        sending = teamID
        return true
    }

    mutating func end() { sending = nil }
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
