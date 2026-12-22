import CheinDesign
import Foundation

// MARK: - O10 (12-24) · 搭子队 join / leave rules (pickup-teams)
//
// The last step of the club loop: after check-in a player may join an open buddy team of 2–5 on the same session.
// One team per player per session; leaving keeps the ticket; the lead leaving disbands the team; the team dissolves
// when the game ends. Kept free of SwiftUI so pickup-teams and its tests read the same answer.

struct L10BuddyTeam: Equatable {
    let id: Int
    /// 2…5 (BET-CLUBS-CREATORS bet 3); clamped.
    let size: Int
    private(set) var lead: String
    private(set) var members: [String]
    private(set) var disbanded = false

    init(id: Int, size: Int, lead: String, members: [String] = []) {
        self.id = id
        self.size = min(max(size, 2), 5)
        self.lead = lead
        var rest = members.filter { $0 != lead }
        var seen = Set<String>()
        rest = rest.filter { seen.insert($0).inserted }
        self.members = [lead] + rest
    }

    var have: Int { members.count }
    var full: Bool { have >= size }
    func contains(_ player: String) -> Bool { members.contains(player) }
}

enum L10BuddyJoin: Equatable {
    case joined
    /// Already in this team: a second tap is a no-op.
    case alreadyIn
    /// In another team of the same session — leave it first.
    case onAnotherTeam(teamID: Int)
    case full
    case needsVerification
    case needsTicket
    case ended
    case disbanded
}

enum L10BuddyLeave: Equatable {
    /// The member left; the ticket stays valid.
    case left
    /// The lead left: everyone is out, members are notified.
    case disbanded(notified: [String])
    case notMember
}

/// Every buddy team of one game session, and who is where.
struct L10BuddyBoard: Equatable {
    private(set) var teams: [L10BuddyTeam]
    /// Players who left a team this session (team id per player) — shown as 已退出, may join again while not full.
    private(set) var left: [String: Int] = [:]
    var ended = false

    init(teams: [L10BuddyTeam]) { self.teams = teams }

    func team(of player: String) -> L10BuddyTeam? {
        teams.first { !$0.disbanded && $0.contains(player) }
    }

    mutating func join(_ teamID: Int, player: String, verified: Bool, hasTicket: Bool) -> L10BuddyJoin {
        guard let index = teams.firstIndex(where: { $0.id == teamID }) else { return .disbanded }
        if ended { return .ended }
        if teams[index].disbanded { return .disbanded }
        if teams[index].contains(player) { return .alreadyIn }
        if let other = team(of: player) { return .onAnotherTeam(teamID: other.id) }
        guard hasTicket else { return .needsTicket }
        guard verified else { return .needsVerification }
        guard !teams[index].full else { return .full }
        teams[index].add(player)
        left[player] = nil
        return .joined
    }

    mutating func leave(_ teamID: Int, player: String) -> L10BuddyLeave {
        guard let index = teams.firstIndex(where: { $0.id == teamID }), !teams[index].disbanded,
              teams[index].contains(player) else { return .notMember }
        if teams[index].lead == player {
            let others = teams[index].members.filter { $0 != player }
            teams[index].disband()
            left[player] = teamID
            for other in others { left[other] = teamID }
            return .disbanded(notified: others)
        }
        teams[index].remove(player)
        left[player] = teamID
        return .left
    }

    /// The game ended: every team dissolves.
    mutating func end() {
        ended = true
        for index in teams.indices { teams[index].disband() }
    }
}

private extension L10BuddyTeam {
    mutating func add(_ player: String) { members.append(player) }
    mutating func remove(_ player: String) { members.removeAll { $0 == player } }
    mutating func disband() {
        disbanded = true
        members = []
    }
}

extension L10BuddyJoin {
    var copy: CheinCopy {
        switch self {
        case .joined: CheinCopy(zh: "已加入队伍", en: "Joined the team")
        case .alreadyIn: CheinCopy(zh: "你已在这一队", en: "You're already on this team")
        case .onAnotherTeam: CheinCopy(zh: "你已经在一支队伍里了", en: "You're already on a team")
        case .full: CheinCopy(zh: "这支队伍已满", en: "This team is full")
        case .needsVerification: CheinCopy(zh: "先完成实名认证", en: "Verify your ID first")
        case .needsTicket: CheinCopy(zh: "先买这一场的票", en: "Get a ticket for this session first")
        case .ended: CheinCopy(zh: "这场游戏已结束", en: "This game has ended")
        case .disbanded: CheinCopy(zh: "队伍已解散", en: "The team was disbanded")
        }
    }
}

extension L10BuddyLeave {
    var copy: CheinCopy {
        switch self {
        case .left: CheinCopy(zh: "已退出队伍", en: "You left the team")
        case .disbanded: CheinCopy(zh: "队伍已解散 · 队员已收到通知", en: "Team disbanded · members notified")
        case .notMember: CheinCopy(zh: "你不在这一队", en: "You're not on this team")
        }
    }
}
