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
        // Source tiles: up to four round tools under the hero. SR2-15 (`182:8065`): four distinct glyphs, as the
        // Figma's Icon/chart · Icon/store · Icon/route · Icon/cal.
        Section {
            HStack(alignment: .top, spacing: CYSpacing.sm) {
                if access.canReadMarketing {
                    QuestifyRoundAction(title: tool("merchantOps.marketing.tool.insight"), systemImage: "chart.bar.xaxis", action: onInsight)
                        .accessibilityIdentifier("merchantOps.marketing.tool.insight")
                }
                if access.canManageCoop {
                    QuestifyRoundAction(title: tool("merchantOps.marketing.tool.decor"), systemImage: "storefront") { onRoute(.decoration) }
                        .accessibilityIdentifier("merchantOps.marketing.tool.decor")
                }
                QuestifyRoundAction(title: tool("merchantOps.marketing.tool.topic"), systemImage: "point.topleft.down.to.point.bottomright.curvepath") { onRoute(.content) }
                    .accessibilityIdentifier("merchantOps.marketing.tool.topic")
                // Parity marketing P1: 发活动 (not 接活动) opens the activity publisher and needs canManageProjects.
                if access.canManageProjects, links != nil {
                    QuestifyRoundAction(title: tool("merchantOps.marketing.tool.activity"), systemImage: "calendar.badge.plus") { onPush(.activity) }
                        .accessibilityIdentifier("merchantOps.marketing.tool.activity")
                }
            }
            .padding(.vertical, CYSpacing.xs)
        }
        // Source `.mine` (M-10, owner 2026-11-02): two tiles 主题 · 活动; free explore counts under 主题.
        // A tile opens the list when it has items, the matching create flow when it is 0 (canManageProjects).
        Section {
            // MC7-10-5 (marketing/index.wxml:79-82): an all-zero home shows 还没有主题和活动 in place of the tiles.
            if home.isAllZero {
                VStack(spacing: CYSpacing.sm) {
                    // MP cy-empty kind="empty": the shared empty-state art above the title.
                    CYEmptyIllustration(kind: .generic, size: 96)
                    Text(verbatim: MerchantOpsCopy.text("merchantOps.marketing.empty.title")).cyText(.cardTitle).foregroundStyle(CYColor.textPrimary)
                        .accessibilityIdentifier("merchantOps.marketing.empty")
                    if access.canManageProjects {
                        Button(MerchantOpsCopy.text("merchantOps.marketing.empty.cta")) { onRoute(.content) }
                            .buttonStyle(.cyPrimary)
                            .accessibilityIdentifier("merchantOps.marketing.firstContent")
                    }
                }
                .frame(maxWidth: .infinity)
            } else {
                HStack(alignment: .top, spacing: CYSpacing.sm) {
                    mineTile("merchantMarketing.topics", home.content.topicCount + home.content.freeExploreCount, create: { onRoute(.content) })
                    // MP marketing/index.js:22-25 (CU-M-45): zero activities → 合作中心, not the activity publisher.
                    mineTile("merchantMarketing.activities", home.content.activityCount, create: { if links?.coopCenter != nil { onPush(.coopCenter) } else { onRoute(.topicCooperation) } })
                }
                .listRowInsets(EdgeInsets())
                .listRowBackground(Color.clear)
            }
        } header: {
            HStack {
                Text(verbatim: MerchantOpsCopy.text("merchantOps.marketing.myContent"))
                Spacer(minLength: CYSpacing.sm)
                if access.canManageProjects, links != nil {
                    Button { onPush(.projects) } label: { Text("merchant.marketing.manage").cyText(.label) }
                        .frame(minHeight: CYSpacing.minTouchTarget)
                        .accessibilityIdentifier("merchantOps.marketing.manage")
                }
            }
        }
        Section("merchantMarketing.coupons") {
            if home.hasCouponDeck {
                // MP pages/merchant/marketing/index.wxml:104-129: 3-layer stacked coupon deck (deck-ghost--2, deck-ghost--1, deck-card).
                ZStack(alignment: .bottom) {
                    RoundedRectangle(cornerRadius: CYRadius.lg, style: .continuous)
                        .fill(CYColor.bgSurface.opacity(0.65))
                        .overlay(RoundedRectangle(cornerRadius: CYRadius.lg, style: .continuous).stroke(CYColor.borderSubtle, lineWidth: 1))
                        .padding(.horizontal, CYSpacing.lg)
                        .offset(y: -12)
                        .accessibilityHidden(true)
                    RoundedRectangle(cornerRadius: CYRadius.lg, style: .continuous)
                        .fill(CYColor.bgSurface.opacity(0.85))
                        .overlay(RoundedRectangle(cornerRadius: CYRadius.lg, style: .continuous).stroke(CYColor.borderSubtle, lineWidth: 1))
                        .padding(.horizontal, CYSpacing.sm)
                        .offset(y: -6)
                        .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: CYSpacing.sm) {
                        HStack {
                            Text("merchantMarketing.coupons")
                                .cyText(.caption, weight: .semibold)
                                .foregroundStyle(CYColor.brandStrong)
                                .padding(.horizontal, CYSpacing.sm)
                                .padding(.vertical, CYSpacing.xxs)
                                .background(Capsule().fill(CYColor.brandSoft))
                            Spacer(minLength: CYSpacing.xs)
                            Image(systemName: "chevron.right")
                                .cyText(.meta, weight: .semibold)
                                .foregroundStyle(CYColor.textTertiary)
                                .accessibilityHidden(true)
                        }
                        Text(verbatim: MerchantOpsCopy.text("merchantOps.marketing.coupon.live %lld", home.coupons.couponCount))
                            .cyText(.sectionTitle)
                            .foregroundStyle(CYColor.textPrimary)
                        HStack(alignment: .firstTextBaseline, spacing: CYSpacing.sm) {
                            Text(verbatim: MerchantOpsCopy.text("merchantOps.marketing.coupon.counts %lld %lld", home.coupons.received, home.coupons.verified))
                                .cyText(.meta)
                                .monospacedDigit()
                                .foregroundStyle(CYColor.textSecondary)
                            Spacer(minLength: CYSpacing.xs)
                            if let rate = home.verifiedAfterReceivePercent {
                                Text(verbatim: MerchantOpsCopy.text("merchantOps.marketing.coupon.rate %lld", rate))
                                    .cyText(.caption, weight: .medium)
                                    .monospacedDigit()
                                    .foregroundStyle(CYColor.textPrimary)
                                    .padding(.horizontal, CYSpacing.sm)
                                    .padding(.vertical, CYSpacing.xxs)
                                    .background(Capsule().fill(CYColor.bgRaised))
                                    .accessibilityIdentifier("merchantOps.marketing.coupon.rate")
                            }
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(CYSpacing.lg)
                    .background(RoundedRectangle(cornerRadius: CYRadius.lg, style: .continuous).fill(CYColor.bgSurface))
                    .overlay(RoundedRectangle(cornerRadius: CYRadius.lg, style: .continuous).stroke(CYColor.borderSubtle, lineWidth: 1))
                }
                .padding(.top, CYSpacing.md)
                .contentShape(Rectangle())
                // Parity marketing P1: the deck opens coupon management (source coupon?scope=MERCHANT).
                .onTapGesture { if links != nil { onPush(.coupons) } }
                .listRowInsets(EdgeInsets(top: CYSpacing.xs, leading: 0, bottom: CYSpacing.xs, trailing: 0))
                .listRowBackground(Color.clear)
                .accessibilityElement(children: .combine).accessibilityIdentifier("merchantOps.marketing.couponDeck")
                .accessibilityAddTraits(links != nil ? .isButton : [])
            } else {
                VStack(alignment: .leading, spacing: CYSpacing.xs) {
                    Text(verbatim: MerchantOpsCopy.text("merchantOps.marketing.coupon.empty.title")).cyText(.cardTitle).foregroundStyle(CYColor.textPrimary)
                    Text(verbatim: MerchantOpsCopy.text("merchantOps.marketing.coupon.empty.body")).cyText(.meta).foregroundStyle(CYColor.textTertiary)
                }.accessibilityElement(children: .combine).accessibilityIdentifier("merchantOps.marketing.coupon.empty")
            }
        }
        Section(MerchantOpsCopy.text("merchantOps.marketing.coop.title")) {
            // MP pages/merchant/marketing/index.wxml:131-143: full-bleed photo banner + scrim + open-opportunity chip + bottom title/sub + arrow circle.
            Button { if links?.coopCenter != nil { onPush(.coopCenter) } else { onRoute(.topicCooperation) } } label: {
                ZStack(alignment: .bottomLeading) {
                    Color.clear
                        .frame(maxWidth: .infinity)
                        .frame(height: 148)
                        .overlay { MPAsset.BannerCover.merchantCoopBanner.resizable().scaledToFill() }
                        .accessibilityHidden(true)
                    LinearGradient(
                        colors: [Color.black.opacity(0.12), Color.black.opacity(0.68)],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                    .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: CYSpacing.sm) {
                        if home.recruiting.count > 0 {
                            Text(verbatim: MerchantOpsCopy.text("merchantOps.marketing.coop.count %lld", home.recruiting.count))
                                .cyText(.caption, weight: .semibold)
                                .monospacedDigit()
                                .foregroundStyle(Color.white)
                                .padding(.horizontal, CYSpacing.sm)
                                .padding(.vertical, CYSpacing.xxs)
                                .background(Capsule().fill(Color.black.opacity(0.45)))
                        }
                        Spacer(minLength: CYSpacing.md)
                        HStack(alignment: .bottom, spacing: CYSpacing.sm) {
                            VStack(alignment: .leading, spacing: CYSpacing.xxs) {
                                Text("merchant.marketing.enterCoop")
                                    .cyText(.sectionTitle)
                                    .foregroundStyle(Color.white)
                                Text(verbatim: locale.language.languageCode?.identifier == "zh" ? "查看开放商机与发给我的邀约" : "Open opportunities & invites")
                                    .cyText(.meta)
                                    .foregroundStyle(Color.white.opacity(0.86))
                                    .lineLimit(1)
                            }
                            Spacer(minLength: CYSpacing.xs)
                            Image(systemName: "arrow.right")
                                .cyText(.meta, weight: .semibold)
                                .foregroundStyle(Color.black)
                                .frame(width: 32, height: 32)
                                .background(Circle().fill(Color.white))
                                .accessibilityHidden(true)
                        }
                    }
                    .padding(CYSpacing.md)
                }
                .frame(maxWidth: .infinity)
                .frame(height: 148)
                .clipShape(RoundedRectangle(cornerRadius: CYRadius.lg, style: .continuous))
            }
            .buttonStyle(.plain)
            .listRowInsets(EdgeInsets(top: CYSpacing.xs, leading: 0, bottom: CYSpacing.xs, trailing: 0))
            .listRowBackground(Color.clear)
            .accessibilityIdentifier("merchantOps.marketing.coop")
        }
    }
    /// MerchantOps copy is already resolved for the current language; wrap it for QuestifyRoundAction.
    private func tool(_ key: String) -> LocalizedStringKey { LocalizedStringKey(MerchantOpsCopy.text(key)) }
    private func mineTile(_ key: String, _ count: Int, create: (() -> Void)?) -> some View {
        let action: (() -> Void)? = access.canManageProjects
            ? (count > 0 ? (links != nil ? { onPush(.projects) } : nil) : create) : nil
        return Button { action?() } label: { mineTileLabel(key, count) }
            .buttonStyle(.plain)
            .disabled(action == nil)
            .accessibilityIdentifier("merchantOps.marketing.tile." + key)
    }
    private func mineTileLabel(_ key: String, _ count: Int) -> some View {
        VStack(spacing: CYSpacing.xs) {
            Text(verbatim: String(count))
                .cyText(.display)
                .monospacedDigit()
                .foregroundStyle(CYColor.textPrimary)
                .cyWrapText(alignment: .center)
            Text(LocalizedStringKey(key)).cyText(.meta).foregroundStyle(CYColor.textSecondary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity, minHeight: CYSpacing.minTouchTarget)
        .cyCardSurface(variant: .surface, radius: CYRadius.md, padding: CYSpacing.md)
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
    /// Source `.hero`: left-aligned label, one large tabular number, quiet sub line.
    @ViewBuilder private var hero: some View {
        Section {
            VStack(alignment: .leading, spacing: CYSpacing.xs) {
                Text(verbatim: MerchantOpsCopy.text("merchantOps.marketing.hero.label %lld", MerchantMarketingHome.windowDays))
                    .cyText(.body).foregroundStyle(CYColor.textTertiary)
                Text(verbatim: heroDisplay)
                    .cyText(.data2XL).foregroundStyle(CYColor.textPrimary)
                    .cyWrapText(alignment: .center)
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
                .cyText(.label).foregroundStyle(CYColor.textTertiary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.vertical, CYSpacing.sm)
            .accessibilityElement(children: .combine).accessibilityIdentifier("merchantOps.marketing.hero")
            if home.analytics == nil {
                Button(MerchantOpsCopy.text("merchantOps.marketing.analytics.retry"), action: onRetry)
                    .buttonStyle(.cySecondary)
                    .accessibilityIdentifier("merchantOps.marketing.analytics.retry")
            }
        }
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
