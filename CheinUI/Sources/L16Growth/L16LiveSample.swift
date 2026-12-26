#if DEBUG
import CheinRoute
import Foundation

/// `<page>@live` in CheinHost (growth, badges, leaderboard, report, report-list, complaint, invite, character, report-detail): the pages' REAL
/// live view, fed by scripted answers that arrive late (0.8 s, after the page's own loading frame), so the picture
/// shows what a signed-in player sees once the server has answered. Invented names, no real person, address or place
/// data of a player. DEBUG only: Release never compiles it, and the app's registered provider always wins outside the
/// review host (`L16Live.data`).
@MainActor
enum L16LiveSample {
    /// The member a `report@live` page reports (a scripted id, not a real account).
    static let reportedMember = 4242
    /// The theme of `character@live` (a scripted id).
    static let characterTopic = "71"
    /// The decided report of `report-detail@live` (one of the scripted rows).
    static let decidedReport = "9001"

    /// Called by `L16Screen` for the `live` state while samples are allowed (CheinHost, previews).
    static func install() {
        L16Live.scripted = L16LiveSampleData.shared
        L16Live.scriptedSafety = L16LiveSampleSafety.shared
    }

    /// A bundled picture by address, so the page loads it the way it loads a server's.
    static func picture(_ path: String) -> String? {
        Bundle.main.url(forResource: "CheinUI_CheinAssets", withExtension: "bundle").flatMap(Bundle.init(url:))?
            .url(forResource: path, withExtension: nil, subdirectory: "assets")?.absoluteString
    }

    /// The server's answer arrives after the page has drawn its loading state.
    static func late() async {
        try? await Task.sleep(nanoseconds: 800_000_000)
    }
}

@MainActor
private final class L16LiveSampleData: L16GrowthData {
    static let shared = L16LiveSampleData()

    let isSignedIn = true
    func reportCase(memberID: Int) -> String? { "9004" }
    func pointsBalance() async -> Int? { 1_280 }
    /// The share button of `invite@live`; the address leads nowhere.
    let inviteLink: String? = "https://share.example.invalid/pages/index/index?inviter=1"

    private func badge(_ code: String, _ name: String, earned: String?, group: String, about: String, condition: String) -> L16LiveBadge {
        L16LiveBadge(code: code, name: name, nameEn: nil, iconURL: nil, earnedAt: earned, about: about, condition: condition, group: group)
    }

    private var wall: [L16LiveBadge] {
        [
            badge("b1", "开始在场", earned: "2026.08.18", group: "城市探索", about: "第一次在城市里完成打卡。", condition: "完成任意一次打卡"),
            badge("b2", "初探", earned: "2026.08.18", group: "城市探索", about: "完成第一个城市主题。", condition: "完成 1 个主题"),
            badge("b3", "夜行者", earned: "2026.11.02", group: "城市探索", about: "在 20:00 后完成一条完整路线。", condition: "夜间完成 1 条路线"),
            badge("b4", "十街区", earned: nil, group: "城市探索", about: "点亮同一座城市的 10 个街区。", condition: "再点亮 3 个街区"),
            badge("b5", "同行", earned: "2026.09.10", group: "社交与俱乐部", about: "和朋友一起完成一次组队。", condition: "完成 1 次组队"),
            badge("m1", "外滩夜行完赛", earned: "2026.12.06", group: "medal", about: "", condition: "完成外滩夜行"),
        ]
    }

    func growth() async -> CheinLoad<L16LiveGrowth> {
        await L16LiveSample.late()
        return .loaded(L16LiveGrowth(
            nickname: "夜行观察员", avatarURL: L16LiveSample.picture("member/memoji-1.webp"), level: 6, experience: 2_140,
            points: 1_280, badgeCount: 5, completedTopics: 4, mileageKm: 38.4, streakDays: 3, pointsRank: 12,
            badges: wall.filter { $0.earnedAt != nil }
        ))
    }

    func leaderboard(total: Bool, experience: Bool) async -> CheinLoad<L16LiveBoard> {
        await L16LiveSample.late()
        let names = ["城市漫游者", "街巷观察员", "黄昏骑行者", "河岸记录者", "夜行地图册", "一颗橙", "阿柚"]
        let base = total ? 12_000 : 1_300
        let rows = names.enumerated().map { index, name in
            L16LiveBoardRow(rank: index + 1, name: name, avatarURL: nil, points: base - index * (total ? 900 : 110),
                            memberID: String(5_100 + index))
        }
        return .loaded(L16LiveBoard(rows: rows, myRank: total ? 12 : 9, myPoints: total ? 1_280 : 420))
    }

    func badgeWall() async -> CheinLoad<L16LiveBadgeWall> {
        await L16LiveSample.late()
        return .loaded(L16LiveBadgeWall(badges: wall, partial: false))
    }

    func invites(page: Int) async -> CheinLoad<L16LiveInvitePage> {
        await L16LiveSample.late()
        guard page <= 1 else { return .empty }
        return .loaded(L16LiveInvitePage(invitees: [
            L16LiveInvitee(id: "6101", name: "一颗橙", avatarURL: L16LiveSample.picture("member/memoji-3.webp"),
                           joinedAt: "2026-12-09 20:14:00", reward: .earned(points: "120")),
            L16LiveInvitee(id: "6102", name: "老周", avatarURL: L16LiveSample.picture("member/memoji-2.webp"),
                           joinedAt: "2026-12-03 11:02:00", reward: .earned(points: "120")),
            L16LiveInvitee(id: "6103", name: nil, avatarURL: nil, joinedAt: "2026-11-20 18:31:00", reward: .pendingFirstPurchase),
        ], total: 3, hasMore: false, rewardsReady: true))
    }

    func character(topicID: String) async -> CheinLoad<L16LiveCharacter> {
        await L16LiveSample.late()
        return .loaded(L16LiveCharacter(
            topicName: "街头寻味猎人", created: true, running: true,
            attributes: [
                L16LiveCharacterAttribute(key: "stamina", label: "体力", value: 58, min: 0, max: 100, kind: "bar", kept: false),
                L16LiveCharacterAttribute(key: "taste", label: "味觉", value: 4, min: 0, max: 5, kind: "stars", kept: true, level: "老饕"),
                L16LiveCharacterAttribute(key: "clue", label: "线索", value: 9, min: 0, max: 20, kind: "number", kept: false),
            ],
            momentum: L16LiveCharacterMeter(label: nil, value: 3, total: 6),
            clocks: [L16LiveCharacterMeter(label: "收摊时间", value: 2, total: 4)],
            traits: [
                L16LiveCharacterTrait(label: "老街熟客", about: "记得每家店的招牌菜", run: false),
                L16LiveCharacterTrait(label: "夜市常客", about: nil, run: true),
            ]
        ))
    }

    private var reportRows: [L16LiveReport] {
        [
            L16LiveReport(id: "9001", targetKey: "CONTENT", reason: "欺诈或虚假信息", stageKey: "RESOLVED", created: "2026-12-02 21:14",
                          eta: nil, decided: true, decision: "经核实，该帖文含有误导性付款信息，已删除。", description: "帖子里让大家私下转账报名。",
                          timeline: [
                            L16LiveReportEvent(stageKey: "SUBMITTED", note: nil, time: "2026-12-02 21:14"),
                            L16LiveReportEvent(stageKey: "RESOLVED", note: nil, time: "2026-12-05 18:20"),
                          ], appealable: true),
            L16LiveReport(id: "9002", targetKey: "MEMBER", reason: "骚扰或人身攻击", stageKey: "INVESTIGATING", created: "2026-12-08 10:02",
                          eta: "12月12日 18:00", decided: false, decision: nil, description: nil, timeline: []),
            L16LiveReport(id: "9003", targetKey: "ACTIVITY", reason: nil, stageKey: "TRIAGED", created: "2026-12-10 08:40",
                          eta: nil, decided: false, decision: nil, description: nil, timeline: []),
        ]
    }

    func reports() async -> CheinLoad<[L16LiveReport]> {
        await L16LiveSample.late()
        return .loaded(reportRows)
    }

    func report(id: String) async -> CheinLoad<L16LiveReport> {
        await L16LiveSample.late()
        guard let row = reportRows.first(where: { $0.id == id }) else { return .failed(message: "no-permission") }
        return .loaded(row)
    }

    func appealReport(id: String, reason: String) async -> L16LiveWrite {
        await L16LiveSample.late()
        return .done
    }

    func appeals() async -> CheinLoad<L16LiveAppeals> {
        await L16LiveSample.late()
        return .loaded(L16LiveAppeals(items: [
            L16LiveAppeal(id: "7001", kindKey: "appeal", node: 3, statusKey: "open", topicName: "外滩夜行", created: "2026-12-06 21:00", sessionID: "88"),
            L16LiveAppeal(id: "7002", kindKey: "dispute", node: nil, statusKey: "accepted", topicName: "街头寻味猎人", created: "2026-11-30 15:00", sessionID: "87"),
        ], restricted: false))
    }

    func complaintTopics() async -> CheinLoad<[L16LiveComplaintTopic]> {
        await L16LiveSample.late()
        return .loaded([
            L16LiveComplaintTopic(id: "301", name: "外滩夜行"),
            L16LiveComplaintTopic(id: "302", name: "街头寻味猎人"),
        ])
    }

    func complaintHistory() async -> CheinLoad<[L16LiveComplaint]> {
        await L16LiveSample.late()
        // Pictures 27: not the sample page's one row, so the picture shows that the live read drew it. One complaint
        // still open (no handling note yet), one handled.
        return .loaded([
            L16LiveComplaint(id: "402", topic: "街头寻味猎人", status: "处理中", reason: "第三站的店铺当天没有营业。", note: nil),
            L16LiveComplaint(id: "401", topic: "外滩夜行", status: "已处理", reason: "终点的补给点没有找到。",
                             note: "已和俱乐部确认，补给点改到地铁口，路线说明已更新。"),
        ])
    }

    func submitComplaint(topicID: String, kind: String?, reason: String, contact: String) async -> L16LiveWrite {
        await L16LiveSample.late()
        return .done
    }

    func bounties() async -> CheinLoad<L16LiveBounties> { .empty }
    func cancelBounty(id: String) async -> L16LiveWrite { .unavailable }
    func submitBounty(campaignKey: String, topicID: String, platform: String, url: String, group: String) async -> L16LiveWrite { .unavailable }
    func appealBounty(id: String, note: String) async -> L16LiveWrite { .unavailable }
}

@MainActor
private final class L16LiveSampleSafety: CheinSafetyData {
    static let shared = L16LiveSampleSafety()

    let isSignedIn = true
    let viewerID: Int? = 1

    func report(_ target: CheinReportTarget, reason: String, note: String) async -> CheinSafetyResult {
        await L16LiveSample.late()
        return .done
    }

    func block(memberID: Int, name: String) async -> CheinSafetyResult { .done }
    func unblock(memberID: Int) async -> CheinSafetyResult { .done }
    func blockedMembers() async -> CheinLoad<CheinBlockedList> { .loaded(CheinBlockedList(members: [], deviceOnly: false)) }
}
#endif
