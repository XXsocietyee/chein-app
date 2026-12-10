import SwiftUI

/// Standard ticket sheet and 确认订单 card.
///
/// Mini-program:
/// - `pages/topic/index/index.wxml` standard ticket sheet (合计, 人均, 去结算)
/// - `pages/topic/components/cy/self-play-checkout/index.wxml` 确认订单, 优惠码, 参与人, 信任行
/// - `pages/topic/utils/checkout-view.js` fee lines from the quote only
///
/// Fee lines come from `TopicPurchaseCheckout.present`. A missing quote shows 金额未提供.
/// This view does not create an order and does not offer a new pay route.
struct TopicPurchaseFlowHost: View {
    let topicID: Int
    let selfPlay: Int
    let catalogPrice: Decimal?
    let topicName: String
    let coverURL: String?
    let place: String?
    let documentURL: URL?
    let statusKey: String?
    @Binding var name: String
    @Binding var consented: Bool
    let canEditConsent: Bool
    let canCreate: Bool
    let paying: Bool
    let purchasesEnabled: Bool
    let paymentEnabled: Bool
    let loadQuote: (@MainActor (String?) async throws -> TopicPurchaseQuote)?
    let loadProducts: (@MainActor () async throws -> [TopicPurchaseCatalogProduct])?
    let loadParticipant: (@MainActor () async -> TopicPurchaseParticipant?)?
    let onBindPhone: (@MainActor () -> Void)?
    let onIdentity: @MainActor (String, String?) -> Void
    let onPay: @MainActor () -> Void

    @State private var options: [TopicPurchaseTicketOption] = []
    @State private var selectionID: String?
    @State private var catalogLoading = true
    @State private var checkingOut = false
    @State private var phase: TopicPurchaseQuotePhase = .missing
    @State private var promoDraft = ""
    @State private var promoNote: String?
    @State private var promoApplied = false
    @State private var promoBusy = false
    @State private var boundPhone: String?
    @State private var participantLoaded = false
    @State private var hasAccountName = false
    @State private var bindNote = false
    @Environment(\.locale) private var locale

    private var selected: TopicPurchaseTicketOption? { options.first { $0.id == selectionID } }

    private var checkout: TopicPurchaseCheckoutModel {
        let option = selected
        return TopicPurchaseCheckout.present(phase, people: option?.people ?? 1, ticketName: option?.name ?? topicName, kind: option?.kind ?? .standard)
    }

    private var mainlandMobile: String? {
        TopicPurchaseParticipant(name: name, phone: boundPhone ?? "").mainlandMobile
    }

    private var quotedPay: Decimal? {
        if case .ready(let quote) = phase { return quote.payAmount }
        if case .productReady(let quote) = phase { return quote.buyableCashTotal }
        return nil
    }

    private var payIsFree: Bool {
        guard let quotedPay else { return false }
        return quotedPay == .zero
    }

    private var canPay: Bool {
        TopicPurchaseSubmit.canUseExistingCreate(kind: selected?.kind ?? .standard, quotePayAmount: quotedPay, catalogPrice: catalogPrice,
                                                  name: name, mainlandMobile: mainlandMobile, consent: consented,
                                                  purchasesEnabled: purchasesEnabled, paymentEnabled: paymentEnabled)
    }

    var body: some View {
        Group {
            if checkingOut {
                orderScreen
            } else {
                ticketScreen
            }
        }
        .cyLiquidCanvas()
        .task { await loadCatalog() }
    }

    private var ticketScreen: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: CYDS.Space.x4) {
                if catalogLoading && options.isEmpty {
                    CYLoadingStateView(rows: 3, label: "cy.state.loading")
                } else if options.isEmpty {
                    Text("topicPurchase.unavailable")
                        .cyText(.bodyCompact)
                        .foregroundStyle(CYDS.Tone.text2)
                        .frame(maxWidth: .infinity, minHeight: 120)
                        .accessibilityIdentifier("topicPurchase.empty")
                } else {
                    Text("topicPurchase.noSession").cyText(.meta).foregroundStyle(CYDS.Tone.text2)
                    Text("topicPurchase.safety").cyText(.meta).foregroundStyle(CYDS.Tone.text2)
                        .fixedSize(horizontal: false, vertical: true)
                    ForEach(options) { option in
                        ticketRow(option)
                    }
                    sheetTotal
                }
            }
            .padding(CYDS.Space.x4)
        }
        // Liquid Dark (std-refs §5): the one primary rides at the bottom, 16 pt above the safe area.
        .cyBottomCTA {
            if !options.isEmpty {
                Button(action: openCheckout) {
                    Text("topicPurchase.goCheckout").frame(maxWidth: .infinity)
                }
                .buttonStyle(.cy(.primary))
                .disabled(selected == nil)
                .accessibilityIdentifier("topicPurchase.goCheckout")
            }
        }
        .accessibilityIdentifier("topicPurchase.sheet")
        .navigationTitle("topicPurchase.sheetTitle")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func ticketRow(_ option: TopicPurchaseTicketOption) -> some View {
        let on = option.id == selectionID
        return Button {
            selectionID = option.id
        } label: {
            HStack(alignment: .firstTextBaseline, spacing: CYDS.Space.x3) {
                Image(systemName: on ? "largecircle.fill.circle" : "circle")
                    .foregroundStyle(CYDS.Tone.text)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: CYDS.Space.x1) {
                    Text(verbatim: option.shortName).cyText(.cardTitle)
                    Text("topicPurchase.people \(option.people)").cyText(.meta).foregroundStyle(CYDS.Tone.text2)
                }
                Spacer(minLength: CYDS.Space.x2)
                VStack(alignment: .trailing, spacing: CYDS.Space.x1) {
                    if let price = option.listedPrice, let text = TopicPurchaseMoney.yuan(price) {
                        Text(verbatim: text).cyText(.cardTitle).monospacedDigit()
                    } else {
                        Text("topic.priceUnknown").cyText(.meta)
                    }
                    if let each = option.perPersonPrice, let text = TopicPurchaseMoney.yuanOne(each) {
                        Text("topicPurchase.perPerson \(text)").cyText(.meta).foregroundStyle(CYDS.Tone.text2).monospacedDigit()
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(CYDS.Space.x4)
        }
        .buttonStyle(.plain)
        .background(CYDS.Tone.card, in: RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous))
        .accessibilityAddTraits(on ? .isSelected : [])
        .accessibilityIdentifier("topicPurchase.ticket.\(option.id)")
    }

    private var sheetTotal: some View {
        HStack {
            Text("mp.pass.checkout.total").cyText(.cardTitle)
            Spacer()
            if let price = selected?.listedPrice, let text = TopicPurchaseMoney.yuan(price) {
                Text(verbatim: text).cyText(.numericTitle).monospacedDigit()
            } else {
                Text("topic.priceUnknown").cyText(.cardTitle)
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("topicPurchase.sheetTotal")
    }

    private var orderScreen: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: CYDS.Space.x4) {
                orderHead
                if checkout.passCoversOrder {
                    Text("mp.pass.checkout.covered")
                        .cyText(.bodyCompact)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(CYDS.Space.x3)
                        .background(CYDS.Tone.card, in: RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous))
                        .accessibilityIdentifier("topicPurchase.passCover")
                }
                participantCard
                billCard
                if checkout.showsPromo { promoCard }
                trustCard
                if let documentURL {
                    Link("contextSelfPlay.noticeLink", destination: documentURL)
                        .accessibilityIdentifier("topicPurchase.noticeLink")
                }
                if let statusKey {
                    Text(LocalizedStringKey(statusKey)).cyText(.meta).accessibilityIdentifier("contextSelfPlay.status")
                }
                consentAndPay
            }
            .padding(CYDS.Space.x4)
        }
        // Liquid Dark (std-refs §5): 支付 is the page's one primary, pinned at the bottom (spinner while paying).
        .cyBottomCTA { payButton }
        .accessibilityIdentifier("topicPurchase.order")
        .navigationTitle("contextSelfPlay.checkoutTitle")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("action.back") { checkingOut = false }
            }
        }
        .task { await refreshQuote(promo: nil) }
    }

    private var orderHead: some View {
        CYGroupedSectionCard("contextSelfPlay.checkoutTitle") {
            if let coverURL, !coverURL.isEmpty {
                CYCachedAsyncImage(coverURL)
                    .frame(maxWidth: .infinity)
                    .frame(height: 160)
                    .clipped()
                    .accessibilityHidden(true)
            }
            Text(verbatim: topicName).cyText(.sectionTitle).fixedSize(horizontal: false, vertical: true)
            if let place, !place.isEmpty {
                Label { Text(verbatim: place) } icon: { Image(systemName: "mappin.and.ellipse") }
                    .cyText(.meta)
                    .foregroundStyle(CYDS.Tone.text2)
            }
            if let name = selected?.name, !name.isEmpty {
                Text(verbatim: name).cyText(.cardTitle)
            }
        }
    }

    private var participantCard: some View {
        CYGroupedSectionCard("topicPurchase.participant") {
            if !participantLoaded {
                CYLoadingStateView(rows: 1, label: "cy.state.loading")
            } else if hasAccountName && !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                LabeledContent("topicPurchase.name") { Text(verbatim: name) }
                    .accessibilityIdentifier("contextSelfPlay.name")
            } else {
                CYRevolutField(label: appLocalized("topicPurchase.name", locale: locale), text: $name,
                               placeholder: appLocalized("topicPurchase.namePlaceholder", locale: locale))
                    .accessibilityIdentifier("contextSelfPlay.name")
                    .onChange(of: name) { _, _ in reportIdentity() }
            }
            if mainlandMobile != nil {
                LabeledContent("topicPurchase.phoneBound") {
                    Text(verbatim: maskedPhone)
                }
                .accessibilityIdentifier("contextSelfPlay.phone")
            } else {
                ProfileEditGapPhoneBindRow(maskedPhone: nil, onTapBindOrRebind: bindPhone)
                    .accessibilityIdentifier("contextSelfPlay.phone")
                if bindNote {
                    Text("topicPurchase.bindUnavailable").cyText(.meta).foregroundStyle(CYDS.Tone.text2)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }

    private var maskedPhone: String {
        guard let boundPhone else { return "" }
        if case .masked(let text) = ProfileBoundPhoneDisplay.masking(boundPhone) { return text }
        return appLocalized("topicPurchase.phoneBound", locale: locale)
    }

    private var billCard: some View {
        CYGroupedSectionCard("topicPurchase.bill") {
            if checkout.loading {
                CYLoadingStateView(rows: 2, label: "cy.state.loading")
            } else if checkout.lines.isEmpty {
                Text(selected?.kind == .seatProduct ? "topicPurchase.unavailable" : (checkout.failed || checkout.refused ? "topicPurchase.priceMissing" : "topic.priceUnknown"))
                    .cyText(.bodyCompact)
                    .foregroundStyle(CYDS.Tone.text2)
                    .accessibilityIdentifier("topicPurchase.priceUnknown")
                if let refusal = checkout.refusal, !refusal.isEmpty {
                    Text(verbatim: refusal).cyText(.meta).foregroundStyle(CYDS.Tone.text2)
                }
                if selected?.kind == .standard {
                    Button(action: { Task { await refreshQuote(promo: promoApplied ? promoDraft : nil) } }) {
                        Text("topicPurchase.retryPrice").frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.cy(.secondary))
                    .accessibilityIdentifier("topicPurchase.retryPrice")
                }
            } else {
                ForEach(checkout.lines) { line in
                    billLine(line)
                }
            }
            HStack {
                Text("topicPurchase.total").cyText(.cardTitle)
                Spacer()
                if let total = checkout.total, let text = TopicPurchaseMoney.yuan(total) {
                    Text(verbatim: text).cyText(.numericTitle).monospacedDigit()
                } else {
                    Text("topic.priceUnknown").cyText(.cardTitle)
                }
            }
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("topicPurchase.total")
        }
    }

    @ViewBuilder private func billLine(_ line: TopicPurchaseBillLine) -> some View {
        HStack {
            billLabel(line)
            Spacer()
            if line.kind == .pass {
                Text("registration.pass.covered").cyText(.meta).foregroundStyle(CYDS.Tone.text2)
            } else if let amount = line.amount, let text = TopicPurchaseMoney.yuan(amount) {
                Text(verbatim: (line.minus ? "−" : "") + text).monospacedDigit()
            } else {
                Text("topic.priceUnknown").cyText(.meta)
            }
        }
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder private func billLabel(_ line: TopicPurchaseBillLine) -> some View {
        switch line.kind {
        case .ticket:
            Text(verbatim: line.serverLabel ?? "").cyText(.bodyCompact)
        case .promo:
            Text("topicPurchase.promo").cyText(.bodyCompact)
        case .club:
            Text("topicPurchase.club").cyText(.bodyCompact)
        case .pass:
            Text("registration.pass.label").cyText(.bodyCompact)
        }
    }

    private var promoCard: some View {
        CYGroupedSectionCard("topicPurchase.promo") {
            CYRevolutField(label: appLocalized("topicPurchase.promo", locale: locale), text: $promoDraft,
                           placeholder: appLocalized("topicPurchase.promoPlaceholder", locale: locale), maxLength: 32)
                .textInputAutocapitalization(.characters)
                .autocorrectionDisabled()
                .accessibilityIdentifier("topicPurchase.promo")
            HStack {
                Button(action: { Task { await applyPromo() } }) {
                    Text(promoBusy ? "topicPurchase.promoBusy" : "topicPurchase.promoApply")
                }
                .buttonStyle(.cy(.secondary, fullWidth: false))
                .disabled(promoBusy)
                if promoApplied {
                    Button("topicPurchase.promoClear") { Task { await clearPromo() } }
                        .buttonStyle(.cy(.secondary, fullWidth: false))
                }
            }
            if let promoNote, !promoNote.isEmpty {
                Text(verbatim: promoNote).cyText(.meta).foregroundStyle(CYDS.Tone.text2)
                    .accessibilityIdentifier("topicPurchase.promoNote")
            }
        }
    }

    @ViewBuilder private var trustCard: some View {
        if checkout.totalKnown || !checkout.noticeLines.isEmpty || checkout.deadlineText != nil {
            CYGroupedSectionCard {
                if checkout.totalKnown {
                    HStack(spacing: CYDS.Space.x2) {
                        refundLabel
                        if checkout.refund != nil {
                            Text(verbatim: "·").foregroundStyle(CYDS.Tone.text2)
                        }
                        Text("topicPurchase.people \(checkout.people)").cyText(.meta).foregroundStyle(CYDS.Tone.text2)
                    }
                    .accessibilityElement(children: .combine)
                    .accessibilityIdentifier("topicPurchase.trust")
                }
                if let deadline = checkout.deadlineText, !deadline.isEmpty {
                    LabeledContent("topicPurchase.deadline") { Text(verbatim: deadline) }
                }
                if !checkout.noticeLines.isEmpty {
                    Text("topicPurchase.notice").cyText(.meta).foregroundStyle(CYDS.Tone.text2)
                    ForEach(checkout.noticeLines, id: \.self) { line in
                        Text(verbatim: line).cyText(.meta).fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
        }
    }

    @ViewBuilder private var refundLabel: some View {
        switch checkout.refund {
        case .full:
            Text("topicPurchase.trustFull").cyText(.meta)
        case .percent(let value):
            Text("topicPurchase.trustPercent \(value)").cyText(.meta)
        case .notRefundable:
            Text("topicPurchase.trustNone").cyText(.meta)
        case nil:
            EmptyView()
        }
    }

    private var consentAndPay: some View {
        VStack(alignment: .leading, spacing: CYDS.Space.x3) {
            Toggle("contextSelfPlay.consent", isOn: $consented)
                .disabled(!canEditConsent)
                .accessibilityIdentifier("contextSelfPlay.consent")
            if let quotedPay, quotedPay > .zero, !purchasesEnabled || !paymentEnabled {
                Text("mp.gate.purchase").cyText(.meta).foregroundStyle(CYDS.Tone.text2)
                    .accessibilityIdentifier("topicPurchase.purchaseOff")
            }
        }
    }

    private var payButton: some View {
        Button(action: submit) {
            CYBusyLabel(busy: paying) {
                Text(payIsFree ? "topicPurchase.free" : "contextSelfPlay.pay").frame(maxWidth: .infinity)
            }
        }
        .buttonStyle(.cy(.primary, busy: paying))
        .disabled(!canPay || !canCreate || paying)
        .accessibilityIdentifier("contextSelfPlay.review")
    }

    private func openCheckout() {
        guard selected != nil else { return }
        phase = .missing
        checkingOut = true
    }

    private func loadCatalog() async {
        let products = (try? await loadProducts?()) ?? []
        options = TopicPurchaseCheckout.ticketOptions(topicID: topicID, selfPlay: selfPlay, selfPlayPrice: catalogPrice, products: products)
        if selectionID == nil { selectionID = options.first?.id }
        catalogLoading = false
        if !participantLoaded {
            let person = await loadParticipant?()
            boundPhone = person?.phone
            let loadedName = person?.name.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            hasAccountName = !loadedName.isEmpty
            if name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty, hasAccountName { name = loadedName }
            participantLoaded = true
            reportIdentity()
        }
    }

    private func refreshQuote(promo: String?) async {
        guard selected?.kind == .standard, let loadQuote else {
            phase = .missing
            return
        }
        phase = .loading
        do {
            let quote = try await loadQuote(promo)
            phase = quote.payAmount == nil ? .missing : .ready(quote)
            promoApplied = quote.promoCodeApplied
        } catch let failure as TopicPurchaseQuoteFailure {
            switch failure {
            case .refused(let message): phase = .refused(message)
            case .failed: phase = .failed
            }
        } catch {
            phase = .failed
        }
    }

    private func applyPromo() async {
        let code = promoDraft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !code.isEmpty else {
            promoNote = appLocalized("topicPurchase.promoRequired", locale: locale)
            return
        }
        guard let loadQuote, selected?.kind == .standard else { return }
        let previous = phase
        promoBusy = true
        defer { promoBusy = false }
        do {
            let quote = try await loadQuote(code)
            if quote.payAmount != nil { phase = .ready(quote) } else { phase = previous }
            promoApplied = quote.promoCodeApplied && quote.payAmount != nil
            promoNote = promoApplied
                ? appLocalized("topicPurchase.promoApplied", locale: locale)
                : (TopicPurchaseCheckout.playerRefusal(quote.promoErrorMessage) ?? appLocalized("topicPurchase.promoInvalid", locale: locale))
        } catch {
            phase = previous
            promoNote = appLocalized("topicPurchase.promoInvalid", locale: locale)
        }
    }

    private func clearPromo() async {
        promoDraft = ""
        promoNote = nil
        promoApplied = false
        await refreshQuote(promo: nil)
    }

    private func bindPhone() {
        if let onBindPhone {
            onBindPhone()
        } else {
            bindNote = true
        }
    }

    private func reportIdentity() {
        onIdentity(name, mainlandMobile)
    }

    private func submit() {
        reportIdentity()
        guard canPay, canCreate else { return }
        onPay()
    }
}
