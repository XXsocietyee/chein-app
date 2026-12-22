import CheinAssets
import CheinDesign
import SwiftUI

/// Prototype timings from `proto/pages/widgets/widgets-gallery.js` that CheinMotion does not tokenise.
enum L01WidgetTime {
    /// A long-pressed widget stays lifted this long before the action sheet opens.
    static let lift: TimeInterval = 0.16
    /// `.wg.gone` shrink before the empty slot replaces the widget.
    static let gone: TimeInterval = 0.32
    /// `.wg-here::after` location ping.
    static let ping: TimeInterval = 2.2
    /// Half a wiggle of the jiggle mode (`wgJig .26s alternate`).
    static let jiggle: TimeInterval = 0.26
    /// 感兴趣 pop (`wgPop .45s`, peak at 40 %).
    static let popUp: TimeInterval = 0.18
    static let popDown: TimeInterval = 0.27
}

/// Real WidgetKit / device geometry the preview is drawn at (402 pt phone).
enum L01WidgetGeometry {
    static let small: CGFloat = 1
    static let medium: CGFloat = 364.0 / 170.0
    static let large: CGFloat = 364.0 / 382.0
    static let lockScreen: CGFloat = 364.0 / 634.0
    static let controlCenter: CGFloat = 364.0 / 466.0
    static let standbyWidth: CGFloat = 364
    static let standbyHeight: CGFloat = 167
    /// The city fog map is authored on the 170 pt small widget.
    static let fogUnit: CGFloat = 170
}

private enum L01WidgetFamily {
    case small, medium, large

    var ratio: CGFloat {
        switch self {
        case .small: L01WidgetGeometry.small
        case .medium: L01WidgetGeometry.medium
        case .large: L01WidgetGeometry.large
        }
    }
}

// Art colours specific to the WidgetKit previews, from widgets-gallery.js.
private extension CheinColor {
    static func widget(_ rgb: UInt32, _ alpha: Double = 1) -> Color {
        Color(red: Double(rgb >> 16) / 255, green: Double((rgb >> 8) & 255) / 255,
              blue: Double(rgb & 255) / 255, opacity: alpha)
    }

    static let widgetTint = widget(0xD1D1D6)
    /// `.wg-ico.chein / .maps / .cam / .wx` home-screen icon art (gradient stops, glyph ink).
    static let wgCheinTop = widget(0x3A3A3E)
    static let wgCheinBase = widget(0x0B0D14)
    static let wgMapsTop = widget(0x3A3A3E)
    static let wgMapsBase = widget(0x161618)
    static let wgMapsInk = widget(0xD8D8DC)
    static let wgCamTop = widget(0x3A3A3E)
    static let wgCamBase = widget(0x161618)
    static let wgCamInk = widget(0xD8D8DC)
    static let wgWxTop = widget(0x3A3A3E)
    static let wgWxBase = widget(0x161618)
    static let widgetNoteInk = widget(0xF2F2F7)
    static let widgetNoteBorder = widget(0xD1D1D6)
}

/// Sky × appearance palette (`.wg-root[data-sky][data-ap]` CSS variables), built from CheinColor tokens.
struct L01WidgetLook: Equatable {
    let sky: String
    let look: String

    var glassy: Bool { look == "clear" || look == "tinted" }
    var tinted: Bool { look == "tinted" }
    var dark: Bool { look == "dark" }

    var ink: Color { tinted ? CheinColor.widgetTint : .white }
    var ink2: Color { ink.opacity(0.78) }
    var track: Color { ink.opacity(0.26) }

    // .wg-root[data-sky]: --s1, --s2, --s3, --acc and --fogc.
    private var palette: (top: Color, bottom: Color, glow: Color, accent: Color, fog: Color) {
        let color = CheinColor.widget
        switch sky {
        case "dawn":
            return (color(0x9A9A9F, 1), color(0x48484A, 1), color(0xF2F2F7, 1),
                    color(0xF2F2F7, 1), color(0xE5E5EA, 0.74))
        case "dusk":
            return (color(0x7C7C80, 1), color(0x2C2C2E, 1), color(0xE5E5EA, 1),
                    color(0xE5E5EA, 1), color(0xD8D8DC, 0.66))
        case "night":
            return (color(0x3A3A3C, 1), color(0x0E0E10, 1), color(0xAEAEB2, 1),
                    color(0xE5E5EA, 1), color(0x8E8E93, 0.55))
        default:
            return (color(0x8E8E93, 1), color(0x3A3A3C, 1), color(0xF2F2F7, 1),
                    .white, color(0xE5E5EA, 0.42))
        }
    }

    var glow: Color { palette.glow }

    var accent: Color {
        if glassy { return ink }
        return dark ? palette.top : palette.accent
    }

    var fog: Color {
        if glassy { return ink.opacity(tinted ? 0.1 : 0.12) }
        return dark ? CheinColor.widget(0x28282E, 0.72) : palette.fog
    }

    /// CSS 160° projects the rectangle onto the gradient axis, including wide widgets.
    var skyGradient: some View {
        let colors = dark ? [CheinColor.widget(0x26262A), CheinColor.widget(0x141416)] : [palette.top, palette.bottom]
        return GeometryReader { geo in
            let w = max(1, geo.size.width)
            let h = max(1, geo.size.height)
            let angle = CGFloat.pi / 9
            let half = (w * sin(angle) + h * cos(angle)) / 2
            let x = half * sin(angle) / w
            let y = half * cos(angle) / h
            LinearGradient(colors: colors, startPoint: UnitPoint(x: 0.5 - x, y: 0.5 - y),
                           endPoint: UnitPoint(x: 0.5 + x, y: 0.5 + y))
        }
    }

    /// `--mapo`
    var mapOpacity: Double {
        switch look {
        case "dark": 0.45
        case "clear": 0.28
        case "tinted": 0.24
        default: 0.55
        }
    }

    var paper: Color {
        switch look {
        case "dark": CheinColor.surface
        case "clear": CheinColor.textPrimary.opacity(0.08)
        case "tinted": CheinColor.widgetTint.opacity(0.08)
        default: CheinColor.collectionPaper
        }
    }

    var paperInk: Color {
        switch look {
        case "dark": CheinColor.textPrimary.opacity(0.85)
        case "clear": CheinColor.textPrimary
        case "tinted": CheinColor.widgetTint
        default: CheinColor.primaryText.opacity(0.72)
        }
    }

    var seal: Color {
        switch look {
        case "clear": CheinColor.textPrimary.opacity(0.94)
        case "tinted": CheinColor.widgetTint
        case "dark": CheinColor.widget(0x3A3A3C)
        default: CheinColor.collectionInk
        }
    }

    var sealGlyph: Color { glassy ? CheinColor.ground.opacity(0.75) : CheinColor.primaryFill }
}

/// `.wg` background for the current appearance.
private struct L01WidgetFill: View {
    let look: L01WidgetLook

    var body: some View {
        if look.glassy {
            ZStack {
                Rectangle().fill(.ultraThinMaterial)
                look.ink.opacity(look.tinted ? 0.12 : 0.07)
            }
        } else {
            look.skyGradient
        }
    }
}

/// Fixed-geometry widget surface: family aspect ratio, 22 pt continuous corners, inset highlight.
private struct L01WidgetCard<Content: View>: View {
    let look: L01WidgetLook
    let family: L01WidgetFamily
    @ViewBuilder var content: () -> Content

    var body: some View {
        Color.clear
            .aspectRatio(family.ratio, contentMode: .fit)
            .overlay { content() }
            .background { L01WidgetFill(look: look) }
            .clipShape(CheinRadius.continuous(CheinRadius.card))
            .overlay(
                CheinRadius.continuous(CheinRadius.card)
                    .strokeBorder(look.tinted ? CheinColor.widgetTint.opacity(0.5) : CheinColor.textPrimary.opacity(look.glassy ? 0.42 : 0.18), lineWidth: 0.6)
            )
            .foregroundStyle(look.ink)
            .dynamicTypeSize(...DynamicTypeSize.xLarge)
    }
}

/// Press → 0.96, hold 0.48 s → lift 1.04 + medium haptic → action sheet. Tap opens the widget's page.
private struct L01WidgetHold<Content: View>: View {
    let enabled: Bool
    let label: String
    var combine = true
    let tap: () -> Void
    let hold: () -> Void
    @ViewBuilder var content: () -> Content
    @Environment(\.accessibilityReduceMotion) private var reduce
    @Environment(\.cheinLang) private var lang
    @GestureState private var pressing = false
    @State private var lifted = false
    @State private var lifts = 0

    var body: some View {
        content()
            .scaleEffect(reduce ? 1 : (lifted ? 1.04 : (pressing ? 0.96 : 1)))
            .shadow(
                color: CheinColor.ground.opacity(lifted ? 0.5 : 0.28),
                radius: lifted ? CheinSpace.sectionTop : CheinSpace.side,
                y: lifted ? CheinSpace.titleToContent : CheinRadius.xs + 2
            )
            .animation(reduce ? nil : CheinMotion.pop, value: pressing)
            .animation(reduce ? nil : CheinMotion.pop, value: lifted)
            .contentShape(CheinRadius.continuous(CheinRadius.card))
            .gesture(
                LongPressGesture(minimumDuration: L01Time.pressHold, maximumDistance: CheinRadius.xs)
                    .updating($pressing) { down, state, _ in state = enabled && down }
                    .exclusively(before: TapGesture())
                    .onEnded { gesture in
                        guard enabled else { return }
                        switch gesture {
                        case .first:
                            lifted = true
                            lifts += 1
                            Task { @MainActor in
                                try? await Task.sleep(nanoseconds: UInt64(L01WidgetTime.lift * 1_000_000_000))
                                lifted = false
                                hold()
                            }
                        case .second:
                            tap()
                        }
                    }
            )
            .cheinHaptic(.medium, trigger: lifts)
            .accessibilityElement(children: combine ? .combine : .contain)
            .accessibilityLabel(Text(label))
            .accessibilityAddTraits(.isButton)
            .accessibilityAction { if enabled { tap() } }
            .accessibilityAction(named: Text(CheinCopy(zh: "编辑小组件", en: "Edit Widget").text(lang))) { if enabled { hold() } }
    }
}

/// Home-screen jiggle (`wgJig`): ±1.2° (±0.5° for the large widget), neighbours out of phase.
private struct L01WidgetJiggle: ViewModifier {
    let on: Bool
    var amplitude: Double = 1.2
    var late = false
    @Environment(\.accessibilityReduceMotion) private var reduce

    func body(content: Content) -> some View {
        if on && !reduce {
            let from = late ? amplitude : -amplitude
            content.keyframeAnimator(initialValue: from, repeating: true) { view, angle in
                view.rotationEffect(.degrees(angle))
            } keyframes: { _ in
                CubicKeyframe(-from, duration: L01WidgetTime.jiggle)
                CubicKeyframe(from, duration: L01WidgetTime.jiggle)
            }
        } else {
            content
        }
    }
}

/// Fogged mini-map: district under fog, walked streets cut clear (same idea as roam-passport).
private struct L01WidgetFog: View {
    let look: L01WidgetLook
    let holes: [[CGFloat]]
    let route: [[CGPoint]]

    var body: some View {
        ZStack {
            // `.wg-map`: grayscale(1) brightness(2.4) contrast(1.25), screen-blended at --mapo
            L01ImpactMapArt(lift: 2.4, zoom: 2.6, focus: UnitPoint(x: 0.38, y: 0.46))
                .saturation(0)
                .contrast(1.25)
                .blendMode(.screen)
                .opacity(look.mapOpacity)
            Canvas { ctx, size in
                let k = size.width / L01WidgetGeometry.fogUnit
                var lit = Path()
                for line in route {
                    guard let first = line.first else { continue }
                    lit.move(to: CGPoint(x: first.x * k, y: first.y * k))
                    for point in line.dropFirst() { lit.addLine(to: CGPoint(x: point.x * k, y: point.y * k)) }
                }
                ctx.stroke(lit, with: .color(look.accent.opacity(0.7)), style: StrokeStyle(lineWidth: size.width / 60, lineCap: .round, lineJoin: .round))
                ctx.drawLayer { layer in
                    layer.fill(Path(CGRect(origin: .zero, size: size)), with: .color(look.fog))
                    layer.blendMode = .destinationOut
                    layer.addFilter(.blur(radius: size.width / 22))
                    for hole in holes where hole.count == 3 {
                        let r = hole[2] * k
                        layer.fill(Path(ellipseIn: CGRect(x: hole[0] * k - r, y: hole[1] * k - r, width: r * 2, height: r * 2)), with: .color(CheinColor.ground))
                    }
                }
            }
        }
        .accessibilityHidden(true)
    }
}

/// Red seal from 收集册 `.cb-seal`: 白文 (glyph cut out of red) and 朱文 (red glyph + red border) alternate.
private struct L01WidgetSeal: View {
    let glyph: String
    let shape: Int
    let white: Bool
    let tilt: Double
    let size: CGFloat
    let seal: Color
    let glyphInk: Color

    var body: some View {
        ZStack {
            outline
            Text(glyph)
                .font(.chein(.title1, weight: .bold))
                .fontDesign(.serif)
                .lineLimit(1)
                .minimumScaleFactor(0.3)
                .foregroundStyle(white ? glyphInk : seal)
                .padding(size * 0.2)
        }
        .frame(width: size, height: size)
        .rotationEffect(.degrees(tilt))
        .opacity(0.94)
        .accessibilityHidden(true)
    }

    @ViewBuilder
    private var outline: some View {
        switch shape {
        case 1:
            if white {
                ZStack {
                    Circle().fill(seal).padding(size * 0.05)
                    Circle().strokeBorder(glyphInk, lineWidth: size * 0.024).padding(size * 0.12)
                }
            } else {
                ZStack {
                    Circle().strokeBorder(seal, lineWidth: size * 0.07).padding(size * 0.06)
                    Circle().strokeBorder(seal, lineWidth: size * 0.016).padding(size * 0.145)
                }
            }
        case 2:
            if white {
                ZStack {
                    RoundedRectangle(cornerRadius: size * 0.22, style: .continuous).fill(seal).padding(size * 0.07)
                    RoundedRectangle(cornerRadius: size * 0.15, style: .continuous).strokeBorder(glyphInk, lineWidth: size * 0.022).padding(size * 0.15)
                }
            } else {
                RoundedRectangle(cornerRadius: size * 0.22, style: .continuous).strokeBorder(seal, lineWidth: size * 0.07).padding(size * 0.08)
            }
        case 3:
            if white {
                Ellipse().fill(seal).padding(.horizontal, size * 0.12).padding(.vertical, size * 0.04)
            } else {
                Ellipse().strokeBorder(seal, lineWidth: size * 0.065).padding(.horizontal, size * 0.13).padding(.vertical, size * 0.05)
            }
        default:
            if white {
                RoundedRectangle(cornerRadius: size * 0.07).fill(seal).padding(size * 0.07)
            } else {
                ZStack {
                    RoundedRectangle(cornerRadius: size * 0.05).strokeBorder(seal, lineWidth: size * 0.07).padding(size * 0.09)
                    RoundedRectangle(cornerRadius: size * 0.02).strokeBorder(seal, lineWidth: size * 0.016).padding(size * 0.17)
                }
            }
        }
    }
}

/// Stamp styles for `L01Fixtures.stamps` (shape, 白文, tilt) from the prototype `STAMPS`.
private enum L01WidgetStamps {
    static let shape = [0, 1, 2, 3, 0, 1]
    static let white = [true, false, true, false, false, true]
    static let tilt: [Double] = [-7, 5, -3, 8, -5, 4]
}

/// `.wg-ann`: family, data-source page id, refresh policy and intent, for the native build.
private struct L01WidgetNote: View {
    let lines: [CheinCopy]
    @Environment(\.cheinLang) private var lang

    var body: some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(verbatim: lines[0].text(lang))
                .font(.chein(.caption, weight: .bold))
                .fontDesign(.monospaced)
                .foregroundStyle(CheinColor.widgetNoteBorder)
            row(CheinCopy(zh: "数据", en: "Data"), lines[1], mono: true)
            row(CheinCopy(zh: "刷新", en: "Refresh"), lines[2], mono: false)
            row(CheinCopy(zh: "意图", en: "Intent"), lines[3], mono: false)
        }
        .padding(.horizontal, CheinRadius.xs)
        .padding(.vertical, CheinRadius.xs - 2)
        .padding(1) // Reserve the CSS border inside the available annotation width.
        .background(CheinColor.widget(0x141416, 0.86), in: CheinRadius.continuous(CheinRadius.xs))
        .background(.ultraThinMaterial, in: CheinRadius.continuous(CheinRadius.xs))
        .overlay(CheinRadius.continuous(CheinRadius.xs).strokeBorder(CheinColor.widgetNoteBorder, lineWidth: 1))
        .dynamicTypeSize(...DynamicTypeSize.xLarge)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        .transition(.opacity.combined(with: .scale(scale: 0.96, anchor: .topLeading)))
    }

    private func row(_ label: CheinCopy, _ value: CheinCopy, mono: Bool) -> some View {
        // The label and its value share a line box, so wrapped lines use the whole width.
        let tag = Text(verbatim: label.text(lang) + "\u{2002}")
            .foregroundStyle(CheinColor.widgetNoteInk.opacity(0.62))
        let font = Font.chein(.caption, weight: .medium)
        let data = Text(verbatim: value.text(lang))
            .font(mono ? font.monospaced() : font)
        return Text("\(tag)\(data)")
            .font(font)
            .foregroundStyle(CheinColor.widgetNoteInk)
            .tracking(0.25)
            .lineSpacing(2)
            .fixedSize(horizontal: false, vertical: true)
    }
}

private extension View {
    /// `.wg-root.ann` dashed outline around an annotated surface.
    func l01WidgetOutline(_ on: Bool, radius: CGFloat = CheinRadius.card) -> some View {
        overlay {
            if on {
                CheinRadius.continuous(radius + 3)
                    .strokeBorder(CheinColor.widgetNoteBorder, style: StrokeStyle(lineWidth: 1.5, dash: [5, 4]))
                    .padding(-3)
                    .allowsHitTesting(false)
                    .transition(.opacity)
            }
        }
    }
}

// MARK: - widgets-gallery

private struct L01GalleryTitle: PreferenceKey {
    static var defaultValue: Anchor<CGRect>? { nil }
    static func reduce(value: inout Anchor<CGRect>?, nextValue: () -> Anchor<CGRect>?) {
        value = nextValue() ?? value
    }
}

struct WidgetsGalleryPage: View {
    @Environment(\.cheinLoginHost) private var loginHost
    let state: String
    @EnvironmentObject private var session: L01Session
    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduce
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var compactTitle = false
    @State private var eventAt = Date().addingTimeInterval((9 * 60 + 49) * 60 + 12)
    @State private var roamStart: Date?
    @State private var interestOn = 0
    @State private var interestOff = 0
    @State private var interestPops = 0
    @State private var roamOn = 0
    @State private var roamOff = 0
    @State private var restores = 0
    @State private var goneKey: String?
    @State private var standbyOpen = false
    @State private var standbyLanded = false
    @StateObject private var deck = L01Deck()

    private let skies = ["dawn", "day", "dusk", "night"]
    private let looks = ["default", "dark", "clear", "tinted"]

    private var look: L01WidgetLook { L01WidgetLook(sky: session.widgetSky, look: session.widgetLook) }
    private var notes: Bool { session.widgetNotes }

    var body: some View {
        let title = loginHost.isPreview ? CheinCopy(zh: "小组件", en: "Widgets") : CheinCopy(zh: "小组件预览", en: "Widget preview")
        VStack(spacing: 0) {
            HStack {
                CheinBackButton { session.back() }
                Spacer(minLength: 0)
                if compactTitle {
                    ViewThatFits(in: .horizontal) {
                        L01Text(title).font(.chein(.body, weight: .semibold)).fixedSize()
                        Color.clear.frame(width: 0, height: 0).accessibilityHidden(true)
                    }
                    Spacer(minLength: 0)
                }
                notesButton
            }
            .padding(.horizontal, CheinSpace.side)
            L01Scroll {
                LazyVStack(alignment: .leading, spacing: 0, pinnedViews: [.sectionHeaders]) {
                    L01Text(title)
                        .font(.chein(.largeTitle, weight: .bold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .padding(.horizontal, CheinSpace.side)
                        .padding(.top, CheinRadius.xs / 2)
                        .padding(.bottom, CheinSpace.titleToContent)
                        .anchorPreference(key: L01GalleryTitle.self, value: .bounds) { $0 }
                    Section {
                        home.padding(.top, CheinRadius.xs)
                        lockScreen
                        standby
                        controlCenter
                    } header: {
                        controls
                    }
                }
            }
            .onPreferenceChange(L01OffsetKey.self) { y in compactTitle = y < -CheinHit.minimum }
        }
        .backgroundPreferenceValue(L01GalleryTitle.self) { title in wall(title).ignoresSafeArea() }
        .animation(reduce ? nil : CheinMotion.push, value: session.widgetSky)
        .animation(reduce ? nil : CheinMotion.push, value: session.widgetLook)
        .animation(reduce ? nil : CheinMotion.glass, value: session.widgetNotes)
        .animation(reduce ? nil : CheinMotion.pop, value: session.jiggling)
        .overlay { L01DeckHost(deck: deck) }
        .overlay { standbyFull }
        .cheinHaptic(.success, trigger: interestOn)
        .cheinHaptic(.light, trigger: interestOff)
        .cheinHaptic(.success, trigger: roamOn)
        .cheinHaptic(.light, trigger: roamOff)
        .cheinHaptic(.light, trigger: restores)
        .onAppear {
            switch state {
            case "dawn", "dusk", "night": session.widgetSky = state
            case "clear", "tinted": session.widgetLook = state
            case "annotated": session.widgetNotes = true
            case "normal":
                session.widgetSky = "day"
                session.widgetLook = "default"
            default: break
            }
            if session.widgetRoaming, roamStart == nil { roamStart = Date() }
        }
    }

    // MARK: chrome

    private func wall(_ title: Anchor<CGRect>?) -> some View {
        // .wg-wall starts after the title, sticks at the viewport top, and extends
        // 180pt above its origin. The wash and photo share that same overscan.
        GeometryReader { geo in
            let bleed: CGFloat = 180
            let origin = title.map { geo[$0].maxY } ?? 0
            CheinPicture(L01Pictures.dFogWall)
                .frame(width: geo.size.width, height: geo.size.height + bleed)
                .overlay {
                    LinearGradient(
                        stops: [
                            .init(color: CheinColor.widget(0x080C1C, 0.35), location: 0),
                            .init(color: CheinColor.widget(0x080C1C, 0.15), location: 0.4),
                            .init(color: CheinColor.widget(0x05060A, 0.75), location: 1)
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                }
                .compositingGroup()
                .colorMultiply(Color(white: 0.62))
                .saturation(0.8)
                .offset(y: max(0, origin) - bleed)
                .frame(width: geo.size.width, height: geo.size.height, alignment: .top)
                .clipped()
        }
        .background(CheinColor.ground)
        .accessibilityHidden(true)
    }

    private var notesButton: some View {
        Button { session.widgetNotes.toggle() } label: {
            Text(CheinCopy(zh: "标注", en: "Notes").text(lang))
                .font(.chein(.subhead, weight: .semibold))
                .foregroundStyle(notes ? CheinColor.primaryText : CheinColor.textPrimary)
                .padding(.horizontal, CheinRadius.s - 2)
                .frame(minHeight: CheinHit.minimum)
                .background {
                    if notes {
                        Capsule().fill(CheinColor.primaryFill)
                    } else {
                        Capsule().fill(.ultraThinMaterial)
                    }
                }
        }
        .buttonStyle(L01ImpactSpringPress(scale: 0.92))
        .accessibilityAddTraits(notes ? [.isSelected, .isButton] : .isButton)
    }

    private var skyIndex: Binding<Int> {
        Binding(
            get: { skies.firstIndex(of: session.widgetSky) ?? 1 },
            set: { session.widgetSky = skies[$0] }
        )
    }

    private var lookIndex: Binding<Int> {
        Binding(
            get: { looks.firstIndex(of: session.widgetLook) ?? 0 },
            set: { session.widgetLook = looks[$0] }
        )
    }

    @ViewBuilder private func galleryPicker(titles: [CheinCopy], index: Binding<Int>) -> some View {
        let picker = L01ImpactSegmented(titles: titles, index: index, haptic: .light)
        if typeSize.isAccessibilitySize {
            ScrollView(.horizontal) {
                picker.fixedSize(horizontal: true, vertical: false)
            }
        } else {
            // a1 `.seg`: the track sits 16 pt inside the caption row (reference shot)
            picker.padding(.horizontal, CheinSpace.side)
        }
    }

    /// `.wg-ctl`: sticky glass control strip under the title.
    private var controls: some View {
        VStack(alignment: .leading, spacing: CheinRadius.xs) {
            if !compactTitle || !typeSize.isAccessibilitySize {
                HStack(alignment: .firstTextBaseline, spacing: CheinRadius.xs) {
                    L01Text(CheinCopy(zh: "天色", en: "Sky"))
                    Spacer(minLength: CheinRadius.xs)
                    L01Text(CheinCopy(zh: "自动", en: "Auto"))
                        .multilineTextAlignment(.trailing)
                }
                .font(.chein(.caption, weight: .semibold))
                .foregroundStyle(CheinColor.textPrimary.opacity(0.7))
                .padding(.horizontal, CheinRadius.xs / 2)
            }
            galleryPicker(
                titles: [
                    CheinCopy(zh: "黎明", en: "Dawn"),
                    CheinCopy(zh: "白天", en: "Day"),
                    CheinCopy(zh: "黄昏", en: "Dusk"),
                    CheinCopy(zh: "夜晚", en: "Night")
                ],
                index: skyIndex
            )
            if !compactTitle || !typeSize.isAccessibilitySize {
                L01Text(CheinCopy(zh: "外观 · iOS 26", en: "Appearance · iOS 26"))
                    .font(.chein(.caption, weight: .semibold))
                    .foregroundStyle(CheinColor.textPrimary.opacity(0.7))
                    .padding(.horizontal, CheinRadius.xs / 2)
            }
            galleryPicker(
                titles: [
                    CheinCopy(zh: "默认", en: "Default"),
                    CheinCopy(zh: "深色", en: "Dark"),
                    CheinCopy(zh: "透明", en: "Clear"),
                    CheinCopy(zh: "着色", en: "Tinted")
                ],
                index: lookIndex
            )
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, CheinRadius.xs)
        .padding(.bottom, CheinRadius.xs + 2)
        .background(CheinColor.widget(0x121216, 0.5))
        .background(.ultraThinMaterial)
        .overlay(alignment: .bottom) {
            Rectangle().fill(CheinColor.textPrimary.opacity(0.08)).frame(height: 0.5)
        }
    }

    private func sectionHead(_ title: CheinCopy, _ detail: CheinCopy, done: Bool = false) -> some View {
        HStack(alignment: .bottom, spacing: CheinRadius.s) {
            VStack(alignment: .leading, spacing: CheinRadius.xs / 2 - 1) {
                L01Text(title)
                    .font(.chein(.title3, weight: .bold))
                    .foregroundStyle(CheinColor.textPrimary)
                L01Text(detail)
                    .font(.chein(.caption, weight: .medium))
                    .foregroundStyle(CheinColor.textPrimary.opacity(0.72))
            }
            .shadow(color: CheinColor.ground.opacity(0.5), radius: CheinRadius.xs)
            Spacer(minLength: 0)
            if done, session.jiggling {
                Button {
                    withAnimation(reduce ? nil : CheinMotion.pop) { session.jiggling = false }
                } label: {
                    Text(CheinCopy(zh: "完成", en: "Done").text(lang))
                        .font(.chein(.footnote, weight: .bold))
                        .foregroundStyle(CheinColor.primaryText)
                        .padding(.horizontal, CheinSpace.side)
                        .frame(minHeight: CheinHit.minimum - CheinRadius.xs)
                        .background(CheinColor.primaryFill, in: Capsule())
                        .frame(minHeight: CheinHit.minimum)
                        .contentShape(Rectangle())
                }
                .buttonStyle(L01ImpactSpringPress(scale: 0.94))
                .transition(.scale(scale: 0.6).combined(with: .opacity))
            }
        }
        .padding(.horizontal, CheinSpace.side + 3)
        .padding(.top, CheinSpace.side + 2)
        .padding(.bottom, CheinRadius.s)
    }

    // MARK: home screen

    private var home: some View {
        VStack(alignment: .leading, spacing: 0) {
            sectionHead(
                CheinCopy(zh: "主屏幕", en: "Home Screen"),
                CheinCopy(zh: "小 170×170 · 中 364×170 · 大 364×382 · 圆角 22", en: "Small 170×170 · Medium 364×170 · Large 364×382 · Radius 22"),
                done: true
            )
            HStack(alignment: .top, spacing: CheinSpace.titleToContent) {
                slot("city", .small)
                slot("streak", .small, late: true)
            }
            .padding(.horizontal, CheinSpace.side + 3)
            .padding(.bottom, CheinSpace.side)
            slot("event", .medium)
                .padding(.horizontal, CheinSpace.side + 3)
                .padding(.bottom, CheinSpace.side)
            apps
                .padding(.horizontal, CheinSpace.side + 3)
                .padding(.top, 2)
                .padding(.bottom, CheinSpace.side)
            slot("passport", .large)
                .padding(.horizontal, CheinSpace.side + 3)
                .padding(.bottom, CheinSpace.side)
            HStack(spacing: CheinRadius.xs / 2 + 1) {
                Image(systemName: "magnifyingglass").font(.chein(.caption, weight: .semibold))
                L01Text(CheinCopy(zh: "搜索", en: "Search"))
            }
            .font(.chein(.footnote, weight: .semibold))
            .foregroundStyle(CheinColor.textPrimary)
            .padding(.horizontal, CheinRadius.s + 2)
            .padding(.vertical, CheinRadius.xs - 1)
            .background(.ultraThinMaterial, in: Capsule())
            .frame(maxWidth: .infinity)
            .padding(.top, CheinRadius.xs - 2)
            .padding(.bottom, CheinRadius.s)
            .accessibilityHidden(true)
            dock
        }
    }

    private func slot(_ key: String, _ family: L01WidgetFamily, late: Bool = false) -> some View {
        let removed = session.removedWidgets.contains(key)
        let gone = goneKey == key
        return VStack(spacing: CheinRadius.xs - 2) {
            ZStack(alignment: .topLeading) {
                if removed {
                    ghost(key, family)
                        .transition(.scale(scale: 0.85).combined(with: .opacity))
                } else {
                    L01WidgetHold(
                        enabled: !session.jiggling && goneKey == nil,
                        label: widgetName(key).text(lang),
                        combine: key != "event",
                        tap: { session.open(CheinLink.to(tapPage(key))) },
                        hold: { widgetMenu(key) }
                    ) {
                        L01WidgetCard(look: look, family: family) { widgetBody(key) }
                    }
                    .modifier(L01WidgetJiggle(on: session.jiggling, amplitude: family == .large ? 0.5 : 1.2, late: late))
                    .scaleEffect(gone ? 0.2 : 1)
                    .opacity(gone ? 0 : 1)
                    .overlay(alignment: .topLeading) {
                        if session.jiggling {
                            minusButton(key)
                                .transition(.scale(scale: 0.4).combined(with: .opacity))
                        }
                    }
                    .transition(.scale(scale: 0.85).combined(with: .opacity))
                }
            }
            .l01WidgetOutline(notes)
            .overlay(alignment: .topLeading) {
                if notes {
                    L01WidgetNote(lines: annotation(key))
                        .padding(CheinRadius.xs - 2)
                }
            }
            Text(CheinCopy(zh: "城瘾", en: "Chein").text(lang))
                .font(.chein(.caption, weight: .medium))
                .foregroundStyle(CheinColor.textPrimary.opacity(0.9))
                .shadow(color: CheinColor.ground.opacity(0.6), radius: 2, y: 1)
        }
        .frame(maxWidth: .infinity)
        .animation(reduce ? nil : CheinMotion.pop, value: removed)
    }

    private func minusButton(_ key: String) -> some View {
        Button { confirmRemove(key) } label: {
            Image(systemName: "xmark")
                .font(.chein(.caption, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
                .frame(width: CheinRadius.l, height: CheinRadius.l)
                .background(CheinColor.surface.opacity(0.92), in: CheinRadius.continuous(CheinRadius.s))
                .shadow(color: CheinColor.ground.opacity(0.4), radius: 3, y: 2)
                .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                .contentShape(Rectangle())
        }
        .buttonStyle(L01ImpactSpringPress(scale: 0.9))
        .offset(x: -CheinRadius.xs - CheinRadius.xs, y: -CheinRadius.xs - CheinRadius.xs)
        .accessibilityLabel(Text(CheinCopy(zh: "移除小组件", en: "Remove Widget").text(lang)))
    }

    private func ghost(_ key: String, _ family: L01WidgetFamily) -> some View {
        Button { restore(key) } label: {
            Color.clear
                .aspectRatio(family.ratio, contentMode: .fit)
                .overlay {
                    VStack(spacing: CheinRadius.xs) {
                        Image(systemName: "plus")
                            .font(.chein(.title3, weight: .semibold))
                            .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                            .background(CheinColor.textPrimary.opacity(0.16), in: Circle())
                        L01Text(CheinCopy(zh: "添加「\(widgetTitle(key).zh)」", en: "Add “\(widgetTitle(key).en)”"))
                            .font(.chein(.footnote, weight: .semibold))
                            .multilineTextAlignment(.center)
                    }
                    .foregroundStyle(CheinColor.textPrimary)
                    .padding(CheinRadius.s)
                }
                .background(CheinColor.textPrimary.opacity(0.06), in: CheinRadius.continuous(CheinRadius.card))
                .overlay(
                    CheinRadius.continuous(CheinRadius.card)
                        .strokeBorder(CheinColor.textPrimary.opacity(0.35), style: StrokeStyle(lineWidth: 1.5, dash: [6, 4]))
                )
                .contentShape(CheinRadius.continuous(CheinRadius.card))
        }
        .buttonStyle(L01ImpactSpringPress(scale: 0.96))
    }

    @ViewBuilder
    private func widgetBody(_ key: String) -> some View {
        switch key {
        case "city": cityWidget
        case "streak": streakWidget
        case "event": eventWidget
        default: passportWidget
        }
    }

    private func widgetTitle(_ key: String) -> CheinCopy {
        switch key {
        case "city": CheinCopy(zh: "城市进度", en: "City progress")
        case "streak": CheinCopy(zh: "连续探索", en: "Streak")
        case "event": CheinCopy(zh: "下一场活动", en: "Next event")
        default: CheinCopy(zh: "漫游护照", en: "Roam Passport")
        }
    }

    private func widgetFamily(_ key: String) -> CheinCopy {
        switch key {
        case "city", "streak": CheinCopy(zh: "小", en: "Small")
        case "event": CheinCopy(zh: "中", en: "Medium")
        default: CheinCopy(zh: "大", en: "Large")
        }
    }

    private func widgetName(_ key: String) -> CheinCopy {
        let t = widgetTitle(key)
        let f = widgetFamily(key)
        return CheinCopy(zh: "\(t.zh) · \(f.zh)号小组件", en: "\(t.en) · \(f.en) widget")
    }

    private func tapPage(_ key: String) -> String {
        switch key {
        case "city": "roam-passport"
        case "streak": "growth"
        case "event": "dc-event"
        default: "p3-stamp-album"
        }
    }

    // MARK: widgets

    /// `logo(14)`: the 城瘾 hexagon-with-C mark, not a plain hexagon.
    private var logo: some View {
        L01HomeLogo()
            .fill(style: FillStyle(eoFill: true))
            .frame(width: 14, height: 14)
            .opacity(0.8)
            .accessibilityHidden(true)
    }

    private var cityWidget: some View {
        ZStack(alignment: .topLeading) {
            L01WidgetFog(
                look: look,
                holes: [[26, 140, 22], [58, 150, 18], [142, 44, 18], [150, 78, 14], [120, 30, 14]],
                route: [
                    [CGPoint(x: 10, y: 132), CGPoint(x: 30, y: 142), CGPoint(x: 62, y: 152), CGPoint(x: 92, y: 160)],
                    [CGPoint(x: 106, y: 24), CGPoint(x: 142, y: 44), CGPoint(x: 156, y: 80)]
                ]
            )
            GeometryReader { geo in
                L01WidgetPing(accent: look.accent)
                    .position(x: geo.size.width * 150 / L01WidgetGeometry.fogUnit, y: geo.size.height * 72 / L01WidgetGeometry.fogUnit)
            }
            VStack(spacing: 0) {
                HStack(spacing: CheinRadius.xs / 2) {
                    Image(systemName: "mappin.circle.fill").font(.chein(.caption, weight: .bold))
                    L01Text(CheinCopy(zh: "徐汇", en: "Xuhui"))
                    Spacer(minLength: CheinRadius.xs / 2)
                    logo
                }
                .font(.chein(.footnote, weight: .bold))
                .shadow(color: CheinColor.ground.opacity(0.25), radius: 3)
                Spacer(minLength: CheinRadius.xs / 2)
                ZStack {
                    Circle().fill(CheinColor.ground.opacity(0.16))
                    L01WidgetRing(progress: 0.174, lineWidth: CheinRadius.xs, track: look.track, fill: look.accent)
                    HStack(alignment: .firstTextBaseline, spacing: 1) {
                        Text(verbatim: "17.4").font(.chein(.title2, weight: .heavy)).monospacedDigit()
                        Text(verbatim: "%").font(.chein(.footnote, weight: .bold))
                    }
                    .shadow(color: CheinColor.ground.opacity(0.25), radius: 4)
                }
                .frame(width: CheinSpace.rowHeight + CheinSpace.titleToContent - 2, height: CheinSpace.rowHeight + CheinSpace.titleToContent - 2)
                Spacer(minLength: CheinRadius.xs / 2)
                HStack {
                    L01Text(CheinCopy(zh: "上海", en: "Shanghai"))
                    Spacer(minLength: CheinRadius.xs / 2)
                    L01Text(CheinCopy(zh: "本周 +2.1%", en: "+2.1% wk"))
                        .monospacedDigit()
                }
                .font(.chein(.caption, weight: .semibold))
                .foregroundStyle(look.ink2)
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.top, CheinSpace.side - 1)
            .padding(.bottom, CheinRadius.s + 2)
        }
    }

    private var streakWidget: some View {
        let days = lang == .en ? ["M", "T", "W", "T", "F", "S", "S"] : ["一", "二", "三", "四", "五", "六", "日"]
        return ZStack(alignment: .topLeading) {
            GeometryReader { geo in
                Circle()
                    .fill(RadialGradient(colors: [look.glow, Color.clear], center: .center, startRadius: 0, endRadius: geo.size.width * 0.55))
                    .frame(width: geo.size.width * 1.06, height: geo.size.width * 1.06)
                    .opacity(0.45)
                    .position(x: geo.size.width * 0.82, y: geo.size.height * 0.82)
            }
            .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: CheinRadius.xs / 2) {
                    Image(systemName: "flame.fill").font(.chein(.caption, weight: .bold))
                    L01Text(CheinCopy(zh: "连续探索", en: "Streak"))
                    Spacer(minLength: CheinRadius.xs / 2)
                    logo
                }
                .font(.chein(.footnote, weight: .bold))
                HStack(alignment: .firstTextBaseline, spacing: CheinRadius.xs / 2) {
                    Text(verbatim: "5")
                        .font(.chein(.largeTitle, weight: .heavy))
                        .dynamicTypeSize(.accessibility1)
                        .monospacedDigit()
                    L01Text(CheinCopy(zh: "天", en: "days")).font(.chein(.body, weight: .bold))
                }
                .padding(.top, CheinRadius.xs - 2)
                L01Text(CheinCopy(zh: "最长 12 天", en: "Best: 12 days"))
                    .font(.chein(.caption, weight: .semibold))
                    .foregroundStyle(look.ink2)
                Spacer(minLength: CheinRadius.xs / 2)
                HStack(spacing: 0) {
                    ForEach(0..<7, id: \.self) { i in
                        VStack(spacing: 3) {
                            Circle()
                                .fill(i < 5 ? look.accent : look.track)
                                .frame(width: CheinRadius.s + 1, height: CheinRadius.s + 1)
                                .overlay {
                                    if i == 4 {
                                        Circle().strokeBorder(look.accent, lineWidth: 1.5).padding(-3.5)
                                    }
                                }
                            Text(verbatim: days[i])
                                .font(.chein(.caption, weight: .semibold))
                                .foregroundStyle(look.ink2)
                        }
                        .frame(maxWidth: .infinity)
                    }
                }
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.top, CheinSpace.side - 1)
            .padding(.bottom, CheinRadius.s + 2)
        }
    }

    private var eventWidget: some View {
        ZStack(alignment: .topLeading) {
            GeometryReader { geo in
                // `.wg-photo`: the club's cover (club_apply_hero.jpg, center 40 % / cover) with its bottom scrim
                ZStack {
                    CheinPicture(L01Pictures.dClubHero)
                    LinearGradient(colors: [Color.clear, CheinColor.ground.opacity(0.45)], startPoint: UnitPoint(x: 0.5, y: 0.4), endPoint: .bottom)
                }
                .saturation(look.glassy ? 0 : 1)
                .opacity(look.glassy ? 0.45 : 1)
                .frame(width: geo.size.width * 0.58, height: geo.size.height)
                .mask(LinearGradient(colors: [Color.clear, CheinColor.ground], startPoint: .leading, endPoint: UnitPoint(x: 0.46, y: 0.5)))
                .frame(maxWidth: .infinity, alignment: .trailing)
            }
            .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: CheinRadius.xs - 2) {
                    // `.wg-event .wg-lbl img`: the club cover as an 18 pt round badge
                    CheinPicture(L01Pictures.dClubHero)
                        .frame(width: CheinSpace.side + 2, height: CheinSpace.side + 2)
                        .clipShape(Circle())
                        .saturation(look.glassy ? 0 : 1)
                    L01Text(CheinCopy(zh: "外滩夜行俱乐部", en: "Bund Night Walk Club"))
                }
                .font(.chein(.caption, weight: .bold))
                .foregroundStyle(look.ink2)
                L01Text(CheinCopy(zh: "周五夜行", en: "Friday Night Walk"))
                    .font(.chein(.title3, weight: .heavy))
                    .padding(.top, CheinRadius.xs - 2)
                L01Text(CheinCopy(zh: "今晚 19:30 · 老码头集合", en: "Tonight 19:30 · Meet at Old Dock"))
                    .font(.chein(.caption, weight: .semibold))
                    .foregroundStyle(look.ink2)
                    .padding(.top, 3)
                Spacer(minLength: CheinRadius.xs / 2)
                L01Text(CheinCopy(zh: "距开始", en: "Starts in"))
                    .font(.chein(.caption, weight: .semibold))
                    .foregroundStyle(look.ink2)
                TimelineView(.periodic(from: .now, by: 1)) { context in
                    Text(verbatim: countdown(context.date))
                        .font(.chein(.title2, weight: .heavy))
                        .monospacedDigit()
                        .contentTransition(.numericText(countsDown: true))
                }
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.top, CheinSpace.side - 1)
            .padding(.bottom, CheinRadius.s + 2)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            whoChip
                .padding(.top, CheinSpace.side - 1)
                .padding(.trailing, CheinSpace.side)
                .frame(maxWidth: .infinity, alignment: .topTrailing)
            interestButton
                .padding(CheinRadius.s + 2)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing)
        }
    }

    private var whoChip: some View {
        HStack(spacing: 0) {
            HStack(spacing: -CheinRadius.xs + 2) {
                // `.wg-who i`: roam-journey memoji faces, 20 pt, 1.5 pt dark ring
                ForEach(Array(L01Pictures.dWho.enumerated()), id: \.offset) { _, path in
                    CheinPicture(path)
                        .frame(width: CheinSpace.side + 4, height: CheinSpace.side + 4)
                        .background(CheinColor.surface)
                        .clipShape(Circle())
                        .overlay(Circle().strokeBorder(CheinColor.ground.opacity(0.4), lineWidth: 1.5))
                }
            }
            Text(verbatim: "\(23 + (session.interested ? 1 : 0))")
                .font(.chein(.caption, weight: .bold))
                .monospacedDigit()
                .contentTransition(.numericText(value: Double(23 + (session.interested ? 1 : 0))))
                .foregroundStyle(CheinColor.textPrimary)
                .padding(.leading, CheinRadius.xs / 2)
        }
        .padding(.leading, 3)
        .padding(.trailing, CheinRadius.xs)
        .padding(.vertical, 3)
        .background(CheinColor.ground.opacity(0.35), in: Capsule())
        .background(.ultraThinMaterial, in: Capsule())
        .accessibilityHidden(true)
    }

    private var interestButton: some View {
        let on = session.interested
        return Button { toggleInterest() } label: {
            HStack(spacing: CheinRadius.xs - 2) {
                Image(systemName: on ? "checkmark" : "star")
                    .font(.chein(.footnote, weight: .bold))
                    .contentTransition(.symbolEffect(.replace))
                Text((on ? CheinCopy(zh: "已感兴趣", en: "Interested ✓") : CheinCopy(zh: "感兴趣", en: "Interested")).text(lang))
                    .font(.chein(.footnote, weight: .bold))
                    .contentTransition(.opacity)
            }
            .foregroundStyle(on ? CheinColor.primaryText : look.ink)
            .padding(.horizontal, CheinSpace.side)
            .frame(minWidth: CheinSpace.cta * 2 + CheinRadius.xs, minHeight: CheinHit.minimum)
            .background {
                if on {
                    Capsule().fill(look.tinted ? CheinColor.widgetTint : CheinColor.primaryFill)
                } else {
                    Capsule().fill(.ultraThinMaterial)
                    Capsule().fill(CheinColor.textPrimary.opacity(0.2))
                }
            }
            .overlay(Capsule().strokeBorder(CheinColor.textPrimary.opacity(on ? 0 : 0.4), lineWidth: 0.6))
            .contentShape(Capsule())
        }
        .buttonStyle(L01ImpactSpringPress(scale: 0.94))
        .keyframeAnimator(initialValue: CGFloat(1), trigger: interestPops) { view, scale in
            view.scaleEffect(scale)
        } keyframes: { _ in
            SpringKeyframe(CGFloat(1.08), duration: L01WidgetTime.popUp)
            SpringKeyframe(CGFloat(1), duration: L01WidgetTime.popDown)
        }
        .animation(reduce ? nil : CheinMotion.pop, value: on)
        .accessibilityAddTraits(on ? [.isSelected, .isButton] : .isButton)
    }

    private func toggleInterest() {
        session.interested.toggle()
        if session.interested { interestOn += 1 } else { interestOff += 1 }
        if !reduce { interestPops += 1 }
    }

    private var passportWidget: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 3) {
                    L01Text(CheinCopy(zh: "漫游护照", en: "Roam Passport"))
                        .font(.chein(.title3, weight: .heavy))
                    L01Text(CheinCopy(zh: "上海 · 已集 18 枚", en: "Shanghai · 18 stamps"))
                        .font(.chein(.caption, weight: .semibold))
                        .foregroundStyle(look.ink2)
                }
                Spacer(minLength: CheinRadius.xs)
                HStack(spacing: CheinRadius.xs / 2 + 1) {
                    L01HomeLogo()
                        .fill(style: FillStyle(eoFill: true))
                        .frame(width: 15, height: 15)
                    Text(verbatim: "PASSPORT")
                }
                .font(.chein(.caption, weight: .bold))
                .tracking(2)
                .foregroundStyle(look.ink2)
                .padding(.top, 3)
            }
            VStack(spacing: 0) {
                HStack {
                    Text(verbatim: "SHANGHAI").tracking(2.4)
                    Spacer()
                    L01Text(CheinCopy(zh: "最新 6 枚", en: "Latest 6"))
                }
                .font(.chein(.caption, weight: .bold))
                .foregroundStyle(look.paperInk.opacity(0.75))
                .padding(.horizontal, CheinRadius.xs / 2)
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: CheinRadius.xs - 2), count: 3), spacing: CheinRadius.xs / 2) {
                    ForEach(Array(L01Fixtures.stamps.enumerated()), id: \.offset) { index, stamp in
                        VStack(spacing: 1) {
                            L01WidgetSeal(
                                glyph: stamp.glyph,
                                shape: L01WidgetStamps.shape[index % 6],
                                white: L01WidgetStamps.white[index % 6],
                                tilt: L01WidgetStamps.tilt[index % 6],
                                size: CheinSpace.fieldHeight - 2,
                                seal: look.seal,
                                glyphInk: look.sealGlyph
                            )
                            .overlay(alignment: .topTrailing) {
                                if index == 0 {
                                    Text(verbatim: "NEW")
                                        .font(.chein(.caption, weight: .heavy))
                                        .tracking(1)
                                        .foregroundStyle(look.sealGlyph)
                                        .padding(.horizontal, CheinRadius.xs / 2 + 1)
                                        .padding(.vertical, 2)
                                        .background(look.seal, in: CheinRadius.continuous(CheinRadius.xs))
                                        .offset(x: CheinRadius.xs / 2, y: -2)
                                }
                            }
                            L01Text(stamp.name)
                                .font(.chein(.caption, weight: .bold))
                                .foregroundStyle(look.paperInk)
                                .lineLimit(1)
                                .minimumScaleFactor(0.7)
                            Text(verbatim: stamp.date)
                                .font(.chein(.caption, weight: .semibold))
                                .monospacedDigit()
                                .foregroundStyle(look.paperInk.opacity(0.7))
                        }
                    }
                }
                .padding(.top, CheinRadius.xs - 2)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, CheinRadius.xs + 2)
            .padding(.top, CheinRadius.xs + 2)
            .padding(.bottom, CheinRadius.xs)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(look.paper, in: CheinRadius.continuous(CheinRadius.s))
            .overlay(CheinRadius.continuous(CheinRadius.s).strokeBorder(look.glassy ? CheinColor.textPrimary.opacity(0.25) : CheinColor.primaryText.opacity(0.08), lineWidth: 0.5))
            .shadow(color: CheinColor.ground.opacity(look.glassy ? 0 : 0.18), radius: CheinRadius.xs, y: 4)
            .padding(.top, CheinRadius.s)
            HStack(spacing: CheinRadius.xs + 2) {
                L01Text(CheinCopy(zh: "城市点亮", en: "City lit"))
                    .font(.chein(.caption, weight: .semibold))
                    .foregroundStyle(look.ink2)
                GeometryReader { geo in
                    ZStack(alignment: .leading) {
                        Capsule().fill(look.track)
                        Capsule().fill(look.accent).frame(width: geo.size.width * 0.174)
                    }
                }
                .frame(height: CheinRadius.xs - 2)
                Text(verbatim: "17.4%")
                    .font(.chein(.footnote, weight: .heavy))
                    .monospacedDigit()
            }
            .padding(.top, CheinRadius.s - 1)
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, CheinSpace.side - 1)
        .padding(.bottom, CheinRadius.s + 2)
    }

    // MARK: apps + dock

    private struct L01WidgetApp {
        let title: CheinCopy
        let symbol: String
        let tint: Color
    }

    private var appList: [L01WidgetApp] {
        [
            L01WidgetApp(title: CheinCopy(zh: "城瘾", en: "Chein"), symbol: "hexagon.fill", tint: CheinColor.accent),
            L01WidgetApp(title: CheinCopy(zh: "地图", en: "Maps"), symbol: "map.fill", tint: CheinColor.success),
            L01WidgetApp(title: CheinCopy(zh: "相机", en: "Camera"), symbol: "camera.fill", tint: CheinColor.textSecondary),
            L01WidgetApp(title: CheinCopy(zh: "天气", en: "Weather"), symbol: "cloud.sun.fill", tint: CheinColor.accent)
        ]
    }

    private var apps: some View {
        HStack(alignment: .top, spacing: 0) {
            ForEach(Array(appList.enumerated()), id: \.offset) { index, app in
                Button {
                    guard !session.jiggling else { return }
                    session.toast(CheinCopy(zh: "打开\(app.title.zh)", en: "Opening \(app.title.en)"))
                } label: {
                    VStack(spacing: CheinRadius.xs - 2) {
                        appIcon(app.symbol, tint: app.tint, weather: index == 3)
                            .modifier(L01WidgetJiggle(on: session.jiggling, late: index % 2 == 1))
                        L01Text(app.title)
                            .font(.chein(.caption, weight: .medium))
                            .foregroundStyle(CheinColor.textPrimary)
                            .shadow(color: CheinColor.ground.opacity(0.6), radius: 2, y: 1)
                    }
                    .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                    .contentShape(Rectangle())
                }
                .buttonStyle(L01ImpactSpringPress(scale: 0.92))
                .accessibilityLabel(Text(app.title.text(lang)))
            }
        }
    }

    private func appIcon(_ symbol: String, tint: Color, weather: Bool = false) -> some View {
        let size = CheinSpace.rowHeight + 2
        return ZStack {
            if look.glassy {
                Rectangle().fill(.ultraThinMaterial)
                (look.tinted ? CheinColor.widgetTint.opacity(0.12) : CheinColor.textPrimary.opacity(0.08))
            } else if let art = homeArt(symbol) {
                art
            } else {
                LinearGradient(colors: [tint.opacity(0.45), CheinColor.ground], startPoint: .topTrailing, endPoint: .bottomLeading)
            }
            if weather && !look.glassy {
                Image(systemName: symbol)
                    .symbolRenderingMode(.monochrome)
                    .font(.chein(.title1))
            } else if symbol == "hexagon.fill" {
                // `logo(34)`: the 城瘾 app icon carries the real mark
                L01HomeLogo()
                    .fill(appInk(tint, symbol: symbol), style: FillStyle(eoFill: true))
                    .frame(width: 34, height: 34)
            } else {
                Image(systemName: symbol)
                    .font(.chein(.title1))
                    .foregroundStyle(appInk(tint, symbol: symbol))
            }
        }
        .frame(width: size, height: size)
        .clipShape(CheinRadius.continuous(CheinRadius.m))
        .overlay(CheinRadius.continuous(CheinRadius.m).strokeBorder(CheinColor.textPrimary.opacity(look.glassy ? 0.42 : 0.18), lineWidth: 0.6))
        .shadow(color: CheinColor.ground.opacity(0.3), radius: CheinRadius.xs, y: 6)
        .accessibilityHidden(true)
    }

    /// widgets-gallery.js `.wg-ico.*`: the four home-screen icons keep their own art in the default / dark looks.
    private func homeArt(_ symbol: String) -> AnyView? {
        switch symbol {
        case "hexagon.fill":
            AnyView(RadialGradient(colors: [CheinColor.wgCheinTop, CheinColor.wgCheinBase], center: UnitPoint(x: 0.7, y: 0.2), startRadius: 0, endRadius: 52))
        case "map.fill":
            AnyView(LinearGradient(colors: [CheinColor.wgMapsTop, CheinColor.wgMapsBase], startPoint: .top, endPoint: .bottom))
        case "camera.fill":
            AnyView(LinearGradient(colors: [CheinColor.wgCamTop, CheinColor.wgCamBase], startPoint: .top, endPoint: .bottom))
        case "cloud.sun.fill":
            AnyView(LinearGradient(colors: [CheinColor.wgWxTop, CheinColor.wgWxBase], startPoint: .top, endPoint: .bottom))
        default:
            nil
        }
    }

    /// Decided by the app's symbol, not by comparing tints: since U10 `success`, `accent` and `textPrimary` are the same
    /// white, so a tint comparison sent every white app (Safari too) to the Maps green.
    private func appInk(_ tint: Color, symbol: String) -> Color {
        if look.glassy { return look.ink }
        switch symbol {
        case "map.fill", "phone.fill", "message.fill": return CheinColor.wgMapsInk
        case "camera.fill": return CheinColor.wgCamInk
        case "hexagon.fill", "cloud.sun.fill", "safari.fill": return CheinColor.textPrimary
        default: return tint
        }
    }

    private var dock: some View {
        HStack(spacing: 0) {
            ForEach(Array([("phone.fill", CheinColor.success), ("safari.fill", CheinColor.accent), ("message.fill", CheinColor.success), ("music.note", CheinColor.textPrimary)].enumerated()), id: \.offset) { index, item in
                appIcon(item.0, tint: item.1)
                    .modifier(L01WidgetJiggle(on: session.jiggling, late: index % 2 == 0))
                    .frame(maxWidth: .infinity)
            }
        }
        .padding(.horizontal, CheinRadius.s)
        .frame(minHeight: CheinSpace.cta * 2 - CheinRadius.xs)
        .background(.ultraThinMaterial, in: CheinRadius.continuous(CheinRadius.sheet - 2))
        .overlay(CheinRadius.continuous(CheinRadius.sheet - 2).strokeBorder(CheinColor.textPrimary.opacity(0.2), lineWidth: 0.6))
        .padding(.horizontal, CheinRadius.xs + 2)
        .accessibilityHidden(true)
    }

    // MARK: lock screen

    private var lockScreen: some View {
        VStack(alignment: .leading, spacing: 0) {
            sectionHead(
                CheinCopy(zh: "锁定屏幕", en: "Lock Screen"),
                CheinCopy(zh: "圆形 72 · 矩形 160×72 · 内联 · 系统单色渲染，不随天色", en: "Circular 72 · Rectangular 160×72 · Inline · system monochrome, not sky-tinted")
            )
            .padding(.top, CheinRadius.xs)
            lockDevice
                .padding(.horizontal, CheinSpace.side + 3)
            if notes {
                VStack(alignment: .leading, spacing: CheinRadius.xs) {
                    L01WidgetNote(lines: inlineAnn)
                    L01WidgetNote(lines: circAnn)
                    L01WidgetNote(lines: circStreakAnn)
                    L01WidgetNote(lines: rectAnn)
                }
                .padding(.horizontal, CheinSpace.side + 3)
                .padding(.top, CheinRadius.s)
            }
            L01ImpactSegmented(
                titles: [
                    CheinCopy(zh: "下一站", en: "Next stop"),
                    CheinCopy(zh: "下一场活动", en: "Next event")
                ],
                index: $session.lockRect
            )
            .padding(.horizontal, CheinSpace.side + 3)
            .padding(.top, CheinSpace.side)
        }
    }

    private var lockDevice: some View {
        let radius = CheinRadius.sheet + CheinRadius.xs - 2
        return Color.clear
            .aspectRatio(L01WidgetGeometry.lockScreen, contentMode: .fit)
            .overlay {
                ZStack {
                    lockWall
                    VStack(spacing: 0) {
                        ZStack {
                            HStack(spacing: CheinRadius.xs - 2) {
                                L01Text(CheinCopy(zh: "中国移动", en: "China Mobile"))
                                Spacer(minLength: CheinRadius.xs)
                                Image(systemName: "cellularbars")
                                Image(systemName: "wifi")
                                Image(systemName: "battery.75percent")
                            }
                            .font(.chein(.footnote, weight: .semibold))
                            .padding(.horizontal, CheinRadius.l + 2)
                            Capsule()
                                .fill(CheinColor.primaryText)
                                .frame(width: CheinSpace.cta * 2 + CheinSpace.side + 4, height: CheinSpace.sectionTop + 4)
                        }
                        .padding(.top, CheinRadius.xs + 2)
                        .accessibilityHidden(true)
                        Image(systemName: "lock.fill")
                            .font(.chein(.subhead))
                            .opacity(0.9)
                            .padding(.top, CheinRadius.xs)
                            .accessibilityHidden(true)
                        HStack(spacing: CheinRadius.xs) {
                            L01Text(CheinCopy(zh: "12月11日 星期五", en: "Friday, December 11"))
                            HStack(spacing: 3) {
                                Image(systemName: "flame.fill")
                                L01Text(CheinCopy(zh: "连续探索 5 天", en: "5-day streak"))
                            }
                            .foregroundStyle(CheinColor.textPrimary.opacity(0.88))
                            .l01WidgetOutline(notes, radius: CheinRadius.xs)
                        }
                        .font(.chein(.subhead, weight: .semibold))
                        .padding(.horizontal, CheinRadius.xs)
                        .padding(.top, CheinRadius.xs + 2)
                        Text(verbatim: "9:41")
                            .font(.chein(.largeTitle, weight: .bold))
                            .dynamicTypeSize(.accessibility5)
                            .monospacedDigit()
                            .tracking(-2)
                            .foregroundStyle(CheinColor.textPrimary.opacity(0.93))
                            .shadow(color: CheinColor.ground.opacity(0.25), radius: CheinRadius.s, y: 2)
                            .accessibilityLabel(Text(verbatim: "9:41"))
                        HStack(spacing: CheinRadius.s) {
                            lockCircle(progress: 0.174) {
                                Text(verbatim: "17.4").font(.chein(.body, weight: .bold)).monospacedDigit()
                                L01Text(CheinCopy(zh: "徐汇", en: "Xuhui")).font(.chein(.caption, weight: .semibold)).opacity(0.75)
                            }
                            .accessibilityLabel(Text(CheinCopy(zh: "城市进度 17.4%", en: "City progress 17.4%").text(lang)))
                            lockCircle(progress: 5.0 / 7.0) {
                                Image(systemName: "flame.fill").font(.chein(.subhead))
                                Text(verbatim: "5").font(.chein(.body, weight: .bold)).monospacedDigit()
                            }
                            .accessibilityLabel(Text(CheinCopy(zh: "连续探索 5 天", en: "5-day streak").text(lang)))
                            lockRect
                                .l01WidgetOutline(notes, radius: CheinRadius.xs)
                        }
                        .padding(.top, CheinRadius.xs / 2)
                        Spacer(minLength: CheinSpace.side)
                        HStack(spacing: CheinRadius.xs + 2) {
                            L01HomeLogo()
                                .fill(style: FillStyle(eoFill: true))
                                .frame(width: 16, height: 16)
                                .frame(width: CheinSpace.sectionTop + CheinRadius.xs, height: CheinSpace.sectionTop + CheinRadius.xs)
                                .background(
                                    RadialGradient(colors: [CheinColor.accent.opacity(0.5), CheinColor.ground], center: UnitPoint(x: 0.7, y: 0.2), startRadius: 0, endRadius: CheinSpace.sectionTop),
                                    in: CheinRadius.continuous(CheinRadius.xs)
                                )
                            VStack(alignment: .leading, spacing: 0) {
                                Text(verbatim: lang == .en ? "Chein" : "城瘾").font(.chein(.subhead, weight: .bold))
                                L01Text(CheinCopy(zh: "外白渡桥附近有 2 个未点亮街区", en: "2 unlit blocks near Waibaidu Bridge"))
                                    .font(.chein(.subhead))
                                    .foregroundStyle(CheinColor.textPrimary.opacity(0.88))
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            L01Text(CheinCopy(zh: "现在", en: "now"))
                                .font(.chein(.footnote))
                                .foregroundStyle(CheinColor.textPrimary.opacity(0.6))
                                .frame(maxHeight: .infinity, alignment: .top)
                        }
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.horizontal, CheinRadius.s + 2)
                        .padding(.vertical, CheinRadius.s)
                        .background(.ultraThinMaterial, in: CheinRadius.continuous(CheinRadius.card))
                        .padding(.horizontal, CheinRadius.s)
                        .accessibilityHidden(true)
                        HStack {
                            lockButton("flashlight.off.fill")
                            Spacer()
                            lockButton("camera.fill")
                        }
                        .padding(.horizontal, CheinSpace.sectionTop + CheinSpace.side)
                        .padding(.top, CheinSpace.side + 4)
                        .accessibilityHidden(true)
                        Capsule()
                            .fill(CheinColor.textPrimary)
                            .frame(width: CheinSpace.cta * 2 + CheinSpace.sectionTop + 6, height: 5)
                            .padding(.top, CheinRadius.s)
                            .padding(.bottom, CheinRadius.xs + 1)
                            .accessibilityHidden(true)
                    }
                    .foregroundStyle(CheinColor.textPrimary)
                }
            }
            .clipShape(CheinRadius.continuous(radius))
            .overlay(CheinRadius.continuous(radius).strokeBorder(CheinColor.surface, lineWidth: 5))
            .overlay(CheinRadius.continuous(radius + 1).strokeBorder(CheinColor.secondaryFill, lineWidth: 1).padding(-1))
            .shadow(color: CheinColor.ground.opacity(0.55), radius: CheinSpace.sectionTop, y: CheinSpace.titleToContent)
            .dynamicTypeSize(...DynamicTypeSize.large)
            .accessibilityElement(children: .contain)
            .accessibilityLabel(Text(CheinCopy(zh: "锁定屏幕", en: "Lock Screen").text(lang)))
    }

    private var lockWall: some View {
        // `.ls-wall`: fe-night.jpg (62 % center / cover, brightness .72, saturate 1.1) under a 35 % → 0 → 50 % black wash
        ZStack {
            CheinColor.ground
            L01DFocusPicture(path: L01Pictures.dLockWall, focus: UnitPoint(x: 0.62, y: 0.5))
                .brightness(-0.14)
                .saturation(1.1)
            LinearGradient(
                stops: [
                    .init(color: CheinColor.ground.opacity(0.35), location: 0),
                    .init(color: Color.clear, location: 0.4),
                    .init(color: CheinColor.ground.opacity(0.5), location: 1)
                ],
                startPoint: .top,
                endPoint: .bottom
            )
        }
        .accessibilityHidden(true)
    }

    private func lockButton(_ symbol: String) -> some View {
        Image(systemName: symbol)
            .font(.chein(.title3))
            .frame(width: CheinSpace.cta - 2, height: CheinSpace.cta - 2)
            .background(.ultraThinMaterial, in: Circle())
    }

    private func lockCircle<Inner: View>(progress: CGFloat, @ViewBuilder inner: () -> Inner) -> some View {
        ZStack {
            Circle().fill(.ultraThinMaterial)
            L01WidgetRing(progress: progress, lineWidth: CheinRadius.xs - 2, track: CheinColor.textPrimary.opacity(0.28), fill: CheinColor.textPrimary)
            VStack(spacing: 1) { inner() }
        }
        .frame(width: CheinSpace.cta + CheinSpace.side + 4, height: CheinSpace.cta + CheinSpace.side + 4)
        .l01WidgetOutline(notes, radius: CheinSpace.titleToContent + CheinRadius.s)
        .accessibilityElement(children: .ignore)
    }

    private var lockRect: some View {
        ZStack(alignment: .leading) {
            if session.lockRect == 0 {
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: CheinRadius.xs / 2) {
                        Image(systemName: "mappin")
                        L01Text(CheinCopy(zh: "下一站", en: "Next stop"))
                    }
                    .font(.chein(.footnote, weight: .bold))
                    .foregroundStyle(CheinColor.textPrimary.opacity(0.8))
                    L01Text(CheinCopy(zh: "老码头 · 420 m", en: "Old Dock · 420 m"))
                        .font(.chein(.body, weight: .bold))
                        .monospacedDigit()
                    HStack(spacing: CheinRadius.xs - 2) {
                        GeometryReader { geo in
                            ZStack(alignment: .leading) {
                                Capsule().fill(CheinColor.textPrimary.opacity(0.3))
                                Capsule().fill(CheinColor.textPrimary).frame(width: geo.size.width * 0.5)
                            }
                        }
                        .frame(height: 5)
                        Text(verbatim: "3/6").font(.chein(.footnote, weight: .semibold)).monospacedDigit()
                    }
                    .foregroundStyle(CheinColor.textPrimary.opacity(0.8))
                }
                .transition(.opacity.combined(with: .offset(y: CheinRadius.xs)))
            } else {
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: CheinRadius.xs / 2) {
                        Image(systemName: "star")
                        L01Text(CheinCopy(zh: "周五夜行 · 19:30", en: "Friday Night Walk · 19:30"))
                    }
                    .font(.chein(.footnote, weight: .bold))
                    .foregroundStyle(CheinColor.textPrimary.opacity(0.8))
                    L01Text(CheinCopy(zh: "外滩夜行俱乐部", en: "Bund Night Walk Club"))
                        .font(.chein(.body, weight: .bold))
                    TimelineView(.periodic(from: .now, by: 1)) { context in
                        L01Text(CheinCopy(zh: "还有 \(countdown(context.date))", en: "Starts in \(countdown(context.date))"))
                            .font(.chein(.footnote, weight: .semibold))
                            .monospacedDigit()
                            .foregroundStyle(CheinColor.textPrimary.opacity(0.8))
                    }
                }
                .transition(.opacity.combined(with: .offset(y: CheinRadius.xs)))
            }
        }
        .lineLimit(2)
        .minimumScaleFactor(0.8)
        .frame(width: CheinSpace.cta * 3 + 4, height: CheinSpace.cta + CheinSpace.side + 4, alignment: .leading)
        .animation(reduce ? nil : CheinMotion.push, value: session.lockRect)
        .accessibilityElement(children: .combine)
    }

    // MARK: StandBy

    private var standby: some View {
        VStack(alignment: .leading, spacing: 0) {
            sectionHead(
                CheinCopy(zh: "待机 StandBy", en: "StandBy"),
                CheinCopy(zh: "横屏充电时显示 · 夜间整屏变红 · 轻点横过来看", en: "Shows while charging in landscape · turns red at night · tap to rotate")
            )
            .padding(.top, CheinRadius.xs)
            Button { openStandby() } label: {
                GeometryReader { geo in
                    L01StandbyPair(night: session.standbyNight, look: look)
                        .frame(width: L01WidgetGeometry.standbyWidth, height: L01WidgetGeometry.standbyHeight)
                        .scaleEffect(geo.size.width / L01WidgetGeometry.standbyWidth, anchor: .topLeading)
                }
                .aspectRatio(L01WidgetGeometry.standbyWidth / L01WidgetGeometry.standbyHeight, contentMode: .fit)
                .clipShape(CheinRadius.continuous(CheinRadius.l))
                .overlay(CheinRadius.continuous(CheinRadius.l).strokeBorder(CheinColor.surface, lineWidth: 5))
                .shadow(color: CheinColor.ground.opacity(0.55), radius: CheinSpace.sectionTop, y: CheinSpace.titleToContent)
                .contentShape(CheinRadius.continuous(CheinRadius.l))
            }
            .buttonStyle(L01ImpactSpringPress(scale: 0.98))
            .l01WidgetOutline(notes, radius: CheinRadius.l)
            .padding(.horizontal, CheinSpace.side + 3)
            .accessibilityLabel(Text(CheinCopy(zh: "横屏查看待机", en: "View StandBy in landscape").text(lang)))
            if notes {
                L01WidgetNote(lines: standbyAnn)
                    .padding(.horizontal, CheinSpace.side + 3)
                    .padding(.top, CheinRadius.s)
            }
            HStack(spacing: CheinRadius.s) {
                L01Text(CheinCopy(zh: "夜间模式", en: "Night Mode"))
                    .font(.chein(.subhead, weight: .semibold))
                    .foregroundStyle(CheinColor.textPrimary)
                Spacer(minLength: CheinRadius.xs)
                Toggle(CheinCopy(zh: "夜间模式", en: "Night Mode").text(lang), isOn: Binding(
                    get: { session.standbyNight },
                    set: { next in withAnimation(reduce ? nil : CheinMotion.push) { session.standbyNight = next } }
                ))
                .labelsHidden()
                .toggleStyle(CheinToggleStyle())
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.vertical, CheinRadius.xs + 2)
            .background(.ultraThinMaterial, in: CheinRadius.continuous(CheinRadius.m))
            .padding(.horizontal, CheinSpace.side + 3)
            .padding(.top, CheinSpace.side)
        }
    }

    private func openStandby() {
        standbyLanded = false
        standbyOpen = true
        Task { @MainActor in
            withAnimation(reduce ? nil : CheinMotion.pop) { standbyLanded = true }
        }
    }

    private func closeStandby() {
        withAnimation(reduce ? nil : CheinMotion.sheet) { standbyLanded = false }
        Task { @MainActor in
            if !reduce { try? await Task.sleep(nanoseconds: UInt64(L01Time.sheetTravel * 1_000_000_000)) }
            standbyOpen = false
        }
    }

    @ViewBuilder
    private var standbyFull: some View {
        if standbyOpen {
            GeometryReader { geo in
                let small = max(0.1, (geo.size.width - (CheinSpace.side + 3) * 2) / L01WidgetGeometry.standbyWidth)
                let big = geo.size.height / L01WidgetGeometry.standbyWidth
                ZStack {
                    CheinColor.primaryText
                        .opacity(standbyLanded ? 1 : 0)
                    L01StandbyPair(night: session.standbyNight, look: look)
                        .frame(width: L01WidgetGeometry.standbyWidth, height: L01WidgetGeometry.standbyHeight)
                        .scaleEffect(standbyLanded ? big : small)
                        .rotationEffect(.degrees(standbyLanded ? 90 : 0))
                        .position(x: geo.size.width / 2, y: geo.size.height / 2)
                    L01Text(CheinCopy(zh: "轻点任意处返回", en: "Tap anywhere to go back"))
                        .font(.chein(.caption, weight: .semibold))
                        .foregroundStyle(CheinColor.textPrimary.opacity(0.55))
                        .opacity(standbyLanded ? 1 : 0)
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
                        .padding(.bottom, CheinSpace.titleToContent - 2)
                }
                .contentShape(Rectangle())
                .onTapGesture { closeStandby() }
            }
            .ignoresSafeArea()
            .accessibilityElement(children: .contain)
            .accessibilityLabel(Text(CheinCopy(zh: "待机 · 横屏", en: "StandBy · landscape").text(lang)))
            .accessibilityAddTraits(.isModal)
            .accessibilityAction(.escape) { closeStandby() }
            .accessibilityAction { closeStandby() }
        }
    }

    // MARK: Control Center

    private var controlCenter: some View {
        VStack(alignment: .leading, spacing: 0) {
            sectionHead(
                CheinCopy(zh: "控制中心", en: "Control Center"),
                CheinCopy(zh: "ControlWidget 开关 · 2×1 与 1×1 · 不打开 App", en: "ControlWidget toggle · 2×1 and 1×1 · doesn't open the app")
            )
            .padding(.top, CheinRadius.xs)
            ccDevice
                .padding(.horizontal, CheinSpace.side + 3)
            if notes {
                L01WidgetNote(lines: controlAnn)
                    .padding(.horizontal, CheinSpace.side + 3)
                    .padding(.top, CheinRadius.s)
            }
        }
        .padding(.bottom, CheinSpace.sectionTop)
    }

    private var ccDevice: some View {
        let radius = CheinRadius.sheet + CheinRadius.xs - 2
        return GeometryReader { geo in
            let pad = CheinSpace.titleToContent + 1
            let gap = CheinRadius.s + 2
            let cell = max(1, (geo.size.width - pad * 2 - gap * 3) / 4)
            let wide = cell * 2 + gap
            ZStack(alignment: .topLeading) {
                // `.cc-wall`: home-hero-fog.jpg, blur 30, brightness .45, saturate 1.3, scale 1.2
                ZStack {
                    CheinColor.ground
                    CheinPicture(L01Pictures.dFogWall)
                        .scaleEffect(1.2)
                        .blur(radius: 30)
                        .brightness(-0.3)
                        .saturation(1.3)
                }
                .clipped()
                .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: gap) {
                    HStack(spacing: gap) {
                        ccConnectivity(cell: cell, wide: wide)
                        ccNowPlaying(wide: wide)
                    }
                    HStack(alignment: .top, spacing: gap) {
                        VStack(spacing: gap) {
                            HStack(spacing: CheinRadius.xs + 2) {
                                Image(systemName: "moon.fill").font(.chein(.body))
                                L01Text(CheinCopy(zh: "专注模式", en: "Focus")).font(.chein(.subhead, weight: .semibold))
                                Spacer(minLength: 0)
                            }
                            .padding(.horizontal, CheinSpace.side + 4)
                            .frame(width: wide, height: cell)
                            .background(ccGlass(radius: cell / 2))
                            HStack(spacing: gap) {
                                ccSymbol("lock.rotation", cell: cell)
                                ccSymbol("rectangle.on.rectangle", cell: cell)
                            }
                        }
                        ccSlider("sun.max.fill", fill: 0.62, cell: cell, tall: wide)
                        ccSlider("speaker.wave.2.fill", fill: 0.44, cell: cell, tall: wide)
                    }
                    .accessibilityHidden(true)
                    HStack(spacing: gap) {
                        roamWide(width: wide, height: cell)
                            .l01WidgetOutline(notes, radius: cell / 2)
                        roamSmall(cell: cell)
                        ccSymbol("flashlight.off.fill", cell: cell)
                            .accessibilityHidden(true)
                    }
                }
                .padding(.horizontal, pad)
                .padding(.top, CheinSpace.sectionTop + CheinRadius.xs + 2)
                .foregroundStyle(CheinColor.textPrimary)
            }
        }
        .aspectRatio(L01WidgetGeometry.controlCenter, contentMode: .fit)
        .clipShape(CheinRadius.continuous(radius))
        .overlay(CheinRadius.continuous(radius).strokeBorder(CheinColor.surface, lineWidth: 5))
        .overlay(CheinRadius.continuous(radius + 1).strokeBorder(CheinColor.secondaryFill, lineWidth: 1).padding(-1))
        .shadow(color: CheinColor.ground.opacity(0.55), radius: CheinSpace.sectionTop, y: CheinSpace.titleToContent)
        .dynamicTypeSize(...DynamicTypeSize.large)
    }

    private func ccGlass(radius: CGFloat) -> some View {
        ZStack {
            CheinRadius.continuous(radius).fill(.ultraThinMaterial)
            CheinRadius.continuous(radius).fill(CheinColor.textPrimary.opacity(0.12))
            CheinRadius.continuous(radius).strokeBorder(CheinColor.textPrimary.opacity(0.18), lineWidth: 0.6)
        }
    }

    private func ccConnectivity(cell: CGFloat, wide: CGFloat) -> some View {
        let items: [(String, Bool, Color)] = [
            ("airplane", false, CheinColor.warning),
            ("antenna.radiowaves.left.and.right", true, CheinColor.success),
            ("wifi", true, CheinColor.accent),
            ("wave.3.right", true, CheinColor.accent)
        ]
        let well = (wide - CheinSpace.side * 2 - CheinRadius.xs) / 2
        return LazyVGrid(columns: [GridItem(.fixed(well), spacing: CheinRadius.xs), GridItem(.fixed(well))], spacing: CheinRadius.xs) {
            ForEach(items.indices, id: \.self) { i in
                Image(systemName: items[i].0)
                    .font(.chein(.title3, weight: .semibold))
                    .foregroundStyle(items[i].1 ? CheinColor.primaryText : CheinColor.textPrimary)
                    .frame(width: well, height: well)
                    .background(items[i].1 ? items[i].2 : CheinColor.textPrimary.opacity(0.16), in: Circle())
            }
        }
        .frame(width: wide, height: wide)
        .background(ccGlass(radius: CheinSpace.sectionTop + 2))
        .accessibilityHidden(true)
    }

    private func ccNowPlaying(wide: CGFloat) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            CheinRadius.continuous(CheinRadius.xs)
                .fill(CheinColor.textPrimary.opacity(0.14))
                .frame(width: CheinHit.minimum, height: CheinHit.minimum)
            Spacer(minLength: CheinRadius.xs)
            L01Text(CheinCopy(zh: "未在播放", en: "Not Playing"))
                .font(.chein(.subhead, weight: .semibold))
                .foregroundStyle(CheinColor.textPrimary.opacity(0.75))
            Spacer(minLength: CheinRadius.xs)
            HStack(spacing: CheinSpace.side + 6) {
                Image(systemName: "backward.fill")
                Image(systemName: "play.fill").font(.chein(.title3))
                Image(systemName: "forward.fill")
            }
            .font(.chein(.body))
            .opacity(0.6)
            .frame(maxWidth: .infinity)
        }
        .padding(CheinSpace.side + 2)
        .frame(width: wide, height: wide)
        .background(ccGlass(radius: CheinSpace.sectionTop + 2))
        .accessibilityHidden(true)
    }

    private func ccSymbol(_ symbol: String, cell: CGFloat) -> some View {
        Image(systemName: symbol)
            .font(.chein(.title3, weight: .semibold))
            .frame(width: cell, height: cell)
            .background(ccGlass(radius: cell / 2))
    }

    private func ccSlider(_ symbol: String, fill: CGFloat, cell: CGFloat, tall: CGFloat) -> some View {
        ZStack(alignment: .bottom) {
            ccGlass(radius: CheinRadius.l)
            Rectangle()
                .fill(CheinColor.textPrimary)
                .frame(height: tall * fill)
            Image(systemName: symbol)
                .font(.chein(.title3, weight: .semibold))
                .foregroundStyle(CheinColor.textTertiary)
                .padding(.bottom, CheinSpace.side)
        }
        .frame(width: cell, height: tall)
        .clipShape(CheinRadius.continuous(CheinRadius.l))
    }

    private func roamWide(width: CGFloat, height: CGFloat) -> some View {
        let on = session.widgetRoaming
        return Button { toggleRoam() } label: {
            HStack(spacing: CheinRadius.xs + 2) {
                Image(systemName: "location.north.circle.fill")
                    .font(.chein(.title2))
                    .foregroundStyle(on ? CheinColor.primaryText : CheinColor.textPrimary)
                    .frame(width: height * 0.68, height: height * 0.68)
                    .background(on ? CheinColor.success : CheinColor.textPrimary.opacity(0.18), in: CheinRadius.continuous(CheinRadius.card))
                    .animation(reduce ? nil : CheinMotion.pop, value: on)
                VStack(alignment: .leading, spacing: 0) {
                    L01Text(on ? CheinCopy(zh: "正在漫游", en: "Roaming") : CheinCopy(zh: "开始漫游", en: "Start roaming"))
                        .font(.chein(.subhead, weight: .bold))
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                    TimelineView(.periodic(from: .now, by: 1)) { context in
                        Text(verbatim: roamSubtitle(context.date))
                            .font(.chein(.caption, weight: .semibold))
                            .monospacedDigit()
                            .foregroundStyle(CheinColor.textPrimary.opacity(0.7))
                            .lineLimit(1)
                            .minimumScaleFactor(0.7)
                    }
                }
                Spacer(minLength: 0)
            }
            .padding(.horizontal, CheinRadius.xs + 2)
            .frame(width: width, height: height)
            .background(ccGlass(radius: height / 2))
            .contentShape(Capsule())
        }
        .buttonStyle(L01ImpactSpringPress(scale: 0.96))
        .accessibilityLabel(Text(CheinCopy(zh: "开始漫游", en: "Start roaming").text(lang)))
        .accessibilityValue(Text(roamSubtitle(Date())))
        .accessibilityAddTraits(on ? [.isSelected, .isButton] : .isButton)
    }

    private func roamSmall(cell: CGFloat) -> some View {
        let on = session.widgetRoaming
        return Button { toggleRoam() } label: {
            Image(systemName: "location.north.circle.fill")
                .font(.chein(.title2))
                .foregroundStyle(on ? CheinColor.primaryText : CheinColor.textPrimary)
                .frame(width: cell, height: cell)
                .background {
                    if on {
                        Circle().fill(CheinColor.success)
                    } else {
                        ccGlass(radius: cell / 2)
                    }
                }
                .contentShape(Circle())
        }
        .buttonStyle(L01ImpactSpringPress(scale: 0.9))
        .animation(reduce ? nil : CheinMotion.pop, value: on)
        .accessibilityLabel(Text(CheinCopy(zh: "开始漫游 · 小", en: "Start Roaming · small").text(lang)))
        .accessibilityAddTraits(on ? [.isSelected, .isButton] : .isButton)
    }

    private func toggleRoam() {
        session.widgetRoaming.toggle()
        roamStart = session.widgetRoaming ? Date() : nil
        if session.widgetRoaming { roamOn += 1 } else { roamOff += 1 }
    }

    private func roamSubtitle(_ now: Date) -> String {
        guard session.widgetRoaming, let roamStart else {
            return CheinCopy(zh: "迷雾 · 徐汇", en: "Mist · Xuhui").text(lang)
        }
        let seconds = max(0, Int(now.timeIntervalSince(roamStart)))
        let clock = String(format: "%02d:%02d", seconds / 60, seconds % 60)
        return CheinCopy(zh: "漫游中 \(clock)", en: "Roaming \(clock)").text(lang)
    }

    private func countdown(_ now: Date) -> String {
        let seconds = max(0, Int(eventAt.timeIntervalSince(now)))
        return String(format: "%02d:%02d:%02d", seconds / 3600, (seconds / 60) % 60, seconds % 60)
    }

    // MARK: menu, remove, restore

    private func widgetMenu(_ key: String) {
        session.widgetEditKey = key
        deck.menu = L01Menu(
            title: widgetName(key),
            items: [
                L01MenuItem(title: CheinCopy(zh: "编辑小组件", en: "Edit Widget")) { deck.present(WidgetEditSheet(), pop: true) },
                L01MenuItem(title: CheinCopy(zh: "编辑主屏幕", en: "Edit Home Screen")) {
                    withAnimation(reduce ? nil : CheinMotion.pop) { session.jiggling = true }
                },
                L01MenuItem(title: CheinCopy(zh: "移除小组件", en: "Remove Widget"), destructive: true) { confirmRemove(key) }
            ]
        )
    }

    private func confirmRemove(_ key: String) {
        let title = widgetTitle(key)
        deck.ask = L01Ask(
            title: CheinCopy(zh: "移除「\(title.zh)」小组件？", en: "Remove “\(title.en)”?"),
            message: CheinCopy(zh: "移除后主屏幕不再显示，你的印章和进度不受影响。", en: "It will disappear from your Home Screen. Your stamps and progress stay safe."),
            confirm: CheinCopy(zh: "移除", en: "Remove"),
            destructive: true
        ) { remove(key) }
    }

    private func remove(_ key: String) {
        withAnimation(reduce ? nil : CheinMotion.sheet) { goneKey = key }
        Task { @MainActor in
            if !reduce { try? await Task.sleep(nanoseconds: UInt64(L01WidgetTime.gone * 1_000_000_000)) }
            var next = session.removedWidgets
            next.insert(key)
            withAnimation(reduce ? nil : CheinMotion.pop) {
                session.removedWidgets = next
                goneKey = nil
            }
            session.toast(CheinCopy(zh: "已移除 · 轻点空位可重新添加", en: "Removed · tap the empty slot to add it back"))
        }
    }

    private func restore(_ key: String) {
        var next = session.removedWidgets
        next.remove(key)
        withAnimation(reduce ? nil : CheinMotion.pop) { session.removedWidgets = next }
        restores += 1
    }

    // MARK: annotations

    private func annotation(_ key: String) -> [CheinCopy] {
        switch key {
        case "city": cityAnn
        case "streak": streakAnn
        case "event": eventAnn
        default: passportAnn
        }
    }

    private var cityAnn: [CheinCopy] {
        [
            CheinCopy(zh: "systemSmall", en: "systemSmall"),
            CheinCopy(zh: "roam-passport", en: "roam-passport"),
            CheinCopy(zh: "30 分钟 · 点亮街区后即时", en: "30 min · instantly after a block lights"),
            CheinCopy(zh: "AppIntentConfiguration · 区域", en: "AppIntentConfiguration · area")
        ]
    }
    private var streakAnn: [CheinCopy] {
        [
            CheinCopy(zh: "systemSmall", en: "systemSmall"),
            CheinCopy(zh: "growth", en: "growth"),
            CheinCopy(zh: "每天 0:00 · 打卡后即时", en: "Daily 0:00 · instantly after check-in"),
            CheinCopy(zh: "StaticConfiguration", en: "StaticConfiguration")
        ]
    }
    private var eventAnn: [CheinCopy] {
        [
            CheinCopy(zh: "systemMedium", en: "systemMedium"),
            CheinCopy(zh: "activity-list", en: "activity-list"),
            CheinCopy(zh: "开始前每 15 分钟 · 倒计时自走", en: "Every 15 min before start · countdown runs itself"),
            CheinCopy(zh: "Button(intent:) 感兴趣 · 触感", en: "Button(intent:) Interested · haptic")
        ]
    }
    private var passportAnn: [CheinCopy] {
        [
            CheinCopy(zh: "systemLarge", en: "systemLarge"),
            CheinCopy(zh: "p3-stamp-album", en: "p3-stamp-album"),
            CheinCopy(zh: "盖印后即时 (reloadTimelines)", en: "Instantly after a stamp (reloadTimelines)"),
            CheinCopy(zh: "AppIntentConfiguration · 城市", en: "AppIntentConfiguration · city")
        ]
    }
    private var circAnn: [CheinCopy] {
        [
            CheinCopy(zh: "accessoryCircular", en: "accessoryCircular"),
            CheinCopy(zh: "roam-passport", en: "roam-passport"),
            CheinCopy(zh: "30 分钟", en: "30 min"),
            CheinCopy(zh: "系统单色渲染", en: "System monochrome")
        ]
    }
    private var circStreakAnn: [CheinCopy] {
        [
            CheinCopy(zh: "accessoryCircular", en: "accessoryCircular"),
            CheinCopy(zh: "growth", en: "growth"),
            CheinCopy(zh: "每天 0:00", en: "Daily 0:00"),
            CheinCopy(zh: "系统单色渲染", en: "System monochrome")
        ]
    }
    private var rectAnn: [CheinCopy] {
        [
            CheinCopy(zh: "accessoryRectangular", en: "accessoryRectangular"),
            CheinCopy(zh: "roam-session · activity-list", en: "roam-session · activity-list"),
            CheinCopy(zh: "漫游中实时 · 否则 15 分钟", en: "Live while roaming · otherwise 15 min"),
            CheinCopy(zh: "AppIntentConfiguration · 内容", en: "AppIntentConfiguration · content")
        ]
    }
    private var inlineAnn: [CheinCopy] {
        [
            CheinCopy(zh: "accessoryInline", en: "accessoryInline"),
            CheinCopy(zh: "growth", en: "growth"),
            CheinCopy(zh: "每天 0:00", en: "Daily 0:00"),
            CheinCopy(zh: "系统单色渲染", en: "System monochrome")
        ]
    }
    private var standbyAnn: [CheinCopy] {
        [
            CheinCopy(zh: "StandBy · systemSmall ×2", en: "StandBy · systemSmall ×2"),
            CheinCopy(zh: "p3-stamp-album · roam-passport", en: "p3-stamp-album · roam-passport"),
            CheinCopy(zh: "同主屏幕时间线", en: "Same timeline as Home Screen"),
            CheinCopy(zh: "夜间模式由系统着红色", en: "System tints red in Night Mode")
        ]
    }
    private var controlAnn: [CheinCopy] {
        [
            CheinCopy(zh: "ControlWidgetToggle", en: "ControlWidgetToggle"),
            CheinCopy(zh: "roam-session", en: "roam-session"),
            CheinCopy(zh: "随漫游会话状态", en: "Follows the roam session"),
            CheinCopy(zh: "StartRoamIntent → 实时活动", en: "StartRoamIntent → Live Activity")
        ]
    }
}

/// Progress ring (`.wg-ring`): track + rounded progress starting at 12 o'clock.
private struct L01WidgetRing: View {
    let progress: CGFloat
    let lineWidth: CGFloat
    let track: Color
    let fill: Color

    var body: some View {
        ZStack {
            Circle().stroke(track, lineWidth: lineWidth)
            Circle()
                .trim(from: 0, to: progress)
                .stroke(fill, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                .rotationEffect(.degrees(-90))
        }
        .padding(lineWidth / 2)
        .accessibilityHidden(true)
    }
}

/// "You are here" dot with the 2.2 s ping (`.wg-here`).
private struct L01WidgetPing: View {
    let accent: Color
    @Environment(\.accessibilityReduceMotion) private var reduce

    var body: some View {
        ZStack {
            if !reduce {
                Circle()
                    .strokeBorder(accent, lineWidth: 2)
                    .frame(width: CheinRadius.s + 4, height: CheinRadius.s + 4)
                    .keyframeAnimator(initialValue: CGFloat(0), repeating: true) { view, p in
                        view.scaleEffect(1 + 2.2 * p).opacity(Double(1 - p))
                    } keyframes: { _ in
                        CubicKeyframe(CGFloat(1), duration: L01WidgetTime.ping)
                    }
            }
            Circle()
                .fill(CheinColor.primaryFill)
                .frame(width: CheinRadius.xs + 2, height: CheinRadius.xs + 2)
                .overlay(Circle().strokeBorder(accent, lineWidth: 3).padding(-3))
                .shadow(color: CheinColor.ground.opacity(0.4), radius: 3, y: 2)
        }
        .accessibilityHidden(true)
    }
}

// MARK: - wg-edit (AppIntentConfiguration parameters)

struct WidgetEditSheet: View {
    @EnvironmentObject private var session: L01Session
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.l01Dismiss) private var l01Dismiss
    @Environment(\.cheinLang) private var lang
    @State private var picks: [Int] = [0, 0]
    @State private var optionTaps = 0

    private var spec: (title: CheinCopy, family: CheinCopy, rows: [(CheinCopy, [CheinCopy])]) {
        switch session.widgetEditKey {
        case "streak":
            return (
                CheinCopy(zh: "连续探索", en: "Streak"),
                CheinCopy(zh: "城瘾 · 小", en: "Chein · Small"),
                [(CheinCopy(zh: "一周开始于", en: "Week starts on"), [CheinCopy(zh: "周一", en: "Monday"), CheinCopy(zh: "周日", en: "Sunday")])]
            )
        case "event":
            return (
                CheinCopy(zh: "下一场活动", en: "Next event"),
                CheinCopy(zh: "城瘾 · 中", en: "Chein · Medium"),
                [
                    (CheinCopy(zh: "俱乐部", en: "Club"), [CheinCopy(zh: "外滩夜行俱乐部", en: "Bund Night Walk Club"), CheinCopy(zh: "全部俱乐部", en: "All clubs")]),
                    (CheinCopy(zh: "倒计时", en: "Countdown"), [CheinCopy(zh: "显示", en: "Show"), CheinCopy(zh: "隐藏", en: "Hide")])
                ]
            )
        case "passport":
            return (
                CheinCopy(zh: "漫游护照", en: "Roam Passport"),
                CheinCopy(zh: "城瘾 · 大", en: "Chein · Large"),
                [
                    (CheinCopy(zh: "城市", en: "City"), [CheinCopy(zh: "上海", en: "Shanghai"), CheinCopy(zh: "全部城市", en: "All cities")]),
                    (CheinCopy(zh: "印章", en: "Stamps"), [CheinCopy(zh: "最新 6 枚", en: "Latest 6"), CheinCopy(zh: "稀有优先", en: "Rarest first")])
                ]
            )
        default:
            return (
                CheinCopy(zh: "城市进度", en: "City progress"),
                CheinCopy(zh: "城瘾 · 小", en: "Chein · Small"),
                [
                    (CheinCopy(zh: "区域", en: "Area"), [CheinCopy(zh: "跟随定位", en: "Current location"), CheinCopy(zh: "徐汇", en: "Xuhui"), CheinCopy(zh: "黄浦", en: "Huangpu"), CheinCopy(zh: "静安", en: "Jing'an")]),
                    (CheinCopy(zh: "显示", en: "Show"), [CheinCopy(zh: "百分比", en: "Percentage"), CheinCopy(zh: "已点亮街区", en: "Blocks lit")])
                ]
            )
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: CheinRadius.s) {
                // `logo(24)`: the 城瘾 hexagon mark, white on the navy radial tile
                L01HomeLogo()
                    .fill(CheinColor.textPrimary, style: FillStyle(eoFill: true))
                    .frame(width: 24, height: 24)
                    .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                    .accessibilityHidden(true)
                    .background(
                        RadialGradient(colors: [CheinColor.accent.opacity(0.5), CheinColor.ground], center: UnitPoint(x: 0.7, y: 0.2), startRadius: 0, endRadius: CheinHit.minimum),
                        in: CheinRadius.continuous(CheinRadius.s)
                    )
                VStack(alignment: .leading, spacing: 0) {
                    L01Text(spec.title).font(.chein(.title3, weight: .bold)).foregroundStyle(CheinColor.textPrimary)
                    L01Text(spec.family).font(.chein(.footnote)).foregroundStyle(CheinColor.textSecondary)
                }
            }
            .padding(.trailing, CheinHit.minimum)
            .padding(.bottom, CheinSpace.side)
            ForEach(spec.rows.indices, id: \.self) { row in
                VStack(alignment: .leading, spacing: CheinRadius.xs) {
                    L01Text(spec.rows[row].0)
                        .font(.chein(.footnote, weight: .semibold))
                        .foregroundStyle(CheinColor.textSecondary)
                        .padding(.horizontal, CheinRadius.xs / 2)
                    if dynamicTypeSize.isAccessibilitySize {
                        accessibleOptions(spec.rows[row].1, selection: pickBinding(row))
                    } else {
                        L01ImpactSegmented(titles: spec.rows[row].1, index: pickBinding(row))
                    }
                }
                .padding(.bottom, CheinRadius.s + 2)
            }
            L01Button(title: CheinCopy(zh: "完成", en: "Done"), haptic: .light) {
                l01Dismiss()
                session.sheet = nil
            }
        }
        .padding(.top, CheinRadius.xs)
        .cheinHaptic(.selection, trigger: optionTaps)
        .onAppear {
            picks = (session.widgetEditKey == "city" || session.widgetEditKey.isEmpty) ? [1, 0] : [0, 0]
        }
    }

    private func accessibleOptions(_ titles: [CheinCopy], selection: Binding<Int>) -> some View {
        VStack(spacing: CheinRadius.xs) {
            ForEach(titles.indices, id: \.self) { i in
                let selected = selection.wrappedValue == i
                Button {
                    guard !selected else { return }
                    optionTaps += 1
                    selection.wrappedValue = i
                } label: {
                    L01Text(titles[i])
                        .font(.chein(.footnote, weight: .semibold))
                        .multilineTextAlignment(.center)
                        .foregroundStyle(selected ? CheinColor.primaryText : CheinColor.textSecondary)
                        .padding(.horizontal, CheinSpace.side)
                        .padding(.vertical, CheinRadius.xs)
                        .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                        .background(selected ? CheinColor.primaryFill : CheinColor.surface, in: CheinRadius.continuous(CheinRadius.l))
                        .contentShape(Rectangle())
                }
                .buttonStyle(L01ImpactFadePress())
                .accessibilityAddTraits(selected ? .isSelected : [])
            }
        }
    }

    private func pickBinding(_ row: Int) -> Binding<Int> {
        Binding(
            get: { row < picks.count ? picks[row] : 0 },
            set: { value in
                if picks.count <= row { picks.append(contentsOf: Array(repeating: 0, count: row - picks.count + 1)) }
                picks[row] = value
            }
        )
    }
}

struct StandbySheet: View {
    @EnvironmentObject private var session: L01Session
    @Environment(\.l01Dismiss) private var l01Dismiss

    var body: some View {
        VStack(spacing: CheinSpace.side) {
            L01Text(CheinCopy(zh: "待机 · 横屏", en: "StandBy · landscape"))
                .font(.chein(.title3, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
            GeometryReader { geo in
                L01StandbyPair(night: session.standbyNight, look: L01WidgetLook(sky: session.widgetSky, look: session.widgetLook))
                    .frame(width: L01WidgetGeometry.standbyWidth, height: L01WidgetGeometry.standbyHeight)
                    .scaleEffect(geo.size.width / L01WidgetGeometry.standbyWidth, anchor: .topLeading)
            }
            .aspectRatio(L01WidgetGeometry.standbyWidth / L01WidgetGeometry.standbyHeight, contentMode: .fit)
            .clipShape(CheinRadius.continuous(CheinRadius.l))
            L01Text(CheinCopy(zh: "轻点任意处返回", en: "Tap anywhere to go back"))
                .font(.chein(.footnote))
                .foregroundStyle(CheinColor.textSecondary)
        }
        .padding(CheinSpace.side)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .contentShape(Rectangle())
        .onTapGesture {
            l01Dismiss()
            session.sheet = nil
        }
    }
}

/// StandBy two-widget landscape view (passport stamps + city ring), drawn at 364 × 167 and scaled by callers.
/// Night mode: the whole screen goes red (`.sb-in.night + .sb-red`).
struct L01StandbyPair: View {
    var night: Bool
    var look: L01WidgetLook = L01WidgetLook(sky: "day", look: "default")
    @Environment(\.cheinLang) private var lang

    private var mono: Bool { night || look.dark }

    var body: some View {
        HStack(spacing: CheinRadius.s - 1) {
            passport
            city
        }
        .padding(.horizontal, CheinSpace.side - 1)
        .padding(.vertical, CheinRadius.s + 1)
        .frame(width: L01WidgetGeometry.standbyWidth, height: L01WidgetGeometry.standbyHeight)
        .background(CheinColor.primaryText)
        .modifier(L01WidgetNightRed(on: night))
        .foregroundStyle(look.tinted && !night ? CheinColor.widgetTint : CheinColor.textPrimary)
        .dynamicTypeSize(.small)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(CheinCopy(zh: "待机 · 护照", en: "StandBy · Passport").text(lang)))
    }

    @ViewBuilder
    private var fill: some View {
        if mono {
            CheinColor.surface
        } else if look.tinted {
            CheinColor.widgetTint.opacity(0.12)
        } else if look.look == "clear" {
            CheinColor.textPrimary.opacity(0.08)
        } else {
            look.skyGradient
        }
    }

    private var sealInk: Color { mono ? CheinColor.textPrimary.opacity(0.9) : (look.tinted ? CheinColor.widgetTint : CheinColor.primaryFill) }
    private var sealGlyph: Color { mono ? CheinColor.surface : (look.tinted ? CheinColor.ground : CheinColor.primaryText) }

    private var passport: some View {
        VStack(alignment: .leading, spacing: CheinRadius.xs / 2) {
            HStack(alignment: .firstTextBaseline) {
                L01Text(CheinCopy(zh: "漫游护照", en: "Roam Passport"))
                    .font(.chein(.subhead, weight: .heavy))
                Spacer(minLength: CheinRadius.xs / 2)
                L01Text(CheinCopy(zh: "上海 · 18 枚", en: "Shanghai · 18"))
                    .font(.chein(.caption, weight: .semibold))
                    .opacity(0.75)
            }
            .lineLimit(1)
            .minimumScaleFactor(0.7)
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: CheinRadius.xs / 2), count: 3), spacing: 2) {
                ForEach(Array(L01Fixtures.stamps.enumerated()), id: \.offset) { index, stamp in
                    VStack(spacing: 0) {
                        L01WidgetSeal(
                            glyph: stamp.glyph,
                            shape: L01WidgetStamps.shape[index % 6],
                            white: L01WidgetStamps.white[index % 6],
                            tilt: L01WidgetStamps.tilt[index % 6],
                            size: CheinSpace.sectionTop + CheinRadius.xs,
                            seal: sealInk,
                            glyphInk: sealGlyph
                        )
                        L01Text(stamp.name)
                            .font(.chein(.caption, weight: .bold))
                            .lineLimit(1)
                            .minimumScaleFactor(0.6)
                            .opacity(0.85)
                    }
                }
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, CheinRadius.s)
        .padding(.vertical, CheinRadius.s - 1)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background { fill }
        .clipShape(CheinRadius.continuous(CheinRadius.m))
    }

    private var city: some View {
        ZStack {
            L01WidgetRing(
                progress: 0.174,
                lineWidth: CheinRadius.xs,
                track: CheinColor.textPrimary.opacity(0.2),
                fill: night ? CheinColor.textPrimary : (look.tinted ? CheinColor.widgetTint : look.accent)
            )
            .padding(CheinRadius.xs)
            VStack(spacing: 2) {
                HStack(alignment: .firstTextBaseline, spacing: 1) {
                    Text(verbatim: "17.4").font(.chein(.title2, weight: .heavy)).monospacedDigit()
                    Text(verbatim: "%").font(.chein(.footnote, weight: .bold))
                }
                L01Text(CheinCopy(zh: "上海 · 徐汇", en: "Shanghai · Xuhui"))
                    .font(.chein(.caption, weight: .semibold))
                    .opacity(0.85)
                L01Text(CheinCopy(zh: "本周 +2.1%", en: "+2.1% this week"))
                    .font(.chein(.caption, weight: .semibold))
                    .opacity(0.6)
            }
            .lineLimit(1)
            .minimumScaleFactor(0.6)
            .padding(.horizontal, CheinSpace.side + CheinRadius.xs)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background { fill }
        .clipShape(CheinRadius.continuous(CheinRadius.m))
    }
}

/// iOS's own StandBy night red (system rendering being imitated, not an app colour).
private let l01StandbyNightRed = Color(red: 255 / 255, green: 69 / 255, blue: 58 / 255)

/// StandBy night mode: monochrome, then multiplied red (`.sb-in.night` + `.sb-red`).
private struct L01WidgetNightRed: ViewModifier {
    let on: Bool

    func body(content: Content) -> some View {
        if on {
            content
                .grayscale(1)
                .contrast(1.2)
                .colorMultiply(l01StandbyNightRed)
        } else {
            content
        }
    }
}
