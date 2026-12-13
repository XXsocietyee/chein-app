import CheinDesign
import SwiftUI

// MARK: - Data (prototype `topicsS`, `sessionsS` and the 俱乐部直接付款 rows in clubs-b/club-ops.js)

/// One "key value" line. The card prints both. The sheet splits them, with "—" when there is no value.
struct L09SettlementLine: Sendable {
    let key: CheinCopy
    var value: CheinCopy?

    func joined(_ lang: CheinLang) -> String {
        guard let value else { return key.text(lang) }
        return key.text(lang) + " " + value.text(lang)
    }
}

struct L09SettlementTopic: Sendable {
    let name: CheinCopy
    let amount: String
    let lines: [L09SettlementLine]
    let paid: L09SettlementLine
    let showPaid: Bool
    let chip: CheinCopy
    let ok: Bool
    /// Only a credited topic has a ledger number. A pending one shows "—" in its sheet.
    let creditNo: String?

    var sheetTitle: CheinCopy {
        CheinCopy(zh: "\(name.zh) · 主题结算", en: "\(name.en) · Theme settlement")
    }

    var a11y: CheinCopy {
        CheinCopy(zh: "\(name.zh) 主题结算", en: "\(name.en) theme settlement")
    }

    /// The sheet rows: the card lines, 实付, 平台服务费 6%, 入账单号.
    var sheetRows: [L09SettlementLine] {
        var rows = lines
        rows.append(paid)
        rows.append(L09SettlementLine(key: CheinCopy(zh: "平台服务费", en: "Platform service fee"), value: CheinCopy(zh: "6%", en: "6%")))
        let number = creditNo.map { CheinCopy(zh: $0, en: $0) }
        rows.append(L09SettlementLine(key: CheinCopy(zh: "入账单号", en: "Credit no."), value: number))
        return rows
    }
}

struct L09SettlementLedger: Sendable {
    let number: String
    let record: String
    let voucher: String
    let amount: String

    var title: CheinCopy {
        CheinCopy(zh: "核销 #\(number)", en: "Redeem #\(number)")
    }

    var subtitle: CheinCopy {
        CheinCopy(zh: "记录编号 \(record) · 凭证 \(voucher)", en: "Record no. \(record) · Voucher \(voucher)")
    }
}

struct L09SettlementSession: Sendable {
    let name: CheinCopy
    let net: String
    let date: CheinCopy
    let gross: String
    let feeLabel: CheinCopy
    let feeText: String
    let merchant: String
    let payee: CheinCopy
}

enum L09SettlementData {
    static let topics: [L09SettlementTopic] = [
        L09SettlementTopic(
            name: CheinCopy(zh: "外滩建筑线索", en: "Bund building clues"),
            amount: "¥6,240.00",
            lines: [
                L09SettlementLine(key: CheinCopy(zh: "原始应结", en: "Original amount due"), value: CheinCopy(zh: "¥6,500.00", en: "¥6,500.00")),
                L09SettlementLine(key: CheinCopy(zh: "已执行调整", en: "Adjustment applied"), value: CheinCopy(zh: "-¥260.00", en: "-¥260.00")),
                L09SettlementLine(key: CheinCopy(zh: "核算净额", en: "Net amount"), value: CheinCopy(zh: "¥6,240.00", en: "¥6,240.00")),
                L09SettlementLine(key: CheinCopy(zh: "已到账", en: "Received"), value: CheinCopy(zh: "8月28日", en: "Aug 28"))
            ],
            paid: L09SettlementLine(key: CheinCopy(zh: "实付", en: "Paid"), value: CheinCopy(zh: "¥7,800.00", en: "¥7,800.00")),
            showPaid: false,
            chip: CheinCopy(zh: "已入账", en: "Credited"),
            ok: true,
            creditNo: "ST-20260828-0142"
        ),
        L09SettlementTopic(
            name: CheinCopy(zh: "苏州河夜航", en: "Suzhou Creek night cruise"),
            amount: "¥6,240.00",
            lines: [
                L09SettlementLine(key: CheinCopy(zh: "原始应结", en: "Original amount due"), value: CheinCopy(zh: "¥6,240.00", en: "¥6,240.00")),
                L09SettlementLine(key: CheinCopy(zh: "已执行调整", en: "Adjustment applied"), value: CheinCopy(zh: "¥0.00", en: "¥0.00")),
                L09SettlementLine(key: CheinCopy(zh: "核算净额", en: "Net amount"), value: CheinCopy(zh: "¥6,240.00", en: "¥6,240.00")),
                L09SettlementLine(key: CheinCopy(zh: "结算中", en: "Settling"))
            ],
            paid: L09SettlementLine(key: CheinCopy(zh: "实付", en: "Paid"), value: CheinCopy(zh: "¥7,800.00", en: "¥7,800.00")),
            showPaid: true,
            chip: CheinCopy(zh: "待入账", en: "Pending credit"),
            ok: false,
            creditNo: nil
        )
    ]

    static let ledgers: [L09SettlementLedger] = [
        L09SettlementLedger(number: "20831", record: "CL-0831-07", voucher: "CY083101", amount: "¥45.00"),
        L09SettlementLedger(number: "20817", record: "CL-0830-02", voucher: "CY083044", amount: "¥45.00")
    ]

    static let session = L09SettlementSession(
        name: CheinCopy(zh: "外滩夜行 · 霓虹拾光 · 8月31日场", en: "Bund Night Walk · Neon Glow · Aug 31 session"),
        net: "¥2,816.00",
        date: CheinCopy(zh: "8月31日 14:00", en: "Aug 31 14:00"),
        gross: "¥3,072.00",
        feeLabel: CheinCopy(zh: "平台服务费 6%", en: "Platform service fee 6%"),
        feeText: "¥184.32",
        merchant: "¥71.68",
        payee: CheinCopy(zh: "收款人 · 主理人本人", en: "Payee · Club host (you)")
    )

    static let clubs: [CheinCopy] = [
        CheinCopy(zh: "外滩夜行俱乐部", en: "Bund Night Walk Club"),
        CheinCopy(zh: "苏州河摄影社", en: "Suzhou Creek Photo Club"),
        CheinCopy(zh: "寻味城市小队", en: "Taste the City squad")
    ]
}

enum L09SettlementSheet: Identifiable, Equatable {
    case topic(Int)
    case session
    case ledger(Int)
    case stage

    var id: String {
        switch self {
        case .topic(let index): return "topic-\(index)"
        case .session: return "session"
        case .ledger(let index): return "ledger-\(index)"
        case .stage: return "stage"
        }
    }
}

// MARK: - Surfaces

/// `.clubs-b-card`: elevated fill, 16pt continuous corners, side margins.
struct L09SettlementCard<Content: View>: View {
    @ViewBuilder var content: () -> Content

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            content()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
        .clipShape(CheinRadius.continuous(CheinRadius.card))
        .padding(.horizontal, CheinSpace.side)
    }
}

/// `.clubs-b-sec`: 20pt bold title, 22pt above, 9pt below, optional trailing link.
struct L09SettlementSection<Trailing: View>: View {
    let title: CheinCopy
    @ViewBuilder var trailing: () -> Trailing

    init(_ title: CheinCopy, @ViewBuilder trailing: @escaping () -> Trailing) {
        self.title = title
        self.trailing = trailing
    }

    var body: some View {
        HStack(alignment: .center, spacing: CheinSpace.side) {
            OfficeText(copy: title, style: .title3, weight: .bold)
                .accessibilityAddTraits(.isHeader)
            Spacer(minLength: CheinSpace.side)
            trailing()
        }
        .frame(minHeight: CheinHit.minimum)
        .padding(.top, CheinSpace.side)
        .padding(.horizontal, CheinSpace.side)
    }
}

extension L09SettlementSection where Trailing == EmptyView {
    init(_ title: CheinCopy) {
        self.init(title) { EmptyView() }
    }
}

/// `.clubs-b-row:active` — the row fills with a faint highlight on touch-down instead of shrinking.
struct L09SettlementRowPress: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .background(CheinColor.textPrimary.opacity(configuration.isPressed ? 0.06 : 0))
            .animation(CheinMotion.press, value: configuration.isPressed)
    }
}

/// Tappable tiles and cards: a small spring-back scale with the same highlight.
struct L09SettlementCardPress: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .overlay {
                CheinRadius.continuous(CheinRadius.card)
                    .fill(CheinColor.textPrimary.opacity(configuration.isPressed ? 0.06 : 0))
                    .allowsHitTesting(false)
            }
            .scaleEffect(configuration.isPressed ? 0.98 : 1)
            .animation(CheinMotion.press, value: configuration.isPressed)
    }
}

/// `B.row`: 15pt title, 13pt faint subtitle, faint value, chevron, hairline between rows.
struct L09SettlementRow: View {
    let title: CheinCopy
    var subtitle: CheinCopy?
    var value: CheinCopy?
    var valueColor: Color = CheinColor.textTertiary
    var divided: Bool = false
    let action: () -> Void
    @Environment(\.cheinLang) private var lang
    @State private var taps = 0

    var body: some View {
        Button {
            taps += 1
            action()
        } label: {
            HStack(alignment: .center, spacing: CheinRadius.s) {
                VStack(alignment: .leading, spacing: CheinRadius.xs / 4) {
                    Text(title.text(lang))
                        .font(.chein(.subhead, weight: .medium))
                        .foregroundStyle(CheinColor.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                    if let subtitle {
                        Text(subtitle.text(lang))
                            .font(.chein(.footnote))
                            .foregroundStyle(CheinColor.textTertiary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .padding(.vertical, CheinRadius.s)
                .frame(maxWidth: .infinity, alignment: .leading)
                if let value {
                    Text(value.text(lang))
                        .font(.chein(.subhead))
                        .foregroundStyle(valueColor)
                        .multilineTextAlignment(.trailing)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Image(systemName: "chevron.right")
                    .font(.chein(.footnote, weight: .semibold))
                    .foregroundStyle(CheinColor.textTertiary)
                    .accessibilityHidden(true)
            }
            .padding(.horizontal, CheinSpace.side)
            .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight)
            .contentShape(Rectangle())
            .overlay(alignment: .top) {
                if divided {
                    VStack(spacing: 0) {
                        Divider()
                    }
                    .padding(.leading, CheinSpace.side)
                }
            }
        }
        .buttonStyle(L09SettlementRowPress())
        .cheinHaptic(.selection, trigger: taps)
    }
}

/// `.clubs-b-stat3 > div`: one of the three 资金 tiles. Tapping explains the stages.
struct L09SettlementStat: View {
    let value: String
    let label: CheinCopy
    let action: () -> Void
    @Environment(\.cheinLang) private var lang
    @State private var taps = 0

    var body: some View {
        Button {
            taps += 1
            action()
        } label: {
            VStack(alignment: .leading, spacing: CheinRadius.xs / 4) {
                Text(value)
                    .font(.chein(.title3, weight: .heavy))
                    .monospacedDigit()
                    .foregroundStyle(CheinColor.textPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                    .contentTransition(.numericText())
                Text(label.text(lang))
                    .font(.chein(.caption))
                    .foregroundStyle(CheinColor.textTertiary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.horizontal, CheinRadius.s)
            .padding(.vertical, CheinRadius.s)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.s))
            .contentShape(CheinRadius.continuous(CheinRadius.s))
        }
        .buttonStyle(L09SettlementCardPress())
        .cheinHaptic(.selection, trigger: taps)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(label.text(lang) + " " + value))
        .accessibilityHint(Text(CheinCopy(zh: "查看资金阶段说明", en: "Explains the funding stages").text(lang)))
        .accessibilityAddTraits(.isButton)
    }
}

/// `.clubs-b-badge.ok / .warn`.
struct L09SettlementBadge: View {
    let copy: CheinCopy
    let ok: Bool
    @Environment(\.cheinLang) private var lang

    var body: some View {
        let tone = ok ? CheinColor.success : CheinColor.warning
        return Text(copy.text(lang))
            .font(.chein(.caption, weight: .semibold))
            .foregroundStyle(tone)
            .lineLimit(1)
            .fixedSize()
            .padding(.horizontal, CheinRadius.xs)
            .padding(.vertical, CheinRadius.xs / 2)
            .background(tone.opacity(0.16), in: Capsule())
    }
}

// MARK: - Sheets

/// Prototype sheets start with an `<h4>`: grabber, centred 17pt title, no ✕. Scrim tap, drag-down or the
/// sheet's own button closes it. VoiceOver's escape gesture closes it too.
struct L09SettlementSheetBody<Content: View>: View {
    let title: CheinCopy
    @ViewBuilder var content: () -> Content
    @Environment(\.officeSheetDismiss) private var dismiss

    var body: some View {
        VStack(alignment: .leading, spacing: CheinSpace.side) {
            Capsule()
                .fill(CheinColor.textTertiary)
                .frame(width: CheinHit.minimum, height: CheinRadius.xs / 2)
                .frame(maxWidth: .infinity)
                .accessibilityHidden(true)
            OfficeText(copy: title, style: .body, weight: .semibold, alignment: .center)
                .frame(maxWidth: .infinity)
                .accessibilityAddTraits(.isHeader)
            content()
        }
        .accessibilityAction(.escape) { dismiss() }
    }
}

/// `.clubs-b-kv` list: 13pt rows, faint key, 9pt vertical padding.
struct L09SettlementKVList: View {
    let rows: [(String, String)]

    var body: some View {
        VStack(spacing: 0) {
            ForEach(Array(rows.enumerated()), id: \.offset) { _, row in
                OfficeKV(key: row.0, value: row.1, tall: false, keyColor: CheinColor.textTertiary)
                    .accessibilityElement(children: .combine)
            }
        }
    }
}

/// A sheet button. Like the prototype's actions inside a sheet, it runs, then the sheet closes.
struct L09SettlementSheetButton: View {
    let title: CheinCopy
    var haptic: CheinHaptic = .medium
    var action: () -> Void = {}
    @Environment(\.officeSheetDismiss) private var dismiss
    @Environment(\.cheinLang) private var lang

    var body: some View {
        CheinButton(title.text(lang), kind: .secondary, haptic: haptic) {
            action()
            dismiss()
        }
    }
}

// MARK: - Revolut pop-up

/// `openDialog`: a dark rounded card over a dimmed scrim. It grows in from 1.08 with the pop spring, then
/// shows a bold title, a grey explanation, a white primary pill and a grey cancel pill.
struct L09SettlementDialog: View {
    let title: CheinCopy
    let message: CheinCopy
    let confirm: CheinCopy
    let onConfirm: () -> Void
    let onClose: () -> Void
    @Environment(\.cheinLang) private var lang
    @State private var shown = false
    @State private var leaving = false
    @State private var closeTick = 0

    var body: some View {
        ZStack {
            CheinColor.ground
                .opacity(shown ? 0.72 : 0)
                .ignoresSafeArea()
                .contentShape(Rectangle())
                .onTapGesture { dismiss(haptic: true) }
                .accessibilityHidden(true)
            VStack(spacing: CheinRadius.s) {
                OfficeText(copy: title, style: .title3, weight: .bold, alignment: .center)
                    .accessibilityAddTraits(.isHeader)
                OfficeText(copy: message, style: .subhead, color: CheinColor.textSecondary, alignment: .center)
                VStack(spacing: CheinRadius.s) {
                    CheinButton(confirm.text(lang)) {
                        onConfirm()
                        dismiss(haptic: false)
                    }
                    CheinButton(CheinCopy(zh: "取消", en: "Cancel").text(lang), kind: .secondary, haptic: .light) {
                        dismiss(haptic: false)
                    }
                }
                .padding(.top, CheinRadius.xs)
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.top, CheinSpace.titleToContent)
            .padding(.bottom, CheinSpace.side)
            .frame(maxWidth: .infinity)
            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.sheet))
            .padding(.horizontal, CheinSpace.side)
            .scaleEffect(shown ? 1 : 1.08)
            .opacity(shown ? 1 : 0)
            .accessibilityElement(children: .contain)
            .accessibilityAddTraits(.isModal)
            .accessibilityAction(.escape) { dismiss(haptic: true) }
        }
        .preference(key: OfficeSheetCoverKey.self, value: true)
        .onAppear {
            withAnimation(CheinMotion.pop) { shown = true }
        }
        .cheinHaptic(.light, trigger: closeTick)
    }

    private func dismiss(haptic: Bool) {
        guard !leaving else { return }
        leaving = true
        if haptic { closeTick += 1 }
        withAnimation(CheinMotion.glass) {
            shown = false
        } completion: {
            onClose()
        }
    }
}
