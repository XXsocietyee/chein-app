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
            // vf 12-11: MP `.pg-card` margin-bottom 20rpx between cards (pages/topic/pricing/index.wxss).
            LazyVStack(alignment: .leading, spacing: vfPricingRpx(20)) {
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
                            // vf 12-11: MP `cy-tabs variant="chip"`: separate pills 16rpx apart, the selected one solid.
                            HStack(spacing: vfPricingRpx(16)) {
                                CYFilterChip(verbatim: text("publisherPricing.guided"), systemImage: "",
                                             isSelected: subtype == .guided) { subtype = .guided }
                                CYFilterChip(verbatim: text("publisherPricing.selfGuided"), systemImage: "",
                                             isSelected: subtype == .selfPlay) { subtype = .selfPlay }
                                Spacer(minLength: 0)
                            }
                            .padding(.horizontal, CYDS.Space.pageX)
                            .accessibilityElement(children: .contain)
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
        // vf 12-11: MP `.pg-actions` is a sticky bottom bar on the flat page colour (note, inline error, one primary).
        .safeAreaInset(edge: .bottom, spacing: 0) {
            if let footer = footerPreview {
                CYFooterBar(showsDivider: false) { confirmCard(footer) }
            }
        }
        .background(CYDS.Tone.bg.ignoresSafeArea())
        .cyToast(verbatimMessage: $successToast, tone: .success)
        // pp7 (Liquid Dark tier 1): the reviewed final price is confirmed in a floating dialog, not an inline card.
        .cyFloatingDialog(isPresented: reviewPresented, dismissible: !busy) {
            if let review {
                CYRevolutConfirmModal(
                    title: text("publisherPricing.review"),
                    message: text("publisherPricing.salesOpenAtThisPriceAnd") + "\n" + shown(PricingPageMoney.amount(Decimal(string: price) ?? 0)),
                    primaryTitle: text("publisherPricing.confirmOpeningSales"),
                    secondaryTitle: text("action.cancel"),
                    isBusy: busy,
                    onPrimary: { beginConfirm(review) },
                    onSecondary: { if !busy { invalidate(keepPreview: true) } })
                .accessibilityIdentifier("publisher.confirmPrice")
            }
        }
        .cyToast(verbatimMessage: $noticeToast, tone: .warning)
        // Liquid Dark (std-refs 12-10): the price-confirmed note is the compact inset explainer ("Got it"), not a bare alert.
        .cyRevolutBottomInfoCard(
            isPresented: Binding(
                get: { paymentQualificationNote != nil },
                set: { shown in
                    // Only a real dismissal of this card. A false write while the note is already nil must not pop the page.
                    guard !shown, paymentQualificationNote != nil else { return }
                    paymentQualificationNote = nil
                    dismiss()
                }),
            title: text("publisherPricing.confirmedTitle"),
            message: paymentQualificationNote ?? "",
            confirmTitle: text("publisherPricing.gotIt")
        )
        // PC-B-4-7: the page title is drawn once, inline by the bar (no in-content hero header).
        .cyPageTitle(verbatim: text("publisherPricing.confirmFinalPrice"))
        .cyPushedChrome(domain: .merchant)
        .cyTransparentEdgeNav()
        .task(id: preview?.lineup.map(\.id) ?? []) { await loadPartnerNames() }
        // Mini-program pages/topic/pricing calls preview() in onLoad. Empty guided cost and team size are sent as null.
        .task { visible = true; if preview == nil, !busy { beginLoad() } }
        .onAppear { visible = true }
        .onChange(of: topicID) { _, _ in resetEntry(); invalidate() }
        .onChange(of: client.session) { _, _ in resetEntry(); invalidate() }
        // MP chooseType re-reads the preview right away (index.js chooseType), including an empty guided team.
        .onChange(of: subtype) { _, _ in
            invalidate()
            beginLoad()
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
            CYEmptyState(systemImage: "link", "mp.common.linkExpired",
                         actionTitle: "common.back", actionIdentifier: "publisher.pricing.empty.back",
                         action: { dismiss() })
                .padding(.horizontal, CYDS.Space.pageX)
                .accessibilityIdentifier("publisher.pricing.empty")
        case .error(let failure):
            // MP cy-error 定价信息加载失败, sub is the read error, retry 重试 (index.wxml).
            CYEmptyState(systemImage: "exclamationmark.triangle",
                         LocalizedStringKey(failure == .incomplete ? "publisherPricing.incomplete" : "publisherPricing.loadFailed"),
                         detailVerbatim: message.isEmpty ? nil : message,
                         messageIdentifier: "publisher.pricing.error",
                         actionTitle: "topic.retry", actionIdentifier: "publisher.pricing.retry",
                         action: { beginLoad() })
                .padding(.horizontal, CYDS.Space.pageX)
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

    /// MP `.pg-actions` content: shown once a preview for this session is on screen (not over the error or first skeleton).
    private var footerPreview: PublisherPricingPreview? {
        guard topicID > 0, let preview, resultSession == client.session else { return nil }
        if case .error = screen { return nil }
        return preview
    }

    private var leadCostSection: some View {
        // vf 12-11: MP 带队成本 `.pg-card`: title inside, the two fields side by side (`.pg-fields` gap 16rpx), then 重新计算地板.
        PricingMPCard("publisherPricing.leadCost") {
            // PC-B-4-5 (MP E24): each field keeps a standing label; a placeholder vanishes once typed.
            HStack(alignment: .top, spacing: vfPricingRpx(16)) {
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
            }
            Button { recalcStamp = UUID(); beginLoad() } label: { Text(verbatim: text("publisherPricing.recalculateFloor")) }
                .buttonStyle(.cy(.secondary, fullWidth: true))
                .disabled(busy)
                .accessibilityIdentifier("publisher.preview")
        }
    }

    @ViewBuilder
    private func previewSections(_ preview: PublisherPricingPreview) -> some View {
        // MP 最低价 card: not on free explore; the amount is money.wxs (whole yuan, otherwise one or two decimals, empty is ¥0).
        if preview.productType != 2 {
            // vf 12-11: MP `.pg-floor`: kicker 最低价 (caption, action colour) over the display amount (56rpx 700), 8rpx apart.
            PricingMPCard {
                VStack(alignment: .leading, spacing: CYDS.Space.x1) {
                    Text("publisherPricing.costFloor")
                        .cyText(.caption)
                        .foregroundStyle(CYDS.Tone.accent)
                    Text(verbatim: shown(PricingPageMoney.amount(preview.minimum)))
                        .cyText(.display, monospacedDigit: true)
                        .foregroundStyle(CYDS.Tone.text)
                        .contentTransition(.numericText())
                        .accessibilityIdentifier("publisher.floor")
                }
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
        // The confirm block is the sticky MP `.pg-actions` bar (`footerPreview`), not a card in the scroll.
    }

    private func finalPriceCard(_ preview: PublisherPricingPreview) -> some View {
        let floorValue = TopicPricingXcx.initialPrice(floor: preview.minimum)
        let offered = Decimal(string: price) ?? Decimal(floorValue)
        let start = offered >= Decimal(floorValue) ? offered : Decimal(floorValue)
        let maximum = TopicPricingXcx.sliderMax(floor: preview.minimum, reference: preview.reference, start: start)
        return PricingMPCard {
            // MP pg-price-row: the title and money.amount2(finalPrice). The slider is the only editor.
            // vf 12-11: `.pg-final` is section-title 36rpx 700 in the action colour.
            HStack(alignment: .firstTextBaseline) {
                Text(verbatim: finalPriceTitle(preview))
                    .cyText(.body, weight: .semibold)
                    .foregroundStyle(CYDS.Tone.text)
                Spacer()
                Text(verbatim: shown(PricingPageMoney.amount(offered)))
                    .cyText(.sectionTitle, weight: .bold, monospacedDigit: true)
                    .foregroundStyle(CYDS.Tone.accent)
                    .contentTransition(.numericText())
                    .accessibilityIdentifier("publisher.finalPrice")
            }
            // MP slider: activeColor --cy-color-action-primary-bg.
            Slider(value: Binding(get: { Double(price) ?? Double(floorValue) }, set: { priceTouched = true; price = String(Int($0.rounded())) }),
                   in: Double(floorValue)...Double(maximum), step: 1)
                .tint(CYDS.Tone.accent)
                .accessibilityLabel(Text(text("publisherPricing.finalPrice")))
                .accessibilityValue(Text(verbatim: shown(PricingPageMoney.amount(offered))))
            if preview.productType != 2 || preview.minimum > 0 {
                // MP `.pg-range`: caption, tertiary text.
                HStack {
                    Text(verbatim: text("publisherPricing.floorShort") + " " + shown(PricingPageMoney.amount(preview.minimum)))
                    Spacer()
                    Text(verbatim: appLocalized("pp7.pricing.highest \(shown(PricingPageMoney.amount(Decimal(maximum))))", locale: locale))
                }
                .cyText(.caption)
                .foregroundStyle(CYDS.Tone.text3)
            }
            // MP selfPriceError under the slider, 无人带 only.
            if let error = selfPriceErrorText(preview) {
                Text(verbatim: error)
                    .cyText(.caption)
                    .foregroundStyle(CYDS.Tone.danger)
                    .accessibilityIdentifier("publisher.selfPriceError")
            }
            feeBlock(price: offered, rate: preview.platformRate)
            referenceBlock(preview, price: offered)
        }
    }

    /// MP per-ticket 你的终价 (index.wxml): each ticket, its error, then its fee. The city reference sits under the list, without the delta line.
    private func perTicketCard(_ preview: PublisherPricingPreview) -> some View {
        PricingMPCard("publisherPricing.yourFinalPrice") {
            ForEach(Array(ticketFields.enumerated()), id: \.element.id) { index, field in
                let issue = ticketPriceIssue(field.priceText, floor: preview.minimum)
                VStack(alignment: .leading, spacing: CYDS.Space.x2) {
                    // MP pg-ticket: standing label + required star, the price input, and its red line under the field.
                    CYField(label: ticketTitle(field, index: index), placeholder: "0", text: ticketPriceBinding(field.id),
                            isRequired: true, errorText: issue)
                        .keyboardType(.numberPad)
                        .accessibilityIdentifier("publisher.ticketError.\(field.id)")
                    if let value = Decimal(string: field.priceText.trimmingCharacters(in: .whitespacesAndNewlines), locale: Locale(identifier: "en_US_POSIX")),
                       value > 0 {
                        feeBlock(price: value, rate: preview.platformRate)
                    }
                }
            }
            if let reference = preview.reference, reference > 0, let count = preview.sampleSize, count > 0 {
                let area = referenceArea(preview)
                // vf 12-11: MP `.pg-reference` box (surface-subtle, radius md, 20rpx padding, caption).
                Text("publisherPricing.reference \(area) \(PricingPageMoney.decimal(reference)) \(count)")
                    .cyText(.caption)
                    .foregroundStyle(CYDS.Tone.text2)
                    .modifier(PricingReferenceBox())
            }
        }
    }

    private var pendingCard: some View {
        PricingMPCard("topicPricing.pendingSettlement.title") {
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
            // vf 12-11: MP `.pg-fee`: caption rows 8rpx apart, label left / amount right; 预计到手 in primary text, 600.
            VStack(alignment: .leading, spacing: CYDS.Space.x1) {
                LabeledContent("topicPricing.platformFee") {
                    Text(verbatim: texts.fee)
                        .cyText(.caption, monospacedDigit: true)
                        .foregroundStyle(CYDS.Tone.text2)
                }
                .cyText(.caption)
                .foregroundStyle(CYDS.Tone.text2)
                .accessibilityIdentifier("publisher.platformFee")
                LabeledContent("topicPricing.takeHome") {
                    Text(verbatim: texts.takeHome)
                        .cyText(.caption, weight: .semibold, monospacedDigit: true)
                        .foregroundStyle(CYDS.Tone.text)
                }
                .cyText(.caption, weight: .semibold)
                .foregroundStyle(CYDS.Tone.text)
                .accessibilityIdentifier("publisher.takeHome")
            }
            .padding(.top, vfPricingRpx(4))
        }
    }

    @ViewBuilder
    private func referenceBlock(_ preview: PublisherPricingPreview, price: Decimal) -> some View {
        if let reference = preview.reference, reference > 0, let count = preview.sampleSize, count > 0 {
            let area = referenceArea(preview)
            // vf 12-11: MP `.pg-reference` box: caption text2, the delta line (`.pg-delta`) in the action colour.
            VStack(alignment: .leading, spacing: CYDS.Space.x1) {
                Text("publisherPricing.reference \(area) \(PricingPageMoney.decimal(reference)) \(count)")
                    .cyText(.caption)
                    .foregroundStyle(CYDS.Tone.text2)
                switch TopicPricingXcx.delta(price: price, reference: reference, sampleSize: count) {
                case .above(let percent)?:
                    Text("publisherPricing.aboveReference \(percent)")
                        .cyText(.caption)
                        .foregroundStyle(CYDS.Tone.accent)
                case .notAbove?:
                    Text(text("publisherPricing.notAboveTheLocalReferencePrice"))
                        .cyText(.caption)
                        .foregroundStyle(CYDS.Tone.accent)
                case nil:
                    EmptyView()
                }
            }
            .modifier(PricingReferenceBox())
        }
    }

    private func lineupCard(_ preview: PublisherPricingPreview) -> some View {
        PricingMPCard("publisherPricing.partnerLineup") {
            // vf 12-11: MP `.pg-lineup-row`: min-height 88rpx, 12rpx vertical padding, a hairline between rows (none after the last).
            VStack(alignment: .leading, spacing: 0) {
                ForEach(Array(preview.lineup.enumerated()), id: \.element.id) { index, row in
                    if index > 0 { Divider() }
                        NavigationLink {
                        // R7-PC-B4-7: a chapter-supply row (`chapterId`) opens the merchant 承接 page, like MP.
                        if PlayerLaunch.merchantCenterEnabled, TopicPricingXcx.opensChapterProject(row), let chapterProject = pricingChapterProjectDestination {
                            chapterProject(topicID)
                        } else {
                            PublisherPartnerView(topicID: topicID, row: row, client: client)
                        }
                    } label: {
                        HStack(spacing: vfPricingRpx(16)) {
                            VStack(alignment: .leading, spacing: CYDS.Space.x1) {
                                if let name = partnerNames[row.id] {
                                    Text(verbatim: name).cyText(.body, weight: .semibold).foregroundStyle(CYDS.Tone.text)
                                } else {
                                    Text(row.type == "club" ? text("publisherPricing.partnerClub") : text("publisherPricing.hostingMerchant"))
                                        .cyText(.body, weight: .semibold)
                                        .foregroundStyle(CYDS.Tone.text)
                                }
                                Text(verbatim: termsText(row))
                                    .cyText(.caption)
                                    .foregroundStyle(CYDS.Tone.text2)
                            }
                            Spacer(minLength: 0)
                            Image(systemName: "chevron.right")
                                .cyText(.caption, weight: .semibold)
                                .foregroundStyle(CYDS.Tone.text3)
                                .accessibilityHidden(true)
                        }
                        .padding(.vertical, vfPricingRpx(12))
                        .frame(maxWidth: .infinity, minHeight: vfPricingRpx(88), alignment: .leading)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(Text(verbatim: appLocalized("pp7.pricing.lineupTerms \(lineupName(row))", locale: locale)))
                }
            }
        }
    }

    /// vf 12-11: MP `.pg-actions` (index.wxml:103-110): note (caption text2), the 终价确认失败 inline error, then the one primary.
    private func confirmCard(_ preview: PublisherPricingPreview) -> some View {
        VStack(alignment: .leading, spacing: CYDS.Space.x2) {
            // R11-PC-B-2: MP index.wxml:104-105: priced → saleStatusText ?? 终价已确认; else a blocked free explore shows confirmBlockReason.
            if preview.priced == true {
                if let sale = pricingExtra.saleStatusText {
                    Text(verbatim: sale).cyText(.caption).foregroundStyle(CYDS.Tone.text2)
                } else {
                    Text("publisherPricing.priceConfirmed").cyText(.caption).foregroundStyle(CYDS.Tone.text2)
                }
            } else if preview.canConfirm == false {
                if preview.productType == 2 {
                    Text(verbatim: preview.confirmBlockReason ?? text("publisherPricing.notInPricingPhase"))
                        .cyText(.caption)
                        .foregroundStyle(CYDS.Tone.text2)
                        .accessibilityIdentifier("publisher.phaseBlocked")
                } else {
                    // MP index.wxml: non-free phase block is exactly 合作阵容锁定后可定价.
                    Text("publisherPricing.youCanSetThePriceOnce")
                        .cyText(.caption)
                        .foregroundStyle(CYDS.Tone.text2)
                        .accessibilityIdentifier("publisher.phaseBlocked")
                }
            }
            if !submitError.isEmpty {
                // MP cy-inline-error 终价确认失败, sub is the receipt, 重试 hidden once the phase itself blocks confirm.
                Text("publisherPricing.confirmFailed")
                    .cyText(.bodyCompact, weight: .semibold)
                    .foregroundStyle(CYDS.Tone.danger)
                    .accessibilityIdentifier("publisher.submitError")
                Text(verbatim: submitError)
                    .cyText(.caption)
                    .foregroundStyle(CYDS.Tone.danger)
                if preview.canConfirm != false, !priceConfirmed {
                    Button { beginPrepare() } label: { Text("topic.retry") }
                        .buttonStyle(.cy(.secondary, fullWidth: false))
                        .accessibilityIdentifier("publisher.pricing.confirmRetry")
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
                    .cyText(.caption)
                    .foregroundStyle(CYDS.Tone.text2)
                    .accessibilityIdentifier("publisher.confirmNotOpen")
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// The prepared review is shown only while it still matches this session and the form (was the inline review card).
    private var reviewPresented: Binding<Bool> {
        Binding(get: {
            guard let review else { return false }
            return review.session == client.session && review.action == currentAction
        }, set: { shown in
            if !shown, !busy, review != nil { invalidate(keepPreview: true) }
        })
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
        let exploring = preview?.productType == 2
        // Free explore confirms `guidedPrice` and omits lead cost and team size. The visible tab does not change that.
        return try PublisherPricingInput(topicID: topicID, subtype: exploring ? .guided : subtype, leadCost: Decimal(string: cost), teamSize: Int(team), scope: pricingScope,
                  ticketPrices: try ticketPriceRows(), freeExplore: exploring)
    }
    /// Preview ignores per-ticket finals, so a half-typed ticket price never blocks 重新计算.
    /// Free explore (`productType == 2`) omits lead cost and team size. Guided sends them, null when empty.
    private func previewInput() throws -> PublisherPricingInput {
        let exploring = preview?.productType == 2
        return try PublisherPricingInput(topicID: topicID, subtype: exploring ? .guided : subtype, leadCost: Decimal(string: cost), teamSize: Int(team), scope: pricingScope,
                  freeExplore: exploring)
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
                noticeToast = reply.message ?? text("pp7.pricing.saleStatusFailed")
            }
        }
        guard value.productType == 2 else { return }
        let reply = await service.fetchTopicPricingSettlementPending(topicID: topicID, scope: pricingScope)
        guard generation == stamp, !Task.isCancelled else { return }
        guard let rows = reply.data?.array else {
            noticeToast = reply.message ?? text("pp7.pricing.pendingFailed")
            return
        }
        pendingRows = rows.enumerated().compactMap { index, row in
            guard row["topicId"].tolerantInteger == topicID else { return nil }
            let name = row["activityName"].text?.trimmingCharacters(in: .whitespacesAndNewlines)
            let reason = row["reason"].text ?? ""
            return PricingPendingRow(id: row["activityId"].tolerantInteger.map(String.init) ?? "row-\(index)",
                                     name: (name?.isEmpty == false ? name! : text("parityB.shared.session")),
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
        if PublisherLifecycleOutcome.namesPaymentQualification(noteText) { paymentQualificationNote = noteText; return }
        successToast = noteText.isEmpty ? text("publisherPricing.confirmedAwaitingReview") : noteText
        // MP toast.success duration 2500, then goBack.
        Task {
            try? await Task.sleep(nanoseconds: 2_500_000_000)
            if visible { dismiss() }
        }
    }
    private var checkingLatestPricing: String { text("pp7.pricing.refreshing") }
    private var teamSizeError: String? {
        guard teamTouched, subtype == .guided, preview?.productType != 2, (Int(team) ?? 0) <= 0 else { return nil }
        return text("pp7.pricing.teamSizeError")
    }
    private func shown(_ yuan: String) -> String { LocaleDisplay.yuanAmounts(in: yuan, locale: locale) }
    private func feeLine(price: Decimal, rate: Decimal?) -> (fee: String, takeHome: String)? {
        guard let value = TopicPricingXcx.fee(price: price, rate: rate) else { return nil }
        let percent = NSDecimalNumber(decimal: value.percent).stringValue
        let fee = shown(PricingPageMoney.amount(value.fee))
        return (appLocalized("publisherPricing.feeWithRate \(fee) \(percent)", locale: locale), shown(PricingPageMoney.amount(value.takeHome)))
    }
    private func lineupName(_ row: PublisherLineup) -> String {
        partnerNames[row.id] ?? (row.type == "club" ? text("publisherPricing.partnerClub") : text("publisherPricing.hostingMerchant"))
    }
    private func ticketTitle(_ field: TopicPricingPerTicketField, index: Int) -> String {
        let trimmed = field.ticketName.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty || trimmed == "#\(field.id)" { return appLocalized("pp7.pricing.ticketNumber \(index + 1)", locale: locale) }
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
        if trimmed.isEmpty { return text("pp7.pricing.ticket.empty") }
        guard let value = Decimal(string: trimmed, locale: Locale(identifier: "en_US_POSIX")), !value.isNaN, value >= 0 else {
            return text("pp7.pricing.ticket.invalid")
        }
        if trimmed.range(of: #"^\d+(\.0{1,2})?$"#, options: .regularExpression) == nil {
            return text("pp7.pricing.ticket.wholeYuan")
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
            noticeToast = text("pp7.pricing.recalculating"); return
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
        // vf 12-11: MP pages/topic/pricing/partner (pr-settings.wxss): flat merchant page, white `.pr-group` cards
        // (32rpx radius, 12rpx padding, 32rpx gutter), sections 40rpx apart; replaces the inset-grouped List.
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                if topicID <= 0 || row.partnerID <= 0 || !["club", "merchant"].contains(row.type) {
                    // Source invalid-link state.
                    // MP cy-empty 合作链接已失效 with cta 返回上一页 (partner/index.wxml:7-8).
                    // pp8: one full empty state (title + the one 返回上一页 action), not a list of loose rows.
                    CYEmptyState(systemImage: "link", "publisherPricing.thisPartnerLinkIsNoLonger",
                                 messageIdentifier: "publisher.partner.invalid",
                                 actionTitle: "publisherPricing.goBack",
                                 actionIdentifier: "publisher.partner.invalid.back") { dismiss() }
                        .padding(.top, CYDS.Space.x8)
                } else {
                    // MP pr-sec 1: name + 查看 + profile, no group title (the page title already names 合作俱乐部 / 承接商家).
                    PartnerMPGroup {
                        // pages/topic/pricing/partner/index phase (TopicPricingXcx.partnerPreviewPhase).
                        let scopedResult = resultKey == readKey ? result : nil
                        switch TopicPricingXcx.partnerPreviewPhase(loading: loading, inspection: scopedResult, failed: resultKey == readKey && failed) {
                        // MP skeleton loading-label 合作信息加载中 (partner/index.wxml:21), shown as words (P10).
                        case .loading:
                            CYSkeleton(variant: .detail, label: "publisherPricing.loadingPartnerInformation")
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
                            .padding(vfPricingRpx(28))
                        case .unknown:
                            Text(verbatim: TopicPricingXcx.unknownMoney)
                                .cyText(.body)
                                .foregroundStyle(CYDS.Tone.text2)
                                .padding(vfPricingRpx(28))
                                .accessibilityIdentifier("publisher.partner.unknown")
                        case .empty(let inspection), .ready(let inspection):
                            let profile = inspection.profile.object ?? [:]
                            let name = trimmed(profile["name"]?.text)
                            let description = trimmed(profile["description"]?.text)
                            let rows = profileRows(profile)
                            if name.isEmpty && description.isEmpty && rows.isEmpty {
                                // MP cy-empty 缺少合作方信息 with cta 返回上一页 (partner/index.wxml:22-23): no name and no detail items.
                                CYEmptyState(systemImage: "person.crop.rectangle", "publisherPricing.partnerDetailsMissing",
                                             messageIdentifier: "publisher.partner.missing",
                                             actionTitle: "publisherPricing.goBack",
                                             actionIdentifier: "publisher.partner.missing.back") { dismiss() }
                            } else {
                                // MP pr-name-row only when there is a name: name with 查看 beside it, before the profile rows (partner/index.wxml:25-32).
                                if !name.isEmpty { partnerNameRow(name) }
                                // MP `.pr-detail-block`: 28rpx margin + 20rpx padding; description 28rpx, key / value rows 26rpx.
                                VStack(alignment: .leading, spacing: 0) {
                                    if !description.isEmpty {
                                        Text(description)
                                            .cyText(.body)
                                            .foregroundStyle(CYDS.Tone.text2)
                                            .padding(.bottom, vfPricingRpx(16))
                                    }
                                    if description.isEmpty && rows.isEmpty {
                                        Text(text("publisherPricing.noProfileYet"))
                                            .cyText(.bodyCompact)
                                            .foregroundStyle(CYDS.Tone.text3)
                                    }
                                    ForEach(rows, id: \.0) { key, value in
                                        // MP onDetailTap: the address opens the map only when the profile has latitude and longitude.
                                        if key == text("publisherPricing.address"), let url = partnerMapURL(profile) {
                                            Link(destination: url) { partnerDetailRow(key, value, isLink: true) }
                                                .accessibilityHint(Text("accountCollection.coupon.openInMaps"))
                                                .accessibilityIdentifier("publisher.partner.address")
                                        } else {
                                            partnerDetailRow(key, value, isLink: false)
                                        }
                                    }
                                }
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(.horizontal, vfPricingRpx(48))
                                .padding(.top, vfPricingRpx(20))
                                .padding(.bottom, vfPricingRpx(48))
                            }
                        }
                    }
                    .padding(.top, vfPricingRpx(40))
                    // MP pr-sec 2 合作条款: grey section title, the term rows, then the footnote.
                    if resultKey == readKey, let terms = result?.terms {
                        VStack(alignment: .leading, spacing: 0) {
                            Text(text("publisherPricing.partnershipTerms"))
                                .cyText(.meta, weight: .semibold)
                                .foregroundStyle(CYDS.Tone.text2)
                                .padding(.horizontal, CYDS.Space.pageX)
                                .padding(.bottom, vfPricingRpx(12))
                                .accessibilityAddTraits(.isHeader)
                            PartnerMPGroup {
                                partnerTermRow(text("publisherPricing.settlement"), terms.mode == 1 ? text("publisherPricing.revenueShare") : terms.mode == 2 ? text("publisherPricing.fixed") : text("publisherPricing.referral"))
                                // MP `shareRate || 0` paints 0%. A real 0 stays 0.
                                if terms.mode == 1 {
                                    // MP `shareRate || 0`.
                                    let raw = terms.shareRate?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
                                    partnerTermRow(text("publisherPricing.share"), (raw.isEmpty ? "0" : raw) + "%")
                                }
                                if terms.mode == 2 {
                                    partnerTermRow(text("publisherPricing.fixedFee"), LocaleDisplay.yuanAmounts(in: PricingPageMoney.amount(terms.fixedFee), locale: locale) + text("publisherPricing.perPerson"))
                                }
                                partnerTermRow(text("publisherPricing.locked"), text("publisherPricing.whenSalesOpen"))
                            }
                            // MP termsFootnote (partner/index.js).
                            Text(verbatim: partnerTermsFootnote(terms.mode))
                                .cyText(.caption)
                                .foregroundStyle(CYDS.Tone.text2)
                                .padding(.horizontal, CYDS.Space.pageX)
                                .padding(.top, vfPricingRpx(12))
                        }
                        .padding(.top, vfPricingRpx(40))
                    }
                }
                if resultKey == readKey, !message.isEmpty {
                    Text(message)
                        .cyText(.caption)
                        .foregroundStyle(CYDS.Tone.text2)
                        .padding(.horizontal, CYDS.Space.pageX)
                        .padding(.top, vfPricingRpx(24))
                }
            }
            .padding(.bottom, vfPricingRpx(32))
        }
        .background(CYDS.Tone.bg.ignoresSafeArea())
        .accessibilityIdentifier("publisher.partner")
        // PC-B-5-3: title once, inline by the bar.
        .cyPageTitle(verbatim: isClub ? text("publisherPricing.partnerClub") : text("publisherPricing.hostingMerchant"))
        .cyPushedChrome(domain: .merchant)
        .task(id: readKey) { await load(readKey) }
        .onDisappear { retire() }
    }
    /// MP `.pr-row` (合作条款): min-height 88rpx, 28rpx side padding, label 30rpx primary, value 30rpx body colour.
    private func partnerTermRow(_ label: String, _ value: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: CYDS.Space.x3) {
            Text(verbatim: label).cyText(.body).foregroundStyle(CYDS.Tone.text)
            Spacer(minLength: CYDS.Space.x2)
            Text(verbatim: value)
                .cyText(.body)
                .foregroundStyle(CYDS.Tone.text2)
                .multilineTextAlignment(.trailing)
        }
        .padding(.horizontal, vfPricingRpx(28))
        .frame(maxWidth: .infinity, minHeight: vfPricingRpx(88), alignment: .leading)
        .accessibilityElement(children: .combine)
    }
    /// MP `.pr-detail-kv`: 10rpx vertical padding, 168rpx key column (text2), value right-aligned; a map link in the info colour with a chevron.
    private func partnerDetailRow(_ key: String, _ value: String, isLink: Bool) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: CYDS.Space.x2) {
            Text(verbatim: key)
                .foregroundStyle(CYDS.Tone.text2)
                .frame(minWidth: vfPricingRpx(168), alignment: .leading)
            HStack(spacing: CYDS.Space.x1) {
                Spacer(minLength: 0)
                Text(verbatim: value)
                    .foregroundStyle(isLink ? CYDS.Tone.link : CYDS.Tone.text2)
                    .multilineTextAlignment(.trailing)
                if isLink {
                    Image(systemName: "chevron.right")
                        .cyText(.caption, weight: .semibold)
                        .foregroundStyle(CYDS.Tone.link)
                        .accessibilityHidden(true)
                }
            }
        }
        .cyText(.bodyCompact)
        .padding(.vertical, vfPricingRpx(10))
        .frame(maxWidth: .infinity, minHeight: isLink ? vfPricingRpx(88) : nil, alignment: .leading)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }
    private func retire() {
        generation = UUID(); result = nil; message = ""; resultKey = nil; failed = false; loading = false
    }
    /// R7-PC-B5-2 (r1 PC-B-5-2): MP 查看 opens the club detail / merchant home; without a destination the name stands alone.
    @ViewBuilder private func partnerNameRow(_ name: String) -> some View {
        if isClub, let clubDestination {
            NavigationLink { clubDestination(row.partnerID) } label: { partnerNameLabel(name, showsView: true) }
            .buttonStyle(.plain)
            .accessibilityLabel(Text(verbatim: locale.pick("查看\(name)完整主页", "View \(name)'s full profile")))
            .accessibilityIdentifier("publisher.partner.view")
        } else if !isClub, let merchantDestination {
            NavigationLink { merchantDestination(row.partnerID) } label: { partnerNameLabel(name, showsView: true) }
            .buttonStyle(.plain)
            .accessibilityLabel(Text(verbatim: locale.pick("查看\(name)完整主页", "View \(name)'s full profile")))
            .accessibilityIdentifier("publisher.partner.view")
        } else {
            partnerNameLabel(name, showsView: false)
        }
    }
    /// vf 12-11: MP `.pr-name-row`: name 36rpx 700 (primary) with 查看 + chevron (secondary) beside it; 28rpx 28rpx 12rpx padding.
    private func partnerNameLabel(_ name: String, showsView: Bool) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: vfPricingRpx(20)) {
            Text(verbatim: name)
                .cyText(.sectionTitle, weight: .bold)
                .foregroundStyle(CYDS.Tone.text)
                .frame(maxWidth: .infinity, alignment: .leading)
            if showsView {
                HStack(spacing: vfPricingRpx(2)) {
                    Text("publisherPricing.viewPartner")
                        .cyText(.body)
                    Image(systemName: "chevron.right")
                        .cyText(.caption, weight: .semibold)
                        .accessibilityHidden(true)
                }
                .foregroundStyle(CYDS.Tone.text2)
                .frame(minHeight: vfPricingRpx(88))
            }
        }
        .padding(.horizontal, vfPricingRpx(28))
        .padding(.top, vfPricingRpx(28))
        .padding(.bottom, vfPricingRpx(12))
        .contentShape(Rectangle())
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
        case 1: return text("publisherPricing.termsFreezeWhenSalesOpenSettlement")
        case 2: return text("publisherPricing.termsFreezeWhenSalesOpenSettlement44")
        default: return text("publisherPricing.theLineupFreezesWhenSalesOpen")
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

/// vf 12-11: MP rpx → pt (rpx × 375 / 750 on the reference width; the MP token lane scales it per screen).
fileprivate func vfPricingRpx(_ value: CGFloat) -> CGFloat { value * 0.5 }

/// vf 12-11: MP `.pg-card` (pages/topic/pricing/index.wxss): 28rpx padding, `--cy-radius-lg`, `--cy-color-bg-surface`,
/// the `.pg-title` (body 600, primary text) inside the card, 32rpx page gutter.
private struct PricingMPCard<Content: View>: View {
    private let title: LocalizedStringKey?
    private let content: Content

    init(_ title: LocalizedStringKey? = nil, @ViewBuilder content: () -> Content) {
        self.title = title
        self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: vfPricingRpx(20)) {
            if let title {
                Text(title)
                    .cyText(.body, weight: .semibold)
                    .foregroundStyle(CYDS.Tone.text)
            }
            content
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(vfPricingRpx(28))
        .background(CYDS.Tone.card, in: RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous))
        .padding(.horizontal, CYDS.Space.pageX)
    }
}

/// vf 12-11: MP `.pr-group` (partner/index.wxss over pr-settings.wxss): `--cy-bg-card`, `--cy-radius-lg`, 12rpx padding, 32rpx gutter.
private struct PartnerMPGroup<Content: View>: View {
    private let content: Content

    init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) { content }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(vfPricingRpx(12))
            .background(CYDS.Tone.card, in: RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous))
            .padding(.horizontal, CYDS.Space.pageX)
    }
}

/// vf 12-11: MP `.pg-reference`: 20rpx padding on `--cy-color-bg-surface-subtle`, `--cy-radius-md`, full card width.
private struct PricingReferenceBox: ViewModifier {
    func body(content: Content) -> some View {
        content
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(vfPricingRpx(20))
            .background(CYDS.Tone.raised, in: RoundedRectangle(cornerRadius: CYDS.Radius.inner, style: .continuous))
            .padding(.top, vfPricingRpx(4))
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
