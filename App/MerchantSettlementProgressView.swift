import SwiftUI
import UIKit

/// The write dependency is injected in tests; no test touches the real clipboard.
@MainActor final class MerchantSettlementVoucherCopyModel: ObservableObject {
    @Published private(set) var busy = false
    @Published private(set) var messageKey: String?
    @Published private(set) var intentID = UUID()

    func invalidate() { intentID = UUID(); busy = false; messageKey = nil }

    func copy(_ displayed: MerchantSettlementProgress, intent: UUID, reader: any MerchantBusinessReading,
              currentSnapshot: () -> MerchantBusinessSnapshot?, write: (String) -> Void) async {
        guard intent == intentID, !busy, !Task.isCancelled else { return }
        let ticket = intentID
        messageKey = nil
        guard let scope = reader.scope, reader.isConfigured,
              let baseline = currentSnapshot(),
              Self.matches(baseline, displayed: displayed), displayed.voucherForCopy != nil else {
            messageKey = "merchant.settlementProgress.copyUnavailable"; return
        }
        let authorization = reader.authorizationGeneration
        busy = true
        defer { if intentID == ticket { busy = false } }
        do {
            // snapshot performs fresh access/me and the existing owned detail read.
            let latest = try await reader.snapshot(.batch(.init(displayed.batchID)))
            guard intentID == ticket, !Task.isCancelled,
                  reader.isConfigured, reader.scope == scope, reader.authorizationGeneration == authorization,
                  currentSnapshot() == baseline, latest.access == baseline.access,
                  Self.matches(latest, displayed: displayed),
                  let voucher = displayed.voucherForCopy else { throw MerchantBusinessFailure.stale }
            // No await between the final identity/intent checks and local write.
            write(voucher)
            messageKey = "merchant.settlementProgress.copied"
        } catch {
            guard intentID == ticket, !Task.isCancelled else { return }
            messageKey = "merchant.settlementProgress.copyUnavailable"
        }
    }
    private static func matches(_ snapshot: MerchantBusinessSnapshot, displayed: MerchantSettlementProgress) -> Bool {
        guard snapshot.access.allows("merchant:finance:read"),
              case .batch(let id) = snapshot.document.query, id.rawValue == displayed.batchID,
              let row = snapshot.document.rows.first(where: { $0.kind == .batch }),
              let value = try? MerchantSettlementProgress(record: row) else { return false }
        return value == displayed
    }
}

/// Hosted in the current authorized detail row. No independent navigation cache.
@MainActor struct MerchantSettlementProgressView: View {
    let progress: MerchantSettlementProgress
    let reader: any MerchantBusinessReading
    let currentSnapshot: () -> MerchantBusinessSnapshot?
    /// pp5 (ledger/batch-detail/index.wxml): the hero card carries 打款凭证 · 复制 and the 打款进度 card carries the
    /// timeline, so the batch detail mounts one part in each place. `.all` keeps the original stacked card.
    enum Parts { case all, steps, voucher }
    var parts: Parts = .all
    @StateObject private var copyModel = MerchantSettlementVoucherCopyModel()
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.locale) private var locale

    var body: some View {
        let displayedIntent = copyModel.intentID
        VStack(alignment: .leading, spacing: CYSpacing.md) {
            if parts == .all {
                Text(LocalizedStringKey(progress.paymentKey)).cyText(.cardTitle).foregroundStyle(CYColor.textPrimary)
                    .accessibilityIdentifier("merchant.settlementProgress.status")
                Text(LocalizedStringKey(progress.invoiceKey)).cyText(.meta).foregroundStyle(CYColor.textSecondary)
                if progress.amount.raw == nil {
                    Text("merchant.settlementProgress.amountUnknown").cyText(.meta).foregroundStyle(CYColor.textSecondary)
                }
            }
            if parts != .voucher, !progress.steps.isEmpty {
                // vf 12-11 (batch-detail/index.wxml:41-50): with `.steps` the host list puts 打款进度 above the card.
                if parts == .all {
                    Text("merchant.settlementProgress.title").cyText(.cardTitle).foregroundStyle(CYColor.textPrimary)
                        .accessibilityAddTraits(.isHeader)
                }
                // vf 12-11 `.fin-tl`: 40 rpx between steps, a 16 rpx dot (done = solid, now = success ring, todo = subtle
                // ring), a 32 rpx 600 label (todo 500 placeholder) and the real event time; the state is spoken only.
                VStack(alignment: .leading, spacing: MerchantMP.rpx(40)) {
                    ForEach(progress.steps) { step in
                        HStack(alignment: .top, spacing: MerchantMP.rpx(20)) {
                            stepDot(step.state)
                                .padding(.top, MerchantMP.rpx(10))
                                .accessibilityHidden(true)
                            VStack(alignment: .leading, spacing: MerchantMP.rpx(8)) {
                                Text(LocalizedStringKey("merchant.settlementProgress.step." + step.id))
                                    .cyText(.cardTitle, weight: step.state == .pending ? .medium : .semibold)
                                    .foregroundStyle(step.state == .pending ? MerchantMP.Palette.placeholder : MerchantMP.Palette.text)
                                if let time = step.timestamp {
                                    MerchantSettlementTimestampText(raw: time)
                                        .cyText(.meta)
                                        .monospacedDigit()
                                        .foregroundStyle(MerchantMP.Palette.text2)
                                }
                            }
                            Spacer(minLength: 0)
                        }.fixedSize(horizontal: false, vertical: true)
                            .accessibilityElement(children: .combine)
                            .accessibilityValue(Text(LocalizedStringKey("merchant.settlementProgress.stepState." + step.state.rawValue)))
                            .accessibilityIdentifier("merchant.settlementProgress.step." + step.id)
                    }
                }
            }
            if parts != .steps, let voucher = progress.voucherForCopy {
                // MC8-08-2 (batch-detail/index.wxml:17): 打款凭证 {payVoucherNo} is visible, with the copy action on it.
                // vf 12-11 (`.fin-kv.ledger-detail-action`): one 88 rpx key-value row "打款凭证 … {no} · 复制"; tapping copies.
                VStack(alignment: .leading, spacing: 0) {
                    Button {
                        Task { await copyModel.copy(progress, intent: displayedIntent, reader: reader, currentSnapshot: currentSnapshot, write: Self.writeLocally) }
                    } label: {
                        HStack(alignment: .firstTextBaseline, spacing: MerchantMP.rpx(16)) {
                            Text("merchantR8.batch.voucherLabel").foregroundStyle(MerchantMP.Palette.text2)
                            Spacer(minLength: MerchantMP.rpx(16))
                            Text(verbatim: voucher).monospacedDigit().foregroundStyle(MerchantMP.Palette.text)
                            Text("vfMerchant.batch.copySuffix").foregroundStyle(MerchantMP.Palette.text)
                        }
                        .cyText(.meta)
                        .frame(minHeight: MerchantMP.Metric.buttonHeight)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .frame(minHeight: 44)
                    .accessibilityLabel(Text("merchant.settlementProgress.copyVoucher"))
                    .accessibilityValue(Text(verbatim: voucher))
                    .disabled(copyModel.busy || scenePhase != .active)
                    .accessibilityIdentifier("merchant.settlementProgress.copyVoucher")
                    if copyModel.busy { ProgressView("merchant.settlementProgress.checking").cyText(.meta) }
                }
                .accessibilityElement(children: .contain)
                .accessibilityIdentifier("merchant.settlementProgress.voucher")
            }
            if let key = copyModel.messageKey {
                Text(LocalizedStringKey(key)).cyText(.meta).foregroundStyle(CYColor.textSecondary)
                    .accessibilityIdentifier("merchant.settlementProgress.copyStatus")
            }
        }
        .onChange(of: copyModel.messageKey) { _, key in announce(key) }
        .onChange(of: progress) { _, _ in copyModel.invalidate() }
        .onChange(of: ObjectIdentifier(reader)) { _, _ in copyModel.invalidate() }
        .onChange(of: reader.scope) { _, _ in copyModel.invalidate() }
        .onChange(of: reader.authorizationGeneration) { _, _ in copyModel.invalidate() }
        .onChange(of: reader.isConfigured) { _, _ in copyModel.invalidate() }
        .onChange(of: scenePhase) { _, _ in copyModel.invalidate() }
        .onDisappear { copyModel.invalidate() }
    }
    private func announce(_ key: String?) {
        guard let key else { return }
        let message = appLocalized(String.LocalizationValue(stringLiteral: key), locale: locale)
        AccessibilityNotification.Announcement(message).post()
    }
    private static func writeLocally(_ text: String) {
        UIPasteboard.general.setItems([["public.utf8-plain-text": text]], options: [.localOnly: true, .expirationDate: Date().addingTimeInterval(120)])
    }
    /// vf 12-11 `.fin-tl__step::before`: done = solid primary text, current = success ring, paused = warning ring,
    /// pending = subtle ring, all on a white 16 rpx dot with a 3 rpx ring.
    private func stepDot(_ state: MerchantSettlementProgress.StepState) -> some View {
        let size = MerchantMP.rpx(16)
        let ring: Color
        switch state {
        case .done: ring = MerchantMP.Palette.text
        case .current: ring = MerchantMP.Palette.success
        case .paused: ring = MerchantMP.Palette.warning
        case .pending: ring = MerchantMP.Palette.border
        }
        return Circle()
            .fill(state == .done ? MerchantMP.Palette.text : MerchantMP.Palette.surface)
            .overlay(Circle().strokeBorder(ring, lineWidth: MerchantMP.rpx(3)))
            .frame(width: size, height: size)
    }
}

/// Shared by the batch field and timeline so neither retains bare Beijing text.
/// Re-render the same instant on phone-zone changes; this is not a deadline.
struct MerchantSettlementTimestampText: View {
    let raw: String?
    @State private var phoneTimeZone = TimeZone.current
    var body: some View {
        Group {
            if let date = MerchantSettlementProgress.paymentTimestamp(raw) {
                Text(verbatim: MerchantAftercareTime.event(date, phoneTimeZone: phoneTimeZone))
            } else {
                Text("merchant.settlementProgress.timeUnknown").foregroundStyle(CYColor.textTertiary)
            }
        }
        .onAppear { phoneTimeZone = .current }
        .onReceive(NotificationCenter.default.publisher(for: .NSSystemTimeZoneDidChange)) { _ in
            phoneTimeZone = .current
        }
    }
}
