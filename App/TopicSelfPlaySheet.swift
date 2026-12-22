import SwiftUI

@MainActor private final class TopicSelfPlayModel: ObservableObject {
    let flow: TopicSelfPlayFlow
    @Published var revision = 0
    init(_ flow: TopicSelfPlayFlow) { self.flow = flow; flow.onChange = { [weak self] in self?.revision += 1 } }
}
private enum TopicRevealDestination: Hashable, Identifiable { case wallet, play; var id: Self { self } }
@MainActor struct TopicSelfPlaySheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.locale) private var locale
    @StateObject private var model: TopicSelfPlayModel
    var orders: (() -> AnyView)? = nil
    var tickets: (() -> AnyView)? = nil
    /// R7-PC-B1-12: 开始游戏 on the pass reveal (MP onRevealPlay → pages/play).
    var play: (() -> AnyView)? = nil
    /// R7-PC-B1-12: marketing-consent reads / opt-in (MP pages/topic/index/index.js:2083-2139). Nil hides the row.
    var consentService: (@MainActor () -> PlayerContentRound4Service?)? = nil
    var loadQuote: (@MainActor (String?) async throws -> TopicPurchaseQuote)? = nil
    var loadProducts: (@MainActor () async throws -> [TopicPurchaseCatalogProduct])? = nil
    var loadParticipant: (@MainActor () async -> TopicPurchaseParticipant?)? = nil
    var onBindPhone: (@MainActor () -> Void)? = nil
    /// Nil or not offered: the phone row stays as it was.
    var phoneLink: TopicCheckoutLinkModel? = nil
    @State private var revealDestination: TopicRevealDestination?
    init(flow: TopicSelfPlayFlow, orders: (() -> AnyView)? = nil, tickets: (() -> AnyView)? = nil, play: (() -> AnyView)? = nil,
         consentService: (@MainActor () -> PlayerContentRound4Service?)? = nil,
         loadQuote: (@MainActor (String?) async throws -> TopicPurchaseQuote)? = nil,
         loadProducts: (@MainActor () async throws -> [TopicPurchaseCatalogProduct])? = nil,
         loadParticipant: (@MainActor () async -> TopicPurchaseParticipant?)? = nil,
         onBindPhone: (@MainActor () -> Void)? = nil,
         phoneLink: TopicCheckoutLinkModel? = nil) {
        _model = StateObject(wrappedValue: TopicSelfPlayModel(flow)); self.orders = orders; self.tickets = tickets; self.play = play
        self.consentService = consentService
        self.loadQuote = loadQuote
        self.loadProducts = loadProducts
        self.loadParticipant = loadParticipant
        self.onBindPhone = onBindPhone
        self.phoneLink = phoneLink
    }
    /// Ticket sheet and quote checkout, until an order exists. Payment continuation stays on the recovery form.
    private var showsComposer: Bool {
        model.flow.registrationID == nil && model.flow.pending == nil && model.flow.phase != .complete
    }
    var body: some View {
        NavigationStack {
            Group {
                if showsComposer {
                    purchaseHost
                } else {
            Form {
                Group {
                    if model.flow.phase == .complete, model.flow.registrationID != nil {
                        // R7-PC-B1-12: MP cy-pass-reveal (index.wxml:511-513) after the order succeeds.
                        Section {
                            if MPCommerceGate.purchasesEnabled {
                            TopicPostPurchaseRevealView(model: TopicPurchaseRevealBuilder.model(topic: model.flow.topic),
                                onWallet: { if tickets != nil { revealDestination = .wallet } },
                                onPlay: { if play != nil { revealDestination = .play } else if tickets != nil { revealDestination = .wallet } })
                                .listRowInsets(EdgeInsets())
                            }
                            // R7-PC-B1-12: after the reveal shows, offer the topic owner's merchant opt-in (owner = topic.memberId).
                            if let consentService {
                                MarketingConsentOfferRow(ownerMemberID: model.flow.topic.ownerMemberID, makeService: consentService)
                            }
                        }
                    }
                    // Mini-program self-play-checkout order: 1 theme head, pass coverage, 2 single purchase,
                    // 3 city passes covering this theme, participant, 7 breakdown.
                    Section {
                        if let cover = model.flow.topic.imageURL, !cover.isEmpty {
                            CYCachedAsyncImage(cover)
                                .frame(maxWidth: .infinity).frame(height: 160).clipped()
                                .listRowInsets(EdgeInsets())
                                .accessibilityHidden(true)
                        }
                        Text(verbatim: model.flow.topic.name).cyText(.sectionTitle)
                            .fixedSize(horizontal: false, vertical: true)
                        if let place = model.flow.topic.addressName, !place.isEmpty {
                            Label { Text(verbatim: place) } icon: { Image(systemName: "mappin.and.ellipse") }
                                .font(.footnote).foregroundStyle(.secondary)
                        }
                    }
                    Section {
                        MPPassCheckoutRows(topicID: model.flow.topic.id) {
                            VStack(alignment: .leading, spacing: 4) {
                                HStack {
                                    Image(systemName: "largecircle.fill.circle").foregroundStyle(.primary).accessibilityHidden(true)
                                    Text("mp.pass.checkout.single").cyText(.cardTitle)
                                    Spacer()
                                    if let total = checkoutModel.total, let text = TopicPurchaseMoney.yuan(total) {
                                        Text(verbatim: text).monospacedDigit()
                                    } else {
                                        Text("topic.priceUnknown")
                                    }
                                }
                                if let deadline = checkoutModel.deadlineText, !deadline.isEmpty {
                                    Text(verbatim: deadline).cyText(.bodyCompact).foregroundStyle(.secondary)
                                }
                            }
                            .accessibilityElement(children: .combine)
                            .accessibilityAddTraits(.isSelected)
                        }
                    }
                    if model.flow.pending == nil {
                        Section("contextSelfPlay.participant") {
                            if model.flow.realName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                                CYRevolutField(label: appLocalized("topicPurchase.name", locale: locale), text: Binding(get: { model.flow.realName }, set: { model.flow.realName = $0; model.flow.changed() }),
                                               placeholder: appLocalized("topicPurchase.namePlaceholder", locale: locale))
                                    .accessibilityIdentifier("contextSelfPlay.name")
                            } else {
                                LabeledContent("topicPurchase.name") { Text(verbatim: model.flow.realName) }
                                    .accessibilityIdentifier("contextSelfPlay.name")
                            }
                            if let mobile = TopicPurchaseParticipant(name: model.flow.realName, phone: model.flow.phone).mainlandMobile,
                               case .masked(let masked) = ProfileBoundPhoneDisplay.masking(mobile) {
                                LabeledContent("topicPurchase.phoneBound") { Text(verbatim: masked) }
                                    .accessibilityIdentifier("contextSelfPlay.phone")
                            } else {
                                ProfileEditGapPhoneBindRow(maskedPhone: nil, onTapBindOrRebind: {})
                                    .accessibilityIdentifier("contextSelfPlay.phone")
                                Text("topicPurchase.bindUnavailable").cyText(.meta)
                            }
                        }.disabled(!model.flow.canEdit)
                        billSection
                        Section {
                            if let document = model.flow.document { Link("contextSelfPlay.noticeLink", destination: document.officialURL) }
                            else { Text("contextSelfPlay.documentUnavailable").cyText(.meta) }
                        }
                    }
                    if model.flow.pending != nil { billSection }
                    if let key = model.flow.messageKey { Section { Text(LocalizedStringKey(key)).accessibilityIdentifier("contextSelfPlay.status") } }
                    if let explanation = model.flow.paymentExplanation {
                        Section { Text(verbatim: explanation).accessibilityIdentifier("contextSelfPlay.payment.unknown") }
                    }
                    if let id = model.flow.registrationID {
                        Section {
                            LabeledContent("contextSelfPlay.order", value: String(id))
                            Button("contextSelfPlay.continuePayment") { Task { await model.flow.prepareExistingPayment() } }.disabled(model.flow.phase == .creating || model.flow.phase == .verifying || model.flow.phase == .complete || model.flow.pending?.paymentAttempted == true)
                            Button("contextSelfPlay.checkOrder") { model.flow.showReadback() }.disabled(model.flow.phase == .creating || model.flow.phase == .verifying)
                            Button("contextSelfPlay.reviewNewOrder") { Task { await model.flow.prepareNewOrderAfterClosure() } }.disabled(model.flow.phase == .creating || model.flow.phase == .verifying)
                            if let orders { NavigationLink("contextSelfPlay.orders") { orders() } }
                            if let tickets { NavigationLink("contextSelfPlay.tickets") { tickets() } }
                        }
                    } else if model.flow.pending != nil, let orders {
                        NavigationLink("contextSelfPlay.orders") { orders() }
                    }
                }
                .listRowBackground(CYDS.Tone.card)
            }
            .scrollContentBackground(.hidden)
            .background(CYDS.Tone.bg)
                }
            }
            .navigationDestination(item: $revealDestination) { destination in
                switch destination {
                case .wallet: if let tickets { tickets() }
                case .play: if let play { play() }
                }
            }
            .navigationTitle("contextSelfPlay.checkoutTitle").navigationBarTitleDisplayMode(.inline)
            .cyTransparentEdgeNav()
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("action.done") { model.flow.leave(); dismiss() } } }
            .task { await openFlow() }
            .onDisappear { if phoneLink?.showsForm != true { model.flow.leave() } }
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
        guard phoneLink?.takeReturn() == true else { await model.flow.open(); return }
        guard model.flow.document == nil else { return }
        let name = model.flow.realName
        await model.flow.open()
        if model.flow.realName.isEmpty { model.flow.realName = name; model.flow.changed() }
    }
    private func pay() {
        guard model.flow.prepare(), let review = model.flow.review else { return }
        Task { await model.flow.confirm(review) }
    }
    /// Fee lines from the quote. A missing quote stays unknown; the catalog price is not shown as the quote.
    private var checkoutModel: TopicPurchaseCheckoutModel {
        TopicPurchaseCheckout.present(.missing, people: 1, ticketName: model.flow.topic.name, kind: .standard)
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
            onPlay: { dismiss() }
        )
    }
    private var billSection: some View {
        Section {
            if checkoutModel.passCoversOrder { Text("mp.pass.checkout.covered") }
            LabeledContent {
                if let total = checkoutModel.total, let text = TopicPurchaseMoney.yuan(total) { Text(verbatim: text).fontWeight(.semibold) }
                else { Text("topic.priceUnknown") }
            } label: { Text("mp.pass.checkout.total").fontWeight(.semibold) }
            Text("contextSelfPlay.paymentNotice").cyText(.meta)
        } header: { Text("mp.pass.checkout.bill") }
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
