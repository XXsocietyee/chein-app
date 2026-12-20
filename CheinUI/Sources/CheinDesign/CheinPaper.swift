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
public struct CheinStamp<Picture: View>: View {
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
public struct CheinSeal: View {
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

// MARK: - Additive kit (parity 1220 · clubs / teams)

extension CheinPaper {
    /// `--a1-raised` (#2E2620): segmented thumb, avatar fill, icon wells on raised rows.
    public static let raised = Color(red: 0x2E / 255, green: 0x26 / 255, blue: 0x20 / 255)
    /// `.cyt-segmented` track: rgba(118,118,128,.2).
    public static let track = Color(red: 118 / 255, green: 118 / 255, blue: 128 / 255).opacity(0.2)
    /// `.glass-btn` over a cover: raised at 56 %.
    public static let glass = raised.opacity(0.56)
    /// `.cz-chan` / quiet pill: white 12 %.
    public static let pill = Color.white.opacity(0.12)
    /// Icon well in a grouped row (`.cell.icon .ic`): white 8 %.
    public static let well = Color.white.opacity(0.08)
    /// `--r2-alert` coral: pinned notice glyph, destructive text on dark paper.
    public static let alert = Color(red: 0xFF / 255, green: 0x6F / 255, blue: 0x61 / 255)
    /// `--r3-green` on dark paper: live / recruiting dots and switches.
    public static let green = Color(red: 0x5F / 255, green: 0xB8 / 255, blue: 0x9A / 255)
}

/// Direction A light set (`r3.LIGHT`: club-director, club-live-board, club office pages): the same roles on cream paper.
public enum CheinPaperLight {
    public static let ground = Color(red: 0xF5 / 255, green: 0xF0 / 255, blue: 0xE6 / 255)
    public static let card = Color(red: 0xFF / 255, green: 0xFD / 255, blue: 0xF8 / 255)
    public static let ink = Color(red: 0x1F / 255, green: 0x1A / 255, blue: 0x15 / 255)
    public static let ink2 = Color(red: 0x6A / 255, green: 0x5F / 255, blue: 0x53 / 255)
    public static let ink3 = Color(red: 0x74 / 255, green: 0x68 / 255, blue: 0x5B / 255)
    public static let line = ink.opacity(0.10)
    /// `--r3-accent` vermilion on cream.
    public static let seal = Color(red: 0xB3 / 255, green: 0x20 / 255, blue: 0x2C / 255)
    public static let onSeal = Color(red: 0xFF / 255, green: 0xF7 / 255, blue: 0xEE / 255)
    public static let green = Color(red: 0x1F / 255, green: 0x6E / 255, blue: 0x5A / 255)
    public static let orange = Color(red: 0xA8 / 255, green: 0x55 / 255, blue: 0x0B / 255)
    public static let meter = Color(red: 0x30 / 255, green: 0xD1 / 255, blue: 0x58 / 255)
    public static let glass = Color(red: 0xFF / 255, green: 0xFD / 255, blue: 0xF8 / 255).opacity(0.62)
}

/// `.seg.cyt-segmented` on paper: a 36 pt track (radius 9) with a raised thumb (radius 7) that springs between equal
/// columns. Selected label 14 semibold, others medium. `.selection` haptic on change; Reduce Motion fades instead.
public struct CheinPaperSegmented: View {
    private let labels: [String]
    private let selected: Int
    private let select: (Int) -> Void
    @Namespace private var thumb
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var typeSize

    public init(_ labels: [String], selected: Int, select: @escaping (Int) -> Void) {
        self.labels = labels
        self.selected = selected
        self.select = select
    }

    public var body: some View {
        HStack(spacing: 0) {
            ForEach(Array(labels.enumerated()), id: \.offset) { index, label in
                Button {
                    guard index != selected else { return }
                    select(index)
                } label: {
                    Text(label)
                        .font(.chein(.subhead, weight: index == selected ? .semibold : .medium))
                        .foregroundStyle(CheinPaper.ink.opacity(index == selected ? 1 : 0.86))
                        .multilineTextAlignment(.center)
                        .padding(.vertical, 6)
                        .frame(maxWidth: .infinity, minHeight: 32)
                        .background {
                            if index == selected {
                                RoundedRectangle(cornerRadius: 7, style: .continuous)
                                    .fill(CheinPaper.raised)
                                    .shadow(color: .black.opacity(0.18), radius: 4, y: 2)
                                    .matchedGeometryEffect(id: "chein.paper.seg", in: thumb)
                            }
                        }
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(index == selected ? .isSelected : [])
            }
        }
        .padding(2)
        .frame(minHeight: 36)
        .background(CheinPaper.track, in: RoundedRectangle(cornerRadius: 9, style: .continuous))
        .animation(reduceMotion ? .easeOut(duration: 0.15) : CheinMotion.glass, value: selected)
        .cheinHaptic(.selection, trigger: selected)
        .accessibilityElement(children: .contain)
    }
}

/// `.glass-btn` on paper: a 44 pt circle with one SF Symbol, used over covers and in page headers.
public struct CheinPaperCircleStyle: ButtonStyle {
    private let fill: Color
    private let ink: Color

    public init(fill: Color = CheinPaper.glass, ink: Color = CheinPaper.ink) {
        self.fill = fill
        self.ink = ink
    }

    public func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.chein(.body, weight: .semibold))
            .foregroundStyle(ink)
            .frame(width: CheinHit.minimum, height: CheinHit.minimum)
            .background { Circle().fill(.ultraThinMaterial).overlay(Circle().fill(fill)) }
            .contentShape(Circle())
            .scaleEffect(configuration.isPressed ? 0.94 : 1)
            .animation(CheinMotion.press, value: configuration.isPressed)
    }
}

/// `.group` on paper: one rounded card (radius 22, `card` fill) holding rows separated by inset hairlines.
public struct CheinPaperGroup<Content: View>: View {
    private let fill: Color
    private let content: Content

    public init(fill: Color = CheinPaper.card, @ViewBuilder content: () -> Content) {
        self.fill = fill
        self.content = content()
    }

    public var body: some View {
        VStack(spacing: 0) { content }
            .padding(.vertical, 6)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(fill, in: RoundedRectangle(cornerRadius: CheinRadius.card, style: .continuous))
    }
}

#Preview("Paper segmented") {
    VStack(spacing: 20) {
        CheinPaperSegmented(["帖文", "活动", "概览"], selected: 0) { _ in }
        CheinPaperSegmented(["我的", "附近招募"], selected: 1) { _ in }
    }
    .padding(20)
    .frame(maxHeight: .infinity)
    .background(CheinPaper.ground)
}
