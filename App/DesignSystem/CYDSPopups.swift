import SwiftUI

// G11 design system: pop-up surfaces, the bottom sheet (`CYSheet`) and the centred modal panel (`CYModalPanel`).
//
// Pop-up styles, one implementation each, named after the mini-program component:
//   cy-sheet         `CYSheet`  (peek / half / full or hug; grab bar, title + ✕, pinned footer buttons)
//   cy-modal         `CYModalPanel` (generic) and `CYModal` (confirm preset), centred, at most 60 % height
//   cy-option-sheet  `CYOptionSheet`
//   cy-toast         `CYToast` via `.cyToast(...)`
//   look pop-up      the same `CYSheet` / `CYModalPanel` inside `cyThemePlay(_:)`: STARDUST transparent jelly
//                    glass, PAPER paper, SURVIVAL plate, CYBER cut panel (`CYPopSurface`).

// MARK: - Pop-up surface

/// Background of a sheet or modal: the scheme card colour, or the look's own surface inside theme play.
struct CYPopSurface<S: InsettableShape>: View {
    let shape: S

    @Environment(\.cyThemeLook) private var look
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    var body: some View {
        let surface = CYDSSurface(look: look)
        return ZStack {
            fill(surface: surface)
            rim(surface: surface)
        }
        .accessibilityHidden(true)
    }

    @ViewBuilder
    private func fill(surface: CYDSSurface) -> some View {
        switch surface.popKind {
        case .plain:
            shape.fill(surface.card)
        case .stardustGlass:
            stardust(surface: surface)
        case .paper:
            paper(surface: surface)
        case .survivalPlate:
            plate(surface: surface)
        case .cyberPanel:
            shape.fill(popColor(surface))
        }
    }

    @ViewBuilder
    private func rim(surface: CYDSSurface) -> some View {
        switch surface.popKind {
        case .plain:
            EmptyView()
        case .stardustGlass:
            // Bright 1 pt rim.
            shape.strokeBorder(surface.text.opacity(0.34), lineWidth: 1)
        case .paper:
            shape.strokeBorder(surface.text.opacity(0.2), lineWidth: CYDS.Size.hairline)
        case .survivalPlate:
            shape.strokeBorder(surface.text.opacity(0.26), lineWidth: 1)
        case .cyberPanel:
            let neon = look?.colors.a.swiftUIColor ?? surface.accent
            // Neon line with a soft inner line instead of a glow shadow.
            ZStack {
                shape.strokeBorder(neon.opacity(0.35), lineWidth: 3)
                shape.strokeBorder(neon, lineWidth: 1)
            }
        }
    }

    private func popColor(_ surface: CYDSSurface) -> Color {
        look?.colors.pop.swiftUIColor ?? surface.card
    }

    /// STARDUST: almost fully transparent, light blur, one diagonal sheen; the scene and star field show through.
    @ViewBuilder
    private func stardust(surface: CYDSSurface) -> some View {
        if reduceTransparency {
            shape.fill(popColor(surface))
        } else {
            let ink = surface.text
            let accent = look?.colors.a.swiftUIColor ?? ink
            ZStack {
                shape.fill(.ultraThinMaterial).opacity(0.45)
                shape.fill(
                    LinearGradient(
                        stops: [
                            .init(color: ink.opacity(0.10), location: 0),
                            .init(color: ink.opacity(0.02), location: 0.4),
                            .init(color: accent.opacity(0.06), location: 1)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                // One diagonal sheen.
                shape.fill(
                    LinearGradient(
                        stops: [
                            .init(color: ink.opacity(0.26), location: 0),
                            .init(color: .clear, location: 0.22),
                            .init(color: .clear, location: 0.7),
                            .init(color: ink.opacity(0.12), location: 1)
                        ],
                        startPoint: UnitPoint(x: 0, y: 0.1),
                        endPoint: UnitPoint(x: 1, y: 0.9)
                    )
                )
            }
        }
    }

    /// PAPER: the look's pop colour with a fibre grain.
    private func paper(surface: CYDSSurface) -> some View {
        let ink = surface.text
        return shape.fill(popColor(surface))
            .overlay {
                Canvas { context, size in
                    var seed: UInt64 = 0x9E3779B9
                    for _ in 0..<160 {
                        seed = seed &* 6364136223846793005 &+ 1442695040888963407
                        let x = CGFloat(seed >> 40 & 0xFFFF) / 65535 * size.width
                        seed = seed &* 6364136223846793005 &+ 1442695040888963407
                        let y = CGFloat(seed >> 40 & 0xFFFF) / 65535 * size.height
                        let fibre = CGRect(x: x, y: y, width: 7, height: 0.5)
                        context.fill(Path(fibre), with: .color(ink.opacity(0.06)))
                    }
                }
                .clipShape(shape)
                .allowsHitTesting(false)
            }
    }

    /// SURVIVAL: weathered metal plate (ink-tinted ground, rust in two corners, darker foot).
    private func plate(surface: CYDSSurface) -> some View {
        let rust = CYRGB(hex: 0x8A4A22).swiftUIColor
        return ZStack {
            shape.fill(surface.bg)
            shape.fill(surface.text.opacity(0.09))
            shape.fill(RadialGradient(colors: [rust.opacity(0.4), .clear], center: .topTrailing, startRadius: 0, endRadius: 120))
            shape.fill(RadialGradient(colors: [rust.opacity(0.4), .clear], center: .bottomLeading, startRadius: 0, endRadius: 100))
            shape.fill(LinearGradient(colors: [.clear, Color.black.opacity(0.25)], startPoint: .center, endPoint: .bottom))
        }
    }
}

extension View {
    /// Draws the pop-up surface behind a floating panel (modal, in-play card) in the panel shape.
    func cyPopSurface() -> some View {
        modifier(CYPopSurfaceModifier())
    }
}

private struct CYPopSurfaceModifier: ViewModifier {
    @Environment(\.cyThemeLook) private var look

    func body(content: Content) -> some View {
        let shape = CYDSSurface(look: look).popShape
        return content
            .background { CYPopSurface(shape: shape) }
            .clipShape(shape)
    }
}

// MARK: - Close control

/// The ✕ of a sheet or modal header: a 32 pt raised circle in a 44 pt touch target.
struct CYPopCloseButton: View {
    let action: () -> Void
    @Environment(\.cyThemeLook) private var look

    var body: some View {
        let surface = CYDSSurface(look: look)
        return Button(action: action) {
            Image(systemName: "xmark")
                .cyText(.meta, weight: .bold)
                .foregroundStyle(surface.text)
                .frame(width: CYDS.Size.buttonS, height: CYDS.Size.buttonS)
                .background(look == nil ? surface.raised : surface.text.opacity(0.16), in: Circle())
                .frame(width: CYDS.Size.touch, height: CYDS.Size.touch)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text("action.close"))
    }
}

// MARK: - Bottom sheet (cy-sheet)

/// Bottom sheet content: grab bar, title + ✕, body, and the action buttons pinned at the bottom.
///
/// Use as the root of `.cySheet(isPresented:) { CYSheet(...) }`. With `detents` nil the sheet hugs its content;
/// pass `[.peek]`, `[.half, .full]` … only when the content changes height. Inside theme play the surface is the
/// look's (STARDUST transparent jelly glass, PAPER paper, SURVIVAL plate, CYBER panel).
struct CYSheet<Content: View, Footer: View>: View {
    private let title: LocalizedStringKey?
    private let verbatimTitle: String?
    private let detents: [CYSheetDetent]?
    private let onClose: (() -> Void)?
    private let content: Content
    private let footer: Footer

    @Environment(\.cyThemeLook) private var look
    @Environment(\.dismiss) private var dismiss
    @State private var hugHeight: CGFloat = 0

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
        self.onClose = onClose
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
        self.onClose = onClose
        self.content = content()
        self.footer = footer()
    }

    private var hugs: Bool { detents == nil }

    private var resolvedDetents: Set<PresentationDetent> {
        if let detents {
            return Set(detents.map(\.presentationDetent))
        }
        return hugHeight > 0 ? [.height(hugHeight)] : [.medium]
    }

    var body: some View {
        let surface = CYDSSurface(look: look)
        return layout(surface: surface)
            .foregroundStyle(surface.text)
            .tint(surface.accent)
            .presentationDetents(resolvedDetents)
            // The grab bar is drawn by the sheet so it takes the look's ink.
            .presentationDragIndicator(.hidden)
            .presentationCornerRadius(look?.cardRadius ?? CYDS.Radius.sheet)
            .presentationBackground { CYPopSurface(shape: Rectangle()) }
            .modifier(CYSheetSchemeScope(look: look))
    }

    @ViewBuilder
    private func layout(surface: CYDSSurface) -> some View {
        if hugs {
            VStack(spacing: 0) {
                header(surface: surface)
                content
                    .padding(.horizontal, CYDS.Space.pageX)
                footerBar
            }
            .fixedSize(horizontal: false, vertical: true)
            .background {
                GeometryReader { proxy in
                    Color.clear.preference(key: CYSheetHugHeightKey.self, value: proxy.size.height)
                }
            }
            .onPreferenceChange(CYSheetHugHeightKey.self) { height in
                hugHeight = height
            }
            .frame(maxHeight: .infinity, alignment: .top)
        } else {
            VStack(spacing: 0) {
                header(surface: surface)
                ScrollView {
                    content
                        .padding(.horizontal, CYDS.Space.pageX)
                        .frame(maxWidth: .infinity, alignment: .topLeading)
                }
                .scrollBounceBehavior(.basedOnSize)
                footerBar
            }
        }
    }

    private func header(surface: CYDSSurface) -> some View {
        VStack(spacing: 0) {
            Capsule()
                .fill(surface.text.opacity(0.3))
                .frame(width: CYDS.Size.grabWidth, height: CYDS.Size.grabHeight)
                .padding(.top, CYDS.Space.x2)
                .padding(.bottom, CYDS.Space.x1)
                .accessibilityHidden(true)
            HStack(alignment: .center, spacing: CYDS.Space.x3) {
                titleText
                    .cyText(CYDS.TypeRole.sheetTitle)
                    .cyLookTitle()
                    .lineLimit(2)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .accessibilityAddTraits(.isHeader)
                CYPopCloseButton(action: close)
            }
            .padding(.leading, CYDS.Space.pageX)
            .padding(.trailing, CYDS.Space.x2)
            .padding(.bottom, CYDS.Space.x2)
        }
    }

    @ViewBuilder
    private var titleText: some View {
        if let verbatimTitle {
            Text(verbatim: verbatimTitle)
        } else if let title {
            Text(title)
        } else {
            Text(verbatim: "")
                .accessibilityHidden(true)
        }
    }

    /// Buttons pinned at the bottom of the sheet (M size, stacked or side by side by the caller).
    @ViewBuilder
    private var footerBar: some View {
        if Footer.self != EmptyView.self {
            footer
                .padding(.horizontal, CYDS.Space.pageX)
                .padding(.top, CYDS.Space.x3)
                .padding(.bottom, CYDS.Space.x2)
        }
    }

    private func close() {
        if let onClose {
            onClose()
        } else {
            dismiss()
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

private struct CYSheetHugHeightKey: PreferenceKey {
    static let defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {
        value = max(value, nextValue())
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

/// The look pop-up surface for a sheet root that keeps its own layout (a `List`, a `NavigationStack` drill-down,
/// the persistent station panel over the play map). Inside theme play the sheet takes the look's surface
/// (STARDUST transparent jelly glass, PAPER paper, SURVIVAL plate, CYBER panel), ink, corner radius and scheme;
/// outside theme play the sheet is left as it is (`material` keeps the map panel's regular material).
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
                .presentationCornerRadius(look.cardRadius)
                .presentationBackground { CYPopSurface(shape: Rectangle()) }
                .environment(\.colorScheme, look.colorScheme)
        } else if material {
            content.presentationBackground(.regularMaterial)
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
/// height and 320 pt wide. Present with `.cyModal(isPresented:onDismiss:) { CYModalPanel(...) }`.
/// `CYModal` is the confirm preset of the same pop-up.
struct CYModalPanel<Content: View, Footer: View>: View {
    private let title: LocalizedStringKey?
    private let verbatimTitle: String?
    private let onClose: (() -> Void)?
    private let content: Content
    private let footer: Footer

    @Environment(\.cyThemeLook) private var look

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
            ViewThatFits(in: .vertical) {
                bodyContent
                ScrollView { bodyContent }
            }
            footer
                .padding(.horizontal, CYDS.Space.x5)
                .padding(.top, CYDS.Space.x3)
                .padding(.bottom, CYDS.Space.x5)
        }
        .foregroundStyle(surface.text)
        .tint(surface.accent)
        .frame(maxWidth: CYDS.Size.modalMaxWidth)
        .cyPopSurface()
    }

    private var bodyContent: some View {
        content
            .padding(.horizontal, CYDS.Space.x5)
            .padding(.top, CYDS.Space.x3)
            .frame(maxWidth: .infinity, alignment: .leading)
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
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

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

    /// look.js: the STARDUST mask is lighter so the scene shows through the glass.
    private var scrim: Color {
        look?.style == .stardust ? Color.black.opacity(0.18) : CYDS.Tone.scrim
    }

    private var animation: Animation? {
        let timing = CYDS.Motion.modal
        if isPresented {
            return CYDS.Motion.enter(timing.enter, reduceMotion: reduceMotion)
        }
        return CYDS.Motion.exit(timing.exit, reduceMotion: reduceMotion)
    }
}
