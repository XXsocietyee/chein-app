import SwiftUI

/// Optional ordinary-home navigation supplied by the account host. Nil leaves
/// the read surface usable without pretending to navigate or acquire location.
private struct GrowthExploreHomeActionKey: EnvironmentKey {
    static let defaultValue: (() -> Void)? = nil
}
extension EnvironmentValues {
    var growthExploreHomeAction: (() -> Void)? {
        get { self[GrowthExploreHomeActionKey.self] }
        set { self[GrowthExploreHomeActionKey.self] = newValue }
    }
    /// GROWTH-5: the signed-in viewer's own name and avatar (MP `app.getNickname()` / `app.getAvatar()`), set by the
    /// tab root. The growth person row reads it, so it shows even when the rank read fails.
    var growthSessionProfile: GrowthSessionProfile? {
        get { self[GrowthSessionProfileKey.self] }
        set { self[GrowthSessionProfileKey.self] = newValue }
    }
}

struct GrowthSessionProfile: Equatable {
    let name: String?
    /// GROWTH-5: the session avatar URL, drawn on the score card (MP growthcenter wxml:17-21).
    let avatar: String?
}
private struct GrowthSessionProfileKey: EnvironmentKey {
    static let defaultValue: GrowthSessionProfile? = nil
}

extension RootTabSwitch {
    /// GROWTH-6 / LEADER-8: an entry that injected no explore action still gets 去探索 when the root tabs can switch.
    @MainActor func growthExploreFallback(_ injected: (() -> Void)?) -> (() -> Void)? {
        if let injected { return injected }
        guard isAvailable else { return nil }
        return { MainActor.assumeIsolated { self(.home) } }
    }
}

@MainActor struct GrowthCenterView: View {
    @Environment(\.locale) private var locale
    let reader: any GrowthCenterReading
    @Environment(\.growthExploreHomeAction) private var injectedExploreHome
    @Environment(\.rootTabSwitch) private var rootTabSwitch
    @Environment(\.growthSessionProfile) private var sessionProfile
    private var onExploreHome: (() -> Void)? { rootTabSwitch.growthExploreFallback(injectedExploreHome) }
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.cyPalette) private var palette
    @QuestifyReduceMotion private var reduceMotion
    @State private var badgePresentationID = UUID()
    @State private var badgeVisible = false
    @State private var badgeExploreConsumed = false
    @State private var latestReaderID: ObjectIdentifier?
    @State private var unlockTracker = GrowthBadgeUnlockTracker()
    @State private var unlockTrackerKey: GrowthCenterLoadKey?
    @State private var newlyLitBadges: [String] = []
    /// cloud-1205: the app-level queue when one is mounted above (the app root); the local one only in fixtures.
    @Environment(\.cyCelebrationCenter) private var sharedCelebrations
    @State private var localCelebrations = CYCelebrationCenter()
    private var celebrations: CYCelebrationCenter { sharedCelebrations ?? localCelebrations }
    @State private var lastKnownLevel: [GrowthCenterLoadKey: Int] = [:]
    /// Design hand-off r1 PL-45: a level increase is a full-screen moment, not a small dialog.
    @State private var levelUp: CYLevelUpPayload?
    private var reads: GrowthNormalReadTask { model.overviewReads }
    @StateObject private var model = GrowthCenterScreenModel<GrowthCenterOverview>()
    private var key: GrowthCenterLoadKey { GrowthCenterLoadKey(scope: reader.scope) }
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: CYDS.Space.section) {
                if reader.isOfflineExample {
                    Text("growth.offlineExample")
                        .cyText(.meta)
                        .foregroundStyle(CYDS.Tone.text2)
                        .padding(.horizontal, CYDS.Space.pageX)
                }
                if !reader.isAuthenticated {
                    CYGroupedSectionCard { GrowthCenterIssueView(issue: .login) }
                } else if !reader.isConfigured {
                    CYGroupedSectionCard { GrowthCenterIssueView(issue: .notConfigured) }
                } else if model.isLoading || model.loadedKey != key {
                    // P10 (MP aria 正在加载积分/足迹/徽章): the skeleton says what is loading.
                    // pp10 (12-10): MP growthcenter keeps the page's shape while it reads — score card placeholder,
                    // 我的足迹 rows, 我的徽章 — so the loading page has the same three blocks in the same order.
                    VStack(alignment: .leading, spacing: CYDS.Space.section) {
                        CYGroupedSectionCard {
                            CYSkeleton(variant: .merchantMetric, label: "growth.loading")
                                .accessibilityIdentifier("growth.loading")
                        }
                        loadingSection("growth.overview")
                        loadingSection("growth.badges")
                    }
                    .transition(.cyBlurSwap(distance: 0, reduceMotion: reduceMotion))
                } else if let issue = model.issue(key: key) {
                    CYGroupedSectionCard { GrowthCenterIssueView(issue: issue, retry: reload) }
                        .transition(.cyBlurSwap(distance: 0, reduceMotion: reduceMotion))
                } else if let overview = model.value(key: key) {
                    Group {
                        if let gate = Self.accessGate(overview) {
                            // MP wxml:10-13: 401/403 on any read replaces the page. The other cards stay hidden.
                            CYGroupedSectionCard { GrowthCenterIssueView(issue: gate, retry: reload) }
                        } else {
                            scoreHero(overview)
                            if !newlyLitBadges.isEmpty {
                                CYGroupedSectionCard {
                                    HStack(alignment: .top) {
                                        Image(systemName: "sparkles").cySuccessBounce(trigger: newlyLitBadges.count).accessibilityHidden(true)
                                        GrowthNewlyLitBadges(names: newlyLitBadges)
                                    }
                                    // The whole status is one announcement, never the SF Symbol's
                                    // default "Sparkle" label instead of the newly earned badge names.
                                    .accessibilityElement(children: .combine)
                                    .accessibilityLabel(Text("growth.badges.newlyLit") + Text(verbatim: ": " + newlyLitBadges.formatted(.list(type: .and))))
                                    .accessibilityIdentifier("growth.badges.newlyLit")
                                }
                            }
                            footprint(overview)
                            badges(overview)
                        }
                    }
                    .transition(.cyBlurSwap(distance: 0, reduceMotion: reduceMotion))
                    // B68: the mini-program page ends with 我的徽章; missions, check-ins and streak live on the profile growth card.
                }
            }
            .padding(.bottom, CYDS.Space.x8)
        }
        .cyLiquidCanvas()
        .cyMotion(.smooth, value: model.isLoading)
        .cyPlainPlayer()
        // MP onPullDownRefresh: pull to read again, like the toolbar refresh.
        .refreshable { CYHaptics.impactLight.play(); await load() }
        // pp10 (12-10): MP cy-page-title 成长中心 is the page's large left title, not a small bar title.
        .cyLargePageTitle("growth.title")
        .cyHideTabBar()
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button(action: reload) { Label("growth.refresh", systemImage: "arrow.clockwise") }
                    .disabled(model.isLoading || !reader.isAuthenticated || !reader.isConfigured)
                    .accessibilityIdentifier("growth.refresh")
            }
        }
        .cyCelebrations(local: localCelebrations, shared: sharedCelebrations)
        // N-GROWTH (r10): no full-screen level-up cover; the level change keeps its haptic (HapticsService .levelUp).
        .modifier(GrowthCenterReadLifecycle(key: key, refresh: load, cancel: model.cancelPending))
        .onAppear { badgeVisible = true; badgeExploreConsumed = false; badgePresentationID = UUID(); latestReaderID = ObjectIdentifier(reader) }
        .onDisappear { badgeVisible = false; badgePresentationID = UUID() }
        .onChange(of: scenePhase) { _, _ in badgePresentationID = UUID() }
        .onChange(of: ObjectIdentifier(reader)) { _, value in latestReaderID = value; badgePresentationID = UUID() }
    }
    @ViewBuilder private func scoreHero(_ overview: GrowthCenterOverview) -> some View {
        // pp10 (12-10): MP gc-score-card is one block — gc-profile-row (avatar + name | score + 积分/EXP), then the
        // gc-score-rank row (总积分榜 · 第 N 名 | 查看榜单 ›). No banner art: the MP card has none.
        // MP gc-score-card paints the number and 积分 / EXP. It does not paint 当前积分.
        CYGroupedSectionCard {
            scoreHeroHeadline(overview)
            scoreCardDetails(overview)
        }
    }
    /// Loading placeholder for one titled block (我的足迹 / 我的徽章); VoiceOver hears the one 正在加载 label above.
    private func loadingSection(_ title: LocalizedStringKey) -> some View {
        VStack(alignment: .leading, spacing: CYDS.Space.x2) {
            growthHeader(title)
                .padding(.horizontal, CYDS.Space.pageX)
            CYGroupedSectionCard {
                CYSkeleton(variant: .row, label: "growth.loading")
            }
        }
        .accessibilityHidden(true)
    }
    @ViewBuilder private func scoreHeroHeadline(_ overview: GrowthCenterOverview) -> some View {
        if let board = overview.rank.value {
            CurA11yPair(
                leading: person(fallbackName: board.me.nickname),
                trailing: HStack(alignment: .firstTextBaseline, spacing: CYDS.Space.x1) {
                    GrowthCenterInteger(value: board.me.score)
                        .cyText(.display, monospacedDigit: true)
                        .cyNumericRoll(Double(board.me.score ?? 0))
                        .foregroundStyle(CYDS.Tone.text)
                        .cyWrapText()
                    // G8-C: MP growthcenter index.js:391 unit is 'EXP' / '积分'.
                    Group { if board.metric == .exp { Text("growth.unit.exp") } else { Text("growth.unit.point") } }
                        .cyText(.meta)
                        .foregroundStyle(CYDS.Tone.text2)
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(Text("growth.currentPoints"))
                .accessibilityValue(pointsValue(board.me.score))
                .accessibilityIdentifier("growth.points")
            )
        } else if let issue = overview.rank.issue {
            if issue == .notConfigured {
                if sessionProfile != nil { person(fallbackName: nil) }
            } else {
                // G8-C: MP growthcenter wxml:23-25 / index.js:161 — a failed rank read keeps the score card with
                // the person and the score line at — 积分 (scoreText '—'), not another points row.
                CurA11yPair(
                    leading: person(fallbackName: nil),
                    trailing: HStack(alignment: .firstTextBaseline, spacing: CYDS.Space.x1) {
                        GrowthCenterInteger(value: nil)
                            .cyText(.display, monospacedDigit: true)
                            .foregroundStyle(CYDS.Tone.text)
                        Text("growth.unit.point")
                            .cyText(.meta)
                            .foregroundStyle(CYDS.Tone.text2)
                    }
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(Text("growth.currentPoints"))
                    .accessibilityValue(pointsValue(nil))
                    .accessibilityIdentifier("growth.points")
                )
            }
        }
    }
    @ViewBuilder private func scoreCardDetails(_ overview: GrowthCenterOverview) -> some View {
        if let board = overview.rank.value {
            // G8-C: MP gc-score-rank shows no rank percentage line (growthcenter wxml:28-33).
            leaderboardRow(rank: board.me.rank)
        } else if let issue = overview.rank.issue {
            if issue == .notConfigured {
                // Own-center points are not leaderboard score/rank and do not fall back
                // to the legacy identity-bearing leaderboard while that producer is HOLD.
                GrowthCenterMetricRow("profile.selfGrowth.points") {
                    GrowthCenterInteger(value: overview.center.value?.points)
                        .cyNumericRoll(Double(overview.center.value?.points ?? 0))
                }
                .accessibilityIdentifier("growth.normal.points")
                GrowthNormalLeaderboardHoldView()
            } else {
                // MP wxml:28-33: a failed rank read still paints 总积分榜 and 查看榜单. errorMsg stays off the page.
                leaderboardRow(rank: nil, showsRank: false)
            }
        }
    }
    /// gc-score-person: the session's avatar and name first, the rank read's nickname only as a fallback.
    private func person(fallbackName: String?) -> some View {
        let name = GrowthCenterFormatting.nonempty(sessionProfile?.name) ?? GrowthCenterFormatting.nonempty(fallbackName)
        return HStack(spacing: CYDS.Space.x3) {
            // GROWTH-5: MP growthcenter wxml:20 `profile.avatarUrl || '/images/d_profile.png'`.
            GrowthProfileDisc(name: name, avatar: sessionProfile?.avatar)
            if let name {
                Text(verbatim: name).cyText(.body, weight: .medium).foregroundStyle(CYDS.Tone.text).cyWrapText()
            }
        }
    }
    /// 总积分榜 · 第 N 名 (or 总积分榜 when unranked), with 查看榜单 › opening the full board.
    @ViewBuilder private func leaderboardRow(rank: Int?, showsRank: Bool = true) -> some View {
        HStack(spacing: CYDS.Space.x2) {
            Group {
                // MP wxml: me.rank is truthy. 0 is not a place (unit test: 缺失或 0 不写「第 N 名」).
                if let rank, rank > 0 { Text("u10.growth.boardRank \(rank)").cyNumericRoll(Double(rank)) } else { Text("u10.growth.board") }
            }
            .cyText(.body).foregroundStyle(CYDS.Tone.text)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text("growth.myRank"))
            .accessibilityValue(rankValue(rank))
            .accessibilityIdentifier(showsRank ? "growth.myRank" : "u10.growth.boardRow")
            Spacer(minLength: CYDS.Space.x2)
            if reader.offersLeaderboard {
                NavigationLink { GrowthLeaderboardView(reader: reader) } label: {
                    HStack(spacing: CYDS.Space.x1) {
                        Text("growth.board.link")
                            .cyText(.meta)
                            .foregroundStyle(CYDS.Tone.text2)
                        Image(systemName: "chevron.right")
                            .cyText(.caption)
                            .foregroundStyle(CYDS.Tone.text3)
                            .accessibilityHidden(true)
                    }
                }
                .buttonStyle(.plain)
                .frame(minHeight: 44).accessibilityIdentifier("growth.openLeaderboard")
            }
        }
        .frame(minHeight: 44)
        // pp10 (12-10): MP gc-score-rank is a raised 48 pt row inside the score card (Liquid: a raised capsule).
        .padding(.horizontal, CYDS.Space.x4)
        .padding(.vertical, CYDS.Space.x1)
        .background(CYDS.Tone.raised, in: Capsule())
    }
    private func growthHeader(_ key: LocalizedStringKey) -> some View {
        Text(key).cyText(.sectionTitle).foregroundStyle(CYDS.Tone.text)
    }
    /// MP wxml:10-13: any 401/403 replaces the page with the sign-in or identity sentence.
    static func accessGate(_ overview: GrowthCenterOverview) -> GrowthCenterIssue? {
        let issues = [overview.center.issue, overview.progress.issue, overview.completed.issue, overview.rank.issue]
        if issues.contains(.some(.login)) { return .login }
        if issues.contains(.some(.denied)) { return .denied }
        return nil
    }
    /// GROWTH-8 (MP growthcenter index.js:513 `footprintEmpty`): 我的足迹 is left out only when every
    /// shown count is a real zero. A missing count stays `—` (wxml overviewAvailable). A real 0 is painted
    /// with its unit. A failed source cannot hide the block.
    static func footprintEmpty(_ overview: GrowthCenterOverview) -> Bool {
        guard let center = overview.center.value, let progress = overview.progress.value,
              let topics = overview.completedTopicCount else { return false }
        let shown: [Double?] = [
            GrowthCenterFormatting.nonnegative(center.experience).map { Double($0) },
            Double(center.badges.count),
            Double(topics),
            GrowthCenterFormatting.mileage(progress.totalMileage),
        ]
        let counts = shown.compactMap { $0 }
        guard counts.count == shown.count else { return false }
        return counts.allSatisfy { $0 == 0 }
    }
    @ViewBuilder private func footprint(_ overview: GrowthCenterOverview) -> some View {
        // 我的足迹 in the mini-program order: 探索值, 徽章 (枚), 完成主题 (个), 累计距离 (km); level sits in the header.
        if !Self.footprintEmpty(overview) {
            VStack(alignment: .leading, spacing: CYDS.Space.x2) {
                HStack {
                    growthHeader("growth.overview")
                    Spacer(minLength: CYDS.Space.x2)
                    if let level = GrowthCenterFormatting.nonnegative(overview.center.value?.level) {
                        Text("growth.level.value \(max(1, level))")
                            .cyText(.meta, weight: .semibold)
                            .cyNumericRoll(Double(max(1, level)))
                            .foregroundStyle(CYDS.Tone.text2)
                    }
                }
                .padding(.horizontal, CYDS.Space.pageX)
                CYGroupedSectionCard {
                    // G1-collect: MP growth-overview stat('exp', '探索值', …, 'EXP') — the unit follows a known value only.
                    GrowthCenterMetricRow("growth.experience") {
                        if let exp = GrowthCenterFormatting.nonnegative(overview.center.value?.experience) {
                            HStack(spacing: 2) {
                                GrowthCenterInteger(value: exp).cyNumericRoll(Double(exp))
                                Text("growth.unit.exp")
                            }
                        } else { GrowthCenterInteger(value: overview.center.value?.experience) }
                    }.accessibilityIdentifier("growth.experience")
                    GrowthCenterMetricRow("growth.badgeCount") { growthCount(overview.center.value?.badges.count, unit: "u10.growth.unit.badge") }
                        .accessibilityIdentifier("growth.badgeCount")
                    GrowthCenterMetricRow("growth.completedTopics") { growthCount(overview.completedTopicCount, unit: "u10.growth.unit.topic") }
                        .accessibilityIdentifier("growth.completedTopics")
                    GrowthCenterMetricRow("growth.mileage") {
                        if let mileage = GrowthCenterFormatting.mileage(overview.progress.value?.totalMileage) {
                            HStack(spacing: 2) {
                                Text(LocaleDisplay.roadNumber(kilometers: mileage, locale: locale), format: .number.precision(.fractionLength(0...1)))
                                    .cyNumericRoll(mileage)
                                Text(verbatim: LocaleDisplay.usesMiles(locale) ? "mi" : "km")   // GROWTH-4: one unit, beside the value (label is 累计距离)
                            }
                            // VoiceOver: the unit in words ("12.5 kilometres" / "12.5公里"), not the letters "k m".
                            .accessibilityElement(children: .ignore)
                            .accessibilityLabel(Text(verbatim: spokenMileage(mileage)))
                        } else { Text("growth.unknown").accessibilityLabel(Text("growth.unknownValue")) }
                    }.accessibilityIdentifier("growth.mileage")
                    // MP wxml: an unavailable source paints — and no error sentence.
                }
            }
        }
    }
    private func spokenMileage(_ kilometers: Double) -> String {
        let unit: UnitLength = LocaleDisplay.usesMiles(locale) ? .miles : .kilometers
        let distance = Measurement(value: LocaleDisplay.roadNumber(kilometers: kilometers, locale: locale), unit: unit)
        return distance.formatted(.measurement(width: .wide, usage: .asProvided, numberFormatStyle: .number.precision(.fractionLength(0...1))).locale(locale))
    }
    @ViewBuilder private func growthCount(_ value: Int?, unit: LocalizedStringKey) -> some View {
        if let value = GrowthCenterFormatting.nonnegative(value) {
            HStack(spacing: 2) { Text(value, format: .number).cyNumericRoll(Double(value)); Text(unit) }
        } else { Text("growth.unknown").accessibilityLabel(Text("growth.unknownValue")) }
    }
    @ViewBuilder private func badges(_ overview: GrowthCenterOverview) -> some View {
        VStack(alignment: .leading, spacing: CYDS.Space.x2) {
            HStack {
                growthHeader("growth.badges")
                Spacer(minLength: CYDS.Space.x2)
                if let count = overview.center.value?.badges.count {
                    Text(count, format: .number)
                        .cyText(.meta, weight: .semibold)
                        .cyNumericRoll(Double(count))
                        .foregroundStyle(CYDS.Tone.text2)
                }
            }
            .padding(.horizontal, CYDS.Space.pageX)
            CYGroupedSectionCard { badgeRows(overview) }
        }
    }
    @ViewBuilder private func badgeRows(_ overview: GrowthCenterOverview) -> some View {
        Group {
            // MP wxml:69-70 (L09-050): 成长数据没有加载出来 + 重试.
            if let issue = overview.center.issue { GrowthCenterIssueView(issue: issue, retry: reload, failedTitle: "mp.growth.badgesFailed", retryTitle: "action.retry") }
            else if let center = overview.center.value {
                if center.badges.isEmpty {
                    CYEmptyState(systemImage: "star", "mp.growth.badges.empty", messageIdentifier: "growth.badges.empty")  // MP wxml: 还没有点亮任何徽章
                    if let onExploreHome {
                        let selection = GrowthBadgeExploreSelection(readerID: ObjectIdentifier(reader), key: key,
                            center: center, presentationID: badgePresentationID)
                        Button("growthExplore.openHome") {
                            guard !badgeExploreConsumed, scenePhase == .active,
                                  selection.accepts(readerID: latestReaderID, key: key, center: model.value(key: key)?.center.value,
                                      presentationID: badgePresentationID, visible: badgeVisible,
                                      authenticated: reader.isAuthenticated, configured: reader.isConfigured,
                                      loading: model.isLoading, hasIssue: model.issue(key: key) != nil || model.value(key: key)?.center.issue != nil) else { return }
                            badgeExploreConsumed = true; badgePresentationID = UUID()
                            onExploreHome()
                        }.buttonStyle(.cy(.secondary)).frame(minHeight: CYDS.Size.button)
                            .disabled(badgeExploreConsumed || !badgeVisible || scenePhase != .active)
                            .accessibilityIdentifier("growthExplore.badges.openHome")
                    }
                }
                // pp10 (12-10): Liquid Dark rows are separated by spacing, never a hairline inside the card.
                ForEach(Array(center.badges.enumerated()), id: \.offset) { index, badge in
                    GrowthBadgeMomentRow(badge: badge)
                        .accessibilityIdentifier("growth.badge.\(index)")
                }
            }
        }
    }
    private func pointsValue(_ value: Int?) -> Text {
        if let value = GrowthCenterFormatting.nonnegative(value) { return Text(value, format: .number) }
        return Text("growth.unknownValue")
    }
    private func rankValue(_ rank: Int?) -> Text {
        if let rank, rank > 0 { return Text(rank, format: .number) }
        return Text("growth.unranked")
    }
    private func reload() { reads.start { await readOverview() } }
    private func load() async { await reads.run { await readOverview() } }
    private func readOverview() async {
        guard !Task.isCancelled else { return }
        badgePresentationID = UUID(); badgeExploreConsumed = false; latestReaderID = ObjectIdentifier(reader)
        guard reader.isAuthenticated, reader.isConfigured else { model.invalidate(); return }
        let captured = key, presentation = badgePresentationID
        if unlockTrackerKey != captured { unlockTracker.reset(); unlockTrackerKey = captured }
        newlyLitBadges = []
        await model.load(key: captured, currentKey: { key }) { try await reader.overview() }
        // Only a successful center section in the same scope can light a badge; failures keep the baseline.
        guard !Task.isCancelled, captured == key, presentation == badgePresentationID,
              let center = model.value(key: captured)?.center.value else { return }
        if let level = GrowthCenterFormatting.nonnegative(center.level) {
            if let previousLevel = lastKnownLevel[captured], level > previousLevel {
                UIKitHapticsDriver.ensureInstalled()
                HapticsService.shared.play(.levelUp)
                levelUp = CYLevelUpPayload(from: previousLevel, to: level)
            }
            lastKnownLevel[captured] = level
        }
        let lit = unlockTracker.observe(center.badges)
        newlyLitBadges = lit.compactMap(\.displayName)
        // The cover carries its own haptics; the queue plays one badge at a time and dedupes a re-read.
        for badge in lit {
            guard let name = badge.displayName else { continue }
            celebrations.enqueue(.badge(CYBadgePayload(id: GrowthBadgeUnlockTracker.code(badge) ?? name, name: name, artURL: badge.iconURL)))
        }
    }
}

/// Score-card avatar. MP growthcenter wxml:20 is `profile.avatarUrl || '/images/d_profile.png'`: the session's HTTPS
/// avatar through `CYAvatarView` (as the leaderboard rows do), else the MP default `d_profile` (MP assets). No custom ring.
struct GrowthProfileDisc: View {
    let name: String?
    var avatar: String? = nil
    private var remoteAvatar: URL? {
        guard let raw = GrowthCenterFormatting.nonempty(avatar)?.trimmingCharacters(in: .whitespacesAndNewlines),
              let url = URL(string: raw), url.scheme?.lowercased() == "https",
              let host = url.host, !host.isEmpty, url.user == nil else { return nil }
        return url
    }
    var body: some View {
        Group {
            if let remoteAvatar {
                CYAvatarView(url: remoteAvatar, name: name ?? "", size: .md)
            } else {
                MPAsset.AvatarDefault.dProfile
                    .resizable()
                    .scaledToFill()
                    .frame(width: 40, height: 40)
                    .clipShape(Circle())
            }
        }
        .accessibilityHidden(true)
    }
}

/// gc-badge-row: initial tile, name and the obtained date shown directly (GROWTH-2: MP removed 查看获得时刻 / 查看 / 收起).
struct GrowthBadgeMomentRow: View {
    /// MP growthcenter `unlockDate`: `yyyy-MM-dd HH:mm` (China time, already validated) → `yyyy.MM.dd`.
    static func unlockDate(_ moment: String) -> String {
        String(moment.prefix(10)).replacingOccurrences(of: "-", with: ".")
    }
    @Environment(\.cyPalette) private var palette
    let badge: GrowthCenterBadge
    private var iconURL: String? {
        guard let raw = GrowthCenterFormatting.nonempty(badge.iconURL), let url = URL(string: raw),
              url.scheme?.lowercased() == "https" else { return nil }
        return raw
    }
    private var initialText: some View {
        Text(verbatim: badge.displayName.map { String($0.prefix(1)) } ?? "—")
            .cyText(.sectionTitle).foregroundStyle(palette.textPrimary)
            .fixedSize(horizontal: false, vertical: true)
    }
    var body: some View {
        HStack(spacing: CYSpacing.md) {
            // MP gc-badge-disc: the badge's iconUrl, else its initial.
            // Through the bounded `objectCardMedia` loader (badge-wall art); the initial until bytes arrive.
            Group {
                if let icon = iconURL {
                    BoundedMediaThumbnail(url: icon) { initialText }
                        .frame(width: 40, height: 40)
                } else { initialText }
            }
            .frame(minWidth: 40, minHeight: 40)
            .background(palette.bgRaised, in: RoundedRectangle(cornerRadius: CYRadius.sm, style: .continuous))
            .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                GrowthCenterName(name: badge.displayName, fallback: "growth.badge.unnamed")
                    .cyText(.cardTitle).foregroundStyle(palette.textPrimary)
                // MP unlockDate: no unlock_time → no date line (no stand-in text).
                // G1-collect: MP unlockDate() shows the obtained day alone as YYYY.MM.DD (no 获得于 prefix).
                if let moment = GrowthCenterFormatting.badgeMoment(badge.obtainedAt) {
                    Text(verbatim: Self.unlockDate(moment))
                        .cyText(.meta).foregroundStyle(palette.textSecondary)
                }
            }
            Spacer(minLength: 0)
        }
        .frame(minHeight: 44)
        .accessibilityElement(children: .combine)
    }
}

/// Only an explicitly decoded successful center record can establish no badges.
/// Missing/failed center sections never become an empty array or a navigation receipt.
struct GrowthBadgeExploreSelection {
    let readerID: ObjectIdentifier
    let key: GrowthCenterLoadKey
    let center: GrowthCenterRecord
    let presentationID: UUID
    func accepts(readerID: ObjectIdentifier?, key: GrowthCenterLoadKey, center: GrowthCenterRecord?,
                 presentationID: UUID, visible: Bool, authenticated: Bool, configured: Bool,
                 loading: Bool, hasIssue: Bool) -> Bool {
        visible && authenticated && configured && !loading && !hasIssue &&
            self.readerID == readerID && self.key == key && self.presentationID == presentationID &&
            self.center.badges.isEmpty && self.center == center
    }
}

/// Mirrors the source's 新徽章已点亮：A、B status line for badges new since the previous read.
struct GrowthNewlyLitBadges: View {
    let names: [String]
    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("growth.badges.newlyLit").cyText(.label, weight: .semibold)
            Text(verbatim: names.formatted(.list(type: .and))).fixedSize(horizontal: false, vertical: true)
        }.accessibilityElement(children: .combine)
    }
}
