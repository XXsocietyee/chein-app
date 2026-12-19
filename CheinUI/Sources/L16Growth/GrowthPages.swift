import SwiftUI
import CheinDesign

private enum GrowthSheet: Identifiable {
    case stat(String)
    case badge(L16Badge)
    var id: String {
        switch self {
        case .stat(let key): "stat-\(key)"
        case .badge(let badge): "badge-\(badge.id)"
        }
    }
}

struct GrowthCenterPage: View {
    @Environment(\.cheinLang) private var lang
    @EnvironmentObject private var bus: L16Bus
    let state: String
    @State private var phase: String
    @State private var sheet: GrowthSheet?
    @State private var burst = 0

    private let stats: [(String, CheinCopy, String, String)] = [
        ("探索值", CheinCopy(zh: "探索值", en: "Exploration points"), "1,280", ""),
        ("徽章", CheinCopy(zh: "徽章", en: "Badges"), "6", "枚"),
        ("完成路线", CheinCopy(zh: "完成路线", en: "Completed routes"), "3", "条"),
        ("探索距离", CheinCopy(zh: "探索距离", en: "Exploration distance"), "42.6", "km"),
    ]

    init(state: String) {
        self.state = state
        _phase = State(initialValue: state)
    }

    private var title: CheinCopy { CheinCopy(zh: "成长中心", en: "Growth") }
    private var showsLevel: Bool { !["signed-out", "no-permission", "loading", "error"].contains(phase) }
    private var empty: Bool { phase == "empty" }
    private var featured: [L16Badge] { L16Library.badges[0].items.filter { !$0.locked } }

    var body: some View {
        L16Page(title: title) {
            switch phase {
            case "signed-out":
                L16Status(symbol: "person", title: CheinCopy(zh: "登录后查看成长记录", en: "Sign in to view your growth record"), actionTitle: CheinCopy(zh: "登录", en: "Sign in")) { bus.push(CheinLink.to("login"), lang: lang) }
            case "no-permission":
                L16Status(symbol: "lock", title: CheinCopy(zh: "当前身份不能查看成长记录", en: "Your current role can't view growth records"), actionTitle: CheinCopy(zh: "刷新", en: "Refresh")) { reload() }
            case "normal", "celebrate", "loading", "empty", "error":
                if showsLevel { levelCard }
                summary
                if !empty {
                    L16Section(title: CheinCopy(zh: "我的足迹", en: "My footprints").text(lang), trailing: CheinCopy(zh: "Lv.6 城市探索者", en: "Lv.6 City Explorer").text(lang))
                    footprint
                }
                L16Section(title: CheinCopy(zh: "我的徽章", en: "My badges").text(lang), trailing: empty ? "0" : "\(featured.count)")
                badgesBlock
                if phase == "celebrate" {
                    L16PopIn {
                        L16Banner(text: CheinCopy(zh: "新徽章「夜行者」已点亮！", en: "New badge “Night Walker” lit up!").text(lang), systemName: "sparkles", tone: CheinColor.accent)
                    }
                }
            default:
                EmptyView()
            }
        }
        .overlay { L16Confetti(token: burst) }
        .onAppear {
            guard phase == "celebrate" else { return }
            Task { @MainActor in
                try? await Task.sleep(nanoseconds: 300_000_000)
                burst += 1
            }
        }
        .animation(CheinMotion.pop, value: phase)
        .onChange(of: bus.sheetClear) { _, _ in sheet = nil }
        .l16Sheet(item: $sheet, full: sheetIsFull) { item in
            switch item {
            case .stat(let key):
                statSheet(key)
            case .badge(let badge):
                L16BadgeDetail(badge: badge) { sheet = nil }
            }
        }
    }

    private var levelCard: some View {
        let days = lang == .en ? ["M", "T", "W", "T", "F", "S", "S"] : ["一", "二", "三", "四", "五", "六", "日"]
        return L16Card {
            HStack(alignment: .firstTextBaseline) {
                Text(CheinCopy(zh: "Lv.6 城市探索者", en: "Lv.6 City Explorer").text(lang))
                    .font(.chein(.title3, weight: .bold))
                    .accessibilityLabel(Text(CheinCopy(zh: "等级 6，1280 / 1500 经验，连续探索 5 天", en: "Level 6, 1280 / 1500 XP, streak explore 5 days").text(lang)))
                    .foregroundStyle(CheinColor.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: CheinSpace.side)
                Text(CheinCopy(zh: "再 220 经验升级", en: "220 XP to next level").text(lang))
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .multilineTextAlignment(.trailing)
            }
            L16Meter(fraction: 1280.0 / 1500.0, fill: CheinColor.accent)
            Text(lang == .en ? "1,280 / 1,500 XP" : "1,280 / 1,500 EXP")
                .font(.chein(.caption))
                .foregroundStyle(CheinColor.textSecondary)
            HStack(spacing: CheinRadius.xs) {
                ForEach(days.indices, id: \.self) { i in
                    VStack(spacing: CheinRadius.xs) {
                        ZStack {
                            Circle().fill(i < 5 ? CheinColor.warning : CheinColor.secondaryFill)
                            if i < 5 {
                                Image(systemName: "checkmark")
                                    .font(.chein(.caption, weight: .bold))
                                    .foregroundStyle(CheinColor.primaryText)
                            }
                        }
                        .frame(width: CheinRadius.l, height: CheinRadius.l)
                        Text(days[i])
                            .font(.chein(.caption))
                            .foregroundStyle(CheinColor.textTertiary)
                    }
                    .frame(maxWidth: .infinity)
                    .accessibilityLabel(Text(i < 5
                        ? CheinCopy(zh: "已探索", en: "Explored").text(lang)
                        : CheinCopy(zh: "未探索", en: "Not explored").text(lang)))
                }
            }
            .accessibilityElement(children: .contain)
            .accessibilityLabel(Text(CheinCopy(zh: "本周已探索 5 天", en: "Explored this week 5 days").text(lang)))
            Text(CheinCopy(zh: "🔥 连续探索 5 天 · 今天再走 1 站就能保持", en: "🔥 5-day streak · walk 1 more stop today to keep it").text(lang))
                .font(.chein(.caption))
                .foregroundStyle(CheinColor.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .accessibilityElement(children: .combine)
    }

    private var summary: some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            HStack(spacing: CheinSpace.side) {
                Circle()
                    .fill(CheinColor.warning)
                    .frame(width: CheinSpace.hit, height: CheinSpace.hit)
                    .overlay {
                        Text(CheinCopy(zh: "城", en: "城").text(lang))
                            .font(.chein(.body, weight: .bold))
                            .foregroundStyle(CheinColor.primaryText)
                    }
                Text(CheinCopy(zh: "城瘾玩家", en: "Chein player").text(lang))
                    .font(.chein(.body, weight: .bold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: CheinSpace.side)
                HStack(alignment: .firstTextBaseline, spacing: CheinRadius.xs) {
                    if phase == "loading" {
                        RoundedRectangle(cornerRadius: CheinRadius.xs, style: .continuous)
                            .fill(CheinColor.surface)
                            .frame(width: CheinSpace.hit * 2 - CheinRadius.xs, height: CheinSpace.sectionTop)
                    } else {
                        Text(empty ? "0" : "450")
                            .font(.chein(.largeTitle, weight: .bold))
                            .foregroundStyle(CheinColor.textPrimary)
                    }
                    Text(CheinCopy(zh: "积分", en: "pts").text(lang))
                        .font(.chein(.caption))
                        .foregroundStyle(CheinColor.textSecondary)
                }
            }
            .padding(.horizontal, CheinSpace.side)
            L16Group {
                L16LinkRow(
                    title: empty
                        ? CheinCopy(zh: "总积分榜", en: "Points leaderboard").text(lang)
                        : CheinCopy(zh: "总积分榜 · 第 2 名", en: "#2 on the points leaderboard").text(lang),
                    value: CheinCopy(zh: "查看榜单", en: "View leaderboard").text(lang)
                ) { bus.push(CheinLink.to("leaderboard"), lang: lang) }
            }
        }
    }

    @ViewBuilder
    private var footprint: some View {
        if phase == "loading" {
            L16Group {
                ForEach(0..<4, id: \.self) { _ in
                    GeometryReader { geo in
                        HStack(spacing: 0) {
                            RoundedRectangle(cornerRadius: CheinRadius.xs, style: .continuous)
                                .fill(CheinColor.secondaryFill)
                                .frame(width: geo.size.width * 0.3, height: CheinSpace.side)
                            Spacer(minLength: 0)
                            RoundedRectangle(cornerRadius: CheinRadius.xs, style: .continuous)
                                .fill(CheinColor.secondaryFill)
                                .frame(width: geo.size.width * 0.2, height: CheinSpace.side)
                        }
                    }
                    .frame(height: CheinSpace.side)
                    .padding(.horizontal, CheinSpace.side)
                    .padding(.vertical, CheinSpace.side)
                }
            }
        } else {
            L16Group {
                ForEach(stats.indices, id: \.self) { i in
                    let row = stats[i]
                    Button {
                        sheet = .stat(row.0)
                    } label: {
                        HStack(spacing: CheinSpace.side) {
                            Text(row.1.text(lang))
                                .font(.chein(.body))
                                .foregroundStyle(CheinColor.textPrimary)
                                .fixedSize(horizontal: false, vertical: true)
                            Spacer(minLength: CheinSpace.side)
                            HStack(alignment: .firstTextBaseline, spacing: 0) {
                                Text(phase == "error" ? "—" : row.2)
                                    .font(.chein(.title3, weight: .bold))
                                    .foregroundStyle(CheinColor.textPrimary)
                                Text(unit(row.3))
                                    .font(.chein(.caption))
                                    .foregroundStyle(CheinColor.textTertiary)
                                    .fixedSize(horizontal: false, vertical: true)
                                    .frame(minWidth: CheinSpace.side, alignment: .leading)
                            }
                        }
                        .frame(minHeight: CheinSpace.rowHeight)
                        .padding(.horizontal, CheinSpace.side)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(L16Press())
                }
            }
        }
    }

    private func reload() {
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 900_000_000)
            phase = "normal"
        }
    }

    private func unit(_ raw: String) -> String {
        switch raw {
        case "枚": return lang == .en ? "" : "枚"
        case "条": return "条"
        default: return raw
        }
    }

    @ViewBuilder
    private var badgesBlock: some View {
        if phase == "loading" {
            RoundedRectangle(cornerRadius: CheinRadius.m, style: .continuous)
                .fill(CheinColor.surface)
                .frame(height: CheinSpace.rowHeight + CheinRadius.xs)
                .padding(.horizontal, CheinSpace.side)
        } else if phase == "error" {
            L16Card {
                Text(CheinCopy(zh: "成长数据没有加载出来", en: "Growth data didn't load").text(lang))
                    .font(.chein(.body))
                    .foregroundStyle(CheinColor.textPrimary)
                    .frame(maxWidth: .infinity)
                CheinButton(CheinCopy(zh: "重试", en: "Retry").text(lang), kind: .secondary) { reload() }
            }
        } else if empty {
            L16Card {
                Image(systemName: "star")
                    .font(.chein(.title2))
                    .foregroundStyle(CheinColor.textTertiary)
                    .frame(maxWidth: .infinity)
                Text(CheinCopy(zh: "还没有点亮任何徽章", en: "No badges lit up yet").text(lang))
                    .font(.chein(.body))
                    .foregroundStyle(CheinColor.textPrimary)
                    .frame(maxWidth: .infinity)
                CheinButton(CheinCopy(zh: "去探索", en: "Explore").text(lang)) { bus.push(CheinLink.to("roam"), lang: lang) }
            }
        } else {
            L16Group {
                ForEach(featured) { badge in
                    Button {
                        sheet = .badge(badge)
                    } label: {
                        HStack(spacing: CheinSpace.side) {
                            Text(badge.glyph)
                                .font(.chein(.body, weight: .bold))
                                .foregroundStyle(CheinColor.primaryText)
                                .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                                .background(badge.tone.color, in: CheinRadius.continuous(CheinRadius.s))
                            VStack(alignment: .leading, spacing: CheinRadius.xs) {
                                Text(badge.name.text(lang))
                                    .font(.chein(.body, weight: .semibold))
                                    .foregroundStyle(CheinColor.textPrimary)
                                Text(badge.earned?.text(lang) ?? "")
                                    .font(.chein(.footnote))
                                    .foregroundStyle(CheinColor.textSecondary)
                            }
                            Spacer(minLength: CheinSpace.side)
                            Image(systemName: "chevron.right")
                                .font(.chein(.footnote, weight: .semibold))
                                .foregroundStyle(CheinColor.textTertiary)
                        }
                        .frame(minHeight: CheinSpace.rowHeight)
                        .padding(.horizontal, CheinSpace.side)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(L16Press())
                }
                L16LinkRow(title: CheinCopy(zh: "查看全部徽章", en: "View all badges").text(lang)) {
                    bus.push(CheinLink.to("badges"), lang: lang)
                }
            }
        }
    }

    private func statSheet(_ key: String) -> some View {
        let copy = statCopy(key)
        let isBadge = key == "徽章"
        return L16Sheet(title: copy.0) {
            Text(copy.1.text(lang))
                .font(.chein(.body))
                .foregroundStyle(CheinColor.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
            CheinButton((isBadge ? CheinCopy(zh: "查看徽章", en: "View badge") : CheinCopy(zh: "知道了", en: "Got it")).text(lang)) {
                sheet = nil
                if isBadge { bus.push(CheinLink.to("badges"), lang: lang) }
            }
        }
    }

    private var sheetIsFull: Bool {
        if case .badge = sheet { return true }
        return false
    }

    private func statCopy(_ key: String) -> (CheinCopy, CheinCopy) {
        switch key {
        case "徽章":
            return (CheinCopy(zh: "徽章", en: "Badges"), CheinCopy(zh: "在城市里完成特定挑战会点亮徽章。", en: "Complete specific challenges in the city to light up badges."))
        case "完成路线":
            return (CheinCopy(zh: "完成路线", en: "Completed routes"), CheinCopy(zh: "完整走完一条主题路线即计入。", en: "Counts once you complete a themed route in full."))
        case "探索距离":
            return (CheinCopy(zh: "探索距离", en: "Exploration distance"), CheinCopy(zh: "漫游与主题中记录的步行距离。", en: "Walking distance recorded in Roam and Themes."))
        default:
            return (CheinCopy(zh: "探索值", en: "Exploration points"), CheinCopy(zh: "完成打卡、任务和主题都会获得探索值，用于升级。", en: "Check-ins, tasks, and themes earn exploration points toward leveling up."))
        }
    }
}

struct LeaderboardPage: View {
    @Environment(\.cheinLang) private var lang
    @EnvironmentObject private var bus: L16Bus
    let state: String
    @State private var phase: String
    @State private var growth = false

    init(state: String) {
        self.state = state
        _phase = State(initialValue: state)
        _growth = State(initialValue: false)
    }

    private var title: CheinCopy { CheinCopy(zh: "完整排行榜", en: "Leaderboard") }
    private var total: Bool { phase == "total" }
    private var rows: [L16BoardRow] { total ? L16Library.totalBoard : L16Library.weekBoard }
    private var me: (rank: Int, points: Int) { total ? L16Library.totalMe : L16Library.weekMe }
    private var unit: String {
        if growth { return lang == .en ? "XP" : "EXP" }
        return CheinCopy(zh: "积分", en: "pts").text(lang)
    }

    private var showsBoard: Bool { phase == "normal" || phase == "total" }

    var body: some View {
        L16Page(title: title, footer: {
            if showsBoard {
                rankRow(place: me.rank, name: CheinCopy(zh: "我", en: "我").text(lang), mark: "我", tone: .warning, score: growth ? L16Format.growthPoints(me.points) : me.points, mine: true) {
                    bus.push(CheinLink.to("growth"), lang: lang)
                }
                .padding(.bottom, CheinSpace.side)
                .background(CheinColor.ground)
            }
        }) {
            controls
            switch phase {
            case "loading":
                RoundedRectangle(cornerRadius: CheinRadius.m, style: .continuous)
                    .fill(CheinColor.surface)
                    .frame(height: CheinSpace.rowHeight * 2 + CheinSpace.titleToContent)
                    .padding(.horizontal, CheinSpace.side)
                L16ListSkeleton()
            case "empty":
                L16Status(symbol: "trophy", title: CheinCopy(zh: "这张榜还没有人上榜", en: "No one is on this leaderboard yet"), detail: CheinCopy(zh: "完成一次打卡就能上榜", en: "Check in once to make the leaderboard"), actionTitle: CheinCopy(zh: "去探索", en: "Explore")) { bus.push(CheinLink.to("roam"), lang: lang) }
            case "error":
                L16Status(symbol: "exclamationmark.triangle", title: CheinCopy(zh: "排行榜加载失败", en: "Couldn't load the leaderboard"), detail: L16Network.detail, actionTitle: CheinCopy(zh: "重试", en: "Retry")) { reloadBoard() }
            case "no-permission":
                L16Status(symbol: "lock", title: CheinCopy(zh: "当前内容无法查看", en: "This content can't be viewed right now"), actionTitle: CheinCopy(zh: "返回", en: "Back")) { bus.pop() }
            case "normal", "total":
                board
            default:
                EmptyView()
            }
        }
    }

    private func reloadBoard() {
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 900_000_000)
            phase = "normal"
        }
    }

    private var controls: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: CheinSpace.side) {
                period
                Spacer(minLength: CheinSpace.side)
                metrics
            }
            VStack(alignment: .leading, spacing: CheinSpace.side) {
                period
                metrics
            }
        }
        .padding(.horizontal, CheinSpace.side)
    }

    private var period: some View {
        L16Segment(
            titles: [CheinCopy(zh: "周榜", en: "Weekly"), CheinCopy(zh: "总榜", en: "All-time")],
            index: total ? 1 : 0
        ) { index in
            phase = index == 0 ? "normal" : "total"
        }
    }

    private var metrics: some View {
        HStack(spacing: CheinRadius.xs) {
            L16Chip(title: CheinCopy(zh: "积分榜", en: "Points").text(lang), isOn: !growth) { growth = false }
            L16Chip(title: CheinCopy(zh: "成长榜", en: "Growth").text(lang), isOn: growth) { growth = true }
        }
    }

    private var board: some View {
        let scored = rows.map { row -> (L16BoardRow, Int) in
            (row, growth ? L16Format.growthPoints(row.points) : row.points)
        }
        let podium = [scored[1], scored[0], scored[2]]
        let ranks = [2, 1, 3]
        return VStack(spacing: CheinSpace.cardGap) {
            HStack(alignment: .bottom, spacing: CheinSpace.side) {
                ForEach(podium.indices, id: \.self) { i in
                    podiumColumn(podium[i].0, score: podium[i].1, rank: ranks[i])
                }
            }
            .padding(.horizontal, CheinSpace.side)
            ForEach(Array(scored.dropFirst(3).enumerated()), id: \.offset) { offset, item in
                L16Arrive(index: offset) {
                    rankRow(place: offset + 4, name: item.0.name.text(lang), mark: item.0.mark, tone: item.0.tone, score: item.1, mine: false) {
                        bus.push(CheinLink.to("user-profile"), lang: lang)
                    }
                }
            }
        }
    }

    private func podiumColumn(_ row: L16BoardRow, score: Int, rank: Int) -> some View {
        Button {
            bus.push(CheinLink.to("user-profile"), lang: lang)
        } label: {
            VStack(spacing: CheinRadius.xs) {
                if rank == 1 {
                    Image(systemName: "star")
                        .font(.chein(.body))
                        .foregroundStyle(CheinColor.warning)
                }
                ZStack(alignment: .bottom) {
                    Text(row.mark)
                        .font(.chein(.title3, weight: .bold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .frame(width: rank == 1 ? CheinSpace.rowHeight + CheinRadius.s : CheinSpace.fieldHeight, height: rank == 1 ? CheinSpace.rowHeight + CheinRadius.s : CheinSpace.fieldHeight)
                        .background(row.tone.color, in: Circle())
                        .overlay(Circle().stroke(CheinColor.warning, lineWidth: CheinRadius.xs / 2))
                    Text("\(rank)")
                        .font(.chein(.caption, weight: .bold))
                        .foregroundStyle(CheinColor.primaryText)
                        .frame(width: CheinSpace.titleToContent, height: CheinSpace.titleToContent)
                        .background(CheinColor.warning, in: Circle())
                        .offset(y: CheinRadius.xs)
                }
                Text(row.name.text(lang))
                    .font(.chein(.footnote, weight: .semibold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                Text("\(L16Format.grouped(score)) \(unit)")
                    .font(.chein(.caption))
                    .foregroundStyle(CheinColor.textTertiary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
        }
        .buttonStyle(L16Press())
    }

    private func rankRow(place: Int, name: String, mark: String, tone: L16Tone, score: Int, mine: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: CheinSpace.side) {
                Text("\(place)")
                    .font(.chein(.body, weight: .bold))
                    .foregroundStyle(CheinColor.textSecondary)
                    .frame(minWidth: CheinSpace.titleToContent)
                Text(mark)
                    .font(.chein(.body, weight: .bold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                    .background(tone.color, in: Circle())
                Text(name)
                    .font(.chein(.body, weight: .semibold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                if mine {
                    L16Tag(text: CheinCopy(zh: "我", en: "我").text(lang), tone: .warning)
                }
                Spacer(minLength: CheinSpace.side)
                Text("\(L16Format.grouped(score)) \(unit)")
                    .font(.chein(.body, weight: .bold))
                    .foregroundStyle(mine ? CheinColor.warning : CheinColor.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(minHeight: CheinSpace.rowHeight)
            .padding(.horizontal, CheinSpace.side)
            .background(mine ? CheinColor.surface : Color.clear, in: CheinRadius.continuous(CheinRadius.m))
            .padding(.horizontal, mine ? CheinSpace.side : 0)
            .contentShape(Rectangle())
        }
        .buttonStyle(L16Press())
    }
}
