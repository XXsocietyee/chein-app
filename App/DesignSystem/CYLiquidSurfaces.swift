import SwiftUI

// Liquid Dark surfaces (design system v3 §11, docs/cloud-1209/std-refs.md §Components 2, 6, 10–13).
// Tokens and the press style: CYLiquidTokens.swift.

// MARK: - Inline links

/// Text whose markdown links (`[Learn more](chein://…)`) take the Liquid link colour. A verbatim string is parsed
/// as markdown too, so server copy with links works; plain text stays plain.
private func cyLiquidRichText(_ key: LocalizedStringKey) -> Text { Text(key) }

private func cyLiquidRichText(verbatim string: String) -> Text {
    if let attributed = try? AttributedString(markdown: string) { return Text(attributed) }
    return Text(verbatim: string)
}

/// Routes taps on inline links to `onLink` instead of opening them (when set).
private struct CYLiquidLinkHandler: ViewModifier {
    let onLink: ((URL) -> Void)?

    @ViewBuilder
    func body(content: Content) -> some View {
        if let onLink {
            content.environment(\.openURL, OpenURLAction { url in
                onLink(url)
                return .handled
            })
        } else {
            content
        }
    }
}

// MARK: - 2. CYLargeTitleHeader

/// The page header (`1694`, `1700`, `1706`, `1709`): left-aligned 34 pt bold title (2–3 lines fine), a 15 pt grey
/// subtitle 4 pt under it, inline `#5E8BFF` links inside the subtitle. Use alone, or through `CYLargeTitleScroll`,
/// which collapses it into a centred inline title on scroll (`1707` → `1708`).
struct CYLargeTitleHeader: View {
    private let title: Text
    private let subtitle: Text?
    private let onLink: ((URL) -> Void)?

    @CYLiquidInkReader private var ink

    init(_ title: LocalizedStringKey, subtitle: LocalizedStringKey? = nil, onLink: ((URL) -> Void)? = nil) {
        self.title = Text(title)
        self.subtitle = subtitle.map { cyLiquidRichText($0) }
        self.onLink = onLink
    }

    init(verbatim title: String, subtitle: String? = nil, onLink: ((URL) -> Void)? = nil) {
        self.title = Text(verbatim: title)
        self.subtitle = subtitle.flatMap { $0.isEmpty ? nil : cyLiquidRichText(verbatim: $0) }
        self.onLink = onLink
    }

    init(title: Text, subtitle: Text? = nil, onLink: ((URL) -> Void)? = nil) {
        self.title = title
        self.subtitle = subtitle
        self.onLink = onLink
    }

    var body: some View {
        VStack(alignment: .leading, spacing: CYDS.Space.x1) {
            title
                .cyText(.display)
                .foregroundStyle(ink.text)
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
            if let subtitle {
                subtitle
                    .cyText(.bodyCompact)
                    .foregroundStyle(ink.text2)
                    .tint(CYDS.Liquid.inlineLink)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .modifier(CYLiquidLinkHandler(onLink: onLink))
    }
}

private struct CYLargeTitleBottomKey: PreferenceKey {
    static let defaultValue: CGFloat = .infinity
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) { value = nextValue() }
}

/// A scrolling page under a `CYLargeTitleHeader`. When the large title has scrolled away, a centred 17 pt inline
/// title fades in over a progressive blur band (`1707` → `1708`). Inside a navigation stack the inline title is the
/// bar's principal item over the bar's soft scroll edge; standalone (`inNavigationBar: false`) the component draws
/// its own band. Content is laid out with the Liquid margins (16 pt sides, 24 pt between groups).
struct CYLargeTitleScroll<Content: View>: View {
    private let title: Text
    private let subtitle: Text?
    private let onLink: ((URL) -> Void)?
    private let inNavigationBar: Bool
    private let content: Content

    @State private var collapsed = false
    @QuestifyReduceMotion private var reduceMotion
    @CYLiquidInkReader private var ink

    private static var space: String { "cy.liquid.largeTitle" }

    init(
        _ title: LocalizedStringKey,
        subtitle: LocalizedStringKey? = nil,
        inNavigationBar: Bool = true,
        onLink: ((URL) -> Void)? = nil,
        @ViewBuilder content: () -> Content
    ) {
        self.title = Text(title)
        self.subtitle = subtitle.map { cyLiquidRichText($0) }
        self.onLink = onLink
        self.inNavigationBar = inNavigationBar
        self.content = content()
    }

    init(
        title: Text,
        subtitle: Text? = nil,
        inNavigationBar: Bool = true,
        onLink: ((URL) -> Void)? = nil,
        @ViewBuilder content: () -> Content
    ) {
        self.title = title
        self.subtitle = subtitle
        self.onLink = onLink
        self.inNavigationBar = inNavigationBar
        self.content = content()
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: CYDS.Liquid.groupGap) {
                CYLargeTitleHeader(title: title, subtitle: subtitle, onLink: onLink)
                    .background {
                        GeometryReader { proxy in
                            Color.clear.preference(
                                key: CYLargeTitleBottomKey.self,
                                value: proxy.frame(in: .named(Self.space)).maxY
                            )
                        }
                    }
                content
            }
            .padding(.horizontal, CYDS.Liquid.margin)
            .padding(.top, CYDS.Space.x2)
            .padding(.bottom, CYDS.Liquid.groupGap)
        }
        .coordinateSpace(name: Self.space)
        .scrollDismissesKeyboard(.interactively)
        .onPreferenceChange(CYLargeTitleBottomKey.self) { bottom in
            let next = bottom < CYDS.Space.x2
            guard next != collapsed else { return }
            withAnimation(reduceMotion ? CYMotion.fade : CYMotion.Strength.soft.animation) { collapsed = next }
        }
        .overlay(alignment: .top) {
            if !inNavigationBar {
                title
                    .cyText(.body, weight: .semibold)
                    .foregroundStyle(ink.text)
                    .lineLimit(2)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, CYDS.Liquid.circleButton + CYDS.Liquid.margin * 2)
                    .frame(maxWidth: .infinity, minHeight: CYDS.Size.control)
                    .background {
                        CYTopBlurBand()
                            .padding(.bottom, -CYDS.Space.x6)
                            .ignoresSafeArea(edges: .top)
                    }
                    .opacity(collapsed ? 1 : 0)
                    .accessibilityHidden(true)
            }
        }
        .modifier(CYLargeTitleInlineTitle(title: title, collapsed: collapsed, enabled: inNavigationBar))
    }
}

/// The navigation-bar form of the collapsed title: the principal item fades in; the bar keeps its soft scroll edge.
private struct CYLargeTitleInlineTitle: ViewModifier {
    let title: Text
    let collapsed: Bool
    let enabled: Bool

    @ViewBuilder
    func body(content: Content) -> some View {
        if enabled {
            content
                .toolbar {
                    ToolbarItem(placement: .principal) {
                        title
                            .cyText(.body, weight: .semibold)
                            .lineLimit(1)
                            .opacity(collapsed ? 1 : 0)
                            .accessibilityHidden(!collapsed)
                    }
                }
                .cyTransparentEdgeNav(progressiveBlur: true)
        } else {
            content
        }
    }
}

/// A top band that blurs and darkens what scrolls under it, strongest at the top and fading out downwards (the
/// progressive blur of `1707`–`1708`). Reduce Transparency: a solid fade instead of the material.
struct CYTopBlurBand: View {
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    var body: some View {
        ZStack {
            if !reduceTransparency {
                Rectangle()
                    .fill(.ultraThinMaterial)
                    .mask {
                        LinearGradient(
                            stops: [
                                .init(color: .black, location: 0),
                                .init(color: .black, location: 0.5),
                                .init(color: .clear, location: 1),
                            ],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    }
            }
            LinearGradient(
                colors: [CYDS.Tone.bg.opacity(reduceTransparency ? 0.95 : 0.6), CYDS.Tone.bg.opacity(0)],
                startPoint: .top,
                endPoint: .bottom
            )
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

// MARK: - 6. CYGroupedCard and its rows

/// One big card holding rows (`1701`, `1704`, `1706`, `1707`): `#1C1C1E`, radius 24, no dividers (spacing separates
/// rows). Put `CYGroupedRow`, `CYInfoRow` or `CYChecklistRow` inside. The page supplies the 16 pt side margin.
struct CYGroupedCard<Content: View>: View {
    private let title: Text?
    private let content: Content

    @CYLiquidInkReader private var ink

    init(_ title: LocalizedStringKey? = nil, @ViewBuilder content: () -> Content) {
        self.title = title.map { Text($0) }
        self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: CYDS.Space.x2) {
            if let title {
                title
                    .cyText(.label)
                    .foregroundStyle(ink.text2)
                    .padding(.horizontal, CYDS.Space.x1)
                    .accessibilityAddTraits(.isHeader)
            }
            VStack(alignment: .leading, spacing: 0) {
                content
            }
            .padding(CYDS.Space.x2)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(ink.card, in: RoundedRectangle(cornerRadius: CYDS.Liquid.cardRadius, style: .continuous))
        }
    }
}

/// The row press: a lighter inset rounded highlight while pressed or selected (`1701` "Alaska"), plus the light haptic.
struct CYGroupedRowPressStyle: ButtonStyle {
    var isSelected: Bool = false

    func makeBody(configuration: Configuration) -> some View {
        CYGroupedRowPressBody(configuration: configuration, isSelected: isSelected)
    }
}

private struct CYGroupedRowPressBody: View {
    let configuration: ButtonStyleConfiguration
    let isSelected: Bool

    @Environment(\.isEnabled) private var isEnabled
    @QuestifyReduceMotion private var reduceMotion

    var body: some View {
        let pressed = configuration.isPressed && isEnabled
        return configuration.label
            .background {
                RoundedRectangle(cornerRadius: CYDS.Liquid.rowHighlightRadius, style: .continuous)
                    .fill(CYDS.Liquid.iconCircle)
                    .opacity(pressed || isSelected ? 1 : 0)
            }
            .opacity(isEnabled ? 1 : 0.5)
            .animation(reduceMotion ? nil : CYMotion.press, value: pressed)
            .cyHaptic(.impactLight, trigger: pressed, where: CYHapticTransition.turnedOn)
    }
}

/// A grouped row (`1707`): 44 pt symbol in a `#2C2C2E` circle, 17 pt title, optional grey value and chevron.
/// At least 64 pt tall. `isSelected` keeps the inset highlight (pickers).
struct CYGroupedRow: View {
    private let title: Text
    private let systemImage: String?
    private let subtitle: Text?
    private let value: Text?
    private let chevron: Bool
    private let isSelected: Bool
    private let action: () -> Void

    init(
        _ title: LocalizedStringKey,
        systemImage: String? = nil,
        subtitle: LocalizedStringKey? = nil,
        value: Text? = nil,
        chevron: Bool = true,
        isSelected: Bool = false,
        action: @escaping () -> Void
    ) {
        self.title = Text(title)
        self.systemImage = systemImage
        self.subtitle = subtitle.map { Text($0) }
        self.value = value
        self.chevron = chevron
        self.isSelected = isSelected
        self.action = action
    }

    init(
        verbatim title: String,
        systemImage: String? = nil,
        subtitle: String? = nil,
        value: Text? = nil,
        chevron: Bool = true,
        isSelected: Bool = false,
        action: @escaping () -> Void
    ) {
        self.title = Text(verbatim: title)
        self.systemImage = systemImage
        self.subtitle = subtitle.flatMap { $0.isEmpty ? nil : Text(verbatim: $0) }
        self.value = value
        self.chevron = chevron
        self.isSelected = isSelected
        self.action = action
    }

    var body: some View {
        Button(action: action) {
            CYGroupedRowLabel(title: title, systemImage: systemImage, subtitle: subtitle, value: value, chevron: chevron)
        }
        .buttonStyle(CYGroupedRowPressStyle(isSelected: isSelected))
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

/// The row artwork alone, for a `NavigationLink` label (`.buttonStyle(CYGroupedRowPressStyle())` on the link).
struct CYGroupedRowLabel: View {
    let title: Text
    var systemImage: String? = nil
    var subtitle: Text? = nil
    var value: Text? = nil
    var chevron: Bool = true

    @CYLiquidInkReader private var ink
    @ScaledMetric(relativeTo: .body) private var iconSide: CGFloat = CYDS.Liquid.rowIcon

    var body: some View {
        HStack(spacing: CYDS.Space.x4) {
            if let systemImage {
                Image(systemName: systemImage)
                    .cyText(.body, weight: .medium)
                    .foregroundStyle(ink.text)
                    .frame(width: iconSide, height: iconSide)
                    .background(CYDS.Liquid.iconCircle, in: Circle())
                    .accessibilityHidden(true)
            }
            VStack(alignment: .leading, spacing: 2) {
                title
                    .cyText(.body)
                    .foregroundStyle(ink.text)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                if let subtitle {
                    subtitle
                        .cyText(.meta)
                        .foregroundStyle(ink.text2)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            Spacer(minLength: CYDS.Space.x2)
            if let value {
                value
                    .cyText(.bodyCompact)
                    .foregroundStyle(ink.text2)
                    .multilineTextAlignment(.trailing)
            }
            if chevron {
                Image(systemName: "chevron.right")
                    .cyText(.meta, weight: .semibold)
                    .foregroundStyle(ink.text3)
                    .accessibilityHidden(true)
            }
        }
        .padding(.horizontal, CYDS.Space.x3)
        .padding(.vertical, CYDS.Space.x2)
        .frame(maxWidth: .infinity, minHeight: CYDS.Liquid.rowHeight, alignment: .leading)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }
}

/// The info-card row (`1706`): leading 24 pt symbol, 17 pt title, 15 pt grey body with inline links.
struct CYInfoRow: View {
    private let systemImage: String
    private let title: Text
    private let message: Text
    private let onLink: ((URL) -> Void)?

    @CYLiquidInkReader private var ink

    init(systemImage: String, title: LocalizedStringKey, message: LocalizedStringKey, onLink: ((URL) -> Void)? = nil) {
        self.systemImage = systemImage
        self.title = Text(title)
        self.message = cyLiquidRichText(message)
        self.onLink = onLink
    }

    init(systemImage: String, verbatimTitle: String, verbatimMessage: String, onLink: ((URL) -> Void)? = nil) {
        self.systemImage = systemImage
        self.title = Text(verbatim: verbatimTitle)
        self.message = cyLiquidRichText(verbatim: verbatimMessage)
        self.onLink = onLink
    }

    var body: some View {
        HStack(alignment: .top, spacing: CYDS.Space.x4) {
            Image(systemName: systemImage)
                .cyText(.sectionTitle, weight: .medium)
                .foregroundStyle(ink.text)
                .frame(width: 28)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: CYDS.Space.x1) {
                title
                    .cyText(.body, weight: .medium)
                    .foregroundStyle(ink.text)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
                message
                    .cyText(.bodyCompact)
                    .foregroundStyle(ink.text2)
                    .tint(CYDS.Liquid.inlineLink)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(CYDS.Space.x3)
        .modifier(CYLiquidLinkHandler(onLink: onLink))
    }
}

/// The checklist row (`1704`): `checkmark` + a 17 pt line.
struct CYChecklistRow: View {
    private let text: Text

    @CYLiquidInkReader private var ink

    init(_ text: LocalizedStringKey) {
        self.text = Text(text)
    }

    init(verbatim text: String) {
        self.text = Text(verbatim: text)
    }

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: CYDS.Space.x4) {
            Image(systemName: "checkmark")
                .cyText(.body, weight: .semibold)
                .foregroundStyle(ink.text)
                .accessibilityHidden(true)
            text
                .cyText(.body)
                .foregroundStyle(ink.text)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, CYDS.Space.x3)
        .padding(.vertical, CYDS.Space.x3)
        .accessibilityElement(children: .combine)
    }
}

// MARK: - 10. Empty state

/// The Liquid empty state (`1685` "No Bookmarks Yet"): inside a big 32-radius hairline card that fills the content
/// area, a symbol in a circle, a 22 pt bold title, a 15 pt grey body, "or", and one secondary capsule.
struct CYLiquidEmptyState: View {
    private let systemImage: String
    private let title: Text
    private let message: Text?
    private let actionTitle: LocalizedStringKey?
    private let showsOr: Bool
    private let titleIdentifier: String?
    private let actionIdentifier: String?
    private let action: (() -> Void)?

    @CYLiquidInkReader private var ink

    init(
        systemImage: String,
        title: LocalizedStringKey,
        message: LocalizedStringKey? = nil,
        actionTitle: LocalizedStringKey? = nil,
        showsOr: Bool = true,
        titleIdentifier: String? = nil,
        actionIdentifier: String? = nil,
        action: (() -> Void)? = nil
    ) {
        self.systemImage = systemImage
        self.title = Text(title)
        self.message = message.map { Text($0) }
        self.actionTitle = actionTitle
        self.showsOr = showsOr
        self.titleIdentifier = titleIdentifier
        self.actionIdentifier = actionIdentifier
        self.action = action
    }

    var body: some View {
        VStack(spacing: CYDS.Space.x3) {
            Image(systemName: systemImage)
                .cyText(.body, weight: .semibold)
                .foregroundStyle(ink.text)
                .frame(width: CYDS.Liquid.circleButton, height: CYDS.Liquid.circleButton)
                .background(CYDS.Liquid.iconCircle, in: Circle())
                .accessibilityHidden(true)
            title
                .cyText(.sheetTitle)
                .foregroundStyle(ink.text)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
                .cyIdentifier(titleIdentifier)
            if let message {
                message
                    .cyText(.bodyCompact)
                    .foregroundStyle(ink.text2)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if let actionTitle, let action {
                if showsOr {
                    Text("liquid.empty.or")
                        .cyText(.bodyCompact)
                        .foregroundStyle(ink.text2)
                        .padding(.vertical, CYDS.Space.x2)
                }
                CYSecondaryButton(actionTitle, fullWidth: false, action: action)
                    .cyIdentifier(actionIdentifier)
                    .padding(.top, showsOr ? 0 : CYDS.Space.x2)
            }
        }
        .padding(.horizontal, CYDS.Space.x6)
        .padding(.vertical, CYDS.Space.x8 + CYDS.Space.x2)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .overlay {
            RoundedRectangle(cornerRadius: CYDS.Liquid.tileRadius, style: .continuous)
                .strokeBorder(CYDS.Tone.hairline, lineWidth: CYDS.Size.hairline)
                .allowsHitTesting(false)
        }
        .accessibilityElement(children: .contain)
    }
}

// MARK: - 11. Tiles, range capsule, timeline

/// A square-ish tile (`1681`, `1684` Documents / Packing list): radius 32, symbol top-left, 20 pt semibold title
/// bottom-left. Pair two with `CYTilePair`.
struct CYTile: View {
    private let systemImage: String
    private let title: Text
    private let action: () -> Void

    @CYLiquidInkReader private var ink

    init(_ title: LocalizedStringKey, systemImage: String, action: @escaping () -> Void) {
        self.systemImage = systemImage
        self.title = Text(title)
        self.action = action
    }

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 0) {
                Image(systemName: systemImage)
                    .cyText(.sectionTitle, weight: .medium)
                    .accessibilityHidden(true)
                Spacer(minLength: CYDS.Space.x4)
                title
                    .cyText(.sectionTitle)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .foregroundStyle(ink.text)
            .padding(CYDS.Space.x4)
            .frame(maxWidth: .infinity, minHeight: CYDS.Liquid.tileHeight, alignment: .leading)
            .background(ink.card, in: RoundedRectangle(cornerRadius: CYDS.Liquid.tileRadius, style: .continuous))
            .contentShape(RoundedRectangle(cornerRadius: CYDS.Liquid.tileRadius, style: .continuous))
        }
        .buttonStyle(CYLiquidPressStyle())
    }
}

/// Two tiles side by side, equal width.
struct CYTilePair<Content: View>: View {
    private let content: Content

    init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    var body: some View {
        HStack(alignment: .top, spacing: CYDS.Liquid.margin) {
            content
        }
    }
}

/// Date – nights – date in one capsule, the two ends as inner pills (`1681`). Pass formatted strings
/// (`LocaleDisplay`); the middle is plain text.
struct CYRangeCapsule: View {
    private let start: Text
    private let middle: Text
    private let end: Text

    @CYLiquidInkReader private var ink

    init(start: Text, middle: Text, end: Text) {
        self.start = start
        self.middle = middle
        self.end = end
    }

    var body: some View {
        HStack(spacing: CYDS.Space.x2) {
            pill(start)
            Spacer(minLength: CYDS.Space.x1)
            middle
                .cyText(.bodyCompact, monospacedDigit: true)
                .foregroundStyle(ink.text)
                .multilineTextAlignment(.center)
            Spacer(minLength: CYDS.Space.x1)
            pill(end)
        }
        .padding(CYDS.Space.x2)
        .frame(maxWidth: .infinity)
        .background(ink.card, in: Capsule())
        .accessibilityElement(children: .combine)
    }

    private func pill(_ text: Text) -> some View {
        text
            .cyText(.bodyCompact, weight: .medium, monospacedDigit: true)
            .foregroundStyle(ink.text)
            .padding(.horizontal, CYDS.Space.x4)
            .frame(minHeight: CYDS.Size.control)
            .background(ink.fieldFocused, in: Capsule())
    }
}

/// One node of a timeline (`1681`): a round 40 pt icon on a hairline spine, title and subtitle beside it, and an
/// optional accessory under them (for example `CYTimelineAddButton`). The last node draws no spine below it.
struct CYTimelineNode<Accessory: View>: View {
    private let systemImage: String
    private let title: Text
    private let subtitle: Text?
    private let isLast: Bool
    private let accessory: Accessory

    @CYLiquidInkReader private var ink
    @ScaledMetric(relativeTo: .body) private var node: CGFloat = CYDS.Liquid.timelineNode

    init(
        verbatim title: String,
        subtitle: String? = nil,
        systemImage: String,
        isLast: Bool = false,
        @ViewBuilder accessory: () -> Accessory
    ) {
        self.systemImage = systemImage
        self.title = Text(verbatim: title)
        self.subtitle = subtitle.flatMap { $0.isEmpty ? nil : Text(verbatim: $0) }
        self.isLast = isLast
        self.accessory = accessory()
    }

    init(
        _ title: LocalizedStringKey,
        subtitle: LocalizedStringKey? = nil,
        systemImage: String,
        isLast: Bool = false,
        @ViewBuilder accessory: () -> Accessory
    ) {
        self.systemImage = systemImage
        self.title = Text(title)
        self.subtitle = subtitle.map { Text($0) }
        self.isLast = isLast
        self.accessory = accessory()
    }

    var body: some View {
        HStack(alignment: .top, spacing: CYDS.Space.x4) {
            VStack(spacing: 0) {
                Image(systemName: systemImage)
                    .cyText(.bodyCompact, weight: .medium)
                    .foregroundStyle(ink.text)
                    .frame(width: node, height: node)
                    .background(ink.card, in: Circle())
                    .accessibilityHidden(true)
                if !isLast {
                    Rectangle()
                        .fill(CYDS.Tone.hairline)
                        .frame(width: CYDS.Size.hairline * 2)
                        .frame(maxHeight: .infinity)
                }
            }
            VStack(alignment: .leading, spacing: CYDS.Space.x1) {
                title
                    .cyText(.body, weight: .medium)
                    .foregroundStyle(ink.text)
                    .fixedSize(horizontal: false, vertical: true)
                if let subtitle {
                    subtitle
                        .cyText(.meta)
                        .foregroundStyle(ink.text2)
                        .fixedSize(horizontal: false, vertical: true)
                }
                accessory
                    .padding(.top, CYDS.Space.x1)
            }
            .padding(.top, CYDS.Space.x2)
            .padding(.bottom, isLast ? 0 : CYDS.Space.x5)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

extension CYTimelineNode where Accessory == EmptyView {
    init(verbatim title: String, subtitle: String? = nil, systemImage: String, isLast: Bool = false) {
        self.init(verbatim: title, subtitle: subtitle, systemImage: systemImage, isLast: isLast) { EmptyView() }
    }

    init(_ title: LocalizedStringKey, subtitle: LocalizedStringKey? = nil, systemImage: String, isLast: Bool = false) {
        self.init(title, subtitle: subtitle, systemImage: systemImage, isLast: isLast) { EmptyView() }
    }
}

/// The inline "+ Add information" capsule of a timeline node.
struct CYTimelineAddButton: View {
    private let title: LocalizedStringKey
    private let action: () -> Void

    @CYLiquidInkReader private var ink

    init(_ title: LocalizedStringKey = "liquid.timeline.addInfo", action: @escaping () -> Void) {
        self.title = title
        self.action = action
    }

    var body: some View {
        Button(action: action) {
            Label { Text(title) } icon: { Image(systemName: "plus") }
                .cyText(.bodyCompact, weight: .medium)
                .foregroundStyle(ink.text)
                .padding(.horizontal, CYDS.Space.x4)
                .frame(minHeight: CYDS.Size.control)
                .background(ink.card, in: Capsule())
                .contentShape(Capsule())
        }
        .buttonStyle(CYLiquidPressStyle())
    }
}

// MARK: - 12. Floating bottom bar

/// One segment of `CYFloatingBottomBar`.
struct CYFloatingBarTab: Identifiable {
    let id: String
    let systemImage: String
    let label: LocalizedStringKey

    init(id: String, systemImage: String, label: LocalizedStringKey) {
        self.id = id
        self.systemImage = systemImage
        self.label = label
    }
}

/// One round or capsule action of `CYFloatingBottomBar`.
struct CYFloatingBarAction {
    let systemImage: String
    let label: LocalizedStringKey
    let action: () -> Void

    init(systemImage: String, label: LocalizedStringKey, action: @escaping () -> Void) {
        self.systemImage = systemImage
        self.label = label
        self.action = action
    }
}

/// The floating bottom bar (`1681`, `1684`): left, a capsule segmented tab (home / map) whose selected pill slides
/// on the standard spring; right, a round secondary (sparkle) and a filled capsule "+" primary. All of it floats
/// 16 pt above the home indicator with no full-width bar behind it. For a screen's own mode switch; the app's root
/// tabs stay the native `TabView`.
struct CYFloatingBottomBar: View {
    @Binding private var selection: String
    private let tabs: [CYFloatingBarTab]
    private let secondary: CYFloatingBarAction?
    private let primary: CYFloatingBarAction?

    @Namespace private var pill
    @QuestifyReduceMotion private var reduceMotion
    @CYLiquidInkReader private var ink
    @ScaledMetric(relativeTo: .body) private var height: CGFloat = CYDS.Liquid.circleButton

    init(selection: Binding<String>, tabs: [CYFloatingBarTab], secondary: CYFloatingBarAction? = nil, primary: CYFloatingBarAction? = nil) {
        self._selection = selection
        self.tabs = tabs
        self.secondary = secondary
        self.primary = primary
    }

    var body: some View {
        HStack(spacing: CYDS.Space.x3) {
            if !tabs.isEmpty {
                segments
            }
            Spacer(minLength: 0)
            if let secondary {
                CYCircleButton(systemImage: secondary.systemImage, label: secondary.label, action: secondary.action)
            }
            if let primary {
                Button(action: primary.action) {
                    Image(systemName: primary.systemImage)
                        .cyText(.body, weight: .semibold)
                        .foregroundStyle(ink.onAccent)
                        .frame(minWidth: height * 1.5, minHeight: height)
                        .background(ink.accent, in: Capsule())
                        .contentShape(Capsule())
                }
                .buttonStyle(CYLiquidPressStyle())
                .accessibilityLabel(Text(primary.label))
            }
        }
        .padding(.horizontal, CYDS.Liquid.margin)
        .padding(.bottom, CYDS.Space.x2)
        .animation(reduceMotion ? nil : CYMotion.Strength.standard.animation, value: selection)
        .cyHaptic(.selection, trigger: selection)
    }

    private var segments: some View {
        HStack(spacing: 0) {
            ForEach(tabs) { tab in
                let selected = tab.id == selection
                Button {
                    selection = tab.id
                } label: {
                    Image(systemName: tab.systemImage)
                        .cyText(.body, weight: .medium)
                        .foregroundStyle(selected ? ink.text : ink.text2)
                        .frame(minWidth: height * 1.25, minHeight: height - CYDS.Space.x2)
                        .background {
                            if selected {
                                Capsule()
                                    .fill(ink.fieldFocused)
                                    .matchedGeometryEffect(id: "selected", in: pill)
                            }
                        }
                        .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Text(tab.label))
                .accessibilityAddTraits(selected ? .isSelected : [])
            }
        }
        .padding(CYDS.Space.x1)
        .background(ink.card, in: Capsule())
        .overlay { Capsule().strokeBorder(CYDS.Liquid.stroke, lineWidth: CYDS.Size.hairline) }
    }
}

// MARK: - 13. Capsule action rows

/// A capsule row with a leading symbol and label and a trailing inner pill action (`1682` "Open Map",
/// "+ Add Date").
struct CYCapsuleActionRow: View {
    private let systemImage: String
    private let title: Text
    private let actionTitle: Text
    private let actionSystemImage: String?
    private let action: () -> Void

    @CYLiquidInkReader private var ink

    init(
        _ title: LocalizedStringKey,
        systemImage: String,
        actionTitle: LocalizedStringKey,
        actionSystemImage: String? = nil,
        action: @escaping () -> Void
    ) {
        self.systemImage = systemImage
        self.title = Text(title)
        self.actionTitle = Text(actionTitle)
        self.actionSystemImage = actionSystemImage
        self.action = action
    }

    init(
        _ title: LocalizedStringKey,
        systemImage: String,
        verbatimActionTitle: String,
        actionSystemImage: String? = nil,
        action: @escaping () -> Void
    ) {
        self.systemImage = systemImage
        self.title = Text(title)
        self.actionTitle = Text(verbatim: verbatimActionTitle)
        self.actionSystemImage = actionSystemImage
        self.action = action
    }

    var body: some View {
        HStack(spacing: CYDS.Space.x3) {
            Image(systemName: systemImage)
                .cyText(.body, weight: .medium)
                .foregroundStyle(ink.text)
                .frame(minWidth: CYDS.Space.x6)
                .accessibilityHidden(true)
            title
                .cyText(.body)
                .foregroundStyle(ink.text)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: CYDS.Space.x2)
            Button(action: action) {
                HStack(spacing: CYDS.Space.x1 + 2) {
                    if let actionSystemImage {
                        Image(systemName: actionSystemImage)
                            .accessibilityHidden(true)
                    }
                    actionTitle
                }
                .cyText(.bodyCompact, weight: .medium)
                .foregroundStyle(ink.text)
                .padding(.horizontal, CYDS.Space.x4)
                .frame(minHeight: CYDS.Size.control)
                .background(ink.fieldFocused, in: Capsule())
                .contentShape(Capsule())
            }
            .buttonStyle(CYLiquidPressStyle())
        }
        .padding(.leading, CYDS.Liquid.margin + 2)
        .padding(.trailing, CYDS.Space.x2)
        .padding(.vertical, CYDS.Space.x2)
        .frame(maxWidth: .infinity, minHeight: CYDS.Liquid.fieldHeight)
        .background(ink.card, in: Capsule())
    }
}

/// A multi-line section of a capsule form (`1682` Link / Description): a 28-radius card with a symbol + label row
/// and the field inside.
struct CYCapsuleFieldCard<Content: View>: View {
    private let systemImage: String
    private let title: Text
    private let content: Content

    @CYLiquidInkReader private var ink

    init(_ title: LocalizedStringKey, systemImage: String, @ViewBuilder content: () -> Content) {
        self.systemImage = systemImage
        self.title = Text(title)
        self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: CYDS.Space.x3) {
            Label { title } icon: { Image(systemName: systemImage) }
                .cyText(.body)
                .foregroundStyle(ink.text)
                .accessibilityAddTraits(.isHeader)
            content
        }
        .padding(CYDS.Liquid.margin)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(ink.card, in: RoundedRectangle(cornerRadius: CYDS.Liquid.actionCardRadius, style: .continuous))
    }
}

#Preview("Liquid surfaces") {
    CYLargeTitleScroll("liquid.gallery.title", subtitle: "liquid.gallery.subtitle", inNavigationBar: false) {
        CYGroupedCard {
            CYGroupedRow("liquid.gallery.row.terms", systemImage: "doc.text") {}
            CYGroupedRow("liquid.gallery.row.selected", systemImage: "checkmark.circle", chevron: false, isSelected: true) {}
        }
        CYGroupedCard {
            CYInfoRow(systemImage: "umbrella", title: "liquid.gallery.info.title", message: "liquid.gallery.info.body")
            CYChecklistRow("liquid.gallery.check.one")
        }
        CYTilePair {
            CYTile("liquid.gallery.tile.tickets", systemImage: "ticket") {}
            CYTile("liquid.gallery.tile.backpack", systemImage: "backpack") {}
        }
        CYRangeCapsule(
            start: Text(verbatim: LocaleDisplay.monthDay(month: 12, day: 24, locale: .current) ?? ""),
            middle: Text("liquid.gallery.range.nights \(2)"),
            end: Text(verbatim: LocaleDisplay.monthDay(month: 12, day: 26, locale: .current) ?? "")
        )
        CYTimelineNode("liquid.gallery.timeline.one", subtitle: "liquid.gallery.timeline.oneSub", systemImage: "mappin") {
            CYTimelineAddButton {}
        }
        CYCapsuleActionRow("liquid.gallery.action.location", systemImage: "location.fill", actionTitle: "liquid.gallery.action.openMap") {}
        CYLiquidEmptyState(systemImage: "pin.fill", title: "liquid.gallery.empty.title", message: "liquid.gallery.empty.body", actionTitle: "liquid.gallery.empty.action") {}
            .frame(minHeight: 360)
    }
    .safeAreaInset(edge: .bottom) {
        CYFloatingBottomBar(
            selection: .constant("home"),
            tabs: [
                CYFloatingBarTab(id: "home", systemImage: "house.fill", label: "liquid.gallery.bar.home"),
                CYFloatingBarTab(id: "map", systemImage: "map.fill", label: "liquid.gallery.bar.map"),
            ],
            secondary: CYFloatingBarAction(systemImage: "sparkles", label: "liquid.gallery.bar.assistant") {},
            primary: CYFloatingBarAction(systemImage: "plus", label: "liquid.gallery.bar.create") {}
        )
    }
    .cyLiquidCanvas()
    .cyPlayerRoot()
}
