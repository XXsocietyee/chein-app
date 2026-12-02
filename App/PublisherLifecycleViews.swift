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
    /// R7-PC-B4-4 (MP pricing js:446-460): a confirmed price toasts and returns; a 支付资质 note is a modal first.
    @State private var successToast: String?
    @State private var paymentQualificationNote: String?
    /// R7-PC-B4-3: MP `loadSaleStatus` / `loadPendingSettlements` (pages/topic/pricing/index.js:328-370). Read only.
    @State private var pricingExtra = TopicPricingExtraStatus()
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
                    // MP skeleton / 正在确认最新定价… while the preview is read (index.wxml:8, :14), with visible words (P10).
                    if busy {
                        CYSkeleton(variant: .card, label: "publisherPricing.checkingTheLatestPricing")
                            .padding(.horizontal, CYDS.Space.pageX)
                            .accessibilityIdentifier("publisher.pricing.loading")
                    }
                    // `productType == 2` is free explore. The page hides 有人带 / 无人带. Confirm still sends nothing.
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

                        // MP 带队成本 card: 有人带 only, hidden once priced (index.wxml:19); 重新计算地板 sits inside it.
                        if subtype == .guided, preview?.priced != true {
                            leadCostSection
                        }
                    }
                    if let preview, resultSession == client.session {
                        previewSections(preview)
                    }
                }
                if let review, review.session == client.session, review.action == currentAction {
                    reviewCard(review)
                }
                if !message.isEmpty, resultSession == client.session {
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
        .cyToast(verbatimMessage: $successToast, tone: .success)
        .alert(Text("publisherPricing.confirmedTitle"), isPresented: Binding(
            get: { paymentQualificationNote != nil }, set: { if !$0 { paymentQualificationNote = nil } })) {
            Button("publisherPricing.gotIt") { paymentQualificationNote = nil; dismiss() }
        } message: { Text(verbatim: paymentQualificationNote ?? "") }
        // PC-B-4-7: the page title is drawn once, inline by the bar (no in-content hero header).
        .cyPageTitle(verbatim: text("publisherPricing.confirmFinalPrice"))
        .cyPushedChrome(domain: .player)
        .cyTransparentEdgeNav()
        .task(id: preview?.lineup.map(\.id) ?? []) { await loadPartnerNames() }
        .task(id: topicID) { await loadPricingExtra() }
        // Mini-program pages/topic/pricing calls preview() in onLoad: load the floor without a manual tap.
        // PC-B-4-6: load the floor on open whenever the inputs allow it (guided needs a group size).
        .task { visible = true; if preview == nil, !busy, subtype == .selfPlay || (Int(team) ?? 0) > 0 { beginLoad() } }
        .onAppear { visible = true }
        .onChange(of: topicID) { _, _ in invalidate() }
        .onChange(of: client.session) { _, _ in invalidate() }
        // MP chooseType re-reads the preview right away (index.js:262-271); 有人带 still needs a group size first.
        .onChange(of: subtype) { _, value in
            invalidate()
            if value == .selfPlay || (Int(team) ?? 0) > 0 { beginLoad() }
        }
        .onChange(of: cost) { _, _ in invalidate() }
        .onChange(of: team) { _, _ in invalidate() }
        .onChange(of: price) { _, _ in invalidate(keepPreview: true) }
        .onChange(of: phase) { _, value in if value != .active { invalidate() } }
        .onDisappear { visible = false; invalidate() }
    }

    @ViewBuilder
    private var statusSection: some View {
        switch screen {
        case .empty:
            CYGroupedSectionCard {
                ContentUnavailableView {
                    Label("publisherPricing.missingTopic", systemImage: "link")
                } description: { Text("publisherPricing.missingTopicDetail") }
                    .accessibilityIdentifier("publisher.pricing.empty")
            }
        case .error(let failure):
            CYGroupedSectionCard {
                ContentUnavailableView {
                    Label(LocalizedStringKey(failure == .incomplete ? "publisherPricing.incomplete" : "publisherPricing.loadFailed"), systemImage: "exclamationmark.triangle")
                        .accessibilityIdentifier("publisher.pricing.error")
                } actions: { CYStateActions {
                    Button { beginLoad() } label: { Text("topic.retry") }
                        .buttonStyle(.cy(.secondary, fullWidth: false))
                        .accessibilityIdentifier("publisher.pricing.retry")
                } }
            }
        case .ready(let ready) where ready.refreshFailed:
            // MP cy-inline-error 最新定价暂未取回 with its 重试 action (pages/topic/pricing/index.wxml:13).
            CYGroupedSectionCard {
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
                label: text("publisherPricing.groupSize"),
                text: $team,
                placeholder: "0",
                errorMessage: (Int(team) ?? 0) <= 0 ? text("publisherPricing.guidedPricingNeedsAGroupSize") : nil,
                keyboard: .numberPad
            )
            Button { beginLoad() } label: { Text(verbatim: text("publisherPricing.recalculateFloor")) }
                .buttonStyle(.cy(.secondary, fullWidth: true))
                .disabled(busy)
                .accessibilityIdentifier("publisher.preview")
        }
        .padding(.horizontal, CYDS.Space.pageX)
    }

    @ViewBuilder
    private func previewSections(_ preview: PublisherPricingPreview) -> some View {
        // MP 最低价 card: not on free explore (index.wxml:38); no extra notes under the amount.
        if preview.productType != 2 {
            CYGroupedSectionCard("publisherPricing.costFloor") {
                // Floor reads TopicPricingXcx money text: two decimals, em dash when unknown, literal 0 stays 0.00.
                Text(verbatim: LocaleDisplay.money(text: TopicPricingXcx.moneyText(decimal: preview.minimum), locale: locale))
                    .cyText(.dataXL)
                    .foregroundStyle(CYDS.Tone.text)
                    .contentTransition(.numericText())
                    .accessibilityIdentifier("publisher.floor")
            }
        }
        // MP: more than one ticket → the per-ticket 你的终价 card replaces the single price card (index.wxml:45-61).
        if ticketFields.count <= 1 {
            finalPriceCard(preview)
        }
        // R7-PC-B4-3: MP per-ticket 你的终价 and 结算待处理 cards (pages/topic/pricing/index.wxml:45-86) before 合作阵容.
        TopicPricingGapSection(ticketFields: $ticketFields, extraStatus: pricingExtra, canConfirmPricing: showsConfirm,
                               platformRate: preview.platformRate, minimum: preview.minimum)
        if !preview.lineup.isEmpty {
            lineupCard(preview)
        }
        confirmCard(preview)
    }

    private func finalPriceCard(_ preview: PublisherPricingPreview) -> some View {
        let floorValue = TopicPricingXcx.initialPrice(floor: preview.minimum)
        let maximum = TopicPricingXcx.sliderMax(floor: preview.minimum, reference: preview.reference)
        return CYGroupedSectionCard(LocalizedStringKey(finalPriceTitleKey(preview))) {
            TextField(text("publisherPricing.finalPrice"), text: $price)
                .keyboardType(.decimalPad)
                .cyText(.numericBody, monospacedDigit: true)
                .foregroundStyle(CYDS.Tone.text)
                .accessibilityIdentifier("publisher.finalPrice")
            // R11-PC-B-2: MP selfPriceError under the final price (pages/topic/pricing/index.wxml:69; index.js:169), 无人带 only.
            if let error = selfPriceErrorText(preview) {
                Text(verbatim: error)
                    .cyText(.meta)
                    .foregroundStyle(CYDS.Tone.danger)
                    .accessibilityIdentifier("publisher.selfPriceError")
            }
            Slider(value: Binding(get: { Double(price) ?? Double(floorValue) }, set: { price = String(Int($0.rounded())) }),
                   in: Double(floorValue)...Double(max(maximum, floorValue + 1)), step: 1)
                .accessibilityLabel(Text(text("publisherPricing.finalPrice")))
                .accessibilityValue(Text(verbatim: LocaleDisplay.yuanAmounts(in: "¥" + (Int(price).map(String.init) ?? String(floorValue)), locale: locale)))
            if preview.productType != 2 || preview.minimum > 0 {
                HStack {
                    Text(verbatim: text("publisherPricing.floorShort") + " " + LocaleDisplay.money(text: TopicPricingXcx.moneyText(decimal: preview.minimum), locale: locale))
                    Spacer()
                    Text(verbatim: LocaleDisplay.yuanAmounts(in: "¥\(maximum)", locale: locale))
                }
                .cyText(.meta)
                .foregroundStyle(CYDS.Tone.text2)
            }
            if let reference = preview.reference, let count = preview.sampleSize, count > 0 {
                let area = preview.referenceLabel ?? text("publisherPricing.local")
                let average = TopicPricingXcx.twoDecimals(NSDecimalNumber(decimal: reference).stringValue) ?? "—"
                Text("publisherPricing.reference \(area) \(average) \(count)")
                    .cyText(.meta)
                    .foregroundStyle(CYDS.Tone.text2)
            }
            // MP k3 (p3 N11): no reference price → no reference row, no 样本不足 line.
            switch TopicPricingXcx.delta(price: Decimal(string: price) ?? preview.minimum, reference: preview.reference, sampleSize: preview.sampleSize) {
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
            // R7-PC-B4-3: MP 平台服务费 / 预计到手 under the single final (pages/topic/pricing/index.wxml:70-73, index.js:375-385).
            if ticketFields.count <= 1, let texts = TopicPricingXcx.feeTexts(price: Decimal(string: price) ?? 0, rate: preview.platformRate) {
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
    }

    private func lineupCard(_ preview: PublisherPricingPreview) -> some View {
        VStack(alignment: .leading, spacing: CYDS.Space.x2) {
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
                }
            }
            Text("publisherPricing.lineupLocked")
                .cyText(.caption)
                .foregroundStyle(CYDS.Tone.text3)
                .padding(.horizontal, CYDS.Space.pageX + CYDS.Space.x1)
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
                    Text("publisherPricing.phaseBlockedDetail")
                        .cyText(.meta)
                        .foregroundStyle(CYColor.warningText)
                        .accessibilityIdentifier("publisher.phaseBlocked")
                }
            }
            if showsConfirm {
                // MP topic/pricing/index.wxml:109: free explore confirms the price only (确认终价).
                Button { beginPrepare() } label: {
                    Text(verbatim: text(preview.productType == 2 ? "publisherPricing.confirmFinalPrice" : "publisherPricing.confirmFinalPriceAndSubmitFor"))
                }
                .buttonStyle(.cy(.primary, fullWidth: true))
                .disabled(busy || preview.canConfirm == false || selfPriceErrorText(preview) != nil)
                .accessibilityIdentifier("publisher.reviewPrice")
            } else {
                // R7-PC-B4-1: the session issues the pricing grant; without one (no runtime config) the page is read-only — say so.
                Text("publisherPricing.confirmNotOpen")
                    .cyText(.meta)
                    .foregroundStyle(CYDS.Tone.text2)
                    .accessibilityIdentifier("publisher.confirmNotOpen")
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
        case .chapterRevshare(let fee): return appLocalized("publisherPricing.terms.chapterRevshare \(fee ?? "—")", locale: locale)
        case .share(let rate): return appLocalized("publisherPricing.terms.share \(rate.map { $0 + "%" } ?? "—")", locale: locale)
        case .fixed(let fee): return fee.map { appLocalized("publisherPricing.terms.fixed \($0)", locale: locale) } ?? appLocalized("publisherPricing.terms.fixedUnknown", locale: locale)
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
    /// R7-PC-B4-3: MP confirmPrice sends `ticketPrices` only when the page lists more than one ticket.
    /// MP ticketPriceError (index.js:478-484): a ticket below the floor blocks confirm; the row shows 不能低于最低价 ¥X.
    private func ticketPriceRows() throws -> [PublisherTicketPrice] {
        guard ticketFields.count > 1 else { return [] }
        let floor = preview?.minimum
        return try ticketFields.map { field in
            guard let value = Decimal(string: field.priceText.trimmingCharacters(in: .whitespaces)) else { throw PublisherLifecycleError.incomplete }
            if let floor, value < floor { throw PublisherLifecycleError.incomplete }
            return try PublisherTicketPrice(ticketID: field.id, price: value)
        }
    }
    private var currentAction: PublisherLifecycleAction? {
        guard let value = Decimal(string: price), let input = try? input() else { return nil }
        return .pricing(input, value)
    }
    private var formKey: [String] { [String(topicID), String(describing: subtype), cost, team, price] + ticketFields.map(\.priceText) }
    private func invalidate(keepPreview: Bool = false) {
        generation = UUID(); review = nil; message = ""; busy = false; loadFailed = false
        if !keepPreview { preview = nil; partnerNames = [:]; resultSession = nil; ticketFields = [] }
        coordinator.invalidate()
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
        guard visible, phase == .active, !busy, let session = client.session,
              coordinator.currentSession == session else { return }
        let capturedInput: PublisherPricingInput
        do { capturedInput = try previewInput() }
        catch { message = PublisherLifecycleCopy.error(error, zh: isChinese); resultSession = session; loadFailed = true; return }
        invalidate()
        let stamp = generation, key = formKey
        busy = true
        Task {
            guard isCurrent(stamp, session, key), !Task.isCancelled else { return }
            defer { if isCurrent(stamp, session, key) { busy = false } }
            do {
                let value = try await client.pricing(capturedInput)
                guard isCurrent(stamp, session, key), !Task.isCancelled else { return }
                busy = false; preview = value; loadFailed = false; resultSession = session
                // R11-PC-B-2 (MP index.js:146-149): start from the saved currentPrice when it is at or above the floor.
                let floorStart = TopicPricingXcx.initialPrice(floor: value.minimum)
                if let current = value.currentPrice, current >= Decimal(floorStart) {
                    price = NSDecimalNumber(decimal: current).stringValue
                } else {
                    price = String(floorStart)
                }
                // MP ticketRows (index.js:469-476): per-ticket finals only on 有人带 (guided).
                ticketFields = capturedInput.subtype == .guided && value.tickets.count > 1 ? value.tickets.map { ticket in
                    TopicPricingPerTicketField(id: ticket.id, ticketName: ticket.name,
                                               priceText: ticket.price.map { TopicPricingXcx.moneyText(decimal: $0) } ?? price)
                } : []
            } catch {
                guard isCurrent(stamp, session, key), !Task.isCancelled else { return }
                loadFailed = true; message = PublisherLifecycleCopy.error(error, zh: isChinese); resultSession = session
            }
        }
    }
    /// MP index.js:328-370: sale-status `message`, and settlement-pending rows filtered to this topic
    /// (`activityName  ¥money` + reason). Failures leave the rows out (MP toasts and keeps the page).
    private func loadPricingExtra() async {
        guard topicID > 0, let service = makePricingGapService?() else { return }
        let sale = await service.fetchTopicPricingSaleStatus(topicID: topicID, scope: pricingScope).data?["message"].text
        let rows = await service.fetchTopicPricingSettlementPending(topicID: topicID, scope: pricingScope).data?.array ?? []
        let pending = rows.filter { $0["topicId"].tolerantInteger == topicID }.map { row -> String in
            let name = row["activityName"].text ?? (isChinese ? "场次" : "Session")
            let amount = row["money"].double.map { " " + LocaleDisplay.money(text: String(format: "%.2f", $0), locale: locale) } ?? ""
            let reason = row["reason"].text.map { $0.isEmpty ? "" : "\n" + $0 } ?? ""
            return name + amount + reason
        }
        guard !Task.isCancelled else { return }
        pricingExtra = TopicPricingExtraStatus(saleStatusText: sale?.isEmpty == false ? sale : nil,
                                               settlementPendingText: pending.isEmpty ? nil : pending.joined(separator: "\n"))
    }
    private func beginPrepare() {
        guard visible, phase == .active, !busy, let session = client.session,
              coordinator.currentSession == session else { return }
        guard let action = currentAction else {
            message = PublisherLifecycleCopy.error(PublisherLifecycleError.incomplete, zh: isChinese); resultSession = session; return
        }
        invalidate(keepPreview: true)
        let stamp = generation, key = formKey
        busy = true
        Task {
            guard isCurrent(stamp, session, key), !Task.isCancelled else { return }
            defer { if isCurrent(stamp, session, key) { busy = false } }
            do {
                let value = try await coordinator.prepare(action)
                guard isCurrent(stamp, session, key), !Task.isCancelled,
                      value.session == session, value.action == action else { return }
                review = value
            } catch {
                guard isCurrent(stamp, session, key), !Task.isCancelled else { return }
                message = PublisherLifecycleCopy.error(error, zh: isChinese); resultSession = session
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
            defer { if isCurrent(stamp, session, key) { busy = false } }
            let outcome = await coordinator.confirm(value, consequentialApproval: true)
            guard isCurrent(stamp, session, key), !Task.isCancelled else { return }
            review = nil; resultSession = session
            applyConfirmOutcome(outcome)
        }
    }
    private func applyConfirmOutcome(_ outcome: PublisherLifecycleOutcome) {
        guard case .acknowledged(let note, _) = outcome else {
            message = PublisherLifecycleCopy.outcome(outcome, zh: isChinese); return
        }
        let text = note?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        if text.contains("支付资质") { paymentQualificationNote = text; return }
        successToast = text.isEmpty ? PublisherLifecycleCopy.outcome(outcome, zh: isChinese) : text
        // MP index.js:451 navigates back after the toast (1.5 s).
        Task {
            try? await Task.sleep(nanoseconds: 1_500_000_000)
            if visible { dismiss() }
        }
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
                    Text(text("publisherPricing.goBackAndOpenItAgain")).foregroundStyle(.secondary)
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
                                // R7-PC-B5-2: MP address row opens the place in the map app.
                                if key == text("publisherPricing.address"), let url = HomeFeedMapsLink.url(for: value) {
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
                        // Unknown share / fee is a bare em dash (never "—%" or "¥—"); a literal 0 stays "0".
                        if terms.mode == 1 { LabeledContent(text("publisherPricing.share"), value: partnerMoney(terms.shareRate, prefix: "", suffix: "%")) }
                        if terms.mode == 2 { LabeledContent(text("publisherPricing.fixedFee"), value: LocaleDisplay.yuanAmounts(in: partnerMoney(terms.fixedFee, prefix: "¥", suffix: text("publisherPricing.perPerson")), locale: locale)) }
                        LabeledContent(text("publisherPricing.locked"), value: text("publisherPricing.whenSalesOpen"))
                    } header: { Text(text("publisherPricing.partnershipTerms")) } footer: {
                        // MP pr-footnote termsFootnote is the only note under 合作条款 (partner/index.wxml:76).
                        Text(terms.mode == 1 ? text("publisherPricing.termsFreezeWhenSalesOpenSettlement")
                             : terms.mode == 2 ? text("publisherPricing.termsFreezeWhenSalesOpenSettlement44")
                             : text("publisherPricing.theLineupFreezesWhenSalesOpen"))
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
            .accessibilityIdentifier("publisher.partner.view")
        } else if !isClub, let merchantDestination {
            NavigationLink { merchantDestination(row.partnerID) } label: {
                LabeledContent { Text("publisherPricing.viewPartner") } label: { Text(verbatim: name).font(.headline) }
            }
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
            if let charge = profile["chargeType"] { add(text("publisherPricing.charging"), flat(charge) == "1" ? text("publisherPricing.paidHosting") : text("publisherPricing.freeHosting")) }
            add(text("publisherPricing.partnershipNeeds"), flat(profile["demand"]))
            add(text("publisherPricing.openingHours"), flat(profile["businessTime"]))
            add(text("publisherPricing.address"), flat(profile["address"]))
        }
        return rows
    }
    private func partnerMoney(_ raw: String?, prefix: String, suffix: String) -> String {
        let value = TopicPricingXcx.partnerMoneyText(raw)
        return value == TopicPricingXcx.unknownMoney ? value : prefix + value + suffix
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

private struct PricingChapterProjectDestinationKey: EnvironmentKey { static let defaultValue: ((Int) -> AnyView)? = nil }
extension EnvironmentValues {
    /// Merchant 承接 page (`pages/topic/merchantinfo?topicId=`) for chapter-supply lineup rows. Nil keeps the partner page.
    var pricingChapterProjectDestination: ((Int) -> AnyView)? {
        get { self[PricingChapterProjectDestinationKey.self] }
        set { self[PricingChapterProjectDestinationKey.self] = newValue }
    }
}
