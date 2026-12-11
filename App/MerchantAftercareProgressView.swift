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
        // vf 12-11 (aftercare/detail/index.wxss): Revolut-313 hero on the flat page (no card): the amount is the
        // cy-page-title (58 rpx 800), 来源 · 活动 the 28 rpx text-secondary subtitle, the finance mark an 88 rpx white
        // circle on the right.
        Section {
            HStack(alignment: .top, spacing: MerchantMP.rpx(24)) {
                VStack(alignment: .leading, spacing: MerchantMP.rpx(8)) {
                    if progress.amount.raw != nil {
                        Text(verbatim: progress.amount.yuanDisplay)
                            .cyText(.pageTitle, weight: .heavy)
                            .monospacedDigit()
                            .foregroundStyle(MerchantMP.Palette.text)
                    } else {
                        Text("merchant.business.aftercare")
                            .cyText(.pageTitle, weight: .heavy)
                            .foregroundStyle(MerchantMP.Palette.text)
                    }
                    Text(verbatim: heroSubtitle)
                        .cyText(.bodyCompact)
                        .foregroundStyle(MerchantMP.Palette.text3)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                Image(systemName: "yensign")
                    .cyText(.cardTitle)
                    .foregroundStyle(MerchantMP.Palette.text)
                    .frame(width: MerchantMP.Metric.buttonHeight, height: MerchantMP.Metric.buttonHeight)
                    .background(MerchantMP.Palette.surface, in: Circle())
                    .accessibilityHidden(true)
            }
            .padding(.top, MerchantMP.rpx(48))
            .padding(.bottom, MerchantMP.rpx(16))
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("merchant.business.row.refund.\(progress.refundID)")
            .listRowBackground(Color.clear)
            .listRowSeparator(.hidden)
        }
        .listSectionSpacing(.compact)
        actions
        Section {
            // pq-merchant 12-10 (detail/index.wxml:36-48): the three parallel facts are status badges (cy-badge
            // processingVariant / merchantOpinionVariant / refundedVariant), one row each, not a step bar.
            // vf 12-11: one fin-card (white, 32 rpx radius / padding), key 24 rpx text-secondary left, value right,
            // 64 rpx rows 16 rpx apart, no dividers.
            VStack(spacing: MerchantMP.rpx(16)) {
                kvRow("merchant.aftercareProgress.platform") {
                    CYStatusChip(LocalizedStringKey("merchant.business.state." + progress.processing.rawValue), tone: Self.processingTone(progress.processing))
                }.accessibilityIdentifier("merchant.aftercareProgress.platform")
                kvRow("merchant.aftercareProgress.opinion") {
                    CYStatusChip(LocalizedStringKey("merchant.aftercareProgress.opinion." + progress.opinion.rawValue), tone: Self.opinionTone(progress.opinion))
                }.accessibilityIdentifier("merchant.aftercareProgress.opinion")
                kvRow("merchant.aftercareProgress.funds") {
                    CYStatusChip(LocalizedStringKey("merchant.aftercareProgress.funds." + progress.funds.rawValue), tone: progress.funds == .confirmed ? .success : .neutral)
                }.accessibilityIdentifier("merchant.aftercareProgress.funds")
                // Source status card: an unknown amount is a muted 退款金额 row here instead of the hero title.
                if progress.amount.raw == nil {
                    kvRow("orderLifecycle.refund.amount") {
                        Text("merchant.aftercareProgress.amountUnknown").cyText(.meta).foregroundStyle(MerchantMP.Palette.text3)
                    }
                }
                // Source: tapping the refund number copies it (copyRefundNo); the value is the blue copy link.
                Button {
                    LocalPasteboard.copy(progress.refundNumber ?? "#\(progress.refundID)")
                    AccessibilityNotification.Announcement(appLocalized("localCopy.copied", locale: locale)).post()
                } label: {
                    HStack(spacing: MerchantMP.rpx(24)) {
                        Text("merchant.aftercareProgress.refundNumber")
                            .cyText(.meta)
                            .foregroundStyle(MerchantMP.Palette.text3)
                        Spacer(minLength: MerchantMP.rpx(24))
                        HStack(spacing: MerchantMP.rpx(8)) {
                            Image(systemName: "doc.on.doc").accessibilityHidden(true)
                            Text(verbatim: progress.refundNumber ?? "#\(progress.refundID)").monospacedDigit()
                        }
                        .cyText(.meta)
                        .foregroundStyle(MerchantMP.Palette.info)
                    }
                    .frame(minHeight: MerchantMP.Metric.buttonHeight)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityHint(Text(verbatim: MerchantOpsCopy.text("merchantOps.aftercare.copyRefundNumber")))
                .accessibilityIdentifier("merchantOps.aftercare.copyRefundNumber")
                if let created = progress.createdAt {
                    kvRow("merchant.aftercareProgress.requestedAt") {
                        kvValue(MerchantAftercareTime.event(created, phoneTimeZone: phoneTimeZone))
                    }
                }
                if let takeover = progress.platformTakeoverAt {
                    kvRow("merchant.aftercareProgress.takeover") {
                        kvValue(MerchantAftercareTime.event(takeover, phoneTimeZone: phoneTimeZone))
                    }
                }
                if let deadline = progress.refundDeadline {
                    kvRow("merchant.aftercareProgress.deadlineBeijing") {
                        kvValue(MerchantAftercareTime.deadline(deadline))
                    }
                }
                if progress.policyCode != nil || progress.policyVersion != nil {
                    kvRow("merchant.aftercareProgress.policy") {
                        VStack(alignment: .trailing, spacing: 2) {
                            Text(verbatim: MerchantOpsCopy.text(MerchantAftercareParity.policyKey(progress.policyCode)))
                                .cyText(.meta)
                                .foregroundStyle(MerchantMP.Palette.text)
                                .multilineTextAlignment(.trailing)
                                .accessibilityIdentifier("merchantOps.aftercare.policyText")
                            if let version = progress.policyVersion {
                                Text(verbatim: MerchantOpsCopy.text("merchantOps.aftercare.policyVersion %lld", version))
                                    .cyText(.caption, weight: .regular).foregroundStyle(MerchantMP.Palette.text3)
                            }
                        }
                    }
                }
            }
            .padding(.vertical, MerchantMP.rpx(8))
            .merchantMPListRow()
            .listRowSeparator(.hidden)
        }
        .listSectionSpacing(.compact)
        // pq-merchant 12-10: the MP detail page goes straight from the status card to 申请原因; the RESPONSE_FLOW
        // consequence copy is shown only on the respond confirm step. A merchant opinion still never reads as a
        // refund: 款项结果 above is its own row.
        if let reason = progress.reason {
            // vf 12-11: 申请原因 is the card's own 24 rpx key line, the reason 28 rpx text-title under it (no header).
            Section {
                VStack(alignment: .leading, spacing: MerchantMP.rpx(8)) {
                    Text("merchant.business.field.reason").cyText(.meta).foregroundStyle(MerchantMP.Palette.text3)
                    Text(verbatim: reason).cyText(.bodyCompact).foregroundStyle(MerchantMP.Palette.text)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.vertical, MerchantMP.rpx(8))
                .merchantMPListRow()
            }
            .listSectionSpacing(.compact)
        }
        if let name = progress.customerNickname {
            groupTitle("merchant.aftercareProgress.customer")
            Section {
                kvRow("merchant.business.field.customerNickname") { kvValue(name) }
                    .merchantMPListRow()
            }
            .listSectionSpacing(.compact)
        }
        groupTitle("merchant.aftercareProgress.history")
        Section {
            // pq-merchant 12-10 (view-model.js buildAftercareTimeline): one cy-timeline — every recorded fact is a done
            // node (玩家提交退款申请, merchant responses with actor + note, 商家超时未表态，已转平台客服), then the
            // platform's future nodes below. vf 12-11: the cy-timeline rail (20 rpx status dot + 10 rpx line), neutral
            // text, status colour only on the rail.
            let steps = MerchantAftercareParity.platformSteps(progress.processing)
            VStack(alignment: .leading, spacing: 0) {
                ForEach(progress.events) { event in
                    MerchantAftercareTimelineNode(state: .done, isLast: event.id == progress.events.last?.id && steps.isEmpty) {
                        switch event.kind {
                        case .requested:
                            Text("pqm.aftercare.timeline.requested").cyText(.bodyCompact, weight: .semibold).foregroundStyle(MerchantMP.Palette.text)
                        case .platformTakeover:
                            Text("pqm.aftercare.timeline.takeover").cyText(.bodyCompact, weight: .semibold).foregroundStyle(MerchantMP.Palette.text)
                        case .response(let response):
                            Text(LocalizedStringKey("merchant.aftercareProgress.decision." + response.decision.rawValue))
                                .cyText(.bodyCompact, weight: .semibold).foregroundStyle(MerchantMP.Palette.text)
                            Text(LocalizedStringKey(response.actorKey)).cyText(.caption, weight: .regular).foregroundStyle(MerchantMP.Palette.text2)
                            if let content = response.content {
                                Text(verbatim: content).cyText(.caption, weight: .regular).foregroundStyle(MerchantMP.Palette.text2)
                            }
                            if response.evidence != .none && response.evidence != .notProvided {
                                Text(LocalizedStringKey("merchant.aftercareProgress.evidence." + response.evidence.rawValue))
                                    .cyText(.caption, weight: .regular).foregroundStyle(MerchantMP.Palette.text2)
                            }
                        }
                        if let time = event.occurredAt {
                            Text(verbatim: MerchantAftercareTime.event(time, phoneTimeZone: phoneTimeZone))
                                .cyText(.caption, weight: .regular).monospacedDigit().foregroundStyle(MerchantMP.Palette.text2)
                        }
                    }
                    .accessibilityElement(children: .combine)
                    .accessibilityIdentifier("merchant.aftercareProgress.event." + event.id)
                }
                ForEach(Array(steps.enumerated()), id: \.offset) { index, step in
                    // Source cy-timeline node: state mark, title, then the hint (desc) under it.
                    MerchantAftercareTimelineNode(state: step.state, isLast: index == steps.count - 1) {
                        Text(verbatim: MerchantOpsCopy.text(step.titleKey))
                            .cyText(.bodyCompact, weight: .semibold)
                            .foregroundStyle(step.state == .todo ? MerchantMP.Palette.text2 : MerchantMP.Palette.text)
                        if let hint = step.hintKey {
                            Text(verbatim: MerchantOpsCopy.text(hint)).cyText(.caption, weight: .regular).foregroundStyle(MerchantMP.Palette.text2)
                        }
                        Text(verbatim: MerchantOpsCopy.text("merchantOps.aftercare.stepState." + step.state.rawValue))
                            .cyText(.caption, weight: .regular).foregroundStyle(MerchantMP.Palette.text2)
                    }
                    .accessibilityElement(children: .combine)
                    .accessibilityIdentifier("merchantOps.aftercare.step.\(index)")
                }
            }
            .padding(.vertical, MerchantMP.rpx(8))
            .merchantMPListRow()
        }
        .listSectionSpacing(.compact)
        // MC8-17-2 (aftercare/detail/index.wxml:119-121): 联系平台客服 is a tappable row (MP open-type="contact") that opens
        // the in-app support page; the description stays under the title.
        MerchantAftercareSupportSection()
        .onAppear { phoneTimeZone = .current }
        .onReceive(NotificationCenter.default.publisher(for: .NSSystemTimeZoneDidChange)) { _ in
            phoneTimeZone = .current
        }
    }
    /// MP `.ac-kv`: key 24 rpx text-secondary on the left, value on the right, row at least 64 rpx (`--cy-btn-h-sm`).
    private func kvRow<Value: View>(_ key: LocalizedStringKey, @ViewBuilder value: () -> Value) -> some View {
        HStack(alignment: .center, spacing: MerchantMP.rpx(24)) {
            Text(key).cyText(.meta).foregroundStyle(MerchantMP.Palette.text3)
            Spacer(minLength: MerchantMP.rpx(24))
            value()
        }
        .frame(minHeight: MerchantMP.Metric.smallButtonHeight)
        .accessibilityElement(children: .combine)
    }
    /// MP `.ac-kv-v`: 24 rpx text-title, right-aligned.
    private func kvValue(_ value: String) -> some View {
        Text(verbatim: value)
            .cyText(.meta)
            .monospacedDigit()
            .foregroundStyle(MerchantMP.Palette.text)
            .multilineTextAlignment(.trailing)
    }
    /// MP `.ac-group-title`: 32 rpx 700 text-title above its card, 8 rpx in from the card edge (not a list header).
    private func groupTitle(_ key: LocalizedStringKey) -> some View {
        Section {
            MerchantMPSectionTitle(Text(key))
                .padding(.top, MerchantMP.rpx(24))
                .listRowBackground(Color.clear)
                .listRowSeparator(.hidden)
                .listRowInsets(EdgeInsets(top: 0, leading: MerchantMP.rpx(8), bottom: 0, trailing: MerchantMP.rpx(8)))
        }
        .listSectionSpacing(.compact)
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

/// vf 12-11: one node of the MP `cy-timeline` (pages/merchant/components/cy/timeline): a 20 rpx status dot with a
/// 10 rpx rail line down to the next node, then the copy column (32 rpx below each node but the last).
struct MerchantAftercareTimelineNode<Copy: View>: View {
    let state: MerchantAftercareParity.PlatformStep.State
    let isLast: Bool
    let copy: Copy
    init(state: MerchantAftercareParity.PlatformStep.State, isLast: Bool, @ViewBuilder copy: () -> Copy) {
        self.state = state
        self.isLast = isLast
        self.copy = copy()
    }
    var body: some View {
        HStack(alignment: .top, spacing: MerchantMP.rpx(24)) {
            VStack(spacing: MerchantMP.rpx(8)) {
                Circle()
                    .fill(color)
                    .frame(width: MerchantMP.rpx(20), height: MerchantMP.rpx(20))
                    .padding(.top, MerchantMP.rpx(10))
                if !isLast {
                    RoundedRectangle(cornerRadius: MerchantMP.rpx(5), style: .continuous)
                        .fill(color)
                        .opacity(state == .todo ? 0.38 : 1)
                        .frame(width: MerchantMP.rpx(10))
                        .frame(minHeight: MerchantMP.rpx(24), maxHeight: .infinity)
                }
            }
            .frame(width: MerchantMP.rpx(24))
            .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: MerchantMP.rpx(8)) {
                copy
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.bottom, isLast ? 0 : MerchantMP.rpx(32))
            .fixedSize(horizontal: false, vertical: true)
        }
    }
    /// MP `.cyt__dot--*`: done green, doing blue, rejected red, todo tertiary.
    private var color: Color {
        switch state {
        case .done: return MerchantMP.Palette.success
        case .doing: return MerchantMP.Palette.info
        case .todo: return MerchantMP.Palette.text3
        case .rejected: return MerchantMP.Palette.danger
        }
    }
}
