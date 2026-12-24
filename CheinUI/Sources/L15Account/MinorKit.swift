import CheinDesign
import CheinRoute
import SwiftUI

// Lane-private pieces for the minor pages (kit requests in the PR: a jade seal tone, a solid 44 pt icon-well row and a
// date-picker split field in CheinFormKit). Geometry from the reference shots (parity-ref-1220/all/minor-mode.jpg,
// guardian-auth.jpg): 16 pt side margins, 20 pt card corners, 56 pt key/value rows, 64 pt link rows with a 44 pt well.

enum MinorMetric {
    static let cardRadius = CheinRadius.card
    static let kvHeight: CGFloat = 56
    static let linkHeight: CGFloat = 68
    static let well: CGFloat = 44
    static let wellRadius = CheinRadius.s
    static let seal: CGFloat = 64
    static let avatar: CGFloat = 76
    /// Section title inset: card margin + the row's text inset (`.group-title`).
    static let titleInset = CheinSpace.side + 20
    static let rowInset: CGFloat = 18
}

/// Card holding rows (`.mn-form` / `.r5-list`): surface fill, 20 pt corners, 16 pt margins.
struct MinorCard<Content: View>: View {
    @ViewBuilder var content: () -> Content

    var body: some View {
        VStack(spacing: 0) { content() }
            .background(CheinColor.surface, in: CheinRadius.continuous(MinorMetric.cardRadius))
            .clipShape(CheinRadius.continuous(MinorMetric.cardRadius))
            .padding(.horizontal, CheinSpace.side)
    }
}

struct MinorHairline: View {
    var inset: CGFloat = MinorMetric.rowInset

    var body: some View {
        Rectangle()
            .fill(CheinColor.separator)
            .frame(height: 0.5)
            .padding(.leading, inset)
            .accessibilityHidden(true)
    }
}

/// `.group-title`: 13 pt secondary above a card.
struct MinorSectionTitle: View {
    @EnvironmentObject private var hub: AccountHub
    let title: CheinCopy
    var trailing: CheinCopy?

    var body: some View {
        HStack {
            Text(hub.text(title))
            Spacer(minLength: 8)
            if let trailing { Text(hub.text(trailing)) }
        }
        .font(.chein(.footnote))
        .foregroundStyle(CheinColor.textSecondary)
        .padding(.horizontal, MinorMetric.titleInset)
        .padding(.top, CheinSpace.titleToContent)
        .padding(.bottom, 8)
        .accessibilityAddTraits(.isHeader)
    }
}

/// `.mn-frow`: label leading, value trailing (secondary) — LabeledContent look.
struct MinorKV<Value: View>: View {
    @EnvironmentObject private var hub: AccountHub
    let label: CheinCopy
    let divider: Bool
    let value: () -> Value

    init(_ label: CheinCopy, divider: Bool = false, @ViewBuilder value: @escaping () -> Value) {
        self.label = label
        self.divider = divider
        self.value = value
    }

    var body: some View {
        VStack(spacing: 0) {
            if divider { MinorHairline() }
            HStack(alignment: .firstTextBaseline, spacing: 12) {
                Text(hub.text(label))
                    .font(.chein(.body))
                    .foregroundStyle(CheinColor.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 8)
                value()
                    .multilineTextAlignment(.trailing)
            }
            .padding(.horizontal, MinorMetric.rowInset)
            .padding(.vertical, 12)
            .frame(minHeight: MinorMetric.kvHeight)
        }
        .accessibilityElement(children: .combine)
    }
}

extension MinorKV where Value == Text {
    init(_ label: CheinCopy, text: String, divider: Bool = false, tint: Color = CheinColor.textSecondary) {
        self.init(label, divider: divider) { Text(text).font(.chein(.body)).foregroundStyle(tint) }
    }
}

/// `R.badge(tone, word)` inside a row: dot + word.
struct MinorDot: View {
    @EnvironmentObject private var hub: AccountHub
    let word: CheinCopy
    var tone: CheinStatusDot.Tone = .ok

    var body: some View {
        CheinStatusDot(hub.text(word), tone: tone)
    }
}

/// `R.list` row: 44 pt solid tinted well, 17 pt semibold title, a sub line or a status dot, trailing value + chevron.
struct MinorLinkRow: View {
    @EnvironmentObject private var hub: AccountHub
    @Environment(\.dynamicTypeSize) private var typeSize
    let symbol: String
    let tint: Color
    let title: CheinCopy
    var sub: CheinCopy?
    var status: (CheinCopy, CheinStatusDot.Tone)?
    var value: String?
    var divider = false
    var action: (() -> Void)?

    var body: some View {
        VStack(spacing: 0) {
            if divider { MinorHairline(inset: MinorMetric.rowInset + MinorMetric.well + 14) }
            if let action {
                Button(action: action) { row }
                    .buttonStyle(AccountPressStyle())
            } else {
                row.accessibilityElement(children: .combine)
            }
        }
    }

    private var row: some View {
        // QA-387: stacked at accessibility sizes.
        AccountRowLayout.line(typeSize, spacing: 14).callAsFunction {
            Image(systemName: symbol)
                .font(.chein(.body, weight: .semibold))
                .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                .foregroundStyle(CheinPaper.onSeal)
                .frame(width: MinorMetric.well, height: MinorMetric.well)
                .background(tint, in: CheinRadius.continuous(MinorMetric.wellRadius))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 4) {
                AccountRowTitle(text: hub.text(title))
                    .font(.chein(.body, weight: .semibold))
                    .foregroundStyle(CheinColor.textPrimary)
                if let sub {
                    Text(hub.text(sub))
                        .font(.chein(.subhead))
                        .foregroundStyle(CheinColor.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                if let status {
                    CheinStatusDot(hub.text(status.0), tone: status.1)
                }
            }
            .multilineTextAlignment(.leading)
            .frame(maxWidth: .infinity, alignment: .leading)
            if let value {
                Text(value)
                    .font(.chein(.body, weight: .semibold))
                    .foregroundStyle(CheinColor.textSecondary)
            }
            if action != nil {
                Image(systemName: "chevron.right")
                    .font(.chein(.footnote, weight: .semibold))
                    .foregroundStyle(CheinColor.textTertiary)
                    .accessibilityHidden(true)
            }
        }
        .padding(.horizontal, MinorMetric.rowInset)
        .padding(.vertical, 12)
        .frame(minHeight: MinorMetric.linkHeight)
        .contentShape(Rectangle())
    }
}

/// Signature moment of each result: seal, title, one line (`.mn-res` / `.mn-who`).
struct MinorResultHead: View {
    @EnvironmentObject private var hub: AccountHub
    let glyph: String
    var off = false
    var rotation: Double = -5
    let title: CheinCopy
    var sub: CheinCopy?
    var status: (CheinCopy, CheinStatusDot.Tone)?

    var body: some View {
        VStack(spacing: 10) {
            CheinSeal(glyph, size: MinorMetric.seal, rotation: rotation, off: off)
                .padding(.bottom, 2)
            Text(hub.text(title))
                .font(.chein(.title1, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
            if let sub {
                Text(hub.text(sub))
                    .font(.chein(.subhead))
                    .foregroundStyle(CheinColor.textSecondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if let status { CheinStatusDot(hub.text(status.0), tone: status.1) }
        }
        .frame(maxWidth: .infinity)
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, 8)
        .padding(.bottom, CheinSpace.titleToContent)
    }
}

/// 姓名 / 手机号 / 不包括 — what a guardian authorises, as rows.
struct MinorAuthList: View {
    let title: CheinCopy

    var body: some View {
        MinorSectionTitle(title: title)
        MinorCard {
            MinorLinkRow(symbol: "person.fill", tint: CheinPaper.leadWell, title: C("姓名", "Name"), sub: C("用于报名", "For sign-up"))
            MinorLinkRow(symbol: "phone.fill", tint: CheinPaper.leadWell, title: C("手机号", "Phone number"), sub: C("用于报名", "For sign-up"), divider: true)
            MinorLinkRow(symbol: "lock.fill", tint: CheinPaper.leadWell, title: C("不包括", "Not included"), sub: C("位置、照片、聊天、付款", "Location, photos, chats, payment"), divider: true)
        }
    }
}

/// 规则 row → system sheet with the rules as rows.
struct MinorRulesRow: View {
    @EnvironmentObject private var hub: AccountHub
    @State private var open = false

    var body: some View {
        MinorCard {
            MinorLinkRow(symbol: "info.circle", tint: CheinPaper.leadWell, title: C("规则", "Rules")) { open = true }
        }
        .padding(.top, CheinSpace.titleToContent)
        .sheet(isPresented: $open) { MinorRulesSheet().environmentObject(hub) }
    }
}

struct MinorRulesSheet: View {
    @EnvironmentObject private var hub: AccountHub
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        CheinSheetRoot {
            ScrollView {
                MinorCard {
                    ForEach(Array(L15MinorRules.rows.enumerated()), id: \.offset) { index, rule in
                        MinorLinkRow(symbol: "checkmark", tint: CheinPaper.leadWell, title: rule.0, sub: rule.1, divider: index > 0)
                    }
                }
                .padding(.top, 8)
                .padding(.bottom, CheinSpace.titleToContent)
            }
            .background(CheinColor.sheet.ignoresSafeArea())
            .navigationTitle(hub.text(C("规则", "Rules")))
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(hub.text(C("关闭", "Close"))) { dismiss() }
                        .foregroundStyle(CheinColor.textPrimary)
                }
            }
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
        .presentationBackground(CheinColor.sheet)
        .presentationCornerRadius(CheinRadius.sheet)
    }
}

/// 年 / 月 / 日 as three equal capsule cells (FORMS-REVOLUT split field). The value comes from the system
/// `DatePicker` (wheel) in a small sheet, so the date is always a real calendar date.
struct MinorBirthFields: View {
    @EnvironmentObject private var hub: AccountHub
    @Binding var birth: L15BirthDate?
    var helper: CheinCopy?
    var error: CheinCopy?
    /// Only 日 carries the error ring; the helper stays above the error line (proto forms-1219g age-gate f-error).
    var dayError = false
    var autoOpen = false
    @State private var picking = false
    @State private var draft = L15BirthDate(year: 2008, month: 1, day: 1).date

    var body: some View {
        VStack(alignment: .leading, spacing: CheinFormMetrics.helperGap) {
            CheinSplitFields {
                cell(C("年", "Year"), birth.map { "\($0.year)" }, marked: !dayError)
                cell(C("月", "Month"), birth.map { Self.twoDigits($0.month) }, marked: !dayError)
                cell(C("日", "Day"), birth.map { Self.twoDigits($0.day) }, marked: true)
            }
            if dayError, let helper {
                CheinFieldFooter(helper: hub.text(helper))
            }
            CheinFieldFooter(helper: dayError ? nil : helper.map(hub.text), error: error.map(hub.text))
        }
        .accessibilityElement(children: .contain)
        .onAppear { if autoOpen { open() } }
        .sheet(isPresented: $picking) { pickerSheet.environmentObject(hub) }
    }

    /// proto split fields show 06 / 15, 02 / 31.
    private static func twoDigits(_ value: Int) -> String {
        value < 10 ? "0\(value)" : "\(value)"
    }

    private func cell(_ label: CheinCopy, _ value: String?, marked: Bool) -> some View {
        CheinPickerField(hub.text(label), value: value, error: error == nil || !marked ? nil : "", compact: true) { open() }
            .accessibilityLabel(Text(hub.text(C("出生日期", "Date of birth"))))
            .accessibilityValue(Text(birth.map { $0.text(hub.lang) } ?? ""))
    }

    private func open() {
        if let birth { draft = birth.date }
        picking = true
        hub.pulse(.selection)
    }

    private var pickerSheet: some View {
        CheinSheetRoot {
            DatePicker(
                hub.text(C("出生日期", "Date of birth")),
                selection: $draft,
                in: (Calendar.current.date(byAdding: .year, value: -100, to: Date()) ?? Date.distantPast)...Date(),
                displayedComponents: .date
            )
            .modifier(MinorWheelStyle())
            .labelsHidden()
            .tint(CheinColor.accent)
            .frame(maxWidth: .infinity)
            .padding(.horizontal, CheinSpace.side)
            .navigationTitle(hub.text(C("出生日期", "Date of birth")))
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(hub.text(C("取消", "Cancel"))) { picking = false }
                        .foregroundStyle(CheinColor.textPrimary)
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(hub.text(C("完成", "Done"))) {
                        birth = L15BirthDate(draft)
                        picking = false
                        hub.pulse(.selection)
                    }
                    .fontWeight(.semibold)
                    .foregroundStyle(l15ConfirmInk)
                }
            }
            .background(CheinColor.sheet.ignoresSafeArea())
        }
        .presentationDetents([.height(340)])
        .presentationDragIndicator(.visible)
        .presentationBackground(CheinColor.sheet)
        .presentationCornerRadius(CheinRadius.sheet)
    }
}

/// System share sheet styled as the muted secondary capsule (请监护人授权 / 发给孩子).
struct MinorShareCapsule: View {
    @EnvironmentObject private var hub: AccountHub
    let title: CheinCopy
    let message: CheinCopy

    var body: some View {
        ShareLink(item: hub.text(message)) {
            Text(hub.text(title))
                .font(.chein(.body, weight: .semibold))
                .foregroundStyle(CheinColor.textPrimary)
                .frame(maxWidth: .infinity, minHeight: CheinFormMetrics.buttonHeight)
                .background(CheinColor.raised, in: Capsule(style: .continuous))
                .contentShape(Capsule(style: .continuous))
        }
        .buttonStyle(AccountPressStyle())
    }
}

/// Title + subtitle on the form pages, inside the lane's scroll (collapses into the nav bar).
struct MinorHeader: View {
    let title: CheinCopy
    var subtitle: CheinCopy?

    var body: some View {
        AccountLargeTitle(title: title, subtitle: subtitle)
    }
}

/// The wheel on iOS (the prototype's `.mn-wheel`); macOS has no wheel style.
struct MinorWheelStyle: ViewModifier {
    func body(content: Content) -> some View {
        #if os(iOS)
        content.datePickerStyle(.wheel)
        #else
        content.datePickerStyle(.graphical)
        #endif
    }
}

/// iOS 26 draws a `.confirmationAction` toolbar button filled with the inherited tint, which is white on the player
/// side (`cheinAccentTint`), so its label takes `primaryText` there and stays `textPrimary` below iOS 26.
private var l15ConfirmInk: Color {
    if #available(iOS 26.0, macOS 26.0, *) { return CheinColor.primaryText }
    return CheinColor.textPrimary
}
