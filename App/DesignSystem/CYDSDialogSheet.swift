import SwiftUI

// G11 design system: confirmations and action lists are bottom sheets (MP `cy-sheet` / `cy-option-sheet`),
// never a system alert or confirmation dialog.
//
// `cyDialogSheet` takes the arguments of `.confirmationDialog` and `.alert`, so a screen moves over by changing
// the modifier name. The title and message sit in the sheet body; the buttons are pinned at the bottom in the
// order the screen wrote them. A button's kind comes from its role: destructive is red, cancel is the quiet
// secondary, any other is the primary. A tap runs the button's action and closes the sheet, as the system
// dialog did. Swiping the sheet down closes it without an action.

/// The style of the buttons inside a dialog sheet.
struct CYDSDialogButtonStyle: PrimitiveButtonStyle {
    let close: () -> Void

    func makeBody(configuration: Configuration) -> some View {
        let kind = Self.kind(for: configuration.role)
        return Button {
            configuration.trigger()
            close()
        } label: {
            configuration.label
        }
        .buttonStyle(CYDSButtonStyle(kind: kind, size: .l))
    }

    static func kind(for role: ButtonRole?) -> CYButtonVariant {
        if role == .destructive {
            return .destructive
        }
        if role == .cancel {
            return .secondary
        }
        return .primary
    }
}

/// The content of a dialog sheet: title, message, pinned buttons.
struct CYDSDialogSheet<Actions: View, Message: View>: View {
    let title: Text
    let close: () -> Void
    let actions: Actions
    let message: Message

    @Environment(\.cyThemeLook) private var look

    var body: some View {
        let surface = CYDSSurface(look: look)
        return CYSheet(onClose: close) {
            VStack(alignment: .leading, spacing: CYDS.Space.x2) {
                title
                    .cyText(CYDS.TypeRole.sheetTitle)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
                message
                    .cyText(CYDS.TypeRole.body)
                    .foregroundStyle(surface.text2)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        } footer: {
            VStack(spacing: CYDS.Space.x2) {
                actions
            }
            .buttonStyle(CYDSDialogButtonStyle(close: close))
        }
        // One container for UI tests and VoiceOver: its label is the title, as the system dialog's was.
        .accessibilityElement(children: .contain)
        .accessibilityLabel(title)
        .accessibilityIdentifier(CYDSDialogSheetID.container)
    }
}

enum CYDSDialogSheetID {
    static let container = "cy.dialogSheet"
}

/// Builds the `presenting:` closures only while the data exists.
struct CYDSDialogPresenting<Value, Built: View>: View {
    let value: Value?
    let build: (Value) -> Built

    var body: some View {
        if let value {
            build(value)
        }
    }
}

private struct CYDSDialogSheetModifier<Actions: View, Message: View>: ViewModifier {
    let title: Text
    @Binding var isPresented: Bool
    let actions: () -> Actions
    let message: () -> Message

    func body(content: Content) -> some View {
        content.cySheet(isPresented: $isPresented) {
            CYDSDialogSheet(
                title: title,
                close: { isPresented = false },
                actions: actions(),
                message: message()
            )
        }
    }
}

// MARK: - Text title

extension View {
    /// `.confirmationDialog` / `.alert` as a design-system bottom sheet.
    func cyDialogSheet<A: View, M: View>(
        _ title: Text,
        isPresented: Binding<Bool>,
        titleVisibility: Visibility = .automatic,
        @ViewBuilder actions: @escaping () -> A,
        @ViewBuilder message: @escaping () -> M
    ) -> some View {
        modifier(CYDSDialogSheetModifier(title: title, isPresented: isPresented, actions: actions, message: message))
    }

    func cyDialogSheet<A: View>(
        _ title: Text,
        isPresented: Binding<Bool>,
        titleVisibility: Visibility = .automatic,
        @ViewBuilder actions: @escaping () -> A
    ) -> some View {
        let none: () -> EmptyView = { EmptyView() }
        return modifier(CYDSDialogSheetModifier(title: title, isPresented: isPresented, actions: actions, message: none))
    }

    func cyDialogSheet<T, A: View, M: View>(
        _ title: Text,
        isPresented: Binding<Bool>,
        titleVisibility: Visibility = .automatic,
        presenting data: T?,
        @ViewBuilder actions: @escaping (T) -> A,
        @ViewBuilder message: @escaping (T) -> M
    ) -> some View {
        let builtActions: () -> CYDSDialogPresenting<T, A> = { CYDSDialogPresenting(value: data, build: actions) }
        let builtMessage: () -> CYDSDialogPresenting<T, M> = { CYDSDialogPresenting(value: data, build: message) }
        return modifier(CYDSDialogSheetModifier(title: title, isPresented: isPresented, actions: builtActions, message: builtMessage))
    }

    func cyDialogSheet<T, A: View>(
        _ title: Text,
        isPresented: Binding<Bool>,
        titleVisibility: Visibility = .automatic,
        presenting data: T?,
        @ViewBuilder actions: @escaping (T) -> A
    ) -> some View {
        let builtActions: () -> CYDSDialogPresenting<T, A> = { CYDSDialogPresenting(value: data, build: actions) }
        let none: () -> EmptyView = { EmptyView() }
        return modifier(CYDSDialogSheetModifier(title: title, isPresented: isPresented, actions: builtActions, message: none))
    }
}

// MARK: - Localized key title

extension View {
    func cyDialogSheet<A: View, M: View>(
        _ titleKey: LocalizedStringKey,
        isPresented: Binding<Bool>,
        titleVisibility: Visibility = .automatic,
        @ViewBuilder actions: @escaping () -> A,
        @ViewBuilder message: @escaping () -> M
    ) -> some View {
        cyDialogSheet(Text(titleKey), isPresented: isPresented, actions: actions, message: message)
    }

    func cyDialogSheet<A: View>(
        _ titleKey: LocalizedStringKey,
        isPresented: Binding<Bool>,
        titleVisibility: Visibility = .automatic,
        @ViewBuilder actions: @escaping () -> A
    ) -> some View {
        cyDialogSheet(Text(titleKey), isPresented: isPresented, actions: actions)
    }

    func cyDialogSheet<T, A: View, M: View>(
        _ titleKey: LocalizedStringKey,
        isPresented: Binding<Bool>,
        titleVisibility: Visibility = .automatic,
        presenting data: T?,
        @ViewBuilder actions: @escaping (T) -> A,
        @ViewBuilder message: @escaping (T) -> M
    ) -> some View {
        cyDialogSheet(Text(titleKey), isPresented: isPresented, presenting: data, actions: actions, message: message)
    }

    func cyDialogSheet<T, A: View>(
        _ titleKey: LocalizedStringKey,
        isPresented: Binding<Bool>,
        titleVisibility: Visibility = .automatic,
        presenting data: T?,
        @ViewBuilder actions: @escaping (T) -> A
    ) -> some View {
        cyDialogSheet(Text(titleKey), isPresented: isPresented, presenting: data, actions: actions)
    }
}

// MARK: - Resolved string title

extension View {
    func cyDialogSheet<S: StringProtocol, A: View, M: View>(
        _ title: S,
        isPresented: Binding<Bool>,
        titleVisibility: Visibility = .automatic,
        @ViewBuilder actions: @escaping () -> A,
        @ViewBuilder message: @escaping () -> M
    ) -> some View {
        cyDialogSheet(Text(verbatim: String(title)), isPresented: isPresented, actions: actions, message: message)
    }

    func cyDialogSheet<S: StringProtocol, A: View>(
        _ title: S,
        isPresented: Binding<Bool>,
        titleVisibility: Visibility = .automatic,
        @ViewBuilder actions: @escaping () -> A
    ) -> some View {
        cyDialogSheet(Text(verbatim: String(title)), isPresented: isPresented, actions: actions)
    }

    func cyDialogSheet<S: StringProtocol, T, A: View, M: View>(
        _ title: S,
        isPresented: Binding<Bool>,
        titleVisibility: Visibility = .automatic,
        presenting data: T?,
        @ViewBuilder actions: @escaping (T) -> A,
        @ViewBuilder message: @escaping (T) -> M
    ) -> some View {
        cyDialogSheet(Text(verbatim: String(title)), isPresented: isPresented, presenting: data, actions: actions, message: message)
    }

    func cyDialogSheet<S: StringProtocol, T, A: View>(
        _ title: S,
        isPresented: Binding<Bool>,
        titleVisibility: Visibility = .automatic,
        presenting data: T?,
        @ViewBuilder actions: @escaping (T) -> A
    ) -> some View {
        cyDialogSheet(Text(verbatim: String(title)), isPresented: isPresented, presenting: data, actions: actions)
    }
}

// MARK: - V17 Micro-Delight 1: Perimeter Edge Glow Overlay (`08_insporadesign.mp4`)

/// Luminous animated perimeter edge glow frame around the screen border for celebrations,
/// check-ins, and confirmations. Uses a soft blurred `AngularGradient` stroke pulsing gently
/// around device corners, automatically paused when `accessibilityReduceMotion` is enabled.
struct CYEdgeGlowOverlay: View {
    let isActive: Bool
    let tint: Color
    let secondaryTint: Color
    let lineWidth: CGFloat
    let cornerRadius: CGFloat?

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    init(
        isActive: Bool = true,
        tint: Color = CYDS.Tone.link,
        secondaryTint: Color = CYDS.Tone.success,
        lineWidth: CGFloat = 6,
        cornerRadius: CGFloat? = nil
    ) {
        self.isActive = isActive
        self.tint = tint
        self.secondaryTint = secondaryTint
        self.lineWidth = lineWidth
        self.cornerRadius = cornerRadius
    }

    private var resolvedCornerRadius: CGFloat {
        cornerRadius ?? CYDisplayCorner.radius
    }

    var body: some View {
        TimelineView(.animation(paused: !isActive || reduceMotion)) { timeline in
            let elapsed = timeline.date.timeIntervalSinceReferenceDate
            let angle = reduceMotion ? 0 : (elapsed * 72).truncatingRemainder(dividingBy: 360)
            let pulse = reduceMotion ? 0.78 : (0.68 + 0.32 * sin(elapsed * 2.4))
            glowFrame(angle: angle, pulse: pulse)
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        .opacity(isActive ? 1 : 0)
        .animation(CYMotion.Token.smooth.resolved(reduceMotion: reduceMotion), value: isActive)
    }

    private func glowFrame(angle: Double, pulse: Double) -> some View {
        let shape = RoundedRectangle(cornerRadius: resolvedCornerRadius, style: .continuous)
        let gradient = angularGradient(angle: angle)
        return ZStack {
            if reduceTransparency {
                shape
                    .strokeBorder(gradient, lineWidth: lineWidth * 0.5)
                    .opacity(0.85)
            } else {
                shape
                    .strokeBorder(gradient, lineWidth: lineWidth * 2.4)
                    .blur(radius: 14)
                    .opacity(0.60 * pulse)
                shape
                    .strokeBorder(gradient, lineWidth: lineWidth)
                    .blur(radius: 4)
                    .opacity(0.90 * pulse)
                shape
                    .strokeBorder(gradient, lineWidth: 1.5)
                    .opacity(0.85)
            }
        }
        .blendMode(.screen)
    }

    private func angularGradient(angle: Double) -> AngularGradient {
        AngularGradient(
            gradient: Gradient(stops: [
                .init(color: tint, location: 0.0),
                .init(color: secondaryTint, location: 0.33),
                .init(color: CYDS.Tone.text.opacity(0.9), location: 0.55),
                .init(color: tint.opacity(0.85), location: 0.78),
                .init(color: tint, location: 1.0)
            ]),
            center: .center,
            angle: .degrees(angle)
        )
    }
}

extension View {
    /// Mounts `CYEdgeGlowOverlay` around the display perimeter when `isActive` is true.
    func cyEdgeGlowOverlay(
        isActive: Bool,
        tint: Color = CYDS.Tone.link,
        secondaryTint: Color = CYDS.Tone.success,
        lineWidth: CGFloat = 6,
        cornerRadius: CGFloat? = nil
    ) -> some View {
        overlay {
            CYEdgeGlowOverlay(
                isActive: isActive,
                tint: tint,
                secondaryTint: secondaryTint,
                lineWidth: lineWidth,
                cornerRadius: cornerRadius
            )
        }
    }
}

// MARK: - V17 Micro-Delight 2: Dynamic Island Drop Toast (`11_onyx_albert.mp4`)

/// Compact pill toast designed to drop smoothly from the top Dynamic Island area with
/// circular avatar/icon, colored title + subtitle, and optional trailing action glyph.
struct CYDynamicIslandToast: View {
    let title: String
    let subtitle: String?
    let systemImage: String
    let tint: Color
    let trailingSystemImage: String?
    let onTap: (() -> Void)?

    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    init(
        title: String,
        subtitle: String? = nil,
        systemImage: String = "checkmark.circle.fill",
        tint: Color = CYDS.Tone.success,
        trailingSystemImage: String? = "chevron.right",
        onTap: (() -> Void)? = nil
    ) {
        self.title = title
        self.subtitle = subtitle
        self.systemImage = systemImage
        self.tint = tint
        self.trailingSystemImage = trailingSystemImage
        self.onTap = onTap
    }

    var body: some View {
        Group {
            if let onTap {
                Button {
                    CYHaptics.selection.play()
                    onTap()
                } label: {
                    pillBody
                }
                .buttonStyle(.plain)
            } else {
                pillBody
            }
        }
        .environment(\.colorScheme, .dark)
        .accessibilityElement(children: .combine)
    }

    private var pillBody: some View {
        let shape = Capsule(style: .continuous)
        return HStack(spacing: CYDS.Space.x3) {
            leadingBadge
            textStack
            if let trailingSystemImage {
                Image(systemName: trailingSystemImage)
                    .cyText(CYDS.TypeRole.footnote, weight: .semibold)
                    .foregroundStyle(CYDS.Tone.text2)
                    .accessibilityHidden(true)
            }
        }
        .padding(.leading, CYDS.Space.x2)
        .padding(.trailing, CYDS.Space.x4)
        .padding(.vertical, CYDS.Space.x2)
        .background { pillBackground(in: shape) }
        .overlay {
            shape
                .strokeBorder(CYDS.Tone.text.opacity(0.16), lineWidth: CYDS.Size.hairline)
                .allowsHitTesting(false)
        }
        .clipShape(shape)
    }

    private var leadingBadge: some View {
        ZStack {
            Circle()
                .fill(tint.opacity(0.18))
            Image(systemName: systemImage)
                .cyText(CYDS.TypeRole.callout, weight: .semibold)
                .foregroundStyle(tint)
        }
        .frame(width: CYDS.Size.chip, height: CYDS.Size.chip)
        .accessibilityHidden(true)
    }

    private var textStack: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(verbatim: title)
                .cyText(CYDS.TypeRole.label, weight: .semibold)
                .foregroundStyle(tint)
                .lineLimit(1)
            if let subtitle, !subtitle.isEmpty {
                Text(verbatim: subtitle)
                    .cyText(CYDS.TypeRole.footnote)
                    .foregroundStyle(CYDS.Tone.text2)
                    .lineLimit(1)
            }
        }
    }

    @ViewBuilder
    private func pillBackground(in shape: Capsule) -> some View {
        if reduceTransparency {
            shape.fill(CYDS.Tone.card)
        } else {
            ZStack {
                shape.fill(.ultraThinMaterial)
                shape.fill(CYDS.Tone.bg.opacity(0.68))
            }
        }
    }
}

extension View {
    /// Drops `CYDynamicIslandToast` smoothly from the top Dynamic Island area with spring physics
    /// (`scaleEffect` + `offset`), haptic arrival, swipe-up dismissal, and optional auto-dismiss.
    func cyDynamicIslandToast(
        isPresented: Binding<Bool>,
        title: String,
        subtitle: String? = nil,
        systemImage: String = "checkmark.circle.fill",
        tint: Color = CYDS.Tone.success,
        trailingSystemImage: String? = "chevron.right",
        autoDismissAfter: TimeInterval? = 3.2,
        onTap: (() -> Void)? = nil
    ) -> some View {
        modifier(
            CYDynamicIslandToastModifier(
                isPresented: isPresented,
                title: title,
                subtitle: subtitle,
                systemImage: systemImage,
                tint: tint,
                trailingSystemImage: trailingSystemImage,
                autoDismissAfter: autoDismissAfter,
                onTap: onTap
            )
        )
    }
}

private struct CYDynamicIslandToastModifier: ViewModifier {
    @Binding var isPresented: Bool
    let title: String
    let subtitle: String?
    let systemImage: String
    let tint: Color
    let trailingSystemImage: String?
    let autoDismissAfter: TimeInterval?
    let onTap: (() -> Void)?

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var dismissTask: Task<Void, Never>?

    func body(content: Content) -> some View {
        content
            .overlay(alignment: .top) {
                toastSlot
            }
            .cyHaptic(.impactLight, trigger: isPresented, where: CYHapticTransition.turnedOn)
            .onChange(of: isPresented) { _, presented in
                scheduleAutoDismiss(presented: presented)
            }
            .onDisappear {
                dismissTask?.cancel()
            }
    }

    @ViewBuilder
    private var toastSlot: some View {
        let animation = isPresented
            ? CYMotion.Token.morph.resolved(reduceMotion: reduceMotion)
            : CYMotion.Token.exit.resolved(reduceMotion: reduceMotion)
        CYDynamicIslandToast(
            title: title,
            subtitle: subtitle,
            systemImage: systemImage,
            tint: tint,
            trailingSystemImage: trailingSystemImage,
            onTap: onTap
        )
        .padding(.top, CYDS.Space.x2)
        .padding(.horizontal, CYDS.Space.pageX)
        .scaleEffect(isPresented ? 1 : (reduceMotion ? 1 : 0.72), anchor: .top)
        .offset(y: isPresented ? 0 : (reduceMotion ? 0 : -44))
        .opacity(isPresented ? 1 : 0)
        .allowsHitTesting(isPresented)
        .gesture(swipeUpDismissGesture)
        .animation(animation, value: isPresented)
    }

    private var swipeUpDismissGesture: some Gesture {
        DragGesture(minimumDistance: 10)
            .onEnded { value in
                if value.translation.height < -20 {
                    isPresented = false
                }
            }
    }

    private func scheduleAutoDismiss(presented: Bool) {
        dismissTask?.cancel()
        guard presented, let delay = autoDismissAfter, delay > 0 else { return }
        dismissTask = Task { @MainActor in
            let nanoseconds = UInt64(delay * 1_000_000_000)
            try? await Task.sleep(nanoseconds: nanoseconds)
            guard !Task.isCancelled else { return }
            isPresented = false
        }
    }
}

// MARK: - V17 Micro-Delight 3: OLED Flashlight Offline View (`15_60fps_b.mp4`)

/// Pure OLED black offline recovery screen featuring a gently sweeping flashlight beam cone
/// (paused when `accessibilityReduceMotion` is enabled), clean `"暂无网络连接"` headline,
/// solid white `"重试"` 52 pt capsule CTA, and an optional upcoming ticket preview slot.
struct CYFlashlightOfflineView<TicketPreview: View>: View {
    private let headline: String
    private let message: String?
    private let retryTitle: String
    private let onRetry: () -> Void
    private let ticketPreview: TicketPreview

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    init(
        headline: String = cyDSDefaultCopy("cy.ds.offline.headline", "No connection"),
        message: String? = cyDSDefaultCopy("cy.ds.offline.message", "Check your network settings and try again."),
        retryTitle: String = cyDSDefaultCopy("action.retry", "Retry"),
        onRetry: @escaping () -> Void,
        @ViewBuilder ticketPreview: () -> TicketPreview
    ) {
        self.headline = headline
        self.message = message
        self.retryTitle = retryTitle
        self.onRetry = onRetry
        self.ticketPreview = ticketPreview()
    }

    var body: some View {
        ZStack {
            CYDS.Tone.bg
                .ignoresSafeArea()
            VStack(spacing: CYDS.Space.x6) {
                Spacer(minLength: CYDS.Space.x4)
                flashlightStage
                copyBlock
                retryButton
                ticketSlot
                Spacer(minLength: CYDS.Space.x4)
            }
            .padding(.horizontal, CYDS.Space.pageX)
        }
        .foregroundStyle(CYDS.Tone.text)
        .tint(CYDS.Tone.accent)
        .environment(\.colorScheme, .dark)
    }

    private var flashlightStage: some View {
        TimelineView(.animation(paused: reduceMotion)) { timeline in
            let elapsed = timeline.date.timeIntervalSinceReferenceDate
            let sweepDegrees = reduceMotion ? 0.0 : sin(elapsed * 1.15) * 26.0
            ZStack(alignment: .top) {
                flashlightBeam(degrees: sweepDegrees)
                flashlightEmitter
                offlineGlyph(degrees: sweepDegrees)
            }
            .frame(width: 240, height: 180)
        }
        .accessibilityHidden(true)
    }

    private var flashlightEmitter: some View {
        ZStack {
            if !reduceTransparency {
                Capsule(style: .continuous)
                    .fill(CYDS.Tone.text.opacity(0.55))
                    .frame(width: 44, height: 14)
                    .blur(radius: 8)
            }
            Capsule(style: .continuous)
                .fill(CYDS.Tone.text.opacity(0.92))
                .frame(width: 34, height: 8)
        }
        .padding(.top, CYDS.Space.x2)
    }

    private func flashlightBeam(degrees: Double) -> some View {
        let beamGradient = LinearGradient(
            stops: [
                .init(color: CYDS.Tone.text.opacity(0.28), location: 0.0),
                .init(color: CYDS.Tone.text.opacity(0.10), location: 0.55),
                .init(color: .clear, location: 1.0)
            ],
            startPoint: .top,
            endPoint: .bottom
        )
        return CYFlashlightConeShape()
            .fill(beamGradient)
            .blur(radius: reduceTransparency ? 0 : 12)
            .frame(width: 220, height: 168)
            .padding(.top, CYDS.Space.x3)
            .rotationEffect(.degrees(degrees), anchor: .top)
    }

    private func offlineGlyph(degrees: Double) -> some View {
        let illumination = max(0.35, 1.0 - abs(degrees) / 36.0)
        return Image(systemName: "wifi.slash")
            .cyText(CYDS.TypeRole.largeTitle, weight: .semibold)
            .foregroundStyle(CYDS.Tone.text.opacity(illumination))
            .padding(.top, 92)
    }

    private var copyBlock: some View {
        VStack(spacing: CYDS.Space.x2) {
            Text(verbatim: headline)
                .cyText(CYDS.TypeRole.sheetTitle)
                .foregroundStyle(CYDS.Tone.text)
                .multilineTextAlignment(.center)
                .accessibilityAddTraits(.isHeader)
            if let message, !message.isEmpty {
                Text(verbatim: message)
                    .cyText(CYDS.TypeRole.callout)
                    .foregroundStyle(CYDS.Tone.text2)
                    .multilineTextAlignment(.center)
            }
        }
    }

    private var retryButton: some View {
        Button {
            CYHaptics.impactMedium.play()
            onRetry()
        } label: {
            Text(verbatim: retryTitle)
        }
        .buttonStyle(CYDSButtonStyle(kind: .primary, size: .l, fullWidth: false))
        .frame(minWidth: 168)
    }

    @ViewBuilder
    private var ticketSlot: some View {
        if TicketPreview.self != EmptyView.self {
            ticketPreview
                .padding(.top, CYDS.Space.x2)
        }
    }
}

extension CYFlashlightOfflineView where TicketPreview == EmptyView {
    init(
        headline: String = cyDSDefaultCopy("cy.ds.offline.headline", "No connection"),
        message: String? = cyDSDefaultCopy("cy.ds.offline.message", "Check your network settings and try again."),
        retryTitle: String = cyDSDefaultCopy("action.retry", "Retry"),
        onRetry: @escaping () -> Void
    ) {
        self.init(
            headline: headline,
            message: message,
            retryTitle: retryTitle,
            onRetry: onRetry,
            ticketPreview: { EmptyView() }
        )
    }
}

/// Trapezoidal light cone radiating from the top emitter of `CYFlashlightOfflineView`.
private struct CYFlashlightConeShape: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        let topHalfWidth = rect.width * 0.08
        path.move(to: CGPoint(x: rect.midX - topHalfWidth, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.midX + topHalfWidth, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.minX, y: rect.maxY))
        path.closeSubpath()
        return path
    }
}

// MARK: - V18 Revolut iOS 26 Floating Confirm Card & Full-Screen Prompt

/// Revolut iOS 26 12 pt-inset floating 4-corner confirmation card (`100.png` / `IMG_1692.PNG`):
/// 32 pt continuous-corner (`CYDS.Radius.floatingSheet`) `#2C2C2E` (`CYDS.Tone.raised`) card
/// with top 36×5 pt grabber bar, centered `checkmark` icon in `CYDS.Tone.info` or `CYDS.Tone.success`,
/// and bold confirmation headline. No `✕` close button.
struct CYRevolutFloatingConfirmCard: View {
    let headline: String
    let subtitle: String?
    let systemImage: String
    let tint: Color

    init(
        headline: String,
        subtitle: String? = nil,
        systemImage: String = "checkmark",
        tint: Color = CYDS.Tone.success
    ) {
        self.headline = headline
        self.subtitle = subtitle
        self.systemImage = systemImage
        self.tint = tint
    }

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: CYDS.Radius.floatingSheet, style: .continuous)
        return VStack(spacing: CYDS.Space.x4) {
            grabberBar
            iconBadge
            copyBlock
        }
        .padding(.horizontal, CYDS.Space.x5)
        .padding(.top, CYDS.Space.x3)
        .padding(.bottom, CYDS.Space.x6)
        .frame(maxWidth: .infinity)
        .foregroundStyle(CYDS.Tone.text)
        .tint(CYDS.Tone.accent)
        .background(CYDS.Tone.raised, in: shape)
        .overlay {
            shape
                .strokeBorder(CYDS.Tone.text.opacity(0.10), lineWidth: CYDS.Size.hairline)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
        }
        .clipShape(shape)
        .environment(\.colorScheme, .dark)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isModal)
    }

    private var grabberBar: some View {
        Capsule(style: .continuous)
            .fill(CYDS.Tone.text.opacity(0.28))
            .frame(width: CYDS.Size.grabWidth, height: CYDS.Size.grabHeight)
            .accessibilityHidden(true)
    }

    private var iconBadge: some View {
        ZStack {
            Circle()
                .fill(tint.opacity(0.16))
            Image(systemName: systemImage)
                .cyText(CYDS.TypeRole.title, weight: .bold)
                .foregroundStyle(tint)
        }
        .frame(width: 56, height: 56)
        .padding(.top, CYDS.Space.x1)
        .accessibilityHidden(true)
    }

    private var copyBlock: some View {
        VStack(spacing: CYDS.Space.x1) {
            Text(verbatim: headline)
                .cyText(CYDS.TypeRole.sheetTitle)
                .foregroundStyle(CYDS.Tone.text)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
            if let subtitle, !subtitle.isEmpty {
                Text(verbatim: subtitle)
                    .cyText(CYDS.TypeRole.callout)
                    .foregroundStyle(CYDS.Tone.text2)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity)
    }
}

extension View {
    /// Presents `CYRevolutFloatingConfirmCard` 12 pt inset from the bottom edges with smooth spring
    /// slide-up, `.success` haptic arrival, swipe-down / scrim tap dismissal, and optional auto-dismiss.
    func cyRevolutFloatingConfirmCard(
        isPresented: Binding<Bool>,
        headline: String,
        subtitle: String? = nil,
        systemImage: String = "checkmark",
        tint: Color = CYDS.Tone.success,
        autoDismissAfter: TimeInterval? = 2.4,
        onDismiss: (() -> Void)? = nil
    ) -> some View {
        modifier(
            CYRevolutFloatingConfirmCardModifier(
                isPresented: isPresented,
                headline: headline,
                subtitle: subtitle,
                systemImage: systemImage,
                tint: tint,
                autoDismissAfter: autoDismissAfter,
                onDismiss: onDismiss
            )
        )
    }
}

private struct CYRevolutFloatingConfirmCardModifier: ViewModifier {
    @Binding var isPresented: Bool
    let headline: String
    let subtitle: String?
    let systemImage: String
    let tint: Color
    let autoDismissAfter: TimeInterval?
    let onDismiss: (() -> Void)?

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var dismissTask: Task<Void, Never>?

    func body(content: Content) -> some View {
        content
            .overlay {
                if isPresented {
                    ZStack(alignment: .bottom) {
                        CYDS.Tone.scrim
                            .ignoresSafeArea()
                            .onTapGesture { dismiss() }
                            .accessibilityHidden(true)

                        CYRevolutFloatingConfirmCard(
                            headline: headline,
                            subtitle: subtitle,
                            systemImage: systemImage,
                            tint: tint
                        )
                        .padding(.horizontal, CYDS.Space.x3)
                        .padding(.bottom, CYDS.Space.x3)
                        .gesture(swipeDownDismissGesture)
                        .transition(cardTransition)
                        .accessibilityAction(.escape) { dismiss() }
                    }
                }
            }
            .cyHaptic(.success, trigger: isPresented, where: CYHapticTransition.turnedOn)
            .animation(animation, value: isPresented)
            .onChange(of: isPresented) { _, presented in
                scheduleAutoDismiss(presented: presented)
            }
            .onDisappear {
                dismissTask?.cancel()
            }
    }

    private var cardTransition: AnyTransition {
        reduceMotion
            ? .opacity
            : .move(edge: .bottom).combined(with: .opacity)
    }

    private var animation: Animation? {
        let token: CYMotion.Token = isPresented ? .morph : .exit
        return token.resolved(reduceMotion: reduceMotion)
    }

    private var swipeDownDismissGesture: some Gesture {
        DragGesture(minimumDistance: 10)
            .onEnded { value in
                if value.translation.height > 36 {
                    dismiss()
                }
            }
    }

    private func scheduleAutoDismiss(presented: Bool) {
        dismissTask?.cancel()
        guard presented, let delay = autoDismissAfter, delay > 0 else { return }
        dismissTask = Task { @MainActor in
            let nanoseconds = UInt64(delay * 1_000_000_000)
            try? await Task.sleep(nanoseconds: nanoseconds)
            guard !Task.isCancelled else { return }
            dismiss()
        }
    }

    private func dismiss() {
        guard isPresented else { return }
        isPresented = false
        onDismiss?()
    }
}

/// Revolut iOS 26 pure OLED black full-screen prompt (`IMG_1688 / 1689 / 1691`):
/// Subtle radial ambient glow, centered 56 pt icon, centered bold title (`CYDS.TypeRole.title`),
/// gray subtitle, and bottom vertically stacked dual 52 pt full-width capsules (pure-white primary +
/// raised dark-gray secondary, both supporting in-place centered `ProgressView` loading state).
/// No `✕` close button.
struct CYRevolutFullScreenPrompt: View {
    let systemImage: String
    let iconTint: Color
    let glowTint: Color
    let title: String
    let subtitle: String?
    let primaryTitle: String
    let secondaryTitle: String?
    let isPrimaryLoading: Bool
    let isSecondaryLoading: Bool
    let onPrimary: () -> Void
    let onSecondary: (() -> Void)?

    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    private var isAnyLoading: Bool {
        isPrimaryLoading || isSecondaryLoading
    }

    init(
        systemImage: String,
        iconTint: Color = CYDS.Tone.text,
        glowTint: Color = CYDS.Tone.info,
        title: String,
        subtitle: String? = nil,
        primaryTitle: String,
        secondaryTitle: String? = nil,
        isPrimaryLoading: Bool = false,
        isSecondaryLoading: Bool = false,
        onPrimary: @escaping () -> Void,
        onSecondary: (() -> Void)? = nil
    ) {
        self.systemImage = systemImage
        self.iconTint = iconTint
        self.glowTint = glowTint
        self.title = title
        self.subtitle = subtitle
        self.primaryTitle = primaryTitle
        self.secondaryTitle = secondaryTitle
        self.isPrimaryLoading = isPrimaryLoading
        self.isSecondaryLoading = isSecondaryLoading
        self.onPrimary = onPrimary
        self.onSecondary = onSecondary
    }

    var body: some View {
        ZStack {
            CYDS.Tone.bg
                .ignoresSafeArea()
            ambientGlow
            VStack(spacing: 0) {
                Spacer(minLength: CYDS.Space.x8)
                heroBlock
                Spacer(minLength: CYDS.Space.x8)
                actionStack
            }
            .padding(.horizontal, CYDS.Space.pageX)
            .padding(.bottom, CYDS.Space.x5)
        }
        .foregroundStyle(CYDS.Tone.text)
        .tint(CYDS.Tone.accent)
        .environment(\.colorScheme, .dark)
    }

    @ViewBuilder
    private var ambientGlow: some View {
        if !reduceTransparency {
            RadialGradient(
                stops: [
                    .init(color: glowTint.opacity(0.22), location: 0.0),
                    .init(color: glowTint.opacity(0.08), location: 0.45),
                    .init(color: .clear, location: 1.0)
                ],
                center: UnitPoint(x: 0.5, y: 0.34),
                startRadius: 8,
                endRadius: 240
            )
            .ignoresSafeArea()
            .allowsHitTesting(false)
            .accessibilityHidden(true)
        }
    }

    private var heroBlock: some View {
        VStack(spacing: CYDS.Space.x5) {
            Image(systemName: systemImage)
                .resizable()
                .scaledToFit()
                .frame(width: 56, height: 56)
                .foregroundStyle(iconTint)
                .accessibilityHidden(true)

            VStack(spacing: CYDS.Space.x2) {
                Text(verbatim: title)
                    .cyText(CYDS.TypeRole.title, weight: .bold)
                    .foregroundStyle(CYDS.Tone.text)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)

                if let subtitle, !subtitle.isEmpty {
                    Text(verbatim: subtitle)
                        .cyText(CYDS.TypeRole.body)
                        .foregroundStyle(CYDS.Tone.text2)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .padding(.horizontal, CYDS.Space.x2)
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
            .buttonStyle(
                CYDSButtonStyle(
                    kind: .primary,
                    size: .l,
                    fullWidth: true,
                    isLoading: isPrimaryLoading
                )
            )
            .disabled(isAnyLoading)

            if let secondaryTitle, !secondaryTitle.isEmpty, let onSecondary {
                Button {
                    CYHaptics.selection.play()
                    onSecondary()
                } label: {
                    Text(verbatim: secondaryTitle)
                }
                .buttonStyle(
                    CYDSButtonStyle(
                        kind: .secondary,
                        size: .l,
                        fullWidth: true,
                        isLoading: isSecondaryLoading
                    )
                )
                .disabled(isAnyLoading)
            }
        }
    }
}

extension View {
    /// Presents `CYRevolutFullScreenPrompt` in an Apple-native `.fullScreenCover` on pure OLED black.
    func cyRevolutFullScreenPrompt(
        isPresented: Binding<Bool>,
        systemImage: String,
        iconTint: Color = CYDS.Tone.text,
        glowTint: Color = CYDS.Tone.info,
        title: String,
        subtitle: String? = nil,
        primaryTitle: String,
        secondaryTitle: String? = nil,
        isPrimaryLoading: Bool = false,
        isSecondaryLoading: Bool = false,
        onDismiss: (() -> Void)? = nil,
        onPrimary: @escaping () -> Void,
        onSecondary: (() -> Void)? = nil
    ) -> some View {
        cyHaptic(.impactLight, trigger: isPresented.wrappedValue, where: CYHapticTransition.turnedOn)
            .fullScreenCover(isPresented: isPresented, onDismiss: onDismiss) {
                CYRevolutFullScreenPrompt(
                    systemImage: systemImage,
                    iconTint: iconTint,
                    glowTint: glowTint,
                    title: title,
                    subtitle: subtitle,
                    primaryTitle: primaryTitle,
                    secondaryTitle: secondaryTitle,
                    isPrimaryLoading: isPrimaryLoading,
                    isSecondaryLoading: isSecondaryLoading,
                    onPrimary: onPrimary,
                    onSecondary: onSecondary
                )
                .presentationBackground(CYDS.Tone.bg)
            }
    }
}
