import SwiftUI

// Additive kit for the Direction A 朱印 pages (proto/integrated-1218 core/a1-skin-1219f.js: `A1.head`, `A1.list` /
// `A1.row`, `A1.stats`, `A1.dot`, `A1.cuv`, the iOS segmented track). Sizes are the prototype's CSS px (= pt).

extension CheinPaper {
    // `--raised`, `--jade`, `--warn` are CheinPaper.raised / .jade / .warn (CheinPaper.swift).
    /// `--accent` / `--link`: avatar ring, selected tab, links (white since U10).
    public static let coral = accent
    /// Destructive row title (`.a1-row.ds`).
    public static let danger = CheinPalette.player.destructive
    /// Segmented track `rgba(120,120,128,.24)` and its thumb `#636366`.
    public static let segmentTrack = segTrack
    public static let segmentThumb = segThumb
    /// `--ink3` icon wells without their own tint (`.a1-row .li` default). (`well` is the 首页 photo well.)
    public static let leadWell = segmentThumb
    /// Icon well tints used by the prototype rows.
    public static let tintJade = tileGreen
    public static let tintGold = tileOchre
    public static let tintSlate = categoryTints[2]
    /// 漫游 root ticket stubs (`.xcx-ticket .stub.roam / .map / .team`) and the activity chip (`.xcx-ac .tag`).
    /// Neutral since U10 (the stub's label says which kind it is). A map's own-location dot is `location` (blue,
    /// map artwork), not `roamBlue`.
    public static let roamGreen = CheinPalette.player.textPrimary
    public static let roamBlue = CheinPalette.player.textTertiary
    public static let roamOrange = CheinPalette.player.warning
    public static let roamTag = CheinPalette.player.textSecondary
    /// The page margin of the 朱印 pages (`.a1-list` / `.a1-head`).
    public static let side = CheinPaperMetric.side
}

extension Font {
    /// `font: 700–800 Npx var(--sysd)` display numbers (64 pt stamp-book count, 28 pt stats); scales with `style`.
    public static func cheinNumber(_ size: CGFloat, relativeTo style: Font.TextStyle, weight: Font.Weight = .bold) -> Font {
        .cheinFigure(size, weight: weight, relativeTo: style)
    }
}

/// `A1.head`: 22 pt bold section title with an optional trailing `全部 ›` link (15 pt ink2).
public struct CheinPaperHead: View {
    private let title: String
    private let more: String?
    private let action: (() -> Void)?
    @Environment(\.dynamicTypeSize) private var typeSize

    public init(_ title: String, more: String? = nil, action: (() -> Void)? = nil) {
        self.title = title
        self.more = more
        self.action = action
    }

    public var body: some View {
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 0))
            : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: 12))
        layout {
            Text(title)
                .font(.chein(.title2, weight: .bold))
                .foregroundStyle(CheinPaper.ink)
                .accessibilityAddTraits(.isHeader)
                .frame(maxWidth: .infinity, alignment: .leading)
            if let more, let action {
                Button(action: action) {
                    HStack(spacing: 3) {
                        Text(more)
                        Image(systemName: "chevron.right")
                            .font(.chein(.caption, weight: .semibold))
                            .opacity(0.7)
                            .accessibilityHidden(true)
                    }
                    .font(.chein(.subhead, weight: .medium))
                    .foregroundStyle(CheinPaper.ink2)
                    .frame(minHeight: 44)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, CheinPaper.side)
        .padding(.bottom, 12 - 6)
    }
}

/// `A1.dot`: a 7 pt coloured dot plus the word (13 pt ink2). State is never colour alone: the word is always there.
public struct CheinStatusDot: View {
    public enum Tone: Sendable { case ok, warn, red, off }
    private let word: String
    private let tone: Tone

    public init(_ word: String, tone: Tone = .ok) {
        self.word = word
        self.tone = tone
    }

    public var body: some View {
        HStack(spacing: 6) {
            mark
                .frame(width: 7, height: 7)
                .accessibilityHidden(true)
            Text(word)
                .font(.chein(.footnote))
                .foregroundStyle(CheinPaper.ink2)
        }
    }

    /// U10: the tones are greys now, so they also differ by shape — ok a filled dot, warn a ring, red (hot) a filled
    /// diamond, off a small grey dot. Still never red: `.red` is the `--a1-hot` emphasis, not an error.
    @ViewBuilder private var mark: some View {
        switch tone {
        case .ok: Circle().fill(CheinPaper.jade)
        case .warn: Circle().strokeBorder(CheinPaper.warn, lineWidth: 1.5)
        case .red: Rectangle().fill(CheinPaper.coral).rotationEffect(.degrees(45)).scaleEffect(0.8)
        case .off: Circle().fill(CheinPaper.ink3).scaleEffect(0.75)
        }
    }
}

/// `.a1-list` is `CheinPaperList(radius: CheinPaperMetric.a1Radius)` (CheinPaper.swift): the inset card (#1C1C1E,
/// 20 pt corners) that holds `CheinPaperA1Row`s.

/// `.a1-row` leading media.
public enum CheinPaperLead {
    case none
    /// 56 × 56 (or 76 × 56 `wide`) picture with 12 pt corners; `round` is a 56 pt circle.
    case picture(AnyView, wide: Bool = false, round: Bool = false)
    /// 30 pt tinted icon well with a white SF Symbol.
    case icon(String, tint: Color)
    /// 40 pt seal (30 pt in a dense row).
    case seal(String, angle: Double = 0, stamped: Bool = true)
    /// R4 `.r4-li`: 36 pt well (10 pt corners, `--raised`) with an ink symbol; the row title is 500 weight.
    case well(String)
}

/// `.a1-row`: 72 pt (dense 56 pt) row — leading media, 17 pt title + one 15 pt line, trailing value, chevron.
/// Hairlines start under the text column (86 pt, dense 60 pt) as in the prototype.
public struct CheinPaperA1Row<Value: View>: View {
    private let lead: CheinPaperLead
    private let title: String
    private let sub: String?
    private let dense: Bool
    private let destructive: Bool
    private let chevron: Bool
    private let divider: Bool
    private let value: Value
    private let action: (() -> Void)?
    @State private var taps = 0
    @Environment(\.dynamicTypeSize) private var typeSize

    public init(
        lead: CheinPaperLead = .none,
        title: String,
        sub: String? = nil,
        dense: Bool = false,
        destructive: Bool = false,
        chevron: Bool = true,
        divider: Bool = false,
        action: (() -> Void)? = nil,
        @ViewBuilder value: () -> Value
    ) {
        self.lead = lead
        self.title = title
        self.sub = sub
        self.dense = dense
        self.destructive = destructive
        self.chevron = chevron
        self.divider = divider
        self.action = action
        self.value = value()
    }

    public var body: some View {
        Group {
            if let action {
                Button {
                    taps += 1
                    action()
                } label: { row }
                .buttonStyle(CheinPaperA1RowPress())
                .cheinHaptic(.selection, trigger: taps)
            } else {
                row.accessibilityElement(children: .combine)
            }
        }
        .overlay(alignment: .top) {
            if divider {
                Rectangle()
                    .fill(CheinPaper.line)
                    .frame(height: 0.5)
                    .padding(.leading, dividerInset)
                    .accessibilityHidden(true)
            }
        }
    }

    private var dividerInset: CGFloat {
        switch lead {
        case .none: 16
        case .picture(_, let wide, _): wide ? 106 : 86
        case .icon, .seal: dense ? 60 : 86
        case .well: 68
        }
    }

    private var titleWeight: Font.Weight {
        if dense { return .regular }
        if case .well = lead { return .medium }
        return .semibold
    }

    private var row: some View {
        HStack(alignment: .center, spacing: 14) {
            leadView
            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(.chein(.body, weight: titleWeight))
                    .foregroundStyle(destructive ? CheinPaper.danger : CheinPaper.ink)
                if let sub, !sub.isEmpty {
                    Text(sub)
                        .font(.chein(.subhead))
                        .foregroundStyle(CheinPaper.ink2)
                }
                // Beside the title there is no room for a value at accessibility sizes.
                if typeSize.isAccessibilitySize { trailingValue }
            }
            .multilineTextAlignment(.leading)
            .frame(maxWidth: .infinity, alignment: .leading)
            if !typeSize.isAccessibilitySize { trailingValue }
            if chevron {
                Image(systemName: "chevron.right")
                    .font(.chein(.footnote, weight: .semibold))
                    .foregroundStyle(CheinPaper.ink3)
                    .opacity(0.8)
                    .accessibilityHidden(true)
            }
        }
        .padding(.vertical, 10)
        .padding(.horizontal, 16)
        .frame(minHeight: dense ? 56 : 72)
        .contentShape(Rectangle())
    }

    private var trailingValue: some View {
        value
            .font(.chein(.subhead))
            .foregroundStyle(CheinPaper.ink2)
    }

    @ViewBuilder private var leadView: some View {
        switch lead {
        case .none:
            EmptyView()
        case .picture(let picture, let wide, let round):
            picture
                .frame(width: wide ? 76 : 56, height: 56)
                .background(CheinPaper.raised)
                .clipShape(round ? AnyShape(Circle()) : AnyShape(RoundedRectangle(cornerRadius: 12, style: .continuous)))
                .accessibilityHidden(true)
        case .icon(let symbol, let tint):
            Image(systemName: symbol)
                .font(.chein(.subhead, weight: .semibold))
                .cheinBarText()
                .foregroundStyle(.white)
                .frame(width: 30, height: 30)
                .background(tint, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                .accessibilityHidden(true)
        case .seal(let glyph, let angle, let stamped):
            CheinPaperSeal(glyph, size: dense ? 30 : 40, angle: angle, stamped: stamped)
        case .well(let symbol):
            Image(systemName: symbol)
                .font(.chein(.body, weight: .medium))
                .cheinBarText()
                .foregroundStyle(CheinPaper.ink)
                .frame(width: 36, height: 36)
                .background(CheinPaper.raised, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                .accessibilityHidden(true)
        }
    }
}

extension CheinPaperA1Row where Value == EmptyView {
    public init(
        lead: CheinPaperLead = .none,
        title: String,
        sub: String? = nil,
        dense: Bool = false,
        destructive: Bool = false,
        chevron: Bool = true,
        divider: Bool = false,
        action: (() -> Void)? = nil
    ) {
        self.init(lead: lead, title: title, sub: sub, dense: dense, destructive: destructive, chevron: chevron,
                  divider: divider, action: action) { EmptyView() }
    }
}

/// `.a1-row:active`: the press fill.
public struct CheinPaperA1RowPress: ButtonStyle {
    public init() {}
    public func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .background(configuration.isPressed ? CheinPaper.press : Color.clear)
            .animation(.easeOut(duration: 0.15), value: configuration.isPressed)
    }
}

/// One cell of `A1.stats`: 28 pt bold value with an optional 15 pt unit, 13 pt label under it, leading aligned.
public struct CheinPaperStat: Identifiable {
    public let id: String
    public let value: String
    public let unit: String?
    public let label: String
    public let action: (() -> Void)?

    public init(_ label: String, value: String, unit: String? = nil, action: (() -> Void)? = nil) {
        self.id = label
        self.value = value
        self.unit = unit
        self.label = label
        self.action = action
    }
}

/// `A1.stats`: equal columns of value + label (NRC activity detail). At accessibility sizes a column is narrower than
/// one word, so each figure becomes a row: label leading, value trailing.
public struct CheinPaperStats: View {
    private let items: [CheinPaperStat]
    private let size: CGFloat
    private let columns: Int?
    @Environment(\.dynamicTypeSize) private var typeSize

    /// `size` 28 is `.a1-stats`; R4 `.r4-stats` is 30, `.r4-stats.big` 40. `columns` wraps the cells into rows
    /// (R4 `--c`, 18 pt row gap, 12 pt column gap); nil keeps one row.
    public init(_ items: [CheinPaperStat], size: CGFloat = 28, columns: Int? = nil) {
        self.items = items
        self.size = size
        self.columns = columns
    }

    public var body: some View {
        Group {
            if typeSize.isAccessibilitySize {
                VStack(spacing: 0) {
                    ForEach(items) { item in cell(item) }
                }
            } else if let columns {
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: Self.gap, alignment: .leading), count: columns),
                          alignment: .leading, spacing: 18) {
                    ForEach(items) { item in cell(item) }
                }
            } else {
                // 12 pt between two figures, as the grid's column gap: a long value with a unit no longer touches the next.
                HStack(alignment: .top, spacing: Self.gap) {
                    ForEach(items) { item in
                        cell(item).frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
            }
        }
        .padding(.horizontal, CheinPaper.side)
    }

    /// The least space between two figures of one row.
    static let gap: CGFloat = 12

    @ViewBuilder private func cell(_ item: CheinPaperStat) -> some View {
        // A figure that does not fit its column gets smaller (value and unit alike) instead of reaching the next one.
        let figure = HStack(alignment: .firstTextBaseline, spacing: 3) {
            Text(item.value)
                .font(.cheinNumber(size, relativeTo: .title))
                .monospacedDigit()
                .foregroundStyle(CheinPaper.ink)
            if let unit = item.unit, !unit.isEmpty {
                Text(unit)
                    .font(.chein(.subhead, weight: .semibold))
                    .foregroundStyle(CheinPaper.ink2)
            }
        }
        .lineLimit(1)
        .minimumScaleFactor(typeSize.isAccessibilitySize ? 0.5 : 0.6)
        let label = Text(item.label)
            .font(.chein(.footnote))
            .foregroundStyle(CheinPaper.ink2)
        let content = Group {
            if typeSize.isAccessibilitySize {
                HStack(alignment: .firstTextBaseline, spacing: 12) {
                    label.frame(maxWidth: .infinity, alignment: .leading)
                    figure
                }
            } else {
                VStack(alignment: .leading, spacing: 4) {
                    figure
                    label
                }
            }
        }
        .padding(.vertical, 4)
        .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
        .contentShape(Rectangle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("\(item.label) \(item.value)\(item.unit ?? "")"))
        if let action = item.action {
            Button(action: action) { content }
                .buttonStyle(.plain)
                .accessibilityAddTraits(.isButton)
        } else {
            content
        }
    }
}

/// `A1.cuv`: ContentUnavailableView on the 朱印 skin — 40 pt symbol, 20 pt title, one line, one small action.
public struct CheinPaperUnavailable: View {
    private let symbol: String
    private let title: String
    private let detail: String?
    private let actionTitle: String?
    private let action: (() -> Void)?

    public init(symbol: String, title: String, detail: String? = nil, actionTitle: String? = nil, action: (() -> Void)? = nil) {
        self.symbol = symbol
        self.title = title
        self.detail = detail
        self.actionTitle = actionTitle
        self.action = action
    }

    public var body: some View {
        VStack(spacing: 8) {
            Image(systemName: symbol)
                .font(.chein(.largeTitle))
                .foregroundStyle(CheinPaper.ink3)
                .padding(.bottom, 6)
                .accessibilityHidden(true)
            Text(title)
                .font(.chein(.title3, weight: .bold))
                .foregroundStyle(CheinPaper.ink)
            if let detail {
                Text(detail)
                    .font(.chein(.subhead))
                    .foregroundStyle(CheinPaper.ink2)
            }
            if let actionTitle, let action {
                Button(action: action) {
                    Text(actionTitle)
                        .font(.chein(.subhead, weight: .semibold))
                        .foregroundStyle(CheinPaper.onPrimary)
                        .padding(.horizontal, 20)
                        .frame(minHeight: 44)
                        .background(CheinPaper.primary, in: Capsule())
                        .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .padding(.top, 12)
            }
        }
        .multilineTextAlignment(.center)
        .frame(maxWidth: .infinity)
        .padding(.vertical, 56)
        .padding(.horizontal, 32)
    }
}

/// R4 `.r4-gh` / `.a1-gt`: the 13 pt group title above an inset list (30 pt above, 36 pt in, 8 pt below).
public struct CheinPaperGroupTitle: View {
    private let title: String

    public init(_ title: String) { self.title = title }

    public var body: some View {
        Text(title)
            .font(.chein(.footnote))
            .foregroundStyle(CheinPaper.ink3)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 36)
            .padding(.top, 30)
            .padding(.bottom, 8)
            .accessibilityAddTraits(.isHeader)
    }
}

/// R4 `.r4-tools button`: equal 40 pt capsules (`--r4-fill`), 14 pt medium label beside a 16 pt symbol.
public struct CheinPaperPillStyle: ButtonStyle {
    public init() {}
    public func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.chein(.subhead, weight: .medium))
            .foregroundStyle(CheinPaper.ink)
            .frame(maxWidth: .infinity, minHeight: 44)
            .background(CheinPaper.ink.opacity(configuration.isPressed ? 0.14 : 0.08), in: Capsule())
            .contentShape(Capsule())
            .modifier(CheinDisabledLook())
    }
}
