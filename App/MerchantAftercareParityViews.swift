import SwiftUI

/// Source pages/merchant/aftercare/index.wxml list row: title, "HH:mm · status", takeover tag,
/// activity line and right-aligned amount (muted "amount to be confirmed" when unknown).
struct MerchantAftercareRowLabel: View {
    let row: MerchantAftercareParity.ListRow
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    /// MP `.acl-status--*`: warning / success colour the status word, neutral stays text-secondary.
    private var toneColor: Color {
        switch row.tone { case .warning: return MerchantMP.Palette.warning; case .success: return MerchantMP.Palette.success; case .danger: return MerchantMP.Palette.danger; case .neutral: return MerchantMP.Palette.text3 }
    }
    var body: some View {
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: CYSpacing.sm))
            : AnyLayout(HStackLayout(alignment: .firstTextBaseline))
        let metadataLayout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: CYSpacing.xs))
            : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: CYSpacing.xs))
        // vf 12-11 (aftercare/index.wxml .fin-row.acl-row): 88 rpx subtle finance avatar, 32 rpx 600 title, 24 rpx
        // "HH:mm · 状态" line, 22 rpx activity, 32 rpx 600 amount on the right (muted placeholder when unknown).
        HStack(alignment: .center, spacing: MerchantMP.rpx(20)) {
            if !dynamicTypeSize.isAccessibilitySize {
                Image(systemName: "yensign")
                    .cyText(.bodyCompact, weight: .semibold)
                    .foregroundStyle(MerchantMP.Palette.text)
                    .frame(width: MerchantMP.Metric.buttonHeight, height: MerchantMP.Metric.buttonHeight)
                    .background(MerchantMP.Palette.subtle, in: Circle())
                    .accessibilityHidden(true)
            }
            layout {
                VStack(alignment: .leading, spacing: MerchantMP.rpx(8)) {
                    Text(verbatim: row.isManualCase ? MerchantOpsCopy.text("merchantOps.aftercare.manualCase.title") + " " + row.title : row.title)
                        .cyText(.cardTitle).foregroundStyle(MerchantMP.Palette.text)
                    metadataLayout {
                        if let time = row.timeText { Text(verbatim: time + " ·").monospacedDigit().foregroundStyle(MerchantMP.Palette.text3) }
                        Text(verbatim: MerchantOpsCopy.text(row.statusKey)).foregroundStyle(toneColor)
                        if row.isTakenOver { Text(verbatim: "· " + MerchantOpsCopy.text("merchantOps.aftercare.takenOver")).foregroundStyle(MerchantMP.Palette.text3) }
                    }.cyText(.meta)
                    if let activity = row.activityTitle { Text(verbatim: activity).cyText(.caption, weight: .regular).foregroundStyle(MerchantMP.Palette.text3) }
                }
                if !dynamicTypeSize.isAccessibilitySize { Spacer(minLength: MerchantMP.rpx(16)) }
                if row.isManualCase { EmptyView() }
                else if let amount = row.amountDisplay { Text(verbatim: amount).cyText(.numericBody, weight: .semibold).monospacedDigit().foregroundStyle(MerchantMP.Palette.text) }
                else { Text(verbatim: MerchantOpsCopy.text("merchantOps.aftercare.amountPending")).cyText(.numericBody, weight: .medium).foregroundStyle(MerchantMP.Palette.placeholder) }
            }
        }
        .frame(minHeight: MerchantMP.Metric.buttonHeight)
        .fixedSize(horizontal: false, vertical: true)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("merchantOps.aftercare.row.\(row.id)")
    }
}

/// Day header with an optional total, shown above the first row of each request day.
struct MerchantAftercareDayHeader: View {
    let group: MerchantAftercareParity.DayGroup
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    var body: some View {
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: CYSpacing.xs))
            : AnyLayout(HStackLayout(alignment: .firstTextBaseline))
        // vf 12-11 (.acl-group-head): day label 32 rpx 700 text-title, the total 24 rpx text-secondary on the right.
        layout {
            Text(verbatim: Self.label(group.label)).cyText(.cardTitle, weight: .bold).foregroundStyle(MerchantMP.Palette.text)
            if !dynamicTypeSize.isAccessibilitySize { Spacer(minLength: MerchantMP.rpx(16)) }
            if group.rows.count > 1, let total = group.total {
                Text(verbatim: total).cyText(.meta).monospacedDigit().foregroundStyle(MerchantMP.Palette.text3)
            }
        }.accessibilityIdentifier("merchantOps.aftercare.day.\(group.id)")
    }
    static func label(_ label: MerchantAftercareParity.DayLabel) -> String {
        switch label {
        case .today: return MerchantOpsCopy.text("merchantOps.aftercare.day.today")
        case .yesterday: return MerchantOpsCopy.text("merchantOps.aftercare.day.yesterday")
        case .sameYear(let month, let day): return MerchantOpsCopy.text("merchantOps.aftercare.day.monthDay %lld %lld", month, day)
        case .otherYear(let year, let month, let day): return MerchantOpsCopy.text("merchantOps.aftercare.day.yearMonthDay %lld %lld %lld", year, month, day)
        case .unknown: return MerchantOpsCopy.text("merchantOps.aftercare.day.unknown")
        }
    }
}

/// Source detail/index.js read-only line when the respond pills are hidden.
struct MerchantAftercareReadOnlyNote: View {
    let reason: MerchantAftercareParity.ReadOnlyReason
    var body: some View {
        Text(verbatim: MerchantOpsCopy.text(reason == .roleViewOnly ? "merchantOps.aftercare.readOnly.role" : "merchantOps.aftercare.readOnly.closed"))
            .cyText(.meta).foregroundStyle(MerchantMP.Palette.text3).accessibilityIdentifier("merchantOps.aftercare.readOnly")
    }
}

/// Source pages/merchant/aftercare/detail (recordType=MANUAL_CASE): a read-only 人工退款工单 with the platform's
/// status, 工单编号, amount, and a two-step timeline. No merchant decision (the platform handles the refund).
struct MerchantManualCaseDetailView: View {
    let row: MerchantAftercareParity.ListRow
    var loadDetail: (() async throws -> MerchantAftercareManualDetail)? = nil
    @State private var loadedCase: MerchantAftercareManualDetail?
    private var completed: Bool { row.tone == .neutral }
    private var caseID: Int? {
        let digits = row.title.filter(\.isNumber)
        guard let id = Int(digits), id > 0 else { return nil }
        return id
    }
    var body: some View {
        List {
            Section {
                VStack(alignment: .leading, spacing: MerchantMP.rpx(16)) {
                    Text(verbatim: MerchantOpsCopy.text("merchantOps.aftercare.manualCase.title") + " " + row.title)
                        .cyText(.cardTitle).foregroundStyle(MerchantMP.Palette.text)
                    CYStatusChip(verbatim: MerchantOpsCopy.text(row.statusKey), tone: completed ? .neutral : .warning)
                    Text(verbatim: MerchantOpsCopy.text("merchantOps.aftercare.manualCase.note"))
                        .cyText(.meta).foregroundStyle(MerchantMP.Palette.text3)
                }
                .padding(.vertical, MerchantMP.rpx(8))
                if let loadedCase {
                    LabeledContent {
                        Text(verbatim: loadedCase.numberText)
                    } label: {
                        Text(verbatim: MerchantOpsCopy.text("merchantOps.aftercare.manualCase.number"))
                    }
                    LabeledContent {
                        Text(verbatim: loadedCase.amountText ?? MerchantOpsCopy.text("merchantOps.aftercare.amountPending"))
                    } label: {
                        Text(verbatim: MerchantOpsCopy.text("merchantOps.aftercare.manualCase.amount"))
                    }
                }
                if let activity = row.activityTitle {
                    LabeledContent { Text(verbatim: activity) } label: { Text(verbatim: MerchantOpsCopy.text("merchantOps.aftercare.manualCase.activity")) }
                        .cyText(.body)
                }
            }
            Section {
                timelineNode(title: MerchantOpsCopy.text("merchantOps.aftercare.manualCase.requested"),
                             time: [row.dayKey, row.timeText].compactMap { $0 }.joined(separator: " "), done: true)
                timelineNode(title: MerchantOpsCopy.text(row.statusKey), time: nil, done: completed)
            } header: { Text(verbatim: MerchantOpsCopy.text("merchantOps.aftercare.manualCase.progress")) }
            // MC8-17-2: the same 联系平台客服 row on a manual refund case.
            MerchantAftercareSupportSection()
        }
        .listRowSeparatorTint(MerchantMP.Palette.border)
        // vf 12-11: the same flat merchant page (bg-page canvas, white cards) as aftercare/detail; set inside the
        // domain screen so its own page fill sits under this one.
        .merchantMPPage()
        .navigationTitle(Text(verbatim: MerchantOpsCopy.text("merchantOps.aftercare.manualCase.title")))
        .navigationBarTitleDisplayMode(.inline)
        .cyDomainScreen(.merchant)
        .accessibilityIdentifier("merchantOps.aftercare.manualCase.\(row.id)")
        .task { await loadCase() }
    }
    private func loadCase() async {
        guard let loadDetail, let caseID else { return }
        loadedCase = try? await loadDetail()
        if loadedCase?.id != caseID { loadedCase = nil }
    }
    private func timelineNode(title: String, time: String?, done: Bool) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: CYSpacing.md) {
            Image(systemName: done ? "checkmark.circle.fill" : "clock")
                .foregroundStyle(done ? MerchantMP.Palette.success : MerchantMP.Palette.warning)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: CYSpacing.xs) {
                Text(verbatim: title).cyText(.bodyCompact, weight: .semibold).foregroundStyle(MerchantMP.Palette.text)
                if let time, !time.isEmpty { Text(verbatim: time).cyText(.caption, weight: .regular).monospacedDigit().foregroundStyle(MerchantMP.Palette.text2) }
            }
        }
        .accessibilityElement(children: .combine)
    }
}

/// MC8-17-2: MP `cy-cell title="联系平台客服" description="退款审核与款项问题由平台处理" open-type="contact"`.
struct MerchantAftercareSupportSection: View {
    var body: some View {
        Section {
            NavigationLink { ParticipationSupportView() } label: {
                // vf 12-11 (cy-cell in .fin-card.ac-help): 28 rpx title, 24 rpx text-tertiary description, 96 rpx row.
                VStack(alignment: .leading, spacing: MerchantMP.rpx(8)) {
                    Text("merchantR8.aftercare.contactSupport").cyText(.bodyCompact).foregroundStyle(MerchantMP.Palette.text)
                    Text(verbatim: MerchantOpsCopy.text("merchantOps.aftercare.help")).cyText(.meta).foregroundStyle(MerchantMP.Palette.text3)
                }
                .frame(minHeight: MerchantMP.Metric.cellMinHeight, alignment: .leading)
            }
            .accessibilityIdentifier("merchantOps.aftercare.help")
            .merchantMPListRow()
        }
        .listSectionSpacing(.compact)
    }
}
