import SwiftUI
import CheinDesign

/// Owner decision #40 (12-19): the app shows the server's refund rule in three tiers.
enum L13RefundTier: CaseIterable, Identifiable {
    case full, half, none
    var id: Self { self }

    var when: CheinCopy {
        switch self {
        case .full: CheinCopy(zh: "集合前 24 小时以上", en: "More than 24 hours before meetup")
        case .half: CheinCopy(zh: "集合前 24 小时内", en: "Within 24 hours before meetup")
        case .none: CheinCopy(zh: "开始后", en: "After start")
        }
    }

    var outcome: CheinCopy {
        switch self {
        case .full: CheinCopy(zh: "全额退", en: "Full refund")
        case .half: CheinCopy(zh: "退 50%", en: "50% refund")
        case .none: CheinCopy(zh: "不退", en: "Non-refundable")
        }
    }
}

enum L13RefundCopy {
    static let rule = CheinCopy(zh: "退款规则", en: "Refund rule")
    static let body = CheinCopy(
        zh: "取消后报名资格失效，现金退款和积分返还按本单实际支付记录处理。",
        en: "Cancelling ends your sign-up. Cash and points are returned according to this order's payment record.")
    static let freeBody = CheinCopy(zh: "本单未收取费用，取消后报名资格失效。", en: "No fee was charged. Cancelling ends your sign-up.")
    static let sampleDeadline = CheinCopy(zh: "可免费取消至 2026-12-11 19:30。", en: "Free cancellation until 2026-12-11 19:30.")
    static let freeSpot = CheinCopy(zh: "名额释放，需要时请重新报名", en: "Spot released. Sign up again if you need it")
    static let voids = CheinCopy(zh: "此操作不可撤销，取消后这张票作废", en: "This can't be undone; the ticket becomes void")
    static let processing = CheinCopy(zh: "处理中...", en: "Processing…")
    static let current = CheinCopy(zh: "当前", en: "Now")
}

/// Prototype `orders.js` · `#xm-rf` (cy-danger-confirm): a 320 pt card centred over the dimmed page — 16 pt radius,
/// #4D4D4D with a 12 % hairline, 700 18 px title, 14 px #C7C7C7 body, icon rows (14 px, 12 pt apart, 12 pt inset),
/// then 取消 (#141416) and the destructive confirm, 44 pt / 16 pt radius / 700 16 px, 8 pt apart.
/// The three-tier rule block sits between the body and the rows (OD #40).
struct L13RefundConfirmCard: View {
    let title: CheinCopy
    let message: String
    let rows: [(String, CheinCopy)]
    var tiers: Bool = true
    /// The tier the order is in now, when known (samples); live orders show the rule without a mark.
    var currentTier: L13RefundTier?
    let confirm: CheinCopy
    let submitting: Bool
    let onCancel: () -> Void
    let onConfirm: () -> Void
    @Environment(\.cheinLang) private var lang

    var body: some View {
        VStack(spacing: 0) {
            Text(title.text(lang))
                .font(.chein(.title3, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                .accessibilityAddTraits(.isHeader)
            if !message.isEmpty {
                Text(message)
                    .font(.chein(.subhead))
                    .foregroundStyle(L13OD.key)
                    .multilineTextAlignment(.center)
                    .lineSpacing(4)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.bottom, CheinRadius.s)
            }
            if tiers { tierBlock }
            VStack(alignment: .leading, spacing: CheinRadius.s) {
                ForEach(rows.indices, id: \.self) { index in
                    HStack(alignment: .firstTextBaseline, spacing: 10) {
                        Image(systemName: rows[index].0)
                            .font(.chein(.subhead))
                            .foregroundStyle(L13OD.note)
                            .frame(width: 18)
                            .accessibilityHidden(true)
                        Text(rows[index].1.text(lang))
                            .font(.chein(.subhead))
                            .foregroundStyle(L13OD.key)
                            .fixedSize(horizontal: false, vertical: true)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
            }
            .padding(CheinRadius.s)
            .padding(.bottom, CheinRadius.xs / 2)
            .padding(.bottom, CheinRadius.s)
            if submitting {
                HStack(spacing: CheinRadius.xs) {
                    ProgressView().tint(CheinColor.textPrimary)
                    Text(L13RefundCopy.processing.text(lang))
                        .font(.chein(.subhead, weight: .semibold))
                        .foregroundStyle(CheinColor.textPrimary)
                }
                .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                .accessibilityElement(children: .combine)
            } else {
                HStack(spacing: CheinRadius.xs) {
                    button(L13Copy.cancel, fill: CheinColor.ground, ink: CheinColor.textPrimary, action: onCancel)
                    button(confirm, fill: CheinColor.destructive.opacity(0.16), ink: CheinColor.destructive, action: onConfirm)
                }
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, CheinRadius.xs)
        .padding(.bottom, CheinRadius.s)
        .frame(maxWidth: 320)
        .background(CheinColor.textPrimary.opacity(0.3), in: CheinRadius.continuous(CheinRadius.m))
        .overlay {
            CheinRadius.continuous(CheinRadius.m)
                .strokeBorder(CheinColor.textPrimary.opacity(0.12), lineWidth: 1)
        }
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(.isModal)
    }

    /// 退款规则: three rows (window · outcome) in a 12 pt-radius inset, the order's current tier in ink.
    private var tierBlock: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(L13RefundCopy.rule.text(lang))
                .font(.chein(.caption, weight: .semibold))
                .foregroundStyle(L13OD.note)
                .padding(.bottom, 6)
            ForEach(L13RefundTier.allCases) { tier in
                let on = tier == currentTier
                HStack(alignment: .firstTextBaseline, spacing: CheinRadius.xs) {
                    Text(tier.when.text(lang))
                        .font(.chein(.footnote, weight: on ? .semibold : .regular))
                        .foregroundStyle(on ? CheinColor.textPrimary : L13OD.key)
                        .fixedSize(horizontal: false, vertical: true)
                    if on {
                        Text(L13RefundCopy.current.text(lang))
                            .font(.chein(.caption, weight: .semibold))
                            .foregroundStyle(CheinColor.primaryText)
                            .padding(.horizontal, 6)
                            .background(CheinColor.primaryFill, in: Capsule())
                    }
                    Spacer(minLength: CheinRadius.xs)
                    // 不退 is a rule, not an error: the same ink as the other tiers (red is for errors only).
                    Text(tier.outcome.text(lang))
                        .font(.chein(.footnote, weight: .semibold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .multilineTextAlignment(.trailing)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(.vertical, 6)
                .accessibilityElement(children: .combine)
                .accessibilityAddTraits(on ? .isSelected : [])
            }
        }
        .padding(.horizontal, CheinRadius.s)
        .padding(.vertical, 10)
        .background(CheinColor.primaryText.opacity(0.22), in: CheinRadius.continuous(CheinRadius.s))
        .padding(.bottom, CheinRadius.xs / 2)
    }

    private func button(_ title: CheinCopy, fill: Color, ink: Color, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title.text(lang))
                .font(.chein(.body, weight: .bold))
                .foregroundStyle(ink)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                .background(fill, in: CheinRadius.continuous(CheinRadius.m))
                .contentShape(CheinRadius.continuous(CheinRadius.m))
        }
        .buttonStyle(L13PressButtonStyle())
    }
}
