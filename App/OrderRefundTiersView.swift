import SwiftUI

/// Owner decision #40. Shows the server refund verdict and the three platform tiers.
struct OrderRefundTiersView: View {
    let refundable: Bool?
    let reason: String?
    let ratio: Decimal?
    @Environment(\.locale) private var locale

    private var chinese: Bool { locale.language.languageCode?.identifier != "en" }
    private var tier: OwnerDecisionV1.RefundTier { OwnerDecisionV1.refundTier(refundable: refundable, ratio: ratio) }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if let reason, !reason.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                Text(verbatim: reason)
                    .font(.body)
                    .accessibilityIdentifier("order.refund.serverReason")
            }
            tierRow(chinese ? "开始前 24 小时以上" : "More than 24 hours before start",
                    chinese ? "全额退" : "Full refund",
                    active: tier == .full)
            tierRow(chinese ? "开始前 24 小时内" : "Within 24 hours of start",
                    chinese ? "退 50%" : "50% refund",
                    active: tier == .half)
            tierRow(chinese ? "开始后" : "After start",
                    chinese ? "不退" : "No refund",
                    active: tier == .none)
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("order.refund.tiers")
    }

    private func tierRow(_ when: String, _ result: String, active: Bool) -> some View {
        LabeledContent(when) {
            Text(verbatim: result)
                .foregroundStyle(active ? Color.primary : Color.secondary)
        }
        .font(.subheadline)
        .accessibilityAddTraits(active ? .isSelected : [])
    }
}
