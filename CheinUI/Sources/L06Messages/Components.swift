import SwiftUI
import CheinDesign
import CheinAssets
import CheinRoute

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
extension ToolbarItemPlacement {
    static var l06Lead: ToolbarItemPlacement {
        #if os(iOS)
        .topBarLeading
        #else
        .navigation
        #endif
    }

    static var l06Trail: ToolbarItemPlacement {
        #if os(iOS)
        .topBarTrailing
        #else
        .primaryAction
        #endif
    }
}

extension View {
    @ViewBuilder
    func l06TitleMode(large: Bool) -> some View {
        #if os(iOS)
        navigationBarTitleDisplayMode(large ? .large : .inline)
        #else
        self
        #endif
    }
}

struct L06Page<Content: View>: View {
    @EnvironmentObject private var session: L06Session
    @Environment(\.cheinPushedPage) private var systemBack
    @Environment(\.cheinLang) private var lang
    let title: CheinCopy
    var settings = false
    var large = true
    /// The 消息 root list. Every page, root or pushed, carries its title and buttons in the system bar.
    var root = false
    /// The trailing buttons draw their own glass (`L06IconButton(glass: true)`, the 创建 capsule): iOS 26 must not
    /// wrap them in one more capsule (`l06OwnGlass`, as the chats do).
    var ownGlass = false
    private let trailing: AnyView
    private let content: Content

    init(title: CheinCopy, settings: Bool = false, large: Bool = true, root: Bool = false, ownGlass: Bool = false, @ViewBuilder trailing: () -> some View = { EmptyView() }, @ViewBuilder content: () -> Content) {
        self.title = title
        self.settings = settings
        self.large = large
        self.root = root
        self.ownGlass = ownGlass
        self.trailing = AnyView(trailing())
        self.content = content()
    }

    var body: some View {
        content
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            .cheinGround(settings ? .settings : .content)
            .navigationTitle(title.text(lang))
            .l06TitleMode(large: large)
            .toolbar {
                // A pushed page has the system back; the lane root draws one only when it can leave the lane.
                if canGoBack && !systemBack {
                    ToolbarItem(placement: .l06Lead) { CheinBackButton { session.back() } }
                }
                if ownGlass {
                    ToolbarItem(placement: .l06Trail) { trailing }.l06OwnGlass()
                }
                if !ownGlass {
                    ToolbarItem(placement: .l06Trail) { trailing }
                }
            }
    }

    /// Something to go back to: this lane's own stack, or the page that opened it from another lane.
    private var canGoBack: Bool { session.canGoBack }
}

@MainActor
struct L06IconButton: View {
    let systemName: String
    let label: CheinCopy
    /// Prototype `.glass-btn`: a 44pt frosted circle with a hairline edge.
    var glass: Bool = false
    let action: () -> Void
    @Environment(\.cheinLang) private var lang

    var body: some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.chein(.body, weight: .semibold))
                .foregroundStyle(CheinColor.textPrimary)
                .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                .background {
                    if glass {
                        Circle()
                            .fill(.ultraThinMaterial)
                            .overlay(Circle().strokeBorder(CheinColor.textTertiary.opacity(0.5), lineWidth: 0.5))
                    }
                }
                .contentShape(Rectangle())
        }
        .buttonStyle(L06PressStyle())
        .accessibilityLabel(Text(label.text(lang)))
    }
}

extension View {
    /// QA-509: a `TextField` takes a tap on its line of text only. The space around it in its pill opens the keyboard
    /// too. It lies behind the field, so the field keeps its own taps (caret, selection) and buttons keep theirs.
    func l06FieldTap(_ focused: FocusState<Bool>.Binding) -> some View {
        background {
            Color.clear
                .contentShape(Rectangle())
                .onTapGesture { focused.wrappedValue = true }
                .accessibilityHidden(true)
        }
    }
}

struct L06PressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.96 : 1)
            .animation(CheinMotion.press, value: configuration.isPressed)
    }
}

@MainActor
struct L06Hold<Content: View>: View {
    var hold: Double = 0.48
    let onTap: () -> Void
    let onHold: () -> Void
    @ViewBuilder var content: () -> Content
    @State private var pressing = false
    @State private var armed: Date?
    @State private var opened = false
    @State private var token = 0

    var body: some View {
        content()
            .scaleEffect(pressing ? 0.96 : 1)
            .animation(CheinMotion.press, value: pressing)
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { value in
                        if armed == nil {
                            armed = Date()
                            pressing = true
                            opened = false
                            token += 1
                            let mark = token
                            Task { @MainActor in
                                try? await Task.sleep(for: .milliseconds(Int(hold * 1000)))
                                guard mark == token, armed != nil, !opened else { return }
                                opened = true
                                pressing = false
                                onHold()
                            }
                        }
                        if hypot(value.translation.width, value.translation.height) > CheinRadius.xs {
                            token += 1
                            armed = nil
                            pressing = false
                        }
                    }
                    .onEnded { _ in
                        let shouldTap = armed != nil && !opened
                        token += 1
                        armed = nil
                        pressing = false
                        if shouldTap { onTap() }
                    }
            )
    }
}

/// Pull to refresh on a page that reads from the server: `action` is the page's own live read, awaited, and the page
/// keeps what it shows while it reads. A sample page has nothing to read and no pull.
struct L06LiveRefresh: ViewModifier {
    let on: Bool
    let action: () async -> Void

    @ViewBuilder
    func body(content: Content) -> some View {
        if on {
            content.refreshable { await action() }
        } else {
            content
        }
    }
}

private struct L06PanelHeight: PreferenceKey {
    static var defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) { value = max(value, nextValue()) }
}

@MainActor
struct L06SheetSurface<Content: View>: View {
    let title: CheinCopy
    var covered = false
    let onClose: () -> Void
    @ViewBuilder var content: () -> Content
    @State private var shown = false
    @State private var drag: CGFloat = 0
    @State private var dragging = false
    @State private var contentHeight: CGFloat?
    @State private var panel: CGFloat = 1
    @State private var glassOn = false
    @State private var closing = false

    var body: some View {
        GeometryReader { geo in
            let travel = max(panel, 1)
            ZStack(alignment: .bottom) {
                Color.black.opacity(scrim(travel))
                    .ignoresSafeArea()
                    .onTapGesture { close(travel) }
                VStack(spacing: 0) {
                    VStack(spacing: CheinRadius.xs) {
                        Capsule()
                            .fill(CheinColor.textTertiary)
                            .frame(width: CheinSpace.sectionTop, height: CheinRadius.xs)
                        HStack {
                            CheinGlassClose { close(travel) }
                                .opacity(glassOn ? 1 : 0.6)
                                .scaleEffect(glassOn ? 1 : 0.6)
                            Spacer()
                            L06Label(title, style: .title3, weight: .bold)
                            Spacer()
                            Color.clear.frame(width: CheinHit.minimum, height: CheinHit.minimum)
                        }
                    }
                    .padding(.horizontal, CheinSpace.side)
                    .padding(.top, CheinRadius.s)
                    .contentShape(Rectangle())
                    .gesture(dragGesture(travel))
                    ScrollView {
                        content()
                            .padding(CheinSpace.side)
                            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { contentHeight = $0 }
                    }
                    .scrollBounceBehavior(.basedOnSize)
                    .frame(maxHeight: contentHeight)
                }
                .frame(maxWidth: .infinity)
                .background(CheinColor.ground, in: CheinRadius.continuous(CheinRadius.sheet))
                .background {
                    GeometryReader { proxy in
                        Color.clear.preference(key: L06PanelHeight.self, value: proxy.size.height)
                    }
                }
                .accessibilityElement(children: .contain)
                .accessibilityAddTraits(.isModal)
                .accessibilityHidden(covered)
                .accessibilityAction(.escape) { close(travel) }
                .scaleEffect(covered ? 0.92 : 1, anchor: .bottom)
                .offset(y: covered ? CheinRadius.xs : (shown ? max(0, drag) : travel))
                .animation(dragging ? nil : CheinMotion.sheet, value: shown)
                .animation(dragging ? nil : CheinMotion.sheet, value: drag)
                .animation(CheinMotion.sheet, value: covered)
                .frame(maxHeight: geo.size.height * 0.92, alignment: .bottom)
            }
            .onPreferenceChange(L06PanelHeight.self) { panel = $0 }
        }
        .ignoresSafeArea(edges: .bottom)
        .onAppear {
            withAnimation(CheinMotion.sheet) { shown = true }
            withAnimation(CheinMotion.glass) { glassOn = true }
        }
    }

    private func scrim(_ travel: CGFloat) -> Double {
        let progress = shown ? max(0, 1 - max(0, drag) / travel) : 0
        return 0.5 * progress
    }

    private func dragGesture(_ travel: CGFloat) -> some Gesture {
        DragGesture(minimumDistance: 0)
            .onChanged { value in
                guard !covered, !closing else { return }
                dragging = true
                drag = max(0, value.translation.height)
            }
            .onEnded { _ in
                guard !covered, !closing else { return }
                dragging = false
                if drag > travel * 0.5 {
                    close(travel)
                } else {
                    withAnimation(CheinMotion.sheet) { drag = 0 }
                }
            }
    }

    private func close(_ travel: CGFloat) {
        guard !closing else { return }
        closing = true
        dragging = false
        withAnimation(CheinMotion.sheet) {
            shown = false
            drag = travel
        }
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(330))
            onClose()
        }
    }
}

@MainActor
struct L06Avatar: View {
    let id: String
    var systemImage: String?
    var size: CGFloat = CheinHit.minimum
    @Environment(\.cheinLang) private var lang

    var body: some View {
        ZStack {
            Circle().fill(L06People.color(id))
            if systemImage == nil, let path = L06People.picture(id) {
                CheinPicture(path).clipShape(Circle())
            } else if let systemImage {
                Image(systemName: systemImage)
                    .font(.chein(.body, weight: .semibold))
                    .foregroundStyle(CheinColor.textPrimary)
            } else {
                Text(L06People.letter(id))
                    .font(.chein(size > CheinHit.minimum ? .title3 : .body, weight: .bold))
                    .foregroundStyle(CheinColor.textPrimary)
            }
        }
        .frame(width: size, height: size)
        // The circle keeps its size, so its letter stops growing before the edge.
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(L06People.name(id).text(lang)))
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
                    .buttonStyle(L06PressStyle())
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
        .animation(dragging ? nil : settle, value: offset)
    }

    @State private var dragging = false
    @State private var settle: Animation = CheinMotion.swipeBackCancel

    private var drag: some Gesture {
        DragGesture(minimumDistance: CheinRadius.xs, coordinateSpace: .local)
            .onChanged { value in
                guard abs(value.translation.width) > abs(value.translation.height) else { return }
                dragging = true
                offset = min(0, value.translation.width)
            }
            .onEnded { value in
                dragging = false
                let width = value.translation.width
                if width < -(reveal + CheinHit.minimum) {
                    settle = CheinMotion.swipeBackFinish
                    offset = 0
                    onFullSwipe()
                } else if width < -CheinHit.minimum {
                    settle = CheinMotion.swipeBackCancel
                    offset = -reveal
                } else {
                    settle = CheinMotion.swipeBackCancel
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
        .toggleStyle(CheinToggleStyle())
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
        .buttonStyle(L06PressStyle())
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
