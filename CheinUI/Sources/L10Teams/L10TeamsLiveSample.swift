#if DEBUG
import CheinAssets
import CheinRoute
import Foundation
import SwiftUI

/// `<page>@live` picture states (CheinHost and previews only, never in Release): the live views the released app draws
/// for 我的队伍, 加入队伍, 发起组队, 队伍详情 and 找队友, fed by scripted answers that read like a real account's.
/// The pattern is `channel@live` (L01Frame/U3ChannelLiveSample.swift).
enum L10TeamsLiveSample {
    /// The page for `<id>@live`; nil when the page has no live view of its own.
    /// `live` (signed in), `live-guest` (signed out, 我的) and `live-guest-nearby` (signed out, 附近招募).
    @MainActor @ViewBuilder
    static func page(_ id: String, state: String = "live") -> some View {
        let guest: Bool = state.hasPrefix("live-guest")
        let data: L10TeamsData = guest ? L10TeamsLiveScript.guest : L10TeamsLiveScript.shared
        switch id {
        case "my-teams": MyTeamsView(state: state == "live-guest-nearby" ? "nearby-loading" : "loading", live: data)
        case "team-join": MyTeamsView(state: "loading", live: data, inviteCode: L10TeamsLiveScript.inviteCode)
        case "team-create": TeamCreateLiveView(live: data)
        case "team-detail": TeamDetailLiveView(teamID: L10TeamsLiveScript.ledTeam, live: data)
        case "pickup-teams": PickupTeamsView(state: "loading", live: data, hosted: true)
        default: EmptyView()
        }
    }

    static let pages: Set<String> = ["my-teams", "team-join", "team-create", "team-detail", "pickup-teams"]
    /// The scripted states: every page has `live`; 我的队伍 and 加入队伍 also draw the signed-out account.
    static func has(_ id: String, state: String) -> Bool {
        guard pages.contains(id) else { return false }
        switch state {
        case "live": return true
        case "live-guest", "live-guest-nearby": return id == "my-teams" || id == "team-join"
        default: return false
        }
    }
}

@MainActor
private final class L10TeamsLiveScript: L10TeamsData {
    static let shared = L10TeamsLiveScript(signedIn: true)
    /// The signed-out account: every read answers as the app's source does without a sign-in.
    static let guest = L10TeamsLiveScript(signedIn: false)
    static let ledTeam = 3108
    static let inviteCode = "K7Q2MX"

    let isSignedIn: Bool
    let opensTeamChat = false

    /// The session the nearby teams play: 外滩夜行, the day after tomorrow at 19:30 China time.
    static let session = "外滩夜行"
    static let start: Date? = shanghai(days: 2, hour: 19, minute: 30)

    /// `days` from today at `hour:minute`, Asia/Shanghai: the scripted answers carry the zone the server writes in.
    static func shanghai(days: Int, hour: Int, minute: Int) -> Date? {
        let calendar: Calendar = CheinZone.calendar(CheinZone.beijing)
        guard let day = calendar.date(byAdding: .day, value: days, to: Date()) else { return nil }
        return calendar.date(bySettingHour: hour, minute: minute, second: 0, of: day)
    }

    /// A bundled picture standing in for a server address (DEBUG only; `L10LiveURL` takes file addresses there).
    static func picture(_ path: String) -> URL? { CheinVendorFile.url(path) }

    init(signedIn: Bool) {
        isSignedIn = signedIn
    }

    func myTeams() async -> CheinLoad<[L10TeamRowData]> {
        await pause()
        guard isSignedIn else { return .failed(message: L10TeamsDataMessage.signedOut) }
        return .loaded([
            // As the adapter maps /api/team/my: no line of its own, the start (China time) for 10/20 10:00 开始.
            L10TeamRowData(id: Self.ledTeam, group: .lead, title: "探索者的队伍", subtitle: "",
                           joinedCount: 2, maxMembers: 4, pendingApplicants: 2, applicantsUnread: false,
                           start: Self.shanghai(days: 2, hour: 19, minute: 30)),
            L10TeamRowData(id: 2954, group: .ok, title: "苏州河慢走组", subtitle: "",
                           joinedCount: 3, maxMembers: 3, pendingApplicants: nil, applicantsUnread: false,
                           start: Self.shanghai(days: 3, hour: 14, minute: 0)),
            // Applications: the session's name, the leader's picture; one without a session or a picture.
            L10TeamRowData(id: 3011, group: .wait, title: "老码头集合", subtitle: "苏州河夜航",
                           joinedCount: 2, maxMembers: 4, pendingApplicants: nil, applicantsUnread: false, leaderName: "周一一",
                           leaderAvatar: Self.picture("clubs-b/memoji-3.webp")),
            L10TeamRowData(id: 3012, group: .wait, title: "江边集合", subtitle: "",
                           joinedCount: 1, maxMembers: 4, pendingApplicants: nil, applicantsUnread: false, leaderName: "")
        ])
    }

    func nearbyTeams() async -> CheinLoad<[L10NearbyTeamData]> {
        await pause()
        guard isSignedIn else { return .failed(message: L10TeamsDataMessage.nearbySignedOut) }
        return .loaded([
            L10NearbyTeamData(id: 3120, title: "慢慢走拍照队", leaderName: "小鹿", joinedCount: 2, maxMembers: 4,
                              distanceMeters: 320, applied: false, canApply: true, activityID: 1207, activityName: Self.session, start: Self.start,
                              leaderAvatar: Self.picture("clubs-b/memoji-1.webp")),
            L10NearbyTeamData(id: 3121, title: "冲榜小分队", leaderName: "Leo", joinedCount: 3, maxMembers: 4,
                              distanceMeters: 450, applied: true, canApply: false, activityID: 1207, activityName: Self.session, start: Self.start,
                              leaderAvatar: Self.picture("clubs-b/memoji-2.webp")),
            L10NearbyTeamData(id: 3122, title: "下班顺路组", leaderName: "豆豆", joinedCount: 2, maxMembers: 3,
                              distanceMeters: 600, applied: false, canApply: false, needsTicket: true, activityID: 1207, activityName: Self.session, start: Self.start),
            L10NearbyTeamData(id: 3123, title: "就两个人", leaderName: "", joinedCount: 1, maxMembers: 2,
                              distanceMeters: 780, applied: false, canApply: true, activityID: 1207, activityName: Self.session, start: Self.start),
            L10NearbyTeamData(id: 3124, title: "外滩集合", leaderName: "Momo", joinedCount: 4, maxMembers: 4,
                              distanceMeters: 1240, applied: false, canApply: false, activityID: 1207, activityName: Self.session, start: Self.start),
            // A row without a count: never drawn as 0 or as seats left.
            L10NearbyTeamData(id: 3125, title: "苏河夜跑", leaderName: "林夏", joinedCount: nil, maxMembers: 4,
                              distanceMeters: 1600, applied: false, canApply: true, activityID: 1207, activityName: Self.session, start: Self.start)
        ])
    }

    func applyToNearbyTeam(id: Int) async -> L10TeamWriteResult { await pause(); return .done }
    func withdrawApplication(teamID: Int) async -> L10TeamWriteResult { await pause(); return .done }

    func lookUpInvite(code: String) async -> L10InviteLookupResult {
        await pause()
        guard isSignedIn else { return .signedOut }
        guard code.uppercased() == Self.inviteCode else { return .wrongCode(message: nil) }
        // As the adapter maps /api/team/info by code: an expiry time (no text), the members with a picture and one without.
        return .found(L10InvitePreviewData(teamID: 3130, code: Self.inviteCode, title: "三队 · 苏河", joinedCount: 2, maxMembers: 4,
                                           publicRecruitment: false, inviteExpiresText: nil, status: .open,
                                           ticketRequired: false, expired: false, activityID: 1207,
                                           inviteExpires: Date(timeIntervalSinceNow: 23 * 3600 + 600),
                                           members: [L10InviteMemberData(name: "林夏", avatar: Self.picture("clubs-b/memoji-1.webp")),
                                                     L10InviteMemberData(name: "周一一", avatar: nil)]))
    }

    func joinTeam(teamID: Int, code: String) async -> L10TeamJoinResult { await pause(); return .joined(teamID: teamID) }

    func teamRegistrations() async -> CheinLoad<[L10TeamRegistrationData]> {
        await pause()
        return .loaded([
            // As the adapter maps an order: the MP text and the start read as China time.
            L10TeamRegistrationData(id: 88_412, activityID: 1207, title: "外滩夜行 · 霓虹拾光", subtitle: "12/26 19:30 · 标准单人票",
                                    started: false, start: "12/26 19:30", startsAt: Self.shanghai(days: 2, hour: 19, minute: 30)),
            L10TeamRegistrationData(id: 88_377, activityID: 1188, title: "苏州河摄影漫步", subtitle: "12/27 14:00 · 双人票",
                                    started: false, start: "12/27 14:00", startsAt: Self.shanghai(days: 3, hour: 14, minute: 0))
        ])
    }

    func teamCreation(_ registration: L10TeamRegistrationData) async -> L10TeamCreationLoad { await pause(); return .ready(sizes: [2, 3, 4]) }

    func createTeam(_ registration: L10TeamRegistrationData, size: Int, inviteOnly: Bool) async -> L10TeamCreateResult {
        await pause()
        return .created(teamID: 3140, inviteCode: "R4N8TB", title: "探索者的队伍")
    }

    func team(id: Int) async -> CheinLoad<L10TeamDetailData> {
        await pause()
        return .loaded(L10TeamDetailData(
            id: id, title: "探索者的队伍", joinedCount: 3, maxMembers: 4, inviteCode: "R4N8TB",
            // As the adapter maps /api/team/info: the captain is me when I lead; pictures from the server, one member
            // without a picture or a name.
            members: [
                L10TeamMemberData(id: 501, name: "探索者", captain: true, isMe: true, avatar: Self.picture("avatar.jpg")),
                L10TeamMemberData(id: 502, name: "林夏", captain: false, avatar: Self.picture("clubs-b/memoji-1.webp")),
                L10TeamMemberData(id: 503, name: "", captain: false)
            ],
            leader: true, canLeave: true, phase: .recruiting, publicRecruitment: true,
            validTickets: 3, pendingApplications: 2, canDisband: true, canChangeJoinMode: true, activityID: 1207,
            session: L10TeamSessionData(activityID: 1207, name: "外滩夜行 · 霓虹拾光", start: Self.start, placeName: "外滩源"),
            inviteExpires: Self.shanghai(days: 3, hour: 23, minute: 0)
        ))
    }

    func leaveTeam(id: Int) async -> L10TeamWriteResult { await pause(); return .done }
    func teamConversationID(teamID: Int) async -> CheinLoad<Int> { .failed(message: L10TeamsDataMessage.notMember) }
    func disbandTeam(id: Int) async -> L10TeamWriteResult { await pause(); return .done }
    func setPublicRecruitment(teamID: Int, on: Bool) async -> L10TeamWriteResult { await pause(); return .done }

    func teamApplicants(teamID: Int) async -> CheinLoad<[L10TeamApplicantData]>? {
        await pause()
        return .loaded([
            L10TeamApplicantData(id: 611, name: "阿柚", avatar: Self.picture("clubs-b/memoji-2.webp"), message: "我一个人，想找队伍一起走",
                                 appliedAt: Date(timeIntervalSinceNow: -12 * 60)),
            L10TeamApplicantData(id: 612, name: "周一一", avatar: nil, message: nil,
                                 appliedAt: Date(timeIntervalSinceNow: -2 * 3600))
        ])
    }

    func handleApplicant(teamID: Int, memberID: Int, approve: Bool) async -> L10TeamWriteResult { await pause(); return .done }
    var reportsTeam: Bool { true }
    func reportTeam(id: Int, reason: String) async -> L10TeamWriteResult { await pause(); return .done }

    /// A short wait, so the pictures show the loaded page after the page's own loading state.
    private func pause() async { try? await Task.sleep(nanoseconds: 250_000_000) }
}

#Preview("my-teams live") { L10TeamsRoot(pageID: "my-teams", state: "live") }
#Preview("team-detail live") { L10TeamsRoot(pageID: "team-detail", state: "live") }
#Preview("pickup-teams live") { L10TeamsRoot(pageID: "pickup-teams", state: "live") }
#endif
