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
    @Namespace private var hero
    @CYAlbumSeen private var seen
    @Environment(\.rootTabSwitch) private var rootTabSwitch
    @Environment(\.rootSignIn) private var rootSignIn
    /// Opened grid cell (slot identifier). Cells are plain buttons, not `NavigationLink`s: inside a List row the system
    /// draws a disclosure chevron next to every link, which put stray chevrons between the grid's badges.
    @State private var openSlot: String?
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
            List {
                ObjectBadgeWallParityHeader(wall: wall, focusBadgeCode: focusBadgeCode)
                if wall.isPartial {
                    // MP badge-wall cy-error partialFail: 部分勋章数据未到达，当前结果不完整 · 重试 (retryWall). Identity cards stay below.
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
                    .listRowBackground(palette.bgElevated)
                }
                if wall.isEmpty {
                    // Mini-program badge-wall empty: 还没有点亮勋章 with 去探索 when a home route is supplied.
                    // BWALL flows (MP goExplore → switchTab index): without an injected action the root tab switch (首页) is the fallback.
                    let explore = rootTabSwitch.growthExploreFallback(onExploreHome)
                    CYEmptyState(systemImage: "medal", "badgeWall.empty",
                                 actionTitle: explore == nil ? nil : "badgeWall.explore",
                                 actionIdentifier: "badgeWall.empty.explore", action: explore)
                        .accessibilityIdentifier("profile.badges.emptyState")
                        .listRowBackground(palette.bgElevated)
                }
                // BWALL-3: the wall is 已点亮 then 未解锁. Each group is a system grid, not a family list.
                // G8-C: MP badge-wall wxml:13, 48-50 — a partial result shows the album head and the error only, no list.
                if !wall.isPartial, !groups.lit.isEmpty {
                    Section("profile.badges.unlocked") {
                        badgeGrid(groups.lit, wall: wall)
                    }
                    .listRowBackground(palette.bgElevated)
                }
                if !wall.isPartial, !groups.locked.isEmpty {
                    Section("profile.badges.notUnlocked") {
                        badgeGrid(groups.locked, wall: wall)
                    }
                    .listRowBackground(palette.bgElevated)
                }
            }
            .navigationDestination(item: $openSlot) { id in
                if let slot = (groups.lit + groups.locked).first(where: { $0.identifier == id }) {
                    destination(slot.badge, albumID: slot.identifier, wall: wall)
                }
            }
        }.scrollContentBackground(.hidden).cyDomainPageBackground().cyPlainPlayer().cyAlbumChildTitle("profile.badges.title")
            .cyHideTabBar()
            // MP badge-wall has no refresh control; the native wall refreshes by pull only (FIN-16-8), no toolbar ↻.
            .environment(\.profileReadShowsRefreshButton, false)
            .environment(\.profileReadReloadToken, partialReloadToken)
            // The typed internal badge-path entry is not a player feature and is not offered here.
    }
    @ViewBuilder private func badgeGrid(_ slots: [ObjectBadgeWallColumns.Slot], wall: ProfileBadgeWall) -> some View {
        LazyVGrid(columns: badgeWallColumns, alignment: .leading, spacing: CYCollectionGrid.spacing) {
            ForEach(Array(slots.enumerated()), id: \.offset) { _, slot in
                link(slot.badge, identifier: slot.identifier, albumID: slot.identifier, wall: wall).buttonStyle(.plain)
            }
        }.padding(.vertical, 4)
    }
    private func link(_ badge: ProfileBadgeSelection, identifier: String, albumID: String, wall: ProfileBadgeWall) -> some View {
        let isNew = ObjectBadgeAlbumItem.isNew(badge) && !seen.contains(ObjectBadgeAlbumItem.seenKey(badge))
        return Button {
            openSlot = albumID
        } label: {
            ObjectBadgeWallBadgeLabel(badge: badge, isNew: isNew)
                .cyHeroSource(albumID, in: hero)
        }.accessibilityIdentifier(identifier)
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
    @Environment(\.locale) private var locale
    var body: some View {
        VStack(spacing: CYSpacing.sm) {
            // BWALL-2: server `badge.image` through the bounded loader; MP `badge-demo.png` is the fallback.
            // mp-mine r3 (P24): a locked badge is its own shape desaturated and dimmed (once, inside the tile art);
            // the text below keeps full contrast.
            ObjectBadgeTileArtwork(url: badge.image, locked: badge.isLocked)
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
    /// N-r11-5 (MP subpackageP3/pages/badge-3d 2D fallback): an inset-grouped List with the badge image row and
    /// `LabeledContent` facts; no flip card, foil medal or bloom cover. The quiet success haptic stays.
    var body: some View {
        List {
            if !valid { ObjectSessionChangedState() }
            else {
                Section {
                    artwork
                        .frame(width: 120, height: 120)
                        .clipShape(RoundedRectangle(cornerRadius: CYRadius.card, style: .continuous))
                        .modifier(BadgeDragFlip3D(enabled: !badge.isLocked))
                        .frame(maxWidth: .infinity)
                        .cyLockedArt(badge.isLocked)
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel(Text(verbatim: displayName))
                    Text(verbatim: displayName).font(.title2.bold())
                        .frame(maxWidth: .infinity).multilineTextAlignment(.center)
                        .accessibilityAddTraits(.isHeader)
                    // G1-collect: MP bw-sh-rar — the category pill under the name, then the statement (bw-sh-desc).
                    Text(verbatim: categoryLabel)
                        .cyText(.meta, weight: .semibold).foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity)
                        .accessibilityIdentifier("objects.badge.category")
                    if !sheetDescription.isEmpty {
                        Text(verbatim: sheetDescription).cyText(.body)
                            .frame(maxWidth: .infinity).multilineTextAlignment(.center)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                // MP bw-sh-meta: 获得时间 (未点亮 when locked, — when the day is missing), then 如何点亮 / 获得条件 only
                // when the badge has a condition. No collection card or share action (the MP sheet has neither).
                Section {
                    LabeledContent(ChannelCopy.text("获得时间", "Earned on", locale: locale)) {
                        Text(verbatim: badge.isLocked ? ChannelCopy.text("未点亮", "Not lit", locale: locale) : (obtained ?? "—"))
                    }
                    if !sheetCondition.isEmpty {
                        LabeledContent(conditionLabel) {
                            Text(verbatim: sheetCondition).multilineTextAlignment(.trailing)
                        }
                    }
                }
            }
        }
        .listStyle(.insetGrouped)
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

/// For the existing /badge query route only. Identity category tracks are not rarity.
@MainActor struct ObjectBadgeRoutePreview: View {
    let parameters: ObjectBadgeDetailParameters
    let expectedScope: UUID
    let currentScope: () -> UUID
    var media: (any ObjectCardImageLoading)? = nil
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.cyPalette) private var palette
    @Environment(\.locale) private var locale
    /// N-B3D (r10) / G1-collect: the static preview of MP subpackageP3/badge-3d (`renderState === 'fallback'`): the badge
    /// image, its name (left out when it is only the 徽章 placeholder), the subtitle and the 静态预览 line, under the
    /// 徽章 bar title. No rarity / style rows (the MP page has none). No 3D turntable.
    private var shownName: String? {
        let name = parameters.name.trimmingCharacters(in: .whitespacesAndNewlines)
        return name.isEmpty || name == "徽章" ? nil : name
    }
    /// MP aria-label "{name}，{sub}，静态预览", joined with the reader's own comma (no full-width "，" read in English).
    private var previewSpokenLabel: String {
        let parts = [parameters.name, parameters.subtitle].filter { !$0.isEmpty }
            + [appLocalized("badge3d.toggle.static", locale: locale)]
        return parts.dropFirst().reduce(parts[0]) { appJoinedPair($0, $1, locale: locale) }
    }
    var body: some View {
        List {
            if currentScope() == expectedScope {
                Section {
                    ObjectCardArtwork(url: parameters.image, label: parameters.name, media: media,
                        expectedScope: expectedScope, currentScope: currentScope)
                        .frame(height: 200).frame(maxWidth: .infinity)
                        .accessibilityElement(children: .ignore)
                        // MP aria-label "{name}，{sub}，静态预览".
                        .accessibilityLabel(Text(verbatim: previewSpokenLabel))
                        .accessibilityIdentifier("objects.badge.turntable")
                    if let shownName {
                        Text(verbatim: shownName).cyText(.cardTitle, weight: .bold)
                            .frame(maxWidth: .infinity).multilineTextAlignment(.center)
                    }
                    if !parameters.subtitle.isEmpty {
                        Text(verbatim: parameters.subtitle).cyText(.caption).foregroundStyle(.secondary)
                            .frame(maxWidth: .infinity).multilineTextAlignment(.center)
                    }
                    Text("badge3d.toggle.static").cyText(.meta).foregroundStyle(.tertiary)
                        .frame(maxWidth: .infinity)
                        .accessibilityHidden(true)
                        .accessibilityIdentifier("objects.badge3d.hint")
                }
            } else { ObjectSessionChangedState() }
        }
        .listStyle(.insetGrouped)
        .themeDomain(.player)
        .cyPlainPlayer()
        .cyPageTitle("badge3d.title")
        .cyHideTabBar()
        .privacySensitive()
    }
}

/// G11 §6.3: gesture-driven 3D drag flip with angle-responsive specular sheen on unlocked badges.
/// Reduce Motion disables the 3D transform and sheen.
private struct BadgeDragFlip3D: ViewModifier {
    let enabled: Bool
    @QuestifyReduceMotion private var reduceMotion
    @State private var yaw: Double = 0
    @State private var pitch: Double = 0
    @State private var flipTick = 0

    func body(content: Content) -> some View {
        if enabled && !reduceMotion {
            let sheen = min(0.32, (abs(yaw) + abs(pitch)) / 180.0)
            content
                .overlay {
                    LinearGradient(
                        colors: [.clear, .white.opacity(sheen), .clear],
                        startPoint: UnitPoint(x: 0.2 + yaw / 240.0, y: 0),
                        endPoint: UnitPoint(x: 0.8 + yaw / 240.0, y: 1)
                    )
                    .allowsHitTesting(false)
                }
                .rotation3DEffect(.degrees(yaw), axis: (x: 0, y: 1, z: 0), perspective: 0.55)
                .rotation3DEffect(.degrees(pitch), axis: (x: 1, y: 0, z: 0), perspective: 0.55)
                .gesture(
                    DragGesture(minimumDistance: 6)
                        .onChanged { value in
                            yaw = max(-180, min(180, Double(value.translation.width) * 1.1))
                            pitch = max(-25, min(25, -Double(value.translation.height) * 0.25))
                        }
                        .onEnded { value in
                            if abs(value.translation.width) > 64 { flipTick += 1 }
                            withAnimation(CYMotion.standard) {
                                yaw = 0
                                pitch = 0
                            }
                        }
                )
                .cyHaptic(.selection, trigger: flipTick)
        } else {
            content
        }
    }
}
