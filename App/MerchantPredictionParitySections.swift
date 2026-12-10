import SwiftUI

/// pp5 (12-10 structure parity): one round card of pages/merchant/predict/index.wxml (`pdm-card`), top to bottom:
/// head (station name + "{playDay} 那一轮" | deadline badge, red on the last day), the question, the bet line, then the
/// foot "N 个选项 · 给答案 →". A round whose settlement result is unconfirmed swaps the foot for the
/// "结算结果未确认，请勿再次公布" hint and the "核对结果" link (index.wxml:37-44).
@MainActor struct PP5PredictRoundCard: View {
    let round: MerchantPredictionInboxRound
    let unconfirmed: Bool
    /// pq-merchant 12-10: an opened card (MP `openId`) swaps the foot for the in-card pick block.
    var showsFoot: Bool = true
    @Environment(\.locale) private var locale

    var body: some View {
        let facts = MerchantPredictionInboxPresentation(daysLeft: round.daysLeft, betCount: round.betCount, optionCount: round.options.count)
        return VStack(alignment: .leading, spacing: CYSpacing.s1_5) {
            HStack(alignment: .firstTextBaseline, spacing: CYSpacing.sm) {
                VStack(alignment: .leading, spacing: CYSpacing.xxs) {
                    Text(verbatim: round.nodeName.isEmpty ? appLocalized("merchant.predict.unnamedNode", locale: locale) : round.nodeName)
                        .cyText(.cardTitle)
                        .foregroundStyle(CYColor.textPrimary)
                    Text(verbatim: MerchantOpsCopy.text("merchantOps.predict.round %@", round.playDay))
                        .cyText(.meta)
                        .foregroundStyle(CYColor.textSecondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                deadline(facts)
            }
            Text(verbatim: round.question.isEmpty ? "—" : round.question)
                .cyText(.body)
                .foregroundStyle(CYColor.textPrimary)
                .frame(maxWidth: .infinity, alignment: .leading)
            bets(facts)
            if !showsFoot {
                EmptyView()
            } else if unconfirmed {
                Text("merchant.predict.unconfirmed.hint")
                    .cyText(.meta, weight: .semibold)
                    .foregroundStyle(CYColor.dangerText)
                    .accessibilityIdentifier("merchant.prediction.unconfirmed.\(round.id)")
                foot(Text("merchant.predict.unconfirmed.foot"), link: Text("merchant.predict.recheck"))
            } else {
                foot(Text(verbatim: MerchantOpsCopy.text("merchantOps.predict.options %lld", facts.optionCount)),
                     link: Text("merchant.predict.giveAnswer"))
            }
        }
        .padding(.vertical, CYSpacing.xxs)
    }

    @ViewBuilder private func deadline(_ facts: MerchantPredictionInboxPresentation) -> some View {
        Group {
            switch facts.deadline {
            case .daysLeft(let days):
                CYStatusChip(verbatim: MerchantOpsCopy.text("merchantOps.predict.daysLeft %lld", days), tone: .warning)
            case .lastDay:
                CYStatusChip(verbatim: MerchantOpsCopy.text("merchantOps.predict.lastDay"), tone: .danger)
            }
        }
        .accessibilityIdentifier("merchantOps.predict.deadline.\(round.id)")
    }

    @ViewBuilder private func bets(_ facts: MerchantPredictionInboxPresentation) -> some View {
        switch facts.bets {
        case .count(let count):
            // pq-merchant 12-10: MP shapeRound betText 「N 个人选了这一轮」/「这一轮还没有人选」.
            Text("pqm.predict.bets \(count)")
                .cyText(.meta)
                .monospacedDigit()
                .foregroundStyle(CYColor.textSecondary)
        case .none:
            Text("pqm.predict.noBets")
                .cyText(.meta)
                .foregroundStyle(CYColor.textSecondary)
        }
    }

    private func foot(_ leading: Text, link: Text) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: CYSpacing.sm) {
            leading
                .cyText(.meta)
                .monospacedDigit()
                .foregroundStyle(CYColor.textSecondary)
                .frame(maxWidth: .infinity, alignment: .leading)
            HStack(spacing: CYSpacing.xxs) {
                link.cyText(.meta, weight: .semibold)
                Image(systemName: "chevron.right")
                    .cyText(.meta, weight: .semibold)
                    .accessibilityHidden(true)
            }
            .foregroundStyle(CYColor.brand)
        }
        .frame(minHeight: CYSpacing.minTouchTarget)
    }
}

/// pp5: the pick block of an opened round (predict/index.wxml:46-63): "选出正确答案" over the options, then the
/// side-by-side 先不给 (secondary) / 就是这个 (primary). 就是这个 stays tappable without a pick so the tap can say why
/// ("先选出正确答案"), like the MP `bind:disabledtap`.
@MainActor struct PP5PredictPickActions: View {
    let hasChoice: Bool
    let isBusy: Bool
    let onNotNow: () -> Void
    let onPick: () -> Void

    var body: some View {
        HStack(spacing: CYSpacing.sm) {
            Button(action: onNotNow) {
                Text("merchant.predict.notNow").frame(maxWidth: .infinity)
            }
            .buttonStyle(.cy(.secondary, .l))
            .disabled(isBusy)
            .accessibilityIdentifier("merchant.prediction.notNow")
            Button(action: onPick) {
                Text("merchantPredict.pick").frame(maxWidth: .infinity)
            }
            .buttonStyle(.cy(.primary, .l))
            .opacity(hasChoice ? 1 : 0.5)
            .disabled(isBusy)
            .accessibilityIdentifier("merchant.prediction.confirmSettlement")
        }
    }
}
