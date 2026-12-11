import SwiftUI

struct ClubOpsSettlementSummaryCard: View {
    @Environment(\.locale) private var locale
    let summary: ClubOpsSettlementSummary
    var body: some View {
        // Mini-program .settled-card (pages/club/settlement/index.wxml): caption, then the server amount.
        // Unverified is the visible 「金额待核验」, never 0 and never an em dash.
        // vf 12-11 (MP .settled-card): space-4 padding, radius-md (24rpx), bg-elevated, inside the page-x section margin;
        // `.settled-label` caption tertiary, `.settled-amount` data-xl (64rpx) 800 numeric, space-2-5 under the label.
        Section {
            VStack(alignment: .leading, spacing: CYSpacing.s2_5) {
                Text("clubOps.settlement.settledLabel", tableName: "ClubOpsCustomer")
                    .cyText(.caption)
                    .foregroundStyle(CYColor.textTertiary)
                settledAmount
                    .cyText(.dataXL, weight: .heavy, monospacedDigit: true)
                    .foregroundStyle(CYColor.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                if summary.unverifiedSettledCount > 0 {
                    Text(verbatim: unverifiedCount)
                        .cyText(.caption)
                        .foregroundStyle(CYColor.textTertiary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(CYDS.Space.x4)
            .background(CYColor.bgElevated, in: RoundedRectangle(cornerRadius: CYDS.Radius.inner, style: .continuous))
            .padding(.horizontal, CYDS.Space.pageX)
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
        // vf 12-11 (MP .withdraw-hint): micro, tertiary, centred, space-2 under the withdraw slot; no lock glyph.
        Section {
            Text(verbatim: String(localized: LocalizedStringResource(String.LocalizationValue(ClubOpsWithdrawHint.ownerOnly.localizationKey), table: "ClubOpsCustomer", locale: locale)))
                .cyText(.micro, weight: .regular)
                .foregroundStyle(CYColor.textTertiary)
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity, alignment: .center)
                .padding(.horizontal, CYDS.Space.pageX)
                .accessibilityIdentifier("clubOps.settlement.withdraw.ownerOnly")
        }
    }
}

/// The live settlement page (de13d8e3) does not paint a footer under 各主题结算.
struct ClubOpsSettlementFootnote: View {
    var body: some View { EmptyView() }
}
