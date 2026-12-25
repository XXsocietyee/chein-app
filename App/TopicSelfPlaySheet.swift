import SwiftUI
import CheinDesign
import L11Checkout

@MainActor private final class TopicSelfPlayModel: ObservableObject {
    let flow: TopicSelfPlayFlow
    @Published var revision = 0
    init(_ flow: TopicSelfPlayFlow) { self.flow = flow; flow.onChange = { [weak self] in self?.revision += 1 } }
}
private enum TopicRevealDestination: Hashable, Identifiable { case wallet, orders; var id: Self { self } }
@MainActor struct TopicSelfPlaySheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.locale) private var locale
    @StateObject private var model: TopicSelfPlayModel
    var orders: (() -> AnyView)? = nil
    /// The ticket wallet; after paying it opens on the new registration (r17-L05 ③, MP `signup?regId=`).
    var tickets: (() -> AnyView)? = nil
    var loadQuote: (@MainActor (String?) async throws -> TopicPurchaseQuote)? = nil
    var loadProducts: (@MainActor () async throws -> [TopicPurchaseCatalogProduct])? = nil
    var loadParticipant: (@MainActor () async -> TopicPurchaseParticipant?)? = nil
    var onBindPhone: (@MainActor () -> Void)? = nil
    /// Nil or not offered: the phone row stays as it was.
    var phoneLink: TopicCheckoutLinkModel? = nil
    @State private var revealDestination: TopicRevealDestination?
    @State private var signedUpName = ""
    /// False until the opening reads are done: a kept order never shows as finished before the server says so again.
    @State private var orderRead = false
    /// The wallet or the orders stand on this page; coming back is not a new opening.
    @State private var leftForOrder = false
    init(flow: TopicSelfPlayFlow, orders: (() -> AnyView)? = nil, tickets: (() -> AnyView)? = nil,
         loadQuote: (@MainActor (String?) async throws -> TopicPurchaseQuote)? = nil,
         loadProducts: (@MainActor () async throws -> [TopicPurchaseCatalogProduct])? = nil,
         loadParticipant: (@MainActor () async -> TopicPurchaseParticipant?)? = nil,
         onBindPhone: (@MainActor () -> Void)? = nil,
         phoneLink: TopicCheckoutLinkModel? = nil) {
        _model = StateObject(wrappedValue: TopicSelfPlayModel(flow)); self.orders = orders; self.tickets = tickets
        self.loadQuote = loadQuote
        self.loadProducts = loadProducts
        self.loadParticipant = loadParticipant
        self.onBindPhone = onBindPhone
        self.phoneLink = phoneLink
    }
    /// Ticket sheet and quote checkout, until an order exists; then `orderPage`.
    private var showsComposer: Bool {
        model.flow.registrationID == nil && model.flow.pending == nil && model.flow.phase != .complete
    }
    var body: some View {
        NavigationStack {
            Group {
                if showsComposer {
                    purchaseHost
                } else {
                    orderPage
                }
            }
            .navigationDestination(item: $revealDestination) { destination in
                switch destination {
                case .wallet: if let tickets { tickets() }
                case .orders: if let orders { orders() }
                }
            }
            .toolbar {
                // Nothing is finished while the order is being composed: that page has × instead.
                if !showsComposer {
                    ToolbarItem(placement: .confirmationAction) {
                        // `onDisappear` says goodbye, so the page keeps its face while it closes.
                        Button("action.done") { dismiss() }
                    }
                }
            }
            .task { await openFlow() }
            .onDisappear { if phoneLink?.coversCheckout != true { model.flow.leave() } }
            .modifier(TopicCheckoutLinkPush(model: phoneLink))
            .onChange(of: model.flow.reviewPhoneRefused) { _, refused in
                guard refused else { return }
                phoneLink?.reviewPhoneRefused()
                model.flow.acknowledgeReviewPhoneRefusal()
            }
            .alert(Text(verbatim: model.flow.serverMessage ?? ""), isPresented: Binding(get: { model.flow.serverMessage != nil },
                                                                                      set: { if !$0 { model.flow.dismissServerMessage() } })) {
                Button("cy.ds.gotIt", role: .cancel) {}
            }
            .cySheet(item: Binding(get: { model.flow.paymentReview }, set: { if $0 == nil { model.flow.cancelPaymentReview() } })) { review in Group {
                TopicSelfPlayPaymentReviewSheet(review: review, confirm: { consent in Task { await model.flow.confirmExistingPayment(review, consented: consent) } }, cancel: model.flow.cancelPaymentReview)
            }.cySheet() }
            .cySheet(item: Binding(get: { model.flow.result }, set: { _ in })) { result in
                PaymentProviderReturnSheet(flow: result) { model.flow.closeResult($0) }
                    .cySheet(detents: [.large])
            }
        }
        // Closed while the link form was on top: the page under it is already gone, so it cannot say goodbye itself.
        .onDisappear { if phoneLink != nil { model.flow.leave() } }
    }
    /// Coming back from the link form is not a new checkout: what was typed and ticked stays.
    private func openFlow() async {
        guard phoneLink?.takeReturn() == true else {
            // Back from the wallet: the finished page stays, its order is read again.
            if !(leftForOrder && model.flow.phase == .complete) { orderRead = false; await model.flow.open() }
            leftForOrder = false
            await model.flow.refreshOrder()
            if !Task.isCancelled { orderRead = true }
            return
        }
        // Only the form has the link row: there is no kept order to wait for.
        orderRead = true
        guard model.flow.document == nil else { return }
        let name = model.flow.realName
        await model.flow.open()
        if model.flow.realName.isEmpty { model.flow.realName = name; model.flow.changed() }
    }
    private func pay() {
        guard model.flow.prepare(), let review = model.flow.review else { return }
        signedUpName = review.intent.realName
        Task { await model.flow.confirm(review) }
    }
    private var purchaseHost: some View {
        TopicPurchaseFlowHost(
            topicID: model.flow.topic.id,
            selfPlay: model.flow.topic.selfPlay ?? 0,
            catalogPrice: model.flow.topic.selfPlayPrice,
            topicName: model.flow.topic.name,
            coverURL: model.flow.topic.imageURL,
            place: model.flow.topic.addressName,
            documentURL: model.flow.document?.officialURL,
            statusKey: model.flow.messageKey,
            name: Binding(get: { model.flow.realName }, set: { model.flow.realName = $0; model.flow.changed() }),
            consented: Binding(get: { model.flow.consented }, set: { model.flow.consented = $0; model.flow.changed() }),
            canEditConsent: model.flow.canEdit,
            canCreate: model.flow.canCreate,
            paying: model.flow.phase == .creating,
            purchasesEnabled: MPCommerceGate.purchasesEnabled,
            paymentEnabled: ReleaseMoneyWriteSwitch.paymentEnabled,
            loadQuote: loadQuote,
            loadProducts: loadProducts,
            loadParticipant: loadParticipant,
            onBindPhone: onBindPhone,
            onIdentity: { name, mobile in
                model.flow.realName = name
                model.flow.phone = mobile ?? ""
                model.flow.changed()
            },
            onPay: pay,
            phoneLink: phoneLink,
            // Back to the route page, which reads the topic again and offers to start.
            onPlay: { dismiss() },
            onClose: { model.flow.leave(); dismiss() }
        )
    }
    private func t(_ zh: String, _ en: String) -> String { PlayCloseCopy.text(zh, en, locale) }

    // MARK: The order, once it exists

    /// Approved `checkout-success` when the server confirmed the order; before that its state, amount and one action.
    @ViewBuilder private var orderPage: some View {
        if model.flow.phase == .complete, orderRead { donePage } else { openOrderPage }
    }
    /// The server's amount of this order; nil until it was read.
    private var orderAmount: Decimal? { model.flow.order?.payableAmount }
    private var isFreeOrder: Bool { (orderAmount ?? model.flow.topic.selfPlayPrice) == .zero }
    private var place: String? { model.flow.topic.addressName.flatMap { $0.isEmpty ? nil : $0 } }

    private var donePage: some View {
        L11LiveCheckoutPage(title: "", showsDock: tickets != nil) {
            L11LiveGroup(hasHeader: false, bare: true) { EmptyView() } rows: {
                L11LiveSuccessHeader(kicker: model.flow.topic.name, title: isFreeOrder ? appLocalized("registration.result.success", locale: locale) : t("支付成功", "Paid"),
                                     line: t("票已放入票夹", "Your ticket is in the wallet"))
                L11LiveTicketCard(kicker: model.flow.order?.ticketName, title: model.flow.topic.name, line: place, fields: ticketFields)
                // R7-PC-B1-12: MP cy-pass-reveal (index.wxml:511-513) after the order succeeds. With purchases off
                // the section would hold nothing, so it is not drawn at all.
                if model.flow.phase == .complete, model.flow.registrationID != nil, MPCommerceGate.purchasesEnabled {
                    TopicPostPurchaseRevealView(model: TopicPurchaseRevealBuilder.model(topic: model.flow.topic),
                        onWallet: { if tickets != nil { leave(for: .wallet) } })
                        .padding(.top, 20)
                }
            }
            orderGroup
        } dock: {
            L11LiveDockButton(t("查看票夹", "View ticket wallet"), systemImage: "ticket.fill") { leave(for: .wallet) }
                .accessibilityIdentifier("contextSelfPlay.tickets")
        }
        .accessibilityIdentifier("contextSelfPlay.done")
    }
    private func leave(for destination: TopicRevealDestination) {
        leftForOrder = true
        revealDestination = destination
    }
    private var ticketFields: [L11LiveTicketCard.Field] {
        var fields: [L11LiveTicketCard.Field] = []
        if !signedUpName.isEmpty { fields.append(.init(t("参与人", "Participant"), signedUpName)) }
        fields.append(.init(t("入场", "Entry"), t("出示入场码", "Show code")))
        return fields
    }
    private var orderGroup: some View {
        L11LiveGroup(t("订单", "Order")) {
            if let id = model.flow.registrationID {
                L11LiveCardRow(first: true, padded: false) {
                    L11LiveValueRow(t("订单号", "Order number"), value: orderNumber(id), separator: false)
                }
            }
            if let orderAmount {
                L11LiveCardRow(first: model.flow.registrationID == nil, padded: false) {
                    L11LiveValueRow(amountTitle, value: orderAmount == .zero ? t("免费", "Free") : (TopicPurchaseMoney.yuan(orderAmount) ?? "—"),
                                    separator: false)
                        .accessibilityIdentifier("contextSelfPlay.amount")
                }
            }
            if orders != nil {
                L11LiveCardRow(first: model.flow.registrationID == nil && orderAmount == nil, padded: false) {
                    L11LiveValueRow(appLocalized("contextSelfPlay.orders", locale: locale), value: "", separator: false) { leave(for: .orders) }
                        .accessibilityIdentifier("contextSelfPlay.orders")
                }
            }
        }
    }
    private func orderNumber(_ id: Int) -> String {
        if let number = model.flow.order?.registrationNumber, !number.isEmpty { return number }
        return String(id)
    }
    private var amountTitle: String {
        if isFreeOrder { return t("费用", "Price") }
        return model.flow.phase == .complete ? t("实付", "Paid") : t("应付", "Amount due")
    }

    private var openOrderPage: some View {
        L11LiveCheckoutPage(title: t("订单", "Order"), showsDock: orderAction != nil || orderBusy) {
            L11LiveGroup(hasHeader: false, bare: true) { EmptyView() } rows: {
                L11LiveEventRow(name: model.flow.topic.name, line: place) {
                    if let cover = model.flow.topic.imageURL, !cover.isEmpty {
                        CYCachedAsyncImage(cover)
                    } else {
                        CheinPaper.raised.overlay { Image(systemName: "map").foregroundStyle(CheinPaper.ink2) }
                    }
                }
            }
            L11LiveGroup(hasHeader: false) { EmptyView() } rows: {
                L11LiveStateRow(symbol: orderFace.symbol, title: Text(verbatim: orderFace.title), line: orderFace.line.map { Text(verbatim: $0) })
                    .accessibilityIdentifier("contextSelfPlay.status")
            }
            orderGroup
        } dock: {
            if orderBusy {
                L11LiveDockButton(orderFace.title, enabled: false, busy: true) {}
            } else if let orderAction {
                L11LiveDockButton(orderAction.title, action: orderAction.run)
                    .accessibilityIdentifier(orderAction.id)
            }
        }
    }
    private var orderBusy: Bool {
        [.creating, .verifying].contains(model.flow.phase) || (!orderRead && model.flow.registrationID != nil)
    }
    private var orderIsOver: Bool { model.flow.phase == .failed || [3, 4].contains(model.flow.order?.registrationStatus ?? 0) }
    private var paymentWaits: Bool {
        guard let orderAmount, orderAmount > .zero else { return false }
        return model.flow.phase == .paymentUnavailable && model.flow.pending?.paymentAttempted != true
    }
    private var orderFace: (symbol: String, title: String, line: String?) {
        if orderBusy { return ("clock", t("正在确认", "Confirming"), nil) }
        if model.flow.phase == .changed { return ("person.crop.circle", t("账号已变化", "Account changed"), t("请用原账号打开", "Open it with the original account")) }
        if orderIsOver { return ("xmark.circle", t("订单已关闭", "Order closed"), nil) }
        if paymentWaits {
            let off = model.flow.messageKey == "contextSelfPlay.paymentUnavailable"
            return ("clock", t("待支付", "Awaiting payment"), off ? t("支付暂不可用", "Payment isn’t available right now") : nil)
        }
        if isFreeOrder { return ("clock", t("报名确认中", "Confirming your sign-up"), nil) }
        return ("clock", t("支付结果待确认", "Payment not confirmed yet"), t("请勿重复付款", "Don’t pay again"))
    }
    /// One action: a new order once this one is closed, the payment while it waits, else read the order again.
    private var orderAction: (title: String, id: String, run: () -> Void)? {
        guard model.flow.registrationID != nil, model.flow.phase != .changed else { return nil }
        if orderIsOver {
            return (t("重新下单", "Order again"), "contextSelfPlay.reviewNewOrder", { Task { await model.flow.prepareNewOrderAfterClosure() } })
        }
        if paymentWaits {
            return (appLocalized("contextSelfPlay.continuePayment", locale: locale), "contextSelfPlay.continuePayment",
                    { Task { await model.flow.prepareExistingPayment() } })
        }
        return (t("刷新状态", "Refresh status"), "contextSelfPlay.checkOrder", { model.flow.showReadback() })
    }
}
@MainActor struct TopicSelfPlayUnavailableSheet: View {
    @Environment(\.dismiss) private var dismiss
    let topic: TopicDetail
    var body: some View {
        NavigationStack {
            Form {
                Group {
                    Text(verbatim: topic.name).cyText(.sectionTitle)
                        .fixedSize(horizontal: false, vertical: true)
                    TopicPrice(value: topic.selfPlayPrice, label: "topic.selfPlayPrice")
                    Text("contextSelfPlay.validity")
                    Text("contextSelfPlay.unavailable")
                }
                .listRowBackground(CYDS.Tone.card)
            }
            .scrollContentBackground(.hidden)
            .background(CYDS.Tone.bg)
            .navigationTitle("contextSelfPlay.title").navigationBarTitleDisplayMode(.inline)
            .cyTransparentEdgeNav()
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("action.done") { dismiss() } } }
        }
    }
}

@MainActor private struct TopicSelfPlayPaymentReviewSheet: View {
    let review: TopicSelfPlayPaymentReview
    let confirm: (Bool) -> Void
    let cancel: () -> Void
    @State private var consented = false
    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TopicPrice(value: review.price, label: "topic.selfPlayPrice")
                    Text("contextSelfPlay.paymentNotice")
                    Link("contextSelfPlay.noticeLink", destination: review.document.officialURL)
                }
                .listRowBackground(CYDS.Tone.card)
                Section {
                    Group {
                        Toggle("contextSelfPlay.consent", isOn: $consented)
                    }
                    Button(action: { confirm(consented) }) {
                        Text("contextSelfPlay.continuePayment").frame(maxWidth: .infinity)
                    }
                        .buttonStyle(.cy(.primary))
                        .listRowBackground(Color.clear)
                        .disabled(!consented)
                    Button("action.cancel", role: .cancel, action: cancel)
                }
                .listRowBackground(CYDS.Tone.card)
            }
            .scrollContentBackground(.hidden)
            .background(CYDS.Tone.bg)
            .navigationTitle("contextSelfPlay.review")
            .navigationBarTitleDisplayMode(.inline)
            .cyTransparentEdgeNav()
        }
    }
}
