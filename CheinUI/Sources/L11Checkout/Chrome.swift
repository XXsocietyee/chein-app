import Observation
import SwiftUI
import CheinDesign

struct L11Scroll<Content: View>: View {
    var scrollTo: String?
    var scrollToken: Int = 0
    var ambient = false
    @ViewBuilder var content: () -> Content

    var body: some View {
        ZStack {
            if ambient {
                CheinAmbientGround()
            } else {
                LinearGradient(colors: [CheinColor.surface, CheinColor.ground], startPoint: .top, endPoint: .bottom)
                    .ignoresSafeArea()
            }
            ScrollViewReader { proxy in
                ScrollView {
                    content()
                        .padding(.bottom, CheinSpace.sectionTop)
                }
                .onChange(of: scrollTo) { _, id in
                    scroll(proxy, to: id)
                }
                .onChange(of: scrollToken) { _, _ in
                    scroll(proxy, to: scrollTo)
                }
            }
        }
    }

    private func scroll(_ proxy: ScrollViewProxy, to id: String?) {
        guard let id else { return }
        withAnimation(CheinMotion.sheet) {
            proxy.scrollTo(id, anchor: .center)
        }
    }
}

struct L11PressStyle: ButtonStyle {
    var scale: CGFloat = 0.97

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? scale : 1)
            .animation(CheinMotion.press, value: configuration.isPressed)
    }
}

struct L11Settle: ViewModifier {
    @State private var on = false

    func body(content: Content) -> some View {
        content
            .opacity(on ? 1 : 0)
            .offset(y: on ? 0 : CheinSpace.side)
            .animation(CheinMotion.push, value: on)
            .onAppear { on = true }
    }
}

struct L11CoverZoom: ViewModifier {
    @State private var on = false

    func body(content: Content) -> some View {
        content
            .scaleEffect(on ? 1 : 1.14)
            .animation(CheinMotion.push, value: on)
            .onAppear { on = true }
    }
}

struct L11GlassIn: ViewModifier {
    @State private var on = false

    func body(content: Content) -> some View {
        content
            .opacity(on ? 1 : 0)
            .scaleEffect(on ? 1 : 0.86)
            .animation(CheinMotion.glass, value: on)
            .onAppear { on = true }
    }
}

struct L11SwipeBack: ViewModifier {
    var enabled: Bool
    var onFinish: () -> Void
    @State private var offset: CGFloat = 0
    @State private var width: CGFloat = 1
    @State private var dragging = false
    @State private var origin: CGFloat = 0
    @State private var settle: Task<Void, Never>?

    func body(content: Content) -> some View {
        content
            .offset(x: offset)
            .background {
                GeometryReader { proxy in
                    Color.clear
                        .onAppear { width = max(proxy.size.width, 1) }
                        .onChange(of: proxy.size.width) { _, next in
                            width = max(next, 1)
                        }
                }
            }
            .simultaneousGesture(gesture)
    }

    private var gesture: some Gesture {
        DragGesture(minimumDistance: 12, coordinateSpace: .local)
            .onChanged { value in
                guard enabled else { return }
                if dragging == false {
                    guard value.startLocation.x < 24 else { return }
                    guard abs(value.translation.width) > abs(value.translation.height) else { return }
                    dragging = true
                    settle?.cancel()
                    origin = offset
                }
                let next = max(0, origin + value.translation.width)
                var transaction = Transaction()
                transaction.disablesAnimations = true
                withTransaction(transaction) { offset = next }
            }
            .onEnded { value in
                guard dragging else { return }
                dragging = false
                let projected = origin + value.predictedEndTranslation.width
                let velocity = value.velocity.width
                if projected > width * 0.5 || offset > width * 0.5 {
                    let motion = velocity == 0 ? CheinMotion.swipeBackFinish : L11Feel.spring(response: 0.32, dampingFraction: 1, velocity: velocity)
                    withAnimation(motion) { offset = width }
                    let finish = onFinish
                    settle = Task { @MainActor in
                        try? await Task.sleep(for: .milliseconds(320))
                        guard !Task.isCancelled else { return }
                        finish()
                        offset = 0
                    }
                } else {
                    let motion = velocity == 0 ? CheinMotion.swipeBackCancel : L11Feel.spring(response: 0.36, dampingFraction: 0.84, velocity: velocity)
                    withAnimation(motion) { offset = 0 }
                }
            }
    }
}

@Observable
final class L11DragRelay {
    var drag: CGFloat = 0
    var release: CGFloat?
    var lifted = false
    var onLift: () -> Void = {}

    func move(_ translation: CGFloat) {
        if lifted == false {
            lifted = true
            onLift()
        }
        drag = translation
    }

    var releaseVelocity: CGFloat = 0

    func finish(_ projected: CGFloat, velocity: CGFloat = 0) {
        releaseVelocity = velocity
        release = projected
    }
}

private struct L11DragRelayKey: EnvironmentKey {
    static let defaultValue = L11DragRelay()
}

extension EnvironmentValues {
    var l11DragRelay: L11DragRelay {
        get { self[L11DragRelayKey.self] }
        set { self[L11DragRelayKey.self] = newValue }
    }
}

struct L11SheetStage<Content: View>: View {
    @Binding var sheet: L11Sheet?
    var covered: Bool = false
    var onLift: () -> Void
    @ViewBuilder var content: (L11Sheet, @escaping () -> Void) -> Content

    @State private var front: L11Sheet?
    @State private var behind: L11Sheet?
    @State private var presented = false
    @State private var cardHeight: CGFloat = 1
    @State private var dismissing = false
    @State private var dismissVelocity: CGFloat = 0
    @State private var dismissTask: Task<Void, Never>?
    @State private var relay = L11DragRelay()

    var body: some View {
        GeometryReader { proxy in
            ZStack(alignment: .bottom) {
                if front != nil || behind != nil {
                    CheinColor.ground
                        .opacity(scrim)
                        .ignoresSafeArea()
                        .onTapGesture { requestDismiss() }
                    ForEach(layers) { item in
                        card(item, height: proxy.size.height)
                            .scaleEffect(item.id == front?.id ? (covered ? 0.92 : 1) : 0.92)
                            .offset(y: item.id == front?.id ? dragOffset : CheinRadius.s)
                            .brightness(item.id == front?.id ? 0 : -0.2)
                            .zIndex(item.id == front?.id ? 1 : 0)
                            .allowsHitTesting(item.id == front?.id && !covered)
                            .accessibilityHidden(item.id != front?.id || covered)
                    }
                }
            }
            .animation(CheinMotion.sheet, value: presented)
            .animation(CheinMotion.sheet, value: front?.id)
            .animation(CheinMotion.sheet, value: behind?.id)
            .animation(CheinMotion.sheet, value: covered)
            .allowsHitTesting(front != nil || behind != nil)
        }
        .onAppear {
            relay.onLift = onLift
            sync()
        }
        .onChange(of: sheet?.id) { _, _ in sync() }
        .onChange(of: relay.release) { _, projected in
            guard let projected else { return }
            let velocity = relay.releaseVelocity
            relay.release = nil
            relay.releaseVelocity = 0
            relay.lifted = false
            let travel = max(cardHeight, 1)
            if projected > travel * 0.5 || relay.drag > travel * 0.5 {
                requestDismiss(velocity: velocity)
            } else {
                let motion = velocity == 0 ? CheinMotion.sheet : L11Feel.spring(response: 0.33, dampingFraction: 1, velocity: velocity)
                withAnimation(motion) { relay.drag = 0 }
            }
        }
        .onChange(of: relay.lifted) { _, lifted in
            guard lifted, dismissing else { return }
            dismissTask?.cancel()
            dismissTask = nil
            dismissing = false
            var transaction = Transaction()
            transaction.disablesAnimations = true
            withTransaction(transaction) { presented = true }
        }
    }

    private var layers: [L11Sheet] {
        var rows: [L11Sheet] = []
        if let behind { rows.append(behind) }
        if let front, front.id != behind?.id { rows.append(front) }
        return rows
    }

    private var drag: CGFloat { relay.drag }

    private var scrim: Double {
        let travel = max(cardHeight, 1)
        let progress = min(1, max(0, drag) / travel)
        return 0.55 * (presented ? 1 : 0) * (1 - progress)
    }

    private var dragOffset: CGFloat {
        let base: CGFloat = presented ? 0 : cardHeight + CheinSpace.sectionTop
        if drag >= 0 { return base + drag }
        let up = -drag
        return base - (up / (1 + up / 180))
    }

    private func card(_ item: L11Sheet, height: CGFloat) -> some View {
        let limit = item == .share ? height * 0.55 : height * 0.92
        return VStack(spacing: 0) {
            Capsule()
                .fill(CheinColor.textTertiary)
                .frame(width: 40, height: 5)
                .padding(.top, CheinRadius.s)
                .padding(.bottom, CheinRadius.xs)
                .frame(maxWidth: .infinity)
                .contentShape(Rectangle())
                .gesture(headerDrag(for: item))
                .accessibilityHidden(true)
            content(item, { requestDismiss() })
        }
        .frame(maxWidth: .infinity)
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.sheet))
        .clipShape(CheinRadius.continuous(CheinRadius.sheet))
        .environment(\.l11DragRelay, relay)
        .background {
            GeometryReader { proxy in
                Color.clear
                    .onAppear { if item.id == front?.id { cardHeight = max(proxy.size.height, 1) } }
                    .onChange(of: proxy.size.height) { _, next in
                        if item.id == front?.id { cardHeight = max(next, 1) }
                    }
            }
        }
        .frame(maxHeight: limit, alignment: .bottom)
    }

    private func headerDrag(for item: L11Sheet) -> some Gesture {
        DragGesture(minimumDistance: 4, coordinateSpace: .global)
            .onChanged { value in
                guard item.id == front?.id else { return }
                if dismissing {
                    dismissTask?.cancel()
                    dismissTask = nil
                    dismissing = false
                    var transaction = Transaction()
                    transaction.disablesAnimations = true
                    withTransaction(transaction) { presented = true }
                }
                relay.move(value.translation.height)
            }
            .onEnded { value in
                guard item.id == front?.id else { return }
                relay.finish(value.predictedEndTranslation.height, velocity: value.velocity.height)
            }
    }

    private func sync() {
        if let next = sheet {
            dismissing = false
            if front?.id == next.id { return }
            if let front, front.id != next.id { behind = front }
            front = next
            relay.drag = 0
            relay.release = nil
            presented = false
            withAnimation(CheinMotion.sheet) { presented = true }
        } else if front != nil, dismissing == false {
            beginDismiss()
        }
    }

    private func requestDismiss(velocity: CGFloat = 0) {
        if let behind {
            let restore = behind
            let motion = velocity == 0 ? CheinMotion.sheet : L11Feel.spring(response: 0.33, dampingFraction: 1, velocity: velocity)
            withAnimation(motion) {
                self.behind = nil
                front = restore
                relay.drag = 0
                presented = true
            }
            sheet = restore
            return
        }
        dismissVelocity = velocity
        sheet = nil
    }

    private func beginDismiss() {
        dismissing = true
        let velocity = dismissVelocity
        dismissVelocity = 0
        let motion = velocity == 0 ? CheinMotion.sheet : L11Feel.spring(response: 0.33, dampingFraction: 1, velocity: velocity)
        withAnimation(motion) {
            presented = false
            relay.drag = 0
        }
        dismissTask?.cancel()
        dismissTask = Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(340))
            guard !Task.isCancelled else { return }
            guard sheet == nil else { return }
            front = nil
            behind = nil
            dismissing = false
            relay.drag = 0
            presented = false
        }
    }
}

extension View {
    func l11Settle() -> some View { modifier(L11Settle()) }
    func l11CoverZoom() -> some View { modifier(L11CoverZoom()) }
    func l11Glass() -> some View { modifier(L11GlassIn()) }
    func l11SwipeBack(enabled: Bool, onFinish: @escaping () -> Void) -> some View {
        modifier(L11SwipeBack(enabled: enabled, onFinish: onFinish))
    }
    func l11SheetHeader() -> some View { modifier(L11SheetHeader()) }
}

struct L11SheetHeader: ViewModifier {
    @Environment(\.l11DragRelay) private var relay

    func body(content: Content) -> some View {
        content
            .contentShape(Rectangle())
            .simultaneousGesture(
                DragGesture(minimumDistance: 8, coordinateSpace: .global)
                    .onChanged { relay.move($0.translation.height) }
                    .onEnded { relay.finish($0.predictedEndTranslation.height, velocity: $0.velocity.height) }
            )
    }
}

extension View {
    func l11Nav<Trailing: View>(title: String, showsBack: Bool = true, showsTitle: Bool = true, overImage: Bool = false, back: @escaping () -> Void, @ViewBuilder trailing: () -> Trailing) -> some View {
        self.toolbar {
            if showsBack {
                ToolbarItem(placement: .topBarLeading) {
                    CheinBackButton(action: back)
                        .background {
                            if overImage {
                                Circle().fill(.ultraThinMaterial)
                                    .l11Glass()
                            }
                        }
                }
                .l11OwnGlass()
            }
            ToolbarItem(placement: .topBarTrailing) {
                trailing()
            }
            .l11OwnGlass()
        }
        // Prototype pushed pages: back chevron, then a 34 pt large title that glides to a centred
        // 17 pt title on scroll (owner rule) — the system large title does exactly that.
        .navigationTitle(showsTitle ? title : "")
        .navigationBarTitleDisplayMode(showsTitle ? .large : .inline)
        .navigationBarBackButtonHidden(true)
        .toolbarBackground(.hidden, for: .navigationBar)
    }
}

struct L11Section<Content: View>: View {
    var title: String = ""
    var eventSpacing = false
    @ViewBuilder var content: () -> Content

    var body: some View {
        VStack(alignment: .leading, spacing: eventSpacing ? 10 : CheinRadius.s) {
            if title.isEmpty == false {
                Text(title)
                    .font(.chein(.body, weight: .bold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            content()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, eventSpacing ? 22 : CheinSpace.sectionTop)
    }
}

struct L11Card<Content: View>: View {
    @ViewBuilder var content: () -> Content

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            content()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
    }
}

struct L11ValueRow: View {
    @Environment(\.dynamicTypeSize) private var typeSize
    let title: String
    var value: String?
    var valueColor: Color = CheinColor.textPrimary
    var systemImage: String?
    var showsChevron: Bool = false
    var underlinesValue: Bool = false
    var action: (() -> Void)?

    @ViewBuilder
    var body: some View {
        if let action {
            Button(action: action) { row }
                .buttonStyle(L11PressStyle())
        } else {
            row
        }
    }

    private var row: some View {
        // ticketing-a-row uses a 15 pt font and 13 pt vertical insets.
        let stacked = typeSize.isAccessibilitySize
        let layout = stacked
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: CheinRadius.xs))
            : AnyLayout(HStackLayout(spacing: 14))
        return layout {
            if let systemImage {
                Image(systemName: systemImage)
                    .font(.chein(.subhead))
                    .foregroundStyle(CheinColor.textPrimary.opacity(0.85))
                    .frame(width: CheinHit.minimum, height: CheinHit.minimum)
            }
            Text(title)
                .font(.chein(.subhead))
                .foregroundStyle(CheinColor.textPrimary.opacity(0.85))
                .lineSpacing(3)
                .fixedSize(horizontal: false, vertical: true)
            if let value {
                Text(value)
                    .font(.chein(.subhead))
                    .foregroundStyle(valueColor)
                    .underline(underlinesValue)
                    .multilineTextAlignment(stacked ? .leading : .trailing)
                    .lineSpacing(3)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: stacked ? .leading : .trailing)
            }
            if showsChevron && !stacked {
                Image(systemName: "chevron.right")
                    .font(.chein(.footnote, weight: .semibold))
                    .foregroundStyle(CheinColor.textTertiary)
            }
        }
        .padding(.vertical, 13)
        .frame(minHeight: CheinHit.minimum + 3)
        .padding(.horizontal, CheinSpace.side)
        .contentShape(Rectangle())
    }
}

struct L11Pill: View {
    enum Kind { case primary, secondary, destructive }

    var title: String
    var systemImage: String?
    var kind: Kind = .primary
    var dimmed: Bool = false
    var busy: Bool = false
    var fills: Bool = true
    var haptic: CheinHaptic = .medium
    var action: () -> Void
    @State private var taps = 0

    var body: some View {
        Button {
            taps += 1
            action()
        } label: {
            HStack(spacing: CheinRadius.xs) {
                if busy {
                    ProgressView()
                        .tint(foreground)
                } else {
                    if let systemImage {
                        Image(systemName: systemImage)
                            .font(.chein(.body, weight: .semibold))
                    }
                    if title.isEmpty == false {
                        Text(title)
                            .font(.chein(.body, weight: .semibold))
                            .multilineTextAlignment(.center)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
            .foregroundStyle(foreground)
            .frame(maxWidth: fills ? .infinity : nil, minHeight: CheinSpace.cta)
            .padding(.horizontal, CheinSpace.side)
            .background(background, in: Capsule())
        }
        .buttonStyle(L11PressStyle())
        .frame(minHeight: CheinHit.minimum)
        .cheinHaptic(haptic, trigger: taps)
    }

    private var foreground: Color {
        if dimmed { return CheinColor.textTertiary }
        switch kind {
        case .primary: return CheinColor.primaryText
        case .secondary: return CheinColor.textPrimary
        case .destructive: return CheinColor.destructive
        }
    }

    private var background: Color {
        if dimmed { return CheinColor.surface }
        switch kind {
        case .primary: return CheinColor.primaryFill
        case .secondary: return CheinColor.secondaryFill
        case .destructive: return CheinColor.destructive.opacity(0.16)
        }
    }
}

struct L11GlassIcon: View {
    var systemImage: String
    var label: String
    var action: () -> Void
    @State private var taps = 0

    var body: some View {
        Button {
            taps += 1
            action()
        } label: {
            Image(systemName: systemImage)
                .font(.chein(.body, weight: .semibold))
                .foregroundStyle(CheinColor.textPrimary)
                .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                .background(.ultraThinMaterial, in: Circle())
                .l11Glass()
        }
        .buttonStyle(L11PressStyle(scale: 0.9))
        .accessibilityLabel(label)
        .cheinHaptic(.light, trigger: taps)
    }
}

struct L11Radio: View {
    var isOn: Bool

    var body: some View {
        ZStack {
            Circle()
                .fill(isOn ? CheinColor.success : Color.clear)
                .overlay {
                    Circle().strokeBorder(isOn ? CheinColor.success : CheinColor.textTertiary, lineWidth: 1.5)
                }
                .frame(width: CheinRadius.card, height: CheinRadius.card)
            if isOn {
                Image(systemName: "checkmark")
                    .font(.chein(.caption, weight: .bold))
                    .foregroundStyle(CheinColor.primaryText)
            }
        }
        .frame(width: CheinHit.minimum, height: CheinHit.minimum)
        .contentShape(Rectangle())
        .accessibilityAddTraits(isOn ? .isSelected : .isButton)
    }
}

struct L11Badge: View {
    var text: String
    var tone: Color
    var fill: Color = CheinColor.secondaryFill

    var body: some View {
        Text(text)
            .font(.chein(.caption, weight: .semibold))
            .foregroundStyle(tone)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, CheinRadius.s)
            .padding(.vertical, CheinRadius.xs)
            .background(fill, in: Capsule())
    }
}

struct L11Avatar: View {
    var name: String
    var index: Int

    var body: some View {
        Text(String(name.prefix(1)))
            .font(.chein(.body, weight: .bold))
            .foregroundStyle(CheinColor.textPrimary)
            .frame(width: CheinHit.minimum, height: CheinHit.minimum)
            .background(Self.tone(index), in: Circle())
    }

    static func tone(_ index: Int) -> Color {
        let tones = [
            CheinColor.accent, CheinColor.warning, CheinColor.success,
            CheinColor.destructive, CheinColor.sealInk, CheinColor.textSecondary
        ]
        return tones[index % tones.count]
    }
}

struct L11Status: View {
    var outlined = false
    var systemImage: String
    var title: String
    var detail: String?
    var actionTitle: String?
    var busy: Bool = false
    var action: (() -> Void)?

    var body: some View {
        VStack(spacing: CheinSpace.side) {
            ZStack {
                Circle().fill(CheinColor.secondaryFill)
                Image(systemName: systemImage)
                    .font(.chein(.title3))
                    .foregroundStyle(outlined ? CheinColor.textPrimary.opacity(0.85) : CheinColor.textSecondary)
            }
            .frame(width: CheinSpace.rowHeight, height: CheinSpace.rowHeight)
            Text(title)
                .font(.chein(.title3, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            if let detail {
                Text(detail)
                    .font(.chein(outlined ? .subhead : .body))
                    .foregroundStyle(outlined ? CheinColor.textPrimary.opacity(0.85) : CheinColor.textSecondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if let actionTitle, let action {
                L11Pill(title: actionTitle, busy: busy, fills: !outlined, action: action)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(outlined ? CheinSpace.sectionTop : CheinSpace.side)
        .overlay {
            if outlined {
                CheinRadius.continuous(CheinRadius.card).strokeBorder(CheinColor.secondaryFill)
            }
        }
        .padding(.horizontal, outlined ? CheinSpace.side : 0)
        .padding(.top, outlined ? 4 : CheinSpace.sectionTop)
    }
}

struct L11Skeleton: View {
    enum Kind { case detail, list }
    var kind: Kind = .detail
    @Environment(\.cheinLang) private var lang

    var body: some View {
        Group {
            if kind == .list { list } else { detail }
        }
        .accessibilityLabel(L11TextPair(zh: "正在加载", en: "Loading").text(lang))
    }

    private var detail: some View {
        VStack(alignment: .leading, spacing: 0) {
            Rectangle()
                .fill(CheinColor.surface)
                .frame(height: CheinSpace.rowHeight * 4 + CheinRadius.s)
            VStack(alignment: .leading, spacing: CheinRadius.s) {
                bar(fraction: 0.7, height: CheinRadius.l)
                bar(fraction: 0.5, height: CheinSpace.side)
                bar(fraction: 1, height: CheinSpace.rowHeight + CheinSpace.fieldHeight)
                bar(fraction: 1, height: CheinSpace.rowHeight + CheinSpace.fieldHeight)
            }
            .padding(CheinSpace.side)
            .padding(.top, CheinSpace.side)
        }
    }

    private var list: some View {
        VStack(spacing: CheinRadius.s) {
            ForEach(0..<5, id: \.self) { _ in
                HStack(alignment: .center, spacing: CheinRadius.s) {
                    CheinRadius.continuous(CheinRadius.s)
                        .fill(CheinColor.surface)
                        .frame(width: CheinHit.minimum * 2 + CheinSpace.titleToContent, height: CheinSpace.rowHeight + CheinRadius.xs)
                    VStack(alignment: .leading, spacing: CheinRadius.s) {
                        bar(fraction: 0.8, height: CheinSpace.side)
                        bar(fraction: 0.55, height: CheinRadius.s)
                    }
                }
                .padding(.horizontal, CheinSpace.side)
            }
        }
        .padding(.vertical, CheinSpace.side)
    }

    private func bar(fraction: CGFloat, height: CGFloat) -> some View {
        GeometryReader { proxy in
            CheinRadius.continuous(CheinRadius.s)
                .fill(CheinColor.surface)
                .frame(width: proxy.size.width * fraction, height: height, alignment: .leading)
        }
        .frame(height: height)
    }
}

struct L11Note: View {
    var title: String
    var detail: String?
    var tone: Color = CheinColor.destructive
    var actionTitle: String?
    var action: (() -> Void)?

    var body: some View {
        HStack(alignment: .center, spacing: CheinRadius.s) {
            Image(systemName: "info.circle")
                .font(.chein(.body))
                .foregroundStyle(tone)
            VStack(alignment: .leading, spacing: CheinRadius.xs) {
                Text(title)
                    .font(.chein(.footnote, weight: .semibold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                if let detail {
                    Text(detail)
                        .font(.chein(.footnote))
                        .foregroundStyle(CheinColor.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            Spacer(minLength: CheinRadius.xs)
            if let actionTitle, let action {
                Button(action: action) {
                    Text(actionTitle)
                        .font(.chein(.footnote, weight: .semibold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .frame(minHeight: CheinHit.minimum)
                }
                .buttonStyle(L11PressStyle())
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.vertical, CheinRadius.s)
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
    }
}

struct L11ToastBanner: View {
    var text: String

    var body: some View {
        Text(text)
            .font(.chein(.footnote, weight: .semibold))
            .foregroundStyle(CheinColor.textPrimary)
            .fixedSize(horizontal: false, vertical: true)
            .multilineTextAlignment(.center)
            .padding(.horizontal, CheinSpace.side)
            .padding(.vertical, CheinRadius.s)
            .frame(minHeight: CheinHit.minimum)
            .background(CheinColor.surface, in: Capsule())
            .padding(.horizontal, CheinSpace.side)
            .padding(.bottom, CheinSpace.side)
    }
}

struct L11Prompt: View {
    var store: L11Store
    var dialog: L11Dialog
    @Environment(\.cheinLang) private var lang
    @State private var shown = false
    @State private var drag: CGFloat = 0
    @State private var cardHeight: CGFloat = 1
    @State private var closing = false
    @State private var closeTask: Task<Void, Never>?

    private var isSheet: Bool {
        switch dialog {
        case .address, .more: true
        default: false
        }
    }

    var body: some View {
        ZStack {
            CheinColor.ground
                .opacity(scrim)
                .ignoresSafeArea()
                .onTapGesture { close(motion: isSheet ? CheinMotion.sheet : CheinMotion.pop) }
            if isSheet {
                VStack {
                    Spacer(minLength: 0)
                    card
                        .scaleEffect(shown ? 1 : 0.6, anchor: .bottom)
                        .offset(y: menuOffset)
                        .padding(.horizontal, CheinRadius.s)
                        .padding(.bottom, CheinRadius.s)
                        .background {
                            GeometryReader { proxy in
                                Color.clear
                                    .onAppear { cardHeight = max(proxy.size.height, 1) }
                                    .onChange(of: proxy.size.height) { _, next in
                                        cardHeight = max(next, 1)
                                    }
                            }
                        }
                }
            } else {
                card
                    .scaleEffect(shown ? 1 : 0.6)
                    .opacity(shown ? 1 : 0)
                    .padding(.horizontal, CheinSpace.side)
            }
        }
        .onAppear {
            withAnimation(CheinMotion.pop) { shown = true }
        }
    }

    private var scrim: Double {
        let base = shown ? 0.72 : 0
        guard isSheet else { return base }
        let progress = min(1, max(0, drag) / max(cardHeight, 1))
        return base * (1 - progress)
    }

    private var menuOffset: CGFloat {
        let resting: CGFloat = shown ? 0 : cardHeight + CheinSpace.sectionTop
        if drag >= 0 { return resting + drag }
        let up = -drag
        return resting - (up / (1 + up / 180))
    }

    private var menuDrag: some Gesture {
        DragGesture(minimumDistance: 8, coordinateSpace: .global)
            .onChanged { value in
                closeTask?.cancel()
                closeTask = nil
                closing = false
                var transaction = Transaction()
                transaction.disablesAnimations = true
                withTransaction(transaction) {
                    shown = true
                    drag = value.translation.height
                }
            }
            .onEnded { value in
                let travel = max(cardHeight, 1)
                let projected = value.predictedEndTranslation.height
                let velocity = value.velocity.height
                if projected > travel * 0.5 || drag > travel * 0.5 {
                    let motion = velocity == 0 ? CheinMotion.sheet : L11Feel.spring(response: 0.33, dampingFraction: 1, velocity: velocity)
                    close(motion: motion)
                } else {
                    let motion = velocity == 0 ? CheinMotion.sheet : L11Feel.spring(response: 0.33, dampingFraction: 1, velocity: velocity)
                    withAnimation(motion) { drag = 0 }
                }
            }
    }

    @ViewBuilder
    private var titleLabel: some View {
        let text = Text(title)
            .font(.chein(.title3, weight: .bold))
            .foregroundStyle(CheinColor.textPrimary)
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
        if isSheet {
            text
                .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                .contentShape(Rectangle())
                .gesture(menuDrag)
        } else {
            text
        }
    }

    private var card: some View {
        VStack(alignment: .center, spacing: CheinRadius.s) {
            if isSheet {
                Capsule()
                    .fill(CheinColor.textTertiary)
                    .frame(width: CheinSpace.rowHeight - CheinSpace.side, height: CheinRadius.xs / 2)
                    .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                    .contentShape(Rectangle())
                    .gesture(menuDrag)
            }
            if showsWarn {
                Image(systemName: "exclamationmark.triangle")
                    .font(.chein(.title2))
                    .foregroundStyle(CheinColor.warning)
                    .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                    .accessibilityHidden(true)
            }
            if title.isEmpty == false {
                titleLabel
            }
            if message.isEmpty == false {
                Text(message)
                    .font(.chein(.body))
                    .foregroundStyle(CheinColor.textSecondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
            VStack(spacing: CheinRadius.s) {
                ForEach(items) { item in
                    L11PromptButton(title: item.title, role: item.role, action: item.action)
                }
            }
        }
        .padding(CheinSpace.side)
        .frame(maxWidth: .infinity)
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.sheet))
    }

    private var showsWarn: Bool {
        switch dialog {
        case .ownerConfirm, .deleteParticipant: true
        default: false
        }
    }

    private var title: String {
        switch dialog {
        case .ticketFull: t("本票种已满", "This ticket type is full")
        case .ownerConfirm: t("确认取消这场活动？", "Cancel this event?")
        case .ownerDone: t("活动已取消", "Event canceled")
        case .deleteParticipant: t("删除这位参与人？", "Remove this attendee?")
        case .reward(let index):
            index == 0
                ? t("🥇 参与纪念徽章", "🥇 Participation badge")
                : t("✨ 80 成长值", "✨ 80 XP")
        case .address: store.activity.address.text(lang)
        case .more: ""
        default: ""
        }
    }

    private var message: String {
        switch dialog {
        case .ticketFull:
            t("加入后按先到先得顺序候补；名额保留有时限。", "Waitlist is first come, first served after joining. Spots are held for a limited time.")
        case .ownerConfirm:
            t("未核销报名将全额退款并下架，不可撤销。", "Unredeemed sign-ups will be fully refunded and taken down. This can't be undone.")
        case .ownerDone:
            t("已全额退款给所有已报名用户", "Fully refunded to all registered users")
        case .deleteParticipant:
            t("删除后不影响已完成的报名。", "Deleting won't affect completed sign-ups.")
        case .reward(let index):
            index == 0
                ? t("完成任意 1 项任务后自动发放到你的账户", "Credited to your account automatically once you complete any 1 task")
                : t("完成全部任务后自动发放到你的账户", "Credited to your account automatically once you complete all tasks")
        default:
            ""
        }
    }

    private var items: [L11PromptItem] {
        switch dialog {
        case .ticketFull:
            return [
                L11PromptItem(title: t("去候补", "Join waitlist"), role: .primary) { store.joinWaitlistFromActivity() },
                L11PromptItem(title: t("取消", "Cancel"), role: .ghost) { close() }
            ]
        case .ownerConfirm:
            return [
                L11PromptItem(title: t("确认取消", "Confirm cancellation"), role: .danger) { store.confirmOwnerCancel() },
                L11PromptItem(title: t("取消", "Cancel"), role: .ghost) { close() }
            ]
        case .ownerDone:
            return [L11PromptItem(title: t("知道了", "Got it"), role: .primary) { store.finishOwnerCancel() }]
        case .deleteParticipant:
            return [
                L11PromptItem(title: t("删除", "Delete"), role: .danger) { store.deleteEditingParticipant(lang: lang) },
                L11PromptItem(title: t("取消", "Cancel"), role: .ghost) { close() }
            ]
        case .reward:
            return [L11PromptItem(title: t("知道了", "Got it"), role: .primary) { close() }]
        case .address(let full):
            var rows = [
                L11PromptItem(title: t("在地图中打开", "Open in Maps"), role: .plain) {
                    store.dialog = nil
                    store.go(CheinLink.to("roam-map"))
                }
            ]
            if full {
                rows.append(L11PromptItem(title: t("用 Apple 地图导航", "Navigate with Apple Maps"), role: .plain) {
                    store.dialog = nil
                    store.toast(t("正在打开 Apple 地图", "Opening Apple Maps"))
                })
                rows.append(L11PromptItem(title: t("用高德地图导航", "Navigate with Amap"), role: .plain) {
                    store.dialog = nil
                    store.toast(t("正在打开高德地图", "Opening Amap"))
                })
            }
            rows.append(L11PromptItem(title: t("复制地址", "Copy address"), role: .plain) {
                store.dialog = nil
                store.toast(t("地址已复制", "Address copied"))
            })
            rows.append(L11PromptItem(title: t("取消", "Cancel"), role: .ghost) { close() })
            return rows
        case .more:
            return [
                L11PromptItem(title: t("分享活动", "Share event"), role: .plain) { store.openShare() },
                L11PromptItem(title: t("复制活动链接", "Copy event link"), role: .plain) {
                    store.dialog = nil
                    store.toast(t("链接已复制", "Link copied"))
                },
                L11PromptItem(title: t("查看主题路线", "View theme route"), role: .plain) {
                    store.dialog = nil
                    store.go(CheinLink.to("topic-detail"), params: ["id": store.activity.topic])
                },
                L11PromptItem(title: t("举报活动", "Report event"), role: .plainDanger) {
                    store.dialog = nil
                    store.go(CheinLink.to("report"), params: ["type": "activity"])
                },
                L11PromptItem(title: t("取消", "Cancel"), role: .ghost) { close() }
            ]
        default:
            return []
        }
    }

    private func close() {
        close(motion: CheinMotion.pop)
    }

    private func close(motion: Animation) {
        guard closing == false else { return }
        closing = true
        withAnimation(motion) {
            shown = false
            drag = 0
        }
        store.pulse(.selection)
        closeTask?.cancel()
        closeTask = Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(360))
            guard !Task.isCancelled else { return }
            store.dialog = nil
        }
    }

    private func t(_ zh: String, _ en: String) -> String {
        L11TextPair.text(lang, zh: zh, en: en)
    }
}

struct L11PromptItem: Identifiable {
    let id = UUID()
    var title: String
    var role: L11PromptButton.Role
    var action: () -> Void
}

struct L11PromptButton: View {
    enum Role { case primary, danger, plain, plainDanger, ghost }

    var title: String
    var role: Role
    var action: () -> Void
    @State private var taps = 0

    @ViewBuilder var body: some View {
        if role == .primary {
            CheinButton(title, action: action)
        } else {
            Button {
                taps += 1
                action()
            } label: {
                Text(title)
                    .font(.chein(.body, weight: .semibold))
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .foregroundStyle(foreground)
                    .frame(maxWidth: .infinity, minHeight: CheinSpace.cta)
                    .padding(.horizontal, CheinSpace.side)
                    .background(background, in: Capsule())
            }
            .buttonStyle(L11PressStyle())
            .frame(minHeight: CheinHit.minimum)
            .cheinHaptic(haptic, trigger: taps)
        }
    }

    private var foreground: Color {
        switch role {
        case .primary: CheinColor.primaryText
        case .danger, .plainDanger: CheinColor.destructive
        case .plain: CheinColor.textPrimary
        case .ghost: CheinColor.textSecondary
        }
    }

    private var background: Color {
        switch role {
        case .primary, .danger: CheinColor.primaryFill
        case .plain, .plainDanger: CheinColor.secondaryFill
        case .ghost: CheinColor.ground
        }
    }

    private var haptic: CheinHaptic {
        switch role {
        case .primary: .medium
        case .danger, .plainDanger: .light
        case .plain: .light
        case .ghost: .selection
        }
    }
}

enum L11Pages {
    static func title(for id: String) -> CheinCopy {
        switch id {
        case "activity-detail": CheinCopy(zh: "活动详情", en: "Event details")
        case "official-detail": CheinCopy(zh: "官方活动", en: "Official event")
        case "checkout": CheinCopy(zh: "结算", en: "Checkout")
        case "checkout-success": CheinCopy(zh: "支付成功", en: "Payment successful")
        case "participant-pick": CheinCopy(zh: "参与人信息", en: "Attendee info")
        case "friend-profile": CheinCopy(zh: "主页", en: "Profile")
        case "topic-detail": CheinCopy(zh: "主题详情", en: "Theme details")
        case "template-detail": CheinCopy(zh: "玩法", en: "Games")
        case "participation-list": CheinCopy(zh: "我的参与", en: "My participation")
        case "participation-detail": CheinCopy(zh: "参与详情", en: "Participation details")
        case "order-detail": CheinCopy(zh: "订单详情", en: "Order details")
        case "ticket-wallet": CheinCopy(zh: "票夹", en: "Tickets")
        case "ticket-detail": CheinCopy(zh: "入场码", en: "Entry code")
        case "coupon-wallet": CheinCopy(zh: "优惠券", en: "Coupon")
        case "report": CheinCopy(zh: "举报", en: "Report")
        case "roam-map": CheinCopy(zh: "城市地图", en: "City map")
        case "activity-list": CheinCopy(zh: "官方活动", en: "Official event")
        case "merchant-intro": CheinCopy(zh: "成为商家", en: "Partner with Chein")
        case "team-create": CheinCopy(zh: "发起组队", en: "Start a team")
        case "club-detail": CheinCopy(zh: "俱乐部", en: "Club")
        case "home": CheinCopy(zh: "首页", en: "Home")
        case "roam": CheinCopy(zh: "漫游", en: "Roam")
        default: CheinCopy(zh: id, en: id)
        }
    }
}

struct L11ShareSheet: View {
    var store: L11Store
    @Environment(\.cheinLang) private var lang

    var body: some View {
        L11Scroll {
            VStack(alignment: .leading, spacing: CheinSpace.side) {
                HStack(alignment: .center) {
                    Text(t("分享", "Share"))
                        .font(.chein(.title3, weight: .bold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: CheinRadius.s)
                    CheinGlassClose { store.sheet = nil }
                }
                .l11SheetHeader()
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: CheinSpace.side) {
                        target("bubble.left", "微信好友", "WeChat friends", "已发送给微信好友", "Sent to WeChat friend")
                        target("sparkle", "朋友圈", "Moments", "已分享到朋友圈", "Shared to Moments")
                        target("link", "复制链接", "Copy link", "已复制链接", "Link copied")
                        target("camera", "生成海报", "Create poster", "海报已生成，长按可保存", "Poster created. Long-press to save")
                        target("arrow.down", "保存图片", "Save image", "已保存到相册", "Saved to Photos")
                    }
                }
            }
            .padding(CheinSpace.side)
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
    }

    private func target(_ symbol: String, _ zh: String, _ en: String, _ toastZh: String, _ toastEn: String) -> some View {
        Button {
            store.sheet = nil
            store.toast(t(toastZh, toastEn))
        } label: {
            VStack(spacing: CheinRadius.s) {
                Image(systemName: symbol)
                    .font(.chein(.title3))
                    .foregroundStyle(CheinColor.textPrimary)
                    .frame(width: CheinSpace.rowHeight, height: CheinSpace.rowHeight)
                    .background(.ultraThinMaterial, in: CheinRadius.continuous(CheinRadius.m))
                    .l11Glass()
                Text(t(zh, en))
                    .font(.chein(.caption))
                    .foregroundStyle(CheinColor.textSecondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(minWidth: CheinSpace.rowHeight + CheinSpace.side, minHeight: CheinHit.minimum)
        }
        .buttonStyle(L11PressStyle(scale: 0.9))
    }

    private func t(_ zh: String, _ en: String) -> String {
        L11TextPair.text(lang, zh: zh, en: en)
    }
}

extension ToolbarContent {
    /// The trailing icons are separate glass circles in the prototype; iOS 26 would otherwise wrap
    /// the whole item in one shared glass capsule.
    @ToolbarContentBuilder
    func l11OwnGlass() -> some ToolbarContent {
        if #available(iOS 26.0, *) {
            self.sharedBackgroundVisibility(.hidden)
        } else {
            self
        }
    }
}

extension View {
    /// Pages whose hero picture runs under a clear nav bar (prototype `nav.clear`): iOS 26 otherwise
    /// blurs and darkens the top scroll edge, which drew a hard band across the top of the hero.
    @ViewBuilder
    func l11ClearTopEdge(_ active: Bool = true) -> some View {
        if #available(iOS 26.0, *) {
            self.scrollEdgeEffectHidden(active, for: .top)
        } else {
            self
        }
    }
}
