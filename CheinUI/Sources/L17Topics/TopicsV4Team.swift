import SwiftUI
import CheinDesign
import CheinRoute

// Native v4 (owner review 12-19, `CheinFeature.v4Review1219`) for topic-detail: the 组队 card and the 开局前准备 row + sheet.
// Prototype: proto/pages/topic-template/topic.js on origin/proto/integrated-1218 (`tdDetailPane` teams, `prepRow`, `prepSheet`;
// states applied / prep-done / prep-night / prep-loading / prep-error / prep-refused / signed-out).
// Mini-program: pages/topic/index `_loadPrep` / `_buildPrep` (GET /api/play/setup {topicId}) and `startPrepPlay`
// (POST /api/orient/safety/check {topicId}; ORIENT_DISABLED / ORIENT_NOT_ORIENTEERING do not block).

/// GET /api/play/setup for a bought topic.
public enum L17LivePrepSetup: Sendable, Equatable {
    /// Neither a play window nor prep items: the row does not show (MP B1).
    case hidden
    case failed
    /// `windowText` empty when the window is unrestricted; `closed` when `openNow == false`.
    case loaded(items: [String], windowText: String, closed: Bool)
}

/// POST /api/orient/safety/check.
public enum L17LiveSafety: Sendable, Equatable {
    case allowed
    /// 按平台规则，现在不能开始这个主题。
    case refused
    case signedOut
    case failed
}

@MainActor
public protocol L17TopicPrepData: AnyObject {
    func l17PrepSetup(topicID: Int) async -> L17LivePrepSetup
    func l17SafetyCheck(topicID: Int) async -> L17LiveSafety
}

enum L17PrepPhase: Equatable {
    case ready, loading, failed, hidden
}

enum L17PrepV4 {
    static let sampleItems: [CheinCopy] = [
        L17Copy("已阅读安全须知，注意交通与人身安全", "Safety notice read; watch for traffic and personal safety"),
        L17Copy("手机电量充足，已开启定位", "Phone is well charged and location is on"),
        L17Copy("已和同行伙伴确认集合点", "Meeting point confirmed with your companions")
    ]
    static let night = L17Copy("夜间 20:00–06:00", "Night 20:00–06:00")
    static let day = L17Copy("白天 06:00–20:00", "Daytime 06:00–20:00")
    static let refusedNote = L17Copy("按平台规则，现在不能开始这个主题。", "Platform rules don’t allow starting this topic right now.")

    @MainActor static var provider: L17TopicPrepData? {
        CheinFeature.v4Review1219 ? CheinData.resolve(L17TopicPrepData.self) : nil
    }

    /// Sample states (topic.js: ticks reset when the state changes).
    @MainActor
    static func seed(_ store: L17PrepStore, state: String) {
        guard store.seeded != state else { return }
        store.seeded = state
        store.items = sampleItems
        store.checks = state == "prep-done" || state == "prep-refused" ? [true, true, true]
            : state == "applied" ? [true, false, false] : [false, false, false]
        store.phase = state == "prep-loading" ? .loading : state == "prep-error" ? .failed : .ready
        store.closed = state == "prep-night"
        store.windowText = store.closed ? night : day
        store.refused = false
        store.refuseOnStart = state == "prep-refused"
        store.liveTopicID = nil
    }

    /// Live: GET /api/play/setup (MP `_loadPrep`).
    @MainActor
    static func load(_ store: L17PrepStore, topicID: Int, provider: L17TopicPrepData) async {
        let key = "live-\(topicID)"
        if store.seeded != key {
            store.seeded = key
            store.refused = false
            store.refuseOnStart = false
            store.checks = []
            store.items = []
        }
        store.liveTopicID = topicID
        store.phase = .loading
        let read = await provider.l17PrepSetup(topicID: topicID)
        switch read {
        case .hidden:
            store.phase = .hidden
        case .failed:
            store.phase = .failed
        case .loaded(let items, let window, let closed):
            let kept = store.checks
            store.items = items.map { L17Copy($0, $0) }
            store.checks = items.indices.map { $0 < kept.count ? kept[$0] : false }
            store.windowText = window.isEmpty ? nil : window == night.zh ? night : window == day.zh ? day : L17Copy(window, window)
            store.closed = closed
            store.phase = .ready
        }
    }

    /// Row text and look (MP `_buildPrep` rowText / icon).
    struct Row {
        let symbol: String
        let text: CheinCopy
        var tint: Color = CheinColor.textPrimary
        var iconTint: Color = CheinColor.textPrimary
        var busy = false
    }

    @MainActor
    static func row(_ store: L17PrepStore) -> Row {
        switch store.phase {
        case .loading:
            return Row(symbol: "clock", text: L17Copy("正在加载…", "Loading…"), busy: true)
        case .failed:
            return Row(symbol: "exclamationmark.triangle", text: L17Copy("开局前准备加载失败 · 轻点重试", "Couldn’t load pre-round prep · tap to retry"),
                       tint: CheinColor.destructive, iconTint: CheinColor.destructive)
        case .ready, .hidden:
            if store.closed {
                let window = store.windowText ?? night
                return Row(symbol: "clock", text: L17Copy("开局前准备 · \(window.zh) 开放", "Pre-round prep · opens \(window.en)"))
            }
            let left = store.checks.filter { !$0 }.count
            if left > 0 {
                return Row(symbol: "info.circle", text: L17Copy("开局前准备 · 还有 \(left) 项未勾选", left == 1 ? "Pre-round prep · 1 item not ticked" : "Pre-round prep · \(left) items not ticked"))
            }
            return Row(symbol: "checkmark.circle", text: L17Copy("开局前准备 · 已全部勾选", "Pre-round prep · all ticked"), iconTint: CheinColor.success)
        }
    }
}

/// 开局前准备 row: loading / error (tap to retry) / night / n left / all ticked, and the signed-out row.
struct L17V4PrepRow: View {
    @ObservedObject var store: L17PrepStore
    let signedOut: Bool
    let onOpen: () -> Void
    let onRetry: () -> Void
    let onLogin: () -> Void
    @Environment(\.cheinLang) private var lang

    var body: some View {
        let row: L17PrepV4.Row = signedOut
            ? L17PrepV4.Row(symbol: "clock", text: L17Copy("开局前准备 · 登录并购买后可查看", "Pre-round prep · sign in and buy to see it"))
            : L17PrepV4.row(store)
        Button(action: {
            if signedOut { onLogin(); return }
            switch store.phase {
            case .loading: break
            case .failed: onRetry()
            default: onOpen()
            }
        }) {
            HStack(spacing: CheinRadius.s - 2) {
                if row.busy {
                    ProgressView().frame(width: 20, height: 20)
                } else {
                    L17Icon(name: row.symbol, style: .title3, color: row.iconTint)
                }
                L17Text(row.text, style: .subhead, color: row.tint)
                Spacer(minLength: L17Metric.tight)
                L17Icon(name: "chevron.right", style: .footnote, color: CheinColor.textTertiary)
            }
            .padding(CheinRadius.s + 2)
            .frame(minHeight: CheinSpace.cta)
            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
            .contentShape(Rectangle())
        }
        .buttonStyle(L17PressStyle())
        .padding(.top, CheinRadius.s)
        .accessibilityLabel(Text(row.text.text(lang)))
    }
}

/// 组队 card (topic.js teams): 已组 N 支队伍 / 还差 N 人; rows 开始时间 · 集合点, n/4, 还差 n 人 (hidden when full).
/// Bought: each row → 队伍详情, footer 「查看本场全部队伍 ›」 → 我的队伍 · 本场招募. Not bought: the card says 购买后可在地图上组队.
struct L17V4TeamsCard: View {
    struct Team: Identifiable {
        let id: String
        let title: CheinCopy
        let sub: CheinCopy
        let joined: Int
        let max: Int
        var missing: Int { Swift.max(0, max - joined) }
    }

    static let sample: [Team] = [
        Team(id: "tm1", title: L17Copy("周六下午 · 年份侦探队", "Sat afternoon · Year Detectives"),
             sub: L17Copy("12/13 14:00 · 思南公馆南门", "12/13 14:00 · Sinan Mansions south gate"), joined: 3, max: 4),
        Team(id: "tm2", title: L17Copy("周日夜行 · 钟声小组", "Sun night walk · Bell Chimes"),
             sub: L17Copy("12/14 19:00 · 大世界正门", "12/14 19:00 · Great World main gate"), joined: 2, max: 4),
        Team(id: "tm3", title: L17Copy("周日夜行 · 老码头四人组", "Sun night walk · Old Dock Four"),
             sub: L17Copy("12/14 19:30 · 大世界正门", "12/14 19:30 · Great World main gate"), joined: 4, max: 4)
    ]

    let teams: [Team]
    let bought: Bool
    let onTeam: (Team) -> Void
    let onAll: () -> Void
    let onLocked: () -> Void
    @Environment(\.cheinLang) private var lang

    private var need: Int { teams.reduce(0) { $0 + $1.missing } }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                L17Text(L17Copy("已组 \(teams.count) 支队伍", "\(teams.count) teams formed"), style: .footnote)
                Spacer()
                if need > 0 {
                    L17Text(L17Copy("还差 \(need) 人", "\(need) more needed"), style: .footnote, color: CheinColor.warning)
                }
            }
            .padding(.bottom, 6)
            ForEach(teams) { team in
                hairline
                if bought {
                    Button { onTeam(team) } label: { row(team) }
                        .buttonStyle(L17PressStyle())
                        .accessibilityLabel(Text("\(team.title.text(lang)) \(team.joined)/\(team.max)"))
                } else {
                    row(team)
                }
            }
            if bought {
                hairline
                Button(action: onAll) {
                    HStack(spacing: 4) {
                        L17Text(L17Copy("查看本场全部队伍", "See every team in this session"), style: .footnote, color: CheinColor.textSecondary)
                        L17Icon(name: "chevron.right", style: .caption, color: CheinColor.textSecondary)
                    }
                    .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                    .contentShape(Rectangle())
                }
                .buttonStyle(L17PressStyle())
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.vertical, CheinRadius.s + 2)
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
        .contentShape(Rectangle())
        .onTapGesture { if !bought { onLocked() } }
        .accessibilityElement(children: bought ? .contain : .combine)
        .accessibilityAddTraits(bought ? [] : .isButton)
    }

    private var hairline: some View {
        Rectangle().fill(CheinColor.textPrimary.opacity(0.1)).frame(height: 0.5)
    }

    private func row(_ team: Team) -> some View {
        HStack(spacing: CheinRadius.s - 2) {
            HStack(spacing: -6) {
                ForEach(0..<min(3, team.joined), id: \.self) { index in
                    L17Icon(name: ["person.fill", "figure.walk", "person.2.fill"][index % 3], style: .caption, color: CheinColor.textSecondary)
                        .frame(width: CheinSpace.titleToContent, height: CheinSpace.titleToContent)
                        .background(CheinColor.secondaryFill, in: Circle())
                        .overlay(Circle().stroke(CheinColor.surface, lineWidth: 1.5))
                }
            }
            .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                L17Text(team.title, style: .footnote, weight: .medium)
                L17Text(team.sub, style: .caption, color: CheinColor.textTertiary)
            }
            Spacer(minLength: L17Metric.tight)
            VStack(alignment: .trailing, spacing: 2) {
                L17Text(L17Copy("\(team.joined)/\(team.max)", "\(team.joined)/\(team.max)"), style: .subhead, weight: .semibold)
                if team.missing > 0 {
                    L17Text(L17Copy("还差 \(team.missing) 人", "\(team.missing) more needed"), style: .caption, color: CheinColor.warning)
                }
            }
            if bought {
                L17Icon(name: "chevron.right", style: .caption, color: CheinColor.textTertiary)
            }
        }
        .padding(.vertical, CheinRadius.s - 3)
        .contentShape(Rectangle())
    }
}
