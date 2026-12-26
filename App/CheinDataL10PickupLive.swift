import Foundation
import CheinDesign
import CheinRoute
import L10Teams

/// Live 找队友 (pick-up teams) for the L10 lane over Core `ClubLoopClient`, behind the `pickupTeams` switch.
/// Join retries after an unknown outcome reuse the same `requestId` (kept by the client per team).
@MainActor final class L10PickupLive: L10PickupData {
    private let flags: ClubLoopFlags
    private let client: ClubLoopClient

    init(session: AppSession, flags: ClubLoopFlags) {
        self.flags = flags
        self.client = ClubLoopFlags.client(session: session, flags: flags)
    }

    func isOn() async -> Bool { await flags.isOn(.pickupTeams) }

    func pickupBoard(activityID: Int) async -> CheinLoad<L10PickupBoard> {
        do {
            let list = try await client.pickupTeams(activityID: activityID)
            let teams = list.teams.map { team in
                L10PickupBoardTeam(id: team.teamId, title: team.title ?? "", joinedCount: team.joinedCount,
                              maxMembers: min(team.maxMembers, L10PickupRule.memberRange.upperBound),
                              full: team.full ?? (team.joinedCount >= team.maxMembers), mine: team.mine == true,
                              members: (team.members ?? []).map {
                                  L10PickupMember(name: $0.nickname ?? "", avatarURL: $0.avatar ?? "", verified: $0.verified == true,
                                                  leader: $0.leader == true)
                              },
                              canJoin: team.canJoin == true, joinBlockers: team.joinBlockers ?? [])
            }
            return .loaded(L10PickupBoard(activityID: list.activity.activityId, activityName: list.activity.name ?? "",
                                          startsAt: list.activity.startAt.map(ClubLoopTime.date(epochMs:)),
                                          dissolvesAt: list.activity.dissolveAt.map(ClubLoopTime.date(epochMs:)),
                                          recruitOpen: list.activity.recruitOpen, hasTicket: list.viewer.hasTicket,
                                          verified: list.viewer.verified, myTeamID: list.viewer.myTeamId,
                                          canCreate: list.viewer.canCreate == true,
                                          maxMembers: L10PickupRule.clampedMax(list.maxMembersLimit), teams: teams))
        } catch {
            switch ClubLoopMapping.failure(error) {
            case .featureOff, .notConfigured, .productionRefused: return .failed(message: L10PickupFail.off)
            case .signedOut: return .failed(message: L10PickupFail.signedOut)
            default: return .failed(message: L10PickupFail.offline)
            }
        }
    }

    func createPickupTeam(activityID: Int, maxMembers: Int, title: String?) async -> L10PickupWrite {
        guard L10PickupRule.memberRange.contains(maxMembers) else {
            return .notSent(message: CheinCopy(zh: "找队友队伍人数须为 2–4 人", en: "Pick-up teams hold 2–4 people"))
        }
        do {
            let created = try await client.createPickupTeam(activityID: activityID, maxMembers: maxMembers, title: title)
            return .done(teamID: created.teamId, inviteCode: created.inviteCode, alreadyJoined: false)
        } catch {
            return Self.write(ClubLoopMapping.failure(error))
        }
    }

    func joinPickupTeam(teamID: Int) async -> L10PickupWrite {
        do {
            let joined = try await client.joinPickupTeam(teamID: teamID)
            return .done(teamID: joined.teamId, inviteCode: nil, alreadyJoined: joined.alreadyJoined == true)
        } catch {
            return Self.write(ClubLoopMapping.failure(error))
        }
    }

    private static func write(_ failure: ClubLoopFailure) -> L10PickupWrite {
        switch failure {
        case .featureOff: return .off
        case .signedOut: return .signedOut
        case .rejected(_, let reason, _, _): return .rejected(code: reason, message: ClubLoopMapping.copy(failure))
        case .unknown, .offline, .malformed: return .unknown(message: ClubLoopMapping.copy(failure))
        case .notConfigured, .productionRefused, .invalidInput: return .notSent(message: ClubLoopMapping.copy(failure))
        }
    }
}

@MainActor
enum L10PickupLiveRegistration {
    static func register(_ session: AppSession, flags: ClubLoopFlags) {
        CheinData.register(L10PickupData.self, L10PickupLive(session: session, flags: flags))
        // 项目 console for a club's owner and leaders (`L10ThemeConsoleData`, below).
        CheinData.register(L10ThemeConsoleData.self, L10ThemeConsoleLive(session: session))
    }
}

// MARK: - 项目 console (L10 `L10ThemeConsoleData`)

/// The live 项目 console over the same governance reads the old console (`ClubGovernanceReadView`, topic overview)
/// used: the club access check, the theme with its sessions, the manage stats and the sign-up trend by day.
/// Reads only; prices, settlement, payout, pin and settings stay out.
@MainActor final class L10ThemeConsoleLive: L10ThemeConsoleData {
    private weak var session: AppSession?

    init(session: AppSession) {
        self.session = session
    }

    /// The China host only (a US build has none), with a configured governance reader.
    var themeConsoleAvailable: Bool {
        guard let session else { return false }
        return RegionalLaunchConfiguration.storefrontMarket == .china && session.clubGovernanceAccess.isConfigured
    }

    var themeConsoleAccount: String? {
        guard let identity: ClubReadIdentity = session?.clubGovernanceAccess.identity,
              let accountID: Int = identity.accountID, accountID > 0 else { return nil }
        return "\(accountID)|\(identity.epoch)"
    }

    func themeConsole(clubID: Int, topicID: Int) async -> L10ThemeConsoleResult {
        guard let session, clubID > 0, topicID > 0 else { return .failed(offline: false) }
        let access: ClubGovernanceSessionAccess = session.clubGovernanceAccess
        guard let identity: ClubReadIdentity = access.identity, identity.isSignedIn else { return .refused }
        let scope: ClubGovernanceScope = ClubGovernanceScope(clubID: clubID, topicID: topicID)
        do {
            let overview: ClubGovernanceSnapshot = try await access.read(.topicOverview, scope: scope, options: [:])
            // Leaders only: the club's activity managers, or a session role on this theme (the old console's audience).
            guard let permissions: ClubGovernancePermissions = overview.permissions,
                  Self.leads(permissions, scope: scope) else { return .refused }
            let stats: ClubGovernanceSnapshot = try await access.read(.topicStats, scope: scope, options: [:])
            guard access.identity == identity else { return .failed(offline: false) }
            return .loaded(Self.console(topicID: topicID, overview: overview.value, stats: stats.value))
        } catch {
            return Self.consoleFailure(error)
        }
    }

    func themeSignupTrend(clubID: Int, topicID: Int) async -> L10ThemeTrendResult {
        guard let session, topicID > 0 else { return .unavailable }
        let access: ClubGovernanceSessionAccess = session.clubGovernanceAccess
        guard let identity: ClubReadIdentity = access.identity, identity.isSignedIn else { return .refused }
        do {
            let trend: ClubParticipationTrend = try await access.readParticipationTrend(topicID: topicID, check: {})
            guard access.identity == identity, trend.topicID == topicID else { return .failed(offline: false) }
            return .loaded(trend.rows.map { (row: ClubParticipationTrend.Row) -> L10TrendDay in
                L10TrendDay(date: row.date, count: row.count)
            })
        } catch {
            if error is ClubParticipationTrendDenied { return .refused }
            if let failure = error as? ClubGovernanceFailure {
                switch failure {
                case .notConfigured: return .unavailable
                case .forbidden, .signedOut: return .refused
                default: return .failed(offline: false)
                }
            }
            return .failed(offline: error is URLError)
        }
    }

    // MARK: mapping

    private static func leads(_ permissions: ClubGovernancePermissions, scope: ClubGovernanceScope) -> Bool {
        if permissions.allows("club:activity:read", scope: scope) { return true }
        return permissions.eventAccesses.contains { (access: ClubGovernanceValue) -> Bool in
            access["topicId"].int == scope.topicID
        }
    }

    private static func console(topicID: Int, overview: ClubGovernanceValue, stats: ClubGovernanceValue) -> L10ThemeConsole {
        let rawName: String = overview["name"].string ?? overview["title"].string ?? ""
        let timezone: String? = overview["timezone"].string
        let rows: [ClubGovernanceValue] = overview["activityList"].array ?? []
        let sessions: [L10ThemeSession] = rows.compactMap { (row: ClubGovernanceValue) -> L10ThemeSession? in
            guard let id: Int = row["id"].int, id > 0 else { return nil }
            // The start at the session's place, as the old 接下来 list showed it.
            let start: (date: String?, time: String?) = ClubTopicPlaceTime.start(
                date: row["startDate"].string, time: row["startTime"].string, timezone: timezone)
            let split: (date: String?, time: String?) = Self.split(start)
            return L10ThemeSession(id: id, name: row["name"].string ?? "", date: split.date, time: split.time,
                                   place: row["addressName"].string?.trimmingCharacters(in: .whitespacesAndNewlines) ?? "")
        }
        let numbers: L10ThemeNumbers = L10ThemeNumbers(
            stops: Self.count(stats["nodeCount"]),
            waitingCheckin: Self.count(stats["pendingVerifyCount"]),
            checkedByMe: Self.count(stats["verifiedByMeCount"]))
        return L10ThemeConsole(topicID: topicID, name: rawName.trimmingCharacters(in: .whitespacesAndNewlines),
                               numbers: numbers, sessions: sessions)
    }

    /// `ClubTopicPlaceTime.start` gives either the two parts or one `yyyy-MM-dd HH:mm` text: always two parts here.
    private static func split(_ start: (date: String?, time: String?)) -> (date: String?, time: String?) {
        guard start.time == nil, let text: String = start.date, text.count >= 16 else { return start }
        return (String(text.prefix(10)), String(text.dropFirst(11).prefix(5)))
    }

    /// A whole count of zero or more, or nil (never a guessed 0).
    private static func count(_ value: ClubGovernanceValue) -> Int? {
        guard let number: Double = value.number, number.isFinite, number >= 0,
              number <= 9_007_199_254_740_991, let whole = Int(exactly: number) else { return nil }
        return whole
    }

    private static func consoleFailure(_ error: Error) -> L10ThemeConsoleResult {
        if error is URLError { return .failed(offline: true) }
        if let failure = error as? ClubGovernanceFailure, failure == .forbidden || failure == .signedOut { return .refused }
        if let api = error as? APIError, api == .unauthorized { return .refused }
        return .failed(offline: false)
    }
}
