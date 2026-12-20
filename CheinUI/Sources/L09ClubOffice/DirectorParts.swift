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

    var color: Color {
        switch self {
        case .plain: CheinColor.textSecondary
        case .ok: CheinColor.success
        case .warn: CheinColor.warning
        }
    }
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

/// The six console pills (`clubs-b-mini`), wrapped. Disabled while offline.
enum L09DirPill: String, CaseIterable, Identifiable {
    case unlock, teams, roles, incidents, broadcast, pauseStation

    var id: String { rawValue }

    var title: CheinCopy {
        switch self {
        case .unlock: CheinCopy(zh: "手动放行", en: "Manual release")
        case .teams: CheinCopy(zh: "队伍进度", en: "Team progress")
        case .roles: CheinCopy(zh: "角色分配", en: "Role assignment")
        case .incidents: CheinCopy(zh: "现场事件", en: "On-site events")
        case .broadcast: CheinCopy(zh: "定向广播", en: "Targeted broadcast")
        case .pauseStation: CheinCopy(zh: "暂停本站", en: "Pause this station")
        }
    }

    /// Sheets holding a textarea open full screen (owner rule in `proto.js`).
    var full: Bool {
        self == .unlock || self == .broadcast || self == .pauseStation
    }
}

/// A centred confirm (`P.openDialog`) and what its primary does.
enum L09DirAsk: String, Identifiable {
    case prepare, start, pauseRun, resume, end, hideBoard, showBoard, offline

    var id: String { rawValue }

    var title: CheinCopy {
        switch self {
        case .prepare: CheinCopy(zh: "进入准备", en: "Enter prep")
        case .start: CheinCopy(zh: "确认开局", en: "Confirm start")
        case .pauseRun: CheinCopy(zh: "确认暂停本局", en: "Confirm pause this session")
        case .resume: CheinCopy(zh: "确认恢复本局", en: "Confirm resume this session")
        case .end: CheinCopy(zh: "结束这场活动？", en: "End this event?")
        case .hideBoard: CheinCopy(zh: "隐藏榜单", en: "Hide leaderboard")
        case .showBoard: CheinCopy(zh: "显示榜单", en: "Show leaderboard")
        case .offline: CheinCopy(zh: "开始离线记录", en: "Start offline notes")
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
        case .pauseRun, .resume: return rules
        case .end:
            return CheinCopy(
                zh: "结束后不能再核销、不能再改队伍与角色；已产生的结算事实会保留。此操作不可撤销。",
                en: "After it ends, you can no longer redeem, or change teams and roles; settlement facts already generated are kept. This can’t be undone."
            )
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
        case .pauseRun, .resume: CheinCopy(zh: "确认提交", en: "Confirm submission")
        case .end: CheinCopy(zh: "结束活动", en: "End event")
        case .hideBoard, .showBoard: CheinCopy(zh: "确认", en: "Confirm")
        case .offline: CheinCopy(zh: "开始记录", en: "Start notes")
        }
    }

    var cancel: CheinCopy {
        switch self {
        case .end: CheinCopy(zh: "再想想", en: "Not now")
        case .offline: CheinCopy(zh: "暂不开始", en: "Not now")
        default: CheinCopy(zh: "取消", en: "Cancel")
        }
    }

    var destructive: Bool { self == .end }
}

/// `B.row({ title, sub, value, tone })` — a team / station row; tapping a team opens 队伍进度.
struct L09DirRow: View {
    let title: CheinCopy
    var subtitle: CheinCopy?
    var value: CheinCopy?
    var tone: L09DirTone = .plain
    var action: (() -> Void)?
    @Environment(\.cheinLang) private var lang

    var body: some View {
        OfficeLine(
            title: title.text(lang),
            subtitle: subtitle?.text(lang),
            value: value?.text(lang),
            valueColor: tone.color,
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
