import SwiftUI

/// Design fixtures (`t5-baoming`) render as a screenshot of the real page: the 离线演示 note is hidden there while
/// the offline-fixture creation policy still keeps every write offline. UI-test fixtures keep the note.
private struct RegistrationHidesFixtureNoticeKey: EnvironmentKey { static let defaultValue = false }
extension EnvironmentValues {
    var registrationHidesFixtureNotice: Bool {
        get { self[RegistrationHidesFixtureNoticeKey.self] }
        set { self[RegistrationHidesFixtureNoticeKey.self] = newValue }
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
    /// R11-PC-C-3: marketing-consent opt-in after a successful create (MP baoming.wxml:345-351).
    @Environment(\.marketingConsentService) private var marketingConsentService
    /// fix-1128-alipay (P0-4 / P32): Alipay app pay; offered only when the quote lists `APP_ALIPAY`.
    @Environment(\.registrationAlipayPay) private var alipayPay
    @StateObject private var model: RegistrationSheetModel
    @FocusState private var focusedField: Field?
    @State private var showingConfirmation = false
    @State private var showingNonRefundable = false
    @State private var nonRefundableConfirmed = false
    @State private var showingWaitlistCancellation = false
    @State private var showingAddParticipant = false
    @State private var showingTicketSheet = false
    @State private var showingParticipantSheet = false
    /// MP cy-empty 新增参与人信息 in the participant sheet: the add form opens once the sheet has closed.
    @State private var addAfterParticipantSheet = false
    @State private var showingPaymentPending = false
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
    /// pq-social: the 优惠码 input (MP `promoCodeDraft`), upper-cased by the flow when it is used.
    @State private var promoDraft = ""
    var body: some View {
        // Observe the controller notification even though its fields live in a reference type.
        let _ = model.revision
        // pq-social: no default iOS Form (std-refs). Every section — this sheet's and the ones embedded from the
        // pay / promotion / readiness / offline-write views — draws as a Liquid Dark grouped card on the canvas.
        RegistrationLiquidSections {
            if flow.creationPolicy.isOfflineFixture && !hidesFixtureNotice {
                Section { Label("registration.form.fixtureNotice", systemImage: "testtube.2").cyText(.body) }
            }
            if !flow.hasCurrentSession {
                Section { Label("registration.form.sessionChanged", systemImage: "person.crop.circle.badge.exclamationmark") }
            } else {
                // Source checkout banner: shown, never blocking (the viewer may register someone else).
                CYScreenOfflineWriteSection(
                    routes: ["/api/registration/create", "/api/compliance/consents"],
                    session: offlineWriteSession.session
                )
                alreadyRegisteredSection
                if flow.hasRetainedIntent {
                    activitySection
                    RegistrationOperationSections(flow: flow,revision:model.revision,orderReader:orderReader,payMethod:chosenPayMethod)
                    resultOrderSection
                } else if case .pending(let registrationID) = flow.durableCreation {
                    activitySection
                    Section("registration.form.outcomeUnknown") {
                        Text("registration.waitlist.retainedOrder")
                        if registrationID != nil {
                            CYPillButton("registration.waitlist.readRetainedOrder", style: .secondary) { Task { await flow.readDurableStatus() } }
                                .disabled(flow.isReadingStatus)
                        }
                        if flow.isReadingStatus { CYLoadingStateView(rows: 1, label: "registration.form.readingStatus") }
                        if flow.durableStatusFailed {
                            Text("registration.form.statusUnavailable")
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
                    // pp1 (MP baoming.wxml order): 参与人信息 → 活动信息 → 报名已截止 → 优惠 → 费用明细 (票种 row opens 选择票种)
                    // → 包含内容 → 退款规则 → 主持预约 → 候补状态; 商家暂停营业 + consent + 合计/付款 live in the bottom bar.
                    if flow.activity.tickets.isEmpty {
                        noTicketsBlock
                    } else {
                        participantSection
                        activitySection
                        signupClosedBlock
                        if flow.selectedTicket != nil {
                            G6PromotionCatalogSection(activityID: flow.activity.summary.id,
                                                      rewardCouponName: flow.quoteState.quoteValue?.completeRewardCouponName)
                        }
                        quoteSection
                        deliverySection
                        refundTiersSection
                        hostReservationSection
                        waitlistSection
                        // MP baoming.wxml:287-323: 优惠码 is the last block of the list (paid tickets only).
                        promoCodeSection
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
        .safeAreaInset(edge: .bottom, spacing: 0) {
            if showsCheckoutBar {
                // vf 12-11 (MP `.bmbottom`): the bar is the flat page black with no top rule; 20 rpx above the first
                // line, `--cy-space-3` above the home indicator.
                VStack(spacing: 0) {
                    checkoutBar
                        .padding(.horizontal, CYDS.Space.pageX)
                        .padding(.top, registrationRpx(20))
                        .padding(.bottom, CYDS.Space.x3)
                }
                .background(CYDS.Tone.bg.ignoresSafeArea(edges: .bottom))
            }
        }
        .listStyle(.insetGrouped)
        .contentMargins(.bottom, CYDS.Space.x4, for: .scrollContent)
        .scrollContentBackground(.hidden)
        .background(CYDS.Tone.bg)
        .themeDomain(.player)
        .cyDomainPageBackground()
        .appNavigationTitle("registration.form.title")
        .navigationBarTitleDisplayMode(.inline)
        .cyHideTabBar()
        .cyToast(verbatimMessage: $toastMessage)
        .environment(\.registrationPayMethodChoice, effectivePayMethod)
        .modifier(RegistrationSelectionHaptics(ticket: flow.selectedTicketID, participant: flow.selectedParticipantID,
                                               consented: flow.consented))
        // v3 §7 tier 2: layered native sheets (grabber + detents, no close button) for 选择票种 / 选择参与人信息.
        .cyLayeredSheet(isPresented: $showingTicketSheet) { ticketSheetContent }
        .cyLayeredSheet(isPresented: $showingParticipantSheet, onDismiss: {
            if addAfterParticipantSheet { addAfterParticipantSheet = false; showingAddParticipant = true }
        }) { participantSheetContent }
        .overlay { systemDialogs }
        .background {
            // Design fixtures have no session. Production inherits AppSession from SessionRegistrationSheet.
            if fixtureCover == nil, !flow.creationPolicy.isOfflineFixture {
                RegistrationActivityInfoRefresh(activityID: flow.activity.summary.id, attempt: activityInfoAttempt) { subtitle in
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
            nonRefundableConfirmed: $nonRefundableConfirmed
        ))
        .accessibilityIdentifier("registration.form.sheet")
        .cyDomainScreen(.player)
    }
    /// R10-PC-C-N8: 选择票种 in an OLED Dark sheet (MP `cy-session-picker` + `baoming.wxml` `openTicketSheet`); commits on tap.
    private var ticketSheetContent: some View {
        NavigationStack {
            ScrollView {
                // vf 12-11 (MP cy-option-sheet `.os__row`): flat 112 rpx rows with a hairline between, radio dot right.
                LazyVStack(spacing: 0) {
                    ForEach(ReleaseCommerce.selectableTickets(flow.activity.tickets, paymentOpen: paymentsOpen)) { ticket in
                        let selected = ticket.id == flow.selectedTicketID
                        Button {
                            showingTicketSheet = false
                            if flow.selectTicket(id: ticket.id) { Task { await flow.requestQuote() } }
                        } label: {
                            RegistrationTicketCard(
                                title: ticket.name,
                                sessionMeta: ticketSessionMeta(ticket),
                                remainingSpots: ticket.remainingInventory,
                                isSoldOut: ticket.isSoldOut,
                                formattedAmount: ticketPriceText(ticket.price),
                                selected: selected,
                                isLocked: false,
                                locale: locale
                            )
                        }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("registration.ticketSheet.row.\(ticket.id)")
                    }
                }
                .padding(.horizontal, CYDS.Space.pageX)
                .padding(.vertical, CYDS.Space.x4)
            }
            .background(CYDS.Tone.bg.ignoresSafeArea())
            // MP cy-option-sheet title 选择票种; tier 2 sheet: the grabber / swipe closes it (MP bind:cancel).
            .navigationTitle(Text("pp1.baoming.ticketSheetTitle"))
            .navigationBarTitleDisplayMode(.inline)
        }
        .themeDomain(.player)
    }
    /// R10-PC-C-N8: 选择参与人信息 as a Liquid Dark layered sheet (rows in one grouped card, no dividers).
    /// MP baoming.wxml:326-352 order: loading / 加载失败 + 重试 → rows → 还没有参与人信息 (新增参与人信息) → footer 管理参与人信息.
    private var participantSheetContent: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: CYDS.Space.x4) {
                    if flow.participantsState == .loading && flow.participants.isEmpty {
                        CYSkeleton(variant: .row, label: "registration.form.loadingParticipants")
                    } else if flow.participantsState == .unavailable {
                        // MP baoming.wxml:329 cy-inline-error 参与人信息加载失败 + 重试: one state, retry inside.
                        CYEmptyState(systemImage: "exclamationmark.triangle", "profile.participants.loadFailed",
                                     actionTitle: "action.retry", actionIdentifier: "registration.participantSheet.retry",
                                     kind: .failure) { Task { await flow.loadParticipants() } }
                    }
                    if flow.participantsStale {
                        // MP baoming.wxml:332-334 cy-inline-error 参与人信息暂未更新 + 重试 above the kept rows.
                        CYInlineError("mpr3.baoming.participants.stale", retryTitle: "action.retry") { Task { await flow.loadParticipants() } }
                    }
                    if !flow.participants.isEmpty {
                        // vf 12-11 (MP `.address-item`): flat rows on the sheet, 112 rpx min, 1 rpx border-strong under each.
                        VStack(spacing: 0) {
                            ForEach(flow.participants, id: \.id) { row in
                                Button {
                                    showingParticipantSheet = false
                                    // MP baoming.js selectAddress closes the popup silently (no toast); the row shows the pick.
                                    flow.selectParticipant(id: row.id)
                                } label: {
                                    RegistrationPickerRow(title: row.fullName, subtitle: row.mobilePhone,
                                                          selected: row.id == flow.selectedParticipantID)
                                        .padding(.vertical, CYDS.Space.x2)
                                        .frame(minHeight: registrationRpx(112))
                                        .overlay(alignment: .bottom) {
                                            Rectangle().fill(Color.white.opacity(0.16)).frame(height: CYDS.Size.hairline)
                                        }
                                }
                                .buttonStyle(.plain)
                                .accessibilityIdentifier("registration.participantSheet.row.\(row.id)")
                            }
                        }
                    }
                    if flow.participantsState == .received && flow.participants.isEmpty {
                        // MP cy-empty 还没有参与人信息 + cta 新增参与人信息 (the add form opens after this sheet closes).
                        if canAddParticipant {
                            CYEmptyState(systemImage: "person.crop.circle.badge.plus", "profile.participants.empty",
                                         actionTitle: "mpr3.baoming.addParticipant",
                                         actionIdentifier: "registration.participantSheet.add") {
                                addAfterParticipantSheet = true
                                showingParticipantSheet = false
                            }
                        } else {
                            CYEmptyState(systemImage: "person.crop.circle.badge.plus", "profile.participants.empty")
                        }
                    }
                }
                .padding(.horizontal, CYDS.Space.pageX)
                .padding(.vertical, CYDS.Space.x4)
            }
            .background(CYDS.Tone.bg.ignoresSafeArea())
            .safeAreaInset(edge: .bottom, spacing: 0) { participantSheetFooter }
            .navigationTitle(Text("pp1.baoming.participantSheetTitle"))
            .navigationBarTitleDisplayMode(.inline)
        }
        .themeDomain(.player)
    }
    private var canAddParticipant: Bool {
        guard let participantReader, let participantCoordinator, participantReader.isConfigured,
              participantReader.identity != nil, participantReader.identity == participantCoordinator.identity else { return false }
        return participantCoordinator.canPrepare && flow.canEdit
    }
    /// MP `cy-sheet` footer 管理参与人信息 → pages/address?mode=participant; the list re-reads on the way back.
    @ViewBuilder private var participantSheetFooter: some View {
        if let participantReader {
            NavigationLink {
                ProfileParticipantsView(reader: participantReader, coordinator: participantCoordinator)
                    .onDisappear { Task { await flow.loadParticipants() } }
            } label: {
                Text("mpr3.baoming.manageParticipants").frame(maxWidth: .infinity)
            }
            .buttonStyle(.cy(.primary))
            .accessibilityIdentifier("registration.participantSheet.manage")
            .padding(.horizontal, CYDS.Space.pageX)
            .padding(.vertical, CYDS.Space.x2)
        }
    }
    @ViewBuilder private var recoveredOrderSection: some View {
        if let destination = flow.recoveredOrderDestination, let orderReader {
            let readIdentity = orderReader.identity
            Section {
                CYPillButton("profile.orders.detail", style: .secondary) {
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
                CYPillButton("profile.orders.detail", style: .secondary) {
                    guard resultOrderDestination == nil, orderDestination == nil,
                          scenePhase == .active, flow.resultOrderDestination == destination,
                          orderReader.identity == readIdentity, orderReader.isConfigured else { return }
                    resultOrderDestination = .init(destination: destination, readIdentity: readIdentity)
                }
                .disabled(scenePhase != .active || !orderReader.isConfigured ||
                    orderReader.identity?.accountID != destination.identity.accountID ||
                    orderReader.identity?.epoch != destination.identity.epoch)
                .accessibilityIdentifier("registration.result.openOrder")
                // R11-PC-C-3: MP baoming.js:1300-1368 loads the offer whose owner is the activity host, off by default.
                if let marketingConsentService {
                    MarketingConsentOfferRow(ownerMemberID: flow.activity.hostMemberID, makeService: marketingConsentService)
                }
                if paymentsOpen {
                    Button {
                        showingPaymentPending = true
                    } label: {
                        Text(verbatim: PlayCloseCopy.text("支付结果待确认", "Payment status pending", locale))
                            .cyText(.caption, weight: .semibold)
                            .foregroundStyle(CYColor.brandStrong)
                    }
                    .accessibilityIdentifier("registration.result.paymentPendingModal")
                }
            }
        }
    }
    @ViewBuilder private var alreadyRegisteredSection: some View {
        if RegistrationCheckoutFacts(activity: flow.activity, ticket: flow.selectedTicket).viewerAlreadyRegistered {
            Section {
                // vf 12-11 (MP baoming.wxss `.bm-signed`): one success-soft strip, radius-md, 24/32 rpx padding —
                // 28 rpx / 600 success text left, the 22 rpx blue 查看我的报名 link right.
                HStack(alignment: .center, spacing: CYDS.Space.x3) {
                    Label("registrationParity.alreadyRegistered", systemImage: "checkmark.seal")
                        .labelStyle(.titleOnly)
                        .cyText(.bodyCompact, weight: .semibold)
                        .foregroundStyle(CYDS.Tone.success)
                        .accessibilityIdentifier("registration.alreadyRegistered")
                    Spacer(minLength: CYDS.Space.x2)
                    // Source goMySignups: an entry only, never an automatic redirect.
                    if let mySignupsDestination {
                        NavigationLink { mySignupsDestination() } label: {
                            Text("registration.w206.viewMySignups")
                                .cyText(.caption)
                                .foregroundStyle(CYDS.Tone.link)
                                .multilineTextAlignment(.trailing)
                                .frame(minHeight: CYDS.Size.touch)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.cyPressable)
                        .accessibilityIdentifier("registration.viewMySignups")
                    }
                }
                .frame(minHeight: CYDS.Size.touch)
                .padding(.horizontal, CYDS.Space.x4)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(CYDS.Tone.success.opacity(0.14),
                            in: RoundedRectangle(cornerRadius: CYDS.Radius.inner, style: .continuous))
                .registrationBareRow()
            }
        }
    }
    /// 活动信息 title + OLED Dark activity summary card (cover, title, date/time, meeting point, venue).
    private var activitySection: some View {
        let checkout = RegistrationCheckoutFacts(activity: flow.activity, ticket: flow.selectedTicket)
        let summary = flow.activity.summary
        let name = summary.name.trimmingCharacters(in: .whitespacesAndNewlines)
        let start = summary.startDate.flatMap { $0.isEmpty ? nil : $0 }
        let dateText = QuestifyCardText.date(start, locale: locale, displayTimeZone: .current) ?? start
        return Section {
            VStack(alignment: .leading, spacing: CYDS.Space.x4) {
                // MP `.setbox_tit` 活动信息: 36 rpx / 700 primary, 16 pt above the row (vf 12-11: no card under it).
                Text("registration.sheet.activityHeader")
                    .cyText(.sectionTitle, weight: .bold)
                    .foregroundStyle(CYDS.Tone.text)
                    .accessibilityAddTraits(.isHeader)
                    .accessibilityIdentifier("registration.sheet.headerTitle")

                // MP `.setbox_lb_li_top`: 160×120 rpx poster (radius-sm), text column 32 rpx to its right.
                HStack(alignment: .top, spacing: CYDS.Space.x4) {
                    Color.clear.frame(width: registrationRpx(160), height: registrationRpx(120))
                        .overlay {
                            if QuestifyCardArtwork.safeURL(summary.imageURL) == nil, let fixtureCover {
                                fixtureCover.resizable().scaledToFill().accessibilityHidden(true)
                            } else {
                                E1CoverArt(seed: name, symbol: "ticket", imageURL: summary.imageURL, debugLabel: false,
                                           fallbackImage: MPAsset.BannerCover.coverRoute, fallbackFills: false) // MP baoming.wxml:85
                            }
                        }
                        .clipShape(RoundedRectangle(cornerRadius: registrationRpx(16), style: .continuous))
                    // MP order 标题 → 时间 → 集合点 → 地点; the meta lines are 22 rpx secondary with a tertiary poi icon.
                    VStack(alignment: .leading, spacing: registrationRpx(6)) {
                        if name.isEmpty {
                            Text("registrationParity.activityNamePending")
                                .cyText(.cardTitle, weight: .bold)
                                .foregroundStyle(CYDS.Tone.text)
                                .padding(.bottom, registrationRpx(6))
                        } else {
                            Text(verbatim: name)
                                .cyText(.cardTitle, weight: .bold)
                                .foregroundStyle(CYDS.Tone.text)
                                .lineLimit(dynamicTypeSize.isAccessibilitySize ? nil : 2)
                                .padding(.bottom, registrationRpx(6))
                        }
                        if let dateText {
                            Text(verbatim: dateText)
                                .cyText(.caption)
                                .foregroundStyle(CYDS.Tone.text2)
                        }
                        // Source: the session's 集合点 row appears only when the selected ticket supplies it.
                        if let meetingPoint = checkout.meetingPoint {
                            Label { Text("registrationParity.meetingPointValue \(meetingPoint)") } icon: { registrationPoiIcon }
                                .cyText(.caption)
                                .foregroundStyle(CYDS.Tone.text2)
                                .accessibilityIdentifier("registration.activity.meetingPoint")
                        }
                        // MP baoming.wxml:100 `onAddressTap`: the venue line opens the map when the activity has a place.
                        if let venue = checkout.venue, let mapURL = venueMapURL(venue) {
                            Link(destination: mapURL) {
                                Label { Text(verbatim: venue) } icon: { registrationPoiIcon }
                                    .cyText(.caption)
                                    .foregroundStyle(CYDS.Tone.text2)
                                    .frame(minHeight: CYDS.Size.touch, alignment: .leading)
                                    .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .accessibilityHint(Text(verbatim: appLocalized("registration.sheet.opensInMaps", locale: locale)))
                            .accessibilityIdentifier("registration.activity.venue")
                        } else {
                            Label {
                                if let venue = checkout.venue { Text(verbatim: venue) } else { Text("activityParity.header.meetingPointUnconfirmed") }
                            } icon: { registrationPoiIcon }
                                .cyText(.caption)
                                .foregroundStyle(CYDS.Tone.text2)
                                .accessibilityIdentifier("registration.activity.venue")
                        }
                    }
                    Spacer(minLength: 0)
                }
            }
            .listRowInsets(EdgeInsets(top: CYDS.Space.x2, leading: 0, bottom: CYDS.Space.x1, trailing: 0))
            .listRowBackground(Color.clear)
            .listRowSeparator(.hidden)
            .registrationBareRow()
        }
    }

    /// MP `cy-icon poi-landmark` 24 rpx in `--cy-color-text-tertiary`, 6 rpx before the text.
    private var registrationPoiIcon: some View {
        Image(systemName: "mappin.and.ellipse")
            .cyText(.caption)
            .foregroundStyle(CYDS.Tone.text3)
            .accessibilityHidden(true)
    }
    /// Formats time / session meta for a ticket card from its session timestamps, meeting point, or description.
    private func ticketSessionMeta(_ ticket: ActivityTicket) -> String? {
        var parts: [String] = []
        if let start = ticket.startTime?.trimmingCharacters(in: .whitespacesAndNewlines), !start.isEmpty {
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
    /// Apple Maps link for the venue: the activity's coordinate when valid, else an address search (MP `openAddress`).
    private func venueMapURL(_ venue: String) -> URL? {
        let summary = flow.activity.summary
        var parts = URLComponents(string: "https://maps.apple.com/")
        if summary.hasValidCoordinates, let lat = summary.latitude, let lng = summary.longitude {
            parts?.queryItems = [URLQueryItem(name: "ll", value: "\(lat),\(lng)"), URLQueryItem(name: "q", value: venue)]
        } else {
            parts?.queryItems = [URLQueryItem(name: "q", value: venue)]
        }
        return parts?.url
    }
    private func ticketPriceText(_ price: Decimal?) -> String {
        guard let price, !price.isNaN, price >= .zero else { return appLocalized("registration.sheet.priceTBC", locale: locale) }
        if price == .zero { return appLocalized("registration.sheet.free", locale: locale) }
        return RegistrationUIMoney.display(price, locale: locale, currencyCode: RegistrationUIMoney.yuanCurrencyCode)
            ?? appLocalized("registration.sheet.priceTBC", locale: locale)
    }
    /// Confirm-dialog amount. The quoted amount is shown even while online payment is closed (the block reason says
    /// so); an unknown amount reads 价格待定, never a bare dash (coordinator 01:50, OWNER GOAL 03:45 P0).
    private func gatedPayAmount(_ amount: Decimal?) -> String {
        guard let amount else { return appLocalized("registration.sheet.priceTBC", locale: locale) }
        if amount == .zero { return appLocalized("registration.sheet.free", locale: locale) }
        return RegistrationUIMoney.display(amount, locale: locale) ?? appLocalized("registration.sheet.priceTBC", locale: locale)
    }
    /// Confirm, 本单不可退 and 退出候补 use the Revolut confirm modal system.
    private var systemDialogs: some View {
        let copy = CoreLoopCopy(locale: locale)
        return Color.clear
            .allowsHitTesting(false)
            .cyRevolutConfirmModal(
                isPresented: Binding(get: { showingNonRefundable && paymentsOpen },
                                     set: { if !$0 { showingNonRefundable = false } }),
                title: copy.tr(NonRefundable24hNotice.modalTitle),
                message: copy.tr(NonRefundable24hNotice.modalContent),
                primaryTitle: copy.tr(NonRefundable24hNotice.confirmButtonTitle),
                secondaryTitle: copy.tr(NonRefundable24hNotice.cancelButtonTitle),
                onPrimary: {
                    nonRefundableConfirmed = true
                    showingNonRefundable = false
                    showingConfirmation = true
                },
                onSecondary: {
                    showingNonRefundable = false
                    flow.cancelConfirmation()
                }
            )
            .cyRevolutConfirmModal(
                isPresented: Binding(get: { showingConfirmation && !(showingNonRefundable && paymentsOpen) && flow.confirmation != nil },
                                     set: { if !$0 { showingConfirmation = false } }),
                title: confirmationTitle,
                message: confirmationMessage,
                primaryTitle: appLocalized(String.LocalizationValue(stringLiteral: "registration.waitlist.confirmCreate"), locale: locale),
                secondaryTitle: appLocalized("action.cancel", locale: locale),
                onPrimary: { confirmRegistration() },
                onSecondary: {
                    showingConfirmation = false
                    flow.cancelConfirmation()
                }
            )
            .cyRevolutConfirmModal(
                isPresented: Binding(get: { showingWaitlistCancellation },
                                     set: { if !$0 && showingWaitlistCancellation { showingWaitlistCancellation = false; flow.dismissWaitlistCancellation() } }),
                title: PlayAreaPopupCopy.text("退出候补队列?", "Leave the waitlist?", locale: locale),
                message: PlayAreaPopupCopy.text(
                    "已保留的名额会立即让给下一位。之后还想来,可以重新排队,顺位从头算。",
                    "The place you were holding goes to the next person. You can join again later, and your place starts over.",
                    locale: locale),
                primaryTitle: PlayAreaPopupCopy.text("退出候补", "Leave waitlist", locale: locale),
                secondaryTitle: PlayAreaPopupCopy.text("取消", "Cancel", locale: locale),
                onPrimary: {
                    showingWaitlistCancellation = false
                    Task { await flow.cancelWaitlist() }
                },
                onSecondary: {
                    showingWaitlistCancellation = false
                    flow.dismissWaitlistCancellation()
                }
            )
            // MP `_paymentUnknownDialog` 支付结果待确认: tier-1 floating dialog (was a custom dimmed CYModal overlay).
            .cyRevolutConfirmModal(
                isPresented: Binding(get: { showingPaymentPending && paymentsOpen },
                                     set: { if !$0 { showingPaymentPending = false } }),
                title: appLocalized("pp1.baoming.payPending.title", locale: locale),
                message: paymentPendingMessage,
                primaryTitle: appLocalized("pp1.baoming.payPending.viewOrders", locale: locale),
                secondaryTitle: appLocalized("pp1.baoming.payPending.later", locale: locale),
                onPrimary: {
                    showingPaymentPending = false
                    toastMessage = appLocalized("pp1.baoming.payPending.checkOrders", locale: locale)
                },
                onSecondary: { showingPaymentPending = false }
            )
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
        let base = "\(flow.activity.summary.name)\n\(flow.selectedTicket?.name ?? "")\n\(review.draft.trimmedName)\n\(review.draft.trimmedPhone)\n"
        let nonRefundableSuffix = (!paymentsOpen && review.quote.requiresNonRefundableConfirmation)
            ? "\n\(CoreLoopCopy(locale: locale).tr(NonRefundable24hNotice.modalTitle)): \(CoreLoopCopy(locale: locale).tr(NonRefundable24hNotice.modalContent))"
            : ""
        return base + gatedPayAmount(review.quote.payAmount) + nonRefundableSuffix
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
            ContentUnavailableView("registration.form.noTicketsAvailable", systemImage: "ticket")
                .accessibilityIdentifier("registration.form.noTicketsAvailable")
        }
    }
    /// Fix 11-28 P1-3: the "Pay with" options follow the quote's `currency` / `paymentChannels` (USD → Apple Pay / Card,
    /// otherwise WeChat Pay / Alipay). Before the first quote the storefront market only previews the row.
    private var readinessProbePrice: Decimal? {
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
        if let payMethod, options.contains(payMethod) { return payMethod }
        return options.first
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
        case .confirmSignup: return appLocalized("registration.sheet.submit.confirmSignup", locale: locale)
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
        RegistrationPayMethod.effective(selection: payMethod, market: payMethodMarket,
                                        applePayAvailable: ApplePayStripeAuthorizer.canMakePayments,
                                        alipayOffered: alipayOffered,
                                        paymentChannels: flow.quoteState.quoteValue?.paymentChannels)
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
        case .priceRefused(let message?): return copy.tr(message)
        case .priceRefused(.none): return appLocalized("registration.sheet.notice.priceRefused", locale: locale)
        case .priceNeeded: return appLocalized("registration.sheet.notice.priceNeeded", locale: locale)
        case .consentBeforePrice: return appLocalized("registration.sheet.notice.consentBeforePrice", locale: locale)
        case .paymentUnavailable(let message): return message.map { copy.tr($0) } ?? appLocalized("registration.sheet.notice.paymentUnavailable", locale: locale)
        }
    }
    @State private var blockedTaps = 0
    private var submitPhase: CYSubmitPhase {
        if flow.isSubmitting || flow.isRecordingConsent { return .working }
        switch flow.creationState {
        case .submitting: return .working
        case .responseReceived: return .done
        case .outcomeUnknown: return .failed
        case .idle: return flow.createConflictMessage != nil ? .failed : .idle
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
                                     alipayOffered: alipayOffered)
    }
    /// Owner 2026-12-01 (v1 without IAP): a priced or unknown-price ticket while payment is closed builds no pay row, consent or submit.
    private var paidTicketLocked: Bool {
        guard !paymentsOpen else { return false }
        guard let price = flow.selectedTicket?.price else { return true }
        return price > 0
    }
    private var checkoutBar: some View {
        VStack(alignment: .leading, spacing: CYDS.Space.x3) {
            // MP baoming.wxml submit cy-inline-error sits above the merchant-closed alert. Those stay two lines.
            submitFailureBanner
            merchantClosedLine
            Group {
                if paidTicketLocked {
                    Label { Text("registration.noiap.chooseAvailableTicket") } icon: { Image(systemName: "ticket") }
                        .cyText(.meta).foregroundStyle(CYDS.Tone.text2)
                        .padding(.horizontal, CYDS.Space.x4)
                        .padding(.vertical, CYDS.Space.x3)
                        .frame(maxWidth: .infinity, minHeight: CYSpacing.minTouchTarget, alignment: .leading)
                        .background(CYDS.Tone.card, in: Capsule())
                        .accessibilityIdentifier("registration.form.paidTicketLocked")
                } else {
                    checkoutBarControls
                }
            }
        }
    }
    /// Total price text shown on the left of the sticky checkout bar (`合计 ¥...` or `免费`).
    private var checkoutTotalDisplayText: String {
        if let quote = flow.quoteState.quoteValue, let pay = quote.payAmount {
            if pay == .zero { return appLocalized("registration.sheet.free", locale: locale) }
            return RegistrationUIMoney.display(
                pay,
                locale: locale,
                currencyCode: RegistrationUIMoney.quoteDisplayCode(quote.currency) ?? RegistrationUIMoney.yuanCurrencyCode
            ) ?? ticketPriceText(flow.selectedTicket?.price)
        }
        return ticketPriceText(flow.selectedTicket?.price)
    }

    private var checkoutBarControls: some View {
        let copy = CoreLoopCopy(locale: locale)
        return Group {
            VStack(spacing: CYDS.Space.x3) {
                payMethodBarRow
                // MP baoming.wxml:325-328 bmbottom_box / cy-consent-check: separate, never pre-checked sharing consent (PIPL Art. 23).
                if flow.creationPolicy.permitsCreation {
                    // v3 §4.1: the native green switch (never pre-checked); the label keeps the consent sentence.
                    Toggle(isOn: Binding(get: { flow.consented }, set: flow.setConsent)) {
                        // MP `.bmbottom_box_txt`: 22 rpx primary text, leading 1.6.
                        Text(LocalizedStringKey("registration.r3.hostShareConsent"))
                            .cyText(.caption)
                            .foregroundStyle(CYDS.Tone.text)
                            .multilineTextAlignment(.leading)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                        .frame(minHeight: CYDS.Size.touch)
                        .disabled(!flow.canEdit)
                        .accessibilityIdentifier("registration.form.consent")
                }
                TimelineView(.periodic(from: .now, by: 1)) { _ in
                    // Sweep 04:50: the reason sits above the disabled button (footnote), never as the button label.
                    // The submit-failure banner already shows this server sentence under its title.
                    if let reason = footnoteReason(copy), reason != submitFailure?.subtitle {
                        Label { Text(verbatim: reason) } icon: { Image(systemName: "info.circle") }
                            .cyText(.meta)
                            .foregroundStyle(CYDS.Tone.text2)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .accessibilityIdentifier("registration.form.blockReason")
                    }
                    if flow.checkoutFooterNotice(paymentReadiness: effectivePaymentReadiness)?.offersQuoteRetry == true {
                        CYPillButton(verbatim: appLocalized("registration.sheet.refetchPrice", locale: locale), style: .secondary, compact: true) {
                            Task { await flow.requestQuote() }
                        }
                        .disabled(!flow.canEdit || flow.isQuoting)
                        .accessibilityIdentifier("registration.form.retryQuote")
                    }
                }
                // MP `cy-session-picker` `.sp-foot` sticky bottom checkout bar: left total price, right full-pill primary CTA.
                HStack(alignment: .center, spacing: CYDS.Space.x4) {
                    // MP `.bmbottom-sum`: the 46 rpx / 800 amount on top, 合计 (22 rpx secondary) 4 rpx under it.
                    VStack(alignment: .leading, spacing: registrationRpx(4)) {
                        Text(verbatim: checkoutTotalDisplayText)
                            .cyText(.sheetTitle, weight: .heavy)
                            .monospacedDigit()
                            .foregroundStyle(CYDS.Tone.text)
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                        Text(verbatim: PlayCloseCopy.text("合计", "Total", locale))
                            .cyText(.caption)
                            .foregroundStyle(CYDS.Tone.text2)
                    }
                    .fixedSize(horizontal: true, vertical: false)
                    .accessibilityElement(children: .combine)
                    .accessibilityIdentifier("registration.form.checkoutBarTotal")

                    CurA11yActions {
                        TimelineView(.periodic(from: .now, by: 1)) { _ in
                            let blocked = flow.confirmationBlock != nil
                            let titleKey: LocalizedStringKey = submitLabelText(copy, blocked: blocked).map { LocalizedStringKey($0) } ?? "registration.form.review"
                            CYSubmitButton(titleKey, phase: submitPhase, kind: .primary, fullWidth: true) {
                                focusedField = nil
                                if blocked { blockedTaps += 1; return }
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
                            // MP baoming.wxml:329 `disabled="{{!canPay}}"`: blocked draws the system disabled state; the reason sits above.
                            .disabled(blocked)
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
            }
        }
    }
    private var participantSection: some View {
        Section {
            if participantReader?.isConfigured == false {
                Text("auth.notConfigured")
            } else if flow.participantsState == .loading {
                CYLoadingStateView(rows: 1, label: "registration.form.loadingParticipants")
            } else if flow.participantsState == .unavailable {
                // MP baoming.wxml:38-40 cy-inline-error 参与人信息加载失败 + 重试: one state, retry inside.
                CYEmptyState(systemImage: "exclamationmark.triangle", "profile.participants.loadFailed",
                             actionTitle: "action.retry", actionIdentifier: "registration.form.reloadParticipants",
                             kind: .failure) { Task { await flow.loadParticipants() } }
            } else if flow.participantProjectionIsCurrent, !flow.participants.isEmpty {
                // MP baoming.wxml:31-46: one 参与人信息 row opens the participant popup (native `.sheet`).
                Button {
                    focusedField = nil
                    showingParticipantSheet = true
                } label: {
                    RegistrationChoiceRow(title: "registration.form.savedParticipant", value: participantRowValue,
                                          detail: selectedParticipantRow.map { Self.maskedPhone($0.mobilePhone) })
                }
                .tint(.primary)
                .disabled(!flow.canEdit)
                .accessibilityIdentifier("registration.form.participantPicker")
                if flow.participantsStale {
                    // MP baoming.wxml:41-43 cy-inline-error 参与人信息暂未更新 + 重试: the shown rows stay usable.
                    CYInlineError("mpr3.baoming.participants.stale", retryTitle: "action.retry") { Task { await flow.loadParticipants() } }
                }
            }
            if let participantReader, let participantCoordinator,
               participantReader.identity != nil, participantReader.identity == participantCoordinator.identity {
                if case .outcomeUnknown = participantCoordinator.state {
                    Button { focusedField = nil; showingAddParticipant = true } label: {
                        Text("participant.recovery.inspect", tableName: "ProfileParticipantRecovery")
                    }.disabled(!flow.canEdit).accessibilityIdentifier("registration.form.inspectParticipant")
                } else if participantReader.isConfigured, participantCoordinator.canPrepare, flow.participants.isEmpty {
                    CYPillButton("participant.form.add", style: .secondary) { focusedField = nil; showingAddParticipant = true }
                        .disabled(!flow.canEdit).accessibilityIdentifier("registration.form.addParticipant")
                }
            }
            // MP baoming.wxml:48-56: a selected participant is shown as the row itself (name + phone), no inline fields.
            if selectedParticipantRow == nil {
                inlineParticipantFields
                    .listRowInsets(EdgeInsets(top: CYDS.Space.x2, leading: 0, bottom: CYDS.Space.x2, trailing: 0))
                    .listRowBackground(Color.clear)
                    .registrationBareRow()
            }
        } header: { participantHeader }
        .disabled(!flow.canEdit)
    }
    /// MP baoming.wxml:31-34 `.set`: 参与人信息 + red required star, arrow-right (tertiary) on the right; the line opens the popup.
    @ViewBuilder private var participantHeader: some View {
        let title = HStack(alignment: .center, spacing: CYDS.Space.x1) {
            Text(verbatim: appLocalized("registration.sheet.participantHeader", locale: locale))
            Text(verbatim: "*")
                .foregroundStyle(CYDS.Tone.danger)
                .accessibilityHidden(true)
            Spacer(minLength: CYDS.Space.x2)
            Image(systemName: "chevron.right")
                .cyText(.bodyCompact, weight: .semibold)
                .foregroundStyle(CYDS.Tone.text3)
                .accessibilityHidden(true)
        }
        if flow.participantProjectionIsCurrent, !flow.participants.isEmpty {
            Button {
                focusedField = nil
                showingParticipantSheet = true
            } label: {
                title.contentShape(Rectangle())
            }
            .buttonStyle(.cyPressable)
            .frame(minHeight: CYDS.Size.touch)
        } else {
            title
        }
    }
    private var inlineParticipantFields: some View {
        let phoneError = !flow.draft.phone.isEmpty && flow.draft.validation == .invalidPhone
        let phoneFocused = focusedField == .phone
        let phoneFill: Color = phoneError ? CYDS.Tone.danger.opacity(0.20) : (phoneFocused ? CYDS.Tone.raised : CYDS.Tone.card)
        return VStack(alignment: .leading, spacing: CYDS.Space.x3) {
            CYRevolutField(
                label: appLocalized("registration.form.name", locale: locale),
                text: Binding(get: { flow.draft.realName }, set: flow.setName),
                placeholder: appLocalized("registration.form.name", locale: locale)
            )
            .textContentType(.name)
            .textInputAutocapitalization(.words)
            .accessibilityIdentifier("registration.form.name")

            // US launch r1: +86 / +1 picker; the draft keeps the server value (China bare digits, US E.164).
            VStack(alignment: .leading, spacing: CYDS.Space.x1) {
                HStack(spacing: CYDS.Space.x2) {
                    VStack(alignment: .leading, spacing: 2) {
                        if phoneFocused || !flow.draft.phone.isEmpty {
                            Text("registration.form.phone")
                                .cyText(.caption)
                                .foregroundStyle(phoneError ? CYDS.Tone.danger : CYDS.Tone.text3)
                        }
                        PhoneCountryField("registration.form.phone", wire: Binding(get: { flow.draft.phone }, set: flow.setPhone),
                                          identifier: "registration.form.phone", focus: $focusedField, equals: .phone)
                            .cyText(.body)
                            .foregroundStyle(CYDS.Tone.text)
                    }
                    if phoneFocused && !flow.draft.phone.isEmpty {
                        Button {
                            flow.setPhone("")
                        } label: {
                            Image(systemName: "xmark.circle.fill")
                                .cyText(.body)
                                .foregroundStyle(CYDS.Tone.text3)
                                .frame(minWidth: CYDS.Size.touch, minHeight: CYDS.Size.touch)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(Text("action.close"))
                    }
                }
                .padding(.horizontal, CYDS.Space.x4)
                .padding(.vertical, CYDS.Space.x3)
                .frame(minHeight: 58)
                .background(phoneFill, in: RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous))

                if phoneError {
                    Label {
                        Text("registration.form.phoneHint")
                    } icon: {
                        Image(systemName: "exclamationmark.circle")
                            .accessibilityHidden(true)
                    }
                    .cyText(.caption)
                    .foregroundStyle(CYDS.Tone.danger)
                    .padding(.horizontal, CYDS.Space.x1)
                }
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
    /// Saved participant name while the draft still holds it; 手动填写 once the player typed their own.
    private var participantRowValue: String {
        if let row = selectedParticipantRow {
            return row.fullName
        }
        return appLocalized("registration.form.manualEntry", locale: locale)
    }
    /// R7-PC-C2-1: MP baoming.wxml:155-161 (儿童年龄, sent as `childAge` with quote/create, js:1876),
    /// 206-212 + js:760-764 (商家暂停营业) and js:1871-1876 (通行证 row).
    /// 包含内容 = quote `delivery` rows (MP baoming.wxml:205-212, pages/activity/utils/quote-view.js:20-71).
    /// Split by MP position: 儿童年龄 sits right under the ticket row, 包含内容 after 费用明细,
    /// 商家暂停营业 in the bottom bar above the consent; 通行证 is a row inside 费用明细 (quoteSection).
    private var deliverySection: some View {
        ActivityRegistrationGapSections(
            deliveryItems: flow.quoteState.quoteValue?.delivery?.rows(locale: locale) ?? []
        )
    }
    /// MP baoming.wxml bottom bar `bm-closed` (aria-role alert): 商家暂停营业，暂不可报名.
    /// This line stays its own alert. It is not the quote-refusal title 暂不可报名.
    /// pp1: drawn inside the bottom bar (MP `.bmbottom`), between the submit error and the consent row.
    @ViewBuilder private var merchantClosedLine: some View {
        if flow.activity.merchantClosed {
            // MP `.bm-closed`: warning-soft strip, radius-md, 16/24 rpx padding, 24 rpx warning text, centred.
            Text("topicXcx.merchantClosed")
                .cyText(.meta)
                .foregroundStyle(CYDS.Tone.warning)
                .multilineTextAlignment(.center)
                .padding(.horizontal, CYDS.Space.x3)
                .padding(.vertical, CYDS.Space.x2)
                .frame(maxWidth: .infinity)
                .background(CYDS.Tone.warning.opacity(0.18),
                            in: RoundedRectangle(cornerRadius: CYDS.Radius.inner, style: .continuous))
                .accessibilityAddTraits(.isStaticText)
                .accessibilityIdentifier("registration.merchantClosed")
        }
    }

    /// MP baoming.wxml cy-error: title 活动信息加载失败, sub `loadErrorMsg`, retry 重试.
    private func activityLoadFailure(_ subtitle: RegistrationActivityInfoSubtitle) -> some View {
        ContentUnavailableView {
            Label {
                Text("mpfresh.registration.activityInfoFailed", tableName: "MpFresh")
                    .accessibilityIdentifier("registration.activityInfo.error")
            } icon: {
                Image(systemName: "exclamationmark.triangle")
            }
        } description: {
            activityInfoSubtitle(subtitle)
                .accessibilityIdentifier("registration.activityInfo.subtitle")
        } actions: { CYStateActions {
            Button { activityInfoAttempt += 1 } label: { Text("action.retry") }
                .buttonStyle(.cy(.secondary, fullWidth: false))
                .accessibilityIdentifier("registration.activityInfo.retry")
        } }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(CYDS.Tone.bg)
    }

    /// `getActivityInfo`: server `msg`, or 请稍后重试 when the response refused without one, or 加载失败，请重试 when it never returned.
    @ViewBuilder private func activityInfoSubtitle(_ subtitle: RegistrationActivityInfoSubtitle) -> some View {
        switch subtitle {
        case .server(let message):
            Text(verbatim: message)
        case .retryLater:
            Text("mpfresh.registration.activityInfoRetryLater", tableName: "MpFresh")
        case .didNotReturn:
            Text("mpfresh.registration.activityInfoDidNotReturn", tableName: "MpFresh")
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
                return RegistrationSubmitFailure(quoteRefusal: true, subtitle: sentence)
            }
        }
        if let conflict = flow.createConflictMessage?.trimmingCharacters(in: .whitespacesAndNewlines), !conflict.isEmpty {
            return RegistrationSubmitFailure(quoteRefusal: false, subtitle: conflict)
        }
        if case .outcomeUnknown = flow.creationState {
            return RegistrationSubmitFailure(quoteRefusal: false, subtitle: nil)
        }
        if case .refused = flow.quotePhase {
            return RegistrationSubmitFailure(quoteRefusal: false, subtitle: nil)
        }
        return nil
    }

    private func submitFailureMessage(_ failure: RegistrationSubmitFailure) -> Text {
        let title = Text(failure.quoteRefusal
                         ? "mpfresh.registration.submitRefused"
                         : "mpfresh.registration.submitIncomplete",
                         tableName: "MpFresh")
        guard let subtitle = failure.subtitle, !subtitle.isEmpty else { return title }
        return title + Text(verbatim: "\n") + Text(verbatim: CoreLoopCopy(locale: locale).tr(subtitle))
    }

    /// MP baoming.wxml submit cy-inline-error. Title is 暂不可报名 only while `quoteRefusal` is set.
    @ViewBuilder private var submitFailureBanner: some View {
        if let failure = submitFailure {
            CYInlineError(
                text: submitFailureMessage(failure),
                retryTitle: nil,
                retryText: failure.quoteRefusal ? nil : Text("mpfresh.registration.resubmit", tableName: "MpFresh"),
                retryIdentifier: failure.quoteRefusal ? nil : "registrationForm.submitError.resubmit",
                onRetry: failure.quoteRefusal ? nil : { resubmitRegistration() }
            )
            .accessibilityIdentifier("registration.form.submitError")
        }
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
    @ViewBuilder private var signupClosedBlock: some View {
        if flow.signupClosed, flow.selectedTicket?.isSoldOut != true,
           !RegistrationCheckoutFacts(activity: flow.activity, ticket: flow.selectedTicket).viewerAlreadyRegistered {
            Section {
                ContentUnavailableView {
                    Label("registration.r3.signupClosedTitle", systemImage: "calendar.badge.exclamationmark")
                } description: {
                    Text("registration.form.signupClosed")
                        .accessibilityIdentifier("registration.form.signupClosed")
                }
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
                if canChooseTicket {
                    Button {
                        focusedField = nil
                        showingTicketSheet = true
                    } label: {
                        LabeledContent {
                            HStack(spacing: 6) {
                                ticketPriceLabel(ticket)
                                Image(systemName: "chevron.right")
                                    .cyText(.caption, weight: .semibold)
                                    .foregroundStyle(CYDS.Tone.text3)
                                    .accessibilityHidden(true)
                            }
                        } label: { Text(verbatim: ticket.name).foregroundStyle(.primary) }
                    }
                    .tint(.primary)
                    .disabled(!flow.canEdit)
                    .accessibilityHint(Text("registration.form.ticket"))
                    .accessibilityIdentifier("registration.form.ticketPicker")
                } else {
                    LabeledContent {
                        ticketPriceLabel(ticket)
                    } label: { Text(verbatim: ticket.name) }
                    .accessibilityIdentifier("registration.form.ticketPicker")
                }
                // MP baoming.wxml:156-159 截止日期: `selectedTicket.endTime || activityInfo.endDate`, only when one is set.
                if let deadline = signupDeadlineText(ticket) {
                    LabeledContent("pp1.baoming.deadline") {
                        Text(verbatim: deadline).monospacedDigit().foregroundStyle(CYColor.textPrimary)
                    }
                    .accessibilityIdentifier("registration.fees.deadline")
                }
                if let description = ticket.description, !description.isEmpty { Text(verbatim: description) }
                if ticket.isSoldOut {
                    TimelineView(.periodic(from: .now, by: 1)) { context in
                        Text(LocalizedStringKey(RegistrationUIWaitlistGuidance.soldOutKey(
                            available: flow.waitlistAvailable, status: flow.waitlistStatus,
                            outcomeUnknown: flow.waitlistOutcomeUnknown, now: context.date)))
                            .foregroundStyle(.secondary).accessibilityIdentifier("registration.form.soldOutGuidance")
                    }
                }
                // MP baoming.wxml:144-155: the 费用明细 ticket row has no inventory line, so an unknown count adds nothing.
            }
        }
    }
    /// 截止日期 value: the ticket's end time, else the activity's end date, in the app language's date format.
    private func signupDeadlineText(_ ticket: ActivityTicket) -> String? {
        let candidates: [String?] = [ticket.endTime, flow.activity.summary.endDate]
        guard let raw = candidates
            .compactMap({ $0?.trimmingCharacters(in: .whitespacesAndNewlines) })
            .first(where: { !$0.isEmpty }) else { return nil }
        return QuestifyCardText.date(raw, locale: locale, displayTimeZone: .current) ?? raw
    }
    private func ticketPriceLabel(_ ticket: ActivityTicket) -> some View {
        Text(verbatim: ticketPriceText(ticket.price))
            .monospacedDigit().foregroundStyle(CYColor.textPrimary)
            .accessibilityIdentifier("registration.form.ticketPrice.amount")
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
    @ViewBuilder private var waitlistSection: some View {
        // MP baoming.wxml:249 `!hostResv.show`: when 主持预约 is shown it takes over the 候补状态 card.
        if hostReservation == nil, flow.selectedTicket?.isSoldOut == true || flow.waitlistStatus != nil {
            Section {
                if !flow.waitlistAvailable {
                    Text("registration.waitlist.disabled").foregroundStyle(.secondary)
                } else {
                    if flow.isReadingWaitlist || flow.isMutatingWaitlist { CYLoadingStateView(rows: 1, label: "registration.waitlist.loading") }
                    if flow.waitlistOutcomeUnknown { Text("registration.waitlist.unknown").foregroundStyle(.secondary) }
                    if let status = flow.waitlistStatus {
                        // MP `.waitlist-card__status`: 28 rpx / 600 primary; a held place (`is-offered`) is success green.
                        Text(LocalizedStringKey("registration.waitlist.state." + status.state.rawValue))
                            .cyText(.bodyCompact, weight: .semibold)
                            .foregroundStyle(status.state == .offered ? CYDS.Tone.success : CYDS.Tone.text)
                        // MP baoming.wxml:247-268: each live state carries one explanatory line under its title.
                        if RegistrationWaitlistCardCopy.hasDetail(status.state) {
                            Text(LocalizedStringKey("registration.waitlist.detail." + status.state.rawValue))
                                .cyText(.caption).foregroundStyle(CYDS.Tone.text2)
                        }
                        if status.eligibility != .eligible {
                            Text(LocalizedStringKey("registration.waitlist.eligibility." + status.eligibility.rawValue))
                                .cyText(.caption).foregroundStyle(CYDS.Tone.text2)
                        }
                        if status.state == .offered, let deadline = status.expiresAt {
                            TimelineView(.periodic(from: .now, by: 1)) { context in
                                if deadline > context.date {
                                    LabeledContent("registration.waitlist.remaining") {
                                        Text(timerInterval: context.date...deadline, countsDown: true).monospacedDigit()
                                    }
                                } else { Text("registration.waitlist.state.EXPIRED") }
                            }
                            CYPillButton("registration.waitlist.reviewOffer", style: .secondary) { Task { await flow.reviewWaitlistOffer() } }
                                .disabled(!flow.canEdit || flow.isReadingWaitlist)
                                .accessibilityIdentifier("registration.waitlist.reviewOffer")
                        }
                        if status.registrationID != nil {
                            if let destination = flow.waitlistOrderDestination, let orderReader {
                                CYPillButton("profile.orders.detail", style: .secondary) {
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
                        CYEmptyState(systemImage: "exclamationmark.triangle", "registration.waitlist.loadFailed",
                                     actionTitle: "action.retry", actionIdentifier: "registration.waitlist.retry",
                                     kind: .failure) { Task { await flow.loadWaitlist() } }
                            .disabled(!flow.canEdit)
                    } else {
                        // MP `.waitlist-card__link` 刷新状态: 28 rpx status-info text link, 24 rpx above and below.
                        Button { Task { await flow.loadWaitlist() } } label: {
                            Text("registration.waitlist.refresh")
                                .cyText(.bodyCompact)
                                .foregroundStyle(CYDS.Tone.link)
                                .frame(minHeight: CYDS.Size.touch)
                                .contentShape(Rectangle())
                        }
                            .buttonStyle(.cyPressable)
                            .disabled(!flow.canEdit || flow.isReadingWaitlist)
                            .accessibilityIdentifier("registration.waitlist.refresh")
                    }
                    if flow.canJoinWaitlist {
                        // MP baoming.wxml:278: 重新加入候补 after leaving or an expired hold, 加入候补 otherwise.
                        if RegistrationWaitlistCardCopy.isRejoin(flow.waitlistStatus?.state) {
                            CYPillButton("registration.waitlist.rejoin", style: .secondary) { Task { await flow.joinWaitlist() } }
                                .accessibilityIdentifier("registration.waitlist.join")
                        } else {
                            CYPillButton("registration.waitlist.join", style: .secondary) { Task { await flow.joinWaitlist() } }
                                .accessibilityIdentifier("registration.waitlist.join")
                        }
                    }
                    if flow.canCancelWaitlist {
                        // MP baoming.wxml:250/257: 放弃名额 while a place is held, 退出候补 while queued; same review dialog.
                        if flow.waitlistStatus?.state == .offered {
                            Button("registration.waitlist.releaseOffer", role: .destructive) {
                                if flow.prepareWaitlistCancellation() { showingWaitlistCancellation = true }
                            }
                                // MP `.waitlist-card__link` 放弃名额 is a blue text link; the review dialog carries the red.
                                .buttonStyle(.plain)
                                .foregroundStyle(CYDS.Tone.link)
                                .frame(minHeight: CYDS.Size.touch)
                                .accessibilityIdentifier("registration.waitlist.cancel")
                        } else {
                            Button("registration.waitlist.cancel", role: .destructive) {
                                if flow.prepareWaitlistCancellation() { showingWaitlistCancellation = true }
                            }
                                // MP `.waitlist-card__link` 退出候补 is a blue text link; the review dialog carries the red.
                                .buttonStyle(.plain)
                                .foregroundStyle(CYDS.Tone.link)
                                .frame(minHeight: CYDS.Size.touch)
                                .accessibilityIdentifier("registration.waitlist.cancel")
                        }
                    }
                }
            } header: { Text("registration.waitlist.title") } footer: { Text("registration.waitlist.noAutoPayment") }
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
            if !flow.quoteEnabled {
                Text("registration.form.quoteDisabled").foregroundStyle(.secondary)
            } else if flow.isQuoting {
                CYLoadingStateView(rows: 1, label: "registration.form.quoting").accessibilityIdentifier("registration.form.quoting")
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
                    } else if case .ready(let coupons) = couponPhase {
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
                    if showsPointsRow(quote) {
                        RegistrationAmountRow(key: "registration.form.pointsDiscount", amount: quote.pointsDeductYuan, deduction: true, currencyCode: RegistrationUIMoney.yuanCurrencyCode)
                        if flow.usePoints {
                            LabeledContent("registration.form.pointsUsed") {
                                Text(verbatim: String(quote.pointsUsed)).monospacedDigit().foregroundStyle(CYColor.textPrimary)
                            }
                        }
                        Toggle("registration.form.usePoints", isOn: Binding(
                            get: { flow.usePoints },
                            set: { if flow.setUsePoints($0) { Task { await flow.requestQuote() } } }
                        )).disabled(!flow.canEdit).accessibilityIdentifier("registration.form.usePoints")
                    }
                    // OWN-D-01.b: the server quoted no deduction, so the toggle went off. Say which of the two reasons applies.
                    if let refusal = flow.pointsRefusal {
                        Text(LocalizedStringKey(refusal.localizationKey)).cyText(.meta).foregroundStyle(CYColor.textSecondary)
                            .accessibilityIdentifier("registration.form.pointsRefusal")
                    }
                    if quote.coveredByPass, let payAmount = quote.payAmount, payAmount == .zero {
                        Text("mp.pass.checkout.covered")
                            .cyText(.meta)
                            .accessibilityIdentifier("registration.fees.passCoversOrder")
                    }
                    RegistrationAmountRow(key: "registration.form.total", amount: quote.payAmount,
                                           currencyCode: RegistrationUIMoney.quoteDisplayCode(quote.currency), stacked: true)
                        .monospacedDigit().accessibilityIdentifier("registration.form.total")
                    if let refundNotice = NonRefundable24hNotice.feeRowNotice(for: quote) {
                        Text(verbatim: CoreLoopCopy(locale: locale).tr(refundNotice))
                            .cyText(.meta)
                            .foregroundStyle(quote.requiresNonRefundableConfirmation ? CYColor.warningText : CYColor.textSecondary)
                            .accessibilityIdentifier("registration.fees.refundPolicy")
                    }
                    if !quote.isUsableForCreate { Text("registration.form.incompleteQuote").foregroundStyle(.secondary) }
                case .unavailable(let issue):
                    Text("registration.form.quoteFailed").foregroundStyle(.secondary)
                    RegistrationIssueText(issue: issue)
                    if let row = RequestReferenceRow(pathFragment: "/api/registration/quote") { row }
                case .idle, .loading:
                    Text("registration.form.quoteNeeded").foregroundStyle(.secondary)
                }
            }
            CYPillButton("registration.form.refreshQuote", style: .secondary) { Task { await flow.requestQuote() } }
                .disabled(!flow.quoteEnabled || !flow.canEdit || flow.isQuoting)
                .accessibilityIdentifier("registration.form.refreshQuote")
        } header: { Text(verbatim: appLocalized("registration.sheet.priceDetailsHeader", locale: locale)) }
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
        if let ticket = flow.selectedTicket, Self.positive(ticket.price) {
            let clock = ticket.selfGuided == true ? "mpfresh.registration.refund.beforeStart" : "mpfresh.registration.refund.beforeMeet"
            Section {
                LabeledContent {
                    Text("mpfresh.registration.refund.full", tableName: "MpFresh").foregroundStyle(CYColor.textPrimary)
                } label: { Text("mpfresh.registration.refund.over24 \(Text(LocalizedStringKey(clock), tableName: "MpFresh"))", tableName: "MpFresh") }
                .accessibilityElement(children: .combine).accessibilityIdentifier("registration.refundTiers.over24")
                LabeledContent {
                    Text("mpfresh.registration.refund.half \(50)", tableName: "MpFresh").foregroundStyle(CYColor.textPrimary)
                } label: { Text("mpfresh.registration.refund.within24 \(Text(LocalizedStringKey(clock), tableName: "MpFresh"))", tableName: "MpFresh") }
                .accessibilityElement(children: .combine).accessibilityIdentifier("registration.refundTiers.within24")
                LabeledContent {
                    Text("mpfresh.registration.refund.none", tableName: "MpFresh").foregroundStyle(CYColor.textPrimary)
                } label: { Text("mpfresh.registration.refund.afterStart", tableName: "MpFresh") }
                .accessibilityElement(children: .combine).accessibilityIdentifier("registration.refundTiers.afterStart")
            } header: {
                Text(verbatim: String(localized: LocalizedStringResource("mpfresh.registration.refund.title", table: "MpFresh", locale: locale)))
            }
        }
    }
    /// pq-social, MP baoming.wxml:287-323 优惠码 (paid tickets only): 输入优惠码 + 使用 re-reads the quote with
    /// `promoCode`; an applied code becomes the 「CODE 已生效」 row with its saving and a clear button; a refused code
    /// shows the server's reason under the field. The amounts come from the quote only.
    @ViewBuilder private var promoCodeSection: some View {
        if let price = flow.selectedTicket?.price, price > .zero {
            Section {
                if let applied = appliedPromoCode {
                    // MP `.pm-applied`: surface-subtle card (radius-md, 20/24 rpx padding) — 44 rpx success seal,
                    // 「CODE 已生效」 28 rpx / 600, saving 22 rpx success, 56 rpx round clear button.
                    HStack(alignment: .center, spacing: registrationRpx(20)) {
                        Image(systemName: "checkmark")
                            .cyText(.caption, weight: .bold)
                            .foregroundStyle(CYDS.Tone.onAccent)
                            .frame(width: registrationRpx(44), height: registrationRpx(44))
                            .background(CYDS.Tone.success, in: Circle())
                            .accessibilityHidden(true)
                        VStack(alignment: .leading, spacing: registrationRpx(4)) {
                            Text("pqsocial.registration.promo.applied \(applied)")
                                .cyText(.bodyCompact, weight: .semibold)
                                .foregroundStyle(CYDS.Tone.text)
                                .fixedSize(horizontal: false, vertical: true)
                            promoSavingText
                                .cyText(.caption)
                                .monospacedDigit()
                                .foregroundStyle(CYDS.Tone.success)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        Spacer(minLength: CYDS.Space.x2)
                        Button {
                            promoDraft = ""
                            Task { await flow.clearPromoCode() }
                        } label: {
                            Image(systemName: "xmark")
                                .cyText(.caption, weight: .semibold)
                                .foregroundStyle(CYDS.Tone.text2)
                                .frame(width: registrationRpx(56), height: registrationRpx(56))
                                .background(Color.white.opacity(0.08), in: Circle())
                                .frame(minWidth: 44, minHeight: 44)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.cyPressable)
                        .disabled(!flow.canEdit)
                        .accessibilityLabel(Text("pqsocial.registration.promo.clear"))
                        .accessibilityIdentifier("registration.promo.clear")
                    }
                    .padding(.vertical, registrationRpx(4))
                    .padding(.horizontal, CYDS.Space.x3)
                    .background(Color.white.opacity(0.08),
                                in: RoundedRectangle(cornerRadius: CYDS.Radius.inner, style: .continuous))
                    .accessibilityElement(children: .contain)
                    .accessibilityIdentifier("registration.promo.applied")
                } else {
                    // MP `.promo-row`: 优惠码 left; a 60 rpx right-aligned input (≤ 300 rpx, radius-sm, surface-subtle)
                    // and a 60 rpx 使用 pill on the right; the refusal sits under it, 22 rpx danger, right-aligned.
                    VStack(alignment: .trailing, spacing: CYDS.Space.x2) {
                        HStack(alignment: .center, spacing: CYDS.Space.x2) {
                            Text("topicPurchase.promo")
                                .cyText(.bodyCompact)
                                .foregroundStyle(CYDS.Tone.text)
                            Spacer(minLength: CYDS.Space.x2)
                            TextField("topicPurchase.promoPlaceholder", text: $promoDraft)
                                .cyText(.bodyCompact)
                                .foregroundStyle(CYDS.Tone.text)
                                .multilineTextAlignment(.trailing)
                                .padding(.horizontal, CYDS.Space.x2)
                                .frame(maxWidth: registrationRpx(300), minHeight: registrationRpx(60))
                                .background(Color.white.opacity(0.08),
                                            in: RoundedRectangle(cornerRadius: registrationRpx(16), style: .continuous))
                                .disabled(!flow.canEdit || flow.isApplyingPromoCode)
                                .textInputAutocapitalization(.characters)
                                .autocorrectionDisabled()
                                .submitLabel(.done)
                                .onSubmit { Task { await flow.applyPromoCode(promoDraft) } }
                                .onChange(of: promoDraft) { _, value in
                                    if value.count > 32 { promoDraft = String(value.prefix(32)) }
                                    flow.clearPromoIssue()
                                }
                                .accessibilityLabel(Text("topicPurchase.promoPlaceholder"))
                                .accessibilityIdentifier("registration.promo.field")
                            Button {
                                focusedField = nil
                                Task { await flow.applyPromoCode(promoDraft) }
                            } label: {
                                Text(LocalizedStringKey(flow.isApplyingPromoCode ? "topicPurchase.promoBusy" : "topicPurchase.promoApply"))
                                    .cyText(.caption, weight: .semibold)
                                    .foregroundStyle(CYDS.Tone.text)
                                    .padding(.horizontal, CYDS.Space.x3)
                                    .frame(minHeight: registrationRpx(60))
                                    .background(CYDS.Tone.raised, in: Capsule())
                                    .opacity(flow.isApplyingPromoCode ? 0.55 : 1)
                                    .frame(minHeight: CYDS.Size.touch)
                                    .contentShape(Rectangle())
                            }
                            .buttonStyle(.cyPressable)
                            .disabled(!flow.canEdit || flow.isApplyingPromoCode)
                            .accessibilityIdentifier("registration.promo.apply")
                        }
                        if let promoErrorText {
                            Text(verbatim: promoErrorText)
                                .cyText(.caption)
                                .foregroundStyle(CYDS.Tone.danger)
                                .multilineTextAlignment(.trailing)
                                .accessibilityAddTraits(.isStaticText)
                        }
                    }
                }
            } header: {
                Text(verbatim: appLocalized("topicPurchase.promo", locale: locale))
            }
        }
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
            return TopicPurchaseCheckout.playerRefusal(message) ?? appLocalized("topicPurchase.promoInvalid", locale: locale)
        case .network?: return appLocalized("pqsocial.registration.promo.network", locale: locale)
        }
    }
    private var confirmationSection: some View {
        Section {
            if flow.creationPolicy.permitsCreation {
                if case .approved(let grant) = flow.creationPolicy {
                    Link("registration.waitlist.legalNotice", destination: grant.noticeURL)
                    if let complianceSignupDestination {
                        NavigationLink { complianceSignupDestination() } label: { Text("compliance.title") }
                    }
                }
                if flow.creationPolicy.recordsServerConsent {
                    CYPillButton("registration.waitlist.recordConsent", style: .secondary) { Task { await flow.recordSignupConsent() } }
                        .disabled(!flow.canEdit || !flow.consented)
                        .accessibilityIdentifier("registration.waitlist.recordConsent")
                    if flow.isRecordingConsent { CYLoadingStateView(rows: 1, label: "registration.waitlist.recordingConsent") }
                    if flow.block == .missingConsent { Text("registration.waitlist.consentUnknown").foregroundStyle(.secondary) }
                }
            } else {
                Label("registration.form.creationDisabled", systemImage: "lock")
                    .accessibilityIdentifier("registration.form.creationDisabled")
                Text("registration.form.creationDisabledHint").cyText(.body).foregroundStyle(.secondary)
                if let complianceSignupDestination {
                    NavigationLink { complianceSignupDestination() } label: { Text("compliance.title") }
                        .accessibilityIdentifier("compliance.signup.reviewSource")
                }
            }
            if flow.block == .confirmationChanged { Text("registration.form.confirmationChanged").foregroundStyle(.secondary) }
        }
    }
}

/// Tactile selectable ticket/session card matching MP `cy-session-picker` (`.sp-ticket`) in OLED Dark.
private struct RegistrationTicketCard: View {
    let title: String
    let sessionMeta: String?
    let remainingSpots: Int?
    let isSoldOut: Bool
    let formattedAmount: String
    let selected: Bool
    let isLocked: Bool
    let locale: Locale

    var body: some View {
        HStack(alignment: .center, spacing: CYDS.Space.x2) {
            VStack(alignment: .leading, spacing: CYDS.Space.x1) {
                Text(verbatim: title)
                    .cyText(.bodyCompact)
                    .foregroundStyle(CYDS.Tone.text)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)

                if let sessionMeta, !sessionMeta.isEmpty {
                    Text(verbatim: sessionMeta)
                        .cyText(.meta)
                        .foregroundStyle(CYDS.Tone.text2)
                        .lineLimit(2)
                        .multilineTextAlignment(.leading)
                }

                if isSoldOut {
                    spotsBadge(PlayCloseCopy.text("已售罄", "Sold out", locale), tone: CYDS.Tone.text3)
                } else if let remainingSpots, remainingSpots > 0 {
                    let badgeText = PlayCloseCopy.text("余 \(remainingSpots) 席", "\(remainingSpots) left", locale)
                    spotsBadge(badgeText, tone: remainingSpots <= 5 ? CYDS.Tone.warning : CYDS.Tone.text2)
                }
            }

            Spacer(minLength: CYDS.Space.x2)

            Text(verbatim: formattedAmount)
                .cyText(.bodyCompact)
                .monospacedDigit()
                .foregroundStyle(CYDS.Tone.text)
                .lineLimit(1)

            RegistrationMPRadioDot(selected: selected)
        }
        .padding(.vertical, CYDS.Space.x2)
        .frame(minHeight: registrationRpx(112))
        .overlay(alignment: .bottom) {
            Rectangle().fill(Color.white.opacity(0.16)).frame(height: CYDS.Size.hairline)
        }
        // MP `.os__row--off`: an unavailable ticket reads in the disabled text colour (white 40 %).
        .opacity((isSoldOut || isLocked) && !selected ? 0.4 : 1)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private func spotsBadge(_ text: String, tone: Color) -> some View {
        Text(verbatim: text)
            .cyText(.caption, weight: .medium)
            .foregroundStyle(tone)
            .padding(.horizontal, CYDS.Space.x2)
            .padding(.vertical, 3)
            .background(CYDS.Tone.raised, in: Capsule())
            .padding(.top, 2)
    }
}

/// R10-PC-C-N8: an OLED Dark list row with a trailing checkmark for the picked value.
private struct RegistrationPickerRow: View {
    let title: String
    let subtitle: String?
    let selected: Bool
    var body: some View {
        // MP `.address-item-header`: name 28 rpx / 600 and phone 22 rpx secondary on one wrapping line, radio on the right.
        HStack(spacing: CYDS.Space.x2) {
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .firstTextBaseline, spacing: CYDS.Space.x2) { nameText; phoneText }
                VStack(alignment: .leading, spacing: CYDS.Space.x1) { nameText; phoneText }
            }
            Spacer(minLength: 0)
            RegistrationMPRadioDot(selected: selected)
        }
        .contentShape(Rectangle())
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
    private var nameText: some View {
        Text(verbatim: title)
            .cyText(.bodyCompact, weight: .semibold)
            .foregroundStyle(CYDS.Tone.text)
    }
    @ViewBuilder private var phoneText: some View {
        if let subtitle, !subtitle.isEmpty {
            Text(verbatim: subtitle)
                .cyText(.caption)
                .foregroundStyle(CYDS.Tone.text2)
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

/// MP baoming `getActivityInfo` / `retryActivityInfo`. This read decides the error on its own.
@MainActor
private struct RegistrationActivityInfoRefresh: View {
    let activityID: Int
    let attempt: Int
    /// Nil when this response is a usable activity or the club gate. A failure always carries a subtitle.
    let onChange: (RegistrationActivityInfoSubtitle?) -> Void
    @EnvironmentObject private var session: AppSession

    var body: some View {
        Color.clear
            .frame(width: 0, height: 0)
            .accessibilityHidden(true)
            .task(id: attempt) { await reload() }
    }

    private func reload() async {
        if Task.isCancelled { return }
        // Missing id is the page's missing-param state, not this load-failure title.
        guard activityID > 0 else {
            if !Task.isCancelled { onChange(nil) }
            return
        }
        guard let configuration = session.regionalConfiguration?.apiConfiguration else {
            if !Task.isCancelled { onChange(.didNotReturn) }
            return
        }
        let token: String?
        if session.account == nil {
            token = nil
        } else if let value = session.token {
            token = value
        } else {
            if !Task.isCancelled { onChange(.didNotReturn) }
            return
        }
        do {
            let request = try AuthRequestBuilder.makeFormRequest(
                url: configuration.baseURL.appendingPathComponent("api/activity/info"),
                fields: ["id": String(activityID)],
                token: token)
            let (data, _) = try await session.compositionTransport.send(request)
            if Task.isCancelled { return }
            onChange(Self.failureSubtitle(parsing: data))
        } catch is CancellationError {
            return
        } catch {
            if !Task.isCancelled { onChange(.didNotReturn) }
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
    let key: String
    let amount: Decimal?
    var deduction = false
    var currencyCode: String? = nil
    /// R11-PC-C-2: server promotion label shown verbatim (MP baoming.wxml:179).
    var verbatimLabel: String? = nil
    /// MP baoming.wxml 订单金额 is the ticket's listed price: always shown like 票种价格 (¥ amount, 免费, 价格待定), never a bare dash.
    var listedPrice = false
    /// vf 12-11 (MP `.setly_li--total`): the 总计 row stacks a 24 rpx secondary label over the 56 rpx / 800 amount.
    var stacked = false
    var body: some View {
        if stacked {
            VStack(alignment: .leading, spacing: registrationRpx(12)) {
                label
                    .cyText(.meta)
                    .foregroundStyle(CYDS.Tone.text2)
                value
                    .cyText(.display, weight: .heavy, monospacedDigit: true)
            }
            .padding(.top, CYDS.Space.x1)
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityElement(children: .combine)
        } else {
            LabeledContent {
                value
            } label: {
                label
            }
        }
    }
    @ViewBuilder private var label: some View {
        if let verbatimLabel { Text(verbatim: verbatimLabel) } else { Text(LocalizedStringKey(key)) }
    }
    @ViewBuilder private var value: some View {
        if listedPrice {
            Text(verbatim: listedText).monospacedDigit().foregroundStyle(CYColor.textPrimary).accessibilityIdentifier(key + ".amount")
        } else if let text = RegistrationUIMoney.display(amount, locale: locale, currencyCode: currencyCode) {
            VStack(alignment: stacked ? .leading : .trailing, spacing: 2) {
                // MP `.setly_li_right_span`: a deduction (-¥…) drops to the secondary text colour, never red.
                Text(verbatim: deduction && amount != .zero ? "−\(text)" : text)
                    .monospacedDigit()
                    .foregroundStyle(deduction ? CYDS.Tone.text2 : CYColor.textPrimary)
                    .accessibilityIdentifier(key + ".amount")
                if currencyCode == nil { Text("registration.form.currencyUnknown").cyText(.meta).foregroundStyle(.primary) }
            }
        } else {
            // Unknown amount: 价格待定, never a bare dash. Paid amounts stay visible while online payment is closed;
            // the sheet's block reason (registration.sheet.block.paymentRequired) says why paying is unavailable.
            Text("registration.sheet.priceTBC").foregroundStyle(CYColor.textSecondary).accessibilityIdentifier(key + ".amount")
        }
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
    private var message: String? { issue.serverMessage }
    var body: some View {
        if let message {
            Text(verbatim: CoreLoopCopy(locale: locale).tr(message)).cyText(.body).foregroundStyle(.secondary)
        }
    }
}

@MainActor
private struct RegistrationOperationSections: View {
    @Environment(\.analyticsEventClient) private var analytics
    let flow: RegistrationUIFlow
    let revision:UInt64
    var orderReader: (any ProfileReading)? = nil
    /// P32: the "Pay with" row's choice, so the pay button is that method.
    var payMethod: RegistrationPayMethod? = nil
    var body: some View {
        if flow.retainedForAnotherActivity {
            Section { Text("registration.form.otherActivityIntent").foregroundStyle(.secondary) }
        }
        switch flow.creationState {
        case .idle:
            // R11-PC-C-2: MP baoming.js:1495 app.tips(CONFLICT_TEXT[conflict]); the quote above is already new.
            if let conflict = flow.createConflictMessage {
                Section {
                    Label(conflict, systemImage: "arrow.clockwise.circle")
                        .foregroundStyle(CYColor.warningText)
                        .accessibilityIdentifier("registration.form.createConflict")
                }
            }
        case .submitting:
            Section { CYLoadingStateView(rows: 1, label: "registration.form.creating") }
        case .outcomeUnknown:
            Section("registration.form.outcomeUnknown") {
                Text("registration.form.outcomeUnknownHint")
                    .accessibilityIdentifier("registration.form.outcomeUnknown")
                if let row = RequestReferenceRow(pathFragment: "/api/registration/create") { row }
                Text("registration.form.retainedIntentHint").cyText(.meta).foregroundStyle(.secondary)
                if let orderReader { RegistrationUncertainOrdersCheck(flow: flow, reader: orderReader) }
            }
        case .responseReceived(_, let result):
            // PC-C-2-1: a result in user terms (MP baoming.js:1932-1975 报名成功 / 待支付) that lands on the order
            // (MP redirects to orderinfo?id=<registrationId>). Engineering facts stay in DEBUG builds only.
            let awaitingPayment = (result.payableAmount ?? .zero) > .zero || result.hasPaymentParameters
            Section {
                VStack(alignment: .leading, spacing: CYSpacing.sm) {
                    Label {
                        Text(LocalizedStringKey(awaitingPayment ? "registration.result.submitted" : "registration.result.success"))
                            .cyText(.sectionTitle)
                            .foregroundStyle(CYColor.textPrimary)
                    } icon: {
                        Image(systemName: awaitingPayment ? "clock.badge.checkmark" : "checkmark.circle.fill")
                            .foregroundStyle(awaitingPayment ? CYColor.textSecondary : CYColor.successText)
                    }
                    Text(LocalizedStringKey(awaitingPayment ? "registration.result.payHint" : "registration.result.successHint"))
                        .cyText(.body)
                        .foregroundStyle(CYColor.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .accessibilityElement(children: .combine)
                .accessibilityIdentifier("registration.result")
                if awaitingPayment { RegistrationAmountRow(key: "registration.form.total", amount: result.payableAmount) }
                if !awaitingPayment { RegistrationFreeTicketLink(registrationID: result.registrationID) }
                if let orderReader {
                    NavigationLink {
                        ProfileOrderDetailView(id: result.registrationID, reader: orderReader)
                    } label: {
                        Text("registration.result.viewOrder").cyText(.button)
                            .frame(maxWidth: .infinity, minHeight: CYSpacing.minTouchTarget)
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
                    CYPillButton("registration.form.readStatus", style: .secondary) { Task { await flow.readKnownStatus() } }
                        .disabled(!flow.canReadStatus).accessibilityIdentifier("registration.form.readStatus")
                }
                #endif
            }
            .onAppear {
                guard !result.hasPaymentParameters else { return }
                var properties: [String: PlayWireValue] = ["registrationId": .integer(Int64(result.registrationID))]
                if let amount = result.payableAmount, let value = MiniProgramAnalytics.amount(amount) { properties["payableAmount"] = value }
                MiniProgramAnalytics.track(analytics, "signup_submit", bizType: "activity",
                    bizID: MiniProgramAnalytics.bizID(flow.activity.summary.id), pagePath: "/pages/activity/baoming/baoming",
                    properties: properties, idempotencyKey: "signup_submit_registration_\(result.registrationID)")
            }
            if (result.payableAmount ?? .zero) > .zero || result.hasPaymentParameters {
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
        case .loading: Section { CYLoadingStateView(rows: 1, label: "registration.form.readingStatus") }
        case .unavailable(_, let issue):
            Section {
                Text("registration.form.statusUnavailable")
                RegistrationIssueText(issue: issue)
                if let row = RequestReferenceRow(pathFragment: "/api/registration/info") { row }
            }
        case .received(let snapshot):
            Section("registration.form.serverStatus") {
                LabeledContent("registration.form.registrationStatus") {
                    Text(LocalizedStringKey(RegistrationUIStatus.registrationKey(snapshot.registrationStatus)))
                }
                #if DEBUG
                statusRow("registration.form.registrationCode", snapshot.registrationStatus)
                statusRow("registration.form.paymentCode", snapshot.paymentStatus)
                statusRow("registration.form.verificationCode", snapshot.verificationStatus)
                #endif
            }.accessibilityIdentifier("registration.form.statusSnapshot")
        }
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
    let flow: RegistrationUIFlow
    let reader: any ProfileReading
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
        CYPillButton("registration.w206.checkOrders", style: .secondary) {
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
        .onChange(of: currentScope) { _, _ in cache.clear() }
        .onDisappear { cache.clear() }
        if reading { CYLoadingStateView(rows: 1, label: "registration.form.readingStatus") }
        if failed { Text("registration.w206.checkOrdersFailed").accessibilityIdentifier("registration.checkOrders.failed") }
        switch evidence {
        case .noMatchingOrder?:
            Text("registration.w206.noMatchingOrder").accessibilityIdentifier("registration.checkOrders.none")
        case .matchingOrders(let ids)?:
            Text("registration.w206.matchingOrders \(ids.count)").accessibilityIdentifier("registration.checkOrders.matches")
            ForEach(ids, id: \.self) { id in
                LabeledContent("registration.form.registrationID", value: String(id))
            }
            Text("registration.w206.matchNotProof").cyText(.meta).foregroundStyle(.secondary)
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
    @Binding var showingWaitlistCancellation: Bool
    @Binding var showingConfirmation: Bool
    @Binding var showingNonRefundable: Bool
    @Binding var nonRefundableConfirmed: Bool

    func body(content: Content) -> some View {
        content
            .onChange(of: flow.waitlistCancellation) { _, value in
                if value == nil { showingWaitlistCancellation = false }
            }
            .task(id: flow.identity) {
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
            .cyLayeredSheet(isPresented: $showingAddParticipant) { Group {
                if let participantReader, let participantCoordinator {
                    NavigationStack {
                        ParticipantFormView(reader: participantReader, coordinator: participantCoordinator,
                            onSaved: { if participantCoordinator.savedParticipant == nil { Task { await flow.loadParticipants() } } },
                            onCreated: { row, identity in Task { await flow.selectCreatedParticipant(row, identity: identity) } })
                    }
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
            .onDisappear { flow.leave() }
    }
}


/// One list row for a choice made in a sheet: title leading, current value trailing, disclosure chevron.
/// Callers wrap it in a `Button` tinted `.primary`, so the title reads as a Settings row, not a blue link.
private struct RegistrationChoiceRow: View {
    let title: LocalizedStringKey
    let value: String
    var detail: String? = nil

    var body: some View {
        // vf 12-11 (MP baoming.wxss `.dz_li_left_name text`): name and phone side by side, 28 rpx / 700 secondary,
        // 32 rpx apart, no row label or chevron (the 参与人信息 title line carries the arrow).
        HStack(alignment: .firstTextBaseline, spacing: CYDS.Space.x4) {
            Text(verbatim: value)
            if let detail, !detail.isEmpty {
                Text(verbatim: detail)
                    .monospacedDigit()
            }
            Spacer(minLength: 0)
        }
        .cyText(.bodyCompact, weight: .bold)
        .foregroundStyle(CYDS.Tone.text2)
        .frame(minHeight: CYDS.Size.touch, alignment: .leading)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
        .accessibilityLabel(Text(title))
        .accessibilityValue(Text(verbatim: [value, detail ?? ""].filter { !$0.isEmpty }.joined(separator: ", ")))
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

/// vf 12-11: MP rpx → pt on the 375 pt design width (rpx × 375 / 750), for MP values no CYDS token covers.
fileprivate func registrationRpx(_ value: CGFloat) -> CGFloat { value * 0.5 }

/// MP `.address-point` / cy-option-sheet `.os__dot`: 40 rpx ring (2 rpx border-strong); picked = filled primary with a 12 rpx inverse dot.
private struct RegistrationMPRadioDot: View {
    let selected: Bool
    var body: some View {
        ZStack {
            Circle()
                .fill(selected ? CYDS.Tone.text : Color.clear)
            Circle()
                .strokeBorder(selected ? CYDS.Tone.text : Color.white.opacity(0.16), lineWidth: registrationRpx(2))
            if selected {
                Circle()
                    .fill(CYDS.Tone.onAccent)
                    .frame(width: registrationRpx(12), height: registrationRpx(12))
            }
        }
        .frame(width: registrationRpx(40), height: registrationRpx(40))
        .accessibilityHidden(true)
    }
}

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

private extension View {
    @ViewBuilder func registrationBareRow() -> some View {
        if #available(iOS 18.0, *) {
            containerValue(\.registrationBareRow, true)
        } else {
            self
        }
    }
}

/// pq-social (std-refs "Liquid Dark", MP baoming.wxml `sec-title` + `setly` cards): the checkout's sections as
/// Liquid grouped cards — 13 pt header above, rows spaced inside one 26 pt card without dividers, footer below,
/// 24 pt between sections, 16 pt page margins. iOS 17 has no section resolution, so it keeps the grouped Form.
private struct RegistrationLiquidSections<Content: View>: View {
    private let content: Content

    init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    var body: some View {
        if #available(iOS 18.0, *) {
            ScrollView {
                // vf 12-11 (MP baoming.wxss `.sec-title` / `.setly`): no grey cards. Content sits on the black page,
                // grouped only by the 36 rpx / 700 section title (16 pt above the rows) and 80 rpx between sections.
                VStack(alignment: .leading, spacing: registrationRpx(80)) {
                    ForEach(sections: content) { section in
                        let bareOnly = !section.content.isEmpty
                            && section.content.allSatisfy { $0.containerValues.registrationBareRow }
                        VStack(alignment: .leading, spacing: 0) {
                            if !section.header.isEmpty {
                                section.header
                                    .cyText(.sectionTitle, weight: .bold)
                                    .foregroundStyle(CYDS.Tone.text)
                                    .textCase(nil)
                                    .padding(.bottom, CYDS.Space.x4)
                                    .accessibilityAddTraits(.isHeader)
                            }
                            if bareOnly {
                                ForEach(section.content) { row in
                                    row.frame(maxWidth: .infinity, alignment: .leading)
                                }
                            } else if !section.content.isEmpty {
                                // MP `.setly_li`: 28 rpx primary text, 24 rpx above and below, no row lines.
                                ForEach(section.content) { row in
                                    let bare = row.containerValues.registrationBareRow
                                    row
                                        .cyText(.bodyCompact)
                                        .frame(maxWidth: .infinity, alignment: .leading)
                                        .padding(.vertical, bare ? CYDS.Space.x1 : CYDS.Space.x3)
                                }
                            }
                            if !section.footer.isEmpty {
                                section.footer
                                    .cyText(.caption)
                                    .foregroundStyle(CYDS.Tone.text2)
                                    .padding(.top, CYDS.Space.x2)
                            }
                        }
                    }
                }
                .padding(.horizontal, CYDS.Space.pageX)
                // MP `.set`: the first section title starts `--cy-space-4` under the nav bar.
                .padding(.top, CYDS.Space.x4)
                .padding(.bottom, CYDS.Space.x6)
            }
        } else {
            Form { content }
                .scrollContentBackground(.hidden)
        }
    }
}
