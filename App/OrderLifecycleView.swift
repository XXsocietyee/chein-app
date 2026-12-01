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

/// Haptic transitions for a cancel / refund attempt: only an outcome that follows this screen's own submit counts, so
/// an attempt restored on appearance (nil to acknowledged / unknown) stays silent.
private enum OrderLifecycleAttemptHaptic {
    private static func wasSubmitted(_ state: OrderLifecycleAttemptState?) -> Bool {
        if case .some(.submitted) = state { return true }
        return false
    }
    static func acknowledged(_ old: OrderLifecycleAttemptState?, _ new: OrderLifecycleAttemptState?) -> Bool {
        if case .some(.acknowledged) = new { return wasSubmitted(old) }
        return false
    }
    static func outcomeUnknown(_ old: OrderLifecycleAttemptState?, _ new: OrderLifecycleAttemptState?) -> Bool {
        if case .some(.outcomeUnknown) = new { return wasSubmitted(old) }
        return false
    }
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
        List {
            if coordinator.isOfflineExample { Text("orderLifecycle.offline").font(.footnote).foregroundStyle(.secondary).accessibilityIdentifier("orderLifecycle.offline") }
            if let issue = coordinator.issue, coordinator.accountID != nil, !showsLoadFailureState(issue) {
                Section {
                    Label {
                        if let serverMessage = coordinator.serverMessage, !serverMessage.isEmpty { Text(verbatim: serverMessage) }
                        else if issue == .reconsentRequired { Text("orderLifecycle.reconsent.message") }
                        else { Text(LocalizedStringKey("orderLifecycle.issue." + issue.rawValue)) }
                    } icon: { Image(systemName: "exclamationmark.triangle") }
                        .fixedSize(horizontal: false, vertical: true).accessibilityIdentifier("orderLifecycle.issue")
                    if issue == .reconsentRequired {
                        Button("orderLifecycle.reconsent.agree") { Task { await model.agreeToSignupNotice(orderID: id) } }
                            .accessibilityIdentifier("orderLifecycle.reconsent")
                    }
                    if let row = RequestReferenceRow(pathFragment: "/api/registration/") { row }
                }
            }
            if coordinator.accountID == nil {
                // mp-states r3 (MP scene-member-order-detail wxml:12-13): 订单暂不可查看 · why · 登录.
                signedOutState.listRowBackground(Color.clear)
            } else if coordinator.isLoading {
                CYSkeleton(variant: .detail, label: "orderLifecycle.loading")
                    .accessibilityIdentifier("orderLifecycle.loading").listRowBackground(Color.clear)
            }
            else if let detail = coordinator.detail, detail.id == id {
                acceptedDetail(detail)
            } else if let issue = coordinator.issue, showsLoadFailureState(issue) {
                // mp-states r3 (MP scene-member-order-detail wxml:11): cy-empty title = load error · 重试 inside.
                loadFailureState(issue).listRowBackground(Color.clear)
            } else if coordinator.issue == nil {
                // No accepted detail and no issue: unknown, never an empty order or a zero amount.
                Text(verbatim: OrderInfoPageModel.unknownMark).font(.title3).foregroundStyle(.secondary)
                    .accessibilityLabel(Text("orderLifecycle.amount"))
                    .accessibilityValue(Text("activity.priceUnknown"))
                    .accessibilityIdentifier(OrderInfoPageModel.unknownIdentifier)
            }
            Section {
                OrderDeliverySection(delivery: coordinator.detail?.id == id ? coordinator.detail?.delivery : nil)
                OrderPaymentReturnSection(loading: coordinator.isLoading,
                                           payment: coordinator.detail?.id == id ? coordinator.detail?.paymentStatus : nil,
                                           registration: coordinator.detail?.id == id ? coordinator.detail?.registrationStatus : nil,
                                           channels: coordinator.detail?.id == id ? coordinator.detail?.paymentChannels : nil)
                OrderPartialRefundSection(settlement: coordinator.detail?.id == id ? coordinator.detail?.settlement : nil)
            }
            Section {} footer: { Text("orderLifecycle.production.caution") } // native restyle r1: explanatory copy in a footer
        }
        .listStyle(.insetGrouped)
        .cyDomainScreen(.player)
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
        .cyHaptic(.success, trigger: coordinator.attempt(orderID: id), where: OrderLifecycleAttemptHaptic.acknowledged)
        // A payment hand-off also parks the attempt as unknown while the provider sheet is open: that is not a warning.
        .cyHaptic(.warning, trigger: coordinator.paymentReturn == nil ? coordinator.attempt(orderID: id) : nil, where: OrderLifecycleAttemptHaptic.outcomeUnknown)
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
            .controlSize(.large)
            .disabled(coordinator.isAttemptBlocking(action, orderID: detail.id))
            .accessibilityIdentifier("orderLifecycle.review." + action.rawValue)
            .padding(.horizontal)
            .padding(.vertical, CYSpacing.sm)
            .background(.bar)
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
            if detail.summary().state == .pendingPayment, detail.id > 0 {
                // Gap #9: the same "Pay with" choice as the sheet (OrderRepaySection). fix/1128-cn-pay P1-2: a
                // server-confirmed paid read reloads this order detail.
                OrderRepaySection(detail: detail, consented: coordinator.issue != .reconsentRequired,
                                  onSettled: { reloadAfterPayment(detail.id) }, onPaid: { reloadAfterPayment(detail.id) })
            }
            timeline(detail)
            refund(detail)
            reorder(detail)
            actions(detail)
            Section {
                NavigationLink { OrderPassPreviewView(orderID: id, coordinator: coordinator) } label: {
                    Label("orderLifecycle.pass.title", systemImage: "ticket")
                }.accessibilityIdentifier("orderLifecycle.pass.open")
            }
            if detail.teamOpen, let ownerID = detail.ownerID, let makeTeam = orderTeamCreate {
                Section {
                    if detail.teamStartedNow {
                        Text("orderDetail.team.started")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                            .accessibilityIdentifier("orderLifecycle.teamStarted")
                    }
                    NavigationLink { makeTeam(ownerID, detail.id, detail.teamStartedNow) } label: {
                        Label("orderLifecycle.teamOpen", systemImage: "person.3")
                    }
                    .accessibilityIdentifier("orderLifecycle.teamOpen")
                }
            }
    }

    private func summary(_ detail: OrderLifecycleDetail) -> some View {
        let state = detail.summary()
        let fulfillment = FourShopCompensationPolicy.evaluateSoldContractFulfillment(
            registrationStatus: detail.registrationStatus,
            paymentStatus: detail.paymentStatus,
            verificationStatus: detail.verificationStatus
        )
        return Section {
            VStack(alignment: .leading, spacing: CYSpacing.md) {
                OrderStatusChip(title: LocalizedStringKey("orderLifecycle.state." + state.state.rawValue), systemImage: "ticket", emphasized: true)
                    .accessibilityIdentifier("orderLifecycle.state")
                HStack(alignment: .center, spacing: CYSpacing.md) {
                    if !typeSize.isAccessibilitySize { OrderCoverTile(systemImage: "ticket", size: 64, seed: detail.title ?? "", fallback: MPAsset.EmptyState.iconTicketEmpty) }
                    Group {
                        if let title = detail.title, !title.isEmpty { Text(verbatim: title) }
                        else { Text("orderLifecycle.untitled") }
                    }
                    .font(.title3.weight(.semibold))
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
                }
                Group {
                    if let reason = state.serverReason { Text(verbatim: reason) }
                    else { Text(LocalizedStringKey(state.explanationKey)) }
                }
                .font(.subheadline).foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
                if let notice = fulfillment.fulfillmentNotice {
                    Text(verbatim: c.tr(notice)).font(.footnote).foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                // Revolut hero: unknown amount is an em dash, never 0.
                OrderAmountHero(label: "orderLifecycle.amount", amount: detail.payableAmount, currencyCode: detail.currency)
            }.padding(.vertical, CYSpacing.xs)
                .alignmentGuide(.listRowSeparatorLeading) { $0[.leading] }
            OrderLifecycleField(label: "orderLifecycle.number", value: detail.registrationNumber)
            OrderLifecycleField(label: "orderLifecycle.ticket", value: detail.ticketName)
        }
    }
    private func payment(_ detail: OrderLifecycleDetail) -> some View {
        let observation = OrderPaymentObservation(payment: detail.paymentStatus, registration: detail.registrationStatus)
        return Section("orderLifecycle.payment.title") {
            Text(LocalizedStringKey("orderLifecycle.payment." + observation.rawValue))
                .accessibilityIdentifier("orderLifecycle.payment.observation")
            if let explanation = UnknownPaymentState.explanation(payment: detail.paymentStatus, registration: detail.registrationStatus) {
                Text(verbatim: explanation).accessibilityIdentifier("orderLifecycle.payment.unknown")
            }
            Text("orderLifecycle.payment.caution").font(.footnote).foregroundStyle(.secondary)
            OrderLifecycleField(label: "orderLifecycle.payment.deadline", value: detail.payExpireTime)
        }
    }
    /// a11y-dt r3: the step icon is hidden from VoiceOver, so done / not yet is spoken as the row value.
    private static let stepDoneKey: LocalizedStringKey = "comp.steps.state.done"
    private static let stepPendingKey: LocalizedStringKey = "comp.steps.state.todo"
    private func timeline(_ detail: OrderLifecycleDetail) -> some View {
        let rows = detail.timeline()
        return Section("orderLifecycle.timeline.title") {
            // Native r2: one list row per step, a tinted SF Symbol for done / pending (no drawn rail).
            ForEach(rows, id: \.id) { row in
                Label {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(LocalizedStringKey(row.labelKey))
                            .foregroundStyle(row.done ? Color.primary : Color.secondary)
                        // A completed step with no server time is an em dash (OrderInfoPageModel.snapshot rule).
                        if let time = row.time {
                            Text(verbatim: LocaleDisplay.civil(time, locale: locale))
                                .font(.footnote).foregroundStyle(.secondary).monospacedDigit()
                        } else if row.done {
                            Text(verbatim: OrderInfoPageModel.unknownMark)
                                .font(.footnote).foregroundStyle(.secondary)
                                .accessibilityLabel(Text("topic.countUnknown"))
                        }
                    }
                    .fixedSize(horizontal: false, vertical: true)
                } icon: {
                    Image(systemName: row.done ? "checkmark.circle.fill" : "circle")
                        .foregroundStyle(row.done ? CYColor.brand : Color.secondary)
                        .accessibilityHidden(true)
                }
                .accessibilityElement(children: .combine)
                .accessibilityValue(Text(row.done ? Self.stepDoneKey : Self.stepPendingKey))
                .accessibilityIdentifier("orderLifecycle.timeline." + row.id)
            }
            Text("orderLifecycle.timeline.zone").font(.footnote).foregroundStyle(.secondary)
        }
    }
    @ViewBuilder private func refund(_ detail: OrderLifecycleDetail) -> some View {
        if detail.refundApplication != nil || detail.refundReason != nil || detail.refundDeadline != nil {
            Section("orderLifecycle.refund.title") {
                if let payout = TicketExpiryAndOrderStatusRules.payoutSummary(
                    status: detail.refundApplication?.applicationStatus,
                    payoutStatus: detail.refundApplication?.payoutStatus,
                    refundAmount: detail.refundApplication?.amount,
                    applicationPresent: detail.refundApplication != nil
                ) {
                    LabeledContent("orderLifecycle.refund.status") {
                        Text(verbatim: c.tr(payout.label))
                    }
                    Text(verbatim: c.tr(payout.hint)).font(.footnote).foregroundStyle(.secondary)
                }
                OrderLifecycleField(label: "orderLifecycle.refund.reason", value: detail.refundReason)
                OrderLifecycleField(label: "orderLifecycle.refund.deadline", value: detail.refundDeadline)
                if let amount = detail.refundApplication?.amount { LabeledContent("orderLifecycle.refund.amount") { AmountLabel(amount: amount) } }
                Text("orderLifecycle.refund.caution").font(.footnote).foregroundStyle(.secondary)
            }
        }
    }
    /// Planning audit G-04: refunded / cancelled activity orders link back to the activity's sessions (no rebooking).
    @ViewBuilder private func reorder(_ detail: OrderLifecycleDetail) -> some View {
        if let activityID = detail.reorderActivityID, let destination = orderActivityDestination {
            Section {
                NavigationLink { destination(activityID) } label: {
                    Label("mpr3.order.reorder.open", systemImage: "calendar.badge.plus")
                }
                .accessibilityIdentifier("orderLifecycle.reorder")
            } footer: { Text("mpr3.order.reorder.footer") }
        }
    }
    private func actions(_ detail: OrderLifecycleDetail) -> some View {
        Section("orderLifecycle.actions") {
            let reviewable = OrderLifecycleCoordinator.detailActions(detail: detail)
            ForEach(reviewable, id: \.self) { action in
                if action != reviewable.first {
                    Button { model.prepare(action, orderID: id) } label: { Text(LocalizedStringKey("orderLifecycle.review." + action.rawValue)) }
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
}

struct OrderLifecycleField: View {
    let label: LocalizedStringKey
    let value: String?
    @Environment(\.dynamicTypeSize) private var size
    var body: some View {
        if let value, !value.isEmpty {
            if size.isAccessibilitySize {
                VStack(alignment: .leading, spacing: CYSpacing.xs) { Text(label).foregroundStyle(.secondary); Text(verbatim: value) }
                    .fixedSize(horizontal: false, vertical: true)
            } else { LabeledContent(label) { Text(verbatim: value).fixedSize(horizontal: false, vertical: true) } }
        }
    }
}

@MainActor private struct OrderLifecycleReviewView: View {
    let review: OrderLifecycleReview
    let canSimulate: Bool
    let canDispatch: Bool
    let confirm: () -> Void
    let close: () -> Void
    var body: some View {
        NavigationStack {
            List {
                Section {
                    VStack(spacing: CYSpacing.md) {
                        Image(systemName: review.action == .payment ? "creditcard" : review.action == .refund ? "arrow.uturn.backward.circle" : "xmark.circle")
                            .font(.largeTitle).foregroundStyle(.tint).accessibilityHidden(true)
                        Text(LocalizedStringKey("orderLifecycle.question." + review.action.rawValue))
                            .font(.title3.weight(.semibold)).multilineTextAlignment(.center)
                            .fixedSize(horizontal: false, vertical: true).accessibilityAddTraits(.isHeader)
                        if review.action != .payment {
                            Text("orderLifecycle.refund.caution").font(.footnote).foregroundStyle(.secondary)
                                .multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    .frame(maxWidth: .infinity).padding(.vertical, CYSpacing.sm)
                }
                Section {
                    OrderLifecycleField(label: "orderLifecycle.number", value: review.detail.registrationNumber)
                    LabeledContent("orderLifecycle.amount") { AmountLabel(amount: review.detail.payableAmount) }
                    if review.action != .payment, let refund = review.detail.cancelRefundAmount {
                        // MP order-refund-amount.js `cancelConfirmDeadline`: the server's amount for this cancellation.
                        LabeledContent("orderLifecycle.refund.returnAmount") { AmountLabel(amount: refund) }
                            .accessibilityIdentifier("orderLifecycle.refund.returnAmount")
                    }
                    OrderLifecycleField(label: "orderLifecycle.refund.reason", value: review.detail.refundReason)
                    OrderLifecycleField(label: "orderLifecycle.refund.deadline", value: review.detail.refundDeadline)
                }
                Section {
                    if canDispatch {
                        if review.action == .payment {
                            Button(action: confirm) {
                                Text(LocalizedStringKey("orderLifecycle.production.confirm." + review.action.rawValue)).frame(maxWidth: .infinity)
                            }
                                .buttonStyle(.borderedProminent).controlSize(.large)
                                .listRowInsets(EdgeInsets())
                                .listRowBackground(Color.clear)
                                .accessibilityIdentifier("orderLifecycle.review.confirmProduction")
                        } else {
                            Button(role: .destructive, action: confirm) {
                                Text(LocalizedStringKey("orderLifecycle.production.confirm." + review.action.rawValue)).frame(maxWidth: .infinity)
                            }
                                .buttonStyle(.borderedProminent).tint(.red).controlSize(.large)
                                .listRowInsets(EdgeInsets())
                                .listRowBackground(Color.clear)
                                .accessibilityIdentifier("orderLifecycle.review.confirmProduction")
                        }
                    } else if canSimulate && review.action != .payment {
                        Button(role: .destructive, action: confirm) {
                            Text("orderLifecycle.review.simulate").frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.borderedProminent).tint(.red).controlSize(.large)
                        .listRowInsets(EdgeInsets())
                        .listRowBackground(Color.clear)
                        .accessibilityIdentifier("orderLifecycle.review.confirmFixture")
                    } else {
                        Button("orderLifecycle.review.disabled", action: {}).disabled(true).accessibilityIdentifier("orderLifecycle.review.disabled")
                    }
                }
            }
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
            content.buttonStyle(.borderedProminent)
        } else {
            content.buttonStyle(.bordered)
        }
    }
}
