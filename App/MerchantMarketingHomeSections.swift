import SwiftUI

/// Parity marketing P1: the 营销 root's navigations that have no `MerchantInsightDestination` (source
/// index.js:570-603): 发活动 → activity publisher, 我的内容 / 管理 → my projects, coupon deck → coupon management,
/// 合作机会 → coop center. Supplied by the merchant root; nil keeps the element static (never a dead tap).
struct MerchantMarketingLinks {
    let activityPublisher: @MainActor () -> AnyView
    let projects: @MainActor () -> AnyView
    let coupons: @MainActor () -> AnyView
    let coopCenter: (@MainActor () -> AnyView)?
}
private struct MerchantMarketingLinksKey: EnvironmentKey { static let defaultValue: MerchantMarketingLinks? = nil }
enum MerchantMarketingPush: Hashable, Identifiable {
    case activity, projects, coupons, coopCenter
    var id: Self { self }
}
extension MerchantMarketingLinks {
    @MainActor @ViewBuilder func destination(_ push: MerchantMarketingPush) -> some View {
        switch push {
        case .activity: activityPublisher()
        case .projects: projects()
        case .coupons: coupons()
        case .coopCenter: if let coopCenter { coopCenter() }
        }
    }
}
extension EnvironmentValues {
    var merchantMarketingLinks: MerchantMarketingLinks? {
        get { self[MerchantMarketingLinksKey.self] }
        set { self[MerchantMarketingLinksKey.self] = newValue }
    }
}

/// Source pages/merchant/marketing/index.wxml: hero, permission-filtered tools, my content,
/// coupon deck, cooperation banner and the all-zero empty state. Counts never render as a dash and
/// no funnel percentage is shown; the only ratio is the same-batch "verified after receiving" coupon rate.
@MainActor struct MerchantMarketingHomeSections: View {
    let home: MerchantMarketingHome
    @Environment(\.locale) private var locale
    let access: MerchantMarketingAccess
    var onRetry: () -> Void = {}
    var onInsight: () -> Void = {}
    var onRoute: (MerchantInsightDestination) -> Void = { _ in }
    @Environment(\.merchantMarketingLinks) private var links
    /// Pushes are owned by the List's host (`MerchantMarketingView`): a destination modifier inside a List is ignored.
    var onPush: (MerchantMarketingPush) -> Void = { _ in }
    var body: some View {
        hero
        // Source `.tiles` (vf 12-11): up to four white 156 rpx tiles (40 rpx radius, 16 rpx apart), a 44 rpx glyph over a
        // 24 rpx medium label. SR2-15 (`182:8065`): four distinct glyphs, as the Figma's Icon/chart · store · route · cal.
        Section {
            HStack(alignment: .top, spacing: MerchantMP.rpx(16)) {
                if access.canReadMarketing {
                    toolTile("merchantOps.marketing.tool.insight", systemImage: "chart.bar.xaxis", action: onInsight)
                        .accessibilityIdentifier("merchantOps.marketing.tool.insight")
                }
                if access.canManageCoop {
                    toolTile("merchantOps.marketing.tool.decor", systemImage: "storefront") { onRoute(.decoration) }
                        .accessibilityIdentifier("merchantOps.marketing.tool.decor")
                }
                toolTile("merchantOps.marketing.tool.topic", systemImage: "point.topleft.down.to.point.bottomright.curvepath") { onRoute(.content) }
                    .accessibilityIdentifier("merchantOps.marketing.tool.topic")
                // Parity marketing P1: 发活动 (not 接活动) opens the activity publisher and needs canManageProjects.
                if access.canManageProjects, links != nil {
                    toolTile("merchantOps.marketing.tool.activity", systemImage: "calendar.badge.plus") { onPush(.activity) }
                        .accessibilityIdentifier("merchantOps.marketing.tool.activity")
                }
            }
            .mpBareRow()
        }
        // Source `.mine` (M-10, owner 2026-11-02): two tiles 主题 · 活动; free explore counts under 主题.
        // A tile opens the list when it has items, the matching create flow when it is 0 (canManageProjects).
        Section {
            // Source `.sec-head`: 我的内容 (32 rpx bold) with 管理 › (24 rpx tertiary) on the right.
            secHead(Text(verbatim: MerchantOpsCopy.text("merchantOps.marketing.myContent"))) {
                if access.canManageProjects, links != nil {
                    Button { onPush(.projects) } label: {
                        HStack(spacing: MerchantMP.rpx(8)) {
                            Text("merchant.marketing.manage").cyText(.meta)
                            Image(systemName: "chevron.right").cyText(.caption, weight: .semibold).accessibilityHidden(true)
                        }
                        .foregroundStyle(MerchantMP.Palette.text3)
                        .frame(minHeight: CYSpacing.minTouchTarget)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.cyPressable)
                    .accessibilityIdentifier("merchantOps.marketing.manage")
                }
            }
            // MC7-10-5 (marketing/index.wxml:79-82): an all-zero home shows 还没有主题和活动 in place of the tiles.
            if home.isAllZero {
                VStack(spacing: MerchantMP.rpx(24)) {
                    // MP cy-empty kind="empty": the shared empty-state art above the title.
                    CYEmptyIllustration(kind: .generic, size: 96)
                    Text(verbatim: MerchantOpsCopy.text("merchantOps.marketing.empty.title")).cyText(.cardTitle).foregroundStyle(MerchantMP.Palette.text)
                        .accessibilityIdentifier("merchantOps.marketing.empty")
                    if access.canManageProjects {
                        Button(MerchantOpsCopy.text("merchantOps.marketing.empty.cta")) { onRoute(.content) }
                            .buttonStyle(.cyPrimary)
                            .accessibilityIdentifier("merchantOps.marketing.firstContent")
                    }
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, MerchantMP.rpx(48))
                .mpBareRow()
            } else {
                HStack(alignment: .top, spacing: MerchantMP.rpx(16)) {
                    mineTile("merchantMarketing.topics", home.content.topicCount + home.content.freeExploreCount, create: { onRoute(.content) })
                    // MP marketing/index.js:22-25 (CU-M-45): zero activities → 合作中心, not the activity publisher.
                    mineTile("merchantMarketing.activities", home.content.activityCount, create: { if links?.coopCenter != nil { onPush(.coopCenter) } else { onRoute(.topicCooperation) } })
                }
                .mpBareRow()
            }
        }
        Section {
            // Source `.sec-head` 优惠券 with the same-batch 领取后核销 N% on the right (`.sec-more`, 24 rpx tertiary).
            secHead(Text("merchantMarketing.coupons")) {
                if home.hasCouponDeck, let rate = home.verifiedAfterReceivePercent {
                    Text(verbatim: MerchantOpsCopy.text("merchantOps.marketing.coupon.rate %lld", rate))
                        .cyText(.meta)
                        .monospacedDigit()
                        .foregroundStyle(MerchantMP.Palette.text3)
                        .accessibilityIdentifier("merchantOps.marketing.coupon.rate")
                }
            }
            if home.hasCouponDeck {
                couponDeck
                    .contentShape(Rectangle())
                    // Parity marketing P1: the deck opens coupon management (source coupon?scope=MERCHANT).
                    .onTapGesture { if links != nil { onPush(.coupons) } }
                    .mpBareRow()
                    .accessibilityElement(children: .combine).accessibilityIdentifier("merchantOps.marketing.couponDeck")
                    .accessibilityAddTraits(links != nil ? .isButton : [])
            } else {
                // pp5 (marketing/index.wxml:111-128): the deck and its empty state are one entry — 还没有优惠券 opens
                // coupon management too.
                Button { if links != nil { onPush(.coupons) } } label: {
                    VStack(spacing: MerchantMP.rpx(16)) {
                        CYEmptyIllustration(kind: .ticket, size: 72)
                        Text(verbatim: MerchantOpsCopy.text("merchantOps.marketing.coupon.empty.title"))
                            .cyText(.cardTitle)
                            .foregroundStyle(MerchantMP.Palette.text)
                            .cyWrapText(alignment: .center)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, MerchantMP.rpx(32))
                    .contentShape(Rectangle())
                }
                .buttonStyle(.cyPressable)
                .disabled(links == nil)
                .mpBareRow()
                .accessibilityElement(children: .combine).accessibilityIdentifier("merchantOps.marketing.coupon.empty")
            }
        }
        Section {
            secHead(Text(verbatim: MerchantOpsCopy.text("merchantOps.marketing.coop.title"))) { EmptyView() }
            // MP pages/merchant/marketing/index.wxml:131-143: full-bleed 344 rpx photo banner (40 rpx radius) + bottom scrim +
            // outlined open-opportunity chip + bottom title + 76 rpx white arrow circle.
            Button { if links?.coopCenter != nil { onPush(.coopCenter) } else { onRoute(.topicCooperation) } } label: {
                ZStack(alignment: .bottomLeading) {
                    Color.clear
                        .frame(maxWidth: .infinity)
                        .frame(height: MerchantMP.rpx(344))
                        .overlay { MPAsset.BannerCover.merchantCoopBanner.resizable().scaledToFill() }
                        .accessibilityHidden(true)
                    LinearGradient(
                        stops: [
                            .init(color: Color.black.opacity(0), location: 0),
                            .init(color: Color.black.opacity(0.06), location: 0.34),
                            .init(color: Color.black.opacity(0.40), location: 0.66),
                            .init(color: Color.black.opacity(0.80), location: 1)
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                    .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 0) {
                        if home.recruiting.count > 0 {
                            Text(verbatim: MerchantOpsCopy.text("merchantOps.marketing.coop.count %lld", home.recruiting.count))
                                .cyText(.caption, weight: .medium)
                                .monospacedDigit()
                                .foregroundStyle(CYDS.Tone.onMedia)
                                .padding(.horizontal, MerchantMP.rpx(20))
                                .padding(.vertical, MerchantMP.rpx(8))
                                .overlay(Capsule().strokeBorder(CYDS.Tone.onMedia.opacity(0.55), lineWidth: 0.5))
                        }
                        Spacer(minLength: MerchantMP.rpx(32))
                        HStack(alignment: .bottom, spacing: MerchantMP.rpx(16)) {
                            // Source `.coop-copy` carries the title only (owner M-23).
                            Text("merchant.marketing.enterCoop")
                                .cyText(.sectionTitle)
                                .foregroundStyle(CYDS.Tone.onMedia)
                            Spacer(minLength: MerchantMP.rpx(16))
                            Image(systemName: "arrow.right")
                                .cyText(.bodyCompact, weight: .semibold)
                                .foregroundStyle(MerchantMP.Palette.text)
                                .frame(width: MerchantMP.rpx(76), height: MerchantMP.rpx(76))
                                .background(MerchantMP.Palette.surface, in: Circle())
                                .accessibilityHidden(true)
                        }
                    }
                    .padding(MerchantMP.rpx(32))
                }
                .frame(maxWidth: .infinity)
                .frame(height: MerchantMP.rpx(344))
                .clipShape(RoundedRectangle(cornerRadius: MerchantMP.rpx(40), style: .continuous))
            }
            .buttonStyle(.cyPressable)
            .mpBareRow()
            .accessibilityIdentifier("merchantOps.marketing.coop")
        }
    }
    /// Source `.deck`: the coupon stack is the page's one dark block — a black `--cy-color-action-primary-bg` card
    /// (40 rpx radius, 28/32 rpx padding, ≥ 200 rpx) with one or two black ghost cards peeking 22 rpx above it.
    private var couponDeck: some View {
        let ghosts = home.couponGhosts
        let step = MerchantMP.rpx(22)
        let shape = RoundedRectangle(cornerRadius: MerchantMP.rpx(40), style: .continuous)
        return ZStack(alignment: .top) {
            if ghosts > 1 {
                shape.fill(MerchantMP.Palette.primary).opacity(0.28)
                    .frame(height: MerchantMP.rpx(200))
                    .padding(.horizontal, MerchantMP.rpx(52))
                    .accessibilityHidden(true)
            }
            if ghosts > 0 {
                shape.fill(MerchantMP.Palette.primary).opacity(0.55)
                    .frame(height: MerchantMP.rpx(200))
                    .padding(.horizontal, MerchantMP.rpx(26))
                    .padding(.top, ghosts > 1 ? step : 0)
                    .accessibilityHidden(true)
            }
            VStack(alignment: .leading, spacing: MerchantMP.rpx(12)) {
                Text("merchantMarketing.coupons")
                    .cyText(.caption, weight: .medium)
                    .foregroundStyle(MerchantMP.Palette.onPrimary)
                    .padding(.horizontal, MerchantMP.rpx(16))
                    .padding(.vertical, MerchantMP.rpx(8))
                    .overlay(Capsule().strokeBorder(MerchantMP.Palette.onPrimary.opacity(0.42), lineWidth: 0.5))
                Text(verbatim: MerchantOpsCopy.text("merchantOps.marketing.coupon.live %lld", home.coupons.couponCount))
                    .cyText(.sectionTitle)
                    .foregroundStyle(MerchantMP.Palette.onPrimary)
                Text(verbatim: MerchantOpsCopy.text("merchantOps.marketing.coupon.counts %lld %lld", home.coupons.received, home.coupons.verified))
                    .cyText(.meta)
                    .monospacedDigit()
                    .foregroundStyle(MerchantMP.Palette.onPrimary.opacity(0.62))
            }
            .padding(.vertical, MerchantMP.rpx(28))
            .padding(.horizontal, MerchantMP.rpx(32))
            .frame(maxWidth: .infinity, minHeight: MerchantMP.rpx(200), alignment: .leading)
            .background(MerchantMP.Palette.primary, in: shape)
            .padding(.top, step * CGFloat(ghosts))
        }
    }
    /// Source `.sec-head`: 32 rpx bold title (text-primary) and an optional trailing element on the baseline.
    private func secHead<Trailing: View>(_ title: Text, @ViewBuilder trailing: () -> Trailing) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: MerchantMP.rpx(16)) {
            title
                .cyText(.cardTitle, weight: .bold)
                .foregroundStyle(MerchantMP.Palette.text)
                .accessibilityAddTraits(.isHeader)
            Spacer(minLength: MerchantMP.rpx(16))
            trailing()
        }
        .listRowInsets(EdgeInsets(top: 0, leading: 0, bottom: MerchantMP.rpx(20), trailing: 0))
        .listRowBackground(Color.clear)
        .listRowSeparator(.hidden)
    }
    /// Source `.tile`: one white 156 rpx tool tile (40 rpx radius), glyph over a 24 rpx medium label.
    private func toolTile(_ key: String, systemImage: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: MerchantMP.rpx(12)) {
                Image(systemName: systemImage)
                    .cyText(.sectionTitle)
                    .accessibilityHidden(true)
                Text(verbatim: MerchantOpsCopy.text(key))
                    .cyText(.meta, weight: .medium)
                    .multilineTextAlignment(.center)
            }
            .foregroundStyle(MerchantMP.Palette.text)
            .padding(.horizontal, MerchantMP.rpx(8))
            .frame(maxWidth: .infinity, minHeight: MerchantMP.rpx(156))
            .background(MerchantMP.Palette.surface, in: RoundedRectangle(cornerRadius: MerchantMP.rpx(40), style: .continuous))
            .contentShape(Rectangle())
        }
        .buttonStyle(.cyPressable)
    }
    private func mineTile(_ key: String, _ count: Int, create: (() -> Void)?) -> some View {
        let action: (() -> Void)? = access.canManageProjects
            ? (count > 0 ? (links != nil ? { onPush(.projects) } : nil) : create) : nil
        return Button { action?() } label: { mineTileLabel(key, count) }
            .buttonStyle(.cyPressable)
            .disabled(action == nil)
            .accessibilityIdentifier("merchantOps.marketing.tile." + key)
    }
    /// Source `.mine-tile`: white 200 rpx tile (40 rpx radius, 24/20/24/24 rpx padding), a 56 rpx bold tabular number
    /// at the top and a 22 rpx tertiary label at the bottom, both leading.
    private func mineTileLabel(_ key: String, _ count: Int) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(verbatim: String(count))
                .cyText(.pageTitle)
                .monospacedDigit()
                .foregroundStyle(MerchantMP.Palette.text)
            Spacer(minLength: MerchantMP.rpx(16))
            Text(LocalizedStringKey(key)).cyText(.caption).foregroundStyle(MerchantMP.Palette.text3)
        }
        .padding(.top, MerchantMP.rpx(24))
        .padding(.bottom, MerchantMP.rpx(24))
        .padding(.leading, MerchantMP.rpx(24))
        .padding(.trailing, MerchantMP.rpx(20))
        .frame(maxWidth: .infinity, minHeight: MerchantMP.rpx(200), alignment: .leading)
        .background(MerchantMP.Palette.surface, in: RoundedRectangle(cornerRadius: MerchantMP.rpx(40), style: .continuous))
        .accessibilityElement(children: .combine)
    }
    /// Hero number. MP marketing/index.js:54,556 (2026-09-19 owner ruling): number slots on this page never show a dash —
    /// an unread value is 0; the analytics-unavailable sub line still says the data did not load.
    private var heroDisplay: String {
        guard let count = home.analytics?.stage("SIGNUP")?.currentCount else { return "0" }
        if locale.language.languageCode?.identifier == "zh" {
            return home.heroValue
        }
        return count >= 10_000
            ? count.formatted(.number.notation(.compactName).locale(locale))
            : String(count)
    }
    /// Source `.hero` (16 rpx top, 48 rpx bottom): 28 rpx tertiary label, one 84 rpx bold tabular number, 24 rpx tertiary
    /// sub line, straight on the page canvas (no card).
    @ViewBuilder private var hero: some View {
        Section {
            VStack(alignment: .leading, spacing: MerchantMP.rpx(8)) {
                Text(verbatim: MerchantOpsCopy.text("merchantOps.marketing.hero.label %lld", MerchantMarketingHome.windowDays))
                    .cyText(.bodyCompact).foregroundStyle(MerchantMP.Palette.text3)
                Text(verbatim: heroDisplay)
                    .cyText(.data2XL).foregroundStyle(MerchantMP.Palette.text)
                    .monospacedDigit()
                    .accessibilityIdentifier("merchantOps.marketing.hero.value")
                Group {
                    if home.analytics == nil {
                        Text(verbatim: MerchantOpsCopy.text("merchantOps.marketing.analytics.unavailable")).foregroundStyle(CYColor.warningText)
                    } else {
                        switch home.heroSubtitle {
                        case .noSignup: Text(verbatim: MerchantOpsCopy.text("merchantOps.marketing.hero.noSignup"))
                        case .noVerification: Text(verbatim: MerchantOpsCopy.text("merchantOps.marketing.hero.noVerification"))
                        case .verified(let count): Text(verbatim: MerchantOpsCopy.text("merchantOps.marketing.hero.verified %@", count))
                        }
                    }
                }
                .cyText(.meta).foregroundStyle(MerchantMP.Palette.text3)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.top, MerchantMP.rpx(16))
            .padding(.bottom, MerchantMP.rpx(48))
            .accessibilityElement(children: .combine).accessibilityIdentifier("merchantOps.marketing.hero")
            .mpBareRow()
            if home.analytics == nil {
                Button(MerchantOpsCopy.text("merchantOps.marketing.analytics.retry"), action: onRetry)
                    .buttonStyle(.cySecondary)
                    .accessibilityIdentifier("merchantOps.marketing.analytics.retry")
                    .mpBareRow()
            }
        }
    }
}

private extension View {
    /// vf 12-11: a List row that is laid straight on the MP merchant canvas — no row fill, no separator, no insets
    /// (the inset-grouped margin is the MP 32 rpx page padding).
    func mpBareRow() -> some View {
        listRowInsets(EdgeInsets())
            .listRowBackground(Color.clear)
            .listRowSeparator(.hidden)
    }
}

/// Source ai-insight value card delta and the explicit all-zero guidance.
struct MerchantInsightParityRows: View {
    let facts: MerchantMarketingValue
    let isEmpty: Bool
    var onCoopCenter: (() -> Void)? = nil
    var body: some View {
        if let delta = MerchantInsightParity.visitorDelta(facts) {
            Text(verbatim: MerchantOpsCopy.text("merchantOps.insight.delta %@", (delta > 0 ? "+" : "") + String(delta)))
                .cyText(.meta).foregroundStyle(CYColor.textTertiary).accessibilityIdentifier("merchantOps.insight.delta")
        }
        if isEmpty {
            Text(verbatim: MerchantOpsCopy.text("merchantOps.insight.empty.body")).cyText(.meta).foregroundStyle(CYColor.textTertiary)
                .accessibilityIdentifier("merchantOps.insight.empty")
            if let onCoopCenter,
               let cta = MerchantInsightParity.emptyCTATitle(isEmpty: isEmpty, canOpenCoopCenter: true) {
                Button(action: onCoopCenter) {
                    Text(verbatim: cta)
                }
                .accessibilityIdentifier("merchantOps.insight.emptyGuidance.cta")
            }
        }
    }
}
