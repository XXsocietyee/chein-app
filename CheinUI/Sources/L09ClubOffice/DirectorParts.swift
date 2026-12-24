import CheinAssets
import CheinDesign
import SwiftUI

// MARK: - club-director fixtures and small views
//
// `proto/pages/clubs-b/club-director.js`. The owner has not approved this HTML yet, so every block is a small
// struct that can be moved or dropped on its own. All rows are prototype sample data (no live session payload).

enum L09DirTone {
    case plain
    case ok
    case warn
    /// `tone: 'hi'` — an action value (编辑): primary ink.
    case hi
    /// `tone: 'bad'` — 本场已取消.
    case bad

    var color: Color {
        switch self {
        case .plain: CheinColor.textSecondary
        case .ok: CheinColor.success
        case .warn: CheinColor.warning
        case .hi: CheinColor.textPrimary
        case .bad: CheinColor.destructive
        }
    }
}

/// One `row({ title, sub, value, tone })` on the D1 / D9 / E1 pages.
struct L09DirLine: Identifiable {
    let id: Int
    let title: CheinCopy
    var subtitle: CheinCopy?
    let value: CheinCopy
    var tone: L09DirTone = .plain
}

/// `kicker(…)` on the D1 / D9 / E1 pages: a bold section title at the side margin.
struct L09DirKicker: View {
    let copy: CheinCopy

    var body: some View {
        OfficeText(copy: copy, style: .title2, weight: .bold)
            .accessibilityAddTraits(.isHeader)
            .padding(.horizontal, CheinSpace.side)
            .padding(.top, CheinSpace.titleToContent)
            .padding(.bottom, CheinRadius.s)
    }
}

/// A card of `L09DirLine` rows (`.cdirect-row`: 52 pt, hairlines between them, no chevron — the value is the action).
struct L09DirLines: View {
    let lines: [L09DirLine]
    var onTap: ((L09DirLine) -> Void)?
    @Environment(\.cheinLang) private var lang

    var body: some View {
        OfficeCard {
            ForEach(Array(lines.enumerated()), id: \.element.id) { index, line in
                item(line)
                    .overlay(alignment: .top) {
                        if index > 0 {
                            Rectangle().fill(CheinColor.textPrimary.opacity(0.10)).frame(height: 0.5).padding(.leading, CheinSpace.side)
                        }
                    }
            }
        }
    }

    @ViewBuilder private func item(_ line: L09DirLine) -> some View {
        if let onTap {
            Button { onTap(line) } label: { row(line) }
                .buttonStyle(OfficePressStyle())
        } else {
            row(line)
        }
    }

    private func row(_ line: L09DirLine) -> some View {
        HStack(alignment: .center, spacing: CheinSpace.side) {
            VStack(alignment: .leading, spacing: 2) {
                Text(line.title.text(lang))
                    .font(.chein(.body))
                    .foregroundStyle(CheinColor.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                if let subtitle = line.subtitle {
                    Text(subtitle.text(lang))
                        .font(.chein(.footnote))
                        .foregroundStyle(CheinColor.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            Text(line.value.text(lang))
                .font(.chein(.body, weight: line.tone == .hi ? .semibold : nil))
                .foregroundStyle(line.tone.color)
                .multilineTextAlignment(.trailing)
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.vertical, CheinRadius.s)
        .frame(minHeight: 52)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }
}

extension L09DirFixture {
    private static func line(_ id: Int, _ zh: String, _ en: String, sub: (String, String)? = nil, _ vzh: String, _ ven: String, _ tone: L09DirTone = .plain) -> L09DirLine {
        L09DirLine(id: id, title: CheinCopy(zh: zh, en: en), subtitle: sub.map { CheinCopy(zh: $0.0, en: $0.1) },
                   value: CheinCopy(zh: vzh, en: ven), tone: tone)
    }

    #if DEBUG
    /// D1 站点准备.
    static let prepStops: [L09DirLine] = [
        line(0, "第 1 站 幸会咖啡", "Stop 1 Xinghui Coffee", "已准备", "Ready", .ok),
        line(1, "第 2 站 老码头补给站", "Stop 2 Old Wharf supply stop", "已准备", "Ready", .ok),
        line(2, "第 3 站 旧钟楼", "Stop 3 Old Clock Tower", "未准备", "Not ready", .warn)
    ]
    /// D1 队伍与角色.
    static let prepTeams: [L09DirLine] = [
        line(0, "已组队", "Teams formed", "4 队 / 18 人", "4 teams / 18 people"),
        line(1, "角色已分配", "Roles assigned", "16 人", "16 people"),
        line(2, "待分配", "Unassigned", "2 人", "2 people", .warn),
        line(3, "成员待同步", "Members to sync", "0 人", "0 people")
    ]
    static let prepWarn = CheinCopy(zh: "还有 1 个站点未准备", en: "1 stop isn't ready yet")
    static let notReadyStop = CheinCopy(zh: "第 3 站 旧钟楼", en: "Stop 3 Old Clock Tower")

    /// D9 活动漏斗 · 完成情况.
    static let funnel: [(String, CheinCopy)] = [
        ("24", CheinCopy(zh: "付费", en: "Paid")), ("18", CheinCopy(zh: "到场", en: "Arrived")), ("16", CheinCopy(zh: "提交", en: "Submitted"))
    ]
    static let completion: [L09DirLine] = [
        line(0, "完成队伍 / 可统计队伍", "Finished / countable teams", "3 / 4", "3 / 4"),
        line(1, "正常完成", "Finished normally", "2 队", "2 teams", .ok),
        line(2, "兜底完成", "Finished by fallback", "1 队", "1 team", .warn),
        line(3, "未完成", "Unfinished", sub: ("三队第 3 站未提交", "Team 3 didn't submit stop 3"), "1 队", "1 team")
    ]

    /// E1 场次系列.
    static let seriesDates: [L09DirLine] = [
        line(0, "8月29日 周四 18:30", "Thu Aug 29 18:30", sub: ("12 人已报名 · 不可编辑", "12 signed up · locked"), "已锁定", "Locked"),
        line(1, "8月31日 周六 14:00", "Sat Aug 31 14:00", sub: ("3 人已报名", "3 signed up"), "编辑", "Edit", .hi),
        line(2, "9月5日 周四 18:30", "Thu Sep 5 18:30", sub: ("未开售", "Not on sale"), "编辑", "Edit", .hi),
        line(3, "9月7日 周六 14:00", "Sat Sep 7 14:00", sub: ("已退款 4 单", "4 orders refunded"), "本场已取消", "Session cancelled", .bad),
        line(4, "添加日期", "Add a date", "+", "+", .hi)
    ]
    static let seriesRepeat: [L09DirLine] = [
        line(0, "首次日期", "First date", "8月29日", "Aug 29"),
        line(1, "重复", "Repeat", "每周四、周六", "Thu and Sat weekly"),
        line(2, "场次数", "Sessions", "6 场", "6"),
        line(3, "默认负责人", "Default host", "林岸", "Lin An")
    ]
    static let seriesCapacity: [L09DirLine] = [
        line(0, "容量", "Capacity", "24 人 / 场", "24 per session"),
        line(1, "满员后开启候补", "Waitlist when full", "已开", "On", .ok),
        line(2, "候补认领窗口", "Waitlist claim window", "30 分钟", "30 min")
    ]
    static let seriesRoster = CheinCopy(zh: "12 人", en: "12 people")
    #else
    static let prepStops: [L09DirLine] = []
    static let prepTeams: [L09DirLine] = []
    static let prepWarn = CheinCopy(zh: "", en: "")
    static let notReadyStop = CheinCopy(zh: "", en: "")
    static let funnel: [(String, CheinCopy)] = []
    static let completion: [L09DirLine] = []
    static let seriesDates: [L09DirLine] = []
    static let seriesRepeat: [L09DirLine] = []
    static let seriesCapacity: [L09DirLine] = []
    static let seriesRoster = CheinCopy(zh: "", en: "")
    #endif
}

struct L09DirTeam: Identifiable {
    let id: Int
    let name: CheinCopy
    let status: CheinCopy
    let progress: CheinCopy
    let node: CheinCopy
    let tone: L09DirTone
}

struct L09DirPair: Identifiable {
    let id: Int
    let title: CheinCopy
    let detail: CheinCopy
}

struct L09DirStation: Identifiable {
    let id: Int
    let name: CheinCopy
    let status: CheinCopy
    let tone: L09DirTone
}

struct L09DirRank: Identifiable {
    let id: Int
    let rank: String
    let name: CheinCopy
    let value: String
}

enum L09DirFixture {
    #if DEBUG
    // Preview / prototype-lane samples only (`proto/pages/clubs-b/club-director.js`).
    static let neon = CheinCopy(zh: "霓虹一队", en: "Neon Team 1")
    static let night = CheinCopy(zh: "夜航小分队", en: "Night Flight Squad")
    static let river = CheinCopy(zh: "江边慢慢走", en: "Walk slowly by the river")
    static let title = CheinCopy(zh: "寻宝猎人 · 豫园篇", en: "Treasure Hunter · Yu Garden edition")

    /// `TEAMS.ready` — before the round starts.
    static let ready: [L09DirTeam] = [
        L09DirTeam(id: 0, name: neon, status: CheinCopy(zh: "未出发", en: "Not departed"),
                   progress: CheinCopy(zh: "0/7 节点", en: "0/7 stops"), node: CheinCopy(zh: "4/4 人已签到", en: "4/4 checked in"), tone: .plain),
        L09DirTeam(id: 1, name: night, status: CheinCopy(zh: "未出发", en: "Not departed"),
                   progress: CheinCopy(zh: "0/7 节点", en: "0/7 stops"), node: CheinCopy(zh: "3/4 人已签到", en: "3/4 checked in"), tone: .plain)
    ]

    /// `TEAMS.live` — 受阻 / 已暂停 are warn, 进行中 is ok.
    static let live: [L09DirTeam] = [
        L09DirTeam(id: 0, name: neon, status: CheinCopy(zh: "进行中", en: "In progress"),
                   progress: CheinCopy(zh: "4/7 节点", en: "4/7 stops"),
                   node: CheinCopy(zh: "当前节点 外白渡桥 · 二级提示", en: "Current station Waibaidu Bridge · hint level 2"), tone: .ok),
        L09DirTeam(id: 1, name: night, status: CheinCopy(zh: "进行中", en: "In progress"),
                   progress: CheinCopy(zh: "3/7 节点", en: "3/7 stops"),
                   node: CheinCopy(zh: "当前节点 外滩观景平台 · 一级提示", en: "Current station Bund lookout · hint level 1"), tone: .ok),
        L09DirTeam(id: 2, name: river, status: CheinCopy(zh: "受阻", en: "Blocked"),
                   progress: CheinCopy(zh: "1/7 节点", en: "1/7 stops"),
                   node: CheinCopy(zh: "当前节点 和平饭店门廊 · 待确认", en: "Current station Peace Hotel porch · unconfirmed"), tone: .warn)
    ]

    static let stations: [L09DirStation] = [
        L09DirStation(id: 0, name: CheinCopy(zh: "和平饭店门廊", en: "Peace Hotel porch"), status: CheinCopy(zh: "就绪", en: "Ready"), tone: .ok),
        L09DirStation(id: 1, name: CheinCopy(zh: "外滩观景平台", en: "Bund viewing deck"), status: CheinCopy(zh: "进行中", en: "In progress"), tone: .ok),
        L09DirStation(id: 2, name: CheinCopy(zh: "外白渡桥", en: "Garden Bridge"), status: CheinCopy(zh: "已暂停", en: "Paused"), tone: .warn)
    ]

    static let board: [L09DirRank] = [
        L09DirRank(id: 0, rank: "1", name: neon, value: "6/7 · 01:12:08"),
        L09DirRank(id: 1, rank: "2", name: night, value: "5/7 · 01:20:44"),
        L09DirRank(id: 2, rank: "3", name: river, value: "3/7 · 00:58:10")
    ]

    /// Sheet 队伍进度.
    static let teamDetail: [L09DirPair] = [
        L09DirPair(id: 0, title: neon, detail: CheinCopy(zh: "第二章 · 第 4 站 · 卡点节点 外白渡桥 · 提示层级 2", en: "Chapter 2 · Stop 4 · Checkpoint node Waibaidu Bridge · Hint level 2")),
        L09DirPair(id: 1, title: night, detail: CheinCopy(zh: "第一章 · 第 3 站 · 最近有效事件 2 分钟前", en: "Chapter 1 · Stop 3 · Last valid event 2 min ago")),
        L09DirPair(id: 2, title: river, detail: CheinCopy(zh: "第一章 · 第 1 站 · 提示层级 待确认", en: "Chapter 1 · Stop 1 · Hint level TBD"))
    ]

    static let chapters: [L09DirPair] = [
        L09DirPair(id: 0, title: CheinCopy(zh: "第二章 · 霓虹段", en: "Chapter 2 · Neon stretch"),
                   detail: CheinCopy(zh: "2 队已完成本章，在等放行", en: "2 teams finished this chapter and are waiting to be let through")),
        L09DirPair(id: 1, title: CheinCopy(zh: "第三章 · 江边终点", en: "Chapter 3 · Riverside finish"),
                   detail: CheinCopy(zh: "还没有队伍完成本章", en: "No team has finished this chapter yet"))
    ]

    static let members: [CheinCopy] = [
        CheinCopy(zh: "林夏", en: "Lin Xia"), CheinCopy(zh: "阿柚", en: "Ayou"), CheinCopy(zh: "周一一", en: "Mon Mon")
    ]

    static let incidents: [L09DirPair] = [
        L09DirPair(id: 0, title: CheinCopy(zh: "霓虹一队 · 第 4 站", en: "Neon Team 1 · Stop 4"),
                   detail: CheinCopy(zh: "商家临时闭店，玩家无法核验", en: "Merchant closed temporarily. Players can't verify")),
        L09DirPair(id: 1, title: CheinCopy(zh: "夜航小分队 · 第 3 站", en: "Night Flight Squad · Stop 3"),
                   detail: CheinCopy(zh: "玩家申请跳过本题", en: "Player requests to skip this question"))
    ]
    #else
    // Release: no sample teams, stations, members or incidents (this page has no live provider yet).
    static let title = CheinCopy(zh: "", en: "")
    static let ready: [L09DirTeam] = []
    static let live: [L09DirTeam] = []
    static let stations: [L09DirStation] = []
    static let board: [L09DirRank] = []
    static let teamDetail: [L09DirPair] = []
    static let chapters: [L09DirPair] = []
    static let members: [CheinCopy] = []
    static let incidents: [L09DirPair] = []
    #endif

    static let roles: [CheinCopy] = [
        CheinCopy(zh: "侦探", en: "Detective"), CheinCopy(zh: "记录员", en: "Recorder"),
        CheinCopy(zh: "向导", en: "Guide"), CheinCopy(zh: "摄影师", en: "Photographer")
    ]

    /// The last mode (暂停本站) opens the pause-station sheet instead of selecting.
    static let modes: [CheinCopy] = [
        CheinCopy(zh: "启用备用方案", en: "Use backup plan"),
        CheinCopy(zh: "记为保底完成", en: "Mark as guaranteed complete"),
        CheinCopy(zh: "暂不处理，继续观察", en: "Don't act yet, keep watching"),
        CheinCopy(zh: "暂停本站", en: "Pause this station")
    ]

    static let scopes: [CheinCopy] = [
        CheinCopy(zh: "全部玩家", en: "All players"), CheinCopy(zh: "定向队伍", en: "One team"), CheinCopy(zh: "定向角色", en: "One role")
    ]

    #if DEBUG
    static let recapStats: [(String, CheinCopy)] = [
        ("24", CheinCopy(zh: "参与玩家", en: "Participating players")),
        ("6", CheinCopy(zh: "完赛队伍", en: "Finished teams")),
        ("1:14", CheinCopy(zh: "平均用时", en: "Average time"))
    ]

    static let recapNodes: [L09DirRank] = [
        L09DirRank(id: 0, rank: "", name: CheinCopy(zh: "和平饭店门廊", en: "Peace Hotel porch"), value: "24/24"),
        L09DirRank(id: 1, rank: "", name: CheinCopy(zh: "外滩观景平台", en: "Bund viewing deck"), value: "22/24"),
        L09DirRank(id: 2, rank: "", name: CheinCopy(zh: "外白渡桥", en: "Garden Bridge"), value: "19/24")
    ]

    static let recapBoard: [L09DirRank] = [
        L09DirRank(id: 0, rank: "1", name: neon, value: "01:12:08"),
        L09DirRank(id: 1, rank: "2", name: night, value: "01:20:44")
    ]
    #else
    static let recapStats: [(String, CheinCopy)] = []
    static let recapNodes: [L09DirRank] = []
    static let recapBoard: [L09DirRank] = []
    #endif
}

/// Every director sheet: the 现场 tools, the four hero shortcuts and J8 rules. Disabled while offline.
enum L09DirPill: String, CaseIterable, Identifiable {
    case unlock, teams, roles, incidents, broadcast, pauseStation, members, merchants, invite, code, more, rules, fallback

    var id: String { rawValue }

    var title: CheinCopy {
        switch self {
        case .unlock: CheinCopy(zh: "章节控制", en: "Chapter control")
        case .teams: CheinCopy(zh: "队伍进度", en: "Team progress")
        case .roles: CheinCopy(zh: "角色分配", en: "Role assignment")
        case .incidents: CheinCopy(zh: "现场事件", en: "On-site events")
        case .broadcast: CheinCopy(zh: "定向广播", en: "Targeted broadcast")
        case .pauseStation: CheinCopy(zh: "暂停本站", en: "Pause this station")
        case .members: CheinCopy(zh: "成员", en: "Members")
        case .merchants: CheinCopy(zh: "商家", en: "Merchants")
        case .invite: CheinCopy(zh: "邀请商家", en: "Invite a merchant")
        case .code: CheinCopy(zh: "出示团码", en: "Show group code")
        case .more: CheinCopy(zh: "更多", en: "More")
        case .rules: CheinCopy(zh: "退出与暂停规则", en: "Leave and pause rules")
        case .fallback: CheinCopy(zh: "默认结局收尾", en: "Default ending")
        }
    }

    /// Sheets holding a text field open full screen (owner rule in `proto.js`).
    var full: Bool {
        self == .broadcast || self == .pauseStation
    }

    /// D tall sheets (`{ tall: true }` in the prototype).
    var tall: Bool {
        self == .roles || self == .members || self == .merchants || self == .invite || self == .more || self == .rules
            || self == .broadcast || self == .fallback
    }
}

/// A centred confirm (`P.openDialog`) and what its primary does.
enum L09DirAsk: String, Identifiable {
    case prepare, start, pauseRun, resume, end, hideBoard, showBoard, offline, cancelSession, endTheme, notReady
    /// Live: 现场事件 · 暂停本站 (CLUB_STATION_PAUSE) and 默认结局收尾 (PLAN_FALLBACK) ask before they are sent.
    case pauseStation, fallback

    var id: String { rawValue }

    var title: CheinCopy {
        switch self {
        case .prepare: CheinCopy(zh: "进入准备", en: "Enter prep")
        case .start: CheinCopy(zh: "确认开局", en: "Confirm start")
        case .pauseRun: CheinCopy(zh: "确认暂停本局", en: "Confirm pause this session")
        case .resume: CheinCopy(zh: "确认恢复本局", en: "Confirm resume this session")
        case .end: CheinCopy(zh: "确认结束活动？", en: "End the event?")
        case .hideBoard: CheinCopy(zh: "隐藏榜单", en: "Hide leaderboard")
        case .showBoard: CheinCopy(zh: "显示榜单", en: "Show leaderboard")
        case .offline: CheinCopy(zh: "开始离线记录", en: "Start offline notes")
        case .cancelSession: CheinCopy(zh: "确认取消本场？", en: "Cancel this session?")
        case .endTheme: CheinCopy(zh: "确认结束主题？", en: "End the theme?")
        case .notReady: L09DirFixture.prepWarn
        case .pauseStation: CheinCopy(zh: "确认暂停本站", en: "Confirm pause this stop")
        case .fallback: CheinCopy(zh: "确认默认结局收尾", en: "Confirm default ending")
        }
    }

    var message: CheinCopy {
        let rules = CheinCopy(
            zh: "将按本局规则核验并应用本次操作。请确认现场凭证与输入准确。",
            en: "This session's rules will check and apply the action. Confirm the on-site proof and what you entered."
        )
        switch self {
        case .prepare: return CheinCopy(zh: "进入后将开始收集节点和队伍的就绪状态。", en: "Prep starts collecting which stations and teams are ready.")
        case .start: return CheinCopy(zh: "开局后玩家将按当前角色和节点状态进入活动。", en: "After start, players enter with their current roles and station state.")
        case .pauseRun, .resume, .pauseStation: return rules
        case .fallback:
            return CheinCopy(zh: "本局将以默认结局收尾，玩家将不能再提交。", en: "This session ends with the default ending. Players can no longer submit.")
        case .end:
            return CheinCopy(zh: "玩家将不能再提交，复盘随后生成。", en: "Players can no longer submit. The recap follows.")
        case .cancelSession:
            return CheinCopy(zh: "会下架本场、处理退款并终止候补。已核销的部分不退。", en: "The session is taken down, refunds are processed and the waitlist ends. Redeemed parts are not refunded.")
        case .endTheme:
            return CheinCopy(zh: "停止售卖，未核销的票原价退回。不可撤回。", en: "Sales stop and unredeemed tickets are refunded in full. This can't be undone.")
        case .notReady:
            return L09DirFixture.notReadyStop
        case .hideBoard: return CheinCopy(zh: "隐藏后玩家将暂时看不到榜单。", en: "Players won't see the leaderboard until you show it again.")
        case .showBoard: return CheinCopy(zh: "确认对玩家显示当前榜单？", en: "Show the current leaderboard to players?")
        case .offline:
            return CheinCopy(
                zh: "先记下当前进度，现场操作写在纸上。恢复网络后先暂停本局，再导入纸质记录。",
                en: "Note the current progress and write on-site actions on paper. When you're back online, pause the session, then import the paper record."
            )
        }
    }

    var confirm: CheinCopy {
        switch self {
        case .prepare: CheinCopy(zh: "开始准备", en: "Start preparing")
        case .start: CheinCopy(zh: "开始活动", en: "Start event")
        case .pauseRun, .resume, .pauseStation: CheinCopy(zh: "确认提交", en: "Confirm submission")
        case .end: CheinCopy(zh: "结束活动", en: "End event")
        case .fallback: CheinCopy(zh: "确认收尾", en: "Confirm")
        case .hideBoard, .showBoard: CheinCopy(zh: "确认", en: "Confirm")
        case .offline: CheinCopy(zh: "开始记录", en: "Start notes")
        case .cancelSession: CheinCopy(zh: "取消本场", en: "Cancel session")
        case .endTheme: CheinCopy(zh: "结束主题", en: "End theme")
        case .notReady: CheinCopy(zh: "去看看", en: "Take a look")
        }
    }

    var cancel: CheinCopy {
        switch self {
        case .end, .cancelSession, .endTheme, .fallback: CheinCopy(zh: "再想想", en: "Not now")
        case .offline: CheinCopy(zh: "暂不开始", en: "Not now")
        default: CheinCopy(zh: "取消", en: "Cancel")
        }
    }

    var destructive: Bool { self == .end || self == .cancelSession || self == .endTheme || self == .fallback }
}

/// `B.row({ title, sub, value, tone })` — a team / station row; tapping a team opens 队伍进度.
struct L09DirRow: View {
    let title: CheinCopy
    var subtitle: CheinCopy?
    var value: CheinCopy?
    var tone: L09DirTone = .plain
    /// `chev: true` in the prototype's row.
    var chevron: Bool = false
    var action: (() -> Void)?
    @Environment(\.cheinLang) private var lang

    var body: some View {
        OfficeLine(
            title: title.text(lang),
            subtitle: subtitle?.text(lang),
            value: value?.text(lang),
            valueColor: tone.color,
            showsChevron: chevron,
            action: action
        )
    }
}

/// `.clubs-b-row.static` leaderboard row: italic rank, name, value.
struct L09DirRankRow: View {
    let item: L09DirRank
    @Environment(\.cheinLang) private var lang

    var body: some View {
        HStack(alignment: .center, spacing: CheinRadius.s) {
            if !item.rank.isEmpty {
                Text(item.rank)
                    .font(.chein(.title3, weight: .heavy))
                    .italic()
                    .foregroundStyle(CheinColor.textPrimary)
                    .frame(minWidth: 22, alignment: .leading)
            }
            Text(item.name.text(lang))
                .font(.chein(.body, weight: .semibold))
                .foregroundStyle(CheinColor.textPrimary)
                .frame(maxWidth: .infinity, alignment: .leading)
            Text(item.value)
                .font(.chein(.subhead).monospacedDigit())
                .foregroundStyle(CheinColor.textSecondary)
        }
        .padding(.horizontal, CheinSpace.side)
        .frame(minHeight: CheinSpace.rowHeight)
        .accessibilityElement(children: .combine)
    }
}

/// `.clubs-b-note` — a one-line note under a card; `warn` tints it orange.
struct L09DirNote: View {
    let copy: CheinCopy
    var warn: Bool = false

    var body: some View {
        HStack(alignment: .top, spacing: CheinRadius.xs) {
            if warn {
                Image(systemName: "exclamationmark.triangle")
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.warning)
                    .accessibilityHidden(true)
            }
            OfficeText(copy: copy, style: .footnote, color: warn ? CheinColor.warning : CheinColor.textTertiary)
        }
        .padding(.horizontal, CheinSpace.side + CheinSpace.side)
        .padding(.top, CheinRadius.s)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// `.clubs-b-stat3` — the three recap numbers.
struct L09DirStat3: View {
    @Environment(\.cheinLang) private var lang

    var body: some View {
        HStack(spacing: CheinRadius.xs) {
            ForEach(Array(L09DirFixture.recapStats.enumerated()), id: \.offset) { _, item in
                OfficeStat(value: item.0, label: item.1.text(lang))
            }
        }
        .padding(.horizontal, CheinSpace.side)
    }
}

/// A choice row in a director sheet (`.clubs-b-sheet-list button`): title, optional detail, 已选 / 选择.
struct L09DirChoice: View {
    let title: CheinCopy
    var detail: CheinCopy?
    var selected: Bool = false
    let action: () -> Void
    @Environment(\.cheinLang) private var lang
    @State private var taps = 0

    var body: some View {
        Button(action: {
            taps += 1
            action()
        }) {
            HStack(alignment: .center, spacing: CheinSpace.side) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(title.text(lang))
                        .font(.chein(.body, weight: .semibold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                    if let detail {
                        Text(detail.text(lang))
                            .font(.chein(.footnote))
                            .foregroundStyle(CheinColor.textTertiary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                Text(selected ? CheinCopy(zh: "已选", en: "Selected").text(lang) : CheinCopy(zh: "选择", en: "Select").text(lang))
                    .font(.chein(.footnote, weight: .semibold))
                    .foregroundStyle(selected ? CheinColor.primaryText : CheinColor.textSecondary)
                    .padding(.horizontal, CheinRadius.s)
                    .frame(minHeight: 28)
                    .background(selected ? CheinColor.primaryFill : CheinColor.secondaryFill, in: Capsule())
            }
            .padding(CheinRadius.s + CheinRadius.xs / 2)
            .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight, alignment: .leading)
            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.s))
            .overlay {
                CheinRadius.continuous(CheinRadius.s)
                    .strokeBorder(selected ? CheinColor.textPrimary.opacity(0.5) : Color.clear, lineWidth: 1)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(OfficePressStyle())
        .cheinHaptic(.selection, trigger: taps)
    }
}

/// The director's textareas (`clubs-b-ta`), with an optional `n/limit` counter.
struct L09DirTextArea: View {
    let placeholder: CheinCopy
    @Binding var text: String
    let limit: Int
    var counts: Bool = false
    @Environment(\.cheinLang) private var lang

    var body: some View {
        VStack(alignment: .trailing, spacing: CheinRadius.xs) {
            TextField(placeholder.text(lang), text: $text, axis: .vertical)
                .lineLimit(3...8)
                .font(.chein(.body))
                .foregroundStyle(CheinColor.textPrimary)
                .frame(maxWidth: .infinity, minHeight: 70, alignment: .topLeading)
                .padding(CheinRadius.s)
                .cheinFieldBackground(CheinRadius.continuous(CheinRadius.s))
                .accessibilityLabel(Text(placeholder.text(lang)))
                .onChange(of: text) { _, new in
                    if new.count > limit { text = String(new.prefix(limit)) }
                }
            if counts {
                Text(verbatim: "\(text.count)/\(limit)")
                    .font(.chein(.caption).monospacedDigit())
                    .foregroundStyle(CheinColor.textTertiary)
            }
        }
    }
}

// MARK: - H3 / H4 / H5 / H6 activity page (`club-director.js` hero / verify / theme / nextList / tools)

/// The session the console shows: cover, title, dates, tags, the 核销 numbers, the theme card and 接下来.
struct L09DirActivity {
    let cover: String
    let title: CheinCopy
    let dates: CheinCopy
    let redeem: CheinCopy
    let tags: [CheinCopy]
    let pending: String
    let verified: String
    let total: String
    let themeLine: CheinCopy
    let themePills: [(CheinCopy, Bool)]
    let slots: [L09DirSlot]
    let tools: [L09DirTool]

    var isEmpty: Bool { title.zh.isEmpty }
}

struct L09DirSlot: Identifiable {
    let id: Int
    let when: CheinCopy
    let line: CheinCopy
    let arrive: CheinCopy
    let kind: CheinCopy
}

/// One `现场` tool row: what it opens and its trailing value.
struct L09DirTool: Identifiable {
    enum Target { case liveBoard, sheet(L09DirPill) }
    let id: Int
    let symbol: String
    let title: CheinCopy
    let value: CheinCopy?
    let target: Target
}

extension L09DirFixture {
    #if DEBUG
    static let activity = L09DirActivity(
        cover: "topic-template/covers/topic-fe-night.jpg",
        title: CheinCopy(zh: "外滩夜行 · 霓虹拾光", en: "Bund Night Walk · Neon Glow"),
        dates: CheinCopy(zh: "8月2日 – 8月16日", en: "Aug 2 – Aug 16"),
        redeem: CheinCopy(zh: "玩家可到店核销", en: "Players redeem in store"),
        tags: [CheinCopy(zh: "经典定向", en: "Classic orienteering"), CheinCopy(zh: "本场 24 人", en: "24 in this session")],
        pending: "13",
        verified: "11",
        total: "24",
        themeLine: CheinCopy(zh: "3 章 · 7 站 · 经典定向", en: "3 chapters · 7 stops · Classic orienteering"),
        themePills: [(CheinCopy(zh: "剧情已写", en: "Story written"), true), (CheinCopy(zh: "玩法 7/7", en: "Play 7/7"), false)],
        slots: [
            L09DirSlot(id: 0, when: CheinCopy(zh: "8.6 周三 19:30", en: "Wed 8.6 19:30"), line: CheinCopy(zh: "夜行者俱乐部 · 8 人", en: "Night Walkers Club · 8"),
                       arrive: CheinCopy(zh: "预计 19:20–19:40 到店", en: "Arrives about 19:20–19:40"), kind: CheinCopy(zh: "俱乐部包团", en: "Club group")),
            L09DirSlot(id: 1, when: CheinCopy(zh: "8.9 周六 14:00", en: "Sat 8.9 14:00"), line: CheinCopy(zh: "3人散客 · 3 人", en: "3 walk-ins · 3"),
                       arrive: CheinCopy(zh: "预计 13:50–14:10 到店", en: "Arrives about 13:50–14:10"), kind: CheinCopy(zh: "自由到店", en: "Walk-in"))
        ],
        tools: [
            L09DirTool(id: 0, symbol: "person.3", title: CheinCopy(zh: "队伍状态", en: "Team status"), value: CheinCopy(zh: "4 队", en: "4 teams"), target: .liveBoard),
            L09DirTool(id: 1, symbol: "clock", title: CheinCopy(zh: "队伍进度", en: "Team progress"), value: CheinCopy(zh: "3 / 4 完成", en: "3 / 4 done"), target: .sheet(.teams)),
            L09DirTool(id: 2, symbol: "square", title: CheinCopy(zh: "手动解锁章节", en: "Unlock a chapter"), value: CheinCopy(zh: "第二章", en: "Chapter 2"), target: .sheet(.unlock)),
            L09DirTool(id: 3, symbol: "pencil", title: CheinCopy(zh: "角色分配", en: "Role assignment"), value: CheinCopy(zh: "2 人待分配", en: "2 unassigned"), target: .sheet(.roles)),
            L09DirTool(id: 4, symbol: "info.circle", title: CheinCopy(zh: "现场事件", en: "On-site events"), value: CheinCopy(zh: "3", en: "3"), target: .sheet(.incidents)),
            L09DirTool(id: 5, symbol: "megaphone", title: CheinCopy(zh: "定向广播", en: "Targeted broadcast"), value: nil, target: .sheet(.broadcast))
        ]
    )
    #else
    // Release: no sample session (this page has no live provider yet); the page shows only its chrome.
    static let activity = L09DirActivity(
        cover: "", title: CheinCopy(zh: "", en: ""), dates: CheinCopy(zh: "", en: ""), redeem: CheinCopy(zh: "", en: ""),
        tags: [], pending: "", verified: "", total: "", themeLine: CheinCopy(zh: "", en: ""), themePills: [], slots: [], tools: []
    )
    #endif

    /// J8 退出与暂停规则: product rules (not sample data), grouped as the prototype's `RULES`.
    static let rules: [(CheinCopy, [(CheinCopy, CheinCopy?, L09DirRuleTone)])] = [
        (CheinCopy(zh: "退出俱乐部", en: "Leaving the club"), [
            (CheinCopy(zh: "主理人不能直接退出", en: "The host can't just leave"), CheinCopy(zh: "先转让主理人或解散俱乐部", en: "Transfer the host role or dissolve the club first"), .plain),
            (CheinCopy(zh: "退出即终止会籍", en: "Leaving ends membership"), CheinCopy(zh: "未开始的场次随之取消", en: "Sessions not yet started are cancelled"), .plain),
            (CheinCopy(zh: "群聊一并退出", en: "Group chats are left too"), CheinCopy(zh: "清理失败时退出不生效", en: "If clean-up fails, leaving doesn't take effect"), .warn)
        ]),
        (CheinCopy(zh: "退出队伍", en: "Leaving a team"), [
            (CheinCopy(zh: "最后一人退出", en: "Last member leaves"), CheinCopy(zh: "队伍解散，群聊关闭", en: "The team dissolves and its chat closes"), .plain),
            (CheinCopy(zh: "队长退出", en: "Captain leaves"), CheinCopy(zh: "自动移交给最早加入的队员", en: "Passes to the earliest member"), .plain)
        ]),
        (CheinCopy(zh: "退款", en: "Refunds"), [
            (CheinCopy(zh: "已核销不退", en: "No refund once redeemed"), CheinCopy(zh: "探店日转人工处理", en: "Shop-visit days go to manual review"), .bad),
            (CheinCopy(zh: "过了截止时间不退", en: "No refund after the deadline"), CheinCopy(zh: "以集合 / 开始时间为准", en: "Meeting / start time applies"), .plain),
            (CheinCopy(zh: "进入履约窗不退", en: "No refund inside the service window"), nil, .plain),
            (CheinCopy(zh: "截止时间缺失", en: "Deadline missing"), CheinCopy(zh: "转人工处理", en: "Goes to manual review"), .warn)
        ]),
        (CheinCopy(zh: "暂停一个站点", en: "Pausing a stop"), [
            (CheinCopy(zh: "原因和恢复时间必填", en: "Reason and resume time required"), nil, .plain),
            (CheinCopy(zh: "需绑定已批准的备用方案", en: "Needs an approved backup plan"), nil, .plain),
            (CheinCopy(zh: "暂停期间本站停摆", en: "The stop is frozen while paused"), CheinCopy(zh: "玩家不能提交，商家不能核验", en: "Players can't submit; merchants can't verify"), .plain),
            (CheinCopy(zh: "只影响本站", en: "Only this stop is affected"), CheinCopy(zh: "已发权益和已完成提交不变", en: "Issued perks and finished submissions stay"), .plain),
            (CheinCopy(zh: "兜底完成自动记录", en: "Fallback completion is automatic"), CheinCopy(zh: "玩家到达备用站点即记为完成", en: "Reaching the backup stop counts as done"), .warn)
        ]),
        (CheinCopy(zh: "取消一整场", en: "Cancelling a whole session"), [
            (CheinCopy(zh: "下架、退款、终止候补", en: "Unlist, refund, end the waitlist"), CheinCopy(zh: "原因 2–255 字，随通知发出", en: "Reason 2–255 characters, sent with the notice"), .bad)
        ])
    ]
}

enum L09DirRuleTone {
    case plain, warn, bad

    var color: Color {
        switch self {
        case .plain: CheinColor.textPrimary
        case .warn: CheinColor.warning
        case .bad: CheinColor.destructive
        }
    }
}

/// `.cdirect-hero` + `.cdirect-headrow` + name / meta / tags + the four `.cdirect-round` shortcuts.
struct L09DirHero: View {
    let activity: L09DirActivity
    let status: CheinCopy
    let ended: Bool
    /// The live page draws only the shortcuts that have something behind them.
    var rounds: [L09DirRound] = L09DirRound.allCases
    let onRound: (L09DirRound) -> Void
    @Environment(\.cheinLang) private var lang

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            cover
            HStack(alignment: .top) {
                CheinPicture(activity.cover)
                    .frame(width: 58, height: 58)
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                    .overlay {
                        RoundedRectangle(cornerRadius: 15, style: .continuous)
                            .strokeBorder(CheinColor.ground, lineWidth: 3)
                            .padding(-3)
                    }
                    .padding(3)
                    .shadow(color: .black.opacity(0.18), radius: 9, y: 6)
                    .accessibilityHidden(true)
                Spacer(minLength: CheinSpace.side)
                HStack(spacing: 6) {
                    Circle()
                        .fill(ended ? CheinColor.textTertiary : CheinColor.success)
                        .frame(width: 6, height: 6)
                    Text(status.text(lang))
                        .font(.chein(.footnote, weight: .semibold))
                        .foregroundStyle(CheinColor.textPrimary)
                }
                .padding(.horizontal, 10)
                .frame(minHeight: 28)
                .background(CheinColor.surface, in: Capsule())
                .shadow(color: .black.opacity(0.10), radius: 4, y: 2)
                .accessibilityElement(children: .combine)
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.top, -42)
            Text(activity.title.text(lang))
                .font(.cheinSerif(28, relativeTo: .title))
                .foregroundStyle(CheinColor.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, CheinSpace.side)
                .padding(.top, CheinSpace.side)
                .accessibilityAddTraits(.isHeader)
            if !activity.dates.zh.isEmpty || !activity.redeem.zh.isEmpty {
                OfficeWrap(spacing: CheinRadius.s) {
                    if !activity.dates.zh.isEmpty { meta("calendar", activity.dates) }
                    if !activity.redeem.zh.isEmpty { meta("clock", activity.redeem) }
                }
                .padding(.horizontal, CheinSpace.side)
                .padding(.top, 6)
            }
            if !activity.tags.isEmpty {
                OfficeWrap(spacing: CheinRadius.xs) {
                    ForEach(Array(activity.tags.enumerated()), id: \.offset) { _, tag in
                        Text(tag.text(lang))
                            .font(.chein(.footnote))
                            .foregroundStyle(CheinColor.textSecondary)
                            .padding(.horizontal, 11)
                            .frame(minHeight: 26)
                            .overlay { Capsule().strokeBorder(CheinColor.textPrimary.opacity(0.12), lineWidth: 1) }
                    }
                }
                .padding(.horizontal, CheinSpace.side)
                .padding(.top, 14)
            }
            HStack(spacing: 0) {
                ForEach(rounds) { round in
                    Button { onRound(round) } label: {
                        VStack(spacing: 9) {
                            Image(systemName: round.symbol)
                                .font(.chein(.title3))
                                .foregroundStyle(CheinColor.textPrimary)
                                .frame(width: 56, height: 56)
                                .background(CheinColor.surface, in: Circle())
                                .shadow(color: .black.opacity(0.10), radius: 1.5, y: 1)
                            Text(round.title.text(lang))
                                .font(.chein(.footnote))
                                .foregroundStyle(CheinColor.textPrimary)
                        }
                        .frame(maxWidth: .infinity)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(OfficePressStyle())
                    .accessibilityLabel(Text(round.title.text(lang)))
                }
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.top, 28)
        }
    }

    /// The cover runs under the transparent navigation bar and fades into the ground (`.cdirect-hero`).
    private var cover: some View {
        CheinPicture(activity.cover)
            .frame(height: 258)
            .frame(maxWidth: .infinity)
            .overlay {
                LinearGradient(
                    stops: [
                        .init(color: .black.opacity(0.34), location: 0),
                        .init(color: .clear, location: 0.38),
                        .init(color: .clear, location: 0.62),
                        .init(color: CheinColor.ground, location: 1)
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )
            }
            .clipped()
            .ignoresSafeArea(.container, edges: .top)
            .accessibilityHidden(true)
    }

    private func meta(_ symbol: String, _ copy: CheinCopy) -> some View {
        HStack(spacing: 6) {
            Image(systemName: symbol)
                .font(.chein(.caption))
            Text(copy.text(lang))
                .font(.chein(.subhead))
        }
        .foregroundStyle(CheinColor.textSecondary)
    }
}

/// The four hero shortcuts (商家 / 成员 / 团码 / 更多).
enum L09DirRound: String, CaseIterable, Identifiable {
    case merchants, members, code, more

    var id: String { rawValue }

    var title: CheinCopy {
        switch self {
        case .merchants: CheinCopy(zh: "商家", en: "Merchants")
        case .members: CheinCopy(zh: "成员", en: "Members")
        case .code: CheinCopy(zh: "团码", en: "Group code")
        case .more: CheinCopy(zh: "更多", en: "More")
        }
    }

    var symbol: String {
        switch self {
        case .merchants: "cup.and.saucer"
        case .members: "person.2"
        case .code: "qrcode"
        case .more: "pencil"
        }
    }
}

/// `.cdirect-sec`: 22 pt bold section title with an optional trailing jump (台账 >).
struct L09DirSection: View {
    let title: CheinCopy
    var jump: CheinCopy?
    var onJump: (() -> Void)?
    @Environment(\.cheinLang) private var lang

    var body: some View {
        HStack(alignment: .center) {
            OfficeText(copy: title, style: .title2, weight: .bold)
                .accessibilityAddTraits(.isHeader)
            Spacer(minLength: CheinSpace.side)
            if let jump, let onJump {
                Button(action: onJump) {
                    HStack(spacing: 3) {
                        Text(jump.text(lang))
                            .font(.chein(.subhead, weight: .medium))
                        Image(systemName: "chevron.right")
                            .font(.chein(.caption, weight: .semibold))
                    }
                    .foregroundStyle(CheinColor.textSecondary)
                    .frame(minHeight: CheinHit.minimum)
                    .contentShape(Rectangle())
                }
                .buttonStyle(OfficePressStyle())
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, 32)
        .padding(.bottom, CheinRadius.s)
    }
}

/// `.cdirect-stats`: three numbers on one card, hairlines between the columns.
struct L09DirStats: View {
    let items: [(String, CheinCopy)]
    @Environment(\.cheinLang) private var lang

    var body: some View {
        HStack(alignment: .top, spacing: 0) {
            ForEach(Array(items.enumerated()), id: \.offset) { index, item in
                VStack(alignment: .leading, spacing: 4) {
                    Text(item.0)
                        .font(.chein(.largeTitle, weight: .heavy))
                        .monospacedDigit()
                        .foregroundStyle(CheinColor.textPrimary)
                    Text(item.1.text(lang))
                        .font(.chein(.footnote))
                        .foregroundStyle(CheinColor.textTertiary)
                }
                .padding(.horizontal, CheinSpace.side)
                .frame(maxWidth: .infinity, alignment: .leading)
                .overlay(alignment: .leading) {
                    if index > 0 {
                        Rectangle().fill(CheinColor.textPrimary.opacity(0.10)).frame(width: 0.5)
                    }
                }
                .accessibilityElement(children: .combine)
            }
        }
        .padding(.vertical, 18)
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
        .padding(.horizontal, CheinSpace.side)
    }
}

/// `.cdirect-theme`: 92 pt cover, title, facts, two soft pills and 打开剧情与玩法 >.
struct L09DirThemeCard: View {
    let activity: L09DirActivity
    let action: () -> Void
    @Environment(\.cheinLang) private var lang

    var body: some View {
        Button(action: action) {
            HStack(alignment: .top, spacing: CheinRadius.s) {
                CheinPicture(activity.cover)
                    .frame(width: 92, height: 92)
                    .clipShape(CheinRadius.continuous(CheinRadius.s))
                VStack(alignment: .leading, spacing: 0) {
                    Text(activity.title.text(lang))
                        .font(.chein(.body, weight: .bold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .lineLimit(2)
                    Text(activity.themeLine.text(lang))
                        .font(.chein(.caption))
                        .foregroundStyle(CheinColor.textSecondary)
                        .padding(.top, 1)
                    HStack(spacing: 6) {
                        ForEach(Array(activity.themePills.enumerated()), id: \.offset) { _, pill in
                            Text(pill.0.text(lang))
                                .font(.chein(.caption, weight: pill.1 ? .bold : .medium))
                                .foregroundStyle(pill.1 ? CheinColor.success : CheinColor.textPrimary)
                                .padding(.horizontal, 8)
                                .frame(minHeight: 21)
                                .background(CheinColor.raised, in: Capsule())
                        }
                    }
                    .padding(.top, 6)
                    HStack(spacing: 3) {
                        Text(CheinCopy(zh: "打开剧情与玩法", en: "Open story and play").text(lang))
                            .font(.chein(.footnote, weight: .semibold))
                        Image(systemName: "chevron.right")
                            .font(.chein(.caption, weight: .semibold))
                    }
                    .foregroundStyle(CheinColor.textPrimary)
                    .padding(.top, 6)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(CheinRadius.s)
            .frame(maxWidth: .infinity, minHeight: 116, alignment: .topLeading)
            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
            .contentShape(CheinRadius.continuous(CheinRadius.card))
        }
        .buttonStyle(OfficePressStyle())
        .padding(.horizontal, CheinSpace.side)
        .accessibilityLabel(Text(CheinCopy(zh: "打开剧情与玩法", en: "Open story and play").text(lang)))
    }
}

/// `.cdirect-next`: the upcoming sessions, a dot per slot and the kind capsule on the right.
struct L09DirNextCard: View {
    let slots: [L09DirSlot]
    @Environment(\.cheinLang) private var lang

    var body: some View {
        VStack(alignment: .leading, spacing: 22) {
            ForEach(slots) { slot in
                HStack(alignment: .top, spacing: CheinRadius.s) {
                    Circle()
                        .fill(CheinColor.textPrimary)
                        .frame(width: 8, height: 8)
                        .padding(.top, 7)
                    VStack(alignment: .leading, spacing: 0) {
                        Text(slot.when.text(lang))
                            .font(.chein(.subhead, weight: .bold))
                            .foregroundStyle(CheinColor.textPrimary)
                        Text(slot.line.text(lang))
                            .font(.chein(.footnote))
                            .foregroundStyle(CheinColor.textTertiary)
                        Text(slot.arrive.text(lang))
                            .font(.chein(.caption))
                            .foregroundStyle(CheinColor.textTertiary)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    Text(slot.kind.text(lang))
                        .font(.chein(.caption))
                        .foregroundStyle(CheinColor.textPrimary)
                        .padding(.horizontal, 10)
                        .frame(minHeight: 24)
                        .background(CheinColor.raised, in: Capsule())
                }
                .accessibilityElement(children: .combine)
            }
        }
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
        .padding(.horizontal, CheinSpace.side)
    }
}

/// `.cdirect-trow`: one inset-grouped list of the live tools — 30 pt accent tile, title, value, chevron.
struct L09DirToolsCard: View {
    let tools: [L09DirTool]
    let onTool: (L09DirTool) -> Void
    @Environment(\.cheinLang) private var lang

    var body: some View {
        OfficeCard {
            ForEach(Array(tools.enumerated()), id: \.element.id) { index, tool in
                Button { onTool(tool) } label: {
                    HStack(spacing: CheinRadius.s) {
                        Image(systemName: tool.symbol)
                            .font(.chein(.footnote, weight: .semibold))
                            .foregroundStyle(CheinPaper.onAccent)
                            .frame(width: 30, height: 30)
                            .background(CheinColor.accent, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                        Text(tool.title.text(lang))
                            .font(.chein(.body))
                            .foregroundStyle(CheinColor.textPrimary)
                            .frame(maxWidth: .infinity, alignment: .leading)
                        if let value = tool.value {
                            Text(value.text(lang))
                                .font(.chein(.body).monospacedDigit())
                                .foregroundStyle(CheinColor.textTertiary)
                        }
                        Image(systemName: "chevron.right")
                            .font(.chein(.footnote, weight: .semibold))
                            .foregroundStyle(CheinColor.textTertiary.opacity(0.6))
                    }
                    .padding(.horizontal, CheinSpace.side)
                    .frame(minHeight: 56)
                    .contentShape(Rectangle())
                }
                .buttonStyle(OfficePressStyle())
                .overlay(alignment: .top) {
                    if index > 0 {
                        Rectangle()
                            .fill(CheinColor.textPrimary.opacity(0.10))
                            .frame(height: 0.5)
                            .padding(.leading, 58)
                    }
                }
            }
        }
    }
}

/// `.cdirect-foot`: 退出与暂停规则 above the one primary pill, docked at the bottom over a fade into the ground.
struct L09DirFoot: View {
    /// nil: the live page has no primary for this stage (only 退出与暂停规则 stays).
    let title: CheinCopy?
    let enabled: Bool
    var busy: Bool = false
    let onRules: () -> Void
    let action: () -> Void
    @Environment(\.cheinLang) private var lang

    var body: some View {
        VStack(spacing: 0) {
            Button(action: onRules) {
                HStack(spacing: 5) {
                    Image(systemName: "info.circle")
                    Text(CheinCopy(zh: "退出与暂停规则", en: "Leave and pause rules").text(lang))
                    Image(systemName: "chevron.right")
                        .font(.chein(.caption, weight: .semibold))
                }
                .font(.chein(.footnote))
                .foregroundStyle(CheinColor.textTertiary)
                .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                .contentShape(Rectangle())
            }
            .buttonStyle(OfficePressStyle())
            if let title {
                Button(action: action) {
                    HStack(spacing: CheinRadius.xs) {
                        Text(title.text(lang))
                        if busy { ProgressView().tint(CheinColor.primaryText) }
                    }
                }
                .buttonStyle(CheinButtonStyle(.primary, fullWidth: true))
                .disabled(!enabled || busy)
                .accessibilityLabel(Text(title.text(lang)))
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, 18)
        .padding(.bottom, CheinRadius.xs)
        .background {
            // `.cdirect-foot` background: transparent → ground within the first 26 pt, solid below, so the
            // scrolled sections never show through the rules link (parity club-director).
            VStack(spacing: 0) {
                LinearGradient(colors: [CheinColor.ground.opacity(0), CheinColor.ground], startPoint: .top, endPoint: .bottom)
                    .frame(height: 26)
                CheinColor.ground
            }
            .ignoresSafeArea(edges: .bottom)
            .accessibilityHidden(true)
        }
    }
}
