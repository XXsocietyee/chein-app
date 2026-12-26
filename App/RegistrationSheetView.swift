import SwiftUI
import CheinDesign
import CheinRoute
import L11Checkout

/// Design fixtures (`t5-baoming`) render as a screenshot of the real page: the 离线演示 note is hidden there while
/// the offline-fixture creation policy still keeps every write offline. UI-test fixtures keep the note.
private struct RegistrationHidesFixtureNoticeKey: EnvironmentKey { static let defaultValue = false }
extension EnvironmentValues {
    var registrationHidesFixtureNotice: Bool {
        get { self[RegistrationHidesFixtureNoticeKey.self] }
        set { self[RegistrationHidesFixtureNoticeKey.self] = newValue }
    }
}

/// A page the sign-up pushes from one of its own rows. Kept in the sheet's state (not a view-based link), so the push
/// counts as covering the sheet: 返回 finds the typed name and phone, the ticket, the quote and its countdown as they
/// were, and nothing is opened or sent anew.
enum RegistrationOwnPage: Hashable {
    /// 查看我的报名 (approved `checkout@already`: push `participation-list`).
    case mySignups
    /// 账号隐私 under the sign-up consent.
    case accountPrivacy
    /// 查看订单 of the result (QA-557: `order-detail`).
    case order(Int)

    /// The native page that owns the destination, and its parameters.
    var pageID: String {
        switch self {
        case .mySignups: return "participation-list"
        case .accountPrivacy: return "privacy"
        case .order: return "order-detail"
        }
    }
    var params: [String: String] {
        if case .order(let id) = self { return ["id": String(id)] }
        return [:]
    }
}

@MainActor
private final class RegistrationSheetModel: ObservableObject {
    let flow: RegistrationUIFlow
    @Published private(set) var revision: UInt64 = 0
    init(flow: RegistrationUIFlow) {
        self.flow = flow
        flow.onChange = { [weak self] in self?.revision &+= 1 }
    }
}

/// Inject the stable session-owned coordinator; never allocate one in a sheet builder.
/// Production needs an independent scoped grant; default creation and waitlist writes stay off.
@MainActor
struct RegistrationSheetView: View {
    @Environment(\.complianceSignupDestination) private var complianceSignupDestination
    @Environment(\.registrationMySignupsDestination) private var mySignupsDestination
    @Environment(\.dismiss) private var dismiss
    @Environment(\.locale) private var locale
    /// Design fixtures only (offline bundled MP cover); production never sets it.
    @Environment(\.e1ActivityHeroFixtureCover) private var fixtureCover
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.offlineWriteSession) private var offlineWriteSession
    @Environment(\.registrationHidesFixtureNotice) private var hidesFixtureNotice
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    /// Coordinator 07:45 (P32): a design fixture renders the Release sheet, where money is on, so the fee rows, the
    /// Pay with row and the method-labelled button ("Pay ¥12.50 with WeChat Pay") show; `.offlineFixture` keeps writes offline.
    private var paymentsOpen: Bool { PlayAreaPopupCopy.paymentsOpen || hidesFixtureNotice }
    /// fix-1128-alipay (P0-4 / P32): Alipay app pay; offered only when the quote lists `APP_ALIPAY`.
    @Environment(\.registrationAlipayPay) private var alipayPay
    /// The WeChat hand-off of the session: says whether WeChat is installed and can take the order.
    @Environment(\.registrationAppPay) private var appPay
    @StateObject private var model: RegistrationSheetModel
    @FocusState private var focusedField: Field?
    @State private var showingConfirmation = false
    @State private var showingNonRefundable = false
    @State private var nonRefundableConfirmed = false
    @State private var showingWaitlistCancellation = false
    @State private var showingAddParticipant = false
    @State private var showingTicketSheet = false
    @State private var showingParticipantSheet = false
    /// 管理参与人 from the participant page (MP `cy-sheet` footer 管理参与人信息).
    @State private var showingManageParticipants = false
    @State private var showingPaymentPending = false
    @State private var showingPromoAlert = false
    /// A payment that left the app has no known result yet (pay rows report it); only then 支付结果待确认 shows.
    @State private var paymentUnknown = false
    /// Last answer of the WeChat hand-off (installed and new enough).
    @State private var weChatReady = true
    /// The matching order of 核对我的订单 being shown.
    @State private var uncertainOrderID: Int?
    /// 查看我的报名, 账号隐私 or 查看订单 being shown (pushed from page state).
    @State private var ownPage: RegistrationOwnPage?
    /// The venue whose meeting-point sheet is open (shared map rows, #1030).
    @State private var placeSheet: String?
    @State private var toastMessage: String?
    /// Last `payment-readiness` answer for the selected paid ticket (acceptance R2 F-02).
    @State private var paymentReadiness: RegistrationPaymentReadiness?
    @State private var payMethod: RegistrationPayMethod?
    @State private var orderDestination: RegistrationWaitlistOrderVisit?
    @State private var resultOrderDestination: RegistrationResultOrderPresentation?
    @State private var recoveredOrderDestination: RegistrationRecoveredOrderPresentation?
    private let participantReader: (any ProfileReading)?
    private let orderReader: (any ProfileReading)?
    /// MP `baoming?ticketId=` (R7-PC-C2-3): the ticket the link names is selected when the sheet opens.
    private var preselectedTicketID: Int? = nil
    private let participantCoordinator: ParticipantMutationCoordinator?
    private enum Field { case name, phone }

    init(activity: ActivityDetail, coordinator: RegistrationCoordinator,
         participantReader: (any ProfileReading)? = nil,
         orderReader: (any ProfileReading)? = nil,
         participantCoordinator: ParticipantMutationCoordinator? = nil,
         currentIdentity: @escaping () -> ProfileReadIdentity?, quoteEnabled: Bool = false,
         creationPolicy: RegistrationUICreationPolicy = .disabled,
         waitlistService: (any RegistrationWaitlistServing)? = nil,
         couponUsability: (() async throws -> [CouponUsabilityRow])? = nil,
         availablePoints: (() -> Int?)? = nil,
         preselectedTicketID: Int? = nil,
         onReadback: @escaping (RegistrationStatusSnapshot) -> Void = { _ in }) {
        self.orderReader = orderReader
        self.preselectedTicketID = preselectedTicketID
        self.participantReader = participantReader; self.participantCoordinator = participantCoordinator
        self.couponUsability = couponUsability
        _model = StateObject(wrappedValue: RegistrationSheetModel(flow: {
            let flow = RegistrationUIFlow(
                activity: activity, coordinator: coordinator, participantReader: participantReader,
                currentIdentity: currentIdentity, quoteEnabled: quoteEnabled,
                creationPolicy: creationPolicy, waitlistService: waitlistService, onReadback: onReadback)
            flow.availablePoints = availablePoints
            // MKT-2-1: a pass's 去报名 starts on the pass ticket (MP `baoming?ticketId`); unknown ids are ignored.
            if let preselectedTicketID { flow.selectTicket(id: preselectedTicketID) }
            return flow
        }()))
    }
    #if DEBUG
    /// Offline fixture-only injection keeps the real view/controller clock and guards intact.
    init(fixtureFlow: RegistrationUIFlow) {
        participantReader = nil; participantCoordinator = nil; orderReader = nil
        couponUsability = nil
        _model = StateObject(wrappedValue: RegistrationSheetModel(flow: fixtureFlow))
    }
    #endif
    private var flow: RegistrationUIFlow { model.flow }
    private let couponUsability: (() async throws -> [CouponUsabilityRow])?
    @State private var couponPhase: CouponUsabilityPhase = .loading
    /// MP baoming `retryActivityInfo`: bumps the activity-info read without leaving the sheet.
    @State private var activityInfoAttempt = 0
    /// Set only after this sheet's `api/activity/info` read fails. The subtitle is that read's `loadErrorMsg`.
    @State private var activityInfoFailure: RegistrationActivityInfoSubtitle?
    /// Native audit 1224 #21: a pull's own activity-info read (it never sets `activityInfoFailure`) and its waiter.
    @State private var activityPull = 0
    @State private var pullWaiter = RegistrationPullWaiter()
    /// pq-social: the 优惠码 input (MP `promoCodeDraft`), upper-cased by the flow when it is used.
    @State private var promoDraft = ""
    var body: some View {
        // Observe the controller notification even though its fields live in a reference type.
        let _ = model.revision
        // pq-social: no default iOS Form (std-refs). Every section — this sheet's and the ones embedded from the
        // pay / promotion / readiness / offline-write views — draws as a Liquid Dark grouped card on the canvas.
        RegistrationLiquidSections(title: pageTitle, showsDock: showsCheckoutBar || confirmedRegistrationID != nil, dock: {
            // `checkout-success`: 查看票夹 is the page's one main button.
            if let confirmedRegistrationID { RegistrationTicketDock(registrationID: confirmedRegistrationID) } else { checkoutBar }
        }) {
            if flow.creationPolicy.isOfflineFixture && !hidesFixtureNotice {
                Section { Label("registration.form.fixtureNotice", systemImage: "testtube.2").cyText(.body) }
            }
            if !flow.hasCurrentSession {
                // Signed out or another account: one page state, no writes (standard E).
                Section {
                    // ui-3: one short title and the app's normal sign-in; the sheet reads again on the new identity
                    // (`.task(id: flow.identity)` opens the flow anew).
                    L11LiveStatus(symbol: "person.crop.circle",
                                  title: PlayCloseCopy.text("登录后继续报名", "Sign in to continue", locale),
                                  actionTitle: PlayCloseCopy.text("登录", "Sign in", locale),
                                  action: { PlayerJourneySignInBridge.shared.request() })
                        .accessibilityIdentifier("registration.form.signIn")
                        .registrationBareRow()
                }
            } else {
                // Source checkout banner: shown, never blocking (the viewer may register someone else).
                CYScreenOfflineWriteSection(
                    routes: ["/api/registration/create", "/api/compliance/consents"],
                    session: offlineWriteSession.session
                )
                alreadyRegisteredSection
                if flow.hasRetainedIntent {
                    // ui-3: a confirmed result is the `checkout-success` page — header first, no event row.
                    if !resultConfirmed { activitySection }
                    RegistrationOperationSections(flow: flow,revision:model.revision,orderReader:orderReader,payMethod:chosenPayMethod,
                                                  uncertainOrderID: $uncertainOrderID, ownPage: $ownPage)
                    resultOrderSection
                } else if case .pending(let registrationID) = flow.durableCreation {
                    activitySection
                    Section("registration.form.outcomeUnknown") {
                        Text("registration.waitlist.retainedOrder")
                        if registrationID != nil {
                            RegistrationPaperAction("registration.waitlist.readRetainedOrder") { Task { await flow.readDurableStatus() } }
                                .disabled(flow.isReadingStatus)
                        }
                        if flow.isReadingStatus { RegistrationPaperBusy("registration.form.readingStatus") }
                        if flow.durableStatusFailed {
                            Text(verbatim: PlayCloseCopy.text("报名状态加载失败", "Couldn’t load the sign-up status", locale))
                                .accessibilityIdentifier("registration.recovered.statusUnavailable")
                            if let row = RequestReferenceRow(pathFragment: "/api/registration/info") { row }
                        }
                        if let snapshot = flow.durableStatus {
                            Text(LocalizedStringKey(RegistrationUIStatus.registrationKey(snapshot.registrationStatus)))
                        }
                    }
                    if case .pending(let regID?) = flow.durableCreation, let snapshot = flow.durableStatus, snapshot.paymentStatus != 2 {
                        RegistrationPaySection(
                            registrationID: regID,
                            payableAmount: flow.selectedTicket?.price,
                            quote: flow.quoteState.quoteValue,
                            quoteReceivedAt: flow.currentQuoteReceivedAt,
                            consented: flow.consented,
                            requiresFreshQuote: false,
                            channel: RegistrationAppPayResolver.inAppChannel,
                            onExpiredRebuild: { Task { await flow.requestQuote() } },
                            payMethod: effectivePayMethod,
                            onSettled: { Task { await flow.readDurableStatus() } }
                        )
                    }
                    recoveredOrderSection
                } else {
                    // Approved order (zzz-r2-1219f.js `checkout`, CheckoutView.loaded): event → 参与人 → (closed) →
                    // 候补 / 主持预约 when sold out → 费用 → 优惠 → 包含 → 退款与购票规则; consent + 付款 live in the dock.
                    if flow.activity.tickets.isEmpty {
                        noTicketsBlock
                    } else {
                        activitySection
                        participantSection
                        signupClosedBlock
                        hostReservationSection
                        waitlistSection
                        quoteSection
                        if flow.selectedTicket != nil {
                            G6PromotionCatalogSection(activityID: flow.activity.summary.id,
                                                      rewardCouponName: flow.quoteState.quoteValue?.completeRewardCouponName)
                        }
                        deliverySection
                        refundTiersSection
                        RegistrationPaymentReadinessSection(price: readinessProbePrice,
                                                            onResult: { paymentReadiness = $0 })
                        confirmationSection
                    }
                }
            }
        }
        .scrollDismissesKeyboard(.interactively)
        .modifier(G6PromotionCatalogLoader(activityID: flow.activity.summary.id))
        .task(id: flow.identity) { await reloadCoupons() }
        // #21: pulling down reads activity, participants and price again; sheets and pushes attach further out, so
        // they do not inherit this refresh action.
        .refreshable { await pullRefresh() }
        .listStyle(.insetGrouped)
        .contentMargins(.bottom, CYDS.Space.x4, for: .scrollContent)
        .scrollContentBackground(.hidden)
        .background(CheinPaper.ground.ignoresSafeArea())
        .themeDomain(.player)
        .cyDomainPageBackground()
        // Approved `checkout`: system back, then the 34 pt large title 结算 that glides to the bar on scroll.
        // `checkout-success`: no title, no back, 完成 on the right that leaves the sign-up.
        .navigationTitle(pageTitle)
        .navigationBarTitleDisplayMode(resultConfirmed ? .inline : .large)
        .navigationBarBackButtonHidden(resultConfirmed)
        .toolbar {
            if resultConfirmed {
                ToolbarItem(placement: .topBarTrailing) {
                    Button(PlayCloseCopy.text("完成", "Done", locale)) { dismiss() }
                        .accessibilityIdentifier("registration.result.done")
                }
            }
        }
        .onPreferenceChange(RegistrationPayUnknownKey.self) { paymentUnknown = $0 }
        .onAppear { readWeChat() }
        .onChange(of: scenePhase) { _, phase in if phase == .active { readWeChat() } }
        .cyHideTabBar()
        .cyToast(verbatimMessage: $toastMessage)
        // Approved `promoRow` alert: field, 使用, 取消. 使用 sends the same quote request as before (`applyPromoCode`).
        .alert(PlayCloseCopy.text("优惠码", "Promo code", locale), isPresented: $showingPromoAlert) {
            TextField(PlayCloseCopy.text("输入优惠码", "Enter a code", locale), text: $promoDraft)
                .textInputAutocapitalization(.characters)
                .autocorrectionDisabled()
                .accessibilityIdentifier("registration.promo.input")
            Button(PlayCloseCopy.text("使用", "Apply", locale)) { Task { await flow.applyPromoCode(promoDraft) } }
                .accessibilityIdentifier("registration.promo.apply")
            Button(PlayCloseCopy.cancel(locale), role: .cancel) {}
        }
        .environment(\.registrationPayMethodChoice, effectivePayMethod)
        .modifier(RegistrationSelectionHaptics(ticket: flow.selectedTicketID, participant: flow.selectedParticipantID,
                                               consented: flow.consented))
        // v3 §7 tier 2: layered native sheets (grabber + detents, no close button) for 选择票种 / 选择参与人信息.
        .cheinSheet(isPresented: $showingTicketSheet, kind: .medium) { ticketSheetContent }
        .cheinSheet(isPresented: Binding(get: { placeSheet != nil }, set: { if !$0 { placeSheet = nil } }), kind: .medium) {
            if let placeSheet {
                L11LiveAddressSheet(name: placeSheet, address: placeSheet, point: eventPoint, onClose: { self.placeSheet = nil })
            }
        }
        // Approved `participant-pick` is a pushed page (system back, large title 参与人, + in the bar).
        .navigationDestination(isPresented: $showingParticipantSheet) { participantPickPage }
        // A matching order of 核对我的订单, pushed from page state (ui-3 review 12-24): read-only order detail.
        .navigationDestination(item: $uncertainOrderID) { id in
            // QA-557: the native order-detail (live page with cancel, refund and entry code); the old read-only
            // detail only where no lane owns the page (previews, design fixtures).
            if let orderReader {
                CheinRoutedPage(id: "order-detail", params: ["id": String(id)]) { ProfileOrderDetailView(id: id, reader: orderReader) }
                    .environment(\.cheinPushedPage, true)
            }
        }
        // 查看我的报名, 账号隐私, 查看订单: native pages pushed over the form, which 返回 finds unchanged.
        .navigationDestination(item: $ownPage) { page in ownPageView(page) }
        .onChange(of: flow.identity) { _, _ in uncertainOrderID = nil }
        .onChange(of: flow.identity) { _, _ in ownPage = nil }
        .onChange(of: flow.hasRetainedIntent) { _, retained in if !retained { uncertainOrderID = nil } }
        .overlay { systemDialogs }
        .background {
            // Design fixtures have no session. Production inherits AppSession from SessionRegistrationSheet.
            if fixtureCover == nil, !flow.creationPolicy.isOfflineFixture {
                RegistrationActivityInfoRefresh(activityID: flow.activity.summary.id, attempt: activityInfoAttempt,
                                                pull: activityPull, onPulled: { pullWaiter.finish($0, answer: $1) }) { subtitle in
                    activityInfoFailure = subtitle
                }
            }
        }
        .overlay {
            if let failure = activityInfoFailure {
                activityLoadFailure(failure)
            }
        }
        .modifier(RegistrationOrderAndLifecycleModifier(
            flow: flow,
            preselectedTicketID: preselectedTicketID,
            orderReader: orderReader,
            participantReader: participantReader,
            participantCoordinator: participantCoordinator,
            scenePhase: scenePhase,
            orderDestination: $orderDestination,
            resultOrderDestination: $resultOrderDestination,
            recoveredOrderDestination: $recoveredOrderDestination,
            showingAddParticipant: $showingAddParticipant,
            showingWaitlistCancellation: $showingWaitlistCancellation,
            showingConfirmation: $showingConfirmation,
            showingNonRefundable: $showingNonRefundable,
            nonRefundableConfirmed: $nonRefundableConfirmed,
            coveredByOwnPage: coveredByOwnPage || ownPage != nil
        ))
        .accessibilityIdentifier("registration.form.sheet")
        .cyDomainScreen(.player)
    }
    /// A page this sheet pushes itself (参与人, 核对我的订单 › order) covers it: the form disappears without being left.
    /// 查看我的报名, 账号隐私 and 查看订单 (`ownPage`) cover it in the same way.
    private var coveredByOwnPage: Bool { showingParticipantSheet || uncertainOrderID != nil }
    /// The native page that owns `page` (system back, its own title); the old screen only where no lane owns the id
    /// (previews, design fixtures, CheinHost).
    @ViewBuilder private func ownPageView(_ page: RegistrationOwnPage) -> some View {
        switch page {
        case .mySignups:
            CheinRoutedPage(id: page.pageID, params: page.params) {
                if let mySignupsDestination { mySignupsDestination() }
            }
            .environment(\.cheinPushedPage, true)
        case .accountPrivacy:
            CheinRoutedPage(id: page.pageID, params: page.params) {
                if let complianceSignupDestination { complianceSignupDestination() }
            }
            .environment(\.cheinPushedPage, true)
        case .order(let id):
            if let orderReader {
                CheinRoutedPage(id: "order-detail", params: ["id": String(id)]) {
                    ProfileOrderDetailView(id: id, reader: orderReader)
                }
                .environment(\.cheinPushedPage, true)
            }
        }
    }
    /// 选择票种 in the kit's sheet frame (MP `cy-session-picker` + `baoming.wxml` `openTicketSheet`); commits on tap.
    private var ticketSheetContent: some View {
        L11LiveTicketSheet(
            options: ReleaseCommerce.selectableTickets(flow.activity.tickets, paymentOpen: paymentsOpen).map(ticketOption),
            selectedID: flow.selectedTicketID,
            onPick: { id in
                showingTicketSheet = false
                if flow.selectTicket(id: id) { Task { await flow.requestQuote() } }
            },
            onClose: { showingTicketSheet = false }
        )
        .themeDomain(.player)
    }
    /// Session meta and what is left (or 已售罄); only values the ticket gives.
    private func ticketOption(_ ticket: ActivityTicket) -> L11LiveTicketOption {
        var parts: [String] = []
        if let meta = ticketSessionMeta(ticket) { parts.append(meta) }
        if ticket.isSoldOut {
            parts.append(PlayCloseCopy.text("已售罄", "Sold out", locale))
        } else if let left = ticket.remainingInventory {
            parts.append(PlayCloseCopy.text("剩余 \(left) 张", "\(left) left", locale))
        }
        return L11LiveTicketOption(id: ticket.id, name: ticket.name, line: parts.isEmpty ? nil : parts.joined(separator: " · "),
                                   price: ticketPriceText(ticket.price), off: !flow.canPick(ticket))
    }
    /// The approved `participant-pick` page for the live list (MP baoming.wxml:326-352 states: loading, 加载失败 + 重试,
    /// 暂未更新 + 重试, rows, 还没有参与人 + 新增, 管理参与人信息). The choice applies on 确认, as `selectParticipant`.
    private var participantPickPage: some View {
        L11LiveParticipantPick(
            phase: participantPickPhase,
            people: flow.participants.map { L11LivePerson(id: $0.id, name: $0.fullName, phone: Self.maskedPhone($0.mobilePhone)) },
            selectedID: selectedParticipantRow?.id,
            stale: flow.participantsStale,
            onConfirm: { id in
                showingParticipantSheet = false
                // MP baoming.js selectAddress closes the popup silently (no toast); the row shows the pick.
                flow.selectParticipant(id: id)
            },
            onAdd: addParticipantAction(),
            onManage: manageParticipantsAction(),
            onRetry: { Task { await flow.loadParticipants() } }
        )
        .navigationDestination(isPresented: $showingManageParticipants) {
            if let participantReader {
                // MP `cy-sheet` footer 管理参与人信息 → pages/address?mode=participant; the list re-reads on the way back.
                ProfileParticipantsView(reader: participantReader, coordinator: participantCoordinator)
                    .onDisappear { Task { await flow.loadParticipants() } }
            }
        }
        .accessibilityIdentifier("registration.participantSheet")
    }
    private func addParticipantAction() -> (() -> Void)? {
        guard canAddParticipant else { return nil }
        return { showingAddParticipant = true }
    }
    private func manageParticipantsAction() -> (() -> Void)? {
        guard participantReader != nil else { return nil }
        return { showingManageParticipants = true }
    }
    private var participantPickPhase: L11LivePickPhase {
        if flow.participantsState == .loading && flow.participants.isEmpty { return .loading }
        if flow.participantsState == .unavailable { return .failed }
        return .ready
    }
    private var canAddParticipant: Bool {
        guard let participantReader, let participantCoordinator, participantReader.isConfigured,
              participantReader.identity != nil, participantReader.identity == participantCoordinator.identity else { return false }
        return participantCoordinator.canPrepare && flow.canEdit
    }
    @ViewBuilder private var recoveredOrderSection: some View {
        if let destination = flow.recoveredOrderDestination, let orderReader {
            let readIdentity = orderReader.identity
            Section {
                RegistrationPaperAction("profile.orders.detail") {
                    guard recoveredOrderDestination == nil, resultOrderDestination == nil, orderDestination == nil,
                          scenePhase == .active, flow.recoveredOrderDestination == destination,
                          orderReader.identity == readIdentity, orderReader.isConfigured else { return }
                    recoveredOrderDestination = .init(destination: destination, readIdentity: readIdentity)
                }
                .disabled(scenePhase != .active || !orderReader.isConfigured ||
                    orderReader.identity?.accountID != destination.identity.accountID ||
                    orderReader.identity?.epoch != destination.identity.epoch)
                .accessibilityIdentifier("registration.recovered.openOrder")
            }
        }
    }
    @ViewBuilder private var resultOrderSection: some View {
        if let destination = flow.resultOrderDestination, let orderReader {
            let readIdentity = orderReader.identity
            Section {
                RegistrationPaperAction("profile.orders.detail") {
                    guard resultOrderDestination == nil, orderDestination == nil,
                          scenePhase == .active, flow.resultOrderDestination == destination,
                          orderReader.identity == readIdentity, orderReader.isConfigured else { return }
                    resultOrderDestination = .init(destination: destination, readIdentity: readIdentity)
                }
                .disabled(scenePhase != .active || !orderReader.isConfigured ||
                    orderReader.identity?.accountID != destination.identity.accountID ||
                    orderReader.identity?.epoch != destination.identity.epoch)
                .accessibilityIdentifier("registration.result.openOrder")
                if paymentsOpen && paymentUnknown && !resultConfirmed {
                    Button {
                        showingPaymentPending = true
                    } label: {
                        Text(verbatim: PlayCloseCopy.text("支付结果待确认", "Payment status pending", locale))
                            .cyText(.caption, weight: .semibold)
                            .foregroundStyle(CheinPaper.ink)
                    }
                    .accessibilityIdentifier("registration.result.paymentPendingModal")
                }
            }
        }
    }
    /// The create answer as the player sees it, while the sheet holds that answer.
    private var resultDisplay: RegistrationReceiptDisplay? {
        guard flow.hasRetainedIntent, case .responseReceived(_, let result) = flow.creationState else { return nil }
        return RegistrationReceiptDisplay(result: result, readback: flow.readbackState)
    }
    /// Paid or free and read back: the page becomes `checkout-success`.
    private var resultConfirmed: Bool { resultDisplay?.confirmed == true }
    private var confirmedRegistrationID: Int? {
        guard resultConfirmed, case .responseReceived(_, let result) = flow.creationState else { return nil }
        return result.registrationID
    }
    /// 结算 for the form, 报名已提交 while the answer waits for payment or the read-back, none for a done result.
    private var pageTitle: String {
        if resultConfirmed { return "" }
        if resultDisplay != nil { return appLocalized("registration.result.submitted", locale: locale) }
        return appLocalized("registration.form.title", locale: locale)
    }
    @ViewBuilder private var alreadyRegisteredSection: some View {
        if RegistrationCheckoutFacts(activity: flow.activity, ticket: flow.selectedTicket).viewerAlreadyRegistered {
            Section {
                // Approved `already` status row: 你已报名这场活动, then the way to the sign-ups.
                Label("registrationParity.alreadyRegistered", systemImage: "checkmark")
                    .font(.chein(.body, weight: .semibold))
                    .foregroundStyle(CheinPaper.ink)
                    .accessibilityIdentifier("registration.alreadyRegistered")
                // Source goMySignups: an entry only, never an automatic redirect.
                if mySignupsDestination != nil {
                    Button { ownPage = .mySignups } label: { Text("registration.w206.viewMySignups") }
                        .accessibilityIdentifier("registration.viewMySignups")
                }
            }
        }
    }
    /// The approved `checkout` event row (zzz-r2-1219f.js `checkout`, `CheckoutView.eventRow`): 48 pt cover, name,
    /// `date · place`. The place is the ticket's 集合点 when it gives one, else the venue, else 位置待确认 (never a dash).
    /// The row opens Maps only when there is a venue (MP baoming.wxml:100 `onAddressTap`).
    private var activitySection: some View {
        let checkout = RegistrationCheckoutFacts(activity: flow.activity, ticket: flow.selectedTicket)
        let summary = flow.activity.summary
        let name = summary.name.trimmingCharacters(in: .whitespacesAndNewlines)
        let start = summary.startDate.flatMap { $0.isEmpty ? nil : $0 }
        let dateText = PlaceTimeLive.cardDate(summary.placeTime, utc: summary.placeTime.startAtUtc, chinaText: start, locale: locale) ?? QuestifyCardText.date(start, locale: locale, displayTimeZone: .current) ?? start
        let place = checkout.venue.flatMap { CheinMapApp.usable($0) }
        let title = name.isEmpty ? appLocalized("registrationParity.activityNamePending", locale: locale) : name
        let row = L11LiveEventRow(name: title, line: eventLine(date: dateText, checkout: checkout), action: placeAction(place)) {
            eventCover(summary: summary, name: name)
        }
        // The row opens the meeting-point sheet, not the map (ui-3).
        .accessibilityHint(place == nil ? Text(verbatim: "") : Text(verbatim: PlayCloseCopy.text("打开集合点", "Opens the meeting point", locale)))
        return Section {
            // Source: the session's 集合点 shows only when the selected ticket supplies it.
            if checkout.meetingPoint != nil {
                row.accessibilityIdentifier("registration.activity.meetingPoint").registrationBareRow()
            } else {
                row.accessibilityIdentifier("registration.activity.venue").registrationBareRow()
            }
        }
    }

    /// `date · place`: 集合点 of the ticket when set (`registrationParity.meetingPointValue`), else the venue, else 位置待确认.
    private func eventLine(date: String?, checkout: RegistrationCheckoutFacts) -> String {
        let place: String
        if let meetingPoint = checkout.meetingPoint {
            place = meetingPoint
        } else if let venue = checkout.venue {
            place = venue
        } else {
            place = appLocalized("activityParity.header.meetingPointUnconfirmed", locale: locale)
        }
        return [date, place].compactMap { $0 }.joined(separator: " · ")
    }

    /// The event's coordinates, unchanged, when the summary says they are valid (ui-3 review 12-24 point 3, #1062);
    /// otherwise the map rows search the venue text, as before.
    private var eventPoint: CheinMapPoint? {
        let summary = flow.activity.summary
        guard summary.hasValidCoordinates else { return nil }
        return CheinMapPoint(latitude: summary.latitude, longitude: summary.longitude)
    }
    /// ui-3 (#1030): the venue opens the meeting-point sheet with the shared map rows; no usable venue, no action.
    private func placeAction(_ place: String?) -> (() -> Void)? {
        guard let place else { return nil }
        return { placeSheet = place }
    }

    @ViewBuilder private func eventCover(summary: ActivitySummary, name: String) -> some View {
        if QuestifyCardArtwork.safeURL(summary.imageURL) == nil, let fixtureCover {
            fixtureCover.resizable().scaledToFill()
        } else {
            E1CoverArt(seed: name, symbol: "ticket", imageURL: summary.imageURL, debugLabel: false,
                       fallbackImage: MPAsset.BannerCover.coverRoute, fallbackFills: false) // MP baoming.wxml:85
        }
    }

    /// Formats time / session meta for a ticket card from its session timestamps, meeting point, or description.
    private func ticketSessionMeta(_ ticket: ActivityTicket) -> String? {
        var parts: [String] = []
        if let placed = PlaceTimeLive.cardRange(PlaceTimeLive.fields(ticket.placeTime, parent: flow.activity.summary.placeTime), start: ticket.startTime, end: ticket.endTime, locale: locale) { parts.append(placed) } else if let start = ticket.startTime?.trimmingCharacters(in: .whitespacesAndNewlines), !start.isEmpty {
            let formattedStart = QuestifyCardText.date(start, locale: locale, displayTimeZone: .current) ?? start
            if let end = ticket.endTime?.trimmingCharacters(in: .whitespacesAndNewlines), !end.isEmpty {
                let formattedEnd = QuestifyCardText.date(end, locale: locale, displayTimeZone: .current) ?? end
                parts.append("\(formattedStart) – \(formattedEnd)")
            } else {
                parts.append(formattedStart)
            }
        }
        if let point = ticket.meetingPoint, !point.isEmpty {
            parts.append(point)
        } else if parts.isEmpty, let desc = ticket.description?.trimmingCharacters(in: .whitespacesAndNewlines), !desc.isEmpty {
            parts.append(desc)
        }
        return parts.isEmpty ? nil : parts.joined(separator: " · ")
    }
    private func ticketPriceText(_ price: Decimal?) -> String {
        guard let price, !price.isNaN, price >= .zero else { return appLocalized("registration.sheet.priceTBC", locale: locale) }
        if price == .zero { return appLocalized("registration.sheet.free", locale: locale) }
        return RegistrationUIMoney.display(price, locale: locale, currencyCode: RegistrationUIMoney.yuanCurrencyCode)
            ?? appLocalized("registration.sheet.priceTBC", locale: locale)
    }
    /// Confirm-dialog amount. The quoted amount is shown even while online payment is closed (the block reason says
    /// so); an unknown amount reads 价格待定, never a bare dash (coordinator 01:50, OWNER GOAL 03:45 P0).
    private func gatedPayAmount(_ amount: Decimal?, currency: String?) -> String {
        guard let amount else { return appLocalized("registration.sheet.priceTBC", locale: locale) }
        if amount == .zero { return appLocalized("registration.sheet.free", locale: locale) }
        return RegistrationUIMoney.display(amount, locale: locale, currencyCode: RegistrationUIMoney.payableDisplayCode(currency))
            ?? appLocalized("registration.sheet.priceTBC", locale: locale)
    }
    /// Confirm, 本单不可退 and 退出候补 use the Revolut confirm modal system.
    /// Native audit 1224 #8: the four sign-up confirms are the app's system alert, hosted the way the native L11 pages
    /// host theirs (`CheinAlertHost`). ui-3 review 12-24: the stepping-back button is the alert's Cancel (iOS puts it
    /// on the left, where players expect it), and its action is `onClose`, as the price alert in `CheckoutView` does.
    /// A system alert has no backdrop tap, so `onClose` is only ever that Cancel.
    private var systemDialogs: some View {
        let copy = CoreLoopCopy(locale: locale)
        return ZStack {
            if showingNonRefundable && paymentsOpen {
                CheinAlertHost(
                    copy.tr(NonRefundable24hNotice.modalTitle),
                    message: copy.tr(NonRefundable24hNotice.modalContent),
                    actions: [
                        CheinPopupAction(copy.tr(NonRefundable24hNotice.confirmButtonTitle)) {
                            nonRefundableConfirmed = true
                            showingNonRefundable = false
                            showingConfirmation = true
                        }
                    ],
                    cancel: copy.tr(NonRefundable24hNotice.cancelButtonTitle),
                    onClose: {
                        showingNonRefundable = false
                        flow.cancelConfirmation()
                    }
                )
            }
            if showingConfirmation && !(showingNonRefundable && paymentsOpen) && flow.confirmation != nil {
                CheinAlertHost(
                    confirmationTitle,
                    message: confirmationMessage,
                    actions: [
                        CheinPopupAction(appLocalized(String.LocalizationValue(stringLiteral: "registration.waitlist.confirmCreate"), locale: locale)) {
                            confirmRegistration()
                        }
                    ],
                    cancel: appLocalized("action.cancel", locale: locale),
                    onClose: {
                        showingConfirmation = false
                        flow.cancelConfirmation()
                    }
                )
            }
            if showingWaitlistCancellation {
                CheinAlertHost(
                    PlayAreaPopupCopy.text("退出候补队列?", "Leave the waitlist?", locale: locale),
                    message: PlayAreaPopupCopy.text(
                        "已保留的名额会立即让给下一位。之后还想来,可以重新排队,顺位从头算。",
                        "The place you were holding goes to the next person. You can join again later, and your place starts over.",
                        locale: locale),
                    actions: [
                        // The approved page marks this action `danger: true`.
                        CheinPopupAction(PlayAreaPopupCopy.text("退出候补", "Leave waitlist", locale: locale), role: .destructive) {
                            showingWaitlistCancellation = false
                            Task { await flow.cancelWaitlist() }
                        }
                    ],
                    cancel: PlayAreaPopupCopy.text("取消", "Cancel", locale: locale),
                    onClose: {
                        if showingWaitlistCancellation { showingWaitlistCancellation = false; flow.dismissWaitlistCancellation() }
                    }
                )
            }
            // MP `_paymentUnknownDialog` 支付结果待确认. ui-3 review 12-24: 查看订单 opens the order, as the 订单详情 row
            // beside it does; with no order to open there is one button, 知道了.
            if showingPaymentPending && paymentsOpen {
                if let opener = resultOrderOpener {
                    CheinAlertHost(
                        appLocalized("pp1.baoming.payPending.title", locale: locale),
                        message: paymentPendingMessage,
                        actions: [
                            CheinPopupAction(appLocalized("pp1.baoming.payPending.viewOrders", locale: locale)) {
                                showingPaymentPending = false
                                opener()
                            }
                        ],
                        cancel: appLocalized("pp1.baoming.payPending.later", locale: locale),
                        onClose: { showingPaymentPending = false }
                    )
                } else {
                    CheinAlertHost(
                        appLocalized("pp1.baoming.payPending.title", locale: locale),
                        message: paymentPendingMessage,
                        actions: [],
                        cancel: appLocalized("liquid.action.gotIt", locale: locale),
                        onClose: { showingPaymentPending = false }
                    )
                }
            }
        }
        .allowsHitTesting(false)
    }
    /// The 订单详情 row's own open (`resultOrderSection`), with its guards; nil when there is no order to open.
    private var resultOrderOpener: (() -> Void)? {
        guard let destination = flow.resultOrderDestination, let orderReader, orderReader.isConfigured,
              orderReader.identity?.accountID == destination.identity.accountID,
              orderReader.identity?.epoch == destination.identity.epoch else { return nil }
        let readIdentity = orderReader.identity
        let open: () -> Void = {
            guard resultOrderDestination == nil, orderDestination == nil,
                  scenePhase == .active, flow.resultOrderDestination == destination,
                  orderReader.identity == readIdentity, orderReader.isConfigured else { return }
            resultOrderDestination = .init(destination: destination, readIdentity: readIdentity)
        }
        return open
    }
    private var paymentPendingMessage: String {
        if flow.resultOrderDestination == nil {
            return appLocalized("pp1.baoming.payPending.detailed", locale: locale)
        }
        return appLocalized("pp1.baoming.payPending.short", locale: locale)
    }
    private var confirmationTitle: String {
        let titleKey = "registration.waitlist.confirmTitle"
        return appLocalized(String.LocalizationValue(stringLiteral: titleKey), locale: locale)
    }
    private var confirmationMessage: String {
        guard let review = flow.confirmation else { return "" }
        // QA-496: a saved person's number is masked as on the form; a number typed here stays whole, to be checked.
        let phone = selectedParticipantRow.map { Self.maskedPhone($0.mobilePhone) } ?? review.draft.trimmedPhone
        let base = "\(flow.activity.summary.name)\n\(flow.selectedTicket?.name ?? "")\n\(review.draft.trimmedName)\n\(phone)\n"
        let nonRefundableSuffix = (!paymentsOpen && review.quote.requiresNonRefundableConfirmation)
            ? "\n\(CoreLoopCopy(locale: locale).tr(NonRefundable24hNotice.modalTitle)): \(CoreLoopCopy(locale: locale).tr(NonRefundable24hNotice.modalContent))"
            : ""
        return base + gatedPayAmount(review.quote.payAmount, currency: review.quote.currency) + nonRefundableSuffix
    }
    private func confirmRegistration() {
        guard let review = flow.confirmation else { showingConfirmation = false; return }
        let isPaidRegistration = review.quote.payAmount.map { $0 > .zero } ?? true
        showingConfirmation = false
        Task {
            if isPaidRegistration {
                await flow.confirmAndReadBack()
            } else {
                await SessionOfflineSyncModel.shared.performWriteOptIn(
                    environmentSession: offlineWriteSession.session,
                    routes: ["/api/registration/create", "/api/compliance/consents"]
                ) {
                    await flow.confirmAndReadBack()
                }
            }
        }
    }
    /// R7-PC-C2-4 (MP baoming.wxml:106-107 `暂无可用票`): no ticket means nothing to quote or submit.
    @ViewBuilder private var noTicketsBlock: some View {
        activitySection
        Section {
            // One title, no helper line (standard C): 暂无可用票.
            L11LiveStatus(symbol: "ticket", title: appLocalized("registration.form.noTicketsAvailable", locale: locale))
                .accessibilityIdentifier("registration.form.noTicketsAvailable")
                .registrationBareRow()
        }
    }
    /// Fix 11-28 P1-3: the "Pay with" options follow the quote's `currency` / `paymentChannels` (USD → Apple Pay / Card,
    /// otherwise WeChat Pay / Alipay). Before the first quote the storefront market only previews the row.
    private var readinessProbePrice: Decimal? {
        if flow.waitlistOnly { return nil }
        guard let quote = flow.quoteState.quoteValue else { return flow.selectedTicket?.price }
        if quote.paymentChannelUnavailable { return nil }
        if StripePayEligibility.isUSDOrder(currency: quote.currency, paymentChannels: quote.paymentChannels) { return nil }
        return flow.selectedTicket?.price
    }

    /// `payment-readiness` is WeChat-only; a USD quote's readiness is its own Stripe channel list.
    private var effectivePaymentReadiness: RegistrationPaymentReadiness? {
        let quote = flow.quoteState.quoteValue
        return StripePayEligibility.readiness(currency: quote?.currency, paymentChannels: quote?.paymentChannels)
            ?? paymentReadiness
    }

    /// The "Pay with" row's effective choice (its default until the player changes it), handed to the pay step (P32).
    private var chosenPayMethod: RegistrationPayMethod? {
        let options = RegistrationPayMethod.options(market: payMethodMarket,
                                                    applePayAvailable: ApplePayStripeAuthorizer.canMakePayments,
                                                    paymentChannels: flow.quoteState.quoteValue?.paymentChannels)
        let picked: RegistrationPayMethod?
        if let payMethod, options.contains(payMethod) { picked = payMethod } else { picked = options.first }
        guard let picked else { return nil }
        return Self.skippingMissingWeChat(picked, options: payOptions, weChatOpens: weChatOpens)
    }

    private var payMethodMarket: RegionalMarket? {
        let quote = flow.quoteState.quoteValue
        return StripePayEligibility.payMarket(currency: quote?.currency, paymentChannels: quote?.paymentChannels)
            ?? RegionalLaunchConfiguration.storefrontMarket
    }

    private var showsCheckoutBar: Bool {
        if activityInfoFailure != nil { return false }
        if !flow.hasCurrentSession || flow.hasRetainedIntent { return false }
        if case .pending = flow.durableCreation { return false }
        return !flow.activity.tickets.isEmpty
    }
    /// One-line, human reason why the primary button cannot proceed yet (nil when it can).
    private func blockReason(_ copy: CoreLoopCopy) -> String? {
        // Acceptance R2 F-01/F-02: "checking" only while a quote is in flight; a refusal shows the server sentence.
        if let notice = flow.checkoutFooterNotice(paymentReadiness: effectivePaymentReadiness) { return footerNoticeText(notice, copy) }
        guard let block = flow.confirmationBlock else { return nil }
        switch block {
        case .missingConsent: return appLocalized("registration.sheet.block.missingConsent", locale: locale)
        case .invalidForm: return appLocalized("registration.sheet.block.invalidForm", locale: locale)
        case .soldOut: return appLocalized("registration.sheet.block.soldOut", locale: locale)
        case .signupClosed: return appLocalized("registration.sheet.signupClosed", locale: locale)
        case .quoteUnavailable: return appLocalized("registration.sheet.checkingPrice", locale: locale)
        // fix/1128-cn-pay P0-1: shown only while the payment switch is off.
        case .paymentRequired: return appLocalized("registration.sheet.block.paymentRequired", locale: locale)
        case .intentAlreadySubmitted: return appLocalized("registration.sheet.block.alreadySubmitted", locale: locale)
        // R7-PC-C2-1: MP baoming.js:1717 toast('请选择儿童年龄').
        case .childAgeRequired: return appLocalized("registration.sheet.block.childAge", locale: locale)
        // R11-PC-C-5: MP baoming.js:1425 paymentChannelState 'unavailable'.
        case .paymentChannelUnavailable: return appLocalized("registration.sheet.block.channelUnavailable", locale: locale)
        default: return appLocalized("registration.sheet.block.other", locale: locale)
        }
    }
    /// mp-activity r3 (MP baoming.wxml bmbottom cy-btn): when nothing blocks, the button says what it will do —
    /// 付款 (priced, quote in hand) / 确认价格并付款 (priced, quote pending) / 确认报名 (free). Blocked keeps the review key; the reason sits below.
    private func submitLabelText(_ copy: CoreLoopCopy, blocked _: Bool) -> String? {
        // Sweep 04:50 / ADA t5-baoming: a block never becomes the button label. The reason is the footnote.
        let quote = flow.quoteState.quoteValue
        switch RegistrationCheckoutPayUX.submit(
            hasTicket: flow.selectedTicket != nil,
            ticketPrice: flow.selectedTicket?.price,
            quoteEnabled: flow.quoteEnabled,
            quoteReceived: quote != nil,
            quotePayAmount: quote?.payAmount,
            paymentsOpen: paymentsOpen
        ) {
        // ui-3: the approved free CTA 免费报名 / Sign up free (paid keeps the method label).
        case .confirmSignup: return PlayCloseCopy.text("免费报名", "Sign up free", locale)
        case .confirmPriceAndPay: return appLocalized("registration.sheet.submit.confirmPriceAndPay", locale: locale)
        case .pay:
            guard let amount = quote?.payAmount else { return nil }
            return payWithLabel(amount: amount, currency: quote?.currency)
        case .reviewKey, nil: return nil
        }
    }
    /// fix-1128-alipay: Alipay is offered for this quote (backend `APP_ALIPAY` and the app can open Alipay).
    private var alipayOffered: Bool {
        RegistrationAlipayBridge.offered(alipayPay, paymentChannels: flow.quoteState.quoteValue?.paymentChannels)
    }
    /// The "Pay with" row's method, also read by the pay step (`registrationPayMethodChoice`).
    private var effectivePayMethod: RegistrationPayMethod {
        let base = RegistrationPayMethod.effective(selection: payMethod, market: payMethodMarket,
                                                   applePayAvailable: ApplePayStripeAuthorizer.canMakePayments,
                                                   alipayOffered: alipayOffered,
                                                   paymentChannels: flow.quoteState.quoteValue?.paymentChannels)
        return Self.skippingMissingWeChat(base, options: payOptions, weChatOpens: weChatOpens)
    }
    /// ui-3: the WeChat row stays visible and off while WeChat cannot open; another offered method takes its place.
    static func skippingMissingWeChat(_ method: RegistrationPayMethod, options: [RegistrationPayMethod],
                                      weChatOpens: Bool) -> RegistrationPayMethod {
        guard method == .wechatPay, !weChatOpens, let other = options.first(where: { $0 != .wechatPay }) else { return method }
        return other
    }
    /// WeChat is installed and new enough (the session's hand-off); fixtures without a hand-off count as open.
    /// Read when the page appears and when the app becomes active, never while drawing (ui-3 review 12-24).
    private var weChatOpens: Bool { weChatReady }
    private func readWeChat() {
        weChatReady = appPay.map { $0.isAvailable() } ?? true
    }
    /// The methods of the Pay with row for this order.
    private var payOptions: [RegistrationPayMethod] {
        RegistrationPayMethod.options(market: payMethodMarket, applePayAvailable: ApplePayStripeAuthorizer.canMakePayments,
                                      alipayReady: alipayOffered, paymentChannels: flow.quoteState.quoteValue?.paymentChannels)
    }
    /// ui-3: WeChat is the only way to pay this order and cannot open, so the main button is off and the dock says why.
    private var weChatOnlyAndMissing: Bool {
        let price = RegistrationCheckoutPayUX.payWithRowPrice(ticketPrice: flow.selectedTicket?.price, quoteEnabled: flow.quoteEnabled,
                                                              quoteReceived: flow.quoteState.quoteValue != nil,
                                                              quotePayAmount: flow.quoteState.quoteValue?.payAmount)
        guard paymentsOpen, !weChatOpens, (price ?? .zero) > .zero else { return false }
        return !payOptions.isEmpty && payOptions.allSatisfy { $0 == .wechatPay }
    }
    private func payWithLabel(amount: Decimal, currency: String?) -> String {
        let text = RegistrationUIMoney.display(amount, locale: locale,
                                               currencyCode: currency ?? RegistrationUIMoney.yuanCurrencyCode) ?? ""
        return RegistrationAlipayBridge.payButtonTitle(effectivePayMethod, amountText: text, locale: locale)
    }
    private func footnoteReason(_ copy: CoreLoopCopy) -> String? {
        if flow.checkoutFooterNotice(paymentReadiness: effectivePaymentReadiness) != nil { return blockReason(copy) }
        // MP baoming.wxml:329 reasons sit above the disabled button. They are not the button title.
        switch RegistrationCheckoutPayUX.footnote(flow.confirmationBlock) {
        case .sharingConsent: return appLocalized("registration.sheet.footnote.sharingConsent", locale: locale)
        case .chooseParticipant: return appLocalized("registration.sheet.footnote.chooseParticipant", locale: locale)
        case .signupClosed: return appLocalized("registration.sheet.signupClosed", locale: locale)
        case .blockReason, nil: return blockReason(copy)
        }
    }
    private func footerNoticeText(_ notice: RegistrationCheckoutFooterNotice, _ copy: CoreLoopCopy) -> String {
        switch notice {
        case .checkingPrice: return appLocalized("registration.sheet.checkingPrice", locale: locale)
        case .priceRefused(let message): return Self.serverLine(message, copy) ?? appLocalized("registration.sheet.notice.priceRefused", locale: locale)
        case .priceNeeded: return appLocalized("registration.sheet.notice.priceNeeded", locale: locale)
        case .consentBeforePrice: return appLocalized("registration.sheet.notice.consentBeforePrice", locale: locale)
        case .paymentUnavailable(let message): return Self.serverLine(message, copy) ?? appLocalized("registration.sheet.notice.paymentUnavailable", locale: locale)
        }
    }

    /// The kept waitlist refusal (`RegistrationUIFlow.waitlistRefusal`, already a short Chinese sentence): as is on
    /// the Chinese page, our own line on the English page. Nil without a refusal.
    static func waitlistRefusalLine(_ refusal: String?, _ copy: CoreLoopCopy) -> String? {
        guard let sentence = L11ServerSentence.usable(refusal) else { return nil }
        return copy.isChinese ? sentence : "The waitlist didn’t accept this. Try again later."
    }
    /// u3-allin 1226: a server sentence as the sheet may show it. The Chinese page shows it only when it is a short
    /// Chinese sentence without exception / error (`L11ServerSentence`); the English page only a sentence the app
    /// translates. Nil: the caller's own line.
    static func serverLine(_ message: String?, _ copy: CoreLoopCopy) -> String? {
        guard let sentence = L11ServerSentence.usable(message) else { return nil }
        let shown = copy.tr(sentence)
        return copy.isChinese || shown != sentence ? shown : nil
    }
    @State private var blockedTaps = 0
    private var submitPhase: CYSubmitPhase {
        if flow.isSubmitting || flow.isRecordingConsent { return .working }
        switch flow.creationState {
        case .submitting: return .working
        case .responseReceived: return .done
        case .outcomeUnknown: return .failed
        case .idle: return flow.createConflictMessage != nil || flow.createRefusal != nil ? .failed : .idle
        }
    }
    /// P32 (sweep 13:15 P1): 费用明细 → 支付方式 → consent → button, with the method row kept in view in the bar.
    private var payMethodBarRow: some View {
        RegistrationPayMethodSection(selection: $payMethod, price: RegistrationCheckoutPayUX.payWithRowPrice(
                                     ticketPrice: flow.selectedTicket?.price, quoteEnabled: flow.quoteEnabled,
                                     quoteReceived: flow.quoteState.quoteValue != nil,
                                     quotePayAmount: flow.quoteState.quoteValue?.payAmount),
                                     market: payMethodMarket,
                                     paymentChannels: flow.quoteState.quoteValue?.paymentChannels,
                                     applePayAvailable: ApplePayStripeAuthorizer.canMakePayments,
                                     enabled: flow.canEdit, inCheckoutBar: true,
                                     weChatOpens: weChatOpens,
                                     alipayOffered: alipayOffered)
    }
    /// Owner 2026-12-01 (v1 without IAP): a priced or unknown-price ticket while payment is closed builds no pay row, consent or submit.
    private var paidTicketLocked: Bool {
        guard !paymentsOpen else { return false }
        guard let price = flow.selectedTicket?.price else { return true }
        return price > 0
    }
    /// Approved `payBar` (CheckoutView): everything decided last sits above one main button in the solid dock — the
    /// submit error with 重新提交, 商家暂停营业, the Pay with row, the sharing consent (never on by default), the reason
    /// the button cannot act yet with 重新获取价格, then the button with the amount (`付款 ¥68`, method-labelled, P32).
    /// The dock's content; the page draws it in the kit bar (`L11LiveCheckoutPage`, K3 bottom fade).
    @ViewBuilder private var checkoutBar: some View {
        // MP baoming.wxml submit cy-inline-error sits above the merchant-closed alert. Those stay two lines.
        submitFailureBanner
        merchantClosedLine
        if flow.waitlistOnly {
            waitlistDock
        } else if paidTicketLocked {
            L11LiveDockLine(appLocalized("registration.noiap.chooseAvailableTicket", locale: locale), symbol: "ticket")
                .accessibilityIdentifier("registration.form.paidTicketLocked")
        } else {
            checkoutBarControls
        }
    }

    /// HTML zzz-r2-1219f.js :342: on a full ticket the dock only says where the player stands. A held place is confirmed
    /// here, which reads its price and brings the sign-up button.
    @ViewBuilder private var waitlistDock: some View {
        if flow.waitlistStatus?.offer(at: Date()) != nil {
            L11LiveDockButton(PlayCloseCopy.text("确认名额", "Confirm your spot", locale),
                              enabled: flow.canEdit && !flow.isReadingWaitlist, busy: flow.isReadingWaitlist) {
                focusedField = nil
                Task { await flow.reviewWaitlistOffer() }
            }
            .accessibilityIdentifier("registration.waitlist.confirmPlace")
        } else {
            let words = Self.waitlistDockWords(flow.waitlistStatus, registered: RegistrationCheckoutFacts(
                activity: flow.activity, ticket: flow.selectedTicket).viewerAlreadyRegistered)
            L11LiveDockButton(words.text(copyLang), enabled: false) {}
                .accessibilityIdentifier("registration.waitlist.dock")
        }
    }
    static func waitlistDockWords(_ status: RegistrationWaitlistStatus?, registered: Bool) -> CheinCopy {
        if registered || status?.eligibility == .registered { return CheinCopy(zh: "已报名", en: "Signed up") }
        guard let status, status.eligibility == .eligible else { return CheinCopy(zh: "已售罄", en: "Sold out") }
        switch status.state {
        case .waiting: return CheinCopy(zh: "候补排队中", en: "On the waitlist")
        case .cancelled: return CheinCopy(zh: "已退出候补", en: "Left the waitlist")
        default: return CheinCopy(zh: "等待候补名额", en: "Waiting for a spot")
        }
    }

    @ViewBuilder private var checkoutBarControls: some View {
        let copy = CoreLoopCopy(locale: locale)
        payMethodBarRow
        // MP baoming.wxml:325-328 cy-consent-check: separate, never pre-checked sharing consent (PIPL Art. 23).
        if flow.creationPolicy.permitsCreation {
            L11LiveConsentLine(appLocalized("registration.r3.hostShareConsent", locale: locale),
                               isOn: flow.consented, alert: blockedTaps > 0 && flow.confirmationBlock == .missingConsent,
                               enabled: flow.canEdit) {
                flow.setConsent(!flow.consented)
            }
            .accessibilityIdentifier("registration.form.consent")
        }
        TimelineView(.periodic(from: .now, by: 1)) { _ in
            // Sweep 04:50: the reason sits above the disabled button, never as the button label.
            // The submit-failure banner already shows its own line.
            if weChatOnlyAndMissing {
                // ui-3: the same few words as the Pay with row.
                L11LiveDockLine(PlayCloseCopy.text("未安装微信", "WeChat not installed", locale), symbol: "exclamationmark.triangle")
                    .accessibilityIdentifier("registration.form.weChatMissing")
            } else if !showsSignupClosedBlock, !(quoteRetryOffered && feeCardOffersRetry), let reason = footnoteReason(copy), reason != submitFailure?.subtitle {
                // Said once: the closed block and the fee card's 报价加载失败 + 重试 stand on the page already.
                L11LiveDockLine(reason,
                                actionTitle: quoteRetryOffered ? appLocalized("registration.sheet.refetchPrice", locale: locale) : nil,
                                action: quoteRetryAction())
                    .disabled(!flow.canEdit || flow.isQuoting)
                    .accessibilityIdentifier("registration.form.blockReason")
            }
        }
        CurA11yActions {
            TimelineView(.periodic(from: .now, by: 1)) { _ in
                let blocked = flow.confirmationBlock != nil
                let off = blocked || weChatOnlyAndMissing
                let title = submitLabelText(copy, blocked: blocked) ?? appLocalized("registration.form.review", locale: locale)
                L11LiveDockButton(title, enabled: !off, busy: submitPhase == .working) {
                    focusedField = nil
                    if blocked { blockedTaps += 1; return }
                    if off { return }
                    if flow.prepareConfirmation() {
                        if paymentsOpen,
                           flow.confirmation?.quote.requiresNonRefundableConfirmation == true,
                           !nonRefundableConfirmed {
                            showingNonRefundable = true
                        } else {
                            showingConfirmation = true
                        }
                    }
                }
                // MP baoming.wxml:329 `disabled="{{!canPay}}"`: blocked is the whole button at 38 %; the reason sits above.
                .disabled(blocked)
                .disabled(weChatOnlyAndMissing)
                .cyHaptic(.warning, trigger: blockedTaps)
                .onChange(of: blockedTaps) { _, _ in toastMessage = blockReason(copy) }
                .accessibilityHint(blockReason(copy) ?? "")
                // The spoken name is the visible title (e.g. "Pay ¥12.50 with WeChat Pay"), so VoiceOver and Voice Control match the screen.
                .pageTemplateControl(
                    label: submitLabelText(copy, blocked: blocked).map { Text(verbatim: $0) } ?? Text("registration.form.review"),
                    hint: blockReason(copy).map { Text(verbatim: $0) },
                    traits: .isButton
                )
                .pageTemplateReadingOrder(1)
                .accessibilityIdentifier("registration.form.review")
            }
        }
    }

    /// #21: a pull reads nothing while a request is out (a retained sign-up, a payment, a waitlist or consent write,
    /// a quote or promo code being read) and never on a page that is not this account's. Pure for its contract check.
    /// ui-3 review 12-24: nor while a confirmation is up (`requestQuote()` clears `flow.confirmation`, so its alert
    /// would vanish by itself).
    static func pullAllowed(canEdit: Bool, isQuoting: Bool, isApplyingPromoCode: Bool, isReadingStatus: Bool,
                            confirmationOpen: Bool) -> Bool {
        canEdit && !isQuoting && !isApplyingPromoCode && !isReadingStatus && !confirmationOpen
    }
    private var pullAllowedNow: Bool {
        Self.pullAllowed(canEdit: flow.canEdit, isQuoting: flow.isQuoting,
                         isApplyingPromoCode: flow.isApplyingPromoCode, isReadingStatus: flow.isReadingStatus,
                         confirmationOpen: flow.confirmation != nil || showingConfirmation || showingNonRefundable)
    }
    /// ui-3 review 12-24: a refused price is an answer (the footer already says the server's sentence); only a lost
    /// connection or a server fault says 刷新失败，请重试. A cancelled read says nothing.
    static func quoteSaysRefreshFailed(_ state: RegistrationQuoteState) -> Bool {
        guard case .unavailable(let issue) = state else { return false }
        switch issue {
        case .transport, .http, .api, .other: return true
        case .business, .cancelled: return false
        }
    }
    /// #21: the activity-info read, then participants and the quote as the page opens them (`flow.loadParticipants`,
    /// `flow.requestQuote`, the read 重新获取价格 sends). Ticket, participant, coupon, points, child age and promo code
    /// are the flow's own state and stay by id; a held waitlist offer rides in the quote unchanged. A failed read keeps
    /// what is shown and says 刷新失败，请重试 in the page's toast.
    private func pullRefresh() async {
        guard pullAllowedNow else { return }
        if fixtureCover == nil, !flow.creationPolicy.isOfflineFixture, activityInfoFailure == nil {
            let token = activityPull + 1
            let answer = await pullWaiter.wait(token: token) { activityPull = token }
            guard !Task.isCancelled else { return }
            switch answer {
            case .usable: break
            // ui-3 review 12-24: a refusal is an answer: the page state the first read shows, not 刷新失败.
            case .refused(let subtitle): activityInfoFailure = subtitle; return
            case .failed: toastMessage = Self.refreshFailed.text(copyLang); return
            case .cancelled: return
            }
        }
        guard pullAllowedNow, !flow.activity.tickets.isEmpty else { return }
        async let participants: Void = flow.loadParticipants()
        async let quote: Void = flow.requestQuote()
        _ = await (participants, quote)
        guard !Task.isCancelled else { return }
        if flow.participantsStale || flow.participantsState == .unavailable
            || Self.quoteSaysRefreshFailed(flow.coordinator.quoteState) {
            toastMessage = Self.refreshFailed.text(copyLang)
        }
    }
    static let refreshFailed = CheinCopy(zh: "刷新失败，请重试", en: "Couldn't refresh. Try again")
    /// The page's own language rule (`PlayCloseCopy`), for the kit sentence.
    private var copyLang: CheinLang { locale.language.languageCode?.identifier == "zh" ? .zh : .en }

    /// 重新获取价格 rides on the reason line only while the footer notice offers it (MP baoming.js quote retry).
    private var quoteRetryOffered: Bool {
        flow.checkoutFooterNotice(paymentReadiness: effectivePaymentReadiness)?.offersQuoteRetry == true
    }
    private func quoteRetryAction() -> (() -> Void)? {
        guard quoteRetryOffered else { return nil }
        return { Task { await flow.requestQuote() } }
    }
    /// The approved `participants` group (`CheckoutView.participants`): title 参与人 with `n/1`, the chosen person as one
    /// row that opens the choice (`participant-pick`), or 选择参与人; with no saved person the name and phone fields sit in
    /// the same card. One person per sign-up, so the counter is 0/1 or 1/1.
    private var participantSection: some View {
        Section {
            if participantReader?.isConfigured == false {
                Text("auth.notConfigured")
            } else if flow.participantsState == .loading && !(flow.participantProjectionIsCurrent && !flow.participants.isEmpty) {
                // #21: a re-read (pull) keeps the shown person; only a first read shows the busy row.
                registrationBusyRow(appLocalized("registration.form.loadingParticipants", locale: locale))
            } else if flow.participantsState == .unavailable {
                // MP baoming.wxml:38-40 参与人信息加载失败 + 重试: one state, retry inside.
                L11LiveLineRow(appLocalized("profile.participants.loadFailed", locale: locale), symbol: "exclamationmark.triangle",
                               actionTitle: appLocalized("action.retry", locale: locale), separator: false) {
                    Task { await flow.loadParticipants() }
                }
                .accessibilityIdentifier("registration.form.reloadParticipants")
                .registrationKitRow()
            } else if flow.participantProjectionIsCurrent, !flow.participants.isEmpty {
                participantChoiceRow
                    .disabled(!flow.canEdit)
                    .accessibilityIdentifier("registration.form.participantPicker")
                    .registrationKitRow()
                if flow.participantsStale {
                    // MP baoming.wxml:41-43 参与人信息暂未更新 + 重试: the shown rows stay usable.
                    L11LiveLineRow(appLocalized("mpr3.baoming.participants.stale", locale: locale), symbol: "arrow.clockwise",
                                   actionTitle: appLocalized("action.retry", locale: locale), separator: false) {
                        Task { await flow.loadParticipants() }
                    }
                    .registrationKitRow()
                }
            }
            if let participantReader, let participantCoordinator,
               participantReader.identity != nil, participantReader.identity == participantCoordinator.identity {
                if case .outcomeUnknown = participantCoordinator.state {
                    L11LiveAddRow(String(localized: LocalizedStringResource("participant.recovery.inspect", table: "ProfileParticipantRecovery", locale: locale))) {
                        focusedField = nil
                        showingAddParticipant = true
                    }
                    .disabled(!flow.canEdit)
                    .accessibilityIdentifier("registration.form.inspectParticipant")
                    .registrationKitRow()
                } else if participantReader.isConfigured, participantCoordinator.canPrepare, flow.participants.isEmpty {
                    L11LiveAddRow(PlayCloseCopy.text("新增参与人", "Add participant", locale)) {
                        focusedField = nil
                        showingAddParticipant = true
                    }
                    .disabled(!flow.canEdit)
                    .accessibilityIdentifier("registration.form.addParticipant")
                    .registrationKitRow()
                }
            }
            // MP baoming.wxml:48-56: a selected participant is shown as the row itself (name + phone), no inline fields.
            if selectedParticipantRow == nil {
                inlineNameRow
                inlinePhoneRow
            }
        } header: {
            HStack(alignment: .firstTextBaseline) {
                Text(verbatim: PlayCloseCopy.text("参与人", "Participant", locale))
                Spacer(minLength: 12)
                Text(verbatim: selectedParticipantRow == nil && flow.draft.validation != nil ? "0/1" : "1/1")
                    .font(.chein(.subhead, weight: .medium))
                    .monospacedDigit()
                    .foregroundStyle(CheinPaper.ink3)
            }
        }
        .disabled(!flow.canEdit)
    }

    /// The chosen saved person (name, masked phone) or 选择参与人; either opens the choice sheet.
    @ViewBuilder private var participantChoiceRow: some View {
        if let row = selectedParticipantRow {
            L11LivePersonRow(name: row.fullName, phone: Self.maskedPhone(row.mobilePhone), action: openParticipantSheet)
        } else {
            L11LiveAddRow(PlayCloseCopy.text("选择参与人", "Choose participant", locale), action: openParticipantSheet)
        }
    }

    private func openParticipantSheet() {
        focusedField = nil
        showingParticipantSheet = true
    }

    /// One short busy line inside a group (reading participants, quoting, reading the status).
    private func registrationBusyRow(_ text: String) -> some View {
        L11LiveLineRow(text, busy: true, separator: false).registrationKitRow()
    }

    /// Native audit 1224 #14: label beside the field; at accessibility sizes the label stacks above it, so the field
    /// keeps the full width (the pattern of `L01ChannelParts` / `IMListRow`). Normal sizes are the same HStack as before.
    private var inlineFieldLayout: AnyLayout {
        dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 6))
            : AnyLayout(HStackLayout(spacing: 12))
    }

    /// 姓名 as a plain row of the 参与人 card (no inner box), as the fields of the approved sheets.
    private var inlineNameRow: some View {
        inlineFieldLayout {
            Text("registration.form.name")
                .font(.chein(.body, weight: .semibold))
                .foregroundStyle(CheinPaper.ink)
                .frame(minWidth: 64, alignment: .leading)
            TextField(text: Binding(get: { flow.draft.realName }, set: flow.setName)) {
                Text("registration.form.name")
            }
            .font(.chein(.body))
            .foregroundStyle(CheinPaper.ink)
            .textContentType(.name)
            .textInputAutocapitalization(.words)
            .focused($focusedField, equals: .name)
            .submitLabel(.next)
            .onSubmit { focusedField = .phone }
            .accessibilityIdentifier("registration.form.name")
        }
        .frame(minHeight: CheinHit.minimum)
    }

    /// 手机号 row: +86 / +1 picker and the number (US launch r1); a wrong number says so under it in red.
    private var inlinePhoneRow: some View {
        let phoneError = !flow.draft.phone.isEmpty && flow.draft.validation == .invalidPhone
        return VStack(alignment: .leading, spacing: 6) {
            inlineFieldLayout {
                Text("registration.form.phone")
                    .font(.chein(.body, weight: .semibold))
                    .foregroundStyle(CheinPaper.ink)
                    .frame(minWidth: 64, alignment: .leading)
                PhoneCountryField("registration.form.phone", wire: Binding(get: { flow.draft.phone }, set: flow.setPhone),
                                  identifier: "registration.form.phone", focus: $focusedField, equals: .phone)
                    .font(.chein(.body))
                    .foregroundStyle(CheinPaper.ink)
            }
            .frame(minHeight: CheinHit.minimum)
            if phoneError {
                Label {
                    Text("registration.form.phoneHint")
                } icon: {
                    Image(systemName: "exclamationmark.circle")
                        .accessibilityHidden(true)
                }
                .font(.chein(.footnote))
                .foregroundStyle(CheinPaper.danger)
            }
        }
    }
    /// The saved participant the draft still holds (name and phone unchanged); nil while the player types their own.
    private var selectedParticipantRow: ProfileParticipant? {
        guard flow.participantProjectionIsCurrent, let id = flow.selectedParticipantID,
              let row = flow.participants.first(where: { $0.id == id }),
              row.fullName == flow.draft.realName, row.mobilePhone == flow.draft.phone else { return nil }
        return row
    }
    /// ADA 11-28 #5: the saved participant's phone reads 139****0000 on the sheet (the MP field, shown masked);
    /// shapes the masker cannot read keep the server text.
    private static func maskedPhone(_ phone: String) -> String {
        if case .masked(let text) = ProfileBoundPhoneDisplay.masking(phone) {
            return text
        }
        return phone
    }
    /// R7-PC-C2-1: MP baoming.wxml:155-161 (儿童年龄, sent as `childAge` with quote/create, js:1876),
    /// 206-212 + js:760-764 (商家暂停营业) and js:1871-1876 (通行证 row).
    /// 包含内容 = quote `delivery` rows (MP baoming.wxml:205-212, pages/activity/utils/quote-view.js:20-71).
    /// Split by MP position: 儿童年龄 sits right under the ticket row, 包含内容 after 费用明细,
    /// 商家暂停营业 in the bottom bar above the consent; 通行证 is a row inside 费用明细 (quoteSection).
    /// Approved `included` group 包含: one label / value row per quote `delivery` item; no items, no group.
    @ViewBuilder private var deliverySection: some View {
        let items = flow.quoteState.quoteValue?.delivery?.rows(locale: locale) ?? []
        if !items.isEmpty {
            Section {
                ForEach(items) { item in
                    HStack(spacing: 12) {
                        Text(verbatim: item.label)
                            .font(.chein(.body))
                            .foregroundStyle(CheinPaper.ink)
                            .layoutPriority(1)
                        Spacer(minLength: 12)
                        Text(verbatim: item.value)
                            .font(.chein(.body))
                            .foregroundStyle(CheinPaper.ink2)
                            .multilineTextAlignment(.trailing)
                    }
                    .accessibilityElement(children: .combine)
                }
            } header: { Text(verbatim: PlayCloseCopy.text("包含", "Included", locale)) }
        }
    }
    /// MP baoming.wxml bottom bar `bm-closed` (aria-role alert): 商家暂停营业，暂不可报名.
    /// This line stays its own alert. It is not the quote-refusal title 暂不可报名.
    /// pp1: drawn inside the bottom bar (MP `.bmbottom`), between the submit error and the consent row.
    @ViewBuilder private var merchantClosedLine: some View {
        if flow.activity.merchantClosed {
            L11LiveDockLine(appLocalized("topicXcx.merchantClosed", locale: locale), symbol: "exclamationmark.triangle")
                .accessibilityAddTraits(.isStaticText)
                .accessibilityIdentifier("registration.merchantClosed")
        }
    }

    /// Approved `errorState` (CheckoutView): 活动信息加载失败 and 重试, on the paper ground. No server sentence on screen.
    private func activityLoadFailure(_ subtitle: RegistrationActivityInfoSubtitle) -> some View {
        L11LiveScroll {
            L11LiveStatus(symbol: "wifi.slash",
                          title: String(localized: LocalizedStringResource("mpfresh.registration.activityInfoFailed", table: "MpFresh", locale: locale)),
                          actionTitle: appLocalized("action.retry", locale: locale),
                          action: { activityInfoAttempt += 1 })
                .accessibilityIdentifier("registration.activityInfo.error")
        }
    }

    /// Quote refusal is the server `msg` on a refused quote (MP `quoteRefusal`). A failure with no sentence is not one.
    private var submitFailure: RegistrationSubmitFailure? {
        let alreadyRegistered = RegistrationCheckoutFacts(activity: flow.activity, ticket: flow.selectedTicket).viewerAlreadyRegistered
        if case .refused(let message?) = flow.quotePhase {
            let sentence = message.trimmingCharacters(in: .whitespacesAndNewlines)
            if !sentence.isEmpty {
                // MP hides the inline error when quoteRefusal is set and the viewer is already signed up.
                if alreadyRegistered { return nil }
                // u3-allin 1226: still a refusal; the sentence only as `serverLine` allows it, else the title alone.
                return RegistrationSubmitFailure(quoteRefusal: true, subtitle: Self.serverLine(sentence, CoreLoopCopy(locale: locale)))
            }
        }
        if let conflict = flow.createConflictMessage?.trimmingCharacters(in: .whitespacesAndNewlines), !conflict.isEmpty {
            // ui-3 12-26: the conflict line follows the same sentence rule (`serverLine`).
            return RegistrationSubmitFailure(quoteRefusal: false, subtitle: Self.serverLine(conflict, CoreLoopCopy(locale: locale)))
        }
        // QA-533 (d): a refused create keeps the server's sentence (as `serverLine` allows it): freed (暂不可报名), led to
        // its order, or still unknown (这次报名还没完成).
        if let refusal = flow.createRefusal {
            let line = Self.serverLine(refusal.message, CoreLoopCopy(locale: locale))
            switch flow.creationState {
            case .idle: return RegistrationSubmitFailure(quoteRefusal: true, subtitle: line)
            case .outcomeUnknown: return RegistrationSubmitFailure(quoteRefusal: false, subtitle: line)
            case .responseReceived: if let line { return RegistrationSubmitFailure(quoteRefusal: true, subtitle: line) }
            case .submitting: break
            }
        }
        if case .outcomeUnknown = flow.creationState {
            return RegistrationSubmitFailure(quoteRefusal: false, subtitle: nil)
        }
        // A price that did not load is no unfinished sign-up: the fee card says 报价加载失败 with 重试.
        return nil
    }

    /// The short title (暂不可报名 / 这次报名还没完成). A refusal is a business answer: its server sentence is the one
    /// line under the title (ui-3 review 12-24, as the mini-program); a failed load keeps the fixed line and 重试.
    private func submitFailureTitle(_ failure: RegistrationSubmitFailure) -> String {
        let key: String.LocalizationValue = failure.quoteRefusal ? "mpfresh.registration.submitRefused" : "mpfresh.registration.submitIncomplete"
        return String(localized: LocalizedStringResource(key, table: "MpFresh", locale: locale))
    }

    /// Approved `submit-failed` status line in the dock. Title is 暂不可报名 only while `quoteRefusal` is set;
    /// otherwise 重新提交 runs the same path as before (`resubmitRegistration`).
    @ViewBuilder private var submitFailureBanner: some View {
        if let failure = submitFailure {
            L11LiveDockLine(submitFailureTitle(failure), detail: failure.subtitle.map { CoreLoopCopy(locale: locale).tr($0) },
                            symbol: "exclamationmark.triangle",
                            actionTitle: submitFailureActionTitle(failure),
                            action: resubmitAction(failure))
                .accessibilityIdentifier("registration.form.submitError")
        }
    }
    /// 重新提交 for a sign-up that did not finish; a refused price keeps 重新获取价格 when the notice offers it (the
    /// reason line it rode on is not drawn while this line already says why).
    private func submitFailureActionTitle(_ failure: RegistrationSubmitFailure) -> String? {
        if failure.quoteRefusal {
            return quoteRetryOffered ? appLocalized("registration.sheet.refetchPrice", locale: locale) : nil
        }
        return String(localized: LocalizedStringResource("mpfresh.registration.resubmit", table: "MpFresh", locale: locale))
    }
    private func resubmitAction(_ failure: RegistrationSubmitFailure) -> (() -> Void)? {
        if failure.quoteRefusal { return quoteRetryAction() }
        return { resubmitRegistration() }
    }

    /// MP `handlePayment` from the inline error's 重新提交. A quote that is not usable is read again instead of created.
    private func resubmitRegistration() {
        focusedField = nil
        if case .priced = flow.quotePhase, flow.confirmationBlock == nil, flow.prepareConfirmation() {
            if paymentsOpen, flow.confirmation?.quote.requiresNonRefundableConfirmation == true, !nonRefundableConfirmed {
                showingNonRefundable = true
            } else {
                showingConfirmation = true
            }
            return
        }
        Task { await flow.requestQuote() }
    }
    /// MP baoming.wxml 报名已截止 (cy-empty): page-level, not when sold out (候补 owns that) or already registered.
    /// While it shows, the dock does not say 报名已截止 a second time.
    private var showsSignupClosedBlock: Bool {
        flow.signupClosed && !flow.activity.tickets.isEmpty && flow.selectedTicket?.isSoldOut != true
            && !RegistrationCheckoutFacts(activity: flow.activity, ticket: flow.selectedTicket).viewerAlreadyRegistered
    }
    @ViewBuilder private var signupClosedBlock: some View {
        if showsSignupClosedBlock {
            Section {
                // Approved `closed` state: 报名已截止 with one action back to the event's other sessions.
                L11LiveStatus(symbol: "clock",
                              title: appLocalized("registration.r3.signupClosedTitle", locale: locale),
                              actionTitle: PlayCloseCopy.text("看看其他场次", "Other sessions", locale),
                              action: { dismiss() })
                    .accessibilityIdentifier("registration.form.signupClosed")
                    .registrationBareRow()
            }
        }
    }

    /// Spec `ticketList.length > 1` and waitlist not `OFFERED`: one ticket, or a held offer, stays a display row.
    private var canChooseTicket: Bool {
        flow.activity.tickets.count > 1 && flow.waitlistStatus?.state != .offered
    }

    private var childAgeBinding: Binding<Int?> {
        Binding(
            get: { flow.childAge },
            set: { if flow.setChildAge($0) { Task { await flow.requestQuote() } } }
        )
    }

    /// MP baoming.wxml:144-153: the first 费用明细 row is the ticket itself, name left and `money.amount(price)` right
    /// (¥ amount, 免费 when 0, 价格待定 without a server price, never a bare dash); a chevron opens the picker (B-08)
    /// only when there is more than one ticket and no waitlist offer is held. Rows only: `quoteSection` owns the card.
    @ViewBuilder private var ticketSection: some View {
        if flow.activity.tickets.isEmpty {
            Text("registration.form.noTickets").foregroundStyle(.secondary)
        } else {
            if let ticket = flow.selectedTicket {
                ticketRow(ticket)
                if let description = ticket.description, !description.isEmpty {
                    Text(verbatim: description)
                        .font(.chein(.subhead))
                        .foregroundStyle(CheinPaper.ink2)
                }
                if ticket.isSoldOut { soldOutGuidance }
                // MP baoming.wxml:144-155: the 费用明细 ticket row has no inventory line, so an unknown count adds nothing.
            }
        }
    }
    /// Approved `fees` first row (CheckoutView.fees): ticket name, 截止 line, price, chevron when it opens the
    /// ticket choice. MP baoming.wxml:156-159 截止: `selectedTicket.endTime || activityInfo.endDate`, only when set.
    private func ticketRow(_ ticket: ActivityTicket) -> some View {
        let hint: Text = canChooseTicket ? Text("registration.form.ticket") : Text(verbatim: "")
        return L11LiveValueRow(ticket.name, detail: ticketDetail(ticket), value: ticketPriceText(ticket.price),
                               separator: false, action: ticketAction)
            .disabled(!flow.canEdit)
            .accessibilityHint(hint)
            .accessibilityIdentifier("registration.form.ticketPicker")
            .registrationKitRow()
    }
    /// Opens the ticket choice; nil when there is nothing to choose, so the row has no chevron. A typed helper: the
    /// compiler gives up on `canChooseTicket ? openTicketSheet : nil` inside the row.
    private var ticketAction: (() -> Void)? {
        guard canChooseTicket else { return nil }
        return { openTicketSheet() }
    }
    private var soldOutGuidance: some View {
        TimelineView(.periodic(from: .now, by: 1)) { context in
            Text(LocalizedStringKey(RegistrationUIWaitlistGuidance.soldOutKey(
                available: flow.waitlistAvailable, status: flow.waitlistStatus,
                outcomeUnknown: flow.waitlistOutcomeUnknown, now: context.date)))
                .font(.chein(.subhead))
                .foregroundStyle(CheinPaper.ink2)
                .accessibilityIdentifier("registration.form.soldOutGuidance")
        }
    }
    /// 截止日期 value: the ticket's end time, else the activity's end date, in the app language's date format.
    private func signupDeadlineText(_ ticket: ActivityTicket) -> String? {
        if let placed = PlaceTimeLive.signupDeadline(ticket, summary: flow.activity.summary, locale: locale) { return placed }
        let candidates: [String?] = [ticket.endTime, flow.activity.summary.endDate]
        guard let raw = candidates
            .compactMap({ $0?.trimmingCharacters(in: .whitespacesAndNewlines) })
            .first(where: { !$0.isEmpty }) else { return nil }
        return QuestifyCardText.date(raw, locale: locale, displayTimeZone: .current) ?? raw
    }
    /// `截止 12月12日 18:00` under the ticket name (approved `ticketSub`), nil without a deadline.
    private func ticketDetail(_ ticket: ActivityTicket) -> String? {
        guard let deadline = signupDeadlineText(ticket) else { return nil }
        return PlayCloseCopy.text("截止 \(deadline)", "Closes \(deadline)", locale)
    }
    private func openTicketSheet() {
        focusedField = nil
        showingTicketSheet = true
    }
    /// MP baoming.wxml:155-161 儿童年龄 (亲子票): a row inside 费用明细 under the ticket, ages only from the ticket's range.
    @ViewBuilder private var childAgeRow: some View {
        if let range = flow.selectedTicket?.childAgeRange {
            // pq-social: label + menu as one row, the same in the Liquid card as in a grouped Form.
            LabeledContent {
                Picker("registration.childAge.title", selection: childAgeBinding) {
                    Text("registration.childAge.placeholder").tag(Int?.none)
                    ForEach(range.options, id: \.self) { age in
                        Text("\(age) 岁").tag(Optional(age))
                    }
                }
                .labelsHidden()
                .pickerStyle(.menu)
            } label: {
                Text("registration.childAge.title")
            }
            .disabled(!flow.canEdit)
        }
    }
    /// R9-PC-C2-1: MP baoming 主持预约 block (pages/activity/baoming/baoming.wxml:225-241; js:1083), its own section
    /// outside 候补: 状态, 付款截止 when awaiting payment, 撤销申请 (waitlist cancel) and 请求主持.
    private var hostReservation: ActivityHostReservationState? {
        guard let status = flow.waitlistStatus else { return nil }
        let value = status.hostReservation(ticketSoldOut: flow.selectedTicket?.isSoldOut ?? false)
        return value.isShown ? value : nil
    }
    @ViewBuilder private var hostReservationSection: some View {
        if let reservation = hostReservation {
            Section {
                LabeledContent("registration.hostReservation.status") {
                    Text(verbatim: reservation.statusText)
                        .foregroundStyle(reservation.awaitingPayment ? .primary : .secondary)
                }
                if reservation.awaitingPayment, let deadline = flow.waitlistStatus?.expiresAt {
                    LabeledContent("registration.hostReservation.payBy") {
                        Text(deadline, format: .dateTime.month().day().hour().minute())
                    }
                }
                if reservation.canCancel {
                    Button("registration.hostReservation.cancel", role: .destructive) {
                        if flow.prepareWaitlistCancellation() { showingWaitlistCancellation = true }
                    }
                    .foregroundStyle(CheinPaper.danger)
                    .disabled(!flow.canEdit || flow.isMutatingWaitlist)
                    .accessibilityIdentifier("registration.hostReservation.cancel")
                }
                if reservation.canRequest, let ticket = flow.selectedTicket {
                    ClubHostRequestButton(activityID: flow.activity.summary.id, ticketID: ticket.id,
                                          reload: { Task { await flow.loadWaitlist() } })
                }
            } header: { Text("registration.hostReservation.title") }
        }
    }
    private var showsWaitlistReadFailure: Bool {
        flow.block == .waitlistUnavailable && flow.waitlistStatus == nil && !flow.waitlistOutcomeUnknown
            && !flow.isReadingWaitlist && !flow.isMutatingWaitlist
    }
    /// QA-496: with places left the block stays away unless the player is, or may go, on the waitlist (未加入候补 and
    /// 本活动没有候补 say nothing to someone who can simply sign up).
    private var holdsWaitlistPlace: Bool {
        // Leaving or joining without a clear answer blocks the sign-up: 刷新状态 is the way on.
        if flow.waitlistOutcomeUnknown { return true }
        guard let status = flow.waitlistStatus else { return false }
        return status.state != .none || status.eligibility == .eligible
    }
    @ViewBuilder private var waitlistSection: some View {
        // MP baoming.wxml:249 `!hostResv.show`: when 主持预约 is shown it takes over the 候补状态 card.
        if hostReservation == nil, flow.selectedTicket?.isSoldOut == true || holdsWaitlistPlace {
            Section {
                if !flow.waitlistAvailable {
                    Text("registration.waitlist.disabled").foregroundStyle(.secondary)
                } else {
                    if flow.isReadingWaitlist || flow.isMutatingWaitlist { RegistrationPaperBusy("registration.waitlist.loading") }
                    if flow.waitlistOutcomeUnknown { Text("registration.waitlist.unknown").foregroundStyle(.secondary) }
                    if let refusal = Self.waitlistRefusalLine(flow.shownWaitlistRefusal, CoreLoopCopy(locale: locale)) {
                        // #1325: the server refused the join or the cancel (nothing changed); its short Chinese
                        // sentence above the state that the read after it shows.
                        L11LiveLineRow(refusal, symbol: "exclamationmark.triangle", separator: false)
                            .accessibilityIdentifier("registration.waitlist.refusal")
                            .registrationKitRow()
                    }
                    if let status = flow.waitlistStatus {
                        // ui-3 (approved `waitlist`): the state and its one line in one row (icon, title, line),
                        // the actions under it.
                        waitlistStateRow(status)
                        if status.state == .offered, status.expiresAt != nil {
                            RegistrationPaperAction("registration.waitlist.reviewOffer") { Task { await flow.reviewWaitlistOffer() } }
                                .disabled(!flow.canEdit || flow.isReadingWaitlist)
                                .accessibilityIdentifier("registration.waitlist.reviewOffer")
                        }
                        if status.registrationID != nil {
                            if let destination = flow.waitlistOrderDestination, let orderReader {
                                RegistrationPaperAction("profile.orders.detail") {
                                    guard scenePhase == .active, orderDestination == nil, resultOrderDestination == nil, recoveredOrderDestination == nil,
                                          flow.waitlistOrderDestination == destination, orderReader.isConfigured,
                                          orderReader.identity?.accountID == destination.identity.accountID,
                                          orderReader.identity?.epoch == destination.identity.epoch else { return }
                                    if let presentation = RegistrationWaitlistOrderPresentation(destination: destination, readIdentity: orderReader.identity) {
                                        orderDestination = .init(presentation: presentation)
                                    }
                                }
                                .disabled(scenePhase != .active || !orderReader.isConfigured || orderReader.identity?.accountID != destination.identity.accountID || orderReader.identity?.epoch != destination.identity.epoch)
                                .accessibilityIdentifier("registration.waitlist.openOrder")
                            }
                        }
                    }
                    if showsWaitlistReadFailure {
                        // MP baoming.wxml:270-272 cy-inline-error 候补状态读取失败 + 重试: one state, retry inside.
                        L11LiveLineRow(appLocalized("registration.waitlist.loadFailed", locale: locale), symbol: "exclamationmark.triangle",
                                       actionTitle: appLocalized("action.retry", locale: locale), separator: false) {
                            Task { await flow.loadWaitlist() }
                        }
                        .disabled(!flow.canEdit)
                        .accessibilityIdentifier("registration.waitlist.retry")
                        .registrationKitRow()
                    } else {
                        RegistrationPaperAction("registration.waitlist.refresh") { Task { await flow.loadWaitlist() } }
                            .disabled(!flow.canEdit || flow.isReadingWaitlist)
                            .accessibilityIdentifier("registration.waitlist.refresh")
                    }
                    if flow.canJoinWaitlist {
                        // MP baoming.wxml:278: 重新加入候补 after leaving or an expired hold, 加入候补 otherwise.
                        if RegistrationWaitlistCardCopy.isRejoin(flow.waitlistStatus?.state) {
                            RegistrationPaperAction("registration.waitlist.rejoin") { Task { await flow.joinWaitlist() } }
                                .accessibilityIdentifier("registration.waitlist.join")
                        } else {
                            RegistrationPaperAction("registration.waitlist.join") { Task { await flow.joinWaitlist() } }
                                .accessibilityIdentifier("registration.waitlist.join")
                        }
                    }
                    if flow.canCancelWaitlist {
                        // MP baoming.wxml:250/257: 放弃名额 while a place is held, 退出候补 while queued; same review dialog.
                        if flow.waitlistStatus?.state == .offered {
                            Button("registration.waitlist.releaseOffer", role: .destructive) {
                                if flow.prepareWaitlistCancellation() { showingWaitlistCancellation = true }
                            }
                            .foregroundStyle(CheinPaper.danger)
                                .accessibilityIdentifier("registration.waitlist.cancel")
                        } else {
                            Button("registration.waitlist.cancel", role: .destructive) {
                                if flow.prepareWaitlistCancellation() { showingWaitlistCancellation = true }
                            }
                            .foregroundStyle(CheinPaper.danger)
                                .accessibilityIdentifier("registration.waitlist.cancel")
                        }
                    }
                }
            } header: { Text(verbatim: PlayCloseCopy.text("候补", "Waitlist", locale)) } footer: { Text("registration.waitlist.noAutoPayment") }
        }
    }
    /// Icon, state title and one line: the time left while a place is held, else why the player cannot queue, else
    /// the state's line (MP baoming.wxml:247-268).
    private func waitlistStateRow(_ status: RegistrationWaitlistStatus) -> some View {
        TimelineView(.periodic(from: .now, by: 1)) { context in
            L11LiveStateRow(symbol: Self.waitlistSymbol(status.state),
                            title: waitlistTitle(status, now: context.date),
                            line: waitlistLine(status, now: context.date))
        }
        .registrationKitRow()
    }
    private func waitlistTitle(_ status: RegistrationWaitlistStatus, now: Date) -> Text {
        if status.state == .none { return Text(verbatim: PlayCloseCopy.text("未加入候补", "Not on the waitlist", locale)) }
        return Text(LocalizedStringKey(waitlistTitleKey(status, now: now)))
    }
    private func waitlistTitleKey(_ status: RegistrationWaitlistStatus, now: Date) -> String {
        if status.state == .offered, let deadline = status.expiresAt, deadline <= now { return "registration.waitlist.state.EXPIRED" }
        return "registration.waitlist.state." + status.state.rawValue
    }
    private func waitlistLine(_ status: RegistrationWaitlistStatus, now: Date) -> Text? {
        if status.state == .offered, let deadline = status.expiresAt, deadline > now {
            return Text("registration.waitlist.remaining") + Text(verbatim: " ")
                + Text(timerInterval: now...deadline, countsDown: true).monospacedDigit()
        }
        if status.eligibility != .eligible {
            return Text(LocalizedStringKey("registration.waitlist.eligibility." + status.eligibility.rawValue))
        }
        guard RegistrationWaitlistCardCopy.hasDetail(status.state) else { return nil }
        return Text(LocalizedStringKey("registration.waitlist.detail." + status.state.rawValue))
    }
    private static func waitlistSymbol(_ state: RegistrationWaitlistState) -> String {
        switch state {
        case .offered, .claimed, .converted: return "checkmark"
        case .cancelled, .expired, .rejected: return "xmark"
        case .none, .waiting, .requested: return "clock"
        }
    }
    private func reloadCoupons() async {
        guard let couponUsability else {
            couponPhase = .empty
            return
        }
        couponPhase = .loading
        do {
            let rows = try await couponUsability()
            if Task.isCancelled { return }
            couponPhase = rows.isEmpty ? .empty : .ready(rows)
        } catch is CancellationError {
            return
        } catch {
            couponPhase = .failed
        }
    }
    /// Listed price and promotion rows. A quote with no currency stays CNY. Named `*Yuan` rows stay CNY.
    private var listedCurrencyCode: String {
        RegistrationUIMoney.quoteDisplayCode(flow.quoteState.quoteValue?.currency) ?? RegistrationUIMoney.yuanCurrencyCode
    }
    private var quoteSection: some View {
        Section {
            ticketSection
            childAgeRow
            // Source 订单金额 is the selected ticket's listed price; unknown stays unknown.
            // Source k9 p1 N-11: 订单金额 only appears when a deduction row follows; with no quote it is the only amount.
            if flow.selectedTicket != nil && showsOrderAmount {
                RegistrationAmountRow(key: "registrationParity.orderAmount",
                    amount: RegistrationCheckoutFacts(activity: flow.activity, ticket: flow.selectedTicket).orderAmount,
                    currencyCode: listedCurrencyCode, listedPrice: true)
            }
            if flow.waitlistOnly {
                // QA-521: nothing to price until a place is held.
                EmptyView()
            } else if !flow.quoteEnabled {
                Text("registration.form.quoteDisabled").foregroundStyle(.secondary)
            } else if flow.isQuoting {
                // Approved `quoteState` 正在确认价格, as one line of the card.
                registrationBusyRow(PlayCloseCopy.text("正在确认价格", "Confirming the price", locale))
                    .accessibilityIdentifier("registration.form.quoting")
            } else {
                switch flow.quoteState {
                case .received(let quote):
                    if Self.positive(quote.memberDiscountYuan) {
                        RegistrationAmountRow(key: "registration.form.memberDiscount", amount: quote.memberDiscountYuan, deduction: true, currencyCode: RegistrationUIMoney.yuanCurrencyCode)
                    }
                    if let note = RegistrationCheckoutClubBenefit.from(quote)?.noteKey {
                        LabeledContent("registrationParity.clubBenefit") { Text(LocalizedStringKey(note)) }
                            .accessibilityIdentifier("registration.fees.clubBenefit")
                    }
                    // R11-PC-C-2: §17.6 promotion rows (MP baoming.wxml:174-183, pages/activity/utils/quote-view.js:90-110):
                    // 原价 struck through only when it differs from the ticket price, then one deduction per server label.
                    if quote.showsMarketingAdjustments {
                        if let list = quote.listAmount, list != flow.selectedTicket?.price,
                           let text = RegistrationUIMoney.display(list, locale: locale, currencyCode: listedCurrencyCode) {
                            LabeledContent("registration.marketing.listAmount") {
                                Text(verbatim: text).strikethrough().monospacedDigit().foregroundStyle(.secondary)
                            }
                            .accessibilityIdentifier("registration.fees.listAmount")
                        }
                        ForEach(quote.marketingAdjustments) { adjustment in
                            RegistrationAmountRow(key: "registration.fees.adjustment", amount: adjustment.amount, deduction: true,
                                                  currencyCode: listedCurrencyCode, verbatimLabel: adjustment.label)
                        }
                    }
                    // MP baoming.wxml 费用明细 通行证 row (mkt.coveredByPass): after the reductions, before 积分.
                    if quote.coveredByPass {
                        LabeledContent("registration.pass.label") { Text("registration.pass.covered") }
                            .accessibilityIdentifier("registration.fees.coveredByPass")
                    }
                    if Self.positive(quote.couponDeductYuan) {
                        RegistrationAmountRow(key: "registration.form.couponDiscount", amount: quote.couponDeductYuan, deduction: true, currencyCode: RegistrationUIMoney.yuanCurrencyCode)
                    } else if Self.positive(flow.selectedTicket?.price), case .ready(let coupons) = couponPhase {
                        // A free ticket has nothing to deduct, so it offers no coupons (as for points and codes).
                        let usableCoupons = coupons.filter(\.usable)
                        if !usableCoupons.isEmpty {
                            LabeledContent {
                                Text(verbatim: usableCoupons.first?.faceText ?? PlayCloseCopy.text("\(usableCoupons.count) 张可用", "\(usableCoupons.count) available", locale))
                                    .cyText(.bodyCompact)
                                    .foregroundStyle(CYDS.Tone.text2)
                            } label: {
                                Text(verbatim: PlayCloseCopy.text("优惠券", "Coupons", locale))
                                    .foregroundStyle(CYDS.Tone.text)
                            }
                            .accessibilityIdentifier("registration.form.couponAvailable")
                        }
                    }
                    // Source R11 p1 F-10 / P-32: no points (or a ¥0 ticket) means no points row at all, never "−¥0".
                    // Approved `pointsRow`: 积分抵扣, 可用 N 积分 / 抵扣 N 积分, the kit toggle; the deduction row follows it.
                    if showsPointsRow(quote) {
                        pointsToggleRow(quote)
                        if flow.usePoints {
                            RegistrationAmountRow(key: "registration.form.pointsDiscount", amount: quote.pointsDeductYuan, deduction: true, currencyCode: RegistrationUIMoney.yuanCurrencyCode)
                        }
                    }
                    // OWN-D-01.b: the server quoted no deduction, so the toggle went off. Say which of the two reasons applies.
                    if let refusal = flow.pointsRefusal {
                        Text(LocalizedStringKey(refusal.localizationKey)).font(.chein(.footnote)).foregroundStyle(CheinPaper.ink2)
                            .accessibilityIdentifier("registration.form.pointsRefusal")
                    }
                    // Approved `promoRow` (paid tickets only), right above 合计.
                    promoCodeRow
                    if quote.coveredByPass, let payAmount = quote.payAmount, payAmount == .zero {
                        Text("mp.pass.checkout.covered")
                            .font(.chein(.footnote))
                            .foregroundStyle(CheinPaper.ink2)
                            .accessibilityIdentifier("registration.fees.passCoversOrder")
                    }
                    // Approved `totalRow`: 合计 with the 28 pt amount.
                    RegistrationAmountRow(key: "registration.form.total", amount: quote.payAmount,
                                           currencyCode: RegistrationUIMoney.payableDisplayCode(quote.currency),
                                           verbatimLabel: PlayCloseCopy.text("合计", "Total", locale),
                                           // A free ticket's total reads 免费, like its price above.
                                           listedPrice: flow.selectedTicket?.price == .zero, strong: true)
                        .accessibilityIdentifier("registration.form.total")
                    if let refundNotice = NonRefundable24hNotice.feeRowNotice(for: quote) {
                        Text(verbatim: CoreLoopCopy(locale: locale).tr(refundNotice))
                            .font(.chein(.footnote))
                            .foregroundStyle(CheinPaper.ink2)
                            .accessibilityIdentifier("registration.fees.refundPolicy")
                    }
                    if !quote.isUsableForCreate { Text(verbatim: PlayCloseCopy.text("报价加载失败", "Couldn’t load the price", locale)).font(.chein(.subhead)).foregroundStyle(CheinPaper.ink2) }
                case .unavailable:
                    // A failed load: the fixed line and 重试; the request reference stays (RM-02). A refusal is said once,
                    // in the dock with the server's sentence, so the card adds no second message (ui-3 review 12-24).
                    if !quoteRefused {
                        quoteRetryRow(PlayCloseCopy.text("报价加载失败", "Couldn’t load the price", locale))
                        if let row = RequestReferenceRow(pathFragment: "/api/registration/quote") { row }
                    }
                case .idle, .loading:
                    quoteRetryRow(appLocalized("registration.form.quoteNeeded", locale: locale))
                }
            }
        } header: { Text(verbatim: PlayCloseCopy.text("费用", "Price", locale)) }
    }
    /// The fee card shows 报价加载失败 with 重试 (`quoteSection`, a failed load, not a refusal).
    private var feeCardOffersRetry: Bool {
        guard flow.quoteEnabled, !flow.isQuoting, case .unavailable = flow.quoteState else { return false }
        return !quoteRefused
    }
    private var quoteRefused: Bool {
        // `quotePhase` calls every failure refused; only one with the server's sentence is an answer. With consent
        // still open the dock asks for that first, a retry could not succeed.
        if case .unavailable(let issue) = flow.quoteState, issue.serverMessage != nil { return true }
        return flow.checkoutFooterNotice(paymentReadiness: effectivePaymentReadiness) == .consentBeforePrice
    }
    /// One line with 重试 that reads the quote again (same request as before, `flow.requestQuote()`).
    private func quoteRetryRow(_ text: String) -> some View {
        L11LiveLineRow(text, symbol: "exclamationmark.triangle", actionTitle: appLocalized("action.retry", locale: locale),
                       separator: false) {
            Task { await flow.requestQuote() }
        }
        .disabled(!flow.quoteEnabled || !flow.canEdit || flow.isQuoting)
        .accessibilityIdentifier("registration.form.refreshQuote")
        .registrationKitRow()
    }
    /// Approved `pointsRow`: title, 可用 N 积分 (balance when known) or 抵扣 N 积分 while on, and the kit toggle.
    private func pointsToggleRow(_ quote: RegistrationQuote) -> some View {
        let balance = flow.availablePoints?()
        let detail: String?
        if flow.usePoints {
            detail = PlayCloseCopy.text("抵扣 \(quote.pointsUsed) 积分", "\(quote.pointsUsed) points used", locale)
        } else if let balance {
            detail = PlayCloseCopy.text("可用 \(balance) 积分", "\(balance) points available", locale)
        } else {
            detail = nil
        }
        return Toggle(isOn: Binding(
            get: { flow.usePoints },
            set: { if flow.setUsePoints($0) { Task { await flow.requestQuote() } } }
        )) {
            VStack(alignment: .leading, spacing: 3) {
                Text(verbatim: PlayCloseCopy.text("积分抵扣", "Use points", locale))
                    .font(.chein(.body, weight: .semibold))
                    .foregroundStyle(CheinPaper.ink)
                if let detail {
                    Text(verbatim: detail)
                        .font(.chein(.subhead))
                        .foregroundStyle(CheinPaper.ink2)
                        .contentTransition(.numericText())
                }
            }
        }
        .toggleStyle(CheinToggleStyle())
        .disabled(!flow.canEdit)
        .accessibilityIdentifier("registration.form.usePoints")
    }
    private static func positive(_ amount: Decimal?) -> Bool { (amount ?? .zero) > .zero }
    private func showsPointsRow(_ quote: RegistrationQuote) -> Bool {
        // Source also hides the row when the viewer's point balance is 0; the quote carries no balance yet (Cursor).
        quote.pointsUsable && Self.positive(flow.selectedTicket?.price)
    }
    private var showsOrderAmount: Bool {
        guard flow.quoteEnabled, case .received(let quote) = flow.quoteState else { return true }
        return Self.positive(quote.memberDiscountYuan) || Self.positive(quote.couponDeductYuan) || showsPointsRow(quote)
    }
    /// Source 退款规则 (hengyin bde2745d0 / a34ba30c4): every paid ticket lists the platform's three tiers, read-only.
    /// Self-guided (mode 2) tickets count from the ticket start, others from the meeting time.
    @ViewBuilder private var refundTiersSection: some View {
        // Approved `L11PaperNote` 退款与购票规则 under the groups: the platform's three tiers, read-only. Self-guided
        // (mode 2) tickets count from the ticket start, others from the meeting time.
        if let ticket = flow.selectedTicket, Self.positive(ticket.price) {
            Section {
                L11LiveNote(title: PlayCloseCopy.text("退款与购票规则", "Refunds and ticket rules", locale),
                            text: refundRulesText(selfGuided: ticket.selfGuided == true))
                    .accessibilityIdentifier("registration.refundTiers")
                    .registrationBareRow()
            }
        }
    }
    private func refundRulesText(selfGuided: Bool) -> String {
        let zhClock = selfGuided ? "开始前" : "集合前"
        let enClock = selfGuided ? "before the start" : "before meeting"
        return PlayCloseCopy.text(
            "\(zhClock) 24 小时以上：全额退\n\(zhClock) 24 小时内：退 50%\n开始后：不退",
            "More than 24 h \(enClock): full refund\nWithin 24 h \(enClock): 50% refund\nAfter the start: no refund",
            locale)
    }
    /// Approved `promoRow` (CheckoutView.promoRow, paid tickets only): 优惠码 · 输入 opens the system alert with the field
    /// and 使用 (MP baoming.wxml:287-323 `promoCodeDraft`, upper-cased by the flow); an applied code is one row with its
    /// saving and a clear button; a refused code says so in one line. The amounts come from the quote only.
    @ViewBuilder private var promoCodeRow: some View {
        if let price = flow.selectedTicket?.price, price > .zero {
            if let applied = appliedPromoCode {
                HStack(alignment: .center, spacing: 12) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text("pqsocial.registration.promo.applied \(applied)")
                            .font(.chein(.body, weight: .semibold))
                            .foregroundStyle(CheinPaper.ink)
                            .fixedSize(horizontal: false, vertical: true)
                        promoSavingText
                            .font(.chein(.subhead))
                            .foregroundStyle(CheinPaper.ink2)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    Button {
                        promoDraft = ""
                        Task { await flow.clearPromoCode() }
                    } label: {
                        Image(systemName: "multiply.circle.fill")
                            .font(.chein(.body))
                            .foregroundStyle(CheinPaper.ink3)
                            .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .disabled(!flow.canEdit)
                    .accessibilityLabel(Text("pqsocial.registration.promo.clear"))
                    .accessibilityIdentifier("registration.promo.clear")
                }
                .accessibilityElement(children: .contain)
                .accessibilityIdentifier("registration.promo.applied")
            } else {
                L11LiveValueRow(appLocalized("topicPurchase.promo", locale: locale),
                                value: flow.isApplyingPromoCode ? PlayCloseCopy.text("核验中…", "Checking…", locale)
                                                                : PlayCloseCopy.text("输入", "Enter", locale),
                                separator: false, action: openPromoAlert)
                    .disabled(!flow.canEdit || flow.isApplyingPromoCode)
                    .accessibilityIdentifier("registration.promo.field")
                    .registrationKitRow()
                if let promoErrorText {
                    Text(verbatim: promoErrorText)
                        .font(.chein(.footnote))
                        .foregroundStyle(CheinPaper.danger)
                        .accessibilityIdentifier("registration.promo.error")
                }
            }
        }
    }
    private func openPromoAlert() {
        focusedField = nil
        flow.clearPromoIssue()
        showingPromoAlert = true
    }
    /// The code the server applied to the current quote (`promoCodeApplied` + echoed `promoCode`); nil while trying.
    private var appliedPromoCode: String? {
        guard !flow.isApplyingPromoCode, let code = flow.promoCode,
              let quote = flow.quoteState.quoteValue, quote.promoCodeApplied else { return nil }
        return quote.promoCode ?? code
    }
    /// MP `promoSuccessText`: 已减免 ¥X when the code deducts, 一口价 ¥X for a fixed-price code, else 优惠已生效.
    private var promoSavingText: Text {
        let quote = flow.quoteState.quoteValue
        if let off = quote?.promoDiscountYuan, off > .zero,
           let amount = RegistrationUIMoney.display(off, locale: locale, currencyCode: RegistrationUIMoney.yuanCurrencyCode) {
            return Text("pqsocial.registration.promo.deducted \(amount)")
        }
        if let pay = quote?.payAmount,
           let amount = RegistrationUIMoney.display(pay, locale: locale,
                                                    currencyCode: RegistrationUIMoney.quoteDisplayCode(quote?.currency) ?? RegistrationUIMoney.yuanCurrencyCode) {
            return Text("pqsocial.registration.promo.fixedPrice \(amount)")
        }
        return Text("topicPurchase.promoApplied")
    }
    /// MP `promoCodeError`: 请输入优惠码 / the server's reason (else 优惠码无效或已使用) / 网络异常，请重试.
    private var promoErrorText: String? {
        switch flow.promoIssue {
        case .none: return nil
        case .empty?: return appLocalized("topicPurchase.promoRequired", locale: locale)
        case .notApplied(let message)?:
            // A refusal: the server's reason when it gives one, else the approved line 优惠码无效或已过期.
            return TopicPurchaseCheckout.playerRefusal(message) ?? PlayCloseCopy.text("优惠码无效或已过期", "Invalid or expired code", locale)
        case .network?: return appLocalized("pqsocial.registration.promo.network", locale: locale)
        }
    }
    private var confirmationSection: some View {
        Section {
            if flow.creationPolicy.permitsCreation {
                if case .approved(let grant) = flow.creationPolicy {
                    Link("registration.waitlist.legalNotice", destination: grant.noticeURL)
                    if complianceSignupDestination != nil {
                        Button { ownPage = .accountPrivacy } label: { Text("compliance.title") }
                    }
                }
                if flow.creationPolicy.recordsServerConsent {
                    RegistrationPaperAction("registration.waitlist.recordConsent") { Task { await flow.recordSignupConsent() } }
                        .disabled(!flow.canEdit || !flow.consented)
                        .accessibilityIdentifier("registration.waitlist.recordConsent")
                    if flow.isRecordingConsent { RegistrationPaperBusy("registration.waitlist.recordingConsent") }
                    if flow.block == .missingConsent { Text("registration.waitlist.consentUnknown").foregroundStyle(.secondary) }
                }
            } else {
                Label("registration.form.creationDisabled", systemImage: "lock")
                    .accessibilityIdentifier("registration.form.creationDisabled")
                if complianceSignupDestination != nil {
                    Button { ownPage = .accountPrivacy } label: { Text("compliance.title") }
                        .accessibilityIdentifier("compliance.signup.reviewSource")
                }
            }
            if flow.block == .confirmationChanged { Text("registration.form.confirmationChanged").foregroundStyle(.secondary) }
        }
    }
}


/// MP baoming submit cy-inline-error. `quoteRefusal` selects the title; `subtitle` is the server sentence only.
private struct RegistrationSubmitFailure: Equatable {
    var quoteRefusal: Bool
    var subtitle: String?
}

/// `loadErrorMsg` under 活动信息加载失败. Nil is not a state: a failure always has one of these.
private enum RegistrationActivityInfoSubtitle: Equatable {
    /// The response came back and `msg` was non-empty.
    case server(String)
    /// The response came back and was not a success, and `msg` was missing. 请稍后重试.
    case retryLater
    /// The request did not come back. 加载失败，请重试.
    case didNotReturn
}

/// #21, ui-3 review 12-24: what a pull's activity-info read answered.
private enum RegistrationPullAnswer: Equatable {
    /// A usable activity or the club gate.
    case usable
    /// The server refused with its own sentence: the first read's page state.
    case refused(RegistrationActivityInfoSubtitle)
    /// A lost connection or a server fault: 刷新失败，请重试.
    case failed
    /// The read was cancelled: say nothing.
    case cancelled

    static func from(_ subtitle: RegistrationActivityInfoSubtitle?) -> RegistrationPullAnswer {
        switch subtitle {
        case nil: return .usable
        case .server(let message)?: return .refused(.server(message))
        case .retryLater?, .didNotReturn?: return .failed
        }
    }
}

/// #21: hands the pull's activity-info read back to the awaiting `.refreshable`. Every read ends in `finish`; only
/// the answer for the pull being awaited (its token) resumes it.
@MainActor private final class RegistrationPullWaiter {
    private var continuation: CheckedContinuation<RegistrationPullAnswer, Never>?
    private var token = 0

    func wait(token: Int, start: () -> Void) async -> RegistrationPullAnswer {
        finish(self.token, answer: .cancelled)
        return await withCheckedContinuation { (continuation: CheckedContinuation<RegistrationPullAnswer, Never>) in
            self.continuation = continuation
            self.token = token
            start()
        }
    }

    func finish(_ token: Int, answer: RegistrationPullAnswer) {
        guard token == self.token, let continuation else { return }
        self.continuation = nil
        continuation.resume(returning: answer)
    }
}

/// MP baoming `getActivityInfo` / `retryActivityInfo`. This read decides the error on its own.
@MainActor
private struct RegistrationActivityInfoRefresh: View {
    let activityID: Int
    let attempt: Int
    /// #21: a pull's read. It answers only `onPulled` (usable or not) and never replaces the page.
    var pull: Int = 0
    var onPulled: (Int, RegistrationPullAnswer) -> Void = { _, _ in }
    /// Nil when this response is a usable activity or the club gate. A failure always carries a subtitle.
    let onChange: (RegistrationActivityInfoSubtitle?) -> Void
    @EnvironmentObject private var session: AppSession

    private enum Outcome {
        case cancelled
        case answered(RegistrationActivityInfoSubtitle?)
    }

    var body: some View {
        Color.clear
            .frame(width: 0, height: 0)
            .accessibilityHidden(true)
            .task(id: attempt) { await reload() }
            .task(id: pull) { await pullRead() }
    }

    private func reload() async {
        if case .answered(let subtitle) = await read() { onChange(subtitle) }
    }

    private func pullRead() async {
        let token = pull
        var answer = RegistrationPullAnswer.cancelled
        defer { onPulled(token, answer) }
        guard token > 0 else { return }
        if case .answered(let subtitle) = await read() { answer = .from(subtitle) }
    }

    private func read() async -> Outcome {
        if Task.isCancelled { return .cancelled }
        // Missing id is the page's missing-param state, not this load-failure title.
        guard activityID > 0 else {
            return Task.isCancelled ? .cancelled : .answered(nil)
        }
        guard let configuration = session.regionalConfiguration?.apiConfiguration else {
            return Task.isCancelled ? .cancelled : .answered(.didNotReturn)
        }
        let token: String?
        if session.account == nil {
            token = nil
        } else if let value = session.token {
            token = value
        } else {
            return Task.isCancelled ? .cancelled : .answered(.didNotReturn)
        }
        do {
            let request = try AuthRequestBuilder.makeFormRequest(
                url: configuration.baseURL.appendingPathComponent("api/activity/info"),
                fields: ["id": String(activityID)],
                token: token)
            let (data, _) = try await session.compositionTransport.send(request)
            if Task.isCancelled { return .cancelled }
            return .answered(Self.failureSubtitle(parsing: data))
        } catch is CancellationError {
            return .cancelled
        } catch {
            return Task.isCancelled ? .cancelled : .answered(.didNotReturn)
        }
    }

    /// Success and the club gate clear the error. Anything else that came back is a refusal.
    static func failureSubtitle(parsing data: Data) -> RegistrationActivityInfoSubtitle? {
        guard let object = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] else {
            return .retryLater
        }
        if isGate(object) || isReadyActivity(object) { return nil }
        if let message = serverMessage(object["msg"]) { return .server(message) }
        return .retryLater
    }

    /// `res.code == '200'` (number or numeric string) and `data.gate === true`.
    private static func isGate(_ object: [String: Any]) -> Bool {
        guard codeIs200(object["code"]), let data = object["data"] as? [String: Any] else { return false }
        return literalTrue(data["gate"])
    }

    /// `code == 200`, a truthy `data.id`, and tickets that are absent or each a priced record.
    private static func isReadyActivity(_ object: [String: Any]) -> Bool {
        guard codeIs200(object["code"]), let data = object["data"] as? [String: Any], activityIDPresent(data["id"]) else { return false }
        if data["omsTicketList"] == nil || data["omsTicketList"] is NSNull { return true }
        guard let tickets = data["omsTicketList"] as? [Any] else { return false }
        return tickets.allSatisfy(ticketIsValid)
    }

    private static func codeIs200(_ value: Any?) -> Bool {
        if let text = value as? String { return text == "200" }
        guard let number = value as? NSNumber, !isBoolean(number) else { return false }
        return number.intValue == 200
    }

    /// JS `!!id`. Zero, an empty string, and null are not an activity.
    private static func activityIDPresent(_ value: Any?) -> Bool {
        guard let value, !(value is NSNull) else { return false }
        if let text = value as? String { return !text.isEmpty }
        guard let number = value as? NSNumber else { return false }
        if isBoolean(number) { return number.boolValue }
        return number.doubleValue.isFinite && number.doubleValue != 0
    }

    /// `ticket.id != null && ticket.id !== ''`, and `price` is a finite number ≥ 0.
    private static func ticketIsValid(_ value: Any) -> Bool {
        guard let ticket = value as? [String: Any] else { return false }
        guard ticketIDPresent(ticket["id"]) else { return false }
        guard let price = ticket["price"] as? NSNumber, !isBoolean(price) else { return false }
        let amount = price.doubleValue
        return amount.isFinite && amount >= 0
    }

    private static func ticketIDPresent(_ value: Any?) -> Bool {
        guard let value, !(value is NSNull) else { return false }
        if let text = value as? String { return !text.isEmpty }
        return true
    }

    /// A non-empty `msg` is the subtitle. An empty string is missing, the same as no field.
    private static func serverMessage(_ value: Any?) -> String? {
        guard let text = value as? String, !text.isEmpty else { return nil }
        return text
    }

    private static func literalTrue(_ value: Any?) -> Bool {
        guard let number = value as? NSNumber else { return false }
        return isBoolean(number) && number.boolValue
    }

    private static func isBoolean(_ number: NSNumber) -> Bool {
        CFGetTypeID(number) == CFBooleanGetTypeID()
    }
}

private struct RegistrationAmountRow: View {
    @Environment(\.locale) private var locale
    @Environment(\.dynamicTypeSize) private var typeSize
    let key: String
    let amount: Decimal?
    var deduction = false
    var currencyCode: String? = nil
    /// R11-PC-C-2: server promotion label shown verbatim (MP baoming.wxml:179).
    var verbatimLabel: String? = nil
    /// MP baoming.wxml 订单金额 is the ticket's listed price: always shown like 票种价格 (¥ amount, 免费, 价格待定), never a bare dash.
    var listedPrice = false
    /// Approved `totalRow`: 合计 with the 28 pt number.
    var strong = false
    private var valueFont: Font { strong ? .cheinNumber(28, relativeTo: .title) : .chein(.body, weight: .bold) }
    /// Approved `fees` rows: label left (17 semibold ink), amount right (tabular); a deduction keeps its minus sign.
    /// AX5: the amount goes under its label with the full width, so it never breaks inside its digits.
    private var stacked: Bool { typeSize.isAccessibilitySize }
    var body: some View {
        let layout: AnyLayout = stacked
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 4))
            : AnyLayout(HStackLayout(alignment: .center, spacing: 12))
        return layout {
            Group {
                if let verbatimLabel { Text(verbatim: verbatimLabel) } else { Text(LocalizedStringKey(key)) }
            }
            .font(.chein(.body, weight: .semibold))
            .foregroundStyle(CheinPaper.ink)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            Group {
                if listedPrice {
                    Text(verbatim: listedText).monospacedDigit().foregroundStyle(CYColor.textPrimary).accessibilityIdentifier(key + ".amount")
                } else if let text = RegistrationUIMoney.display(amount, locale: locale, currencyCode: currencyCode) {
                    VStack(alignment: stacked ? .leading : .trailing, spacing: 2) {
                        Text(verbatim: deduction && amount != .zero ? "−\(text)" : text)
                            .monospacedDigit().foregroundStyle(CYColor.textPrimary).accessibilityIdentifier(key + ".amount")
                        if currencyCode == nil { Text("registration.form.currencyUnknown").font(.chein(.footnote)).foregroundStyle(CheinPaper.ink3) }
                    }
                } else {
                    // Unknown amount: 价格待定, never a bare dash. Paid amounts stay visible while online payment is closed;
                    // the sheet's block reason (registration.sheet.block.paymentRequired) says why paying is unavailable.
                    Text("registration.sheet.priceTBC").foregroundStyle(CYColor.textSecondary).accessibilityIdentifier(key + ".amount")
                }
            }
            .font(valueFont)
            .multilineTextAlignment(stacked ? .leading : .trailing)
            .fixedSize(horizontal: false, vertical: true)
        }
        .frame(minHeight: strong ? 44 : 0)
        .accessibilityElement(children: .combine)
    }
    private var listedText: String {
        guard let amount, !amount.isNaN, amount >= .zero else { return appLocalized("registration.sheet.priceTBC", locale: locale) }
        if amount == .zero { return appLocalized("registration.sheet.free", locale: locale) }
        return RegistrationUIMoney.display(amount, locale: locale, currencyCode: currencyCode)
            ?? appLocalized("registration.sheet.priceTBC", locale: locale)
    }
}

/// Do not display arbitrary Error descriptions, quote signatures, provider parameters,
/// credentials or contact fields. Verified structured server messages remain available.
private struct RegistrationIssueText: View {
    @Environment(\.locale) private var locale
    let issue: RegistrationCoordinatorIssue
    private var message: String? { RegistrationSheetView.serverLine(issue.serverMessage, CoreLoopCopy(locale: locale)) }
    var body: some View {
        if let message {
            Text(verbatim: message).cyText(.body).foregroundStyle(.secondary)
        }
    }
}

/// The create receipt identifies the order. Only its independent status read can confirm it.
enum RegistrationReceiptDisplay: Equatable {
    case submitted, awaitingPayment, paid, zeroDue

    init(result: RegistrationCreateResult, readback: RegistrationReadbackState) {
        self = .submitted
        guard case .received(let status) = readback,
              status.registrationID == result.registrationID,
              status.verificationStatus == nil || status.verificationStatus == 0 else { return }
        if status.registrationStatus == 1, status.paymentStatus == 0 || status.paymentStatus == 1,
           result.payableAmount.map({ $0 > .zero }) == true || result.hasPaymentParameters {
            self = .awaitingPayment
            return
        }
        // Zero-cash orders (including discounts) also complete with both statuses set to 2.
        guard status.registrationStatus == 2, status.paymentStatus == 2,
              let amount = result.payableAmount else { return }
        if amount > .zero { self = .paid }
        else if amount == .zero, !result.hasPaymentParameters { self = .zeroDue }
    }

    var confirmed: Bool { self == .paid || self == .zeroDue }

    static func statusKey(_ status: RegistrationStatusSnapshot) -> String {
        switch status.registrationStatus {
        case 3, 4:
            return RegistrationUIStatus.registrationKey(status.registrationStatus)
        case 1 where status.paymentStatus == 0 || status.paymentStatus == 1:
            return RegistrationUIStatus.registrationKey(status.registrationStatus)
        case 2 where status.verificationStatus == 1:
            return "orderLifecycle.timeline.verified"
        case 2 where status.paymentStatus == 2 && (status.verificationStatus == nil || status.verificationStatus == 0):
            return RegistrationUIStatus.registrationKey(status.registrationStatus)
        default:
            return "ticketWallet.status.unknown"
        }
    }
}

@MainActor
private struct RegistrationOperationSections: View {
    @Environment(\.analyticsEventClient) private var analytics
    @Environment(\.locale) private var locale
    let flow: RegistrationUIFlow
    let revision:UInt64
    var orderReader: (any ProfileReading)? = nil
    /// P32: the "Pay with" row's choice, so the pay button is that method.
    var payMethod: RegistrationPayMethod? = nil
    /// The matching order the page has pushed (owned by the page, so the push does not remove its own link).
    @Binding var uncertainOrderID: Int?
    /// 查看订单 is pushed by the page (its state), so the push keeps the result open under it.
    @Binding var ownPage: RegistrationOwnPage?
    var body: some View {
        if flow.retainedForAnotherActivity {
            Section { Text(verbatim: PlayCloseCopy.text("另一场活动的报名还没完成", "Another sign-up isn’t finished yet", locale)).foregroundStyle(CheinPaper.ink2) }
        }
        switch flow.creationState {
        case .idle:
            // R11-PC-C-2: MP baoming.js:1495 app.tips(CONFLICT_TEXT[conflict]); the quote above is already new.
            if let conflict = flow.createConflictMessage.flatMap({ RegistrationSheetView.serverLine($0, CoreLoopCopy(locale: locale)) }) {
                Section {
                    Label(conflict, systemImage: "arrow.clockwise.circle")
                        .foregroundStyle(CheinPaper.ink2)
                        .accessibilityIdentifier("registration.form.createConflict")
                }
            }
        case .submitting:
            Section { RegistrationPaperBusy("registration.form.creating") }
        case .outcomeUnknown:
            Section("registration.form.outcomeUnknown") {
                // One line, one way on (核对我的订单); never a second submit.
                Text(verbatim: PlayCloseCopy.text("可能已报名，请先核对订单，勿重复提交", "You may be signed up. Check your orders; don’t submit again.", locale))
                    .accessibilityIdentifier("registration.form.outcomeUnknown")
                if let row = RequestReferenceRow(pathFragment: "/api/registration/create") { row }
                if flow.coordinator.canRecheckRefusedCreate || (flow.isReadingStatus && flow.createRefusal != nil) {
                    // QA-533 (b): the server refused and its work is finished; one read of the own orders frees the
                    // sign-up (none found) or opens the order this request wrote.
                    RegistrationPaperAction("registration.w206.checkOrders") {
                        Task { await flow.recheckRefusedCreate() }
                    }.disabled(!flow.canRecheckRefusedCreate).accessibilityIdentifier("registration.recheckRefusedCreate")
                    if flow.isReadingStatus { RegistrationPaperBusy("registration.form.readingStatus") }
                } else if let orderReader {
                    RegistrationUncertainOrdersCheck(flow: flow, reader: orderReader, openOrder: $uncertainOrderID)
                }
            }
        case .responseReceived(_, let result):
            // PC-C-2-1: a result in user terms (MP baoming.js:1932-1975 报名成功 / 待支付) that lands on the order
            // (MP redirects to orderinfo?id=<registrationId>). Engineering facts stay in DEBUG builds only.
            let display = RegistrationReceiptDisplay(result: result, readback: flow.readbackState)
            let showsPaymentSection = (result.payableAmount ?? .zero) > .zero || result.hasPaymentParameters
            // Approved `checkout-success`: kicker, serif moment title, one line, then the entry ticket (no code stub:
            // the wallet holds the code), then the 订单 group with 查看订单; 查看票夹 in the dock.
            // ui-3: the header and the ticket card only once there is a ticket (paid or free, read back); before that
            // the page is 报名已提交 with the event row, the amount and the pay step.
            if display.confirmed {
                Section {
                    VStack(alignment: .leading, spacing: 0) {
                        L11LiveSuccessHeader(kicker: flow.activity.summary.name, title: resultTitle(display), line: resultLine(display))
                        L11LiveTicketCard(kicker: flow.selectedTicket.map { "\($0.name) × 1" }, title: flow.activity.summary.name,
                                          line: resultEventLine, fields: resultFields(display))
                    }
                    .accessibilityElement(children: .contain)
                    .accessibilityIdentifier("registration.result")
                    .registrationBareRow()
                }
            }
            Section {
                if let number = result.registrationNo, !number.isEmpty {
                    LabeledContent(PlayCloseCopy.text("订单号", "Order number", locale)) {
                        Text(verbatim: number).monospacedDigit().foregroundStyle(CheinPaper.ink2)
                    }
                }
                // Approved `checkout-success` 实付 once paid; 总计 while the order still waits for payment.
                if showsPaymentSection {
                    // The answer names no currency: the quote it was made from does. Without that quote it stays unknown.
                    RegistrationAmountRow(key: "registration.form.total", amount: result.payableAmount,
                                          currencyCode: flow.quoteState.quoteValue.map { RegistrationUIMoney.payableDisplayCode($0.currency) },
                                          verbatimLabel: display == .paid ? PlayCloseCopy.text("实付", "Paid", locale) : nil)
                }
                // One way to the order: the checked 查看订单 of the result group once it exists, else this link.
                if orderReader != nil, flow.resultOrderDestination == nil {
                    // QA-557: 查看订单 opens the native order-detail, as 我的订单 does (`ownPageView`).
                    Button { ownPage = .order(result.registrationID) } label: {
                        Text("registration.result.viewOrder")
                            .font(.chein(.body, weight: .semibold))
                            .frame(maxWidth: .infinity, minHeight: CheinHit.minimum, alignment: .leading)
                    }
                    .accessibilityIdentifier("registration.result.viewOrder")
                }
                #if DEBUG
                // DEBUG only (UI tests read these): the raw create response and the status read.
                Group {
                    Text("registration.form.createdResponse").cyText(.caption).foregroundStyle(CYColor.textSecondary)
                    LabeledContent("registration.form.registrationID", value: String(result.registrationID))
                    if let number = result.registrationNo, !number.isEmpty {
                        LabeledContent("registration.form.registrationNumber", value: number)
                    }
                    RegistrationPaperAction("registration.form.readStatus") { Task { await flow.readKnownStatus() } }
                        .disabled(!flow.canReadStatus || display.confirmed).accessibilityIdentifier("registration.form.readStatus")
                }
                #endif
            } header: { Text(verbatim: PlayCloseCopy.text("订单", "Order", locale)) }
            .onAppear {
                guard !result.hasPaymentParameters else { return }
                var properties: [String: PlayWireValue] = ["registrationId": .integer(Int64(result.registrationID))]
                if let amount = result.payableAmount, let value = MiniProgramAnalytics.amount(amount) { properties["payableAmount"] = value }
                MiniProgramAnalytics.track(analytics, "signup_submit", bizType: "activity",
                    bizID: MiniProgramAnalytics.bizID(flow.activity.summary.id), pagePath: "/pages/activity/baoming/baoming",
                    properties: properties, idempotencyKey: "signup_submit_registration_\(result.registrationID)")
            }
            // Paid and read back: the header says 支付成功 and the dock opens the ticket, so the pay step goes.
            if showsPaymentSection, !display.confirmed {
                RegistrationPaySection(
                    registrationID: result.registrationID,
                    payableAmount: result.payableAmount,
                    quote: flow.quoteState.quoteValue,
                    quoteReceivedAt: flow.currentQuoteReceivedAt,
                    consented: flow.consented,
                    requiresFreshQuote: flow.quoteState.quoteValue != nil,
                    channel: RegistrationAppPayResolver.inAppChannel,
                    onExpiredRebuild: { Task { await flow.requestQuote() } },
                    payMethod: payMethod,
                    // fix/1128-cn-pay P0-2/P1-2: the create's APP params open WeChat; a paid read refreshes the status.
                    initialPayParams: result.payParams,
                    onSettled: { Task { await flow.readKnownStatus() } }
                )
            }
        }
        switch flow.readbackState {
        case .idle: EmptyView()
        case .loading: Section { RegistrationPaperBusy("registration.form.readingStatus") }
        case .unavailable:
            Section {
                // One line, no server sentence (standard C); the request reference stays (RM-02).
                Text(verbatim: PlayCloseCopy.text("报名状态加载失败", "Couldn’t load the sign-up status", locale))
                if let row = RequestReferenceRow(pathFragment: "/api/registration/info") { row }
            }
        case .received(let snapshot):
            Section("registration.form.serverStatus") {
                LabeledContent("registration.form.registrationStatus") {
                    Text(LocalizedStringKey(RegistrationReceiptDisplay.statusKey(snapshot)))
                }
                #if DEBUG
                statusRow("registration.form.registrationCode", snapshot.registrationStatus)
                statusRow("registration.form.paymentCode", snapshot.paymentStatus)
                statusRow("registration.form.verificationCode", snapshot.verificationStatus)
                #endif
            }.accessibilityIdentifier("registration.form.statusSnapshot")
        }
    }
    /// 报名成功 (free, done) / 支付成功 (paid, read back) / 报名已提交 otherwise; the server status decides, never the tap.
    private func resultTitle(_ display: RegistrationReceiptDisplay) -> String {
        switch display {
        case .paid: return PlayCloseCopy.text("支付成功", "Paid", locale)
        case .zeroDue: return appLocalized("registration.result.success", locale: locale)
        case .submitted, .awaitingPayment: return appLocalized("registration.result.submitted", locale: locale)
        }
    }
    private func resultLine(_ display: RegistrationReceiptDisplay) -> String? {
        switch display {
        case .paid, .zeroDue: return PlayCloseCopy.text("票已放入票夹", "Your ticket is in the wallet", locale)
        case .awaitingPayment: return appLocalized("registration.result.payHint", locale: locale)
        case .submitted: return nil
        }
    }
    /// `date · place` of the event, as the checkout's event row (no placeholder when unknown).
    private var resultEventLine: String? {
        let summary = flow.activity.summary
        let start = summary.startDate.flatMap { $0.isEmpty ? nil : $0 }
        let date = PlaceTimeLive.cardDate(summary.placeTime, utc: summary.placeTime.startAtUtc, chinaText: start, locale: locale) ?? QuestifyCardText.date(start, locale: locale, displayTimeZone: .current) ?? start
        let facts = RegistrationCheckoutFacts(activity: flow.activity, ticket: flow.selectedTicket)
        let parts = [date, facts.meetingPoint ?? facts.venue].compactMap { $0 }
        return parts.isEmpty ? nil : parts.joined(separator: " · ")
    }
    /// 参与人 from the confirmed draft; 入场 出示入场码 only once the ticket is in the wallet.
    private func resultFields(_ display: RegistrationReceiptDisplay) -> [L11LiveTicketCard.Field] {
        var fields: [L11LiveTicketCard.Field] = []
        let name = flow.draft.trimmedName
        if !name.isEmpty { fields.append(.init(PlayCloseCopy.text("参与人", "Participant", locale), name)) }
        if display.confirmed { fields.append(.init(PlayCloseCopy.text("入场", "Entry", locale), PlayCloseCopy.text("出示入场码", "Show code", locale))) }
        return fields
    }
    private func statusRow(_ key: String, _ code: Int?) -> some View {
        LabeledContent {
            if let code { Text(verbatim: String(code)) }
            else { Text("registration.form.unknownStatus") }
        } label: { Text(LocalizedStringKey(key)) }
    }
}


/// One read-only look at the viewer's own orders after an unknown create outcome. A match is
/// not proof of this submission, so the retained request stays locked and nothing is retried.
@MainActor
private struct RegistrationUncertainOrdersCheck: View {
    @Environment(\.locale) private var locale
    let flow: RegistrationUIFlow
    let reader: any ProfileReading
    /// ui-3 review 12-24: the row sets the page's id and the page pushes the order, so the result is not owned by
    /// the link that pushed it.
    @Binding var openOrder: Int?
    @Environment(\.scenePhase) private var scenePhase
    @State private var cache = RegistrationUncertainEvidenceCache()
    private var scope: RegistrationUncertainEvidenceScope? {
        .capture(flow: flow, reader: reader, isActive: scenePhase == .active)
    }
    var body: some View {
        let currentScope = scope
        let current = cache.isCurrent(currentScope)
        let evidence = current ? cache.evidence : nil
        let reading = current && cache.reading
        let failed = current && cache.failed
        RegistrationPaperAction("registration.w206.checkOrders") {
            guard let capturedScope = scope else { return }
            let token = cache.begin(capturedScope)
            Task {
                do {
                    let result = try await flow.uncertainOutcomeEvidence(orders: reader)
                    try Task.checkCancellation()
                    cache.finish(result, for: token, current: scope)
                } catch {
                    cache.fail(for: token, current: scope, cancelled: error is CancellationError)
                }
            }
        }.disabled(currentScope == nil || reading || evidence != nil).accessibilityIdentifier("registration.checkOrders")
        // A new account, request, visit or a background app clears the result (the scope changes); pushing one of
        // the matching orders does not, so the rows are still there after 返回.
        .onChange(of: currentScope) { _, _ in cache.clear() }
        .onDisappear { if openOrder == nil { cache.clear() } }
        if reading { RegistrationPaperBusy("registration.form.readingStatus") }
        if failed { Text(verbatim: PlayCloseCopy.text("订单加载失败", "Couldn’t load orders", locale)).accessibilityIdentifier("registration.checkOrders.failed") }
        switch evidence {
        case .noMatchingOrder?:
            Text("registration.w206.noMatchingOrder").accessibilityIdentifier("registration.checkOrders.none")
        case .matchingOrders(let ids)?:
            Text("registration.w206.matchingOrders \(ids.count)").accessibilityIdentifier("registration.checkOrders.matches")
            // ui-3 review 12-24: one row per matching order keeps the way on (read-only: it only opens the order).
            ForEach(Array(ids.enumerated()), id: \.element) { index, id in
                Button {
                    openOrder = id
                } label: {
                    Text(verbatim: ids.count > 1
                         ? PlayCloseCopy.text("查看订单 \(index + 1)", "View order \(index + 1)", locale)
                         : PlayCloseCopy.text("查看订单", "View order", locale))
                        .font(.chein(.body, weight: .semibold))
                        .foregroundStyle(CheinPaper.ink)
                        .frame(maxWidth: .infinity, minHeight: CheinHit.minimum, alignment: .leading)
                        .contentShape(Rectangle())
                }
                .buttonStyle(CheinPaperRowPress())
                .accessibilityIdentifier("registration.checkOrders.open.\(id)")
            }
        case .notApplicable?, nil: EmptyView()
        }
    }
}

@MainActor
private struct RegistrationOrderAndLifecycleModifier: ViewModifier {
    let flow: RegistrationUIFlow
    let preselectedTicketID: Int?
    let orderReader: (any ProfileReading)?
    let participantReader: (any ProfileReading)?
    let participantCoordinator: ParticipantMutationCoordinator?
    let scenePhase: ScenePhase
    @Binding var orderDestination: RegistrationWaitlistOrderVisit?
    @Binding var resultOrderDestination: RegistrationResultOrderPresentation?
    @Binding var recoveredOrderDestination: RegistrationRecoveredOrderPresentation?
    @Binding var showingAddParticipant: Bool
    /// #4: the participant form's unsaved-input flag, read by the kit guard around the sheet.
    @State private var participantFormDirty = false
    @Binding var showingWaitlistCancellation: Bool
    @Binding var showingConfirmation: Bool
    @Binding var showingNonRefundable: Bool
    @Binding var nonRefundableConfirmed: Bool
    /// The sheet's own pushed page is on top. Its disappearing is not a leave: the flow keeps its form and choice.
    let coveredByOwnPage: Bool
    /// Set when the sheet disappeared under its own pushed page; coming back keeps the open flow.
    @State private var keptOpen = false

    func body(content: Content) -> some View {
        content
            .onChange(of: flow.waitlistCancellation) { _, value in
                if value == nil { showingWaitlistCancellation = false }
            }
            .task(id: flow.identity) {
                if keptOpen {
                    keptOpen = false
                    // Back from 参与人 (or the order): the same account keeps its form, ticket and person. Only reads
                    // the push cancelled run again; another account opens the flow anew below.
                    if flow.hasCurrentSession {
                        guard flow.canEdit, !flow.activity.tickets.isEmpty else { return }
                        await flow.loadParticipants()
                        if flow.quoteState.quoteValue == nil { await flow.requestQuote() }
                        return
                    }
                }
                flow.open()
                if let preselectedTicketID, flow.activity.tickets.contains(where: { $0.id == preselectedTicketID }) {
                    flow.selectTicket(id: preselectedTicketID)
                }
                // R7-PC-C2-4: an activity with no ticket is blocked (暂无可用票); never quote the bare activity.
                guard !flow.activity.tickets.isEmpty else { return }
                // Independent reads: a slow participant list must not hide the quote form.
                async let participants: Void = flow.loadParticipants()
                async let quote: Void = flow.requestQuote()
                _ = await (participants, quote)
            }
            .task(id: flow.waitlistReadKey) { await flow.loadWaitlist() }
            .task(id: flow.waitlistStatus?.expiresAt) {
                guard let deadline = flow.waitlistStatus?.expiresAt else { return }
                while deadline > Date() {
                    do { try await Task.sleep(for: .seconds(min(deadline.timeIntervalSinceNow, 86_400))) } catch { return }
                }
                flow.checkWaitlistDeadline()
            }
            .cySheet(item: $orderDestination) { visit in Group {
                if let orderReader {
                    RegistrationWaitlistOrderSheet(presentation: visit.presentation, reader: orderReader,
                        isCurrent: { RegistrationWaitlistOrderVisit.permits(visit, current: orderDestination,
                            destination: flow.waitlistOrderDestination, isActive: scenePhase == .active) })
                        .themeDomain(.player)
                }
            }.cySheet(detents: [.large]) }
            .onChange(of: flow.waitlistReadKey) { _, _ in orderDestination = nil }
            .onChange(of: flow.waitlistOrderDestination) { _, _ in orderDestination = nil }
            .cySheet(item: $resultOrderDestination) { presentation in Group {
                if let orderReader {
                    RegistrationResultOrderSheet(presentation: presentation, reader: orderReader,
                        isCurrent: { resultOrderDestination == presentation &&
                            flow.resultOrderDestination == presentation.destination && scenePhase == .active })
                        .themeDomain(.player)
                }
            }.cySheet(detents: [.large]) }
            .cySheet(item: $recoveredOrderDestination) { presentation in Group {
                if let orderReader {
                    RegistrationRecoveredOrderSheet(presentation: presentation, reader: orderReader,
                        isCurrent: { recoveredOrderDestination == presentation &&
                            flow.recoveredOrderDestination == presentation.destination && scenePhase == .active })
                        .themeDomain(.player)
                }
            }.cySheet(detents: [.large]) }
            .onChange(of: flow.recoveredOrderDestination) { _, _ in recoveredOrderDestination = nil }
            .onChange(of: flow.resultOrderDestination) { _, _ in resultOrderDestination = nil }
            .onChange(of: scenePhase) { _, phase in
                if phase == .background { orderDestination = nil; resultOrderDestination = nil; recoveredOrderDestination = nil; flow.retireResultOrderNavigation() }
            }
            // Native audit 1224 #4: 新增参与人 opens tall (a form) and asks through the kit guard before typed text is lost.
            .cyLayeredSheet(isPresented: $showingAddParticipant, detents: [.large],
                            onDismiss: { participantFormDirty = false }) { Group {
                if let participantReader, let participantCoordinator {
                    NavigationStack {
                        ParticipantFormView(reader: participantReader, coordinator: participantCoordinator,
                            onSaved: { if participantCoordinator.savedParticipant == nil { Task { await flow.loadParticipants() } } },
                            onCreated: { row, identity in Task { await flow.selectCreatedParticipant(row, identity: identity) } },
                            isDirty: $participantFormDirty, pushesCountryList: true)
                    }
                    .cheinDirtyGuard($participantFormDirty)
                    .themeDomain(.player)
                }
            } }
            .onChange(of: flow.identity) { _, _ in showingAddParticipant = false }
            .onChange(of: flow.participantsIdentity) { _, _ in
                showingAddParticipant = false
                flow.synchronizeParticipantIdentity()
                guard scenePhase == .active, flow.hasCurrentSession else { return }
                Task { await flow.loadParticipants() }
            }
            .onChange(of: flow.confirmation) { _, value in
                if value == nil { showingConfirmation = false; showingNonRefundable = false }
            }
            .onChange(of: flow.quoteState) { _, _ in nonRefundableConfirmed = false }
            .onDisappear {
                // Pushing 参与人 hid the sheet: leaving here cleared the form, so a picked person never applied and the
                // page came back on the default one. Only a real leave (back, close, another tab) ends the flow.
                if coveredByOwnPage { keptOpen = true } else { flow.leave() }
            }
    }
}




/// Selection ticks for the player's own choices, kept out of `RegistrationSheetView.body` so the body type-checks in time.
private struct RegistrationSelectionHaptics<T: Equatable, P: Equatable>: ViewModifier {
    let ticket: T?
    let participant: P?
    let consented: Bool
    func body(content: Content) -> some View {
        let ticketChanged: (T?, T?) -> Bool = Self.userChange
        let participantChanged: (P?, P?) -> Bool = Self.userChange
        return content
            .cyHaptic(.selection, trigger: ticket, where: ticketChanged)
            .cyHaptic(.selection, trigger: participant, where: participantChanged)
            .cyHaptic(.selection, trigger: consented)
    }
    /// A change between two real values; the first automatic preselect (nil → id) stays silent.
    private static func userChange<V: Equatable>(_ old: V?, _ new: V?) -> Bool {
        guard let old, let new else { return false }
        return old != new
    }
}

/// MP `pages/activity/baoming/baoming.wxml:243-280` waitlist card copy rules.
enum RegistrationWaitlistCardCopy {
    /// States whose MP block has a second explanatory line.
    static func hasDetail(_ state: RegistrationWaitlistState) -> Bool {
        switch state {
        case .offered, .waiting, .claimed, .converted: return true
        default: return false
        }
    }
    /// MP shows 重新加入候补 for CANCELLED / EXPIRED.
    static func isRejoin(_ state: RegistrationWaitlistState?) -> Bool {
        state == .cancelled || state == .expired
    }
}

// MARK: - pq-social Liquid sections

@available(iOS 18.0, *)
private struct RegistrationBareRowKey: ContainerValueKey {
    static let defaultValue = false
}

@available(iOS 18.0, *)
extension ContainerValues {
    /// A checkout row that draws its own surface (activity card, inline participant fields): no grouped card around it.
    fileprivate var registrationBareRow: Bool {
        get { self[RegistrationBareRowKey.self] }
        set { self[RegistrationBareRowKey.self] = newValue }
    }
}

@available(iOS 18.0, *)
private struct RegistrationKitRowKey: ContainerValueKey {
    static let defaultValue = false
}

@available(iOS 18.0, *)
extension ContainerValues {
    /// A row of the L11 live kit inside a group card: it brings its own 12 / 16 padding, the card draws the hairline.
    fileprivate var registrationKitRow: Bool {
        get { self[RegistrationKitRowKey.self] }
        set { self[RegistrationKitRowKey.self] = newValue }
    }
}

private extension View {
    @ViewBuilder func registrationBareRow() -> some View {
        if #available(iOS 18.0, *) {
            containerValue(\.registrationBareRow, true)
        } else {
            // iOS 17 Form: the row brings its own surface and margin, so no Form inset, fill or separator (ui-3).
            listRowInsets(EdgeInsets())
                .listRowBackground(Color.clear)
                .listRowSeparator(.hidden)
        }
    }

    @ViewBuilder func registrationKitRow() -> some View {
        if #available(iOS 18.0, *) {
            containerValue(\.registrationKitRow, true)
        } else {
            // iOS 17 Form: the kit row pads itself, so the Form row adds no inset of its own (ui-3).
            listRowInsets(EdgeInsets())
        }
    }
}

/// The approved `checkout` groups (proto ticketing-a/zzz-r2-1219f.js `checkout`, native `CheckoutView.swift`): each
/// section is an `.r2-sec` title (22 pt bold) above one `.r2-list` card (22 pt corner, rows 12 / 16 with a hairline
/// between them), its footer under the card, on the paper ground with the 16 pt page margin. Bare rows (the event
/// row, inline fields) draw their own surface. Every embedded section (pay, promotion, readiness, offline) takes the
/// same look. iOS 17 has no section resolution, so it keeps a grouped Form on the same ground.
private struct RegistrationLiquidSections<Content: View, Dock: View>: View {
    private let title: String
    private let showsDock: Bool
    private let dock: Dock
    private let content: Content

    init(title: String, showsDock: Bool, @ViewBuilder dock: () -> Dock, @ViewBuilder content: () -> Content) {
        self.title = title
        self.showsDock = showsDock
        self.dock = dock()
        self.content = content()
    }

    var body: some View {
        if #available(iOS 18.0, *) {
            // ui-3: the same public page and group views CheinHost's `checkout@live` pictures use (LiveCheckoutKit).
            L11LiveCheckoutPage(title: title, showsDock: showsDock) {
                ForEach(sections: content) { section in
                    RegistrationPaperGroup(section: section)
                }
            } dock: {
                dock
            }
        } else {
            Form { content }
                .scrollContentBackground(.hidden)
                .background(CheinPaper.ground.ignoresSafeArea())
                .safeAreaInset(edge: .bottom, spacing: 0) {
                    if showsDock { L11LiveDock { dock } }
                }
        }
    }
}

@available(iOS 18.0, *)
private struct RegistrationPaperGroup: View {
    let section: SectionConfiguration

    private var bareOnly: Bool {
        !section.content.isEmpty && section.content.allSatisfy { $0.containerValues.registrationBareRow }
    }

    var body: some View {
        L11LiveGroup(hasHeader: !section.header.isEmpty, bare: bareOnly) {
            section.header
        } rows: {
            if bareOnly {
                // Bare rows bring their own card and page margin (`CheinPaperList`, page states, notes).
                ForEach(section.content) { row in row }
            } else {
                ForEach(Array(section.content.enumerated()), id: \.element.id) { index, row in
                    let own = row.containerValues.registrationBareRow || row.containerValues.registrationKitRow
                    L11LiveCardRow(first: index == 0, padded: !own) { row }
                }
            }
        } footer: {
            section.footer
        }
    }
}

/// A whole-width action of a group in the approved look (`waitAction` of CheckoutView): 17 pt semibold ink, 52 pt,
/// 38 % when it cannot act. Replaces the retired CY pill inside the sheet's groups.
private struct RegistrationPaperAction: View {
    @Environment(\.isEnabled) private var isEnabled
    let title: LocalizedStringKey
    let action: () -> Void
    init(_ title: LocalizedStringKey, action: @escaping () -> Void) {
        self.title = title
        self.action = action
    }
    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.chein(.body, weight: .semibold))
                .foregroundStyle(CheinPaper.ink)
                .frame(maxWidth: .infinity, minHeight: CheinHit.minimum, alignment: .leading)
                .contentShape(Rectangle())
        }
        .buttonStyle(CheinPaperRowPress())
        .opacity(isEnabled ? 1 : 0.38)
    }
}

/// One busy line of a group: the small spinner and a short label (reading, sending).
private struct RegistrationPaperBusy: View {
    let label: LocalizedStringKey
    init(_ label: LocalizedStringKey) { self.label = label }
    var body: some View {
        HStack(spacing: 10) {
            ProgressView()
                .controlSize(.small)
                .tint(CheinPaper.ink2)
            Text(label)
                .font(.chein(.subhead))
                .foregroundStyle(CheinPaper.ink2)
        }
        .frame(maxWidth: .infinity, minHeight: CheinHit.minimum, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}
