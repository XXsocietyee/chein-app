import SwiftUI

/// BWALL-3 grouping for the wall the server already returned. Lit identities stay in server order,
/// then city medals, then achievements. Locked identities stay in server order. Medals are lit.
/// A missing medal collection is not invented. Identifiers stay on the old family prefixes.
private enum ObjectBadgeWallColumns {
    struct Slot {
        let badge: ProfileBadgeSelection
        let identifier: String
    }
    static func split(_ wall: ProfileBadgeWall) -> (lit: [Slot], locked: [Slot]) {
        var lit: [Slot] = []
        var locked: [Slot] = []
        for (index, badge) in ObjectBadgeWallOrdering.litFirst(wall.identities).enumerated() {
            let slot = Slot(badge: .identity(badge), identifier: "profile.badge.identity.\(index)")
            if badge.unlocked { lit.append(slot) } else { locked.append(slot) }
        }
        if let medals = wall.medals {
            let city = medals.filter { !$0.isAchievement }
            let achievements = medals.filter(\.isAchievement)
            for (index, badge) in city.enumerated() {
                lit.append(Slot(badge: .medal(badge), identifier: "profile.badge.medal.\(index)"))
            }
            for (index, badge) in achievements.enumerated() {
                lit.append(Slot(badge: .medal(badge), identifier: "profile.badge.achievement.\(index)"))
            }
        }
        return (lit, locked)
    }
}

private enum BadgeWallDisplayMode: String, CaseIterable, Identifiable {
    case wall
    case list
    var id: String { rawValue }
}

/// Additive replacement for the old wall's unrestricted AsyncImage and static detail.
/// Same ProfileService two-endpoint/partial-result reads; no new endpoint or model assets.
@MainActor struct ObjectBadgeWallView: View {
    let reader: any ProfileReading
    var media: (any ObjectCardImageLoading)? = nil
    /// Play-side badge code to read back on the loaded wall (source query `badgeCode`).
    var focusBadgeCode: String? = nil
    @Environment(\.objectCardMedia) private var envMedia
    @Environment(\.growthExploreHomeAction) private var onExploreHome
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.cyPalette) private var palette
    @QuestifyReduceMotion private var reduceMotion
    @Namespace private var hero
    @CYAlbumSeen private var seen
    @Environment(\.rootTabSwitch) private var rootTabSwitch
    @Environment(\.rootSignIn) private var rootSignIn
    @Environment(\.locale) private var locale
    /// Opened grid cell (slot identifier). Kept for compatibility with deep-link routes.
    @State private var openSlot: String?
    @State private var selectedBadgeModal: CYBadgeStampItem?
    @State private var badgeTapTick = 0
    /// MP subpackageP3/pages/badge-wall/index/index.wxml:68-71: 墙 / 列表 display toggle.
    @State private var displayMode: BadgeWallDisplayMode = .wall
    /// Bumped by the partial-result 重试; `ProfileReadScreen` reads again and keeps the identity cards on screen.
    @State private var partialReloadToken = 0
    /// BWALL-3: two columns at the default text size, one column when Dynamic Type is an accessibility size.
    private var badgeWallColumns: [GridItem] {
        let count = dynamicTypeSize.isAccessibilitySize ? 1 : 2
        return Array(repeating: GridItem(.flexible(), spacing: CYSpacing.md, alignment: .top), count: count)
    }
    var body: some View {
        // BWALL-5: the signed-out state offers 登录 like the MP access gate (mp-states r3: the sign-in sheet over this page).
        ProfileReadScreen(reader: reader, accessibilityPrefix: "profile.badges", issueCopy: .badgeWall, onSignIn: rootSignIn.signedOutAction(fallback: rootTabSwitch),
                          load: { try await reader.profileBadges() }) { wall in
            let groups = ObjectBadgeWallColumns.split(wall)
            ScrollView {
                VStack(alignment: .leading, spacing: CYDS.Space.section) {
                    ObjectBadgeWallParityHeader(wall: wall, focusBadgeCode: focusBadgeCode)
                        .padding(.horizontal, CYDS.Space.pageX)
                    if !wall.isEmpty && !wall.isPartial {
                        Picker(selection: $displayMode) {
                            Label(ChannelCopy.text("徽章墙", "Wall", locale: locale), systemImage: "square.grid.2x2")
                                .tag(BadgeWallDisplayMode.wall)
                            Label(ChannelCopy.text("列表", "List", locale: locale), systemImage: "list.bullet")
                                .tag(BadgeWallDisplayMode.list)
                        } label: {
                            Text(verbatim: ChannelCopy.text("展示方式", "Display mode", locale: locale))
                        }
                        .cyAdaptiveSegmented()
                        .padding(.horizontal, CYDS.Space.pageX)
                        .accessibilityIdentifier("profile.badges.displayMode")
                    }
                    if wall.isPartial {
                        // MP badge-wall cy-error partialFail: 部分勋章数据未到达，当前结果不完整 · 重试 (retryWall). Identity cards stay below.
                        CYGroupedSectionCard {
                            ContentUnavailableView {
                                Label { Text("profile.badges.partial") } icon: { Image(systemName: "exclamationmark.triangle") }
                            } description: {
                                // G8-C: MP badge-wall wxml:62-65 draws the title and 重试 only (no 已显示身份卡… hint).
                                if let message = wall.medalFailureMessage, !message.isEmpty {
                                    Text(verbatim: message)
                                }
                            } actions: { CYStateActions {
                                Button("action.retry") { partialReloadToken += 1 }
                                    .buttonStyle(.cy(.secondary, fullWidth: false))
                                    .accessibilityIdentifier("profile.badges.partial.retry")
                            } }
                            .accessibilityIdentifier("profile.badges.partial")
                        }
                    }
                    if wall.isEmpty {
                        // Mini-program badge-wall empty: 还没有点亮勋章 with 去探索 when a home route is supplied.
                        // BWALL flows (MP goExplore → switchTab index): without an injected action the root tab switch (首页) is the fallback.
                        let explore = rootTabSwitch.growthExploreFallback(onExploreHome)
                        CYGroupedSectionCard {
                            CYEmptyState(systemImage: "medal", "badgeWall.empty",
                                         actionTitle: explore == nil ? nil : "badgeWall.explore",
                                         actionIdentifier: "badgeWall.empty.explore", action: explore)
                                .accessibilityIdentifier("profile.badges.emptyState")
                        }
                    }
                    // BWALL-3: the wall is 已点亮 then 未解锁. Supports Wall (grid) and List modes (MP badge-wall wxml:30-45, 68-71).
                    // G8-C: MP badge-wall wxml:13, 48-50 — a partial result shows the album head and the error only, no list.
                    if !wall.isPartial, !groups.lit.isEmpty {
                        CYGroupedSectionCard("profile.badges.unlocked") {
                            if displayMode == .wall {
                                badgeGrid(groups.lit, wall: wall)
                            } else {
                                badgeList(groups.lit, wall: wall)
                            }
                        }
                        .transition(.cyBlurSwap(distance: 0, reduceMotion: reduceMotion))
                    }
                    if !wall.isPartial, !groups.locked.isEmpty {
                        CYGroupedSectionCard("profile.badges.notUnlocked") {
                            if displayMode == .wall {
                                badgeGrid(groups.locked, wall: wall)
                            } else {
                                badgeList(groups.locked, wall: wall)
                            }
                        }
                        .transition(.cyBlurSwap(distance: 0, reduceMotion: reduceMotion))
                    }
                }
                .padding(.top, CYDS.Space.x3)
                .padding(.bottom, CYDS.Space.x8)
            }
            .background(CYDS.Tone.bg.ignoresSafeArea())
            .cyMotion(.smooth, value: wall.isPartial)
            .cyMotion(.snappy, value: displayMode)
            .cyHaptic(.selection, trigger: displayMode)
            .navigationDestination(item: $openSlot) { id in
                if let slot = (groups.lit + groups.locked).first(where: { $0.identifier == id }) {
                    destination(slot.badge, albumID: slot.identifier, wall: wall)
                }
            }
            .sheet(item: $selectedBadgeModal) { item in
                CYBadgeStampModal(
                    item: item,
                    detailTitle: ChannelCopy.text("查看完整详情", "View full details", locale: locale),
                    onOpenDetail: {
                        let slotID = item.id
                        selectedBadgeModal = nil
                        Task { @MainActor in
                            try? await Task.sleep(for: .milliseconds(300))
                            openSlot = slotID
                        }
                    }
                )
                .accessibilityIdentifier("objects.badge.detail")
            }
            .sensoryFeedback(.impact(weight: .light), trigger: badgeTapTick)
        }.cyPlainPlayer().modifier(ObjectBadgeWallTitleModifier(key: "profile.badges.title"))
            .cyHideTabBar()
            // MP badge-wall has no refresh control; the native wall refreshes by pull only (FIN-16-8), no toolbar ↻.
            .environment(\.profileReadShowsRefreshButton, false)
            .environment(\.profileReadReloadToken, partialReloadToken)
            // The typed internal badge-path entry is not a player feature and is not offered here.
    }
    @ViewBuilder private func badgeGrid(_ slots: [ObjectBadgeWallColumns.Slot], wall: ProfileBadgeWall) -> some View {
        LazyVGrid(columns: badgeWallColumns, alignment: .leading, spacing: CYCollectionGrid.spacing) {
            ForEach(Array(slots.enumerated()), id: \.offset) { offset, slot in
                link(slot.badge, identifier: slot.identifier, albumID: slot.identifier, wall: wall, accentIndex: offset)
                    .buttonStyle(.plain)
            }
        }.padding(.vertical, 4)
    }
    @ViewBuilder private func badgeList(_ slots: [ObjectBadgeWallColumns.Slot], wall: ProfileBadgeWall) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(Array(slots.enumerated()), id: \.offset) { offset, slot in
                listRow(slot.badge, identifier: slot.identifier, albumID: slot.identifier, wall: wall, accentIndex: offset)
                if offset < slots.count - 1 {
                    Divider().overlay(CYDS.Tone.hairline)
                }
            }
        }
    }
    private func listRow(_ badge: ProfileBadgeSelection, identifier: String, albumID: String, wall: ProfileBadgeWall, accentIndex: Int) -> some View {
        let isNew = ObjectBadgeAlbumItem.isNew(badge) && !seen.contains(ObjectBadgeAlbumItem.seenKey(badge))
        return Button {
            $seen.mark(ObjectBadgeAlbumItem.seenKey(badge))
            badgeTapTick += 1
            selectedBadgeModal = makeBadgeModalItem(badge, identifier: identifier, wall: wall, accentIndex: accentIndex)
        } label: {
            HStack(alignment: .center, spacing: CYDS.Space.x3) {
                ObjectBadgeTileArtwork(url: badge.image, locked: badge.isLocked, accentIndex: accentIndex)
                    .frame(width: 48, height: 48)
                    .cyHeroSource(albumID, in: hero)
                VStack(alignment: .leading, spacing: CYDS.Space.x1) {
                    Group {
                        if badge.name.isEmpty { Text(badge.familyKey) } else { Text(verbatim: badge.name) }
                    }
                    .cyText(.cardTitle)
                    .foregroundStyle(CYDS.Tone.text)
                    .lineLimit(1)
                    Text(verbatim: ObjectBadgeWallBadgeLabel.meta(badge, locale: locale))
                        .cyText(.meta)
                        .foregroundStyle(CYDS.Tone.text2)
                        .lineLimit(1)
                }
                Spacer(minLength: CYDS.Space.x2)
                Text(verbatim: badge.isLocked ? ChannelCopy.text("查看条件", "Hint", locale: locale) : ChannelCopy.text("查看", "View", locale: locale))
                    .cyText(.caption, weight: .semibold)
                    .foregroundStyle(CYDS.Tone.text2)
                Image(systemName: "chevron.right")
                    .cyText(.caption, weight: .semibold)
                    .foregroundStyle(CYDS.Tone.text3)
                    .accessibilityHidden(true)
            }
            .padding(.vertical, CYDS.Space.x2)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityValue(Text(verbatim: isNew ? ChannelCopy.text("新获得", "New", locale: locale) : ""))
        .accessibilityIdentifier(identifier)
    }
    private func link(_ badge: ProfileBadgeSelection, identifier: String, albumID: String, wall: ProfileBadgeWall, accentIndex: Int = 0) -> some View {
        let isNew = ObjectBadgeAlbumItem.isNew(badge) && !seen.contains(ObjectBadgeAlbumItem.seenKey(badge))
        return Button {
            $seen.mark(ObjectBadgeAlbumItem.seenKey(badge))
            badgeTapTick += 1
            selectedBadgeModal = makeBadgeModalItem(badge, identifier: identifier, wall: wall, accentIndex: accentIndex)
        } label: {
            ObjectBadgeWallBadgeLabel(badge: badge, isNew: isNew, accentIndex: accentIndex)
                .cyHeroSource(albumID, in: hero)
        }.accessibilityIdentifier(identifier)
    }

    private func makeBadgeModalItem(_ badge: ProfileBadgeSelection, identifier: String, wall: ProfileBadgeWall, accentIndex: Int) -> CYBadgeStampItem {
        let summary = ObjectBadgeWallSummary(wall: wall)
        let title = badge.name.isEmpty ? ChannelCopy.text("徽章", "Badge", locale: locale) : badge.name
        let subtitle: String
        let story: String
        let unlockedDate: String?
        let symbolName: String
        switch badge {
        case .identity(let value):
            let names: [(String, String)] = [("探索", "Explore"), ("创造", "Create"), ("组织", "Organize"), ("连接", "Connect"), ("共创", "Co-create")]
            let track = ObjectBadgePresentation.track(category: value.category)
            let pair = names[names.indices.contains(track) ? track : 0]
            subtitle = ChannelCopy.text(pair.0, pair.1, locale: locale)
            let desc = value.statement.trimmingCharacters(in: .whitespacesAndNewlines)
            let hint = value.unlockHint.trimmingCharacters(in: .whitespacesAndNewlines)
            story = value.unlocked ? (desc.isEmpty ? hint : desc) : (hint.isEmpty ? desc : hint)
            unlockedDate = value.unlocked ? ObjectBadgePresentation.date(value.unlockTime) : nil
            symbolName = "rosette"
        case .medal(let value):
            subtitle = value.isAchievement
                ? ChannelCopy.text("成就徽章", "Achievement", locale: locale)
                : ChannelCopy.text("城市纪念章", "City medal", locale: locale)
            let cond = value.displayCondition.trimmingCharacters(in: .whitespacesAndNewlines)
            story = cond.isEmpty ? ChannelCopy.text("城市节点点亮奖励", "Reward for lighting a city node", locale: locale) : cond
            unlockedDate = ObjectBadgePresentation.date(value.getTime)
            symbolName = value.isAchievement ? "crown.fill" : "medal.fill"
        }
        let progress: Double? = badge.isLocked && summary.total > 0
            ? Double(summary.unlocked) / Double(summary.total)
            : nil
        return CYBadgeStampItem(
            id: identifier,
            title: title,
            subtitle: subtitle,
            story: story,
            isUnlocked: !badge.isLocked,
            unlockedDate: unlockedDate,
            symbolName: symbolName,
            imageURL: QuestifyCardArtwork.safeURL(badge.image),
            accentIndex: accentIndex,
            progress: progress,
            progressLabel: badge.isLocked ? ChannelCopy.text("徽章墙进度", "Badge wall progress", locale: locale) : nil
        )
    }
    private func destination(_ badge: ProfileBadgeSelection, albumID: String, wall: ProfileBadgeWall) -> some View {
        let capturedIdentity = reader.identity
        let media = self.media ?? envMedia
        return ObjectBadgeDetailView(badge: badge, reader: reader, expectedIdentity: capturedIdentity, media: media,
                                     collection: wall.isPartial ? nil : ObjectBadgeWallSummary(wall: wall))
            .modifier(ObjectBadgeThreeDEntry(badge: badge, reader: reader, expectedIdentity: capturedIdentity, media: media))
            .cyHeroDestination(albumID, in: hero)
    }
}

/// Album identity for a badge: the badge code or medal template, so the "seen" memory and the showcase survive reloads.
/// Rows without any code share a family fallback and are simply never remembered as seen.
struct ObjectBadgeAlbumItem: Identifiable {
    let id: String
    let badge: ProfileBadgeSelection
    static func seenKey(_ badge: ProfileBadgeSelection) -> String {
        switch badge {
        case .identity(let value): return value.badgeCode.isEmpty ? "" : "identity.\(value.badgeCode)"
        case .medal(let value):
            if let template = value.templateID { return "medal.\(template)" }
            return value.badgeCode.isEmpty ? "" : "medal.\(value.badgeCode)"
        }
    }
    static func obtainedRaw(_ badge: ProfileBadgeSelection) -> String? {
        switch badge {
        case .identity(let value): return value.unlocked ? value.unlockTime : nil
        case .medal(let value): return value.getTime
        }
    }
    /// Unlocked within the last seven days. Locked badges are never new.
    static func isNew(_ badge: ProfileBadgeSelection) -> Bool {
        !badge.isLocked && CYAlbumRecency.isNew(obtainedRaw(badge))
    }
}

/// BWALL-3b (MP subpackageP3/badge-wall/index/index.wxml:46-63): one wall tile, the badge art over its name and meta.
/// Locked tiles are grayscale. No foil, sheen, pulse or card chrome.
struct ObjectBadgeWallBadgeLabel: View {
    let badge: ProfileBadgeSelection
    /// Unlocked within seven days and not opened yet; read out by VoiceOver.
    var isNew = false
    /// Distinct per-badge accent hue index so no two neighboring discs look identical.
    var accentIndex = 0
    @Environment(\.locale) private var locale
    var body: some View {
        VStack(spacing: CYSpacing.sm) {
            // BWALL-2: server `badge.image` through the bounded loader; tactile metallic disc fallback.
            ObjectBadgeTileArtwork(url: badge.image, locked: badge.isLocked, accentIndex: accentIndex)
                .frame(width: 76, height: 76)
            description.fixedSize(horizontal: false, vertical: true).multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity, minHeight: 72)
        .accessibilityElement(children: .combine)
        .accessibilityValue(Text(verbatim: isNew ? ChannelCopy.text("新获得", "New", locale: locale) : ""))
    }
    private var description: some View {
        // design-r2-play: title and status line share the tile's centre axis.
        VStack(alignment: .center, spacing: CYSpacing.xxs) {
            // Titles wrap on word boundaries only (one column at accessibility sizes keeps the width generous).
            Group { if badge.name.isEmpty { Text(badge.familyKey) } else { Text(verbatim: badge.name) } }
                .allowsTightening(true)
            // BWALL-5 (MP badge-wall wxml:38): locked → condition ?? 尚未点亮; lit → obtained date ?? 已点亮.
            Text(verbatim: Self.meta(badge, locale: locale)).cyText(.meta).foregroundStyle(.secondary)
                // The meta may be a condition or a date; VoiceOver still hears the lit state.
                .accessibilityValue(Text(badge.isLocked ? "profile.badges.locked" : "profile.badges.unlocked"))
        }
    }

    static func meta(_ badge: ProfileBadgeSelection, locale: Locale) -> String {
        func nonempty(_ value: String?) -> String? {
            guard let value = value?.trimmingCharacters(in: .whitespacesAndNewlines), !value.isEmpty else { return nil }
            return value
        }
        /// MP `displayDate`: `YYYY-MM-DD` from a date or date-time string; anything else is not shown.
        func day(_ value: String?) -> String? {
            guard let value = nonempty(value), value.count >= 10 else { return nil }
            let head = String(value.prefix(10))
            guard head.range(of: #"^\d{4}-\d{2}-\d{2}$"#, options: .regularExpression) != nil else { return nil }
            // mp-mine r3 (16:53 check): zh reads 2026年10月1日; other locales read an abbreviated civil date ("Oct 1, 2026").
            if locale.language.languageCode?.identifier == "zh" {
                let parts = head.split(separator: "-").compactMap { Int($0) }
                var calendar = Calendar(identifier: .gregorian)
                calendar.timeZone = TimeZone(secondsFromGMT: 0) ?? .current
                if parts.count == 3, let date = calendar.date(from: DateComponents(year: parts[0], month: parts[1], day: parts[2], hour: 12)) {
                    return date.formatted(Date.FormatStyle(date: .long, time: .omitted, locale: locale, calendar: calendar, timeZone: calendar.timeZone))
                }
            }
            return LocaleDisplay.civil(head, locale: locale)
        }
        let condition: String?
        let obtained: String?
        switch badge {
        case .identity(let value): condition = nonempty(value.unlockHint); obtained = day(value.unlockTime)
        case .medal(let value): condition = nonempty(value.displayCondition); obtained = day(value.getTime)
        }
        // G8-C: MP badge-wall wxml:41 — a locked tile without a condition reads 尚未点亮.
        if badge.isLocked { return condition ?? G8JC.string("g8c.badgeWall.notLit", locale: locale) }
        return obtained ?? appLocalized("profile.badges.unlocked", locale: locale)
    }
}

@MainActor struct ObjectBadgeDetailView: View {
    @Environment(\.cyPalette) private var palette
    @Environment(\.locale) private var locale
    let badge: ProfileBadgeSelection
    let reader: any ProfileReading
    let expectedIdentity: ProfileReadIdentity?
    var media: (any ObjectCardImageLoading)? = nil
    /// Lit / total across the loaded wall; nil when the caller has no wall (the collection card is then hidden, never zero).
    var collection: ObjectBadgeWallSummary? = nil
    @State private var mediaScope = UUID()
    @State private var expiredScope = UUID()
    @State private var celebrate = false
    private var valid: Bool { expectedIdentity != nil && reader.identity == expectedIdentity }
    private var displayName: String { badge.name.isEmpty ? ChannelCopy.text("徽章", "Badge", locale: locale) : badge.name }
    private var obtained: String? {
        switch badge {
        case .identity(let value): return value.unlocked ? ObjectBadgePresentation.date(value.unlockTime) : nil
        case .medal(let value): return ObjectBadgePresentation.date(value.getTime)
        }
    }
    /// MP badge-wall `itemToBadge` / `medalToBadge` tierZh: identity → its category track (探索 / 创造 / 组织 / 连接 / 共创),
    /// city medal → 城市纪念章, achievement → 成就徽章.
    private var categoryLabel: String {
        switch badge {
        case .identity(let value):
            let names: [(String, String)] = [("探索", "Explore"), ("创造", "Create"), ("组织", "Organize"), ("连接", "Connect"), ("共创", "Co-create")]
            let track = ObjectBadgePresentation.track(category: value.category)
            let name = names[names.indices.contains(track) ? track : 0]
            return ChannelCopy.text(name.0, name.1, locale: locale)
        case .medal(let value):
            return value.isAchievement ? ChannelCopy.text("成就徽章", "Achievement", locale: locale)
                : ChannelCopy.text("城市纪念章", "City medal", locale: locale)
        }
    }
    /// MP `desc`: the identity statement; 城市节点点亮奖励 for a city medal; nothing for an achievement.
    private var sheetDescription: String {
        switch badge {
        case .identity(let value): return value.statement.trimmingCharacters(in: .whitespacesAndNewlines)
        case .medal(let value): return value.isAchievement ? "" : ChannelCopy.text("城市节点点亮奖励", "Reward for lighting a city node", locale: locale)
        }
    }
    /// MP `cond`: the identity unlock hint or the medal condition from the server; achievements have none.
    private var sheetCondition: String {
        switch badge {
        case .identity(let value): return value.unlockHint.trimmingCharacters(in: .whitespacesAndNewlines)
        case .medal(let value): return value.displayCondition.trimmingCharacters(in: .whitespacesAndNewlines)
        }
    }
    /// 如何点亮 for a locked badge, 获得条件 for a lit one (each pair kept literal-adjacent for the l10n check).
    private var conditionLabel: String {
        badge.isLocked ? ChannelCopy.text("如何点亮", "How to unlock", locale: locale)
            : ChannelCopy.text("获得条件", "How it was earned", locale: locale)
    }
    private var requirement: String {
        switch badge {
        case .identity(let value): return value.unlockHint.isEmpty ? value.statement : value.unlockHint
        case .medal(let value): return value.displayCondition
        }
    }
    private var collectorSerialNumber: String {
        switch badge {
        case .identity(let value):
            let code = value.badgeCode.trimmingCharacters(in: .whitespacesAndNewlines)
            if !code.isEmpty { return "#\(code)" }
        case .medal(let value):
            if let templateID = value.templateID {
                return String(format: "NO. %04d", templateID)
            }
            let code = value.badgeCode.trimmingCharacters(in: .whitespacesAndNewlines)
            if !code.isEmpty { return "#\(code)" }
        }
        let fallbackNumber = Int(CYCoverArt.stableHash(badge.seed) % 9999) + 1
        return String(format: "NO. %04d", fallbackNumber)
    }
    private var turntableAccent: Color {
        switch badge {
        case .identity(let value):
            return CYCollectiblePalette.accent(at: ObjectBadgePresentation.track(category: value.category))
        case .medal(let value):
            return value.isAchievement ? CYCollectiblePalette.gold : CYCollectiblePalette.sky
        }
    }
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: CYDS.Space.section) {
                if !valid {
                    CYGroupedSectionCard { ObjectSessionChangedState() }
                } else {
                    CYTurntableCollectibleCard(
                        title: displayName,
                        serialNumber: collectorSerialNumber,
                        categoryLabel: categoryLabel,
                        isLocked: badge.isLocked,
                        accentColor: turntableAccent,
                        autoRotate: !badge.isLocked
                    ) {
                        artwork
                    }
                    .padding(.horizontal, CYDS.Space.pageX)
                    CYGroupedSectionCard {
                        VStack(spacing: CYDS.Space.x2) {
                            Text(verbatim: displayName)
                                .cyText(.pageTitle)
                                .foregroundStyle(CYDS.Tone.text)
                                .frame(maxWidth: .infinity)
                                .multilineTextAlignment(.center)
                                .accessibilityAddTraits(.isHeader)
                            // G1-collect: MP bw-sh-rar — the category pill under the name, then the statement (bw-sh-desc).
                            Text(verbatim: categoryLabel)
                                .cyText(.meta, weight: .semibold)
                                .foregroundStyle(CYDS.Tone.text2)
                                .frame(maxWidth: .infinity)
                                .accessibilityIdentifier("objects.badge.category")
                            if !sheetDescription.isEmpty {
                                Text(verbatim: sheetDescription)
                                    .cyText(.body)
                                    .foregroundStyle(CYDS.Tone.text2)
                                    .frame(maxWidth: .infinity)
                                    .multilineTextAlignment(.center)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                        }
                        .padding(.vertical, CYDS.Space.x2)
                    }
                    // MP bw-sh-meta: 获得时间 (未点亮 when locked, — when the day is missing), then 如何点亮 / 获得条件 only
                    // when the badge has a condition. No collection card or share action (the MP sheet has neither).
                    CYGroupedSectionCard {
                        LabeledContent(ChannelCopy.text("获得时间", "Earned on", locale: locale)) {
                            Text(verbatim: badge.isLocked ? ChannelCopy.text("未点亮", "Not lit", locale: locale) : (obtained ?? "—"))
                                .foregroundStyle(CYDS.Tone.text)
                        }
                        .cyText(.body)
                        if !sheetCondition.isEmpty {
                            Divider().overlay(CYDS.Tone.hairline)
                            LabeledContent(conditionLabel) {
                                Text(verbatim: sheetCondition)
                                    .foregroundStyle(CYDS.Tone.text)
                                    .multilineTextAlignment(.trailing)
                            }
                            .cyText(.body)
                        }
                    }
                }
            }
            .padding(.top, CYDS.Space.x4)
            .padding(.bottom, CYDS.Space.x8)
        }
        .background(CYDS.Tone.bg.ignoresSafeArea())
        .cyPlainPlayer()
        // MP bw-sh-name: the sheet is titled with the badge's own name.
        .cyPageTitle(verbatim: displayName).privacySensitive().cyHideTabBar()
        .sensoryFeedback(.success, trigger: celebrate)
        .onAppear { if valid, !badge.isLocked { celebrate = true } }
        .accessibilityIdentifier("objects.badge.detail")
    }

    @ViewBuilder private var artwork: some View {
        if media == nil || badge.image.isEmpty {
            // MP badge-3d `DEFAULT_BADGE_ASSET` (`badge-demo.png`) when the badge has no art.
            MPAsset.BadgeMedal.badgeDemo.resizable().scaledToFit()
        } else {
            ObjectCardArtwork(url: badge.image, label: badge.name, media: media,
                expectedScope: mediaScope, currentScope: { valid ? mediaScope : expiredScope })
        }
    }
}

/// Museum-grade OLED-dark 3D turntable collectible inspection card with horizontal drag-to-rotate
/// perspective, reflective dark pedestal ellipse, synced specular rim light sweep, optional gentle
/// idle turntable rotation (paused under Reduce Motion), and foil collector metadata footer.
@MainActor struct CYTurntableCollectibleCard<Artwork: View>: View {
    let title: String
    let serialNumber: String
    let categoryLabel: String
    var isLocked: Bool = false
    var accentColor: Color = CYCollectiblePalette.gold
    var autoRotate: Bool = true
    @ViewBuilder let artwork: () -> Artwork

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.locale) private var locale
    @State private var baseAngle: Double = 0
    @State private var dragAngle: Double = 0
    @State private var tiltX: Double = 0
    @State private var isDragging = false
    @State private var idleAnchorDate: Date = .now
    @State private var pausedIdleAngle: Double = 0
    @State private var lastTurnBucket = 0
    @State private var fullTurnTick = 0

    private var shouldAutoSpin: Bool {
        autoRotate && !reduceMotion && !isDragging && !isLocked
    }

    private func idleAngle(at date: Date) -> Double {
        guard shouldAutoSpin else { return pausedIdleAngle }
        let elapsed = max(0, date.timeIntervalSince(idleAnchorDate))
        return pausedIdleAngle + elapsed * (360.0 / CYMotion.Duration.turntable)
    }

    private func normalizedDegrees(_ angle: Double) -> Int {
        let mod = angle.truncatingRemainder(dividingBy: 360)
        let positive = mod < 0 ? mod + 360 : mod
        return Int(positive.rounded()) % 360
    }

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30.0, paused: !shouldAutoSpin)) { context in
            let currentAngle = baseAngle + dragAngle + idleAngle(at: context.date)
            cardSurface(angle: currentAngle)
        }
        .onAppear {
            idleAnchorDate = .now
        }
        .onChange(of: reduceMotion) { _, reduced in
            if reduced {
                pausedIdleAngle = idleAngle(at: .now)
            } else {
                idleAnchorDate = .now
            }
        }
        .sensoryFeedback(.impact(weight: .medium), trigger: fullTurnTick)
    }

    private func cardSurface(angle: Double) -> some View {
        let degrees = normalizedDegrees(angle)
        return VStack(spacing: 0) {
            turntableStage(angle: angle)
            Divider().overlay(isLocked ? CYDS.Tone.hairline : accentColor.opacity(0.40))
            metadataFooter(degrees: degrees)
        }
        .background(CYDS.Tone.bg)
        .clipShape(RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous)
                .strokeBorder(
                    isLocked ? CYDS.Tone.hairline : accentColor.opacity(0.32),
                    lineWidth: CYDS.Size.hairline
                )
        }
    }

    private func turntableStage(angle: Double) -> some View {
        let radians = angle * .pi / 180.0
        let lightShift = sin(radians)
        return ZStack {
            RadialGradient(
                colors: [
                    CYCollectiblePalette.obsidianSurface,
                    CYDS.Tone.bg
                ],
                center: .center,
                startRadius: 16,
                endRadius: 190
            )
            if !isLocked {
                CYAmbientGlow(color: accentColor, radius: 112, opacity: 0.26)
                    .offset(x: CGFloat(lightShift * 18), y: -14)
                LinearGradient(
                    colors: [
                        .clear,
                        CYCollectiblePalette.champagneLight.opacity(0.14),
                        .clear
                    ],
                    startPoint: UnitPoint(x: 0.20 + lightShift * 0.28, y: 0),
                    endPoint: UnitPoint(x: 0.80 + lightShift * 0.28, y: 1)
                )
                .allowsHitTesting(false)
            }
            VStack(spacing: 0) {
                rotatingArtwork(angle: angle, lightShift: lightShift)
                    .zIndex(1)
                turntablePedestal(angle: angle, lightShift: lightShift)
                    .padding(.top, -CYDS.Space.x2)
            }
            .padding(.top, CYDS.Space.x6)
            .padding(.bottom, CYDS.Space.x4)
        }
        .frame(maxWidth: .infinity)
        .frame(minHeight: 248)
        .contentShape(Rectangle())
        .gesture(rotationDragGesture)
        .onTapGesture(count: 2) {
            CYMotion.animate(.smooth, reduceMotion: reduceMotion) {
                baseAngle = 0
                dragAngle = 0
                pausedIdleAngle = 0
                tiltX = 0
                idleAnchorDate = .now
                lastTurnBucket = 0
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: title))
        .accessibilityValue(Text(verbatim: "\(normalizedDegrees(angle))°"))
        .accessibilityHint(Text(verbatim: ChannelCopy.text("左右拖动可 360° 旋转观赏", "Drag horizontally to rotate 360 degrees", locale: locale)))
    }

    private func rotatingArtwork(angle: Double, lightShift: Double) -> some View {
        let shape = RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous)
        return artwork()
            .frame(width: 136, height: 136)
            .clipShape(shape)
            .cyLockedArt(isLocked)
            .overlay {
                if !isLocked {
                    LinearGradient(
                        stops: [
                            .init(color: .clear, location: 0),
                            .init(color: CYCollectiblePalette.champagneLight.opacity(0.28), location: 0.5),
                            .init(color: .clear, location: 1)
                        ],
                        startPoint: UnitPoint(x: 0.12 + lightShift * 0.35, y: 0),
                        endPoint: UnitPoint(x: 0.88 + lightShift * 0.35, y: 1)
                    )
                    .clipShape(shape)
                    .blendMode(.screen)
                    .allowsHitTesting(false)
                }
            }
            .overlay {
                shape.strokeBorder(
                    isLocked ? CYDS.Tone.hairline : accentColor.opacity(0.45),
                    lineWidth: 1
                )
            }
            .rotation3DEffect(.degrees(angle), axis: (x: 0, y: 1, z: 0), perspective: 0.48)
            .rotation3DEffect(.degrees(tiltX), axis: (x: 1, y: 0, z: 0), perspective: 0.60)
    }

    private func turntablePedestal(angle: Double, lightShift: Double) -> some View {
        let rimColors: [Color] = isLocked
            ? [CYDS.Tone.hairline, CYDS.Tone.text3.opacity(0.5), CYDS.Tone.hairline]
            : [
                accentColor.opacity(0.22),
                CYCollectiblePalette.champagneLight.opacity(0.85),
                accentColor.opacity(0.32),
                CYDS.Tone.hairline,
                accentColor.opacity(0.22)
            ]
        return ZStack {
            Ellipse()
                .fill(
                    RadialGradient(
                        colors: [
                            (isLocked ? CYDS.Tone.text3 : accentColor).opacity(0.26),
                            .clear
                        ],
                        center: .center,
                        startRadius: 4,
                        endRadius: 96
                    )
                )
                .frame(width: 204, height: 42)
                .offset(x: CGFloat(lightShift * 10), y: 4)
            Ellipse()
                .fill(
                    LinearGradient(
                        colors: [CYDS.Tone.raised, CYCollectiblePalette.obsidianSurface, CYDS.Tone.bg],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
                .frame(width: 184, height: 34)
            Ellipse()
                .strokeBorder(
                    AngularGradient(colors: rimColors, center: .center, angle: .degrees(angle)),
                    lineWidth: 1.5
                )
                .frame(width: 184, height: 34)
            Ellipse()
                .strokeBorder(CYDS.Tone.hairline, lineWidth: CYDS.Size.hairline)
                .frame(width: 138, height: 22)
            Ellipse()
                .fill(
                    RadialGradient(
                        colors: [
                            (isLocked ? CYDS.Tone.text3 : CYCollectiblePalette.champagneLight).opacity(0.20),
                            .clear
                        ],
                        center: .center,
                        startRadius: 2,
                        endRadius: 48
                    )
                )
                .frame(width: 96, height: 14)
                .offset(x: CGFloat(lightShift * 12))
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private func metadataFooter(degrees: Int) -> some View {
        HStack(spacing: CYDS.Space.x3) {
            HStack(spacing: CYDS.Space.x1) {
                Image(systemName: isLocked ? "lock.fill" : "seal.fill")
                    .accessibilityHidden(true)
                Text(verbatim: categoryLabel)
            }
            .cyText(.caption, weight: .semibold)
            .foregroundStyle(isLocked ? AnyShapeStyle(CYDS.Tone.text2) : AnyShapeStyle(CYCollectiblePalette.champagneMetallic))

            Spacer(minLength: CYDS.Space.x2)

            Text(verbatim: serialNumber)
                .cyText(.caption, weight: .semibold)
                .monospacedDigit()
                .foregroundStyle(CYDS.Tone.text2)

            HStack(spacing: CYDS.Space.x1) {
                Image(systemName: "rotate.3d")
                    .accessibilityHidden(true)
                Text(verbatim: "\(degrees)°")
                    .monospacedDigit()
            }
            .cyText(.caption, weight: .semibold)
            .foregroundStyle(CYDS.Tone.text)
        }
        .padding(.horizontal, CYDS.Space.x4)
        .padding(.vertical, CYDS.Space.x3)
        .background(CYDS.Tone.card)
    }

    private var rotationDragGesture: some Gesture {
        DragGesture(minimumDistance: 4)
            .onChanged { value in
                if !isDragging {
                    pausedIdleAngle = idleAngle(at: .now)
                    isDragging = true
                }
                let nextDrag = Double(value.translation.width) * 0.85
                dragAngle = nextDrag
                tiltX = min(max(Double(-value.translation.height) * 0.08, -10), 10)
                let combined = baseAngle + nextDrag + pausedIdleAngle
                let bucket = Int(floor(combined / 360.0))
                if bucket != lastTurnBucket {
                    lastTurnBucket = bucket
                    fullTurnTick += 1
                }
            }
            .onEnded { _ in
                baseAngle += dragAngle
                dragAngle = 0
                isDragging = false
                idleAnchorDate = .now
                CYMotion.animate(.smooth, reduceMotion: reduceMotion) {
                    tiltX = 0
                }
            }
    }
}

/// For the existing /badge query route only. Identity category tracks are not rarity.
@MainActor struct ObjectBadgeRoutePreview: View {
    let parameters: ObjectBadgeDetailParameters
    let expectedScope: UUID
    let currentScope: () -> UUID
    var media: (any ObjectCardImageLoading)? = nil
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.cyPalette) private var palette
    @Environment(\.locale) private var locale
    private var shownName: String? {
        let name = parameters.name.trimmingCharacters(in: .whitespacesAndNewlines)
        return name.isEmpty || name == "徽章" ? nil : name
    }
    private var displayTitle: String {
        shownName ?? ChannelCopy.text("徽章", "Badge", locale: locale)
    }
    private var categoryLabel: String {
        let sub = parameters.subtitle.trimmingCharacters(in: .whitespacesAndNewlines)
        return sub.isEmpty ? ChannelCopy.text("3D 徽章", "3D Badge", locale: locale) : sub
    }
    private var routeSerialNumber: String {
        let seed = "\(parameters.name)|\(parameters.subtitle)|\(parameters.image)"
        let number = Int(CYCoverArt.stableHash(seed) % 9999) + 1
        return String(format: "NO. %04d", number)
    }
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: CYDS.Space.section) {
                if currentScope() == expectedScope {
                    CYTurntableCollectibleCard(
                        title: displayTitle,
                        serialNumber: routeSerialNumber,
                        categoryLabel: categoryLabel,
                        isLocked: false,
                        accentColor: CYCollectiblePalette.gold,
                        autoRotate: !reduceMotion
                    ) {
                        if media == nil || parameters.image.isEmpty {
                            MPAsset.BadgeMedal.badgeDemo.resizable().scaledToFit()
                        } else {
                            ObjectCardArtwork(
                                url: parameters.image,
                                label: parameters.name,
                                media: media,
                                expectedScope: expectedScope,
                                currentScope: currentScope
                            )
                        }
                    }
                    .padding(.horizontal, CYDS.Space.pageX)
                    .accessibilityIdentifier("objects.badge.turntable")

                    CYGroupedSectionCard {
                        VStack(spacing: CYDS.Space.x2) {
                            if let shownName {
                                Text(verbatim: shownName)
                                    .cyText(.cardTitle, weight: .bold)
                                    .foregroundStyle(CYDS.Tone.text)
                                    .frame(maxWidth: .infinity)
                                    .multilineTextAlignment(.center)
                            }
                            if !parameters.subtitle.isEmpty {
                                Text(verbatim: parameters.subtitle)
                                    .cyText(.caption)
                                    .foregroundStyle(CYDS.Tone.text2)
                                    .frame(maxWidth: .infinity)
                                    .multilineTextAlignment(.center)
                            }
                            Text(verbatim: ChannelCopy.text("左右拖动 360° 旋转 · 双击回正", "Drag horizontally to rotate 360° · Double-tap to reset", locale: locale))
                                .cyText(.meta)
                                .foregroundStyle(CYDS.Tone.text3)
                                .frame(maxWidth: .infinity)
                                .multilineTextAlignment(.center)
                                .accessibilityIdentifier("objects.badge3d.hint")
                        }
                        .padding(.vertical, CYDS.Space.x2)
                    }
                } else {
                    CYGroupedSectionCard { ObjectSessionChangedState() }
                }
            }
            .padding(.top, CYDS.Space.x4)
            .padding(.bottom, CYDS.Space.x8)
        }
        .background(CYDS.Tone.bg.ignoresSafeArea())
        .themeDomain(.player)
        .cyPlainPlayer()
        .cyLargePageTitle("badge3d.title")
        .cyHideTabBar()
        .privacySensitive()
    }
}

/// Standalone 徽章墙 uses Apple native top-left Large Title; inside 收集册, the album owns the title.
private struct ObjectBadgeWallTitleModifier: ViewModifier {
    let key: String.LocalizationValue
    @Environment(\.collectionAlbumHosted) private var hosted
    func body(content: Content) -> some View {
        if hosted { content } else { content.cyLargePageTitle(key) }
    }
}
