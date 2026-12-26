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
    /// 分享 with a single choice: the system share sheet opens at once with this text and link (`L17ShareNow`); `action`
    /// is not called.
    var share: L17Share? = nil
    let action: () -> Void

    @Environment(\.cheinLang) private var lang
    @State private var taps = 0

    var body: some View {
        Group {
            if let share {
                L17ShareNow(share: share) { face }
                    .simultaneousGesture(TapGesture().onEnded { taps += 1 })
            } else {
                Button(action: {
                    taps += 1
                    action()
                }) {
                    face
                }
            }
        }
        .buttonStyle(L17PressStyle())
        .accessibilityLabel(Text(label.text(lang)))
        .cheinHaptic(haptic, trigger: taps)
    }

    private var face: some View {
        L17Icon(name: name)
            .frame(width: CheinHit.minimum, height: CheinHit.minimum)
            .contentShape(Rectangle())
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
                .foregroundStyle(kind == .primary ? CheinColor.primaryText : CheinColor.textPrimary)
                .frame(maxWidth: .infinity, minHeight: CheinSpace.cta)
                .background(kind == .primary ? CheinColor.primaryFill : CheinColor.secondaryFill, in: Capsule())
        }
        .buttonStyle(L17PressStyle())
        .l17SwitchedOff(!isComplete)
        .cheinHaptic(isComplete ? .medium : .warning, trigger: taps)
    }
}

extension View {
    /// A switched-off button keeps its own fill and word and fades once, as one picture. Put it on the finished button,
    /// never on its parts. The fade is the kit's `CheinButton.disabledOpacity` (46 %, not the HTML's 40 %: on black the
    /// word needs 4.6:1), one number for the whole app.
    func l17SwitchedOff(_ off: Bool) -> some View {
        self.compositingGroup().opacity(off ? CheinButton.disabledOpacity : 1)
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
    /// Laid over the card: a row on a card needs it, or the tile can't be seen.
    var tile: Color = .clear

    var body: some View {
        // No picture: the dark card with the symbol in ink2, never a light block on the black page.
        ZStack {
            CheinPaper.card
            tile
            if let path = L17Pic.usable(picture) {
                CheinPicture(path)
            } else {
                L17Icon(name: symbol, style: .title3, color: CheinPaper.ink2)
            }
        }
        .clipShape(CheinRadius.continuous(CheinRadius.s))
        .accessibilityHidden(true)
    }
}

/// `R2.empty` (`.r2-cuv`): see `L17Cuv`. `compact: true` for the in-section `.r2a-cuv-sm`.
struct L17EmptyState: View {
    let symbol: String
    let title: CheinCopy
    var detail: CheinCopy?
    var actionTitle: CheinCopy?
    var primary: Bool = true
    var compact: Bool = false
    var action: (() -> Void)?

    var body: some View {
        L17Cuv(symbol: symbol, title: title, detail: detail, actionTitle: actionTitle, compact: compact, action: action)
    }
}

/// `R2.error`: wifi-off, title, 检查网络后重试, busy 重试.
struct L17ErrorState: View {
    let title: CheinCopy
    var detail: CheinCopy? = L17Copy("检查网络后重试", "Check your connection and try again")
    var retry: CheinCopy = L17Copy("重试", "Try again")
    let action: () -> Void

    var body: some View {
        L17Cuv(symbol: "wifi.slash", title: title, detail: detail, actionTitle: retry, busy: true, action: action)
    }
}

/// `R2.signedOut`: person, 登录后查看, 登录 (the page title stays in the bar).
struct L17SignedOut: View {
    var title: CheinCopy = L17Copy("登录后查看", "Sign in to continue")
    let action: () -> Void

    var body: some View {
        L17Cuv(symbol: "person.fill", title: title, actionTitle: L17Copy("登录", "Sign in"), action: action)
    }
}

/// `R2.skeleton('list')`.
struct L17Skeleton: View {
    var rows: Int = 5

    var body: some View {
        L17R2Skeleton(kind: .list, rows: rows)
    }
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
    /// Pull to refresh on the page's own scroll view (live pages), so no sheet of the page inherits it.
    var refresh: (() async -> Void)?
    private let trailing: Trailing
    private let content: Content

    @Environment(\.cheinLang) private var lang

    init(title: CheinCopy, showsBack: Bool = true, refresh: (() async -> Void)? = nil, @ViewBuilder trailing: () -> Trailing, @ViewBuilder content: () -> Content) {
        self.title = title
        self.showsBack = showsBack
        self.refresh = refresh
        self.trailing = trailing()
        self.content = content()
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) { content }
        }
        .modifier(L17Refreshable(action: refresh))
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
    init(title: CheinCopy, showsBack: Bool = true, refresh: (() async -> Void)? = nil, @ViewBuilder content: () -> Content) {
        self.init(title: title, showsBack: showsBack, refresh: refresh, trailing: { EmptyView() }, content: content)
    }
}

/// `.refreshable` only where the page reads live data; fixed for the page's life, so it never switches while shown.
struct L17Refreshable: ViewModifier {
    let action: (() async -> Void)?

    func body(content: Content) -> some View {
        if let action {
            content.refreshable { await action() }
        } else {
            content
        }
    }
}

// L17PressStyle lives in Sheets.swift (0.97 press scale, matching the prototype's universal press)

struct L17Host<Content: View>: View {
    @Binding var session: L17Session
    @ViewBuilder var content: () -> Content

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dismiss) private var dismiss
    /// On a pushed page the system back and its edge swipe pop; the lane's own strip would compete with it.
    @Environment(\.cheinPushedPage) private var pushed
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
                        if !pushed && (!hasOverlay || !session.stage.stack.isEmpty) {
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
        // The system edge swipe (a lane push, or a system push from a tab) must not pop the page under an overlay.
        // The preference above only holds the shell's outer swipe; the navigation controller's pop is gated here, once
        // per page: the kit keeps one rule per page, so a second probe on the page (L17Chrome's) would overwrite it.
        .cheinSystemSwipeBack(hasOverlay ? false : nil)
        .environment(\.l17Session, $session)
        .onChange(of: session.presented?.id) { _, _ in syncLayers() }
        .cheinHaptic(.light, trigger: dismissTick)
        .cheinHaptic(.selection, trigger: snapTick)
        .cheinHaptic(trigger: L17NoticeBeat(tick: session.noticeTick, haptic: session.noticeHaptic)) { (_: L17NoticeBeat, new: L17NoticeBeat) -> CheinHaptic? in
            new.haptic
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
    @Environment(\.dynamicTypeSize) private var typeSize
    @Namespace private var thumb
    @State private var taps = 0

    var body: some View {
        // Largest text: one tab a line, so no name is cut to ….
        let stacked = typeSize.isAccessibilitySize
        let track = stacked ? AnyLayout(VStackLayout(spacing: 0)) : AnyLayout(HStackLayout(alignment: .center, spacing: 0))
        return track {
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
                        .lineLimit(stacked ? nil : 1)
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
        .background(CheinColor.surface, in: CheinRadius.continuous(stacked ? CheinRadius.card : L17Metric.segmentThumb / 2 + L17Metric.segmentInset))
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
        // Close at the leading edge, as in the approved sheets (`tt-gx` is the first child of the header) and the kit;
        // the confirm stays trailing.
        HStack(alignment: .center, spacing: L17Metric.tight) {
            CheinRoundButton(systemName: "xmark", label: L17Copy("关闭", "Close").text(lang), action: onClose)
            L17Text(title, style: .title3, weight: .bold)
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityAddTraits(.isHeader)
            if let isComplete, let missing, let onConfirm {
                CheinFormConfirm(isComplete: isComplete, missing: missing.text(lang), actionLabel: actionLabel?.text(lang), action: onConfirm)
            }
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

    /// The page's bottom action bar, pinned to the bottom safe area over the kit fade (`.cta`: clear into the page
    /// ground over 36 pt, solid below), the same on every system. K3: the iOS 26 `safeAreaBar` with the soft scroll
    /// edge only dimmed the rows, so they could still be read under the button. `barTop` is the bar's own top padding.
    /// The fade sits on the bar itself, so an empty bar (`if shown { dock }`) leaves nothing behind; the stack keeps an
    /// empty inset at zero height (QA-150).
    func l17BottomBar<Bar: View>(overlapping barTop: CGFloat = 0, @ViewBuilder _ bar: () -> Bar) -> some View {
        safeAreaInset(edge: .bottom, spacing: 0) {
            VStack(spacing: 0) {
                bar()
                    .cheinBottomFade(overlapping: barTop)
            }
        }
    }
}
