import SwiftUI
import CheinDesign
import CheinAssets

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

/// proto/pages/member/growth.js `growth` (growthcenter/index): score card, 总积分榜, 我的足迹, 我的徽章.
struct GrowthCenterPage: View {
    @Environment(\.cheinLang) private var lang
    @EnvironmentObject private var bus: L16Bus
    let state: String
    @State private var phase: String
    @State private var sheet: GrowthSheet?
    @State private var burst = 0
    /// Live growth record (L16GrowthData); nil keeps the prototype sample.
    @State private var live: L16LiveGrowth?
    @State private var liveTick = 0

    private var stats: [(String, CheinCopy, String, String)] {
        guard let live else {
            return [
                ("探索值", CheinCopy(zh: "探索值", en: "Exploration points"), "1,280", ""),
                ("徽章", CheinCopy(zh: "徽章", en: "Badges"), "6", "枚"),
                ("完成路线", CheinCopy(zh: "完成主题", en: "Completed themes"), "3", "条"),
                ("探索距离", CheinCopy(zh: "累计距离", en: "Total distance"), "42.6", "km"),
            ]
        }
        let km: String = live.mileageKm.map { String(format: "%.1f", $0) } ?? "—"
        return [
            ("探索值", CheinCopy(zh: "探索值", en: "Exploration points"), live.experience.map { L16Format.grouped($0) } ?? "—", ""),
            ("徽章", CheinCopy(zh: "徽章", en: "Badges"), live.badgeCount.map { String($0) } ?? "—", "枚"),
            ("完成路线", CheinCopy(zh: "完成主题", en: "Completed themes"), live.completedTopics.map { String($0) } ?? "—", "条"),
            ("探索距离", CheinCopy(zh: "累计距离", en: "Total distance"), km, "km"),
        ]
    }

    init(state: String) {
        self.state = state
        _phase = State(initialValue: L16Live.data != nil && state == "normal" ? "loading" : state)
    }

    private var title: CheinCopy { CheinCopy(zh: "成长中心", en: "Growth") }
    private var empty: Bool { phase == "empty" }
    private var featured: [L16Badge] {
        if let live { return live.badges.enumerated().map { L16LiveMap.badge($0.element, index: $0.offset) }.filter { !$0.locked } }
        if L16Live.data != nil { return [] }
        return L16Library.badges[0].items.filter { !$0.locked }
    }

    var body: some View {
        L16Page(title: title) {
            VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                content
            }
            .id(phase)
        }
        .overlay { L16GrowConfetti(token: burst) }
        .task(id: liveTick) { await loadLive() }
        .onChange(of: phase) { _, next in
            if next == "normal", live == nil, L16Live.data != nil { liveTick += 1 }
        }
        .task(id: phase) {
            guard phase == "celebrate" else { return }
            try? await Task.sleep(nanoseconds: 300_000_000)
            guard !Task.isCancelled else { return }
            burst += 1
        }
        .l16Sheet(item: $sheet, full: sheetIsFull) { item in
            switch item {
            case .stat(let key):
                statSheet(key)
            case .badge(let badge):
                L16BadgeDetail(badge: badge) { sheet = nil }
            }
        }
    }

    @ViewBuilder
    private var content: some View {
        switch phase {
        case "signed-out":
            L16GrowStateBox(
                symbol: "person",
                title: CheinCopy(zh: "登录后查看成长记录", en: "Sign in to view your growth record"),
                actionTitle: CheinCopy(zh: "登录", en: "Sign in"),
                action: { bus.push(CheinLink.to("login"), lang: lang) }
            )
        case "no-permission":
            L16GrowStateBox(
                symbol: "lock",
                title: CheinCopy(zh: "当前身份不能查看成长记录", en: "Your current role can't view growth records"),
                actionTitle: CheinCopy(zh: "刷新", en: "Refresh"),
                busy: true,
                action: { phase = "normal" }
            )
        case "normal", "celebrate", "loading", "empty", "error":
            // growthcenter: card → 总积分榜 (16 below) → 我的足迹 (hidden for a new player) → 我的徽章. No level card
            // on this page (zz-opt.js: "Growth center is the mini-program page. It does not have this level card.").
            VStack(alignment: .leading, spacing: 0) {
                summary.l16GrowRise(0)
                GrowthSectionHeader(title: CheinCopy(zh: "我的徽章", en: "My badges"), trailing: CheinCopy(zh: "收集册", en: "Collection"), action: {
                    bus.push(CheinLink.to("badges"), lang: lang)
                })
                badgesBlock.l16GrowRise(2)
                if phase == "celebrate" {
                    L16PopIn {
                        L16Banner(
                            text: CheinCopy(zh: "新徽章「夜行者」已点亮！", en: "New badge “Night Walker” lit up!").text(lang),
                            systemName: "sparkles",
                            tone: CheinColor.accent
                        )
                    }
                    .padding(.top, CheinSpace.cardGap)
                }
            }
        default:
            EmptyView()
        }
    }

    // MARK: live data

    private var liveNickname: String? {
        guard let name = live?.nickname, !name.isEmpty else { return nil }
        return name
    }

    private var livePoints: String {
        guard let live else { return "450" }
        guard let points = live.points else { return "—" }
        return L16Format.grouped(points)
    }

    private func loadLive() async {
        guard state == "normal", let data = L16Live.data else { return }
        guard data.isSignedIn else { phase = "signed-out"; return }
        phase = "loading"
        let result = await data.growth()
        guard !Task.isCancelled else { return }
        switch result {
        case .loaded(let value):
            live = value
            phase = value.badges.isEmpty && (value.experience ?? 0) == 0 && (value.completedTopics ?? 0) == 0 ? "empty" : "normal"
        case .empty:
            phase = "empty"
        case .failed(let message):
            phase = message == "no-permission" ? "no-permission" : (message == "signed-out" ? "signed-out" : "error")
        case .loading:
            break
        }
    }

    // MARK: summary (`.gc-card` + `.gc-rank`)

    private var displayedPoints: String { phase == "error" ? "—" : (empty ? "0" : livePoints) }

    /// Reference 12-20 (`.gc-hero`): avatar + name / level line, the score at display size with 积分, then the four
    /// footprint figures in one row of equal columns, then the 总积分榜 card.
    private var summary: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: CheinRadius.s) {
                avatar
                    .frame(width: GrowthMetric.avatar, height: GrowthMetric.avatar)
                    .background(CheinColor.surface)
                    .clipShape(Circle())
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text(displayName)
                        .font(.chein(.title3, weight: .bold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                    if let levelLine {
                        Text(levelLine)
                            .font(.chein(.subhead))
                            .foregroundStyle(CheinColor.textSecondary)
                    }
                }
                Spacer(minLength: 0)
            }
            .padding(.horizontal, CheinSpace.side)
            HStack(alignment: .lastTextBaseline, spacing: CheinRadius.xs) {
                if phase == "loading" {
                    L16GrowBone(height: GrowthMetric.scoreBoneHeight, corner: CheinRadius.xs)
                        .frame(width: GrowthMetric.scoreBoneWidth)
                } else {
                    Text(displayedPoints)
                        .font(.cheinDisplay(GrowthMetric.score, relativeTo: .largeTitle).monospacedDigit())
                        .foregroundStyle(CheinColor.textPrimary)
                        .contentTransition(.numericText())
                }
                Text(CheinCopy(zh: "积分", en: "pts").text(lang))
                    .font(.chein(.body, weight: .semibold))
                    .foregroundStyle(CheinColor.textSecondary)
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.top, CheinRadius.xs)
            .accessibilityElement(children: .combine)
            .accessibilityLabel(Text(CheinCopy(zh: "我的积分", en: "My points").text(lang)))
            .accessibilityValue(Text(phase == "loading" ? CheinCopy(zh: "加载中", en: "Loading").text(lang)
                                     : "\(displayedPoints) \(CheinCopy(zh: "积分", en: "points").text(lang))"))
            footprint
                .padding(.top, CheinSpace.side)
            GrowthRankRow(
                title: (empty || live == nil || live?.pointsRank == nil)
                    ? CheinCopy(zh: "总积分榜", en: "Points leaderboard").text(lang)
                    : CheinCopy(zh: "总积分榜 · 第 \(live?.pointsRank ?? 0) 名", en: "#\(live?.pointsRank ?? 0) on the points leaderboard").text(lang),
                value: (empty || live?.pointsRank == nil && live != nil)
                    ? CheinCopy(zh: "完成一局即可上榜", en: "Finish one round to join the board").text(lang)
                    : CheinCopy(zh: "查看榜单", en: "View leaderboard").text(lang),
                muted: phase == "loading" || phase == "error"
            ) { bus.push(CheinLink.to("leaderboard"), lang: lang) }
            .padding(.top, CheinSpace.titleToContent + CheinRadius.xs)
        }
    }

    private var displayName: String {
        if let liveNickname { return liveNickname }
        if L16Live.data != nil { return CheinCopy(zh: "城瘾玩家", en: "Chein player").text(lang) }
        return CheinCopy(zh: "阿柚", en: "A-You").text(lang)
    }

    /// 新玩家 for a new account; Lv.N from the live record; nothing when the level is unknown.
    private var levelLine: String? {
        if empty { return CheinCopy(zh: "新玩家", en: "New player").text(lang) }
        if let live { return live.level.map { "Lv.\($0)" } }
        if L16Live.data != nil { return nil }
        return "Lv.4"
    }

    @ViewBuilder
    private var avatar: some View {
        if let raw = live?.avatarURL, raw.hasPrefix("https://"), let url = URL(string: raw) {
            AsyncImage(url: url) { image in
                image.resizable().scaledToFill()
            } placeholder: {
                CheinColor.surface
            }
        } else {
            CheinPicture("avatar.jpg")
        }
    }

    // MARK: footprints — reference 12-20: four equal columns (value 28 pt bold, km 15 pt, label 13 pt below).

    @ViewBuilder
    private var footprint: some View {
        HStack(alignment: .top, spacing: CheinRadius.s) {
            ForEach(stats.indices, id: \.self) { i in
                statColumn(stats[i])
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .redacted(reason: phase == "loading" ? .placeholder : [])
    }

    private func statColumn(_ row: (String, CheinCopy, String, String)) -> some View {
        let figure = phase == "error" ? "—" : (empty ? "0" : row.2)
        let suffix = row.3 == "km" ? "km" : ""
        let spoken = [figure, unit(row.3)].filter { !$0.isEmpty }.joined(separator: " ")
        return Button {
            sheet = .stat(row.0)
        } label: {
            VStack(alignment: .leading, spacing: 2) {
                HStack(alignment: .lastTextBaseline, spacing: 2) {
                    Text(figure)
                        .font(.chein(.title1, weight: .bold).monospacedDigit())
                        .foregroundStyle(CheinColor.textPrimary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                        .contentTransition(.numericText())
                    if !suffix.isEmpty {
                        Text(suffix)
                            .font(.chein(.subhead, weight: .semibold))
                            .foregroundStyle(CheinColor.textSecondary)
                    }
                }
                Text(row.1.text(lang))
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.textSecondary)
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(L16Press())
        .disabled(phase == "loading")
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("\(row.1.text(lang)) \(spoken)"))
        .accessibilityHint(Text(CheinCopy(zh: "查看说明", en: "Shows what this counts").text(lang)))
        .accessibilityAddTraits(.isButton)
    }

    private func unit(_ raw: String) -> String {
        switch raw {
        case "枚", "条": return lang == .en ? "" : raw
        default: return raw
        }
    }

    // MARK: badges (`.gc-bsk` / `.gc-empty` / badge rows)

    @ViewBuilder
    private var badgesBlock: some View {
        if phase == "loading" {
            GrowthBox {
                L16GrowBone(height: CheinHit.minimum, corner: CheinRadius.xs)
                    .padding(CheinSpace.side)
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text(CheinCopy(zh: "正在加载徽章", en: "Loading badges").text(lang)))
        } else if phase == "error" {
            GrowthEmptyCard(
                symbol: nil,
                text: CheinCopy(zh: "成长数据没有加载出来", en: "Growth data didn't load").text(lang),
                action: CheinCopy(zh: "重试", en: "Retry").text(lang)
            ) {
                phase = "normal"
                if L16Live.data != nil { liveTick += 1 }
            }
        } else if empty {
            GrowthEmptyCard(
                symbol: "star.fill",
                text: CheinCopy(zh: "还没有点亮徽章", en: "No badges lit up yet").text(lang),
                action: CheinCopy(zh: "去探索", en: "Explore").text(lang)
            ) { bus.push(CheinLink.to("home"), lang: lang) }
        } else {
            GrowthBox {
                ForEach(Array(featured.enumerated()), id: \.element.id) { index, badge in
                    badgeRow(badge, divider: index > 0)
                }
                Rectangle().fill(CheinColor.secondaryFill).frame(height: 0.5).padding(.leading, CheinSpace.side)
                L16LinkRow(title: CheinCopy(zh: "查看全部徽章", en: "View all badges").text(lang)) {
                    bus.push(CheinLink.to("badges"), lang: lang)
                }
            }
        }
    }

    private func badgeRow(_ badge: L16Badge, divider: Bool) -> some View {
        Button {
            sheet = .badge(badge)
        } label: {
            HStack(spacing: CheinRadius.s) {
                Text(badge.glyph)
                    .font(.chein(.body, weight: .heavy))
                    .foregroundStyle(CheinColor.primaryText)
                    .frame(width: CheinHit.minimum - 4, height: CheinHit.minimum - 4)
                    .background(badge.tone.color, in: CheinRadius.continuous(CheinRadius.s))
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: CheinRadius.xs / 4) {
                    Text(badge.name.text(lang))
                        .font(.chein(.body, weight: .semibold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                    Text(badge.earned?.text(lang) ?? "")
                        .font(.chein(.footnote))
                        .foregroundStyle(CheinColor.textSecondary)
                }
                Spacer(minLength: CheinRadius.s)
                Image(systemName: "chevron.right")
                    .font(.chein(.footnote, weight: .semibold))
                    .foregroundStyle(CheinColor.textTertiary)
                    .accessibilityHidden(true)
            }
            .frame(minHeight: CheinSpace.rowHeight)
            .padding(.horizontal, CheinSpace.side)
            .contentShape(Rectangle())
            .overlay(alignment: .top) {
                if divider {
                    Rectangle().fill(CheinColor.secondaryFill).frame(height: 0.5).padding(.leading, CheinSpace.side + CheinHit.minimum + CheinRadius.s - 4)
                }
            }
        }
        .buttonStyle(L16Press())
        .accessibilityLabel(Text("\(badge.name.text(lang)), \(badge.earned?.text(lang) ?? "")"))
    }

    // MARK: stat sheet

    private func statSheet(_ key: String) -> some View {
        let copy = statCopy(key)
        let isBadge = key == "徽章"
        let finish = {
            sheet = nil
            if isBadge { bus.push(CheinLink.to("badges"), lang: lang) }
        }
        return L16Sheet(title: copy.0, onConfirm: finish) {
            Text(copy.1.text(lang))
                .font(.chein(.body))
                .foregroundStyle(CheinColor.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
            CheinButton((isBadge ? CheinCopy(zh: "查看徽章", en: "View badge") : CheinCopy(zh: "知道了", en: "Got it")).text(lang), action: finish)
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

// MARK: - Leaderboard

/// proto/pages/member/growth.js `leaderboard`.
struct LeaderboardPage: View {
    @Environment(\.cheinLang) private var lang
    @EnvironmentObject private var bus: L16Bus
    let state: String
    @State private var phase: String
    @State private var growth = false
    /// `.member-rank.me { position: sticky; bottom: 12px }`: the row sits after the list and only pins to the bottom
    /// edge while its place in the list is below the screen.
    @State private var pageBottom: CGFloat = 0
    @State private var meBottom: CGFloat = 0
    /// Live boards by "<total>-<growth>" (L16GrowthData); empty keeps the prototype sample.
    @State private var liveBoards: [String: L16LiveBoard] = [:]
    /// loading / empty / error while a live board read is not shown yet.
    @State private var liveStatus: String?
    @State private var liveTick = 0

    init(state: String) {
        self.state = state
        _phase = State(initialValue: state)
        _growth = State(initialValue: false)
    }

    private var liveKey: String { "\(total)-\(growth)" }
    private var liveBoard: L16LiveBoard? { liveBoards[liveKey] }
    private var shown: String { liveStatus ?? phase }

    private func loadLive() async {
        guard state == "normal" || state == "total", showsBoard, let data = L16Live.data else { return }
        guard liveBoards[liveKey] == nil else { liveStatus = nil; return }
        guard data.isSignedIn else { liveStatus = "no-permission"; return }
        let key = liveKey
        liveStatus = "loading"
        let result = await data.leaderboard(total: total, experience: growth)
        guard !Task.isCancelled, key == liveKey else { return }
        switch result {
        case .loaded(let value):
            liveBoards[key] = value
            liveStatus = value.rows.isEmpty ? "empty" : nil
        case .empty:
            liveStatus = "empty"
        case .failed(let message):
            liveStatus = message == "no-permission" || message == "signed-out" ? "no-permission" : "error"
        case .loading:
            break
        }
    }

    private var meStuck: Bool {
        showsBoard && pageBottom > 0 && meBottom > 0 && meBottom + CheinRadius.s > pageBottom
    }

    private var title: CheinCopy { CheinCopy(zh: "排行榜", en: "Leaderboard") }
    private var total: Bool { phase == "total" }
    private var rows: [L16BoardRow] {
        if let liveBoard { return L16LiveMap.boardRows(liveBoard) }
        if L16Live.data != nil { return [] }
        return total ? L16Library.totalBoard : L16Library.weekBoard
    }
    private var me: (rank: Int, points: Int) {
        if let liveBoard { return (rank: liveBoard.myRank ?? 0, points: liveBoard.myPoints ?? 0) }
        if L16Live.data != nil { return (rank: 0, points: 0) }
        return total ? L16Library.totalMe : L16Library.weekMe
    }
    private var unit: String {
        // Reference 12-20: points read 「860 分」; `EXP` stays as-is in English mode.
        if growth { return "EXP" }
        return CheinCopy(zh: "分", en: "pts").text(lang)
    }
    private var showsBoard: Bool { phase == "normal" || phase == "total" }
    private func score(_ points: Int) -> Int { growth && liveBoard == nil ? L16Format.growthPoints(points) : points }

    var body: some View {
        L16Page(title: title) {
            controls
            VStack(alignment: .leading, spacing: 0) {
                stateContent
            }
            .id("\(shown)-\(phase)-\(growth)")
        }
        .task(id: "\(phase)-\(growth)-\(liveTick)") { await loadLive() }
        .overlay(alignment: .bottom) {
            if meStuck {
                meRow
                    .padding(.horizontal, CheinSpace.side)
                    .padding(.bottom, CheinRadius.s)
            }
        }
        .background {
            GeometryReader { geo in
                Color.clear
                    .onAppear { pageBottom = geo.frame(in: .global).maxY }
                    .onChange(of: geo.frame(in: .global).maxY) { _, value in pageBottom = value }
            }
        }
        .onPreferenceChange(L16GrowMeBottomKey.self) { value in
            meBottom = value
        }
    }

    @ViewBuilder
    private var stateContent: some View {
        switch shown {
        case "loading":
            VStack(spacing: CheinSpace.side) {
                L16GrowBone(height: CheinSpace.rowHeight * 2 + CheinSpace.titleToContent + 2)
                    .padding(.horizontal, CheinSpace.side)
                    .padding(.top, CheinRadius.xs)
                L16GrowListBones()
            }
        case "empty":
            L16GrowStateBox(
                symbol: "trophy",
                title: CheinCopy(zh: "这张榜还没有人上榜", en: "No one is on this leaderboard yet"),
                detail: growth
                    ? CheinCopy(zh: "完成一次城市探索即可累计EXP", en: "Finish one city exploration to start earning EXP")
                    : CheinCopy(zh: "完成一次城市探索即可累计积分", en: "Finish one city exploration to start earning points"),
                actionTitle: CheinCopy(zh: "去探索", en: "Explore"),
                action: { bus.push(CheinLink.to("roam"), lang: lang) }
            )
        case "error", "error-net", "error-incomplete":
            L16GrowStateBox(
                symbol: "exclamationmark.triangle",
                title: CheinCopy(zh: "排行榜加载失败", en: "Couldn't load the leaderboard"),
                detail: errorDetail(shown),
                actionTitle: CheinCopy(zh: "重新加载", en: "Reload"),
                busy: true,
                action: {
                    if liveStatus != nil { liveStatus = nil; liveTick += 1 } else { phase = "normal" }
                }
            )
        case "no-permission":
            L16GrowStateBox(
                symbol: "lock",
                title: CheinCopy(zh: "当前内容无法查看", en: "This content can't be viewed right now"),
                actionTitle: CheinCopy(zh: "返回", en: "Back"),
                action: { bus.pop() }
            )
        case "normal", "total":
            board
        default:
            EmptyView()
        }
    }

    /// growth.js: `error` has no detail line, `error-net` the network line, `error-incomplete` the retry line.
    private func errorDetail(_ key: String) -> CheinCopy? {
        switch key {
        case "error-net": CheinCopy(zh: "网络异常，请检查连接后重试", en: "Network problem. Check your connection and try again.")
        case "error-incomplete": CheinCopy(zh: "排行榜加载没有完成，请重试", en: "The leaderboard didn't finish loading. Try again.")
        default: nil
        }
    }

    /// Reference 12-20: full-width 周榜 / 总榜 segmented track, then the 积分 / 成长 chips on their own row.
    private var controls: some View {
        VStack(alignment: .leading, spacing: CheinRadius.s) {
            period
            metrics
        }
        .padding(.horizontal, CheinSpace.side)
    }

    private var period: some View {
        L16SegTrack(
            titles: [CheinCopy(zh: "周榜", en: "Weekly"), CheinCopy(zh: "总榜", en: "All-time")],
            index: Binding(get: { total ? 1 : 0 }, set: { index in phase = index == 0 ? "normal" : "total" })
        )
    }

    private var metrics: some View {
        HStack(spacing: CheinRadius.xs) {
            L16GrowChip(title: CheinCopy(zh: "积分", en: "Points").text(lang), isOn: !growth) {
                withAnimation(CheinMotion.push) { growth = false }
            }
            L16GrowChip(title: CheinCopy(zh: "成长", en: "Growth").text(lang), isOn: growth) {
                withAnimation(CheinMotion.push) { growth = true }
            }
        }
    }

    private var board: some View {
        let all = rows
        let hasPodium = all.count >= 3
        let podium = hasPodium ? [all[1], all[0], all[2]] : []
        let ranks = [2, 1, 3]
        return VStack(spacing: 0) {
            if hasPodium {
            HStack(alignment: .bottom, spacing: CheinRadius.m - 2) {
                ForEach(podium.indices, id: \.self) { i in
                    podiumColumn(podium[i], rank: ranks[i])
                        .l16GrowSettle(delay: Double(i) * L16GrowMotion.rankStep)
                }
            }
            .frame(maxWidth: .infinity)
            .padding(.horizontal, CheinSpace.side)
            .padding(.top, CheinSpace.side)
            .padding(.bottom, CheinRadius.xs)
            }
            // Reference 12-20: places 4+ sit in one grouped card with hairlines between rows.
            let rest = Array(all.dropFirst(hasPodium ? 3 : 0))
            if !rest.isEmpty {
                VStack(spacing: 0) {
                    ForEach(Array(rest.enumerated()), id: \.offset) { offset, row in
                        if offset > 0 {
                            Rectangle()
                                .fill(CheinColor.separator)
                                .frame(height: 0.5)
                                .padding(.leading, CheinSpace.side)
                        }
                        rankRow(place: offset + (hasPodium ? 4 : 1), row: row)
                            .l16GrowSettle(delay: Double(offset) * L16GrowMotion.rankStep)
                    }
                }
                .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
                .clipShape(CheinRadius.continuous(CheinRadius.card))
                .padding(.horizontal, CheinSpace.side)
                .padding(.top, CheinSpace.side)
            }
            // In-flow place of the sticky row (`margin: 8px 16px`); hidden while the pinned copy shows.
            meRow
                .padding(.horizontal, CheinSpace.side)
                .padding(.vertical, CheinRadius.xs)
                .opacity(meStuck ? 0 : 1)
                .accessibilityHidden(meStuck)
                .background {
                    GeometryReader { geo in
                        Color.clear.preference(key: L16GrowMeBottomKey.self, value: geo.frame(in: .global).maxY - CheinRadius.xs)
                    }
                }
                .l16GrowSettle()
        }
    }

    private func podiumColumn(_ row: L16BoardRow, rank: Int) -> some View {
        let side = rank == 1 ? L16BoardMetric.firstAvatar : L16BoardMetric.podiumAvatar
        return Button {
            // Live board rows carry no member link the profile page can open safely; the sample keeps its demo profile.
            if liveBoard == nil { bus.push(CheinLink.to("user-profile"), param: "u\(rank + 2)", lang: lang) }
        } label: {
            VStack(spacing: CheinRadius.xs / 2) {
                // Reference 12-20: plain avatar disc (84 pt first, 64 pt others) with a small rank seal at its
                // bottom-trailing corner — gold for first, seal red for second and third.
                ZStack(alignment: .bottomTrailing) {
                    Text(row.mark)
                        .font(.chein(rank == 1 ? .title1 : .title2, weight: .heavy))
                        .foregroundStyle(CheinColor.textPrimary)
                        .frame(width: side, height: side)
                        .background(row.tone.color, in: Circle())
                    Text("\(rank)")
                        .font(.chein(.footnote, weight: .heavy))
                        .foregroundStyle(rank == 1 ? CheinColor.textPrimary : CheinPaper.onSeal)
                        .frame(width: L16BoardMetric.rankSeal, height: L16BoardMetric.rankSeal)
                        .background(rank == 1 ? CheinPaper.tileOchre : CheinColor.sealInk, in: RoundedRectangle(cornerRadius: 3, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: 3, style: .continuous).strokeBorder(CheinPaper.onSeal.opacity(0.5), lineWidth: 1))
                        .rotationEffect(.degrees(-4))
                        .offset(x: 4, y: 2)
                }
                .padding(.bottom, CheinRadius.xs / 2)
                Text(row.name.text(lang))
                    .font(.chein(.subhead, weight: .bold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                Text("\(L16Format.grouped(score(row.points))) \(unit)")
                    .font(.chein(.footnote).monospacedDigit())
                    .foregroundStyle(CheinColor.textSecondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .contentTransition(.numericText())
            }
            .frame(maxWidth: .infinity)
            .frame(minHeight: CheinHit.minimum)
            .contentShape(Rectangle())
        }
        .buttonStyle(L16Press())
        .accessibilityElement(children: .combine)
        .accessibilityLabel(Text(CheinCopy(
            zh: "第 \(rank) 名，\(row.name.zh)，\(L16Format.grouped(score(row.points))) \(unit)",
            en: "Rank \(rank), \(row.name.en), \(L16Format.grouped(score(row.points))) \(unit)"
        ).text(lang)))
    }

    private func rankRow(place: Int, row: L16BoardRow) -> some View {
        Button {
            if liveBoard == nil { bus.push(CheinLink.to("user-profile"), param: "u5", lang: lang) }
        } label: {
            rankLine(place: place, name: row.name.text(lang), mark: row.mark, tone: row.tone, points: score(row.points), mine: false)
                .padding(.horizontal, CheinSpace.side)
                .padding(.vertical, CheinRadius.s)
                .contentShape(Rectangle())
        }
        .buttonStyle(L16BoardRowPress())
    }

    private var meRow: some View {
        Button {
            bus.push(CheinLink.to("growth"), lang: lang)
        } label: {
            rankLine(place: me.rank, name: CheinCopy(zh: "我", en: "Me").text(lang), mark: CheinCopy(zh: "我", en: "Me").text(lang), tone: .warning, points: score(me.points), mine: true)
                .padding(.horizontal, CheinSpace.side)
                .padding(.vertical, CheinRadius.s + 2)
                // Reference 12-20: the own row is its own card with a seal-red hairline border.
                .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
                .overlay(CheinRadius.continuous(CheinRadius.card).strokeBorder(CheinColor.sealInk.opacity(0.7), lineWidth: 1))
                .contentShape(Rectangle())
        }
        .buttonStyle(L16Press())
        .accessibilityHint(Text(CheinCopy(zh: "打开成长中心", en: "Opens Growth").text(lang)))
    }

    private func rankLine(place: Int, name: String, mark: String, tone: L16Tone, points: Int, mine: Bool) -> some View {
        HStack(spacing: CheinRadius.s) {
            Text("\(place)")
                .font(.chein(.body, weight: .semibold).monospacedDigit())
                .foregroundStyle(mine ? CheinColor.accent : CheinColor.textTertiary)
                .frame(minWidth: CheinSpace.side + CheinRadius.xs - 2)
                .contentTransition(.numericText())
            Text(mark)
                .font(.chein(mine && lang == .en ? .caption : .body, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
                .frame(width: L16BoardMetric.rowAvatar, height: L16BoardMetric.rowAvatar)
                .background(mine ? CheinColor.sealInk : tone.color, in: Circle())
                .accessibilityHidden(true)
            Text(name)
                .font(.chein(.body, weight: .semibold))
                .foregroundStyle(CheinColor.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
            Text("\(L16Format.grouped(points)) \(unit)")
                .font(.chein(.body, weight: .semibold).monospacedDigit())
                .foregroundStyle(CheinColor.textSecondary)
                .multilineTextAlignment(.trailing)
                .fixedSize(horizontal: false, vertical: true)
                .contentTransition(.numericText())
            Image(systemName: "chevron.right")
                .font(.chein(.footnote, weight: .semibold))
                .foregroundStyle(CheinColor.textTertiary)
                .accessibilityHidden(true)
        }
        .accessibilityElement(children: .combine)
    }
}

/// Leaderboard reference geometry (12-20 parity pair).
private enum L16BoardMetric {
    static let firstAvatar: CGFloat = 84
    static let podiumAvatar: CGFloat = 64
    static let rankSeal: CGFloat = 22
    static let rowAvatar: CGFloat = 44
}

/// Bottom edge (global) of the leaderboard's in-flow 「我」 row.
fileprivate struct L16GrowMeBottomKey: PreferenceKey {
    static let defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {
        value = max(value, nextValue())
    }
}

/// `.member-rank:active` lights the row background instead of fading it.
private struct L16BoardRowPress: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .background(configuration.isPressed ? CheinColor.secondaryFill.opacity(0.4) : Color.clear)
            .animation(CheinMotion.press, value: configuration.isPressed)
    }
}

// MARK: - Growth center parts (lane-local; growthcenter `.gc-*`)

private enum GrowthMetric {
    /// `.gc-person img` 48 pt.
    static let avatar: CGFloat = 48
    /// `.gc-sk` 92 × 42.
    static let scoreBoneWidth: CGFloat = 92
    static let scoreBoneHeight: CGFloat = 42
    /// `.gc-row i` 70 / 48 × 10.
    static let boneLabel: CGFloat = 70
    static let boneValue: CGFloat = 48
    static let boneHeight: CGFloat = 10
    /// Reference 12-20 display score (~80 pt) and the 40 pt icon well.
    static let score: CGFloat = 80
    static let well: CGFloat = 40
    static let emptySeal: CGFloat = 64
}

/// `.gc-sec h3`: 18 pt bold, 32 above, 12 below; optional trailing link (reference 12-20: 收集册 ›).
private struct GrowthSectionHeader: View {
    @Environment(\.cheinLang) private var lang
    let title: CheinCopy
    var trailing: CheinCopy? = nil
    var action: (() -> Void)? = nil

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: CheinRadius.s) {
            Text(title.text(lang))
                .font(.chein(.title3, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
            Spacer(minLength: CheinRadius.s)
            if let trailing, let action {
                Button(action: action) {
                    HStack(spacing: 2) {
                        Text(trailing.text(lang))
                            .font(.chein(.subhead))
                        Image(systemName: "chevron.forward")
                            .font(.chein(.caption, weight: .semibold))
                            .accessibilityHidden(true)
                    }
                    .foregroundStyle(CheinColor.textSecondary)
                    .frame(minHeight: CheinHit.minimum)
                    .contentShape(Rectangle())
                }
                .buttonStyle(L16Press())
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, CheinRadius.m * 2 - (trailing == nil ? 0 : CheinRadius.s))
        .padding(.bottom, trailing == nil ? CheinRadius.s : 0)
    }
}

/// `.gc-box`: surface, 16 pt corners, between the 16 pt margins.
private struct GrowthBox<Content: View>: View {
    @ViewBuilder var content: () -> Content

    var body: some View {
        VStack(spacing: 0) { content() }
            .frame(maxWidth: .infinity)
            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
            .padding(.horizontal, CheinSpace.side)
    }
}

/// `.gc-rank` (reference 12-20): surface card, 40 pt ochre trophy well, 17 pt semibold title, 13 pt grey line, chevron.
private struct GrowthRankRow: View {
    let title: String
    let value: String
    var muted = false
    let action: () -> Void
    @State private var taps = 0

    var body: some View {
        Button {
            taps += 1
            action()
        } label: {
            HStack(spacing: CheinRadius.s) {
                Image(systemName: "trophy.fill")
                    .font(.chein(.body, weight: .semibold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .frame(width: GrowthMetric.well, height: GrowthMetric.well)
                    .background(CheinPaper.tileOchre, in: CheinRadius.continuous(CheinRadius.s))
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.chein(.body, weight: .semibold))
                        .foregroundStyle(muted ? CheinColor.textTertiary : CheinColor.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                    Text(value)
                        .font(.chein(.footnote))
                        .foregroundStyle(CheinColor.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: CheinRadius.s)
                Image(systemName: "chevron.forward")
                    .font(.chein(.footnote, weight: .semibold))
                    .foregroundStyle(CheinColor.textTertiary)
                    .accessibilityHidden(true)
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.vertical, CheinRadius.s + 2)
            .frame(minHeight: CheinSpace.rowHeight + CheinRadius.xs)
            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
            .contentShape(CheinRadius.continuous(CheinRadius.card))
        }
        .buttonStyle(L16Press())
        .padding(.horizontal, CheinSpace.side)
        .cheinHaptic(.selection, trigger: taps)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(Text(title))
        .accessibilityHint(Text(value))
    }
}

/// `.gc-empty` (reference 12-20): centred, no card — an unlit seal tile (empty state only), a 17 pt bold line and a
/// muted capsule action.
private struct GrowthEmptyCard: View {
    let symbol: String?
    let text: String
    let action: String
    let perform: () -> Void

    var body: some View {
        VStack(spacing: CheinRadius.s) {
            if symbol != nil {
                Text(verbatim: "场")
                    .font(.chein(.title1, weight: .heavy))
                    .foregroundStyle(CheinColor.textTertiary)
                    .frame(width: GrowthMetric.emptySeal, height: GrowthMetric.emptySeal)
                    .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.xs))
                    .overlay(CheinRadius.continuous(CheinRadius.xs).strokeBorder(CheinColor.textTertiary.opacity(0.6), lineWidth: 1))
                    .accessibilityHidden(true)
            }
            Text(text)
                .font(.chein(.body, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            Button(action: perform) {
                Text(action)
                    .font(.chein(.subhead, weight: .semibold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .padding(.horizontal, CheinSpace.titleToContent * 2)
                    .frame(minHeight: CheinHit.minimum)
                    .background(CheinColor.surface, in: Capsule())
                    .overlay(Capsule().strokeBorder(CheinColor.separator, lineWidth: 0.5))
                    .contentShape(Capsule())
            }
            .buttonStyle(L16Press())
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, CheinSpace.titleToContent)
        .padding(.horizontal, CheinSpace.side)
    }
}
