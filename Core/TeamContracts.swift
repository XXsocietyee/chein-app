import Foundation

/// Owned teams are a membership domain. Never decode /nearby rows as this type.
public struct OwnedTeam: Decodable, Equatable, Identifiable {
    public let id: Int
    public let title: String
    public let status: TeamStatus
    public let joinedCount: Int?
    public let maxMembers: Int?
    public let ownerType: Int?
    public let ownerID: Int?
    public let expireTime: String?
    public let joinMode: TeamJoinMode
    public let inviteCode: String?
    /// From the viewer's own /api/team/my rows only; used to group 我带的队 exactly as the mini-program does.
    public let leaderMemberID: Int?
    /// Invitation preview (`/api/team/info` with a code, viewer not in the team): `team.activityId`. Nil when the server
    /// sends none (older servers), null, or no positive number.
    public let activityID: Int?
    enum CodingKeys: String, CodingKey { case id, teamId, title, status, joinedCount, maxMembers, ownerType, ownerId, expireTime, joinMode, inviteCode, leaderMemberId, activityId }
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let id = try c.teamInt(.id), alias = try c.teamInt(.teamId)
        guard let validID = id ?? alias, validID > 0, id == nil || alias == nil || id == alias else { throw TeamFailure.invalidContract }
        self.id = validID; title = try c.decodeIfPresent(String.self, forKey: .title) ?? ""
        status = TeamStatus(rawValue: try c.teamInt(.status) ?? -1) ?? .unknown
        joinedCount = try c.teamInt(.joinedCount); maxMembers = try c.teamInt(.maxMembers)
        guard joinedCount == nil || joinedCount! >= 0, maxMembers == nil || maxMembers! > 0 else { throw TeamFailure.invalidContract }
        ownerType = try c.teamInt(.ownerType); ownerID = try c.teamInt(.ownerId)
        expireTime = try c.decodeIfPresent(String.self, forKey: .expireTime)
        joinMode = TeamJoinMode(rawValue: try c.teamInt(.joinMode) ?? -1) ?? .unknown
        inviteCode = try c.decodeIfPresent(String.self, forKey: .inviteCode)?.trimmingCharacters(in: .whitespacesAndNewlines)
        let leader = try c.teamInt(.leaderMemberId)
        leaderMemberID = leader.flatMap { $0 > 0 ? $0 : nil }
        let activity: Int? = try? c.teamInt(.activityId)
        activityID = activity.flatMap { $0 > 0 ? $0 : nil }
    }
    public var ownerKey: TeamOwnerKey? {
        guard let ownerType, let ownerID, ownerType > 0, ownerID > 0 else { return nil }
        return .init(type: ownerType, id: ownerID)
    }
    public var walletEligible: Bool { [.recruiting, .full, .inProgress].contains(status) && ownerKey != nil }
}
public struct TeamOwnerKey: Hashable { public let type: Int; public let id: Int; public init(type: Int, id: Int) { self.type = type; self.id = id } }
public enum TeamStatus: Int, Codable, CaseIterable { case unknown = -1, recruiting = 0, full = 1, inProgress = 2, ended = 3, disbanded = 4
    public var key: String {
        switch self { case .unknown: return "team.status.unknown"; case .recruiting: return "team.status.recruiting"; case .full: return "team.status.full"; case .inProgress: return "team.status.inProgress"; case .ended: return "team.status.ended"; case .disbanded: return "team.status.disbanded" }
    }
}
public enum TeamJoinMode: Int, Codable { case unknown = -1, invitation = 1, publicApplication = 2
    public var key: String { switch self { case .unknown: return "team.mode.unknown"; case .invitation: return "team.mode.invitation"; case .publicApplication: return "team.mode.public" } }
}
public struct TeamMember: Decodable, Equatable, Identifiable {
    public let id: Int
    public let name: String
    public let role: Int?
    /// False on invitation previews: the source strips member ids for non-members (j4 F10).
    /// Such rows carry a negative local index as `id` and can never be a write target.
    public let identified: Bool
    /// MP `m.avatar`. Nil when the server omits it. An empty string stays empty.
    public let memberAvatar: String?
    public var isCaptain: Bool { role == 1 }
    enum CodingKeys: String, CodingKey { case memberId, memberName, role, avatar }
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let id = try c.teamInt(.memberId)
        guard id == nil || id! > 0 else { throw TeamFailure.invalidContract }
        self.id = id ?? 0; identified = id != nil
        name = try c.decodeIfPresent(String.self, forKey: .memberName) ?? ""; role = try c.teamInt(.role)
        memberAvatar = try c.decodeIfPresent(String.self, forKey: .avatar)
    }
    fileprivate init(preview: TeamMember, index: Int) {
        id = -(index + 1); name = preview.name; role = preview.role; identified = false; memberAvatar = preview.memberAvatar
    }
}
public struct TeamDetail: Decodable, Equatable {
    public let team: OwnedTeam
    public let members: [TeamMember]
    /// Missing membership/leadership facts remain unknown, never guessed from a list.
    public let joined: Bool?
    public let leader: Bool?
    /// U06-01 B6 projections. Absent or malformed sections stay nil (unknown), never zero.
    public let seats: TeamSeatFacts?
    public let invite: TeamInviteFacts?
    public let viewer: TeamViewerFacts?
    /// OWN-U06-02. The viewer's own role facts from the team read. Nil when the server did not send them.
    public let roleFacts: TeamPlayRoleFacts?
    /// OWN-U06-04. Organizer and shared-result facts. Nil when the server did not send them.
    public let sharedOutcome: TeamSharedOutcome?
    /// Members and the leader only: the session the team plays. Nil when the key is missing (older servers, invitees),
    /// null, or not an object.
    public let session: TeamSessionFacts?
    enum CodingKeys: String, CodingKey { case team, members, joined, leader, seats, invite, viewer, roleFacts, sharedOutcome, session }
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        if c.contains(.team) { team = try c.decode(OwnedTeam.self, forKey: .team) }
        else { team = try OwnedTeam(from: decoder) } // Source invitation page supports flat data.
        joined = try c.decodeIfPresent(Bool.self, forKey: .joined)
        leader = try c.decodeIfPresent(Bool.self, forKey: .leader)
        guard leader != true || joined == true else { throw TeamFailure.invalidContract }
        let rows = try c.decodeIfPresent([TeamMember].self, forKey: .members) ?? []
        // A member must see ids; only a non-member invitation preview may omit them, and then all of them.
        if rows.contains(where: { !$0.identified }) {
            guard joined != true, rows.allSatisfy({ !$0.identified }) else { throw TeamFailure.invalidContract }
            members = rows.enumerated().map { TeamMember(preview: $0.element, index: $0.offset) }
        } else { members = rows }
        guard Set(members.map(\.id)).count == members.count else { throw TeamFailure.invalidContract }
        seats = try? c.decodeIfPresent(TeamSeatFacts.self, forKey: .seats)
        invite = try? c.decodeIfPresent(TeamInviteFacts.self, forKey: .invite)
        viewer = try? c.decodeIfPresent(TeamViewerFacts.self, forKey: .viewer)
        roleFacts = try? c.decodeIfPresent(TeamPlayRoleFacts.self, forKey: .roleFacts)
        sharedOutcome = try? c.decodeIfPresent(TeamSharedOutcome.self, forKey: .sharedOutcome)
        session = try? c.decodeIfPresent(TeamSessionFacts.self, forKey: .session)
    }
}
/// `/api/team/info` `session`: `{ activityId, name, startDate, placeName }`. Every field may be null; `startDate` has the
/// format and time zone of `/api/team/nearby` (`yyyy-MM-dd HH:mm:ss`). A field of the wrong type is left out.
public struct TeamSessionFacts: Decodable, Equatable {
    public let activityID: Int?
    public let name: String?
    public let startDate: NearbyServerTime?
    public let placeName: String?
    /// Optional (us-event-timezone-20261224): `timezone` and `startAtUtc`; nil when absent (keep today's text).
    public let timezone: String?
    public let startAtUtc: String?
    enum CodingKeys: String, CodingKey { case activityId, name, startDate, placeName, timezone, startAtUtc }
    public init(activityID: Int?, name: String?, startDate: NearbyServerTime?, placeName: String?,
                timezone: String? = nil, startAtUtc: String? = nil) {
        self.activityID = activityID; self.name = name; self.startDate = startDate; self.placeName = placeName
        self.timezone = timezone; self.startAtUtc = startAtUtc
    }
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let id: Int? = try? c.teamInt(.activityId)
        activityID = id.flatMap { $0 > 0 ? $0 : nil }
        name = Self.text(c, .name)
        placeName = Self.text(c, .placeName)
        startDate = try? c.decodeIfPresent(NearbyServerTime.self, forKey: .startDate)
        timezone = Self.text(c, .timezone)
        startAtUtc = Self.text(c, .startAtUtc)
    }
    private static func text(_ c: KeyedDecodingContainer<CodingKeys>, _ key: CodingKeys) -> String? {
        let raw: String? = try? c.decodeIfPresent(String.self, forKey: key)
        let trimmed: String = raw?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return trimmed.isEmpty ? nil : trimmed
    }
}
public enum TeamLookup: Equatable {
    case id(Int), invitation(String)
    public var isValid: Bool {
        switch self { case .id(let id): return id > 0; case .invitation(let code): return Self.validInvite(code) }
    }
    /// The source invitation page trims surrounding whitespace for reads and joins.
    /// Validate the original first: normalization must not turn an invalid code into a valid one.
    public var normalized: TeamLookup? {
        guard isValid else { return nil }
        switch self {
        case .id: return self
        case .invitation(let code): return .invitation(code.trimmingCharacters(in: .whitespacesAndNewlines))
        }
    }
    public static func validInvite(_ code: String) -> Bool { !code.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && code.rangeOfCharacter(from: .controlCharacters) == nil }
}
public struct TeamCreationContext: Equatable {
    public let ownerID: Int
    public let title: String
    public let registrationStatus: Int
    public let teamMode: Int
    public let maxMembers: Int?
    /// Supply only from the current account's activity registration read, never a route ID alone.
    public init(ownerID: Int, title: String, registrationStatus: Int, teamMode: Int, maxMembers: Int?) {
        self.ownerID = ownerID; self.title = title; self.registrationStatus = registrationStatus; self.teamMode = teamMode; self.maxMembers = maxMembers
    }
    public var eligible: Bool { ownerID > 0 && registrationStatus == 2 && teamMode == 2 }
    public var sizes: [Int] { Array(2...max(2, min(4, maxMembers ?? 4))) }
}
public enum TeamAction: Equatable {
    case create(context: TeamCreationContext, size: Int, inviteOnly: Bool)
    case join(teamID: Int, inviteCode: String)
    case leave(teamID: Int)
    case remove(teamID: Int, memberID: Int)
    case disband(teamID: Int)
    case changeJoinMode(teamID: Int, mode: TeamJoinMode)
    public var requestedJoinMode: TeamJoinMode? {
        if case .changeJoinMode(_, let mode) = self { return mode }; return nil
    }
    public var key: String {
        switch self { case .create: return "team.create"; case .join: return "team.join"; case .leave: return "team.leave"; case .remove: return "team.remove"; case .disband: return "team.disband"; case .changeJoinMode: return "team.mode.title" }
    }
    public var consequenceKey: String {
        switch self { case .create: return "team.create.consequence"; case .join: return "team.join.consequence"; case .leave: return "team.leave.consequence"; case .remove: return "team.remove.consequence"; case .disband: return "team.disband.consequence"; case .changeJoinMode: return "team.mode.title" }
    }
    /// P0-8: the server's success copy for each confirmed write (`ApiPlayTeamController`: 已加入队伍 / 已退出队伍 /
    /// 成员已移出 / 队伍已解散 / 组队方式已更新). Create keeps the generic acknowledgement.
    public var confirmedKey: String? {
        switch self {
        case .create: return nil
        case .join: return "team.done.join"
        case .leave: return "team.done.leave"
        case .remove: return "team.done.remove"
        case .disband: return "team.done.disband"
        case .changeJoinMode: return "team.done.joinMode"
        }
    }
    public static let confirmedKeys: Set<String> = ["team.done.join", "team.done.leave", "team.done.remove", "team.done.disband", "team.done.joinMode"]
    public var targetKey: String {
        switch self { case .create(let c, _, _): return "activity-\(c.ownerID)"; case .join(let id, _), .leave(let id), .remove(let id, _), .disband(let id), .changeJoinMode(let id, _): return "team-\(id)" }
    }
    public var teamID: Int? {
        switch self { case .create: return nil; case .join(let id, _), .leave(let id), .remove(let id, _), .disband(let id), .changeJoinMode(let id, _): return id }
    }
    public var lookup: TeamLookup? {
        switch self { case .create: return nil; case .join(_, let code): return .invitation(code); default: return teamID.map(TeamLookup.id) }
    }
    public func isAllowed(detail: TeamDetail?) -> Bool {
        if case .create(let context, let size, _) = self { return context.eligible && context.sizes.contains(size) }
        guard let detail, detail.team.id == teamID else { return false }
        switch self {
        case .join(_, let code): return TeamLookup.validInvite(code) && detail.joined == false && detail.team.status == .recruiting && (detail.team.inviteCode == nil || detail.team.inviteCode == code)
        case .leave: return detail.joined == true && [.recruiting, .full].contains(detail.team.status)
        case .disband: return detail.leader == true && detail.joined == true && [.recruiting, .full].contains(detail.team.status)
        case .remove(_, let memberID): return detail.leader == true && [.recruiting, .full].contains(detail.team.status) && detail.members.contains { $0.id == memberID && $0.identified && $0.role == 0 }
        case .changeJoinMode(_, let mode):
            return detail.joined == true && detail.leader == true && detail.team.status == .recruiting
                && detail.team.joinMode != .unknown && mode != .unknown && mode != detail.team.joinMode
        case .create: return false
        }
    }
}
/// Source-only payload description. It has no URL, token, dispatch, retry or payment behavior.
public struct TeamWriteContract: Equatable {
    public enum Value: Equatable { case integer(Int), text(String) }
    public let path: String
    public let fields: [String: Value]
    public init(_ action: TeamAction) throws {
        switch action {
        case .create(let c, let size, let inviteOnly):
            guard c.eligible, c.sizes.contains(size) else { throw TeamFailure.invalidRequest }
            path = "/api/team/create"; var body: [String: Value] = ["ownerType": .integer(2), "ownerId": .integer(c.ownerID), "maxMembers": .integer(size)]
            if inviteOnly { body["joinMode"] = .integer(1) }; fields = body
        case .join(let id, let code):
            guard id > 0, TeamLookup.validInvite(code) else { throw TeamFailure.invalidRequest }
            path = "/api/team/join"; fields = ["inviteCode": .text(code.trimmingCharacters(in: .whitespacesAndNewlines))]
        case .leave(let id): guard id > 0 else { throw TeamFailure.invalidRequest }; path = "/api/team/quit"; fields = ["teamId": .integer(id)]
        case .remove(let id, let member): guard id > 0, member > 0 else { throw TeamFailure.invalidRequest }; path = "/api/team/kick"; fields = ["teamId": .integer(id), "memberId": .integer(member)]
        case .disband(let id): guard id > 0 else { throw TeamFailure.invalidRequest }; path = "/api/team/disband"; fields = ["teamId": .integer(id)]
        case .changeJoinMode(let id, let mode):
            guard id > 0, mode == .invitation || mode == .publicApplication else { throw TeamFailure.invalidRequest }
            path = "/api/team/join-mode"; fields = ["teamId": .integer(id), "joinMode": .integer(mode.rawValue)]
        }
    }
}
public enum TeamFailure: Error, Equatable { case invalidRequest, invalidContract, unavailable, unauthorized, notConfigured, rejected(Int), persistence, stale }
private extension KeyedDecodingContainer {
    func teamInt(_ key: Key) throws -> Int? {
        guard contains(key), try !decodeNil(forKey: key) else { return nil }
        if let value = try? decode(Int.self, forKey: key) { return value }
        if let string = try? decode(String.self, forKey: key), let value = Int(string) { return value }
        throw TeamFailure.invalidContract
    }
}
