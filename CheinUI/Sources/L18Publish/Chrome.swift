import SwiftUI
import CheinDesign

/// Shared chrome for the publish lane. Spacing, type, color, and motion come from CheinDesign.
/// CheinDesign has no 2pt stack gap (CheinRow uses one internally) and no hero height, so stacks
/// use the default spacing and heroes use aspect ratios.

struct L18Ask<Action: Equatable>: Equatable {
    var title: CheinCopy
    var message: CheinCopy
    var confirm: CheinCopy
    var cancel: CheinCopy?
    var danger: Bool
    var action: Action
}

struct L18Info: Equatable {
    var title: CheinCopy
    var message: CheinCopy
    var ok: CheinCopy
}

struct L18MenuItem: Identifiable, Equatable {
    var id: String
    var title: CheinCopy
    var destructive: Bool = false
}

enum L18Copy {
    static let gotIt = CheinCopy(zh: "知道了", en: "Got it")
    static let cancel = CheinCopy(zh: "取消", en: "Cancel")
    static let back = CheinCopy(zh: "返回", en: "Back")
    static let retry = CheinCopy(zh: "重试", en: "Retry")
    static let close = CheinCopy(zh: "关闭", en: "Close")
    static let share = CheinCopy(zh: "分享", en: "Share")
    static let delete = CheinCopy(zh: "删除", en: "Delete")
    static let done = CheinCopy(zh: "完成", en: "Done")
    static let more = CheinCopy(zh: "更多", en: "More")
    static let login = CheinCopy(zh: "去登录", en: "Log in")
    static let projects = CheinCopy(zh: "查看我的项目", en: "View my projects")
    static let keepEditing = CheinCopy(zh: "继续编辑", en: "Continue editing")
    static let giveUp = CheinCopy(zh: "放弃", en: "Give up")
    static let fillIn = CheinCopy(zh: "去填写", en: "Fill in")
    static let savedPhotos = CheinCopy(zh: "已保存到相册", en: "Saved to Photos")
    static let search = CheinCopy(zh: "搜索", en: "Search")
}

struct L18Label: View {
    @Environment(\.cheinLang) private var lang
    var copy: CheinCopy
    var style: CheinTextStyle = .body
    var weight: Font.Weight? = nil
    var color: Color = CheinColor.textPrimary
    var align: TextAlignment = .leading

    var body: some View {
        Text(copy.text(lang))
            .font(.chein(style, weight: weight))
            .foregroundStyle(color)
            .multilineTextAlignment(align)
            .fixedSize(horizontal: false, vertical: true)
    }
}

struct L18IconButton: View {
    @Environment(\.cheinLang) private var lang
    var system: String
    var label: CheinCopy
    var haptic: CheinHaptic = .selection
    /// Prototype `.glass-btn` (not `.plain`): a 44 pt glass circle with a hairline edge.
    var glass: Bool = false
    var action: () -> Void
    @State private var taps = 0

    var body: some View {
        Button {
            taps += 1
            action()
        } label: {
            Image(systemName: system)
                .font(.chein(.body, weight: .semibold))
                .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                .background {
                    if glass {
                        Circle()
                            .fill(.ultraThinMaterial)
                            .overlay(Circle().strokeBorder(CheinColor.secondaryFill, lineWidth: 0.5))
                    }
                }
                .contentShape(Rectangle())
        }
        .buttonStyle(L18PressStyle(scale: 0.88))
        .foregroundStyle(CheinColor.textPrimary)
        .accessibilityLabel(label.text(lang))
        .cheinHaptic(haptic, trigger: taps)
    }
}

/// Touch-down scale. Icon controls use the prototype’s 0.88; other controls use the button’s 0.96.
struct L18PressStyle: ButtonStyle {
    var scale: CGFloat = 0.96

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? scale : 1)
            .animation(CheinMotion.press, value: configuration.isPressed)
    }
}

struct L18SectionTitle: View {
    var copy: CheinCopy
    var trailing: CheinCopy? = nil

    var body: some View {
        HStack {
            L18Label(copy: copy, style: .footnote, weight: .semibold, color: CheinColor.textSecondary)
            Spacer(minLength: CheinSpace.side)
            if let trailing {
                L18Label(copy: trailing, style: .footnote, color: CheinColor.textTertiary)
            }
        }
        .padding(.top, CheinSpace.sectionTop)
        .padding(.horizontal, CheinSpace.side)
    }
}

struct L18Card<Content: View>: View {
    @ViewBuilder var content: () -> Content

    var body: some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            content()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.vertical, CheinSpace.side)
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
    }
}

struct L18Banner: View {
    enum Tone { case info, wait, ok, bad }

    var title: CheinCopy
    var message: CheinCopy?
    var tone: Tone = .info

    private var ink: Color {
        switch tone {
        case .info: CheinColor.textPrimary
        case .wait: CheinColor.warning
        case .ok: CheinColor.success
        case .bad: CheinColor.destructive
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            L18Label(copy: title, style: .body, weight: .semibold, color: ink)
            if let message {
                L18Label(copy: message, style: .footnote, color: CheinColor.textSecondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(CheinSpace.side)
        .background(CheinColor.secondaryFill, in: CheinRadius.continuous(CheinRadius.card))
        .padding(.horizontal, CheinSpace.side)
    }
}

struct L18Skeleton: View {
    var rows: Int = 3

    var body: some View {
        VStack(spacing: CheinSpace.cardGap) {
            ForEach(0..<rows, id: \.self) { _ in
                CheinColor.surface
                    .frame(maxWidth: .infinity)
                    .frame(minHeight: CheinSpace.rowHeight)
                    .clipShape(CheinRadius.continuous(CheinRadius.card))
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("Loading"))
    }
}

struct L18Multiline: View {
    var title: CheinCopy
    @Binding var text: String
    @Environment(\.cheinLang) private var lang

    var body: some View {
        TextField(title.text(lang), text: $text, axis: .vertical)
            .font(.chein(.body))
            .foregroundStyle(CheinColor.textPrimary)
            .frame(minHeight: CheinSpace.fieldHeight)
            .padding(.horizontal, CheinSpace.side)
            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
    }
}

struct L18ToggleRow: View {
    @Environment(\.cheinLang) private var lang
    var title: CheinCopy
    var subtitle: CheinCopy? = nil
    @Binding var isOn: Bool

    var body: some View {
        Toggle(isOn: $isOn) {
            VStack(alignment: .leading) {
                Text(title.text(lang))
                    .font(.chein(.body))
                    .foregroundStyle(CheinColor.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                if let subtitle {
                    Text(subtitle.text(lang))
                        .font(.chein(.footnote))
                        .foregroundStyle(CheinColor.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .tint(CheinColor.success)
        .frame(minHeight: CheinSpace.rowHeight)
        .padding(.horizontal, CheinSpace.side)
        .cheinHaptic(.selection, trigger: isOn)
    }
}

struct L18MenuSheet: View {
    var title: CheinCopy?
    var items: [L18MenuItem]
    var onPick: (L18MenuItem) -> Void

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                if let title {
                    L18Label(copy: title, style: .title3, weight: .bold)
                        .padding(.horizontal, CheinSpace.side)
                }
                L18Card {
                    ForEach(items) { item in
                        Button {
                            // Rendered inside the lane's own sheet stage (`l18Stage`), not a system sheet:
                            // `dismiss()` here would pop the page itself. The caller closes the stage.
                            onPick(item)
                        } label: {
                            L18Label(
                                copy: item.title,
                                style: .body,
                                color: item.destructive ? CheinColor.destructive : CheinColor.textPrimary
                            )
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .frame(minHeight: CheinHit.minimum)
                            .padding(.horizontal, CheinSpace.side)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(L18PressStyle())
                    }
                }
            }
            .padding(.top, CheinSpace.titleToContent)
        }
        .background(CheinColor.ground.ignoresSafeArea())
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
        .presentationBackground(CheinColor.ground)
    }
}

struct L18DialogCard: View {
    @Environment(\.cheinLang) private var lang
    var title: CheinCopy
    var message: CheinCopy
    var confirm: CheinCopy
    var cancel: CheinCopy?
    var danger: Bool
    var onConfirm: () -> Void
    var onCancel: () -> Void
    @State private var taps = 0

    var body: some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            L18Label(copy: title, style: .title3, weight: .bold)
            L18Label(copy: message, style: .body, color: CheinColor.textSecondary)
            if danger {
                Button {
                    taps += 1
                    onConfirm()
                } label: {
                    Text(confirm.text(lang))
                        .font(.chein(.body, weight: .semibold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .frame(maxWidth: .infinity, minHeight: CheinSpace.cta)
                        .background(CheinColor.destructive, in: Capsule())
                }
                .buttonStyle(L18PressStyle())
                .cheinHaptic(.warning, trigger: taps)
            } else {
                CheinButton(confirm.text(lang), haptic: .success, action: onConfirm)
            }
            if let cancel {
                CheinButton(cancel.text(lang), kind: .secondary, haptic: .selection, action: onCancel)
            }
        }
        .padding(CheinSpace.side)
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
        .padding(CheinSpace.side)
    }
}

struct L18Toast: View {
    var copy: CheinCopy

    var body: some View {
        L18Label(copy: copy, style: .footnote, weight: .semibold, align: .center)
            .padding(.horizontal, CheinSpace.side)
            .frame(minHeight: CheinHit.minimum)
            .background(CheinColor.surface, in: Capsule())
            .padding(.horizontal, CheinSpace.side)
    }
}

struct L18ShareSheet: View {
    @Environment(\.cheinLang) private var lang
    var message: CheinCopy

    var body: some View {
        VStack(alignment: .leading, spacing: CheinSpace.sectionTop) {
            L18Label(copy: L18Copy.share, style: .title2, weight: .bold)
            ShareLink(item: message.text(lang)) {
                Text(message.text(lang))
                    .font(.chein(.body, weight: .semibold))
                    .foregroundStyle(CheinColor.primaryText)
                    .frame(maxWidth: .infinity, minHeight: CheinSpace.cta)
                    .background(CheinColor.primaryFill, in: Capsule())
            }
            .buttonStyle(L18PressStyle())
            .accessibilityLabel(L18Copy.share.text(lang))
        }
        .padding(CheinSpace.side)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(CheinColor.ground.ignoresSafeArea())
        .presentationDetents([.medium])
        .presentationBackground(CheinColor.ground)
    }
}

struct L18SheetHeader: View {
    var title: CheinCopy
    var complete: Bool = true
    var missing: CheinCopy = L18Copy.gotIt
    var onClose: () -> Void
    var onConfirm: (() -> Void)? = nil

    var body: some View {
        HStack {
            CheinGlassClose(action: onClose)
            Spacer(minLength: CheinSpace.side)
            L18Label(copy: title, style: .body, weight: .semibold, align: .center)
            Spacer(minLength: CheinSpace.side)
            if let onConfirm {
                CheinFormConfirm(isComplete: complete, missing: missing.text(lang), action: onConfirm)
            } else {
                Color.clear.frame(width: CheinHit.minimum, height: CheinHit.minimum)
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, CheinSpace.side)
    }

    @Environment(\.cheinLang) private var lang
}

struct L18GateButton: View {
    @Environment(\.cheinLang) private var lang
    var title: CheinCopy
    var ready: Bool
    var missing: CheinCopy
    var action: () -> Void
    var onMissing: (CheinCopy) -> Void
    @State private var taps = 0

    var body: some View {
        CheinButton(title.text(lang), haptic: ready ? .success : .warning) {
            taps += 1
            if ready {
                action()
            } else {
                onMissing(missing)
            }
        }
        .opacity(ready ? 1 : 0.4)
        .accessibilityHint(ready ? Text(title.text(lang)) : Text(missing.text(lang)))
    }
}

extension View {
    func l18Ground() -> some View {
        background(CheinColor.ground.ignoresSafeArea())
    }

    func l18Card(bad: Bool = false, radius: CGFloat = CheinRadius.m) -> some View {
        frame(maxWidth: .infinity, alignment: .leading)
            .padding(CheinSpace.side)
            .background(CheinColor.surface, in: CheinRadius.continuous(radius))
            .overlay {
                if bad {
                    CheinRadius.continuous(radius).strokeBorder(CheinColor.destructive, lineWidth: 1.5)
                }
            }
            .padding(.horizontal, CheinSpace.side)
    }

    func l18Sheet(full: Bool = true) -> some View {
        preference(key: L18SheetFullKey.self, value: full)
            .frame(maxWidth: .infinity, maxHeight: full ? .infinity : nil, alignment: .top)
            .background(CheinColor.ground.ignoresSafeArea())
            .presentationDetents(full ? [.large] : [.medium, .large])
            .presentationDragIndicator(.visible)
            .presentationBackground(CheinColor.ground)
    }

    func l18Pop() -> some View {
        modifier(L18PopModifier())
    }

    func l18Stage<Item: Identifiable & Equatable, Sheet: View>(
        item: Binding<Item?>,
        kind: @escaping (Item) -> L18SheetKind = { _ in .sheet },
        @ViewBuilder content: @escaping (Item) -> Sheet
    ) -> some View {
        accessibilityElement(children: .contain)
            .accessibilityHidden(item.wrappedValue != nil)
            .allowsHitTesting(item.wrappedValue == nil)
            .overlay {
                L18SheetHost(item: item, kind: kind, content: content)
            }
    }

    func l18SwipeBack(enabled: Bool = true, perform: @escaping () -> Void) -> some View {
        modifier(L18ChromeSwipeBack(enabled: enabled, perform: perform))
    }
}

private struct L18SheetFullKey: PreferenceKey {
    static var defaultValue = true
    static func reduce(value: inout Bool, nextValue: () -> Bool) { value = nextValue() }
}

enum L18SheetKind {
    case sheet
    case fitted
    case fittedHeader // The sheet keeps its header fixed and scrolls only its rows.
    case menu
}

/// Bottom sheet and small menu. A sheet follows the finger, fades the scrim, and scales the one behind to 0.92.
struct L18SheetHost<Item: Identifiable & Equatable, Sheet: View>: View {
    @Binding var item: Item?
    var kind: (Item) -> L18SheetKind
    @ViewBuilder var content: (Item) -> Sheet
    @State private var layers: [Item] = []
    @State private var drag: CGFloat = 0
    @State private var topShown = false
    @State private var height: CGFloat = 1
    @State private var full = true
    @State private var dismissTick = 0
    @State private var snapTick = 0
    @State private var generation = 0

    var body: some View {
        ZStack(alignment: .bottom) {
            if !layers.isEmpty {
                CheinColor.ground.opacity(0.72 * scrim)
                    .ignoresSafeArea()
                    .onTapGesture { dismissAnimated() }
                ForEach(Array(layers.enumerated()), id: \.element.id) { index, layer in
                    let top = index == layers.count - 1
                    layerView(layer, top: top)
                        .scaleEffect(top ? 1 : 0.92)
                        .allowsHitTesting(top)
                        .accessibilityElement(children: .contain)
                        .accessibilityAddTraits(.isModal)
                        .accessibilityAction(.escape) { dismissAnimated() }
                        .accessibilityHidden(!top)
                        .zIndex(Double(index))
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .animation(CheinMotion.sheet, value: layers.map(\.id))
        .animation(CheinMotion.glass, value: topShown)
        .allowsHitTesting(!layers.isEmpty)
        .onAppear(perform: adopt)
        .onChange(of: item) { _, new in sync(new) }
        .onPreferenceChange(L18SheetFullKey.self) { full = $0 }
        .cheinHaptic(.light, trigger: dismissTick)
        .cheinHaptic(.selection, trigger: snapTick)
    }

    private var scrim: CGFloat {
        guard height > 1 else { return layers.isEmpty ? 0 : 1 }
        return max(0, 1 - max(0, drag) / height)
    }

    @ViewBuilder
    private func layerView(_ layer: Item, top: Bool) -> some View {
        let style = kind(layer)
        let menu = style == .menu
        let fitted = style == .fitted || style == .fittedHeader
        GeometryReader { geo in
            let limit = (full || fitted) && !menu ? geo.size.height - CheinSpace.sectionTop : geo.size.height * 0.62
            VStack(spacing: 0) {
                Spacer(minLength: fitted ? CheinSpace.sectionTop : 0).allowsHitTesting(false)
                VStack(spacing: 0) {
                    if !menu {
                        Capsule()
                            .fill(CheinColor.textTertiary)
                            .frame(width: CheinSpace.rowHeight, height: CheinRadius.xs / 2)
                            .padding(.top, CheinRadius.xs)
                            .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                            .contentShape(Rectangle())
                            .gesture(dragGesture)
                    }
                    ZStack(alignment: .top) {
                        if style == .fitted {
                            ViewThatFits(in: .vertical) {
                                content(layer).fixedSize(horizontal: false, vertical: true)
                                ScrollView { content(layer) }
                            }
                        } else {
                            content(layer)
                        }
                        if !menu {
                            HStack(spacing: 0) {
                                Color.clear.frame(width: CheinHit.minimum, height: CheinHit.minimum).allowsHitTesting(false)
                                Color.clear.frame(maxWidth: .infinity).frame(height: CheinHit.minimum).contentShape(Rectangle()).gesture(dragGesture)
                                Color.clear.frame(width: CheinHit.minimum, height: CheinHit.minimum).allowsHitTesting(false)
                            }
                            .padding(.horizontal, CheinSpace.side)
                            .padding(.top, CheinSpace.side)
                        }
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: menu || fitted ? nil : limit, alignment: .top)
                .background(.ultraThinMaterial)
                .clipShape(CheinRadius.continuous(CheinRadius.sheet))
                .padding(.horizontal, CheinRadius.xs)
                .padding(.bottom, CheinRadius.xs)
                .background(
                    GeometryReader { proxy in
                        Color.clear.preference(key: L18SheetHeightKey.self, value: proxy.size.height)
                    }
                )
                .scaleEffect(menu ? (top && topShown ? 1 : 0.6) : 1, anchor: .bottom)
                .opacity(menu && top && !topShown ? 0 : 1)
                .offset(y: menu ? 0 : (top ? (topShown ? drag : limit) : 0))
                .animation(menu ? CheinMotion.pop : CheinMotion.sheet, value: topShown)
            }
        }
        .ignoresSafeArea(.container, edges: style == .fittedHeader ? .bottom : [])
        .onPreferenceChange(L18SheetHeightKey.self) { if $0 > 1 { height = $0 } }
    }

    private var dragGesture: some Gesture {
        DragGesture(minimumDistance: CheinRadius.xs, coordinateSpace: .local)
            .onChanged { value in
                var transaction = Transaction()
                transaction.disablesAnimations = true
                withTransaction(transaction) { drag = rubber(value.translation.height) }
            }
            .onEnded { value in
                finishDrag(translation: value.translation.height, predicted: value.predictedEndTranslation.height)
            }
    }

    private func rubber(_ y: CGFloat) -> CGFloat {
        y < 0 ? -CGFloat(pow(Double(-y), 0.7)) : y
    }

    private func finishDrag(translation: CGFloat, predicted: CGFloat) {
        let limit = max(height * 0.5, CheinHit.minimum)
        if max(translation, predicted) > limit {
            dismissTick += 1
            withAnimation(CheinMotion.sheet) { drag = height + CheinSpace.rowHeight }
            Task { @MainActor in
                try? await Task.sleep(nanoseconds: 330_000_000)
                guard drag > limit else { return }
                popLayer()
            }
        } else {
            snapTick += 1
            withAnimation(CheinMotion.sheet) { drag = 0 }
        }
    }

    private func dismissAnimated() {
        guard let top = layers.last else { return }
        if kind(top) == .menu {
            withAnimation(CheinMotion.pop) { topShown = false }
            Task { @MainActor in
                try? await Task.sleep(nanoseconds: 360_000_000)
                popLayer()
            }
        } else {
            dismissTick += 1
            withAnimation(CheinMotion.sheet) { drag = height + CheinSpace.rowHeight }
            Task { @MainActor in
                try? await Task.sleep(nanoseconds: 330_000_000)
                popLayer()
            }
        }
    }

    private func popLayer() {
        guard !layers.isEmpty else { return }
        layers.removeLast()
        drag = 0
        if let last = layers.last {
            topShown = true
            item = last
        } else {
            topShown = false
            item = nil
        }
    }

    private func adopt() {
        guard let item, layers.isEmpty else { return }
        layers = [item]
        let motion: Animation = kind(item) == .menu ? CheinMotion.pop : CheinMotion.sheet
        withAnimation(motion) { topShown = true }
    }

    private func sync(_ new: Item?) {
        generation += 1
        guard let new else {
            if layers.count > 1 {
                layers.removeLast()
                drag = 0
                topShown = true
                item = layers.last
                return
            }
            guard !layers.isEmpty else { return }
            let token = generation
            let menu = layers.last.map { kind($0) == .menu } ?? false
            withAnimation(menu ? CheinMotion.pop : CheinMotion.sheet) {
                drag = height + CheinSpace.rowHeight
                topShown = false
            }
            Task { @MainActor in
                try? await Task.sleep(nanoseconds: menu ? 360_000_000 : 330_000_000)
                guard token == generation else { return }
                layers.removeAll()
                drag = 0
            }
            return
        }
        guard layers.last != new else { return }
        drag = 0
        topShown = false
        layers.append(new)
        let motion: Animation = kind(new) == .menu ? CheinMotion.pop : CheinMotion.sheet
        withAnimation(motion) { topShown = true }
    }
}

private struct L18SheetHeightKey: PreferenceKey {
    static var defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) { value = max(value, nextValue()) }
}

private struct L18PopModifier: ViewModifier {
    @State private var shown = false

    func body(content: Content) -> some View {
        content
            .scaleEffect(shown ? 1 : 1.08)
            .opacity(shown ? 1 : 0)
            .onAppear { withAnimation(CheinMotion.pop) { shown = true } }
    }
}

private struct L18ChromeSwipeBack: ViewModifier {
    var enabled: Bool
    var perform: () -> Void
    @State private var drag: CGFloat = 0
    @State private var width: CGFloat = 1
    @State private var armed = false
    @State private var went = 0
    @State private var cancelled = 0

    func body(content: Content) -> some View {
        content
            .offset(x: max(0, drag))
            .background(
                GeometryReader { geo in
                    Color.clear
                        .onAppear { width = geo.size.width }
                        .onChange(of: geo.size.width) { _, new in width = new }
                }
            )
            .simultaneousGesture(
                DragGesture(minimumDistance: CheinRadius.xs, coordinateSpace: .local)
                    .onChanged { value in
                        guard enabled else { return }
                        if !armed {
                            guard value.startLocation.x < CheinSpace.side + CheinRadius.s else { return }
                            guard value.translation.width > abs(value.translation.height) else { return }
                            armed = true
                        }
                        var transaction = Transaction()
                        transaction.disablesAnimations = true
                        withTransaction(transaction) { drag = max(0, value.translation.width) }
                    }
                    .onEnded { value in
                        defer { armed = false }
                        guard enabled, armed || value.startLocation.x < CheinSpace.side + CheinRadius.s else {
                            drag = 0
                            return
                        }
                        let projected = max(value.translation.width, value.predictedEndTranslation.width)
                        if projected > width * 0.5 {
                            went += 1
                            withAnimation(CheinMotion.swipeBackFinish) { drag = width }
                            perform()
                            Task { @MainActor in
                                try? await Task.sleep(nanoseconds: 360_000_000)
                                drag = 0
                            }
                        } else if armed {
                            cancelled += 1
                            withAnimation(CheinMotion.swipeBackCancel) { drag = 0 }
                        }
                    }
            )
            .cheinHaptic(.light, trigger: went)
            // While a sheet or discard prompt blocks this gesture, the frame must not pop instead.
            .preference(key: CheinInnerNavigation.self, value: true)
            .cheinHaptic(.selection, trigger: cancelled)
    }
}

struct L18Req: View {
    var copy: CheinCopy
    var style: CheinTextStyle = .footnote
    var color: Color = CheinColor.textSecondary

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 2) {
            L18Label(copy: copy, style: style, weight: .semibold, color: color)
            Text("*")
                .font(.chein(style, weight: .bold))
                .foregroundStyle(CheinColor.destructive)
                .accessibilityHidden(true)
        }
        .accessibilityElement(children: .combine)
    }
}

struct L18ErrorLine: View {
    var copy: CheinCopy

    var body: some View {
        HStack(alignment: .top, spacing: 4) {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.chein(.caption))
                .foregroundStyle(CheinColor.destructive)
                .accessibilityHidden(true)
            L18Label(copy: copy, style: .caption, color: CheinColor.destructive)
        }
        .accessibilityElement(children: .combine)
    }
}

struct L18Stepper: View {
    @Environment(\.cheinLang) private var lang
    @Binding var value: Int
    var range: ClosedRange<Int>
    var label: CheinCopy
    var display: String? = nil
    /// Prototype `.topic-template-pr-stp .stepper`: 32 pt tall, 30 pt number column.
    var compact: Bool = false
    @State private var taps = 0

    var body: some View {
        HStack(spacing: 0) {
            stepButton(down: true)
            Text(display ?? "\(value)")
                .font(.chein(compact ? .subhead : .body, weight: .semibold))
                .monospacedDigit()
                .foregroundStyle(CheinColor.textPrimary)
                .frame(minWidth: compact ? 30 : CheinSpace.rowHeight)
                .multilineTextAlignment(.center)
            stepButton(down: false)
        }
        .background(CheinColor.secondaryFill, in: CheinRadius.continuous(CheinRadius.xs))
        .accessibilityElement(children: .contain)
        .accessibilityLabel(label.text(lang))
        .cheinHaptic(.selection, trigger: taps)
    }

    private func stepButton(down: Bool) -> some View {
        let atEnd = down ? value <= range.lowerBound : value >= range.upperBound
        return Button {
            guard !atEnd else { return }
            value += down ? -1 : 1
            taps += 1
        } label: {
            Text(down ? "−" : "+")
                .font(.chein(.title3))
                .frame(width: compact ? 28 : CheinHit.minimum, height: compact ? 32 : CheinHit.minimum)
                .contentShape(Rectangle().inset(by: compact ? -6 : 0))
        }
        .buttonStyle(L18PressStyle())
        .foregroundStyle(CheinColor.textPrimary)
        .disabled(atEnd)
        .opacity(atEnd ? 0.3 : 1)
        .accessibilityLabel(Text(down
            ? CheinCopy(zh: "减少\(label.zh)", en: "Reduce \(label.en)").text(lang)
            : CheinCopy(zh: "增加\(label.zh)", en: "Increase \(label.en)").text(lang)))
    }
}

struct L18ActionList: View {
    @Environment(\.cheinLang) private var lang
    var title: CheinCopy
    var items: [L18MenuItem]
    var onPick: (L18MenuItem) -> Void
    var onCancel: () -> Void
    @State private var taps = 0

    var body: some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            L18Label(copy: title, style: .title3, weight: .bold)
            ForEach(items) { item in
                if item.destructive {
                    Button {
                        taps += 1
                        onPick(item)
                    } label: {
                        Text(item.title.text(lang))
                            .font(.chein(.body, weight: .semibold))
                            .foregroundStyle(CheinColor.textPrimary)
                            .multilineTextAlignment(.center)
                            .fixedSize(horizontal: false, vertical: true)
                            .frame(maxWidth: .infinity, minHeight: CheinSpace.cta)
                            .background(CheinColor.destructive, in: Capsule())
                    }
                    .buttonStyle(L18PressStyle())
                    .cheinHaptic(.warning, trigger: taps)
                } else {
                    CheinButton(item.title.text(lang), kind: items.count == 1 ? .primary : .secondary) {
                        onPick(item)
                    }
                }
            }
            CheinButton(L18Copy.cancel.text(lang), kind: .secondary, haptic: .selection, action: onCancel)
        }
        .padding(CheinSpace.side)
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
        .padding(CheinSpace.side)
    }
}

struct L18Flow: Layout {
    var spacing: CGFloat = CheinSpace.cardGap

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width ?? .zero
        var x: CGFloat = .zero
        var y: CGFloat = .zero
        var row: CGFloat = .zero
        for view in subviews {
            let size = view.sizeThatFits(.unspecified)
            if x > .zero, x + size.width > width {
                x = .zero
                y += row + spacing
                row = .zero
            }
            row = max(row, size.height)
            x += size.width + spacing
        }
        return CGSize(width: width, height: y + row)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x = bounds.minX
        var y = bounds.minY
        var row: CGFloat = .zero
        for view in subviews {
            let size = view.sizeThatFits(.unspecified)
            if x > bounds.minX, x + size.width > bounds.maxX {
                x = bounds.minX
                y += row + spacing
                row = .zero
            }
            view.place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(width: size.width, height: size.height))
            row = max(row, size.height)
            x += size.width + spacing
        }
    }
}

/// Official English for phrases the prototype translates, including sample content stored in Chinese.
enum L18English {
    static func of(_ zh: String) -> String {
        table[zh] ?? zh
    }

    private static let table: [String: String] = [
        "D20 三档难度": "D20 three difficulty levels",
        "D20 自定难度": "D20 custom difficulty",
        "一副卡池抽一张，翻开就是这一关的任务": "Draw one card from the deck; the card you flip is this stage's task",
        "一句留言": "A short message",
        "一句话": "One line",
        "一句话介绍这个玩法的看点": "One line on what makes this game worth playing",
        "一直安静到时间到，响一下从头再来": "Silent until time is up, then rings once and starts over",
        "一级提示，如：留意脚下的石板": "A first-level hint, e.g. watch the stone slabs underfoot",
        "一钟油，时间走它就退": "A pot of oil: as time burns, it recedes",
        "上一步": "Previous step",
        "上下拖动可以推着转": "Drag up or down to spin it",
        "上传一段音频导览": "Upload an audio guide",
        "上传封面": "Upload cover",
        "上传照片，翻阅一段回忆": "Upload photos and flip through a memory",
        "上传玩法封面": "Upload game cover",
        "上传音频文件": "Upload audio file",
        "下一步": "Next",
        "下一步后自动建议": "Suggested after the next step",
        "不亮出答案": "Don't reveal the answer",
        "不限次数": "Unlimited",
        "与身份证一致": "Matches your ID card",
        "两列里一一配对": "Match them one-to-one across the two columns",
        "主理人": "Host",
        "二级提示（可选）": "Second-level hint (optional)",
        "二维发光": "2D glow",
        "互动": "Social",
        "互动工具": "Interactive tools",
        "互相关注": "Mutual follows",
        "亮出正确答案": "Reveal the correct answer",
        "亲子家庭": "Families",
        "亲子活动": "Family events",
        "人文历史": "Culture and history",
        "今天选一个，到期商家给答案": "Pick one today; the merchant gives the answer when it expires",
        "今日城市签": "Today's city fortune",
        "从我已发布的券里选，节点完成奖励": "Pick from my published coupons as a node-completion reward",
        "从相册选择": "Choose from Photos",
        "以微信运动同步的步数为准": "Based on steps synced from WeChat Motion",
        "以物换物": "Barter",
        "任务完成": "Task complete",
        "任务完成！": "Task complete!",
        "休闲娱乐": "Leisure and entertainment",
        "优势 · 两颗取高": "Advantage · Keep the higher of two dice",
        "优惠券": "Coupon",
        "优惠券 / 勋章": "Coupons / Badges",
        "作答规则": "Answer rules",
        "作者还没设正确数值": "The author hasn't set the correct value yet",
        "你已抵达": "You've arrived",
        "你解开了这个节点的秘密": "You've solved this node's secret",
        "使用示例封面": "Use sample cover",
        "例如 128": "e.g. 128",
        "例如 抛一次，认结果": "e.g. Toss once, accept the result",
        "例如 掷到几就做第几件事": "e.g. Do whatever task number you roll",
        "例如 欢迎来到老城茶馆": "e.g. Welcome to the Old Town Teahouse",
        "例如 能否找到暗门": "e.g. Can you find the hidden door",
        "例如 这条街一共有多少棵梧桐？": "e.g. How many plane trees are on this street?",
        "例如：石碑上的图案象征什么？": "e.g. What does the pattern on the stele symbolize?",
        "例如：这座桥建于哪一年？": "e.g. In what year was this bridge built?",
        "保存草稿": "Save draft",
        "保存草稿至少需要玩法标题。": "Saving a draft requires at least a game title.",
        "修改后重新提交": "Resubmit after editing",
        "倒计时": "Countdown",
        "倾斜手机，让球撞够手机边缘的次数": "Tilt your phone so the ball hits the phone's edge enough times",
        "做完就算完成": "Done means complete",
        "做得好，这一关完成了。": "Well done, this stage is complete.",
        "做成别人也能走的玩法": "Turn it into a game others can play too",
        "先保存为我的玩法": "Saved to My Games first",
        "先给玩法起个名字": "Name the game first",
        "全场 9 折券": "10% off coupon for the whole session",
        "全部": "All",
        "全部模块已添加": "All modules added",
        "六个面各写一件事": "Write one task on each of the six faces",
        "其他": "Other",
        "其余设置按默认配置即可试玩，点「查看预览」看看玩家看到的样子。": "Everything else works with defaults, so you can start playtesting. Tap “Preview” to see what players see.",
        "内嵌故事流": "Embedded story feed",
        "再发一场": "Host another",
        "写一句话，留给下一个来这里的人": "Write a line for the next person who comes here",
        "几张图里挑出正确的那张": "Pick the right one from several images",
        "出一道题，玩家打字作答": "Ask a question; players type their answers",
        "分享给合作者": "Share with collaborators",
        "分支剧情": "Branching story",
        "分类": "Category",
        "创建节点玩法": "Create node game",
        "创建页面没有打开": "Create page didn't open",
        "创建页面没有打开，请重试": "Couldn't open the create page. Try again.",
        "删除活动封面": "Delete event cover",
        "到期揭晓": "Revealed at expiry",
        "到达后的剧情": "Story after arrival",
        "到达节点": "Reach node",
        "到达节点后开始": "Starts after reaching the node",
        "到达节点后，先找到建筑正门的门牌": "After reaching the node, first find the house number at the building's main entrance",
        "剧情": "Story",
        "剧情故事": "Story",
        "加值": "Bonus",
        "加值（−20–20）": "Bonus (−20–20)",
        "加图": "Add image",
        "劣势 · 两颗取低": "Disadvantage · Take lower of two",
        "勋章": "Badges",
        "勋章名称": "Badge name",
        "勋章名称，如 老城探秘者": "Badge name, e.g. Old Town Explorer",
        "勋章图片已上传": "Badge image uploaded",
        "勋章样式": "Badge style",
        "勋章需同时上传图片和名称": "A badge needs both an image and a name",
        "卡池 · 每张卡是一个任务": "Card pool · Each card is a task",
        "参与方式": "How to participate",
        "双人票": "Duo ticket",
        "反面": "Back",
        "反面朝上，照做吧": "Face down, just do it",
        "发布": "Publish",
        "发布前摘要": "Pre-publish summary",
        "发布单场活动需要俱乐部主理人身份。": "Publishing a single event requires being a club manager.",
        "发布后进入你的模板库，发布主题时可以直接选用": "Once published it goes into your template library, ready to use when you publish a theme",
        "发布失败，请重试": "Couldn't publish. Please try again.",
        "发布成功，活动已进入项目列表。": "Published. The event is now in your project list.",
        "发布活动": "Publish event",
        "发布玩法": "Publish game",
        "发布者实名": "Publisher's real name",
        "变色就点": "Tap when it changes color",
        "可以随时回到模板库继续编辑。": "You can return to the template library to keep editing anytime.",
        "可填多个，用、分隔": "Enter multiple, separated by 、",
        "合作者": "Collaborators",
        "合作者可编辑内容，不参与结算": "Collaborators can edit content and don't take part in settlement",
        "同意向城瘾提供真实姓名与身份证号，仅用于发布人身份核验，不对外展示": "I agree to give Chein my real name and ID number, used only to verify the publisher's identity and never shown publicly",
        "听出被静音的那一轨": "Hear the muted track",
        "呈现方式": "Display style",
        "告诉玩家要拍什么，例如：与这棵古树合影": "Tell players what to photograph, e.g. a photo with this old tree",
        "告诉玩家这一关要做什么": "Tell players what to do at this level",
        "咖啡茶饮": "Coffee and tea",
        "商业": "Commercial",
        "喊一嗓子": "Give a shout",
        "回答不正确，再试一次": "Wrong answer. Try again.",
        "图片选项": "Image options",
        "在你上传的图上点中藏起来的目标": "Tap the hidden target in the image you uploaded",
        "在建筑上找到指定细节并拍照": "Find the specified detail on the building and photograph it",
        "在门牌前拍一张，门牌数字要清楚": "Take a photo in front of the house number, with the digits clear",
        "城市探索": "City exploration",
        "城市接力": "City relay",
        "城市漫步": "City stroll",
        "城市漫步者": "City stroller",
        "城市漫游": "City Roam",
        "城瘾小铺 · 节点完成奖励": "Chein Shop · Node completion rewards",
        "基本信息": "Basics",
        "备用答案，卡住时直接给出": "Backup answer, shown directly when stuck",
        "外滩夜行 · 周五场": "Bund Night Walk · Friday session",
        "外滩夜行俱乐部": "Bund Night Walk Club",
        "外滩源": "Rockbund",
        "夜游": "Night tours",
        "失败反馈": "Failure feedback",
        "失败反馈的文字": "Failure feedback text",
        "失败后发生什么，玩家接下来做什么": "What happens on failure and what players do next",
        "失败结果": "Failure outcome",
        "奖励": "Reward",
        "如：手机、笔": "e.g. Phone, pen",
        "安静挑战": "Quiet challenge",
        "完成": "Done",
        "完成任务": "Complete task",
        "完成反馈": "Completion feedback",
        "完成奖励": "Completion reward",
        "完成预览": "Finish preview",
        "定位到达": "Arrive by location",
        "审核中": "Under review",
        "审核通过后在活动列表展示，结果会通过消息通知你。": "Once approved, it appears in the event list, and you'll be notified of the result.",
        "审核通过后才能选用": "Available once approved",
        "审核通过后进入你的模板库，可以用于新的城市路线。": "Once approved, it joins your template library and can be used for new city routes.",
        "封面图包含第三方商标，请替换后重新提交": "The cover image contains a third-party trademark. Please replace it and resubmit",
        "封面已上传": "Cover uploaded",
        "小林同学": "Classmate Xiao Lin",
        "屏幕一变色就点，比谁快": "Tap when the screen changes color. Fastest wins",
        "已上传音频": "Audio uploaded",
        "已关注": "Following",
        "已删除封面": "Cover deleted",
        "已删除题干配图": "Question image deleted",
        "已删除题干音频": "Question audio deleted",
        "已取消邀请": "Invite canceled",
        "已填写的内容不会保存。": "What you've entered won't be saved.",
        "已提交审核": "Submitted for review",
        "已添加图片": "Image added",
        "已添加的打勾，再点一次移除": "Added items are checked; tap again to remove",
        "已清除勋章图片": "Badge image cleared",
        "已登记。如需变更实名信息，请联系平台客服。": "Registered. To change your verified identity, contact platform Support.",
        "已移除": "Removed",
        "已移除合作者": "Collaborator removed",
        "已选择优惠券": "Coupon selected",
        "已邀请": "Invited",
        "开始": "Start",
        "开始任务": "Start task",
        "开始创建": "Start creating",
        "弹球": "Pinball",
        "徐汇区淮海中路 1850 号": "1850 Middle Huaihai Road, Xuhui District",
        "思南公馆": "Sinan Mansions",
        "成功": "Success",
        "成功使用次数": "Successful uses",
        "成功反馈": "Success feedback",
        "成功后发生什么": "What happens on success",
        "成功时支付数值或物资，可设任选一组": "On success, pay a value or supplies; you can set one option group",
        "成功时获得物资，可设任选一组": "On success, gain supplies; you can set one option group",
        "成功时获得线索，可设为全场公开": "On success, gain a clue; can be made public to everyone",
        "成功结果": "Success outcome",
        "我的模板": "My templates",
        "户外运动": "Outdoor sports",
        "所需材料": "Materials needed",
        "手作体验": "Hands-on craft",
        "手工修复": "Handmade restoration",
        "手机": "Phone",
        "扫完回复": "Reply after scanning",
        "扫完回复的内容": "Reply content after scanning",
        "扫现场码后开始": "Starts after scanning the on-site code",
        "扫码参与": "Scan to join",
        "找东西": "Find things",
        "把你玩过的一段路": "Turn a stretch you've played",
        "把你玩过的一段路，做成别人也能走的玩法。开始创建后直接进入编辑器，名字在编辑器顶部填写。": "Turn a stretch you've played into a game others can walk too. After you start creating, you go straight into the editor, where you enter the name at the top.",
        "把几条按正确顺序排好": "Put several in the correct order",
        "把手机转向目标方位，对准保持几秒": "Turn your phone toward the target bearing and hold steady for a few seconds",
        "投票与投入": "Votes & stakes",
        "抛硬币": "Coin flip",
        "拍一张，写清要拍到什么，提交后等待判定": "Take a photo. Say what it should show, then wait for the verdict after submitting",
        "拍下一件东西，生成一张能转着看的藏品卡": "Photograph an object to create a collectible card you can spin",
        "拍照": "Take photo",
        "拍照上传": "Take and upload photo",
        "拍照审核": "Photo review",
        "拍照打卡": "Photo check-in",
        "拍照时刻": "Photo moment",
        "拍照要求": "Photo requirements",
        "拍物成卡": "Turn objects into cards",
        "挑战": "Challenge",
        "排序": "Sort",
        "探索者": "Explorer",
        "推理": "Deduction",
        "掷 D20": "Roll D20",
        "掷到几就做第几件事": "Do whatever number you roll",
        "掷骰子": "Roll the dice",
        "掷骰方式": "Dice method",
        "提交": "Submit",
        "提交照片": "Submit photo",
        "提交答案": "Submit answer",
        "提交答案，拿到下一站的线索": "Submit your answer to get the next stop's clue",
        "提示": "Hint",
        "搜索": "Search",
        "搜索关键字": "Search keyword",
        "搜索合作者": "Search collaborators",
        "搜索模板": "Search templates",
        "摄影外拍": "Photo outing",
        "摄影打卡": "Photography check-in",
        "放弃未保存的玩法？": "Discard unsaved game?",
        "放弃未发布的活动？": "Discard unpublished event?",
        "放弃编辑": "Discard edits",
        "整屏": "Full screen",
        "文化讲座": "Cultural talks",
        "文字问答": "Text Q&A",
        "旅行": "Travel",
        "无法邀请": "Can't invite",
        "日期": "Date",
        "早鸟票": "Early bird ticket",
        "时": "Hour",
        "时刻标签": "Moment label",
        "时刻标签，如「此刻」": "Moment label, like \"Right now\"",
        "时间节点": "Timeline node",
        "时间节点内容": "Timeline node content",
        "普通 · 掷一颗": "Normal · Roll one",
        "暂无可邀请用户": "No users to invite",
        "暂时不能发布活动": "Can't publish events right now",
        "暂时无法确认身份": "Can't confirm identity right now",
        "暗号接头": "Secret code meetup",
        "更换": "Change",
        "更换封面": "Change cover",
        "未上传": "Not uploaded",
        "未命名玩法": "Untitled game",
        "未选玩法": "No game selected",
        "未通过审核": "Didn't pass review",
        "未配置奖励模块": "Reward module not configured",
        "本次修改尚未保存为草稿。": "These changes haven't been saved as a draft.",
        "本节点无需验证，点击下方按钮即可完成": "This node needs no verification. Tap the button below to complete it",
        "查看预览": "View preview",
        "标题": "Title",
        "检定失败，换条路试试": "Check failed. Try another route",
        "检定成功": "Check succeeded",
        "模板信息": "Template info",
        "模板草稿已保存": "Template draft saved",
        "次数上限": "Usage limit",
        "次数用完后": "After uses run out",
        "正反面各配一句，抛完照做": "One line each for heads and tails. Do it after the flip",
        "正在提交审核…": "Submitting for review…",
        "正确数值": "Correct value",
        "正确答案": "Correct answer",
        "正面": "Front",
        "正面朝上，照做吧": "Heads up. Do it",
        "武康大楼": "Wukang Mansion",
        "每个节点最多6张": "Up to 6 per node",
        "每天领一支签，领到就算完成": "Draw one fortune daily. Drawing it counts as done",
        "每条归到对的那一类": "Put each into the right category",
        "沿着外滩源走一圈老建筑，每到一处解开一条线索，最后在信号塔下集合合影。": "Circle the old buildings of Rockbund, solving one clue at each, and gather for a group photo at the signal tower.",
        "活动内容": "Event content",
        "活动地点": "Event location",
        "活动封面": "Event cover",
        "活动尚未发布": "Event not published yet",
        "活动已发布": "Event published",
        "活动已提交审核": "Event submitted for review",
        "活动日期": "Event date",
        "活动标题": "Event title",
        "活动类型": "Event type",
        "活动说明": "About this event",
        "添加一张卡": "Add a card",
        "添加一步": "Add a step",
        "添加互动工具": "Add interactive tool",
        "添加合作者": "Add collaborator",
        "添加图片": "Add image",
        "添加时间节点 · 延长时间线": "Add time stop · extend the timeline",
        "添加模块": "Add module",
        "添加票单": "Add ticket",
        "添加类别": "Add category",
        "添加选项": "Add option",
        "满 50 减 10": "Spend 50, get 10 off",
        "演出剧场": "Theater",
        "点位任务": "Spot tasks",
        "照着一行字打，超时或打错不算": "Type exactly what’s shown; timing out or typos don’t count",
        "猜一个数": "Guess a number",
        "猜一个数，按接近程度分档给分": "Guess a number; points are tiered by how close you are",
        "猜数字": "Number guess",
        "玩家从选项里选一个": "Player picks one of the options",
        "玩家卡住时可以看": "Players can look here when stuck",
        "玩家完成这一关": "Player completes this level",
        "玩家打字作答": "Player types an answer",
        "玩家拍一张照片交上来": "Player takes a photo and submits it",
        "玩家掷 D20": "Player rolls a D20",
        "玩家掷骰子": "Player rolls the dice",
        "玩家看到完成反馈，然后继续": "Player sees completion feedback, then continues",
        "玩家看到成功或失败的反馈，然后继续": "Player sees success or failure feedback, then continues",
        "玩家视角预览": "Player view preview",
        "玩法": "Games",
        "玩法封面": "Gameplay cover",
        "玩法标题": "Gameplay title",
        "玩法没有发布成功": "Gameplay wasn’t published",
        "玩法看点": "Gameplay highlights",
        "玩法类别": "Gameplay category",
        "玩法规则": "Gameplay rules",
        "玩法设置": "Gameplay settings",
        "玩法详情加载失败": "Couldn’t load gameplay details",
        "玩法进行时循环播放": "Loops during gameplay",
        "用手上的东西一步步换到目标": "Trade up step by step to the goal with what you have",
        "申请成为俱乐部主理人": "Apply to be a club manager",
        "登录后发布活动": "Log in to publish events",
        "登录后可以保存草稿、发布到你的模板库": "Log in to save drafts and publish to your template library",
        "登录后编辑玩法模板": "Log in to edit gameplay templates",
        "盲停在目标秒数上，差多少算多少": "Stop blind on the target seconds; the closer the better",
        "盲品挑战": "Blind tasting challenge",
        "直接参与": "Join directly",
        "直接开始": "Start now",
        "相册": "Photo library",
        "真实姓名": "Real name",
        "票务与合作": "Ticketing and partnerships",
        "票单库存": "Ticket stock",
        "票面价格": "Face value",
        "科技数码": "Tech and gadgets",
        "秘密问答": "Secret Q&A",
        "移除": "Remove",
        "移除成功": "Removed",
        "移除这个工具": "Remove this tool",
        "稍后添加": "Add later",
        "穿搭": "Outfits",
        "答对了！门牌上的年份就是第一条线索。": "Correct! The year on the house number is the first clue.",
        "粉丝": "Followers",
        "精准停表": "Precision stopwatch",
        "精选玩法封面": "Featured gameplay covers",
        "精选示例加载失败，请重试": "Couldn’t load featured examples. Please try again",
        "精选示例暂未加载": "Featured examples haven’t loaded yet",
        "线索": "Clues",
        "细节观察": "Detail spotting",
        "结束": "End",
        "结束时间要晚于开始时间": "End time must be after the start time",
        "结束（下一步）": "End (next step)",
        "结果反馈": "Result feedback",
        "给一句提示词，玩家拍一张交上来": "Give a prompt; players take a photo and submit it",
        "给这个玩法起个名字": "Name this gameplay",
        "继续": "Continue",
        "继续故事": "Continue story",
        "继续编辑": "Continue editing",
        "编辑玩法模板": "Edit gameplay template",
        "网络开小差了，请稍后重试": "Connection hiccup. Try again in a moment.",
        "网络暂时不可用，内容已保留，请重试": "Network is temporarily unavailable; your content is saved. Please retry",
        "罗盘指向": "Compass points",
        "美食探店": "Food shop hunting",
        "美食烹饪": "Cooking",
        "翻一张卡": "Flip a card",
        "翻卡": "Flip card",
        "老周的相机": "Lao Zhou’s camera",
        "老城探秘者": "Old town explorer",
        "老城茶馆 · 节点完成奖励": "Old town teahouse · stop completion reward",
        "老城讲解.mp3": "Old Town Tour.mp3",
        "背景音乐": "Background music",
        "自己定难度 DC 和加值，成败各写一句": "Set your own DC and bonus, with one line each for success and failure",
        "至少保留一项": "Keep at least one",
        "至少需要 2 个选项": "At least 2 options required",
        "艺术手作": "Art & crafts",
        "苏州河 · 四行仓库": "Suzhou Creek · Sihang Warehouse",
        "获得奖励": "Earn rewards",
        "萌宠": "Pets",
        "街头拼图": "Street puzzle",
        "街角咖啡 · 节点完成奖励": "Corner cafe · stop completion reward",
        "角色建档": "Create role file",
        "解谜探案": "Mystery investigation",
        "计步挑战": "Step challenge",
        "让这儿的声音够大，连续喊满几秒": "Make it loud here: keep shouting for several seconds",
        "设置活动时间": "Set activity time",
        "设置问题，填写角色资料": "Set questions and fill in the role profile",
        "试玩 · 不计成绩": "Trial play · Not scored",
        "该用户暂时无法邀请": "This user can't be invited right now",
        "语音讲解": "Audio narration",
        "说明": "Description",
        "请上传活动封面": "Upload an event cover",
        "请上传音频文件": "Upload an audio file",
        "请先同意实名核验说明": "Please agree to the real-name verification notice first",
        "请先填写必填项": "Fill in the required fields first",
        "请先完成开始时间": "Set a start time first",
        "请先选择主玩法": "Choose a main game mode first",
        "请回答下面的问题": "Answer the question below",
        "请填写 18 位身份证号": "Enter your 18-digit ID number",
        "请填写不小于 0 的有效票价": "Enter a valid ticket price of 0 or more",
        "请填写有效的库存数量": "Enter a valid stock quantity",
        "请填写活动地点": "Enter an event location",
        "请填写活动标题": "Enter an event title",
        "请填写活动说明": "Enter an event description",
        "请填写玩法标题": "Enter a game mode title",
        "请填写玩法看点": "Enter the game mode highlights",
        "请填写真实姓名": "Enter your real name",
        "请填写票单名称": "Enter a ticket list name",
        "请填写问题": "Enter a question",
        "请填写问题和正确答案": "Enter the question and correct answer",
        "请添加「玩法」并选一个玩法，这是节点体验的核心": "Add a \"Game mode\" and pick one. It's the core of the node experience",
        "请稍候，内容已保留。": "Please wait. Your content is saved.",
        "请至少写一个时间节点": "Add at least one time node",
        "请至少写一步玩法规则": "Write at least one step of game rules",
        "请至少配置一种奖励": "Set up at least one reward",
        "请设置正确答案": "Set the correct answer",
        "请输入票单名称": "Enter a ticket list name",
        "请选择一个选项": "Choose an option",
        "请选择优惠券": "Choose a coupon",
        "请选择开始日期": "Choose a start date",
        "请选择模板": "Choose a template",
        "请选择正确答案": "Choose the correct answer",
        "请选择活动类型": "Choose an event type",
        "请选择结束日期": "Choose an end date",
        "请选择至少一个活动类型": "Choose at least one event type",
        "请选择至少一个玩法类别": "Choose at least one game category",
        "调音台": "Mixing console",
        "豫园": "Yu Garden",
        "费用": "Fee",
        "身份校验失败，请重试": "Identity check failed. Try again",
        "身份证号": "ID number",
        "输入你的答案": "Enter your answer",
        "输入挑战": "Enter a challenge",
        "达成就是成功，没达成就是失败": "Reaching it is a win; missing it is a loss",
        "运动健身": "Sports and fitness",
        "返回模板库": "Back to template library",
        "还有必填项没填好": "Some required fields are still missing",
        "还没有可用模板": "No templates available yet",
        "还没有添加玩法模块": "No game module added yet",
        "这一刻发生了什么？写下玩家此时读到的片段…": "What happened at this moment? Write what the player reads here…",
        "这座建筑的门牌上写着哪一年？": "What year is on this building's door plate?",
        "这张卡的任务": "This card's task",
        "这张卡还没写任务": "This card has no task yet",
        "连线": "Connect",
        "选一个玩法": "Pick a game mode",
        "选一个玩法，这是节点体验的核心": "Pick a game mode. It's the core of the node experience",
        "选择": "Select",
        "选择优惠券": "Choose a coupon",
        "选择合作者": "Choose a partner",
        "选择模板": "Choose a template",
        "选择活动地点": "Choose an event location",
        "选择活动类型": "Choose an event type",
        "选择玩法": "Choose a game mode",
        "选择玩法类别": "Choose a game category",
        "选简单、中等或困难，按角色属性加值": "Pick easy, medium, or hard; bonus by role stats",
        "选项": "Options",
        "选项 · 点圆圈设为正确答案": "Options · Tap the circle to mark the correct answer",
        "选项问答": "Multiple-choice quiz",
        "邀请": "Invite",
        "那就做什么，如 向右走一条街": "Do whatever it says, e.g. walk one street right",
        "那就做什么，如 向左走一条街": "Do whatever it says, e.g. walk one street left",
        "配图（最多 6 张）": "Images (up to 6)",
        "配置": "Configuration",
        "配置表决方式、方案和投入": "Set up voting method, options, and stakes",
        "重新加载": "Reload",
        "重新提交": "Resubmit",
        "长按时间节点可拖动排序，拖到底部删除": "Long-press a moment to reorder · drag to the bottom to delete",
        "长按步骤可拖动排序，拖到底部删除": "Long-press a step to reorder · drag to the bottom to delete",
        "门牌年份观察": "Door plate year observation",
        "闭眼尝一口，从几个选项里猜是什么": "Close your eyes, take a bite, and guess from a few options",
        "闭眼盲品": "Blind tasting",
        "问答": "Q&A",
        "问答、推理、互动、挑战四类": "Quiz, deduction, interaction, challenge: four kinds",
        "问题": "Question",
        "阿柚": "Ayou",
        "陈一": "Chen Yi",
        "限制成功次数及归属": "Limit success count and ownership",
        "难度": "Difficulty",
        "难度 DC": "Difficulty DC",
        "难度 DC · 1 至 40": "Difficulty DC · 1 to 40",
        "需要提示？": "Need a hint?",
        "静安区光复路 1 号": "1 Guangfu Road, Jing'an District",
        "预览": "Preview",
        "预览结束": "Preview ended",
        "领取奖励": "Claim reward",
        "题干配图已上传": "Question image uploaded",
        "题干附件": "Question attachment",
        "题干音频已上传": "Question audio uploaded",
        "题目": "Question",
        "饮品第二杯半价": "Second drink half price",
        "高级设置": "Advanced settings",
        "黄浦区圆明园路 169 号": "169 Yuanmingyuan Road, Huangpu District",
        "黄浦区复兴中路 505 号": "505 Middle Fuxing Road, Huangpu District",
        "黄浦区福佑路 168 号": "168 Fuyou Road, Huangpu District",
        "个时间节点": " milestones",
        "九宫格": "Nine-grid",
        "在主题里配置": "Set up in the theme",
        "撤销": "Undo",
        "已删除": "Deleted",
        "已删除第": "Deleted No. ",
        "已撤销": "Undone",
        "拖到这里删除": "Drag here to delete",
        "按题目提示完成「细节观察」": "Complete as the question says \"Detail spotting\"",
        "未配置": "Not configured",
        "删除第": "Delete #",
        "步？": " steps?",
        "删除这个时间节点？": "Delete this milestone?",
        "这一段的文字和配图会一起删除。": "The text and images in this section will be deleted together.",
        "这个模块已移除": "This module has been removed",
        "走到一处点亮一格，连成线就换奖": "Light one square for each stop; connect a line to win a prize",
        "的文字": "’s text",
        "日一二三四五六": "SMTWTFS",
        "步要玩家做什么": "What players do at each step",
        "还有": "Another",
        "项没填好": "items not filled in correctly",
        "可多选 · 已选": "Multi-select · Selected ",
    ]
}
