import SwiftUI

@MainActor final class OrderLifecycleScreenModel: ObservableObject {
    let coordinator: OrderLifecycleCoordinator
    @Published private(set) var revision = 0
    init(coordinator: OrderLifecycleCoordinator) { self.coordinator = coordinator }
    func load(id: Int) async { revision += 1; await coordinator.load(id: id); revision += 1 }
    func prepare(_ action: OrderLifecycleAction, orderID: Int) { coordinator.prepare(action, orderID: orderID); revision += 1 }
    func dismiss() { coordinator.dismissReview(); revision += 1 }
    func closePayment() { coordinator.closePaymentReturn(); revision += 1 }
    func invalidate() { coordinator.becameInactive(); revision += 1 }
    func confirm(_ id: UUID) async { revision += 1; await coordinator.confirm(reviewID: id); revision += 1 }
    func agreeToSignupNotice(orderID: Int) async { revision += 1; await coordinator.agreeToSignupNotice(orderID: orderID); revision += 1 }
}

/// A retained session-owned coordinator is injected; no view constructs a live writer.
@MainActor struct OrderLifecycleView: View {
    let id: Int
    @StateObject private var model: OrderLifecycleScreenModel
    @Environment(\.scenePhase) private var phase
    @Environment(\.locale) private var locale
    @Environment(\.orderTeamCreate) private var orderTeamCreate
    @Environment(\.orderActivityDestination) private var orderActivityDestination
    @Environment(\.dynamicTypeSize) private var typeSize
    @QuestifyReduceMotion private var reduceMotion
    private var c: CoreLoopCopy { CoreLoopCopy(locale: locale) }
    init(id: Int, coordinator: OrderLifecycleCoordinator) {
        self.id = id; _model = StateObject(wrappedValue: OrderLifecycleScreenModel(coordinator: coordinator))
    }
    private var coordinator: OrderLifecycleCoordinator { model.coordinator }
    @Environment(\.profileReadSignIn) private var signIn
    /// A first read that failed with nothing on screen: the MP shows one cy-empty with the reason and 重试.
    private func showsLoadFailureState(_ issue: OrderLifecycleCoordinatorIssue) -> Bool {
        guard coordinator.detail?.id != id, !coordinator.isLoading else { return false }
        switch issue {
        case .network, .failure, .malformed, .unavailable: return true
        default: return false
        }
    }
    private var signedOutState: some View {
        var layout = CYStateLayout(kind: .generic, title: Text("orderLifecycle.unavailableTitle"))
        layout.detail = Text("orderLifecycle.issue.login")
        if let signIn {
            layout.primary = (title: LocalizedStringKey("auth.signIn"), action: signIn)
            layout.primaryStyle = .primary
        }
        return layout.accessibilityIdentifier("orderLifecycle.signIn")
    }
    private func loadFailureState(_ issue: OrderLifecycleCoordinatorIssue) -> some View {
        let title: Text
        if let message = coordinator.serverMessage, !message.isEmpty { title = Text(verbatim: message) }
        else { title = Text(LocalizedStringKey("orderLifecycle.issue." + issue.rawValue)) }
        var layout = CYStateLayout(kind: issue == .network ? .offline : .failure, title: title)
        layout.primary = (title: LocalizedStringKey("orderLifecycle.retry"), action: { Task { await model.load(id: id) } })
        layout.primaryIdentifier = "orderLifecycle.retry"
        return layout.accessibilityIdentifier("orderLifecycle.issue")
    }
    var body: some View {
        ScrollView {
            VStack(spacing: CYDS.Space.x4) {
                if coordinator.isOfflineExample {
                    CYGroupedSectionCard {
                        Text("orderLifecycle.offline").cyText(.caption).foregroundStyle(CYDS.Tone.text2)
                            .accessibilityIdentifier("orderLifecycle.offline")
                    }
                }
                if let issue = coordinator.issue, coordinator.accountID != nil, !showsLoadFailureState(issue) {
                    CYGroupedSectionCard {
                        Label {
                            if let serverMessage = coordinator.serverMessage, !serverMessage.isEmpty { Text(verbatim: serverMessage) }
                            else if issue == .reconsentRequired { Text("orderLifecycle.reconsent.message") }
                            else { Text(LocalizedStringKey("orderLifecycle.issue." + issue.rawValue)) }
                        } icon: { Image(systemName: "exclamationmark.triangle") }
                            .cyText(.meta)
                            .foregroundStyle(CYDS.Tone.text)
                            .fixedSize(horizontal: false, vertical: true)
                            .accessibilityIdentifier("orderLifecycle.issue")
                        if issue == .reconsentRequired {
                            Button("orderLifecycle.reconsent.agree") { Task { await model.agreeToSignupNotice(orderID: id) } }
                                .buttonStyle(.cy(.primary))
                                .accessibilityIdentifier("orderLifecycle.reconsent")
                        }
                        if let row = RequestReferenceRow(pathFragment: "/api/registration/") { row }
                    }
                }
                lifecyclePhaseContent
                CYGroupedSectionCard {
                    OrderDeliverySection(delivery: coordinator.detail?.id == id ? coordinator.detail?.delivery : nil)
                    OrderPaymentReturnSection(loading: coordinator.isLoading,
                                               payment: coordinator.detail?.id == id ? coordinator.detail?.paymentStatus : nil,
                                               registration: coordinator.detail?.id == id ? coordinator.detail?.registrationStatus : nil,
                                               channels: coordinator.detail?.id == id ? coordinator.detail?.paymentChannels : nil)
                    OrderPartialRefundSection(settlement: coordinator.detail?.id == id ? coordinator.detail?.settlement : nil)
                }
                Text("orderLifecycle.production.caution")
                    .cyText(.caption)
                    .foregroundStyle(CYDS.Tone.text2)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, CYDS.Space.pageX)
            }
            .padding(.top, CYDS.Space.x4)
            .padding(.bottom, CYDS.Space.x8)
        }
        .background(CYDS.Tone.bg)
        .cyMotion(.smooth, value: coordinator.isLoading)
        .cyDomainScreen(.player)
        .cyPlainPlayer()
        .cyHideTabBar(true)
        .safeAreaInset(edge: .bottom, spacing: 0) { pinnedPrimary }
        .appNavigationTitle("orderLifecycle.title")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button { Task { await model.load(id: id) } } label: { Label("orderLifecycle.refresh", systemImage: "arrow.clockwise") }
                    .disabled(coordinator.isLoading || coordinator.accountID == nil)
                    .accessibilityIdentifier("orderLifecycle.refresh")
            }
        }
        .task(id: coordinator.scope) {
            await model.load(id: id)
            #if DEBUG
            // Design fixtures only: `--design-auto-review` opens the first reviewable action so the confirm sheet can be shot.
            if ProcessInfo.processInfo.arguments.contains("--design-auto-review"), let d = coordinator.detail,
               let a = OrderLifecycleCoordinator.detailActions(detail: d).first {
                try? await Task.sleep(nanoseconds: 800_000_000); model.prepare(a, orderID: id)
            }
            #endif
        }
        .refreshable { await model.load(id: id) }
        .onDisappear { model.dismiss() }
        .onChange(of: phase) { _, value in
            if value != .active { model.invalidate() }
            else if !coordinator.isWaitingForPaymentProvider && coordinator.paymentReturn == nil { Task { await model.load(id: id) } }
        }
        .cySheet(item: Binding(get: { coordinator.review }, set: { if $0 == nil { model.dismiss() } })) { review in
            OrderLifecycleReviewView(review: review, canSimulate: coordinator.canSimulate, canDispatch: coordinator.canDispatch,
                confirm: { Task { await model.confirm(review.id) } }, close: model.dismiss)
                .themeDomain(.player)
                .presentationDetents([.large])
                .presentationDragIndicator(.visible)
        }
        .cySheet(item: Binding(get: { coordinator.paymentReturn }, set: { if $0 == nil { model.closePayment() } })) { flow in Group {
            PaymentProviderReturnSheet(flow: flow) { _ in model.closePayment() }
                .themeDomain(.player)
        }
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
        }
        .accessibilityIdentifier("orderLifecycle.detail")
    }

    @ViewBuilder private var lifecyclePhaseContent: some View {
        if coordinator.accountID == nil {
            // mp-states r3 (MP scene-member-order-detail wxml:12-13): 订单暂不可查看 · why · 登录.
            signedOutState
                .padding(.top, CYDS.Space.x6)
                .transition(.cyBlurSwap(distance: 0, reduceMotion: reduceMotion))
        } else if coordinator.isLoading {
            CYSkeleton(variant: .detail, label: "orderLifecycle.loading")
                .padding(.horizontal, CYDS.Space.pageX)
                .accessibilityIdentifier("orderLifecycle.loading")
                .transition(.cyBlurSwap(distance: 0, reduceMotion: reduceMotion))
        } else if let detail = coordinator.detail, detail.id == id {
            acceptedDetail(detail)
                .transition(.cyBlurSwap(distance: 0, reduceMotion: reduceMotion))
        } else if let issue = coordinator.issue, showsLoadFailureState(issue) {
            // mp-states r3 (MP scene-member-order-detail wxml:11): cy-empty title = load error · 重试 inside.
            loadFailureState(issue)
                .padding(.top, CYDS.Space.x6)
                .transition(.cyBlurSwap(distance: 0, reduceMotion: reduceMotion))
        } else if coordinator.issue == nil {
            // No accepted detail and no issue: unknown, never an empty order or a zero amount.
            CYGroupedSectionCard {
                Text(verbatim: OrderInfoPageModel.unknownMark).cyText(.sectionTitle).foregroundStyle(CYDS.Tone.text2)
                    .accessibilityLabel(Text("orderLifecycle.amount"))
                    .accessibilityValue(Text("activity.priceUnknown"))
                    .accessibilityIdentifier(OrderInfoPageModel.unknownIdentifier)
            }
            .transition(.cyBlurSwap(distance: 0, reduceMotion: reduceMotion))
        }
    }
    /// The first working detail action (cancel / refund) is pinned above the home indicator. fix/1128-cn-pay P1-4: the
    /// dead 审核支付 is gone; while the order awaits payment, Pay (in the pay step) is the prominent button, so the
    /// pinned cancel is the secondary style.
    @ViewBuilder private var pinnedPrimary: some View {
        if let detail = coordinator.detail, detail.id == id,
           let action = OrderLifecycleCoordinator.detailActions(detail: detail).first {
            Button { model.prepare(action, orderID: id) } label: {
                Text(LocalizedStringKey("orderLifecycle.review." + action.rawValue)).frame(maxWidth: .infinity)
            }
            .modifier(OrderLifecyclePinnedStyle(prominent: detail.summary().state != .pendingPayment))
            .disabled(coordinator.isAttemptBlocking(action, orderID: detail.id))
            .accessibilityIdentifier("orderLifecycle.review." + action.rawValue)
            .padding(.horizontal)
            .padding(.vertical, 8)
        }
    }
    /// Fix 11-28 (US pay): once the server says paid, read the order again so status, pass and actions refresh.
    private func reloadAfterPayment(_ orderID: Int) {
        Task { await model.load(id: orderID) }
    }

    /// The accepted order detail, split out so the list body type-checks in reasonable time.
    @ViewBuilder private func acceptedDetail(_ detail: OrderLifecycleDetail) -> some View {
            summary(detail)
            payment(detail)
            // Owner 2026-12-01 (v1 without IAP): no re-pay step and no payment note while payment is closed.
            if ReleaseMoneyWriteSwitch.paymentEnabled, detail.summary().state == .pendingPayment, detail.id > 0 {
                if OrderInAppRepayPolicy.offersInAppRepay(purchaseKind: detail.purchaseKind) {
                    // Gap #9: the same "Pay with" choice as the sheet (OrderRepaySection). fix/1128-cn-pay P1-2: a
                    // server-confirmed paid read reloads this order detail.
                    OrderRepaySection(detail: detail, consented: coordinator.issue != .reconsentRequired,
                                      onSettled: { reloadAfterPayment(detail.id) }, onPaid: { reloadAfterPayment(detail.id) })
                } else {
                    // G2-launch 3.1.1: a self-play pass is a digital good; no WeChat / Alipay re-pay in the app.
                    CYGroupedSectionCard {
                        Label("profile.orders.payElsewhere", systemImage: "info.circle")
                            .cyText(.caption)
                            .foregroundStyle(CYDS.Tone.text2)
                            .accessibilityIdentifier("orderLifecycle.repay.unavailable")
                    }
                }
            }
            timeline(detail)
            refund(detail)
            reorder(detail)
            actions(detail)
            CYGroupedSectionCard {
                NavigationLink { OrderPassPreviewView(orderID: id, coordinator: coordinator) } label: {
                    HStack {
                        Label("orderLifecycle.pass.title", systemImage: "ticket")
                            .foregroundStyle(CYDS.Tone.text)
                        Spacer(minLength: 8)
                        Image(systemName: "chevron.right").cyText(.caption, weight: .semibold).foregroundStyle(CYDS.Tone.text3)
                            .accessibilityHidden(true)
                    }
                    .frame(minHeight: CYDS.Size.touch)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("orderLifecycle.pass.open")
            }
            if detail.teamOpen, let ownerID = detail.ownerID, let makeTeam = orderTeamCreate {
                CYGroupedSectionCard {
                    if detail.teamStartedNow {
                        Text("orderDetail.team.started")
                            .cyText(.caption)
                            .foregroundStyle(CYDS.Tone.text2)
                            .fixedSize(horizontal: false, vertical: true)
                            .accessibilityIdentifier("orderLifecycle.teamStarted")
                    }
                    NavigationLink { makeTeam(ownerID, detail.id, detail.teamStartedNow) } label: {
                        HStack {
                            Label("orderLifecycle.teamOpen", systemImage: "person.3")
                                .foregroundStyle(CYDS.Tone.text)
                            Spacer(minLength: 8)
                            Image(systemName: "chevron.right").cyText(.caption, weight: .semibold).foregroundStyle(CYDS.Tone.text3)
                                .accessibilityHidden(true)
                        }
                        .frame(minHeight: CYDS.Size.touch)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("orderLifecycle.teamOpen")
                }
            }
    }

    private func summary(_ detail: OrderLifecycleDetail) -> some View {
        let fulfillment = FourShopCompensationPolicy.evaluateSoldContractFulfillment(
            registrationStatus: detail.registrationStatus,
            paymentStatus: detail.paymentStatus,
            verificationStatus: detail.verificationStatus
        )
        return CYGroupedSectionCard {
            VStack(alignment: .leading, spacing: 12) {
                // scene-member-order-detail hero pill: summarizeOrderState `statusText`.
                OrderStatusChip(title: statusKey(detail), systemImage: "ticket", emphasized: true)
                    .accessibilityIdentifier("orderLifecycle.state")
                HStack(alignment: .center, spacing: 12) {
                    if !typeSize.isAccessibilitySize { OrderCoverTile(systemImage: "ticket", size: 64, seed: detail.title ?? "", fallback: MPAsset.EmptyState.iconTicketEmpty) }
                    Group {
                        if let title = detail.title, !title.isEmpty { Text(verbatim: title) }
                        else { Text("orderLifecycle.untitled") }
                    }
                    .cyText(.sectionTitle, weight: .semibold)
                    .foregroundStyle(CYDS.Tone.text)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
                }
                // State card title (refund / after-sales / free signup). The pill already said the status word.
                if let notice = noticeTitleKey(detail) {
                    Text(notice)
                        .cyText(.body, weight: .semibold)
                        .foregroundStyle(CYDS.Tone.text)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityIdentifier("orderLifecycle.notice")
                }
                if let sub = statusSub(detail) {
                    sub
                        .cyText(.meta).foregroundStyle(CYDS.Tone.text2)
                        .fixedSize(horizontal: false, vertical: true)
                }
                if let notice = fulfillment.fulfillmentNotice {
                    Text(verbatim: c.tr(notice)).cyText(.caption).foregroundStyle(CYDS.Tone.text2)
                        .fixedSize(horizontal: false, vertical: true)
                }
                // money.wxs amount: a missing figure is ¥0, the same as the live hero. Whole yuan has no fraction.
                amountFigure(detail.payableAmount)
            }
            Divider().overlay(CYDS.Tone.hairline)
            OrderLifecycleField(label: "orderLifecycle.number", value: detail.registrationNumber)
            OrderLifecycleField(label: "orderLifecycle.ticket", value: detail.ticketName)
        }
    }
    private func payment(_ detail: OrderLifecycleDetail) -> some View {
        let observation = OrderPaymentObservation(payment: detail.paymentStatus, registration: detail.registrationStatus)
        return CYGroupedSectionCard("orderLifecycle.payment.title") {
            Text(LocalizedStringKey("orderLifecycle.payment." + observation.rawValue))
                .cyText(.body)
                .foregroundStyle(CYDS.Tone.text)
                .accessibilityIdentifier("orderLifecycle.payment.observation")
            if let explanation = UnknownPaymentState.explanation(payment: detail.paymentStatus, registration: detail.registrationStatus) {
                Text(verbatim: explanation).cyText(.meta).foregroundStyle(CYDS.Tone.text2)
                    .accessibilityIdentifier("orderLifecycle.payment.unknown")
            }
            Text("orderLifecycle.payment.caution").cyText(.caption).foregroundStyle(CYDS.Tone.text2)
            OrderLifecycleField(label: "orderLifecycle.payment.deadline", value: civil(detail.payExpireTime) ?? present(detail.payExpireTime))
        }
    }
    /// a11y-dt r3: the step icon is hidden from VoiceOver, so done / current is spoken as the row value.
    private static let stepDoneKey: LocalizedStringKey = "comp.steps.state.done"
    private static let stepCurrentKey: LocalizedStringKey = "comp.steps.state.current"
    /// Live `buildOrderTimeline`: created, paid, a real first scan, then refund or verification.
    private func timeline(_ detail: OrderLifecycleDetail) -> some View {
        let rows = progressSteps(detail)
        return CYGroupedSectionCard("orderLifecycle.timeline.title") {
            ForEach(rows) { row in
                Label {
                    VStack(alignment: .leading, spacing: 2) {
                        row.title
                            .cyText(.body, weight: .semibold)
                            .foregroundStyle(CYDS.Tone.text)
                        if let time = row.time {
                            Text(verbatim: time)
                                .cyText(.caption).foregroundStyle(CYDS.Tone.text2).monospacedDigit()
                        }
                    }
                    .fixedSize(horizontal: false, vertical: true)
                } icon: {
                    Image(systemName: row.done ? "checkmark.circle.fill" : "circle")
                        .foregroundStyle(row.done ? CYColor.brand : CYDS.Tone.text2)
                        .accessibilityHidden(true)
                }
                .accessibilityElement(children: .combine)
                .accessibilityValue(Text(row.done ? Self.stepDoneKey : Self.stepCurrentKey))
                .accessibilityIdentifier("orderLifecycle.timeline." + row.id)
            }
        }
    }
    @ViewBuilder private func refund(_ detail: OrderLifecycleDetail) -> some View {
        if detail.refundApplication != nil || detail.refundReason != nil || detail.refundDeadline != nil {
            CYGroupedSectionCard("orderLifecycle.refund.title") {
                if let key = liveRefundStatusKey(detail),
                   let payout = TicketExpiryAndOrderStatusRules.payoutSummary(
                    status: detail.refundApplication?.applicationStatus,
                    payoutStatus: detail.refundApplication?.payoutStatus,
                    refundAmount: detail.refundApplication?.amount,
                    applicationPresent: detail.refundApplication != nil
                   ) {
                    LabeledContent("orderLifecycle.refund.status") { Text(key) }
                        .accessibilityIdentifier("orderLifecycle.refund.status")
                    Text(verbatim: c.tr(payout.hint)).cyText(.caption).foregroundStyle(CYDS.Tone.text2)
                }
                OrderLifecycleField(label: "orderLifecycle.refund.reason", value: detail.refundReason)
                OrderLifecycleField(label: "orderLifecycle.refund.deadline", value: civil(detail.refundDeadline) ?? present(detail.refundDeadline))
                if let amount = detail.refundApplication?.amount {
                    LabeledContent("orderLifecycle.refund.amount") {
                        Text(verbatim: OrderProgressMoney.yuan(amount, locale: locale)).monospacedDigit()
                    }
                }
                Text("orderLifecycle.refund.caution").cyText(.caption).foregroundStyle(CYDS.Tone.text2)
            }
        }
    }
    /// Planning audit G-04: refunded / cancelled activity orders link back to the activity's sessions (no rebooking).
    @ViewBuilder private func reorder(_ detail: OrderLifecycleDetail) -> some View {
        // Owner 2026-12-01 (v1 without IAP): "buy again" is a purchase CTA; hidden while payment is closed.
        if ReleaseMoneyWriteSwitch.paymentEnabled, let activityID = detail.reorderActivityID, let destination = orderActivityDestination {
            CYGroupedSectionCard {
                NavigationLink { destination(activityID) } label: {
                    HStack {
                        Label("mpr3.order.reorder.open", systemImage: "calendar.badge.plus")
                            .foregroundStyle(CYDS.Tone.text)
                        Spacer(minLength: 8)
                        Image(systemName: "chevron.right").cyText(.caption, weight: .semibold).foregroundStyle(CYDS.Tone.text3)
                            .accessibilityHidden(true)
                    }
                    .frame(minHeight: CYDS.Size.touch)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("orderLifecycle.reorder")
                Text("mpr3.order.reorder.footer")
                    .cyText(.caption)
                    .foregroundStyle(CYDS.Tone.text2)
            }
        }
    }
    private func actions(_ detail: OrderLifecycleDetail) -> some View {
        CYGroupedSectionCard("orderLifecycle.actions") {
            let reviewable = OrderLifecycleCoordinator.detailActions(detail: detail)
            ForEach(reviewable, id: \.self) { action in
                if action != reviewable.first {
                    Button { model.prepare(action, orderID: id) } label: {
                        Text(LocalizedStringKey("orderLifecycle.review." + action.rawValue)).frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.cy(.secondary))
                    .accessibilityIdentifier("orderLifecycle.review." + action.rawValue)
                    .disabled(coordinator.isAttemptBlocking(action, orderID: detail.id))
                }
            }
            if let attempt = coordinator.attempt(orderID: detail.id) {
                switch attempt {
                case .submitted: ProgressView("orderLifecycle.attempt.submitted")
                case .outcomeUnknown: Text("orderLifecycle.attempt.unknown").accessibilityIdentifier("orderLifecycle.attempt.unknown")
                case .acknowledged:
                    Text("orderLifecycle.production.acknowledged")
                    if let message = coordinator.serverMessage { Text(verbatim: message) }
                case .paymentObserved(_, let observation):
                    Text(LocalizedStringKey("orderLifecycle.payment." + observation.rawValue))
                case .responseReceived(_, let observation):
                    // MP cancellation-feedback.js: the server sentence, else the refresh hint; never raw status codes.
                    Group {
                        if let sentence = OrderCancellationFeedback.serverSentence(coordinator.serverMessage, observation: observation) {
                            Text(verbatim: sentence)
                        } else {
                            Text(LocalizedStringKey(OrderCancellationFeedback.fallbackKey))
                        }
                    }
                    .accessibilityIdentifier("orderLifecycle.attempt.received")
                }
            }
        }
    }

    /// Hero pill word. Under-review refunds say 退款审核中; every other state keeps its catalog word.
    private func statusKey(_ detail: OrderLifecycleDetail) -> LocalizedStringKey {
        let state = detail.summary().state
        if state == .refunding {
            let payout = detail.refundApplication?.payoutStatus
            if detail.refundApplication?.applicationStatus == 0, payout != 2, payout != 3 {
                return "profile.orderParity.refundApplication.review"
            }
        }
        return LocalizedStringKey("orderLifecycle.state." + state.rawValue)
    }

    /// State-card title. Only the refund, after-sales, and free-signup titles the live card still prints.
    private func noticeTitleKey(_ detail: OrderLifecycleDetail) -> LocalizedStringKey? {
        let state = detail.summary().state
        if detail.payableAmount == .zero, (state == .notStarted || state == .inProgress) {
            return "profile.orderParity.notice.free"
        }
        switch state {
        case .refunding: return "profile.orderParity.notice.refunding"
        case .refunded: return "profile.orderParity.notice.refunded"
        case .manualRefund: return "profile.orderParity.notice.manualRefund"
        default: return nil
        }
    }

    /// `orderHint` from scene-member-order-detail, using only facts this detail carries.
    private func statusSub(_ detail: OrderLifecycleDetail) -> Text? {
        let summary = detail.summary()
        let state = summary.state
        if state == .pendingPayment, let shown = civil(detail.payExpireTime) {
            return Text(verbatim: locale.pick("请在 \(shown) 前完成支付", "Pay by \(shown)"))
        }
        if state == .refunding || state == .refunded {
            if let reason = summary.serverReason, !reason.isEmpty { return Text(verbatim: c.tr(reason)) }
            return refundProgressSentence(summary.explanationKey)
        }
        if state == .manualRefund {
            if let reason = summary.serverReason, !reason.isEmpty { return Text(verbatim: c.tr(reason)) }
            return Text("profile.orderParity.timeline.manualDefault")
        }
        if state == .completed {
            if detail.verificationStatus == 1 {
                return Text(verbatim: locale.pick("本次订单已核销", "This order has been redeemed"))
            }
            if detail.ownerType == 1 { return Text("playx.routeNotice.ended") }
            return Text(verbatim: locale.pick("本次活动已结束", "This event has ended"))
        }
        if detail.registrationStatus == 2, detail.paymentStatus == 2 { return nil }
        if detail.registrationStatus == 1 || detail.paymentStatus == 0 || detail.paymentStatus == 1 {
            return Text(verbatim: locale.pick("请完成支付后使用票夹", "Finish payment before using your tickets"))
        }
        if detail.registrationStatus == 2, detail.paymentStatus == nil {
            return Text(verbatim: locale.pick("支付结果待确认，请刷新订单后查看票夹", "Payment is still confirming. Refresh the order, then open your tickets"))
        }
        if state == .cancelled || state == .expired {
            return Text(verbatim: locale.pick("订单已关闭，如有疑问请联系客服", "This order is closed. Contact support if you need help"))
        }
        if let reason = summary.serverReason, !reason.isEmpty { return Text(verbatim: c.tr(reason)) }
        return Text(LocalizedStringKey(summary.explanationKey))
    }

    private func refundProgressSentence(_ key: String) -> Text {
        if key.hasSuffix("refundAccepted") {
            return Text(verbatim: locale.pick(
                "微信已受理原路退款，到账以微信退款通知为准",
                "WeChat accepted the refund. Arrival follows the WeChat refund notice"))
        }
        if key.hasSuffix("refundUpdating") {
            return Text(verbatim: locale.pick(
                "退款进度更新中，请以微信退款通知为准",
                "Refund progress is updating. Follow the WeChat refund notice"))
        }
        return Text(LocalizedStringKey(key))
    }

    /// Live `payoutSummary` text: 退款成功 / 退款审核中 / 正在退款. A zero or rejected application has no status word.
    private func liveRefundStatusKey(_ detail: OrderLifecycleDetail) -> LocalizedStringKey? {
        guard let application = detail.refundApplication else { return nil }
        let payout = application.payoutStatus
        if payout == 1 || payout == 4 { return "orderLifecycle.state.refunded" }
        if payout == 2 || payout == 3 { return "orderLifecycle.state.refunding" }
        if let amount = application.amount, !(amount > 0) { return nil }
        if application.applicationStatus == 2 { return nil }
        if application.applicationStatus == 0 { return "profile.orderParity.refundApplication.review" }
        return "orderLifecycle.state.refunding"
    }

    private func amountFigure(_ amount: Decimal?) -> some View {
        let figure = OrderProgressMoney.yuan(amount, locale: locale)
        return VStack(alignment: .leading, spacing: 2) {
            Text("orderLifecycle.amount").cyText(.meta).foregroundStyle(CYDS.Tone.text2)
            Text(verbatim: figure)
                .cyText(.dataXL)
                .foregroundStyle(CYDS.Tone.text)
                .monospacedDigit()
                .privacySensitive()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("orderLifecycle.amount")
    }

    private func civil(_ raw: String?) -> String? {
        guard let shown = OrderLifecycleTime.display(raw, locale: locale), !shown.isEmpty else { return nil }
        return shown
    }

    private func progressSteps(_ detail: OrderLifecycleDetail) -> [OrderProgressStep] {
        let state = detail.summary().state
        func step(_ id: String, _ title: Text, _ raw: String?, _ done: Bool) -> OrderProgressStep {
            OrderProgressStep(id: id, title: title, time: civil(raw), done: done)
        }
        let created = step("created", Text("orderLifecycle.timeline.created"), detail.createTime, true)
        let paid = detail.paymentStatus == 2 || state == .refunding || state == .refunded
        if !paid {
            if state == .cancelled {
                return [created, step("cancelled", Text("orderLifecycle.timeline.cancelled"), nil, true)]
            }
            return [created, step("payment", Text("orderLifecycle.timeline.awaitingPayment"), nil, false)]
        }
        let paidTitle: Text = detail.payableAmount == .zero
            ? Text("profile.orderParity.timeline.free")
            : Text("motion2.pay.done")
        var rows = [created, step("paid", paidTitle, detail.paymentTime, true)]
        if civil(detail.firstSuccessfulScanAt) != nil {
            let scanTitle: Text = OrderInAppRepayPolicy.isSelfPlayPass(detail.purchaseKind)
                ? Text("play.prep.start")
                : Text("profile.orderParity.timeline.firstScan")
            rows.append(step("first_scan", scanTitle, detail.firstSuccessfulScanAt, true))
        }
        if state == .refunding || state == .refunded {
            let refundTime = present(detail.refundApplication?.payoutTime) ?? present(detail.refundApplication?.updateTime)
            let finished = state == .refunded
            let title: Text = finished ? Text("orderLifecycle.state.refunded") : Text("orderLifecycle.state.refunding")
            rows.append(step("refund", title, refundTime, finished))
            return rows
        }
        let verified = detail.verificationStatus == 1
        if OrderInAppRepayPolicy.isSelfPlayPass(detail.purchaseKind), !verified, state != .manualRefund {
            return rows
        }
        let verificationTitle: Text
        if verified {
            verificationTitle = Text("orderLifecycle.timeline.verified")
        } else if state == .manualRefund {
            verificationTitle = Text("profile.orderParity.timeline.notVerified")
        } else if detail.productType == 1 {
            verificationTitle = Text(verbatim: locale.pick("到集合点开场", "Start at the meeting point"))
        } else {
            verificationTitle = Text("profile.orderParity.timeline.awaitingStore")
        }
        rows.append(step("verification", verificationTitle, verified ? detail.verificationTime : nil, verified))
        if state == .manualRefund {
            let settled = detail.manualRefundCaseStatus == "NO_REFUND"
                || detail.manualRefundCaseStatus == "MANUAL_REFUND_EVIDENCE_VERIFIED"
            let title: Text
            if let reason = present(detail.refundReason) {
                title = Text(verbatim: c.tr(reason))
            } else {
                title = Text("profile.orderParity.timeline.manualDefault")
            }
            rows.append(step("manualRefund", title, nil, settled))
        }
        return rows
    }

    private func present(_ raw: String?) -> String? {
        guard let raw else { return nil }
        let text = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        return text.isEmpty ? nil : text
    }
}

/// One 订单进度 row. `done` is the filled step; the last open step is current. Empty times stay off the row.
private struct OrderProgressStep: Identifiable {
    let id: String
    let title: Text
    let time: String?
    let done: Bool
}

/// `utils/wxs/money.wxs` `amount`: empty is ¥0; whole yuan has no fraction; one decimal otherwise;
/// two decimals only when the hundredths are non-zero. Chinese paints that string; other languages keep
/// `LocaleDisplay.money` (two decimals), as `AmountLabel` did.
private enum OrderProgressMoney {
    static func yuan(_ value: Decimal?, locale: Locale) -> String {
        let yuan = LocaleDisplay.currencySymbol(locale: locale)
        guard let value, !value.isNaN else {
            return LocaleDisplay.isChinese(locale) ? yuan + "0" : LocaleDisplay.money(0, locale: locale)
        }
        if !LocaleDisplay.isChinese(locale) { return LocaleDisplay.money(value, locale: locale) }
        let negative = value < 0
        let magnitude = negative ? -value : value
        var cents = Decimal()
        var scaled = magnitude * 100
        NSDecimalRound(&cents, &scaled, 0, .plain)
        let n = NSDecimalNumber(decimal: cents).int64Value
        if n == 0 { return yuan + "0" }
        let body: String
        if n % 100 == 0 {
            body = String(n / 100)
        } else if n % 10 == 0 {
            body = "\(n / 100).\((n % 100) / 10)"
        } else {
            body = String(format: "%lld.%02lld", n / 100, n % 100)
        }
        return yuan + (negative ? "-" : "") + body
    }
}

struct OrderLifecycleField: View {
    let label: LocalizedStringKey
    let value: String?
    @Environment(\.dynamicTypeSize) private var size
    var body: some View {
        if let value, !value.isEmpty {
            if size.isAccessibilitySize {
                VStack(alignment: .leading, spacing: 4) { Text(label).foregroundStyle(.secondary); Text(verbatim: value) }
                    .fixedSize(horizontal: false, vertical: true)
            } else { LabeledContent(label) { Text(verbatim: value).fixedSize(horizontal: false, vertical: true) } }
        }
    }
}

@MainActor private struct OrderLifecycleReviewView: View {
    @Environment(\.locale) private var locale
    let review: OrderLifecycleReview
    let canSimulate: Bool
    let canDispatch: Bool
    let confirm: () -> Void
    let close: () -> Void
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: CYDS.Space.x4) {
                    CYGroupedSectionCard {
                        VStack(spacing: 12) {
                            Image(systemName: review.action == .payment ? "creditcard" : review.action == .refund ? "arrow.uturn.backward.circle" : "xmark.circle")
                                .font(.largeTitle).foregroundStyle(.tint).accessibilityHidden(true)
                            Text(LocalizedStringKey("orderLifecycle.question." + review.action.rawValue))
                                .cyText(.sectionTitle, weight: .semibold).multilineTextAlignment(.center)
                                .foregroundStyle(CYDS.Tone.text)
                                .fixedSize(horizontal: false, vertical: true).accessibilityAddTraits(.isHeader)
                            if review.action != .payment {
                                Text("orderLifecycle.refund.caution").cyText(.caption).foregroundStyle(CYDS.Tone.text2)
                                    .multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
                            }
                        }
                        .frame(maxWidth: .infinity).padding(.vertical, 8)
                    }
                    CYGroupedSectionCard {
                        OrderLifecycleField(label: "orderLifecycle.number", value: review.detail.registrationNumber)
                        LabeledContent("orderLifecycle.amount") {
                            Text(verbatim: OrderProgressMoney.yuan(review.detail.payableAmount, locale: locale)).monospacedDigit()
                        }
                        if review.action != .payment, let refund = review.detail.cancelRefundAmount {
                            // MP order-refund-amount.js `cancelConfirmDeadline`: the server's amount for this cancellation.
                            LabeledContent("orderLifecycle.refund.returnAmount") {
                                Text(verbatim: OrderProgressMoney.yuan(refund, locale: locale)).monospacedDigit()
                            }
                            .accessibilityIdentifier("orderLifecycle.refund.returnAmount")
                        }
                        OrderLifecycleField(label: "orderLifecycle.refund.reason", value: review.detail.refundReason)
                        OrderLifecycleField(label: "orderLifecycle.refund.deadline", value: review.detail.refundDeadline)
                    }
                    VStack(spacing: CYDS.Space.x3) {
                        if canDispatch {
                            if review.action == .payment {
                                Button(action: confirm) {
                                    Text(LocalizedStringKey("orderLifecycle.production.confirm." + review.action.rawValue)).frame(maxWidth: .infinity)
                                }
                                .buttonStyle(.cy(.primary))
                                .accessibilityIdentifier("orderLifecycle.review.confirmProduction")
                            } else {
                                Button(role: .destructive, action: confirm) {
                                    Text(LocalizedStringKey("orderLifecycle.production.confirm." + review.action.rawValue)).frame(maxWidth: .infinity)
                                }
                                .buttonStyle(.cy(.destructive))
                                .accessibilityIdentifier("orderLifecycle.review.confirmProduction")
                            }
                        } else if canSimulate && review.action != .payment {
                            Button(role: .destructive, action: confirm) {
                                Text("orderLifecycle.review.simulate").frame(maxWidth: .infinity)
                            }
                            .buttonStyle(.cy(.destructive))
                            .accessibilityIdentifier("orderLifecycle.review.confirmFixture")
                        } else {
                            Button("orderLifecycle.review.disabled", action: {})
                                .buttonStyle(.cy(.secondary))
                                .disabled(true)
                                .accessibilityIdentifier("orderLifecycle.review.disabled")
                        }
                    }
                    .padding(.horizontal, CYDS.Space.pageX)
                }
                .padding(.vertical, CYDS.Space.x4)
            }
            .background(CYDS.Tone.bg)
            .cyPlainPlayer()
            .appNavigationTitle(key: "orderLifecycle.question." + review.action.rawValue)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("orderLifecycle.review.close", action: close).accessibilityIdentifier("orderLifecycle.review.close") } }
            .accessibilityIdentifier("orderLifecycle.review.sheet")
        }
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
        .cyDomainScreen(.player)
    }
}

/// fix/1128-cn-pay P1-4: the pinned detail action is prominent unless the order's Pay button is on screen.
private struct OrderLifecyclePinnedStyle: ViewModifier {
    let prominent: Bool
    @ViewBuilder func body(content: Content) -> some View {
        if prominent {
            content.buttonStyle(.cy(.primary))
        } else {
            content.buttonStyle(.cy(.secondary))
        }
    }
}
