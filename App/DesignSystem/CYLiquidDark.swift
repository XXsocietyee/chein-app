import SwiftUI

// Liquid Dark primitives (owner references 2026-12-10, docs/cloud-1209/std-refs.md + std-api.md).
// The signatures here are a contract shared by the parallel page lanes — change bodies, never signatures.
// Black OLED canvas + one warm ambient glow, capsule rows, big-radius cards without dividers,
// a bottom CTA that rides the keyboard, searchable sheets with the round glass ✕.

enum CYLiquid {
    /// Warm grey pooled under the content (IMG_1688 / 1694): theme looks override it.
    static let glow = Color(red: 0.17, green: 0.16, blue: 0.15)
    static let cardRadius: CGFloat = 26
    static let rowHeight: CGFloat = 64
    static let sheetRadius: CGFloat = 38
    static let spring = Animation.spring(response: 0.42, dampingFraction: 0.86)
}

// MARK: - Canvas

private struct CYLiquidCanvasModifier: ViewModifier {
    let tint: Color?
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    func body(content: Content) -> some View {
        content
            .background {
                ZStack {
                    CYDS.Tone.bg
                    if !reduceTransparency {
                        GeometryReader { proxy in
                            RadialGradient(
                                colors: [(tint ?? CYLiquid.glow).opacity(0.9), (tint ?? CYLiquid.glow).opacity(0.25), .clear],
                                center: UnitPoint(x: 0.5, y: 0.78),
                                startRadius: 0,
                                endRadius: max(proxy.size.width, proxy.size.height) * 0.62
                            )
                        }
                        .allowsHitTesting(false)
                    }
                }
                .ignoresSafeArea()
            }
            .preferredColorScheme(.dark)
    }
}

// MARK: - Bottom CTA

private struct CYBottomCTAModifier<CTA: View>: ViewModifier {
    let cta: CTA

    func body(content: Content) -> some View {
        content
            .safeAreaInset(edge: .bottom, spacing: 0) {
                VStack(spacing: CYDS.Space.x3) { cta }
                    .padding(.horizontal, CYDS.Space.pageX)
                    .padding(.top, CYDS.Space.x3)
                    .padding(.bottom, CYDS.Space.x4)
                    .background {
                        LinearGradient(colors: [CYDS.Tone.bg.opacity(0), CYDS.Tone.bg.opacity(0.92)],
                                       startPoint: .top, endPoint: .center)
                            .ignoresSafeArea(edges: .bottom)
                            .allowsHitTesting(false)
                    }
            }
    }
}

// MARK: - Large title

private struct CYLargeTitleModifier: ViewModifier {
    let title: LocalizedStringKey
    let subtitle: LocalizedStringKey?

    func body(content: Content) -> some View {
        content
            .navigationTitle(Text(title))
            .navigationBarTitleDisplayMode(.inline)
            .toolbarBackground(.hidden, for: .navigationBar)
            .safeAreaInset(edge: .top, spacing: 0) {
                VStack(alignment: .leading, spacing: CYDS.Space.x1) {
                    Text(title)
                        .cyText(.display)
                        .foregroundStyle(CYDS.Tone.text)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityAddTraits(.isHeader)
                    if let subtitle {
                        Text(subtitle)
                            .cyText(.label, weight: .regular)
                            .foregroundStyle(CYDS.Tone.text2)
                            .tint(CYDS.Tone.link)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, CYDS.Space.pageX)
                .padding(.top, CYDS.Space.x2)
                .padding(.bottom, CYDS.Space.x6)
            }
    }
}

extension View {
    /// Black canvas + one warm ambient glow, tinted by `tint` (pass the active look's accent) or warm grey.
    func cyLiquidCanvas(tint: Color? = nil) -> some View {
        modifier(CYLiquidCanvasModifier(tint: tint))
    }

    /// Pins content 16 pt above the safe area / keyboard, with the canvas fading under it.
    func cyBottomCTA<C: View>(@ViewBuilder _ content: () -> C) -> some View {
        modifier(CYBottomCTAModifier(cta: content()))
    }

    /// Large left title (+ optional subtitle) above the content; the inline nav title takes over on scroll.
    func cyLargeTitle(_ title: LocalizedStringKey, subtitle: LocalizedStringKey? = nil) -> some View {
        modifier(CYLargeTitleModifier(title: title, subtitle: subtitle))
    }
}

// MARK: - Grouped card + rows

struct CYGroupedCard<Content: View>: View {
    private let content: Content

    init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) { content }
            .padding(.vertical, CYDS.Space.x2)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(CYDS.Tone.card, in: RoundedRectangle(cornerRadius: CYLiquid.cardRadius, style: .continuous))
    }
}

struct CYCardRow<Trailing: View>: View {
    private let systemImage: String?
    private let title: LocalizedStringKey
    private let subtitle: LocalizedStringKey?
    private let action: (() -> Void)?
    private let trailing: Trailing

    init(systemImage: String?, title: LocalizedStringKey, subtitle: LocalizedStringKey? = nil,
         action: (() -> Void)? = nil, @ViewBuilder trailing: () -> Trailing) {
        self.systemImage = systemImage
        self.title = title
        self.subtitle = subtitle
        self.action = action
        self.trailing = trailing()
    }

    var body: some View {
        if let action {
            Button(action: action) { rowContent }
                .buttonStyle(CYLiquidRowStyle())
        } else {
            rowContent
        }
    }

    private var rowContent: some View {
        HStack(spacing: CYDS.Space.x4) {
            if let systemImage {
                Image(systemName: systemImage)
                    .font(.body.weight(.medium))
                    .foregroundStyle(CYDS.Tone.text)
                    .frame(width: 44, height: 44)
                    .background(CYDS.Tone.raised, in: Circle())
                    .accessibilityHidden(true)
            }
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .cyText(.bodyCompact)
                    .foregroundStyle(CYDS.Tone.text)
                if let subtitle {
                    Text(subtitle)
                        .cyText(.label, weight: .regular)
                        .foregroundStyle(CYDS.Tone.text2)
                }
            }
            Spacer(minLength: CYDS.Space.x2)
            trailing
            if action != nil, Trailing.self == EmptyView.self {
                Image(systemName: "chevron.right")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(CYDS.Tone.text3)
                    .accessibilityHidden(true)
            }
        }
        .padding(.horizontal, CYDS.Space.x4)
        .frame(minHeight: CYLiquid.rowHeight)
        .contentShape(Rectangle())
    }
}

extension CYCardRow where Trailing == EmptyView {
    init(systemImage: String?, title: LocalizedStringKey, subtitle: LocalizedStringKey? = nil, action: (() -> Void)? = nil) {
        self.init(systemImage: systemImage, title: title, subtitle: subtitle, action: action) { EmptyView() }
    }
}

/// Pressed row = lighter inset rounded highlight (IMG_1701), light haptic.
private struct CYLiquidRowStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .background {
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .fill(CYDS.Tone.raised.opacity(configuration.isPressed ? 1 : 0))
                    .padding(.horizontal, CYDS.Space.x2)
            }
            .animation(.easeOut(duration: CYMotion.Duration.instant), value: configuration.isPressed)
            .sensoryFeedback(.impact(weight: .light), trigger: configuration.isPressed) { _, pressed in pressed }
    }
}

// MARK: - Capsule action row (Trip Way "Create Activity")

struct CYCapsuleActionRow: View {
    private let systemImage: String
    private let title: LocalizedStringKey
    private let actionTitle: LocalizedStringKey
    private let action: () -> Void

    init(systemImage: String, title: LocalizedStringKey, actionTitle: LocalizedStringKey, action: @escaping () -> Void) {
        self.systemImage = systemImage
        self.title = title
        self.actionTitle = actionTitle
        self.action = action
    }

    var body: some View {
        HStack(spacing: CYDS.Space.x4) {
            Image(systemName: systemImage)
                .font(.body.weight(.medium))
                .foregroundStyle(CYDS.Tone.text)
                .frame(width: 24)
                .accessibilityHidden(true)
            Text(title)
                .cyText(.bodyCompact)
                .foregroundStyle(CYDS.Tone.text)
            Spacer(minLength: CYDS.Space.x2)
            Button(action: action) {
                Text(actionTitle)
                    .cyText(.bodyMedium)
                    .foregroundStyle(CYDS.Tone.text)
                    .padding(.horizontal, CYDS.Space.x5)
                    .frame(minHeight: 46)
                    .background(CYDS.Tone.raised, in: Capsule())
            }
            .buttonStyle(.plain)
            .cyPressable()
        }
        .padding(.leading, CYDS.Space.x5)
        .padding(.trailing, CYDS.Space.x2)
        .frame(minHeight: 62)
        .background(CYDS.Tone.card, in: Capsule())
        .overlay(Capsule().strokeBorder(Color.white.opacity(0.06), lineWidth: 0.5))
    }
}

// MARK: - Code field (3 – 3 cells)

struct CYCodeField: View {
    @Binding private var code: String
    private let length: Int
    @FocusState private var focused: Bool

    init(code: Binding<String>, length: Int = 6) {
        self._code = code
        self.length = length
    }

    var body: some View {
        ZStack {
            TextField("", text: Binding(
                get: { code },
                set: { code = String($0.filter(\.isNumber).prefix(length)) }
            ))
            .keyboardType(.numberPad)
            .textContentType(.oneTimeCode)
            .focused($focused)
            .opacity(0.02)
            .accessibilityLabel(Text("liquid.code.label"))

            HStack(spacing: CYDS.Space.x2) {
                ForEach(0..<length, id: \.self) { index in
                    if length == 6 && index == 3 {
                        Text(verbatim: "-")
                            .foregroundStyle(CYDS.Tone.text3)
                            .accessibilityHidden(true)
                    }
                    cell(index)
                }
            }
            .allowsHitTesting(false)
        }
        .contentShape(Rectangle())
        .onTapGesture { focused = true }
        .onAppear { focused = true }
    }

    private func cell(_ index: Int) -> some View {
        let chars = Array(code)
        let isActive = focused && index == min(chars.count, length - 1)
        return ZStack {
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(isActive ? CYDS.Tone.fieldFocused : CYDS.Tone.card)
            if index < chars.count {
                Text(String(chars[index]))
                    .cyText(.numericTitle)
                    .foregroundStyle(CYDS.Tone.text)
            } else if isActive {
                Rectangle()
                    .fill(CYDS.Tone.text)
                    .frame(width: 2, height: 26)
            }
        }
        .frame(width: 44, height: 56)
        .animation(CYLiquid.spring, value: isActive)
        .accessibilityHidden(true)
    }
}

// MARK: - Search sheet + picker sheet

struct CYSearchSheet<Results: View>: View {
    @Binding private var text: String
    private let prompt: LocalizedStringKey
    private let onClose: () -> Void
    private let results: Results
    @FocusState private var focused: Bool

    init(text: Binding<String>, prompt: LocalizedStringKey, onClose: @escaping () -> Void, @ViewBuilder results: () -> Results) {
        self._text = text
        self.prompt = prompt
        self.onClose = onClose
        self.results = results()
    }

    var body: some View {
        VStack(spacing: CYDS.Space.x4) {
            HStack(spacing: CYDS.Space.x3) {
                HStack(spacing: CYDS.Space.x3) {
                    Image(systemName: "magnifyingglass")
                        .font(.body.weight(.medium))
                        .foregroundStyle(CYDS.Tone.text)
                        .accessibilityHidden(true)
                    TextField(prompt, text: $text)
                        .focused($focused)
                        .submitLabel(.search)
                        .foregroundStyle(CYDS.Tone.text)
                }
                .padding(.horizontal, CYDS.Space.x4)
                .frame(height: 48)
                .overlay(Capsule().strokeBorder(CYDS.Tone.hairline, lineWidth: 0.5))
                CYGlassIconButton(systemImage: "xmark", label: "liquid.close", action: onClose)
            }
            ScrollView {
                VStack(spacing: CYDS.Space.x3) {
                    if text.isEmpty {
                        CYGroupedCard {
                            CYCardRow(systemImage: "magnifyingglass", title: "liquid.search.empty")
                        }
                    } else {
                        results
                    }
                }
            }
            .scrollDismissesKeyboard(.interactively)
        }
        .padding(.horizontal, CYDS.Space.pageX)
        .padding(.top, CYDS.Space.x5)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(CYDS.Tone.card.ignoresSafeArea())
        .presentationCornerRadius(CYLiquid.sheetRadius)
        .presentationBackground(CYDS.Tone.card)
        .preferredColorScheme(.dark)
        .onAppear { focused = true }
    }
}

struct CYPickerSheet<ID: Hashable>: View {
    private let title: LocalizedStringKey
    private let options: [(id: ID, title: String, detail: String?)]
    @Binding private var selection: ID?
    private let onClose: () -> Void
    @State private var query = ""

    init(title: LocalizedStringKey, options: [(id: ID, title: String, detail: String?)], selection: Binding<ID?>, onClose: @escaping () -> Void) {
        self.title = title
        self.options = options
        self._selection = selection
        self.onClose = onClose
    }

    private var filtered: [(id: ID, title: String, detail: String?)] {
        let needle = query.trimmingCharacters(in: .whitespaces)
        guard !needle.isEmpty else { return options }
        return options.filter {
            $0.title.localizedCaseInsensitiveContains(needle) || ($0.detail?.localizedCaseInsensitiveContains(needle) ?? false)
        }
    }

    var body: some View {
        VStack(spacing: CYDS.Space.x4) {
            HStack(spacing: CYDS.Space.x3) {
                HStack(spacing: CYDS.Space.x3) {
                    Image(systemName: "magnifyingglass")
                        .font(.body.weight(.medium))
                        .foregroundStyle(CYDS.Tone.text)
                        .accessibilityHidden(true)
                    TextField(title, text: $query)
                        .foregroundStyle(CYDS.Tone.text)
                }
                .padding(.horizontal, CYDS.Space.x4)
                .frame(height: 48)
                .overlay(Capsule().strokeBorder(CYDS.Tone.hairline, lineWidth: 0.5))
                CYGlassIconButton(systemImage: "xmark", label: "liquid.close", action: onClose)
            }
            ScrollView {
                CYGroupedCard {
                    ForEach(filtered, id: \.id) { option in
                        Button {
                            selection = option.id
                            onClose()
                        } label: {
                            HStack {
                                Text(verbatim: option.title)
                                    .cyText(.bodyCompact)
                                    .foregroundStyle(CYDS.Tone.text)
                                Spacer(minLength: CYDS.Space.x2)
                                if let detail = option.detail {
                                    Text(verbatim: detail)
                                        .cyText(.bodyCompact)
                                        .foregroundStyle(CYDS.Tone.text2)
                                }
                            }
                            .padding(.horizontal, CYDS.Space.x4)
                            .frame(minHeight: CYLiquid.rowHeight)
                            .background {
                                if selection == option.id {
                                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                                        .fill(CYDS.Tone.raised)
                                        .padding(.horizontal, CYDS.Space.x2)
                                }
                            }
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(CYLiquidRowStyle())
                        .accessibilityAddTraits(selection == option.id ? .isSelected : [])
                    }
                }
            }
            .scrollDismissesKeyboard(.interactively)
        }
        .padding(.horizontal, CYDS.Space.pageX)
        .padding(.top, CYDS.Space.x5)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(CYDS.Tone.card.ignoresSafeArea())
        .presentationCornerRadius(CYLiquid.sheetRadius)
        .presentationBackground(CYDS.Tone.card)
        .preferredColorScheme(.dark)
    }
}

#Preview("Liquid Dark") {
    NavigationStack {
        ScrollView {
            VStack(spacing: CYDS.Space.x4) {
                CYCapsuleActionRow(systemImage: "location.fill", title: "Location", actionTitle: "Open Map") {}
                CYGroupedCard {
                    CYCardRow(systemImage: "doc.text.fill", title: "Terms", action: {})
                    CYCardRow(systemImage: "lock.fill", title: "Privacy", action: {})
                }
                CYCodeField(code: .constant("12"))
            }
            .padding(.horizontal, CYDS.Space.pageX)
        }
        .cyLargeTitle("Check your messages", subtitle: "Enter the code we sent you")
        .cyBottomCTA {
            Button("Continue") {}.buttonStyle(CYDSButtonStyle(kind: .primary))
        }
        .cyLiquidCanvas()
    }
}
