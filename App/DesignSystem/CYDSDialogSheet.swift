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
        headline: String = "暂无网络连接",
        message: String? = "请检查网络设置后重试",
        retryTitle: String = "重试",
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
        headline: String = "暂无网络连接",
        message: String? = "请检查网络设置后重试",
        retryTitle: String = "重试",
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
