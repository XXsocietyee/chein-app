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
    /// The leader's name when the row's read has it (an application row); nil otherwise. The first face of the row.
    public let leaderName: String?
    /// The leader's own picture (`leaderAvatar` of an application row), an https address; nil when the row has none.
    public let leaderAvatar: URL?
    /// A team the viewer leads or joined: when it starts (`expireTime`, read as China time); nil when not sent or not a
    /// time of day. The page writes it in the phone's zone.
    public let start: Date?

    public init(
        id: Int,
        group: L10TeamGroupKind,
        title: String,
        subtitle: String,
        joinedCount: Int?,
        maxMembers: Int?,
        pendingApplicants: Int?,
        applicantsUnread: Bool,
        leaderName: String? = nil,
        leaderAvatar: URL? = nil,
        start: Date? = nil
    ) {
        self.id = id
        self.group = group
        self.title = title
        self.subtitle = subtitle
        self.joinedCount = joinedCount
        self.maxMembers = maxMembers
        self.pendingApplicants = pendingApplicants
        self.applicantsUnread = applicantsUnread
        self.leaderName = leaderName.flatMap { (name: String) -> String? in name.isEmpty ? nil : name }
        self.leaderAvatar = L10LiveURL.accepted(leaderAvatar)
        self.start = start
    }
}

/// A picture address a live row may load: https only. DEBUG builds also take a bundled file, for the scripted `@live`
/// picture states.
enum L10LiveURL {
    static func accepted(_ url: URL?) -> URL? {
        guard let url, let scheme = url.scheme?.lowercased() else { return nil }
        if scheme == "https" { return url }
        #if DEBUG
        if scheme == "file" { return url }
        #endif
        return nil
    }

    static func accepted(_ text: String?) -> URL? {
        guard let text, !text.isEmpty else { return nil }
        return accepted(URL(string: text))
    }
}

/// A server time text. Without its own offset it is China time (`yyyy-MM-dd HH:mm[:ss]`, with `T` or `/` too); an ISO
/// text with an offset keeps it. A day without a time of day, and anything unreadable, is no time (nil): it never
/// becomes 00:00.
public enum L10ServerTime {
    public static func date(_ raw: String?) -> Date? {
        guard let text = raw?.trimmingCharacters(in: .whitespacesAndNewlines), !text.isEmpty else { return nil }
        let iso = ISO8601DateFormatter()
        iso.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        if let date = iso.date(from: text) { return date }
        iso.formatOptions = [.withInternetDateTime]
        if let date = iso.date(from: text) { return date }
        let read = DateFormatter()
        read.locale = Locale(identifier: "en_US_POSIX")
        read.calendar = Calendar(identifier: .gregorian)
        read.timeZone = CheinZone.beijing
        read.isLenient = false
        let patterns: [String] = ["yyyy-MM-dd HH:mm:ss", "yyyy-MM-dd HH:mm", "yyyy-MM-dd'T'HH:mm:ss", "yyyy-MM-dd'T'HH:mm",
                                  "yyyy/MM/dd HH:mm:ss", "yyyy/MM/dd HH:mm"]
        for pattern in patterns {
            read.dateFormat = pattern
            if let date = read.date(from: text) { return date }
        }
        return nil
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
    /// The viewer holds no ticket for the team's session (the reason `canApply` is false, when it is).
    public let needsTicket: Bool
    /// The session the team plays (`activityId`, `activityName`, `startDate` of /api/team/nearby); nil when not sent.
    public let activityID: Int?
    public let activityName: String?
    public let start: Date?
    /// The leader's own picture (`leaderAvatar`), an https address; nil when the row has none.
    public let leaderAvatar: URL?
    /// The place's zone (`timezone` of the row, `CheinPlaceTime.zone`); nil when unknown: `start` is shown as today.
    public let placeZone: TimeZone?

    public init(
        id: Int,
        title: String,
        leaderName: String,
        joinedCount: Int?,
        maxMembers: Int?,
        distanceMeters: Double?,
        applied: Bool,
        canApply: Bool,
        needsTicket: Bool = false,
        activityID: Int? = nil,
        activityName: String? = nil,
        start: Date? = nil,
        leaderAvatar: URL? = nil,
        placeZone: TimeZone? = nil
    ) {
        self.id = id
        self.title = title
        self.leaderName = leaderName
        self.joinedCount = joinedCount
        self.maxMembers = maxMembers
        self.distanceMeters = distanceMeters
        self.applied = applied
        self.canApply = canApply
        self.needsTicket = needsTicket
        self.activityID = activityID
        self.activityName = activityName
        self.start = start
        self.leaderAvatar = L10LiveURL.accepted(leaderAvatar)
        self.placeZone = placeZone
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
    /// `team.activityId` of the preview: the session 去买这一场的票 opens. Nil when an older server sends none.
    public let activityID: Int?
    /// `invite.expiresAt` read as a time (China time without a zone); the sheet counts down to it (`23 小时后过期`).
    public let inviteExpires: Date?
    /// The preview's members (`members[]` without ids for a non-member): name and picture of each, in the server's order.
    public let members: [L10InviteMemberData]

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
        expired: Bool,
        activityID: Int? = nil,
        inviteExpires: Date? = nil,
        members: [L10InviteMemberData] = []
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
        self.activityID = activityID.flatMap { (id: Int) -> Int? in id > 0 ? id : nil }
        self.inviteExpires = inviteExpires
        self.members = members
    }
}

/// One member of an invitation preview: the server's name and picture, either may be missing.
public struct L10InviteMemberData: Sendable, Equatable {
    public let name: String
    public let avatar: URL?

    public init(name: String, avatar: URL?) {
        self.name = name
        self.avatar = L10LiveURL.accepted(avatar)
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
    /// `code`: the server's machine code when it sent one; the page says the reason (`L10Refusal.words`).
    case rejected(message: String?, code: String? = nil)
    /// Writes are closed for this build or the request never left the device.
    case notSent
    /// The request was sent but its outcome is not known yet.
    case unknown
    case signedOut
}

public enum L10TeamWriteResult: Sendable, Equatable {
    case done
    /// `code`: the server's machine code when it sent one; the page says the reason (`L10Refusal.words`).
    case rejected(message: String?, code: String? = nil)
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
    /// Start time alone, shown at the trailing edge of 场次. Empty when the server sent none.
    public let start: String
    /// The session's start (China time without a zone); the page writes it as `12月13日 19:30` in the phone's zone.
    /// When present it is shown instead of `start`.
    public let startsAt: Date?

    public init(id: Int, activityID: Int, title: String, subtitle: String, started: Bool, start: String = "",
                startsAt: Date? = nil) {
        self.id = id
        self.activityID = activityID
        self.title = title
        self.subtitle = subtitle
        self.started = started
        self.start = start
        self.startsAt = startsAt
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
    /// `inviteCode` is nil and `title` empty when the follow-up team read did not return them.
    case created(teamID: Int, inviteCode: String?, title: String = "")
    /// `code`: the server's machine code when it sent one; the page says the reason (`L10Refusal.words`).
    case rejected(message: String?, code: String? = nil)
    case notSent
    case unknown
    case signedOut
}

public struct L10TeamMemberData: Sendable, Equatable, Identifiable {
    public let id: Int
    public let name: String
    public let captain: Bool
    /// This member is the signed-in account (the live source knows it for the captain when the viewer leads).
    public let isMe: Bool
    /// The member's own picture (`members[].avatar`), an https address; nil when the server sent none.
    public let avatar: URL?

    public init(id: Int, name: String, captain: Bool, isMe: Bool = false, avatar: URL? = nil) {
        self.id = id
        self.name = name
        self.captain = captain
        self.isMe = isMe
        self.avatar = L10LiveURL.accepted(avatar)
    }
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
    /// The team's status as the server sent it; nil when unknown (then no status label is shown).
    public let phase: L10TeamPhase?
    /// True 公开招募, false 仅邀请, nil unknown.
    public let publicRecruitment: Bool?
    /// `seats.paidOccupied`: joined and holding a valid ticket (持有效票); nil unknown.
    public let validTickets: Int?
    /// `seats.pendingApplications`: applications awaiting review (待审申请); nil unknown.
    public let pendingApplications: Int?
    /// The viewer leads a recruiting or full team and may disband it.
    public let canDisband: Bool
    /// The viewer leads a recruiting team whose join mode is known: the 公开招募 switch may change it.
    public let canChangeJoinMode: Bool
    /// The activity the team plays (`ownerType` 2, `ownerId`): 回到游戏 opens play-session with it. Nil when unknown.
    public let activityID: Int?
    /// `session` of /api/team/info (members and the leader): the event line. Nil when the server sends none.
    public let session: L10TeamSessionData?
    /// `invite.expiresAt` (China time without a zone); nil when not sent or unreadable.
    public let inviteExpires: Date?
    /// `invite.expired` / `invite.available == false`: the team's invitation can no longer be used.
    public let inviteExpired: Bool

    /// 回到游戏: the session's own id, else the team's activity when the server sent no session id.
    public var playActivityID: Int? { session?.activityID ?? activityID }

    public init(id: Int, title: String, joinedCount: Int?, maxMembers: Int?, inviteCode: String?,
                members: [L10TeamMemberData], leader: Bool, canLeave: Bool,
                phase: L10TeamPhase? = nil, publicRecruitment: Bool? = nil,
                validTickets: Int? = nil, pendingApplications: Int? = nil,
                canDisband: Bool = false, canChangeJoinMode: Bool = false, activityID: Int? = nil,
                session: L10TeamSessionData? = nil, inviteExpires: Date? = nil, inviteExpired: Bool = false) {
        self.id = id
        self.title = title
        self.joinedCount = joinedCount
        self.maxMembers = maxMembers
        self.inviteCode = inviteCode
        self.members = members
        self.leader = leader
        self.canLeave = canLeave
        self.phase = phase
        self.publicRecruitment = publicRecruitment
        self.validTickets = validTickets
        self.pendingApplications = pendingApplications
        self.canDisband = canDisband
        self.canChangeJoinMode = canChangeJoinMode
        self.activityID = activityID
        self.session = session
        self.inviteExpires = inviteExpires
        self.inviteExpired = inviteExpired
    }
}

/// The session a team plays (`/api/team/info` `session`). Every part may be missing; the page leaves it out.
public struct L10TeamSessionData: Sendable, Equatable {
    public let activityID: Int?
    public let name: String?
    /// `startDate` read in the server's time zone (as /api/team/nearby); nil when missing or not a date.
    public let start: Date?
    public let placeName: String?
    /// The place's zone (`timezone`, `CheinPlaceTime.zone`); nil when unknown: `start` is shown as today.
    public let placeZone: TimeZone?

    public init(activityID: Int?, name: String?, start: Date?, placeName: String?, placeZone: TimeZone? = nil) {
        self.activityID = activityID.flatMap { (id: Int) -> Int? in id > 0 ? id : nil }
        self.name = Self.clean(name)
        self.start = start
        self.placeName = Self.clean(placeName)
        self.placeZone = placeZone
    }

    /// Nothing to show: no event line.
    public var isEmpty: Bool { name == nil && start == nil && placeName == nil }

    private static func clean(_ text: String?) -> String? {
        let trimmed: String = text?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return trimmed.isEmpty ? nil : trimmed
    }
}

/// `/api/team/info` status (TeamStatus): recruiting 0, full 1, in progress 2, ended 3, disbanded 4.
public enum L10TeamPhase: Sendable, Equatable {
    case recruiting, full, playing, ended, disbanded
}

public enum L10TeamLimits {
    /// The backend's team size cap (`TeamCreationContext.sizes`: 2…4).
    public static let maxMembers = 4
    public static let sizes: [Int] = Array(2...maxMembers)
}

public enum L10TeamsDataMessage {
    /// `nearbyTeams()` fails with this message when there is no roam area to search around.
    public static let locationNeeded = "l10.location-needed"
    /// `teamConversationID(teamID:)` fails with this message when the device has no connection.
    public static let offline = "l10.offline"
    /// `teamConversationID(teamID:)` fails with this message when the viewer is not a member of the team any more.
    public static let notMember = "l10.not-member"
    /// `teamConversationID(teamID:)` fails with this message when nobody is signed in.
    public static let signedOut = "team.signIn"
    /// `nearbyTeams()` fails with this message when nobody is signed in (the page shows the sign-in lock, not a retry).
    public static let nearbySignedOut = "nearby.signIn"

    /// A read failed because nobody is signed in (either lane's key).
    public static func isSignedOut(_ message: String?) -> Bool {
        message == signedOut || message == nearbySignedOut
    }
}

/// A team's group chat on the server: the group conversation whose key is exactly `team_<team id>`.
public enum L10TeamChat {
    /// One row of the viewer's conversation list, as much as the match needs.
    public struct Row: Sendable, Equatable {
        public let id: Int
        public let isGroup: Bool
        public let key: String?

        public init(id: Int, isGroup: Bool, key: String?) {
            self.id = id
            self.isGroup = isGroup
            self.key = key
        }
    }

    public static func key(teamID: Int) -> String { "team_\(teamID)" }

    /// The pages a live team page opens with a server activity id, and the key each reads it from.
    /// `user-profile` reads a member's id (`members[].memberId`, an applicant's `memberId`) as `id`.
    static let activityKeys: [String: String] = ["activity-detail": "id", "play-session": "activityId", "user-profile": "id"]

    /// The id of the team's group conversation. Nil when there is none, or when two different rows claim the team.
    public static func conversationID(teamID: Int, rows: [Row]) -> Int? {
        guard teamID > 0 else { return nil }
        let key = key(teamID: teamID)
        let ids = Set(rows.filter { $0.isGroup && $0.id > 0 && $0.key == key }.map(\.id))
        guard ids.count == 1 else { return nil }
        return ids.first
    }

    /// What `channel-chat` reads to open the team's real conversation.
    public static func params(conversationID: Int, teamID: Int, name: String) -> [String: String] {
        ["conversation": String(conversationID), "team": String(teamID), "name": name]
    }

    /// What a live page passes on to another lane's page: the three keys of `params(conversationID:teamID:name:)`
    /// for `channel-chat` with positive ids; the server's activity id for `activity-detail` (`id`) and `play-session`
    /// (`activityId`); a member's id for `user-profile` (`id`); nothing for any other page or key.
    public static func forwarded(pageID: String, params: [String: String]) -> [String: String] {
        if let key = activityKeys[pageID] {
            guard let id = params[key].flatMap({ Int($0) }), id > 0 else { return [:] }
            return [key: String(id)]
        }
        guard pageID == "channel-chat",
              let conversation = params["conversation"].flatMap({ Int($0) }), conversation > 0,
              let team = params["team"].flatMap({ Int($0) }), team > 0 else { return [:] }
        return Self.params(conversationID: conversation, teamID: team, name: params["name"] ?? "")
    }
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
    /// The app can show a team's group chat as a real conversation (the messages source is registered).
    var opensTeamChat: Bool { get }
    /// The server id of the team's group conversation, read fresh, for a team the viewer is still in.
    /// Fails with `L10TeamsDataMessage.offline`, `.notMember`, `.signedOut` or another message; never another chat.
    func teamConversationID(teamID: Int) async -> CheinLoad<Int>
    /// The leader disbands the team (`TeamAction.disband`). `.done` only on the server's acknowledgement.
    func disbandTeam(id: Int) async -> L10TeamWriteResult
    /// The leader switches 公开招募 (`TeamAction.changeJoinMode`). `.done` only on the server's acknowledgement.
    func setPublicRecruitment(teamID: Int, on: Bool) async -> L10TeamWriteResult
    /// `POST /api/team/applications {teamId}` for a team the viewer leads. Nil: the block is not offered here (no session
    /// lane, or the routes are not admitted for this market), and nothing is requested.
    func teamApplicants(teamID: Int) async -> CheinLoad<[L10TeamApplicantData]>?
    /// 同意 / 拒绝 one applicant (`api/team/command` action handle). `.done` only when the server says APPLIED.
    func handleApplicant(teamID: Int, memberID: Int, approve: Bool) async -> L10TeamWriteResult
    /// 举报队伍 can be sent here (signed in, `/api/team/report` admitted for this market). False: no entry.
    var reportsTeam: Bool { get }
    /// `POST /api/team/report {teamId, reason}`. `.done` only when the server accepted it.
    func reportTeam(id: Int, reason: String) async -> L10TeamWriteResult
}

public extension L10TeamsData {
    /// A source without leader writes: nothing is sent.
    func disbandTeam(id: Int) async -> L10TeamWriteResult { .notSent }
    func setPublicRecruitment(teamID: Int, on: Bool) async -> L10TeamWriteResult { .notSent }
    func teamApplicants(teamID: Int) async -> CheinLoad<[L10TeamApplicantData]>? { nil }
    func handleApplicant(teamID: Int, memberID: Int, approve: Bool) async -> L10TeamWriteResult { .notSent }
    var reportsTeam: Bool { false }
    func reportTeam(id: Int, reason: String) async -> L10TeamWriteResult { .notSent }
}

/// One open join request (`/api/team/applications` row: memberId, memberName, memberAvatar, applyMessage, appliedAt).
public struct L10TeamApplicantData: Sendable, Equatable, Identifiable {
    public let id: Int
    public let name: String
    public let avatar: URL?
    public let message: String?
    public let appliedAt: Date?

    public init(id: Int, name: String, avatar: URL?, message: String?, appliedAt: Date?) {
        self.id = id
        self.name = name
        self.avatar = L10LiveURL.accepted(avatar)
        self.message = message
        self.appliedAt = appliedAt
    }
}
