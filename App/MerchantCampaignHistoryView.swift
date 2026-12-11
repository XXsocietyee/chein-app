import SwiftUI

// MC7-12-2..MC7-12-9 (pages/merchant/crm-campaigns, BL-100): 触达记录 as its own pushed, read-only page.
// - Rows: title, "time · channel · status", 送达 N / M 人 (view-model.js shapeCampaign); footer 仅显示最近 20 条.
// - Pull to refresh keeps the list; a failed refresh only toasts 刷新失败，稍后再试.
// - Row tap opens a sheet titled with the campaign: its own loading / 触达明细加载失败 + 重新加载 states, exactly five
//   counts (名单人数 · 已送达 · 未同意 · 频次受限 · 未送达 = failed + retryable), and 这次触达没有逐人结果 when empty.
// Uses the engagement model's existing `.campaigns` / `.campaign(id)` reads; nothing here creates, dispatches or retries.

enum MerchantCampaignHistoryCopy {
    static func statusKey(_ raw: String?) -> String {
        switch raw?.uppercased() {
        case "READY": return "merchant.campaigns.status.ready"
        case "PROCESSING", "SENDING": return "merchant.campaigns.status.processing"
        case "SUCCESS": return "merchant.campaigns.status.success"
        case "PARTIAL_FAILED": return "merchant.campaigns.status.partialFailed"
        case "NO_ELIGIBLE": return "merchant.campaigns.status.noEligible"
        default: return "merchant.campaigns.status.other"
        }
    }
    static func statusTone(_ raw: String?) -> CYStatusTone {
        switch raw?.uppercased() {
        case "SUCCESS": return .success
        case "PARTIAL_FAILED": return .warning
        default: return .neutral
        }
    }
    static func recipientStatusKey(_ raw: String?) -> String {
        switch raw?.uppercased() {
        case "PENDING": return "merchant.campaigns.recipient.pending"
        case "DELIVERED": return "merchant.campaigns.recipient.delivered"
        case "SKIPPED_NO_CONSENT": return "merchant.campaigns.recipient.noConsent"
        case "SKIPPED_FREQUENCY": return "merchant.campaigns.recipient.frequency"
        case "RETRYABLE_BUSY": return "merchant.campaigns.recipient.retryable"
        case "FAILED": return "merchant.campaigns.recipient.failed"
        default: return "merchant.campaigns.status.other"
        }
    }
    static func recipientTone(_ raw: String?) -> CYStatusTone {
        switch raw?.uppercased() {
        case "DELIVERED": return .success
        case "RETRYABLE_BUSY", "FAILED": return .warning
        default: return .neutral
        }
    }
    static func channelKey(_ channel: MerchantCampaignChannel?) -> String? {
        switch channel {
        case .inApp: return "merchant.campaigns.channel.inApp"
        case .coupon: return "merchant.campaigns.channel.coupon"
        case nil: return nil
        }
    }
    /// "yyyy-MM-dd HH:mm" from the server text (MP formatTime keeps the first 16 characters).
    static func time(_ fields: MerchantBusinessObject, _ key: String) -> String? {
        guard let raw = fields.mbText(key), raw.count >= 16 else { return nil }
        return String(raw.prefix(16))
    }
}

struct MerchantCampaignHistoryView: View {
    @ObservedObject var model: MerchantEngagementViewModel
    @State private var selected: MerchantCampaignTask?
    @State private var toastMessage: String?
    /// A pull on the empty state keeps that state on screen instead of swapping to the skeleton.
    @State private var refreshing = false
    @Environment(\.locale) private var locale

    var body: some View {
        content
            .navigationTitle(Text("merchant.campaigns.title"))
            .navigationBarTitleDisplayMode(.inline)
            .cyDomainScreen(.merchant)
            .cyToast(verbatimMessage: $toastMessage)
            .cySheet(item: $selected) { task in
                MerchantCampaignDetailSheet(model: model, task: task)
                    .presentationDetents([.medium, .large])
                    .presentationDragIndicator(.visible)
            }
    }

    @ViewBuilder private var content: some View {
        if model.campaigns.isEmpty && model.loading && !refreshing {
            // vf 12-11 (MP `cy-skeleton type="list"`): placeholder rows on the page grey, 24 rpx / page-x padding.
            ScrollView {
                CYSkeleton(variant: .row)
                    .padding(.vertical, VFM2.rpx(24)).padding(.horizontal, VFM2.rpx(32))
            }
            .accessibilityIdentifier("merchant.campaigns.loading")
        } else if model.campaigns.isEmpty, let issue = model.issue {
            if issue == MerchantBusinessFailure.denied.key {
                MerchantDeniedState(title: "merchant.campaigns.denied", identifier: "merchant.campaigns.denied")
            } else {
                MerchantLoadFailedState(title: "merchant.campaigns.loadFailed",
                                        message: appLocalized(String.LocalizationValue(issue), locale: locale),
                                        identifier: "merchant.campaigns.failed") { Task { await model.load() } }
            }
        } else if model.campaigns.isEmpty, let access = model.access,
                  !(access.identity.map { $0.allows("merchant:marketing:read") || $0.allows("merchant:marketing:write") } ?? false) {
            // MC8-12-1 (crm-campaigns/index.js:45-66): a grant without marketing read is 当前身份不能查看触达记录,
            // not an empty history.
            MerchantDeniedState(title: "merchant.campaigns.denied", identifier: "merchant.campaigns.denied")
        } else if model.campaigns.isEmpty {
            // MP onPullDownRefresh: the empty state pulls to re-read as well.
            ScrollView {
                CYEmptyState(systemImage: "tray", "merchant.campaigns.empty")
                    .accessibilityIdentifier("merchant.campaigns.empty")
                    .frame(maxWidth: .infinity)
                    .padding(.top, CYDS.Space.x8)
            }
            .refreshable { await refresh() }
        } else {
            // vf 12-11 (MP crm-campaigns wxss:6-12 + merchant-finance `.fin-card` / `.fin-row`): one white card (32 rpx
            // radius and padding) on the page grey with page-x sides, rows 48 rpx apart with no dividers, then the
            // centred caption 仅显示最近 20 条 with 32 rpx above and below.
            ScrollView {
                VStack(spacing: 0) {
                    VStack(alignment: .leading, spacing: VFM2.rpx(48)) {
                        ForEach(model.campaigns) { task in
                            Button { selected = task } label: { row(task) }
                                .buttonStyle(.plain)
                                .accessibilityIdentifier("merchant.campaigns.row.\(task.id)")
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .cyDomainCard(radius: VFM2.rpx(32), padding: VFM2.rpx(32))
                    Text("merchant.campaigns.recentOnly").cyText(.caption).foregroundStyle(CYColor.textSecondary)
                        .multilineTextAlignment(.center).frame(maxWidth: .infinity)
                        .padding(.vertical, VFM2.rpx(32))
                        .accessibilityIdentifier("merchant.campaigns.recentOnly")
                }
                .padding(.horizontal, VFM2.rpx(32)).padding(.bottom, VFM2.rpx(96))
            }
            .refreshable { await refresh() }
        }
    }

    /// MP onPullDownRefresh: re-read quietly; a failure keeps what is shown and only toasts.
    private func refresh() async {
        refreshing = true
        defer { refreshing = false }
        await model.load()
        if model.issue != nil {
            toastMessage = appLocalized("merchant.campaigns.refreshFailed", locale: locale)
        }
    }

    /// vf 12-11 (MP `.fin-row` / `.ccl-row`): an 88 rpx row; title card-title 600 on one line, then "time · channel ·"
    /// in label grey with the status word in its tone colour (no chip), then the caption 送达 N / M 人; the 24 rpx
    /// arrow-right 20 rpx after the text.
    private func row(_ task: MerchantCampaignTask) -> some View {
        let delivered = task.counts["deliveredCount"] ?? 0
        let total = task.counts["recipientCount"] ?? 0
        return HStack(spacing: VFM2.rpx(20)) {
            VStack(alignment: .leading, spacing: VFM2.rpx(8)) {
                Text(verbatim: task.title.flatMap { $0.isEmpty ? nil : $0 } ?? appLocalized("merchant.campaigns.untitled", locale: locale))
                    .cyText(.cardTitle, weight: .semibold)
                    .foregroundStyle(CYColor.textPrimary)
                    .lineLimit(1)
                HStack(spacing: VFM2.rpx(8)) {
                    if let time = MerchantCampaignHistoryCopy.time(task.source, "createTime") {
                        Text(verbatim: time + " ·").monospacedDigit()
                    }
                    if let channel = MerchantCampaignHistoryCopy.channelKey(task.channel) {
                        HStack(spacing: VFM2.rpx(8)) { Text(LocalizedStringKey(channel)); Text(verbatim: "·") }
                    }
                    Text(LocalizedStringKey(MerchantCampaignHistoryCopy.statusKey(task.status)))
                        .foregroundStyle(VFM2.toneColor(MerchantCampaignHistoryCopy.statusTone(task.status)))
                }
                .cyText(.meta)
                .foregroundStyle(CYColor.textSecondary)
                Text("merchant.campaigns.summary \(delivered) \(total)")
                    .cyText(.caption)
                    .foregroundStyle(CYColor.textSecondary)
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            // MP ccl-arrow: every row opens its per-customer results.
            Image(systemName: "arrow.right")
                .font(.caption.weight(.semibold))
                .foregroundStyle(CYColor.textSecondary)
                .accessibilityHidden(true)
        }
        .frame(minHeight: max(VFM2.rpx(88), CYSpacing.minTouchTarget), alignment: .leading)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }
}

private struct MerchantCampaignDetailSheet: View {
    @ObservedObject var model: MerchantEngagementViewModel
    let task: MerchantCampaignTask
    @Environment(\.dismiss) private var dismiss
    @Environment(\.locale) private var locale
    @State private var phase: Phase = .loading
    private enum Phase: Equatable { case loading, failed(String), ready }

    private var detail: MerchantCampaignTask? { model.detail?.id == task.id ? model.detail : nil }

    var body: some View {
        NavigationStack {
            // vf 12-11 (MP crm-campaigns wxss:17-21 `.ccl-detail` / `.ccl-metrics`, wxml:51-82): the sheet body on its
            // own white panel — the five-figure strip (card-title 700 number over a caption label, 16 rpx apart, 24 rpx
            // under it), then the recipients in the same no-divider `.fin-card` rows, or the centred caption line.
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    switch phase {
                    case .loading:
                        CYSkeleton(variant: .row)
                    case .failed(let key):
                        MerchantLoadFailedState(title: "merchant.campaigns.detailFailed",
                                                message: appLocalized(String.LocalizationValue(key), locale: locale),
                                                identifier: "merchant.campaigns.detailFailed") { Task { await load() } }
                    case .ready:
                        if let detail {
                            // MP ccl-metrics: one strip of five figures, number over label.
                            HStack(alignment: .top, spacing: VFM2.rpx(16)) {
                                count("merchant.campaigns.count.recipients", detail.counts["recipientCount"] ?? 0)
                                count("merchant.campaigns.count.delivered", detail.counts["deliveredCount"] ?? 0)
                                count("merchant.campaigns.count.noConsent", detail.counts["noConsentCount"] ?? 0)
                                count("merchant.campaigns.count.frequency", detail.counts["frequencySkippedCount"] ?? 0)
                                count("merchant.campaigns.count.undelivered", (detail.counts["failedCount"] ?? 0) + (detail.counts["retryableCount"] ?? 0))
                            }
                            .padding(.bottom, VFM2.rpx(24))
                            if detail.recipients.isEmpty {
                                Text("merchant.campaigns.noRecipients")
                                    .cyText(.caption).foregroundStyle(CYColor.textSecondary)
                                    .multilineTextAlignment(.center).frame(maxWidth: .infinity)
                                    .padding(.vertical, VFM2.rpx(32))
                                    .accessibilityIdentifier("merchant.campaigns.noRecipients")
                            } else {
                                VStack(alignment: .leading, spacing: VFM2.rpx(48)) {
                                    ForEach(detail.recipients) { recipient in
                                        recipientRow(recipient)
                                    }
                                }
                                .frame(maxWidth: .infinity, alignment: .leading)
                                // MP `.fin-card` is the sheet's own white (merchant `--cy-comp-sheet-bg` = bg-surface):
                                // only its 32 rpx inset shows.
                                .padding(VFM2.rpx(32))
                            }
                        }
                    }
                }
                .padding(.horizontal, VFM2.rpx(32)).padding(.top, VFM2.rpx(16)).padding(.bottom, VFM2.rpx(64))
            }
            .navigationTitle(Text(verbatim: sheetTitle))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("merchant.done") { dismiss() } }
            }
        }
        .task { await load() }
    }

    /// MP `detail ? detail.titleText : '触达明细'` (titleText falls back to 未命名触达).
    private var sheetTitle: String {
        guard let detail else { return appLocalized("merchant.campaigns.detailTitle", locale: locale) }
        return detail.title.flatMap { $0.isEmpty ? nil : $0 } ?? appLocalized("merchant.campaigns.untitled", locale: locale)
    }

    /// MP `.fin-row` without the arrow: name (card-title 600), "deliveredAt ·" + tone status (label), warning reason.
    private func recipientRow(_ recipient: MerchantCampaignRecipient) -> some View {
        let status = recipient.source.mbText("status")
        return VStack(alignment: .leading, spacing: VFM2.rpx(8)) {
            // MP shapeRecipient: a missing nickname reads 客户.
            Text(verbatim: recipient.source.mbText("customerName")
                 ?? appLocalized("merchant.aftercareProgress.customer", locale: locale))
                .cyText(.cardTitle, weight: .semibold).foregroundStyle(CYColor.textPrimary).lineLimit(1)
            HStack(spacing: VFM2.rpx(8)) {
                // MP shapeRecipient timeText = deliveredAt.
                if let time = MerchantCampaignHistoryCopy.time(recipient.source, "deliveredAt") {
                    Text(verbatim: time + " ·").monospacedDigit()
                }
                Text(LocalizedStringKey(MerchantCampaignHistoryCopy.recipientStatusKey(status)))
                    .foregroundStyle(VFM2.toneColor(MerchantCampaignHistoryCopy.recipientTone(status)))
            }
            .cyText(.meta).foregroundStyle(CYColor.textSecondary)
            // MP: the reason shows only for the warning statuses (暂未送达 / 投递失败).
            if MerchantCampaignHistoryCopy.recipientTone(status) == .warning,
               let reason = recipient.source.mbText("failureMessage") {
                Text(verbatim: reason).cyText(.caption).foregroundStyle(CYColor.textSecondary).lineLimit(1)
            }
        }
        .frame(maxWidth: .infinity, minHeight: VFM2.rpx(88), alignment: .leading)
        .accessibilityElement(children: .combine)
    }

    private func count(_ key: LocalizedStringKey, _ value: Int) -> some View {
        VStack(spacing: VFM2.rpx(8)) {
            Text(value, format: .number).cyText(.cardTitle, weight: .bold).monospacedDigit()
                .foregroundStyle(CYColor.textPrimary)
            Text(key).cyText(.caption).foregroundStyle(CYColor.textSecondary)
                .multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
    }

    private func load() async {
        phase = .loading
        let before = model.issue
        await model.loadTask(task.id)
        if detail != nil { phase = .ready }
        else if let issue = model.issue, issue != before || before != nil { phase = .failed(issue) }
        else if !Task.isCancelled { phase = .failed("merchant.business.loadFailed") }
    }
}

/// Standalone host (workbench 更多 › 触达记录): owns its engagement model and reads on appear.
struct MerchantCampaignHistoryHost: View {
    @StateObject private var model: MerchantEngagementViewModel
    init(reader: any MerchantEngagementReading, journal: any MerchantBusinessIntentStore, exports: any MerchantExportRecoveryStoring) {
        _model = StateObject(wrappedValue: MerchantEngagementViewModel(reader: reader, journal: journal, exports: exports))
    }
    var body: some View {
        MerchantCampaignHistoryView(model: model)
            .task { await model.load() }
    }
}

/// vf 12-11: rpx → pt on the 390 pt design width for the crm-campaigns page literals (rpx × 390 / 750), and the MP
/// `.ccl-status--*` tone colours.
private enum VFM2 {
    static func rpx(_ value: CGFloat) -> CGFloat { value * 390 / 750 }
    static func toneColor(_ tone: CYStatusTone) -> Color {
        switch tone {
        case .success: return CYColor.successText
        case .warning: return CYColor.warningText
        case .danger: return CYColor.dangerText
        case .info: return CYColor.infoText
        case .neutral, .rare: return CYColor.textSecondary
        }
    }
}
