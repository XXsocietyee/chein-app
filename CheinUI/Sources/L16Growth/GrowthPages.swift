import SwiftUI
import CheinDesign
import CheinAssets
import CheinRoute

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

/// proto/pages/member/growth.js `growth` + zz-opt.js (level card and weekly streak first).
struct GrowthCenterPage: View {
    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @EnvironmentObject private var bus: L16Bus
    let state: String
    @State private var phase: String
    @State private var sheet: GrowthSheet?
    @State private var burst = 0
    @State private var barShown = false
    /// Live growth record (L16GrowthData); nil keeps the prototype sample.
    @State private var live: L16LiveGrowth?
    @State private var liveTick = 0

    /// P.data.me: lv 6, exp 1280, expNext 1500, streak 5.
    private var level: Int { live.map { max(1, $0.level ?? 1) } ?? 6 }
    private var exp: Int { live.map { max(0, $0.experience ?? 0) } ?? 1280 }
    /// The live record has no next-level threshold; the bar and hint are left out then.
    private var expNext: Int? { live == nil ? 1500 : nil }
    private var streak: Int { live.map { max(0, $0.streakDays ?? 0) } ?? 5 }

    private var stats: [(String, CheinCopy, String, String)] {
        guard let live else {
            return [
                ("探索值", CheinCopy(zh: "探索值", en: "Exploration points"), "1,280", ""),
                ("徽章", CheinCopy(zh: "徽章", en: "Badges"), "6", "枚"),
                ("完成路线", CheinCopy(zh: "完成路线", en: "Completed routes"), "3", "条"),
                ("探索距离", CheinCopy(zh: "探索距离", en: "Exploration distance"), "42.6", "km"),
            ]
        }
        let km: String = live.mileageKm.map { String(format: "%.1f", $0) } ?? "—"
        return [
            ("探索值", CheinCopy(zh: "探索值", en: "Exploration points"), live.experience.map { L16Format.grouped($0) } ?? "—", ""),
            ("徽章", CheinCopy(zh: "徽章", en: "Badges"), live.badgeCount.map { String($0) } ?? "—", "枚"),
            ("完成路线", CheinCopy(zh: "完成路线", en: "Completed routes"), live.completedTopics.map { String($0) } ?? "—", "条"),
            ("探索距离", CheinCopy(zh: "探索距离", en: "Exploration distance"), km, "km"),
        ]
    }

    init(state: String) {
        self.state = state
        _phase = State(initialValue: L16Live.data != nil && state == "normal" ? "loading" : state)
    }

    private var title: CheinCopy { CheinCopy(zh: "成长中心", en: "Growth") }
    private var showsLevel: Bool { !["signed-out", "no-permission", "loading", "error"].contains(phase) }
    private var empty: Bool { phase == "empty" }
    private var featured: [L16Badge] {
        if let live { return live.badges.enumerated().map { L16LiveMap.badge($0.element, index: $0.offset) }.filter { !$0.locked } }
        if L16Live.data != nil { return [] }
        return L16Library.badges[0].items.filter { !$0.locked }
    }
    private var levelName: CheinCopy { CheinCopy(zh: "Lv.\(level) 城市探索者", en: "Lv.\(level) City Explorer") }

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
            if showsLevel {
                levelCard.l16GrowRise(0)
            }
            summary.l16GrowRise(1)
            if !empty {
                L16Section(title: CheinCopy(zh: "我的足迹", en: "My footprints").text(lang), trailing: levelName.text(lang))
                footprint.l16GrowRise(2)
            }
            L16Section(title: CheinCopy(zh: "我的徽章", en: "My badges").text(lang), trailing: empty ? "0" : "\(featured.count)")
            badgesBlock.l16GrowRise(3)
            if phase == "celebrate" {
                L16PopIn {
                    L16Banner(
                        text: CheinCopy(zh: "新徽章「夜行者」已点亮！", en: "New badge “Night Walker” lit up!").text(lang),
                        systemName: "sparkles",
                        tone: CheinColor.accent
                    )
                }
                .padding(.top, CheinRadius.xs)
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

    // MARK: level card (zz-opt.js levelCard)

    private var levelCard: some View {
        let days = lang == .en ? ["M", "T", "W", "T", "F", "S", "S"] : ["一", "二", "三", "四", "五", "六", "日"]
        let fraction = expNext.map { (Double(exp) / Double(max(1, $0)) * 100).rounded() / 100 } ?? 0
        // zz-opt.js levelCard writes the literal `EXP` in both languages (no dictionary entry translates it).
        let unit = "EXP"
        // `.om-lv { gap: 10px }`
        return VStack(alignment: .leading, spacing: CheinRadius.xs + 2) {
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .firstTextBaseline) {
                    levelTitle
                    Spacer(minLength: CheinRadius.s)
                    levelHint
                }
                VStack(alignment: .leading, spacing: CheinRadius.xs / 2) {
                    levelTitle
                    levelHint
                }
            }
            if expNext != nil {
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(Color.white.opacity(0.14))
                    Capsule()
                        .fill(LinearGradient(colors: [l16GrowIndigo, CheinColor.accent], startPoint: .leading, endPoint: .trailing))
                        .frame(width: max(0, geo.size.width * (barShown || reduceMotion ? fraction : 0)))
                }
            }
            .frame(height: CheinRadius.xs + 2)
            .onAppear {
                withAnimation(reduceMotion ? nil : CheinMotion.push.delay(0.15)) { barShown = true }
            }
            }
            Text(expNext.map { "\(L16Format.grouped(exp)) / \(L16Format.grouped($0)) \(unit)" } ?? "\(L16Format.grouped(exp)) \(unit)")
                .font(.chein(.caption).monospacedDigit())
                .foregroundStyle(CheinColor.textSecondary)
            HStack(spacing: CheinRadius.xs - 2) {
                ForEach(days.indices, id: \.self) { i in
                    let on = i < min(7, streak)
                    VStack(spacing: CheinRadius.xs / 2) {
                        ZStack {
                            Circle().fill(on ? CheinColor.warning : CheinColor.secondaryFill)
                            if on {
                                Text("✓")
                                    .font(.chein(.caption, weight: .bold))
                                    .foregroundStyle(CheinColor.primaryText)
                            }
                        }
                        .frame(width: CheinSpace.titleToContent, height: CheinSpace.titleToContent)
                        Text(days[i])
                            .font(.chein(.caption))
                            .foregroundStyle(CheinColor.textTertiary)
                    }
                    .frame(maxWidth: .infinity)
                }
            }
            Text(CheinCopy(
                zh: "🔥 连续探索 \(streak) 天 · 今天再走 1 站就能保持",
                en: "🔥 \(streak)-day streak · walk 1 more stop today to keep it"
            ).text(lang))
                .font(.chein(.caption))
                .foregroundStyle(CheinColor.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(CheinSpace.side)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            LinearGradient(
                colors: [l16GrowIndigo.opacity(0.32), CheinColor.accent.opacity(0.16)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            ),
            in: CheinRadius.continuous(CheinRadius.card)
        )
        .padding(.horizontal, CheinSpace.side)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(CheinCopy(
            zh: "等级 \(level)，\(exp) / \(expNext ?? exp) 经验，连续探索 \(streak) 天，本周已探索 \(min(7, streak)) 天",
            en: "Level \(level), \(exp) / \(expNext ?? exp) XP, \(streak)-day streak, explored \(min(7, streak)) days this week"
        ).text(lang)))
    }

    private var levelTitle: some View {
        Text(levelName.text(lang))
            .font(.chein(.title3, weight: .bold))
            .foregroundStyle(CheinColor.textPrimary)
            .fixedSize(horizontal: false, vertical: true)
    }

    private var levelHint: some View {
        let left = max(0, (expNext ?? exp) - exp)
        return Text(expNext == nil ? "" : CheinCopy(zh: "再 \(left) 经验升级", en: "\(left) XP to next level").text(lang))
            .font(.chein(.footnote))
            .foregroundStyle(CheinColor.textSecondary)
            .fixedSize(horizontal: false, vertical: true)
    }

    // MARK: summary (member-sum + 总积分榜 cell)

    private var summary: some View {
        VStack(alignment: .leading, spacing: CheinRadius.m - 2) {
            HStack(spacing: CheinRadius.s) {
                // `.member-sum img`: S.profile.avatar (`assets/avatar.jpg`), 44 pt circle on a #F5D9A8-style warm fill.
                CheinPicture("avatar.jpg")
                    .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                    .background(CheinColor.warning)
                    .clipShape(Circle())
                    .accessibilityHidden(true)
                Text(liveNickname ?? CheinCopy(zh: "城瘾玩家", en: "Chein player").text(lang))
                    .font(.chein(.body, weight: .bold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: CheinRadius.s)
                HStack(alignment: .firstTextBaseline, spacing: CheinRadius.xs / 2) {
                    if phase == "loading" {
                        L16GrowBone(height: CheinSpace.sectionTop, corner: CheinRadius.s)
                            .frame(width: CheinSpace.rowHeight + CheinSpace.side + 2)
                    } else {
                        Text(empty ? "0" : livePoints)
                            .font(.chein(.largeTitle, weight: .heavy).monospacedDigit())
                            .foregroundStyle(CheinColor.textPrimary)
                    }
                    Text(CheinCopy(zh: "积分", en: "pts").text(lang))
                        .font(.chein(.footnote, weight: .medium))
                        .foregroundStyle(CheinColor.textTertiary)
                }
            }
            .padding(.horizontal, CheinSpace.side)
            .accessibilityElement(children: .combine)
            if CheinData.offers("leaderboard") {
                L16Group {
                    L16LinkRow(
                        title: (empty || (live != nil && live?.pointsRank == nil))
                            ? CheinCopy(zh: "总积分榜", en: "Points leaderboard").text(lang)
                            : CheinCopy(zh: "总积分榜 · 第 \(live?.pointsRank ?? 2) 名", en: "#\(live?.pointsRank ?? 2) on the points leaderboard").text(lang),
                        value: CheinCopy(zh: "查看榜单", en: "View leaderboard").text(lang)
                    ) { bus.push(CheinLink.to("leaderboard"), lang: lang) }
                }
            }
        }
    }

    // MARK: footprints

    @ViewBuilder
    private var footprint: some View {
        if phase == "loading" {
            L16Group {
                ForEach(0..<4, id: \.self) { _ in
                    GeometryReader { geo in
                        HStack(spacing: 0) {
                            L16GrowBone(height: CheinSpace.side, corner: CheinRadius.xs)
                                .frame(width: geo.size.width * 0.3)
                            Spacer(minLength: 0)
                            L16GrowBone(height: CheinSpace.side, corner: CheinRadius.xs)
                                .frame(width: geo.size.width * 0.2)
                        }
                    }
                    .frame(height: CheinSpace.side)
                    .padding(CheinSpace.side)
                }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text(CheinCopy(zh: "加载中", en: "Loading").text(lang)))
        } else {
            L16Group {
                ForEach(stats.indices, id: \.self) { i in
                    statRow(stats[i], divider: i > 0)
                }
            }
        }
    }

    private func statRow(_ row: (String, CheinCopy, String, String), divider: Bool) -> some View {
        Button {
            sheet = .stat(row.0)
        } label: {
            HStack(spacing: CheinRadius.s) {
                Text(row.1.text(lang))
                    .font(.chein(.body, weight: .semibold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: CheinRadius.s)
                Text(phase == "error" ? "—" : row.2)
                    .font(.chein(.title3, weight: .bold).monospacedDigit())
                    .foregroundStyle(CheinColor.textPrimary)
                Text(unit(row.3))
                    .font(.chein(.caption))
                    .foregroundStyle(CheinColor.textTertiary)
                    .frame(minWidth: CheinRadius.m + 2, alignment: .leading)
            }
            .frame(minHeight: CheinSpace.rowHeight)
            .padding(.horizontal, CheinSpace.side)
            .contentShape(Rectangle())
            .overlay(alignment: .top) {
                if divider {
                    Rectangle().fill(CheinColor.secondaryFill).frame(height: 0.5).padding(.leading, CheinSpace.side)
                }
            }
        }
        .buttonStyle(L16Press())
        .accessibilityLabel(Text("\(row.1.text(lang)) \(phase == "error" ? "—" : row.2)\(unit(row.3))"))
        .accessibilityHint(Text(CheinCopy(zh: "查看说明", en: "Shows what this counts").text(lang)))
    }

    private func unit(_ raw: String) -> String {
        switch raw {
        case "枚", "条": return lang == .en ? "" : raw
        default: return raw
        }
    }

    // MARK: badges

    @ViewBuilder
    private var badgesBlock: some View {
        if phase == "loading" {
            L16GrowBone(height: CheinSpace.rowHeight + CheinRadius.xs)
                .padding(.horizontal, CheinSpace.side)
        } else if phase == "error" {
            L16Card {
                VStack(spacing: CheinRadius.s) {
                    Text(CheinCopy(zh: "成长数据没有加载出来", en: "Growth data didn't load").text(lang))
                        .font(.chein(.body))
                        .foregroundStyle(CheinColor.textPrimary)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                    L16GrowBusyButton(title: CheinCopy(zh: "重试", en: "Retry").text(lang), kind: .secondary, compact: true) {
                        phase = "normal"
                    }
                }
                .frame(maxWidth: .infinity)
            }
        } else if empty {
            L16Card {
                VStack(spacing: CheinRadius.s) {
                    Image(systemName: "star")
                        .font(.chein(.title1))
                        .foregroundStyle(CheinColor.textTertiary)
                        .accessibilityHidden(true)
                    Text(CheinCopy(zh: "还没有点亮任何徽章", en: "No badges lit up yet").text(lang))
                        .font(.chein(.body))
                        .foregroundStyle(CheinColor.textPrimary)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                    CheinButton(CheinCopy(zh: "去探索", en: "Explore").text(lang)) { bus.push(CheinLink.to("roam"), lang: lang) }
                }
                .frame(maxWidth: .infinity)
            }
        } else {
            L16Group {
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

/// `.seg` with a sliding white thumb (proto.css .seg .thumb: left/width .34s spring), fixed 140pt like the prototype.
private struct L16BoardPeriod: View {
    @Environment(\.cheinLang) private var lang
    let titles: [CheinCopy]
    let index: Int
    let select: (Int) -> Void
    @Namespace private var thumb
    @State private var taps = 0

    var body: some View {
        HStack(spacing: 0) {
            ForEach(titles.indices, id: \.self) { i in
                Button {
                    guard i != index else { return }
                    taps += 1
                    withAnimation(CheinMotion.push) { select(i) }
                } label: {
                    Text(titles[i].text(lang))
                        .font(.chein(.subhead, weight: .semibold))
                        .foregroundStyle(index == i ? CheinColor.primaryText : CheinColor.textSecondary)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.horizontal, CheinRadius.s)
                        .frame(minWidth: CheinSpace.fieldHeight + CheinRadius.xs, minHeight: CheinHit.minimum - 6)
                        .background {
                            if index == i {
                                Capsule()
                                    .fill(CheinColor.primaryFill)
                                    .matchedGeometryEffect(id: "thumb", in: thumb)
                            }
                        }
                        .contentShape(Capsule())
                }
                .buttonStyle(L16Press())
                .accessibilityAddTraits(index == i ? .isSelected : AccessibilityTraits())
            }
        }
        .padding(3)
        .background(CheinColor.surface, in: Capsule())
        .fixedSize(horizontal: true, vertical: false)
        .cheinHaptic(.selection, trigger: taps)
    }
}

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

    private var title: CheinCopy { CheinCopy(zh: "完整排行榜", en: "Leaderboard") }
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
        // growth.js: `unit = M.lbExp ? 'EXP' : '积分'` — `EXP` stays as-is in English mode.
        if growth { return "EXP" }
        return CheinCopy(zh: "积分", en: "pts").text(lang)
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
                detail: CheinCopy(zh: "完成一次打卡就能上榜", en: "Check in once to make the leaderboard"),
                actionTitle: CheinCopy(zh: "去探索", en: "Explore"),
                action: { bus.push(CheinLink.to("roam"), lang: lang) }
            )
        case "error":
            L16GrowStateBox(
                symbol: "exclamationmark.triangle",
                title: CheinCopy(zh: "排行榜加载失败", en: "Couldn't load the leaderboard"),
                detail: L16Network.detail,
                actionTitle: CheinCopy(zh: "重试", en: "Retry"),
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

    private var controls: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: CheinRadius.s) {
                period
                Spacer(minLength: CheinRadius.s)
                metrics
            }
            VStack(alignment: .leading, spacing: CheinRadius.s) {
                period
                metrics
            }
        }
        .padding(.horizontal, CheinSpace.side)
    }

    private var period: some View {
        L16BoardPeriod(
            titles: [CheinCopy(zh: "周榜", en: "Weekly"), CheinCopy(zh: "总榜", en: "All-time")],
            index: total ? 1 : 0
        ) { index in
            phase = index == 0 ? "normal" : "total"
        }
    }

    private var metrics: some View {
        HStack(spacing: CheinRadius.xs) {
            L16GrowChip(title: CheinCopy(zh: "积分榜", en: "Points").text(lang), isOn: !growth) {
                withAnimation(CheinMotion.push) { growth = false }
            }
            L16GrowChip(title: CheinCopy(zh: "成长榜", en: "Growth").text(lang), isOn: growth) {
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
            ForEach(Array(all.dropFirst(hasPodium ? 3 : 0).enumerated()), id: \.offset) { offset, row in
                rankRow(place: offset + (hasPodium ? 4 : 1), row: row)
                    .l16GrowSettle(delay: Double(offset) * L16GrowMotion.rankStep)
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
        let side = rank == 1 ? CheinSpace.rowHeight + CheinRadius.s : CheinSpace.fieldHeight
        return Button {
            // Live board rows carry no member link the profile page can open safely; the sample keeps its demo profile.
            if liveBoard == nil { bus.push(CheinLink.to("user-profile"), param: "u\(rank + 2)", lang: lang) }
        } label: {
            VStack(spacing: CheinRadius.xs / 2) {
                if rank == 1 {
                    Image(systemName: "star.fill")
                        .font(.chein(.body))
                        .foregroundStyle(CheinColor.warning)
                        .accessibilityHidden(true)
                }
                ZStack(alignment: .bottom) {
                    Text(row.mark)
                        .font(.chein(.title2, weight: .heavy))
                        .foregroundStyle(CheinColor.textPrimary)
                        .frame(width: side, height: side)
                        .background(row.tone.color, in: Circle())
                        // `box-shadow: 0 0 0 3px #E8C55A`: the gold ring sits outside the avatar, not over it.
                        .background(Circle().fill(CheinColor.warning).padding(-3))
                    Text("\(rank)")
                        .font(.chein(.caption, weight: .bold))
                        .foregroundStyle(CheinColor.primaryText)
                        .frame(width: CheinRadius.s + CheinRadius.xs, height: CheinRadius.s + CheinRadius.xs)
                        .background(CheinColor.warning, in: Circle())
                        .offset(y: CheinRadius.xs)
                }
                .padding(.bottom, CheinRadius.xs)
                Text(row.name.text(lang))
                    .font(.chein(.footnote, weight: .semibold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                Text("\(L16Format.grouped(score(row.points))) \(unit)")
                    .font(.chein(.caption).monospacedDigit())
                    .foregroundStyle(CheinColor.textTertiary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .contentTransition(.numericText())
            }
            .frame(maxWidth: CheinSpace.cta * 2 - CheinRadius.xs)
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
                .padding(.vertical, CheinRadius.s)
                .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
                .contentShape(Rectangle())
        }
        .buttonStyle(L16Press())
        .accessibilityHint(Text(CheinCopy(zh: "打开成长中心", en: "Opens Growth").text(lang)))
    }

    private func rankLine(place: Int, name: String, mark: String, tone: L16Tone, points: Int, mine: Bool) -> some View {
        HStack(spacing: CheinRadius.s) {
            Text("\(place)")
                .font(.chein(.subhead, weight: .semibold).monospacedDigit())
                .foregroundStyle(CheinColor.textTertiary)
                .frame(minWidth: CheinSpace.side + CheinRadius.xs - 2)
                .contentTransition(.numericText())
            Text(mark)
                .font(.chein(mine && lang == .en ? .caption : .subhead, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
                .frame(width: CheinSpace.titleToContent + CheinRadius.s, height: CheinSpace.titleToContent + CheinRadius.s)
                .background(tone.color, in: Circle())
                .accessibilityHidden(true)
            HStack(spacing: CheinRadius.xs / 2) {
                Text(name)
                    .font(.chein(.body, weight: .semibold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                if mine {
                    L16Tag(text: CheinCopy(zh: "我", en: "Me").text(lang), tone: .warning)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            Text("\(L16Format.grouped(points)) \(unit)")
                .font(.chein(.subhead, weight: mine ? .semibold : .regular).monospacedDigit())
                .foregroundStyle(mine ? CheinColor.warning : CheinColor.textSecondary)
                .multilineTextAlignment(.trailing)
                .fixedSize(horizontal: false, vertical: true)
                .contentTransition(.numericText())
        }
        .accessibilityElement(children: .combine)
    }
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

/// `#5E5CE6` from `.om-lv` / `.om-bar i` (zz-opt.js); not a CheinDesign token (frozen), so lane-local.
private let l16GrowIndigo = Color(red: 94 / 255, green: 92 / 255, blue: 230 / 255)
