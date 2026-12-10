import SwiftUI

/// Rendered only inside the current authorized MerchantBusinessPage snapshot.
/// No separate fetch, cached destination, evidence download or mutation is introduced.
/// Order follows pages/merchant/aftercare/detail: hero, decision actions, status card (平台处理, 商家意见, 款项结果,
/// 退款单号, 申请时间, 已转平台客服, 可退截止, 退款政策), 申请原因, 客户, 处理记录 (one timeline), 联系平台客服.
struct MerchantAftercareProgressView<Actions: View>: View {
    let progress: MerchantAftercareProgress
    /// pp4 12-10: the decision pills (or the read-only line) sit right under the hero, as in detail/index.wxml:12-33.
    let actions: Actions
    @State private var phoneTimeZone = TimeZone.current
    @Environment(\.locale) private var locale
    init(progress: MerchantAftercareProgress, @ViewBuilder actions: () -> Actions) {
        self.progress = progress
        self.actions = actions()
    }
    var body: some View {
        Section {
            // Source hero: the amount is the big title (退款售后 while it is unknown), then 来源 · 活动, finance icon trailing.
            HStack(alignment: .top, spacing: CYSpacing.sm) {
                VStack(alignment: .leading, spacing: CYSpacing.xs) {
                    if progress.amount.raw != nil {
                        Text(verbatim: progress.amount.yuanDisplay)
                            .cyText(.data2XL)
                            .monospacedDigit()
                            .foregroundStyle(CYColor.textPrimary)
                    } else {
                        Text("merchant.business.aftercare")
                            .cyText(.dataXL)
                            .foregroundStyle(CYColor.textPrimary)
                    }
                    Text(verbatim: heroSubtitle)
                        .cyText(.meta)
                        .foregroundStyle(CYColor.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: CYSpacing.sm)
                Image(systemName: "yensign.circle")
                    .imageScale(.large)
                    .foregroundStyle(CYColor.textSecondary)
                    .accessibilityHidden(true)
            }
            .padding(.vertical, CYSpacing.xs)
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("merchant.business.row.refund.\(progress.refundID)")
        }
        actions
        Section {
            // pq-merchant 12-10 (detail/index.wxml:36-48): the three parallel facts are status badges (cy-badge
            // processingVariant / merchantOpinionVariant / refundedVariant), one row each, not a step bar.
            LabeledContent("merchant.aftercareProgress.platform") {
                CYStatusChip(LocalizedStringKey("merchant.business.state." + progress.processing.rawValue), tone: Self.processingTone(progress.processing))
            }.accessibilityIdentifier("merchant.aftercareProgress.platform")
            LabeledContent("merchant.aftercareProgress.opinion") {
                CYStatusChip(LocalizedStringKey("merchant.aftercareProgress.opinion." + progress.opinion.rawValue), tone: Self.opinionTone(progress.opinion))
            }.accessibilityIdentifier("merchant.aftercareProgress.opinion")
            LabeledContent("merchant.aftercareProgress.funds") {
                CYStatusChip(LocalizedStringKey("merchant.aftercareProgress.funds." + progress.funds.rawValue), tone: progress.funds == .confirmed ? .success : .neutral)
            }.accessibilityIdentifier("merchant.aftercareProgress.funds")
            // Source status card: an unknown amount is a muted 退款金额 row here instead of the hero title.
            if progress.amount.raw == nil {
                LabeledContent("orderLifecycle.refund.amount") {
                    Text("merchant.aftercareProgress.amountUnknown").foregroundStyle(CYColor.textSecondary)
                }
            }
            // Source: tapping the refund number copies it (copyRefundNo).
            Button {
                LocalPasteboard.copy(progress.refundNumber ?? "#\(progress.refundID)")
                AccessibilityNotification.Announcement(appLocalized("localCopy.copied", locale: locale)).post()
            } label: {
                LabeledContent("merchant.aftercareProgress.refundNumber") {
                    Label {
                        Text(verbatim: progress.refundNumber ?? "#\(progress.refundID)").monospacedDigit()
                    } icon: { Image(systemName: "doc.on.doc") }
                }
            }
            .buttonStyle(.plain)
            .accessibilityHint(Text(verbatim: MerchantOpsCopy.text("merchantOps.aftercare.copyRefundNumber")))
            .accessibilityIdentifier("merchantOps.aftercare.copyRefundNumber")
            if let created = progress.createdAt {
                LabeledContent("merchant.aftercareProgress.requestedAt",
                               value: MerchantAftercareTime.event(created, phoneTimeZone: phoneTimeZone))
            }
            if let takeover = progress.platformTakeoverAt {
                LabeledContent("merchant.aftercareProgress.takeover",
                               value: MerchantAftercareTime.event(takeover, phoneTimeZone: phoneTimeZone))
            }
            if let deadline = progress.refundDeadline {
                LabeledContent("merchant.aftercareProgress.deadlineBeijing", value: MerchantAftercareTime.deadline(deadline))
            }
            if progress.policyCode != nil || progress.policyVersion != nil {
                LabeledContent("merchant.aftercareProgress.policy") {
                    VStack(alignment: .trailing, spacing: 2) {
                        Text(verbatim: MerchantOpsCopy.text(MerchantAftercareParity.policyKey(progress.policyCode)))
                            .multilineTextAlignment(.trailing)
                            .accessibilityIdentifier("merchantOps.aftercare.policyText")
                        if let version = progress.policyVersion {
                            Text(verbatim: MerchantOpsCopy.text("merchantOps.aftercare.policyVersion %lld", version))
                                .cyText(.meta).foregroundStyle(CYColor.textSecondary)
                        }
                    }
                }
            }
        }
        // pq-merchant 12-10: the MP detail page goes straight from the status card to 申请原因; the RESPONSE_FLOW
        // consequence copy is shown only on the respond confirm step. A merchant opinion still never reads as a
        // refund: 款项结果 above is its own row.
        if let reason = progress.reason {
            Section("merchant.business.field.reason") { Text(verbatim: reason).cyText(.body) }
        }
        if let name = progress.customerNickname {
            Section("merchant.aftercareProgress.customer") {
                LabeledContent("merchant.business.field.customerNickname", value: name)
            }
        }
        Section("merchant.aftercareProgress.history") {
            // pq-merchant 12-10 (view-model.js buildAftercareTimeline): one cy-timeline — every recorded fact is a done
            // node (玩家提交退款申请, merchant responses with actor + note, 商家超时未表态，已转平台客服), then the
            // platform's future nodes below.
            ForEach(progress.events) { event in
                HStack(alignment: .firstTextBaseline, spacing: CYSpacing.md) {
                    Image(systemName: Self.stepSymbol(.done))
                        .foregroundStyle(Self.stepColor(.done))
                        .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: CYSpacing.xs) {
                        switch event.kind {
                        case .requested:
                            Text("pqm.aftercare.timeline.requested").cyText(.body).foregroundStyle(CYColor.textPrimary)
                        case .platformTakeover:
                            Text("pqm.aftercare.timeline.takeover").cyText(.body).foregroundStyle(CYColor.textPrimary)
                        case .response(let response):
                            Text(LocalizedStringKey("merchant.aftercareProgress.decision." + response.decision.rawValue))
                                .cyText(.body).foregroundStyle(CYColor.textPrimary)
                            Text(LocalizedStringKey(response.actorKey)).cyText(.meta).foregroundStyle(CYColor.textSecondary)
                            if let content = response.content { Text(verbatim: content).cyText(.body).foregroundStyle(CYColor.textSecondary) }
                            if response.evidence != .none && response.evidence != .notProvided {
                                Text(LocalizedStringKey("merchant.aftercareProgress.evidence." + response.evidence.rawValue))
                                    .cyText(.meta).foregroundStyle(CYColor.textSecondary)
                            }
                        }
                        if let time = event.occurredAt {
                            Text(verbatim: MerchantAftercareTime.event(time, phoneTimeZone: phoneTimeZone))
                                .cyText(.meta).monospacedDigit().foregroundStyle(CYColor.textTertiary)
                        }
                    }
                }
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityElement(children: .combine)
                .accessibilityIdentifier("merchant.aftercareProgress.event." + event.id)
            }
            ForEach(Array(MerchantAftercareParity.platformSteps(progress.processing).enumerated()), id: \.offset) { index, step in
                // Source cy-timeline node: state mark, title, then the hint (desc) under it.
                HStack(alignment: .firstTextBaseline, spacing: CYSpacing.md) {
                    Image(systemName: Self.stepSymbol(step.state))
                        .foregroundStyle(Self.stepColor(step.state))
                        .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: CYSpacing.xs) {
                        Text(verbatim: MerchantOpsCopy.text(step.titleKey)).cyText(.body).foregroundStyle(CYColor.textPrimary)
                        if let hint = step.hintKey {
                            Text(verbatim: MerchantOpsCopy.text(hint)).cyText(.meta).foregroundStyle(CYColor.textSecondary)
                        }
                        Text(verbatim: MerchantOpsCopy.text("merchantOps.aftercare.stepState." + step.state.rawValue))
                            .cyText(.meta).foregroundStyle(CYColor.textTertiary)
                    }
                }
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityElement(children: .combine)
                .accessibilityIdentifier("merchantOps.aftercare.step.\(index)")
            }
        }
        // MC8-17-2 (aftercare/detail/index.wxml:119-121): 联系平台客服 is a tappable row (MP open-type="contact") that opens
        // the in-app support page; the description stays under the title.
        MerchantAftercareSupportSection()
        .onAppear { phoneTimeZone = .current }
        .onReceive(NotificationCenter.default.publisher(for: .NSSystemTimeZoneDidChange)) { _ in
            phoneTimeZone = .current
        }
    }
    /// MP PROCESSING[...].variant.
    private static func processingTone(_ processing: MerchantAftercareProgress.Processing) -> CYStatusTone {
        switch processing {
        case .waiting, .refunding, .manualPending, .manualReview: return .warning
        case .rejected: return .danger
        case .refunded: return .success
        case .unknown: return .neutral
        }
    }
    /// MP OPINIONS[...].variant.
    private static func opinionTone(_ opinion: MerchantAftercareProgress.Opinion) -> CYStatusTone {
        switch opinion {
        case .pending: return .neutral
        case .agree: return .success
        case .reject: return .danger
        }
    }
    private static func stepSymbol(_ state: MerchantAftercareParity.PlatformStep.State) -> String {
        switch state {
        case .done: return "checkmark.circle.fill"
        case .doing: return "clock"
        case .todo: return "circle"
        case .rejected: return "xmark.circle.fill"
        }
    }
    private static func stepColor(_ state: MerchantAftercareParity.PlatformStep.State) -> Color {
        switch state {
        case .done: return CYColor.successText
        case .doing: return CYColor.warningText
        case .todo: return CYColor.textTertiary
        case .rejected: return CYColor.dangerText
        }
    }
    private var heroSubtitle: String {
        let source = MerchantOpsCopy.text(MerchantAftercareParity.sourceKey(progress.sourceType))
        return progress.activityTitle.map { source + " · " + $0 } ?? source
    }
}

extension MerchantAftercareProgressView where Actions == EmptyView {
    init(progress: MerchantAftercareProgress) {
        self.init(progress: progress) { EmptyView() }
    }
}
