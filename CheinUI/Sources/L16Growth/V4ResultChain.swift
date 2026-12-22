import CheinDesign
import CheinRoute
import SwiftUI

// v4 (owner 12-19) · orient-score 成绩流程 结算 → 公示 → 争议 → 我的申诉, and the 到达申诉 row in 我的申诉.
// Prototype: proto/pages/member/growth.js (orient-score `chain`, states public / disputed / final) and
// proto/pages/member/trust.js (appeal list, 12-19 v4 到达申诉 row). Gated by `CheinFeature.v4Review1219`.

enum L16V4Event {
    static var enabled: Bool { CheinFeature.v4Review1219 }
    static let scoreStates = ["public", "disputed", "final"]

    /// Prototype `chainState` → step index: settle 0, public 1, disputed 2, final 3.
    static func chainStep(phase: String, disputed: Bool, settled: Bool) -> Int {
        if phase == "final" { return 3 }
        if phase == "disputed" || disputed { return 2 }
        if phase == "public" || settled { return 1 }
        return 0
    }

    /// Debug sample: the arrival appeal from play-arrive (the mini-program list has only 计分申诉 / 成绩争议;
    /// the server list needs to return guard appeals for the live row).
    static let arrivalSample = L16AppealItem(
        id: "pa",
        title: CheinCopy(zh: "到达申诉 · 第 3 站", en: "Arrival appeal · stop 3"),
        sub: CheinCopy(zh: "外滩夜行 · 12月10日", en: "Bund Night Walk · Dec 10"),
        decided: false, result: nil, session: "", push: "play-arrive", pushState: "appeal-sent"
    )
}

/// 成绩流程 card.
struct L16ResultChainCard: View {
    @Environment(\.cheinLang) private var lang
    let step: Int
    let select: (String) -> Void
    let openAppeals: () -> Void

    var body: some View {
        let status = [
            CheinCopy(zh: "待结算", en: "Not settled"), CheinCopy(zh: "公示中", en: "On public notice"),
            CheinCopy(zh: "争议处理中", en: "Dispute in review"), CheinCopy(zh: "公示结束", en: "Final"),
        ][step]
        let segments: [(CheinCopy, String?)] = [
            (CheinCopy(zh: "结算", en: "Settle"), "normal"),
            (CheinCopy(zh: "公示", en: "Notice"), "public"),
            (CheinCopy(zh: "争议", en: "Dispute"), "disputed"),
            (CheinCopy(zh: "我的申诉", en: "My appeals"), nil),
        ]
        return L16Card {
            HStack(alignment: .firstTextBaseline) {
                Text(CheinCopy(zh: "成绩流程", en: "Result steps").text(lang))
                    .font(.chein(.body, weight: .bold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .accessibilityAddTraits(.isHeader)
                Spacer(minLength: CheinRadius.s)
                Text(status.text(lang))
                    .font(.chein(.caption))
                    .foregroundStyle(CheinColor.textTertiary)
            }
            HStack(alignment: .top, spacing: 6) {
                ForEach(0..<4, id: \.self) { index in
                    Button {
                        if let target = segments[index].1 { select(target) } else { openAppeals() }
                    } label: {
                        VStack(spacing: 5) {
                            Capsule()
                                .fill(index < step ? CheinColor.success : index == step ? (step == 2 ? CheinColor.warning : CheinColor.success) : CheinColor.textPrimary.opacity(0.16))
                                .frame(height: 4)
                            Text(segments[index].0.text(lang))
                                .font(.chein(.caption))
                                .foregroundStyle(index <= step ? CheinColor.textPrimary : CheinColor.textTertiary)
                                .multilineTextAlignment(.center)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .frame(maxWidth: .infinity, minHeight: CheinHit.minimum, alignment: .top)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(index == step ? .isSelected : [])
                }
            }
            Text(detail.text(lang))
                .font(.chein(.subhead))
                .foregroundStyle(CheinColor.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
            if step >= 2 {
                CheinButton(CheinCopy(zh: "查看我的申诉", en: "My appeals").text(lang), kind: .secondary, action: openAppeals)
            }
        }
    }

    private var detail: CheinCopy {
        switch step {
        case 1:
            return CheinCopy(zh: "公示中 · 暂列第 2 名。公示期内可以提出成绩争议，截止 2026-12-13 21:05；公示结束后名次和奖励才最终确定。",
                             en: "On public notice · provisional rank 2. You can dispute the result until 2026-12-13 21:05; rank and rewards are final after the notice period.")
        case 2:
            return CheinCopy(zh: "成绩争议处理中。结果会显示在「我的申诉」。复核完成前名次仍是暂列。",
                             en: "Your dispute is in review. The result shows in My appeals; the rank stays provisional until then.")
        case 3:
            return CheinCopy(zh: "公示已结束 · 第 2 名（最终）。争议已有结论：已采纳，补记 +10。",
                             en: "Notice over · rank 2 (final). Dispute decided: accepted, +10 added.")
        default:
            return CheinCopy(zh: "结算后进入公示期，公示期内可以提出成绩争议。",
                             en: "After settling, the result goes on public notice; you can dispute it during that time.")
        }
    }
}
