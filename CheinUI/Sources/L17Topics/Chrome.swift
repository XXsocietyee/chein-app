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
        // The approved pages sit on the flat ground token (12-20 parity pairs: #15120D edge to edge); the warm
        // top glow the earlier pass drew is not in the reference.
        CheinColor.ground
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

    init(title: CheinCopy, showsBack: Bool = true, @ViewBuilder trailing: () -> Trailing, @ViewBuilder content: () -> Content) {
        self.title = title
        self.showsBack = showsBack
        self.trailing = trailing()
        self.content = content()
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) { content }
        }
        .navigationTitle(title.text(lang))
        .l17LargeTitle()
        .toolbar {
            if showsBack {
                ToolbarItem(placement: .l17Lead) { L17BackButton() }
            }
            ToolbarItem(placement: .l17Trail) { trailing }
        }
    }
}

extension ToolbarItemPlacement {
    static var l17Lead: ToolbarItemPlacement {
        #if os(iOS)
        .topBarLeading
        #else
        .navigation
        #endif
    }

    static var l17Trail: ToolbarItemPlacement {
        #if os(iOS)
        .topBarTrailing
        #else
        .primaryAction
        #endif
    }
}

extension View {
    @ViewBuilder
    func l17LargeTitle() -> some View {
        #if os(iOS)
        navigationBarTitleDisplayMode(.large)
        #else
        self
        #endif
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
    @State private var swipe: CGFloat = 0
    @State private var dismissTick = 0
    @State private var snapTick = 0

    private var hasOverlay: Bool {
        !session.stage.stack.isEmpty || session.presented != nil || !layers.isEmpty || session.dialog != nil
    }

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .bottom) {
                L17Ground()
                content()
                    .offset(x: swipe)
                    .overlay(alignment: .leading) {
                        if !hasOverlay || !session.stage.stack.isEmpty {
                            Color.clear
                                .frame(width: hasOverlay ? CheinRadius.s : CheinSpace.titleToContent)
                                .contentShape(Rectangle())
                                .gesture(edgeSwipe(width: geo.size.width))
                        }
                    }
                L17HostLevel(layers: layers, depth: 0, session: $session, close: closeTop)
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
        }
        .animation(reduceMotion ? nil : CheinMotion.glass, value: session.noticeTick)
        .background { Color.clear.preference(key: CheinInnerNavigation.self, value: hasOverlay) }
        .environment(\.l17Session, $session)
        .onChange(of: session.presented?.id) { _, _ in syncLayers() }
        .cheinHaptic(.light, trigger: dismissTick)
        .cheinHaptic(.selection, trigger: snapTick)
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

    /// `presented` is the top layer; clearing it closes only that layer and uncovers the one below.
    private func syncLayers() {
        guard let item = session.presented else {
            if !layers.isEmpty { closeTop() }
            return
        }
        if let index = layers.firstIndex(where: { $0.id == item.id }) {
            layers = Array(layers.prefix(index + 1))
        } else {
            layers.append(item)
        }
    }

    private func closeTop() {
        guard !layers.isEmpty else { return }
        layers.removeLast()
        if session.presented?.id != layers.last?.id {
            session.presented = layers.last
        }
    }
}

/// One `L17Host` layer as a native pop-up (menu → B, sheet → C/D), presenting the next layer from inside it.
private struct L17HostLevel: View {
    let layers: [L17Presented]
    let depth: Int
    @Binding var session: L17Session
    let close: () -> Void

    var body: some View {
        if depth < layers.count {
            let item = layers[depth]
            let next = L17HostLevel(layers: layers, depth: depth + 1, session: $session, close: close)
            if case .menu(let menu) = item {
                L17MenuSheet(menu: menu, session: $session)
                    .id(item.id)
                    .overlay { next }
            } else {
                CheinSheetHost(kind: item.isFull ? .tall : .medium, onClose: { if depth == layers.count - 1 { close() } }) {
                    ScrollView { L17OwnedSheets(item: item, session: $session) }
                        .background(CheinColor.ground)
                        .environment(\.l17Session, $session)
                        .overlay { next }
                }
                .id(item.id)
            }
        }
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
        content.cheinPresentation(full ? .tall : .medium)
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
    @State private var taps = 0

    var body: some View {
        CheinAlertHost(
            dialog.title.text(lang),
            message: dialog.message.text(lang),
            actions: [CheinPopupAction(dialog.confirmTitle.text(lang), role: dialog.destructive ? .destructive : .standard, action: confirm)],
            cancel: dialog.cancelTitle?.text(lang),
            showsCancel: dialog.cancelTitle != nil,
            onClose: { session.dialog = nil }
        )
        .id(dialog.confirmID)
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

    @Environment(\.cheinLang) private var lang

    var body: some View {
        CheinActionsHost(
            menu.title?.text(lang),
            actions: menu.items.map { item in
                CheinPopupAction(item.title.text(lang), role: item.destructive ? .destructive : .standard) {
                    session.pickMenu(item.id)
                }
            },
            cancel: L17Copy("取消", "Cancel").text(lang),
            onClose: { session.presented = nil }
        )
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

/// `ui.seg` pill track (我的模板 我发布的 · 收藏 · 导入的): the surface capsule with the cream primary thumb, as the
/// approved page draws it (12-20 pair: 40 pt track, 15 pt labels, bold on the selected one).
struct L17Segment: View {
    let titles: [CheinCopy]
    @Binding var selection: Int

    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Namespace private var thumb
    @State private var taps = 0

    var body: some View {
        HStack(alignment: .center, spacing: 0) {
            ForEach(titles.indices, id: \.self) { index in
                let on = selection == index
                Button(action: {
                    taps += 1
                    guard index != selection else { return }
                    if reduceMotion { selection = index } else { withAnimation(CheinMotion.push) { selection = index } }
                }) {
                    Text(titles[index].text(lang))
                        .font(.chein(.subhead, weight: on ? .bold : .semibold))
                        .foregroundStyle(on ? CheinColor.primaryText : CheinColor.textSecondary)
                        .multilineTextAlignment(.center)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                        .frame(maxWidth: .infinity, minHeight: L17Metric.segmentThumb)
                        .padding(.horizontal, L17Metric.tight)
                        .background {
                            if on {
                                Capsule()
                                    .fill(CheinColor.primaryFill)
                                    .matchedGeometryEffect(id: "thumb", in: thumb)
                            }
                        }
                        .contentShape(Capsule())
                }
                .buttonStyle(L17PressStyle())
                .accessibilityAddTraits(on ? .isSelected : [])
            }
        }
        .padding(L17Metric.segmentInset)
        .background(CheinColor.surface, in: Capsule())
        .accessibilityElement(children: .contain)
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

    @Environment(\.cheinLang) private var lang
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
                L17Text(L17Copy("分享", "Share"), style: .title3, weight: .bold)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .accessibilityAddTraits(.isHeader)
                CheinRoundButton(systemName: "xmark", label: L17Copy("关闭", "Close").text(lang), action: { finish(nil) })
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
        HStack(alignment: .center, spacing: L17Metric.tight) {
            L17Text(title, style: .title3, weight: .bold)
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityAddTraits(.isHeader)
            if let isComplete, let missing, let onConfirm {
                CheinFormConfirm(isComplete: isComplete, missing: missing.text(lang), actionLabel: actionLabel?.text(lang), action: onConfirm)
            }
            CheinRoundButton(systemName: "xmark", label: L17Copy("关闭", "Close").text(lang), action: onClose)
        }
        .padding(.horizontal, L17Metric.tight)
        .padding(.top, L17Metric.inset)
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

enum L17ScrollEdge {
    /// iOS 26 fades scrolled content under a `safeAreaBar` itself, so the bar paints no material of its own.
    static var isSystem: Bool {
        if #available(iOS 26.0, *) { return true }
        return false
    }
}

extension View {
    /// The page's top bar. On iOS 26 it is a `safeAreaBar`, so the system scroll edge effect keeps titles and text
    /// from showing through under the status bar and the back button.
    @ViewBuilder
    func l17TopBar<Bar: View>(@ViewBuilder _ bar: () -> Bar) -> some View {
        if #available(iOS 26.0, macOS 26.0, *) {
            safeAreaBar(edge: .top, spacing: 0, content: bar)
                .scrollEdgeEffectStyle(.soft, for: .top)
        } else {
            safeAreaInset(edge: .top, spacing: 0, content: bar)
        }
    }
}

extension View {
    /// Inline system title (a detail page, the hero carries the large title).
    @ViewBuilder
    func l17InlineTitle() -> some View {
        #if os(iOS)
        navigationBarTitleDisplayMode(.inline)
        #else
        self
        #endif
    }

    /// The toolbar row's backdrop. iOS 26 draws the system scroll edge effect under the bar by itself; before it
    /// the bar material shows once content has scrolled under it (`edge`), and stays clear at rest.
    @ViewBuilder
    func l17NavEdge(_ edge: Bool) -> some View {
        #if os(iOS)
        if L17ScrollEdge.isSystem {
            self
        } else {
            toolbarBackground(edge ? .visible : .hidden, for: .navigationBar)
        }
        #else
        self
        #endif
    }

    /// A pushed detail page hides the tab bar, so it reserves no tab-bar space at the bottom.
    @ViewBuilder
    func l17HidesTabBar() -> some View {
        #if os(iOS)
        toolbar(.hidden, for: .tabBar)
        #else
        self
        #endif
    }

    /// The page's bottom action bar, pinned to the bottom safe area. On iOS 26 it is a `safeAreaBar`, so the system
    /// scroll edge effect is its backdrop; before it a `safeAreaInset` over a fade into the page ground.
    @ViewBuilder
    func l17BottomBar<Bar: View>(@ViewBuilder _ bar: () -> Bar) -> some View {
        if #available(iOS 26.0, macOS 26.0, *) {
            safeAreaBar(edge: .bottom, spacing: 0, content: bar)
                .scrollEdgeEffectStyle(.soft, for: .bottom)
        } else {
            safeAreaInset(edge: .bottom, spacing: 0) {
                bar()
                    .background {
                        LinearGradient(stops: [.init(color: CheinPaper.ground.opacity(0), location: 0), .init(color: CheinPaper.ground, location: 0.36)],
                                       startPoint: .top, endPoint: .bottom)
                            .ignoresSafeArea(edges: .bottom)
                            .allowsHitTesting(false)
                    }
            }
        }
    }
}
