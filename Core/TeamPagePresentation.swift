import Foundation

/// Mini-program `pages/team/detail` and `pages/team/join` page facts, projected from the
/// existing coordinator state. Presentation only: no transport, no write, no persisted state.
/// Every visibility rule mirrors the source wxml; writes still go through `TeamAction.isAllowed`.
public enum TeamPageKind: Equatable, Sendable { case detail, invitation }

/// Source `cy-state-shell` facts for a page with no snapshot, or a banner when one is retained.
public struct TeamPageState: Equatable, Sendable {
    public enum Kind: Equatable, Sendable { case missingParameter, legacyLink, signIn, noPermission, network, unavailable, unconfigured, changed }
    public enum Action: Equatable, Sendable { case goBack, signIn, reload, none }
    public let kind: Kind
    public let titleKey: String
    public let detailKey: String
    public let action: Action
    public var actionKey: String? {
        switch action { case .goBack: return "team.page.goBack"; case .signIn: return "team.page.signIn"; case .reload: return "team.refresh"; case .none: return nil }
    }
}

/// Source join page bottom CTA: 查看队伍 / 接受邀请并加入 / 队伍已满 / 队伍已结束.
public enum TeamInvitationCTA: Equatable, Sendable {
    case openDetail, join, full, ended
    public var key: String {
        switch self { case .openDetail: return "team.page.openTeam"; case .join: return "team.join"; case .full: return "team.page.full"; case .ended: return "team.page.ended" }
    }
}

/// Share card payload for the `邀请队友` action on `pages/team/detail`.
public struct TeamInviteShareCardPayload: Equatable, Sendable {
    public let teamID: Int
    public let inviteCode: String
    public let title: String
    public let miniProgramPath: String
    public let canShareExternally: Bool

    public init(teamID: Int, inviteCode: String, title: String, canShareExternally: Bool = false) {
        self.teamID = teamID
        self.inviteCode = inviteCode
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        self.title = trimmed.isEmpty ? "一起出发的玩家队伍" : trimmed
        self.miniProgramPath = "/pages/team/join/index?code=\(inviteCode)"
        self.canShareExternally = canShareExternally
    }
}

public enum TeamPagePresentation {
    /// `team.status < 2` renders the live chip in the source.
    public static func statusIsLive(_ status: TeamStatus) -> Bool { status == .recruiting || status == .full }

    /// `{{team.joinMode == 2 ? '公开招募' : '仅邀请'}} · 组队与否不影响活动举行`. Unknown stays unknown.
    public static func modeKey(_ mode: TeamJoinMode) -> String { mode.key }

    /// Leader-only join-mode explanation under the 公开招募 switch.
    public static func joinModeHelpKey(_ mode: TeamJoinMode) -> String {
        switch mode {
        case .publicApplication: return "team.page.modeHelp.public"
        case .invitation: return "team.page.modeHelp.invitation"
        case .unknown: return "team.mode.unknown"
        }
    }

    /// Source detail action row (`team.status == 0`): 邀请队友 for everyone, 加入队伍 when not joined.
    public static func showsInviteEntry(_ detail: TeamDetail) -> Bool { detail.team.status == .recruiting }

    /// Builds the `邀请队友` share card payload when the team is recruiting and has a valid invite code.
    public static func inviteShareCard(_ detail: TeamDetail, canShareExternally: Bool = false) -> TeamInviteShareCardPayload? {
        guard showsInviteEntry(detail),
              let code = detail.team.inviteCode,
              TeamLookup.validInvite(code) else { return nil }
        return TeamInviteShareCardPayload(
            teamID: detail.team.id,
            inviteCode: code,
            title: detail.team.title,
            canShareExternally: canShareExternally
        )
    }

    /// The source routes a non-member to the join page with the team's own invite code.
    /// Membership must be an explicit `false`; an omitted fact never offers a join.
    public static func joinRouteCode(_ detail: TeamDetail) -> String? {
        guard detail.team.status == .recruiting, detail.joined == false,
              let code = detail.team.inviteCode, TeamLookup.validInvite(code) else { return nil }
        return code
    }
    /// 退出并移交队长 for the leader, 退出队伍 otherwise. Only the label differs; the action is the same.
    /// `team.leave` is the review-sheet title 查看退队确认; the page button is 退出队伍 (`context.rules.leaveTeam`).
    public static func leaveLabelKey(_ detail: TeamDetail) -> String {
        detail.leader == true ? "team.page.leaveAndTransfer" : "context.rules.leaveTeam"
    }
    /// 退队不会退款；如需退票，请在订单中单独处理。 shown to members only.
    public static func showsRefundNote(_ detail: TeamDetail) -> Bool { detail.joined == true }

    public static func invitationCTA(_ detail: TeamDetail) -> TeamInvitationCTA {
        if detail.joined == true { return .openDetail }
        switch detail.team.status {
        case .recruiting: return .join
        case .full: return .full
        default: return .ended
        }
    }

    /// Mirrors source `formatTime`: `M月D日 HH:mm`. A wall-clock server string without a zone is
    /// shown as written (the source parses it as device local and formats it back unchanged);
    /// an ISO value with an offset is shown in `displayZone`. Unparseable text is returned verbatim.
    public static func startText(_ raw: String?, chinese: Bool, displayZone: TimeZone = .current) -> String? {
        guard let raw = raw?.trimmingCharacters(in: .whitespacesAndNewlines), !raw.isEmpty else { return nil }
        let utc = TimeZone(identifier: "UTC")!
        var date: Date?
        var zone = utc
        if raw.contains("T") {
            let iso = ISO8601DateFormatter()
            iso.formatOptions = [.withInternetDateTime]
            date = iso.date(from: raw)
            if date == nil { iso.formatOptions = [.withInternetDateTime, .withFractionalSeconds]; date = iso.date(from: raw) }
            zone = displayZone
        } else {
            for pattern in ["yyyy-MM-dd HH:mm:ss", "yyyy-MM-dd HH:mm", "yyyy/MM/dd HH:mm:ss", "yyyy/MM/dd HH:mm"] {
                let parser = DateFormatter()
                parser.locale = Locale(identifier: "en_US_POSIX"); parser.timeZone = utc; parser.dateFormat = pattern
                if let value = parser.date(from: raw) { date = value; break }
            }
        }
        guard let date else { return raw }
        var calendar = Calendar(identifier: .gregorian); calendar.timeZone = zone
        let parts = calendar.dateComponents([.month, .day, .hour, .minute], from: date)
        guard let month = parts.month, let day = parts.day, let hour = parts.hour, let minute = parts.minute else { return raw }
        let clock = String(format: "%02d:%02d", hour, minute)
        if chinese { return "\(month)月\(day)日 \(clock)" }
        let names = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]
        return "\(names[month - 1]) \(day), \(clock)"
    }

    /// Full-page state when there is no snapshot. `legacyTeamID` is the old `?teamId=` join link.
    public static func blockingState(kind page: TeamPageKind, messageKey: String?, hasDetail: Bool, legacyTeamID: Bool = false, failure: TeamReadFailureKind? = nil, refused: Bool = false) -> TeamPageState? {
        guard !hasDetail, let messageKey else { return nil }
        // P0-8: a confirmed quit / disband retires the team; the page shows that result and returns, not an error.
        if TeamAction.confirmedKeys.contains(messageKey) { return nil }
        let join = page == .invitation
        switch messageKey {
        case "team.invalidLink":
            if join && legacyTeamID { return .init(kind: .legacyLink, titleKey: "team.page.legacyLink", detailKey: "team.page.legacyLink.detail", action: .goBack) }
            // MP detail onLoad with no teamId: title 队伍链接不完整, empty errorSub, 返回上一页.
            // MP join with no code: 邀请链接不完整 / 请从队长分享的邀请重新进入.
            return .init(kind: .missingParameter, titleKey: join ? "team.page.inviteIncomplete" : "team.page.linkIncomplete",
                         detailKey: join ? "team.page.inviteIncomplete.detail" : "", action: .goBack)
        case "team.signIn":
            return .init(kind: .signIn, titleKey: join ? "team.page.signInInvite" : "team.page.signInTeam",
                         detailKey: join ? "team.page.signInInvite.detail" : "team.page.signInTeam.detail", action: .signIn)
        case "team.unconfigured":
            return .init(kind: .unconfigured, titleKey: "team.unconfigured", detailKey: "team.writesDisabled", action: .none)
        case "team.changed":
            return .init(kind: .changed, titleKey: "team.changed", detailKey: "team.page.changed.detail", action: .goBack)
        default:
            // Source: a 403 keeps the 登录后查看… explanation with 重新加载; a transport failure is 网络没连上.
            if failure == .forbidden, !join {
                // MP team/detail: an auth-denied read is 当前队伍无法查看 (no sub line) with 重新加载.
                return .init(kind: .noPermission, titleKey: "g1tj.team.denied", detailKey: "", action: .reload)
            }
            if failure == .forbidden {
                return .init(kind: .noPermission, titleKey: join ? "team.page.signInInvite" : "team.page.signInTeam",
                             detailKey: join ? "team.page.signInInvite.detail" : "team.page.signInTeam.detail", action: .reload)
            }
            // G8-J (MP team/detail index.js:228-240, team/join index.js:158-168): a server refusal (not 401/403) is a
            // business answer, not a load failure: 无法查看这支队伍 / 邀请已失效 · 请让队长重新分享, with 返回上一页.
            if refused, failure != .network {
                return .init(kind: .missingParameter, titleKey: join ? "team.invite.unavailable" : "g8jj.team.refused",
                             detailKey: join ? "g8jj.team.reshare" : "", action: .goBack)
            }
            if failure == .network {
                return .init(kind: .network, titleKey: "team.page.offline", detailKey: "team.page.offline.detail", action: .reload)
            }
            return .init(kind: .unavailable, titleKey: join ? "team.page.inviteUnavailable" : "team.page.teamUnavailable",
                         detailKey: join ? "team.page.inviteUnavailable.detail" : "team.page.teamUnavailable.detail", action: .reload)
        }
    }

    /// Banner over a retained snapshot after a failed refresh (source `hasTeam` branch).
    public static func staleBanner(kind page: TeamPageKind, messageKey: String?, hasDetail: Bool) -> (title: String, detail: String)? {
        guard hasDetail, messageKey == "team.refreshFailed" else { return nil }
        return page == .invitation ? ("team.page.inviteStale", "team.page.inviteStale.detail") : ("team.page.teamStale", "team.page.teamStale.detail")
    }

    /// Source join page `cy-inline-error` 暂时无法加入 after a refused or unsent join. Its 重试加入 opens a
    /// fresh explicit review; nothing is resubmitted automatically. An unknown outcome never qualifies.
    public static func showsJoinRetry(_ writeState: TeamCoordinator.WriteState, page: TeamPageKind) -> Bool {
        page == .invitation && (writeState == .rejected || writeState == .notSent)
    }

    public static func loadingKey(_ page: TeamPageKind, hasDetail: Bool) -> String {
        if hasDetail { return page == .invitation ? "team.page.checkingInvite" : "team.loading" }
        return page == .invitation ? "team.page.readingInvite" : "team.page.loadingDetail"
    }

    /// Shown for a member count the server omitted. Never a hyphen, and never 0.
    public static let unknownMetricDisplay = "—"

    /// Missing joined count or capacity stays unknown. The glyph is an em dash, never a substituted 0.
    public static let unknownCountText = "—"

    /// MP ec6bda99 `pages/team/utils/member-count.wxs`: both known → `joined / max`; one known → that number alone;
    /// neither → nil and the 当前成员 cell is not drawn. A literal 0 stays "0"; a negative side counts as unknown.
    /// This does not invent a count from the roster.
    public static func memberCountText(joined: Int?, maximum: Int?) -> String? {
        let joined = joined.flatMap { $0 >= 0 ? $0 : nil }, maximum = maximum.flatMap { $0 >= 0 ? $0 : nil }
        switch (joined, maximum) {
        case let (j?, m?): return "\(j) / \(m)"
        case let (j?, nil): return "\(j)"
        case let (nil, m?): return "\(m)"
        case (nil, nil): return nil
        }
    }

    public static func memberCountText(_ team: OwnedTeam) -> String? {
        memberCountText(joined: team.joinedCount, maximum: team.maxMembers)
    }

    /// Detail-page phase from facts `TeamCoordinator` already holds.
    /// A refresh that still has a snapshot keeps that snapshot's phase.
    /// A failed read with no snapshot is `.error`. No snapshot and no failure is `.empty`.
    /// An omitted member count is `.unknown` even when the roster is empty.
    /// Writes stay on `TeamAction.isAllowed`; this phase does not open a route.
    public static func detailPhase(loading: Bool, detail: TeamDetail?, readFailed: Bool) -> TeamDetailPagePhase {
        if loading, detail == nil { return .loading }
        guard let detail else { return readFailed ? .error : .empty }
        // Both sides are needed for the phase to be known (unchanged); the header cell itself shows a lone known side.
        guard (detail.team.joinedCount ?? -1) >= 0, (detail.team.maxMembers ?? 0) > 0 else {
            return .unknown
        }
        if detail.members.isEmpty { return .empty }
        if readFailed { return .error }
        return .ready
    }

    /// Empty roster is a section fact. It does not rewrite a missing count as zero.
    public static func rosterIsEmpty(_ detail: TeamDetail) -> Bool { detail.members.isEmpty }

    /// Invitation shell. A retained snapshot stays ready while a refresh is in flight.
    /// Unknown member numbers stay on `.ready` and render through `memberCountText`.
    public static func invitationReadout(loading: Bool, detail: TeamDetail?, messageKey: String?, failure: TeamReadFailureKind?, legacyTeamID: Bool = false) -> TeamJoinPageReadout {
        if loading, detail == nil { return .loading }
        if let state = blockingState(kind: .invitation, messageKey: messageKey, hasDetail: detail != nil, legacyTeamID: legacyTeamID, failure: failure) {
            return .error(state)
        }
        return detail == nil ? .empty : .ready
    }
}

/// Body state for `pages/team/detail`. Unknown is the em dash above, not a zero.
public enum TeamDetailPagePhase: Equatable, Sendable {
    case loading, empty, error, unknown, ready
}

/// `pages/team/join/index` shell. Numeric unknown is not a shell case; see `unknownCountText`.
public enum TeamJoinPageReadout: Equatable, Sendable {
    case loading, empty, error(TeamPageState), ready
}
