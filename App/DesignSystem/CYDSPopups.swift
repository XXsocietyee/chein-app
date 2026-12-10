import SwiftUI
import UIKit

// G11 design system v2, NATIVE FIRST (owner, DESIGN-SYSTEM.md §7 and docs/design-ref/DESIGN-LANGUAGE.md).
//
// The seven pop-ups:
//   1 half-height sheet   `CYSheet`: the NATIVE `.sheet` with `.presentationDetents`. On iOS 26 the system sheet
//                         is already floating, inset Liquid Glass (opaque at full height); nothing is drawn by
//                         hand. Before iOS 26 it is the system sheet on a material. Buttons pinned at the
//                         bottom, no ✕.
//   2 full screen         `.cyFullScreen(isPresented:)`: `fullScreenCover` with a glass ✕ at top left
//   3 layered             a `.cySheet` presented from inside a sheet (the system recedes the parent), or
//                         `CYSheetStack` (a `NavigationStack` inside the sheet) to drill down
//   4 action list         `.cyOptionDialog(...)` (`confirmationDialog`) or `CYOptionMenu` (`Menu`)
//   5 centred decision    `.alert`; `CYModalPanel` / `CYModal` for the richer centred panel
//   6 toast               `CYToast` via `.cyToast(...)`
//   7 theme play pop-up   the same `CYSheet` inside `cyThemePlay(_:)`: STARDUST native glass, PAPER the palette's
//                         real paper with a deckled edge, SURVIVAL frosted weather glass, CYBER (城市) a transit card
//                         with a line-colour stripe (`CYPopSurface`, prototype popskin). No strokes, no outlines.

// MARK: - Pop-up surface

/// Which pop-up a surface is drawn for; it decides the corner radius.
enum CYPopForm {
    /// Floating bottom sheet: radius 32.
    case sheet
    /// Centred modal and in-play card: radius 24.
    case modal
}

/// Background of a sheet or modal: the scheme card colour, or the look's own surface inside theme play.
/// Theme surfaces carry NO outline or stroke (§6.7).
struct CYPopSurface: View {
    var form: CYPopForm = .modal

    @Environment(\.cyThemeLook) private var look

    var body: some View {
        let surface = CYDSSurface(look: look)
        let shape = CYPopSurface.shape(form: form, surface: surface)
        return fill(surface: surface, shape: shape)
            .accessibilityHidden(true)
    }

    /// The outline of the pop-up: rounded (or the look's cut); PAPER has uneven deckle edges.
    static func shape(form: CYPopForm, surface: CYDSSurface) -> AnyShape {
        switch surface.popKind {
        case .paper: return AnyShape(CYDeckleShape())
        // popskin: the frosted glass and the transit card are rounded, never cut.
        case .survivalFrost: return AnyShape(RoundedRectangle(cornerRadius: form == .sheet ? 34 : 30, style: .continuous))
        case .transitCard: return AnyShape(RoundedRectangle(cornerRadius: form == .sheet ? 22 : 16, style: .continuous))
        case .plain, .stardustGlass: break
        }
        switch form {
        case .sheet: return AnyShape(surface.sheetShape)
        case .modal: return AnyShape(surface.popShape)
        }
    }

    @ViewBuilder
    private func fill(surface: CYDSSurface, shape: AnyShape) -> some View {
        switch surface.popKind {
        case .plain:
            shape.fill(surface.card)
        case .stardustGlass:
            // STARDUST: Apple's native glass, no rim, no hand-drawn sheen.
            Color.clear.cyGlass(in: shape)
        case .paper:
            CYPaperSurface(shape: shape, paper: look?.paper ?? .xuan)
        case .survivalFrost:
            CYFrostSurface(shape: shape, sky: look?.sky ?? .storm)
        case .transitCard:
            CYTransitCardSurface(shape: shape, stripe: look?.colors.a.swiftUIColor ?? surface.accent, sheet: form == .sheet)
        }
    }
}

/// PAPER: a sheet of the palette's own real paper (`CYPaperTexture`, tile mode) inside the deckled edge, a faint
/// fold across the middle, the folded corner. No outline.
private struct CYPaperSurface: View {
    let shape: AnyShape
    let paper: CYThemeLook.Paper

    var body: some View {
        let dark = paper == .wujin
        return ZStack {
            CYPaperTexture(paper: paper, tile: true).clipShape(shape)
            shape.fill(RadialGradient(colors: [.clear, (dark ? Color.black : CYRGB(hex: 0x6E4614).swiftUIColor).opacity(dark ? 0.22 : 0.06)],
                                      center: UnitPoint(x: 0.5, y: 0.45), startRadius: 80, endRadius: 320))
            shape.fill(LinearGradient(stops: [.init(color: .clear, location: 0.46),
                                              .init(color: (dark ? Color.black : CYRGB(hex: 0x5A3C14).swiftUIColor).opacity(dark ? 0.22 : 0.07), location: 0.495),
                                              .init(color: Color.white.opacity(dark ? 0.05 : 0.2), location: 0.505),
                                              .init(color: .clear, location: 0.54)],
                                      startPoint: .top, endPoint: .bottom))
            CYPaperCurl(paper: CYPaperTexture.spec(paper).base.swiftUIColor)
        }
    }
}

/// The folded corner of a PAPER surface: a small lighter triangle lifting off the sheet, with a soft shadow.
private struct CYPaperCurl: View {
    let paper: Color

    var body: some View {
        GeometryReader { proxy in
            let size = proxy.size
            let curl = CYDeckleShape.curl
            Path { path in
                path.move(to: CGPoint(x: size.width - curl, y: size.height))
                path.addLine(to: CGPoint(x: size.width, y: size.height - curl))
                path.addLine(to: CGPoint(x: size.width - curl * 0.82, y: size.height - curl * 0.82))
                path.closeSubpath()
            }
            .fill(paper)
            .brightness(0.08)
            .shadow(color: Color.black.opacity(0.28), radius: 3, x: -2, y: -2)
        }
        .allowsHitTesting(false)
    }
}

/// Uneven deckle / torn edges, with the bottom-trailing corner cut away for the curl. Deterministic.
struct CYDeckleShape: Shape {
    static let curl: CGFloat = 22

    func path(in rect: CGRect) -> Path {
        guard rect.width > 60, rect.height > 60 else { return Path(rect) }
        var seed: UInt64 = 0x51ED270B
        func jitter() -> CGFloat {
            seed = seed &* 6364136223846793005 &+ 1442695040888963407
            return CGFloat(seed >> 40 & 0xFF) / 255 * 2.6
        }
        let step: CGFloat = 13
        let curl = CYDeckleShape.curl
        var path = Path()
        path.move(to: CGPoint(x: rect.minX + jitter(), y: rect.minY + jitter()))
        var x = rect.minX + step
        while x < rect.maxX {
            path.addLine(to: CGPoint(x: x, y: rect.minY + jitter()))
            x += step
        }
        var y = rect.minY + step
        while y < rect.maxY - curl {
            path.addLine(to: CGPoint(x: rect.maxX - jitter(), y: y))
            y += step
        }
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY - curl))
        path.addLine(to: CGPoint(x: rect.maxX - curl, y: rect.maxY))
        x = rect.maxX - curl - step
        while x > rect.minX {
            path.addLine(to: CGPoint(x: x, y: rect.maxY - jitter()))
            x -= step
        }
        y = rect.maxY - step
        while y > rect.minY {
            path.addLine(to: CGPoint(x: rect.minX + jitter(), y: y))
            y -= step
        }
        path.closeSubpath()
        return path
    }
}

/// SURVIVAL: frosted weather glass, one tint per sky (popskin `--wx`): 雷暴 storm slate, 雪 cold blue frost,
/// 晴 clear-day blue with a sun glare, 沙尘暴 wet blue-grey, 雾 warm haze. Condensation specks on the pane. The tint is
/// dense enough that the look's ink keeps 4.5:1 over any scene; Reduce Transparency draws the tint solid.
private struct CYFrostSurface: View {
    let shape: AnyShape
    let sky: CYThemeLook.Sky
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    static func tint(_ sky: CYThemeLook.Sky) -> CYRGB {
        switch sky {
        case .storm: return CYRGB(hex: 0x1E2630)
        case .sand: return CYRGB(hex: 0x263442)
        case .snow: return CYRGB(hex: 0x344862)
        case .clear: return CYRGB(hex: 0x164C92)
        case .fog: return CYRGB(hex: 0xF8F2E8)
        }
    }

    var body: some View {
        let tint = Self.tint(sky).swiftUIColor
        ZStack {
            if reduceTransparency {
                shape.fill(tint)
            } else {
                shape.fill(.ultraThinMaterial)
                shape.fill(tint.opacity(sky == .fog ? 0.82 : 0.78))
            }
            shape.fill(LinearGradient(colors: [Color.white.opacity(sky == .fog ? 0.2 : 0.05), .clear], startPoint: .top, endPoint: .center))
            if sky == .clear {
                shape.fill(RadialGradient(colors: [CYRGB(hex: 0xFFE2AA).swiftUIColor.opacity(0.3), .clear],
                                          center: UnitPoint(x: 0.88, y: -0.06), startRadius: 0, endRadius: 220))
            }
            if sky != .fog, sky != .clear { condensation.clipShape(shape) }
        }
    }

    private var condensation: some View {
        Canvas { context, size in
            var drops = Path()
            let count = Int(size.width * size.height / 900)
            for n in 0..<count {
                let w = sky == .snow ? 1.0 + CYTextureNoise.unit(n, 61) : 0.9 + CYTextureNoise.unit(n, 61) * 0.9
                let h = sky == .snow ? w : w * 1.45
                drops.addEllipse(in: CGRect(x: CYTextureNoise.unit(n, 62) * size.width, y: CYTextureNoise.unit(n, 63) * size.height, width: w, height: h))
            }
            context.fill(drops, with: .color(Color.white.opacity(0.18)))
        }
        .allowsHitTesting(false)
    }
}

/// CYBER (城市): a transit card — matte dark stock and the line colour (the look accent) as a stripe on the leading
/// edge (a sheet carries it along the top). No outline.
private struct CYTransitCardSurface: View {
    let shape: AnyShape
    let stripe: Color
    let sheet: Bool

    var body: some View {
        ZStack(alignment: sheet ? .top : .leading) {
            shape.fill(LinearGradient(colors: [CYRGB(hex: 0x1C1D22).swiftUIColor, CYRGB(hex: 0x131418).swiftUIColor],
                                      startPoint: .top, endPoint: .bottom))
            Rectangle()
                .fill(stripe)
                .frame(width: sheet ? nil : 7, height: sheet ? 5 : nil)
                .clipShape(shape)
        }
        .clipShape(shape)
    }
}

extension View {
    /// Draws the pop-up surface behind a floating panel (sheet card, modal, in-play card) and clips to its shape.
    func cyPopSurface(_ form: CYPopForm = .modal) -> some View {
        modifier(CYPopSurfaceModifier(form: form))
    }
}

private struct CYPopSurfaceModifier: ViewModifier {
    let form: CYPopForm
    @Environment(\.cyThemeLook) private var look

    func body(content: Content) -> some View {
        let surface = CYDSSurface(look: look)
        let shape = CYPopSurface.shape(form: form, surface: surface)
        return content
            .background { CYPopSurface(form: form) }
            .clipShape(shape)
    }
}

extension View {
    /// The surface of a native sheet. Player / merchant and STARDUST: the system sheet itself (Liquid Glass on
    /// iOS 26, a material before it). PAPER / SURVIVAL / CYBER: the look's surface (paper, frost, transit card).
    /// The grab bar is the system drag indicator.
    func cyNativeSheetSurface() -> some View {
        modifier(CYNativeSheetSurface())
    }
}

private struct CYNativeSheetSurface: ViewModifier {
    @Environment(\.cyThemeLook) private var look

    @ViewBuilder
    func body(content: Content) -> some View {
        let kind = CYDSSurface(look: look).popKind
        if kind == .paper || kind == .survivalFrost || kind == .transitCard {
            content
                .presentationDragIndicator(.visible)
                .presentationBackground { CYPopSurface(form: .sheet).ignoresSafeArea() }
        } else if #available(iOS 26.0, *) {
            // The system sheet is already floating, inset Liquid Glass. Do not draw over it.
            content.presentationDragIndicator(.visible)
        } else {
            content
                .presentationDragIndicator(.visible)
                .presentationBackground(.regularMaterial)
        }
    }
}

// MARK: - Close control (modal only)

/// The ✕ of a centred modal header: a 32 pt raised circle in a 44 pt touch target. Sheets have no ✕ (§6.4).
struct CYPopCloseButton: View {
    let action: () -> Void
    @Environment(\.cyThemeLook) private var look

    var body: some View {
        let surface = CYDSSurface(look: look)
        return Button(action: action) {
            Image(systemName: "xmark")
                .cyText(.meta, weight: .bold)
                .foregroundStyle(surface.text)
                .frame(width: CYDS.Size.chip, height: CYDS.Size.chip)
                .background(look == nil ? surface.raised : surface.text.opacity(0.16), in: Circle())
                .frame(width: CYDS.Size.touch, height: CYDS.Size.touch)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text("action.close"))
    }
}

// MARK: - Half-height sheet (cy-sheet): the native sheet

/// Content of the native bottom sheet: centred title, body, and the action buttons pinned at the bottom.
/// There is no ✕: the sheet is dismissed by swiping down, tapping outside, or a Cancel button in the footer.
/// The sheet itself is the system's (floating inset Liquid Glass on iOS 26); this view only lays out content.
///
/// Use as the root of `.cySheet(isPresented:) { CYSheet(...) }`. With `detents` nil the sheet fits its content
/// and glides to the new height whenever the content changes (a tab, a step, an expanding section); the body
/// scrolls past 85 % of the screen. Pass `[.peek]`, `[.half, .full]` … only for a sheet the player resizes by
/// hand (a long list, a map panel). Tabbed content goes in `CYPopupTabs` / `CYPopupSwap`. Inside theme play the surface is the
/// look's (STARDUST the system glass, PAPER real paper, SURVIVAL frosted glass, CYBER transit card), with no stroke.
struct CYSheet<Content: View, Footer: View>: View {
    private let title: LocalizedStringKey?
    private let verbatimTitle: String?
    private let detents: [CYSheetDetent]?
    private let content: Content
    private let footer: Footer

    @Environment(\.cyThemeLook) private var look
    @State private var hugHeight: CGFloat = 0

    /// `onClose` is ignored since v2 (sheets have no ✕); it stays so v1 call sites compile.
    init(
        _ title: LocalizedStringKey? = nil,
        detents: [CYSheetDetent]? = nil,
        onClose: (() -> Void)? = nil,
        @ViewBuilder content: () -> Content,
        @ViewBuilder footer: () -> Footer
    ) {
        self.title = title
        self.verbatimTitle = nil
        self.detents = detents
        self.content = content()
        self.footer = footer()
    }

    /// Already-resolved title (server text, another string table).
    init(
        verbatim title: String,
        detents: [CYSheetDetent]? = nil,
        onClose: (() -> Void)? = nil,
        @ViewBuilder content: () -> Content,
        @ViewBuilder footer: () -> Footer
    ) {
        self.title = nil
        self.verbatimTitle = title
        self.detents = detents
        self.content = content()
        self.footer = footer()
    }

    var body: some View {
        let surface = CYDSSurface(look: look)
        return layout
            .foregroundStyle(surface.text)
            .tint(surface.accent)
            .modifier(CYSheetSchemeScope(look: look))
    }

    @ViewBuilder
    private var layout: some View {
        if let detents {
            scrollingCard
                .presentationDetents(Set(detents.map(\.presentationDetent)))
                .cyNativeSheetSurface()
        } else {
            // Content-fitting: the sheet is as tall as header + body + pinned buttons, and glides to the new
            // height when the body changes (`CYSheetFitDetent`).
            fittedCard
                .onPreferenceChange(CYSheetFitPartKey.self) { height in
                    hugHeight = height
                }
                .modifier(CYSheetFitDetent(height: hugHeight))
                .cyNativeSheetSurface()
        }
    }

    /// The body sits in a scroll view so its own height can be read without a fixed-size pass, and so it scrolls
    /// when it is taller than the cap (largest Dynamic Type sizes). The header rides the top edge of the sheet and
    /// the buttons stay on its bottom edge, which does not move when the height changes.
    private var fittedCard: some View {
        VStack(spacing: 0) {
            header
                .cySheetFitPart()
            ScrollView {
                content
                    .padding(.horizontal, CYDS.Space.pageX)
                    .frame(maxWidth: .infinity)
                    .cySheetFitPart()
            }
            .scrollBounceBehavior(.basedOnSize)
            footerBar
                .cySheetFitPart()
        }
    }

    private var scrollingCard: some View {
        VStack(spacing: 0) {
            header
            ScrollView {
                content
                    .padding(.horizontal, CYDS.Space.pageX)
                    .frame(maxWidth: .infinity, alignment: .topLeading)
            }
            .scrollBounceBehavior(.basedOnSize)
            footerBar
        }
    }

    private var header: some View {
        VStack(spacing: 0) {
            // Room for the system drag indicator.
            Color.clear
                .frame(height: CYDS.Space.x5)
                .accessibilityHidden(true)
            if hasTitle {
                titleText
                    .cyText(CYDS.TypeRole.sheetTitle)
                    .cyLookTitle()
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity)
                    .padding(.horizontal, CYDS.Space.pageX)
                    .padding(.top, CYDS.Space.x2)
                    .padding(.bottom, CYDS.Space.x3)
                    .accessibilityAddTraits(.isHeader)
            }
        }
    }

    private var hasTitle: Bool { title != nil || verbatimTitle != nil }

    @ViewBuilder
    private var titleText: some View {
        if let verbatimTitle {
            Text(verbatim: verbatimTitle)
        } else if let title {
            Text(title)
        }
    }

    /// Buttons pinned at the bottom of the sheet (52 pt, stacked or an equal-width pair by the caller).
    @ViewBuilder
    private var footerBar: some View {
        if Footer.self != EmptyView.self {
            footer
                .padding(.horizontal, CYDS.Space.pageX)
                .padding(.top, CYDS.Space.x3)
                .padding(.bottom, CYDS.Space.x4)
        } else {
            Color.clear
                .frame(height: CYDS.Space.x4)
                .accessibilityHidden(true)
        }
    }
}

extension CYSheet where Footer == EmptyView {
    /// A sheet without pinned buttons.
    init(
        _ title: LocalizedStringKey? = nil,
        detents: [CYSheetDetent]? = nil,
        onClose: (() -> Void)? = nil,
        @ViewBuilder content: () -> Content
    ) {
        self.init(title, detents: detents, onClose: onClose, content: content, footer: { EmptyView() })
    }

    init(
        verbatim title: String,
        detents: [CYSheetDetent]? = nil,
        onClose: (() -> Void)? = nil,
        @ViewBuilder content: () -> Content
    ) {
        self.init(verbatim: title, detents: detents, onClose: onClose, content: content, footer: { EmptyView() })
    }
}

// MARK: - Content-fitting height (owner rule 2026-12-05: a pop-up fits its current content)

/// The heights of the parts of a content-fitting sheet (header, body, pinned buttons), added up.
private struct CYSheetFitPartKey: PreferenceKey {
    static let defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {
        value += nextValue()
    }
}

private extension View {
    /// Reports this view's height as one part of the content-fitting sheet around it. Each part is laid out at
    /// its own height whatever the sheet's height is, so this is read once per content change, not per frame.
    func cySheetFitPart() -> some View {
        background {
            GeometryReader { proxy in
                Color.clear.preference(key: CYSheetFitPartKey.self, value: proxy.size.height)
            }
        }
    }
}

/// The numbers behind a content-fitting sheet. No views, so the unit tests can check them.
enum CYSheetFit {
    /// A fitted sheet stops at this share of the screen, below the full-height detent, so the page behind it
    /// never scales back. Taller content scrolls inside the sheet.
    static let capFraction: CGFloat = 0.85
    /// Height of the sheet before its content has been measured (the same value as `CYResizableSheet`).
    static let unmeasuredHeight: CGFloat = 240
    /// A change smaller than this is layout noise, not a content change.
    static let tolerance: CGFloat = 0.5
    /// How long the outgoing height stays available as a detent, so that the system animates between the two.
    static let glideMilliseconds = 600

    /// The detent height for a measured content height, or nil while nothing has been measured.
    static func target(measured: CGFloat, cap: CGFloat) -> CGFloat? {
        guard measured > 0 else { return nil }
        let whole = measured.rounded(.up)
        guard cap > 0 else { return whole }
        return min(whole, cap)
    }

    /// The detent heights and the selected one after the content height changed from `current` to `target`.
    /// The first measure and Reduce Motion take the new height at once. Otherwise the old height stays in the set
    /// for the length of the glide, because a selection change between two detents is what the system animates.
    static func detentHeights(current: CGFloat?, target: CGFloat, reduceMotion: Bool) -> [CGFloat] {
        guard let current, !reduceMotion, abs(current - target) >= tolerance else { return [target] }
        return [current, target]
    }

    /// Whether a new target is a real change of height.
    static func changes(current: CGFloat?, target: CGFloat) -> Bool {
        guard let current else { return true }
        return abs(current - target) >= tolerance
    }
}

/// Drives the height of a native sheet from the measured height of its content: one `.height` detent, selected
/// through a binding, so the system moves the top edge to the new height in one motion while the bottom edge and
/// whatever is pinned to it stay still. The cap keeps the sheet below full height; the content scrolls past it.
/// The sheet never changes height for the keyboard: the measured height is the content's own, and the scroll view
/// inside does the avoiding. Reduce Motion: the new height replaces the old one with no glide.
struct CYSheetFitDetent: ViewModifier {
    /// Natural height of the whole sheet content; 0 until the first layout pass.
    let height: CGFloat
    /// Largest height in points; nil is `CYSheetFit.capFraction` of the screen.
    var cap: CGFloat?

    @QuestifyReduceMotion private var reduceMotion
    @State private var current: CGFloat?
    @State private var detents: Set<PresentationDetent> = [.height(CYSheetFit.unmeasuredHeight)]
    @State private var selection: PresentationDetent = .height(CYSheetFit.unmeasuredHeight)
    @State private var glides = 0

    func body(content: Content) -> some View {
        let limit = cap ?? CYSheetMetrics.screenHeight * CYSheetFit.capFraction
        let target = CYSheetFit.target(measured: height, cap: limit)
        return content
            .presentationDetents(detents, selection: $selection)
            .onChange(of: target, initial: true) { _, new in
                retarget(new)
            }
            .task(id: glides) {
                await settle()
            }
    }

    private func retarget(_ target: CGFloat?) {
        guard let target, CYSheetFit.changes(current: current, target: target) else { return }
        let heights = CYSheetFit.detentHeights(current: current, target: target, reduceMotion: reduceMotion)
        detents = Set(heights.map { PresentationDetent.height($0) })
        selection = .height(target)
        current = target
        if heights.count > 1 { glides += 1 }
    }

    /// After the glide only the current height is left, so the sheet cannot be dragged back to the old one.
    @MainActor
    private func settle() async {
        guard glides > 0 else { return }
        try? await Task.sleep(for: .milliseconds(CYSheetFit.glideMilliseconds))
        guard !Task.isCancelled, let current else { return }
        detents = [.height(current)]
    }
}

extension View {
    /// Content-fitting height for a sheet root that draws its own layout: pass the measured natural height of
    /// the content. `CYSheet` without detents does this by itself.
    func cySheetFitDetent(height: CGFloat, cap: CGFloat? = nil) -> some View {
        modifier(CYSheetFitDetent(height: height, cap: cap))
    }
}

/// A sheet keeps its presenter's world: the look's scheme inside theme play, the role's scheme elsewhere.
private struct CYSheetSchemeScope: ViewModifier {
    let look: CYThemeLook?

    @ViewBuilder
    func body(content: Content) -> some View {
        if let look {
            content.environment(\.colorScheme, look.colorScheme)
        } else {
            content.roleThemedPresentation()
        }
    }
}

/// The native sheet surface for a sheet root that keeps its own layout (a `List`, a `NavigationStack` drill-down,
/// the persistent station panel over the play map). Inside theme play the sheet takes the look: its surface through
/// `cyNativeSheetSurface` (STARDUST the system glass, PAPER real paper, SURVIVAL frosted glass, CYBER transit card; no
/// stroke), its ink and its scheme, and the scroll background is cleared so the surface shows. Outside theme play
/// the sheet is left as it is; `material` asks for the native sheet surface there too (the map panel).
/// A sheet with a title and pinned buttons uses `CYSheet` instead.
private struct CYLookSheetSurfaceModifier: ViewModifier {
    let material: Bool

    @Environment(\.cyThemeLook) private var look

    @ViewBuilder
    func body(content: Content) -> some View {
        if let look {
            let surface = CYDSSurface(look: look)
            content
                .scrollContentBackground(.hidden)
                .foregroundStyle(surface.text)
                .tint(surface.accent)
                .cyNativeSheetSurface()
                .environment(\.colorScheme, look.colorScheme)
        } else if material {
            content.cyNativeSheetSurface()
        } else {
            content
        }
    }
}

extension View {
    /// See `CYLookSheetSurfaceModifier`. Apply to the root of the sheet content.
    func cyLookSheetSurface(material: Bool = false) -> some View {
        modifier(CYLookSheetSurfaceModifier(material: material))
    }
}

// MARK: - Centred modal (cy-modal)

/// Centred modal panel: title + ✕, scrolling body, buttons pinned at the bottom. At most 60 % of the screen
/// height and 320 pt wide. The panel fits its content and moves to the new height when the content changes. Present with `.cyModal(isPresented:onDismiss:) { CYModalPanel(...) }`.
/// `CYModal` is the confirm preset of the same pop-up.
struct CYModalPanel<Content: View, Footer: View>: View {
    private let title: LocalizedStringKey?
    private let verbatimTitle: String?
    private let onClose: (() -> Void)?
    private let content: Content
    private let footer: Footer

    @Environment(\.cyThemeLook) private var look
    @QuestifyReduceMotion private var reduceMotion
    /// Natural height of the body, read inside the scroll view; nil until the first layout pass.
    @State private var bodyHeight: CGFloat?

    init(
        _ title: LocalizedStringKey,
        onClose: (() -> Void)? = nil,
        @ViewBuilder content: () -> Content,
        @ViewBuilder footer: () -> Footer
    ) {
        self.title = title
        self.verbatimTitle = nil
        self.onClose = onClose
        self.content = content()
        self.footer = footer()
    }

    init(
        verbatim title: String,
        onClose: (() -> Void)? = nil,
        @ViewBuilder content: () -> Content,
        @ViewBuilder footer: () -> Footer
    ) {
        self.title = nil
        self.verbatimTitle = title
        self.onClose = onClose
        self.content = content()
        self.footer = footer()
    }

    var body: some View {
        let surface = CYDSSurface(look: look)
        return VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .center, spacing: CYDS.Space.x3) {
                titleText
                    .cyText(CYDS.TypeRole.sheetTitle)
                    .cyLookTitle()
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .accessibilityAddTraits(.isHeader)
                if let onClose {
                    CYPopCloseButton(action: onClose)
                }
            }
            .padding(.leading, CYDS.Space.x5)
            .padding(.trailing, onClose == nil ? CYDS.Space.x5 : CYDS.Space.x2)
            .padding(.top, CYDS.Space.x4)
            // Content-fitting: the body is as tall as its content, up to the presenter's cap, and scrolls past it.
            // When the content changes the panel moves to the new height on `smooth` (no overshoot) and stays
            // centred; the title rides the top edge and the buttons the bottom one. Reduce Motion: at once.
            ScrollView {
                bodyContent
                    .background {
                        GeometryReader { proxy in
                            Color.clear.preference(key: CYModalBodyHeightKey.self, value: proxy.size.height)
                        }
                    }
            }
            .scrollBounceBehavior(.basedOnSize)
            .frame(maxHeight: bodyHeight ?? 0)
            .onPreferenceChange(CYModalBodyHeightKey.self) { height in
                fitBody(height)
            }
            footer
                .padding(.horizontal, CYDS.Space.x5)
                .padding(.top, CYDS.Space.x3)
                .padding(.bottom, CYDS.Space.x5)
        }
        .foregroundStyle(surface.text)
        .tint(surface.accent)
        .frame(maxWidth: CYDS.Size.modalMaxWidth)
        .cyPopSurface(.modal)
    }

    private var bodyContent: some View {
        content
            .padding(.horizontal, CYDS.Space.x5)
            .padding(.top, CYDS.Space.x3)
            .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// The first measure is taken as it is; a later one is a content change and moves the panel.
    private func fitBody(_ height: CGFloat) {
        guard height > 0 else { return }
        if let bodyHeight, abs(bodyHeight - height) < CYSheetFit.tolerance { return }
        if bodyHeight == nil || reduceMotion {
            bodyHeight = height
        } else {
            withAnimation(CYMotion.smooth) { bodyHeight = height }
        }
    }

    @ViewBuilder
    private var titleText: some View {
        if let verbatimTitle {
            Text(verbatim: verbatimTitle)
        } else if let title {
            Text(title)
        }
    }
}

private struct CYModalBodyHeightKey: PreferenceKey {
    static let defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {
        value = max(value, nextValue())
    }
}

extension View {
    /// Presents a centred modal over this view with the scrim, the 220 / 140 ms fade (no bounce), a tap on the
    /// scrim and the VoiceOver escape gesture both calling `onDismiss`.
    func cyModal<ModalContent: View>(
        isPresented: Bool,
        onDismiss: @escaping () -> Void,
        @ViewBuilder content: @escaping () -> ModalContent
    ) -> some View {
        modifier(CYModalPresenter(isPresented: isPresented, onDismiss: onDismiss, modalContent: content))
    }
}

private struct CYModalPresenter<ModalContent: View>: ViewModifier {
    let isPresented: Bool
    let onDismiss: () -> Void
    let modalContent: () -> ModalContent

    @Environment(\.cyThemeLook) private var look
    @QuestifyReduceMotion private var reduceMotion

    func body(content: Content) -> some View {
        content
            .overlay {
                if isPresented {
                    GeometryReader { proxy in
                        ZStack {
                            scrim
                                .ignoresSafeArea()
                                .onTapGesture(perform: onDismiss)
                                .accessibilityHidden(true)
                            modalContent()
                                // cy-modal: at most 60 % of the screen height.
                                .frame(maxHeight: proxy.size.height * CYDS.Size.modalMaxHeightFraction)
                                .padding(.horizontal, CYDS.Space.x8)
                                // §6.4: the panel enters with the signature of its look.
                                .cyThemePopEntry()
                                .accessibilityElement(children: .contain)
                                .accessibilityAddTraits(.isModal)
                                .accessibilityAction(.escape, onDismiss)
                        }
                        .frame(width: proxy.size.width, height: proxy.size.height)
                    }
                    .transition(.opacity)
                }
            }
            .animation(animation, value: isPresented)
    }

    /// game-proto page.css: the STARDUST mask is lighter so the scene shows through the glass.
    private var scrim: Color {
        look?.style == .stardust ? Color.black.opacity(0.18) : CYDS.Tone.scrim
    }

    /// The scrim and the panel's fade. In: the `enter` token (the panel itself springs in, `cyThemePopEntry`).
    /// Out: a plain 150 ms fade, no spring, so the exit never overshoots (cloud-1209 springs item 5).
    private var animation: Animation? {
        let timing = CYDS.Motion.modal
        if isPresented {
            return CYDS.Motion.enter(timing.enter, reduceMotion: reduceMotion)
        }
        return reduceMotion ? nil : CYMotion.popupExit
    }
}

// MARK: - Tabbed content inside a pop-up

/// Panes on top of each other at the top edge. Only the lead pane decides the size, so a pane that is on its way
/// out does not hold the pop-up at the old height: the container takes the incoming pane's height at once and the
/// pop-up around it (a fitted `CYSheet`, a `CYModalPanel`) moves to it in the same motion.
private struct CYPopupPaneLayout: Layout {
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        guard let lead = subviews.last(where: { $0[CYPopupLeadPaneKey.self] }) ?? subviews.last else { return .zero }
        let size = lead.sizeThatFits(ProposedViewSize(width: proposal.width, height: nil))
        return CGSize(width: proposal.width ?? size.width, height: size.height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        for subview in subviews {
            subview.place(
                at: CGPoint(x: bounds.minX, y: bounds.minY),
                anchor: .topLeading,
                proposal: ProposedViewSize(width: bounds.width, height: nil)
            )
        }
    }
}

private struct CYPopupLeadPaneKey: LayoutValueKey {
    static let defaultValue = false
}

/// Which way the content of a pop-up travels when the selection changes.
enum CYPopupSwapMotion {
    /// Sideways travel of a pane, in points.
    static let travel: CGFloat = 32

    /// Going to a later tab the content travels left: the old pane leaves to the left (negative), the new one
    /// arrives from the right (positive). Going back is the mirror image.
    static func leavingOffset(forward: Bool) -> CGFloat { forward ? -travel : travel }
    static func arrivingOffset(forward: Bool) -> CGFloat { forward ? travel : -travel }
    /// A later or equal position is forward.
    static func isForward(from old: Int, to new: Int) -> Bool { new >= old }
}

/// The content of a pop-up that changes with a tab, a segment or a step. The outgoing pane slides to one side
/// and fades through a short blur, the incoming one slides in from the other side; the side follows the order
/// (`order` gives each selection its position). The container has the incoming pane's height from the first
/// frame, so the pop-up changes height while the content changes, on the same token. Whatever sits outside this
/// view (the tabs, a hero, the pinned buttons) stays where it is. A new tap during the change turns it around.
/// Reduce Motion: no travel and no blur, the panes cross-fade in 0.15 s and the height is taken at once.
struct CYPopupSwap<ID: Hashable, Pane: View>: View {
    private let selection: ID
    private let order: (ID) -> Int
    private let pane: (ID) -> Pane

    @QuestifyReduceMotion private var reduceMotion
    @State private var shown: ID
    @State private var leaving: ID?
    @State private var forward = true
    @State private var swaps = 0

    init(selection: ID, order: @escaping (ID) -> Int, @ViewBuilder pane: @escaping (ID) -> Pane) {
        self.selection = selection
        self.order = order
        self.pane = pane
        self._shown = State(initialValue: selection)
    }

    var body: some View {
        let arrive = AnyTransition.cyBlurSlide(
            x: CYPopupSwapMotion.arrivingOffset(forward: forward),
            reduceMotion: reduceMotion
        )
        let fade = CYMotion.token(.snappy, reduceMotion: true)
        return CYPopupPaneLayout {
            ForEach(panes, id: \.self) { id in
                let isShown = id == shown
                pane(id)
                    .cyBlurSlideAway(
                        !isShown,
                        x: reduceMotion ? 0 : CYPopupSwapMotion.leavingOffset(forward: forward),
                        blur: reduceMotion ? 0 : CYMotion.Blur.soft
                    )
                    // Reduce Motion changes the state with no animation (the height is taken at once); only the
                    // opacity of the two panes runs, on the 0.15 s fade.
                    .modifier(CYPopupPaneFade(isOn: reduceMotion, fade: fade, isShown: isShown))
                    .frame(maxWidth: .infinity, alignment: .top)
                    .layoutValue(key: CYPopupLeadPaneKey.self, value: isShown)
                    .transition(.asymmetric(insertion: reduceMotion ? arrive.animation(fade) : arrive, removal: .opacity))
                    .allowsHitTesting(isShown)
                    .accessibilityHidden(!isShown)
            }
        }
        .onChange(of: selection) { _, new in
            show(new)
        }
    }

    /// The leaving pane stays in the tree (same identity, so its own state survives) under the shown one.
    private var panes: [ID] {
        if let leaving, leaving != shown { return [leaving, shown] }
        return [shown]
    }

    private func show(_ new: ID) {
        guard new != shown else { return }
        let old = shown
        forward = CYPopupSwapMotion.isForward(from: order(old), to: order(new))
        swaps += 1
        let swap = swaps
        if reduceMotion {
            leaving = old
            shown = new
            Task { @MainActor in
                try? await Task.sleep(for: .milliseconds(200))
                if swaps == swap { leaving = nil }
            }
        } else {
            withAnimation(CYMotion.smooth, completionCriteria: .logicallyComplete) {
                leaving = old
                shown = new
            } completion: {
                if swaps == swap { leaving = nil }
            }
        }
        UIAccessibility.post(notification: .layoutChanged, argument: nil)
    }
}

/// The Reduce Motion cross-fade of one pane. Off, it adds nothing, so the pane follows the swap's own animation.
private struct CYPopupPaneFade: ViewModifier {
    let isOn: Bool
    let fade: Animation
    let isShown: Bool

    @ViewBuilder
    func body(content: Content) -> some View {
        if isOn {
            content.animation(fade, value: isShown)
        } else {
            content
        }
    }
}

/// Tabs inside a pop-up: a `CYSegmented` row (every tab is a button) over a `CYPopupSwap`. The content travels
/// in the direction of the tab order and the pop-up changes height with it.
struct CYPopupTabs<ID: Hashable, Pane: View>: View {
    private let segments: [CYSegment<ID>]
    @Binding private var selection: ID
    private let pane: (ID) -> Pane

    init(_ segments: [CYSegment<ID>], selection: Binding<ID>, @ViewBuilder pane: @escaping (ID) -> Pane) {
        self.segments = segments
        self._selection = selection
        self.pane = pane
    }

    var body: some View {
        VStack(spacing: CYDS.Space.x4) {
            CYSegmented(segments, selection: $selection)
            CYPopupSwap(selection: selection, order: position, pane: pane)
        }
    }

    private func position(_ id: ID) -> Int {
        segments.firstIndex { $0.id == id } ?? 0
    }
}

// MARK: - Floating card with live-height pages (owner rule 2026-12-05, second instruction)
//
// "All pop-ups that include a toggle function should look like this." References: Kavsoft "Resizable scrollable
// sheets" (the main one) and the "paywall sheet that grows into a page". A pop-up whose content switches (tabs,
// segments, steps, pages) is a card floating 12 pt inside the left, right and bottom screen edges: top corners
// 24 pt, bottom corners concentric with the display (iOS 26) or 44 pt before it, the kit's dark surface, no border.
// Its pages move sideways inside the card, under the finger or by a button, and the card's height follows the
// paging progress at every frame. Dragged up (when `expandable`) it grows into a full page on one spring; dragged
// down it shrinks back or closes. Pop-ups that do not switch keep the native `CYSheet`.
//
//     .cyCardSheet(isPresented: $shown) {
//         CYFloatingCard("title") {
//             CYCardTabs(segments, selection: $tab) { id in … }      // or CYCardPager(ids, selection: $step) { … }
//         } footer: {
//             Button { … } label: { … }                                // pinned, never moves with the height
//         }
//     }

/// The numbers of the floating card. No views, so the unit tests can check them.
enum CYCardSheetMetrics {
    /// Gap between the card and the left, right and bottom screen edges.
    static let inset: CGFloat = 12
    /// Top corners of the resting card.
    static let topRadius: CGFloat = 24
    /// Bottom corners before iOS 26, where the display radius cannot be read.
    static let bottomRadiusFallback: CGFloat = 44
    /// A drag of this share of the screen height takes the card from resting to a full page.
    static let growTravelFraction: CGFloat = 0.5
    /// A drag down past this distance, or projected past `dismissProjected`, closes the card.
    static let dismissDistance: CGFloat = 120
    static let dismissProjected: CGFloat = 260
    /// A swipe that ends, or is projected to end, past half a page turns the page.
    static let pageCommitFraction: CGFloat = 0.5
    /// Share of the finger's travel the content follows past the first or last page, or above a card that cannot grow.
    static let edgeResistance: CGFloat = 0.3
    /// Extra darkness of the backdrop once the card is a full page (on top of `CYDS.Tone.scrim`).
    static let grownScrimOpacity: Double = 0.35

    static func lerp(_ from: CGFloat, _ to: CGFloat, _ progress: CGFloat) -> CGFloat {
        from + (to - from) * progress
    }

    /// Height of the paged area at a fractional page `position`: between the two neighbouring pages' measured
    /// heights, in proportion to how far the swipe has gone. A page not measured yet (0) takes its neighbour's height.
    static func pagerHeight(heights: [CGFloat], position: CGFloat) -> CGFloat {
        guard !heights.isEmpty else { return 0 }
        let last = CGFloat(heights.count - 1)
        let clamped = min(max(position, 0), last)
        let lower = Int(clamped.rounded(.down))
        let upper = min(lower + 1, heights.count - 1)
        let from = heights[lower]
        let to = heights[upper]
        if from <= 0 { return max(to, 0) }
        if to <= 0 { return from }
        return lerp(from, to, clamped - CGFloat(lower))
    }

    /// The page a swipe that started on `start` settles on, from the position it is projected to reach. One page
    /// per swipe, never past the ends.
    static func targetPage(start: Int, projected: CGFloat, count: Int) -> Int {
        guard count > 0 else { return 0 }
        let travel = projected - CGFloat(start)
        var target = start
        if travel >= pageCommitFraction {
            target = start + 1
        } else if travel <= -pageCommitFraction {
            target = start - 1
        }
        return min(max(target, 0), count - 1)
    }

    /// A finger position in pages, slowed past the first and last page.
    static func resisted(_ position: CGFloat, count: Int) -> CGFloat {
        let last = CGFloat(max(count - 1, 0))
        if position < 0 { return position * edgeResistance }
        if position > last { return last + (position - last) * edgeResistance }
        return position
    }

    /// Card height: its content's height (up to `CYSheetFit.capFraction` of the room) at rest, the whole room as
    /// a page, and in between in proportion to the grow progress.
    static func cardHeight(natural: CGFloat, full: CGFloat, grow: CGFloat) -> CGFloat {
        let fitted = full > 0 ? min(natural, full * CYSheetFit.capFraction) : natural
        let progress = min(max(grow, 0), 1)
        return lerp(fitted, max(full, fitted), progress)
    }

    /// Corner radii before iOS 26 at a grow progress. A screen without a home indicator has square corners: the
    /// resting card is 24 pt all round and the full page is square.
    static func radii(grow: CGFloat, roundedScreen: Bool) -> (top: CGFloat, bottom: CGFloat) {
        let restingBottom = roundedScreen ? bottomRadiusFallback : topRadius
        let page = roundedScreen ? bottomRadiusFallback + inset : 0
        return (lerp(topRadius, page, grow), lerp(restingBottom, page, grow))
    }

    /// `CYMotion.handoff` wants the release velocity divided by the distance still to travel.
    static func relativeVelocity(velocity: CGFloat, remaining: CGFloat) -> Double {
        guard abs(remaining) > 0.001 else { return 0 }
        return Double(velocity / remaining)
    }

    /// The window's own safe area (status bar, home indicator), without the keyboard.
    @MainActor static var windowSafeArea: UIEdgeInsets {
        let scene = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first
        return scene?.keyWindow?.safeAreaInsets ?? .zero
    }
}

extension View {
    /// Presents a floating card over the whole screen (see `CYCardSheetMetrics`). Closing: drag down, tap the
    /// backdrop, the VoiceOver escape gesture, or the caller setting `isPresented` to false. `expandable` lets the
    /// card grow into a full page by dragging it up (and back), or by the VoiceOver action.
    func cyCardSheet<Card: View>(
        isPresented: Binding<Bool>,
        expandable: Bool = false,
        onDismiss: (() -> Void)? = nil,
        @ViewBuilder content: @escaping () -> Card
    ) -> some View {
        modifier(CYCardSheetPresenter(isPresented: isPresented, expandable: expandable, onDismiss: onDismiss, card: content))
    }
}

/// A transparent full-screen cover shown with no system animation; the card inside animates itself.
private struct CYCardSheetPresenter<Card: View>: ViewModifier {
    @Binding var isPresented: Bool
    let expandable: Bool
    let onDismiss: (() -> Void)?
    let card: () -> Card

    @Environment(\.cyThemeLook) private var look
    @State private var coverShown = false

    func body(content: Content) -> some View {
        content
            .onChange(of: isPresented, initial: true) { _, presented in
                if presented, !coverShown {
                    withoutSystemAnimation { coverShown = true }
                }
            }
            .fullScreenCover(isPresented: $coverShown, onDismiss: {
                if isPresented { isPresented = false }
                onDismiss?()
            }) {
                CYCardSheetHost(
                    isPresented: $isPresented,
                    expandable: expandable,
                    onGone: { withoutSystemAnimation { coverShown = false } },
                    card: card
                )
                .presentationBackground(.clear)
                .modifier(CYSheetSchemeScope(look: look))
            }
    }

    private func withoutSystemAnimation(_ change: () -> Void) {
        var transaction = Transaction()
        transaction.disablesAnimations = true
        withTransaction(transaction, change)
    }
}

/// Backdrop and card. The card rises from the bottom edge on the release spring, sits at its content's height,
/// follows a vertical drag (down to close, up to grow), and leaves on `exit` with no overshoot.
private struct CYCardSheetHost<Card: View>: View {
    @Binding var isPresented: Bool
    let expandable: Bool
    let onGone: () -> Void
    let card: () -> Card

    @Environment(\.cyThemeLook) private var look
    @QuestifyReduceMotion private var reduceMotion
    @State private var shown = false
    @State private var leaving = false
    /// 0 resting card … 1 full page.
    @State private var grow: CGFloat = 0
    @State private var growAtStart: CGFloat = 0
    /// Downward travel of the resting card under the finger.
    @State private var lift: CGFloat = 0
    @State private var axis: Axis?
    /// Reduce Motion: the card dips out and back in while it changes size, instead of gliding.
    @State private var cardOpacity: Double = 1

    var body: some View {
        GeometryReader { proxy in
            ZStack(alignment: .bottom) {
                if shown {
                    backdrop
                        .transition(.opacity)
                    cardView(room: proxy.size.height)
                        .transition(reduceMotion ? AnyTransition.opacity : AnyTransition.move(edge: .bottom))
                }
            }
            .frame(width: proxy.size.width, height: proxy.size.height, alignment: .bottom)
        }
        // The card reaches the screen edges itself; only the keyboard still pushes it up.
        .ignoresSafeArea(.container)
        .onAppear(perform: arrive)
        .onChange(of: isPresented) { _, presented in
            if !presented { leave() }
        }
    }

    private var backdrop: some View {
        ZStack {
            CYDS.Tone.scrim
            Color.black.opacity(CYCardSheetMetrics.grownScrimOpacity * Double(grow))
        }
        .contentShape(Rectangle())
        .onTapGesture(perform: close)
        .accessibilityHidden(true)
    }

    private func cardView(room: CGFloat) -> some View {
        let safe = CYCardSheetMetrics.windowSafeArea
        let inset = CYCardSheetMetrics.lerp(CYCardSheetMetrics.inset, 0, grow)
        let surface = CYDSSurface(look: look)
        return CYCardGrowLayout(progress: grow) {
            card()
                // As a page the content clears the status bar; the buttons always clear the home indicator.
                .padding(.top, safe.top * grow)
                .padding(.bottom, max(0, safe.bottom - inset))
        }
        .foregroundStyle(surface.text)
        .tint(surface.accent)
        .background { cardSurface }
        .modifier(CYCardClip(grow: grow, roundedScreen: safe.bottom > 0))
        .opacity(cardOpacity)
        .padding(.horizontal, inset)
        .padding(.bottom, inset)
        .offset(y: lift)
        .simultaneousGesture(dragGesture(room: room))
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(.isModal)
        .accessibilityAction(.escape, close)
        .accessibilityActions {
            if expandable {
                if grow > 0.5 {
                    Button { setGrown(false, velocity: 0) } label: { Text("cardSheet.collapse") }
                } else {
                    Button { setGrown(true, velocity: 0) } label: { Text("cardSheet.expand") }
                }
            }
        }
    }

    @ViewBuilder
    private var cardSurface: some View {
        if look == nil {
            CYDS.Tone.card
        } else {
            CYPopSurface(form: .modal)
        }
    }

    // MARK: Arrive and leave

    private func arrive() {
        let animation = reduceMotion ? CYMotion.fade : CYMotion.handoff(relativeVelocity: 0)
        withAnimation(animation) { shown = true }
    }

    private func close() {
        if isPresented { isPresented = false } else { leave() }
    }

    private func leave() {
        guard !leaving else { return }
        leaving = true
        withAnimation(CYMotion.token(.exit, reduceMotion: reduceMotion), completionCriteria: .logicallyComplete) {
            shown = false
        } completion: {
            onGone()
        }
    }

    // MARK: Drag

    private func dragGesture(room: CGFloat) -> some Gesture {
        DragGesture(minimumDistance: 12, coordinateSpace: .global)
            .onChanged { value in
                if axis == nil {
                    let vertical = abs(value.translation.height) > abs(value.translation.width)
                    axis = vertical ? .vertical : .horizontal
                    growAtStart = grow
                }
                guard axis == .vertical, !reduceMotion, !leaving else { return }
                follow(value.translation.height, travel: room * CYCardSheetMetrics.growTravelFraction)
            }
            .onEnded { value in
                let wasVertical = axis == .vertical
                axis = nil
                guard wasVertical, !leaving else { return }
                release(value, travel: room * CYCardSheetMetrics.growTravelFraction)
            }
    }

    /// The card follows the finger: up grows it (or resists when it cannot grow), down shrinks it and then lowers it.
    private func follow(_ dy: CGFloat, travel: CGFloat) {
        guard travel > 0 else { return }
        if expandable {
            let next = growAtStart - dy / travel
            grow = min(max(next, 0), 1)
            lift = max(0, dy - growAtStart * travel)
        } else {
            lift = dy > 0 ? dy : dy * CYCardSheetMetrics.edgeResistance
        }
    }

    private func release(_ value: DragGesture.Value, travel: CGFloat) {
        let dy = value.translation.height
        let projected = value.predictedEndTranslation.height
        let start = expandable ? growAtStart * travel : 0
        if reduceMotion {
            // No glide: a clear drag up grows, a clear drag down shrinks or closes.
            if dy < -CYCardSheetMetrics.dismissDistance, expandable, grow < 0.5 {
                setGrown(true, velocity: 0)
            } else if dy > CYCardSheetMetrics.dismissDistance {
                if expandable, grow > 0.5 { setGrown(false, velocity: 0) } else { close() }
            }
            return
        }
        if dy - start > CYCardSheetMetrics.dismissDistance || projected - start > CYCardSheetMetrics.dismissProjected {
            close()
            return
        }
        if expandable, travel > 0 {
            let projectedGrow = growAtStart - projected / travel
            setGrown(projectedGrow > 0.5, velocity: -value.velocity.height / travel)
        } else {
            let relative = CYCardSheetMetrics.relativeVelocity(velocity: value.velocity.height, remaining: -lift)
            withAnimation(CYMotion.handoff(relativeVelocity: relative)) { lift = 0 }
        }
    }

    /// Grows into a page or shrinks back to the card on the release spring, carrying the finger's velocity
    /// (in grow units per second). Reduce Motion: the card dips out and comes back at its new size.
    private func setGrown(_ grown: Bool, velocity: CGFloat) {
        let target: CGFloat = grown ? 1 : 0
        let changed = (target > 0.5) != (growAtStart > 0.5)
        growAtStart = target
        if reduceMotion {
            let fade = CYMotion.token(.exit, reduceMotion: true)
            withAnimation(fade, completionCriteria: .logicallyComplete) {
                cardOpacity = 0
            } completion: {
                grow = target
                lift = 0
                withAnimation(fade) { cardOpacity = 1 }
            }
        } else {
            let relative = CYCardSheetMetrics.relativeVelocity(velocity: velocity, remaining: target - grow)
            withAnimation(CYMotion.handoff(relativeVelocity: relative)) {
                grow = target
                lift = 0
            }
        }
        if changed { CYHaptic.select() }
    }
}

/// Lays the card out at its content's height, or as the whole room, or in between: `progress` is animatable, so
/// one spring moves the height with the insets and corners. The content is measured by the layout pass itself.
private struct CYCardGrowLayout: Layout {
    var progress: CGFloat

    var animatableData: CGFloat {
        get { progress }
        set { progress = newValue }
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width ?? 0
        guard let card = subviews.first else { return CGSize(width: width, height: 0) }
        let natural = card.sizeThatFits(ProposedViewSize(width: proposal.width, height: nil)).height
        let height = CYCardSheetMetrics.cardHeight(natural: natural, full: proposal.height ?? natural, grow: progress)
        return CGSize(width: width, height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        subviews.first?.place(
            at: CGPoint(x: bounds.minX, y: bounds.minY),
            anchor: .topLeading,
            proposal: ProposedViewSize(width: bounds.width, height: bounds.height)
        )
    }
}

/// Card outline. iOS 26: every corner concentric with the display, at least 24 pt, so the resting card has 24 pt
/// top corners and display-concentric bottom corners, and the corners reach the display's own radius as the card
/// becomes a page. Before iOS 26: 24 pt top, 44 pt bottom, both growing towards the page radius.
private struct CYCardClip: ViewModifier {
    let grow: CGFloat
    let roundedScreen: Bool

    @ViewBuilder
    func body(content: Content) -> some View {
        if #available(iOS 26.0, *) {
            content.clipShape(
                ConcentricRectangle(
                    uniformTopCorners: .concentric(minimum: .fixed(CYCardSheetMetrics.topRadius)),
                    uniformBottomCorners: .concentric(minimum: .fixed(CYCardSheetMetrics.topRadius))
                )
            )
        } else {
            let radii = CYCardSheetMetrics.radii(grow: grow, roundedScreen: roundedScreen)
            content.clipShape(
                UnevenRoundedRectangle(
                    topLeadingRadius: radii.top,
                    bottomLeadingRadius: radii.bottom,
                    bottomTrailingRadius: radii.bottom,
                    topTrailingRadius: radii.top,
                    style: .continuous
                )
            )
        }
    }
}

/// Content of a floating card: grab bar, optional centred title, the body, and the buttons pinned at the bottom.
/// The body gets the room first (a `CYCardPager` / `CYCardTabs` fills it); the buttons stay on the bottom edge while
/// the height changes. Pager pages are padded by the pager; any other body pads itself.
struct CYFloatingCard<Content: View, Footer: View>: View {
    private let title: LocalizedStringKey?
    private let content: Content
    private let footer: Footer

    init(
        _ title: LocalizedStringKey? = nil,
        @ViewBuilder content: () -> Content,
        @ViewBuilder footer: () -> Footer
    ) {
        self.title = title
        self.content = content()
        self.footer = footer()
    }

    var body: some View {
        VStack(spacing: 0) {
            Capsule(style: .continuous)
                .fill(CYDS.Tone.text.opacity(0.32))
                .frame(width: CYDS.Size.grabWidth, height: CYDS.Size.grabHeight)
                .padding(.top, CYDS.Space.x2)
                .padding(.bottom, CYDS.Space.x3)
                .accessibilityHidden(true)
            if let title {
                Text(title)
                    .cyText(CYDS.TypeRole.sheetTitle)
                    .cyLookTitle()
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity)
                    .padding(.horizontal, CYDS.Space.pageX)
                    .padding(.bottom, CYDS.Space.x3)
                    .accessibilityAddTraits(.isHeader)
            }
            content
                .layoutPriority(1)
            Spacer(minLength: 0)
            footer
                .padding(.horizontal, CYDS.Space.pageX)
                .padding(.top, CYDS.Space.x3)
                .padding(.bottom, CYDS.Space.x4)
        }
    }
}

/// Natural height of each page of a `CYCardPager`, by position.
private struct CYCardPageHeightKey: PreferenceKey {
    static let defaultValue: [Int: CGFloat] = [:]
    static func reduce(value: inout [Int: CGFloat], nextValue: () -> [Int: CGFloat]) {
        value.merge(nextValue()) { _, new in new }
    }
}

/// Pages side by side, `position` pages to the left. The height is the measured heights interpolated at
/// `position`, so with `position` animated the height moves with the pages in the same frame. Asked for a height
/// (a capped or grown card), it takes what it is given and the pages scroll. `stacked` puts every page in the same
/// place (Reduce Motion cross-fade).
private struct CYCardPagerLayout: Layout {
    var position: CGFloat
    var heights: [CGFloat]
    var stacked: Bool

    var animatableData: CGFloat {
        get { position }
        set { position = newValue }
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let height = proposal.height ?? CYCardSheetMetrics.pagerHeight(heights: heights, position: position)
        return CGSize(width: proposal.width ?? 0, height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        for (offset, subview) in subviews.enumerated() {
            let x = stacked ? 0 : (CGFloat(offset) - position) * bounds.width
            subview.place(
                at: CGPoint(x: bounds.minX + x, y: bounds.minY),
                anchor: .topLeading,
                proposal: ProposedViewSize(width: bounds.width, height: bounds.height)
            )
        }
    }
}

/// Pages inside a floating card. They move sideways under the finger (1:1, resisted past the ends) and settle on
/// the release spring with the finger's velocity; changing `selection` from a button does the same switch. The card
/// height is interpolated from the two pages' heights at every frame; each page is measured only when its own
/// content changes, never per frame, and never from the card's height. VoiceOver: three-finger swipe turns the page
/// (when `swipes`), and every change announces "page N of M". Callers still give every switch a button.
/// Reduce Motion: no slide and no glide; the new page cross-fades in 0.15 s and the height is taken at once.
/// `swipes: false` for steps that only a button may advance (a form and its receipt). `canSwipe(from, to)` narrows
/// it per move: a refused neighbour resists like an end page, and the release settles back.
struct CYCardPager<ID: Hashable, Page: View>: View {
    private let pages: [ID]
    @Binding private var selection: ID
    private let swipes: Bool
    private let canSwipe: ((ID, ID) -> Bool)?
    private let page: (ID) -> Page

    @QuestifyReduceMotion private var reduceMotion
    @Environment(\.locale) private var locale
    /// Fractional page position shown; animated on release, set directly under the finger.
    @State private var position: CGFloat
    @State private var dragStart: CGFloat?
    @State private var axis: Axis?
    @State private var heights: [Int: CGFloat] = [:]
    @State private var width: CGFloat = 0

    init(_ pages: [ID], selection: Binding<ID>, swipes: Bool = true, canSwipe: ((ID, ID) -> Bool)? = nil,
         @ViewBuilder page: @escaping (ID) -> Page) {
        self.pages = pages
        self._selection = selection
        self.swipes = swipes
        self.canSwipe = canSwipe
        self.page = page
        self._position = State(initialValue: CGFloat(pages.firstIndex(of: selection.wrappedValue) ?? 0))
    }

    private var index: Int { pages.firstIndex(of: selection) ?? 0 }

    var body: some View {
        let fade = CYMotion.token(.snappy, reduceMotion: true)
        return CYCardPagerLayout(
            position: reduceMotion ? CGFloat(index) : position,
            heights: pages.indices.map { heights[$0] ?? 0 },
            stacked: reduceMotion
        ) {
            ForEach(Array(pages.enumerated()), id: \.offset) { offset, id in
                let current = offset == index
                ScrollView {
                    page(id)
                        .padding(.horizontal, CYDS.Space.pageX)
                        .frame(maxWidth: .infinity, alignment: .topLeading)
                        .background {
                            GeometryReader { proxy in
                                Color.clear.preference(key: CYCardPageHeightKey.self, value: [offset: proxy.size.height])
                            }
                        }
                }
                .scrollBounceBehavior(.basedOnSize)
                .opacity(reduceMotion && !current ? 0 : 1)
                .modifier(CYPopupPaneFade(isOn: reduceMotion, fade: fade, isShown: current))
                .allowsHitTesting(current)
                .accessibilityHidden(!current)
            }
        }
        .clipped()
        .onPreferenceChange(CYCardPageHeightKey.self) { measured in
            heights = measured
        }
        .onGeometryChange(for: CGFloat.self) { proxy in
            proxy.size.width
        } action: { newWidth in
            width = newWidth
        }
        .contentShape(Rectangle())
        // Simultaneous, so a page that scrolls vertically keeps scrolling; each gesture locks to its own axis.
        .simultaneousGesture(swipeGesture, including: swipes ? .all : .subviews)
        .onChange(of: selection) { _, _ in
            follow()
        }
        .accessibilityElement(children: .contain)
        .accessibilityScrollAction { edge in
            guard swipes else { return }
            switch edge {
            case .trailing: step(1)
            case .leading: step(-1)
            default: break
            }
        }
    }

    private var swipeGesture: some Gesture {
        DragGesture(minimumDistance: 12)
            .onChanged { value in
                if axis == nil {
                    let horizontal = abs(value.translation.width) > abs(value.translation.height)
                    axis = horizontal ? .horizontal : .vertical
                    dragStart = CGFloat(index)
                }
                guard axis == .horizontal, !reduceMotion, width > 0, let start = dragStart else { return }
                let raw = start - value.translation.width / width
                if !allowed(from: Int(start.rounded()), to: Int(start.rounded()) + (raw > start ? 1 : -1)) {
                    position = start + (raw - start) * CYCardSheetMetrics.edgeResistance
                } else {
                    position = CYCardSheetMetrics.resisted(raw, count: pages.count)
                }
            }
            .onEnded { value in
                let wasHorizontal = axis == .horizontal
                let start = dragStart
                axis = nil
                dragStart = nil
                guard wasHorizontal, width > 0, let start else { return }
                let from = Int(start.rounded())
                let projected = start - value.predictedEndTranslation.width / width
                var target = CYCardSheetMetrics.targetPage(start: from, projected: projected, count: pages.count)
                if !allowed(from: from, to: target) { target = from }
                go(to: target, velocity: -value.velocity.width / width)
                if target != from { CYHaptic.select() }
            }
    }

    /// A button (or the selection changing for any other reason) does the same switch as a swipe.
    private func follow() {
        guard dragStart == nil, CGFloat(index) != position else { return }
        go(to: index, velocity: 0)
    }

    /// Whether a swipe may move from page `from` to page `to` (same page is always allowed).
    private func allowed(from: Int, to: Int) -> Bool {
        guard from != to else { return true }
        guard pages.indices.contains(from), pages.indices.contains(to) else { return false }
        return canSwipe?(pages[from], pages[to]) ?? true
    }

    private func step(_ delta: Int) {
        let target = min(max(index + delta, 0), pages.count - 1)
        guard target != index, allowed(from: index, to: target) else { return }
        go(to: target, velocity: 0)
    }

    /// Settles on `target` with `velocity` in pages per second, and moves the selection there.
    private func go(to target: Int, velocity: CGFloat) {
        guard pages.indices.contains(target) else { return }
        let destination = CGFloat(target)
        if reduceMotion {
            position = destination
        } else {
            let relative = CYCardSheetMetrics.relativeVelocity(velocity: velocity, remaining: destination - position)
            withAnimation(CYMotion.handoff(relativeVelocity: relative)) { position = destination }
        }
        if selection != pages[target] { selection = pages[target] }
        announce(target)
    }

    private func announce(_ target: Int) {
        guard pages.count > 1 else { return }
        let text = appLocalized("cardSheet.page.position \(target + 1) \(pages.count)", locale: locale)
        AccessibilityNotification.Announcement(text).post()
    }
}

/// Tabs inside a floating card: a `CYSegmented` row (every tab is a button) over a `CYCardPager`. Tapping a tab or
/// swiping the content does the same switch, and the card height follows it.
struct CYCardTabs<ID: Hashable, Page: View>: View {
    private let segments: [CYSegment<ID>]
    @Binding private var selection: ID
    private let page: (ID) -> Page

    init(_ segments: [CYSegment<ID>], selection: Binding<ID>, @ViewBuilder page: @escaping (ID) -> Page) {
        self.segments = segments
        self._selection = selection
        self.page = page
    }

    var body: some View {
        VStack(spacing: CYDS.Space.x4) {
            CYSegmented(segments, selection: $selection)
                .padding(.horizontal, CYDS.Space.pageX)
            CYCardPager(segments.map(\.id), selection: $selection, page: page)
                .layoutPriority(1)
        }
    }
}

// MARK: - Full screen (fullScreenCover + glass ✕)

extension View {
    /// Full-screen pop-up: `fullScreenCover` with a glass ✕ at top left (play, camera, scan, settlement).
    /// Pass `showsClose: false` where closing must go through the flow's own exit (an active run).
    func cyFullScreen<Cover: View>(
        isPresented: Binding<Bool>,
        showsClose: Bool = true,
        onDismiss: (() -> Void)? = nil,
        @ViewBuilder content: @escaping () -> Cover
    ) -> some View {
        cyFullScreenCover(isPresented: isPresented, onDismiss: onDismiss) {
            content().modifier(CYFullScreenChrome(isPresented: isPresented, showsClose: showsClose))
        }
    }
}

private struct CYFullScreenChrome: ViewModifier {
    @Binding var isPresented: Bool
    let showsClose: Bool

    func body(content: Content) -> some View {
        content.overlay(alignment: .topLeading) {
            if showsClose {
                CYGlassIconButton.close(action: close)
                    .padding(.leading, CYDS.Space.pageX)
                    .padding(.top, CYDS.Space.x2)
            }
        }
    }

    private func close() {
        isPresented = false
    }
}

// MARK: - Layered (drill down inside a sheet)

/// A `NavigationStack` inside the native sheet, for multi-step flows (出发前 → 选队友 → 邀请): push with
/// `NavigationLink` / `navigationDestination`, the system shows Back at the top. For a sheet on a sheet, present
/// another `.cySheet` from inside the first one; the system recedes the parent.
struct CYSheetStack<Root: View>: View {
    private let detents: [CYSheetDetent]
    private let root: Root

    init(detents: [CYSheetDetent] = [.half, .full], @ViewBuilder root: () -> Root) {
        self.detents = detents
        self.root = root()
    }

    var body: some View {
        NavigationStack {
            root
                .navigationBarTitleDisplayMode(.inline)
        }
        .presentationDetents(Set(detents.map(\.presentationDetent)))
        .cyNativeSheetSurface()
        .roleThemedPresentation()
    }
}

// MARK: - Action list (confirmationDialog / Menu)

extension View {
    /// Action list: the native `confirmationDialog`. Destructive items (删除 / 移出 / 退出 / 注销 / 撤回 / 拉黑 …)
    /// take `role: .destructive`; the system draws them red and adds Cancel.
    func cyOptionDialog<ID: Hashable>(
        _ title: String,
        isPresented: Binding<Bool>,
        items: [CYOptionSheetItem<ID>],
        onSelect: @escaping (ID) -> Void
    ) -> some View {
        confirmationDialog(Text(verbatim: title), isPresented: isPresented, titleVisibility: .visible) {
            ForEach(items) { item in
                Button(role: item.isDanger ? .destructive : nil) {
                    onSelect(item.id)
                } label: {
                    Text(verbatim: item.title)
                }
            }
        }
    }
}

/// Action list anchored to a control: the native `Menu`, with icons and destructive roles.
struct CYOptionMenu<ID: Hashable, MenuLabel: View>: View {
    private let items: [CYOptionSheetItem<ID>]
    private let onSelect: (ID) -> Void
    private let label: MenuLabel

    init(items: [CYOptionSheetItem<ID>], onSelect: @escaping (ID) -> Void, @ViewBuilder label: () -> MenuLabel) {
        self.items = items
        self.onSelect = onSelect
        self.label = label()
    }

    var body: some View {
        Menu {
            ForEach(items) { item in
                Button(role: item.isDanger ? .destructive : nil) {
                    onSelect(item.id)
                } label: {
                    row(item)
                }
            }
        } label: {
            label
        }
    }

    @ViewBuilder
    private func row(_ item: CYOptionSheetItem<ID>) -> some View {
        if let systemImage = item.systemImage {
            Label {
                Text(verbatim: item.title)
            } icon: {
                Image(systemName: systemImage)
            }
        } else {
            Text(verbatim: item.title)
        }
    }
}

// MARK: - Card → detail zoom

extension View {
    /// Marks the card a detail zooms out of (`matchedTransitionSource`, iOS 18+; plain push before and under
    /// Reduce Motion). Pair with `cyZoomDestination` on the same id and namespace.
    func cyZoomSource<ID: Hashable>(_ id: ID, in namespace: Namespace.ID) -> some View {
        cyHeroSource(id, in: namespace, cornerRadius: CYDS.Radius.card)
    }

    /// Apply to the pushed detail's root: `.navigationTransition(.zoom(sourceID:in:))`.
    func cyZoomDestination<ID: Hashable>(_ id: ID, in namespace: Namespace.ID) -> some View {
        cyHeroDestination(id, in: namespace)
    }
}

// MARK: - V17 Apple-Native 3-Tier Glass Popup & Sheet System

/// Translucent frosted Liquid Glass floating modal card (tier 1):
/// `.ultraThinMaterial` + dark translucent tint + crisp white hairline specular rim + `CYDS.Radius.card`.
/// Follows Apple native dismissal conventions with no `✕` close button.
struct CYGlassSheetCard<Content: View, Footer: View>: View {
    private let title: String?
    private let subtitle: String?
    private let content: Content
    private let footer: Footer

    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    init(
        title: String? = nil,
        subtitle: String? = nil,
        @ViewBuilder content: () -> Content,
        @ViewBuilder footer: () -> Footer
    ) {
        self.title = title
        self.subtitle = subtitle
        self.content = content()
        self.footer = footer()
    }

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous)
        return VStack(alignment: .leading, spacing: CYDS.Space.x4) {
            headerView
            content
                .frame(maxWidth: .infinity, alignment: .leading)
            footerView
        }
        .padding(CYDS.Space.x5)
        .foregroundStyle(CYDS.Tone.text)
        .tint(CYDS.Tone.accent)
        .background { glassBackground(in: shape) }
        .overlay { specularRim(in: shape) }
        .clipShape(shape)
        .shadow(color: CYDS.Tone.scrim.opacity(0.55), radius: 24, x: 0, y: 12)
        .environment(\.colorScheme, .dark)
    }

    @ViewBuilder
    private var headerView: some View {
        if title != nil || subtitle != nil {
            VStack(alignment: .leading, spacing: CYDS.Space.x1) {
                if let title {
                    Text(verbatim: title)
                        .cyText(CYDS.TypeRole.sheetTitle)
                        .foregroundStyle(CYDS.Tone.text)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityAddTraits(.isHeader)
                }
                if let subtitle {
                    Text(verbatim: subtitle)
                        .cyText(CYDS.TypeRole.callout)
                        .foregroundStyle(CYDS.Tone.text2)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    @ViewBuilder
    private var footerView: some View {
        if Footer.self != EmptyView.self {
            footer
        }
    }

    @ViewBuilder
    private func glassBackground(in shape: RoundedRectangle) -> some View {
        if reduceTransparency {
            shape.fill(CYDS.Tone.card)
        } else {
            ZStack {
                shape.fill(.ultraThinMaterial)
                shape.fill(CYDS.Tone.bg.opacity(0.42))
            }
        }
    }

    private func specularRim(in shape: RoundedRectangle) -> some View {
        let rimGradient = LinearGradient(
            stops: [
                .init(color: CYDS.Tone.text.opacity(0.32), location: 0.0),
                .init(color: CYDS.Tone.text.opacity(0.08), location: 0.45),
                .init(color: CYDS.Tone.text.opacity(0.18), location: 1.0)
            ],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
        return shape
            .strokeBorder(rimGradient, lineWidth: CYDS.Size.hairline * 2)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}

extension CYGlassSheetCard where Footer == EmptyView {
    init(
        title: String? = nil,
        subtitle: String? = nil,
        @ViewBuilder content: () -> Content
    ) {
        self.init(title: title, subtitle: subtitle, content: content, footer: { EmptyView() })
    }
}

// MARK: - Layered native glass sheet (tier 2)

extension View {
    /// Apple-native stacked layered `.sheet` (tier 2): translucent `.ultraThinMaterial` background,
    /// `CYDS.Radius.sheet` corners, visible drag indicator, and native iOS card-behind-card depth stacking
    /// when another `.cyLayeredSheet` is presented from within.
    func cyLayeredSheet<SheetContent: View>(
        isPresented: Binding<Bool>,
        detents: Set<PresentationDetent> = [.medium, .large],
        onDismiss: (() -> Void)? = nil,
        @ViewBuilder content: @escaping () -> SheetContent
    ) -> some View {
        modifier(
            CYLayeredSheetModifier(
                isPresented: isPresented,
                detents: detents,
                onDismiss: onDismiss,
                sheetContent: content
            )
        )
    }
}

private struct CYLayeredSheetModifier<SheetContent: View>: ViewModifier {
    @Binding var isPresented: Bool
    let detents: Set<PresentationDetent>
    let onDismiss: (() -> Void)?
    let sheetContent: () -> SheetContent

    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    func body(content: Content) -> some View {
        content
            .cyHaptic(.impactLight, trigger: isPresented, where: CYHapticTransition.turnedOn)
            .sheet(isPresented: $isPresented, onDismiss: onDismiss) {
                sheetBody
            }
    }

    @ViewBuilder
    private var sheetBody: some View {
        let base = sheetContent()
            .foregroundStyle(CYDS.Tone.text)
            .tint(CYDS.Tone.accent)
            .presentationDetents(detents)
            .presentationCornerRadius(CYDS.Radius.sheet)
            .presentationDragIndicator(.visible)
            .roleThemedPresentation()
        if reduceTransparency {
            base.presentationBackground(CYDS.Tone.card)
        } else {
            base.presentationBackground(.ultraThinMaterial)
        }
    }
}

// MARK: - Full-screen glass cover (tier 3)

extension View {
    /// Apple-native `.fullScreenCover` (tier 3) with frosted translucent dark glass backdrop
    /// and smooth drag-down / native dismissal (no `✕` close button).
    func cyFullScreenGlassCover<CoverContent: View>(
        isPresented: Binding<Bool>,
        onDismiss: (() -> Void)? = nil,
        @ViewBuilder content: @escaping () -> CoverContent
    ) -> some View {
        modifier(
            CYFullScreenGlassCoverModifier(
                isPresented: isPresented,
                onDismiss: onDismiss,
                coverContent: content
            )
        )
    }
}

private struct CYFullScreenGlassCoverModifier<CoverContent: View>: ViewModifier {
    @Binding var isPresented: Bool
    let onDismiss: (() -> Void)?
    let coverContent: () -> CoverContent

    func body(content: Content) -> some View {
        content
            .cyHaptic(.impactLight, trigger: isPresented, where: CYHapticTransition.turnedOn)
            .fullScreenCover(isPresented: $isPresented, onDismiss: onDismiss) {
                CYFullScreenGlassCoverContainer(isPresented: $isPresented) {
                    coverContent()
                }
                .presentationBackground(.clear)
                .roleThemedPresentation()
            }
    }
}

private struct CYFullScreenGlassCoverContainer<CoverContent: View>: View {
    @Binding var isPresented: Bool
    let coverContent: () -> CoverContent

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @State private var dragOffset: CGFloat = 0

    private var dragProgress: CGFloat {
        min(max(dragOffset / 320, 0), 1)
    }

    var body: some View {
        ZStack(alignment: .top) {
            glassBackdrop
                .opacity(Double(1 - dragProgress * 0.45))
                .ignoresSafeArea()

            VStack(spacing: 0) {
                grabIndicator
                coverContent()
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            .offset(y: reduceMotion ? 0 : dragOffset)
            .scaleEffect(reduceMotion ? 1 : (1 - dragProgress * 0.05), anchor: .top)
        }
        .foregroundStyle(CYDS.Tone.text)
        .tint(CYDS.Tone.accent)
        .environment(\.colorScheme, .dark)
        .simultaneousGesture(dismissDragGesture)
        .accessibilityAction(.escape) {
            isPresented = false
        }
    }

    @ViewBuilder
    private var glassBackdrop: some View {
        if reduceTransparency {
            CYDS.Tone.bg
        } else {
            ZStack {
                Rectangle().fill(.ultraThinMaterial)
                CYDS.Tone.bg.opacity(0.55)
            }
        }
    }

    private var grabIndicator: some View {
        Capsule(style: .continuous)
            .fill(CYDS.Tone.text.opacity(0.32))
            .frame(width: CYDS.Size.grabWidth, height: CYDS.Size.grabHeight)
            .padding(.top, CYDS.Space.x2)
            .padding(.bottom, CYDS.Space.x2)
            .accessibilityHidden(true)
    }

    private var dismissDragGesture: some Gesture {
        DragGesture(minimumDistance: 12, coordinateSpace: .local)
            .onChanged { value in
                guard value.translation.height > 0,
                      abs(value.translation.height) > abs(value.translation.width) else {
                    return
                }
                dragOffset = value.translation.height
            }
            .onEnded { value in
                let shouldDismiss = value.translation.height > 120 || value.predictedEndTranslation.height > 260
                if shouldDismiss {
                    CYHaptics.impactLight.play()
                    isPresented = false
                    dragOffset = 0
                } else {
                    withAnimation(CYMotion.Token.smooth.resolved(reduceMotion: reduceMotion)) {
                        dragOffset = 0
                    }
                }
            }
    }
}

// MARK: - V18 Revolut iOS 26 Popup Archetypes

/// Revolut iOS 26 centered frosted dark glass confirm modal (`IMG_1686.PNG`):
/// 28 pt continuous-corner dark frosted glass with subtle specular white hairline rim
/// (`CYDS.Tone.text.opacity(0.16)`), centered bold title + gray body, and vertically stacked
/// dual 52 pt full-width capsules (pure-white primary with in-place `isBusy` spinner + raised
/// dark-gray secondary, 10 pt gap). No `✕` close button.
struct CYRevolutConfirmModal: View {
    let title: String
    let message: String?
    let primaryTitle: String
    let secondaryTitle: String
    let isBusy: Bool
    let onPrimary: () -> Void
    let onSecondary: () -> Void

    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    init(
        title: String,
        message: String? = nil,
        primaryTitle: String,
        secondaryTitle: String,
        isBusy: Bool = false,
        onPrimary: @escaping () -> Void,
        onSecondary: @escaping () -> Void
    ) {
        self.title = title
        self.message = message
        self.primaryTitle = primaryTitle
        self.secondaryTitle = secondaryTitle
        self.isBusy = isBusy
        self.onPrimary = onPrimary
        self.onSecondary = onSecondary
    }

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 28, style: .continuous)
        return VStack(spacing: CYDS.Space.x5) {
            copyBlock
            actionStack
        }
        .padding(.horizontal, CYDS.Space.x5)
        .padding(.top, CYDS.Space.x6)
        .padding(.bottom, CYDS.Space.x5)
        .frame(maxWidth: CYDS.Size.modalMaxWidth)
        .foregroundStyle(CYDS.Tone.text)
        .tint(CYDS.Tone.accent)
        .background { modalBackground(in: shape) }
        .overlay {
            shape
                .strokeBorder(CYDS.Tone.text.opacity(0.16), lineWidth: CYDS.Size.hairline * 2)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
        }
        .clipShape(shape)
        .environment(\.colorScheme, .dark)
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(.isModal)
    }

    private var copyBlock: some View {
        VStack(spacing: CYDS.Space.x2) {
            Text(verbatim: title)
                .cyText(CYDS.TypeRole.sheetTitle)
                .foregroundStyle(CYDS.Tone.text)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
            if let message, !message.isEmpty {
                Text(verbatim: message)
                    .cyText(CYDS.TypeRole.callout)
                    .foregroundStyle(CYDS.Tone.text2)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity)
    }

    private var actionStack: some View {
        VStack(spacing: 10) {
            Button {
                CYHaptics.impactMedium.play()
                onPrimary()
            } label: {
                Text(verbatim: primaryTitle)
            }
            .buttonStyle(CYDSButtonStyle(kind: .primary, size: .l, fullWidth: true, isLoading: isBusy))
            .disabled(isBusy)

            Button {
                CYHaptics.selection.play()
                onSecondary()
            } label: {
                Text(verbatim: secondaryTitle)
            }
            .buttonStyle(CYDSButtonStyle(kind: .secondary, size: .l, fullWidth: true))
            .disabled(isBusy)
        }
    }

    @ViewBuilder
    private func modalBackground(in shape: RoundedRectangle) -> some View {
        if reduceTransparency {
            shape.fill(CYDS.Tone.card)
        } else {
            ZStack {
                shape.fill(.ultraThinMaterial)
                shape.fill(CYDS.Tone.card.opacity(0.62))
            }
        }
    }
}

extension View {
    /// Presents `CYRevolutConfirmModal` centered over a dark dimmed scrim.
    func cyRevolutConfirmModal(
        isPresented: Binding<Bool>,
        title: String,
        message: String? = nil,
        primaryTitle: String,
        secondaryTitle: String,
        isBusy: Bool = false,
        onPrimary: @escaping () -> Void,
        onSecondary: (() -> Void)? = nil
    ) -> some View {
        modifier(
            CYRevolutConfirmModalModifier(
                isPresented: isPresented,
                title: title,
                message: message,
                primaryTitle: primaryTitle,
                secondaryTitle: secondaryTitle,
                isBusy: isBusy,
                onPrimary: onPrimary,
                onSecondary: onSecondary
            )
        )
    }
}

private struct CYRevolutConfirmModalModifier: ViewModifier {
    @Binding var isPresented: Bool
    let title: String
    let message: String?
    let primaryTitle: String
    let secondaryTitle: String
    let isBusy: Bool
    let onPrimary: () -> Void
    let onSecondary: (() -> Void)?

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content
            .overlay {
                if isPresented {
                    ZStack {
                        CYDS.Tone.scrim
                            .ignoresSafeArea()
                            .onTapGesture { dismissIfIdle() }
                            .accessibilityHidden(true)

                        CYRevolutConfirmModal(
                            title: title,
                            message: message,
                            primaryTitle: primaryTitle,
                            secondaryTitle: secondaryTitle,
                            isBusy: isBusy,
                            onPrimary: onPrimary,
                            onSecondary: handleSecondary
                        )
                        .padding(.horizontal, CYDS.Space.x6)
                        .transition(modalTransition)
                        .accessibilityAction(.escape) { dismissIfIdle() }
                    }
                }
            }
            .cyHaptic(.impactLight, trigger: isPresented, where: CYHapticTransition.turnedOn)
            .animation(animation, value: isPresented)
    }

    private var modalTransition: AnyTransition {
        reduceMotion
            ? .opacity
            : .opacity.combined(with: .scale(scale: 0.94))
    }

    private var animation: Animation? {
        let token: CYMotion.Token = isPresented ? .enter : .exit
        return token.resolved(reduceMotion: reduceMotion)
    }

    private func handleSecondary() {
        if let onSecondary {
            onSecondary()
        } else {
            isPresented = false
        }
    }

    private func dismissIfIdle() {
        guard !isBusy else { return }
        isPresented = false
    }
}

/// Revolut iOS 26 12 pt-inset floating 4-corner rounded explanation card (`IMG_1711.PNG`):
/// `CYDS.Radius.floatingSheet` (32 pt) `#1C1C1E` card resting above a dark dimmed scrim,
/// with centered bold title, centered gray body, optional blue action link (no underline),
/// and full-width 52 pt solid pure-white `"知道了"` / custom primary capsule. No `✕` close button.
struct CYRevolutBottomInfoCard: View {
    let title: String
    let message: String
    let linkTitle: String?
    let onLink: (() -> Void)?
    let confirmTitle: String
    let onConfirm: () -> Void

    init(
        title: String,
        message: String,
        linkTitle: String? = nil,
        onLink: (() -> Void)? = nil,
        confirmTitle: String = cyDSDefaultCopy("cy.ds.gotIt", "Got it"),
        onConfirm: @escaping () -> Void
    ) {
        self.title = title
        self.message = message
        self.linkTitle = linkTitle
        self.onLink = onLink
        self.confirmTitle = confirmTitle
        self.onConfirm = onConfirm
    }

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: CYDS.Radius.floatingSheet, style: .continuous)
        return VStack(spacing: CYDS.Space.x4) {
            copyBlock
            if let linkTitle, !linkTitle.isEmpty, let onLink {
                Button {
                    CYHaptics.selection.play()
                    onLink()
                } label: {
                    Text(verbatim: linkTitle)
                }
                .buttonStyle(CYDSButtonStyle(kind: .text, size: .l, fullWidth: false))
            }
            Button {
                CYHaptics.impactLight.play()
                onConfirm()
            } label: {
                Text(verbatim: confirmTitle)
            }
            .buttonStyle(CYDSButtonStyle(kind: .primary, size: .l, fullWidth: true))
            .padding(.top, CYDS.Space.x1)
        }
        .padding(.horizontal, CYDS.Space.x5)
        .padding(.top, CYDS.Space.x6)
        .padding(.bottom, CYDS.Space.x5)
        .frame(maxWidth: .infinity)
        .foregroundStyle(CYDS.Tone.text)
        .tint(CYDS.Tone.accent)
        .background(CYDS.Tone.card, in: shape)
        .overlay {
            shape
                .strokeBorder(CYDS.Tone.text.opacity(0.08), lineWidth: CYDS.Size.hairline)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
        }
        .clipShape(shape)
        .environment(\.colorScheme, .dark)
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(.isModal)
    }

    private var copyBlock: some View {
        VStack(spacing: CYDS.Space.x2) {
            Text(verbatim: title)
                .cyText(CYDS.TypeRole.sheetTitle)
                .foregroundStyle(CYDS.Tone.text)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
            Text(verbatim: message)
                .cyText(CYDS.TypeRole.callout)
                .foregroundStyle(CYDS.Tone.text2)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity)
    }
}

extension View {
    /// Presents `CYRevolutBottomInfoCard` floating 12 pt inset from the screen edges over a dark dimmed scrim.
    func cyRevolutBottomInfoCard(
        isPresented: Binding<Bool>,
        title: String,
        message: String,
        linkTitle: String? = nil,
        onLink: (() -> Void)? = nil,
        confirmTitle: String = cyDSDefaultCopy("cy.ds.gotIt", "Got it"),
        onConfirm: (() -> Void)? = nil
    ) -> some View {
        modifier(
            CYRevolutBottomInfoCardModifier(
                isPresented: isPresented,
                title: title,
                message: message,
                linkTitle: linkTitle,
                onLink: onLink,
                confirmTitle: confirmTitle,
                onConfirm: onConfirm
            )
        )
    }
}

private struct CYRevolutBottomInfoCardModifier: ViewModifier {
    @Binding var isPresented: Bool
    let title: String
    let message: String
    let linkTitle: String?
    let onLink: (() -> Void)?
    let confirmTitle: String
    let onConfirm: (() -> Void)?

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content
            .overlay {
                if isPresented {
                    ZStack(alignment: .bottom) {
                        CYDS.Tone.scrim
                            .ignoresSafeArea()
                            .onTapGesture { isPresented = false }
                            .accessibilityHidden(true)

                        CYRevolutBottomInfoCard(
                            title: title,
                            message: message,
                            linkTitle: linkTitle,
                            onLink: onLink,
                            confirmTitle: confirmTitle,
                            onConfirm: handleConfirm
                        )
                        .padding(.horizontal, CYDS.Space.x3)
                        .padding(.bottom, CYDS.Space.x3)
                        .gesture(swipeDownDismissGesture)
                        .transition(cardTransition)
                        .accessibilityAction(.escape) { isPresented = false }
                    }
                }
            }
            .cyHaptic(.impactLight, trigger: isPresented, where: CYHapticTransition.turnedOn)
            .animation(animation, value: isPresented)
    }

    private var cardTransition: AnyTransition {
        reduceMotion
            ? .opacity
            : .move(edge: .bottom).combined(with: .opacity)
    }

    private var animation: Animation? {
        let token: CYMotion.Token = isPresented ? .smooth : .exit
        return token.resolved(reduceMotion: reduceMotion)
    }

    private var swipeDownDismissGesture: some Gesture {
        DragGesture(minimumDistance: 12)
            .onEnded { value in
                if value.translation.height > 44 {
                    isPresented = false
                }
            }
    }

    private func handleConfirm() {
        onConfirm?()
        isPresented = false
    }
}
