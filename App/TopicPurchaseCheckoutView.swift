import CheinDesign
import CheinRoute
import L11Checkout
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
///
/// Look: the approved `checkout` (proto ticketing-a/zzz-r2-1219f.js), drawn with the same public parts as the event
/// sign-up (`LiveCheckoutKit`): groups, one dock with the consent line and one main button.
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
    /// Observed by the owner of this view, which rebuilds it on every change.
    var phoneLink: TopicCheckoutLinkModel? = nil
    var onPlay: (@MainActor () -> Void)? = nil
    /// × of the first step; the order step has the way back in its place.
    var onClose: (@MainActor () -> Void)? = nil

    @State private var options: [TopicPurchaseTicketOption] = []
    @State private var selectionID: String?
    @State private var catalogLoading = true
    @State private var catalogFailed = false
    @State private var catalogAttempt = 0
    @State private var checkingOut = false
    @State private var phase: TopicPurchaseQuotePhase = .missing
    @State private var promoDraft = ""
    @State private var promoNote: String?
    @State private var promoApplied = false
    @State private var promoBusy = false
    @State private var asksPromo = false
    @State private var boundPhone: String?
    @State private var participantLoaded = false
    @State private var hasAccountName = false
    @State private var bindNote = false
    /// An accepted promo code came back with the kept input and is checked again once.
    @State private var recheckPromo = false
    @Environment(\.locale) private var locale
    @Environment(\.cheinLang) private var lang
    @Environment(\.dynamicTypeSize) private var typeSize

    private var selected: TopicPurchaseTicketOption? { options.first { $0.id == selectionID } }

    private var checkout: TopicPurchaseCheckoutModel {
        let option = selected
        return TopicPurchaseCheckout.present(phase, people: option?.people ?? 1, ticketName: option?.name ?? topicName, kind: option?.kind ?? .standard)
    }

    /// The number the order carries.
    private var orderPhone: String? { phoneLink?.orderPhone(bound: boundPhone) ?? boundPhone }

    private var mainlandMobile: String? {
        TopicPurchaseParticipant(name: name, phone: orderPhone ?? "").mainlandMobile
    }

    private var alreadyPurchased: Bool { phoneLink?.link.alreadyPurchased == true }

    private var quotedPay: Decimal? {
        if case .ready(let quote) = phase { return quote.payAmount }
        if case .productReady(let quote) = phase { return quote.buyableCashTotal }
        return nil
    }

    private var payIsFree: Bool {
        // QA-522: without a quote (still reading, or refused) the ticket's own price says it.
        (quotedPay ?? selected?.listedPrice) == .zero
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
        .task(id: catalogAttempt) { await loadCatalog() }
    }

    private var ticketScreen: some View {
        L11LiveCheckoutPage(title: PlayCloseCopy.text("选择票种", "Choose a ticket", locale), showsDock: !options.isEmpty && !catalogFailed) {
            if catalogFailed {
                L11LiveStatus(symbol: "wifi.slash", title: PlayCloseCopy.text("票种加载失败", "Couldn't load tickets", locale),
                              actionTitle: PlayCloseCopy.text("重试", "Retry", locale),
                              action: retryCatalog)
                    .accessibilityIdentifier("topicPurchase.catalogError")
            } else if catalogLoading && options.isEmpty {
                L11LiveSkeleton()
            } else if options.isEmpty {
                L11LiveStatus(symbol: "ticket", title: text("topicPurchase.unavailable"))
                    .accessibilityIdentifier("topicPurchase.empty")
            } else {
                L11LiveGroup(hasHeader: false) {
                    EmptyView()
                } rows: {
                    ForEach(options) { option in
                        L11LiveCardRow(first: option.id == options.first?.id) { ticketRow(option) }
                    }
                    L11LiveCardRow(first: false, padded: false) { sheetTotal }
                } footer: {
                    Text("topicPurchase.safety")
                }
            }
        } dock: {
            L11LiveDockButton(text("topicPurchase.goCheckout"), enabled: selected != nil, action: openCheckout)
                .accessibilityIdentifier("topicPurchase.goCheckout")
        }
        .accessibilityIdentifier("topicPurchase.sheet")
        .toolbar {
            if let onClose {
                ToolbarItem(placement: .cancellationAction) {
                    Button(action: onClose) { Image(systemName: "xmark") }
                        .accessibilityLabel(Text(verbatim: PlayCloseCopy.text("关闭", "Close", locale)))
                }
            }
        }
    }

    private func ticketRow(_ option: TopicPurchaseTicketOption) -> some View {
        let on = option.id == selectionID
        // Largest text: the price goes under the name instead of squeezing it.
        let stacked: Bool = typeSize.isAccessibilitySize
        let parts: AnyLayout = stacked
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 6))
            : AnyLayout(HStackLayout(spacing: 12))
        return Button {
            selectionID = option.id
        } label: {
            HStack(spacing: 12) {
                CheinPaperRadio(isOn: on).accessibilityHidden(true)
                parts {
                    VStack(alignment: .leading, spacing: 3) {
                        Text(verbatim: option.shortName)
                            .font(.chein(.body, weight: .semibold))
                            .foregroundStyle(CheinPaper.ink)
                        Text("topicPurchase.people \(option.people)")
                            .font(.chein(.subhead))
                            .foregroundStyle(CheinPaper.ink2)
                    }
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    VStack(alignment: stacked ? .leading : .trailing, spacing: 3) {
                        Text(verbatim: money(option.listedPrice))
                            .font(.chein(.body, weight: .bold))
                            .foregroundStyle(CheinPaper.ink)
                        if option.people > 1, let each = option.perPersonPrice, let text = TopicPurchaseMoney.yuanOne(each) {
                            Text("topicPurchase.perPerson \(text)")
                                .font(.chein(.subhead))
                                .foregroundStyle(CheinPaper.ink2)
                        }
                    }
                    .monospacedDigit()
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(CheinPaperRowPress())
        .accessibilityAddTraits(on ? .isSelected : [])
        .accessibilityIdentifier("topicPurchase.ticket.\(option.id)")
    }

    private var sheetTotal: some View {
        L11LiveValueRow(PlayCloseCopy.text("合计", "Total", locale), value: money(selected?.listedPrice), strong: true, separator: false)
            .accessibilityIdentifier("topicPurchase.sheetTotal")
    }

    /// `¥68`, 免费 for zero, 金额未提供 while the server sent none.
    private func money(_ amount: Decimal?) -> String {
        guard let amount else { return text("topic.priceUnknown") }
        if amount == .zero { return PlayCloseCopy.text("免费", "Free", locale) }
        return TopicPurchaseMoney.yuan(amount) ?? text("topic.priceUnknown")
    }

    private func text(_ key: String.LocalizationValue) -> String { appLocalized(key, locale: locale) }

    private var orderScreen: some View {
        L11LiveCheckoutPage(title: text("contextSelfPlay.checkoutTitle")) {
            L11LiveGroup(hasHeader: false, bare: true) { EmptyView() } rows: { orderHead }
            participantCard
            billCard
            rulesGroup
        } dock: {
            dock
        }
        .accessibilityIdentifier("topicPurchase.order")
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button { checkingOut = false } label: { Image(systemName: "chevron.left") }
                    .accessibilityLabel(Text("action.back"))
            }
        }
        // The approved promo alert, as on the event sign-up: field, 使用, 取消.
        .alert(text("topicPurchase.promo"), isPresented: $asksPromo) {
            TextField(text("topicPurchase.promoPlaceholder"), text: $promoDraft)
                .textInputAutocapitalization(.characters)
                .autocorrectionDisabled()
                .accessibilityIdentifier("topicPurchase.promo")
            Button(text("topicPurchase.promoApply")) {
                promoDraft = String(promoDraft.prefix(32))
                Task { await applyPromo() }
            }
            Button(PlayCloseCopy.cancel(locale), role: .cancel) {}
        }
        .task {
            // `index.js` `_loadCheckoutFacts`: an accepted code is quoted again, never dropped behind 优惠已生效.
            await refreshQuote(promo: promoApplied ? promoDraft : nil)
            guard recheckPromo, !Task.isCancelled else { return }
            recheckPromo = false
            await applyPromo()
        }
    }

    private var orderHead: some View {
        L11LiveEventRow(name: topicName, line: place?.isEmpty == false ? place : nil) {
            if let coverURL, !coverURL.isEmpty {
                CYCachedAsyncImage(coverURL)
            } else {
                CheinPaper.raised.overlay { Image(systemName: "map").foregroundStyle(CheinPaper.ink2) }
            }
        }
    }

    private var participantCard: some View {
        L11LiveGroup(text("topicPurchase.participant")) {
            if !participantLoaded {
                L11LiveCardRow(first: true, padded: false) {
                    L11LiveLineRow(text("cy.state.loading"), busy: true, separator: false)
                }
            } else {
                if hasAccountName && !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    L11LiveCardRow(first: true, padded: false) {
                        L11LiveValueRow(text("topicPurchase.name"), value: name, separator: false)
                            .accessibilityIdentifier("contextSelfPlay.name")
                    }
                } else {
                    L11LiveCardRow(first: true) { nameField }
                }
                L11LiveCardRow(first: false, padded: false) { phoneRow }
                if bindNote && mainlandMobile == nil {
                    L11LiveCardRow(first: false) {
                        Text("topicPurchase.bindUnavailable")
                            .font(.chein(.subhead))
                            .foregroundStyle(CheinPaper.ink2)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
        }
    }

    private var nameField: some View {
        // Largest text: the field takes the full width under its title.
        let stacked: Bool = typeSize.isAccessibilitySize
        let parts: AnyLayout = stacked
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 6))
            : AnyLayout(HStackLayout(spacing: 12))
        return parts {
            Text("topicPurchase.name")
                .font(.chein(.body, weight: .semibold))
                .accessibilityHidden(true)
            TextField(text("topicPurchase.namePlaceholder"), text: $name)
                .multilineTextAlignment(stacked ? .leading : .trailing)
                .textContentType(.name)
                .submitLabel(.done)
                .accessibilityLabel(Text("topicPurchase.name"))
                .accessibilityIdentifier("contextSelfPlay.name")
                .onChange(of: name) { _, _ in reportIdentity() }
        }
    }

    @ViewBuilder private var phoneRow: some View {
        if mainlandMobile != nil {
            L11LiveValueRow(CheinPhoneLinkText.phone.text(lang), value: maskedPhone, separator: false)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(Text(verbatim: CheinPhoneLinkText.phone.text(lang)))
                .accessibilityValue(Text(verbatim: phoneLink?.offered == true ? CheinPhoneLinkText.spoken(maskedPhone) : maskedPhone))
                .accessibilityIdentifier("contextSelfPlay.phone")
        } else {
            L11LiveValueRow(CheinPhoneLinkText.phone.text(lang), value: CheinPhoneLinkText.linkRow.text(lang),
                            separator: false, action: bindPhone)
                .accessibilityIdentifier("contextSelfPlay.phone")
        }
    }

    private var maskedPhone: String {
        guard let orderPhone else { return "" }
        if case .masked(let text) = ProfileBoundPhoneDisplay.masking(orderPhone) { return text }
        return appLocalized("topicPurchase.phoneBound", locale: locale)
    }

    private var billCard: some View {
        L11LiveGroup {
            Text(verbatim: PlayCloseCopy.text("费用", "Price", locale))
        } rows: {
            if checkout.loading {
                L11LiveCardRow(first: true, padded: false) {
                    L11LiveLineRow(text("cy.state.loading"), busy: true, separator: false)
                }
            } else if checkout.lines.isEmpty {
                L11LiveCardRow(first: true, padded: false) { priceMissingRow }
            } else {
                if checkout.passCoversOrder {
                    L11LiveCardRow(first: true, padded: false) {
                        L11LiveLineRow(text("mp.pass.checkout.covered"), symbol: "checkmark", separator: false)
                            .accessibilityIdentifier("topicPurchase.passCover")
                    }
                }
                ForEach(checkout.lines) { line in
                    L11LiveCardRow(first: !checkout.passCoversOrder && line.id == checkout.lines.first?.id, padded: false) { billLine(line) }
                }
                if checkout.showsPromo {
                    L11LiveCardRow(first: false, padded: false) { promoRow }
                }
                L11LiveCardRow(first: false, padded: false) {
                    L11LiveValueRow(PlayCloseCopy.text("合计", "Total", locale), value: money(checkout.total), strong: true, separator: false)
                        .accessibilityIdentifier("topicPurchase.total")
                }
            }
        } footer: {
            if checkout.totalKnown {
                // Largest text: refund rule and party size go one under the other instead of three squeezed columns.
                let stacked: Bool = typeSize.isAccessibilitySize
                let parts: AnyLayout = stacked
                    ? AnyLayout(VStackLayout(alignment: .leading, spacing: 4))
                    : AnyLayout(HStackLayout(spacing: 6))
                parts {
                    refundLabel
                    if checkout.refund != nil && !stacked { Text(verbatim: "·").accessibilityHidden(true) }
                    Text("topicPurchase.people \(checkout.people)")
                }
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityElement(children: .combine)
                .accessibilityIdentifier("topicPurchase.trust")
            }
        }
    }

    /// No price: a refusal gives the server's reason in Chinese and our own line in English, with 重新获取价格 as on the
    /// event sign-up; a failed load has one 重试.
    @ViewBuilder private var priceMissingRow: some View {
        if let refusal = checkout.refusal, !refusal.isEmpty {
            L11LiveLineRow(PlayCloseCopy.text(refusal, "This ticket isn’t available right now", locale), symbol: "exclamationmark.triangle",
                           actionTitle: selected?.kind == .standard ? PlayCloseCopy.text("重新获取价格", "Get the price again", locale) : nil,
                           separator: false) {
                Task { await refreshQuote(promo: promoApplied ? promoDraft : nil) }
            }
            .accessibilityIdentifier("topicPurchase.priceUnknown")
        } else if selected?.kind == .standard {
            L11LiveLineRow(PlayCloseCopy.text("报价加载失败", "Couldn’t load the price", locale), symbol: "exclamationmark.triangle",
                           actionTitle: text("action.retry"), separator: false) {
                Task { await refreshQuote(promo: promoApplied ? promoDraft : nil) }
            }
            .accessibilityIdentifier("topicPurchase.retryPrice")
        } else {
            L11LiveLineRow(text("topicPurchase.unavailable"), symbol: "ticket", separator: false)
                .accessibilityIdentifier("topicPurchase.priceUnknown")
        }
    }

    private func billLine(_ line: TopicPurchaseBillLine) -> some View {
        let label: String
        switch line.kind {
        case .ticket: label = line.serverLabel ?? selected?.shortName ?? ""
        case .promo: label = text("topicPurchase.promo")
        case .club: label = text("topicPurchase.club")
        case .pass: label = text("registration.pass.label")
        }
        let value: String
        if line.kind == .pass {
            value = text("registration.pass.covered")
        } else if line.minus, let amount = line.amount, let yuan = TopicPurchaseMoney.yuan(amount) {
            value = "−" + yuan
        } else {
            value = money(line.amount)
        }
        return L11LiveValueRow(label, value: value, separator: false)
    }

    /// 优惠码: 输入 opens the alert; an accepted code offers 清除; a refused one says why under the title.
    @ViewBuilder private var promoRow: some View {
        if promoBusy {
            L11LiveLineRow(text("topicPurchase.promoBusy"), busy: true, separator: false)
        } else if promoApplied {
            L11LiveLineRow(promoNote ?? text("topicPurchase.promoApplied"), symbol: "checkmark",
                           actionTitle: text("topicPurchase.promoClear"), separator: false) {
                Task { await clearPromo() }
            }
            .accessibilityIdentifier("topicPurchase.promoNote")
        } else {
            L11LiveValueRow(text("topicPurchase.promo"), detail: promoNote, value: PlayCloseCopy.text("输入", "Enter", locale),
                            separator: false) { asksPromo = true }
                .accessibilityIdentifier("topicPurchase.promoRow")
        }
    }

    /// What the player may read before paying: until when, the ticket's rules, the notice the consent refers to.
    @ViewBuilder private var rulesGroup: some View {
        let deadline = checkout.deadlineText.flatMap { $0.isEmpty ? nil : $0 }
        if deadline != nil || !checkout.noticeLines.isEmpty || documentURL != nil {
            L11LiveGroup(PlayCloseCopy.text("购票须知", "Ticket rules", locale)) {
                if let deadline {
                    L11LiveCardRow(first: true) {
                        LabeledContent("topicPurchase.deadline") { Text(verbatim: deadline) }
                    }
                }
                ForEach(Array(checkout.noticeLines.enumerated()), id: \.offset) { index, line in
                    L11LiveCardRow(first: deadline == nil && index == 0) {
                        Text(verbatim: line).fixedSize(horizontal: false, vertical: true)
                    }
                }
                if let documentURL {
                    L11LiveCardRow(first: deadline == nil && checkout.noticeLines.isEmpty) {
                        Link(destination: documentURL) {
                            HStack(spacing: 12) {
                                Text(verbatim: PlayCloseCopy.text("报名信息提供告知", "Sign-up data notice", locale))
                                    .font(.chein(.body, weight: .semibold))
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                Image(systemName: "arrow.up.right")
                                    .font(.chein(.footnote, weight: .semibold))
                                    .foregroundStyle(CheinPaper.ink3)
                                    .accessibilityHidden(true)
                            }
                            .contentShape(Rectangle())
                        }
                        .accessibilityIdentifier("topicPurchase.noticeLink")
                    }
                }
            }
        }
    }

    @ViewBuilder private var refundLabel: some View {
        switch checkout.refund {
        case .full:
            Text("topicPurchase.trustFull")
        case .percent(let value):
            Text("topicPurchase.trustPercent \(value)")
        case .notRefundable:
            Text("topicPurchase.trustNone")
        case nil:
            EmptyView()
        }
    }

    /// Everything decided last: the state of the order, the consent, one main button.
    @ViewBuilder private var dock: some View {
        if let statusLine {
            L11LiveDockLine(statusLine, symbol: "exclamationmark.triangle")
                .accessibilityIdentifier("contextSelfPlay.status")
        }
        if alreadyPurchased {
            L11LiveDockLine(CheinPhoneLinkText.alreadyPurchased.text(lang), symbol: "checkmark.circle.fill")
                .accessibilityIdentifier("topicPurchase.owned")
            L11LiveDockButton(CheinPhoneLinkText.keepPlaying.text(lang), enabled: onPlay != nil) { onPlay?() }
                .accessibilityIdentifier("topicPurchase.keepPlaying")
        } else {
            if let quotedPay, quotedPay > .zero, !purchasesEnabled || !paymentEnabled {
                L11LiveDockLine(text("mp.gate.purchase"))
                    .accessibilityIdentifier("topicPurchase.purchaseOff")
            }
            // Its own consent, never on by default; the same sentence as on the event sign-up.
            L11LiveConsentLine(text("registration.r3.hostShareConsent"), isOn: consented, enabled: canEditConsent) {
                consented.toggle()
            }
            .accessibilityIdentifier("contextSelfPlay.consent")
            L11LiveDockButton(payTitle, enabled: canPay && canCreate, busy: paying, action: submit)
                .accessibilityIdentifier("contextSelfPlay.review")
        }
    }

    private var payTitle: String {
        if payIsFree { return text("topicPurchase.free") }
        guard let quotedPay, let yuan = TopicPurchaseMoney.yuan(quotedPay) else { return text("contextSelfPlay.pay") }
        return text("contextSelfPlay.pay") + " " + yuan
    }

    private var statusLine: String? {
        guard let statusKey else { return nil }
        // The long key text explains the server's checks; the player needs what happened and what to do.
        if statusKey == "contextSelfPlay.notCreated" {
            return PlayCloseCopy.text("订单未提交，请重试", "Order not sent. Try again", locale)
        }
        return text(String.LocalizationValue(statusKey))
    }

    private func retryCatalog() {
        catalogFailed = false
        catalogLoading = true
        catalogAttempt += 1
    }

    private func openCheckout() {
        guard selected != nil else { return }
        phase = .missing
        checkingOut = true
    }

    private func loadCatalog() async {
        var products: [TopicPurchaseCatalogProduct] = []
        // A failed product list is an error with 重试, never a silently shorter list.
        if TopicPurchaseCheckout.seatProductsOpen, let loadProducts {
            do {
                products = try await loadProducts()
            } catch {
                if Task.isCancelled { return }
                catalogFailed = true
                catalogLoading = false
                return
            }
        }
        catalogFailed = false
        options = TopicPurchaseCheckout.listedTicketOptions(topicID: topicID, selfPlay: selfPlay, selfPlayPrice: catalogPrice, products: products)
        if selectionID == nil { selectionID = options.first?.id }
        catalogLoading = false
        // The link form or 投诉建议 was pushed meanwhile; this runs again when the person is back.
        if Task.isCancelled, phoneLink?.coversCheckout == true { return }
        if phoneLink?.takeStalePhone() == true, participantLoaded {
            boundPhone = await loadParticipant?()?.phone
            reportIdentity()
        }
        if !participantLoaded {
            let person = await loadParticipant?()
            boundPhone = person?.phone
            let loadedName = person?.name.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            hasAccountName = !loadedName.isEmpty
            if name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty, hasAccountName { name = loadedName }
            if let draft = phoneLink?.takeDraft() { restore(draft, accountName: loadedName) }
            participantLoaded = true
            reportIdentity()
        }
    }

    /// A rebuilt checkout continues where the person was. The consent stays unticked and the price is read again.
    private func restore(_ draft: TopicCheckoutDraft, accountName: String) {
        let kept = draft.name.trimmingCharacters(in: .whitespacesAndNewlines)
        if !kept.isEmpty {
            name = draft.name
            hasAccountName = kept == accountName
        }
        promoDraft = draft.promoCode
        recheckPromo = draft.promoApplied
        guard let ticket = draft.ticketID, options.contains(where: { $0.id == ticket }) else { return }
        selectionID = ticket
        if draft.checkingOut { openCheckout() }
    }

    private var draft: TopicCheckoutDraft {
        TopicCheckoutDraft(ticketID: selectionID, name: name, promoCode: promoDraft, promoApplied: promoApplied, checkingOut: checkingOut)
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
            if !promoApplied {
                // A sent code the server no longer applies says why; without a code no old note stays.
                promoNote = promo == nil ? nil : promoRefusal(quote.promoErrorMessage)
            }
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
            promoNote = promoApplied ? appLocalized("topicPurchase.promoApplied", locale: locale) : promoRefusal(quote.promoErrorMessage)
        } catch TopicPurchaseQuoteFailure.refused(let message) {
            // `index.js` `promoText(res.msg)`: the server's own sentence; the old price stays.
            phase = previous
            promoNote = promoRefusal(message)
        } catch {
            // No answer says nothing about the code (`index.js` fail: 网络异常，请重试). The code stays to try again.
            phase = previous
            promoNote = PlayCloseCopy.text("网络异常，请重试", "No connection. Try again", locale)
        }
    }

    /// A refused code: the server's sentence on a Chinese page, our own line otherwise.
    private func promoRefusal(_ message: String?) -> String {
        let own = appLocalized("topicPurchase.promoInvalid", locale: locale)
        guard let reason = TopicPurchaseCheckout.playerRefusal(message) else { return own }
        return PlayCloseCopy.text(reason, own, locale)
    }

    private func clearPromo() async {
        promoDraft = ""
        promoNote = nil
        promoApplied = false
        await refreshQuote(promo: nil)
    }

    private func bindPhone() {
        if let phoneLink, phoneLink.offered {
            phoneLink.open(keeping: draft)
        } else if let onBindPhone {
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
        // Creating the order replaces this view; a refused number brings it back with the same input.
        phoneLink?.keep(draft)
        onPay()
    }
}
