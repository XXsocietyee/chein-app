import SwiftUI

@MainActor struct GrowthLeaderboardView: View {
    @Environment(\.locale) private var locale
    let reader: any GrowthCenterReading
    @Environment(\.cyPalette) private var palette
    @Environment(\.growthExploreHomeAction) private var injectedExploreHome
    @Environment(\.rootTabSwitch) private var rootTabSwitch
    private var onExploreHome: (() -> Void)? { rootTabSwitch.growthExploreFallback(injectedExploreHome) }
    @Environment(\.scenePhase) private var scenePhase
    @QuestifyReduceMotion private var reduceMotion
    private var reads: GrowthNormalReadTask { model.overviewReads }
    @State private var query = GrowthBoardQuery()
    @State private var explorePresentationID = UUID()
    @State private var exploreVisible = false
    @State private var exploreConsumed = false
    @State private var latestReaderID: ObjectIdentifier?
    @StateObject private var model = GrowthCenterScreenModel<GrowthLeaderboard>()
    private var key: GrowthCenterLoadKey { GrowthCenterLoadKey(scope: reader.scope, query: query) }
    private var metricChips: some View {
        GrowthBoardChips(title: "growth.board.metric", selection: $query.metric, options: GrowthBoardMetric.allCases) { "growth.metric." + $0.rawValue }
            .accessibilityIdentifier("growth.board.metric")
    }
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: CYDS.Space.x4) {
                if reader.isOfflineExample {
                    Text("growth.offlineExample")
                        .cyText(.caption)
                        .foregroundStyle(CYDS.Tone.text2)
                        .padding(.horizontal, CYDS.Space.pageX)
                }
                // Mini-program order: 周榜 / 总榜 chips first; 积分榜 / 成长榜 chips sit between the podium and the rows.
                // MP leaderboard index.wxml (de13d8e3): 分隔线去掉. No hairline between the chips and the board.
                // vf 12-11: MP .gc-tabs margin 0 48rpx; the no-podium .gc-metric-row padding 32rpx 48rpx 0.
                VStack(alignment: .leading, spacing: GrowthMPBoard.rpx(32)) {
                    GrowthBoardChips(title: "growth.board.period", selection: $query.period, options: GrowthBoardPeriod.allCases) { "growth.period." + $0.rawValue }
                        .accessibilityIdentifier("growth.board.period")
                    if model.value(key: key)?.isAbsentGrowthBoard != false { metricChips }
                }
                .padding(.horizontal, GrowthMPBoard.rpx(48))
                if !reader.isAuthenticated {
                    CYGroupedSectionCard { GrowthCenterIssueView(issue: .login) }
                } else if !reader.isConfigured {
                    CYGroupedSectionCard { GrowthCenterIssueView(issue: .notConfigured) }
                } else if model.isLoading || model.loadedKey != key {
                    // P10: MP cy-skeleton list ×3, with words saying what loads.
                    CYGroupedSectionCard {
                        CYSkeleton(variant: .row, label: "growth.board.loading")
                            .accessibilityIdentifier("growth.board.loading")
                    }
                    .transition(.cyBlurSwap(distance: 0, reduceMotion: reduceMotion))
                } else if let issue = model.issue(key: key) {
                    // vf 12-11: MP cy-error `fill size="lg"` sits on the page, not inside a card.
                    Group {
                        if issue == .notConfigured { GrowthNormalLeaderboardHoldView() }
                        // MP leaderboard wxml cy-error: 当前内容无法查看 (denied) / 排行榜加载失败, 重新加载.
                        else { GrowthCenterIssueView(issue: issue, retry: reload, failedTitle: "mp.growth.boardFailed", deniedTitle: "mp.growth.boardDenied") }
                    }
                    .padding(.horizontal, GrowthMPBoard.rpx(48))
                    .padding(.top, CYDS.Space.x8)
                    .transition(.cyBlurSwap(distance: 0, reduceMotion: reduceMotion))
                } else if let board = model.value(key: key) {
                    if board.isAbsentGrowthBoard {
                        // MP wxml cy-empty kind="empty" (!loading && !top3[0] && !rest.length && !me): the empty art,
                        // 这张榜还没有人上榜 · 完成一次城市探索即可累计{{unit}} · 去探索 (goExplore), in one outlined card.
                        // vf 12-11: MP cy-empty `fill size="lg"` on the page (no card).
                        emptyBoard(board)
                            .padding(.horizontal, GrowthMPBoard.rpx(48))
                            .padding(.top, CYDS.Space.x8)
                            .transition(.cyBlurSwap(distance: 0, reduceMotion: reduceMotion))
                    } else {
                        // vf 12-11: MP .gc-podium sits straight on the page (padding 48rpx 48rpx 0), no card.
                        GrowthLeaderboardPodiumView(entries: Array(board.list.prefix(3)), metric: board.metric)
                            .padding(.horizontal, GrowthMPBoard.rpx(48))
                            .padding(.top, GrowthMPBoard.rpx(48))
                            .transition(.cyBlurSwap(distance: 0, reduceMotion: reduceMotion))
                        // MP .gc-metric-row--board: right-aligned, padding 32rpx 48rpx 16rpx.
                        HStack {
                            Spacer(minLength: 0)
                            metricChips
                        }
                        .padding(.horizontal, GrowthMPBoard.rpx(48))
                        .padding(.top, GrowthMPBoard.rpx(32) - CYDS.Space.x4)
                        .padding(.bottom, GrowthMPBoard.rpx(16) - CYDS.Space.x4)
                        .transition(.cyBlurSwap(distance: 0, reduceMotion: reduceMotion))
                        leaderboardRows(board)
                            .transition(.cyBlurSwap(distance: 0, reduceMotion: reduceMotion))
                    }
                }
            }
            .padding(.bottom, CYDS.Space.x8)
        }
        .cyLiquidCanvas()
        .cyMotion(.smooth, value: model.isLoading)
        .cyMotion(.smooth, value: query)
        .cyPlainPlayer()
        // MP onPullDownRefresh: pull to read again, like the toolbar refresh.
        .refreshable { CYHaptics.impactLight.play(); await load() }
        .appNavigationTitle("growth.board.title")
        .navigationBarTitleDisplayMode(.inline)
        .cyHideTabBar()
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button(action: reload) { Label("growth.refresh", systemImage: "arrow.clockwise") }
                    .disabled(model.isLoading || !reader.isAuthenticated || !reader.isConfigured)
                    .accessibilityIdentifier("growth.board.refresh")
            }
        }
        .modifier(GrowthCenterReadLifecycle(key: key, refresh: load, cancel: model.cancelPending))
        .onAppear { exploreVisible = true; exploreConsumed = false; explorePresentationID = UUID(); latestReaderID = ObjectIdentifier(reader) }
        .onDisappear { exploreVisible = false; explorePresentationID = UUID() }
        .onChange(of: scenePhase) { _, _ in explorePresentationID = UUID() }
        .onChange(of: ObjectIdentifier(reader)) { _, value in latestReaderID = value; explorePresentationID = UUID() }
    }
    @ViewBuilder private func leaderboardRows(_ board: GrowthLeaderboard) -> some View {
        // LEADER-1: the viewer's own row in the list is highlighted, and the closing 我 row is added only
        // when the viewer is not already listed (matched by memberId).
        // MP .gc-row is padding and radius only. .gc-row-me is the highlighted card, not a divider.
        let meID = board.me.memberID
        let listed = meID != nil && board.list.contains { $0.memberID == meID }
        let restEntries = Array(board.list.enumerated().dropFirst(3))
        let hasPinnedMe = !listed && board.me.rank != nil
        if !restEntries.isEmpty || hasPinnedMe {
            // vf 12-11: MP .gc-list — rows on the page (padding 12rpx 28rpx 0), no surrounding card; .gc-row-me adds
            // margin-top 8rpx on its own.
            LazyVStack(alignment: .leading, spacing: 0) {
                ForEach(restEntries, id: \.offset) { index, row in
                    GrowthLeaderboardRow(entry: row, fallback: "growth.explorer", metric: board.metric,
                                         isMe: meID != nil && row.memberID == meID, listIndex: index)
                        .accessibilityIdentifier("growth.board.row.\(index)")
                }
                if !listed, let rank = board.me.rank {
                    GrowthLeaderboardRow(entry: board.me, fallback: "growth.me", metric: board.metric, isMe: true, listIndex: -1)
                        .accessibilityIdentifier("growth.board.me.\(rank)")
                }
            }
            .padding(.horizontal, GrowthMPBoard.rpx(28))
            .padding(.top, GrowthMPBoard.rpx(12) - CYDS.Space.x4)
        }
    }
    /// MP cy-empty (kind="empty", fill, size lg) with its one CTA 去探索. LEADER-4: the unit follows the selected board.
    private func emptyBoard(_ board: GrowthLeaderboard) -> some View {
        let unit = appLocalized(String.LocalizationValue(stringLiteral: "growth.unit." + board.metric.rawValue), locale: locale)
        let hint: LocalizedStringKey = "growth.board.emptyHint \(unit)"
        return CYEmptyState(systemImage: "tray", "growth.board.empty", detail: hint,
                            messageIdentifier: "growth.board.empty",
                            actionTitle: "growthExplore.openHome", actionIdentifier: "growthExplore.openHome",
                            action: exploreAction(board))
    }
    /// MP goExplore. Nil (no CTA) when the host has no home route; a stale or consumed presentation does nothing.
    private func exploreAction(_ board: GrowthLeaderboard) -> (() -> Void)? {
        guard let onExploreHome else { return nil }
        let selection = GrowthLeaderboardExploreSelection(readerID: ObjectIdentifier(reader), key: key,
            board: board, presentationID: explorePresentationID)
        return {
            guard !exploreConsumed, exploreVisible, scenePhase == .active,
                  selection.accepts(readerID: latestReaderID, key: key, board: model.value(key: key),
                      presentationID: explorePresentationID, visible: exploreVisible,
                      authenticated: reader.isAuthenticated, configured: reader.isConfigured,
                      loading: model.isLoading, hasIssue: model.issue(key: key) != nil) else { return }
            exploreConsumed = true; explorePresentationID = UUID()
            onExploreHome()
        }
    }
    private func reload() { reads.start { await readLeaderboard() } }
    private func load() async { await reads.run { await readLeaderboard() } }
    private func readLeaderboard() async {
        explorePresentationID = UUID(); exploreConsumed = false; latestReaderID = ObjectIdentifier(reader)
        guard reader.isAuthenticated, reader.isConfigured else { model.invalidate(); return }
        let captured = key, requested = query
        await model.load(key: captured, currentKey: { key }) { try await reader.leaderboard(query: requested) }
    }
}

/// A current successful empty-board presentation only. It carries no outbound
/// player/rank data; the action is the host's existing zero-argument home route.
/// Top 3 and the rest come from `list`. 我 is absent only when `me.rank` is absent,
/// the same gate as the closing row. A failed read never builds this selection.
struct GrowthLeaderboardExploreSelection {
    let readerID: ObjectIdentifier
    let key: GrowthCenterLoadKey
    let board: GrowthLeaderboard
    let presentationID: UUID
    func accepts(readerID: ObjectIdentifier?, key: GrowthCenterLoadKey, board: GrowthLeaderboard?,
                 presentationID: UUID, visible: Bool, authenticated: Bool, configured: Bool,
                 loading: Bool, hasIssue: Bool) -> Bool {
        visible && authenticated && configured && !loading && !hasIssue &&
            self.readerID == readerID && self.key == key && self.presentationID == presentationID &&
            self.board.isAbsentGrowthBoard && self.board == board
    }
}
extension GrowthLeaderboard {
    /// Mini-program empty board: no first-place row, no rows after third, and no 我.
    /// `list` is top 3 plus the rest. 我 is the unlisted row, drawn only when `me.rank` exists.
    fileprivate var isAbsentGrowthBoard: Bool { list.isEmpty && me.rank == nil }
}

private struct GrowthLeaderboardRow: View {
    @Environment(\.cyPalette) private var palette
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    let entry: GrowthLeaderboardEntry
    let fallback: LocalizedStringKey
    let metric: GrowthBoardMetric
    var place: Int? = nil
    var isMe = false
    /// G8-C: MP toRow index (pinned 我 row is -1), picks the Memoji placeholder.
    var listIndex: Int = 0
    var body: some View {
        // Mini-program order: rank, name, trailing score + unit. One tappable-height row;
        // at accessibility sizes the score drops under the name instead of squeezing it.
        let stacked = dynamicTypeSize.isAccessibilitySize
        // vf 12-11: MP .gc-row — gap 26rpx, padding 22rpx 16rpx, radius 28rpx; .gc-row-me padding 26rpx 16rpx,
        // margin-top 8rpx, radius 32rpx, white 10%→5% wash with a 1rpx white 10% line.
        HStack(alignment: stacked ? .top : .center, spacing: GrowthMPBoard.rpx(26)) {
            Group {
                if let place { GrowthPodiumMark(place: place) }
                else if let rank = entry.rank { Text(rank, format: .number).cyNumericRoll(Double(rank)) }
                else { Text("growth.unranked") }
            }
            // LEADER-5: MP `.gc-row-rank` 16px / 600 secondary, 40rpx wide, centred; the 我 row is primary / 700.
            .cyText(.cardTitle, weight: isMe ? .bold : .semibold, monospacedDigit: true)
            .foregroundStyle(isMe ? palette.textPrimary : palette.textTertiary)
            .frame(minWidth: GrowthMPBoard.rpx(40), alignment: .center)
            GrowthRankedAvatar(entry: entry, listIndex: listIndex)
            VStack(alignment: .leading, spacing: 4) {
                let layout = stacked ? AnyLayout(VStackLayout(alignment: .leading, spacing: 4)) : AnyLayout(HStackLayout(spacing: GrowthMPBoard.rpx(14)))
                layout {
                    // MP .gc-row-name 14px / 600; .gc-me-name 14px / 700.
                    GrowthCenterName(name: entry.nickname, fallback: fallback).cyText(.bodyCompact, weight: isMe ? .bold : .semibold)
                        .foregroundStyle(CYDS.Tone.text).lineLimit(stacked ? nil : 2)
                    if isMe { GrowthMPMeTag() }
                }
                // G8-C: MP leaderboard wxml:130-158 rows carry no rank-percentage line.
                if stacked { score(alignment: .leading) }
            }
            if !stacked {
                Spacer(minLength: 8)
                score(alignment: .trailing)
            }
        }
        .accessibilityElement(children: .combine)
        .padding(.vertical, GrowthMPBoard.rpx(isMe ? 26 : 22))
        .padding(.horizontal, GrowthMPBoard.rpx(16))
        .background {
            if isMe {
                let shape = RoundedRectangle(cornerRadius: GrowthMPBoard.rpx(32), style: .continuous)
                shape.fill(LinearGradient(colors: [Color.white.opacity(0.10), Color.white.opacity(0.05)], startPoint: .leading, endPoint: .trailing))
                    .overlay(shape.strokeBorder(Color.white.opacity(0.10), lineWidth: CYDS.Size.hairline))
            }
        }
        .padding(.top, isMe ? GrowthMPBoard.rpx(8) : 0)
    }
    /// MP .gc-row-score: number then unit on one line (gap 10rpx); .gc-num 12px / 600 secondary, .gc-unit 11px;
    /// the 我 row's number is .gc-num-g 14px / 700 gold with the darker gold unit.
    private func score(alignment: HorizontalAlignment) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: GrowthMPBoard.rpx(10)) {
            GrowthCenterInteger(value: entry.score).cyText(isMe ? .bodyCompact : .caption, weight: isMe ? .bold : .semibold, monospacedDigit: true)
                .cyNumericRoll(Double(entry.score ?? 0))
                .foregroundStyle(isMe ? GrowthMPBoard.gold : palette.textTertiary)
            Text(LocalizedStringKey("growth.unit." + metric.rawValue)).cyText(.caption)
                .foregroundStyle(isMe ? GrowthMPBoard.goldUnit : palette.textTertiary)
        }
    }
}

/// MP .gc-me-tag: 我 on a gold block — 11px / 700 black, padding 2rpx 12rpx, radius 12rpx.
private struct GrowthMPMeTag: View {
    var body: some View {
        Text("growth.board.meTag")
            .cyText(.caption, weight: .bold)
            .foregroundStyle(CYDS.Tone.onAccent)
            .padding(.vertical, GrowthMPBoard.rpx(2))
            .padding(.horizontal, GrowthMPBoard.rpx(12))
            .background(GrowthMPBoard.gold, in: RoundedRectangle(cornerRadius: GrowthMPBoard.rpx(12), style: .continuous))
            .fixedSize()
    }
}

/// vf 12-11: MP leaderboard/index.wxss literals (rpx → pt at the 390 pt design width) and its gold / bronze set.
enum GrowthMPBoard {
    /// rpx → pt: value × 390 / 750.
    static func rpx(_ value: CGFloat) -> CGFloat { value * 390 / 750 }
    /// MP gold (.gc-num-g / .gc-me-tag) → the shared medal gold token.
    static var gold: Color { CYColor.medalGold }
    /// MP .gc-unit-g (darker gold).
    static var goldUnit: Color { CYColor.medalGold.opacity(0.66) }
    /// MP RING_BG / medal gradients: 1 and 2 gold, 3 bronze (light → deep, 135°).
    static func ring(place: Int) -> LinearGradient {
        let base: Color = place == 3 ? CYColor.medalBronze : CYColor.medalGold
        let light: Double = place == 2 ? 0.62 : 0.72
        return LinearGradient(colors: [base.opacity(light), base], startPoint: .topLeading, endPoint: .bottomTrailing)
    }
}

/// LEADER-6: a ranked person's own photo goes through `CYAvatarView`. G8-C: a missing or non-HTTPS avatar
/// shows the MP Memoji placeholder (leaderboard index.js:14-17, 207-208: `MEMOJI[max(index, 0) % 3]`);
/// the leaderboard initial (`GrowthLeaderboardAvatarBadge`) stays only as the no-index fallback.
private struct GrowthRankedAvatar: View {
    @Environment(\.cyPalette) private var palette
    let entry: GrowthLeaderboardEntry
    var size: CYAvatarSize = .md
    var listIndex: Int? = nil
    /// vf 12-11: an MP diameter that is not one of the CYAvatarSize steps (podium 160rpx / 132rpx).
    var diameter: CGFloat? = nil
    @ScaledMetric(relativeTo: .body) private var scaleFactor: CGFloat = 1

    private var remoteAvatar: URL? {
        guard let raw = GrowthCenterFormatting.nonempty(entry.avatar)?.trimmingCharacters(in: .whitespacesAndNewlines),
              let url = URL(string: raw), url.scheme?.lowercased() == "https",
              let host = url.host, !host.isEmpty, url.user == nil else { return nil }
        return url
    }

    /// Same clamp as `CYAvatarView`, so the initial stays one disc at every Dynamic Type step.
    private var dimension: CGFloat { (diameter ?? size.rawValue) * min(max(scaleFactor, 0.85), 1.35) }

    private var monogram: String { GrowthLeaderboardAvatarBadge(entry: entry).monogram }

    private var monogramStyle: CYTextStyle {
        switch size {
        case .lg, .xl: return .sectionTitle
        case .xs, .sm, .md: return .label
        }
    }

    var body: some View {
        Group {
            if let remoteAvatar {
                let name = GrowthCenterFormatting.nonempty(entry.nickname)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? monogram
                CYAvatarView(url: remoteAvatar, name: name, size: size)
                    .scaleEffect((diameter ?? size.rawValue) / size.rawValue)
                    .frame(width: dimension, height: dimension)
            } else if let listIndex {
                GrowthLeaderboardMemoji.image(listIndex: listIndex)
                    .resizable()
                    .scaledToFill()
                    .frame(width: dimension, height: dimension)
                    .clipShape(Circle())
            } else {
                Text(verbatim: monogram)
                    .cyText(monogramStyle, weight: .semibold)
                    .foregroundStyle(palette.textPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
                    .frame(width: dimension, height: dimension)
                    .background(palette.bgRaised, in: Circle())
            }
        }
        .accessibilityHidden(true)
    }
}

struct GrowthPodiumMark: View {
    @Environment(\.cyPalette) private var palette
    let place: Int
    private var tint: Color { place == 1 ? palette.warning : place == 2 ? palette.textSecondary : palette.textTertiary }
    private var label: LocalizedStringKey { place == 1 ? "growth.board.podium.first" : place == 2 ? "growth.board.podium.second" : "growth.board.podium.third" }
    var body: some View {
        Image(systemName: "medal.fill").foregroundStyle(tint)
            .accessibilityLabel(Text(label))
    }
}

/// Mini-program chip pair (周榜 / 总榜, 积分榜 / 成长榜) on the shared chip tabs.
private struct GrowthBoardChips<Option: Hashable & Identifiable>: View {
    @Environment(\.cyPalette) private var palette
    let title: LocalizedStringKey
    @Binding var selection: Option
    let options: [Option]
    let key: (Option) -> String
    init(title: LocalizedStringKey, selection: Binding<Option>, options: [Option], key: @escaping (Option) -> String) {
        self.title = title; self._selection = selection; self.options = options; self.key = key
    }
    @Environment(\.locale) private var locale
    /// vf 12-11: MP cy-tabs `variant="chip"` — one pill per option, no shared track: padding 14rpx 28rpx, gap 16rpx,
    /// --cy-color-bg-elevated, 12px / 400 primary; the selected pill is the inverse white fill, black, 500.
    /// Hit area stays 44 pt (MP ::after expands the pill to 88rpx).
    var body: some View {
        HStack(spacing: GrowthMPBoard.rpx(16)) {
            ForEach(options, id: \.self) { option in
                let isOn = option == selection
                Button {
                    guard selection != option else { return }
                    selection = option
                } label: {
                    Text(verbatim: appLocalized(String.LocalizationValue(key(option)), locale: locale))
                        .cyText(.caption, weight: isOn ? .medium : .regular)
                        .foregroundStyle(isOn ? CYDS.Tone.onAccent : CYDS.Tone.text)
                        .padding(.vertical, GrowthMPBoard.rpx(14))
                        .padding(.horizontal, GrowthMPBoard.rpx(28))
                        .background(isOn ? CYDS.Tone.accent : CYDS.Tone.card, in: Capsule())
                        .frame(minHeight: CYDS.Size.touch)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(isOn ? .isSelected : [])
            }
        }
        .sensoryFeedback(.selection, trigger: selection)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Text(title))
    }
}

/// Mini-program podium: 2 · 1 · 3, avatar discs with the existing crown and rings, name, score + unit. Unknown score is an em dash.
private struct GrowthLeaderboardPodiumView: View {
    @Environment(\.cyPalette) private var palette
    let entries: [GrowthLeaderboardEntry]
    let metric: GrowthBoardMetric
    /// a11y-dt r3: the podium place grows with Dynamic Type instead of clipping in a fixed 28 pt circle.
    @ScaledMetric(relativeTo: .caption) private var placeBadge: CGFloat = 28
    @Environment(\.themeDomain) private var themeDomain
    var body: some View {
        // vf 12-11: MP .gc-podium — flex-end, centred, gap 28rpx; side columns ≤ 208rpx, first ≤ 260rpx.
        HStack(alignment: .bottom, spacing: GrowthMPBoard.rpx(28)) {
            ForEach([1, 0, 2], id: \.self) { index in
                if index < entries.count { column(entries[index], place: index + 1) }
                else { Color.clear.frame(maxWidth: GrowthMPBoard.rpx(208)) }
            }
        }
        .frame(maxWidth: .infinity)
    }
    private func column(_ entry: GrowthLeaderboardEntry, place: Int) -> some View {
        // LEADER-6 (MP RING_BG): gold / pale gold / bronze rings for 1 · 2 · 3 (shared medal tokens, no hand-mixed RGB).
        let first = place == 1
        let name = GrowthCenterFormatting.nonempty(entry.nickname)
        // MP .gc-ring-1 172rpx / .gc-ring-2 144rpx; .gc-pav-1 160rpx / .gc-pav-2 132rpx with a 4rpx black edge.
        let ringSize = GrowthMPBoard.rpx(first ? 172 : 144)
        let avatarSize = GrowthMPBoard.rpx(first ? 160 : 132)
        // MP .gc-medal-1 52rpx / .gc-medal-2/3 44rpx, 4rpx black edge, bottom -12rpx.
        let medalSize = max(placeBadge * (first ? 52.0 / 56.0 : 44.0 / 56.0), GrowthMPBoard.rpx(first ? 52 : 44))
        return VStack(spacing: 0) {
            // LEADER-6: MP `gc-crown` star above the first place (decorative), margin-bottom 8rpx.
            if first {
                Image(systemName: "star.fill").cyText(.cardTitle).foregroundStyle(GrowthMPBoard.gold)
                    .padding(.bottom, GrowthMPBoard.rpx(8))
                    .accessibilityHidden(true)
            }
            ZStack(alignment: .bottom) {
                Circle().fill(GrowthMPBoard.ring(place: place))
                    .frame(width: ringSize, height: ringSize)
                GrowthRankedAvatar(entry: entry, size: first ? .xl : .lg, listIndex: place - 1, diameter: avatarSize)
                    .overlay(Circle().strokeBorder(CYDS.Tone.bg, lineWidth: GrowthMPBoard.rpx(4)))
                    .frame(width: ringSize, height: ringSize)
                Text(place, format: .number).cyText(first ? .bodyCompact : .caption, weight: .bold).cyNumericRoll(Double(place))
                    .foregroundStyle(CYDS.Tone.onAccent)
                    .frame(width: medalSize, height: medalSize)
                    .background(GrowthMPBoard.ring(place: place), in: Circle())
                    .overlay(Circle().strokeBorder(CYDS.Tone.bg, lineWidth: GrowthMPBoard.rpx(4)))
                    .offset(y: GrowthMPBoard.rpx(12))
                    .accessibilityHidden(true)
            }
            // MP .gc-pod-name margin-top 24rpx (first 26rpx); 12px / 600, first 14px / 700.
            GrowthCenterName(name: entry.nickname, fallback: "growth.explorer")
                .cyText(first ? .bodyCompact : .caption, weight: first ? .bold : .semibold)
                .foregroundStyle(palette.textPrimary).cyWrapText(alignment: .center)
                .padding(.top, GrowthMPBoard.rpx(first ? 26 : 24))
            // MP .gc-pod-score margin-top 8rpx, gap 8rpx: medal dot, number, unit (first place in gold).
            HStack(spacing: GrowthMPBoard.rpx(8)) {
                Circle().fill(GrowthMPBoard.ring(place: place == 2 ? 1 : place))
                    .frame(width: GrowthMPBoard.rpx(first ? 24 : 22), height: GrowthMPBoard.rpx(first ? 24 : 22))
                    .accessibilityHidden(true)
                // LEADER-5: `dataXL` overflowed a ⅓ column; MP `.gc-num` is label-sized.
                GrowthCenterInteger(value: entry.score).cyText(first ? .bodyCompact : .caption, weight: first ? .bold : .semibold, monospacedDigit: true)
                    .cyNumericRoll(Double(entry.score ?? 0))
                    .foregroundStyle(first ? GrowthMPBoard.gold : palette.textTertiary)
                Text(LocalizedStringKey("growth.unit." + metric.rawValue)).cyText(.caption)
                    .foregroundStyle(first ? GrowthMPBoard.goldUnit : palette.textTertiary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.top, GrowthMPBoard.rpx(8))
        }
        .frame(maxWidth: GrowthMPBoard.rpx(first ? 260 : 208))
        .frame(maxWidth: .infinity)
        // LEADER-2: the place is the label; the combined name + score stay as the value.
        .accessibilityElement(children: .combine)
        .accessibilityLabel(Text(place == 1 ? "growth.board.podium.first" : place == 2 ? "growth.board.podium.second" : "growth.board.podium.third"))
        .accessibilityValue(podiumSpokenValue(name: name, score: entry.score))
        .accessibilityIdentifier("growth.board.row.\(place - 1)")
    }
    /// a11y-dt run 65: the visible fallback name and "Unknown" instead of "dash"; one comma per locale.
    private func podiumSpokenValue(name: String?, score: Int?) -> Text {
        let who: Text = name.map { Text(verbatim: $0) } ?? Text("growth.explorer")
        let points: Text = PageTemplateVoiceOver.spoken(optional: GrowthCenterFormatting.nonnegative(score).map(String.init))
        let unit: Text = Text(LocalizedStringKey("growth.unit." + metric.rawValue))
        return who + Text(verbatim: ", ") + points + Text(verbatim: " ") + unit
    }
}

/// G8-C: MP leaderboard Memoji placeholders (index.js:14-17), rotated by list index; the pinned 我 row (-1) uses the first.
enum GrowthLeaderboardMemoji {
    static func slot(listIndex: Int) -> Int { max(listIndex, 0) % 3 }
    static func image(listIndex: Int) -> Image {
        switch slot(listIndex: listIndex) {
        case 1: return MPAsset.AvatarDefault.memoji2
        case 2: return MPAsset.AvatarDefault.memoji3
        default: return MPAsset.AvatarDefault.memoji1
        }
    }
}
