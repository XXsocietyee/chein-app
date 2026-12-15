import SwiftUI
import CheinRoute
import CheinDesign
import CheinAssets

enum DiscordMeasure {
    static var cover: CGFloat { CheinSpace.rowHeight + CheinSpace.rowHeight }
    static var hero: CGFloat { cover + cover + CheinSpace.rowHeight }
    static var heroBleed: CGFloat { CheinSpace.sectionTop * 10 }
    static var heroUnderlap: CGFloat { CheinSpace.rowHeight + CheinSpace.cardGap + CheinSpace.titleToContent + CheinRadius.xs }
    static var map: CGFloat { CheinSpace.rowHeight + CheinSpace.side * 3 }
    static var avatar: CGFloat { CheinSpace.side + CheinSpace.side }
    static var avatarSmall: CGFloat { CheinSpace.side + CheinRadius.s }
    static var tile: CGFloat { CheinSpace.titleToContent + CheinRadius.s }
    static var radio: CGFloat { CheinSpace.titleToContent }
    static var upload: CGFloat { CheinSpace.rowHeight + CheinSpace.side + CheinRadius.m }
}

enum DiscordIconPlate {
    case plain
    case glass
    case fill
    case faint
}

enum DiscordBar {
    static var leading: ToolbarItemPlacement {
        #if os(iOS)
        .topBarLeading
        #else
        .navigation
        #endif
    }

    static var trailing: ToolbarItemPlacement {
        #if os(iOS)
        .topBarTrailing
        #else
        .primaryAction
        #endif
    }
}

extension View {
    @ViewBuilder
    func discordLargeTitle(_ large: Bool) -> some View {
        #if os(iOS)
        self.navigationBarTitleDisplayMode(large ? .large : .inline)
        #else
        self
        #endif
    }

    @ViewBuilder
    func discordHideSystemBack() -> some View {
        #if os(iOS)
        self.navigationBarBackButtonHidden(true)
        #else
        self
        #endif
    }

    @ViewBuilder
    func discordSheetDetents(full: Bool) -> some View {
        #if os(iOS)
        self.presentationDetents(full ? [.large] : [.medium, .large])
            .presentationDragIndicator(.visible)
        #else
        self
        #endif
    }

    /// Prototype `.field input`: 58 pt box, 22 pt continuous corners, red wash on `.err`.
    func discordInput(error: Bool = false) -> some View {
        font(.chein(.body))
            .foregroundStyle(CheinColor.textPrimary)
            .frame(maxWidth: .infinity, minHeight: CheinSpace.fieldHeight, alignment: .leading)
            .padding(.horizontal, CheinSpace.side)
            .background(error ? CheinColor.destructive.opacity(0.2) : CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
    }

    /// Prototype `.dcx-prefix`: the #/🔊 prefix box keeps its own 12 pt corners inside a `.field`.
    func discordPrefixInput(error: Bool = false) -> some View {
        frame(maxWidth: .infinity, minHeight: CheinSpace.fieldHeight, alignment: .leading)
            .padding(.horizontal, CheinSpace.side)
            .background(error ? CheinColor.destructive.opacity(0.2) : CheinColor.surface, in: CheinRadius.continuous(CheinRadius.s))
            .animation(CheinMotion.press, value: error)
    }

    /// Prototype `.field>label+input`: the label sits inside the 62 pt box (pair with `DiscordField(insetLabel: true)`).
    func discordInsetInput(error: Bool = false) -> some View {
        font(.chein(.body))
            .foregroundStyle(CheinColor.textPrimary)
            .padding(.top, CheinSpace.sectionTop)
            .padding(.bottom, CheinRadius.s)
            .padding(.horizontal, CheinSpace.side)
            .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight, alignment: .leading)
            .background(error ? CheinColor.destructive.opacity(0.2) : CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
            .animation(CheinMotion.press, value: error)
    }
}

func discordTint(_ index: Int) -> Color {
    switch index % 5 {
    case 0: CheinColor.accent
    case 1: CheinColor.success
    case 2: CheinColor.warning
    case 3: CheinColor.sealInk
    default: CheinColor.textSecondary
    }
}

func discordInk(on index: Int) -> Color {
    switch index % 5 {
    case 1, 2: CheinColor.primaryText
    default: CheinColor.textPrimary
    }
}

struct DiscordText: View {
    let copy: CheinCopy
    var style: CheinTextStyle = .body
    var weight: Font.Weight?
    var color: Color = CheinColor.textPrimary
    var alignment: TextAlignment = .leading
    var lines: Int? = nil

    @Environment(\.cheinLang) private var lang

    var body: some View {
        Text(copy.text(lang))
            .font(.chein(style, weight: weight))
            .foregroundStyle(color)
            .multilineTextAlignment(alignment)
            .lineLimit(lines)
            .fixedSize(horizontal: false, vertical: true)
    }
}

struct DiscordChrome: ViewModifier {
    let title: String
    let large: Bool
    let showsBack: Bool
    let settings: Bool
    let heroBack: Bool

    @Environment(\.dismiss) private var dismiss
    @State private var backX: CGFloat = 0
    @State private var trackingBack = false
    @State private var pageWidth: CGFloat = 1000
    @State private var backTick = 0
    @State private var backFinished = false

    func body(content: Content) -> some View {
        content
            .offset(x: showsBack ? backX : 0)
            .background {
                GeometryReader { proxy in
                    Color.clear.preference(key: DiscordWidthKey.self, value: proxy.size.width)
                }
            }
            .onPreferenceChange(DiscordWidthKey.self) { width in
                if width > 1 { pageWidth = width }
            }
            .simultaneousGesture(backSwipe)
            .cheinHaptic(backFinished ? .light : .selection, trigger: backTick)
            .navigationTitle(title)
            .discordLargeTitle(large)
            .discordHideSystemBack()
            .toolbar {
                if canGoBack && !heroBack {
                    ToolbarItem(placement: DiscordBar.leading) {
                        CheinBackButton(action: goBack)
                    }
                }
                if canGoBack && heroBack {
                    ToolbarItem(placement: DiscordBar.leading) {
                        CheinBackButton(action: goBack)
                            .background(.ultraThinMaterial, in: Circle())
                            .modifier(DiscordGlassPlate(enabled: true))
                    }
                }
            }
            .background {
                if settings || heroBack {
                    (settings ? CheinColor.settingsGround : CheinColor.ground).ignoresSafeArea()
                } else {
                    CheinAmbientGround()
                }
            }
    }

    private var canGoBack: Bool { showsBack || CheinRoute.hasExit }

    private func goBack() {
        if showsBack { dismiss() } else { CheinRoute.exitRoute() }
    }

    private var backSwipe: some Gesture {
        DragGesture(minimumDistance: CheinRadius.xs, coordinateSpace: .local)
            .onChanged { value in
                guard showsBack else { return }
                if !trackingBack {
                    let dx = value.translation.width
                    let dy = value.translation.height
                    guard value.startLocation.x < CheinSpace.titleToContent, dx > CheinRadius.xs, abs(dx) > abs(dy) else { return }
                    trackingBack = true
                }
                let dx = value.translation.width
                backX = dx < 0 ? dx / 3 : max(0, dx)
            }
            .onEnded { value in
                guard trackingBack else { return }
                trackingBack = false
                let projected = value.predictedEndTranslation.width
                if projected > pageWidth * 0.5 {
                    backFinished = true
                    backTick += 1
                    withAnimation(CheinMotion.swipeBackFinish) { backX = pageWidth }
                    Task { @MainActor in
                        try? await Task.sleep(nanoseconds: 320_000_000)
                        var transaction = Transaction()
                        transaction.disablesAnimations = true
                        withTransaction(transaction) { dismiss() }
                    }
                } else {
                    backFinished = false
                    backTick += 1
                    withAnimation(CheinMotion.swipeBackCancel) { backX = 0 }
                }
            }
    }
}

private struct DiscordWidthKey: PreferenceKey {
    static var defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) { value = nextValue() }
}

extension View {
    func discordChrome(title: String, large: Bool = true, showsBack: Bool, settings: Bool = false, heroBack: Bool = false) -> some View {
        modifier(DiscordChrome(title: title, large: large, showsBack: showsBack, settings: settings, heroBack: heroBack))
    }

    @ViewBuilder
    func discordNavVisible(_ visible: Bool) -> some View {
        #if os(iOS)
        self.toolbarBackground(visible ? .automatic : .hidden, for: .navigationBar)
        #else
        self
        #endif
    }

    @ViewBuilder
    func discordDeleteSwipe(title: String, action: @escaping () -> Void) -> some View {
        #if os(iOS)
        self.swipeActions(edge: .trailing, allowsFullSwipe: true) {
            Button(action: action) {
                Text(title)
            }
            .tint(CheinColor.destructive)
        }
        #else
        self
        #endif
    }
}

struct DiscordPress: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .opacity(configuration.isPressed ? 0.72 : 1)
            .scaleEffect(configuration.isPressed ? 0.98 : 1)
            .animation(CheinMotion.press, value: configuration.isPressed)
    }
}

struct DiscordGlassPlate: ViewModifier {
    var enabled: Bool
    @State private var shown = false

    func body(content: Content) -> some View {
        content
            .scaleEffect(!enabled || shown ? 1 : 0.9)
            .opacity(!enabled || shown ? 1 : 0)
            .onAppear {
                guard enabled else { return }
                withAnimation(CheinMotion.glass) { shown = true }
            }
    }
}

final class DiscordSheetDrag: ObservableObject {
    @Published var offset: CGFloat = 720
    @Published var dismissTick = 0
    var height: CGFloat = 0
    var settle: Animation = CheinMotion.sheet
    var onDismiss: () -> Void = {}
    private var closing = false

    func follow(_ raw: CGFloat) {
        if raw < 0 {
            offset = -CGFloat(pow(Double(-raw), 0.7))
        } else {
            offset = raw
        }
    }

    func release(predicted: CGFloat) {
        if predicted > max(height, 1) * 0.5 {
            dismissTick += 1
            finish()
        } else {
            withAnimation(settle) { offset = 0 }
        }
    }

    func finish() {
        guard !closing else { return }
        closing = true
        withAnimation(settle) { offset = height + CheinSpace.side }
        let action = onDismiss
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 330_000_000)
            action()
        }
    }

    func reopen(present: Animation) {
        closing = false
        offset = height > 1 ? height : 720
        withAnimation(present) { offset = 0 }
    }
}

private struct DiscordSheetDragKey: EnvironmentKey {
    static let defaultValue: DiscordSheetDrag? = nil
}

extension EnvironmentValues {
    var discordSheetDrag: DiscordSheetDrag? {
        get { self[DiscordSheetDragKey.self] }
        set { self[DiscordSheetDragKey.self] = newValue }
    }
}

func discordSheetDragGesture(_ drag: DiscordSheetDrag?) -> some Gesture {
    DragGesture(minimumDistance: 6)
        .onChanged { value in drag?.follow(value.translation.height) }
        .onEnded { value in drag?.release(predicted: value.predictedEndTranslation.height) }
}

struct DiscordGrabber: View {
    @Environment(\.discordSheetDrag) private var drag
    @Environment(\.cheinLang) private var lang

    var body: some View {
        Capsule()
            .fill(CheinColor.textTertiary)
            .frame(width: CheinSpace.titleToContent + CheinSpace.side, height: CheinRadius.xs)
            .padding(.vertical, CheinRadius.s)
            .frame(maxWidth: .infinity)
            .contentShape(Rectangle())
            .gesture(discordSheetDragGesture(drag))
            .accessibilityLabel(Text(CheinCopy(zh: "调整高度", en: "Resize").text(lang)))
            .accessibilityAddTraits(.isButton)
    }
}

struct DiscordDragHeader<Content: View>: View {
    @Environment(\.discordSheetDrag) private var drag
    @ViewBuilder var content: () -> Content

    var body: some View {
        content()
            .contentShape(Rectangle())
            .gesture(discordSheetDragGesture(drag))
    }
}

private struct DiscordSheetHeightKey: PreferenceKey {
    static var defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) { value = max(value, nextValue()) }
}

struct DiscordFingerSheet<Content: View>: View {
    var present: Animation
    var settle: Animation
    var behind: DiscordSheet? = nil
    var identity: String = ""
    var onDismiss: () -> Void
    @ViewBuilder var content: () -> Content

    @StateObject private var drag = DiscordSheetDrag()
    @State private var recessed = false
    @Environment(\.cheinLang) private var lang

    var body: some View {
        let travel = max(drag.height, 1)
        let progress = max(0, 1 - max(0, drag.offset) / travel)
        ZStack(alignment: .bottom) {
            CheinColor.settingsGround
                .opacity(0.72 * progress)
                .ignoresSafeArea()
                .contentShape(Rectangle())
                .onTapGesture { drag.finish() }
                .accessibilityLabel(Text(CheinCopy(zh: "取消", en: "Cancel").text(lang)))
                .accessibilityAddTraits(.isButton)
            if let behind {
                DiscordSheetHost(kind: behind)
                    .scaleEffect(recessed ? 0.92 : 1)
                    .offset(y: recessed ? CheinRadius.xs : 0)
                    .allowsHitTesting(false)
            }
            content()
                .fixedSize(horizontal: false, vertical: true)
                .overlay {
                    GeometryReader { proxy in
                        Color.clear.preference(key: DiscordSheetHeightKey.self, value: proxy.size.height)
                    }
                }
                .offset(y: drag.offset)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
        .environment(\.discordSheetDrag, drag)
        .cheinHaptic(.light, trigger: drag.dismissTick)
        .onPreferenceChange(DiscordSheetHeightKey.self) { height in
            if height > 1 { drag.height = height }
        }
        .onAppear {
            drag.settle = settle
            drag.onDismiss = onDismiss
            drag.offset = drag.height > 1 ? drag.height : 720
            withAnimation(present) { drag.offset = 0 }
            if behind != nil {
                withAnimation(CheinMotion.sheet) { recessed = true }
            }
        }
        .onChange(of: identity) { newValue in
            guard !newValue.isEmpty else { return }
            drag.settle = settle
            drag.onDismiss = onDismiss
            drag.reopen(present: present)
        }
        .onChange(of: behind?.id) { _ in
            recessed = behind == nil
            if behind != nil {
                withAnimation(CheinMotion.sheet) { recessed = true }
            }
        }
    }
}

struct DiscordIconButton: View {
    let systemName: String
    let label: CheinCopy
    var haptic: CheinHaptic = .selection
    var plate: DiscordIconPlate = .plain
    let action: () -> Void

    @Environment(\.cheinLang) private var lang
    @State private var taps = 0

    var body: some View {
        Button {
            taps += 1
            action()
        } label: {
            Image(systemName: systemName)
                .font(.chein(.body, weight: .semibold))
                .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                .contentShape(Rectangle())
                .background { plateMark }
        }
        .buttonStyle(DiscordPress())
        .modifier(DiscordGlassPlate(enabled: plate == .glass))
        .foregroundStyle(CheinColor.textPrimary)
        .accessibilityLabel(label.text(lang))
        .cheinHaptic(haptic, trigger: taps)
    }

    @ViewBuilder
    private var plateMark: some View {
        switch plate {
        case .plain:
            EmptyView()
        case .glass:
            Circle()
                .fill(.ultraThinMaterial)
                .overlay(Circle().strokeBorder(CheinColor.textPrimary.opacity(0.16)))
        case .fill:
            Circle().fill(CheinColor.secondaryFill)
        case .faint:
            Circle().fill(CheinColor.textPrimary.opacity(0.1))
        }
    }
}

struct DiscordSectionTitle: View {
    let copy: CheinCopy

    var body: some View {
        DiscordText(copy: copy, style: .footnote, weight: .semibold, color: CheinColor.textSecondary)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, CheinSpace.side)
            .padding(.top, CheinSpace.sectionTop)
    }
}

struct DiscordSubtitle: View {
    let copy: CheinCopy
    var alignment: TextAlignment = .leading

    var body: some View {
        DiscordText(copy: copy, style: .subhead, color: CheinColor.textSecondary, alignment: alignment)
            .frame(maxWidth: .infinity, alignment: alignment == .center ? .center : .leading)
            .padding(.horizontal, CheinSpace.side)
            .padding(.top, CheinRadius.s)
    }
}

struct DiscordFoot: View {
    let copy: CheinCopy

    var body: some View {
        DiscordText(copy: copy, style: .footnote, color: CheinColor.textSecondary)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, CheinSpace.side)
            .padding(.top, CheinRadius.s)
    }
}

struct DiscordGroup<Content: View>: View {
    @ViewBuilder var content: () -> Content

    var body: some View {
        VStack(spacing: 0) { content() }
            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
            .padding(.horizontal, CheinSpace.side)
            .padding(.top, CheinSpace.cardGap)
    }
}

struct DiscordRow: View {
    let title: CheinCopy
    var subtitle: CheinCopy?
    var value: String?
    var symbol: String?
    var destructive: Bool = false
    var chevron: Bool = false
    var toggle: Binding<Bool>?
    var action: (() -> Void)?

    @Environment(\.cheinLang) private var lang
    @State private var taps = 0

    var body: some View {
        Group {
            if let toggle {
                labeled.frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight, alignment: .leading)
                    .padding(.horizontal, CheinSpace.side)
                    .overlay(alignment: .trailing) {
                        Toggle("", isOn: toggle)
                            .labelsHidden()
                            .tint(CheinColor.accent)
                            .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
                            .padding(.trailing, CheinSpace.side)
                    }
                    .onChange(of: toggle.wrappedValue) { _ in taps += 1 }
                    .cheinHaptic(.selection, trigger: taps)
            } else if let action {
                Button {
                    taps += 1
                    action()
                } label: {
                    labeled
                        .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight, alignment: .leading)
                        .padding(.horizontal, CheinSpace.side)
                        .contentShape(Rectangle())
                }
                .buttonStyle(DiscordPress())
                .cheinHaptic(.selection, trigger: taps)
            } else {
                labeled
                    .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight, alignment: .leading)
                    .padding(.horizontal, CheinSpace.side)
            }
        }
        .accessibilityElement(children: .combine)
    }

    private var labeled: some View {
        HStack(spacing: CheinRadius.s) {
            if let symbol {
                Image(systemName: symbol)
                    .font(.chein(.body, weight: .semibold))
                    .foregroundStyle(destructive ? CheinColor.destructive : CheinColor.textSecondary)
                    .frame(width: CheinSpace.side + CheinSpace.titleToContent, height: CheinSpace.side + CheinSpace.titleToContent)
                    .background(CheinColor.secondaryFill, in: Circle())
            }
            VStack(alignment: .leading, spacing: CheinRadius.xs) {
                DiscordText(
                    copy: title,
                    style: .body,
                    color: destructive ? CheinColor.destructive : CheinColor.textPrimary
                )
                if let subtitle {
                    DiscordText(copy: subtitle, style: .footnote, color: CheinColor.textSecondary)
                }
            }
            Spacer(minLength: CheinRadius.s)
            if let value {
                Text(value)
                    .font(.chein(.body))
                    .foregroundStyle(CheinColor.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if chevron {
                Image(systemName: "chevron.right")
                    .font(.chein(.footnote, weight: .semibold))
                    .foregroundStyle(CheinColor.textTertiary)
            }
            if toggle != nil {
                Color.clear.frame(width: CheinHit.minimum, height: CheinHit.minimum)
            }
        }
    }
}

struct DiscordHairline: View {
    var body: some View {
        Divider()
            .overlay(CheinColor.textTertiary)
            .padding(.leading, CheinSpace.side)
            .accessibilityHidden(true)
    }
}

struct DiscordWideButton: View {
    let title: CheinCopy
    var symbol: String?
    var symbolTrailing = false
    var kind: CheinButton.Kind = .primary
    var hairline = false
    var ink: Color? = nil
    var haptic: CheinHaptic = .medium
    let action: () -> Void

    @Environment(\.cheinLang) private var lang
    @State private var taps = 0

    var body: some View {
        Button {
            taps += 1
            action()
        } label: {
            HStack(spacing: CheinRadius.s) {
                if let symbol, !symbolTrailing {
                    Image(systemName: symbol)
                        .font(.chein(.body, weight: .semibold))
                }
                Text(title.text(lang))
                    .font(.chein(.body, weight: .semibold))
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                if let symbol, symbolTrailing {
                    Image(systemName: symbol)
                        .font(.chein(.body, weight: .semibold))
                }
            }
            .foregroundStyle(ink ?? (kind == .primary ? CheinColor.primaryText : CheinColor.textPrimary))
            .frame(maxWidth: .infinity, minHeight: CheinSpace.cta)
            .padding(.horizontal, CheinSpace.side)
            .background(wideFill, in: Capsule())
            .overlay {
                if hairline && kind != .primary {
                    Capsule().strokeBorder(CheinColor.textPrimary.opacity(0.14))
                }
            }
        }
        .buttonStyle(DiscordPress())
        .cheinHaptic(haptic, trigger: taps)
    }

    private var wideFill: Color {
        if kind == .primary { return CheinColor.primaryFill }
        if hairline { return CheinColor.textPrimary.opacity(0.08) }
        return CheinColor.secondaryFill
    }
}

struct DiscordDangerButton: View {
    let title: CheinCopy
    let action: () -> Void

    @Environment(\.cheinLang) private var lang
    @State private var taps = 0

    var body: some View {
        Button {
            taps += 1
            action()
        } label: {
            Text(title.text(lang))
                .font(.chein(.body, weight: .semibold))
                .foregroundStyle(CheinColor.textPrimary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, minHeight: CheinSpace.cta)
                .padding(.horizontal, CheinSpace.side)
                .background(CheinColor.destructive, in: Capsule())
        }
        .buttonStyle(DiscordPress())
        .cheinHaptic(.warning, trigger: taps)
    }
}

struct DiscordPrimaryBar: View {
    let title: CheinCopy
    let isComplete: Bool
    let missing: CheinCopy
    var saving: Bool = false
    var onIncomplete: () -> Void = {}
    let action: () -> Void

    @Environment(\.cheinLang) private var lang
    @State private var note: CheinCopy?
    @State private var taps = 0

    var body: some View {
        VStack(spacing: CheinRadius.s) {
            Button {
                guard !saving else { return }
                taps += 1
                if isComplete {
                    note = nil
                    action()
                } else {
                    note = missing
                    onIncomplete()
                }
            } label: {
                Group {
                    if saving {
                        ProgressView()
                            .tint(CheinColor.primaryText)
                    } else {
                        Text(title.text(lang))
                            .font(.chein(.body, weight: .semibold))
                            .multilineTextAlignment(.center)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .foregroundStyle(CheinColor.primaryText)
                .frame(maxWidth: .infinity, minHeight: CheinSpace.cta)
                .padding(.horizontal, CheinSpace.side)
                .background(CheinColor.primaryFill, in: Capsule())
            }
            .buttonStyle(DiscordPress())
            .disabled(saving)
            .opacity(saving || isComplete ? 1 : 0.35)
            .grayscale(saving || isComplete ? 0 : 1)
            .cheinHaptic(isComplete ? .medium : .warning, trigger: taps)

            if let note, !saving {
                DiscordText(copy: note, style: .footnote, color: CheinColor.textSecondary, alignment: .center)
                    .frame(maxWidth: .infinity)
            }
        }
    }
}

struct DiscordPill: View {
    let title: CheinCopy
    var symbol: String?
    var kind: CheinButton.Kind = .secondary
    var emphasis: Bool = false
    var subdued: Bool = false
    var haptic: CheinHaptic = .medium
    let action: () -> Void

    @Environment(\.cheinLang) private var lang
    @State private var taps = 0

    private var ink: Color {
        if emphasis { return CheinColor.textPrimary }
        return kind == .primary ? CheinColor.primaryText : CheinColor.textPrimary
    }

    private var fill: Color {
        if emphasis { return CheinColor.accent }
        if subdued { return CheinColor.textPrimary.opacity(0.1) }
        return kind == .primary ? CheinColor.primaryFill : CheinColor.secondaryFill
    }

    var body: some View {
        Button {
            taps += 1
            action()
        } label: {
            HStack(spacing: CheinRadius.xs) {
                if let symbol {
                    Image(systemName: symbol)
                        .font(.chein(.footnote, weight: .semibold))
                }
                Text(title.text(lang))
                    .font(.chein(.footnote, weight: .semibold))
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
                    .fixedSize(horizontal: true, vertical: true)
            }
            .foregroundStyle(ink)
            .padding(.horizontal, CheinSpace.side)
            .frame(minHeight: CheinHit.minimum)
            .background(fill, in: Capsule())
        }
        .buttonStyle(DiscordPress())
        .cheinHaptic(haptic, trigger: taps)
    }
}

struct DiscordEmpty: View {
    let symbol: String
    let title: CheinCopy
    var detail: CheinCopy?
    var actionTitle: CheinCopy?
    var action: (() -> Void)?

    var body: some View {
        VStack(spacing: CheinSpace.side) {
            Image(systemName: symbol)
                .font(.chein(.title2, weight: .semibold))
                .foregroundStyle(CheinColor.textPrimary)
                .frame(width: CheinSpace.rowHeight, height: CheinSpace.rowHeight)
                .background(CheinColor.surface, in: Circle())
            DiscordText(copy: title, style: .title3, weight: .bold, alignment: .center)
                .frame(maxWidth: .infinity)
            if let detail {
                DiscordText(copy: detail, style: .body, color: CheinColor.textSecondary, alignment: .center)
                    .frame(maxWidth: .infinity)
            }
            if let actionTitle, let action {
                CheinButton(actionTitle.text(lang), action: action)
            }
        }
        .padding(CheinSpace.side)
        .padding(.top, CheinSpace.sectionTop)
    }

    @Environment(\.cheinLang) private var lang
}

struct DiscordSkeleton: View {
    var rows: Int = 4
    var height: CGFloat = DiscordMeasure.cover

    var body: some View {
        VStack(spacing: CheinSpace.cardGap) {
            ForEach(0..<rows, id: \.self) { _ in
                CheinRadius.continuous(CheinRadius.card)
                    .fill(CheinColor.surface)
                    .frame(height: height)
            }
        }
        .padding(CheinSpace.side)
        .accessibilityLabel(Text("Loading"))
    }
}

struct DiscordField<Content: View>: View {
    let label: CheinCopy
    var hint: CheinCopy?
    var error: CheinCopy?
    var counter: String?
    var insetLabel = false
    @ViewBuilder var content: () -> Content

    var body: some View {
        VStack(alignment: .leading, spacing: CheinRadius.s) {
            if !insetLabel {
                DiscordText(copy: label, style: .footnote, weight: .semibold, color: CheinColor.textSecondary)
            }
            content()
                .overlay(alignment: .topLeading) {
                    if insetLabel {
                        DiscordText(copy: label, style: .caption, weight: .medium, color: CheinColor.textTertiary)
                            .padding(.top, CheinRadius.s)
                            .padding(.leading, CheinSpace.side)
                            .allowsHitTesting(false)
                    }
                }
            HStack(alignment: .firstTextBaseline, spacing: CheinRadius.s) {
                if let error {
                    DiscordText(copy: error, style: .footnote, color: CheinColor.destructive)
                } else if let hint {
                    DiscordText(copy: hint, style: .footnote, color: CheinColor.textTertiary)
                }
                Spacer(minLength: CheinRadius.s)
                if let counter {
                    Text(counter)
                        .font(.chein(.footnote))
                        .foregroundStyle(CheinColor.textTertiary)
                }
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, CheinSpace.cardGap)
    }
}

/// Prototype `ui.seg(..., 'fill')`: equal-width underline tabs on a hairline, the 3 pt bar springs to the
/// selected tab; selected label bold + primary ink, others tertiary.
struct DiscordSegments: View {
    let titles: [CheinCopy]
    @Binding var selection: Int

    @Environment(\.cheinLang) private var lang
    @Namespace private var bar

    var body: some View {
        HStack(spacing: 0) {
            ForEach(titles.indices, id: \.self) { index in
                let on = selection == index
                Button {
                    withAnimation(CheinMotion.pop) { selection = index }
                } label: {
                    Text(titles[index].text(lang))
                        .font(.chein(.subhead, weight: on ? .bold : .semibold))
                        .foregroundStyle(on ? CheinColor.textPrimary : CheinColor.textTertiary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                        .padding(.horizontal, CheinRadius.xs)
                        .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                        .contentShape(Rectangle())
                        .overlay(alignment: .bottom) {
                            if on {
                                // Prototype `cyt-fill`: a short 36 pt bar centred under the label, not the cell width.
                                Capsule()
                                    .fill(CheinColor.textPrimary)
                                    .frame(width: 36, height: 3)
                                    .matchedGeometryEffect(id: "bar", in: bar)
                            }
                        }
                }
                .buttonStyle(DiscordPress())
                .accessibilityAddTraits(on ? [.isSelected, .isButton] : .isButton)
            }
        }
        .overlay(alignment: .bottom) {
            Rectangle()
                .fill(CheinColor.textPrimary.opacity(0.08))
                .frame(height: 1)
                .allowsHitTesting(false)
        }
        .padding(.horizontal, CheinSpace.side)
        .accessibilityElement(children: .contain)
        .cheinHaptic(.selection, trigger: selection)
    }
}

/// Prototype pane switch: rows of the newly shown pane rise in, 40 ms apart.
struct DiscordRise: ViewModifier {
    let index: Int
    let token: Int
    @State private var shown = false

    func body(content: Content) -> some View {
        content
            .opacity(shown ? 1 : 0)
            .offset(y: shown ? 0 : CheinRadius.m)
            .onAppear { rise() }
            .onChange(of: token) { _ in
                shown = false
                rise()
            }
    }

    private func rise() {
        let step = Double(min(index, 9)) * 0.04
        DispatchQueue.main.async {
            withAnimation(CheinMotion.push.delay(step)) { shown = true }
        }
    }
}

extension View {
    func discordRise(_ index: Int, token: Int = 0) -> some View {
        modifier(DiscordRise(index: index, token: token))
    }
}

struct DiscordSearchField: View {
    let prompt: CheinCopy
    @Binding var text: String

    @Environment(\.cheinLang) private var lang

    var body: some View {
        HStack(spacing: CheinRadius.s) {
            Image(systemName: "magnifyingglass")
                .font(.chein(.body, weight: .semibold))
                .foregroundStyle(CheinColor.textSecondary)
            TextField(prompt.text(lang), text: $text)
                .font(.chein(.body))
                .foregroundStyle(CheinColor.textPrimary)
                .textFieldStyle(.plain)
        }
        .padding(.horizontal, CheinSpace.side)
        .frame(minHeight: CheinSpace.fieldHeight)
        .background(CheinColor.surface, in: Capsule())
        .padding(.horizontal, CheinSpace.side)
        .accessibilityLabel(prompt.text(lang))
    }
}

struct DiscordChoice: View {
    let title: CheinCopy
    let detail: CheinCopy
    let symbol: String
    let selected: Bool
    let action: () -> Void

    @State private var taps = 0

    var body: some View {
        Button {
            taps += 1
            action()
        } label: {
            HStack(spacing: CheinRadius.s) {
                Image(systemName: symbol)
                    .font(.chein(.body, weight: .semibold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .frame(width: DiscordMeasure.tile, height: DiscordMeasure.tile)
                    .background(CheinColor.secondaryFill, in: CheinRadius.continuous(CheinRadius.s))
                VStack(alignment: .leading, spacing: CheinRadius.xs) {
                    DiscordText(copy: title, style: .body, weight: .semibold)
                    DiscordText(copy: detail, style: .footnote, color: CheinColor.textTertiary)
                }
                Spacer(minLength: CheinRadius.s)
                DiscordRadioMark(on: selected)
            }
            .padding(CheinSpace.side)
            .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight, alignment: .leading)
            .background(selected ? CheinColor.accent.opacity(0.12) : CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
            .overlay {
                CheinRadius.continuous(CheinRadius.m)
                    .strokeBorder(selected ? CheinColor.accent : Color.clear)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(DiscordPress())
        .cheinHaptic(.selection, trigger: taps)
    }
}

struct DiscordRadioMark: View {
    let on: Bool

    var body: some View {
        ZStack {
            Circle().fill(on ? CheinColor.accent : CheinColor.textTertiary)
            Circle().fill(CheinColor.surface).padding(on ? CheinRadius.s : CheinRadius.xs)
        }
        .frame(width: DiscordMeasure.radio, height: DiscordMeasure.radio)
        .accessibilityHidden(true)
    }
}

struct DiscordRadioRow: View {
    let title: CheinCopy
    let selected: Bool
    let action: () -> Void

    @State private var taps = 0

    var body: some View {
        Button {
            taps += 1
            action()
        } label: {
            HStack(spacing: CheinRadius.s) {
                DiscordText(copy: title, style: .body)
                Spacer(minLength: CheinRadius.s)
                DiscordRadioMark(on: selected)
            }
            .padding(.horizontal, CheinSpace.side)
            .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(DiscordPress())
        .accessibilityAddTraits(selected ? .isSelected : [])
        .cheinHaptic(.selection, trigger: taps)
    }
}

struct DiscordAvatar: View {
    let letter: String
    let tint: Int
    var size: CGFloat = DiscordMeasure.avatarSmall
    /// A prototype picture (`assets/…`). People without one keep the lettered colour disc, as `CH.avatarHtml` does.
    var picture: String? = nil

    var body: some View {
        if let picture {
            CheinPicture(picture)
                .frame(width: size, height: size)
                .clipShape(Circle())
        } else {
            Text(letter)
                .font(.chein(.footnote, weight: .bold))
                .foregroundStyle(discordInk(on: tint))
                .frame(width: size, height: size)
                .background(discordTint(tint), in: Circle())
        }
    }
}

/// The prototype's `FACES` strip: three memoji and the player's own photo, used on event cards and the event page.
enum DiscordFaces {
    static let all: [String] = ["member/memoji-1.webp", "member/memoji-2.webp", "member/memoji-3.webp", "avatar.jpg"]
}

struct DiscordStatusChip: View {
    let title: CheinCopy
    var live: Bool

    var body: some View {
        DiscordText(
            copy: title,
            style: .footnote,
            weight: .bold,
            color: live ? CheinColor.primaryText : CheinColor.textPrimary
        )
        .padding(.horizontal, CheinRadius.s)
        .padding(.vertical, CheinRadius.xs)
        .background(live ? CheinColor.accent : CheinColor.secondaryFill, in: Capsule())
    }
}

struct DiscordToastBar: View {
    @EnvironmentObject private var session: DiscordSession

    var body: some View {
        if let toast = session.toast {
            DiscordText(copy: toast, style: .subhead, weight: .semibold, alignment: .center)
                .frame(maxWidth: .infinity)
                .padding(CheinSpace.side)
                .background(.ultraThinMaterial, in: CheinRadius.continuous(CheinRadius.card))
                .padding(.horizontal, CheinSpace.side)
                .padding(.bottom, CheinRadius.s)
                .transition(.move(edge: .bottom).combined(with: .opacity))
        }
    }
}

struct DiscordUndoBar: View {
    @EnvironmentObject private var session: DiscordSession
    @State private var taps = 0

    var body: some View {
        if let undo = session.undo {
            HStack(spacing: CheinRadius.s) {
                DiscordText(copy: undo.message, style: .subhead, weight: .semibold)
                Spacer(minLength: CheinRadius.s)
                Button {
                    taps += 1
                    session.undoDelete()
                } label: {
                    DiscordText(copy: CheinCopy(zh: "撤销", en: "Undo"), style: .subhead, weight: .bold, color: CheinColor.primaryText)
                        .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
                        .padding(.horizontal, CheinRadius.s)
                        .background(CheinColor.primaryFill, in: Capsule())
                }
                .buttonStyle(DiscordPress())
                .cheinHaptic(.light, trigger: taps)
            }
            .padding(.leading, CheinSpace.side)
            .padding(.trailing, CheinRadius.s)
            .background(.ultraThinMaterial, in: CheinRadius.continuous(CheinRadius.card))
            .padding(.horizontal, CheinSpace.side)
        }
    }
}

struct DiscordDialogCard: View {
    @EnvironmentObject private var session: DiscordSession
    @Environment(\.cheinLang) private var lang

    var body: some View {
        ZStack {
            if session.dialog != nil {
                Button {
                    session.dialog = nil
                } label: {
                    CheinColor.settingsGround.opacity(0.72).ignoresSafeArea()
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Text(CheinCopy(zh: "取消", en: "Cancel").text(lang)))
                .transition(.opacity)
            }
            if let dialog = session.dialog {
                VStack(alignment: .center, spacing: CheinSpace.side) {
                    DiscordText(copy: dialog.title, style: .title3, weight: .bold, alignment: .center)
                        .frame(maxWidth: .infinity)
                    if let message = dialog.message {
                        DiscordText(copy: message, style: .body, color: CheinColor.textSecondary, alignment: .center)
                            .frame(maxWidth: .infinity)
                    }
                    if dialog.destructive {
                        DiscordWideButton(
                            title: dialog.confirm,
                            ink: CheinColor.destructive,
                            haptic: .warning
                        ) { session.confirmDialog() }
                    } else {
                        DiscordWideButton(title: dialog.confirm) { session.confirmDialog() }
                    }
                    DiscordWideButton(title: CheinCopy(zh: "取消", en: "Cancel"), kind: .secondary) {
                        session.dialog = nil
                    }
                }
                .padding(CheinSpace.side)
                .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.sheet))
                .padding(CheinSpace.side)
                .transition(.scale(scale: 1.08).combined(with: .opacity))
            }
        }
    }
}

struct DiscordShareSheet: View {
    @EnvironmentObject private var session: DiscordSession
    @Environment(\.dismiss) private var dismiss
    @Environment(\.discordSheetDrag) private var drag

    private let items: [(String, CheinCopy, CheinCopy)] = [
        ("bubble.left", CheinCopy(zh: "微信好友", en: "WeChat friends"), CheinCopy(zh: "已发送给微信好友", en: "Sent to WeChat friend")),
        ("sparkles", CheinCopy(zh: "朋友圈", en: "Moments"), CheinCopy(zh: "已分享到朋友圈", en: "Shared to Moments")),
        ("link", CheinCopy(zh: "复制链接", en: "Copy link"), CheinCopy(zh: "已复制链接", en: "Link copied")),
        ("camera", CheinCopy(zh: "生成海报", en: "Create poster"), CheinCopy(zh: "海报已生成，长按可保存", en: "Poster ready. Touch and hold to save.")),
        ("arrow.down", CheinCopy(zh: "保存图片", en: "Save image"), CheinCopy(zh: "已保存到相册", en: "Saved to Photos"))
    ]

    var body: some View {
        DiscordSheetFrame(title: CheinCopy(zh: "分享", en: "Share"), full: false) {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: CheinSpace.side) {
                    ForEach(items.indices, id: \.self) { index in
                        let item = items[index]
                        VStack(spacing: CheinRadius.s) {
                            DiscordIconButton(systemName: item.0, label: item.1, plate: .glass) {
                                session.show(item.2)
                                closeShare()
                            }
                            DiscordText(copy: item.1, style: .caption, color: CheinColor.textSecondary, alignment: .center)
                                .frame(width: CheinSpace.rowHeight)
                        }
                    }
                }
                .padding(CheinSpace.side)
            }
        }
    }

    private func closeShare() {
        if let drag {
            drag.finish()
        } else {
            dismiss()
        }
    }
}

struct DiscordSheetFrame<Content: View>: View {
    let title: CheinCopy
    var full: Bool
    @ViewBuilder var content: () -> Content

    @Environment(\.cheinLang) private var lang
    @Environment(\.dismiss) private var dismiss
    @Environment(\.discordSheetDrag) private var drag

    var body: some View {
        if drag != nil {
            fingerCard
        } else {
            NavigationStack {
                ScrollView { content() }
                    .navigationTitle(title.text(lang))
                    .discordLargeTitle(false)
                    .toolbar {
                        ToolbarItem(placement: DiscordBar.leading) {
                            CheinGlassClose { closeSheet() }
                        }
                    }
                    .background(CheinColor.ground.ignoresSafeArea())
            }
            .discordSheetDetents(full: full)
            .overlay(alignment: .bottom) { DiscordToastBar() }
            .preferredColorScheme(.dark)
        }
    }

    private var fingerCard: some View {
        VStack(spacing: 0) {
            VStack(spacing: CheinRadius.s) {
                DiscordGrabber()
                DiscordDragHeader {
                    DiscordText(copy: title, style: .title3, weight: .bold, alignment: .center)
                        .frame(maxWidth: .infinity)
                }
                .padding(.horizontal, CheinSpace.side)
            }
            .padding(.top, CheinRadius.s)
            if full {
                ScrollView { content() }
            } else {
                content()
            }
        }
        .frame(maxWidth: .infinity, maxHeight: full ? .infinity : nil, alignment: .top)
        .background(CheinColor.ground, in: CheinRadius.continuous(CheinRadius.sheet))
        .clipShape(CheinRadius.continuous(CheinRadius.sheet))
        .padding(.top, full ? CheinSpace.sectionTop + CheinSpace.titleToContent : 0)
        .padding(.horizontal, full ? 0 : CheinRadius.s)
        .padding(.bottom, full ? 0 : CheinSpace.side)
        .preferredColorScheme(.dark)
    }

    private func closeSheet() {
        if let drag {
            drag.finish()
        } else {
            dismiss()
        }
    }
}

struct DiscordFormCheck: View {
    let isComplete: Bool
    let missing: CheinCopy
    let action: () -> Void

    @Environment(\.cheinLang) private var lang

    var body: some View {
        CheinFormConfirm(isComplete: isComplete, missing: missing.text(lang), action: action)
    }
}
