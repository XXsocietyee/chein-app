import SwiftUI

// pp5 (12-10) structure parity for pages/merchant/marketing/index and pages/merchant/marketing/ai-insight/index.
// Merchant domain: keeps the light merchant palette (CYColor.*); no new network calls.

/// marketing/index.wxml:13-17: a merchant without marketing read gets one centred no-permission state.
/// No merchant identity → 当前身份不能查看营销 + 申请入驻; a member whose role lacks the grant →
/// 你的岗位还不能查看营销数据 + 重新确认 (the role may have just been enabled).
struct PP5MarketingDeniedState: View {
    let onRetry: () -> Void
    @Environment(\.merchantGateActions) private var actions
    @State private var hasIdentity: Bool?

    var body: some View {
        ContentUnavailableView {
            Label { title } icon: { Image(systemName: "lock") }
        } actions: {
            if hasIdentity == false, let actions {
                NavigationLink {
                    actions.applicationDestination()
                } label: {
                    Text("merchant.gate.apply").frame(minHeight: CYSpacing.minTouchTarget)
                }
                .buttonStyle(.cy(.primary, .l))
                .accessibilityIdentifier("merchantOps.marketing.denied.apply")
            } else {
                Button(action: onRetry) {
                    Text(verbatim: MerchantOpsCopy.text("merchantOps.marketing.denied.retry"))
                        .frame(minHeight: CYSpacing.minTouchTarget)
                }
                .buttonStyle(.cy(.secondary, .l))
                .accessibilityIdentifier("merchantOps.marketing.denied.retry")
            }
        }
        .frame(maxWidth: .infinity)
        .accessibilityIdentifier("merchantOps.marketing.denied")
        .task {
            guard hasIdentity == nil, let actions else { return }
            hasIdentity = await actions.hasMerchantIdentity()
        }
    }

    @ViewBuilder private var title: some View {
        if hasIdentity == false {
            Text("merchant.gate.marketing.denied")
        } else {
            Text(verbatim: MerchantOpsCopy.text("merchantOps.marketing.denied.title"))
        }
    }
}

/// ai-insight/index.wxml:111-123 `.metric-row`: 核销率 and 复购率 side by side — name, one large
/// percentage, the count line, a thin fill track and the scope line that states numerator and denominator.
struct PP5InsightMetricCards: View {
    let redeemRate: String
    let redeemFill: Double?
    let checkins: Int
    let waitMinutes: Int?
    let redeemScope: LocalizedStringKey
    let repeatRate: String
    let repeatFill: Double?
    let sampleMembers: Int
    let repeatScope: LocalizedStringKey

    var body: some View {
        HStack(alignment: .top, spacing: CYSpacing.sm) {
            PP5InsightMetricCard(name: "merchantMarketing.redemptionRate", value: redeemRate, fill: redeemFill, scope: redeemScope) {
                if let waitMinutes {
                    Text("merchant.insight.metric.checkinsWait \(checkins) \(waitMinutes)")
                } else {
                    Text("merchant.insight.metric.checkins \(checkins)")
                }
            }
            .accessibilityIdentifier("merchant.insight.metric.redeem")
            PP5InsightMetricCard(name: "merchant.insight.metric.repeatRate", value: repeatRate, fill: repeatFill, scope: repeatScope) {
                Text("merchant.insight.metric.sample \(sampleMembers)")
            }
            .accessibilityIdentifier("merchant.insight.metric.repeat")
        }
    }
}

private struct PP5InsightMetricCard<Sub: View>: View {
    let name: LocalizedStringKey
    let value: String
    let fill: Double?
    let scope: LocalizedStringKey
    @ViewBuilder let sub: () -> Sub

    var body: some View {
        VStack(alignment: .leading, spacing: CYSpacing.xs) {
            Text(name).cyText(.meta).foregroundStyle(CYColor.textSecondary)
            Text(verbatim: value)
                .cyText(.dataXL)
                .monospacedDigit()
                .foregroundStyle(CYColor.textPrimary)
                .cyWrapText()
            sub()
                .cyText(.caption)
                .foregroundStyle(CYColor.textSecondary)
                .cyWrapText()
            ProgressView(value: min(max(fill ?? 0, 0), 1))
                .tint(CYColor.brand)
                .accessibilityHidden(true)
            Text(scope)
                .cyText(.caption)
                .foregroundStyle(CYColor.textTertiary)
                .cyWrapText()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .cyCardSurface(variant: .surface, radius: CYRadius.md, padding: CYSpacing.md)
        .accessibilityElement(children: .combine)
    }
}

/// ai-insight/index.wxml:126-137 `.split`: 新客 N · 回头客 M over one two-tone bar, then the cross-window scope.
struct PP5InsightSplitCard: View {
    let newVisitors: Int
    let returningVisitors: Int

    private var newShare: Double {
        let total = newVisitors + returningVisitors
        return total > 0 ? Double(newVisitors) / Double(total) : 0
    }

    var body: some View {
        VStack(alignment: .leading, spacing: CYSpacing.sm) {
            HStack(alignment: .firstTextBaseline, spacing: CYSpacing.sm) {
                HStack(alignment: .firstTextBaseline, spacing: CYSpacing.xxs) {
                    Text("merchant.insightAttribution.newVisitors")
                    Text(verbatim: String(newVisitors)).monospacedDigit()
                }
                .cyText(.label, weight: .semibold)
                .foregroundStyle(CYColor.textPrimary)
                Spacer(minLength: CYSpacing.xs)
                HStack(alignment: .firstTextBaseline, spacing: CYSpacing.xxs) {
                    Text("merchant.insightAttribution.returningVisitors")
                    Text(verbatim: String(returningVisitors)).monospacedDigit()
                }
                .cyText(.label, weight: .semibold)
                .foregroundStyle(CYColor.textSecondary)
            }
            ProgressView(value: newShare)
                .tint(CYColor.brand)
                .accessibilityHidden(true)
            Text("merchant.insightAttribution.splitScope")
                .cyText(.caption)
                .foregroundStyle(CYColor.textTertiary)
                .cyWrapText()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .cyCardSurface(variant: .surface, radius: CYRadius.md, padding: CYSpacing.md)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("merchant.insight.split")
    }
}

/// ai-insight/index.wxml:187-200 (owner walkthrough v2 R11): 经营解读 is a horizontal row of cards,
/// one colour each, tagged 机会 / 问题. Display only — no action inside a card.
enum PP5InsightInterpretationTone { case opportunity, problem }

struct PP5InsightInterpretationCard<Content: View>: View {
    let tag: LocalizedStringKey
    let tone: PP5InsightInterpretationTone
    @ViewBuilder let content: () -> Content

    private var ink: Color { tone == .opportunity ? CYColor.successText : CYColor.warningText }
    private var wash: Color { tone == .opportunity ? CYColor.successSoft : CYColor.warningSoft }

    var body: some View {
        VStack(alignment: .leading, spacing: CYSpacing.sm) {
            Text(tag)
                .cyText(.caption, weight: .semibold)
                .foregroundStyle(ink)
                .padding(.horizontal, CYSpacing.sm)
                .padding(.vertical, CYSpacing.xxs)
                .background(Capsule().fill(wash))
            content()
                .cyText(.body)
                .foregroundStyle(CYColor.textPrimary)
                .cyWrapText()
        }
        .frame(maxWidth: .infinity, alignment: .topLeading)
        .cyCardSurface(variant: .surface, radius: CYRadius.md, padding: CYSpacing.md)
        .containerRelativeFrame(.horizontal) { width, _ in width * 0.8 }
        .accessibilityElement(children: .combine)
    }
}
