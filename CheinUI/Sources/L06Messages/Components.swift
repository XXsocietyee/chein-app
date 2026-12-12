import SwiftUI
import CheinDesign

@MainActor
struct L06Label: View {
    let copy: CheinCopy
    var style: CheinTextStyle = .body
    var weight: Font.Weight?
    var color: Color = CheinColor.textPrimary
    var lines: Int?
    var alignment: TextAlignment = .leading
    @Environment(\.cheinLang) private var lang

    init(_ copy: CheinCopy, style: CheinTextStyle = .body, weight: Font.Weight? = nil, color: Color = CheinColor.textPrimary, lines: Int? = nil, alignment: TextAlignment = .leading) {
        self.copy = copy
        self.style = style
        self.weight = weight
        self.color = color
        self.lines = lines
        self.alignment = alignment
    }

    var body: some View {
        Text(copy.text(lang))
            .font(.chein(style, weight: weight))
            .foregroundStyle(color)
            .lineLimit(lines)
            .fixedSize(horizontal: false, vertical: lines == nil)
            .multilineTextAlignment(alignment)
    }
}

@MainActor
struct L06Page<Content: View>: View {
    @EnvironmentObject private var session: L06Session
    let title: CheinCopy
    var settings = false
    var large = true
    private let trailing: AnyView
    private let content: Content

    init(title: CheinCopy, settings: Bool = false, large: Bool = true, @ViewBuilder trailing: () -> some View = { EmptyView() }, @ViewBuilder content: () -> Content) {
        self.title = title
        self.settings = settings
        self.large = large
        self.trailing = AnyView(trailing())
        self.content = content()
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack(alignment: .center, spacing: CheinRadius.xs) {
                if session.stack.count > 1 {
                    CheinBackButton { session.back() }
                }
                L06Label(title, style: large && session.stack.count < 2 ? .largeTitle : .title2, weight: .bold)
                Spacer(minLength: CheinRadius.xs)
                trailing
            }
            .padding(.horizontal, session.stack.count > 1 ? 0 : CheinSpace.side)
            .padding(.bottom, CheinSpace.titleToContent)
            content
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .cheinGround(settings ? .settings : .content)
    }
}

@MainActor
struct L06IconButton: View {
    let systemName: String
    let label: CheinCopy
    let action: () -> Void
    @Environment(\.cheinLang) private var lang

    var body: some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.chein(.body, weight: .semibold))
                .foregroundStyle(CheinColor.textPrimary)
                .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(label.text(lang)))
    }
}

@MainActor
struct L06Avatar: View {
    let id: String
    var systemImage: String?

    var body: some View {
        ZStack {
            Circle().fill(L06People.color(id))
            if let systemImage {
                Image(systemName: systemImage)
                    .font(.chein(.body, weight: .semibold))
                    .foregroundStyle(CheinColor.textPrimary)
            } else {
                Text(L06People.letter(id))
                    .font(.chein(.body, weight: .bold))
                    .foregroundStyle(CheinColor.textPrimary)
            }
        }
        .frame(width: CheinHit.minimum, height: CheinHit.minimum)
        .accessibilityLabel(Text(L06People.name(id).zh))
    }
}

@MainActor
struct L06Status: View {
    let title: CheinCopy
    var detail: CheinCopy?
    var actionTitle: CheinCopy?
    var action: (() -> Void)?

    var body: some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            L06Label(title, style: .title3, weight: .bold)
            if let detail {
                L06Label(detail, style: .body, color: CheinColor.textSecondary)
            }
            if let actionTitle, let action {
                CheinButton(actionTitle.text(lang), haptic: .medium, action: action)
            }
        }
        .padding(CheinSpace.side)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    @Environment(\.cheinLang) private var lang
}

@MainActor
struct L06Banner: View {
    let text: CheinCopy
    var actionTitle: CheinCopy?
    var action: (() -> Void)?

    var body: some View {
        HStack(alignment: .center, spacing: CheinSpace.side) {
            Image(systemName: "wifi.slash")
                .font(.chein(.body, weight: .semibold))
                .foregroundStyle(CheinColor.destructive)
            L06Label(text, style: .footnote, color: CheinColor.textSecondary)
            Spacer(minLength: CheinRadius.xs)
            if let actionTitle, let action {
                Button(action: action) {
                    L06Label(actionTitle, style: .footnote, weight: .semibold, color: CheinColor.primaryText)
                        .padding(.horizontal, CheinSpace.side)
                        .frame(minHeight: CheinHit.minimum)
                        .background(CheinColor.primaryFill, in: Capsule())
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.vertical, CheinRadius.xs)
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
        .padding(.horizontal, CheinSpace.side)
    }
}

@MainActor
struct L06Skeleton: View {
    var rows = 5
    var circles = true

    var body: some View {
        VStack(spacing: CheinSpace.cardGap) {
            ForEach(0..<rows, id: \.self) { _ in
                HStack(spacing: CheinSpace.side) {
                    if circles {
                        Circle().fill(CheinColor.surface)
                            .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                    }
                    VStack(alignment: .leading, spacing: CheinRadius.xs) {
                        CheinRadius.continuous(CheinRadius.xs)
                            .fill(CheinColor.surface)
                            .frame(height: CheinSpace.side)
                        CheinRadius.continuous(CheinRadius.xs)
                            .fill(CheinColor.surface)
                            .frame(maxWidth: .infinity)
                            .frame(height: CheinRadius.s)
                    }
                }
            }
        }
        .padding(CheinSpace.side)
        .accessibilityLabel(Text("Loading"))
    }
}

@MainActor
struct L06SectionTitle: View {
    let copy: CheinCopy
    var body: some View {
        L06Label(copy, style: .footnote, weight: .semibold, color: CheinColor.textSecondary)
            .padding(.horizontal, CheinSpace.side)
            .padding(.top, CheinSpace.sectionTop)
            .padding(.bottom, CheinRadius.xs)
    }
}

@MainActor
struct L06Group<Content: View>: View {
    @ViewBuilder var content: () -> Content
    var body: some View {
        VStack(spacing: 0) { content() }
            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
            .padding(.horizontal, CheinSpace.side)
    }
}

@MainActor
struct L06Foot: View {
    let copy: CheinCopy
    var body: some View {
        L06Label(copy, style: .footnote, color: CheinColor.textSecondary)
            .padding(.horizontal, CheinSpace.side)
            .padding(.top, CheinRadius.xs)
    }
}

@MainActor
struct L06Search: View {
    let prompt: CheinCopy
    @Binding var text: String
    @Environment(\.cheinLang) private var lang

    var body: some View {
        CheinField(prompt.text(lang), text: $text)
            .padding(.horizontal, CheinSpace.side)
    }
}

struct L06SwipeButton: Identifiable {
    var id: String { title.zh }
    let title: CheinCopy
    let tint: Color
    var systemImage: String = "trash"
    var label: CheinCopy?
    let run: () -> Void
}

@MainActor
struct L06SwipeRow<Content: View>: View {
    let buttons: [L06SwipeButton]
    let onFullSwipe: () -> Void
    @ViewBuilder var content: () -> Content
    @Environment(\.cheinLang) private var lang
    @State private var offset: CGFloat = 0

    private var reveal: CGFloat { CGFloat(buttons.count) * CheinSpace.rowHeight }

    var body: some View {
        ZStack(alignment: .trailing) {
            HStack(spacing: 0) {
                Spacer(minLength: 0)
                ForEach(buttons) { button in
                    Button(action: {
                        offset = 0
                        button.run()
                    }) {
                        VStack(spacing: CheinRadius.xs) {
                            Image(systemName: button.systemImage)
                                .font(.chein(.body, weight: .semibold))
                                .foregroundStyle(CheinColor.textPrimary)
                            L06Label(button.title, style: .caption, weight: .semibold, color: CheinColor.textPrimary, alignment: .center)
                        }
                        .padding(.horizontal, CheinRadius.xs)
                        .padding(.vertical, CheinRadius.xs)
                        .frame(minWidth: CheinSpace.rowHeight, maxWidth: CheinSpace.rowHeight, minHeight: CheinHit.minimum)
                        .frame(maxHeight: .infinity)
                        .background(button.tint)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(Text((button.label ?? button.title).text(lang)))
                }
            }
            content()
                .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight, alignment: .leading)
                .background(CheinColor.ground)
                .offset(x: offset)
                .gesture(drag)
        }
        .clipped()
        .animation(CheinMotion.swipeBackFinish, value: offset)
    }

    private var drag: some Gesture {
        DragGesture(minimumDistance: CheinRadius.xs, coordinateSpace: .local)
            .onChanged { value in
                guard abs(value.translation.width) > abs(value.translation.height) else { return }
                let next = value.translation.width
                offset = min(0, next)
            }
            .onEnded { value in
                let width = value.translation.width
                if width < -(reveal + CheinHit.minimum) {
                    offset = 0
                    onFullSwipe()
                } else if width < -CheinHit.minimum {
                    offset = -reveal
                } else {
                    offset = 0
                }
            }
    }
}

@MainActor
struct L06ToggleRow: View {
    let title: CheinCopy
    var subtitle: CheinCopy?
    @Binding var isOn: Bool
    var onChange: (Bool) -> Void

    var body: some View {
        Toggle(isOn: Binding(get: { isOn }, set: { isOn = $0; onChange($0) })) {
            VStack(alignment: .leading, spacing: CheinRadius.xs) {
                L06Label(title)
                if let subtitle {
                    L06Label(subtitle, style: .footnote, color: CheinColor.textSecondary)
                }
            }
        }
        .tint(CheinColor.accent)
        .padding(.horizontal, CheinSpace.side)
        .frame(minHeight: CheinSpace.rowHeight)
    }
}

@MainActor
struct L06Line: View {
    let title: CheinCopy
    var subtitle: CheinCopy?
    var value: CheinCopy?
    var destructive = false
    var chevron = false
    var action: (() -> Void)?

    var body: some View {
        Button(action: { action?() }) {
            HStack(spacing: CheinRadius.s) {
                VStack(alignment: .leading, spacing: CheinRadius.xs) {
                    L06Label(title, color: destructive ? CheinColor.destructive : CheinColor.textPrimary)
                    if let subtitle {
                        L06Label(subtitle, style: .footnote, color: CheinColor.textSecondary)
                    }
                }
                Spacer(minLength: CheinRadius.xs)
                if let value {
                    L06Label(value, color: CheinColor.textSecondary)
                }
                if chevron {
                    Image(systemName: "chevron.right")
                        .font(.chein(.footnote, weight: .semibold))
                        .foregroundStyle(CheinColor.textTertiary)
                }
            }
            .padding(.horizontal, CheinSpace.side)
            .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(action == nil)
    }
}

@MainActor
struct L06Editor: View {
    let prompt: CheinCopy
    @Binding var text: String
    var axis: Axis = .horizontal
    @Environment(\.cheinLang) private var lang

    var body: some View {
        Group {
            if axis == .vertical {
                TextField(prompt.text(lang), text: $text, axis: .vertical)
            } else {
                TextField(prompt.text(lang), text: $text)
            }
        }
        .font(.chein(.body))
        .foregroundStyle(CheinColor.textPrimary)
        .frame(minHeight: CheinSpace.fieldHeight)
        .padding(.horizontal, CheinSpace.side)
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
    }
}
