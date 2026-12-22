import SwiftUI

/// What the phone page needs to offer a password (`AuthChannelModel`). nil leaves the page as it is without the feature.
struct PhonePasswordOption {
    var isActive: Bool
    var text: Binding<String>
    /// Minutes until the server takes a password for this number again; nil when it does now.
    var lockedMinutes: (Date) -> Int?
    var onSwitch: () -> Void
    var onSignIn: () -> Void
}

/// The password beside `CYRevolutField`: the same capsule, floating label and colours, with a show / hide button in the
/// place of the clear button.
struct PhonePasswordField: View {
    let label: LocalizedStringKey
    @Binding var text: String
    var hasError = false
    var onSubmit: () -> Void = {}

    @State private var revealed = false
    @FocusState private var focused: Bool
    @Environment(\.isEnabled) private var isEnabled
    @QuestifyReduceMotion private var reduceMotion
    @CYLiquidInkReader private var ink
    @ScaledMetric(relativeTo: .body) private var height: CGFloat = CYDS.Liquid.fieldHeight
    @ScaledMetric(relativeTo: .body) private var labelLift: CGFloat = 11
    @ScaledMetric(relativeTo: .body) private var valueDrop: CGFloat = 9

    private var floats: Bool { focused || !text.isEmpty }
    private var fill: Color {
        if hasError { return CYDS.Liquid.fieldError }
        return focused ? ink.fieldFocused : ink.field
    }

    var body: some View {
        HStack(spacing: CYDS.Space.x2) {
            ZStack(alignment: .leading) {
                Text(label)
                    .cyText(.body)
                    .foregroundStyle(hasError ? CYDS.Liquid.errorInk : ink.text2)
                    .lineLimit(1)
                    .scaleEffect(floats ? 13.0 / 17.0 : 1, anchor: .leading)
                    .offset(y: floats ? -labelLift : 0)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
                input
                    .cyText(.body)
                    .foregroundStyle(ink.text)
                    .tint(ink.text)
                    .textContentType(.password)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .submitLabel(.go)
                    .focused($focused)
                    .onSubmit(onSubmit)
                    .offset(y: floats ? valueDrop : 0)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            Button(action: reveal) {
                Image(systemName: revealed ? "eye.slash" : "eye")
                    .cyText(.body)
                    .foregroundStyle(ink.text2)
                    .frame(minWidth: CYDS.Size.touch, minHeight: CYDS.Size.touch)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(Text(revealed ? "auth.password.hide" : "auth.password.show"))
            .accessibilityIdentifier("auth.password.reveal")
        }
        .padding(.leading, CYDS.Liquid.margin + 2)
        .padding(.trailing, CYDS.Space.x1)
        .frame(minHeight: height)
        // The whole capsule takes the tap, not only the line of text.
        .background {
            Button { focused = true } label: { Capsule().fill(fill) }
                .buttonStyle(.plain)
                .accessibilityHidden(true)
        }
        .opacity(isEnabled ? 1 : 0.5)
        .animation(reduceMotion ? nil : .easeOut(duration: CYDS.Liquid.focusDuration), value: focused)
        .animation(reduceMotion ? nil : CYMotion.Strength.standard.animation, value: floats)
        .animation(reduceMotion ? nil : CYMotion.snappy, value: hasError)
        .onChange(of: text) { _, value in if value.isEmpty { revealed = false } }
    }

    @ViewBuilder private var input: some View {
        if revealed {
            TextField(text: $text) { Text(label) }
        } else {
            SecureField(text: $text) { Text(label) }
        }
    }

    /// The two fields are different views, so the keyboard has to be asked back.
    private func reveal() {
        let wasFocused = focused
        revealed.toggle()
        guard wasFocused else { return }
        Task { @MainActor in focused = true }
    }
}

/// Reads the server flag when the page opens, and takes the password out of memory when the page or the app goes away.
struct PhonePasswordLifetime: ViewModifier {
    @ObservedObject var model: AuthChannelModel
    let offered: @MainActor () async -> Bool
    @Environment(\.scenePhase) private var phase

    func body(content: Content) -> some View {
        content
            .task { await model.loadPasswordOffer(offered) }
            .onChange(of: model.password) { _, _ in model.passwordChanged() }
            .onChange(of: phase) { _, now in if now == .background { model.wipePassword() } }
    }
}
