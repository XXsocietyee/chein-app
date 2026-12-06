import SwiftUI

/// Add these scoped destinations to the existing PublishModes/project editor/topic hosts.
/// Default grants are dormant; UI review never changes activation policy.
@MainActor struct PublisherPricingView: View {
    let topicID: Int
    let client: PublisherLifecycleHTTP
    let coordinator: PublisherLifecycleCoordinator
    /// R7-PC-B4-6: `scope=MERCHANT` from the link; nil falls back to the topic's owner sale route (environment).
    var scope: String? = nil
    @Environment(\.topicPricingScope) private var routeScope
    private var pricingScope: String? { (scope ?? routeScope)?.uppercased() == "MERCHANT" ? "MERCHANT" : nil }
    /// PC-B-4-6: MP defaults to 有人带 (`subType: 'guided'`).
    @State private var subtype = PublisherPriceSubtype.guided
    @State private var cost = ""
    @State private var team = ""
    @State private var price = ""
    @State private var preview: PublisherPricingPreview?
    /// Source lineup names, loaded per row after the preview; missing names keep the type label.
    @State private var partnerNames: [String: String] = [:]
    @State private var review: PublisherLifecycleReview?
    @State private var message = ""
    @State private var busy = false
    @State private var loadFailed = false
    @State private var generation = UUID()
    @State private var visible = false
    @State private var resultSession: PublishingSession?
    /// MP confirmPrice (index.js): a confirmed price toasts for 2.5s and returns; a 支付资质 note is a modal first.
    @State private var successToast: String?
    @State private var noticeToast: String?
    @State private var paymentQualificationNote: String?
    /// MP `_teamTouched` / `_priceTouched` / `_floorStale`. The group-size error stays quiet until that field or the confirm button is used.
    @State private var teamTouched = false
    @State private var priceTouched = false
    @State private var floorStale = false
    @State private var priceConfirmed = false
    @State private var submitError = ""
    @State private var recalcStamp = UUID()
    /// R7-PC-B4-3: MP `loadSaleStatus` message (index.js). Read only. Pending rows are `pendingRows`.
    @State private var pricingExtra = TopicPricingExtraStatus()
    @State private var pendingRows: [PricingPendingRow] = []
    /// R7-PC-B4-3: MP per-ticket finals (pages/topic/pricing/index.wxml:45-86) → confirm `ticketPrices` when there is more than one ticket.
    @State private var ticketFields: [TopicPricingPerTicketField] = []
    @Environment(\.topicRouteGapService) private var makePricingGapService
    @Environment(\.dismiss) private var dismiss
    @Environment(\.locale) private var locale
    @Environment(\.scenePhase) private var phase
    @Environment(\.pricingChapterProjectDestination) private var pricingChapterProjectDestination
    private func text(_ key: String) -> String { appLocalized(String.LocalizationValue(key), locale: locale) }
    /// pages/topic/pricing/index screen from the view's own read facts (TopicPricingXcx.screen).
    private var screen: TopicPricingXcx.Screen {
        let read: TopicPricingXcx.Read = topicID <= 0 ? .missingTopic : busy ? .loading : loadFailed ? .failed : .idle
        let keptPreview = resultSession == client.session ? preview : nil
        return TopicPricingXcx.screen(read: read, kept: keptPreview, subtype: subtype, teamSize: Int(team), price: Decimal(string: price))
    }
    /// Confirm stays hidden unless the existing pricing grant is present; the shipped factory keeps it dormant.
    private var showsConfirm: Bool {
        TopicPricingXcx.showsConfirm(baseURL: client.configuration.baseURL, playerFirstEntry: false,
                                     pricingGrantPresent: client.grants.pricing != nil)
    }
    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: CYDS.Space.x4) {
                statusSection
                    if topicID > 0 {
                    // First preview: skeleton only (index.wxml loading && !hasPreview). A failed read with nothing kept is the error card above.
                    let awaitingFirstPreview = busy && (preview == nil || resultSession != client.session)
                    if case .error = screen {
                        EmptyView()
                    } else if awaitingFirstPreview {
                        CYSkeleton(variant: .card)
                            .padding(.horizontal, CYDS.Space.pageX)
                            .accessibilityIdentifier("publisher.pricing.loading")
                    } else {
                        // A refresh keeps the cards and says 正在确认最新定价… (index.wxml).
                        if busy, preview != nil, resultSession == client.session {
                            Text(verbatim: checkingLatestPricing)
                                .cyText(.meta)
                                .foregroundStyle(CYDS.Tone.text2)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(.horizontal, CYDS.Space.pageX)
                                .accessibilityIdentifier("publisher.pricing.refreshing")
                        }
                        // `productType == 2` is free explore. The page hides 有人带 / 无人带.
                        if preview?.productType != 2 {
                            CYTextTabBar(
                                [
                                    CYTabBarItem(PublisherPriceSubtype.guided, verbatim: text("publisherPricing.guided")),
                                    CYTabBarItem(PublisherPriceSubtype.selfPlay, verbatim: text("publisherPricing.selfGuided"))
                                ],
                                selection: $subtype
                            )
                            .padding(.horizontal, CYDS.Space.pageX)
                            .accessibilityIdentifier("publisher.subtype")

                            // MP 带队成本 card: 有人带 only, hidden once priced; 重新计算地板 sits inside it.
                            if subtype == .guided, preview?.priced != true {
                                leadCostSection
                            }
                        }
                        if let preview, resultSession == client.session {
                            previewSections(preview)
                        }
                    }
                }
                if let review, review.session == client.session, review.action == currentAction {
                    reviewCard(review)
                }
                if !message.isEmpty, resultSession == client.session, !loadFailed {
                    CYGroupedSectionCard {
                        Text(verbatim: message)
                            .cyText(.bodyCompact)
                            .foregroundStyle(CYDS.Tone.text2)
                            .accessibilityIdentifier("publisher.message")
                    }
                }
            }
            .padding(.vertical, CYDS.Space.x4)
        }
        .scrollDismissesKeyboard(.interactively)
        .background(CYDS.Tone.bg.ignoresSafeArea())
        .cyToast(verbatimMessage: $successToast, tone: .success, duration: 2.5)
        .cyToast(verbatimMessage: $noticeToast, tone: .warning)
        .alert(Text("publisherPricing.confirmedTitle"), isPresented: Binding(
            get: { paymentQualificationNote != nil },
            set: { shown in
                // Only a real dismissal of this alert. A false write while the note is already nil must not pop the page.
                guard !shown, paymentQualificationNote != nil else { return }
                paymentQualificationNote = nil
                dismiss()
            })) {
            Button("publisherPricing.gotIt") {}
        } message: { Text(verbatim: paymentQualificationNote ?? "") }
        // PC-B-4-7: the page title is drawn once, inline by the bar (no in-content hero header).
        .cyPageTitle(verbatim: text("publisherPricing.confirmFinalPrice"))
        .cyPushedChrome(domain: .merchant)
        .cyTransparentEdgeNav()
        .task(id: preview?.lineup.map(\.id) ?? []) { await loadPartnerNames() }
        // Mini-program pages/topic/pricing calls preview() in onLoad: load the floor without a manual tap.
        // PC-B-4-6: load the floor on open whenever the inputs allow it (guided needs a group size).
        .task { visible = true; if preview == nil, !busy, subtype == .selfPlay || (Int(team) ?? 0) > 0 { beginLoad() } }
        .onAppear { visible = true }
        .onChange(of: topicID) { _, _ in resetEntry(); invalidate() }
        .onChange(of: client.session) { _, _ in resetEntry(); invalidate() }
        // MP chooseType re-reads the preview right away (index.js chooseType). 有人带 still needs a cost and a group size before this client can send.
        .onChange(of: subtype) { _, value in
            invalidate()
            if value == .selfPlay || (Int(team) ?? 0) > 0 { beginLoad() }
        }
        // MP _markStale: cost or group size invalidates the floor, then previews again 0.6s after the last keystroke.
        .onChange(of: cost) { _, _ in markFloorStale() }
        .onChange(of: team) { _, _ in
            teamTouched = true
            markFloorStale()
        }
        .onChange(of: price) { _, _ in invalidate(keepPreview: true) }
        .onChange(of: phase) { _, value in if value != .active { invalidate() } }
        .onDisappear { visible = false; invalidate() }
    }

    @ViewBuilder
    private var statusSection: some View {
        switch screen {
        case .empty:
            // MP cy-empty kind missing-param: title 链接已失效, no subtitle, cta 返回 (index.wxml empty branch).
            CYGroupedSectionCard {
                ContentUnavailableView {
                    Label("mp.common.linkExpired", systemImage: "link")
                } actions: {
                    Button { dismiss() } label: { Text("common.back") }
                        .buttonStyle(.cy(.secondary, fullWidth: false))
                        .accessibilityIdentifier("publisher.pricing.empty.back")
                }
                .accessibilityIdentifier("publisher.pricing.empty")
            }
        case .error(let failure):
            CYGroupedSectionCard {
                ContentUnavailableView {
                    Label(LocalizedStringKey(failure == .incomplete ? "publisherPricing.incomplete" : "publisherPricing.loadFailed"), systemImage: "exclamationmark.triangle")
                        .accessibilityIdentifier("publisher.pricing.error")
                } description: {
                    if !message.isEmpty { Text(verbatim: message) }
                } actions: { CYStateActions {
                    Button { beginLoad() } label: { Text("topic.retry") }
                        .buttonStyle(.cy(.secondary, fullWidth: false))
                        .accessibilityIdentifier("publisher.pricing.retry")
                } }
            }
        case .ready(let ready) where ready.refreshFailed:
            // MP cy-inline-error 最新定价暂未取回, sub is the read error (index.wxml).
            CYGroupedSectionCard {
                VStack(alignment: .leading, spacing: CYDS.Space.x2) {
                    HStack {
                        Label("publisherPricing.stalePreview", systemImage: "clock.arrow.circlepath")
                            .cyText(.meta)
                            .foregroundStyle(CYColor.warningText)
                            .accessibilityIdentifier("publisher.pricing.stale")
                        Spacer()
                        Button { beginLoad() } label: { Text("topic.retry") }
                            .buttonStyle(.cy(.link, fullWidth: false))
                            .accessibilityIdentifier("publisher.pricing.staleRetry")
                    }
                    if !message.isEmpty {
                        Text(verbatim: message)
                            .cyText(.meta)
                            .foregroundStyle(CYDS.Tone.text2)
                    }
                }
            }
        default:
            EmptyView()
        }
    }

    private var leadCostSection: some View {
        VStack(alignment: .leading, spacing: CYDS.Space.x3) {
            Text("publisherPricing.leadCost")
                .cyText(.meta, weight: .semibold)
                .foregroundStyle(CYDS.Tone.text2)
                .padding(.horizontal, CYDS.Space.x1)
            // PC-B-4-5 (MP E24): each field keeps a standing label; a placeholder vanishes once typed.
            CYRevolutField(
                label: text("publisherPricing.totalLeadCostForThisGroup"),
                text: $cost,
                placeholder: "0",
                keyboard: .decimalPad
            )
            CYRevolutField(
                label: text("publisherPricing.groupSize") + "*",
                text: $team,
                placeholder: "0",
                errorMessage: teamSizeError,
                keyboard: .numberPad
            )
            Button { recalcStamp = UUID(); beginLoad() } label: { Text(verbatim: text("publisherPricing.recalculateFloor")) }
                .buttonStyle(.cy(.secondary, fullWidth: true))
                .disabled(busy)
                .accessibilityIdentifier("publisher.preview")
        }
        .padding(.horizontal, CYDS.Space.pageX)
    }

    @ViewBuilder
    private func previewSections(_ preview: PublisherPricingPreview) -> some View {
        // MP 最低价 card: not on free explore; the amount is money.wxs (whole yuan, otherwise one or two decimals, empty is ¥0).
        if preview.productType != 2 {
            CYGroupedSectionCard("publisherPricing.costFloor") {
                Text(verbatim: shown(PricingPageMoney.amount(preview.minimum)))
                    .cyText(.dataXL)
                    .foregroundStyle(CYDS.Tone.text)
                    .contentTransition(.numericText())
                    .accessibilityIdentifier("publisher.floor")
            }
        }
        // MP: more than one guided ticket replaces the slider card (index.wxml). One ticket keeps the slider.
        if ticketFields.count > 1 {
            perTicketCard(preview)
        } else {
            finalPriceCard(preview)
        }
        if preview.productType == 2, !pendingRows.isEmpty {
            pendingCard
        }
        if !preview.lineup.isEmpty {
            lineupCard(preview)
        }
        confirmCard(preview)
    }

    private func finalPriceCard(_ preview: PublisherPricingPreview) -> some View {
        let floorValue = TopicPricingXcx.initialPrice(floor: preview.minimum)
        let maximum = sliderCeiling(preview, floorValue: floorValue)
        let offered = Decimal(string: price) ?? Decimal(floorValue)
        return CYGroupedSectionCard {
            // MP pg-price-row: the title and money.amount2(finalPrice). The slider is the only editor.
            HStack(alignment: .firstTextBaseline) {
                Text(verbatim: finalPriceTitle(preview))
                    .cyText(.body, weight: .semibold)
                    .foregroundStyle(CYDS.Tone.text)
                Spacer()
                Text(verbatim: shown(PricingPageMoney.amount(offered)))
                    .cyText(.dataXL, monospacedDigit: true)
                    .foregroundStyle(CYDS.Tone.text)
                    .contentTransition(.numericText())
                    .accessibilityIdentifier("publisher.finalPrice")
            }
            Slider(value: Binding(get: { Double(price) ?? Double(floorValue) }, set: { priceTouched = true; price = String(Int($0.rounded())) }),
                   in: Double(floorValue)...Double(maximum), step: 1)
                .accessibilityLabel(Text(text("publisherPricing.finalPrice")))
                .accessibilityValue(Text(verbatim: shown(PricingPageMoney.amount(offered))))
            if preview.productType != 2 || preview.minimum > 0 {
                HStack {
                    Text(verbatim: text("publisherPricing.floorShort") + " " + shown(PricingPageMoney.amount(preview.minimum)))
                    Spacer()
                    Text(verbatim: locale.pick("最高", "Highest") + " " + shown(PricingPageMoney.amount(Decimal(maximum))))
                }
                .cyText(.meta)
                .foregroundStyle(CYDS.Tone.text2)
            }
            // MP selfPriceError under the slider, 无人带 only.
            if let error = selfPriceErrorText(preview) {
                Text(verbatim: error)
                    .cyText(.meta)
                    .foregroundStyle(CYDS.Tone.danger)
                    .accessibilityIdentifier("publisher.selfPriceError")
            }
            feeBlock(price: offered, rate: preview.platformRate)
            referenceBlock(preview, price: offered)
        }
    }

    /// MP per-ticket 你的终价 (index.wxml): each ticket, its error, then its fee. The city reference sits under the list, without the delta line.
    private func perTicketCard(_ preview: PublisherPricingPreview) -> some View {
        CYGroupedSectionCard("publisherPricing.yourFinalPrice") {
            ForEach(Array(ticketFields.enumerated()), id: \.element.id) { index, field in
                if index > 0 { Divider().overlay(CYDS.Tone.hairline) }
                let issue = ticketPriceIssue(field.priceText, floor: preview.minimum)
                VStack(alignment: .leading, spacing: CYDS.Space.x2) {
                    HStack(alignment: .firstTextBaseline, spacing: CYDS.Space.x1) {
                        Text(verbatim: ticketTitle(field, index: index))
                            .cyText(.bodyCompact)
                            .foregroundStyle(CYDS.Tone.text)
                        Text(verbatim: "*")
                            .cyText(.bodyCompact)
                            .foregroundStyle(CYDS.Tone.danger)
                            .accessibilityHidden(true)
                        Spacer()
                    }
                    TextField(text("publisherPricing.finalPrice"), text: ticketPriceBinding(field.id))
                        .keyboardType(.numberPad)
                        .cyText(.numericBody, monospacedDigit: true)
                        .foregroundStyle(CYDS.Tone.text)
                        .accessibilityLabel(Text(verbatim: ticketTitle(field, index: index)))
                    if let issue {
                        Text(verbatim: issue)
                            .cyText(.meta)
                            .foregroundStyle(CYDS.Tone.danger)
                            .accessibilityIdentifier("publisher.ticketError.\(field.id)")
                    }
                    if let value = Decimal(string: field.priceText.trimmingCharacters(in: .whitespacesAndNewlines), locale: Locale(identifier: "en_US_POSIX")),
                       value > 0 {
                        feeBlock(price: value, rate: preview.platformRate)
                    }
                }
            }
            if let reference = preview.reference, reference > 0, let count = preview.sampleSize, count > 0 {
                let area = referenceArea(preview)
                Text("publisherPricing.reference \(area) \(PricingPageMoney.decimal(reference)) \(count)")
                    .cyText(.meta)
                    .foregroundStyle(CYDS.Tone.text2)
            }
        }
    }

    private var pendingCard: some View {
        CYGroupedSectionCard("topicPricing.pendingSettlement.title") {
            ForEach(pendingRows) { row in
                VStack(alignment: .leading, spacing: CYDS.Space.x1) {
                    HStack(alignment: .firstTextBaseline) {
                        Text(verbatim: row.name)
                            .cyText(.bodyCompact)
                            .foregroundStyle(CYDS.Tone.text)
                            .lineLimit(1)
                        Spacer()
                        if !row.money.isEmpty {
                            Text(verbatim: shown(row.money))
                                .cyText(.numericBody, monospacedDigit: true)
                                .foregroundStyle(CYDS.Tone.text2)
                        }
                    }
                    if !row.reason.isEmpty {
                        Text(verbatim: row.reason)
                            .cyText(.meta)
                            .foregroundStyle(CYDS.Tone.text2)
                    }
                }
                .accessibilityElement(children: .combine)
            }
        }
    }

    @ViewBuilder
    private func feeBlock(price: Decimal, rate: Decimal?) -> some View {
        if let texts = feeLine(price: price, rate: rate) {
            Divider().overlay(CYDS.Tone.hairline)
            LabeledContent("topicPricing.platformFee") {
                Text(verbatim: texts.fee)
                    .cyText(.numericBody, monospacedDigit: true)
                    .foregroundStyle(CYDS.Tone.text2)
            }
            .cyText(.bodyCompact)
            .foregroundStyle(CYDS.Tone.text2)
            .accessibilityIdentifier("publisher.platformFee")
            LabeledContent("topicPricing.takeHome") {
                Text(verbatim: texts.takeHome)
                    .cyText(.numericBody, monospacedDigit: true)
                    .foregroundStyle(CYDS.Tone.text)
            }
            .cyText(.bodyCompact)
            .foregroundStyle(CYDS.Tone.text2)
            .accessibilityIdentifier("publisher.takeHome")
        }
    }

    @ViewBuilder
    private func referenceBlock(_ preview: PublisherPricingPreview, price: Decimal) -> some View {
        if let reference = preview.reference, reference > 0, let count = preview.sampleSize, count > 0 {
            let area = referenceArea(preview)
            Text("publisherPricing.reference \(area) \(PricingPageMoney.decimal(reference)) \(count)")
                .cyText(.meta)
                .foregroundStyle(CYDS.Tone.text2)
            switch TopicPricingXcx.delta(price: price, reference: reference, sampleSize: count) {
            case .above(let percent)?:
                Text("publisherPricing.aboveReference \(percent)")
                    .cyText(.meta)
                    .foregroundStyle(CYColor.warningText)
            case .notAbove?:
                Text(text("publisherPricing.notAboveTheLocalReferencePrice"))
                    .cyText(.meta)
                    .foregroundStyle(CYDS.Tone.text2)
            case nil:
                EmptyView()
            }
        }
    }

    private func lineupCard(_ preview: PublisherPricingPreview) -> some View {
        CYGroupedSectionCard("publisherPricing.partnerLineup") {
                ForEach(Array(preview.lineup.enumerated()), id: \.element.id) { index, row in
                    if index > 0 { Divider().overlay(CYDS.Tone.hairline) }
                    NavigationLink {
                        // R7-PC-B4-7: a chapter-supply row (`chapterId`) opens the merchant 承接 page, like MP.
                        if PlayerLaunch.merchantCenterEnabled, TopicPricingXcx.opensChapterProject(row), let chapterProject = pricingChapterProjectDestination {
                            chapterProject(topicID)
                        } else {
                            PublisherPartnerView(topicID: topicID, row: row, client: client)
                        }
                    } label: {
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                if let name = partnerNames[row.id] {
                                    Text(verbatim: name).cyText(.body).foregroundStyle(CYDS.Tone.text)
                                } else {
                                    Text(row.type == "club" ? text("publisherPricing.partnerClub") : text("publisherPricing.hostingMerchant"))
                                        .cyText(.body)
                                        .foregroundStyle(CYDS.Tone.text)
                                }
                                Text(verbatim: termsText(row))
                                    .cyText(.bodyCompact)
                                    .foregroundStyle(CYDS.Tone.text2)
                            }
                            Spacer()
                            Image(systemName: "chevron.right")
                                .cyText(.caption, weight: .semibold)
                                .foregroundStyle(CYDS.Tone.text3)
                                .accessibilityHidden(true)
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(Text(verbatim: locale.pick("查看\(lineupName(row))的结算条款", "Settlement terms for \(lineupName(row))")))
                }
        }
    }

    private func confirmCard(_ preview: PublisherPricingPreview) -> some View {
        CYGroupedSectionCard {
            // R11-PC-B-2: MP index.wxml:104-105: priced → saleStatusText ?? 终价已确认; else a blocked free explore shows confirmBlockReason.
            if preview.priced == true {
                if let sale = pricingExtra.saleStatusText {
                    Text(verbatim: sale).cyText(.meta).foregroundStyle(CYDS.Tone.text2)
                } else {
                    Text("publisherPricing.priceConfirmed").cyText(.meta).foregroundStyle(CYDS.Tone.text2)
                }
            } else if preview.canConfirm == false {
                if preview.productType == 2 {
                    Text(verbatim: preview.confirmBlockReason ?? text("publisherPricing.notInPricingPhase"))
                        .cyText(.meta)
                        .foregroundStyle(CYColor.warningText)
                        .accessibilityIdentifier("publisher.phaseBlocked")
                } else {
                    // MP index.wxml: non-free phase block is exactly 合作阵容锁定后可定价.
                    Text("publisherPricing.youCanSetThePriceOnce")
                        .cyText(.meta)
                        .foregroundStyle(CYColor.warningText)
                        .accessibilityIdentifier("publisher.phaseBlocked")
                }
            }
            if showsConfirm {
                // MP index.wxml: free explore confirms the price only (确认终价). The button stays visible when it cannot submit; a tap explains why.
                // `.disabled` also swallows an overlay, so the explanation sits beside the button.
                ZStack {
                    Button { beginPrepare() } label: {
                        Text(verbatim: text(preview.productType == 2 ? "publisherPricing.confirmFinalPrice" : "publisherPricing.confirmFinalPriceAndSubmitFor"))
                    }
                    .buttonStyle(.cy(.primary, fullWidth: true))
                    .disabled(busy || priceConfirmed || !canSubmit(preview))
                    .accessibilityIdentifier("publisher.reviewPrice")
                    if !busy, priceConfirmed || !canSubmit(preview) {
                        Color.clear
                            .contentShape(Rectangle())
                            .onTapGesture { explainDisabled(preview) }
                            .accessibilityAddTraits(.isButton)
                            .accessibilityIdentifier("publisher.reviewPrice.why")
                    }
                }
                .frame(maxWidth: .infinity)
            } else {
                // R7-PC-B4-1: the session issues the pricing grant; without one (no runtime config) the page is read-only — say so.
                Text("publisherPricing.confirmNotOpen")
                    .cyText(.meta)
                    .foregroundStyle(CYDS.Tone.text2)
                    .accessibilityIdentifier("publisher.confirmNotOpen")
            }
            if !submitError.isEmpty {
                // MP cy-inline-error 终价确认失败, sub is the receipt, 重试 hidden once the phase itself blocks confirm.
                Text("publisherPricing.confirmFailed")
                    .cyText(.bodyCompact, weight: .semibold)
                    .foregroundStyle(CYDS.Tone.danger)
                    .accessibilityIdentifier("publisher.submitError")
                Text(verbatim: submitError)
                    .cyText(.meta)
                    .foregroundStyle(CYDS.Tone.danger)
                if preview.canConfirm != false, !priceConfirmed {
                    Button { beginPrepare() } label: { Text("topic.retry") }
                        .buttonStyle(.cy(.secondary, fullWidth: false))
                        .accessibilityIdentifier("publisher.pricing.confirmRetry")
                }
            }
        }
    }

    private func reviewCard(_ review: PublisherLifecycleReview) -> some View {
        CYGroupedSectionCard("publisherPricing.review") {
            Text(text("publisherPricing.salesOpenAtThisPriceAnd"))
                .cyText(.bodyCompact)
                .foregroundStyle(CYDS.Tone.text2)
            Text(price)
                .cyText(.numericBody, monospacedDigit: true)
                .foregroundStyle(CYDS.Tone.text)
                .accessibilityIdentifier("publisher.reviewedPrice")
            Button(text("publisherPricing.confirmOpeningSales"), role: .destructive) { beginConfirm(review) }
                .buttonStyle(.cy(.destructive, fullWidth: true))
                .disabled(busy)
                .accessibilityIdentifier("publisher.confirmPrice")
        }
    }
    private func loadPartnerNames() async {
        guard let lineup = preview?.lineup else { return }
        let stamp = generation
        for row in lineup where partnerNames[row.id] == nil {
            guard let name = try? await client.partnerName(type: row.type, id: row.partnerID), generation == stamp, !Task.isCancelled else { continue }
            partnerNames[row.id] = name
        }
    }
    private func termsText(_ row: PublisherLineup) -> String {
        switch TopicPricingXcx.terms(row) {
        case .chapterPerk: return text("publisherPricing.chapterSupplyPerks")
        case .chapterTraffic: return text("publisherPricing.chapterSupplyReferral")
        // MP termsText: unknown money is 0, and a missing share rate is 0% (index.js termsText).
        case .chapterRevshare(let fee): return appLocalized("publisherPricing.terms.chapterRevshare \(PricingPageMoney.decimal(raw: fee))", locale: locale)
        case .share(let rate):
            let shown = (rate?.trimmingCharacters(in: .whitespacesAndNewlines)).flatMap { $0.isEmpty ? nil : $0 } ?? "0"
            return appLocalized("publisherPricing.terms.share \(shown + "%")", locale: locale)
        case .fixed(let fee): return appLocalized("publisherPricing.terms.fixed \(PricingPageMoney.decimal(raw: fee))", locale: locale)
        case .traffic: return text("publisherPricing.referral")
        }
    }
    /// MP index.wxml:64: 免费门票 / 门票价格 on free explore, else 你的终价.
    private func finalPriceTitleKey(_ preview: PublisherPricingPreview) -> String {
        guard preview.productType == 2 else { return "publisherPricing.yourFinalPrice" }
        return (Decimal(string: price) ?? 0) == 0 ? "publisherPricing.freeTicket" : "publisherPricing.ticketPrice"
    }
    private func finalPriceTitle(_ preview: PublisherPricingPreview) -> String {
        text(finalPriceTitleKey(preview))
    }
    /// MP `cityReferenceLabel || '同城'`. A blank label is the same as a missing one.
    private func referenceArea(_ preview: PublisherPricingPreview) -> String {
        let raw = preview.referenceLabel?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return raw.isEmpty ? text("publisherPricing.local") : raw
    }
    /// MP index.js:169: `selfPriceError` only applies on 无人带 (subType self).
    private func selfPriceErrorText(_ preview: PublisherPricingPreview) -> String? {
        subtype == .selfPlay ? preview.selfPriceError : nil
    }
    private var isChinese: Bool { locale.language.languageCode?.identifier == "zh" }
    private func input() throws -> PublisherPricingInput {
        try .init(topicID: topicID, subtype: subtype, leadCost: Decimal(string: cost), teamSize: Int(team), scope: pricingScope,
                  ticketPrices: try ticketPriceRows())
    }
    /// Preview ignores per-ticket finals, so a half-typed ticket price never blocks 重新计算.
    private func previewInput() throws -> PublisherPricingInput {
        try .init(topicID: topicID, subtype: subtype, leadCost: Decimal(string: cost), teamSize: Int(team), scope: pricingScope)
    }
    /// MP confirmPrice sends `ticketPrices` only when the page lists more than one ticket, and only when each row passes ticketPriceError.
    private func ticketPriceRows() throws -> [PublisherTicketPrice] {
        guard ticketFields.count > 1 else { return [] }
        let floor = preview?.minimum ?? 0
        return try ticketFields.map { field in
            guard ticketPriceIssue(field.priceText, floor: floor) == nil,
                  let value = Decimal(string: field.priceText.trimmingCharacters(in: .whitespaces)) else { throw PublisherLifecycleError.incomplete }
            return try PublisherTicketPrice(ticketID: field.id, price: value)
        }
    }
    private var currentAction: PublisherLifecycleAction? {
        guard let value = Decimal(string: price), let input = try? input() else { return nil }
        return .pricing(input, value)
    }
    /// Preview depends on topic, type, cost, and group size. The final price does not, so a slider move must not drop the in-flight preview.
    private var previewKey: [String] { [String(topicID), String(describing: subtype), cost, team] }
    private var formKey: [String] { previewKey + [price] + ticketFields.map(\.priceText) }
    private func invalidate(keepPreview: Bool = false) {
        review = nil
        coordinator.invalidate()
        guard !keepPreview else { return }
        generation = UUID(); message = ""; busy = false; loadFailed = false
        preview = nil; partnerNames = [:]; resultSession = nil; ticketFields = []
        floorStale = false; recalcStamp = UUID(); pendingRows = []; submitError = ""
        pricingExtra = TopicPricingExtraStatus()
    }
    private func isCurrent(_ stamp: UUID, _ session: PublishingSession, _ key: [String]) -> Bool {
        visible && phase == .active && generation == stamp && client.session == session && coordinator.currentSession == session && formKey == key
    }
    private func pricingField(_ label: String, value: Binding<String>, keyboard: UIKeyboardType) -> some View {
        LabeledContent {
            TextField(text: value, prompt: Text(verbatim: "0")) { Text(verbatim: label) }
                .keyboardType(keyboard)
                .multilineTextAlignment(.trailing)
                .monospacedDigit()
        } label: { Text(verbatim: label) }
    }
    private func beginLoad() {
        guard visible, phase == .active, let session = client.session,
              coordinator.currentSession == session else { return }
        let capturedInput: PublisherPricingInput
        do { capturedInput = try previewInput() }
        catch {
            // Guided preview cannot be sent until cost and group size are both present (PublisherPricingInput).
            if subtype == .guided, preview?.productType != 2, (Int(team) ?? 0) <= 0 { teamTouched = true; return }
            message = PublisherLifecycleCopy.error(error, zh: isChinese); resultSession = session
            loadFailed = preview == nil
            return
        }
        generation = UUID()
        let stamp = generation, key = previewKey
        busy = true; loadFailed = false; message = ""
        Task {
            defer { if generation == stamp { busy = false } }
            guard isPreviewCurrent(stamp, session, key), !Task.isCancelled else { return }
            do {
                let value = try await client.pricing(capturedInput)
                guard isPreviewCurrent(stamp, session, key), !Task.isCancelled else { return }
                preview = value; loadFailed = false; resultSession = session; floorStale = false
                applyLoadedPrice(value)
                // MP ticketRows: per-ticket finals only on 有人带, and never on free explore (subType becomes free).
                ticketFields = capturedInput.subtype == .guided && value.productType != 2 && value.tickets.count > 1
                    ? value.tickets.map { ticket in
                        TopicPricingPerTicketField(id: ticket.id, ticketName: ticket.name,
                                                   priceText: ticket.price.map { PricingPageMoney.decimal($0) } ?? "")
                    } : []
                if value.priced != true { pricingExtra = TopicPricingExtraStatus() }
                if value.productType != 2 { pendingRows = [] }
                await loadFollowUps(value, stamp: stamp)
            } catch {
                guard isPreviewCurrent(stamp, session, key), !Task.isCancelled else { return }
                loadFailed = true; message = PublisherLifecycleCopy.error(error, zh: isChinese); resultSession = session
            }
        }
    }
    /// MP loadSaleStatus runs only once priced; loadPendingSettlements only for free explore. A failed read toasts and leaves the previous rows.
    private func loadFollowUps(_ value: PublisherPricingPreview, stamp: UUID) async {
        guard let service = makePricingGapService?() else { return }
        if value.priced == true {
            let reply = await service.fetchTopicPricingSaleStatus(topicID: topicID, scope: pricingScope)
            guard generation == stamp, !Task.isCancelled else { return }
            if let data = reply.data, data.object != nil {
                let sale = data["message"].text?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
                pricingExtra = TopicPricingExtraStatus(saleStatusText: sale.isEmpty ? nil : sale)
            } else {
                noticeToast = reply.message ?? locale.pick("开售状态加载失败，请重试", "Couldn't load the sale status. Try again.")
            }
        }
        guard value.productType == 2 else { return }
        let reply = await service.fetchTopicPricingSettlementPending(topicID: topicID, scope: pricingScope)
        guard generation == stamp, !Task.isCancelled else { return }
        guard let rows = reply.data?.array else {
            noticeToast = reply.message ?? locale.pick("待处理结算加载失败，请重试", "Couldn't load pending settlements. Try again.")
            return
        }
        pendingRows = rows.enumerated().compactMap { index, row in
            guard row["topicId"].tolerantInteger == topicID else { return nil }
            let name = row["activityName"].text?.trimmingCharacters(in: .whitespacesAndNewlines)
            let reason = row["reason"].text ?? ""
            return PricingPendingRow(id: row["activityId"].tolerantInteger.map(String.init) ?? "row-\(index)",
                                     name: (name?.isEmpty == false ? name! : locale.pick("场次", "Session")),
                                     money: pendingMoney(row["money"]),
                                     reason: reason)
        }
    }
    private func beginPrepare() {
        guard visible, phase == .active, !busy, !priceConfirmed, let session = client.session,
              coordinator.currentSession == session, let preview, resultSession == session else { return }
        guard canSubmit(preview) else { explainDisabled(preview); return }
        guard let action = currentAction else {
            submitError = text("publisherPricing.confirmRetry"); return
        }
        submitError = ""
        invalidate(keepPreview: true)
        let stamp = generation, key = formKey
        busy = true
        Task {
            defer { if generation == stamp { busy = false } }
            guard isCurrent(stamp, session, key), !Task.isCancelled else { return }
            do {
                let value = try await coordinator.prepare(action)
                guard isCurrent(stamp, session, key), !Task.isCancelled,
                      value.session == session, value.action == action else { return }
                review = value
            } catch {
                guard isCurrent(stamp, session, key), !Task.isCancelled else { return }
                submitError = PublisherLifecycleCopy.error(error, zh: isChinese)
            }
        }
    }
    /// R8-PC-B4-1: MP pages/topic/pricing/index.js:441-460 `confirmPrice` posts `/api/topic/pricing/confirm`.
    /// On 200 it toasts `res.msg` and goes back; a message naming 支付资质 is shown as the 终价已确认 modal first.
    /// An error shows its message (`submitError`).
    private func beginConfirm(_ value: PublisherLifecycleReview) {
        guard visible, phase == .active, !busy, let session = client.session,
              coordinator.currentSession == session, value.session == session,
              self.review == value, value.action == currentAction else { return }
        guard case .pricing = value.action else { return }
        let stamp = generation, key = formKey
        busy = true
        Task {
            guard isCurrent(stamp, session, key), !Task.isCancelled else { return }
            defer { if generation == stamp { busy = false } }
            let outcome = await coordinator.confirm(value, consequentialApproval: true)
            guard isCurrent(stamp, session, key), !Task.isCancelled else { return }
            review = nil; resultSession = session
            applyConfirmOutcome(outcome)
        }
    }
    private func applyConfirmOutcome(_ outcome: PublisherLifecycleOutcome) {
        guard case .acknowledged(let note, _) = outcome else {
            let line = PublisherLifecycleCopy.outcome(outcome, zh: isChinese)
            submitError = line.isEmpty ? text("publisherPricing.confirmRetry") : line
            return
        }
        priceConfirmed = true
        let noteText = note?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        if noteText.contains("支付资质") { paymentQualificationNote = noteText; return }
        successToast = noteText.isEmpty ? text("publisherPricing.confirmedAwaitingReview") : noteText
        // MP toast.success duration 2500, then goBack.
        Task {
            try? await Task.sleep(nanoseconds: 2_500_000_000)
            if visible { dismiss() }
        }
    }
    private var checkingLatestPricing: String { locale.pick("正在确认最新定价…", "Checking the latest pricing…") }
    private var teamSizeError: String? {
        guard teamTouched, subtype == .guided, preview?.productType != 2, (Int(team) ?? 0) <= 0 else { return nil }
        return locale.pick("请填写大于 0 的成团人数", "Enter a group size greater than 0")
    }
    private func shown(_ yuan: String) -> String { LocaleDisplay.yuanAmounts(in: yuan, locale: locale) }
    private func feeLine(price: Decimal, rate: Decimal?) -> (fee: String, takeHome: String)? {
        guard let value = TopicPricingXcx.fee(price: price, rate: rate) else { return nil }
        let percent = NSDecimalNumber(decimal: value.percent).stringValue
        return (shown(PricingPageMoney.amount(value.fee)) + "（" + percent + "%）", shown(PricingPageMoney.amount(value.takeHome)))
    }
    /// MP sliderMax also includes ceil(start × 1.5) (index.js). `TopicPricingXcx.sliderMax` does not take the current price.
    private func sliderCeiling(_ preview: PublisherPricingPreview, floorValue: Int) -> Int {
        let base = TopicPricingXcx.sliderMax(floor: preview.minimum, reference: preview.reference)
        let start = Decimal(string: price) ?? Decimal(floorValue)
        var scaled = start * Decimal(string: "1.5")!
        var lifted = Decimal()
        NSDecimalRound(&lifted, &scaled, 0, .up)
        return max(base, NSDecimalNumber(decimal: lifted).intValue, floorValue + 1)
    }
    private func lineupName(_ row: PublisherLineup) -> String {
        partnerNames[row.id] ?? (row.type == "club" ? text("publisherPricing.partnerClub") : text("publisherPricing.hostingMerchant"))
    }
    private func ticketTitle(_ field: TopicPricingPerTicketField, index: Int) -> String {
        let trimmed = field.ticketName.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty || trimmed == "#\(field.id)" { return locale.pick("票种 \(index + 1)", "Ticket \(index + 1)") }
        return trimmed
    }
    private func ticketPriceBinding(_ id: Int) -> Binding<String> {
        Binding(get: { ticketFields.first { $0.id == id }?.priceText ?? "" }, set: { newValue in
            guard let index = ticketFields.firstIndex(where: { $0.id == id }) else { return }
            ticketFields[index].priceText = newValue
            submitError = ""
        })
    }
    /// MP ticketPriceError: empty, not a price, not whole yuan, then below the floor.
    private func ticketPriceIssue(_ raw: String, floor: Decimal) -> String? {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty { return locale.pick("请填写终价", "Enter a final price") }
        guard let value = Decimal(string: trimmed, locale: Locale(identifier: "en_US_POSIX")), !value.isNaN, value >= 0 else {
            return locale.pick("请填写正确的价格", "Enter a valid price")
        }
        if trimmed.range(of: #"^\d+(\.0{1,2})?$"#, options: .regularExpression) == nil {
            return locale.pick("须为整数元，不能有小数", "Whole yuan only, no decimals")
        }
        if value < floor {
            return String(format: text("topicPricing.belowFloor.amount %@"), locale: locale, arguments: [shown(PricingPageMoney.amount(floor))])
        }
        return nil
    }
    private func canSubmit(_ preview: PublisherPricingPreview) -> Bool {
        guard !floorStale, preview.canConfirm != false, selfPriceErrorText(preview) == nil else { return false }
        if preview.productType != 2, subtype == .guided, (Int(team) ?? 0) <= 0 { return false }
        if ticketFields.count > 1 { return ticketFields.allSatisfy { ticketPriceIssue($0.priceText, floor: preview.minimum) == nil } }
        guard let value = Decimal(string: price) else { return false }
        return value >= preview.minimum
    }
    /// MP onConfirmDisabledTap. Field problems stay on the field; a phase or priced block is the 终价确认失败 line.
    private func explainDisabled(_ preview: PublisherPricingPreview) {
        if priceConfirmed || preview.priced == true {
            submitError = text("publisherPricing.priceConfirmed"); return
        }
        if floorStale {
            noticeToast = locale.pick("正在按新成本重算最低价", "Recalculating the minimum from the new cost"); return
        }
        if selfPriceErrorText(preview) != nil { submitError = ""; return }
        if preview.productType != 2, subtype == .guided, (Int(team) ?? 0) <= 0 {
            teamTouched = true; submitError = ""; return
        }
        if ticketFields.count > 1, ticketFields.contains(where: { ticketPriceIssue($0.priceText, floor: preview.minimum) != nil }) {
            submitError = ""; return
        }
        if preview.canConfirm == false { submitError = text("publisherPricing.notInPricingPhase") }
    }
    private func markFloorStale() {
        floorStale = true
        review = nil
        submitError = ""
        let stamp = UUID()
        recalcStamp = stamp
        guard (try? previewInput()) != nil else { return }
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 600_000_000)
            guard recalcStamp == stamp, visible, phase == .active else { return }
            beginLoad()
        }
    }
    private func resetEntry() {
        teamTouched = false; priceTouched = false; priceConfirmed = false; floorStale = false
        submitError = ""; pendingRows = []; noticeToast = nil; recalcStamp = UUID()
    }
    private func applyLoadedPrice(_ value: PublisherPricingPreview) {
        let floorStart = TopicPricingXcx.initialPrice(floor: value.minimum)
        let floorDecimal = Decimal(floorStart)
        if priceTouched, let kept = Decimal(string: price), kept >= floorDecimal { return }
        if let current = value.currentPrice, current >= floorDecimal {
            price = PricingPageMoney.decimal(current)
        } else {
            price = String(floorStart)
        }
    }
    private func pendingMoney(_ value: PlayWireValue) -> String {
        if case .null = value { return "" }
        if let number = value.double { return PricingPageMoney.amount(Decimal(number)) }
        if let text = value.text, !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { return PricingPageMoney.amount(text) }
        return ""
    }
    private func isPreviewCurrent(_ stamp: UUID, _ session: PublishingSession, _ key: [String]) -> Bool {
        visible && phase == .active && generation == stamp && client.session == session && coordinator.currentSession == session && previewKey == key
    }
}
@MainActor struct PublisherPartnerView: View {
    let topicID: Int; let row: PublisherLineup; let client: PublisherLifecycleHTTP
    @State private var result: PublisherPartnerInspection?
    @State private var message = ""
    @State private var loading = true
    @State private var failed = false
    @State private var generation = UUID()
    @State private var resultKey: ReadKey?
    @Environment(\.scenePhase) private var phase
    @Environment(\.locale) private var locale
    private struct ReadKey: Equatable {
        let client: ObjectIdentifier
        let session: PublishingSession?
        let topicID: Int
        let row: PublisherLineup
        let active: Bool
    }
    private var readKey: ReadKey {
        .init(client: ObjectIdentifier(client), session: client.session, topicID: topicID, row: row, active: phase == .active)
    }
    private var isClub: Bool { row.type == "club" }
    @Environment(\.topicLineupClubDestination) private var clubDestination
    @Environment(\.topicLineupMerchantDestination) private var merchantDestination
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        List {
            if topicID <= 0 || row.partnerID <= 0 || !["club", "merchant"].contains(row.type) {
                // Source invalid-link state.
                // MP cy-empty 合作链接已失效 with cta 返回上一页 (partner/index.wxml:7-8).
                VStack(alignment: .leading, spacing: 4) {
                    Text(text("publisherPricing.thisPartnerLinkIsNoLonger")).font(.headline).accessibilityAddTraits(.isHeader)
                }.accessibilityIdentifier("publisher.partner.invalid")
                Button { dismiss() } label: { Text(text("publisherPricing.goBack")) }
                    .buttonStyle(.cy(.secondary))
                    .accessibilityIdentifier("publisher.partner.invalid.back")
            } else {
                Section {
                    // pages/topic/pricing/partner/index phase (TopicPricingXcx.partnerPreviewPhase).
                    let scopedResult = resultKey == readKey ? result : nil
                    switch TopicPricingXcx.partnerPreviewPhase(loading: loading, inspection: scopedResult, failed: resultKey == readKey && failed) {
                    // MP skeleton loading-label 合作信息加载中 (partner/index.wxml:21), shown as words (P10).
                    case .loading:
                        CYSkeleton(variant: .detail, label: "publisherPricing.loadingPartnerInformation")
                            .listRowBackground(Color.clear)
                    case .error:
                        // MP cy-error 合作信息加载失败 (partner/index.wxml:9).
                        // PC-B-5-1: the error state offers recovery (MP 重新加载), not a dead end.
                        // ds-consistency r3 run 69: the kit section failure look.
                        CYSectionFailure {
                            Text(text("publisherPricing.partnerInfoFailed")).accessibilityIdentifier("publisher.partner.error")
                        } actions: {
                            Button { Task { await load(readKey) } } label: { Text("topic.retry") }
                                .accessibilityIdentifier("publisher.partner.retry")
                        }
                    case .unknown:
                        Text(verbatim: TopicPricingXcx.unknownMoney).foregroundStyle(.secondary)
                            .accessibilityIdentifier("publisher.partner.unknown")
                    case .empty(let inspection), .ready(let inspection):
                        let profile = inspection.profile.object ?? [:]
                        let name = trimmed(profile["name"]?.text)
                        let description = trimmed(profile["description"]?.text)
                        let rows = profileRows(profile)
                        if name.isEmpty && description.isEmpty && rows.isEmpty {
                            // MP cy-empty 缺少合作方信息 with cta 返回上一页 (partner/index.wxml:22-23): no name and no detail items.
                            Text(text("publisherPricing.partnerDetailsMissing")).font(.headline)
                                .accessibilityIdentifier("publisher.partner.missing")
                            Button { dismiss() } label: { Text(text("publisherPricing.goBack")) }
                                .buttonStyle(.cy(.secondary))
                                .accessibilityIdentifier("publisher.partner.missing.back")
                        } else {
                            // MP pr-name-row only when there is a name: name with 查看 beside it, before the profile rows (partner/index.wxml:25-32).
                            if !name.isEmpty { partnerNameRow(name) }
                            if !description.isEmpty { Text(description).foregroundStyle(.secondary) }
                            if description.isEmpty && rows.isEmpty { Text(text("publisherPricing.noProfileYet")).foregroundStyle(.secondary) }
                            ForEach(rows, id: \.0) { key, value in
                                // MP onDetailTap: the address opens the map only when the profile has latitude and longitude.
                                if key == text("publisherPricing.address"), let url = partnerMapURL(profile) {
                                    Link(destination: url) { LabeledContent(key, value: value) }
                                        .accessibilityHint(Text("accountCollection.coupon.openInMaps"))
                                        .accessibilityIdentifier("publisher.partner.address")
                                } else {
                                    LabeledContent(key, value: value)
                                }
                            }
                        }
                    }
                } header: { Text(isClub ? text("publisherPricing.partnerClub") : text("publisherPricing.hostingMerchant")) }
                if resultKey == readKey, let terms = result?.terms {
                    Section {
                        LabeledContent(text("publisherPricing.settlement"), value: terms.mode == 1 ? text("publisherPricing.revenueShare") : terms.mode == 2 ? text("publisherPricing.fixed") : text("publisherPricing.referral"))
                        // MP `shareRate || 0` paints 0%. A real 0 stays 0.
                        if terms.mode == 1 {
                            // MP `shareRate || 0`.
                            let raw = terms.shareRate?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
                            LabeledContent(text("publisherPricing.share"), value: (raw.isEmpty ? "0" : raw) + "%")
                        }
                        if terms.mode == 2 {
                            LabeledContent(text("publisherPricing.fixedFee"), value: LocaleDisplay.yuanAmounts(in: PricingPageMoney.amount(terms.fixedFee), locale: locale) + text("publisherPricing.perPerson"))
                        }
                        LabeledContent(text("publisherPricing.locked"), value: text("publisherPricing.whenSalesOpen"))
                    } header: { Text(text("publisherPricing.partnershipTerms")) } footer: {
                        // MP termsFootnote (partner/index.js).
                        Text(verbatim: partnerTermsFootnote(terms.mode))
                    }
                }
            }
            if resultKey == readKey, !message.isEmpty { Text(message) }
        }
        .listStyle(.insetGrouped)
        .accessibilityIdentifier("publisher.partner")
        // PC-B-5-3: title once, inline by the bar.
        .cyPageTitle(verbatim: isClub ? text("publisherPricing.partnerClub") : text("publisherPricing.hostingMerchant"))
        .cyPushedChrome(domain: .merchant)
        .task(id: readKey) { await load(readKey) }
        .onDisappear { retire() }
    }
    private func retire() {
        generation = UUID(); result = nil; message = ""; resultKey = nil; failed = false; loading = false
    }
    /// R7-PC-B5-2 (r1 PC-B-5-2): MP 查看 opens the club detail / merchant home; without a destination the name stands alone.
    @ViewBuilder private func partnerNameRow(_ name: String) -> some View {
        if isClub, let clubDestination {
            NavigationLink { clubDestination(row.partnerID) } label: {
                LabeledContent { Text("publisherPricing.viewPartner") } label: { Text(verbatim: name).font(.headline) }
            }
            .accessibilityLabel(Text(verbatim: locale.pick("查看\(name)完整主页", "View \(name)'s full profile")))
            .accessibilityIdentifier("publisher.partner.view")
        } else if !isClub, let merchantDestination {
            NavigationLink { merchantDestination(row.partnerID) } label: {
                LabeledContent { Text("publisherPricing.viewPartner") } label: { Text(verbatim: name).font(.headline) }
            }
            .accessibilityLabel(Text(verbatim: locale.pick("查看\(name)完整主页", "View \(name)'s full profile")))
            .accessibilityIdentifier("publisher.partner.view")
        } else {
            Text(verbatim: name).font(.headline)
        }
    }
    private func load(_ key: ReadKey) async {
        guard !Task.isCancelled else { return }
        retire()
        guard key == readKey, key.active, key.session != nil, key.topicID > 0, key.row.partnerID > 0 else { return }
        let stamp = generation
        loading = true
        do {
            let value = try await client.partner(topicID: key.topicID, type: key.row.type, id: key.row.partnerID)
            guard !Task.isCancelled, generation == stamp, key == readKey else { return }
            result = value; resultKey = key; failed = false; loading = false
        } catch {
            guard !Task.isCancelled, generation == stamp, key == readKey else { return }
            failed = true; message = PublisherLifecycleCopy.error(error, zh: zh); resultKey = key; loading = false
        }
    }
    /// Source profile rows; values may be strings, numbers, arrays or objects (flattened by name/title/label).
    private func profileRows(_ profile: [String: ProjectEditJSON]) -> [(String, String)] {
        func flat(_ value: ProjectEditJSON?) -> String? {
            guard let value else { return nil }
            if case .number(let number) = value { return NSDecimalNumber(decimal: number).stringValue }
            if let array = value.array { let parts = array.compactMap { flat($0) }; return parts.isEmpty ? nil : parts.joined(separator: " · ") }
            if let object = value.object { return ["name", "title", "label", "address", "categoryName"].lazy.compactMap { object[$0]?.text }.first }
            guard let text = value.text?.trimmingCharacters(in: .whitespacesAndNewlines), !text.isEmpty, text != "null" else { return nil }
            return text
        }
        var rows: [(String, String)] = []
        func add(_ label: String, _ value: String?) { if let value { rows.append((label, value)) } }
        if isClub {
            add(text("publisherPricing.leader"), flat(profile["leaderName"]))
            add(text("publisherPricing.city"), flat(profile["city"]) ?? flat(profile["address"]))
            add(text("publisherPricing.clubType"), flat(profile["clubType"]))
            add(text("publisherPricing.members"), flat(profile["memberCount"]).map { $0 + text("publisherPricing.people") })
            add(text("publisherPricing.level"), flat(profile["levelText"]))
        } else {
            add(text("publisherPricing.category"), flat(profile["sysCategoryList"]))
            add(text("publisherPricing.capacity"), flat(profile["capacity"]).map { $0 + text("publisherPricing.people") })
            add(text("publisherPricing.suitableRoutes"), flat(profile["suitActivityTypes"]))
            add(text("publisherPricing.availableTimes"), flat(profile["availableTime"]))
            if let charge = profile["chargeType"], charge != .null {
                add(text("publisherPricing.charging"), flat(charge) == "1" ? text("publisherPricing.paidHosting") : text("publisherPricing.freeHosting"))
            }
            add(text("publisherPricing.partnershipNeeds"), flat(profile["demand"]))
            add(text("publisherPricing.openingHours"), flat(profile["businessTime"]))
            add(text("publisherPricing.address"), flat(profile["address"]))
        }
        return rows
    }
    /// MP wx.openLocation: both coordinates must be present. 0 is treated as missing (`!latitude`).
    private func partnerMapURL(_ profile: [String: ProjectEditJSON]) -> URL? {
        func number(_ key: String) -> Double? {
            let value = profile[key]
            if case .number(let decimal)? = value {
                let parsed = NSDecimalNumber(decimal: decimal).doubleValue
                return parsed.isFinite ? parsed : nil
            }
            if let text = value?.text, let parsed = Double(text), parsed.isFinite { return parsed }
            return nil
        }
        guard let latitude = number("latitude"), let longitude = number("longitude"), latitude != 0, longitude != 0 else { return nil }
        var components = URLComponents(string: "https://maps.apple.com/")
        components?.queryItems = [URLQueryItem(name: "ll", value: "\(latitude),\(longitude)")]
        return components?.url
    }
    private func partnerTermsFootnote(_ mode: Int) -> String {
        switch mode {
        case 1: return locale.pick("开售后条款锁定，按实际票款分成结算", text("publisherPricing.termsFreezeWhenSalesOpenSettlement"))
        case 2: return locale.pick("开售后条款锁定，按实际核销人数结算", text("publisherPricing.termsFreezeWhenSalesOpenSettlement44"))
        default: return locale.pick("开售后阵容锁定，引流型合作不产生现金分成", text("publisherPricing.theLineupFreezesWhenSalesOpen"))
        }
    }
    private func trimmed(_ value: String?) -> String {
        let text = (value ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        return text == "null" ? "" : text
    }
    private var zh: Bool { locale.language.languageCode?.identifier == "zh" }
    private func text(_ key: String) -> String { appLocalized(String.LocalizationValue(key), locale: locale) }
}
@MainActor struct PublisherCancellationView: View {
    let resource: PublishedResource; let coordinator: PublisherLifecycleCoordinator
    @State private var reason = ""; @State private var review: PublisherLifecycleReview?
    @State private var message = ""; @State private var busy = false
    @State private var generation = UUID()
    @State private var visible = false
    @State private var messageSession: PublishingSession?
    @Environment(\.locale) private var locale
    @Environment(\.scenePhase) private var phase
    private var zh: Bool { locale.language.languageCode?.identifier == "zh" }
    var body: some View {
        Form {
            Text(zh ? "主办方取消并退款，无法撤销。原因将展示给玩家。" : "Organizer cancellation and refunds are irreversible. The reason is shown to players.")
            TextField(zh ? "取消原因" : "Cancellation reason", text: $reason, axis: .vertical).accessibilityIdentifier("publisher.cancelReason")
            Button { beginPrepare() } label: { Text(verbatim: zh ? "查看退款影响" : "Preview refund impact") }
                .buttonStyle(.cy(.secondary))
                .disabled(busy || reason.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty).accessibilityIdentifier("publisher.refundPreview")
            if let review, review.session == coordinator.currentSession, review.action == currentAction, let count = review.paidPlayers {
                Text(zh ? "将给 \(count) 位已付款玩家全额退款。" : "Full refunds will be issued to \(count) paid players.").accessibilityIdentifier("publisher.paidPlayers")
                Text(resource.kind == .topic ? (zh ? "主题停售，名下场次一并取消；已核销票不自动退款。" : "Topic sales stop and its sessions are canceled; redeemed tickets are not automatically refunded.") : (zh ? "活动下架，玩家无法报名或进入。" : "The activity is removed from sale; players cannot register or enter."))
                Text(reason)
                Button(zh ? "确认取消并退款" : "Confirm cancellation and refunds", role: .destructive) { beginConfirm(review) }.disabled(busy).accessibilityIdentifier("publisher.confirmRefund")
            }
            if messageSession == coordinator.currentSession { Text(message) }
        }
        .navigationTitle(Text(verbatim: zh ? "取消并退款" : "Cancel and refund"))
        .navigationBarTitleDisplayMode(.inline)
        .onAppear { visible = true }
        .onChange(of: reason) { _, _ in clear() }
        .onChange(of: resource) { _, _ in clear() }
        .onChange(of: coordinator.currentSession) { _, _ in clear() }
        .onDisappear { visible = false; clear() }
        .onChange(of: phase) { _, value in if value != .active { clear() } }
        .cyDomainScreen(.merchant)
    }
    private var currentAction: PublisherLifecycleAction { .cancel(resource, reason: reason, scope: nil) }
    private func clear() {
        generation = UUID(); review = nil; message = ""; messageSession = nil
        busy = false; coordinator.invalidate()
    }
    private func isCurrent(_ stamp: UUID, _ session: PublishingSession, _ action: PublisherLifecycleAction) -> Bool {
        visible && phase == .active && generation == stamp && coordinator.currentSession == session && currentAction == action
    }
    private func beginPrepare() {
        guard visible, phase == .active, !busy, let session = coordinator.currentSession else { return }
        let stamp = UUID(), action = currentAction
        generation = stamp; busy = true; review = nil; message = ""; messageSession = nil
        Task {
            guard isCurrent(stamp, session, action), !Task.isCancelled else { return }
            defer { if isCurrent(stamp, session, action) { busy = false } }
            do {
                let value = try await coordinator.prepare(action)
                guard isCurrent(stamp, session, action), !Task.isCancelled,
                      value.session == session, value.action == action else { return }
                review = value
            } catch {
                guard isCurrent(stamp, session, action), !Task.isCancelled else { return }
                message = PublisherLifecycleCopy.error(error, zh: zh); messageSession = session
            }
        }
    }
    private func beginConfirm(_ value: PublisherLifecycleReview) {
        guard visible, phase == .active, !busy, let session = coordinator.currentSession,
              value.session == session, value.action == currentAction, review == value else { return }
        let stamp = generation, action = currentAction
        busy = true
        Task {
            guard isCurrent(stamp, session, action), !Task.isCancelled else { return }
            defer { if isCurrent(stamp, session, action) { busy = false } }
            let outcome = await coordinator.confirm(value, consequentialApproval: true)
            guard isCurrent(stamp, session, action), !Task.isCancelled else { return }
            message = PublisherLifecycleCopy.outcome(outcome, zh: zh); messageSession = session; review = nil
        }
    }
}
/// Use for selected eligible club or current topic beta action. No arbitrary identity editor.
@MainActor struct PublisherOwnershipReviewView: View {
    let action: PublisherLifecycleAction; let coordinator: PublisherLifecycleCoordinator
    /// Name from the host's club picker; the MP names the club, never its id.
    var clubName: String? = nil
    @State private var review: PublisherLifecycleReview?; @State private var message = ""; @State private var busy = false
    @State private var generation = UUID()
    @State private var visible = false
    @State private var messageSession: PublishingSession?
    @Environment(\.locale) private var locale
    @Environment(\.scenePhase) private var phase
    private var zh: Bool { locale.language.languageCode?.identifier == "zh" }
    var body: some View {
        Form {
            if case .transfer(_, let club) = action {
                LabeledContent(zh ? "承接俱乐部" : "Receiving club") {
                    Text(verbatim: clubName ?? (zh ? "俱乐部 \(club)" : "Club \(club)"))
                }
                Text(zh ? "为俱乐部复制新草稿，原主题下架；发起人保留内容所有权，俱乐部只能组织带队。" : "Create a new club draft and take the original topic offline. The initiator retains content ownership; the club organizes only.")
            } else { Text(zh ? "永久移除 Beta 标识，无法撤销。" : "Permanently remove the Beta designation. This cannot be undone.") }
            Button(zh ? "刷新并审阅" : "Refresh and review") { beginPrepare() }.disabled(busy)
            if let review, review.session == coordinator.currentSession, review.action == action {
                Button(zh ? "确认此操作" : "Confirm this action", role: .destructive) { beginConfirm(review) }.disabled(busy).accessibilityIdentifier("publisher.confirmOwnership")
            }
            if messageSession == coordinator.currentSession { Text(message) }
        }.onAppear { visible = true }
        .onDisappear { visible = false; clear() }
        .onChange(of: action) { _, _ in clear() }
        .onChange(of: coordinator.currentSession) { _, _ in clear() }
        .onChange(of: phase) { _, value in if value != .active { clear() } }
        .cyDomainScreen(.merchant)
    }
    private func clear() {
        generation = UUID(); review = nil; message = ""; messageSession = nil
        busy = false; coordinator.invalidate()
    }
    private func isCurrent(_ stamp: UUID, _ session: PublishingSession, _ capturedAction: PublisherLifecycleAction) -> Bool {
        visible && phase == .active && generation == stamp && coordinator.currentSession == session && action == capturedAction
    }
    private func beginPrepare() {
        guard visible, phase == .active, !busy, let session = coordinator.currentSession else { return }
        let stamp = UUID(), capturedAction = action
        generation = stamp; busy = true; review = nil; message = ""; messageSession = nil
        Task {
            guard isCurrent(stamp, session, capturedAction), !Task.isCancelled else { return }
            defer { if isCurrent(stamp, session, capturedAction) { busy = false } }
            do {
                let value = try await coordinator.prepare(capturedAction)
                guard isCurrent(stamp, session, capturedAction), !Task.isCancelled,
                      value.session == session, value.action == capturedAction else { return }
                review = value
            } catch {
                guard isCurrent(stamp, session, capturedAction), !Task.isCancelled else { return }
                message = PublisherLifecycleCopy.error(error, zh: zh); messageSession = session
            }
        }
    }
    private func beginConfirm(_ value: PublisherLifecycleReview) {
        guard visible, phase == .active, !busy, let session = coordinator.currentSession,
              value.session == session, value.action == action, review == value else { return }
        let stamp = generation, capturedAction = action
        busy = true
        Task {
            guard isCurrent(stamp, session, capturedAction), !Task.isCancelled else { return }
            defer { if isCurrent(stamp, session, capturedAction) { busy = false } }
            let result = await coordinator.confirm(value, consequentialApproval: true)
            guard isCurrent(stamp, session, capturedAction), !Task.isCancelled else { return }
            message = PublisherLifecycleCopy.outcome(result, zh: zh); messageSession = session; review = nil
        }
    }
}
@MainActor struct PublisherXPBudgetSection: View {
    let topicID: Int; let client: PublisherLifecycleHTTP
    @State private var budget: PublisherXPBudget?; @State private var failed = false; @State private var attempt = 0
    @Environment(\.locale) private var locale
    private var zh: Bool { locale.language.languageCode?.identifier == "zh" }
    var body: some View {
        Section {
            if let budget {
                LabeledContent {
                    Text(verbatim: "\(budget.totalXP.map(String.init) ?? "—") / \(budget.budget.map(String.init) ?? "—")").monospacedDigit()
                        .accessibilityLabel(xpUsedSpoken(budget))
                } label: { Text(verbatim: zh ? "已用 / 上限" : "Used / limit") }
                LabeledContent {
                    Text(verbatim: budget.remain.map(String.init) ?? "—").monospacedDigit()
                } label: { Text(verbatim: zh ? "通关奖励" : "Completion reward") }
                if let over = budget.over {
                    Text(verbatim: PublisherXPBudgetSection.overLine(over: over, by: budget.overBy, zh: zh))
                        .foregroundStyle(over ? AnyShapeStyle(CYColor.dangerText) : AnyShapeStyle(.secondary))
                }
                ForEach(Array(budget.nodes.enumerated()), id: \.element.id) { index, node in
                    LabeledContent {
                        Text(verbatim: node.xp.map(String.init) ?? "—").monospacedDigit()
                    } label: { Text(verbatim: PublisherXPBudgetSection.nodeName(node.name, index: index, zh: zh)) }
                }
            } else if failed {
                Text(verbatim: zh ? "经验值暂时读不到。" : "Couldn't load XP.").foregroundStyle(.secondary)
                Button { failed = false; attempt += 1 } label: { Text(verbatim: zh ? "重试" : "Try again") }
                    .buttonStyle(.cy(.link, fullWidth: false))
                    .accessibilityIdentifier("publisher.xpBudget.retry")
            } else {
                Text(verbatim: zh ? "正在读取经验值…" : "Loading XP…").foregroundStyle(.secondary)
            }
        } header: {
            Text(verbatim: zh ? "经验值" : "XP")
        }
        .accessibilityIdentifier("publisher.xpBudget")
        .task(id: [topicID, attempt]) {
            do { budget = try await client.budget(topicID: topicID); failed = false } catch { budget = nil; failed = true }
        }
    }
    /// G6-a11y: "120 of 300" instead of "120 slash 300"; an unknown side reads as unknown, not a dash.
    private func xpUsedSpoken(_ budget: PublisherXPBudget) -> Text {
        if let used = budget.totalXP, let limit = budget.budget { return Text("a11y.value.ofTotal \(used) \(limit)") }
        let used = budget.totalXP.map(String.init) ?? "—", limit = budget.budget.map(String.init) ?? "—"
        return PageTemplateVoiceOver.spoken("\(used) / \(limit)", locale: locale)
    }
    /// A node without a name reads as its position (地点 2 / Stop 2), never its server id.
    static func nodeName(_ name: String?, index: Int, zh: Bool) -> String {
        let trimmed = (name ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmed.isEmpty { return trimmed }
        return zh ? "地点 \(index + 1)" : "Stop \(index + 1)"
    }
    static func overLine(over: Bool, by: Int?, zh: Bool) -> String {
        guard over else { return zh ? "未超出经验上限" : "Within the XP limit" }
        guard let by, by > 0 else { return zh ? "超出经验上限" : "Over the XP limit" }
        return zh ? "超出经验上限 \(by)" : "Over the XP limit by \(by)"
    }
}
enum PublisherLifecycleCopy {
    static func error(_ error: Error, zh: Bool) -> String {
        if case PublisherLifecycleError.rejected(let message) = error, !message.isEmpty { return message }
        return zh ? "未能核实信息，操作未提交。请刷新；真实操作尚未启用。" : "Information could not be verified. No operation submitted. Refresh; live actions remain disabled."
    }
    static func outcome(_ outcome: PublisherLifecycleOutcome, zh: Bool) -> String {
        switch outcome {
        case .acknowledged(let message, let id): return (message ?? (zh ? "服务器已接收，请刷新核实。" : "Server acknowledged; refresh to verify.")) + (id.map { " #\($0)" } ?? "")
        case .rejected(let message): return message
        case .notSent: return zh ? "未发送。授权关闭或审阅已过期。" : "Not sent. Authorization is disabled or review expired."
        case .unknown: return zh ? "结果未知。请核对服务器状态，勿重复提交。" : "Outcome unknown. Check server state; do not resubmit."
        }
    }
}

private struct PricingPendingRow: Identifiable, Equatable {
    let id: String
    let name: String
    let money: String
    let reason: String
}

/// `money.wxs` `amount` / `decimal` at chengyin `de13d8e3`. Whole yuan has no decimals; a nonzero hundredth keeps two.
/// Empty or non-numeric money is `¥0` (D-119), never an em dash.
private enum PricingPageMoney {
    static func amount(_ value: Decimal) -> String { "¥" + decimal(value) }
    static func amount(_ raw: String?) -> String { "¥" + decimal(raw: raw) }
    static func decimal(_ value: Decimal) -> String {
        var scaled = value * 100
        var rounded = Decimal()
        NSDecimalRound(&rounded, &scaled, 0, .plain)
        if rounded == 0 { return "0" }
        let negative = rounded < 0
        if negative { rounded = -rounded }
        let cents = NSDecimalNumber(decimal: rounded).int64Value
        let body: String
        if cents % 100 == 0 {
            body = String(cents / 100)
        } else if cents % 10 == 0 {
            body = "\(cents / 100).\(cents % 100 / 10)"
        } else {
            let fraction = cents % 100
            body = "\(cents / 100).\(fraction < 10 ? "0" : "")\(fraction)"
        }
        return (negative ? "-" : "") + body
    }
    static func decimal(raw: String?) -> String {
        let trimmed = raw?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        guard !trimmed.isEmpty, let value = Decimal(string: trimmed, locale: Locale(identifier: "en_US_POSIX")), !value.isNaN else { return "0" }
        return decimal(value)
    }
}

private struct PricingChapterProjectDestinationKey: EnvironmentKey { static let defaultValue: ((Int) -> AnyView)? = nil }
extension EnvironmentValues {
    /// Merchant 承接 page (`pages/topic/merchantinfo?topicId=`) for chapter-supply lineup rows. Nil keeps the partner page.
    var pricingChapterProjectDestination: ((Int) -> AnyView)? {
        get { self[PricingChapterProjectDestinationKey.self] }
        set { self[PricingChapterProjectDestinationKey.self] = newValue }
    }
}
