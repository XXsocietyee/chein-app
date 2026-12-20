import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

/// Direction A 朱印 (proto/integrated-1218 `core/a1-skin-1219f.js`): the warm paper-black player canvas and its kit.
/// handoff/NATIVE-HTML-PARITY-1220.md: the HTML is the visual spec; these draw it, the system supplies behaviour.
public enum CheinSealTone {
    public static let ground = Color(red: 21 / 255, green: 17 / 255, blue: 13 / 255)
    public static let card = Color(red: 35 / 255, green: 29 / 255, blue: 23 / 255)
    public static let raised = Color(red: 46 / 255, green: 38 / 255, blue: 31 / 255)
    public static let ink = Color(red: 242 / 255, green: 235 / 255, blue: 223 / 255)
    public static let ink2 = Color(red: 179 / 255, green: 167 / 255, blue: 151 / 255)
    public static let ink3 = Color(red: 148 / 255, green: 136 / 255, blue: 120 / 255)
    public static let line = Color(red: 242 / 255, green: 235 / 255, blue: 223 / 255).opacity(0.10)
    public static let press = Color(red: 242 / 255, green: 235 / 255, blue: 223 / 255).opacity(0.06)
    public static let accent = Color(red: 255 / 255, green: 111 / 255, blue: 97 / 255)
    public static let seal = Color(red: 184 / 255, green: 40 / 255, blue: 31 / 255)
    public static let onSeal = Color(red: 255 / 255, green: 243 / 255, blue: 234 / 255)
    public static let jade = Color(red: 95 / 255, green: 194 / 255, blue: 164 / 255)
    public static let warn = Color(red: 240 / 255, green: 162 / 255, blue: 74 / 255)
    public static let paper = Color(red: 243 / 255, green: 235 / 255, blue: 221 / 255)
    /// `.a1-row .li` tints.
    public static let tileStone = Color(red: 90 / 255, green: 78 / 255, blue: 66 / 255)
    public static let tileJade = Color(red: 31 / 255, green: 110 / 255, blue: 90 / 255)
    public static let tileGold = Color(red: 122 / 255, green: 94 / 255, blue: 14 / 255)
    /// `.a1-pass` corner wash: radial seal red at 20 %.
    public static let passWash = Color(red: 184 / 255, green: 40 / 255, blue: 31 / 255).opacity(0.20)
}

public enum CheinSealMetric {
    /// `.a1-pad` / list side inset.
    public static let side: CGFloat = 20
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
    /// The seal glyph face (`--a1-serif`: Noto Serif SC, bundled by the app in `UIAppFonts`), scaled with Dynamic Type.
    public static func cheinSeal(size: CGFloat) -> Font {
        .custom("NotoSerifSC-Bold", size: size, relativeTo: .body)
    }

    /// The big progress number (`.a1-pass-n b`, 800 64 pt display, tabular), scaled with Dynamic Type.
    public static func cheinSealNumber(size: CGFloat) -> Font {
        #if canImport(UIKit)
        let descriptor = UIFontDescriptor.preferredFontDescriptor(withTextStyle: .largeTitle)
            .addingAttributes([.traits: [UIFontDescriptor.TraitKey.weight: UIFont.Weight.heavy]])
        let base = UIFont(descriptor: descriptor, size: size)
        return Font(UIFontMetrics(forTextStyle: .largeTitle).scaledFont(for: base)).monospacedDigit()
        #else
        return .custom("SF Pro Display", size: size, relativeTo: .largeTitle).weight(.heavy).monospacedDigit()
        #endif
    }
}

/// `.a1-seal`: a 朱砂方印 — seal-red tile, inner hairline frame, serif glyph; `off` is the dashed outline.
public struct CheinSeal: View {
    let glyph: String
    let size: CGFloat
    let rotation: Double
    let off: Bool

    public init(_ glyph: String, size: CGFloat = 28, rotation: Double = 0, off: Bool = false) {
        self.glyph = glyph
        self.size = size
        self.rotation = rotation
        self.off = off
    }

    public var body: some View {
        let corner = size * 0.12
        let tone = off ? CheinSealTone.ink3 : CheinSealTone.onSeal
        RoundedRectangle(cornerRadius: corner, style: .continuous)
            .fill(off ? Color.clear : CheinSealTone.seal)
            .overlay {
                if off {
                    RoundedRectangle(cornerRadius: corner, style: .continuous)
                        .strokeBorder(CheinSealTone.ink3, lineWidth: 1.2)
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

    public init(_ title: String, more: String? = nil, action: (() -> Void)? = nil) {
        self.title = title
        self.more = more
        self.action = action
    }

    public var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            Text(verbatim: title)
                .font(.chein(.title2, weight: .bold))
                .foregroundStyle(CheinSealTone.ink)
                .accessibilityAddTraits(.isHeader)
            Spacer(minLength: 0)
            if let more, let action {
                Button(action: action) {
                    HStack(spacing: 3) {
                        Text(verbatim: more)
                        Image(systemName: "chevron.right")
                            .font(.chein(.caption, weight: .semibold))
                            .opacity(0.7)
                    }
                    .font(.chein(.subhead, weight: .medium))
                    .foregroundStyle(CheinSealTone.ink2)
                    .frame(minHeight: CheinHit.minimum)
                    .contentShape(Rectangle())
                }
                .buttonStyle(CheinSealPressStyle(fade: true))
            }
        }
        .padding(.horizontal, CheinSealMetric.side)
    }
}

/// `.a1-row` leading media.
public enum CheinSealLead {
    case icon(String, tint: Color)
    /// r3 `.cell .ic` on dark pages: a 40 pt raised disc with an ink glyph.
    case disc(String)
    case picture(AnyView)
    case none

    var isPicture: Bool {
        if case .picture = self { return true }
        return false
    }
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
    let inset: CGFloat
    let rules: Bool

    public init(_ rows: [CheinSealRowModel], inset: CGFloat = CheinSealMetric.side, rules: Bool = true) {
        self.rows = rows
        self.inset = inset
        self.rules = rules
    }

    public var body: some View {
        VStack(spacing: 0) {
            ForEach(Array(rows.enumerated()), id: \.element.id) { index, row in
                Button(action: row.action) { label(row) }
                    .buttonStyle(CheinSealRowStyle())
                    .overlay(alignment: .top) {
                        if rules && index > 0 {
                            CheinSealTone.line.frame(height: 0.5).padding(.leading, row.dense ? 60 : 86)
                        }
                    }
                    .accessibilityIdentifier("seal.row." + row.id)
            }
        }
        .background(CheinSealTone.card, in: RoundedRectangle(cornerRadius: CheinSealMetric.group, style: .continuous))
        .clipShape(RoundedRectangle(cornerRadius: CheinSealMetric.group, style: .continuous))
        .padding(.horizontal, inset)
    }

    private func label(_ row: CheinSealRowModel) -> some View {
        HStack(spacing: 14) {
            switch row.lead {
            case .icon(let symbol, let tint):
                Image(systemName: symbol)
                    .font(.chein(.subhead, weight: .semibold))
                    .foregroundStyle(Color.white)
                    .frame(width: 30, height: 30)
                    .background(tint, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                    .accessibilityHidden(true)
            case .disc(let symbol):
                Image(systemName: symbol)
                    .font(.chein(.subhead, weight: .semibold))
                    .foregroundStyle(CheinSealTone.ink)
                    .frame(width: 40, height: 40)
                    .background(CheinSealTone.raised, in: Circle())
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
            VStack(alignment: .leading, spacing: 4) {
                Text(verbatim: row.title)
                    .font(.chein(.body, weight: row.dense ? .regular : .semibold))
                    .foregroundStyle(CheinSealTone.ink)
                    .lineLimit(1)
                if let subtitle = row.subtitle {
                    subtitle
                        .font(.chein(.subhead))
                        .foregroundStyle(CheinSealTone.ink2)
                        .lineLimit(2)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            if let value = row.value {
                Text(verbatim: value)
                    .font(.chein(.subhead))
                    .foregroundStyle(CheinSealTone.ink2)
                    .lineLimit(1)
                    .layoutPriority(1)
            }
            Image(systemName: "chevron.right")
                .font(.chein(.footnote, weight: .semibold))
                .foregroundStyle(CheinSealTone.ink3.opacity(0.8))
                .accessibilityHidden(true)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, row.lead.isPicture ? 8 : row.dense ? 10 : 14)
        .frame(maxWidth: .infinity, minHeight: row.dense ? CheinSealMetric.denseRow : CheinSealMetric.row, alignment: .leading)
        .contentShape(Rectangle())
    }
}

/// r3 segmented tabs: a 36 pt card bar holding one raised segment per label.
public struct CheinSealSegmented: View {
    let labels: [String]
    let selected: Int
    let select: (Int) -> Void
    @Namespace private var thumb

    public init(_ labels: [String], selected: Int, select: @escaping (Int) -> Void) {
        self.labels = labels
        self.selected = selected
        self.select = select
    }

    public var body: some View {
        HStack(spacing: 0) {
            ForEach(Array(labels.enumerated()), id: \.offset) { index, label in
                Button { select(index) } label: {
                    Text(verbatim: label)
                        .font(.chein(.subhead, weight: .semibold))
                        .foregroundStyle(CheinSealTone.ink)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                        .frame(maxWidth: .infinity, minHeight: 32)
                        .background {
                            if selected == index {
                                RoundedRectangle(cornerRadius: 8, style: .continuous)
                                    .fill(CheinSealTone.raised)
                                    .matchedGeometryEffect(id: "seal-segment", in: thumb)
                            }
                        }
                        .contentShape(Rectangle())
                }
                .buttonStyle(CheinSealPressStyle(fade: false))
                .accessibilityAddTraits(selected == index ? [.isSelected, .isButton] : .isButton)
            }
        }
        .padding(2)
        .background(CheinSealTone.card, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
        .frame(minHeight: CheinHit.minimum)
        .animation(CheinMotion.pop, value: selected)
        .accessibilityElement(children: .contain)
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
                .lineLimit(1)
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
            .scaleEffect(!fade && configuration.isPressed ? 0.97 : 1)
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
