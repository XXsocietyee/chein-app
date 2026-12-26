import SwiftUI

/// Direction A 朱印 (proto/integrated-1218 `core/a1-skin-1219f.js`): the black player canvas and its kit (neutral since U10).
/// handoff/NATIVE-HTML-PARITY-1220.md: the HTML is the visual spec; these draw it, the system supplies behaviour.
public enum CheinSealTone {
    // One palette (CheinPalette.player): the seal kit reads the same roles as every other page.
    public static let ground = CheinPalette.player.ground
    public static let card = CheinPalette.player.surface
    public static let raised = CheinPalette.player.raised
    public static let ink = CheinPalette.player.textPrimary
    public static let ink2 = CheinPalette.player.textSecondary
    public static let ink3 = CheinPalette.player.textTertiary
    public static let line = CheinPalette.player.separator
    public static let press = CheinPalette.player.textPrimary.opacity(0.06)
    public static let accent = CheinPalette.player.accent
    public static let seal = CheinPalette.player.seal
    /// Glyph on the grey seal (white). A glyph on an `accent` / `jade` fill is `onAccent` (black).
    public static let onSeal = CheinPalette.player.textPrimary
    public static let onAccent = CheinPalette.player.primaryText
    public static let jade = CheinPalette.player.success
    public static let warn = CheinPalette.player.warning
    /// Light card (light system grey).
    public static let paper = CheinPalette.merchant.ground
    /// `.a1-row .li` tints: grey tiles under a white glyph (the row is told by its symbol and title).
    public static let tileStone = Color(red: 0x63 / 255, green: 0x63 / 255, blue: 0x66 / 255)
    public static let tileJade = CheinPalette.player.strong
    public static let tileGold = CheinPalette.player.strong
    /// `.a1-pass` corner wash: radial seal grey at 20 %.
    public static let passWash = CheinPalette.player.seal.opacity(0.20)
}

/// The state of one mark in a grid that shows lit AND unlit marks side by side: stamps of a book or a season, station
/// letters, streak days (coordinator K2 on #900). A single decorative seal without an unlit neighbour (ceremony,
/// header, letter) keeps `CheinSealTone.seal`.
public enum CheinMarkState: Sendable, Hashable {
    /// Stamped, walked, reached.
    case lit
    /// Not yet.
    case unlit
    /// The next one: dashed white outline (as before).
    case next
}

/// The one pair of roles for lit / unlit marks (plus the next one), so lit and unlit read apart without hue.
/// test_mark_tone_contrast.py reads these values: glyphs 3:1 or more on their tile, lit and unlit tiles 3:1 apart.
public enum CheinMarkTone {
    /// Lit: white tile, black glyph (as the club-live-board station letters).
    public static let litTile = rgb(0xFFFFFF)
    public static let litGlyph = rgb(0x000000)
    /// Unlit: dark tile, grey outline, grey glyph.
    public static let unlitTile = rgb(0x1C1C1E)
    public static let unlitLine = rgb(0x8E8E93)
    public static let unlitGlyph = rgb(0x8E8E93)
    /// Next: no tile of its own over the dark ground, dashed white outline, white glyph.
    public static let nextTile = Color.clear
    public static let nextLine = rgb(0xFFFFFF)
    public static let nextGlyph = rgb(0xFFFFFF)
    /// The dash of the next one's outline.
    public static let nextDash: [CGFloat] = [4, 3]

    public static func tile(_ state: CheinMarkState) -> Color {
        switch state {
        case .lit: litTile
        case .unlit: unlitTile
        case .next: nextTile
        }
    }

    public static func glyph(_ state: CheinMarkState) -> Color {
        switch state {
        case .lit: litGlyph
        case .unlit: unlitGlyph
        case .next: nextGlyph
        }
    }

    /// The outline; a lit mark has none.
    public static func line(_ state: CheinMarkState) -> Color {
        switch state {
        case .lit: Color.clear
        case .unlit: unlitLine
        case .next: nextLine
        }
    }

    /// What VoiceOver says for one mark.
    public static func label(_ lit: Bool) -> CheinCopy {
        lit ? CheinCopy(zh: "已点亮", en: "Lit") : CheinCopy(zh: "未点亮", en: "Not lit")
    }

    private static func rgb(_ hex: UInt32) -> Color {
        Color(red: Double((hex >> 16) & 0xFF) / 255, green: Double((hex >> 8) & 0xFF) / 255, blue: Double(hex & 0xFF) / 255)
    }
}

public enum CheinSealMetric {
    /// `.a1-pad` / list side inset.
    public static let side = CheinPaperMetric.side
    /// `.a1-sec` margin-top.
    public static let section: CGFloat = 32
    /// `.a1-list` / `.a1-fcard .im` corner.
    public static let group: CGFloat = 20
    /// `.a1-pass` / `.a1-season` corner.
    public static let hero: CGFloat = 24
    /// `.a1-cta` height.
    public static let cta: CGFloat = 54
    /// `.a1-row` / `.a1-row.dn` heights.
    public static let row: CGFloat = 72
    public static let denseRow: CGFloat = 56
    /// `.a1-stamp` paper margin and perforation pitch / hole radius.
    public static let stampPaper: CGFloat = 6
    public static let perforationPitch: CGFloat = 8
    public static let perforationHole: CGFloat = 2.75
}

extension Font {
    /// The seal glyph face (`.a1-seal i{font:900 … var(--a1-serif)}`): the bundled Noto Serif SC Black, scaled with
    /// Dynamic Type. (Was Songti SC, which iOS does not ship by default, so the glyph fell back to the sans face.)
    public static func cheinSeal(size: CGFloat) -> Font {
        .custom(CheinSerifFace.display, size: size, relativeTo: .body)
    }

    /// The big progress number (`.a1-pass-n b`, 800 64 pt display, tabular), scaled with Dynamic Type.
    public static func cheinSealNumber(size: CGFloat) -> Font {
        .cheinFigure(size, weight: .heavy, relativeTo: .largeTitle).monospacedDigit()
    }
}

/// `.a1-seal`: a 方印 — grey seal tile, inner hairline frame, serif glyph; `off` is the dashed outline.
/// `grid`: the seal sits next to unlit neighbours, so it takes the lit / unlit roles of `CheinMarkTone`.
public struct CheinSeal: View {
    let glyph: String
    let size: CGFloat
    let rotation: Double
    let off: Bool
    let grid: Bool

    public init(_ glyph: String, size: CGFloat = 28, rotation: Double = 0, off: Bool = false, grid: Bool = false) {
        self.glyph = glyph
        self.size = size
        self.rotation = rotation
        self.off = off
        self.grid = grid
    }

    public var body: some View {
        let corner = size * 0.12
        let mark: CheinMarkState = off ? .unlit : .lit
        let tone = grid ? CheinMarkTone.glyph(mark) : (off ? CheinSealTone.ink3 : CheinSealTone.onSeal)
        RoundedRectangle(cornerRadius: corner, style: .continuous)
            .fill(grid ? CheinMarkTone.tile(mark) : (off ? Color.clear : CheinSealTone.seal))
            .overlay {
                if off {
                    RoundedRectangle(cornerRadius: corner, style: .continuous)
                        .strokeBorder(grid ? CheinMarkTone.unlitLine : CheinSealTone.ink3, lineWidth: 1.2)
                }
            }
            .overlay {
                RoundedRectangle(cornerRadius: 2, style: .continuous)
                    .strokeBorder(tone.opacity(off ? 0.35 : 0.55), style: StrokeStyle(lineWidth: 1, dash: off ? [3, 2] : []))
                    .padding(size * 0.08)
            }
            .overlay {
                Text(verbatim: glyph)
                    .font(.cheinSeal(size: size * 0.56))
                    .dynamicTypeSize(.large)
                    .foregroundStyle(tone)
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
            }
            .frame(width: size, height: size)
            .shadow(color: off ? .clear : Color.black.opacity(0.08), radius: 0, y: 1)
            .rotationEffect(.degrees(rotation))
            .accessibilityHidden(true)
    }
}

/// The paper of `.a1-stamp`: the CSS mask punches a hole at every 8 pt grid point; only the ones that reach into the
/// 6 pt paper band show (the picture covers the rest).
public struct CheinPerforatedPaper: Shape {
    public init() {}

    public func path(in rect: CGRect) -> Path {
        let pitch = CheinSealMetric.perforationPitch
        let r = CheinSealMetric.perforationHole
        let band = CheinSealMetric.stampPaper
        let inner = rect.insetBy(dx: band, dy: band)
        var holes = Path()
        for i in 0...Int((rect.width + r) / pitch) {
            for j in 0...Int((rect.height + r) / pitch) {
                let hole = CGRect(x: rect.minX + CGFloat(i) * pitch - r, y: rect.minY + CGFloat(j) * pitch - r, width: r * 2, height: r * 2)
                if !inner.contains(hole) { holes.addEllipse(in: hole) }
            }
        }
        return Path(rect).subtracting(holes)
    }
}

/// `.a1-stamp`: a perforated postage stamp framing its own picture (6 pt paper, hairline inside the frame).
public struct CheinStamp<Picture: View>: View {
    let width: CGFloat
    let height: CGFloat
    let picture: Picture

    public init(width: CGFloat, height: CGFloat, @ViewBuilder picture: () -> Picture) {
        self.width = width
        self.height = height
        self.picture = picture()
    }

    public var body: some View {
        CheinPerforatedPaper()
            .fill(CheinSealTone.paper)
            .overlay {
                picture
                    .frame(width: width - CheinSealMetric.stampPaper * 2, height: height - CheinSealMetric.stampPaper * 2)
                    .clipped()
                    .overlay(Rectangle().strokeBorder(Color.black.opacity(0.12), lineWidth: 0.5))
            }
            .frame(width: width, height: height)
    }
}

/// `.a1-head`: section title (22 bold) with the trailing 全部 › link.
public struct CheinSealSectionHeader: View {
    let title: String
    let more: String?
    let action: (() -> Void)?
    @Environment(\.dynamicTypeSize) private var typeSize

    public init(_ title: String, more: String? = nil, action: (() -> Void)? = nil) {
        self.title = title
        self.more = more
        self.action = action
    }

    public var body: some View {
        CheinLargeText.line(typeSize, alignment: .firstTextBaseline, spacing: 12, stacked: 0) {
            Text(verbatim: title)
                .font(.chein(.title2, weight: .bold))
                .foregroundStyle(CheinSealTone.ink)
                .accessibilityAddTraits(.isHeader)
            if !typeSize.isAccessibilitySize { Spacer(minLength: 0) }
            if let more, let action {
                Button(action: action) {
                    HStack(spacing: 3) {
                        Text(verbatim: more)
                        Image(systemName: "chevron.right")
                            .font(.chein(.caption, weight: .semibold))
                            .opacity(0.7)
                            .accessibilityHidden(true)
                    }
                    .font(.chein(.subhead, weight: .medium))
                    .foregroundStyle(CheinSealTone.ink2)
                    .frame(minHeight: CheinHit.minimum)
                    .contentShape(Rectangle())
                }
                .buttonStyle(CheinSealPressStyle(fade: true))
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, CheinSealMetric.side)
    }
}

/// `.a1-row` leading media.
public enum CheinSealLead {
    case icon(String, tint: Color)
    case picture(AnyView)
    case none
}

/// One `.a1-row`: leading tile or picture, title (+ subtitle), trailing value and chevron.
public struct CheinSealRowModel: Identifiable {
    public let id: String
    public let lead: CheinSealLead
    public let title: String
    public let subtitle: AnyView?
    public let value: String?
    public let dense: Bool
    public let action: () -> Void

    public init(id: String, lead: CheinSealLead, title: String, subtitle: AnyView? = nil, value: String? = nil,
                dense: Bool = false, action: @escaping () -> Void) {
        self.id = id
        self.lead = lead
        self.title = title
        self.subtitle = subtitle
        self.value = value
        self.dense = dense
        self.action = action
    }
}

/// `.a1-list`: an inset card of `.a1-row`s with hairlines inset past the leading media.
public struct CheinSealList: View {
    let rows: [CheinSealRowModel]
    @Environment(\.dynamicTypeSize) private var typeSize

    public init(_ rows: [CheinSealRowModel]) {
        self.rows = rows
    }

    public var body: some View {
        VStack(spacing: 0) {
            ForEach(Array(rows.enumerated()), id: \.element.id) { index, row in
                Button(action: row.action) { label(row) }
                    .buttonStyle(CheinSealRowStyle())
                    .overlay(alignment: .top) {
                        if index > 0 {
                            CheinSealTone.line.frame(height: 0.5).padding(.leading, row.dense ? 60 : 86)
                        }
                    }
                    .accessibilityIdentifier("seal.row." + row.id)
            }
        }
        .background(CheinSealTone.card, in: RoundedRectangle(cornerRadius: CheinSealMetric.group, style: .continuous))
        .clipShape(RoundedRectangle(cornerRadius: CheinSealMetric.group, style: .continuous))
        .padding(.horizontal, CheinSealMetric.side)
    }

    private func label(_ row: CheinSealRowModel) -> some View {
        HStack(spacing: 14) {
            switch row.lead {
            case .icon(let symbol, let tint):
                Image(systemName: symbol)
                    .font(.chein(.subhead, weight: .semibold))
                    .cheinBarText()
                    .foregroundStyle(Color.white)
                    .frame(width: 30, height: 30)
                    .background(tint, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                    .accessibilityHidden(true)
            case .picture(let picture):
                picture
                    .frame(width: 56, height: 56)
                    .background(CheinSealTone.raised)
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                    .accessibilityHidden(true)
            case .none:
                EmptyView()
            }
            VStack(alignment: .leading, spacing: 3) {
                Text(verbatim: row.title)
                    .font(.chein(.body, weight: row.dense ? .regular : .semibold))
                    .foregroundStyle(CheinSealTone.ink)
                    .lineLimit(typeSize.isAccessibilitySize ? nil : 1)
                if let subtitle = row.subtitle {
                    subtitle
                        .font(.chein(.subhead))
                        .foregroundStyle(CheinSealTone.ink2)
                        .lineLimit(typeSize.isAccessibilitySize ? nil : 1)
                }
                // Beside the title there is no room for a value at accessibility sizes.
                if typeSize.isAccessibilitySize { valueText(row) }
            }
            .multilineTextAlignment(.leading)
            .frame(maxWidth: .infinity, alignment: .leading)
            if !typeSize.isAccessibilitySize { valueText(row).lineLimit(1).layoutPriority(1) }
            Image(systemName: "chevron.right")
                .font(.chein(.footnote, weight: .semibold))
                .foregroundStyle(CheinSealTone.ink3.opacity(0.8))
                .accessibilityHidden(true)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .frame(maxWidth: .infinity, minHeight: row.dense ? CheinSealMetric.denseRow : CheinSealMetric.row, alignment: .leading)
        .contentShape(Rectangle())
    }

    @ViewBuilder private func valueText(_ row: CheinSealRowModel) -> some View {
        if let value = row.value {
            Text(verbatim: value)
                .font(.chein(.subhead))
                .foregroundStyle(CheinSealTone.ink2)
        }
    }
}

/// `.a1-cta`: the one primary capsule of a view (paper on the dark canvas), optional leading symbol.
public struct CheinSealPrimaryButton: View {
    let title: String
    let symbol: String?
    let action: () -> Void

    public init(_ title: String, symbol: String? = nil, action: @escaping () -> Void) {
        self.title = title
        self.symbol = symbol
        self.action = action
    }

    public var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                if let symbol {
                    Image(systemName: symbol)
                        .font(.chein(.body, weight: .semibold))
                        .accessibilityHidden(true)
                }
                Text(verbatim: title)
                    .font(.chein(.body, weight: .semibold))
            }
            .multilineTextAlignment(.center)
            .modifier(CheinCapsuleInset())
            .foregroundStyle(CheinSealTone.ground)
            .frame(maxWidth: .infinity, minHeight: CheinSealMetric.cta)
            .background(CheinSealTone.ink, in: Capsule())
            .contentShape(Capsule())
        }
        .buttonStyle(CheinSealPressStyle())
    }
}

/// `.a1-dot`: status as a coloured dot and a word.
public struct CheinSealDot: View {
    let word: String
    let tone: Color
    @Environment(\.dynamicTypeSize) private var typeSize

    public init(_ word: String, tone: Color) {
        self.word = word
        self.tone = tone
    }

    public var body: some View {
        HStack(spacing: 6) {
            Circle().fill(tone).frame(width: 7, height: 7).accessibilityHidden(true)
            Text(verbatim: word)
                .font(.chein(.footnote))
                .foregroundStyle(CheinSealTone.ink2)
                .lineLimit(typeSize.isAccessibilitySize ? nil : 1)
        }
    }
}

/// `.a1-pressable:active{transform:scale(.97)}`, or the `:active{opacity}` fade for text links.
public struct CheinSealPressStyle: ButtonStyle {
    var fade = false

    public init(fade: Bool = false) {
        self.fade = fade
    }

    public func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .modifier(CheinPressScale(isPressed: !fade && configuration.isPressed, scale: 0.97))
            .opacity(fade && configuration.isPressed ? 0.6 : 1)
            .animation(CheinMotion.press, value: configuration.isPressed)
    }
}

/// `.a1-row:active{background:var(--a1-press)}`.
struct CheinSealRowStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .background(configuration.isPressed ? CheinSealTone.press : Color.clear)
    }
}
