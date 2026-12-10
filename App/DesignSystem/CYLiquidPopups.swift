import SwiftUI

// Liquid Dark pop-ups (design system v3 §11, docs/cloud-1209/std-refs.md §Components 7–9).
//   7. CYFloatingDialog  — tier 1 glass float card, centred, over a blurred and dimmed page
//   8. CYInsetSheet      — tier 2 compact: a floating sheet 16 pt from the sides and the bottom, grabber, one primary
//   9. CYSearchSheet     — full-height search picker: search pill + ✕ circle, results in one grouped card
// Dialogs and inset sheets are overlays on the view they are attached to: attach them at the screen root (outside
// a NavigationStack) so the backdrop covers the whole page. They present nothing natively, so they never collide
// with another sheet.

// MARK: - Shared overlay

private enum CYLiquidOverlayStyle {
    case dialog
    case sheet
}

/// Scale + blur + fade: the dialog and sheet entrance (`CYDS.Liquid.entranceScale` / `entranceBlur`).
private struct CYLiquidEntrance: ViewModifier {
    let scale: CGFloat
    let blur: CGFloat
    let opacity: Double

    func body(content: Content) -> some View {
        content
            .scaleEffect(scale)
            .blur(radius: blur)
            .opacity(opacity)
    }
}

private struct CYLiquidOverlay<Panel: View>: ViewModifier {
    @Binding var isPresented: Bool
    let style: CYLiquidOverlayStyle
    let dismissible: Bool
    let panel: () -> Panel

    @QuestifyReduceMotion private var reduceMotion
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @State private var drag: CGFloat = 0

    func body(content: Content) -> some View {
        content
            .overlay {
                ZStack(alignment: style == .dialog ? .center : .bottom) {
                    if isPresented {
                        backdrop
                            .transition(.opacity)
                        placedPanel
                            .transition(panelTransition)
                            .zIndex(1)
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .ignoresSafeArea(.container, edges: style == .sheet ? .bottom : [])
                .animation(isPresented ? entrance : CYMotion.token(.exit, reduceMotion: reduceMotion), value: isPresented)
            }
            .onChange(of: isPresented) { _, presented in
                if presented { drag = 0 }
            }
            .cyHaptic(.impactLight, trigger: isPresented, where: CYHapticTransition.turnedOn)
    }

    private var entrance: Animation {
        reduceMotion ? CYMotion.fade : CYMotion.Strength.soft.animation
    }

    private var panelTransition: AnyTransition {
        if reduceMotion { return .opacity }
        switch style {
        case .dialog:
            return .modifier(
                active: CYLiquidEntrance(scale: CYDS.Liquid.entranceScale, blur: CYDS.Liquid.entranceBlur, opacity: 0),
                identity: CYLiquidEntrance(scale: 1, blur: 0, opacity: 1)
            )
        case .sheet:
            return .move(edge: .bottom).combined(with: .opacity)
        }
    }

    private var backdrop: some View {
        ZStack {
            // The dialog blurs the page behind it; the inset sheet only dims it (`1711`).
            if style == .dialog && !reduceTransparency {
                Rectangle().fill(.ultraThinMaterial)
            }
            CYDS.Tone.bg.opacity(CYDS.Liquid.dim)
        }
        .ignoresSafeArea()
        .contentShape(Rectangle())
        .onTapGesture(perform: dismiss)
        .accessibilityHidden(true)
    }

    @ViewBuilder
    private var placedPanel: some View {
        switch style {
        case .dialog:
            panel()
                .frame(maxWidth: 440)
                .padding(.horizontal, CYDS.Liquid.dialogInset)
                .accessibilityElement(children: .contain)
                .accessibilityAddTraits(.isModal)
                .accessibilityAction(.escape, dismiss)
        case .sheet:
            panel()
                .frame(maxWidth: 560)
                .padding(.horizontal, CYDS.Liquid.sheetInset)
                .padding(.bottom, CYDS.Liquid.sheetInset)
                .offset(y: reduceMotion ? 0 : max(drag, 0))
                .gesture(sheetDrag)
                .accessibilityElement(children: .contain)
                .accessibilityAddTraits(.isModal)
                .accessibilityAction(.escape, dismiss)
        }
    }

    private var sheetDrag: some Gesture {
        DragGesture(minimumDistance: 12)
            .onChanged { value in
                guard dismissible else { return }
                drag = value.translation.height > 0 ? value.translation.height : value.translation.height * 0.15
            }
            .onEnded { value in
                guard dismissible else { return }
                if value.translation.height > 110 || value.predictedEndTranslation.height > 240 {
                    isPresented = false
                } else {
                    withAnimation(CYMotion.handoff(relativeVelocity: 0)) { drag = 0 }
                }
            }
    }

    private func dismiss() {
        guard dismissible else { return }
        isPresented = false
    }
}

extension View {
    /// Presents a tier-1 floating dialog (usually a `CYFloatingDialog`) centred over a blurred, dimmed page. It
    /// springs in from scale 0.92 + blur and leaves without overshoot. Tapping the backdrop or the VoiceOver escape
    /// gesture closes it when `dismissible`.
    func cyFloatingDialog<Dialog: View>(
        isPresented: Binding<Bool>,
        dismissible: Bool = true,
        @ViewBuilder content: @escaping () -> Dialog
    ) -> some View {
        modifier(CYLiquidOverlay(isPresented: isPresented, style: .dialog, dismissible: dismissible, panel: content))
    }

    /// Presents a tier-2 compact inset sheet (usually a `CYInsetSheet`) 16 pt from the sides and the bottom, over a
    /// page dimmed to 45 %. Drag down, tap the backdrop or the VoiceOver escape gesture closes it when `dismissible`.
    func cyInsetSheet<Sheet: View>(
        isPresented: Binding<Bool>,
        dismissible: Bool = true,
        @ViewBuilder content: @escaping () -> Sheet
    ) -> some View {
        modifier(CYLiquidOverlay(isPresented: isPresented, style: .sheet, dismissible: dismissible, panel: content))
    }
}

/// The glass a Liquid pop-up is drawn on: dark material under a card tint, a white 8 % rim. Solid card under
/// Reduce Transparency.
private struct CYLiquidGlass: ViewModifier {
    let radius: CGFloat

    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @CYLiquidInkReader private var ink

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        return content
            .background {
                if reduceTransparency {
                    shape.fill(ink.card)
                } else {
                    ZStack {
                        shape.fill(.ultraThinMaterial)
                        shape.fill(ink.card.opacity(0.78))
                    }
                }
            }
            .clipShape(shape)
            .overlay {
                shape
                    .strokeBorder(CYDS.Liquid.stroke, lineWidth: CYDS.Size.hairline)
                    .allowsHitTesting(false)
            }
    }
}

// MARK: - 7. CYFloatingDialog

/// The tier-1 floating dialog (Revolut "Confirm your number"): radius 36 dark glass; centred symbol, 22 pt semibold
/// title and 13 pt grey body; a full-width white primary over a grey secondary. Present it with
/// `.cyFloatingDialog(isPresented:)`.
struct CYFloatingDialog: View {
    private let systemImage: String?
    private let title: Text
    private let message: Text?
    private let primaryTitle: Text
    private let secondaryTitle: Text?
    private let isBusy: Bool
    private let destructive: Bool
    private let onPrimary: () -> Void
    private let onSecondary: (() -> Void)?

    @CYLiquidInkReader private var ink

    init(
        systemImage: String? = nil,
        title: LocalizedStringKey,
        message: LocalizedStringKey? = nil,
        primaryTitle: LocalizedStringKey,
        secondaryTitle: LocalizedStringKey? = nil,
        isBusy: Bool = false,
        destructive: Bool = false,
        onPrimary: @escaping () -> Void,
        onSecondary: (() -> Void)? = nil
    ) {
        self.systemImage = systemImage
        self.title = Text(title)
        self.message = message.map { Text($0) }
        self.primaryTitle = Text(primaryTitle)
        self.secondaryTitle = secondaryTitle.map { Text($0) }
        self.isBusy = isBusy
        self.destructive = destructive
        self.onPrimary = onPrimary
        self.onSecondary = onSecondary
    }

    /// Already-resolved copy (`appLocalized` strings, server text).
    init(
        systemImage: String? = nil,
        verbatimTitle: String,
        verbatimMessage: String? = nil,
        verbatimPrimary: String,
        verbatimSecondary: String? = nil,
        isBusy: Bool = false,
        destructive: Bool = false,
        onPrimary: @escaping () -> Void,
        onSecondary: (() -> Void)? = nil
    ) {
        self.systemImage = systemImage
        self.title = Text(verbatim: verbatimTitle)
        self.message = verbatimMessage.flatMap { $0.isEmpty ? nil : Text(verbatim: $0) }
        self.primaryTitle = Text(verbatim: verbatimPrimary)
        self.secondaryTitle = verbatimSecondary.map { Text(verbatim: $0) }
        self.isBusy = isBusy
        self.destructive = destructive
        self.onPrimary = onPrimary
        self.onSecondary = onSecondary
    }

    var body: some View {
        VStack(spacing: CYDS.Space.x5) {
            VStack(spacing: CYDS.Space.x2) {
                if let systemImage {
                    Image(systemName: systemImage)
                        .cyText(.sectionTitle, weight: .medium)
                        .foregroundStyle(ink.text)
                        .frame(width: 56, height: 56)
                        .background(CYDS.Liquid.iconCircle, in: Circle())
                        .padding(.bottom, CYDS.Space.x1)
                        .accessibilityHidden(true)
                }
                title
                    .cyText(.sheetTitle, weight: .semibold)
                    .foregroundStyle(ink.text)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
                if let message {
                    message
                        .cyText(.meta)
                        .foregroundStyle(ink.text2)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .frame(maxWidth: .infinity)
            VStack(spacing: CYDS.Space.x2 + 2) {
                Button {
                    guard !isBusy else { return }
                    onPrimary()
                } label: {
                    primaryTitle
                }
                .buttonStyle(.cyLiquid(.primary, isLoading: isBusy))
                if let secondaryTitle {
                    Button {
                        guard !isBusy else { return }
                        onSecondary?()
                    } label: {
                        secondaryTitle
                    }
                    .buttonStyle(.cyLiquid(destructive ? .destructive : .raised))
                    .disabled(isBusy)
                }
            }
        }
        .padding(.horizontal, CYDS.Space.x5)
        .padding(.top, CYDS.Space.x6 + CYDS.Space.x1)
        .padding(.bottom, CYDS.Space.x5)
        .frame(maxWidth: .infinity)
        .modifier(CYLiquidGlass(radius: CYDS.Liquid.dialogRadius))
        .environment(\.colorScheme, .dark)
    }
}

// MARK: - 8. CYInsetSheet

/// The tier-2 compact inset sheet (`1711`): radius 40, grabber, centred bold title, grey body with inline links, an
/// optional body view, and one white primary ("Got it"). Present it with `.cyInsetSheet(isPresented:)`.
struct CYInsetSheet<Content: View>: View {
    private let title: Text?
    private let message: Text?
    private let primaryTitle: Text?
    private let onPrimary: () -> Void
    private let onLink: ((URL) -> Void)?
    private let content: Content

    @CYLiquidInkReader private var ink

    init(
        _ title: LocalizedStringKey? = nil,
        message: LocalizedStringKey? = nil,
        primaryTitle: LocalizedStringKey? = "liquid.action.gotIt",
        onLink: ((URL) -> Void)? = nil,
        onPrimary: @escaping () -> Void,
        @ViewBuilder content: () -> Content
    ) {
        self.title = title.map { Text($0) }
        self.message = message.map { Text($0) }
        self.primaryTitle = primaryTitle.map { Text($0) }
        self.onPrimary = onPrimary
        self.onLink = onLink
        self.content = content()
    }

    init(
        verbatimTitle: String?,
        verbatimMessage: String? = nil,
        verbatimPrimary: String?,
        onLink: ((URL) -> Void)? = nil,
        onPrimary: @escaping () -> Void,
        @ViewBuilder content: () -> Content
    ) {
        self.title = verbatimTitle.map { Text(verbatim: $0) }
        self.message = verbatimMessage.flatMap { value -> Text? in
            guard !value.isEmpty else { return nil }
            if let attributed = try? AttributedString(markdown: value) { return Text(attributed) }
            return Text(verbatim: value)
        }
        self.primaryTitle = verbatimPrimary.map { Text(verbatim: $0) }
        self.onPrimary = onPrimary
        self.onLink = onLink
        self.content = content()
    }

    var body: some View {
        VStack(spacing: CYDS.Space.x4) {
            Capsule(style: .continuous)
                .fill(ink.text.opacity(0.3))
                .frame(width: CYDS.Size.grabWidth, height: CYDS.Size.grabHeight)
                .accessibilityHidden(true)
            if let title {
                title
                    .cyText(.sectionTitle, weight: .bold)
                    .foregroundStyle(ink.text)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
            }
            if let message {
                message
                    .cyText(.meta)
                    .foregroundStyle(ink.text2)
                    .tint(CYDS.Liquid.inlineLink)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
            content
            if let primaryTitle {
                Button(action: onPrimary) { primaryTitle }
                    .buttonStyle(.cyLiquid(.primary))
                    .padding(.top, CYDS.Space.x2)
            }
        }
        .padding(.horizontal, CYDS.Space.x5)
        .padding(.top, CYDS.Space.x2)
        .padding(.bottom, CYDS.Space.x5)
        .frame(maxWidth: .infinity)
        .modifier(CYLiquidGlass(radius: CYDS.Liquid.insetSheetRadius))
        .environment(\.colorScheme, .dark)
        .environment(\.openURL, OpenURLAction { url in
            guard let onLink else { return .systemAction }
            onLink(url)
            return .handled
        })
    }
}

extension CYInsetSheet where Content == EmptyView {
    init(
        _ title: LocalizedStringKey? = nil,
        message: LocalizedStringKey? = nil,
        primaryTitle: LocalizedStringKey? = "liquid.action.gotIt",
        onLink: ((URL) -> Void)? = nil,
        onPrimary: @escaping () -> Void
    ) {
        self.init(title, message: message, primaryTitle: primaryTitle, onLink: onLink, onPrimary: onPrimary) { EmptyView() }
    }
}

// MARK: - 9. CYSearchSheet

/// The full-height search sheet (`1698`, `1701`): `#1C1C1E`, radius 38; a search pill and the ✕ circle in one row
/// (✕ is allowed here: the sheet is full height); results scroll under them. Put results in one `CYGroupedCard`;
/// with no query show `CYSearchPromptRow`. Present it with `.cySearchSheet(isPresented:query:)`.
struct CYSearchSheet<Results: View>: View {
    @Binding private var query: String
    private let prompt: Text
    private let onClose: () -> Void
    private let onSubmit: () -> Void
    private let promptWhenEmpty: Bool
    private let autoFocus: Bool
    private let results: Results

    init(
        query: Binding<String>,
        prompt: Text,
        onClose: @escaping () -> Void,
        onSubmit: @escaping () -> Void = {},
        @ViewBuilder results: () -> Results
    ) {
        self._query = query
        self.prompt = prompt
        self.onClose = onClose
        self.onSubmit = onSubmit
        self.promptWhenEmpty = false
        self.autoFocus = false
        self.results = results()
    }

    /// The Liquid contract signature (CYLiquidDark.swift): the field takes focus on appear and, while the query is
    /// empty, the sheet shows `CYSearchPromptRow` instead of `results`.
    init(text: Binding<String>, prompt: LocalizedStringKey, onClose: @escaping () -> Void, @ViewBuilder results: () -> Results) {
        self._query = text
        self.prompt = Text(prompt)
        self.onClose = onClose
        self.onSubmit = {}
        self.promptWhenEmpty = true
        self.autoFocus = true
        self.results = results()
    }

    var body: some View {
        VStack(spacing: CYDS.Space.x4) {
            HStack(spacing: CYDS.Space.x3) {
                CYSearchPill(prompt: prompt, text: $query, autoFocus: autoFocus, onSubmit: onSubmit)
                CYCircleButton.close(action: onClose)
            }
            .padding(.horizontal, CYDS.Liquid.margin)
            .padding(.top, CYDS.Liquid.margin)
            ScrollView {
                Group {
                    if promptWhenEmpty && query.isEmpty {
                        CYSearchPromptRow()
                    } else {
                        results
                    }
                }
                    .padding(.horizontal, CYDS.Liquid.margin)
                    .padding(.bottom, CYDS.Liquid.groupGap)
            }
            .scrollDismissesKeyboard(.interactively)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(CYDS.Liquid.card.ignoresSafeArea())
        .presentationDetents([.large])
        .presentationCornerRadius(CYDS.Liquid.searchSheetRadius)
        .presentationBackground(CYDS.Liquid.card)
        .presentationDragIndicator(.hidden)
    }
}

extension View {
    /// Presents `CYSearchSheet` as a full-height native sheet. The ✕ circle and a drag down close it.
    func cySearchSheet<Results: View>(
        isPresented: Binding<Bool>,
        query: Binding<String>,
        prompt: LocalizedStringKey = "liquid.search.prompt",
        onDismiss: (() -> Void)? = nil,
        onSubmit: @escaping () -> Void = {},
        @ViewBuilder results: @escaping () -> Results
    ) -> some View {
        sheet(isPresented: isPresented, onDismiss: onDismiss) {
            CYSearchSheet(
                query: query,
                prompt: Text(prompt),
                onClose: { isPresented.wrappedValue = false },
                onSubmit: onSubmit,
                results: results
            )
            .roleThemedPresentation()
        }
    }
}

/// The search sheet's resting row (`1698`): a magnifier in a circle and "Start typing to see your results", in a
/// grouped card.
struct CYSearchPromptRow: View {
    private let message: Text

    @CYLiquidInkReader private var ink

    init(_ message: LocalizedStringKey = "liquid.search.empty") {
        self.message = Text(message)
    }

    var body: some View {
        HStack(spacing: CYDS.Space.x4) {
            Image(systemName: "magnifyingglass")
                .cyText(.body, weight: .medium)
                .foregroundStyle(ink.text)
                .frame(width: CYDS.Liquid.rowIcon, height: CYDS.Liquid.rowIcon)
                .background(CYDS.Liquid.iconCircle, in: Circle())
                .accessibilityHidden(true)
            message
                .cyText(.bodyCompact)
                .foregroundStyle(ink.text2)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .padding(CYDS.Space.x3)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(CYDS.Liquid.iconCircle.opacity(0.55), in: RoundedRectangle(cornerRadius: CYDS.Liquid.cardRadius, style: .continuous))
        .accessibilityElement(children: .combine)
    }
}

#Preview("Liquid floating dialog") {
    Color.clear
        .cyLiquidCanvas()
        .cyFloatingDialog(isPresented: .constant(true)) {
            CYFloatingDialog(
                systemImage: "phone",
                title: "liquid.gallery.dialog.title",
                message: "liquid.gallery.dialog.body",
                primaryTitle: "liquid.gallery.dialog.confirm",
                secondaryTitle: "liquid.gallery.dialog.edit",
                onPrimary: {}
            )
        }
        .cyPlayerRoot()
}

#Preview("Liquid inset sheet") {
    Color.clear
        .cyLiquidCanvas()
        .cyInsetSheet(isPresented: .constant(true)) {
            CYInsetSheet("liquid.gallery.sheet.title", message: "liquid.gallery.sheet.body") {}
        }
        .cyPlayerRoot()
}

#Preview("Liquid search sheet") {
    CYSearchSheet(query: .constant(""), prompt: Text("liquid.gallery.search.cityPrompt"), onClose: {}) {
        CYSearchPromptRow()
    }
    .cyPlayerRoot()
}
