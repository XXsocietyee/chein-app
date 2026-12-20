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
    /// `--a1-hot` coral: selected tab, unread dot, meter fill, 自由探索 dot and eyebrow.
    public static let hot = Color(red: 0xFF / 255, green: 0x6F / 255, blue: 0x61 / 255)
    /// `.a1-dot.ok` 进行中 / 免费加入.
    public static let ok = Color(red: 0x5F / 255, green: 0xC2 / 255, blue: 0xA4 / 255)
    /// `.a1-dot.warn` Beta / 即将开始.
    public static let warn = Color(red: 0xF0 / 255, green: 0xA2 / 255, blue: 0x4A / 255)
    /// `.cyt-segmented` track and its selected thumb.
    public static let segTrack = Color(red: 0x76 / 255, green: 0x68 / 255, blue: 0x58 / 255).opacity(0.24)
    public static let segThumb = Color(red: 0x5A / 255, green: 0x4E / 255, blue: 0x42 / 255)
    /// `.cv` / `.im` photo well before the cover loads.
    public static let well = Color(red: 0x2E / 255, green: 0x26 / 255, blue: 0x1F / 255)
    /// `.glass-btn` tint over the blur (rgba(40,40,44,.55)).
    public static let glassTint = Color(red: 40 / 255, green: 40 / 255, blue: 44 / 255).opacity(0.55)
    /// `.a1-row .li` icon tiles for 创建俱乐部 / 成为商家 (发布 uses `seal`).
    public static let tileGreen = Color(red: 0x1F / 255, green: 0x6E / 255, blue: 0x5A / 255)
    public static let tileOchre = Color(red: 0x7A / 255, green: 0x5E / 255, blue: 0x0E / 255)
    /// Notification type discs (`.home-search-nrow .ic`): system green / pink / blue / purple.
    public static let discGreen = Color(red: 48 / 255, green: 209 / 255, blue: 88 / 255)
    public static let discPink = Color(red: 255 / 255, green: 55 / 255, blue: 95 / 255)
    public static let discBlue = Color(red: 10 / 255, green: 132 / 255, blue: 255 / 255)
    public static let discPurple = Color(red: 175 / 255, green: 82 / 255, blue: 222 / 255)
}

extension Font {
    /// The 64 pt `.a1-pass-n b` count: an unregistered face name, so the system font stands in (heavy), scaling with
    /// `style` (never a fixed size).
    public static func cheinDisplay(_ size: CGFloat, relativeTo style: Font.TextStyle) -> Font {
        .custom("CheinDisplay-Heavy", size: size, relativeTo: style).weight(.heavy)
    }
}

/// `.glass-btn` (44 pt circle) and `.a1-city` / `.a1-bellb` (capsule) on the A1 root bar: blur under a 55 % dark
/// tint and a hairline. Functional toolbar layer only, never on cards.
public struct CheinPaperGlassStyle: ButtonStyle {
    public enum Shape { case circle, capsule }
    private let shape: Shape

    public init(_ shape: Shape = .circle) { self.shape = shape }

    public func makeBody(configuration: Configuration) -> some View {
        let base = configuration.label
            .font(.chein(.body, weight: .semibold))
            .foregroundStyle(CheinPaper.ink)
            .padding(.horizontal, shape == .capsule ? 14 : 0)
            .frame(minWidth: 44, minHeight: 44)
        return Group {
            if shape == .circle {
                base.background(Circle().fill(.ultraThinMaterial).overlay(Circle().fill(CheinPaper.glassTint)))
                    .overlay(Circle().strokeBorder(CheinPaper.ink.opacity(0.10), lineWidth: 0.5))
                    .contentShape(Circle())
            } else {
                base.background(Capsule().fill(.ultraThinMaterial).overlay(Capsule().fill(CheinPaper.glassTint)))
                    .overlay(Capsule().strokeBorder(CheinPaper.ink.opacity(0.10), lineWidth: 0.5))
                    .contentShape(Capsule())
            }
        }
        .scaleEffect(configuration.isPressed ? 0.94 : 1)
        .animation(CheinMotion.press, value: configuration.isPressed)
    }
}

/// `.a1-dot`: a 7 pt status dot before a short label (dot + word, never colour alone).
public struct CheinPaperDot: View {
    private let text: String
    private let tint: Color
    private let font: Font

    public init(_ text: String, tint: Color, font: Font = .chein(.footnote)) {
        self.text = text
        self.tint = tint
        self.font = font
    }

    public var body: some View {
        HStack(spacing: 6) {
            Circle().fill(tint).frame(width: 7, height: 7).accessibilityHidden(true)
            Text(text).font(font).foregroundStyle(CheinPaper.ink2)
        }
        .accessibilityElement(children: .combine)
    }
}

/// `.seg.cyt-segmented`: equal-width segments on a warm track with a sliding thumb (system segmented
/// behaviour: one selection, `.selection` haptic, selected trait for VoiceOver).
public struct CheinPaperSegmented: View {
    private let titles: [String]
    @Binding private var selection: Int
    @Namespace private var thumb
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    public init(_ titles: [String], selection: Binding<Int>) {
        self.titles = titles
        self._selection = selection
    }

    public var body: some View {
        HStack(spacing: 0) {
            ForEach(Array(titles.enumerated()), id: \.offset) { index, title in
                let on = index == selection
                Button {
                    if reduceMotion { selection = index } else { withAnimation(CheinMotion.glass) { selection = index } }
                } label: {
                    Text(title)
                        .font(.chein(.subhead, weight: .semibold))
                        .foregroundStyle(CheinPaper.ink)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 4)
                        .padding(.vertical, 6)
                        .frame(maxWidth: .infinity, minHeight: 32)
                        .background {
                            if on {
                                RoundedRectangle(cornerRadius: 8, style: .continuous)
                                    .fill(CheinPaper.segThumb)
                                    .shadow(color: .black.opacity(0.18), radius: 2, y: 1)
                                    .matchedGeometryEffect(id: "thumb", in: thumb)
                            }
                        }
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(on ? .isSelected : [])
            }
        }
        .padding(2)
        .background(CheinPaper.segTrack, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
        .frame(minHeight: 44)
        .cheinHaptic(.selection, trigger: selection)
    }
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
