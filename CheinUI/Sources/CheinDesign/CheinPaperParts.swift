import SwiftUI

// Additive kit parts folded in from the 12-20 lane kit requests (U10c). Each one replaced two or more lane-private
// copies; colours are `CheinPaper` / `CheinPalette` roles only.

// MARK: - Moment title

/// `.r5-moment` / `.r4-moment` / `.bpr-h`: an optional accent kicker over a 32 pt serif title at 900 with
/// `letter-spacing:.5px` (proto `bets-passport/00-r5a-kit.js:164`). Replaces `L04Moment`, `L05RptMoment` and the
/// moment in `L20Play/Hub.swift`. Side margin is the caller's.
public struct CheinPlayMoment: View {
    private let title: String
    private let kicker: String?
    private let size: CGFloat

    public init(_ title: String, kicker: String? = nil, size: CGFloat = 32) {
        self.title = title
        self.kicker = kicker
        self.size = size
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            if let kicker, !kicker.isEmpty {
                Text(kicker)
                    .font(.chein(.footnote, weight: .semibold))
                    .foregroundStyle(CheinPaper.accent)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Text(title)
                .font(.cheinSerif(size, relativeTo: .largeTitle))
                .tracking(CheinPaperMetric.serifTracking)
                .foregroundStyle(CheinPaper.ink)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Key-value row

/// `.r2-kv` / club-office key-value card row: title leading in ink, value trailing in ink2 (tabular digits), an optional
/// chevron when it acts. ≥ 52 pt, 16 pt sides; rows inside a `CheinPaperList` draw the top hairline with `separator`.
/// Replaces `L11KVRow` and the key-value rows in `L09ClubOffice/CheckinParts.swift`.
public struct CheinPaperKeyValueRow: View {
    private let title: String
    private let value: String
    private let separator: Bool
    private let action: (() -> Void)?

    public init(_ title: String, value: String, separator: Bool = false, action: (() -> Void)? = nil) {
        self.title = title
        self.value = value
        self.separator = separator
        self.action = action
    }

    public var body: some View {
        Group {
            if let action {
                Button(action: action) { row }
                    .buttonStyle(CheinPaperRowPress())
            } else {
                row.accessibilityElement(children: .combine)
            }
        }
        .overlay(alignment: .top) {
            if separator { CheinPaperHairline() }
        }
    }

    private var row: some View {
        HStack(spacing: 12) {
            Text(title)
                .font(.chein(.body))
                .foregroundStyle(CheinPaper.ink)
                .fixedSize(horizontal: false, vertical: true)
                .layoutPriority(1)
            Spacer(minLength: 12)
            Text(value)
                .font(.chein(.body))
                .foregroundStyle(CheinPaper.ink2)
                .monospacedDigit()
                .multilineTextAlignment(.trailing)
                .fixedSize(horizontal: false, vertical: true)
            if action != nil {
                Image(systemName: "chevron.right")
                    .font(.chein(.footnote, weight: .semibold))
                    .foregroundStyle(CheinPaper.ink3)
                    .accessibilityHidden(true)
            }
        }
        .padding(.vertical, 10)
        .padding(.horizontal, 16)
        .frame(maxWidth: .infinity, minHeight: 52, alignment: .leading)
        .contentShape(Rectangle())
    }
}

// MARK: - Single choice

/// The accent radio disc of `pickRow` / `.r2-radio`: a filled accent circle with a check when on, an ink3 ring off.
/// U10: the accent fill is white, so the check is `onAccent` (black).
public struct CheinPaperRadio: View {
    private let isOn: Bool

    public init(isOn: Bool) { self.isOn = isOn }

    public var body: some View {
        Image(systemName: "checkmark")
            .font(.chein(.caption, weight: .bold))
            .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
            .foregroundStyle(isOn ? CheinPaper.onAccent : Color.clear)
            .frame(width: 24, height: 24)
            .background {
                if isOn {
                    Circle().fill(CheinPaper.accent)
                } else {
                    Circle().strokeBorder(CheinPaper.ink3, lineWidth: 1.5)
                }
            }
            .animation(CheinMotion.press, value: isOn)
            .accessibilityHidden(true)
    }
}

/// One row of a single-choice group in a card (`CheinPaperList`): optional lead symbol tile, title + detail, and the
/// selection mark — `.check` a trailing accent checkmark (messages / discord), `.radio` a leading accent radio
/// (checkout, club office). Hairline from the text to the trailing edge when `separator`. A button with
/// `.isSelected`, `.selection` haptic on change. Replaces `DiscordChoice` / `DiscordRadioRow`, `L06PeopleRadioCell`,
/// `L11PickRow` and the club-office accent radio.
public struct CheinPaperChoiceRow: View {
    public enum Mark: Sendable { case check, radio }

    private let title: String
    private let detail: String?
    private let symbol: String?
    private let isOn: Bool
    private let mark: Mark
    private let separator: Bool
    private let action: () -> Void

    public init(
        _ title: String,
        detail: String? = nil,
        symbol: String? = nil,
        isOn: Bool,
        mark: Mark = .check,
        separator: Bool = false,
        action: @escaping () -> Void
    ) {
        self.title = title
        self.detail = detail
        self.symbol = symbol
        self.isOn = isOn
        self.mark = mark
        self.separator = separator
        self.action = action
    }

    public var body: some View {
        Button(action: action) {
            HStack(spacing: 12) {
                if mark == .radio { CheinPaperRadio(isOn: isOn) }
                if let symbol {
                    Image(systemName: symbol)
                        .font(.chein(.subhead, weight: .semibold))
                        .cheinBarText()
                        .foregroundStyle(CheinPaper.ink)
                        .frame(width: 36, height: 36)
                        .background(CheinPaper.fill, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                        .accessibilityHidden(true)
                }
                HStack(spacing: 12) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(title)
                            .font(.chein(.body, weight: .semibold))
                            .foregroundStyle(CheinPaper.ink)
                            .fixedSize(horizontal: false, vertical: true)
                        if let detail, !detail.isEmpty {
                            Text(detail)
                                .font(.chein(.footnote))
                                .foregroundStyle(CheinPaper.ink2)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.vertical, 12)
                    if mark == .check {
                        Image(systemName: "checkmark")
                            .font(.chein(.body, weight: .semibold))
                            .foregroundStyle(CheinPaper.accent)
                            .opacity(isOn ? 1 : 0)
                            .accessibilityHidden(true)
                    }
                }
                .padding(.trailing, 16)
                .overlay(alignment: .top) {
                    if separator {
                        Rectangle().fill(CheinPaper.line).frame(height: 0.5).accessibilityHidden(true)
                    }
                }
            }
            .padding(.leading, 16)
            .frame(maxWidth: .infinity, minHeight: 56, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(CheinPaperRowPress())
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(isOn ? [.isButton, .isSelected] : [.isButton])
        .cheinHaptic(.selection, trigger: isOn)
    }
}

// MARK: - Sheet Close (leading)

extension View {
    /// UI-STANDARD §4.2: a system sheet's Close / Cancel sits leading, in `.cancellationAction`, in ink (never system
    /// blue). It is the system's ✕, as on every other sheet; `title` is the word VoiceOver reads (and the button itself
    /// before iOS 26). Apply inside the sheet's `NavigationStack`. Replaces `L03SheetNav`'s close, the L10 hand-drawn closes and
    /// `L18SheetHost`'s; `CheinTallSheet` keeps its round × for existing call sites.
    public func cheinSheetClose(_ title: String, action: @escaping () -> Void) -> some View {
        toolbar {
            ToolbarItem(placement: .cancellationAction) {
                CheinSheetCloseButton(title: title, action: action)
            }
        }
    }
}

private struct CheinSheetCloseButton: View {
    let title: String
    let action: () -> Void

    var body: some View {
        if #available(iOS 26.0, macOS 26.0, *) {
            Button(role: .close, action: action)
                .accessibilityLabel(Text(title))
        } else {
            Button(title, action: action)
                .foregroundStyle(CheinPaper.ink)
        }
    }
}

// MARK: - Previews

private struct CheinPaperPartsPreview: View {
    @State private var pick = 0
    @State private var sheet = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                CheinPlayMoment("城市护照", kicker: "上海 · 探索者")
                    .padding(.horizontal, CheinSpace.side)
                CheinPaperList(side: CheinSpace.side) {
                    CheinPaperKeyValueRow("订单号", value: "C7-20261220-0012")
                    CheinPaperKeyValueRow("支付方式", value: "微信支付", separator: true) {}
                }
                CheinPaperList(side: CheinSpace.side) {
                    ForEach(0..<3, id: \.self) { i in
                        CheinPaperChoiceRow(["公开", "仅成员", "仅自己"][i], detail: "谁能看到", symbol: "eye",
                                            isOn: pick == i, separator: i > 0) { pick = i }
                    }
                }
                CheinPaperList(side: CheinSpace.side) {
                    ForEach(0..<2, id: \.self) { i in
                        CheinPaperChoiceRow(["单人票", "双人票"][i], detail: "¥68", isOn: pick == i, mark: .radio,
                                            separator: i > 0) { pick = i }
                    }
                }
                Button("打开面板") { sheet = true }
                    .buttonStyle(CheinPaperPillStyle())
                    .padding(.horizontal, CheinSpace.side)
            }
            .padding(.vertical, 24)
        }
        .background(CheinPaper.ground)
        .sheet(isPresented: $sheet) {
            NavigationStack {
                CheinPaper.ground.ignoresSafeArea()
                    .navigationTitle("设置")
                    .navigationBarTitleDisplayModeInlineIfAvailable()
                    .cheinSheetClose("关闭") { sheet = false }
            }
        }
    }
}

private extension View {
    @ViewBuilder
    func navigationBarTitleDisplayModeInlineIfAvailable() -> some View {
        #if os(iOS)
        navigationBarTitleDisplayMode(.inline)
        #else
        self
        #endif
    }
}

#Preview("Kit requests · moment, key-value, choice, sheet close") {
    CheinPaperPartsPreview()
}
