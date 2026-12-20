import SwiftUI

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
/// The seal-book home uses the fixed `width` / `height` stamp; topic rows and the detail cover use the border stamp.
public struct CheinStamp<Picture: View>: View {
    private let border: CGFloat
    private let hole: CGFloat
    private let pitch: CGFloat
    private let width: CGFloat?
    private let height: CGFloat?
    private let picture: Picture

    /// `border` 9 / hole 3.6 / pitch 10 is the detail cover (`.r2-stamp`); 6 / 2.8 / 8 the list thumbnail (`.a1-stamp`).
    public init(border: CGFloat = 9, hole: CGFloat = 3.6, pitch: CGFloat = 10, @ViewBuilder picture: () -> Picture) {
        self.border = border
        self.hole = hole
        self.pitch = pitch
        self.width = nil
        self.height = nil
        self.picture = picture()
    }

    /// `.a1-stamp` on the seal-book home: a fixed frame with a 6 pt paper band.
    public init(width: CGFloat, height: CGFloat, @ViewBuilder picture: () -> Picture) {
        self.border = CheinSealMetric.stampPaper
        self.hole = CheinSealMetric.perforationHole
        self.pitch = CheinSealMetric.perforationPitch
        self.width = width
        self.height = height
        self.picture = picture()
    }

    public var body: some View {
        if let width, let height {
            CheinPerforatedPaper()
                .fill(CheinSealTone.paper)
                .overlay {
                    picture
                        .frame(width: width - CheinSealMetric.stampPaper * 2, height: height - CheinSealMetric.stampPaper * 2)
                        .clipped()
                        .overlay(Rectangle().strokeBorder(Color.black.opacity(0.12), lineWidth: 0.5))
                }
                .frame(width: width, height: height)
                .accessibilityHidden(true)
        } else {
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
}

/// `.r2-seal`: a square vermilion seal with an inner rule and one serif glyph; `stamped: false` is the dashed
/// outline of a stop not reached yet. The seal-book home uses `rotation` / `off` for the same tile.
public struct CheinSeal: View {
    private enum Style { case paper, sealBook }
    private let glyph: String
    private let size: CGFloat
    private let angle: Double
    private let stamped: Bool
    private let style: Style

    public init(_ glyph: String, size: CGFloat = 26, angle: Double = 0, stamped: Bool = true) {
        self.glyph = glyph
        self.size = size
        self.angle = angle
        self.stamped = stamped
        self.style = .paper
    }

    /// `.a1-seal` on the seal-book home.
    public init(_ glyph: String, size: CGFloat = 28, rotation: Double = 0, off: Bool = false) {
        self.glyph = glyph
        self.size = size
        self.angle = rotation
        self.stamped = !off
        self.style = .sealBook
    }

    public var body: some View {
        Group {
            if style == .sealBook { sealBookBody } else { paperBody }
        }
        .rotationEffect(.degrees(angle))
        .accessibilityHidden(true)
    }

    private var paperBody: some View {
        let shape = RoundedRectangle(cornerRadius: size * 0.12, style: .continuous)
        return Text(glyph)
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
    }

    private var sealBookBody: some View {
        let corner = size * 0.12
        let off = !stamped
        let tone = off ? CheinSealTone.ink3 : CheinSealTone.onSeal
        return RoundedRectangle(cornerRadius: corner, style: .continuous)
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
