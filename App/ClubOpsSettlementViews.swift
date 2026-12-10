import SwiftUI

struct ClubOpsSettlementSummaryCard: View {
    @Environment(\.locale) private var locale
    let summary: ClubOpsSettlementSummary
    var body: some View {
        // Mini-program .settled-card (pages/club/settlement/index.wxml): caption, then the server amount.
        // Unverified is the visible 「金额待核验」, never 0 and never an em dash.
        Section {
            VStack(alignment: .leading, spacing: CYSpacing.s2_5) {
                Text("clubOps.settlement.settledLabel", tableName: "ClubOpsCustomer")
                    .cyText(.caption)
                    .foregroundStyle(CYColor.textTertiary)
                settledAmount
                    .cyText(.data2XL)
                    .foregroundStyle(CYColor.textPrimary)
                if summary.unverifiedSettledCount > 0 {
                    Text(verbatim: unverifiedCount)
                        .cyText(.caption)
                        .foregroundStyle(CYColor.textTertiary)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("club.gov.fact.settledAmountStatus")
        }
    }

    @ViewBuilder private var settledAmount: some View {
        if let amount = summary.settledAmountText {
            Text(verbatim: amount)
        } else {
            Text("clubOps.settlement.amountUnverified", tableName: "ClubOpsCustomer")
        }
    }

    private var unverifiedCount: String {
        String(localized: LocalizedStringResource("clubOps.settlement.unverifiedCount \(summary.unverifiedSettledCount)", table: "ClubOpsCustomer", locale: locale))
    }
}

/// Co-owners and administrators: no wallet read and no payout path. The mini-program shows a disabled
/// withdraw button plus 「仅主理人可发起提现」; native shows only the fact, never a dead button.
struct ClubOpsSettlementOwnerOnlyWithdraw: View {
    @Environment(\.locale) private var locale
    var body: some View {
        Section {
            Label(String(localized: LocalizedStringResource(String.LocalizationValue(ClubOpsWithdrawHint.ownerOnly.localizationKey), table: "ClubOpsCustomer", locale: locale)),
                  systemImage: "lock")
                .foregroundStyle(.secondary)
                .accessibilityIdentifier("clubOps.settlement.withdraw.ownerOnly")
        }
    }
}

/// The live settlement page (de13d8e3) does not paint a footer under 各主题结算.
struct ClubOpsSettlementFootnote: View {
    var body: some View { EmptyView() }
}
