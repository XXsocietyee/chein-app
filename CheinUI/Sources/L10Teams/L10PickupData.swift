import Foundation
import CheinRoute
import CheinDesign

// MARK: - Pick-up teams (找队友, `play_team.join_mode = 3`)
//
// The app registers `L10PickupLive` (App/CheinDataL10PickupLive.swift) over Core `ClubLoopClient`, behind the
// server switch `pickupTeams` (default off). No page renders this yet: `pickup-teams`
// (`proto/pages/zz-bets-clubs/pickup.js`) waits for the owner's HTML review. Friends keep joining with the
// existing join code (`L10TeamsData.joinTeam`), which needs no verification.

public enum L10PickupFail {
    /// The server switch is off.
    public static let off = "l10.pickup.off"
    public static let signedOut = "team.signIn"
    public static let offline = "l10.pickup.offline"
}

public enum L10PickupRule {
    /// Pick-up teams hold 2–4 people.
    public static let memberRange: ClosedRange<Int> = 2...4

    /// The size the create sheet may offer: the server's limit, never above 4.
    public static func clampedMax(_ serverLimit: Int?) -> Int {
        min(max(serverLimit ?? memberRange.upperBound, memberRange.lowerBound), memberRange.upperBound)
    }
}

public struct L10PickupMember: Sendable, Equatable {
    public let name: String
    public let avatarURL: String
    public let verified: Bool
    public let leader: Bool

    public init(name: String, avatarURL: String, verified: Bool, leader: Bool) {
        self.name = name
        self.avatarURL = avatarURL
        self.verified = verified
        self.leader = leader
    }
}

public struct L10PickupBoardTeam: Sendable, Equatable, Identifiable {
    public let id: Int
    public let title: String
    public let joinedCount: Int
    public let maxMembers: Int
    public let full: Bool
    public let mine: Bool
    public let members: [L10PickupMember]
    public let canJoin: Bool
    /// `RECRUIT_CLOSED`, `TEAM_FULL`, `ALREADY_IN_GAME_TEAM`, `VERIFICATION_REQUIRED`.
    public let joinBlockers: [String]

    public init(id: Int, title: String, joinedCount: Int, maxMembers: Int, full: Bool, mine: Bool, members: [L10PickupMember],
                canJoin: Bool, joinBlockers: [String]) {
        self.id = id
        self.title = title
        self.joinedCount = joinedCount
        self.maxMembers = maxMembers
        self.full = full
        self.mine = mine
        self.members = members
        self.canJoin = canJoin
        self.joinBlockers = joinBlockers
    }
}

/// `api/team/pickup/list` for one game session.
public struct L10PickupBoard: Sendable, Equatable {
    public let activityID: Int
    public let activityName: String
    public let startsAt: Date?
    /// Teams and chats close here.
    public let dissolvesAt: Date?
    public let recruitOpen: Bool
    /// False → `no-ticket` (the server then sends no teams).
    public let hasTicket: Bool
    /// False → `unverified`.
    public let verified: Bool
    public let myTeamID: Int?
    public let canCreate: Bool
    /// Create sheet upper bound, 2…4.
    public let maxMembers: Int
    public let teams: [L10PickupBoardTeam]

    public init(activityID: Int, activityName: String, startsAt: Date?, dissolvesAt: Date?, recruitOpen: Bool, hasTicket: Bool,
                verified: Bool, myTeamID: Int?, canCreate: Bool, maxMembers: Int, teams: [L10PickupBoardTeam]) {
        self.activityID = activityID
        self.activityName = activityName
        self.startsAt = startsAt
        self.dissolvesAt = dissolvesAt
        self.recruitOpen = recruitOpen
        self.hasTicket = hasTicket
        self.verified = verified
        self.myTeamID = myTeamID
        self.canCreate = canCreate
        self.maxMembers = maxMembers
        self.teams = teams
    }
}

public enum L10PickupWrite: Sendable, Equatable {
    /// Created or joined. `inviteCode` only for the creator; `alreadyJoined` for a repeated join.
    case done(teamID: Int, inviteCode: String?, alreadyJoined: Bool)
    case off
    case signedOut
    /// The server refused it; `code` drives the page state (e.g. `VERIFICATION_REQUIRED`, `TEAM_FULL`).
    case rejected(code: String?, message: CheinCopy)
    case notSent(message: CheinCopy)
    /// Sent but not confirmed. Retrying the join reuses the same request id, so it cannot take a second seat.
    case unknown(message: CheinCopy)
}

@MainActor
public protocol L10PickupData: AnyObject {
    func isOn() async -> Bool
    func pickupBoard(activityID: Int) async -> CheinLoad<L10PickupBoard>
    /// `maxMembers` outside 2…4 is `.notSent`.
    func createPickupTeam(activityID: Int, maxMembers: Int, title: String?) async -> L10PickupWrite
    func joinPickupTeam(teamID: Int) async -> L10PickupWrite
}

/// Prototype data (`pickup.js` state `normal`) for previews, CheinHost and tests.
@MainActor
public final class L10PickupSample: L10PickupData {
    public private(set) var joinedTeamID: Int?

    public init() {}

    public func isOn() async -> Bool { true }

    public func pickupBoard(activityID: Int) async -> CheinLoad<L10PickupBoard> {
        let leader = L10PickupMember(name: "小鹿", avatarURL: "", verified: true, leader: true)
        let member = L10PickupMember(name: "阿哲", avatarURL: "", verified: false, leader: false)
        let team = L10PickupBoardTeam(id: 31, title: "慢慢走拍照队", joinedCount: joinedTeamID == 31 ? 3 : 2, maxMembers: 4, full: false,
                                 mine: joinedTeamID == 31, members: [leader, member], canJoin: joinedTeamID == nil, joinBlockers: [])
        return .loaded(L10PickupBoard(activityID: activityID, activityName: "外滩夜行档案",
                                      startsAt: Date(timeIntervalSince1970: 1_766_230_200),
                                      dissolvesAt: Date(timeIntervalSince1970: 1_766_241_000), recruitOpen: true, hasTicket: true,
                                      verified: true, myTeamID: joinedTeamID, canCreate: joinedTeamID == nil, maxMembers: 4,
                                      teams: [team]))
    }

    public func createPickupTeam(activityID: Int, maxMembers: Int, title: String?) async -> L10PickupWrite {
        guard L10PickupRule.memberRange.contains(maxMembers) else {
            return .notSent(message: CheinCopy(zh: "找队友队伍人数须为 2–4 人", en: "Pick-up teams hold 2–4 people"))
        }
        joinedTeamID = 32
        return .done(teamID: 32, inviteCode: "7K3Q9M", alreadyJoined: false)
    }

    public func joinPickupTeam(teamID: Int) async -> L10PickupWrite {
        let again = joinedTeamID == teamID
        joinedTeamID = teamID
        return .done(teamID: teamID, inviteCode: nil, alreadyJoined: again)
    }
}
