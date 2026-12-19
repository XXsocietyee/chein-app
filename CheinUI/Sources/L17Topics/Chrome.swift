import CheinAssets
import SwiftUI
import CheinDesign

struct L17ScrollKey: PreferenceKey {
    static var defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {
        value = nextValue()
    }
}

struct L17Ground: View {
    var body: some View {
        // The glow is wider than the phone (558 pt). It is drawn as an overlay of the
        // ground so it never widens the host ZStack; a sized child here pushed every
        // L17 page ~156 pt past the right edge (wave 6 native shots).
        CheinColor.ground
            .overlay(alignment: .top) {
                Circle()
                    .fill(CheinColor.secondaryFill)
                    .frame(width: L17Metric.poster, height: L17Metric.poster)
                    .blur(radius: CheinSpace.sectionTop)
                    .offset(y: -L17Metric.cover)
            }
            .clipped()
            .ignoresSafeArea()
            .allowsHitTesting(false)
    }
}

struct L17Text: View {
    let copy: CheinCopy
    var style: CheinTextStyle = .body
    var weight: Font.Weight?
    var color: Color = CheinColor.textPrimary
    var alignment: TextAlignment = .leading

    init(
        _ copy: CheinCopy,
        style: CheinTextStyle = .body,
        weight: Font.Weight? = nil,
        color: Color = CheinColor.textPrimary,
        alignment: TextAlignment = .leading
    ) {
        self.copy = copy
        self.style = style
        self.weight = weight
        self.color = color
        self.alignment = alignment
    }

    @Environment(\.cheinLang) private var lang

    var body: some View {
        Text(copy.text(lang))
            .font(.chein(style, weight: weight))
            .foregroundStyle(color)
            .multilineTextAlignment(alignment)
            .fixedSize(horizontal: false, vertical: true)
    }
}

struct L17Icon: View {
    let name: String
    var style: CheinTextStyle = .body
    var color: Color = CheinColor.textPrimary

    var body: some View {
        Image(systemName: name)
            .font(.chein(style, weight: .semibold))
            .foregroundStyle(color)
            .accessibilityHidden(true)
    }
}

struct L17IconButton: View {
    let name: String
    let label: CheinCopy
    var haptic: CheinHaptic = .light
    let action: () -> Void

    @Environment(\.cheinLang) private var lang
    @State private var taps = 0

    var body: some View {
        Button(action: {
            taps += 1
            action()
        }) {
            L17Icon(name: name)
                .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                .contentShape(Rectangle())
        }
        .buttonStyle(L17PressStyle())
        .accessibilityLabel(Text(label.text(lang)))
        .cheinHaptic(haptic, trigger: taps)
    }
}

struct L17ShareButton: View {
    let title: CheinCopy
    var label: CheinCopy = L17Copy("分享", "Share")

    @Environment(\.cheinLang) private var lang

    var body: some View {
        ShareLink(item: shareItem) {
            L17Icon(name: "square.and.arrow.up")
                .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                .contentShape(Rectangle())
        }
        .buttonStyle(L17PressStyle())
        .accessibilityLabel(Text(label.text(lang)))
    }

    private var shareItem: String {
        let brand = lang == .en ? "Chein" : "城瘾"
        return "\(brand) · \(title.text(lang))"
    }
}

struct L17Commit: View {
    let title: CheinCopy
    let isComplete: Bool
    let missing: CheinCopy
    var kind: CheinButton.Kind = .primary
    let action: () -> Void

    @Environment(\.cheinLang) private var lang
    @State private var taps = 0

    var body: some View {
        Button(action: {
            taps += 1
            action()
        }) {
            Text(title.text(lang))
                .font(.chein(.body, weight: .semibold))
                .foregroundStyle(isComplete && kind == .primary ? CheinColor.primaryText : CheinColor.textPrimary)
                .frame(maxWidth: .infinity, minHeight: CheinSpace.cta)
                .background(fill, in: Capsule())
        }
        .buttonStyle(L17PressStyle())
        .cheinHaptic(isComplete ? .medium : .warning, trigger: taps)
    }

    private var fill: Color {
        if !isComplete { return CheinColor.secondaryFill }
        return kind == .primary ? CheinColor.primaryFill : CheinColor.secondaryFill
    }
}

struct L17TextLink: View {
    let title: CheinCopy
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: L17Metric.tight) {
                L17Text(title, style: .subhead, weight: .semibold)
                L17Icon(name: "chevron.right", style: .footnote, color: CheinColor.textSecondary)
            }
            .frame(minHeight: CheinHit.minimum)
            .contentShape(Rectangle())
        }
        .buttonStyle(L17PressStyle())
    }
}

struct L17SectionTitle: View {
    let title: CheinCopy
    var trailing: CheinCopy?
    var action: (() -> Void)?

    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            L17Text(title, style: .title3, weight: .bold)
            Spacer(minLength: L17Metric.tight)
            if let trailing, let action {
                L17TextLink(title: trailing, action: action)
            }
        }
        .padding(.top, L17Metric.section)
    }
}

struct L17Card<Content: View>: View {
    @ViewBuilder var content: () -> Content

    var body: some View {
        content()
            .padding(L17Metric.inset)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
    }
}

struct L17Mark: View {
    let symbol: String
    /// Prototype picture (`assets/…` path); the symbol only shows when the picture is not bundled.
    var picture: String? = nil

    var body: some View {
        ZStack {
            CheinColor.secondaryFill
            if let path = L17Pic.usable(picture) {
                CheinPicture(path)
            } else {
                L17Icon(name: symbol, style: .title3, color: CheinColor.textPrimary)
            }
        }
        .clipShape(CheinRadius.continuous(CheinRadius.s))
        .accessibilityHidden(true)
    }
}

struct L17EmptyState: View {
    let symbol: String
    let title: CheinCopy
    var detail: CheinCopy?
    var actionTitle: CheinCopy?
    var primary: Bool = true
    var action: (() -> Void)?

    var body: some View {
        VStack(spacing: L17Metric.stack) {
            L17Icon(name: symbol, style: .title2, color: CheinColor.textSecondary)
            L17Text(title, style: .body, weight: .semibold, alignment: .center)
            if let detail {
                L17Text(detail, style: .footnote, color: CheinColor.textSecondary, alignment: .center)
            }
            if let actionTitle, let action {
                if primary {
                    CheinButton(actionTitle.text(resolvedLang), action: action)
                } else {
                    CheinButton(actionTitle.text(resolvedLang), kind: .secondary, action: action)
                }
            }
        }
        .padding(L17Metric.block)
        .frame(maxWidth: .infinity)
    }

    @Environment(\.cheinLang) private var resolvedLang
}

struct L17ErrorState: View {
    let title: CheinCopy
    var detail: CheinCopy?
    var retry: CheinCopy = L17Copy("重新加载", "Reload")
    let action: () -> Void

    @Environment(\.cheinLang) private var lang

    var body: some View {
        VStack(spacing: L17Metric.stack) {
            L17Icon(name: "exclamationmark.triangle", style: .title2, color: CheinColor.warning)
            L17Text(title, style: .body, weight: .semibold, alignment: .center)
            if let detail {
                L17Text(detail, style: .footnote, color: CheinColor.textSecondary, alignment: .center)
            }
            CheinButton(retry.text(lang), kind: .secondary, action: action)
        }
        .padding(L17Metric.block)
        .frame(maxWidth: .infinity)
    }
}

struct L17SignedOut: View {
    let title: CheinCopy
    let action: () -> Void

    @Environment(\.cheinLang) private var lang

    var body: some View {
        VStack(spacing: L17Metric.stack) {
            L17Icon(name: "person.crop.circle", style: .title1, color: CheinColor.textSecondary)
            L17Text(title, style: .body, weight: .semibold, alignment: .center)
            CheinButton(L17Copy("登录", "Log in").text(lang), action: action)
        }
        .padding(L17Metric.block)
        .frame(maxWidth: .infinity)
    }
}

struct L17Skeleton: View {
    var rows: Int = 3

    var body: some View {
        VStack(spacing: L17Metric.stack) {
            ForEach(0..<rows, id: \.self) { _ in
                HStack(spacing: L17Metric.stack) {
                    CheinColor.secondaryFill
                        .frame(width: L17Metric.cover, height: L17Metric.cover)
                        .clipShape(CheinRadius.continuous(CheinRadius.s))
                    VStack(alignment: .leading, spacing: L17Metric.tight) {
                        CheinColor.secondaryFill.frame(height: L17Metric.stack)
                        CheinColor.secondaryFill.frame(width: L17Metric.hero, height: L17Metric.stack)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .padding(L17Metric.inset)
        .accessibilityLabel(Text(L17Copy("加载中", "Loading").text(lang)))
    }

    @Environment(\.cheinLang) private var lang
}

struct L17Banner: View {
    let symbol: String
    let text: CheinCopy
    var tone: Color = CheinColor.textSecondary
    var actionTitle: CheinCopy?
    var action: (() -> Void)?

    var body: some View {
        HStack(alignment: .top, spacing: L17Metric.stack) {
            L17Icon(name: symbol, style: .subhead, color: tone)
            L17Text(text, style: .footnote, color: CheinColor.textPrimary)
            Spacer(minLength: L17Metric.tight)
            if let actionTitle, let action {
                Button(action: action) {
                    L17Text(actionTitle, style: .footnote, weight: .semibold)
                        .frame(minHeight: CheinHit.minimum)
                }
                .buttonStyle(L17PressStyle())
            }
        }
        .padding(L17Metric.stack)
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
    }
}

struct L17Tabs: View {
    let titles: [CheinCopy]
    @Binding var selection: Int

    @Environment(\.cheinLang) private var lang
    @State private var taps = 0

    var body: some View {
        HStack(spacing: L17Metric.inset) {
            ForEach(titles.indices, id: \.self) { index in
                Button(action: {
                    selection = index
                    taps += 1
                }) {
                    VStack(spacing: L17Metric.tight) {
                        L17Text(
                            titles[index],
                            style: .subhead,
                            weight: .semibold,
                            color: selection == index ? CheinColor.textPrimary : CheinColor.textSecondary
                        )
                        .frame(minHeight: CheinHit.minimum)
                        Capsule()
                            .fill(selection == index ? CheinColor.textPrimary : CheinColor.ground)
                            .frame(height: L17Metric.tight)
                    }
                }
                .buttonStyle(L17PressStyle())
            }
        }
        .cheinHaptic(.selection, trigger: taps)
    }
}

struct L17Screen<Content: View, Trailing: View>: View {
    let title: CheinCopy
    var showsBack: Bool = true
    private let trailing: Trailing
    private let content: Content

    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var collapsed = false

    init(title: CheinCopy, showsBack: Bool = true, @ViewBuilder trailing: () -> Trailing, @ViewBuilder content: () -> Content) {
        self.title = title
        self.showsBack = showsBack
        self.trailing = trailing()
        self.content = content()
    }

    var body: some View {
        VStack(spacing: 0) {
            bar
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    if !collapsed {
                        L17Text(title, style: .largeTitle, weight: .bold)
                            .padding(.horizontal, L17Metric.inset)
                            .padding(.bottom, L17Metric.block)
                    }
                    content
                }
                .background(alignment: .top) {
                    GeometryReader { geo in
                        Color.clear.preference(
                            key: L17ScrollKey.self,
                            value: geo.frame(in: .named("l17scroll")).minY
                        )
                    }
                }
            }
            .coordinateSpace(name: "l17scroll")
            .onPreferenceChange(L17ScrollKey.self) { value in
                let next = value < -L17Metric.block
                if next != collapsed {
                    if reduceMotion {
                        collapsed = next
                    } else {
                        withAnimation(CheinMotion.push) { collapsed = next }
                    }
                }
            }
        }
    }

    private var bar: some View {
        HStack(spacing: L17Metric.tight) {
            if showsBack {
                L17BackButton()
            }
            if collapsed {
                L17Text(title, style: .body, weight: .semibold, alignment: .center)
                    .frame(maxWidth: .infinity)
            } else {
                Spacer()
            }
            trailing
        }
        .padding(.horizontal, L17Metric.tight)
        .frame(minHeight: CheinHit.minimum)
    }
}

extension L17Screen where Trailing == EmptyView {
    init(title: CheinCopy, showsBack: Bool = true, @ViewBuilder content: () -> Content) {
        self.init(title: title, showsBack: showsBack, trailing: { EmptyView() }, content: content)
    }
}

// L17PressStyle lives in Sheets.swift (0.97 press scale, matching the prototype's universal press)

struct L17Host<Content: View>: View {
    @Binding var session: L17Session
    @ViewBuilder var content: () -> Content

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dismiss) private var dismiss
    @State private var layers: [L17Presented] = []
    @State private var drag: CGFloat = 0
    @State private var dragging = false
    @State private var containerHeight: CGFloat = 0
    @State private var sheetHeight: CGFloat = 0
    @State private var swipe: CGFloat = 0
    @State private var glassOn = false
    @State private var menuOn = false
    @State private var dismissTick = 0
    @State private var snapTick = 0
    @State private var dismissing = false

    private var hasOverlay: Bool {
        !session.stage.stack.isEmpty || session.presented != nil || !layers.isEmpty || session.dialog != nil
    }

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .bottom) {
                L17Ground()
                content()
                    .offset(x: swipe)
                    .accessibilityHidden(!layers.isEmpty || session.dialog != nil)
                    .overlay(alignment: .leading) {
                        // A horizontal drag starting in the sheet gutter must not activate a ticket row.
                        if !hasOverlay || !session.stage.stack.isEmpty {
                            Color.clear
                                .frame(width: hasOverlay ? CheinRadius.s : CheinSpace.titleToContent)
                                .contentShape(Rectangle())
                                .gesture(edgeSwipe(width: geo.size.width))
                        }
                    }
                scrim
                pile
                if layers.isEmpty, let dialog = session.dialog {
                    L17DialogLayer(dialog: dialog, session: $session)
                }
                if session.dialog == nil, let notice = session.notice {
                    L17Toast(copy: notice)
                        .padding(L17Metric.inset)
                        .allowsHitTesting(false)
                        .transition(.opacity)
                }
            }
            .task(id: session.noticeTick) {
                guard session.notice != nil,
                      (try? await Task.sleep(for: .seconds(CheinUndo.window / 2))) != nil else { return }
                withAnimation(reduceMotion ? nil : CheinMotion.glass) { session.notice = nil }
            }
            .onAppear { containerHeight = geo.size.height }
            .onChange(of: geo.size.height) { _, height in containerHeight = height }
        }
        .animation(reduceMotion ? nil : CheinMotion.glass, value: session.noticeTick)
        .animation(reduceMotion ? nil : CheinMotion.pop, value: session.dialog?.confirmID)
        .background { Color.clear.preference(key: CheinInnerNavigation.self, value: hasOverlay) }
        .environment(\.l17Session, $session)
        .onChange(of: session.presented?.id) { _, _ in syncLayers() }
        .cheinHaptic(.light, trigger: dismissTick)
        .cheinHaptic(.selection, trigger: snapTick)
    }

    private var scrimOpacity: Double {
        guard sheetHeight > 0 else { return layers.isEmpty ? 0 : 1 }
        return Double(max(0, 1 - max(0, drag) / sheetHeight))
    }

    @ViewBuilder
    private var scrim: some View {
        if !layers.isEmpty {
            CheinColor.ground
                .opacity(0.5 * scrimOpacity)
                .ignoresSafeArea()
                .onTapGesture { beginDismiss(restore: true) }
                .animation(dragging || reduceMotion ? nil : CheinMotion.sheet, value: scrimOpacity)
        }
    }

    private var pile: some View {
        ZStack(alignment: .bottom) {
            ForEach(Array(layers.enumerated()), id: \.element.id) { index, item in
                let top = index == layers.count - 1
                let menu = isMenu(item)
                sheetSurface(item, interactive: top)
                    .scaleEffect(top ? (menu && !menuOn ? 0.92 : 1) : 0.92)
                    .opacity(top && menu && !menuOn ? 0 : 1)
                    .offset(y: top && !menu ? max(0, drag) : 0)
                    .animation(dragging || reduceMotion ? nil : CheinMotion.sheet, value: drag)
                    .animation(reduceMotion ? nil : CheinMotion.sheet, value: layers.map(\.id))
                    .animation(reduceMotion ? nil : (menu ? CheinMotion.pop : CheinMotion.sheet), value: menuOn)
                    .allowsHitTesting(top)
                    .accessibilityHidden(!top)
                    .zIndex(Double(index))
                    .simultaneousGesture(sheetDrag)
            }
        }
    }

    private func sheetSurface(_ item: L17Presented, interactive: Bool) -> some View {
        let compact = switch item {
        case .audit, .receiver, .customers, .qr: true
        default: false
        }
        return VStack(spacing: 0) {
            Capsule()
                .fill(CheinColor.textTertiary)
                .frame(width: CheinSpace.titleToContent + CheinRadius.s, height: CheinRadius.xs / 2)
                .padding(.top, L17Metric.tight)
                .frame(maxWidth: .infinity)
                .accessibilityLabel(Text(L17Copy("调整高度", "Adjust height").text(lang)))
            let body = L17OwnedSheets(item: item, session: $session)
            let menu = isMenu(item)
            if compact {
                ViewThatFits(in: .vertical) {
                    body.fixedSize(horizontal: false, vertical: true)
                    ScrollView { body }
                        .l17NoEdgeBlur(menu)
                }
            } else {
                ScrollView { body }
                    .l17NoEdgeBlur(menu)
                    .frame(maxHeight: max(containerHeight - CheinSpace.sectionTop, CheinSpace.rowHeight))
            }
        }
        .background {
            Rectangle()
                .fill(.ultraThinMaterial)
                .opacity(glassOn ? 1 : 0)
                .animation(reduceMotion ? nil : CheinMotion.glass, value: glassOn)
        }
        .background(CheinColor.surface.opacity(glassOn ? 1 : 0))
        .clipShape(CheinRadius.continuous(CheinRadius.sheet))
        .padding(.horizontal, compact ? CheinRadius.xs : (item.isFull ? 0 : L17Metric.tight))
        .padding(.bottom, compact ? CheinRadius.xs : 0)
        .ignoresSafeArea(.container, edges: .bottom)
        .background {
            GeometryReader { proxy in
                Color.clear.preference(key: L17SheetHeightKey.self, value: proxy.size.height)
            }
        }
        .onPreferenceChange(L17SheetHeightKey.self) { height in
            if interactive { sheetHeight = height }
        }
        .allowsHitTesting(interactive)
    }

    private var sheetDrag: some Gesture {
        DragGesture(minimumDistance: CheinRadius.xs)
            .onChanged { value in
                guard let top = layers.last, !isMenu(top) else { return }
                guard value.startLocation.y < CheinSpace.rowHeight + CheinSpace.titleToContent else { return }
                dragging = true
                drag = max(0, value.translation.height)
            }
            .onEnded { value in
                guard dragging else { return }
                dragging = false
                let height = max(sheetHeight, 1)
                if value.translation.height > height / 2 {
                    beginDismiss(restore: true)
                } else {
                    snapTick += 1
                    withAnimation(reduceMotion ? nil : CheinMotion.sheet) { drag = 0 }
                }
            }
    }

    private func edgeSwipe(width: CGFloat) -> some Gesture {
        DragGesture(minimumDistance: CheinRadius.xs)
            .onChanged { value in
                guard !hasOverlay else { return }
                swipe = max(0, value.translation.width)
            }
            .onEnded { _ in
                guard !hasOverlay else { swipe = 0; return }
                let go = swipe > width / 2
                if go { dismissTick += 1 } else { snapTick += 1 }
                let motion = reduceMotion ? nil : (go ? CheinMotion.swipeBackFinish : CheinMotion.swipeBackCancel)
                withAnimation(motion, completionCriteria: .logicallyComplete) {
                    swipe = go ? width : 0
                } completion: {
                    if go {
                        if !hasOverlay { dismiss() }
                        swipe = 0
                    }
                }
            }
    }

    private func syncLayers() {
        if dismissing { return }
        guard let item = session.presented else {
            if !layers.isEmpty { beginDismiss(restore: true) }
            return
        }
        if let index = layers.firstIndex(where: { $0.id == item.id }) {
            if index < layers.count - 1 {
                withAnimation(reduceMotion ? nil : CheinMotion.sheet) {
                    layers = Array(layers.prefix(index + 1))
                    drag = 0
                    glassOn = true
                    menuOn = isMenu(item)
                }
            }
            return
        }
        let menu = isMenu(item)
        drag = menu ? 0 : containerHeight
        menuOn = false
        layers.append(item)
        withAnimation(reduceMotion ? nil : CheinMotion.glass) { glassOn = true }
        let motion = reduceMotion ? nil : (menu ? CheinMotion.pop : CheinMotion.sheet)
        withAnimation(motion) {
            drag = 0
            menuOn = true
        }
    }

    private func beginDismiss(restore: Bool) {
        guard !dismissing, !layers.isEmpty else { return }
        let presentedAtStart = session.presented?.id
        dismissing = true
        dismissTick += 1
        let menu = layers.last.map(isMenu) ?? false
        let motion = reduceMotion ? nil : (menu ? CheinMotion.pop : CheinMotion.sheet)
        withAnimation(motion, completionCriteria: .logicallyComplete) {
            if menu {
                menuOn = false
            } else {
                drag = max(sheetHeight, containerHeight)
            }
            glassOn = layers.count > 1
        } completion: {
            if !layers.isEmpty { layers.removeLast() }
            drag = 0
            glassOn = !layers.isEmpty
            menuOn = layers.last.map(isMenu) ?? false
            dismissing = false
            // A menu action may request another sheet while the menu is animating out.
            if session.presented != nil, session.presented?.id != presentedAtStart {
                syncLayers()
                return
            }
            let next = restore ? layers.last : nil
            if session.presented?.id != next?.id {
                session.presented = next
            }
        }
    }

    private func isMenu(_ item: L17Presented) -> Bool {
        if case .menu = item { return true }
        return false
    }

    @Environment(\.cheinLang) private var lang
}

extension View {
    /// ⋯ menus are short action lists on the sheet surface: iOS 26's scroll-edge blur would band their last rows.
    @ViewBuilder
    func l17NoEdgeBlur(_ hidden: Bool) -> some View {
        if #available(iOS 26.0, *) {
            self.scrollEdgeEffectHidden(hidden, for: .all)
        } else {
            self
        }
    }
}

private struct L17SheetHeightKey: PreferenceKey {
    static var defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {
        value = max(value, nextValue())
    }
}

struct L17SheetWrap<Content: View>: View {
    var full: Bool
    @ViewBuilder var content: () -> Content

    var body: some View {
        content()
            .modifier(L17Detent(full: full))
            .background(CheinColor.ground)
    }
}

struct L17Detent: ViewModifier {
    var full: Bool

    func body(content: Content) -> some View {
        #if os(iOS)
        if full {
            content
                .presentationDetents([.large])
                .presentationDragIndicator(.visible)
        } else {
            content
                .presentationDetents([.medium, .large])
                .presentationDragIndicator(.visible)
        }
        #else
        content
        #endif
    }
}

struct L17Toast: View {
    let copy: CheinCopy

    var body: some View {
        L17Text(copy, style: .subhead, weight: .semibold, alignment: .center)
            .padding(L17Metric.inset)
            .frame(maxWidth: .infinity)
            .background(.ultraThinMaterial, in: CheinRadius.continuous(CheinRadius.card))
            .accessibilityAddTraits(.isStaticText)
    }
}

struct L17DialogLayer: View {
    let dialog: L17Dialog
    @Binding var session: L17Session

    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var taps = 0
    @State private var shown = false

    var body: some View {
        ZStack {
            CheinColor.secondaryFill
                .ignoresSafeArea()
                .onTapGesture {
                    if dialog.cancelTitle != nil { session.dialog = nil }
                }
            VStack(alignment: .leading, spacing: L17Metric.stack) {
                L17Text(dialog.title, style: .title3, weight: .bold)
                L17Text(dialog.message, style: .subhead, color: CheinColor.textSecondary)
                if dialog.destructive {
                    Button(action: confirm) {
                        Text(dialog.confirmTitle.text(lang))
                            .font(.chein(.body, weight: .semibold))
                            .foregroundStyle(CheinColor.textPrimary)
                            .frame(maxWidth: .infinity, minHeight: CheinSpace.cta)
                            .background(CheinColor.destructive, in: Capsule())
                    }
                    .buttonStyle(L17PressStyle())
                } else {
                    CheinButton(dialog.confirmTitle.text(lang), action: confirm)
                }
                if let cancel = dialog.cancelTitle {
                    CheinButton(cancel.text(lang), kind: .secondary) {
                        session.dialog = nil
                    }
                }
            }
            .padding(L17Metric.block)
            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
            .padding(L17Metric.inset)
            .scaleEffect(shown ? 1 : 1.08)
            .opacity(shown ? 1 : 0)
        }
        .onAppear {
            withAnimation(reduceMotion ? nil : CheinMotion.pop) { shown = true }
        }
        .cheinHaptic(dialog.destructive ? .warning : .medium, trigger: taps)
    }

    private func confirm() {
        taps += 1
        session.confirmDialog()
    }
}

struct L17MenuSheet: View {
    let menu: L17Menu
    @Binding var session: L17Session

    var body: some View {
        VStack(alignment: .leading, spacing: L17Metric.tight) {
            HStack {
                if let title = menu.title {
                    L17Text(title, style: .title3, weight: .bold)
                }
                Spacer()
                CheinGlassClose { session.presented = nil }
            }
            .padding(.horizontal, L17Metric.inset)
            ForEach(menu.items) { item in
                Button(action: { session.pickMenu(item.id) }) {
                    L17Text(
                        item.title,
                        style: .body,
                        weight: .semibold,
                        color: item.destructive ? CheinColor.destructive : CheinColor.textPrimary
                    )
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .frame(minHeight: CheinSpace.rowHeight)
                    .padding(.horizontal, L17Metric.inset)
                    .contentShape(Rectangle())
                }
                .buttonStyle(L17PressStyle())
            }
            Button(action: { session.presented = nil }) {
                L17Text(L17Copy("取消", "Cancel"), style: .body, weight: .semibold, alignment: .center)
                    .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight)
            }
            .buttonStyle(L17PressStyle())
        }
        .padding(.vertical, L17Metric.inset)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

private struct L17SessionKey: EnvironmentKey {
    static let defaultValue: Binding<L17Session>? = nil
}

extension EnvironmentValues {
    var l17Session: Binding<L17Session>? {
        get { self[L17SessionKey.self] }
        set { self[L17SessionKey.self] = newValue }
    }
}

struct L17Segment: View {
    let titles: [CheinCopy]
    @Binding var selection: Int

    @Environment(\.cheinLang) private var lang
    @State private var taps = 0

    var body: some View {
        HStack(alignment: .center, spacing: L17Metric.tight) {
            ForEach(titles.indices, id: \.self) { index in
                Button(action: {
                    selection = index
                    taps += 1
                }) {
                    Text(titles[index].text(lang))
                        .font(.chein(.footnote, weight: .semibold))
                        .foregroundStyle(selection == index ? CheinColor.primaryText : CheinColor.textSecondary)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                        .padding(.horizontal, L17Metric.tight)
                        .background(selection == index ? CheinColor.primaryFill : Color.clear, in: Capsule())
                }
                .buttonStyle(L17PressStyle())
            }
        }
        .padding(L17Metric.tight)
        .background(CheinColor.surface, in: Capsule())
        .animation(CheinMotion.push, value: selection)
        .cheinHaptic(.selection, trigger: taps)
    }
}

struct L17ShareAction {
    var symbol: String
    var label: CheinCopy
    var outcome: CheinCopy
}

struct L17ShareSheet: View {
    let text: String

    @Environment(\.l17Session) private var session
    @State private var taps = 0

    private var actions: [L17ShareAction] {
        [
            L17ShareAction(symbol: "bubble.left", label: L17Copy("微信好友", "WeChat friends"), outcome: L17Copy("已发送给微信好友", "Sent to WeChat friend")),
            L17ShareAction(symbol: "sparkles", label: L17Copy("朋友圈", "Moments"), outcome: L17Copy("已分享到朋友圈", "Shared to Moments")),
            L17ShareAction(symbol: "square.and.arrow.up", label: L17Copy("复制链接", "Copy link"), outcome: L17Copy("已复制链接", "Link copied")),
            L17ShareAction(symbol: "camera", label: L17Copy("生成海报", "Create poster"), outcome: L17Copy("海报已生成，长按可保存", "Poster is ready. Press and hold to save it")),
            L17ShareAction(symbol: "arrow.down", label: L17Copy("保存图片", "Save image"), outcome: L17Copy("已保存到相册", "Saved to Photos"))
        ]
    }

    var body: some View {
        VStack(alignment: .leading, spacing: L17Metric.inset) {
            HStack {
                CheinGlassClose { finish(nil) }
                Spacer()
                L17Text(L17Copy("分享", "Share"), style: .body, weight: .bold, alignment: .center)
                Spacer()
                Color.clear.frame(width: CheinHit.minimum, height: CheinHit.minimum)
            }
            HStack(alignment: .top, spacing: L17Metric.tight) {
                ForEach(actions.indices, id: \.self) { index in
                    let action = actions[index]
                    Button(action: { finish(action.outcome) }) {
                        VStack(spacing: L17Metric.tight) {
                            L17Icon(name: action.symbol)
                                .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                                .background(CheinColor.secondaryFill, in: CheinRadius.continuous(CheinRadius.m))
                            L17Text(action.label, style: .caption, alignment: .center)
                        }
                        .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                    }
                    .buttonStyle(L17PressStyle())
                    .accessibilityValue(action.label.zh == "复制链接" ? Text(text) : Text(""))
                }
            }
        }
        .padding(L17Metric.inset)
        .cheinHaptic(.success, trigger: taps)
    }

    private func finish(_ outcome: CheinCopy?) {
        guard var binding = session else { return }
        var value = binding.wrappedValue
        value.presented = nil
        if let outcome {
            taps += 1
            value.report(outcome)
        }
        binding.wrappedValue = value
    }
}

struct L17SheetHeader: View {
    let title: CheinCopy
    var isComplete: Bool?
    var missing: CheinCopy?
    var actionLabel: CheinCopy?
    var onConfirm: (() -> Void)?
    let onClose: () -> Void

    var body: some View {
        HStack(alignment: .center) {
            CheinGlassClose(action: onClose)
            Spacer()
            L17Text(title, style: .body, weight: .bold, alignment: .center)
            Spacer()
            if let isComplete, let missing, let onConfirm {
                CheinFormConfirm(isComplete: isComplete, missing: missing.text(lang), actionLabel: actionLabel?.text(lang), action: onConfirm)
            } else {
                Spacer().frame(width: CheinHit.minimum, height: CheinHit.minimum)
            }
        }
        .padding(.horizontal, L17Metric.tight)
    }

    @Environment(\.cheinLang) private var lang
}

struct L17PlainBack: View {
    let title: CheinCopy
    var body: some View {
        HStack {
            L17BackButton()
            Spacer()
            L17Text(title, style: .body, weight: .semibold)
            Spacer()
            Spacer().frame(width: CheinHit.minimum, height: CheinHit.minimum)
        }
        .padding(.horizontal, L17Metric.tight)
    }
}
