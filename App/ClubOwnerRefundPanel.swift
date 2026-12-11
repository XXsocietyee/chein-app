import SwiftUI

private struct ClubOwnerRefundCoordinatorKey: EnvironmentKey {
    static let defaultValue: ClubOwnerRefundCoordinator? = nil
}
extension EnvironmentValues {
    var clubOwnerRefundCoordinator: ClubOwnerRefundCoordinator? {
        get { self[ClubOwnerRefundCoordinatorKey.self] }
        set { self[ClubOwnerRefundCoordinatorKey.self] = newValue }
    }
}
@MainActor struct ClubOwnerRefundPanel: View {
    let target: ClubOwnerRefundTarget
    let identity: ClubReadIdentity?
    let sourceCanRefund: Bool
    let onReadback: () -> Void
    @Environment(\.clubOwnerRefundCoordinator) private var coordinator
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.locale) private var locale
    @State private var review: ClubOwnerRefundReview?
    @State private var failure: ClubOwnerRefundFailure?
    @State private var ownerID = UUID()
    private var status: ClubOwnerRefundStatus { coordinator?.state(target) ?? .init() }
    private var model: ClubOwnerRefundPanelModel {
        ClubOwnerRefundPanelModel(status: status, sourceCanRefund: sourceCanRefund, coordinatorAvailable: coordinator != nil,
            identityMatches: coordinator != nil && coordinator?.identity == identity, canDispatch: coordinator?.canDispatch == true)
    }
    var body: some View {
        if model.isVisible {
            // CLB-r10-nat-checkin-02 (MP checkin-detail refund): system text styles; the review is a
            // NavigationStack { List } sheet with toolbar cancel / destructive confirm. Refund stays money-gated.
            // vf 12-11 (MP checkin-detail wxss:69 `.ckd-refund` margin-top space-3): 24 rpx between the inline error and the button.
            VStack(alignment: .leading, spacing: CYDS.Space.x3) {
                // MP checkin-detail wxml:79-88: the footer is the button 清退并退款 / 正在退款…, not a 清退退款 heading.
                if let coordinator, coordinator.identity == identity {
                    // mp-club K50 (MP checkin-detail wxml:80-83): an unconfirmed refund is titled 退款结果待确认,
                    // a refund that was not sent 退款没有完成; the phase sentence stays under it.
                    if status.phase == .outcomeUnknown {
                        Text("club.refund.unknownTitle").font(.subheadline.weight(.semibold))
                            .accessibilityIdentifier("club.refund.unknownTitle")
                    } else if status.phase == .notSent, (failure ?? status.failure) != nil {
                        Text("club.refund.failedTitle").font(.subheadline.weight(.semibold))
                            .accessibilityIdentifier("club.refund.failedTitle")
                    }
                    // pp1 (MP checkin-detail wxml:79-88): before any refund the foot is only the button; the phase
                    // sentence appears once a refund is under way or needs attention.
                    if status.phase != .idle {
                        Text(LocalizedStringKey("club.refund.phase." + status.phase.rawValue))
                            .cyText(.meta)
                            .foregroundStyle(CYDS.Tone.text2)
                            .fixedSize(horizontal: false, vertical: true)
                            .accessibilityIdentifier("club.refund.phase")
                    }
                    if status.inFlight { refundingProgress }
                    if let receipt = status.receipt { receiptRows(receipt) }
                    if model.showsNoReplayNote {
                        Text("club.refund.noReplay").font(.subheadline)
                    }
                    if status.readbackUnavailable { Text("club.refund.readbackUnavailable").accessibilityIdentifier("club.refund.readbackUnavailable") }
                    if let failure = failure ?? status.failure {
                        Text(LocalizedStringKey(failure.localizationKey)).foregroundStyle(.secondary)
                        if let message = failure.message { fact("club.refund.serverMessage", message) }
                    }
                    if model.showsReviewButton {
                        Button { Task { await prepare(coordinator) } } label: {
                            Text(verbatim: status.inFlight
                                 ? ChannelCopy.text("正在退款…", "Refunding…", locale: locale)
                                 : appLocalized("club.refund.review", locale: locale))
                        }
                        // pp1 (MP `.ckd-refund`, danger fill 52 pt capsule): the destructive capsule; the spinner keeps
                        // its place while the refund is in flight (MP 正在退款…).
                        .buttonStyle(.cy(.destructive, busy: status.inFlight))
                        .disabled(!model.reviewEnabled || status.inFlight)
                        .accessibilityIdentifier("club.refund.review")
                    }
                    if model.showsReadbackButton {
                        Button("club.refund.readback") {
                            Task { await coordinator.reconcile(target); if coordinator.identity == identity { onReadback() } }
                        }.buttonStyle(.cy(.secondary)).disabled(status.inFlight).accessibilityIdentifier("club.refund.readback")
                    }
                    if !coordinator.canDispatch { Text("club.refund.disabled").font(.subheadline).accessibilityIdentifier("club.refund.disabled") }
                } else { Text("club.refund.disabled").font(.subheadline) }
            }
            .accessibilityIdentifier("club.refund.panel")
            .cySheet(item: $review, onDismiss: cancelPending) { pending in
                NavigationStack {
                    List {
                        // danger-actions `club.enroll.refund`: title 取消「{name}」的报名？, one consequence, confirm 退款并清退, cancel 取消.
                        Section {
                            Text(verbatim: refundConfirmBody(pending))
                                .font(.subheadline)
                        }

                        if coordinator?.canDispatchOffline == true {
                            Section { Label("club.refund.synthetic", systemImage: "info.circle") }
                        } else if coordinator?.canDispatch != true {
                            Section { Label("club.refund.disabled", systemImage: "lock").foregroundStyle(.secondary) }
                        }

                        if status.inFlight {
                            Section {
                                refundingProgress
                                    .frame(maxWidth: .infinity)
                            }
                        }
                    }
                    .socialLiquidCanvas()
                    .navigationTitle(Text(verbatim: refundConfirmTitle(pending)))
                    .navigationBarTitleDisplayMode(.inline)
                    .toolbar {
                        ToolbarItem(placement: .cancellationAction) {
                            Button("club.refund.cancel") {
                                coordinator?.cancel(pending)
                                review = nil
                            }
                            .disabled(status.inFlight)
                            .accessibilityIdentifier("club.refund.cancel")
                        }
                        ToolbarItem(placement: .confirmationAction) {
                            Button("club.refund.confirm", role: .destructive) {
                                guard let coordinator else { return }
                                Task {
                                    await coordinator.confirm(pending)
                                    review = nil
                                    if coordinator.identity == identity { onReadback() }
                                }
                            }
                            .foregroundStyle(CYColor.dangerText)
                            .disabled(!model.confirmEnabled)
                            .accessibilityIdentifier("club.refund.confirm")
                        }
                    }
                }
                .cySheet()
                .interactiveDismissDisabled(status.inFlight)
            }
            .onChange(of: identity) { _, _ in coordinator?.leave(ownerID: ownerID); review = nil; failure = nil }
            .onDisappear { coordinator?.leave(ownerID: ownerID) }
            .onChange(of: scenePhase) { _, phase in
                if phase != .active { coordinator?.leave(ownerID: ownerID); review = nil; failure = nil }
            }
        }
    }
    private var refundingProgress: some View {
        ProgressView { Text(verbatim: ChannelCopy.text("正在退款…", "Refunding…", locale: locale)) }
    }
    private func refundConfirmTitle(_ pending: ClubOwnerRefundReview) -> String {
        let name = trimmed(pending.evidence.displayName) ?? ChannelCopy.text("该玩家", "this player", locale: locale)
        return ChannelCopy.text("取消「\(name)」的报名？", "Cancel \(name)'s registration?", locale: locale)
    }
    private func refundConfirmBody(_ pending: ClubOwnerRefundReview) -> String {
        let amount = trimmed(pending.evidence.paidAmountText) ?? ChannelCopy.text("实付金额", "the amount paid", locale: locale)
        return ChannelCopy.text("原路退还 \(amount)，对方从本团名册移出。此操作不可撤销。",
                                 "Refund \(amount) the way it was paid and remove them from this roster. This cannot be undone.",
                                 locale: locale)
    }
    private func trimmed(_ value: String?) -> String? {
        let text = value?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return text.isEmpty ? nil : text
    }
    private func cancelPending() { coordinator?.leave(ownerID: ownerID) }
    private func prepare(_ coordinator: ClubOwnerRefundCoordinator) async {
        failure = nil
        do {
            let pending = try await coordinator.prepare(target, ownerID: ownerID)
            guard coordinator.identity == identity, !Task.isCancelled else { coordinator.cancel(pending); return }
            review = pending
        } catch { if coordinator.identity == identity { failure = error as? ClubOwnerRefundFailure ?? .unknown } }
    }
    private func fact(_ title: LocalizedStringKey, _ value: String?) -> some View {
        LabeledContent(title) { if let value { Text(verbatim: value) } else { Text("club.refund.unknownValue") } }
    }
    private func receiptRows(_ receipt: ClubOwnerRefundReceipt) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            receiptStatus("club.refund.cancellation", value: "club.refund.cancellation." + receipt.cancellation.rawValue)
                .accessibilityIdentifier("club.refund.receipt")
            receiptStatus("club.refund.cash", value: "club.refund.cash." + receipt.cash.rawValue)
                .accessibilityIdentifier("club.refund.cashStatus")
            receiptStatus("club.refund.points", value: "club.refund.points." + receipt.points.rawValue)
                .accessibilityIdentifier("club.refund.pointsStatus")
            if let message = receipt.message { Text(verbatim: message) }
            if receipt.scope == "PARENT_ORDER" { Text("club.refund.parentOrder") }
        }
    }
    private func receiptStatus(_ title: LocalizedStringKey, value: String) -> some View {
        LabeledContent(title) { Text(LocalizedStringKey(value)) }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text(title))
            .accessibilityValue(Text(LocalizedStringKey(value)))
    }

}
