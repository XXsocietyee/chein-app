import SwiftUI

/// `PLY-29-4` (Report appeal 6-phase sheet), `MKT-10-1` (Merchant coupon summary tiles),
/// and `MKT-5-3` (Platform-pass cancel/refund owner-gated sheet).

public struct ReportAppealSheetView: View {
    public let phase: ReportAppealSheetPhase
    @Binding public var reason: String
    public var onToConfirm: () -> Void
    public var onBackToForm: () -> Void
    public var onSubmit: () -> Void
    public var onClose: () -> Void

    public init(
        phase: ReportAppealSheetPhase,
        reason: Binding<String>,
        onToConfirm: @escaping () -> Void,
        onBackToForm: @escaping () -> Void,
        onSubmit: @escaping () -> Void,
        onClose: @escaping () -> Void
    ) {
        self.phase = phase
        self._reason = reason
        self.onToConfirm = onToConfirm
        self.onBackToForm = onBackToForm
        self.onSubmit = onSubmit
        self.onClose = onClose
    }

    public var body: some View {
        NavigationStack {
            Form {
                switch phase {
                case .form:
                    Section {
                        TextEditor(text: $reason)
                            .frame(minHeight: 140)
                            .onChange(of: reason) { _, newValue in
                                let clamped = ReportAppealValidator.clamp(newValue)
                                if clamped != newValue { reason = clamped }
                            }
                    } header: {
                        Text("reportAppeal.reasonLabel")
                    } footer: {
                        HStack {
                            Text("reportAppeal.reasonPlaceholder")
                                .cyText(.meta)
                            Spacer()
                            Text("\(reason.count)/\(ReportAppealValidator.maxReasonLength)").accessibilityLabel(Text("a11y.value.characters \(Int(reason.count)) \(Int(ReportAppealValidator.maxReasonLength))"))
                                .cyText(.meta, monospacedDigit: true)
                        }
                    }
                    Section {
                        primaryButton("reportAppeal.next", action: onToConfirm)
                            .disabled(!ReportAppealValidator.isValid(reason))
                    }

                case .confirm:
                    Section {
                        Text("reportAppeal.confirmNotice")
                            .cyText(.bodyCompact)
                        Text(reason)
                            .cyText(.body)
                    }
                    Section {
                        primaryButton("reportAppeal.confirmSubmit", action: onSubmit)
                        Button("reportAppeal.backToEdit", action: onBackToForm)
                            .buttonStyle(.cy(.secondary))
                            .frame(maxWidth: .infinity)
                    }

                case .busy:
                    Section {
                        HStack(spacing: CYSpacing.sm) {
                            ProgressView()
                            Text("reportAppeal.submitting")
                                .cyText(.body)
                        }
                    }

                case .ok(let receiptText):
                    Section {
                        if let receiptText, !receiptText.isEmpty {
                            Text(receiptText).cyText(.bodyCompact)
                        }
                        Text("reportAppeal.okDetail")
                            .cyText(.body)
                        primaryButton("reportAppeal.gotIt", action: onClose) // MP report-detail/index.wxml:81,85 知道了
                    }

                case .fail(let message):
                    // MP report-detail fail sheet: failText and one primary 知道了. No 再试一次.
                    Section {
                        Text(message)
                            .cyText(.body)
                        primaryButton("reportAppeal.gotIt", action: onClose)
                    }

                case .unknown:
                    Section {
                        Text("reportAppeal.unknownNotice")
                            .cyText(.body)
                        primaryButton("reportAppeal.retry", action: onSubmit)
                        Button("reportAppeal.checkLater", action: onClose)
                            .buttonStyle(.cy(.secondary))
                            .frame(maxWidth: .infinity)
                    }
                }
            }
            // Liquid Dark: native grouped rows float on the black canvas with its warm glow.
            .scrollContentBackground(.hidden)
            .cyLiquidCanvas()
            .navigationTitle(sheetTitle)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("action.close", action: onClose)
                }
            }
        }
        .cySheet()
    }

    /// v3 §5: each phase shows exactly one white primary.
    private func primaryButton(_ title: LocalizedStringKey, action: @escaping () -> Void) -> some View {
        Button(title, action: action)
            .buttonStyle(.cy(.primary))
            .frame(maxWidth: .infinity)
    }

    private var sheetTitle: LocalizedStringKey {
        switch phase {
        case .ok: return "reportAppeal.title.ok"
        case .fail: return "reportAppeal.title.fail"
        case .unknown: return "reportAppeal.title.unknown"
        case .form, .confirm, .busy: return "reportAppeal.title.form"
        }
    }
}

public struct MerchantCouponSummaryTilesView: View {
    public let summary: MerchantCouponSummary

    public init(summary: MerchantCouponSummary) {
        self.summary = summary
    }

    public var body: some View {
        HStack(spacing: CYSpacing.sm) {
            statCard(title: "couponSummary.claimed", value: summary.totalClaimed)
            statCard(title: "couponSummary.redeemed", value: summary.totalRedeemed)
        }
    }

    private func statCard(title: LocalizedStringKey, value: Int) -> some View {
        VStack(alignment: .leading, spacing: CYSpacing.xs) {
            Text(title)
                .cyText(.label)
                .foregroundStyle(CYColor.textSecondary)
            Text("\(value)")
                .cyText(.dataXL, monospacedDigit: true)
                .foregroundStyle(CYColor.textPrimary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(CYSpacing.md)
        .background(CYColor.bgSurface)
        .clipShape(RoundedRectangle(cornerRadius: CYRadius.md, style: .continuous))
    }
}

public struct PlatformPassOrderCancelRefundSheetView: View {
    public let kind: PassOrderActionKind
    /// Owner-gated: money writes remain disabled in Release.
    public let writesEnabled: Bool
    @State private var reason = ""
    public var onSubmit: (String) -> Void
    public var onClose: () -> Void

    private let maxLength = 200

    public init(
        kind: PassOrderActionKind,
        writesEnabled: Bool = false,
        onSubmit: @escaping (String) -> Void,
        onClose: @escaping () -> Void
    ) {
        self.kind = kind
        self.writesEnabled = writesEnabled
        self.onSubmit = onSubmit
        self.onClose = onClose
    }

    public var body: some View {
        NavigationStack {
            Form {
                if kind == .refundApply {
                    Section {
                        TextEditor(text: $reason)
                            .frame(minHeight: 100)
                            .onChange(of: reason) { _, newValue in
                                if newValue.count > maxLength {
                                    reason = String(newValue.prefix(maxLength))
                                }
                            }
                    } header: {
                        Text("passOrder.refund.reasonTitle")
                    } footer: {
                        HStack {
                            Spacer()
                            Text("\(reason.count)/\(maxLength)").accessibilityLabel(Text("a11y.value.characters \(Int(reason.count)) \(Int(maxLength))"))
                                .cyText(.meta, monospacedDigit: true)
                        }
                    }
                }
                Section {
                    Button(kind.title, role: .destructive) {
                        onSubmit(reason.trimmingCharacters(in: .whitespacesAndNewlines))
                    }
                    .frame(maxWidth: .infinity)
                    .disabled(!writesEnabled || (kind == .refundApply && reason.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty))
                } footer: {
                    if !writesEnabled {
                        Text("passOrder.actionGated")
                            .cyText(.meta)
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .cyLiquidCanvas()
            .navigationTitle(Text(verbatim: kind.title))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                // v3 §7: the bar's Close, not a hand-drawn ✕.
                ToolbarItem(placement: .cancellationAction) {
                    Button("action.close", action: onClose)
                }
            }
        }
        .cySheet(detents: [.medium])
    }
}
