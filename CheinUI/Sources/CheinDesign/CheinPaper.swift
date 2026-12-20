import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

/// Direction A 朱印, the approved prototype's player skin (proto `a1-skin-1219f.js` / `00-r2-1219f.js`): warm paper-dark
/// ground, cream ink, vermilion seals and perforated stamp covers. Merchant pages keep the light set (`CheinColor`).
public enum CheinPaper {
    /// `--r2-paper` page ground.
    public static let ground = Color(red: 0x15 / 255, green: 0x11 / 255, blue: 0x0D / 255)
    /// `--r2-card` grouped rows and the stat cards.
    public static let card = Color(red: 0x23 / 255, green: 0x1D / 255, blue: 0x17 / 255)
    /// `--r2-ink` titles and values.
    public static let ink = Color(red: 0xF2 / 255, green: 0xEB / 255, blue: 0xDF / 255)
    /// `--r2-ink2` subtitles and labels.
    public static let ink2 = Color(red: 0xB3 / 255, green: 0xA7 / 255, blue: 0x97 / 255)
    /// `--r2-ink3` unstamped seals and quiet meta.
    public static let ink3 = Color(red: 0x9A / 255, green: 0x8E / 255, blue: 0x7F / 255)
    /// `--r2-line` hairlines.
    public static let line = ink.opacity(0.10)
    /// `--a1-press` chip and pressed-row fill.
    public static let press = ink.opacity(0.06)
    /// `--r2-seal` vermilion seal.
    public static let seal = Color(red: 0xB8 / 255, green: 0x28 / 255, blue: 0x1F / 255)
    /// `--r2-on-seal` glyph on a seal.
    public static let onSeal = Color(red: 0xFF / 255, green: 0xF3 / 255, blue: 0xEA / 255)
    /// `.r2-stamp` paper border.
    public static let stampPaper = Color(red: 0xF5 / 255, green: 0xF0 / 255, blue: 0xE6 / 255)
    /// `--r2-gold` rating stars.
    public static let gold = Color(red: 0xD9 / 255, green: 0xB5 / 255, blue: 0x4A / 255)
    /// `--r2-btn` / `--r2-on-btn` primary capsule.
    public static let primary = ink
    public static let onPrimary = ground
    /// `--r2-accent` links and the tinted button (写评价, 全部 23 条).
    public static let accent = Color(red: 0xFF / 255, green: 0x6F / 255, blue: 0x61 / 255)
    /// `--r2-jade` open / available dots.
    public static let jade = Color(red: 0x5F / 255, green: 0xC2 / 255, blue: 0xA4 / 255)
    /// `--r2-raised` placeholder media and the timeline step discs.
    public static let raised = Color(red: 0x2E / 255, green: 0x26 / 255, blue: 0x1F / 255)
    /// `.a1-searchf` field fill (search page) and the deeper results-bar fill.
    public static let searchFill = Color(red: 118 / 255, green: 104 / 255, blue: 88 / 255).opacity(0.24)
    public static let searchFillDeep = Color(red: 118 / 255, green: 104 / 255, blue: 88 / 255).opacity(0.32)
    /// `.a1-row .li` icon squares on the search page, in category order (城市探索 美食 摄影 夜游 骑行 书店 自然 亲子).
    public static let categoryTints: [Color] = [
        Color(red: 0xB8 / 255, green: 0x28 / 255, blue: 0x1F / 255),
        Color(red: 0x9A / 255, green: 0x5B / 255, blue: 0x00 / 255),
        Color(red: 0x33 / 255, green: 0x41 / 255, blue: 0x5C / 255),
        Color(red: 0x3D / 255, green: 0x2B / 255, blue: 0x1F / 255),
        Color(red: 0x1F / 255, green: 0x6E / 255, blue: 0x5A / 255),
        Color(red: 0x7A / 255, green: 0x2E / 255, blue: 0x3B / 255),
        Color(red: 0x2E / 255, green: 0x4A / 255, blue: 0x3A / 255),
        Color(red: 0x5A / 255, green: 0x4E / 255, blue: 0x42 / 255)
    ]
    /// `.a1-row .li` 在地图上找 and the warning row.
    public static let mapTint = categoryTints[4]
    public static let warnTint = categoryTints[1]
}

extension Font {
    /// `--r2-serif`: the bundled Noto Serif SC Bold (Songti-like), scaling with `style`. Outside the app (previews,
    /// package tests) the face is not registered and the system font stands in.
    public static func cheinSerif(_ size: CGFloat, relativeTo style: Font.TextStyle) -> Font {
        .custom("NotoSerifSC-Bold", size: size, relativeTo: style)
    }
}

/// `.r2-stamp` / `.a1-stamp` edge: a rectangle whose four sides are cut by a row of round perforations.
public struct CheinPerforatedEdge: Shape {
    public var hole: CGFloat
    public var pitch: CGFloat

    public init(hole: CGFloat = 3.6, pitch: CGFloat = 10) {
        self.hole = hole
        self.pitch = pitch
    }

    public func path(in rect: CGRect) -> Path {
        var path = Path(rect)
        let across = max(1, Int((rect.width / pitch).rounded()))
        let down = max(1, Int((rect.height / pitch).rounded()))
        let stepX = rect.width / CGFloat(across)
        let stepY = rect.height / CGFloat(down)
        func punch(_ x: CGFloat, _ y: CGFloat) {
            path.addEllipse(in: CGRect(x: x - hole, y: y - hole, width: hole * 2, height: hole * 2))
        }
        for i in 0...across {
            let x = rect.minX + CGFloat(i) * stepX
            punch(x, rect.minY)
            punch(x, rect.maxY)
        }
        for j in 1..<down {
            let y = rect.minY + CGFloat(j) * stepY
            punch(rect.minX, y)
            punch(rect.maxX, y)
        }
        return path
    }
}

/// A picture framed as a postage stamp: paper border, perforated edge and a soft drop shadow.
public struct CheinPaperStamp<Picture: View>: View {
    private let border: CGFloat
    private let hole: CGFloat
    private let pitch: CGFloat
    private let picture: Picture

    /// `border` 9 / hole 3.6 / pitch 10 is the detail cover (`.r2-stamp`); 6 / 2.8 / 8 the list thumbnail (`.a1-stamp`).
    public init(border: CGFloat = 9, hole: CGFloat = 3.6, pitch: CGFloat = 10, @ViewBuilder picture: () -> Picture) {
        self.border = border
        self.hole = hole
        self.pitch = pitch
        self.picture = picture()
    }

    public var body: some View {
        picture
            .clipped()
            .overlay(Rectangle().strokeBorder(Color.black.opacity(0.12), lineWidth: 0.5))
            .padding(border)
            .background(CheinPaper.stampPaper)
            .mask(CheinPerforatedEdge(hole: hole, pitch: pitch).fill(style: FillStyle(eoFill: true)))
            .shadow(color: .black.opacity(0.28), radius: 9, y: 8)
            .accessibilityHidden(true)
    }
}

/// `.r2-seal`: a square vermilion seal with an inner rule and one serif glyph; `stamped: false` is the dashed
/// outline of a stop not reached yet.
public struct CheinPaperSeal: View {
    private let glyph: String
    private let size: CGFloat
    private let angle: Double
    private let stamped: Bool

    public init(_ glyph: String, size: CGFloat = 26, angle: Double = 0, stamped: Bool = true) {
        self.glyph = glyph
        self.size = size
        self.angle = angle
        self.stamped = stamped
    }

    public var body: some View {
        let shape = RoundedRectangle(cornerRadius: size * 0.12, style: .continuous)
        Text(glyph)
            .font(.cheinSerif(size * 0.54, relativeTo: .body))
            .dynamicTypeSize(.large)
            .foregroundStyle(stamped ? CheinPaper.onSeal : CheinPaper.ink3)
            .frame(width: size, height: size)
            .background {
                if stamped { shape.fill(CheinPaper.seal) } else { shape.strokeBorder(CheinPaper.ink3, lineWidth: 1.2) }
            }
            .overlay {
                RoundedRectangle(cornerRadius: 2)
                    .strokeBorder(style: StrokeStyle(lineWidth: 1, dash: stamped ? [] : [3, 2]))
                    .foregroundStyle(stamped ? CheinPaper.onSeal : CheinPaper.ink3)
                    .opacity(stamped ? 0.55 : 0.35)
                    .padding(size * 0.08)
            }
            .rotationEffect(.degrees(angle))
            .accessibilityHidden(true)
    }
}

/// `.r2-btn`: the 52 pt dock capsule; `.primary` cream on ink, `.glass` a translucent circle for one symbol.
public struct CheinDockButtonStyle: ButtonStyle {
    public enum Kind { case primary, glass }
    private let kind: Kind

    public init(_ kind: Kind = .primary) { self.kind = kind }

    public func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.chein(.body, weight: .semibold))
            .lineLimit(1)
            .foregroundStyle(kind == .primary ? CheinPaper.onPrimary : CheinPaper.ink)
            .padding(.horizontal, kind == .primary ? 20 : 0)
            .frame(minWidth: 52, maxWidth: kind == .primary ? .infinity : nil, minHeight: 52)
            .background {
                if kind == .primary {
                    Capsule().fill(CheinPaper.primary)
                } else {
                    Circle().fill(.ultraThinMaterial).overlay(Circle().fill(CheinPaper.ink.opacity(0.10)))
                }
            }
            .contentShape(kind == .primary ? AnyShape(Capsule()) : AnyShape(Circle()))
            .scaleEffect(configuration.isPressed ? 0.96 : 1)
            .animation(CheinMotion.press, value: configuration.isPressed)
    }
}

// MARK: - r2 grouped list kit (proto ticketing-a/00-r2-1219f.js `.r2-sec` / `.r2-list` / `.r2-row`)

/// `.r2-sec`: 22 pt bold section title on the 20 pt margin, an optional trailing value (15 pt), 30 pt above, 12 below.
public struct CheinPaperSection<Trailing: View>: View {
    private let title: String
    private let top: CGFloat
    private let trailing: Trailing

    public init(_ title: String, top: CGFloat = 30, @ViewBuilder trailing: () -> Trailing) {
        self.title = title
        self.top = top
        self.trailing = trailing()
    }

    public var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            Text(title)
                .font(.chein(.title2, weight: .bold))
                .foregroundStyle(CheinPaper.ink)
                .accessibilityAddTraits(.isHeader)
            Spacer(minLength: 12)
            trailing
                .font(.chein(.subhead, weight: .medium))
        }
        .padding(.horizontal, CheinPaperMetric.side)
        .padding(.top, top)
        .padding(.bottom, 12)
    }
}

extension CheinPaperSection where Trailing == EmptyView {
    public init(_ title: String, top: CGFloat = 30) {
        self.init(title, top: top) { EmptyView() }
    }
}

public enum CheinPaperMetric {
    /// Page side margin of the 朱印 skin (`margin: 0 20px`).
    public static let side: CGFloat = 20
    /// `.r2-list` corner.
    public static let listRadius: CGFloat = 22
    /// `.a1-list` corner (search page).
    public static let a1Radius: CGFloat = 20
}

/// `.r2-list`: card fill, 22 pt corner, 20 pt side margin. Rows inside draw their own hairline.
public struct CheinPaperList<Content: View>: View {
    private let radius: CGFloat
    private let content: Content

    public init(radius: CGFloat = CheinPaperMetric.listRadius, @ViewBuilder content: () -> Content) {
        self.radius = radius
        self.content = content()
    }

    public var body: some View {
        VStack(spacing: 0) { content }
            .background(CheinPaper.card, in: RoundedRectangle(cornerRadius: radius, style: .continuous))
            .clipShape(RoundedRectangle(cornerRadius: radius, style: .continuous))
            .padding(.horizontal, CheinPaperMetric.side)
    }
}

/// `.r2-row + .r2-row::before`: the 0.5 pt hairline from `inset` to the trailing edge.
public struct CheinPaperHairline: View {
    private let inset: CGFloat
    public init(inset: CGFloat = 16) { self.inset = inset }
    public var body: some View {
        Rectangle()
            .fill(CheinPaper.line)
            .frame(height: 0.5)
            .padding(.leading, inset)
            .accessibilityHidden(true)
    }
}

/// `.r2-lead.ic`: 40 pt rounded square tinted 16 % with the symbol in the tint.
public struct CheinPaperLeadIcon: View {
    private let symbol: String
    private let tint: Color
    private let size: CGFloat
    private let radius: CGFloat
    private let solid: Bool

    /// `solid: true` is the search page's `.a1-row .li` (30 pt, radius 8, white glyph on the tint).
    public init(_ symbol: String, tint: Color = CheinPaper.ink, size: CGFloat = 40, radius: CGFloat = 12, solid: Bool = false) {
        self.symbol = symbol
        self.tint = tint
        self.size = size
        self.radius = radius
        self.solid = solid
    }

    public var body: some View {
        Image(systemName: symbol)
            .font(.chein(solid ? .subhead : .body, weight: .semibold))
            .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
            .foregroundStyle(solid ? Color.white : tint)
            .frame(width: size, height: size)
            .background(solid ? tint : tint.opacity(0.16), in: RoundedRectangle(cornerRadius: radius, style: .continuous))
            .accessibilityHidden(true)
    }
}

/// `.r2-row`: 68 pt minimum, 12 / 16 padding, 14 pt gap; title 17 medium, one secondary line 15 ink2,
/// a trailing value and the ink3 chevron. Pressed rows take the 6 % ink fill.
public struct CheinPaperRow<Lead: View, Trailing: View>: View {
    private let title: String
    private let subtitle: String?
    private let chevron: Bool
    private let separator: CGFloat?
    private let minHeight: CGFloat
    private let titleWeight: Font.Weight
    private let action: (() -> Void)?
    private let lead: Lead
    private let trailing: Trailing

    public init(
        _ title: String,
        subtitle: String? = nil,
        chevron: Bool = true,
        separator: CGFloat? = nil,
        minHeight: CGFloat = 68,
        titleWeight: Font.Weight = .medium,
        action: (() -> Void)? = nil,
        @ViewBuilder lead: () -> Lead,
        @ViewBuilder trailing: () -> Trailing
    ) {
        self.title = title
        self.subtitle = subtitle
        self.chevron = chevron
        self.separator = separator
        self.minHeight = minHeight
        self.titleWeight = titleWeight
        self.action = action
        self.lead = lead()
        self.trailing = trailing()
    }

    private var rowBody: some View {
        HStack(spacing: 14) {
            lead
            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(.chein(.body, weight: titleWeight))
                    .foregroundStyle(CheinPaper.ink)
                    .fixedSize(horizontal: false, vertical: true)
                if let subtitle, !subtitle.isEmpty {
                    Text(subtitle)
                        .font(.chein(.subhead))
                        .foregroundStyle(CheinPaper.ink2)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            trailing
            if chevron {
                Image(systemName: "chevron.right")
                    .font(.chein(.footnote, weight: .semibold))
                    .foregroundStyle(CheinPaper.ink3)
                    .accessibilityHidden(true)
            }
        }
        .padding(.vertical, 12)
        .padding(.horizontal, 16)
        .frame(maxWidth: .infinity, minHeight: minHeight, alignment: .leading)
        .overlay(alignment: .top) {
            if let separator { CheinPaperHairline(inset: separator) }
        }
        .contentShape(Rectangle())
    }

    public var body: some View {
        if let action {
            Button(action: action) { rowBody }
                .buttonStyle(CheinPaperRowPress())
        } else {
            rowBody.accessibilityElement(children: .combine)
        }
    }
}

extension CheinPaperRow where Trailing == EmptyView {
    public init(_ title: String, subtitle: String? = nil, chevron: Bool = true, separator: CGFloat? = nil, minHeight: CGFloat = 68, titleWeight: Font.Weight = .medium, action: (() -> Void)? = nil, @ViewBuilder lead: () -> Lead) {
        self.init(title, subtitle: subtitle, chevron: chevron, separator: separator, minHeight: minHeight, titleWeight: titleWeight, action: action, lead: lead) { EmptyView() }
    }
}

/// `.r2-row.tap:active`: 6 % ink wash, no scale.
public struct CheinPaperRowPress: ButtonStyle {
    public init() {}
    public func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .background(configuration.isPressed ? CheinPaper.press : Color.clear)
            .animation(CheinMotion.press, value: configuration.isPressed)
    }
}

/// `.r2-dot`: a 7 pt dot and a 13 pt word.
public struct CheinPaperDot: View {
    private let text: String
    private let color: Color
    private let style: CheinTextStyle
    public init(_ text: String, color: Color = CheinPaper.jade, style: CheinTextStyle = .footnote) {
        self.text = text
        self.color = color
        self.style = style
    }
    public var body: some View {
        HStack(spacing: 6) {
            Circle().fill(color).frame(width: 7, height: 7).accessibilityHidden(true)
            Text(text)
                .font(.chein(style, weight: .medium))
                .foregroundStyle(CheinPaper.ink2)
                .lineLimit(1)
        }
    }
}

/// `.r2a-stars`: five gold stars, unlit ones at 28 %.
public struct CheinPaperStars: View {
    private let lit: Int
    private let size: CGFloat
    public init(_ lit: Int = 5, size: CGFloat = 11) {
        self.lit = lit
        self.size = size
    }
    public var body: some View {
        HStack(spacing: 1) {
            ForEach(0..<5, id: \.self) { index in
                Image(systemName: "star.fill")
                    .resizable()
                    .frame(width: size, height: size)
                    .opacity(index < lit ? 1 : 0.28)
            }
        }
        .foregroundStyle(CheinPaper.gold)
        .accessibilityHidden(true)
    }
}

/// `.chips button` / `.a1-recent button` on the 朱印 skin: 34 pt capsule, 14 pt sides, 15 medium; selected is
/// cream on ink, unselected the press fill with a hairline. The hit area is padded to 44 pt.
public struct CheinPaperChip: View {
    private let title: String
    private let symbol: String?
    private let isOn: Bool
    private let action: () -> Void

    public init(_ title: String, symbol: String? = nil, isOn: Bool = false, action: @escaping () -> Void) {
        self.title = title
        self.symbol = symbol
        self.isOn = isOn
        self.action = action
    }

    public var body: some View {
        Button(action: action) {
            HStack(spacing: 6) {
                if let symbol {
                    Image(systemName: symbol)
                        .font(.chein(.footnote))
                        .foregroundStyle(CheinPaper.ink3)
                        .accessibilityHidden(true)
                }
                Text(title)
                    .font(.chein(.subhead, weight: .medium))
                    .lineLimit(1)
            }
            .foregroundStyle(isOn ? CheinPaper.onPrimary : CheinPaper.ink)
            .padding(.horizontal, 14)
            .frame(minHeight: 34)
            .background(isOn ? CheinPaper.primary : CheinPaper.press, in: Capsule())
            .overlay { Capsule().strokeBorder(CheinPaper.line, lineWidth: isOn ? 0 : 0.5) }
            .padding(.vertical, 5)
            .contentShape(Rectangle())
        }
        .buttonStyle(CheinPressStyle(.pill))
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }
}

extension Font {
    /// `--sysd` display figures above the text-style range (the 44 pt review score): the system face at `size`,
    /// scaled with Dynamic Type through `style`'s metrics.
    public static func cheinFigure(_ size: CGFloat, weight: Font.Weight = .bold, relativeTo style: Font.TextStyle) -> Font {
        #if canImport(UIKit)
        let metric: UIFont.TextStyle = style == .largeTitle ? .largeTitle : (style == .title ? .title1 : .title2)
        let scaled = UIFontMetrics(forTextStyle: metric).scaledValue(for: size)
        #else
        let scaled = size
        #endif
        return .system(size: scaled, weight: weight, design: .default)
    }
}

/// `.r2-btn.tinted`: 44 pt capsule, accent at 16 % behind accent text, 15 semibold, 20 pt sides.
public struct CheinPaperTintedButtonStyle: ButtonStyle {
    public init() {}
    public func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.chein(.subhead, weight: .semibold))
            .foregroundStyle(CheinPaper.accent)
            .lineLimit(1)
            .padding(.horizontal, 20)
            .frame(minHeight: CheinHit.minimum)
            .background(CheinPaper.accent.opacity(0.16), in: Capsule())
            .contentShape(Capsule())
            .scaleEffect(configuration.isPressed ? 0.96 : 1)
            .animation(CheinMotion.press, value: configuration.isPressed)
    }
}
