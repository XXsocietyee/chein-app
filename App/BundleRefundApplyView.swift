import SwiftUI
#if canImport(QuestifyCore)
import QuestifyCore
#endif

/// Refund apply (IWP-R). Unmounted. The money gate is closed, so this screen does not send a refund.
/// The server route and amount are shown verbatim. There is no per-unit picker.
struct BundleRefundApplyView: View {
    let model: BundleRefundProgressModel
    @State private var idempotencyKey = UUID().uuidString
    @State private var refundReason = ""
    @State private var isSubmitting = false
    @State private var showsConfirmModal = false
    @State private var showsSubmittedCard = false

    private func phrase(_ zh: String, _ en: String) -> String { W8Text.t(zh, en) }

    private var reasonError: String? {
        refundReason.count > 200
            ? phrase("退款说明请控制在 200 字以内", "Keep refund reason under 200 characters")
            : nil
    }

    private var canSubmitRefund: Bool {
        !isSubmitting && reasonError == nil
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: CYDS.Space.x4) {
                summaryCard
                reasonField
                noticeCard
            }
            .padding(.horizontal, CYDS.Space.pageX)
            .padding(.top, CYDS.Space.x3)
            .padding(.bottom, CYDS.Space.x8)
        }
        .scrollDismissesKeyboard(.interactively)
        .background(CYDS.Tone.bg)
        .navigationTitle(Text(verbatim: phrase("退款申请", "Refund request")))
        .navigationBarTitleDisplayMode(.inline)
        .cyTransparentEdgeNav()
        .themeDomain(.player)
        .cyFloatingPrimary {
            if model.canApply {
                Button {
                    guard canSubmitRefund else { return }
                    CYHaptics.selection.play()
                    showsConfirmModal = true
                } label: {
                    Text(verbatim: phrase("提交退款申请", "Submit refund request"))
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.cy(.primary, busy: isSubmitting))
                .disabled(!canSubmitRefund)
                .accessibilityIdentifier("bundleRefund.apply.submit")
            }
        }
        .cyRevolutConfirmModal(
            isPresented: $showsConfirmModal,
            title: phrase("确认提交退款申请？", "Submit refund request?"),
            message: phrase(
                "退回路由：\(Cloud03Copy.shown(model.expectedRoute)) · 报价金额：\(Cloud03Copy.shown(model.expectedAmount))",
                "Route: \(Cloud03Copy.shown(model.expectedRoute)) · Amount: \(Cloud03Copy.shown(model.expectedAmount))"
            ),
            primaryTitle: phrase("确认提交", "Confirm"),
            secondaryTitle: phrase("再想想", "Cancel"),
            isBusy: isSubmitting,
            onPrimary: { submitRefund() }
        )
        .cyRevolutFloatingConfirmCard(
            isPresented: $showsSubmittedCard,
            headline: phrase("退款申请已提交", "Refund request submitted"),
            subtitle: phrase("可在退款进度页查看最新处理状态", "Track updates on the refund progress screen")
        )
    }

    private var summaryCard: some View {
        VStack(alignment: .leading, spacing: CYDS.Space.x3) {
            HStack(spacing: CYDS.Space.x3) {
                Label(phrase("退回路由", "Refund route"), systemImage: "arrow.uturn.backward")
                    .cyText(.body)
                    .foregroundStyle(CYDS.Tone.text2)
                Spacer(minLength: 0)
                Text(verbatim: Cloud03Copy.shown(model.expectedRoute))
                    .cyText(.bodyMedium, weight: .semibold)
                    .foregroundStyle(CYDS.Tone.text)
            }
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("bundleRefund.apply.route")

            Divider().overlay(CYDS.Tone.hairline)

            HStack(spacing: CYDS.Space.x3) {
                Label(phrase("报价金额", "Quoted amount"), systemImage: "tag")
                    .cyText(.body)
                    .foregroundStyle(CYDS.Tone.text2)
                Spacer(minLength: 0)
                Text(verbatim: Cloud03Copy.shown(model.expectedAmount))
                    .cyText(.bodyMedium, weight: .semibold, monospacedDigit: true)
                    .foregroundStyle(CYDS.Tone.text)
            }
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("bundleRefund.apply.amount")
        }
        .padding(CYDS.Space.x4)
        .background(CYDS.Tone.card, in: RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous))
    }

    private var reasonField: some View {
        CYRevolutTextArea(
            label: phrase("退款说明（选填）", "Refund reason (optional)"),
            text: $refundReason,
            placeholder: phrase("填写退款原因或补充说明，方便客服核实…", "Describe the reason for your refund request…"),
            helper: phrase("仅用于退款审核与售后记录", "Used only for refund review"),
            errorMessage: reasonError,
            maxLength: 200,
            minHeight: 112
        )
        .accessibilityIdentifier("bundleRefund.apply.reason")
    }

    private var noticeCard: some View {
        VStack(alignment: .leading, spacing: CYDS.Space.x3) {
            Cloud03Note(
                text: Text(verbatim: phrase("暂不可用，不会提交退款。", "Not available yet. No refund is sent.")),
                symbol: "lock",
                tone: .warning
            )
            .accessibilityIdentifier("bundleRefund.apply.unavailable")

            Divider().overlay(CYDS.Tone.hairline)

            Cloud03Note(
                text: Text(verbatim: phrase("报价仅供查看，资金不会变动。", "Quote only. No money moves.")),
                symbol: "info.circle",
                tone: .info
            )
        }
        .padding(CYDS.Space.x4)
        .background(CYDS.Tone.card, in: RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous))
    }

    private func submitRefund() {
        guard !isSubmitting else { return }
        isSubmitting = true
        let key = idempotencyKey
        Task {
            defer {
                isSubmitting = false
                showsConfirmModal = false
            }
            await model.apply(idempotencyKey: key)
            showsSubmittedCard = true
        }
    }
}
