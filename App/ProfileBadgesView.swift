import SwiftUI

/// MP `subpackageP3/pages/badge-wall/index` (收集册 · 勋章). Identity cards stay in server order inside
/// 已点亮 / 未解锁; medals follow the medal-wall API order and are never locked. A missing medal wall hides the
/// list. Signed out, the wall paints cy-error: 登录后查看我的勋章 (`badgeWall.signIn`) and 登录.
@MainActor
struct ProfileBadgesView: View {
    let reader: any ProfileReading
    var media: (any ObjectCardImageLoading)? = nil
    /// Play-side `badgeCode` (`?badgeCode=`). A hit scrolls and highlights; a miss adds no sentence.
    var focusBadgeCode: String? = nil

    @Environment(\.collectionAlbumHosted) private var collectionAlbumHosted
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.growthExploreHomeAction) private var onExploreHome
    @Environment(\.locale) private var locale
    @Environment(\.rootSignIn) private var rootSignIn
    @Environment(\.rootTabSwitch) private var rootTabSwitch

    @State private var phase: Phase = .loading
    @State private var wall: ProfileBadgeWall?
    @State private var generation: UInt64 = 0
    @State private var fly: BadgeSlot?
    @State private var flySettled = false
    @State private var sheet: BadgeSlot?
    @State private var openedAs: ProfileReadIdentity?
    @State private var showroomScope = UUID()

    private enum Phase { case loading, signIn, failed, ready }

    private var signIn: (() -> Void)? { rootSignIn.signedOutAction(fallback: rootTabSwitch) }
    private var columns: [GridItem] {
        let count = dynamicTypeSize.isAccessibilitySize ? 1 : 2
        // vf 12-11: MP `.alb-light .bw-cell` 16rpx side padding → 16 pt between the two columns.
        return Array(repeating: GridItem(.flexible(), spacing: ObjectBadgeWallMP.columnGap, alignment: .top), count: count)
    }

    var body: some View {
        page
            .modifier(BadgeWallMedia(media: media))
            .modifier(BadgeWallTitle(hosted: collectionAlbumHosted))
            .themeDomain(.player)
            .cyLiquidCanvas()
            .task(id: reader.identity) { await reload() }
    }

    @ViewBuilder private var page: some View {
        if reader.identity == nil || phase == .signIn {
            signInGate
        } else if !reader.isConfigured || phase == .failed {
            CYErrorState("badgeWall.loadFailed", retryTitle: "action.retry") { Task { await reload() } }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
                .accessibilityIdentifier("profile.badges.error")
        } else if phase == .loading || wall == nil {
            CYSkeleton(variant: .row, label: "badgeWall.state.loading")
                .padding(CYSpacing.lg)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                .accessibilityIdentifier("profile.badges.loading")
        } else if let wall, wall.isPartial {
            CYErrorState("profile.badges.partial", retryTitle: "action.retry") { Task { await reload() } }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
                .accessibilityIdentifier("profile.badges.partial")
        } else if let wall, wall.isEmpty {
            emptyState
        } else if let wall {
            wallBody(wall)
        }
    }

    /// MP badge-wall `wallAuthRequired`: cy-error title 登录后查看我的勋章, retry 登录. No access-gate title.
    private var signInGate: some View {
        CYErrorState("badgeWall.signIn", retryTitle: "auth.signIn") { signIn?() }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
            .accessibilityIdentifier("profile.badges.signIn")
    }

    private var emptyState: some View {
        let explore = rootTabSwitch.growthExploreFallback(onExploreHome)
        return CYEmptyState(systemImage: "medal", "badgeWall.empty",
                            actionTitle: explore == nil ? nil : "badgeWall.explore",
                            actionIdentifier: "badgeWall.empty.explore",
                            actionStyle: .primary,
                            action: explore)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
            .accessibilityIdentifier("profile.badges.emptyState")
    }

    private func wallBody(_ wall: ProfileBadgeWall) -> some View {
        let groups = BadgeWallGroups.split(wall)
        let focused = focusID(in: groups)
        let summary = ObjectBadgeWallSummary(wall: wall)
        return ZStack {
            ScrollViewReader { proxy in
                ScrollView {
                    VStack(alignment: .leading, spacing: 0) {
                        // vf 12-11 (MP `.bw-sum`): the 24-dot ring on the left at the page margin, nothing beside it.
                        ObjectBadgeDotRing(unlocked: summary.unlocked, total: summary.total)
                            .accessibilityLabel(Text(verbatim: ChannelCopy.text("已点亮 \(summary.unlocked) 枚，共 \(summary.total) 枚",
                                                                                "\(summary.unlocked) of \(summary.total) badges unlocked",
                                                                                locale: locale)))
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.horizontal, CYDS.Space.pageX)
                            .padding(.top, ObjectBadgeWallMP.summaryTop)
                            .padding(.bottom, ObjectBadgeWallMP.summaryBottom)
                            .accessibilityIdentifier("profile.badges.ring")
                        if !groups.lit.isEmpty {
                            section("profile.badges.unlocked", slots: groups.lit, focused: focused, identifier: "profile.badges.section.lit")
                        }
                        if !groups.locked.isEmpty {
                            section("profile.badges.notUnlocked", slots: groups.locked, focused: focused, identifier: "profile.badges.section.locked")
                        }
                    }
                    .padding(.bottom, CYDS.Space.x6)
                }
                .onAppear { reveal(focused, proxy: proxy) }
                .onChange(of: wall) { _, _ in reveal(focused, proxy: proxy) }
            }
            if let fly { flyOverlay(fly) }
        }
        .cySheet(item: $sheet) { slot in
            NavigationStack {
                ProfileBadgeDetailView(badge: slot.badge, reader: reader, expectedIdentity: openedAs, media: media)
            }
            // §7 tier 2: native sheet with detents + grabber in the player scheme (was a bare `.sheet` with no grabber).
            .cySheet(detents: [.medium, .large])
        }
    }

    private func section(_ title: LocalizedStringKey, slots: [BadgeSlot], focused: String?, identifier: String) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            // vf 12-11 (MP `.alb-light .bw-list-h`): caption, weight 650, text-tertiary, page margin (system letter spacing:
            // the .08em tracking is left to the design-system rule).
            Text(title)
                .cyText(.caption, weight: .semibold)
                .foregroundStyle(CYDS.Tone.text3)
                .padding(.horizontal, CYDS.Space.pageX)
                .padding(.top, ObjectBadgeWallMP.headerTop)
                .padding(.bottom, ObjectBadgeWallMP.headerBottom)
                .accessibilityAddTraits(.isHeader)
                .accessibilityIdentifier(identifier)
            // vf 12-11 (MP `.bw-grid` / `.bw-cell`): two cells a row, 16rpx grid inset + 16rpx cell padding, 48rpx under each.
            LazyVGrid(columns: columns, spacing: 0) {
                ForEach(Array(slots.enumerated()), id: \.element.id) { index, slot in
                    Button { open(slot) } label: {
                        ObjectBadgeWallBadgeLabel(badge: slot.badge, accentIndex: stableAccent(slot),
                                                  tilt: index.isMultiple(of: 2) ? -ObjectBadgeWallMP.tilt : ObjectBadgeWallMP.tilt,
                                                  focused: slot.id == focused)
                            .opacity(fly?.id == slot.id ? 0 : 1)
                    }
                    .cyPressable()
                    .padding(.top, ObjectBadgeWallMP.cellTop)
                    .padding(.bottom, ObjectBadgeWallMP.cellBottom)
                    .accessibilityIdentifier(slot.id)
                }
            }
            .padding(.horizontal, ObjectBadgeWallMP.gridInset)
        }
    }

    private func flyOverlay(_ slot: BadgeSlot) -> some View {
        let name = displayName(slot.badge)
        return ZStack {
            Button { closeFly() } label: { CYColor.bgOverlay.ignoresSafeArea() }
                .buttonStyle(.plain)
            // vf 12-11 (MP `.bw-fly`): the pin at 72% of the width, then the name (40rpx, 600, white) over the meta
            // (24rpx, 70% white), 6rpx apart.
            VStack(spacing: CYSpacing.xl) {
                flyArt(slot, name: name)
                VStack(spacing: 3) {
                    Text(verbatim: name).cyText(.sheetTitle, weight: .semibold).foregroundStyle(CYDS.Tone.text).multilineTextAlignment(.center)
                    Text(verbatim: flyMeta(slot.badge)).cyText(.meta).foregroundStyle(CYDS.Tone.text.opacity(0.7)).multilineTextAlignment(.center)
                        .frame(maxWidth: .infinity)
                        .padding(.horizontal, CYSpacing.xxxl)
                }
            }
            .padding(.horizontal, CYSpacing.pageHorizontal)
            .scaleEffect(flySettled ? 1 : CYMotion.Scale.modal)
            .cyMotion(.morph, value: flySettled)
            .onAppear { flySettled = true }
        }
    }

    @ViewBuilder private func flyArt(_ slot: BadgeSlot, name: String) -> some View {
        let art = ObjectBadgeTileArtwork(url: slot.badge.image, locked: slot.badge.isLocked, accentIndex: stableAccent(slot))
            .aspectRatio(1, contentMode: .fit)
            // MP `openFly`: size = 72% of the window width.
            .containerRelativeFrame(.horizontal) { length, _ in length * 0.72 }
        if let parameters = showroomQuery(slot.badge) {
            NavigationLink {
                ObjectBadgeShowroomView(parameters: parameters, expectedScope: showroomScope,
                                        currentScope: { reader.identity == openedAs ? showroomScope : UUID() },
                                        media: media)
            } label: { art }
            .buttonStyle(.plain)
            .accessibilityLabel(Text(verbatim: ChannelCopy.text("转动查看\(name)", "Turn \(name)", locale: locale)))
        } else {
            art.accessibilityLabel(Text(verbatim: name))
        }
    }

    private func open(_ slot: BadgeSlot) {
        guard fly == nil else { return }
        openedAs = reader.identity
        if canFly(slot.badge) {
            flySettled = false
            fly = slot
        } else {
            sheet = slot
        }
    }

    private func closeFly() {
        fly = nil
        flySettled = false
    }

    private func reveal(_ id: String?, proxy: ScrollViewProxy) {
        guard let id else { return }
        proxy.scrollTo(id, anchor: .center)
    }

    private func focusID(in groups: BadgeWallGroups) -> String? {
        guard let code = focusBadgeCode?.trimmingCharacters(in: .whitespacesAndNewlines), !code.isEmpty else { return nil }
        return (groups.lit + groups.locked).first { $0.code == code }?.id
    }

    private func reload() async {
        generation &+= 1
        let request = generation
        wall = nil
        fly = nil
        sheet = nil
        flySettled = false
        showroomScope = UUID()
        guard reader.identity != nil else { phase = .signIn; return }
        guard reader.isConfigured else { phase = .failed; return }
        phase = .loading
        do {
            let loaded = try await reader.profileBadges()
            guard generation == request, !Task.isCancelled else { return }
            wall = loaded
            phase = .ready
        } catch is CancellationError {
            return
        } catch {
            guard generation == request, !Task.isCancelled else { return }
            wall = nil
            phase = ProfileReadIssueCopy.kind(of: error) == .signIn ? .signIn : .failed
        }
    }

    /// An image, or a pin glyph the wall can draw, flies in place. Anything else opens the detail sheet.
    private func canFly(_ badge: ProfileBadgeSelection) -> Bool {
        if !badge.image.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { return true }
        return pinGlyph(badge) != nil
    }

    private func pinGlyph(_ badge: ProfileBadgeSelection) -> String? {
        switch badge {
        case .identity(let value): return ObjectBadgePinGlyph.glyph(code: value.badgeCode)
        case .medal(let value): return ObjectBadgePinGlyph.glyph(code: value.badgeCode)
        }
    }

    /// Unlocked fly tap follows `goBadge3d`. Locked medals and locked pins do not.
    private func showroomQuery(_ badge: ProfileBadgeSelection) -> ObjectBadgeDetailParameters? {
        guard !badge.isLocked else { return nil }
        switch badge {
        case .identity(let value):
            let track = String(ObjectBadgePresentation.track(category: value.category))
            if value.iconURL.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
               let glyph = ObjectBadgePinGlyph.glyph(code: value.badgeCode) {
                return ObjectBadgeDetailParameters(query: ["name": value.badgeName, "style": "pin", "glyph": glyph, "rarity": track], fallbackName: "")
            }
            return ObjectBadgeDetailParameters(query: ["name": value.badgeName, "style": "glow", "rarity": track, "img": value.iconURL], fallbackName: "")
        case .medal(let value):
            if value.medalImage.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
               let glyph = ObjectBadgePinGlyph.glyph(code: value.badgeCode) {
                return ObjectBadgeDetailParameters(query: ["name": value.medalName, "style": "pin", "glyph": glyph, "rarity": "1"], fallbackName: "")
            }
            return ObjectBadgeDetailParameters(query: ["name": value.medalName, "style": ObjectBadgePresentation.style(medal: value),
                                                       "rarity": "1", "img": value.medalImage], fallbackName: "")
        }
    }

    private func displayName(_ badge: ProfileBadgeSelection) -> String {
        if !badge.name.isEmpty { return badge.name }
        switch badge {
        case .identity: return ChannelCopy.text("勋章", "Badge", locale: locale)
        case .medal(let value):
            return value.isStory ? ChannelCopy.text("剧情徽章", "Story badge", locale: locale)
                : value.isAchievement ? ChannelCopy.text("成就徽章", "Achievement", locale: locale)
                : ChannelCopy.text("城市纪念章", "City medal", locale: locale)
        }
    }

    /// Fly caption: locked uses the condition, else 还没点亮. Lit uses the obtained day, else 已点亮.
    private func flyMeta(_ badge: ProfileBadgeSelection) -> String {
        if badge.isLocked {
            let condition: String
            switch badge {
            case .identity(let value): condition = value.unlockHint
            case .medal(let value): condition = value.displayCondition
            }
            let trimmed = condition.trimmingCharacters(in: .whitespacesAndNewlines)
            if !trimmed.isEmpty { return trimmed }
            return ChannelCopy.text("还没点亮", "Not lit yet", locale: locale)
        }
        return ObjectBadgeWallBadgeLabel.meta(badge, locale: locale)
    }

    private func stableAccent(_ slot: BadgeSlot) -> Int {
        slot.code.unicodeScalars.reduce(0) { ($0 &* 31) &+ Int($1.value) }
    }
}

private struct BadgeWallGroups {
    let lit: [BadgeSlot]
    let locked: [BadgeSlot]
    static func split(_ wall: ProfileBadgeWall) -> BadgeWallGroups {
        var lit: [BadgeSlot] = []
        var locked: [BadgeSlot] = []
        for (index, badge) in wall.identities.enumerated() {
            let slot = BadgeSlot(id: "profile.badge.identity.\(index)", badge: .identity(badge), code: badge.badgeCode)
            if badge.unlocked { lit.append(slot) } else { locked.append(slot) }
        }
        if let medals = wall.medals {
            for (index, medal) in medals.enumerated() {
                let family = medal.isAchievement ? "achievement" : "medal"
                lit.append(BadgeSlot(id: "profile.badge.\(family).\(index)", badge: .medal(medal), code: medal.badgeCode))
            }
        }
        return BadgeWallGroups(lit: lit, locked: locked)
    }
}

private struct BadgeSlot: Identifiable {
    let id: String
    let badge: ProfileBadgeSelection
    let code: String
}

private struct BadgeWallMedia: ViewModifier {
    let media: (any ObjectCardImageLoading)?
    func body(content: Content) -> some View {
        if let media { content.environment(\.objectCardMedia, media) } else { content }
    }
}

private struct BadgeWallTitle: ViewModifier {
    let hosted: Bool
    @Environment(\.locale) private var locale
    func body(content: Content) -> some View {
        if hosted { content }
        else { content.cyPageTitle(verbatim: ChannelCopy.text("勋章墙", "Badge wall", locale: locale)) }
    }
}

enum ProfileBadgeSelection {
    case identity(ProfileIdentityBadge), medal(ProfileMedal)
    var image: String {
        switch self { case .identity(let value): return value.iconURL; case .medal(let value): return value.medalImage }
    }
    var name: String {
        switch self { case .identity(let value): return value.badgeName; case .medal(let value): return value.medalName }
    }
    var isLocked: Bool {
        if case .identity(let value) = self { return !value.unlocked }
        return false
    }
    var seed: String { name.isEmpty ? image : name }
    /// Locked hides the foil. Achievements take the full strength, city medals less, identity badges least.
    var foilStrength: Double {
        if isLocked { return 0 }
        switch self {
        case .identity: return 0.45
        case .medal(let value): return value.isAchievement ? 1 : 0.7
        }
    }
    var familyKey: LocalizedStringKey {
        switch self {
        case .identity: return "profile.badges.identities"
        case .medal(let value): return value.isStory ? "profile.badges.story" : value.isAchievement ? "profile.badges.achievements" : "profile.badges.medals"
        }
    }
}

/// Sheet for a badge with no image and no pin. Fields follow the live cover sheet: name, tier, description,
/// 获得时间, then 如何点亮 / 获得条件. 查看 3D 徽章 stays on enamel medals and unlocked pins.
@MainActor
struct ProfileBadgeDetailView: View {
    let badge: ProfileBadgeSelection
    var reader: (any ProfileReading)? = nil
    var expectedIdentity: ProfileReadIdentity? = nil
    var media: (any ObjectCardImageLoading)? = nil
    @Environment(\.locale) private var locale

    var body: some View {
        sheet.modifier(BadgeDetailChrome(badge: badge, reader: reader, expectedIdentity: expectedIdentity, media: media))
    }

    /// vf 12-11 (MP badge-wall `.bw-sheet`, the cy-scene-sheet look): the name heads the sheet (bar title), then the
    /// category pill (caption, 1rpx border in the category ink), the statement (body, 80% white, 1.6 leading) and the
    /// record card (the raised player card, 32rpx radius, 96rpx rows split by a hairline): 获得时间, then
    /// 如何点亮 / 获得条件 stacked when the badge has one. This sheet only opens for a badge with no image and no pin,
    /// so — as in the MP — no art is drawn in it.
    private var sheet: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                Text(verbatim: tier)
                    .cyText(.caption)
                    .foregroundStyle(ObjectBadgeWallMP.categoryInk(badge))
                    .padding(.horizontal, ProfileBadgeSheetMP.pillX)
                    .padding(.vertical, ProfileBadgeSheetMP.pillY)
                    .overlay(Capsule().strokeBorder(ObjectBadgeWallMP.categoryInk(badge), lineWidth: CYDS.Size.hairline))
                    .padding(.bottom, ProfileBadgeSheetMP.pillBottom)
                if !description.isEmpty {
                    Text(verbatim: description)
                        .cyText(.bodyCompact)
                        .foregroundStyle(CYDS.Tone.text.opacity(0.8))
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.bottom, ProfileBadgeSheetMP.descBottom)
                }
                VStack(spacing: 0) {
                    HStack(spacing: CYDS.Space.x3) {
                        Text("profile.badges.obtained").cyText(.bodyCompact).foregroundStyle(CYDS.Tone.text)
                        Spacer(minLength: 0)
                        Text(verbatim: obtained).cyText(.bodyCompact).foregroundStyle(CYDS.Tone.text.opacity(0.8))
                            .multilineTextAlignment(.trailing)
                    }
                    .frame(minHeight: ProfileBadgeSheetMP.rowHeight)
                    if !condition.isEmpty {
                        Rectangle().fill(CYDS.Tone.hairline).frame(height: CYDS.Size.hairline)
                        VStack(alignment: .leading, spacing: CYDS.Space.x1) {
                            Text(verbatim: conditionLabel).cyText(.bodyCompact).foregroundStyle(CYDS.Tone.text)
                            Text(verbatim: condition).cyText(.bodyCompact).foregroundStyle(CYDS.Tone.text.opacity(0.8))
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .frame(maxWidth: .infinity, minHeight: ProfileBadgeSheetMP.rowHeight, alignment: .leading)
                        .padding(.vertical, ProfileBadgeSheetMP.wideRowY)
                    }
                }
                .padding(.horizontal, ProfileBadgeSheetMP.cardX)
                .background(CYDS.Tone.raised, in: RoundedRectangle(cornerRadius: ProfileBadgeSheetMP.cardRadius, style: .continuous))
            }
            .padding(.horizontal, CYDS.Space.pageX)
            .padding(.top, CYDS.Space.x2)
            .padding(.bottom, ProfileBadgeSheetMP.bodyBottom)
        }
        .cyPageTitle(verbatim: title)
        .themeDomain(.player)
        .accessibilityIdentifier("profile.badges.detail")
    }

    private var title: String {
        if !badge.name.isEmpty { return badge.name }
        return ChannelCopy.text("勋章", "Badge", locale: locale)
    }

    private var tier: String {
        switch badge {
        case .identity(let value):
            let names = [("探索", "Explore"), ("创造", "Create"), ("组织", "Organize"), ("连接", "Connect"), ("共创", "Co-create")]
            let track = ObjectBadgePresentation.track(category: value.category)
            let name = names[names.indices.contains(track) ? track : 0]
            return ChannelCopy.text(name.0, name.1, locale: locale)
        case .medal(let value):
            return value.isStory ? ChannelCopy.text("剧情徽章", "Story badge", locale: locale)
                : value.isAchievement ? ChannelCopy.text("成就徽章", "Achievement", locale: locale)
                : ChannelCopy.text("城市纪念章", "City medal", locale: locale)
        }
    }

    private var description: String {
        switch badge {
        case .identity(let value): return value.statement.trimmingCharacters(in: .whitespacesAndNewlines)
        case .medal(let value):
            return value.isAchievement ? "" : ChannelCopy.text("城市节点点亮奖励", "Reward for lighting a city node", locale: locale)
        }
    }

    /// Locked sheet time is 未点亮, which also selects the 如何点亮 label.
    private var obtained: String {
        if badge.isLocked { return ChannelCopy.text("未点亮", "Not lit", locale: locale) }
        let raw: String?
        switch badge {
        case .identity(let value): raw = value.unlockTime
        case .medal(let value): raw = value.getTime
        }
        return ObjectBadgePresentation.date(raw) ?? "—"
    }

    private var condition: String {
        switch badge {
        case .identity(let value): return value.unlockHint.trimmingCharacters(in: .whitespacesAndNewlines)
        case .medal(let value): return value.displayCondition.trimmingCharacters(in: .whitespacesAndNewlines)
        }
    }

    private var conditionLabel: String {
        badge.isLocked ? ChannelCopy.text("如何点亮", "How to unlock", locale: locale)
            : ChannelCopy.text("获得条件", "How it was earned", locale: locale)
    }
}

private struct BadgeDetailChrome: ViewModifier {
    let badge: ProfileBadgeSelection
    let reader: (any ProfileReading)?
    let expectedIdentity: ProfileReadIdentity?
    let media: (any ObjectCardImageLoading)?
    func body(content: Content) -> some View {
        if let reader {
            content.modifier(ObjectBadgeThreeDEntry(badge: badge, reader: reader, expectedIdentity: expectedIdentity, media: media))
        } else {
            content
        }
    }
}

/// vf 12-11 — MP badge-wall `.bw-sh-*` metrics (rpx → pt at the 390 pt width, × 0.52).
private enum ProfileBadgeSheetMP {
    /// `.bw-sh-rar` padding 4rpx 14rpx; margin-bottom var(--cy-space-3) 24rpx.
    static let pillX: CGFloat = 7
    static let pillY: CGFloat = 2
    static let pillBottom: CGFloat = 12.5
    /// `.bw-sh-desc` margin-bottom var(--cy-space-4) 32rpx.
    static let descBottom: CGFloat = 16.5
    /// `.bw-sh-meta` padding 0 var(--cy-space-4); radius --cy-comp-sheet-history-card-radius 32rpx.
    static let cardX: CGFloat = 16.5
    static let cardRadius: CGFloat = 16.5
    /// `.bw-sm` min-height 96rpx; `.bw-sm--wide` padding var(--cy-space-3-5) 28rpx 0.
    static let rowHeight: CGFloat = 50
    static let wideRowY: CGFloat = 14.5
    /// `.bw-sh-body` bottom padding 48rpx.
    static let bodyBottom: CGFloat = 25
}
