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
    @Environment(\.dynamicTypeSize) private var typeSize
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
    /// The page is there but its badges could not be read: not the same as 还没有点亮徽章.
    private var badgesUnread: Bool { phase == "normal" && live != nil && live?.badgeCount == nil }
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
        // Growth and badges come from the server: pull to read them again (what is shown stays while reading).
        .refreshable { await loadLive(refreshing: true) }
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
        .l16Sheet(item: $sheet) { item in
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
                title: CheinCopy(zh: "登录后查看成长记录", en: "Sign in to see your growth"),
                actionTitle: CheinCopy(zh: "登录", en: "Sign in"),
                action: { bus.push(CheinLink.to("login"), lang: lang) }
            )
        case "no-permission":
            L16GrowStateBox(
                symbol: "lock",
                title: CheinCopy(zh: "当前身份不能查看", en: "Not available for this account"),
                actionTitle: CheinCopy(zh: "刷新", en: "Refresh"),
                busy: true,
                action: { phase = "normal" }
            )
        case "normal", "celebrate", "loading", "empty", "error":
            // growthcenter: card → 总积分榜 (16 below) → 我的足迹 (hidden for a new player) → 我的徽章. No level card
            // on this page (zz-opt.js: "Growth center is the mini-program page. It does not have this level card.").
            // Direction A (growth.js `growth`): person row → big score → four stat columns → 总积分榜 row →
            // 我的徽章 / 收集册 › → seal grid or the seal empty state.
            VStack(alignment: .leading, spacing: 0) {
                summary.l16GrowRise(0)
                footprint.l16GrowRise(1)
                board.l16GrowRise(1)
                L16SecHeader(title: CheinCopy(zh: "我的徽章", en: "My badges").text(lang), link: CheinCopy(zh: "收集册", en: "Collection").text(lang)) {
                    bus.push(CheinLink.to("badges"), lang: lang)
                }
                .padding(.top, CheinSpace.side)
                badgesBlock.l16GrowRise(2)
                if phase == "celebrate" {
                    L16PopIn {
                        L16Banner(
                            text: CheinCopy(zh: "新徽章「夜行者」已点亮！", en: "New badge “Night walker” lit up!").text(lang),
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

    /// `refreshing`: pull to refresh, which keeps the shown content while reading and after a failed read.
    private func loadLive(refreshing: Bool = false) async {
        guard state == "normal", let data = L16Live.data else { return }
        guard data.isSignedIn else { live = nil; phase = "signed-out"; return }
        if !refreshing { phase = "loading" }
        let result = await data.growth()
        guard !Task.isCancelled else { return }
        switch result {
        case .loaded(let value):
            live = value
            // Points alone are progress too: the score is shown whenever the server sends one.
            phase = L16LiveMap.isNewPlayer(value) ? "empty" : "normal"
        case .empty:
            phase = "empty"
        case .failed(let message):
            if refreshing, L16Network.keepsPage(message) {
                bus.say(L16Network.refreshFailed, lang: lang)
                return
            }
            // Refused: the record of the account before does not stay behind (its name stood over the next read).
            if !L16Network.keepsPage(message) { live = nil }
            phase = message == "no-permission" ? "no-permission" : (message == "signed-out" ? "signed-out" : "error")
        case .loading:
            break
        }
    }

    // MARK: summary (`.g5-person` + `.g5-big`)

    private var personName: String {
        if let liveNickname { return liveNickname }
        return L16Live.data == nil ? CheinCopy(zh: "阿柚", en: "Ayou").text(lang) : CheinCopy(zh: "我", en: "Me").text(lang)
    }

    private var shownPoints: String { phase == "error" ? "—" : (empty && live?.points == nil ? "0" : livePoints) }

    /// HTML `.g5-person` line: 新玩家 (the new-player shell). The sample keeps its title; live shows no invented one.
    private var personLine: CheinCopy? {
        if empty { return CheinCopy(zh: "新玩家", en: "New player") }
        return L16Live.data == nil ? CheinCopy(zh: "城市探索者", en: "City explorer") : nil
    }

    /// The account picture; without one the letter circle of the name (live), the prototype picture in the sample.
    @ViewBuilder
    private var avatar: some View {
        if L16Live.data == nil {
            CheinPicture("avatar.jpg")
        } else {
            CheinRemotePicture(url: live?.avatarURL.flatMap { $0.isEmpty ? nil : URL(string: $0) }) { _ in
                Text(String(personName.prefix(1)))
                    .font(.chein(.title3, weight: .bold))
                    .foregroundStyle(L16Ink.avatarInk)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(L16Ink.avatar(String(personName.prefix(1)), mine: true))
            }
        }
    }

    private var summary: some View {
        VStack(alignment: .leading, spacing: CheinRadius.xs / 2) {
            // `.g5-person`: 48 pt avatar, name, level line; opens the own profile.
            Button {
                bus.push(CheinLink.to("user-profile"), param: "self", lang: lang)
            } label: {
                HStack(spacing: CheinRadius.s + CheinRadius.xs / 4) {
                    avatar
                        .frame(width: GrowthMetric.avatar, height: GrowthMetric.avatar)
                        .background(CheinColor.surface)
                        .clipShape(Circle())
                        .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: CheinRadius.xs / 4) {
                        Text(personName)
                            .font(.chein(.body, weight: .semibold))
                            .foregroundStyle(CheinColor.textPrimary)
                        // A live account has no title from the server: the line shows only 新玩家 for a new player.
                        if let line = personLine {
                            Text(line.text(lang))
                                .font(.chein(.footnote))
                                .foregroundStyle(CheinColor.textSecondary)
                        }
                    }
                }
                .padding(.horizontal, CheinSpace.side)
                .contentShape(Rectangle())
            }
            .buttonStyle(L16Press())
            if phase == "loading" {
                L16GrowBone(height: GrowthMetric.scoreBoneHeight * 2, corner: CheinRadius.xs)
                    .frame(width: GrowthMetric.scoreBoneWidth + CheinSpace.titleToContent + CheinRadius.xs / 2)
                    .padding(.horizontal, CheinSpace.side)
                    .padding(.top, CheinRadius.xs / 2)
            } else {
                L16BigNumber(value: shownPoints, unit: CheinCopy(zh: "积分", en: "points").text(lang))
                    .accessibilityLabel(Text("\(shownPoints) \(CheinCopy(zh: "积分", en: "points").text(lang))"))
            }
        }
    }

    // MARK: stats (`R.stats` four columns; each opens its explanation)

    @ViewBuilder
    private var footprint: some View {
        if phase == "loading" {
            HStack(spacing: CheinRadius.s) {
                ForEach(0..<stats.count, id: \.self) { _ in
                    VStack(alignment: .leading, spacing: CheinRadius.xs * 3 / 4) {
                        L16GrowBone(height: CheinSpace.sectionTop, corner: CheinRadius.xs / 2)
                            .frame(width: CheinSpace.titleToContent * 5 / 3)
                        L16GrowBone(height: CheinRadius.s, corner: CheinRadius.xs / 2)
                            .frame(width: GrowthMetric.boneValue)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.top, CheinSpace.side + CheinRadius.xs / 2)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text(CheinCopy(zh: "正在加载足迹", en: "Loading footprints").text(lang)))
        } else {
            L16StatGrid(stats: stats.map { row -> L16Stat in
                // A new player's zeros, but never for a number the server did not send.
                let value = phase == "error" ? "—" : (empty && row.2 != "—" ? "0" : row.2)
                let unit = row.3 == "km" ? "km" : nil
                return L16Stat(value: value, unit: unit, label: row.1.text(lang))
            }) { index in
                sheet = .stat(stats[index].0)
            }
        }
    }

    /// `R.list` 总积分榜: gold trophy tile, subtitle, chevron → leaderboard.
    private var board: some View {
        let rank = live?.pointsRank
        let sub: CheinCopy? = (phase == "loading" || phase == "error") ? nil
            : (rank.map { CheinCopy(zh: "第 \($0) 名", en: "Rank \($0)") }
                // Live without a rank: the hint only for a new player (an unranked or unread rank says nothing).
                ?? (live != nil && !empty ? nil : CheinCopy(zh: "完成一局即可上榜", en: "Finish a run to join")))
        return L16ListCard {
            Button {
                bus.push(CheinLink.to("leaderboard"), lang: lang)
            } label: {
                HStack(spacing: CheinRadius.s + CheinRadius.xs / 4) {
                    L16TintTile(symbol: "trophy.fill", tint: L16Ink.gold)
                    VStack(alignment: .leading, spacing: CheinRadius.xs / 4) {
                        Text(CheinCopy(zh: "总积分榜", en: "Points board").text(lang))
                            .font(.chein(.body, weight: .semibold))
                            .foregroundStyle(CheinColor.textPrimary)
                        if let sub {
                            Text(sub.text(lang))
                                .font(.chein(.subhead))
                                .foregroundStyle(CheinColor.textSecondary)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    Image(systemName: "chevron.right")
                        .font(.chein(.footnote, weight: .semibold))
                        .foregroundStyle(CheinColor.textTertiary)
                        .accessibilityHidden(true)
                }
                .frame(minHeight: L16Metric.rowHeight)
                .padding(.horizontal, L16Metric.rowInset)
                .contentShape(Rectangle())
            }
            .buttonStyle(L16Press())
        }
        .padding(.top, CheinSpace.titleToContent)
    }

    private func unit(_ raw: String) -> String {
        switch raw {
        case "枚", "条": return lang == .en ? "" : raw
        default: return raw
        }
    }

    // MARK: badges (seal grid / seal empty state)

    @ViewBuilder
    private var badgesBlock: some View {
        if phase == "loading" {
            RoundedRectangle(cornerRadius: L16Metric.listRadius, style: .continuous)
                .fill(CheinColor.surface)
                .frame(height: CheinHit.minimum * 3 - CheinRadius.s)
                .padding(.horizontal, CheinSpace.side)
                .accessibilityLabel(Text(CheinCopy(zh: "正在加载徽章", en: "Loading badges").text(lang)))
        } else if phase == "error" || badgesUnread {
            L16InlineEmpty(
                symbol: "wifi.slash",
                title: CheinCopy(zh: "加载失败", en: "Couldn't load"),
                actionTitle: CheinCopy(zh: "重试", en: "Retry"),
                busy: true
            ) {
                phase = "normal"
                if L16Live.data != nil { liveTick += 1 }
            }
        } else if empty || featured.isEmpty {
            L16SealEmpty(
                glyph: "场",
                title: CheinCopy(zh: "还没有点亮徽章", en: "No badges yet").text(lang),
                action: CheinCopy(zh: "去探索", en: "Explore").text(lang)
            ) { bus.push(CheinLink.to("home"), lang: lang) }
        } else {
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: CheinRadius.xs), count: 3), spacing: CheinSpace.titleToContent - CheinRadius.xs / 4) {
                ForEach(Array(featured.prefix(6).enumerated()), id: \.element.id) { index, badge in
                    badgeRow(badge, index: index)
                }
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.top, CheinRadius.xs)
        }
    }

    /// `.g5-medal`: 72 pt seal, name, date.
    private func badgeRow(_ badge: L16Badge, index: Int) -> some View {
        Button {
            sheet = .badge(badge)
        } label: {
            VStack(spacing: CheinRadius.xs) {
                L16BadgeSeal(badge: badge, rotation: [-5, 3, -2, 6][index % 4])
                // One line as drawn (`.g5-medal span`); at the accessibility sizes name and date wrap.
                Text(badge.name.text(lang))
                    .font(.chein(.subhead, weight: .semibold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .lineLimit(typeSize.isAccessibilitySize ? nil : 1)
                    .multilineTextAlignment(.center)
                Text(badge.earned?.text(lang) ?? "")
                    .font(.chein(.caption))
                    .foregroundStyle(CheinColor.textSecondary)
                    .lineLimit(typeSize.isAccessibilitySize ? nil : 1)
                    .multilineTextAlignment(.center)
            }
            .frame(maxWidth: .infinity)
            .contentShape(Rectangle())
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
        return L16Sheet(title: copy.0, fits: true, onConfirm: finish) {
            Text(copy.1.text(lang))
                .font(.chein(.body))
                .foregroundStyle(CheinColor.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
            CheinButton((isBadge ? CheinCopy(zh: "查看徽章", en: "View badge") : CheinCopy(zh: "知道了", en: "Got it")).text(lang), action: finish)
        }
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
    @Environment(\.dynamicTypeSize) private var typeSize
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

    /// `refreshing`: pull to refresh reads the board again past the cache, keeps it on screen while reading and
    /// after a failed read.
    private func loadLive(refreshing: Bool = false) async {
        guard state == "normal" || state == "total", showsBoard, let data = L16Live.data else { return }
        // Signed out: the boards read before carry that account's own place.
        guard data.isSignedIn else { liveBoards = [:]; liveStatus = "no-permission"; return }
        guard refreshing || liveBoards[liveKey] == nil else { liveStatus = nil; return }
        let key = liveKey
        if !refreshing { liveStatus = "loading" }
        let result = await data.leaderboard(total: total, experience: growth)
        guard !Task.isCancelled, key == liveKey else { return }
        switch result {
        case .loaded(let value):
            liveBoards[key] = value
            liveStatus = value.rows.isEmpty ? "empty" : nil
        case .empty:
            liveStatus = "empty"
        case .failed(let message):
            if refreshing, liveBoards[key] != nil, L16Network.keepsPage(message) {
                bus.say(L16Network.refreshFailed, lang: lang)
                return
            }
            if !L16Network.keepsPage(message) { liveBoards = [:] }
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
    /// My place; nil (live) when the server sends no own rank, and the 我 row is hidden.
    private var me: (rank: Int, points: Int?)? {
        if let liveBoard {
            guard let rank = liveBoard.myRank, rank > 0 else { return nil }
            return (rank: rank, points: liveBoard.myPoints)
        }
        if L16Live.data != nil { return nil }
        let sample = total ? L16Library.totalMe : L16Library.weekMe
        return (rank: sample.rank, points: sample.points)
    }
    /// Live: a person opens the profile only with the member id the server sent; the sample keeps its demo profile.
    private func profileID(_ row: L16BoardRow, sample: String) -> String? {
        if liveBoard != nil || L16Live.data != nil { return row.memberID }
        return sample
    }
    private func openProfile(_ id: String) {
        if liveBoard != nil || L16Live.data != nil {
            bus.push("member-profile", param: id, lang: lang)
        } else {
            bus.push(CheinLink.to("user-profile"), param: id, lang: lang)
        }
    }
    private var unit: String {
        // growth.js: `unit = M.lbExp ? 'EXP' : '积分'` — `EXP` stays as-is in English mode.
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
        // The board changes on the server: pull to read it again (the shown board stays while reading).
        .refreshable { await loadLive(refreshing: true) }
        .task(id: "\(phase)-\(growth)-\(liveTick)") { await loadLive() }
        .overlay(alignment: .bottom) {
            if meStuck, let me {
                meRow(me)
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
            // growth.js `loading`: `.g5-pod` of three 64 pt circles over a 60 × 12 line (1 : 1.2 : 1 columns), then
            // `ui.skeleton('list')`.
            VStack(spacing: CheinSpace.side) {
                HStack(alignment: .bottom, spacing: CheinRadius.xs) {
                    ForEach(0..<3, id: \.self) { index in
                        VStack(spacing: CheinRadius.xs) {
                            Circle()
                                .fill(CheinColor.surface)
                                .frame(width: L16StateMetric.tile, height: L16StateMetric.tile)
                                .l16GrowShimmer()
                                .clipShape(Circle())
                            L16GrowBone(height: CheinRadius.s, corner: CheinRadius.xs / 2)
                                .frame(width: CheinSpace.rowHeight - 2)
                        }
                        .frame(maxWidth: .infinity)
                        .layoutPriority(index == 1 ? 1 : 0)
                    }
                }
                .padding(.horizontal, CheinSpace.side + 4)
                .padding(.top, CheinSpace.side + CheinRadius.xs - 2)
                .accessibilityElement(children: .ignore)
                .l16LoadingLabel()
                L16GrowListBones()
            }
        case "empty":
            L16InlineEmpty(
                symbol: "trophy",
                title: CheinCopy(zh: "还没有人上榜", en: "No one here yet"),
                detail: CheinCopy(zh: "完成一次探索即可上榜", en: "Finish a run to join"),
                actionTitle: CheinCopy(zh: "去探索", en: "Explore"),
                action: { bus.push(CheinLink.to("roam"), lang: lang) }
            )
        case "error", "error-net", "error-incomplete":
            L16GrowStateBox(
                symbol: "exclamationmark.triangle",
                title: errorTitle(shown),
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
                title: CheinCopy(zh: "当前内容无法查看", en: "Not available"),
                actionTitle: CheinCopy(zh: "返回", en: "Back"),
                action: { bus.pop() }
            )
        case "normal", "total":
            board
        default:
            EmptyView()
        }
    }

    /// growth.js: `error` 排行榜没有加载出来, `error-net` 网络异常, `error-incomplete` 排行榜没有加载完.
    private func errorTitle(_ key: String) -> CheinCopy {
        switch key {
        case "error-net": return CheinCopy(zh: "网络异常", en: "No connection")
        case "error-incomplete": return CheinCopy(zh: "排行榜没有加载完", en: "Board didn’t finish loading")
        default: return CheinCopy(zh: "加载失败", en: "Couldn't load")
        }
    }

    /// Only `error-net` has a line (检查网络后重试); the others are blank.
    private func errorDetail(_ key: String) -> CheinCopy? {
        key == "error-net" ? CheinCopy(zh: "检查网络后重试", en: "Check your connection") : nil
    }

    /// `.g5-lbbar`: full-width 周榜 / 总榜 segmented control, then the 积分 / 成长 chips under it, leading.
    private var controls: some View {
        VStack(alignment: .leading, spacing: CheinRadius.s) {
            L16PillTabs(
                titles: [CheinCopy(zh: "周榜", en: "Weekly"), CheinCopy(zh: "总榜", en: "All-time")],
                index: Binding(get: { total ? 1 : 0 }, set: { phase = $0 == 0 ? "normal" : "total" })
            )
            metrics
                .padding(.horizontal, CheinSpace.side)
        }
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
            // `.g5-pod`: columns 1 : 1.2 : 1, 8 apart, `padding: 22px 20px 6px`.
            L16PodiumLayout(spacing: CheinRadius.xs) {
                ForEach(podium.indices, id: \.self) { i in
                    podiumColumn(podium[i], rank: ranks[i])
                        .l16GrowSettle(delay: Double(i) * L16GrowMotion.rankStep)
                }
            }
            .frame(maxWidth: .infinity)
            .padding(.horizontal, CheinSpace.side + CheinRadius.xs / 2)
            .padding(.top, CheinSpace.titleToContent - CheinRadius.xs / 4)
            .padding(.bottom, CheinRadius.xs * 3 / 4)
            }
            let rest = Array(all.dropFirst(hasPodium ? 3 : 0))
            if !rest.isEmpty {
                L16ListCard {
                    ForEach(Array(rest.enumerated()), id: \.offset) { offset, row in
                        if offset > 0 { L16Hairline() }
                        rankRow(place: offset + (hasPodium ? 4 : 1), row: row)
                            .l16GrowSettle(delay: Double(offset) * L16GrowMotion.rankStep)
                    }
                }
                .padding(.top, CheinSpace.side)
            }
            // In-flow place of the sticky row (`margin: 8px 16px`); hidden while the pinned copy shows.
            if let me {
            meRow(me)
                .padding(.horizontal, CheinSpace.side)
                .padding(.top, CheinRadius.s)
                .padding(.bottom, CheinRadius.xs)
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
    }

    /// `.g5-pod`: 64 pt avatars (84 pt in the middle) with a rank seal at the lower trailing edge, name, score.
    private func podiumColumn(_ row: L16BoardRow, rank: Int) -> some View {
        let side = rank == 1 ? CheinSpace.cta * 2 - CheinSpace.side - CheinRadius.xs / 2 : CheinSpace.fieldHeight + CheinRadius.xs * 3 / 4
        let column = VStack(spacing: CheinRadius.xs * 3 / 4) {
                Text(row.mark)
                    .font(rank == 1 ? Font.chein(.largeTitle, weight: .bold) : Font.chein(.title2, weight: .bold))
                    .foregroundStyle(L16Ink.avatarInk)
                    .frame(width: side, height: side)
                    .background(L16Ink.avatar(row.mark), in: Circle())
                    .overlay(alignment: .bottomTrailing) {
                        L16SealTile(glyph: "\(rank)", kind: .medal(rank), size: CheinSpace.titleToContent)
                            .offset(x: CheinRadius.xs / 2, y: CheinRadius.xs / 2)
                    }
                    .padding(.bottom, CheinRadius.xs / 2)
                // One line as drawn (`.g5-pod b`); at the accessibility sizes name and score wrap.
                Text(row.name.text(lang))
                    .font(.chein(.subhead, weight: .semibold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .lineLimit(typeSize.isAccessibilitySize ? nil : 1)
                    .minimumScaleFactor(typeSize.isAccessibilitySize ? 1 : 0.8)
                    .multilineTextAlignment(.center)
                Text("\(L16Format.grouped(score(row.points))) \(unit)")
                    .font(.chein(.footnote).monospacedDigit())
                    .foregroundStyle(CheinColor.textSecondary)
                    .lineLimit(typeSize.isAccessibilitySize ? nil : 1)
                    .multilineTextAlignment(.center)
                    .contentTransition(.numericText())
            }
            .frame(maxWidth: .infinity)
            .contentShape(Rectangle())
        let label = Text(CheinCopy(
            zh: "第 \(rank) 名，\(row.name.zh)，\(L16Format.grouped(score(row.points))) \(unit)",
            en: "Rank \(rank), \(row.name.en), \(L16Format.grouped(score(row.points))) \(unit)"
        ).text(lang))
        return Group {
            if let id = profileID(row, sample: "u\(rank + 2)") {
                Button { openProfile(id) } label: { column }
                    .buttonStyle(L16Press())
                    .accessibilityElement(children: .combine)
                    .accessibilityLabel(label)
            } else {
                column
                    .accessibilityElement(children: .combine)
                    .accessibilityLabel(label)
            }
        }
    }

    @ViewBuilder
    private func rankRow(place: Int, row: L16BoardRow) -> some View {
        if let id = profileID(row, sample: "u5") {
            Button { openProfile(id) } label: {
                rankLine(place: place, name: row.name.text(lang), mark: row.mark, points: score(row.points), mine: false, opens: true)
                    .padding(.horizontal, L16Metric.rowInset)
                    .padding(.vertical, CheinRadius.s)
                    .frame(minHeight: L16Metric.rowHeight)
                    .contentShape(Rectangle())
            }
            .buttonStyle(L16BoardRowPress())
        } else {
            rankLine(place: place, name: row.name.text(lang), mark: row.mark, points: score(row.points), mine: false, opens: false)
                .padding(.horizontal, L16Metric.rowInset)
                .padding(.vertical, CheinRadius.s)
                .frame(minHeight: L16Metric.rowHeight)
        }
    }

    /// `.g5-me`: my row as its own card with the accent outline.
    private func meRow(_ me: (rank: Int, points: Int?)) -> some View {
        Button {
            bus.push(CheinLink.to("growth"), lang: lang)
        } label: {
            rankLine(place: me.rank, name: CheinCopy(zh: "我", en: "Me").text(lang), mark: CheinCopy(zh: "我", en: "Me").text(lang),
                     points: me.points.map { score($0) }, mine: true, opens: true)
                .padding(.horizontal, L16Metric.rowInset)
                .padding(.vertical, CheinRadius.s)
                .frame(minHeight: L16Metric.rowHeight)
                .background(CheinColor.surface, in: RoundedRectangle(cornerRadius: L16Metric.listRadius, style: .continuous))
                .overlay {
                    RoundedRectangle(cornerRadius: L16Metric.listRadius, style: .continuous)
                        .strokeBorder(CheinColor.accent.opacity(0.45), lineWidth: 1.5)
                }
                .contentShape(Rectangle())
        }
        .buttonStyle(L16Press())
        .accessibilityHint(Text(CheinCopy(zh: "打开成长中心", en: "Opens Growth").text(lang)))
    }

    /// `.r5-item` rank row: 26 pt place, 44 pt mark avatar, name, score, chevron (only on a row that opens something).
    private func rankLine(place: Int, name: String, mark: String, points: Int?, mine: Bool, opens: Bool) -> some View {
        HStack(spacing: CheinRadius.s + CheinRadius.xs / 4) {
            Text("\(place)")
                .font(.chein(.body, weight: .bold).monospacedDigit())
                .foregroundStyle(mine ? CheinColor.accent : CheinColor.textSecondary)
                .frame(minWidth: CheinSpace.titleToContent + CheinRadius.xs / 4)
                .contentTransition(.numericText())
            Text(mark)
                .font(.chein(mine && lang == .en ? .caption : .body, weight: .bold))
                .foregroundStyle(L16Ink.avatarInk)
                .frame(width: L16Metric.tile, height: L16Metric.tile)
                .background(L16Ink.avatar(mark, mine: mine), in: Circle())
                .accessibilityHidden(true)
            Text(name)
                .font(.chein(.body, weight: .semibold))
                .foregroundStyle(CheinColor.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
            if let points {
                Text("\(L16Format.grouped(points)) \(unit)")
                    .font(.chein(.subhead, weight: .semibold).monospacedDigit())
                    .foregroundStyle(CheinColor.textSecondary)
                    .multilineTextAlignment(.trailing)
                    .fixedSize(horizontal: false, vertical: true)
                    .contentTransition(.numericText())
            }
            if opens {
                Image(systemName: "chevron.right")
                    .font(.chein(.footnote, weight: .semibold))
                    .foregroundStyle(CheinColor.textTertiary)
                    .accessibilityHidden(true)
            }
        }
        .accessibilityElement(children: .combine)
    }
}

/// `.g5-pod` grid: `grid-template-columns: 1fr 1.2fr 1fr`, bottom-aligned (`align-items: end`).
private struct L16PodiumLayout: Layout {
    var weights: [CGFloat] = [1, 1.2, 1]
    var spacing: CGFloat

    private func widths(_ total: CGFloat, count: Int) -> [CGFloat] {
        let used = (0..<count).map { $0 < weights.count ? weights[$0] : 1 }
        let sum = used.reduce(0, +)
        let room = max(0, total - spacing * CGFloat(max(0, count - 1)))
        return used.map { sum > 0 ? room * $0 / sum : 0 }
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let total = proposal.replacingUnspecifiedDimensions().width
        let columns = widths(total, count: subviews.count)
        var height: CGFloat = 0
        for (index, view) in subviews.enumerated() {
            height = max(height, view.sizeThatFits(ProposedViewSize(width: columns[index], height: nil)).height)
        }
        return CGSize(width: total, height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let columns = widths(bounds.width, count: subviews.count)
        var x = bounds.minX
        for (index, view) in subviews.enumerated() {
            view.place(at: CGPoint(x: x, y: bounds.maxY), anchor: .bottomLeading,
                       proposal: ProposedViewSize(width: columns[index], height: nil))
            x += columns[index] + spacing
        }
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
}

/// `.gc-sec h3`: 18 pt bold, 32 above, 12 below.
private struct GrowthSectionHeader: View {
    @Environment(\.cheinLang) private var lang
    let title: CheinCopy

    var body: some View {
        Text(title.text(lang))
            .font(.chein(.title3, weight: .bold))
            .foregroundStyle(CheinColor.textPrimary)
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityAddTraits(.isHeader)
            .padding(.horizontal, CheinSpace.side)
            .padding(.top, CheinRadius.m * 2)
            .padding(.bottom, CheinRadius.s)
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

/// `.gc-rank`: 48 pt surface row, 14 pt title, 12 pt grey 查看榜单 + chevron.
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
            HStack(spacing: CheinRadius.xs) {
                Text(title)
                    .font(.chein(.subhead))
                    .foregroundStyle(muted ? CheinColor.textTertiary : CheinColor.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: CheinRadius.s)
                HStack(spacing: CheinRadius.xs / 2) {
                    Text(value)
                        .font(.chein(.caption))
                    Image(systemName: "chevron.forward")
                        .font(.chein(.caption, weight: .semibold))
                        .accessibilityHidden(true)
                }
                .foregroundStyle(CheinColor.textSecondary)
            }
            .frame(minHeight: GrowthMetric.avatar)
            .padding(.horizontal, CheinSpace.side)
            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
            .contentShape(CheinRadius.continuous(CheinRadius.m))
        }
        .buttonStyle(L16Press())
        .padding(.horizontal, CheinSpace.side)
        .cheinHaptic(.selection, trigger: taps)
        .accessibilityLabel(Text(title))
        .accessibilityHint(Text(value))
    }
}

/// `.gc-empty`: surface card, 16 pt padding and corners, an inline `.hd` line (icon + 14 pt text) over a full-width
/// white primary capsule, 12 pt apart.
private struct GrowthEmptyCard: View {
    let symbol: String?
    let text: String
    let action: String
    let perform: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: CheinRadius.s) {
            HStack(spacing: CheinRadius.xs) {
                if let symbol {
                    Image(systemName: symbol)
                        .font(.chein(.body))
                        .foregroundStyle(CheinColor.textPrimary)
                        .accessibilityHidden(true)
                }
                Text(text)
                    .font(.chein(.subhead, weight: .medium))
                    .foregroundStyle(CheinColor.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            CheinButton(action, action: perform)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(CheinSpace.side)
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
        .padding(.horizontal, CheinSpace.side)
    }
}
