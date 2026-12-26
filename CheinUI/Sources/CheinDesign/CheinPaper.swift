import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

/// Direction A 朱印, the approved prototype's player skin (proto `a1-skin-1219f.js` / `00-r2-1219f.js`), neutral since
/// U10: black ground, white ink, grey seals and perforated stamp covers (photos keep their colour). Values come from `CheinPalette.player` (one palette); merchant pages use `CheinPalette.merchant`.
public enum CheinPaper {
    /// `--r2-paper` page ground.
    public static let ground = CheinPalette.player.ground
    /// `--r2-card` grouped rows and the stat cards.
    public static let card = CheinPalette.player.surface
    /// `--r2-ink` titles and values.
    public static let ink = CheinPalette.player.textPrimary
    /// `--r2-ink2` subtitles and labels.
    public static let ink2 = CheinPalette.player.textSecondary
    /// `--r2-ink3` unstamped seals and quiet meta.
    public static let ink3 = CheinPalette.player.textTertiary
    /// `--r2-line` hairlines.
    public static let line = ink.opacity(0.10)
    /// `--a1-press` chip and pressed-row fill.
    public static let press = ink.opacity(0.06)
    /// `--r2-seal` grey seal tile.
    public static let seal = CheinPalette.player.seal
    /// `--r2-on-seal` glyph on a seal (white on the grey seal, 11:1). Not for a glyph on an `accent` fill: that is
    /// `onAccent`.
    public static let onSeal = CheinPalette.player.textPrimary
    /// Glyph on an `accent` / `jade` / `primary` fill (black on white).
    public static let onAccent = CheinPalette.player.primaryText
    /// `.r2-stamp` paper border: the light system grey.
    public static let stampPaper = CheinPalette.merchant.ground
    /// `--r2-gold` rating stars, medals and "not started": the `warning` grey. Filled vs empty stars differ by
    /// symbol (`star.fill` / `star`), not hue.
    public static let gold = CheinPalette.player.warning
    /// `--r4-fill` secondary capsule fill (`.r4-go`, `.btn.secondary`).
    public static let fill = ink.opacity(0.10)
    /// `--r4-pbg` / `--r4-pink` the prominent capsule on the play skin (white; its label is `onPrimary`).
    public static let cream = CheinPalette.player.primaryFill
    /// `--r2-btn` / `--r2-on-btn` primary capsule.
    public static let primary = ink
    public static let onPrimary = ground
    /// `--r2-accent` links and the tinted button (写评价, 全部 23 条).
    public static let accent = CheinPalette.player.accent
    /// `--r2-jade` open / available dots.
    public static let jade = CheinPalette.player.success
    /// `--r2-raised` placeholder media and the timeline step discs.
    public static let raised = CheinPalette.player.raised
    /// `.a1-searchf` field fill (search page) and the deeper results-bar fill.
    public static let searchFill = CheinPalette.player.systemFill
    public static let searchFillDeep = CheinPalette.player.systemFillStrong
    /// `.a1-row .li` icon squares on the search page, in category order (城市探索 美食 摄影 夜游 骑行 书店 自然 亲子).
    /// Neutral since U10: one grey tile under a white glyph (11:1); the categories differ by symbol and title.
    public static let categoryTints: [Color] = Array(repeating: CheinPalette.player.strong, count: 8)
    /// `.a1-row .li` 在地图上找 and the warning row.
    public static let mapTint = categoryTints[4]
    public static let warnTint = categoryTints[1]
    /// `--a1-hot`: selected tab, unread dot, meter fill, 自由探索 dot and eyebrow (white; never red).
    public static let hot = accent
    /// `.a1-dot.ok` 进行中 / 免费加入.
    public static let ok = jade
    /// `.a1-dot.warn` Beta / 即将开始.
    public static let warn = CheinPalette.player.warning
    /// `.cyt-segmented` track and its selected thumb.
    public static let segTrack = searchFill
    public static let segThumb = Color(red: 0x63 / 255, green: 0x63 / 255, blue: 0x66 / 255)
    /// `.cv` / `.im` photo well before the cover loads.
    public static let well = raised
    /// `.glass-btn` tint over the blur (rgba(40,40,44,.55)).
    public static let glassTint = Color(red: 40 / 255, green: 40 / 255, blue: 44 / 255).opacity(0.55)
    /// `.a1-row .li` icon tiles for 创建俱乐部 / 成为商家 (发布 uses `seal`): grey tiles under a white glyph.
    public static let tileGreen = CheinPalette.player.strong
    public static let tileOchre = CheinPalette.player.strong
    /// Notification type discs (`.home-search-nrow .ic`): grey discs under a white glyph since U10; the type is the
    /// symbol, not the hue.
    public static let discGreen = CheinPalette.player.strong
    public static let discPink = CheinPalette.player.strong
    public static let discBlue = CheinPalette.player.strong
    public static let discPurple = CheinPalette.player.strong
    /// Own-location puck, walker dot and nav route (`#0A84FF`, proto nav-turn.js), named for maps (L03 walker, L19 nav
    /// glyph, L20 location puck). Map artwork keeps its colour, so this stays blue.
    public static let location = Color(red: 10 / 255, green: 132 / 255, blue: 255 / 255)
}

extension Font {
    /// The 64 pt `.a1-pass-n b` count: the system face, heavy, scaling with `style` (never a fixed size).
    public static func cheinDisplay(_ size: CGFloat, relativeTo style: Font.TextStyle) -> Font {
        .cheinFigure(size, weight: .heavy, relativeTo: style)
    }
}

extension View {
    /// Text and symbols in a bar, in a segmented control or in an icon well of fixed size stop growing at xxxLarge, as
    /// in the system's own bars. Buttons with such a label also show it large on a long press.
    public func cheinBarText() -> some View {
        dynamicTypeSize(...DynamicTypeSize.xxxLarge)
    }
}

/// `.glass-btn` (44 pt circle) and `.a1-city` / `.a1-bellb` (capsule) on the A1 root bar: blur under a 55 % dark
/// tint and a hairline. Functional toolbar layer only, never on cards.
/// A glass button is part of a bar: its text stops growing at xxxLarge, like the system's own bars.
public struct CheinPaperGlassStyle: ButtonStyle {
    public enum Shape { case circle, capsule }
    private let shape: Shape

    public init(_ shape: Shape = .circle) { self.shape = shape }

    public func makeBody(configuration: Configuration) -> some View {
        let base = configuration.label
            .font(.chein(.body, weight: .semibold))
            .foregroundStyle(CheinPaper.ink)
            .cheinBarText()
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
        .modifier(CheinPressScale(isPressed: configuration.isPressed, scale: 0.94))
        .modifier(CheinDisabledLook())
    }
}

/// `.seg.cyt-segmented`: the one segmented control of the kit (proto `core/a1-skin-1219f.js` lines 99–104, applied to
/// every A1 page): a 36 pt track with 2 pt padding and a 10 pt corner in `rgba(120,120,128,.24)` (light `.14`,
/// `palette.systemFill`); equal 32 pt segments, 14 pt 600 ink labels; the selected segment sits on an 8 pt-corner thumb
/// `#636366` (light `#FFFFFF`) with `box-shadow: 0 3px 8px rgba(0,0,0,.18)`.
///
/// Behaviour is the system segmented control's: one selection; each segment is a button with `.isButton` and
/// `.isSelected` for VoiceOver; `.selection` haptic on change; a spring thumb (a short fade under Reduce Motion);
/// labels scale up to xxxLarge, stay on one line and show large on a long press at accessibility sizes. From xLarge
/// the segments are as wide as their labels need; a set that still does not fit scrolls sideways.
///
/// The three initialisers are thin adapters over one body and differ only in how the selection is passed.
/// `index:` keeps its built-in page side margin (主页 / 漫游 place it without padding of their own).
public struct CheinPaperSegmented: View {
    private let titles: [String]
    private let selected: Int
    private let select: (Int) -> Void
    private let sideMargin: CGFloat
    @Namespace private var thumb
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.cheinPalette) private var palette
    @Environment(\.dynamicTypeSize) private var typeSize

    private init(titles: [String], selected: Int, sideMargin: CGFloat, select: @escaping (Int) -> Void) {
        self.titles = titles
        self.selected = selected
        self.select = select
        self.sideMargin = sideMargin
    }

    /// Selected index plus a change handler (clubs, teams, club office).
    public init(_ labels: [String], selected: Int, select: @escaping (Int) -> Void) {
        self.init(titles: labels, selected: selected, sideMargin: 0, select: select)
    }

    /// Binding to the selected index (首页 / 通知 / 官方活动 / 项目).
    public init(_ titles: [String], selection: Binding<Int>) {
        self.init(titles: titles, selected: selection.wrappedValue, sideMargin: 0) { selection.wrappedValue = $0 }
    }

    /// Binding to the selected index, with the page's side margin built in (主页 / 漫游).
    public init(_ titles: [String], index: Binding<Int>) {
        self.init(titles: titles, selected: index.wrappedValue, sideMargin: CheinPaperMetric.side) { index.wrappedValue = $0 }
    }

    public var body: some View {
        Group {
            if typeSize < .xLarge {
                segments(whole: false)
            } else {
                ViewThatFits(in: .horizontal) {
                    segments(whole: true)
                    ScrollViewReader { proxy in
                        ScrollView(.horizontal, showsIndicators: false) { segments(whole: true) }
                            .onAppear { proxy.scrollTo(selected, anchor: .center) }
                            .onChange(of: selected) { _, index in
                                withAnimation(reduceMotion ? nil : CheinMotion.glass) { proxy.scrollTo(index, anchor: .center) }
                            }
                    }
                }
            }
        }
        .cheinBarText()
        .padding(2)
        .frame(minHeight: CheinPaperSegmentedMetric.track)
        .background(palette.systemFill, in: RoundedRectangle(cornerRadius: CheinPaperSegmentedMetric.trackRadius, style: .continuous))
        .animation(reduceMotion ? .easeOut(duration: 0.15) : CheinMotion.glass, value: selected)
        .padding(.horizontal, sideMargin)
        .cheinHaptic(.selection, trigger: selected)
        .accessibilityElement(children: .contain)
    }

    /// `whole`: no label is shortened; the segments share what is left.
    private func segments(whole: Bool) -> some View {
        HStack(spacing: 0) {
            ForEach(titles.indices, id: \.self) { index in
                segment(index, whole: whole).id(index)
            }
        }
    }

    private func segment(_ index: Int, whole: Bool) -> some View {
        let on = index == selected
        return Button {
            guard index != selected else { return }
            select(index)
        } label: {
            Text(titles[index])
                .font(.chein(.subhead, weight: .semibold))
                .foregroundStyle(palette.textPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                .fixedSize(horizontal: whole, vertical: false)
                .padding(.horizontal, whole ? 8 : 4)
                .padding(.vertical, 6)
                .frame(maxWidth: .infinity, minHeight: CheinPaperSegmentedMetric.segment)
                .background {
                    if on {
                        RoundedRectangle(cornerRadius: CheinPaperSegmentedMetric.thumbRadius, style: .continuous)
                            .fill(thumbFill)
                            .shadow(color: .black.opacity(0.18), radius: 4, y: 3)
                            .matchedGeometryEffect(id: thumbID(index), in: thumb)
                    }
                }
                .padding(.vertical, CheinPaperSegmentedMetric.overhang)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        // The 44 pt target reaches past the drawn segment; the track keeps its height.
        .padding(.vertical, -CheinPaperSegmentedMetric.overhang)
        .accessibilityAddTraits(on ? [.isButton, .isSelected] : [.isButton])
        .accessibilityShowsLargeContentViewer { Text(titles[index]) }
    }

    /// One id lets the thumb travel between the segments. Reduce Motion: one id per segment, so it fades in its place.
    private func thumbID(_ index: Int) -> String {
        let id = "chein.paper.segmented.thumb"
        return reduceMotion ? id + String(index) : id
    }

    /// `.thumb` `#636366` on the player side, `#FFFFFF` (the light card) on the merchant side.
    private var thumbFill: Color { palette.side == .player ? CheinPaper.segThumb : palette.surface }
}

/// `.seg.cyt-segmented` geometry (a1-skin-1219f.js:99–103).
public enum CheinPaperSegmentedMetric {
    public static let track: CGFloat = 36
    public static let trackRadius: CGFloat = 10
    public static let segment: CGFloat = 32
    public static let thumbRadius: CGFloat = 8
    /// What the touch target reaches above and below a segment.
    static let overhang: CGFloat = (CheinHit.minimum - segment) / 2
}

private struct CheinPaperSegmentedPreview: View {
    @State private var a = 0
    @State private var b = 1
    @State private var c = 2
    var body: some View {
        VStack(spacing: 20) {
            CheinPaperSegmented(["主题", "活动"], selection: $a)
            CheinPaperSegmented(["我的", "成就", "帖文", "关于"], index: $b)
            CheinPaperSegmented(["帖文", "活动", "概览"], selected: c) { c = $0 }
        }
        .padding(.vertical, 24)
        .padding(.horizontal, 16)
        .frame(maxHeight: .infinity, alignment: .top)
        .background(CheinPaper.ground)
    }
}

#Preview("CheinPaperSegmented · one look") {
    CheinPaperSegmentedPreview()
}

#Preview("CheinPaperSegmented · merchant") {
    CheinPaperSegmented(["全部", "待核销", "已完成"], selected: 1) { _ in }
        .padding(16)
        .frame(maxHeight: .infinity, alignment: .top)
        .background(CheinPalette.merchant.ground)
        .cheinMerchantSide()
}

#Preview("CheinPaperSegmented · AX3") {
    CheinPaperSegmented(["我的", "附近招募"], selected: 0) { _ in }
        .padding(16)
        .background(CheinPaper.ground)
        .dynamicTypeSize(.accessibility3)
}

extension Font {
    /// `--a1-serif` / `--r2-serif` at the prototype's 900: the bundled Noto Serif SC Black (see `CheinSerifFace`),
    /// scaling with `style` (Dynamic Type). Display titles, seal glyphs and moments only, never body text.
    public static func cheinSerif(_ size: CGFloat, relativeTo style: Font.TextStyle) -> Font {
        .custom(CheinSerifFace.display, size: size, relativeTo: style)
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
    private let shadow: Bool
    private let picture: Picture

    /// `border` 9 / hole 3.6 / pitch 10 is the detail cover (`.r2-stamp`); 6 / 2.8 / 8 the list thumbnail (`.a1-stamp`).
    /// `shadow: false` drops the drop shadow, for a stamp printed flat on a card (a ticket's cover).
    public init(border: CGFloat = 9, hole: CGFloat = 3.6, pitch: CGFloat = 10, shadow: Bool = true,
                @ViewBuilder picture: () -> Picture) {
        self.border = border
        self.hole = hole
        self.pitch = pitch
        self.shadow = shadow
        self.picture = picture()
    }

    public var body: some View {
        picture
            .clipped()
            .overlay(Rectangle().strokeBorder(Color.black.opacity(0.12), lineWidth: 0.5))
            .padding(border)
            .background(CheinPaper.stampPaper)
            .mask(CheinPerforatedEdge(hole: hole, pitch: pitch).fill(style: FillStyle(eoFill: true)))
            .shadow(color: .black.opacity(shadow ? 0.28 : 0), radius: shadow ? 9 : 0, y: shadow ? 8 : 0)
            .accessibilityHidden(true)
    }
}

/// `.r2-seal`: a square grey seal with an inner rule and one serif glyph; `stamped: false` is the dashed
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

/// `.r2-btn`: the 52 pt dock capsule; `.primary` white on black, `.glass` a translucent circle for one symbol.
public struct CheinDockButtonStyle: ButtonStyle {
    public enum Kind { case primary, glass }
    private let kind: Kind

    public init(_ kind: Kind = .primary) { self.kind = kind }

    public func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.chein(.body, weight: .semibold))
            .modifier(CheinDockLines())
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
            .modifier(CheinPressScale(isPressed: configuration.isPressed, scale: 0.96))
            .modifier(CheinDisabledLook())
    }
}

/// One line; at accessibility sizes the label takes the lines it needs and is never cut off.
private struct CheinDockLines: ViewModifier {
    @Environment(\.dynamicTypeSize) private var typeSize

    func body(content: Content) -> some View {
        content
            .lineLimit(typeSize.isAccessibilitySize ? nil : 1)
            .multilineTextAlignment(.center)
            .padding(.vertical, typeSize.isAccessibilitySize ? 8 : 0)
    }
}

// MARK: - r2 grouped list kit (proto ticketing-a/00-r2-1219f.js `.r2-sec` / `.r2-list` / `.r2-row`)

/// `.r2-sec`: 22 pt bold section title on the 20 pt margin, an optional trailing value (15 pt), 30 pt above, 12 below.
public struct CheinPaperSection<Trailing: View>: View {
    private let title: String
    private let top: CGFloat
    private let side: CGFloat
    private let trailing: Trailing
    @Environment(\.dynamicTypeSize) private var typeSize

    public init(_ title: String, top: CGFloat = 30, side: CGFloat = CheinPaperMetric.side, @ViewBuilder trailing: () -> Trailing) {
        self.title = title
        self.top = top
        self.side = side
        self.trailing = trailing()
    }

    public var body: some View {
        CheinLargeText.line(typeSize, alignment: .firstTextBaseline, spacing: 12) {
            Text(title)
                .font(.chein(.title2, weight: .bold))
                .foregroundStyle(CheinPaper.ink)
                .accessibilityAddTraits(.isHeader)
            if !typeSize.isAccessibilitySize { Spacer(minLength: 12) }
            trailing
                .font(.chein(.subhead, weight: .medium))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, side)
        .padding(.top, top)
        .padding(.bottom, 12)
    }
}

extension CheinPaperSection where Trailing == EmptyView {
    public init(_ title: String, top: CGFloat = 30, side: CGFloat = CheinPaperMetric.side) {
        self.init(title, top: top, side: side) { EmptyView() }
    }
}

public enum CheinPaperMetric {
    /// Page side margin of the 朱印 skin: 16 pt, as every page of the approved HTML renders it (its own CSS says 20, a
    /// later rule wins), and the same as the page titles.
    public static let side = CheinSpace.side
    /// Serif display tracking (`.onb-h1`, `.r5-moment`, `.bpr-h`: `letter-spacing:.5px`), for `.tracking(_:)`.
    public static let serifTracking: CGFloat = 0.5
    /// `.r2-list` corner.
    public static let listRadius: CGFloat = 22
    /// `.a1-list` corner (search page).
    public static let a1Radius: CGFloat = 20
}

/// `.r2-list`: card fill, 22 pt corner, 16 pt side margin. Rows inside draw their own hairline.
public struct CheinPaperList<Content: View>: View {
    private let radius: CGFloat
    private let side: CGFloat
    private let content: Content

    public init(radius: CGFloat = CheinPaperMetric.listRadius, side: CGFloat = CheinPaperMetric.side, @ViewBuilder content: () -> Content) {
        self.radius = radius
        self.side = side
        self.content = content()
    }

    public var body: some View {
        VStack(spacing: 0) { content }
            .background(CheinPaper.card, in: RoundedRectangle(cornerRadius: radius, style: .continuous))
            .clipShape(RoundedRectangle(cornerRadius: radius, style: .continuous))
            .padding(.horizontal, side)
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
            .cheinBarText()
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
    @Environment(\.dynamicTypeSize) private var typeSize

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
                // Beside the title there is no room for a value at accessibility sizes.
                if typeSize.isAccessibilitySize { trailing }
            }
            .multilineTextAlignment(.leading)
            .frame(maxWidth: .infinity, alignment: .leading)
            if !typeSize.isAccessibilitySize { trailing }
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

/// `.r2-dot` / `.a1-dot`: a 7 pt status dot before a short label (dot + word, never colour alone).
public struct CheinPaperDot: View {
    private let text: String
    private let color: Color
    private let font: Font
    private let singleLine: Bool
    @Environment(\.dynamicTypeSize) private var typeSize
    /// `.r2-dot`: 13 pt medium word on one line.
    public init(_ text: String, color: Color = CheinPaper.jade, style: CheinTextStyle = .footnote) {
        self.text = text
        self.color = color
        self.font = .chein(style, weight: .medium)
        self.singleLine = true
    }
    /// `.a1-dot`: the 首页 rails' dot with a caller font.
    public init(_ text: String, tint: Color, font: Font = .chein(.footnote)) {
        self.text = text
        self.color = tint
        self.font = font
        self.singleLine = false
    }
    public var body: some View {
        HStack(spacing: 6) {
            Circle().fill(color).frame(width: 7, height: 7).accessibilityHidden(true)
            Text(text)
                .font(font)
                .foregroundStyle(CheinPaper.ink2)
                .lineLimit(singleLine && !typeSize.isAccessibilitySize ? 1 : nil)
        }
        .accessibilityElement(children: .combine)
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
/// white on black, unselected the press fill with a hairline. The hit area is padded to 44 pt.
public struct CheinPaperChip: View {
    private let title: String
    private let symbol: String?
    private let isOn: Bool
    private let action: () -> Void
    @Environment(\.dynamicTypeSize) private var typeSize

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
                    .lineLimit(typeSize.isAccessibilitySize ? nil : 1)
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

/// The system face under the family name UIKit reports for it. A face name that is not installed ("SF Pro Display")
/// draws as thin Helvetica and drops its weight, so no display number may ask for one.
private enum CheinSystemFace {
    static let family: String? = {
        #if canImport(UIKit)
        let name = UIFont.systemFont(ofSize: UIFont.systemFontSize).familyName
        return UIFont(name: name, size: UIFont.systemFontSize)?.familyName == name ? name : nil
        #else
        return nil
        #endif
    }()
}

extension Font {
    /// `--sysd` display figures at a prototype size: the system face at `size`, scaled with Dynamic Type through
    /// `style`. By family name SwiftUI does the scaling, so a page's own text-size limit counts too; without the
    /// name the size comes from `style`'s metrics. Not for italics (the slant drops the weight).
    public static func cheinFigure(_ size: CGFloat, weight: Font.Weight = .bold, relativeTo style: Font.TextStyle) -> Font {
        if let family = CheinSystemFace.family {
            return .custom(family, size: size, relativeTo: style).weight(weight)
        }
        #if canImport(UIKit)
        let metric: UIFont.TextStyle = switch style {
        case .largeTitle: .largeTitle
        case .title: .title1
        case .title3: .title3
        default: .title2
        }
        let scaled = UIFontMetrics(forTextStyle: metric).scaledValue(for: size)
        #else
        let scaled = size
        #endif
        return .system(size: scaled, weight: weight, design: .default)
    }
}

/// `.r2-btn.tinted`: 44 pt capsule, accent (white) at 16 % behind accent text, 15 semibold, 20 pt sides.
public struct CheinPaperTintedButtonStyle: ButtonStyle {
    public init() {}
    public func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.chein(.subhead, weight: .semibold))
            .foregroundStyle(CheinPaper.accent)
            .modifier(CheinDockLines())
            .padding(.horizontal, 20)
            .frame(minHeight: CheinHit.minimum)
            .background(CheinPaper.accent.opacity(0.16), in: Capsule())
            .contentShape(Capsule())
            .modifier(CheinPressScale(isPressed: configuration.isPressed, scale: 0.96))
            .modifier(CheinDisabledLook())
    }
}

// MARK: - Additive kit (parity 1220 · clubs / teams)

extension CheinPaper {
    /// `.cyt-segmented` track: rgba(118,118,128,.2).
    public static let track = Color(red: 118 / 255, green: 118 / 255, blue: 128 / 255).opacity(0.2)
    /// `.glass-btn` over a cover: raised at 56 %.
    public static let glass = raised.opacity(0.56)
    /// `.cz-chan` / quiet pill: white 12 %.
    public static let pill = Color.white.opacity(0.12)
    /// Icon well in a grouped row (`.cell.icon .ic`): white 8 %. (`well` is the 首页 photo well.)
    public static let iconWell = Color.white.opacity(0.08)
    /// `--r2-alert`: pinned notice glyph (white). Destructive text is `danger` (`destructive`), not this.
    public static let alert = accent
    /// `--r3-green` on dark paper: live / recruiting dots (white, never red). A switch takes `switchOn` instead,
    /// because a white track hides the white knob.
    public static let green = CheinPalette.player.success
    /// Switch on-track on dark paper.
    public static let switchOn = CheinPalette.player.switchOn
}

/// Direction A light set (`r3.LIGHT`: club-director, club-live-board, club office pages): the same roles on the light
/// grey ground, read from `CheinPalette.merchant`.
public enum CheinPaperLight {
    public static let ground = CheinPalette.merchant.ground
    public static let card = CheinPalette.merchant.surface
    public static let ink = CheinPalette.merchant.textPrimary
    public static let ink2 = CheinPalette.merchant.textSecondary
    public static let ink3 = CheinPalette.merchant.textTertiary
    public static let line = ink.opacity(0.10)
    /// `--r3-accent` the dark grey seal on the light ground.
    public static let seal = CheinPalette.merchant.seal
    public static let onSeal = CheinPalette.merchant.primaryText
    public static let green = CheinPalette.merchant.success
    public static let orange = CheinPalette.merchant.warning
    public static let meter = CheinPalette.merchant.textPrimary
    public static let glass = CheinPalette.merchant.surface.opacity(0.62)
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
            .cheinBarText()
            .frame(width: CheinHit.minimum, height: CheinHit.minimum)
            .background { Circle().fill(.ultraThinMaterial).overlay(Circle().fill(fill)) }
            .contentShape(Circle())
            .modifier(CheinPressScale(isPressed: configuration.isPressed, scale: 0.94))
            .modifier(CheinDisabledLook())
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
