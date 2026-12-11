import SwiftUI

/// Additive host destination. Feature visibility and all service grants are independently default off.
@MainActor struct MerchantMarketingEntry: View {
    let model: MerchantMarketingCoordinator
    var isSourceVisible = false
    var onSuggestion: (MerchantInsightDestination) -> Void = { _ in }
    var suggestionDestination: ((MerchantInsightDestination) -> AnyView)? = nil
    var recommendationOrigin: MerchantInsightOrigin? = nil
    @State private var selectedSuggestion: MerchantInsightDestination?
    var body: some View {
        if isSourceVisible {
            NavigationLink {
                MerchantMarketingView(model: model, recommendationOrigin: suggestionDestination == nil ? nil : recommendationOrigin,
                    onSuggestion: { route in onSuggestion(route); selectedSuggestion = route })
                    .navigationDestination(item: $selectedSuggestion) { route in
                        Group {
                            if case .recommendation(let target) = route, target.origin != recommendationOrigin { AnyView(Text("merchantMarketing.stale")) }
                            else if case .cooperationSettings(let origin) = route, origin != recommendationOrigin { AnyView(Text("merchantMarketing.stale")) }
                            else if case .cooperationCenter(let origin) = route, origin != recommendationOrigin { AnyView(Text("merchantMarketing.stale")) }
                            else if let suggestionDestination { suggestionDestination(route) }
                            else { AnyView(Text("merchantMarketing.unavailable")) }
                        }
                        .cyPushedChrome(domain: .merchant)
                    }
            } label: { Label("merchantMarketing.dashboard", systemImage: "chart.bar.xaxis") }
            .accessibilityIdentifier("merchantMarketing.entry")
            .onChange(of: recommendationOrigin) { _, _ in selectedSuggestion = nil }
            .onChange(of: model.scopeIdentity) { _, _ in selectedSuggestion = nil }
        }
    }
}

@MainActor struct MerchantMarketingView: View {
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.locale) private var locale
    @Bindable var model: MerchantMarketingCoordinator
    var onSuggestion: (MerchantInsightDestination) -> Void = { _ in }
    let recommendationOrigin: MerchantInsightOrigin?
    @State private var selected: MerchantMarketingCoordinator.Surface = .dashboard
    @State private var loadedRecommendationOrigin: MerchantInsightOrigin?
    @State private var refreshTask: Task<Void, Never>?
    @State private var marketingPush: MerchantMarketingPush?
    @Environment(\.merchantMarketingLinks) private var marketingLinks
    @Environment(\.merchantPredictionWorkbenchEntry) private var predictionEntry
    private var loadKey: String { selected.rawValue + ":" + model.scopeIdentity + ":" + (recommendationOrigin?.readerScope.uuidString ?? "none") + ":" + String(recommendationOrigin?.merchantID ?? 0) }
    init(model: MerchantMarketingCoordinator, initialSurface: MerchantMarketingCoordinator.Surface = .dashboard, recommendationOrigin: MerchantInsightOrigin? = nil, onSuggestion: @escaping (MerchantInsightDestination) -> Void = { _ in }) {
        self.model = model; self.onSuggestion = onSuggestion; self.recommendationOrigin = recommendationOrigin; _selected = State(initialValue: initialSurface)
    }
    /// MC7-10-1 / MC7-11-6: signed out replaces the page (no picker) with 登录后查看营销 / 请先登录 + 登录.
    private var needsSignIn: Bool { model.failure == .signIn && !model.busy }
    /// MC7-11-5 (ai-insight/index.wxml:5): 店铺参谋 shows only for marketing readers.
    private var surfaces: [MerchantMarketingCoordinator.Surface] {
        MerchantMarketingCoordinator.Surface.allCases.filter { item in
            if item == .insight { return model.homeAccess?.canReadMarketing != false }
            // MC7-18-4: one prediction inbox (pages/merchant/predict) owns selection and settlement; the 营销 copy
            // of it is dropped wherever the inbox entry is available.
            if item == .predictions { return predictionEntry == nil }
            return true
        }
    }
    var body: some View {
        Group {
        if needsSignIn {
            MerchantSignInState(title: selected == .insight ? "merchant.gate.insight.signIn" : "merchant.gate.marketing.signIn",
                                identifier: "merchantMarketing.signIn")
        } else {
        List {
            // Figma 182:8065 · Merchant/Root Header: 营销 as the large leading title; compact surface menu + refresh circle trailing.
            // pp5: ai-insight/index.json titles the advisor 店铺参谋; the dashboard stays 营销.
            MerchantRootHeader(selected == .insight ? Text(verbatim: MerchantOpsCopy.text("merchantOps.marketing.tool.insight"))
                                                    : OpsR3Text.text("r3merchant.root.marketing")) {
                HStack(spacing: CYSpacing.xs) {
                    if surfaces.count > 1 {
                        Picker("merchantMarketing.section", selection: $selected) {
                            ForEach(surfaces) { item in Text(LocalizedStringKey(item.titleKey)).tag(item) }
                        }
                        .pickerStyle(.menu)
                        .labelsHidden()
                        .fixedSize()
                        .tint(CYColor.textPrimary)
                        .padding(.horizontal, CYSpacing.xs)
                        .frame(minHeight: 36)
                        .background(Capsule().fill(CYColor.bgSurface))
                        .overlay(Capsule().stroke(CYColor.borderSubtle, lineWidth: 1))
                        .accessibilityIdentifier("merchantMarketing.sectionPicker")
                    }
                    Button { refreshTask?.cancel(); refreshTask = Task { await loadSurface() } } label: {
                        CYHeaderCircleLabel(systemImage: "arrow.clockwise")
                    }
                    .buttonStyle(.plain)
                    .disabled(model.busy)
                    .accessibilityLabel(Text("merchantMarketing.refresh"))
                }
            }
            .merchantRootHeaderRow()
            if model.isRefreshingKeptValues {
                Label { Text("merchant.marketing.refreshing").cyText(.meta) } icon: { ProgressView().controlSize(.mini) }
                    .foregroundStyle(CYColor.textSecondary)
                    .listRowBackground(Color.clear)
                    .accessibilityIdentifier("merchantMarketing.refreshing")
            } else if model.busy {
                CYSkeleton()
                    .accessibilityLabel(Text("merchantMarketing.loading"))
                    .listRowBackground(Color.clear)
            }
            if let error = model.failure { failure(error) }
            if let result = model.acknowledgement {
                Section("merchantMarketing.acknowledged") {
                    LabeledContent("merchantMarketing.winners", value: String(result.winners))
                        .accessibilityIdentifier("merchantMarketing.winners")
                }
            }
            if let home = model.home, let access = model.homeAccess {
                MerchantMarketingHomeSections(home: home, access: access,
                    onRetry: { refreshTask?.cancel(); refreshTask = Task { await loadSurface() } },
                    onInsight: { selected = .insight }, onRoute: onSuggestion, onPush: { marketingPush = $0 })
            }
            if let insight = model.insight { insightSections(insight) }
            if let subscriptions = model.subscriptions { entitlementSections(subscriptions) }
            if let rounds = model.rounds { predictionSections(rounds) }
            if selected == .dashboard, let predictionEntry {
                Section { predictionEntry() }
            }
        }
        }
        }
        .onChange(of: model.homeAccess?.canReadMarketing) { _, canRead in if canRead == false, selected == .insight { selected = .dashboard } }
        .scrollContentBackground(.hidden)
        // vf 12-11: MP `.page` canvas = flat `--cy-color-bg-page` (merchant-light), no glow or gradient.
        .merchantMPPage()
        .cyDomainScreen(.merchant)
        .merchantRootHidesBarTitle()
        .refreshable { await loadSurface() }
        .navigationDestination(item: $marketingPush) { push in
            Group {
                if let marketingLinks { marketingLinks.destination(push) }
            }
            .cyPushedChrome(domain: .merchant)
        }
        .task(id: loadKey) { await loadSurface() }
        .onChange(of: loadKey) { _, _ in refreshTask?.cancel(); refreshTask = nil; loadedRecommendationOrigin = nil }
        .onDisappear { refreshTask?.cancel(); refreshTask = nil }
        .background {
            if let accepted = model.review {
                MerchantPredictionReviewPresentationOwner(model: model, accepted: accepted)
                    .id(accepted.id)
            }
        }
    }
    private func loadSurface() async {
        let origin = recommendationOrigin, scope = model.service.scope
        loadedRecommendationOrigin = nil
        await model.load(selected)
        guard !Task.isCancelled, model.service.scope == scope, !model.busy,
              recommendationOrigin == origin, model.insight != nil else { return }
        loadedRecommendationOrigin = origin
    }
    /// Nothing of the selected surface is on screen: the MP replaces the page body with one state.
    private var surfaceIsEmpty: Bool {
        switch selected {
        case .dashboard: return model.home == nil
        case .insight: return model.insight == nil
        case .subscriptions: return model.subscriptions == nil
        case .predictions: return model.rounds == nil
        }
    }
    @ViewBuilder private func failure(_ error: MerchantMarketingFailure) -> some View {
        if surfaceIsEmpty, !model.busy, error != .signIn, !(error == .denied && selected == .dashboard) {
            // MC7-10-3 / MC7-11-6: 商家营销加载失败 / 当前身份不能查看店铺数据 / 店铺数据加载失败 + the server reason + 重新加载.
            Section {
                if error == .denied {
                    MerchantDeniedState(title: "merchant.gate.insight.denied", identifier: "merchantMarketing.denied")
                } else {
                    MerchantLoadFailedState(title: selected == .insight ? "merchant.gate.insight.loadFailed" : "merchant.gate.marketing.loadFailed",
                                            message: error.serverMessage, identifier: "merchantMarketing.loadFailed") {
                        refreshTask?.cancel(); refreshTask = Task { await loadSurface() }
                    }
                }
            }
            .listRowBackground(Color.clear)
        } else {
            legacyFailure(error)
        }
    }
    private func legacyFailure(_ error: MerchantMarketingFailure) -> some View {
        Section {
            if error == .denied && selected == .dashboard {
                // pp5 (marketing/index.wxml:13-17): one centred no-permission state replaces the body —
                // 当前身份不能查看营销 + 申请入驻, or 你的岗位还不能查看营销数据 + 重新确认.
                PP5MarketingDeniedState { refreshTask?.cancel(); refreshTask = Task { await loadSurface() } }
                    .listRowBackground(Color.clear)
            } else {
                Text(LocalizedStringKey(error.key)).accessibilityIdentifier("merchantMarketing.error")
                if let message = error.serverMessage { Text(message).font(.footnote) }
            }
        }
    }
    private func value(_ number: Int?) -> String { number.map(String.init) ?? "—" }
    /// ai-insight/index.js `_pct` (owner M-21): whole percent; a missing ratio reads 0%, never a dash.
    private func percent(_ number: Double?) -> String { String(Int(((number ?? 0) * 100).rounded())) + "%" }
    // Source ai-insight order: see `insightSections`. The cooperation profile comes last.
    /// Reuses the existing cooperation-center read route; no new grant or writer.
    private func cooperationCenterAction(insight: MerchantMarketingInsight) -> (() -> Void)? {
        guard let origin = loadedRecommendationOrigin, origin == recommendationOrigin,
              let scope = model.service.scope, !model.busy, model.failure == nil,
              model.insight == insight else { return nil }
        return {
            guard scenePhase == .active, model.service.scope == scope, !model.busy, model.failure == nil,
                  model.insight == insight, recommendationOrigin == origin,
                  loadedRecommendationOrigin == origin else { return }
            onSuggestion(.cooperationCenter(origin))
        }
    }
    /// The shown insight is the loaded response for the current scope and origin.
    private func insightIsCurrent(_ insight: MerchantMarketingInsight) -> Bool {
        !model.busy && model.service.scope != nil && loadedRecommendationOrigin != nil
            && loadedRecommendationOrigin == recommendationOrigin && model.insight == insight
    }
    @ViewBuilder private func insightSections(_ insight: MerchantMarketingInsight) -> some View {
        // pp5 structure = ai-insight/index.wxml top to bottom: greeting, hero card, (unknown facts → reload state |
        // 到店时段, 核销率/复购率, 新客 vs 回头客, 客源主题, 最近到店玩家), 为你推荐的主题, 俱乐部合作,
        // 推荐联动的商家, 经营解读, 经营优化.
        // MC8-11-1: 早上好，店名 + logo from the insight's `profile`.
        Section { MerchantInsightGreeting(profile: insight.metadata["profile"]) }
        // MC8-11-2/-3/-4/-8: hero number + 环比, 近7/30/90天, daily heat grid, 到店/打卡/核销 switch (unknown facts: none).
        if MerchantInsightAttribution(insight.facts).counts != nil {
            MerchantInsightHeroSection(facts: insight.facts, trends: insight.metadata["trends"])
        }
        // MC7-11-8 (ai-insight/index.wxml:80-82): unknown facts → 店铺数据没加载完整 + 重新加载 in place of the data
        // sections; a response that is no longer current says so instead of showing its numbers.
        if MerchantInsightAttribution(insight.facts).counts == nil || !insightIsCurrent(insight) {
            MerchantInsightAttributionSummary(summary: .init(insight.facts),
                isCurrent: !model.busy && model.service.scope != nil && loadedRecommendationOrigin != nil
                    && loadedRecommendationOrigin == recommendationOrigin && model.insight == insight, facts: insight.facts,
                onCoopCenter: cooperationCenterAction(insight: insight),
                onReload: { refreshTask?.cancel(); refreshTask = Task { await loadSurface() } })
        }
        if MerchantInsightAttribution(insight.facts).counts != nil {
            // MC7-11-3 (ai-insight/index.js:611 `_buildSlots`): 到店时段 reads facts.checkin.slotBuckets (早/午/晚/夜) via Core
            // MerchantInsightSlots — four bars, 共 N 次打卡 and the peak line. No buckets or a zero total hides the section.
            if let slots = MerchantInsightSlots.build(insight.facts) {
                MerchantInsightSlotsSection(slots: slots)
            }
            // pp5 (ai-insight/index.wxml:111-137): 核销率 / 复购率 cards with their scope lines, then 新客 vs 回头客.
            Section("merchantMarketing.facts") {
                CYListRow("merchantMarketing.window", trailing: .value(MerchantInsightAttribution(insight.facts).window ?? "—"))
                PP5InsightMetricCards(
                    redeemRate: percent(insight.facts["checkin"]["redeemRate"].decimal),
                    redeemFill: insight.facts["checkin"]["redeemRate"].decimal,
                    checkins: insight.facts["checkin"]["total"].integer ?? 0,
                    waitMinutes: insight.facts["checkin"]["avgWaitMinutes"].integer,
                    redeemScope: "merchant.insightAttribution.redemptionScope",
                    repeatRate: percent(insight.facts["checkin"]["repeatRate"].decimal),
                    repeatFill: insight.facts["checkin"]["repeatRate"].decimal,
                    sampleMembers: insight.facts["sampleMembers"].integer ?? 0,
                    repeatScope: "merchant.insightAttribution.repeatScope")
                    .listRowInsets(EdgeInsets(top: CYSpacing.xs, leading: 0, bottom: CYSpacing.xs, trailing: 0))
                    .listRowBackground(Color.clear)
                // ai-insight/index.js `_buildSplit`: no split, or zero visitors on both sides, hides the card.
                if let split = MerchantInsightAttribution(insight.facts).split, split.newVisitors + split.returningVisitors > 0 {
                    PP5InsightSplitCard(newVisitors: split.newVisitors, returningVisitors: split.returningVisitors)
                        .listRowInsets(EdgeInsets(top: CYSpacing.xs, leading: 0, bottom: CYSpacing.xs, trailing: 0))
                        .listRowBackground(Color.clear)
                }
            }
            // MC8-11-5: 客源主题 after the split card.
            MerchantInsightSourcesSection(facts: insight.facts)
            MerchantInsightRecentVisitorsSection(visitors: .init(insight.metadata["recentVisitors"]),
                isCurrent: !model.busy && model.service.scope != nil && loadedRecommendationOrigin != nil
                    && loadedRecommendationOrigin == recommendationOrigin && model.insight == insight)
        }
        Section("merchantMarketing.recommendedTopics") {
            recommendationRows(insight.recommendedTopics, kind: .topic, insight: insight)
            if let openCoopCenter = cooperationCenterAction(insight: insight) {
                CYPillButton("merchant.insightCooperationCenter.open", style: .secondary, action: openCoopCenter)
                    .accessibilityIdentifier("merchant.insightCooperationCenter.open")
            }
        }
        // MC8-11-6: 俱乐部合作 pool cards under 为你推荐的主题.
        MerchantInsightPoolCardsSection()
        Section("merchantMarketing.recommendedPartners") {
            recommendationRows(insight.recommendedPartners, kind: .partner, insight: insight)
        }
        // MC7-11-10 (owner 2026-10-23): without an opportunity or a problem the whole 经营解读 section is hidden.
        // Walkthrough v2 R11 (ai-insight/index.wxml:187-206): 机会 / 问题 cards in one horizontal row, then the
        // low-sample note and the source line.
        if let ai = insight.ai, insight.opportunity != nil || insight.problem != nil {
            Section {
                // ai-insight/index.wxml:187: `.sec-head` 经营解读 above the 机会 / 问题 row.
                mpSecHead("merchantMarketing.suggestions")
                if ai["summary"].text != nil {
                    Text(ai["summary"].text ?? "—").cyText(.meta).foregroundStyle(MerchantMP.Palette.text2)
                }
                if !model.busy, model.service.scope != nil, loadedRecommendationOrigin != nil,
                   loadedRecommendationOrigin == recommendationOrigin, model.insight == insight {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(alignment: .top, spacing: CYSpacing.sm) {
                            if let opportunity = insight.opportunity {
                                PP5InsightInterpretationCard(tag: "merchant.insightInterpretation.tag.opportunity", tone: .opportunity) {
                                    Text(verbatim: opportunity)
                                }
                                .accessibilityIdentifier("merchant.insightInterpretation.opportunity")
                            }
                            if let problem = insight.problem {
                                PP5InsightInterpretationCard(tag: "merchant.insightInterpretation.tag.problem", tone: .problem) {
                                    Text(verbatim: problem)
                                }
                                .accessibilityIdentifier("merchant.insightInterpretation.problem")
                            }
                        }
                        .scrollTargetLayout()
                    }
                    .scrollTargetBehavior(.viewAligned)
                    .listRowInsets(EdgeInsets(top: CYSpacing.xs, leading: 0, bottom: CYSpacing.xs, trailing: 0))
                    .listRowBackground(Color.clear)
                    if insight.facts["lowSample"].isTrue {
                        Text("merchantMarketing.lowSample").cyText(.caption).foregroundStyle(MerchantMP.Palette.text3)
                            .listRowBackground(Color.clear)
                            .listRowSeparator(.hidden)
                    }
                }
                ForEach(Array((ai["audiences"].array ?? []).enumerated()), id: \.offset) { _, audience in
                    VStack(alignment: .leading) { Text(audience["label"].text ?? "—"); if let reason = audience["reason"].text { Text(reason) } }
                }
                if let error = insight.aiError, !error.isEmpty { Text(error) }
                // `.ai-note` (22 rpx tertiary, on the canvas): MC7-11-9 (ai-insight/index.wxml:205) the source line replaces
                // the 生成时间 row; the AI disclosure line stays under it.
                VStack(alignment: .leading, spacing: MerchantMP.rpx(8)) {
                    if let date = insight.generatedAt {
                        Text("merchant.insight.aiSource \(date)").accessibilityIdentifier("merchant.insight.aiSource")
                    }
                    Text("merchantMarketing.suggestionNotice")
                }
                .cyText(.caption)
                .foregroundStyle(MerchantMP.Palette.text3)
                .frame(maxWidth: .infinity, alignment: .leading)
                .listRowInsets(EdgeInsets(top: MerchantMP.rpx(8), leading: 0, bottom: 0, trailing: 0))
                .listRowBackground(Color.clear)
                .listRowSeparator(.hidden)
            }
        }
        // MC8-11-7: 经营优化 cards the current role can act on.
        MerchantInsightGrowTipsSection(access: model.homeAccess,
            canOpenCoop: marketingLinks?.coopCenter != nil || cooperationCenterAction(insight: insight) != nil,
            canOpenCoupons: marketingLinks != nil) { tip in
            switch tip {
            case .coop:
                if marketingLinks?.coopCenter != nil { marketingPush = .coopCenter }
                else { cooperationCenterAction(insight: insight)?() }
            case .coupon: marketingPush = .coupons
            }
        }
        // The source page has no store profile block (owner 2026-10-22); the cooperation-settings entry stays
        // reachable here, after the last source section, because it is the only native way into those settings.
        insightProfile(insight)
    }
    /// ai-insight `.sec-head` / `.sec-title`: 28 rpx bold text-primary on the canvas, 16 rpx above the block it heads.
    private func mpSecHead(_ key: LocalizedStringKey) -> some View {
        Text(key)
            .cyText(.bodyCompact, weight: .bold)
            .foregroundStyle(MerchantMP.Palette.text)
            .accessibilityAddTraits(.isHeader)
            .frame(maxWidth: .infinity, alignment: .leading)
            .listRowInsets(EdgeInsets(top: MerchantMP.rpx(16), leading: 0, bottom: MerchantMP.rpx(16), trailing: 0))
            .listRowBackground(Color.clear)
            .listRowSeparator(.hidden)
    }
    private func recommendationRows(_ rows: [MerchantMarketingValue], kind: MerchantInsightRecommendationRoute.Kind, insight: MerchantMarketingInsight) -> some View {
        let scope = model.service.scope
        let origin = !model.busy && loadedRecommendationOrigin == recommendationOrigin ? loadedRecommendationOrigin : nil
        return MerchantInsightRecommendationRows(rows: rows, kind: kind, origin: origin) { route in
            guard scope != nil, model.service.scope == scope, model.insight == insight, !model.busy,
                  route.origin == recommendationOrigin, loadedRecommendationOrigin == recommendationOrigin else { return }
            onSuggestion(.recommendation(route))
        }
    }
    private func insightProfile(_ insight: MerchantMarketingInsight) -> some View {
        let scope = model.service.scope
        let origin = !model.busy && loadedRecommendationOrigin == recommendationOrigin ? loadedRecommendationOrigin : nil
        return MerchantInsightProfileSummary(profile: insight.metadata["profile"], origin: origin) { source in
            guard scope != nil, model.service.scope == scope, model.insight == insight, !model.busy,
                  source == recommendationOrigin, loadedRecommendationOrigin == recommendationOrigin else { return }
            onSuggestion(.cooperationSettings(source))
        }
    }
    @ViewBuilder private func entitlementSections(_ subscriptions: [MerchantMarketingEntitlement]) -> some View {
        Section("merchantMarketing.activeEntitlements") {
            if subscriptions.isEmpty {
                CYEmptyState(systemImage: "ticket", "merchantMarketing.noEntitlements")
                    .accessibilityIdentifier("merchantMarketing.emptyEntitlements")
            }
            ForEach(Array(subscriptions.enumerated()), id: \.offset) { _, item in
                VStack(alignment: .leading, spacing: 8) {
                    Text(LocalizedStringKey(entitlementTitle(item.subscriptionType))).font(.headline)
                    if item.isPermanent { Text("merchantMarketing.permanent") } else { Text(item.endDate ?? "—") }
                    if let max = item.maxUsage { LabeledContent("merchantMarketing.usage", value: "\(value(item.usedCount)) / \(max)") }
                }.accessibilityElement(children: .combine)
            }
        }
        Section("merchantMarketing.capabilities") {
            if let error = model.commerceFailure { Text(LocalizedStringKey(error.key)); if let message = error.serverMessage { Text(message) } }
            if let commerce = model.commerce {
                if let quota = commerce.premiumTemplate { quotaRow("merchantMarketing.premium", quota) }
                if let quota = commerce.cityNode { quotaRow("merchantMarketing.cityNode", quota) }
            }
        }
    }
    private func entitlementTitle(_ type: String) -> String {
        switch type { case "premium_template": return "merchantMarketing.premium"; case "promotion_slot": return "merchantMarketing.promotion"; case "brand_home": return "merchantMarketing.brand"; case "custom_event": return "merchantMarketing.customEvent"; default: return type }
    }
    private func quotaRow(_ key: String, _ quota: MerchantMarketingCommerce.Quota) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(LocalizedStringKey(key)).font(.headline)
            CYListRow("merchantMarketing.used", trailing: .value(value(quota.used)))
            CYListRow("merchantMarketing.limit", trailing: .value(value(quota.limit)))
            CYListRow("merchantMarketing.remaining", trailing: .value(value(quota.remaining)))
        }.accessibilityElement(children: .combine)
    }
    @ViewBuilder private func predictionSections(_ rounds: [MerchantPredictionRound]) -> some View {
        if rounds.isEmpty { Section { CYEmptyState(systemImage: "questionmark.circle", "merchantMarketing.emptyPredictions") } }
        ForEach(rounds) { round in
            Section {
                Text(round.nodeName ?? appLocalized("merchantMarketing.unnamed", locale: locale)).font(.headline)
                Text(round.playDay); if let question = round.question { Text(question) }
                if let days = round.daysLeft {
                    if days <= 0 { CYStatusChip("merchantMarketing.today", tone: .danger, systemImage: "exclamationmark.circle") }
                    else { LabeledContent("merchantMarketing.daysLeft", value: String(days)) }
                }
                if let count = round.betCount, count > 0 { LabeledContent("merchantMarketing.bets", value: String(count)) }
                else if round.betCount == 0 { Text("merchantMarketing.noBets") }
                ForEach(round.options) { option in
                    // Options are actions only where settlement is wired; otherwise they are listed as text.
                    if model.service.permitsSettlement {
                        Button { Task { await model.prepare(round, option: option.key) } } label: { Text(option.label) }
                        .disabled(model.busy)
                        .accessibilityIdentifier("merchantMarketing.option.\(option.key)")
                        .accessibilityHint(Text("merchantMarketing.reviewHint"))
                    } else {
                        Text(option.label).accessibilityIdentifier("merchantMarketing.option.\(option.key)")
                    }
                }
            }
        }
    }
}

private struct MerchantPredictionReviewView: View {
    @Environment(\.locale) private var locale
    @Bindable var model: MerchantMarketingCoordinator
    let accepted: MerchantPredictionReview
    @State private var acknowledged = false
    var body: some View {
        NavigationStack {
            Form {
                CYHeroHeader("merchantMarketing.review")
                Section("merchantMarketing.review") {
                    Text(accepted.round.nodeName ?? appLocalized("merchantMarketing.unnamed", locale: locale))
                    Text(accepted.round.playDay); Text(accepted.round.question ?? "—")
                    LabeledContent("merchantMarketing.answer", value: accepted.option.label)
                    Text("merchantMarketing.couponWarning").font(.headline)
                    Toggle("merchantMarketing.acknowledgeEffects", isOn: $acknowledged).accessibilityIdentifier("merchantMarketing.acknowledgeEffects")
                }
                Button("merchantMarketing.confirmSettlement", role: .destructive) {
                    let effectsAcknowledged = acknowledged
                    Task { await model.confirm(reviewID: accepted.id, couponEffectsAcknowledged: effectsAcknowledged) }
                }
                    .disabled(!acknowledged || model.busy || model.review?.id != accepted.id).accessibilityIdentifier("merchantMarketing.confirmSettlement")
            }
            .toolbar { Button("merchantMarketing.cancel") { model.cancelReview(id: accepted.id) }.disabled(model.busy) }
            .interactiveDismissDisabled(model.busy)
        }
    }
}

@MainActor extension MerchantMarketingCoordinator {
    func predictionReviewPresentation(for accepted: MerchantPredictionReview?) -> Binding<MerchantPredictionReview?> {
        Binding(get: {
            guard let accepted, self.review?.id == accepted.id, self.service.scope == accepted.scope else { return nil }
            return accepted
        }, set: { value in
            if value == nil, let accepted { self.cancelReview(id: accepted.id) }
        })
    }
}

@MainActor private struct MerchantPredictionReviewPresentationOwner: View {
    @Bindable var model: MerchantMarketingCoordinator
    let accepted: MerchantPredictionReview
    var body: some View {
        Color.clear.frame(width: 0, height: 0)
            .cySheet(item: model.predictionReviewPresentation(for: accepted),
                   onDismiss: { model.cancelReview(id: accepted.id) }) { review in
                Group {
                    MerchantPredictionReviewView(model: model, accepted: review)
                }
                .presentationDetents([.large]).presentationDragIndicator(.visible)
            }
    }
}
