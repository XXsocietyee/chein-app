import Foundation
import CheinRoute

// Live data for 我的队伍 (`my-teams`), 加入队伍 (`team-join`), 发起组队 (`team-create`) and 队伍详情 (`team-detail`).
//
// The app registers `L10TeamsData` (App/CheinDataL10TeamsLive.swift) built from the same Core readers the
// old screens used (`TeamCoordinator` for /api/team/my, /api/team/info, create, quit and the join command;
// `NearbyTeamCoordinator` for /api/team/my-applications, /api/team/nearby, apply and withdraw).
// When nothing is registered (previews, CheinHost, tests) the pages keep their prototype sample data.

/// 我的队伍 groups, in the mini-program order: 我带的队 / 已通过 / 审核中 / 未通过.
public enum L10TeamGroupKind: String, Sendable, Equatable {
    case lead
    case ok
    case wait
    case bad
}

/// One row of 我的队伍 (a team the viewer leads or joined, or one of the viewer's applications).
public struct L10TeamRowData: Sendable, Equatable, Identifiable {
    public let id: Int
    public let group: L10TeamGroupKind
    public let title: String
    /// Start time, activity or captain line. Empty when the server sent nothing.
    public let subtitle: String
    /// Unknown counts stay nil; nothing is invented.
    public let joinedCount: Int?
    public let maxMembers: Int?
    /// Lead rows only: open join requests. Nil when not asked or not read.
    public let pendingApplicants: Int?
    /// Lead rows only: the applicant count was asked but could not be read.
    public let applicantsUnread: Bool

    public init(
        id: Int,
        group: L10TeamGroupKind,
        title: String,
        subtitle: String,
        joinedCount: Int?,
        maxMembers: Int?,
        pendingApplicants: Int?,
        applicantsUnread: Bool
    ) {
        self.id = id
        self.group = group
        self.title = title
        self.subtitle = subtitle
        self.joinedCount = joinedCount
        self.maxMembers = maxMembers
        self.pendingApplicants = pendingApplicants
        self.applicantsUnread = applicantsUnread
    }
}

/// One recruiting team near the viewer's roam area.
public struct L10NearbyTeamData: Sendable, Equatable, Identifiable {
    public let id: Int
    public let title: String
    public let leaderName: String
    public let joinedCount: Int?
    public let maxMembers: Int?
    public let distanceMeters: Double?
    /// The viewer already applied (审核中).
    public let applied: Bool
    /// The viewer may apply now (holds a ticket, no open relationship).
    public let canApply: Bool

    public init(
        id: Int,
        title: String,
        leaderName: String,
        joinedCount: Int?,
        maxMembers: Int?,
        distanceMeters: Double?,
        applied: Bool,
        canApply: Bool
    ) {
        self.id = id
        self.title = title
        self.leaderName = leaderName
        self.joinedCount = joinedCount
        self.maxMembers = maxMembers
        self.distanceMeters = distanceMeters
        self.applied = applied
        self.canApply = canApply
    }
}

public enum L10InviteStatus: String, Sendable, Equatable {
    case open
    case full
    case ended
    case member
}

/// The team an invitation code resolves to.
public struct L10InvitePreviewData: Sendable, Equatable {
    public let teamID: Int
    /// The normalized code the join must send.
    public let code: String
    public let title: String
    public let joinedCount: Int?
    public let maxMembers: Int?
    /// True 公开招募, false 仅邀请, nil unknown.
    public let publicRecruitment: Bool?
    /// The server's invite expiry text, shown as sent. Nil when absent.
    public let inviteExpiresText: String?
    public let status: L10InviteStatus
    /// The server says the viewer needs a ticket for this session first.
    public let ticketRequired: Bool
    /// The server says the invitation is no longer usable.
    public let expired: Bool

    public init(
        teamID: Int,
        code: String,
        title: String,
        joinedCount: Int?,
        maxMembers: Int?,
        publicRecruitment: Bool?,
        inviteExpiresText: String?,
        status: L10InviteStatus,
        ticketRequired: Bool,
        expired: Bool
    ) {
        self.teamID = teamID
        self.code = code
        self.title = title
        self.joinedCount = joinedCount
        self.maxMembers = maxMembers
        self.publicRecruitment = publicRecruitment
        self.inviteExpiresText = inviteExpiresText
        self.status = status
        self.ticketRequired = ticketRequired
        self.expired = expired
    }
}

public enum L10InviteLookupResult: Sendable, Equatable {
    case found(L10InvitePreviewData)
    /// The code has the wrong shape or the server cannot resolve it. `message` is the server's text when it sent one.
    case wrongCode(message: String?)
    case signedOut
    /// Network or server failure; the page offers a retry.
    case failed(message: String?)
}

public enum L10TeamJoinResult: Sendable, Equatable {
    case joined(teamID: Int)
    case ticketRequired
    case full
    case ended
    case rejected(message: String?)
    /// Writes are closed for this build or the request never left the device.
    case notSent
    /// The request was sent but its outcome is not known yet.
    case unknown
    case signedOut
}

public enum L10TeamWriteResult: Sendable, Equatable {
    case done
    case rejected(message: String?)
    case notSent
    case unknown
    case signedOut
}

/// One of the viewer's activity registrations a team can be started for (`ProfileOrder.teamOpen`).
public struct L10TeamRegistrationData: Sendable, Equatable, Identifiable {
    /// The registration (order) id; the create re-reads it before sending.
    public let id: Int
    public let activityID: Int
    public let title: String
    /// Start time and ticket line. Empty when the server sent nothing.
    public let subtitle: String
    /// The session has started: only an invite-only team can be created.
    public let started: Bool

    public init(id: Int, activityID: Int, title: String, subtitle: String, started: Bool) {
        self.id = id
        self.activityID = activityID
        self.title = title
        self.subtitle = subtitle
        self.started = started
    }
}

public enum L10TeamCreationLoad: Sendable, Equatable {
    /// Team sizes the server allows for this activity (never above `L10TeamLimits.maxMembers`).
    case ready(sizes: [Int])
    /// The registration cannot start a team (not registered, team mode off, or it changed).
    case ineligible
    case signedOut
    case failed(message: String?)
}

public enum L10TeamCreateResult: Sendable, Equatable {
    /// `inviteCode` is nil when the follow-up team read did not return one.
    case created(teamID: Int, inviteCode: String?)
    case rejected(message: String?)
    case notSent
    case unknown
    case signedOut
}

public struct L10TeamMemberData: Sendable, Equatable, Identifiable {
    public let id: Int
    public let name: String
    public let captain: Bool
    /// This member is the signed-in account. False until the live source compares the member id with the account.
    public let isMe: Bool
    /// https only; nil draws the initial.
    public let avatar: URL?

    public init(id: Int, name: String, captain: Bool, isMe: Bool = false, avatar: URL? = nil) {
        self.id = id
        self.name = name
        self.captain = captain
        self.isMe = isMe
        self.avatar = avatar
    }
}

/// `team.status` (0 招募中, 1 已满员, 2 进行中, 3 已结束, 4 已解散); `unknown` for anything else.
public enum L10TeamStatus: Sendable, Equatable, CaseIterable {
    case recruiting, full, inProgress, ended, disbanded, unknown
}

/// Who is looking at the team page.
public enum L10TeamRole: Sendable, Equatable, CaseIterable { case leader, member, visitor }
public enum L10TeamButton: Sendable, Equatable { case invite, leave, disband, join }

/// Team page phase 1, brief §3.2: the buttons per status and role. 进行中 / 已结束 / 已解散 have none; a leader leaves
/// through 解散队伍 → 改为退出队伍.
public enum L10TeamButtons {
    public static func of(status: L10TeamStatus, role: L10TeamRole) -> [L10TeamButton] {
        switch (status, role) {
        case (.recruiting, .leader): return [.invite, .disband]
        case (.recruiting, .member): return [.invite, .leave]
        case (.recruiting, .visitor): return [.invite, .join]
        case (.full, .leader): return [.disband]
        case (.full, .member): return [.leave]
        default: return []
        }
    }
}

/// `/api/team/invite-qrcode` for the invite sheet: the image only when the server has one, else the join code alone.
public enum L10TeamInviteQR: Sendable, Equatable {
    case ready(qr: URL, code: String)
    case code(String)
    case failed(message: String?)
}

/// /api/team/info for one of the viewer's teams.
public struct L10TeamDetailData: Sendable, Equatable {
    public let id: Int
    public let title: String
    public let joinedCount: Int?
    public let maxMembers: Int?
    /// Shown to members only; nil when the server sent none.
    public let inviteCode: String?
    public let members: [L10TeamMemberData]
    public let leader: Bool
    /// The viewer may leave now (a member of a recruiting or full team).
    public let canLeave: Bool
    /// Team page phase 1: the route cover behind the page (https only). Nil keeps the plain ground.
    public let cover: URL?
    public let status: L10TeamStatus
    /// The server's own time line for the team (`expireTime`), shown as sent; nil when absent.
    public let timeText: String?
    /// The leader may disband now (recruiting or full).
    public let canDisband: Bool
    /// Members the leader may remove now (never the leader); empty for everyone else.
    public let removableMemberIDs: Set<Int>
    /// The activity this team plays, for 回到游戏 while it runs; nil when unknown.
    public let activityID: Int?

    public init(id: Int, title: String, joinedCount: Int?, maxMembers: Int?, inviteCode: String?,
                members: [L10TeamMemberData], leader: Bool, canLeave: Bool,
                cover: URL? = nil, status: L10TeamStatus = .unknown, timeText: String? = nil,
                canDisband: Bool = false, removableMemberIDs: Set<Int> = [], activityID: Int? = nil) {
        self.canDisband = canDisband
        self.removableMemberIDs = removableMemberIDs
        self.activityID = activityID
        self.cover = cover
        self.status = status
        self.timeText = timeText
        self.id = id
        self.title = title
        self.joinedCount = joinedCount
        self.maxMembers = maxMembers
        self.inviteCode = inviteCode
        self.members = members
        self.leader = leader
        self.canLeave = canLeave
    }
}

public enum L10TeamLimits {
    /// The backend's team size cap (`TeamCreationContext.sizes`: 2…4).
    public static let maxMembers = 4
    public static let sizes: [Int] = Array(2...maxMembers)
}

public enum L10TeamsDataMessage {
    /// `nearbyTeams()` fails with this message when there is no roam area to search around.
    public static let locationNeeded = "l10.location-needed"
}

@MainActor
public protocol L10TeamsData: AnyObject {
    var isSignedIn: Bool { get }
    /// /api/team/my plus the viewer's applications, grouped. `.empty` when the viewer has none.
    func myTeams() async -> CheinLoad<[L10TeamRowData]>
    /// Recruiting teams near the roam area. `.failed(message: L10TeamsDataMessage.locationNeeded)` without an area.
    func nearbyTeams() async -> CheinLoad<[L10NearbyTeamData]>
    func applyToNearbyTeam(id: Int) async -> L10TeamWriteResult
    func withdrawApplication(teamID: Int) async -> L10TeamWriteResult
    func lookUpInvite(code: String) async -> L10InviteLookupResult
    func joinTeam(teamID: Int, code: String) async -> L10TeamJoinResult
    /// The viewer's registrations that can start a team. `.empty` when there are none.
    func teamRegistrations() async -> CheinLoad<[L10TeamRegistrationData]>
    func teamCreation(_ registration: L10TeamRegistrationData) async -> L10TeamCreationLoad
    /// /api/team/create for `registration`, through the same review and journal as the old screen.
    func createTeam(_ registration: L10TeamRegistrationData, size: Int, inviteOnly: Bool) async -> L10TeamCreateResult
    func team(id: Int) async -> CheinLoad<L10TeamDetailData>
    /// /api/team/quit.
    func leaveTeam(id: Int) async -> L10TeamWriteResult
    /// /api/team/kick (leader only).
    func removeMember(teamID: Int, memberID: Int) async -> L10TeamWriteResult
    /// /api/team/disband (leader only).
    func disbandTeam(id: Int) async -> L10TeamWriteResult
    /// /api/team/invite-qrcode.
    func teamInviteQR(id: Int) async -> L10TeamInviteQR
}

public extension L10TeamsData {
    func removeMember(teamID: Int, memberID: Int) async -> L10TeamWriteResult { .rejected(message: nil) }
    func disbandTeam(id: Int) async -> L10TeamWriteResult { .rejected(message: nil) }
    func teamInviteQR(id: Int) async -> L10TeamInviteQR { .failed(message: nil) }
}
