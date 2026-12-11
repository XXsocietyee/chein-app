import SwiftUI

// Liquid Dark controls (design system v3 §11, docs/cloud-1209/std-refs.md §Components 1, 3, 4, 5, 14).
// Tokens and the press style: CYLiquidTokens.swift.

// MARK: - 1. CYCircleButton

/// The 48 pt round chrome button (`1681`, `1698`, `1701`): `#1C1C1E` fill with a 0.5 pt white 8 % stroke. The ONLY
/// chrome button, placed top-left / top-right at 16 pt. ✕ is allowed only as this component on full-height sheets
/// and covers; detented sheets keep the grabber and no ✕.
struct CYCircleButton: View {
    private let systemImage: String
    private let label: Text
    private let action: () -> Void

    /// `label` is the VoiceOver name (the button shows only the symbol).
    init(systemImage: String, label: LocalizedStringKey, action: @escaping () -> Void) {
        self.systemImage = systemImage
        self.label = Text(label)
        self.action = action
    }

    var body: some View {
        Button(action: action) {
            CYCircleButtonLabel(systemImage: systemImage)
        }
        .buttonStyle(CYLiquidPressStyle())
        .accessibilityLabel(label)
    }
}

extension CYCircleButton {
    /// Back (`arrow.left`).
    static func back(action: @escaping () -> Void) -> CYCircleButton {
        CYCircleButton(systemImage: "arrow.left", label: "liquid.action.back", action: action)
    }

    /// Close ✕: full-height sheets and covers only.
    static func close(action: @escaping () -> Void) -> CYCircleButton {
        CYCircleButton(systemImage: "xmark", label: "liquid.action.close", action: action)
    }

    /// Help (`questionmark.circle`).
    static func help(action: @escaping () -> Void) -> CYCircleButton {
        CYCircleButton(systemImage: "questionmark.circle", label: "liquid.action.help", action: action)
    }

    /// More (`ellipsis`).
    static func more(action: @escaping () -> Void) -> CYCircleButton {
        CYCircleButton(systemImage: "ellipsis", label: "liquid.action.more", action: action)
    }
}

/// The circle artwork alone, for a `Menu`, `NavigationLink` or `ShareLink` label.
struct CYCircleButtonLabel: View {
    let systemImage: String

    @CYLiquidInkReader private var ink
    @ScaledMetric(relativeTo: .body) private var side: CGFloat = CYDS.Liquid.circleButton

    var body: some View {
        Image(systemName: systemImage)
            .cyText(.body, weight: .medium)
            .foregroundStyle(ink.text)
            .frame(width: side, height: side)
            .background(CYDS.Liquid.circleFill, in: Circle())
            .overlay { Circle().strokeBorder(CYDS.Liquid.stroke, lineWidth: CYDS.Size.hairline) }
            .contentShape(Circle())
            .accessibilityHidden(true)
    }
}

// MARK: - 5. Primary / secondary capsules

/// Liquid button kinds. Primary: white capsule, black label. Secondary: `#1C1C1E` capsule with a light stroke.
/// Destructive: the secondary capsule with a red label.
enum CYLiquidButtonKind: Equatable {
    case primary
    case secondary
    case destructive
    /// `#2C2C2E` capsule, white label, no stroke: the second button on a dark card (dialogs, inset sheets).
    case raised
}

/// The Liquid capsule style (`1688`, `1694`, `1704`, `1708`): 56 pt, 17 pt medium label. Disabled primary =
/// `#3A3A3C` with a dim label; loading = a spinner in place of the label at the same size (the button stays).
/// Press 0.97 + light haptic. Use `CYPrimaryButton` / `CYSecondaryButton` in views; the style is for
/// `NavigationLink`, `ShareLink` and `Menu` labels.
struct CYLiquidButtonStyle: ButtonStyle {
    var kind: CYLiquidButtonKind = .primary
    var isLoading: Bool = false
    var fullWidth: Bool = true

    func makeBody(configuration: Configuration) -> some View {
        CYLiquidButtonBody(configuration: configuration, kind: kind, isLoading: isLoading, fullWidth: fullWidth)
    }
}

extension ButtonStyle where Self == CYLiquidButtonStyle {
    /// `.buttonStyle(.cyLiquid(.secondary))`.
    static func cyLiquid(_ kind: CYLiquidButtonKind = .primary, isLoading: Bool = false, fullWidth: Bool = true) -> CYLiquidButtonStyle {
        CYLiquidButtonStyle(kind: kind, isLoading: isLoading, fullWidth: fullWidth)
    }
}

private struct CYLiquidButtonBody: View {
    let configuration: ButtonStyleConfiguration
    let kind: CYLiquidButtonKind
    let isLoading: Bool
    let fullWidth: Bool

    @Environment(\.isEnabled) private var isEnabled
    @QuestifyReduceMotion private var reduceMotion
    @CYLiquidInkReader private var ink

    var body: some View {
        let disabled = !isEnabled && !isLoading
        let pressed = configuration.isPressed && isEnabled && !isLoading
        let label = labelColor(disabled: disabled)
        return ZStack {
            configuration.label
                .cyText(.body, weight: .medium)
                .multilineTextAlignment(.center)
                .opacity(isLoading ? 0 : 1)
            if isLoading {
                ProgressView()
                    .tint(label)
                    .accessibilityHidden(true)
            }
        }
        .foregroundStyle(label)
        .padding(.horizontal, CYDS.Space.x6)
        .padding(.vertical, CYDS.Space.x2)
        .frame(maxWidth: fullWidth ? .infinity : nil)
        .frame(minHeight: CYDS.Liquid.buttonHeight)
        .background(fill(disabled: disabled), in: Capsule())
        .overlay {
            if kind == .secondary || kind == .destructive {
                Capsule().strokeBorder(CYDS.Liquid.stroke, lineWidth: CYDS.Size.hairline)
            }
        }
        .contentShape(Capsule())
        .opacity(kind != .primary && disabled ? 0.5 : 1)
        .scaleEffect(pressed && !reduceMotion ? CYMotion.Scale.press : 1)
        .opacity(pressed && reduceMotion ? 0.82 : 1)
        .animation(reduceMotion ? nil : CYMotion.press, value: pressed)
        .animation(reduceMotion ? nil : CYMotion.snappy, value: disabled)
        .animation(reduceMotion ? nil : CYMotion.snappy, value: isLoading)
        .cyHaptic(.impactLight, trigger: pressed, where: CYHapticTransition.turnedOn)
        .accessibilityValue(isLoading ? Text("liquid.button.loading") : Text(verbatim: ""))
    }

    private func labelColor(disabled: Bool) -> Color {
        switch kind {
        case .primary: return disabled ? CYDS.Liquid.disabledLabel : ink.onAccent
        case .secondary, .raised: return ink.text
        case .destructive: return CYDS.Tone.danger
        }
    }

    private func fill(disabled: Bool) -> Color {
        switch kind {
        case .primary:
            if disabled { return CYDS.Liquid.disabledFill }
            return isLoading ? ink.accent.opacity(0.86) : ink.accent
        case .secondary, .destructive:
            return ink.card
        case .raised:
            return CYDS.Liquid.iconCircle
        }
    }
}

/// The screen's one white primary capsule. While `isLoading` the label becomes a spinner and taps are ignored.
struct CYPrimaryButton: View {
    private let title: Text
    private let isLoading: Bool
    private let action: () -> Void

    init(_ title: LocalizedStringKey, isLoading: Bool = false, action: @escaping () -> Void) {
        self.title = Text(title)
        self.isLoading = isLoading
        self.action = action
    }

    init(verbatim title: String, isLoading: Bool = false, action: @escaping () -> Void) {
        self.title = Text(verbatim: title)
        self.isLoading = isLoading
        self.action = action
    }

    var body: some View {
        Button {
            guard !isLoading else { return }
            action()
        } label: {
            title
        }
        .buttonStyle(CYLiquidButtonStyle(kind: .primary, isLoading: isLoading))
    }
}

/// The dark capsule with a light stroke (`1688` "Not now"); `1689` shows its loading state. `destructive` turns the
/// label red (sign out, delete).
struct CYSecondaryButton: View {
    private let title: Text
    private let isLoading: Bool
    private let destructive: Bool
    private let fullWidth: Bool
    private let action: () -> Void

    init(_ title: LocalizedStringKey, isLoading: Bool = false, destructive: Bool = false, fullWidth: Bool = true, action: @escaping () -> Void) {
        self.title = Text(title)
        self.isLoading = isLoading
        self.destructive = destructive
        self.fullWidth = fullWidth
        self.action = action
    }

    init(verbatim title: String, isLoading: Bool = false, destructive: Bool = false, fullWidth: Bool = true, action: @escaping () -> Void) {
        self.title = Text(verbatim: title)
        self.isLoading = isLoading
        self.destructive = destructive
        self.fullWidth = fullWidth
        self.action = action
    }

    var body: some View {
        Button {
            guard !isLoading else { return }
            action()
        } label: {
            title
        }
        .buttonStyle(CYLiquidButtonStyle(kind: destructive ? .destructive : .secondary, isLoading: isLoading, fullWidth: fullWidth))
    }
}

// MARK: - Bottom CTA

extension View {
    /// The contract `cyBottomCTA(_:)` (CYLiquidDark.swift) with a 13 pt legal line centred above the buttons (`1706`);
    /// inline markdown links in it take the Liquid link colour. Pinned 16 pt above the safe area or the keyboard.
    func cyBottomCTA<CTA: View>(legal: LocalizedStringKey, @ViewBuilder _ cta: () -> CTA) -> some View {
        safeAreaInset(edge: .bottom, spacing: 0) {
            CYBottomCTA(legal: legal, content: cta())
                .environment(\.cyMPBottomBar, true)
        }
    }
}

/// The pinned bottom block of `cyBottomCTA`. No bar: a soft fade lets content pass under it.
struct CYBottomCTA<Content: View>: View {
    let legal: LocalizedStringKey?
    let content: Content

    @CYLiquidInkReader private var ink

    var body: some View {
        VStack(spacing: CYDS.Space.x3) {
            if let legal {
                Text(legal)
                    .cyText(.meta)
                    .foregroundStyle(ink.text2)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .tint(CYDS.Liquid.inlineLink)
            }
            content
        }
        .frame(maxWidth: .infinity)
        .padding(.horizontal, CYDS.Liquid.margin)
        .padding(.top, CYDS.Space.x3)
        .padding(.bottom, CYDS.Liquid.margin)
        .background {
            LinearGradient(colors: [CYDS.Tone.bg.opacity(0), CYDS.Tone.bg.opacity(0.6)], startPoint: .top, endPoint: .bottom)
                .ignoresSafeArea()
                .allowsHitTesting(false)
        }
    }
}

// MARK: - 3. CYPillField

/// What a pill field takes: sets the keyboard, the content type and the capitalisation.
enum CYPillFieldKind: Equatable {
    case text
    case number
    case decimal
    case email
    case phone
    /// Amount: decimal pad; with `valueTrailing` the label stays left and the value sits right (`1704` "USD … $0").
    case money
}

/// The Liquid text field (`1694`, `1699`–`1703`, `1709`): a 58 pt capsule. Empty and idle it shows the label as a 17 pt
/// placeholder; focused or filled the label floats to 13 pt at the top and the value sits under it (with the optional
/// `placeholder` as a format hint while empty, `1709` "000-00-0000"). Focus brightens
/// the fill (`#1C1C1E` → `#3A3A3C`, 0.2 s); the ⊗ clear button shows only while focused and non-empty. Under the
/// field: helper on the left (13 pt, "Optional"), counter on the right ("11/50"). Error: red-tinted fill,
/// `exclamationmark.circle` and a red helper (`1702`). Disabled: half opacity.
///
/// The modifiers `.submitLabel`, `.onSubmit`, `.textContentType` and `.focused` applied to it reach its text field.
struct CYPillField: View {
    private let label: Text
    @Binding private var text: String
    private let kind: CYPillFieldKind
    private let placeholder: Text?
    private let helper: Text?
    private let error: Text?
    private let maxLength: Int?
    private let limitsInput: Bool
    private let valueTrailing: Bool
    private let prefix: String?

    @FocusState private var focused: Bool
    @Environment(\.isEnabled) private var isEnabled
    @QuestifyReduceMotion private var reduceMotion
    @CYLiquidInkReader private var ink
    @ScaledMetric(relativeTo: .body) private var height: CGFloat = CYDS.Liquid.fieldHeight
    @ScaledMetric(relativeTo: .body) private var labelLift: CGFloat = 11
    @ScaledMetric(relativeTo: .body) private var valueDrop: CGFloat = 9
    @State private var clearTick = 0

    /// - Parameters:
    ///   - maxLength: shows the "n/max" counter; `limitsInput` stops typing at the limit (otherwise going over is an error).
    ///   - valueTrailing: the amount layout: label left, value right, `prefix` (for example "¥") before the value.
    init(
        _ label: LocalizedStringKey,
        text: Binding<String>,
        kind: CYPillFieldKind = .text,
        placeholder: LocalizedStringKey? = nil,
        helper: LocalizedStringKey? = nil,
        error: LocalizedStringKey? = nil,
        maxLength: Int? = nil,
        limitsInput: Bool = true,
        valueTrailing: Bool = false,
        prefix: String? = nil
    ) {
        self.label = Text(label)
        self._text = text
        self.kind = kind
        self.placeholder = placeholder.map { Text($0) }
        self.helper = helper.map { Text($0) }
        self.error = error.map { Text($0) }
        self.maxLength = maxLength
        self.limitsInput = limitsInput
        self.valueTrailing = valueTrailing
        self.prefix = prefix
    }

    /// Already-resolved copy (server text, `appLocalized` strings).
    init(
        verbatim label: String,
        text: Binding<String>,
        kind: CYPillFieldKind = .text,
        placeholder: String? = nil,
        helper: String? = nil,
        error: String? = nil,
        maxLength: Int? = nil,
        limitsInput: Bool = true,
        valueTrailing: Bool = false,
        prefix: String? = nil
    ) {
        self.label = Text(verbatim: label)
        self._text = text
        self.kind = kind
        self.placeholder = placeholder.flatMap { $0.isEmpty ? nil : Text(verbatim: $0) }
        self.helper = helper.flatMap { $0.isEmpty ? nil : Text(verbatim: $0) }
        self.error = error.flatMap { $0.isEmpty ? nil : Text(verbatim: $0) }
        self.maxLength = maxLength
        self.limitsInput = limitsInput
        self.valueTrailing = valueTrailing
        self.prefix = prefix
    }

    private var floats: Bool { focused || !text.isEmpty }
    private var overLimit: Bool { maxLength.map { text.count > $0 } ?? false }
    private var hasError: Bool { error != nil || overLimit }
    private var showsClear: Bool { focused && !text.isEmpty && isEnabled }

    private var fill: Color {
        if hasError { return CYDS.Liquid.fieldError }
        return focused ? ink.fieldFocused : ink.field
    }

    var body: some View {
        VStack(alignment: .leading, spacing: CYDS.Space.x1 + 2) {
            capsule
            helperRow
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .opacity(isEnabled ? 1 : 0.5)
        .onChange(of: text) { _, value in
            guard limitsInput, let maxLength, value.count > maxLength else { return }
            text = String(value.prefix(maxLength))
        }
    }

    private var capsule: some View {
        HStack(spacing: CYDS.Space.x2) {
            if valueTrailing {
                label
                    .cyText(.body)
                    .foregroundStyle(ink.text)
                    .accessibilityHidden(true)
                Spacer(minLength: CYDS.Space.x2)
                if let prefix {
                    Text(verbatim: prefix)
                        .cyText(.body)
                        .foregroundStyle(text.isEmpty ? ink.text2 : ink.text)
                        .accessibilityHidden(true)
                }
                input(prompt: placeholder ?? Text(verbatim: "0"))
                    .multilineTextAlignment(.trailing)
                    .fixedSize(horizontal: true, vertical: false)
            } else {
                ZStack(alignment: .leading) {
                    label
                        .cyText(.body)
                        .foregroundStyle(hasError ? CYDS.Liquid.errorInk : ink.text2)
                        .lineLimit(1)
                        .scaleEffect(floats ? 13.0 / 17.0 : 1, anchor: .leading)
                        .offset(y: floats ? -labelLift : 0)
                        .allowsHitTesting(false)
                        .accessibilityHidden(true)
                    input(prompt: floats ? placeholder : nil)
                        .offset(y: floats ? valueDrop : 0)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            if showsClear {
                Button {
                    clearTick += 1
                    text = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .cyText(.body)
                        .foregroundStyle(hasError ? CYDS.Liquid.errorInk : ink.text2)
                        .frame(minWidth: CYDS.Size.touch, minHeight: CYDS.Size.touch)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Text("liquid.field.clear"))
                .transition(.opacity)
            }
        }
        .padding(.leading, CYDS.Liquid.margin + 2)
        .padding(.trailing, showsClear ? CYDS.Space.x1 : CYDS.Liquid.margin + 2)
        .frame(minHeight: height)
        .background(fill, in: Capsule())
        .contentShape(Capsule())
        .onTapGesture { if isEnabled { focused = true } }
        .animation(reduceMotion ? nil : .easeOut(duration: CYDS.Liquid.focusDuration), value: focused)
        .animation(reduceMotion ? nil : CYMotion.Strength.standard.animation, value: floats)
        .animation(reduceMotion ? nil : CYMotion.snappy, value: hasError)
        .animation(reduceMotion ? nil : CYMotion.snappy, value: showsClear)
        .cyHaptic(.selection, trigger: clearTick)
    }

    private func input(prompt: Text?) -> some View {
        TextField(text: $text, prompt: prompt?.foregroundStyle(ink.text2)) { label }
            .cyText(.body)
            .foregroundStyle(ink.text)
            .tint(ink.text)
            .focused($focused)
            .modifier(CYPillFieldKeyboard(kind: kind))
            .accessibilityHint(error ?? helper ?? Text(verbatim: ""))
    }

    @ViewBuilder
    private var helperRow: some View {
        if error != nil || helper != nil || maxLength != nil {
            HStack(alignment: .firstTextBaseline, spacing: CYDS.Space.x2) {
                if let error {
                    Label {
                        error
                    } icon: {
                        Image(systemName: "exclamationmark.circle")
                            .accessibilityHidden(true)
                    }
                    .cyText(.meta)
                    .foregroundStyle(CYDS.Liquid.errorInk)
                    .fixedSize(horizontal: false, vertical: true)
                } else if let helper {
                    helper
                        .cyText(.meta)
                        .foregroundStyle(ink.text3)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
                if let maxLength {
                    Text("liquid.field.counter \(text.count) \(maxLength)")
                        .cyText(.meta, monospacedDigit: true)
                        .foregroundStyle(overLimit ? CYDS.Liquid.errorInk : ink.text3)
                        .accessibilityLabel(Text("liquid.field.counter.a11y \(text.count) \(maxLength)"))
                }
            }
            .padding(.horizontal, CYDS.Liquid.margin + 2)
        }
    }
}

/// Keyboard, content type and capitalisation for a pill field kind. `.text` sets nothing, so a caller's own
/// `.keyboardType` / `.textContentType` still apply.
private struct CYPillFieldKeyboard: ViewModifier {
    let kind: CYPillFieldKind

    @ViewBuilder
    func body(content: Content) -> some View {
        switch kind {
        case .text:
            content
        case .number:
            content.keyboardType(.numberPad)
        case .decimal, .money:
            content.keyboardType(.decimalPad)
        case .email:
            content
                .keyboardType(.emailAddress)
                .textContentType(.emailAddress)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
        case .phone:
            content
                .keyboardType(.phonePad)
                .textContentType(.telephoneNumber)
        }
    }
}

// MARK: - Search pill

/// The search variant of the pill field (`1698`, `1699`, `1701`): leading magnifier, 0.5 pt stroke, no fill at rest
/// (the field fill appears while focused), trailing ⊗ while there is text. Search return key, no autocorrect.
struct CYSearchPill: View {
    private let prompt: Text
    @Binding private var text: String
    private let identifier: String?
    private let autoFocus: Bool
    private let onSubmit: () -> Void

    @FocusState private var focused: Bool
    @QuestifyReduceMotion private var reduceMotion
    @CYLiquidInkReader private var ink
    @ScaledMetric(relativeTo: .body) private var height: CGFloat = CYDS.Liquid.searchHeight

    /// `identifier` goes on the text field itself (UI tests type into it).
    init(_ prompt: LocalizedStringKey = "liquid.search.prompt", text: Binding<String>, identifier: String? = nil, autoFocus: Bool = false, onSubmit: @escaping () -> Void = {}) {
        self.prompt = Text(prompt)
        self._text = text
        self.identifier = identifier
        self.autoFocus = autoFocus
        self.onSubmit = onSubmit
    }

    init(prompt: Text, text: Binding<String>, identifier: String? = nil, autoFocus: Bool = false, onSubmit: @escaping () -> Void = {}) {
        self.prompt = prompt
        self._text = text
        self.identifier = identifier
        self.autoFocus = autoFocus
        self.onSubmit = onSubmit
    }

    var body: some View {
        HStack(spacing: CYDS.Space.x2) {
            Image(systemName: "magnifyingglass")
                .cyText(.body, weight: .medium)
                .foregroundStyle(ink.text)
                .accessibilityHidden(true)
            TextField(text: $text, prompt: prompt.foregroundStyle(ink.text2)) { prompt }
                .cyText(.bodyCompact)
                .foregroundStyle(ink.text)
                .tint(ink.text)
                .focused($focused)
                .submitLabel(.search)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .onSubmit(onSubmit)
                .cyIdentifier(identifier)
            if !text.isEmpty {
                Button {
                    text = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .cyText(.bodyCompact)
                        .foregroundStyle(ink.text2)
                        .frame(minWidth: CYDS.Size.touch, minHeight: CYDS.Size.touch)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Text("liquid.field.clear"))
                .transition(.opacity)
            }
        }
        .padding(.leading, CYDS.Liquid.margin)
        .padding(.trailing, text.isEmpty ? CYDS.Liquid.margin : CYDS.Space.x1)
        .frame(maxWidth: .infinity, minHeight: height)
        .background(focused ? ink.field : Color.clear, in: Capsule())
        .overlay { Capsule().strokeBorder(CYDS.Tone.hairline, lineWidth: CYDS.Size.hairline) }
        .contentShape(Capsule())
        .onTapGesture { focused = true }
        .onAppear { if autoFocus { focused = true } }
        .animation(reduceMotion ? nil : .easeOut(duration: CYDS.Liquid.focusDuration), value: focused)
        .animation(reduceMotion ? nil : CYMotion.snappy, value: text.isEmpty)
    }
}

// MARK: - 4. Segmented pill fields and the code field

/// An equal-width row of pill fields (`1696`–`1697` Month / Day / Year). Put `CYPillField`s inside; each takes an
/// equal share of the row.
struct CYSegmentedPillFields<Content: View>: View {
    private let content: Content

    init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    var body: some View {
        HStack(alignment: .top, spacing: CYDS.Space.x2) {
            content
        }
        .frame(maxWidth: .infinity)
    }
}

/// The one-time-code field (Revolut "Check your messages"): rounded 16 pt cells split 3 – 3 by a dash. The active
/// cell is brighter and shows a breathing caret (static under Reduce Motion). The whole row is one text field for
/// typing, paste, SMS autofill and VoiceOver; the cells are its picture.
struct CYCodeField: View {
    @Binding private var code: String
    private let length: Int
    private let error: Text?
    private let autoFocus: Bool
    private let onComplete: ((String) -> Void)?

    @FocusState private var focused: Bool
    @State private var caretOn = true
    @QuestifyReduceMotion private var reduceMotion
    @CYLiquidInkReader private var ink
    @ScaledMetric(relativeTo: .title2) private var cellHeight: CGFloat = CYDS.Liquid.codeCellHeight

    /// `init(code:length:)` is the Liquid contract signature (CYLiquidDark.swift); like the contract it takes focus
    /// when it appears unless `autoFocus` is false.
    init(code: Binding<String>, length: Int = 6, error: LocalizedStringKey? = nil, autoFocus: Bool = true, onComplete: ((String) -> Void)? = nil) {
        self._code = code
        self.length = max(length, 1)
        self.error = error.map { Text($0) }
        self.autoFocus = autoFocus
        self.onComplete = onComplete
    }

    init(code: Binding<String>, length: Int = 6, verbatimError: String?, autoFocus: Bool = true, onComplete: ((String) -> Void)? = nil) {
        self._code = code
        self.length = max(length, 1)
        self.error = verbatimError.flatMap { $0.isEmpty ? nil : Text(verbatim: $0) }
        self.autoFocus = autoFocus
        self.onComplete = onComplete
    }

    private var digits: [Character] { Array(code.prefix(length)) }
    private var activeIndex: Int { min(digits.count, length - 1) }
    private var split: Int { length / 2 }

    var body: some View {
        VStack(alignment: .leading, spacing: CYDS.Space.x2) {
            ZStack {
                cells
                    .accessibilityHidden(true)
                TextField(text: $code, prompt: nil) { Text("liquid.code.label") }
                    .keyboardType(.numberPad)
                    .textContentType(.oneTimeCode)
                    .focused($focused)
                    .foregroundStyle(Color.clear)
                    .tint(Color.clear)
                    .frame(maxWidth: .infinity, minHeight: cellHeight)
                    .opacity(0.02)
                    .accessibilityValue(Text("liquid.code.value \(digits.count) \(length)"))
            }
            .contentShape(Rectangle())
            .onTapGesture { focused = true }
            .onAppear { if autoFocus { focused = true } }
            if let error {
                Label {
                    error
                } icon: {
                    Image(systemName: "exclamationmark.circle")
                        .accessibilityHidden(true)
                }
                .cyText(.meta)
                .foregroundStyle(CYDS.Liquid.errorInk)
                .padding(.horizontal, CYDS.Space.x1)
                .fixedSize(horizontal: false, vertical: true)
            }
        }
        .onChange(of: code) { _, value in
            let cleaned = String(value.filter { $0.isASCII && $0.isNumber }.prefix(length))
            if cleaned != value {
                code = cleaned
                return
            }
            if cleaned.count == length { onComplete?(cleaned) }
        }
        .onChange(of: focused, initial: true) { _, isFocused in
            guard isFocused, !reduceMotion else {
                caretOn = true
                return
            }
            caretOn = true
            withAnimation(CYMotion.breathe) { caretOn = false }
        }
        .animation(reduceMotion ? nil : CYMotion.snappy, value: code)
        .animation(reduceMotion ? nil : .easeOut(duration: CYDS.Liquid.focusDuration), value: focused)
        .cyHaptic(.selection, trigger: code.count)
    }

    private var cells: some View {
        HStack(spacing: CYDS.Space.x2) {
            ForEach(0..<split, id: \.self) { index in cell(index) }
            Capsule()
                .fill(ink.text2)
                .frame(width: 10, height: 2)
            ForEach(split..<length, id: \.self) { index in cell(index) }
        }
        .frame(maxWidth: .infinity)
    }

    private func cell(_ index: Int) -> some View {
        let active = focused && index == activeIndex && digits.count < length
        let fill: Color = error != nil ? CYDS.Liquid.fieldError : (active ? ink.fieldFocused : ink.field)
        let shape = RoundedRectangle(cornerRadius: CYDS.Liquid.codeCellRadius, style: .continuous)
        return ZStack {
            shape.fill(fill)
            if index < digits.count {
                Text(verbatim: String(digits[index]))
                    .cyText(.pageTitle, weight: .semibold, monospacedDigit: true)
                    .foregroundStyle(ink.text)
                    .transition(.opacity)
            } else if active {
                Capsule()
                    .fill(ink.text)
                    .frame(width: 2, height: cellHeight * 0.4)
                    .opacity(caretOn ? 1 : 0.15)
            }
        }
        .frame(maxWidth: .infinity)
        .frame(height: cellHeight)
    }
}

// MARK: - 14. Custom keypad

/// One key of `CYKeypad`.
enum CYKeypadKey: Hashable {
    case digit(Int)
    case decimal
    case delete
    case plus, minus, times, divide, equals

    var symbol: String {
        switch self {
        case .digit(let value): return String(value)
        case .decimal: return "."
        case .delete: return ""
        case .plus: return "+"
        case .minus: return "−"
        case .times: return "×"
        case .divide: return "÷"
        case .equals: return "="
        }
    }

    var accessibilityKey: LocalizedStringKey? {
        switch self {
        case .digit: return nil
        case .decimal: return "liquid.keypad.decimal"
        case .delete: return "liquid.keypad.delete"
        case .plus: return "liquid.keypad.plus"
        case .minus: return "liquid.keypad.minus"
        case .times: return "liquid.keypad.times"
        case .divide: return "liquid.keypad.divide"
        case .equals: return "liquid.keypad.equals"
        }
    }

    static let operators: [CYKeypadKey] = [.plus, .minus, .times, .divide, .equals]
}

/// The money / score keypad (`1705`): an optional row of operator capsules and large borderless digits. Only where a
/// numeric pad is used (amount entry, score entry); pair it with a `CYPillField(kind: .money, valueTrailing: true)`
/// that is not focused, so the system keyboard stays down. `=` works out the expression (× ÷ before + −) to
/// `fractionDigits` places.
struct CYKeypad: View {
    @Binding private var text: String
    private let allowsDecimal: Bool
    private let showsOperators: Bool
    private let fractionDigits: Int

    @State private var tapTick = 0
    @CYLiquidInkReader private var ink
    @ScaledMetric(relativeTo: .title) private var keyHeight: CGFloat = 56

    init(text: Binding<String>, allowsDecimal: Bool = true, showsOperators: Bool = false, fractionDigits: Int = 2) {
        self._text = text
        self.allowsDecimal = allowsDecimal
        self.showsOperators = showsOperators
        self.fractionDigits = fractionDigits
    }

    private static let rows: [[CYKeypadKey]] = [
        [.digit(1), .digit(2), .digit(3)],
        [.digit(4), .digit(5), .digit(6)],
        [.digit(7), .digit(8), .digit(9)],
        [.decimal, .digit(0), .delete],
    ]

    var body: some View {
        VStack(spacing: CYDS.Space.x3) {
            if showsOperators {
                HStack(spacing: CYDS.Space.x2) {
                    ForEach(CYKeypadKey.operators, id: \.self) { key in
                        Button { tap(key) } label: {
                            Text(verbatim: key.symbol)
                                .cyText(.body, weight: .medium)
                                .foregroundStyle(ink.text)
                                .frame(maxWidth: .infinity, minHeight: CYDS.Size.touch)
                                .background(ink.card, in: Capsule())
                                .overlay { Capsule().strokeBorder(CYDS.Liquid.stroke, lineWidth: CYDS.Size.hairline) }
                                .contentShape(Capsule())
                        }
                        .buttonStyle(CYLiquidPressStyle())
                        .accessibilityLabel(key.accessibilityKey.map { Text($0) } ?? Text(verbatim: key.symbol))
                    }
                }
            }
            ForEach(Self.rows, id: \.self) { row in
                HStack(spacing: 0) {
                    ForEach(row, id: \.self) { key in
                        keyButton(key)
                    }
                }
            }
        }
        .padding(.horizontal, CYDS.Space.x2)
        .cyHaptic(.selection, trigger: tapTick)
    }

    @ViewBuilder
    private func keyButton(_ key: CYKeypadKey) -> some View {
        let hidden = key == .decimal && !allowsDecimal
        Button { tap(key) } label: {
            Group {
                if key == .delete {
                    Image(systemName: "delete.left")
                        .cyText(.sectionTitle, weight: .medium)
                } else {
                    Text(verbatim: key.symbol)
                        .cyText(.pageTitle, weight: .medium, monospacedDigit: true)
                }
            }
            .foregroundStyle(ink.text)
            .frame(maxWidth: .infinity, minHeight: keyHeight)
            .contentShape(Rectangle())
        }
        .buttonStyle(CYLiquidPressStyle(dims: true))
        .opacity(hidden ? 0 : 1)
        .disabled(hidden)
        .accessibilityHidden(hidden)
        .accessibilityLabel(key.accessibilityKey.map { Text($0) } ?? Text(verbatim: key.symbol))
    }

    private var currentOperand: Substring {
        let operators = CYKeypadKey.operators.map(\.symbol)
        if let index = text.lastIndex(where: { operators.contains(String($0)) }) {
            return text[text.index(after: index)...]
        }
        return text[...]
    }

    private func tap(_ key: CYKeypadKey) {
        tapTick += 1
        switch key {
        case .digit(let value):
            if currentOperand == "0" { text.removeLast() }
            text.append(String(value))
        case .decimal:
            guard allowsDecimal, !currentOperand.contains(".") else { return }
            text.append(currentOperand.isEmpty ? "0." : ".")
        case .delete:
            if !text.isEmpty { text.removeLast() }
        case .plus, .minus, .times, .divide:
            guard showsOperators, let last = text.last, last.isNumber else { return }
            text.append(key.symbol)
        case .equals:
            if let result = Self.evaluate(text, fractionDigits: fractionDigits) { text = result }
        }
    }

    /// Works out `12+3×2` style input: × and ÷ first, then + and −, rounded to `fractionDigits`. Nil when the input
    /// is not a complete expression or divides by zero.
    static func evaluate(_ expression: String, fractionDigits: Int = 2) -> String? {
        let posix = Locale(identifier: "en_US_POSIX")
        let operators: Set<Character> = ["+", "−", "×", "÷"]
        var numbers: [Decimal] = []
        var symbols: [Character] = []
        var current = ""
        for character in expression {
            if operators.contains(character) {
                guard let value = Decimal(string: current, locale: posix) else { return nil }
                numbers.append(value)
                symbols.append(character)
                current = ""
            } else {
                current.append(character)
            }
        }
        guard let last = Decimal(string: current, locale: posix) else { return nil }
        numbers.append(last)
        var terms: [Decimal] = [numbers[0]]
        var signs: [Character] = []
        for (index, symbol) in symbols.enumerated() {
            let rhs = numbers[index + 1]
            switch symbol {
            case "×":
                terms[terms.count - 1] *= rhs
            case "÷":
                guard rhs != 0 else { return nil }
                terms[terms.count - 1] /= rhs
            default:
                terms.append(rhs)
                signs.append(symbol)
            }
        }
        var result = terms[0]
        for (index, sign) in signs.enumerated() {
            result = sign == "+" ? result + terms[index + 1] : result - terms[index + 1]
        }
        var rounded = Decimal()
        NSDecimalRound(&rounded, &result, max(fractionDigits, 0), .plain)
        return NSDecimalNumber(decimal: rounded).stringValue
    }
}

#Preview("Liquid controls") {
    ScrollView {
        VStack(alignment: .leading, spacing: CYDS.Liquid.fieldGap) {
            HStack {
                CYCircleButton.back {}
                Spacer(minLength: 0)
                CYCircleButton.close {}
            }
            CYPillField("liquid.gallery.field.name", text: .constant("Chein"), helper: "liquid.field.optional", maxLength: 24)
            CYPillField("liquid.gallery.field.email", text: .constant("player@"), kind: .email, error: "liquid.gallery.field.emailError")
            CYSearchPill(text: .constant(""))
            CYSegmentedPillFields {
                CYPillField("liquid.gallery.field.month", text: .constant("6"), kind: .number)
                CYPillField("liquid.gallery.field.day", text: .constant("26"), kind: .number)
                CYPillField("liquid.gallery.field.year", text: .constant(""), kind: .number)
            }
            CYCodeField(code: .constant("128"), autoFocus: false)
            CYPrimaryButton("liquid.gallery.button.continue") {}
            CYPrimaryButton("liquid.gallery.button.continue", isLoading: true) {}
            CYSecondaryButton("liquid.gallery.button.notNow") {}
            CYKeypad(text: .constant("12"), showsOperators: true)
        }
        .padding(CYDS.Liquid.margin)
    }
    .cyLiquidCanvas()
    .cyPlayerRoot()
}
