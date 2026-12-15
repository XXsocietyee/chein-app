import CheinDesign
import SwiftUI

struct L14TitleYKey: PreferenceKey {
    static var defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) { value = nextValue() }
}

struct L14Press: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .opacity(configuration.isPressed ? 0.72 : 1)
            .scaleEffect(configuration.isPressed ? 0.98 : 1)
            .animation(CheinMotion.press, value: configuration.isPressed)
    }
}

struct L14LargeTitle: View {
    let text: String
    let compact: Bool

    var body: some View {
        Text(text)
            .font(.chein(.largeTitle, weight: .bold))
            .foregroundStyle(CheinColor.textPrimary)
            .multilineTextAlignment(.leading)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, CheinSpace.side)
            .padding(.top, compact ? 0 : CheinRadius.xs)
            .padding(.bottom, compact ? CheinRadius.xs : CheinSpace.side)
            .background(
                GeometryReader { geo in
                    Color.clear.preference(
                        key: L14TitleYKey.self,
                        value: geo.frame(in: .named("l14")).minY
                    )
                }
            )
    }
}

struct L14Page<Content: View, Footer: View>: View {
    @ObservedObject var session: L14Session
    var showsLargeTitle = true
    @ViewBuilder var content: () -> Content
    @ViewBuilder var footer: () -> Footer

    var body: some View {
        // The footer is a bottom inset, so rows scroll on under its fade like the sticky `.ticketing-b-foot`.
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                if showsLargeTitle {
                    L14LargeTitle(text: session.largeTitle(), compact: session.route.hasCompactInvoiceLayout)
                }
                content()
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.bottom, CheinSpace.sectionTop)
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            footer()
        }
    }
}

struct L14Footer<Content: View>: View {
    var bottomPadding: CGFloat = CheinSpace.sectionTop
    @ViewBuilder var content: () -> Content

    var body: some View {
        content()
            .padding(.horizontal, CheinSpace.side)
            .padding(.top, CheinRadius.s)
            .padding(.bottom, bottomPadding)
            .frame(maxWidth: .infinity)
            .background {
                // `.ticketing-b-foot`: content fades out under the bar (clear → page ground by 35%).
                LinearGradient(
                    stops: [
                        Gradient.Stop(color: CheinColor.ground.opacity(0), location: 0),
                        Gradient.Stop(color: CheinColor.ground, location: 0.35)
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )
                .padding(.top, -CheinSpace.side)
                .ignoresSafeArea(edges: .bottom)
                .allowsHitTesting(false)
            }
    }
}

/// Row hairline (`.ticketing-b-row + .ticketing-b-row::before`): 0.5pt line, inset from the leading edge.
struct L14Rule: View {
    var inset: CGFloat = CheinSpace.side

    var body: some View {
        Divider()
            .padding(.leading, inset)
            .accessibilityHidden(true)
    }
}

struct L14SectionTitle: View {
    let text: String
    /// The apply page's first section sits 6pt under the nav title. xs (8) is the nearest token.
    var compact = false

    var body: some View {
        Text(text)
            .font(.chein(.footnote))
            .foregroundStyle(CheinColor.textTertiary)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.top, compact ? CheinRadius.xs : CheinSpace.titleToContent)
            .padding(.horizontal, CheinSpace.sectionTop)
            .padding(.bottom, CheinRadius.xs)
    }
}

struct L14Group<Content: View>: View {
    var inset = true
    var radius: CGFloat = CheinRadius.card
    @ViewBuilder var content: () -> Content

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            content()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(CheinColor.surface, in: CheinRadius.continuous(radius))
        .padding(.horizontal, inset ? CheinSpace.side : 0)
    }
}

struct L14FootNote: View {
    let text: String
    /// Invoice group foot is ink3. Other notes stay secondary.
    var faint = false

    var body: some View {
        Text(text)
            .font(.chein(.footnote))
            .foregroundStyle(faint ? CheinColor.textTertiary : CheinColor.textSecondary)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, CheinSpace.sectionTop)
            .padding(.top, CheinRadius.s)
    }
}

struct L14Pill: View {
    let text: String
    let tone: L14Tone

    var body: some View {
        Text(text)
            .font(.chein(.caption, weight: .semibold))
            .foregroundStyle(color)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, 10)
            .frame(minHeight: 24)
            .background(wash, in: Capsule())
    }

    private var color: Color {
        switch tone {
        case .ok: CheinColor.success
        case .warn: CheinColor.warning
        case .err: CheinColor.destructive
        case .mute: CheinColor.textPrimary
        }
    }

    /// Cancelled uses the plain secondary fill. Other tones keep a light wash.
    private var wash: Color {
        switch tone {
        case .mute: CheinColor.secondaryFill
        default: color.opacity(0.2)
        }
    }
}

struct L14StateBox: View {
    let system: String
    let title: String
    let detail: String?
    var primaryTitle: String?
    var secondaryTitle: String?
    var primaryAction: (() -> Void)?
    var secondaryAction: (() -> Void)?
    /// Card from `.state-box`. Points and withdrawal keep the plain stack.
    var framed = false
    /// Error retry keeps its label and shows the prototype busy spinner.
    var busy = false
    var detailMaxWidth: CGFloat?

    var body: some View {
        let stack = VStack(spacing: framed ? CheinRadius.s - 2 : CheinSpace.side) {
            Image(systemName: system)
                .font(.chein(.title2, weight: .semibold))
                .symbolRenderingMode(.monochrome)
                .foregroundStyle(CheinColor.textSecondary)
                .frame(minWidth: framed ? CheinSpace.fieldHeight - 2 : CheinHit.minimum, minHeight: framed ? CheinSpace.fieldHeight - 2 : CheinHit.minimum)
                .accessibilityHidden(true)
                .background {
                    if framed {
                        Circle().fill(CheinColor.secondaryFill)
                    }
                }
            Text(title)
                .font(.chein(.title3, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            if let detail {
                Text(detail)
                    .font(.chein(framed ? .subhead : .body))
                    .foregroundStyle(CheinColor.textSecondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: detailMaxWidth)
            }
            if let primaryTitle, let primaryAction {
                if busy {
                    L14MarkButton(title: primaryTitle, busy: true, action: primaryAction)
                } else {
                    CheinButton(primaryTitle, action: primaryAction)
                }
            }
            if let secondaryTitle, let secondaryAction {
                CheinButton(secondaryTitle, kind: .secondary, action: secondaryAction)
            }
        }
        .padding(.horizontal, framed ? CheinSpace.titleToContent - 4 : CheinSpace.side)
        .padding(.vertical, framed ? CheinSpace.sectionTop + 6 : CheinSpace.side)
        .frame(maxWidth: .infinity)

        if framed {
            // `.state-box`: hairline outline, no fill, 40pt above and below, 24pt in from the sides.
            stack
                .overlay {
                    CheinRadius.continuous(CheinRadius.card)
                        .stroke(CheinColor.secondaryFill, lineWidth: 0.5)
                }
                .padding(.horizontal, CheinSpace.titleToContent)
                .padding(.vertical, CheinSpace.sectionTop + CheinRadius.s - 2)
                .l14Arrive()
        } else {
            stack
        }
    }
}

struct L14Banner: View {
    let title: String
    var detail: String?
    var actionTitle: String?
    var tone: L14Tone = .warn
    var busy = false
    var compact = false
    var action: (() -> Void)?

    var body: some View {
        let ink = tone == .err ? CheinColor.destructive : CheinColor.warning
        HStack(alignment: .center, spacing: compact ? 8 : CheinRadius.s) {
            Image(systemName: "exclamationmark.triangle")
                .font(.chein(.body))
                .symbolRenderingMode(.monochrome)
                .foregroundStyle(ink)
            VStack(alignment: .leading, spacing: compact ? 4 : CheinRadius.xs) {
                Text(title)
                    .font(.chein(compact ? .footnote : .subhead, weight: compact ? .regular : .semibold))
                    .foregroundStyle(ink)
                    .fixedSize(horizontal: false, vertical: true)
                if let detail {
                    Text(detail)
                        .font(.chein(compact ? .caption : .footnote))
                        .foregroundStyle(ink)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            if let actionTitle, let action {
                Button(action: { if !busy { action() } }) {
                    HStack(spacing: CheinRadius.xs) {
                        if busy {
                            ProgressView()
                                .tint(ink)
                        }
                        Text(actionTitle)
                            .font(.chein(compact ? .footnote : .subhead, weight: compact ? .regular : .semibold))
                            .foregroundStyle(compact ? CheinColor.accent : CheinColor.textPrimary)
                            .multilineTextAlignment(.trailing)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .frame(minHeight: CheinHit.minimum)
                    .contentShape(Rectangle())
                }
                .buttonStyle(L14Press())
                .disabled(busy)
            }
        }
        .padding(.horizontal, compact ? 14 : CheinSpace.side)
        .padding(.vertical, compact ? 8.5 : CheinSpace.side)
        .background(ink.opacity(0.14), in: CheinRadius.continuous(CheinRadius.s))
        .padding(.horizontal, CheinSpace.side)
    }
}

struct L14Chips: View {
    let titles: [String]
    let selected: Int
    let onSelect: (Int) -> Void
    @State private var taps = 0

    var body: some View {
        ScrollView(.horizontal) {
            HStack(spacing: CheinRadius.xs) {
                ForEach(titles.indices, id: \.self) { index in
                    CheinChip(titles[index], isOn: selected == index) {
                        taps += 1
                        onSelect(index)
                    }
                }
            }
            .padding(.horizontal, CheinSpace.side)
        }
        .scrollIndicators(.hidden)
        .cheinHaptic(.selection, trigger: taps)
    }
}

struct L14Skeleton: View {
    var rows: Int = 5
    /// `ui.skeleton('list')`: 112×70 thumb, an 80% line, and a 55% line.
    var list = false
    /// Block heights from the invoice loading markup.
    var blocks: [CGFloat] = []

    var body: some View {
        Group {
            if !blocks.isEmpty {
                VStack(spacing: CheinRadius.s) {
                    ForEach(blocks.indices, id: \.self) { index in
                        CheinRadius.continuous(CheinRadius.s)
                            .fill(CheinColor.surface)
                            .frame(height: blocks[index])
                    }
                }
            } else if list {
                VStack(spacing: CheinRadius.s) {
                    ForEach(0..<rows, id: \.self) { _ in
                        HStack(alignment: .center, spacing: 10) {
                            CheinRadius.continuous(CheinRadius.s)
                                .fill(CheinColor.surface)
                                .frame(width: 112, height: 70)
                            GeometryReader { geo in
                                VStack(alignment: .leading, spacing: CheinRadius.xs) {
                                    CheinRadius.continuous(CheinRadius.xs)
                                        .fill(CheinColor.surface)
                                        .frame(width: geo.size.width * 0.8, height: 16)
                                    CheinRadius.continuous(CheinRadius.xs)
                                        .fill(CheinColor.surface)
                                        .frame(width: geo.size.width * 0.55, height: 12)
                                }
                            }
                            .frame(height: 16 + CheinRadius.xs + 12)
                        }
                        .frame(minHeight: CheinSpace.rowHeight)
                    }
                }
            } else {
                VStack(spacing: CheinRadius.s) {
                    ForEach(0..<rows, id: \.self) { _ in
                        CheinRadius.continuous(CheinRadius.m)
                            .fill(CheinColor.surface)
                            .frame(height: CheinSpace.rowHeight)
                    }
                }
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, CheinSpace.side)
    }
}

struct L14Result: View {
    let system: String
    let tone: L14Tone
    let title: String
    let message: String

    var body: some View {
        VStack(spacing: CheinRadius.s) {
            Image(systemName: system)
                .font(.chein(.largeTitle, weight: .bold))
                .symbolRenderingMode(.monochrome)
                .foregroundStyle(tone == .err ? CheinColor.destructive : CheinColor.success)
                .frame(width: CheinSpace.cta + CheinSpace.sectionTop, height: CheinSpace.cta + CheinSpace.sectionTop)
                .background(
                    (tone == .err ? CheinColor.destructive : CheinColor.success).opacity(0.18),
                    in: Circle()
                )
                .l14PopIn()
                .accessibilityHidden(true)
            Text(title)
                .font(.chein(.title2, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            Text(message)
                .font(.chein(.body))
                .foregroundStyle(CheinColor.textSecondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity)
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, CheinSpace.sectionTop)
    }
}

struct L14PrimaryButton: View {
    let title: String
    var busy = false
    var compact = false
    var enabled = true
    var missing = ""
    var onMissing: () -> Void = {}
    let action: () -> Void
    @State private var note: String?
    @State private var goTaps = 0
    @State private var warnTaps = 0

    var body: some View {
        VStack(alignment: .leading, spacing: CheinRadius.xs) {
            Button {
                if busy { return }
                if enabled {
                    note = nil
                    goTaps += 1
                    action()
                } else {
                    note = missing
                    warnTaps += 1
                    onMissing()
                }
            } label: {
                ZStack {
                    Text(title)
                        .font(.chein(compact ? .subhead : .body, weight: .semibold))
                        .foregroundStyle(CheinColor.primaryText)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                        .opacity(busy ? 0 : 1)
                    if busy {
                        ProgressView()
                            .tint(CheinColor.primaryText)
                    }
                }
                .frame(maxWidth: .infinity, minHeight: CheinSpace.cta)
                .background(CheinColor.primaryFill, in: Capsule())
                .opacity(enabled || busy ? 1 : 0.35)
            }
            .buttonStyle(L14Press())
            .cheinHaptic(.medium, trigger: goTaps)
            .cheinHaptic(.warning, trigger: warnTaps)

            if let note, !note.isEmpty {
                Text(note)
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }
}

struct L14DangerButton: View {
    let title: String
    let action: () -> Void
    @State private var taps = 0

    var body: some View {
        Button {
            taps += 1
            action()
        } label: {
            Text(title)
                .font(.chein(.body, weight: .semibold))
                .foregroundStyle(CheinColor.destructive)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, minHeight: CheinSpace.cta)
                .background(CheinColor.destructive.opacity(0.16), in: Capsule())
        }
        .buttonStyle(L14Press())
        .cheinHaptic(.warning, trigger: taps)
    }
}

/// Primary or secondary capsule that can show a line icon and the busy spinner.
struct L14MarkButton: View {
    let title: String
    var system: String?
    var busy = false
    var kind: CheinButton.Kind = .primary
    let action: () -> Void
    @State private var taps = 0

    var body: some View {
        let ink = kind == .primary ? CheinColor.primaryText : CheinColor.textPrimary
        Button {
            guard !busy else { return }
            taps += 1
            action()
        } label: {
            HStack(spacing: CheinRadius.xs) {
                if busy {
                    ProgressView()
                        .tint(ink)
                }
                if let system {
                    Image(systemName: system)
                        .font(.chein(.body, weight: .semibold))
                        .symbolRenderingMode(.monochrome)
                }
                Text(title)
                    .font(.chein(.body, weight: .semibold))
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .foregroundStyle(ink)
            .frame(maxWidth: .infinity, minHeight: CheinSpace.cta)
            .background(kind == .primary ? CheinColor.primaryFill : CheinColor.secondaryFill, in: Capsule())
        }
        .buttonStyle(L14Press())
        .disabled(busy)
        .cheinHaptic(.medium, trigger: taps)
    }
}

/// Prototype `ticketing-b-dev`: dashed caption control. CheinDesign has no mono face, so this uses caption.
struct L14DevButton: View {
    let title: String
    let action: () -> Void
    @State private var taps = 0

    var body: some View {
        Button {
            taps += 1
            action()
        } label: {
            Text(title)
                .font(.chein(.caption))
                .foregroundStyle(CheinColor.textTertiary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, CheinRadius.s)
                .frame(minHeight: CheinHit.minimum)
                .overlay {
                    Capsule().stroke(CheinColor.textTertiary, style: StrokeStyle(lineWidth: 1, dash: [4, 3]))
                }
        }
        .buttonStyle(L14Press())
        .cheinHaptic(.selection, trigger: taps)
    }
}

struct L14MiniButton: View {
    let title: String
    var danger = false
    var compact = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.chein(compact ? .caption : .footnote, weight: .semibold))
                .foregroundStyle(danger ? CheinColor.destructive : CheinColor.textPrimary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: !compact, vertical: true)
                .padding(.horizontal, CheinRadius.s)
                .frame(minHeight: compact ? 30 : CheinHit.minimum)
                .background(CheinColor.secondaryFill, in: Capsule())
                .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
                .contentShape(Rectangle())
        }
        .buttonStyle(L14Press())
    }
}

/// `.glass-btn` (proto.css): 44pt glass circle / capsule with a 0.5pt light edge; presses to 0.9.
struct L14GlassPress: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.9 : 1)
            .animation(CheinMotion.press, value: configuration.isPressed)
    }
}

fileprivate struct L14GlassGround: ViewModifier {
    func body(content: Content) -> some View {
        content
            .background(.ultraThinMaterial, in: Capsule())
            .overlay(Capsule().strokeBorder(CheinColor.textPrimary.opacity(0.16), lineWidth: 0.5))
    }
}

struct L14IconButton: View {
    let system: String
    let label: String
    var tint = CheinColor.textPrimary
    /// Nav-bar trailing actions sit in the prototype's glass circle; in-row icons stay bare.
    var glass = false
    let action: () -> Void
    @State private var taps = 0

    var body: some View {
        Button {
            taps += 1
            action()
        } label: {
            if glass {
                Image(systemName: system)
                    .font(.chein(.body, weight: .semibold))
                    .symbolRenderingMode(.monochrome)
                    .foregroundStyle(tint)
                    .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                    .modifier(L14GlassGround())
                    .contentShape(Circle())
            } else {
                Image(systemName: system)
                    .font(.chein(.body, weight: .semibold))
                    .symbolRenderingMode(.monochrome)
                    .foregroundStyle(tint)
                    .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                    .contentShape(Rectangle())
            }
        }
        .buttonStyle(L14Press())
        .accessibilityLabel(Text(label))
        .cheinHaptic(.selection, trigger: taps)
    }
}

struct L14TextNavButton: View {
    let title: String
    let action: () -> Void
    @State private var taps = 0

    var body: some View {
        Button {
            taps += 1
            action()
        } label: {
            // `.glass-btn` with text: 44pt tall capsule, 10pt side padding, 44pt minimum width.
            Text(title)
                .font(.chein(.body, weight: .semibold))
                .foregroundStyle(CheinColor.textPrimary)
                .fixedSize(horizontal: true, vertical: true)
                .padding(.horizontal, CheinRadius.s)
                .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
                .modifier(L14GlassGround())
                .contentShape(Capsule())
        }
        .buttonStyle(L14GlassPress())
        .cheinHaptic(.selection, trigger: taps)
    }
}

struct L14KV: View {
    let key: String
    let value: String
    var valueColor = CheinColor.textPrimary
    var strong = false
    var showsCopy = false
    /// Counts and totals roll to the new number (`.numericText`).
    var rolls = false
    /// Draws the hairline above this row (every row after the first in a group).
    var rule = false
    var action: (() -> Void)?

    var body: some View {
        VStack(spacing: 0) {
            if rule { L14Rule() }
            if let action {
                Button(action: action) { label }
                    .buttonStyle(L14Press())
            } else {
                label
            }
        }
    }

    private var label: some View {
        HStack(alignment: .firstTextBaseline, spacing: CheinRadius.s) {
            Text(key)
                .font(.chein(.body, weight: strong ? .bold : .regular))
                .foregroundStyle(strong ? CheinColor.textPrimary : CheinColor.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
            HStack(alignment: .firstTextBaseline, spacing: CheinRadius.xs) {
                Text(value)
                    .font(.chein(.body, weight: strong ? .bold : .regular))
                    .foregroundStyle(strong ? CheinColor.textPrimary : valueColor)
                    .monospacedDigit()
                    .multilineTextAlignment(.trailing)
                    .fixedSize(horizontal: false, vertical: true)
                    .contentTransition(rolls ? .numericText() : .identity)
                if showsCopy {
                    Image(systemName: "doc.on.doc")
                        .font(.chein(.footnote))
                        .symbolRenderingMode(.monochrome)
                        .foregroundStyle(CheinColor.textSecondary)
                }
            }
            .frame(maxWidth: .infinity, alignment: .trailing)
        }
        .frame(maxWidth: .infinity, minHeight: rolls ? 46 : CheinSpace.rowHeight, alignment: .leading)
        .padding(.horizontal, CheinSpace.side)
        .contentShape(Rectangle())
    }
}

struct L14EndNote: View {
    let text: String

    var body: some View {
        Text(text)
            .font(.chein(.footnote))
            .foregroundStyle(CheinColor.textTertiary)
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity)
            .padding(.top, CheinSpace.side)
            .padding(.horizontal, CheinSpace.side)
    }
}

/// `.field` after the Revolut pass (proto.css #12): the label floats inside the field at 18/10 in 12pt ink3,
/// the input sits under it (30pt top, 12pt bottom, 62pt tall, radius 22), focus lifts the fill to
/// `--strong`, and an error tints the fill red. The hint row sits 8pt under the field.
struct L14FieldBlock: View {
    let title: String
    let required: Bool
    let text: Binding<String>
    let placeholder: String
    var hint: String
    var counter: String
    var bad = false
    var locked = false
    var capital = false

    /// Sheet content is already inset. The page field supplies its own 16pt margin.
    var inset = true
    var invoiceField = false
    private var captionInk: Color { invoiceField ? CheinColor.textPrimary.opacity(0.68) : CheinColor.textTertiary }
    @FocusState private var focused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: CheinRadius.xs) {
            field
            if !hint.isEmpty || !counter.isEmpty {
                HStack(alignment: .firstTextBaseline, spacing: CheinRadius.xs) {
                    Text(hint)
                        .font(.chein(.caption))
                        .foregroundStyle(bad ? CheinColor.destructive : captionInk)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .contentTransition(.opacity)
                    if !counter.isEmpty {
                        Text(counter)
                            .font(.chein(.caption))
                            .foregroundStyle(bad ? CheinColor.destructive : captionInk)
                            .monospacedDigit()
                            .fixedSize(horizontal: true, vertical: true)
                            .contentTransition(.numericText())
                    }
                }
                .frame(minHeight: invoiceField ? 17 : nil)
                .padding(.horizontal, CheinRadius.xs - 2)
            }
        }
        .padding(.horizontal, inset ? CheinSpace.side : 0)
        .padding(.top, CheinSpace.side)
        .animation(CheinMotion.glass, value: bad)
        .animation(CheinMotion.glass, value: focused)
    }

    private var fill: Color {
        if bad { return CheinColor.destructive.opacity(0.2) }
        return focused ? CheinColor.secondaryFill : CheinColor.surface
    }

    private var field: some View {
        VStack(alignment: .leading, spacing: CheinRadius.xs / 2) {
            (Text(title).foregroundStyle(captionInk) + Text(required ? " *" : "").foregroundStyle(CheinColor.destructive))
                .font(.chein(.caption, weight: .medium))
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityHidden(true)
            TextField("", text: text, prompt: Text(placeholder).foregroundStyle(CheinColor.textTertiary))
                .font(.chein(.body))
                .foregroundStyle(CheinColor.textPrimary)
                .tint(CheinColor.textPrimary)
                .l14Capital(capital)
                .autocorrectionDisabled()
                .focused($focused)
                .disabled(locked)
                .accessibilityLabel(Text(title))
        }
        .padding(.horizontal, CheinSpace.side + 2)
        .padding(.top, CheinRadius.xs + 2)
        .padding(.bottom, CheinRadius.s)
        .frame(maxWidth: .infinity, minHeight: invoiceField ? 66 : CheinSpace.rowHeight, alignment: .leading)
        .background(fill, in: CheinRadius.continuous(CheinRadius.card))
        .contentShape(CheinRadius.continuous(CheinRadius.card))
        .onTapGesture { if !locked { focused = true } }
        .opacity(locked && !invoiceField ? 0.6 : 1)
    }
}

struct L14Choice: View {
    let titles: [String]
    let selected: Int
    var locked = false
    /// Equal columns when the words fit. Intrinsic width when they must scroll instead of clipping.
    var sharesWidth = true
    var compact = false
    var shortLabels = false
    let onSelect: (Int) -> Void
    @State private var taps = 0

    var body: some View {
        HStack(spacing: compact ? 0 : CheinRadius.xs) {
            ForEach(titles.indices, id: \.self) { index in
                let on = selected == index
                Button {
                    guard !locked else { return }
                    taps += 1
                    onSelect(index)
                } label: {
                    Text(titles[index])
                        .font(.chein(shortLabels ? .footnote : .subhead, weight: .semibold))
                        .foregroundStyle(on ? CheinColor.primaryText : (compact ? CheinColor.textPrimary.opacity(0.8) : CheinColor.textSecondary))
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: !sharesWidth, vertical: true)
                        .frame(maxWidth: sharesWidth ? .infinity : nil, minHeight: compact ? 36 : CheinHit.minimum)
                        .padding(.horizontal, compact && sharesWidth ? 0 : CheinRadius.s)
                        .background {
                            if on {
                                Capsule()
                                    .fill(CheinColor.primaryFill)
                                    .matchedGeometryEffect(id: "l14-choice", in: segment)
                            }
                        }
                        .frame(minWidth: compact ? CheinHit.minimum : nil, minHeight: compact ? CheinHit.minimum : nil)
                        .contentShape(Rectangle())
                }
                .buttonStyle(L14Press())
                .accessibilityAddTraits(on ? .isSelected : [])
            }
        }
        .padding(.horizontal, compact ? 3 : CheinRadius.xs)
        .padding(.vertical, compact ? -1 : CheinRadius.xs)
        .background(CheinColor.surface, in: Capsule())
        .animation(CheinMotion.push, value: selected)
        .cheinHaptic(.selection, trigger: taps)
    }

    @Namespace private var segment
}

extension View {
    @ViewBuilder
    func l14Capital(_ on: Bool) -> some View {
        #if os(iOS)
        self.textInputAutocapitalization(on ? .characters : .never)
        #else
        self
        #endif
    }

}

struct L14DialogLayer: View {
    @ObservedObject var session: L14Session

    var body: some View {
        if let dialog = session.dialog {
            ZStack {
                CheinColor.ground.opacity(0.72)
                    .ignoresSafeArea()
                    .onTapGesture { session.closeDialog() }
                VStack(spacing: CheinSpace.side) {
                    if isDanger(dialog) {
                        Image(systemName: "exclamationmark.triangle")
                            .font(.chein(.title2))
                            .symbolRenderingMode(.monochrome)
                            .foregroundStyle(CheinColor.warning)
                            .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
                    }
                    Text(title(dialog))
                        .font(.chein(.title3, weight: .bold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                    if let message = message(dialog) {
                        Text(message)
                            .font(.chein(.body))
                            .foregroundStyle(CheinColor.textSecondary)
                            .multilineTextAlignment(.center)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    dialogConfirm(dialog)
                    CheinButton(cancelTitle(dialog), kind: .secondary) { session.closeDialog() }
                }
                .padding(.top, CheinSpace.sectionTop)
                .padding(.horizontal, CheinSpace.titleToContent - 2)
                .padding(.bottom, CheinSpace.titleToContent - 2)
                .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.sheet))
                .padding(.horizontal, CheinSpace.side + 2)
            }
            .transition(.scale(scale: 1.08).combined(with: .opacity))
        }
    }

    private func title(_ dialog: L14Dialog) -> String {
        switch dialog {
        case .withdrawInvoice: session.t(L14Copy.withdrawTitle)
        case .deleteTitle: session.t(L14Copy.deleteTitleAsk)
        case .callSupport: session.t(L14Copy.callAsk)
        }
    }

    private func message(_ dialog: L14Dialog) -> String? {
        switch dialog {
        case .withdrawInvoice: return session.t(L14Copy.withdrawMessage)
        case .deleteTitle(let id):
            guard session.route.pageID != "invoice-title-edit" else { return nil }
            return session.titles.first { $0.id == id }?.name(session.lang)
        case .callSupport: return session.t(L14Copy.callDetail)
        }
    }

    private func confirmTitle(_ dialog: L14Dialog) -> String {
        switch dialog {
        case .withdrawInvoice: session.t(L14Copy.withdrawRequest)
        case .deleteTitle: session.t(L14Copy.delete)
        case .callSupport: session.t(L14Copy.call)
        }
    }

    private func cancelTitle(_ dialog: L14Dialog) -> String {
        switch dialog {
        case .withdrawInvoice: session.t(L14Copy.dontWithdraw)
        default: session.t(L14Copy.cancel)
        }
    }

    private func isDanger(_ dialog: L14Dialog) -> Bool {
        switch dialog {
        case .callSupport: false
        default: true
        }
    }

    private func dialogConfirm(_ dialog: L14Dialog) -> some View {
        Button { confirm(dialog) } label: {
            Text(confirmTitle(dialog))
                .font(.chein(.body, weight: .semibold))
                .foregroundStyle(isDanger(dialog) ? CheinColor.destructive : CheinColor.primaryText)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, minHeight: CheinSpace.cta)
                .background(CheinColor.primaryFill, in: Capsule())
        }
        .buttonStyle(L14Press())
    }

    private func confirm(_ dialog: L14Dialog) {
        switch dialog {
        case .withdrawInvoice(let id): session.withdrawInvoice(id)
        case .deleteTitle(let id): session.deleteTitle(id)
        case .callSupport: session.placeCall()
        }
    }
}
