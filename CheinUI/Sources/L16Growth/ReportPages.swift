import SwiftUI
import CheinDesign
import CheinAssets
import CheinRoute

struct L16HitButton<Label: View>: View {
    private let haptic: CheinHaptic
    private let action: () -> Void
    private let label: () -> Label
    @State private var taps = 0

    init(haptic: CheinHaptic = .selection, action: @escaping () -> Void, @ViewBuilder label: @escaping () -> Label) {
        self.haptic = haptic
        self.action = action
        self.label = label
    }

    var body: some View {
        Button(action: {
            taps += 1
            action()
        }, label: label)
        .buttonStyle(L16Press())
        .cheinHaptic(haptic, trigger: taps)
    }
}

/// Sheet title matches prototype `h4`: centered, no close button. The grabber and this title drag the sheet.
struct L16HeadedSheet<Content: View>: View {
    @Environment(\.cheinLang) private var lang
    let title: CheinCopy
    @ViewBuilder var content: () -> Content

    var body: some View {
        VStack(alignment: .leading, spacing: CheinSpace.side) {
            Text(title.text(lang))
                .font(.chein(.title3, weight: .semibold))
                .foregroundStyle(CheinColor.textPrimary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                .contentShape(Rectangle())
                .l16HeaderDrag()
                .padding(.top, CheinRadius.s)
            ScrollView {
                VStack(alignment: .leading, spacing: CheinSpace.side) {
                    content()
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.bottom, CheinSpace.sectionTop)
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }
}

@MainActor
final class L16SheetMotion: ObservableObject {
    @Published var offset: CGFloat = 0
    @Published var dragging = false
    @Published var releaseID = 0
    @Published var snapTick = 0
    var releaseValue: CGFloat = 0
    var releaseVelocity: CGFloat = 0
    var releaseCrossed = false
    var travel: CGFloat = 1
    var screen: CGFloat = 1
    private var origin: CGFloat = 0
    private var snapArmed = false

    func follow(_ value: DragGesture.Value) {
        if !dragging {
            dragging = true
            origin = offset
        }
        offset = origin + value.translation.height
        let span = travel > 1 ? travel : screen * 0.5
        let inZone = offset > span * 0.45
        if inZone, snapArmed == false {
            snapArmed = true
            snapTick += 1
        } else if inZone == false {
            snapArmed = false
        }
    }

    func release(_ value: DragGesture.Value) {
        guard dragging else { return }
        dragging = false
        releaseValue = origin + value.predictedEndTranslation.height
        releaseVelocity = value.velocity.height
        releaseCrossed = snapArmed
        snapArmed = false
        releaseID += 1
    }
}

private struct L16SheetMotionKey: EnvironmentKey {
    static let defaultValue: L16SheetMotion? = nil
}

extension EnvironmentValues {
    var l16SheetMotion: L16SheetMotion? {
        get { self[L16SheetMotionKey.self] }
        set { self[L16SheetMotionKey.self] = newValue }
    }
}

private struct L16HeaderDrag: ViewModifier {
    @Environment(\.l16SheetMotion) private var motion

    @ViewBuilder
    func body(content: Content) -> some View {
        if let motion {
            content.gesture(
                DragGesture(minimumDistance: 1)
                    .onChanged { motion.follow($0) }
                    .onEnded { motion.release($0) }
            )
        } else {
            content
        }
    }
}

private struct L16WidthKey: PreferenceKey {
    static var defaultValue: CGFloat = 1
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) { value = nextValue() }
}

/// A row or tile settles in the way `member-in` does.
private struct L16Settle: ViewModifier {
    @State private var on = false

    func body(content: Content) -> some View {
        content
            .opacity(on ? 1 : 0)
            .offset(y: on ? 0 : CheinRadius.xs)
            .scaleEffect(on ? 1 : 0.98)
            .animation(CheinMotion.push, value: on)
            .onAppear { on = true }
    }
}

/// Edge swipe follows the finger, then finishes or cancels with the swipe-back springs.
private struct L16EdgeBack: ViewModifier {
    @EnvironmentObject private var bus: L16Bus
    var enabled: Bool
    @State private var drag: CGFloat = 0
    @State private var dragOrigin: CGFloat = 0
    @State private var tracking = false
    @State private var width: CGFloat = 1
    @State private var finishPulse = 0
    @State private var cancelPulse = 0
    @State private var snapArmed = false
    @State private var crossed = false
    @State private var resetTask: Task<Void, Never>?

    func body(content: Content) -> some View {
        content
            .offset(x: drag)
            .background {
                GeometryReader { proxy in
                    Color.clear.preference(key: L16WidthKey.self, value: max(proxy.size.width, 1))
                }
            }
            .onPreferenceChange(L16WidthKey.self) { width = max($0, 1) }
            .simultaneousGesture(edge)
            .preference(key: CheinInnerNavigation.self, value: enabled)
            .cheinHaptic(.light, trigger: finishPulse)
            .cheinHaptic(.selection, trigger: cancelPulse)
    }

    private var edge: some Gesture {
        DragGesture(minimumDistance: CheinRadius.xs, coordinateSpace: .local)
            .onChanged { value in
                guard enabled else { return }
                if !tracking {
                    guard value.startLocation.x < CheinSpace.titleToContent else { return }
                    guard value.translation.width > CheinRadius.xs else { return }
                    guard abs(value.translation.width) > abs(value.translation.height) else { return }
                    tracking = true
                    dragOrigin = drag
                    resetTask?.cancel()
                }
                let raw = dragOrigin + value.translation.width
                var transaction = Transaction()
                transaction.disablesAnimations = true
                withTransaction(transaction) {
                    drag = raw < 0 ? raw / 3 : raw
                }
                let inZone = raw > width * 0.5
                if inZone, snapArmed == false {
                    snapArmed = true
                    crossed = true
                    finishPulse += 1
                } else if inZone == false {
                    snapArmed = false
                }
            }
            .onEnded { value in
                guard tracking else { return }
                tracking = false
                let projected = dragOrigin + value.predictedEndTranslation.width
                let velocity = value.velocity.width
                if projected > width * 0.5 {
                    if crossed == false { finishPulse += 1 }
                    crossed = false
                    snapArmed = false
                    let motion = velocity == 0 ? CheinMotion.swipeBackFinish : L16Feel.spring(response: 0.32, dampingFraction: 1, velocity: velocity)
                    withAnimation(motion) { drag = width }
                    // Pop while the page is still sliding out, so it never snaps back on screen before leaving.
                    bus.pop()
                    resetTask = Task { @MainActor in
                        try? await Task.sleep(nanoseconds: 720_000_000)
                        guard Task.isCancelled == false else { return }
                        drag = 0
                    }
                } else {
                    if crossed == false { cancelPulse += 1 }
                    crossed = false
                    snapArmed = false
                    let motion = velocity == 0 ? CheinMotion.swipeBackCancel : L16Feel.spring(response: 0.36, dampingFraction: 0.84, velocity: velocity)
                    withAnimation(motion) { drag = 0 }
                }
            }
    }
}

extension View {
    func l16Settle() -> some View { modifier(L16Settle()) }
    func l16EdgeBack(enabled: Bool = true) -> some View { modifier(L16EdgeBack(enabled: enabled)) }
    func l16HeaderDrag() -> some View { modifier(L16HeaderDrag()) }
}

/// Bottom sheet. Present and dismiss with `CheinMotion.sheet` (a menu uses `CheinMotion.pop`).
/// The grabber and header follow the finger. Past about half the sheet height it dismisses; otherwise it snaps back.
/// The scrim fades with the drag. A sheet under another scales to 0.92. Glass fades in with `CheinMotion.glass`.
struct L16MotionSheet<Content: View>: View {
    var full: Bool = false
    var recessed: Bool = false
    var menu: Bool = false
    var dismissSignal: Int = 0
    var onDismiss: () -> Void
    @ViewBuilder var content: () -> Content

    @EnvironmentObject private var covers: L16Covers
    @State private var counted = false
    @StateObject private var motion = L16SheetMotion()
    @State private var presented = false
    @State private var popped = false
    @State private var glassOn = false
    @State private var closed = false
    @State private var dismissTask: Task<Void, Never>?

    private var curve: Animation { menu ? CheinMotion.pop : CheinMotion.sheet }

    var body: some View {
        GeometryReader { geo in
            let screen = max(geo.size.height, 1)
            let y = presented ? rubber(motion.offset) : screen
            let limit = motion.travel > 1 ? motion.travel : screen * 0.5
            let scrim = presented ? max(0, 1 - max(0, y) / max(limit, 1)) : 0
            ZStack(alignment: .bottom) {
                if !recessed {
                    Color.black.opacity((menu ? 0.72 : 0.45) * scrim)
                        .ignoresSafeArea()
                        .contentShape(Rectangle())
                        .onTapGesture { dismiss() }
                }
                VStack(spacing: 0) {
                    Spacer(minLength: 0)
                    card(height: full ? max(screen - CheinSpace.sectionTop - CheinSpace.side, 1) : screen * 0.62)
                        .padding(.horizontal, full ? 0 : CheinRadius.xs)
                        .padding(.bottom, full ? 0 : CheinRadius.xs)
                        .scaleEffect(recessed ? 0.92 : (menu && !popped ? 0.6 : 1), anchor: .bottom)
                        .opacity(menu && !popped ? 0 : 1)
                        .brightness(recessed ? -0.2 : 0)
                        .offset(y: y + (recessed ? CheinRadius.xs : 0))
                        .allowsHitTesting(!recessed)
                }
            }
            .animation(motion.dragging ? nil : curve, value: presented)
            .animation(motion.dragging ? nil : curve, value: motion.offset)
            .animation(motion.dragging ? nil : curve, value: popped)
            .animation(CheinMotion.sheet, value: recessed)
            .onAppear {
                motion.screen = screen
                withAnimation(curve) {
                    presented = true
                    popped = true
                }
                withAnimation(CheinMotion.glass) { glassOn = true }
            }
            .onChange(of: geo.size.height) { _, height in
                motion.screen = max(height, 1)
            }
        }
        .ignoresSafeArea(edges: .bottom)
        .cheinHaptic(.light, trigger: motion.snapTick)
        // Each mounted layer blocks page swipes until its exit animation finishes.
        .onAppear {
            guard !counted else { return }
            covers.depth += 1
            counted = true
        }
        .onDisappear {
            guard counted else { return }
            covers.depth = max(0, covers.depth - 1)
            counted = false
        }
        .onChange(of: motion.dragging) { _, isDragging in
            guard isDragging else { return }
            dismissTask?.cancel()
            if closed {
                closed = false
                var transaction = Transaction()
                transaction.disablesAnimations = true
                withTransaction(transaction) {
                    presented = true
                    popped = true
                }
            }
        }
        .onChange(of: motion.releaseID) { _, _ in
            let projected = motion.releaseValue
            let velocity = motion.releaseVelocity
            let travel = motion.travel > 1 ? motion.travel : motion.screen * 0.5
            if projected > travel * 0.45 {
                dismiss(tick: !motion.releaseCrossed, velocity: velocity)
            } else {
                let animation = velocity == 0 ? curve : L16Feel.spring(response: menu ? 0.36 : 0.33, dampingFraction: menu ? 0.78 : 1, velocity: velocity)
                withAnimation(animation) { motion.offset = 0 }
            }
        }
        .onChange(of: dismissSignal) { _, signal in
            guard signal > 0 else { return }
            dismiss()
        }
    }

    private func card(height: CGFloat) -> some View {
        VStack(spacing: 0) {
            Capsule()
                .fill(CheinColor.textPrimary.opacity(0.3))
                .frame(width: CheinSpace.hit, height: CheinRadius.xs / 2)
                .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                .contentShape(Rectangle())
                .l16HeaderDrag()
            content()
        }
        .frame(maxWidth: .infinity, maxHeight: height, alignment: .top)
        .frame(height: menu ? nil : height, alignment: .top)
        .background {
            ZStack {
                CheinColor.surface.opacity(0.66)
                Rectangle().fill(.ultraThinMaterial).opacity(glassOn ? 1 : 0)
            }
            .ignoresSafeArea(edges: .bottom)
        }
        .clipShape(CheinRadius.continuous(CheinRadius.sheet))
        .background {
            GeometryReader { proxy in
                Color.clear
                    .onAppear { motion.travel = proxy.size.height }
                    .onChange(of: proxy.size.height) { _, height in motion.travel = height }
            }
        }
        .environment(\.l16SheetMotion, motion)
    }

    private func rubber(_ raw: CGFloat) -> CGFloat {
        guard raw < 0 else { return raw }
        return -CGFloat(pow(Double(-raw), 0.7))
    }

    private func dismiss(tick: Bool = true, velocity: CGFloat = 0) {
        guard !closed else { return }
        dismissTask?.cancel()
        closed = true
        if tick { motion.snapTick += 1 }
        let animation = velocity == 0 ? curve : L16Feel.spring(response: menu ? 0.36 : 0.33, dampingFraction: menu ? 0.78 : 1, velocity: velocity)
        withAnimation(animation) {
            presented = false
            popped = false
            motion.offset = 0
        }
        let wait: UInt64 = menu ? 360_000_000 : 330_000_000
        dismissTask = Task { @MainActor in
            try? await Task.sleep(nanoseconds: wait)
            guard Task.isCancelled == false else { return }
            onDismiss()
        }
    }
}

/// Centered dialog. Opens and closes with `CheinMotion.pop`.
struct L16MotionDialog: View {
    @Environment(\.cheinLang) private var lang
    let title: CheinCopy
    let message: CheinCopy
    let confirm: CheinCopy
    var destructive = false
    var onConfirm: () -> Void
    var onDismiss: () -> Void
    @State private var on = false
    @State private var closed = false
    @State private var taps = 0

    var body: some View {
        ZStack {
            Color.black.opacity(on ? 0.72 : 0)
                .ignoresSafeArea()
                .contentShape(Rectangle())
                .onTapGesture { close() }
            VStack(alignment: .leading, spacing: CheinSpace.side) {
                if destructive {
                    Image(systemName: "exclamationmark.triangle")
                        .font(.chein(.title2))
                        .foregroundStyle(CheinColor.warning)
                        .frame(maxWidth: .infinity)
                }
                Text(title.text(lang))
                    .font(.chein(.title3, weight: .bold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity)
                Text(message.text(lang))
                    .font(.chein(.body))
                    .foregroundStyle(CheinColor.textSecondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity)
                if destructive {
                    Button {
                        taps += 1
                        onConfirm()
                        close()
                    } label: {
                        Text(confirm.text(lang))
                            .font(.chein(.body, weight: .semibold))
                            .foregroundStyle(CheinColor.textPrimary)
                            .frame(maxWidth: .infinity, minHeight: CheinSpace.cta)
                            .background(CheinColor.destructive, in: Capsule())
                    }
                    .buttonStyle(L16Press())
                    .cheinHaptic(.light, trigger: taps)
                } else {
                    CheinButton(confirm.text(lang)) {
                        onConfirm()
                        close()
                    }
                }
                CheinButton(CheinCopy(zh: "取消", en: "Cancel").text(lang), kind: .secondary) { close() }
            }
            .padding(CheinSpace.side)
            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.sheet))
            .padding(CheinSpace.side)
            .scaleEffect(on ? 1 : 1.08)
            .opacity(on ? 1 : 0)
        }
        .animation(CheinMotion.pop, value: on)
        .onAppear { withAnimation(CheinMotion.pop) { on = true } }
    }

    private func close() {
        guard !closed else { return }
        closed = true
        withAnimation(CheinMotion.pop) { on = false }
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 360_000_000)
            onDismiss()
        }
    }
}

/// Share sheet rows from the prototype share surface.
struct L16ShareCover: View {
    @Environment(\.cheinLang) private var lang
    @EnvironmentObject private var bus: L16Bus
    var onPick: () -> Void

    private let items: [(CheinCopy, String, CheinCopy)] = [
        (CheinCopy(zh: "微信好友", en: "WeChat friends"), "bubble.left", CheinCopy(zh: "已发送给微信好友", en: "Sent to a WeChat friend")),
        (CheinCopy(zh: "朋友圈", en: "Moments"), "sparkles", CheinCopy(zh: "已分享到朋友圈", en: "Shared to Moments")),
        (CheinCopy(zh: "复制链接", en: "Copy link"), "link", CheinCopy(zh: "已复制链接", en: "Link copied")),
        (CheinCopy(zh: "生成海报", en: "Create poster"), "photo", CheinCopy(zh: "海报已生成，长按可保存", en: "Poster is ready. Touch and hold to save it.")),
        (CheinCopy(zh: "保存图片", en: "Save image"), "square.and.arrow.down", CheinCopy(zh: "已保存到相册", en: "Saved to Photos")),
    ]

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(alignment: .top, spacing: CheinSpace.side) {
                ForEach(items.indices, id: \.self) { i in
                    let item = items[i]
                    Button {
                        onPick()
                        bus.say(item.2, lang: lang)
                    } label: {
                        VStack(spacing: CheinRadius.xs) {
                            Image(systemName: item.1)
                                .font(.chein(.title3))
                                .foregroundStyle(CheinColor.textPrimary)
                                .frame(width: CheinSpace.rowHeight, height: CheinSpace.rowHeight)
                                .background(.ultraThinMaterial, in: Circle())
                            Text(item.0.text(lang))
                                .font(.chein(.caption))
                                .foregroundStyle(CheinColor.textSecondary)
                                .multilineTextAlignment(.center)
                                .fixedSize(horizontal: false, vertical: true)
                                .frame(width: CheinSpace.rowHeight + CheinSpace.titleToContent)
                        }
                        .frame(minHeight: CheinHit.minimum)
                    }
                    .buttonStyle(L16Press())
                }
            }
        }
    }
}

// MARK: - Report flow kit (prototype member-res, state-box, sk, chip, member-tl, member-tile, undo-toast)

fileprivate enum L16RepKind {
    case ok, bad, wait
}

/// Small spinning ring, the prototype `member-spin` / `.btn.busy::after`.
fileprivate struct L16RepRing: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let tint: Color
    let size: CGFloat

    init(tint: Color, size: CGFloat) {
        self.tint = tint
        self.size = size
    }

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30.0, paused: reduceMotion)) { context in
            let turn = context.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 0.8) / 0.8
            Circle()
                .trim(from: 0, to: 0.75)
                .stroke(tint, style: StrokeStyle(lineWidth: CheinRadius.xs / 3, lineCap: .round))
                .frame(width: size, height: size)
                .rotationEffect(.degrees(reduceMotion ? 0 : turn * 360))
        }
        .accessibilityLabel(Text("Loading"))
    }
}

/// Full-width (or compact) pill. `busyFor` runs the prototype `data-busy` spinner first, then a success haptic, then the action.
/// `dim` keeps the pill tappable (an early tap says what is missing); `enabled: false` really disables it.
fileprivate struct L16RepPill: View {
    let title: String
    let kind: CheinButton.Kind
    let compact: Bool
    let dim: Bool
    let enabled: Bool
    let busyFor: Double?
    let haptic: CheinHaptic
    let action: () -> Void
    @State private var busy = false
    @State private var taps = 0
    @State private var done = 0

    init(_ title: String, kind: CheinButton.Kind = .primary, compact: Bool = false, dim: Bool = false, enabled: Bool = true, busyFor: Double? = nil, haptic: CheinHaptic = .medium, action: @escaping () -> Void) {
        self.title = title
        self.kind = kind
        self.compact = compact
        self.dim = dim
        self.enabled = enabled
        self.busyFor = busyFor
        self.haptic = haptic
        self.action = action
    }

    var body: some View {
        Button {
            guard !busy else { return }
            if let busyFor {
                withAnimation(CheinMotion.press) { busy = true }
                Task { @MainActor in
                    try? await Task.sleep(nanoseconds: UInt64(busyFor * 1_000_000_000))
                    busy = false
                    done += 1
                    action()
                }
            } else {
                taps += 1
                action()
            }
        } label: {
            ZStack {
                Text(title)
                    .font(.chein(.body, weight: .semibold))
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .opacity(busy ? 0 : 1)
                if busy {
                    L16RepRing(tint: kind == .primary ? CheinColor.primaryText : CheinColor.textPrimary, size: CheinRadius.m + CheinRadius.xs / 4)
                }
            }
            .foregroundStyle(kind == .primary ? CheinColor.primaryText : CheinColor.textPrimary)
            .padding(.horizontal, compact ? CheinSpace.titleToContent : CheinSpace.side)
            .frame(maxWidth: compact ? nil : .infinity, minHeight: compact ? CheinHit.minimum : CheinSpace.cta)
            .background(kind == .primary ? CheinColor.primaryFill : CheinColor.secondaryFill, in: Capsule())
            .contentShape(Capsule())
        }
        .buttonStyle(L16Press())
        .disabled(!enabled || busy)
        .opacity(enabled && !dim ? 1 : 0.38)
        .animation(CheinMotion.glass, value: dim)
        .cheinHaptic(haptic, trigger: taps)
        .cheinHaptic(.success, trigger: done)
        .accessibilityLabel(Text(title))
    }
}

/// Prototype `member-res`: a 64 pt tinted badge that pops in, a bold title, a grey line, then full-width pills.
fileprivate struct L16RepResult<Actions: View>: View {
    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let kind: L16RepKind
    let title: CheinCopy
    let detail: CheinCopy?
    let actions: () -> Actions
    @State private var popped = false
    @State private var landed = 0

    init(kind: L16RepKind, title: CheinCopy, detail: CheinCopy? = nil, @ViewBuilder actions: @escaping () -> Actions) {
        self.kind = kind
        self.title = title
        self.detail = detail
        self.actions = actions
    }

    var body: some View {
        VStack(spacing: CheinSpace.side) {
            VStack(spacing: CheinRadius.xs) {
                badge
                Text(title.text(lang))
                    .font(.chein(.title3, weight: .bold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
                if let detail {
                    Text(detail.text(lang))
                        .font(.chein(.footnote))
                        .foregroundStyle(CheinColor.textSecondary)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .padding(.horizontal, CheinSpace.side + CheinRadius.xs / 2)
            VStack(spacing: CheinRadius.xs) {
                actions()
            }
            .padding(.horizontal, CheinSpace.side)
        }
        .frame(maxWidth: .infinity)
        .padding(.top, CheinRadius.s)
        .cheinHaptic(kind == .ok ? .success : .error, trigger: landed)
        .onAppear {
            withAnimation(reduceMotion ? nil : CheinMotion.pop) { popped = true }
            if kind != .wait { landed += 1 }
        }
    }

    private var tint: Color {
        switch kind {
        case .ok: CheinColor.success.opacity(0.18)
        case .bad: CheinColor.destructive.opacity(0.16)
        case .wait: CheinColor.textPrimary.opacity(0.08)
        }
    }

    private var badge: some View {
        ZStack {
            Circle().fill(tint)
            if kind == .wait {
                L16RepRing(tint: CheinColor.textSecondary, size: CheinSpace.titleToContent + CheinRadius.xs / 2)
            } else {
                Image(systemName: kind == .ok ? "checkmark" : "exclamationmark.triangle")
                    .font(.chein(.title2, weight: .semibold))
                    .foregroundStyle(kind == .ok ? CheinColor.success : CheinColor.destructive)
            }
        }
        .frame(width: CheinSpace.rowHeight, height: CheinSpace.rowHeight)
        .scaleEffect(popped || reduceMotion ? 1 : 0.4)
        .opacity(popped || reduceMotion ? 1 : 0)
        .accessibilityHidden(kind != .wait)
    }
}

extension L16RepResult where Actions == EmptyView {
    init(kind: L16RepKind, title: CheinCopy, detail: CheinCopy? = nil) {
        self.init(kind: kind, title: title, detail: detail) { EmptyView() }
    }
}

/// Prototype `state-box`: hairline card, 56 pt icon well, bold title, grey detail, compact white pill.
fileprivate struct L16RepStateBox: View {
    @Environment(\.cheinLang) private var lang
    let symbol: String
    let title: CheinCopy
    let detail: CheinCopy?
    let actionTitle: CheinCopy?
    let busy: Bool
    let action: (() -> Void)?

    init(symbol: String, title: CheinCopy, detail: CheinCopy? = nil, actionTitle: CheinCopy? = nil, busy: Bool = false, action: (() -> Void)? = nil) {
        self.symbol = symbol
        self.title = title
        self.detail = detail
        self.actionTitle = actionTitle
        self.busy = busy
        self.action = action
    }

    var body: some View {
        L16Arrive(index: 0) {
            VStack(spacing: CheinRadius.s) {
                Image(systemName: symbol)
                    .font(.chein(.title2))
                    .foregroundStyle(CheinColor.textPrimary)
                    .frame(width: CheinSpace.fieldHeight, height: CheinSpace.fieldHeight)
                    .background(CheinColor.secondaryFill, in: Circle())
                    .accessibilityHidden(true)
                Text(title.text(lang))
                    .font(.chein(.title3, weight: .bold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
                if let detail, !detail.text(lang).trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    Text(detail.text(lang))
                        .font(.chein(.subhead))
                        .foregroundStyle(CheinColor.textSecondary)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                }
                if let actionTitle, let action {
                    L16RepPill(actionTitle.text(lang), compact: true, busyFor: busy ? 0.9 : nil, action: action)
                        .padding(.top, CheinRadius.xs)
                }
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, CheinSpace.sectionTop)
            .padding(.horizontal, CheinSpace.side + CheinRadius.xs / 2)
            .overlay {
                CheinRadius.continuous(CheinRadius.card)
                    .stroke(CheinColor.textPrimary.opacity(0.1), lineWidth: 0.5)
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.top, CheinSpace.titleToContent)
        }
    }
}

/// Prototype `.sk`: dim block with a travelling sheen.
fileprivate struct L16RepBlock: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let height: CGFloat
    let width: CGFloat?

    init(height: CGFloat, width: CGFloat? = nil) {
        self.height = height
        self.width = width
    }

    var body: some View {
        CheinRadius.continuous(CheinRadius.s)
            .fill(CheinColor.textPrimary.opacity(0.05))
            .overlay {
                if !reduceMotion {
                    TimelineView(.animation(minimumInterval: 1.0 / 30.0)) { context in
                        let t = context.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 1.2) / 1.2
                        GeometryReader { geo in
                            LinearGradient(
                                colors: [Color.clear, CheinColor.textPrimary.opacity(0.06), Color.clear],
                                startPoint: .leading,
                                endPoint: .trailing
                            )
                            .frame(width: geo.size.width * 0.5)
                            .offset(x: (CGFloat(t) * 1.5 - 0.5) * geo.size.width)
                        }
                    }
                    .clipShape(CheinRadius.continuous(CheinRadius.s))
                }
            }
            .frame(width: width, height: height)
    }
}

/// `ui.skeleton('list')` and `ui.skeleton('cards')`; fades in after 0.3 s like `skIn`.
fileprivate struct L16RepSkeleton: View {
    let cards: Bool
    @State private var shown = false

    init(cards: Bool) {
        self.cards = cards
    }

    var body: some View {
        VStack(alignment: .leading, spacing: CheinRadius.s) {
            if cards {
                ForEach(0..<3, id: \.self) { _ in
                    L16RepBlock(height: CheinSpace.rowHeight * 3 - CheinRadius.xs / 2)
                }
            } else {
                ForEach(0..<5, id: \.self) { _ in
                    HStack(alignment: .center, spacing: CheinRadius.s) {
                        L16RepBlock(height: CheinSpace.rowHeight + CheinRadius.xs, width: CheinSpace.rowHeight * 2 - CheinRadius.s)
                        VStack(alignment: .leading, spacing: CheinRadius.xs) {
                            L16RepBlock(height: CheinSpace.side)
                                .padding(.trailing, CheinSpace.titleToContent)
                            L16RepBlock(height: CheinRadius.s)
                                .padding(.trailing, CheinSpace.rowHeight + CheinSpace.titleToContent)
                        }
                    }
                }
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .opacity(shown ? 1 : 0)
        .onAppear {
            withAnimation(CheinMotion.glass.delay(0.3)) { shown = true }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("Loading"))
    }
}

/// Prototype `.chip` with its green / orange / blue / plain tones.
fileprivate struct L16RepChip: View {
    let text: String
    let tone: L16Tone

    init(text: String, tone: L16Tone) {
        self.text = text
        self.tone = tone
    }

    var body: some View {
        let plain = tone == .secondary
        return Text(text)
            .font(.chein(.caption, weight: .medium))
            .foregroundStyle(plain ? CheinColor.textPrimary : tone.color)
            .lineLimit(1)
            .fixedSize()
            .padding(.horizontal, CheinRadius.xs + CheinRadius.xs / 8)
            .padding(.vertical, CheinRadius.xs / 2)
            .background(plain ? CheinColor.textPrimary.opacity(0.12) : tone.color.opacity(0.16), in: Capsule())
    }
}

/// Row press = background highlight (`.member-row:active`), not a scale.
fileprivate struct L16RepRowPress: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .background(CheinColor.textPrimary.opacity(configuration.isPressed ? 0.05 : 0))
            .animation(CheinMotion.press, value: configuration.isPressed)
    }
}

/// `.member-opt:active`: a slightly stronger highlight for radio rows.
fileprivate struct L16RepOptPress: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .background(CheinColor.textPrimary.opacity(configuration.isPressed ? 0.08 : 0))
            .animation(CheinMotion.press, value: configuration.isPressed)
    }
}

/// Round header buttons (`.ios-ok:active{transform:scale(.88)}`).
fileprivate struct L16RepCirclePress: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.88 : 1)
            .animation(CheinMotion.pop, value: configuration.isPressed)
    }
}

fileprivate struct L16RepHairline: View {
    var body: some View {
        Rectangle()
            .fill(CheinColor.textPrimary.opacity(0.1))
            .frame(height: 0.5)
            .padding(.leading, CheinSpace.side)
            .accessibilityHidden(true)
    }
}

/// `.group` with the prototype 6 pt inner rhythm.
fileprivate struct L16RepGroup<Content: View>: View {
    let content: () -> Content

    init(@ViewBuilder content: @escaping () -> Content) {
        self.content = content
    }

    var body: some View {
        VStack(spacing: 0) { content() }
            .padding(.vertical, CheinRadius.xs * 3 / 4)
            .frame(maxWidth: .infinity)
            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
            .padding(.horizontal, CheinSpace.side)
    }
}

/// Multi-line field. With a label it is the prototype `.field` (label inside, top-left); without, `member-ta`.
fileprivate struct L16RepTextArea: View {
    @Environment(\.cheinLang) private var lang
    let label: CheinCopy?
    let placeholder: String
    @Binding var text: String
    let limit: Int
    let minHeight: CGFloat
    let fill: Color
    let radius: CGFloat
    @FocusState private var focused: Bool

    init(label: CheinCopy? = nil, placeholder: String, text: Binding<String>, limit: Int, minHeight: CGFloat, fill: Color, radius: CGFloat) {
        self.label = label
        self.placeholder = placeholder
        self._text = text
        self.limit = limit
        self.minHeight = minHeight
        self.fill = fill
        self.radius = radius
    }

    var body: some View {
        let top: CGFloat = label == nil ? CheinRadius.xs : CheinSpace.titleToContent
        return ZStack(alignment: .topLeading) {
            if let label {
                (Text(label.text(lang)).foregroundStyle(CheinColor.textTertiary)
                    + Text(" *").foregroundStyle(CheinColor.destructive))
                    .font(.chein(.caption, weight: .medium))
                    .padding(.top, CheinRadius.s)
                    .padding(.leading, CheinSpace.side + CheinRadius.xs / 4)
                    .accessibilityHidden(true)
            }
            if text.isEmpty {
                Text(placeholder)
                    .font(.chein(.body))
                    .foregroundStyle(CheinColor.textTertiary)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, top + CheinRadius.xs)
                    .padding(.horizontal, CheinSpace.side + CheinRadius.xs / 4)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }
            TextEditor(text: $text)
                .font(.chein(.body))
                .foregroundStyle(CheinColor.textPrimary)
                .scrollContentBackground(.hidden)
                .focused($focused)
                .padding(.top, top)
                .padding(.bottom, CheinRadius.xs)
                .padding(.horizontal, CheinRadius.s)
                .frame(minHeight: minHeight)
                .accessibilityLabel(Text(label?.text(lang) ?? placeholder))
        }
        .frame(maxWidth: .infinity, minHeight: minHeight, alignment: .topLeading)
        .background(focused ? CheinColor.textPrimary.opacity(0.11) : fill, in: CheinRadius.continuous(radius))
        .animation(CheinMotion.glass, value: focused)
        .onChange(of: text) { _, newValue in
            if newValue.count > limit {
                text = String(newValue.prefix(limit))
            }
        }
    }
}

/// A picked screenshot tile (`member-tile`) with its ✕.
fileprivate struct L16RepShotTile: View {
    @Environment(\.cheinLang) private var lang
    let number: Int
    let remove: () -> Void

    init(number: Int, remove: @escaping () -> Void) {
        self.number = number
        self.remove = remove
    }

    var body: some View {
        // trust.js rpShot: every picked screenshot is `assets/fe-night.jpg`, object-fit: cover, 12 px corners.
        Color.clear
            .aspectRatio(1, contentMode: .fit)
            .overlay { CheinPicture("fe-night.jpg") }
            .clipShape(CheinRadius.continuous(CheinRadius.s))
            .overlay(alignment: .topTrailing) {
                Button(action: remove) {
                    Image(systemName: "xmark")
                        .font(.chein(.caption, weight: .bold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .frame(width: CheinSpace.titleToContent, height: CheinSpace.titleToContent)
                        .background(CheinColor.primaryText.opacity(0.6), in: Circle())
                        .padding(CheinRadius.xs / 2)
                        .frame(width: CheinHit.minimum, height: CheinHit.minimum, alignment: .topTrailing)
                        .contentShape(Rectangle())
                }
                .buttonStyle(L16Press())
                .accessibilityLabel(Text(CheinCopy(zh: "删除截图", en: "Delete screenshot").text(lang)))
            }
            .accessibilityElement(children: .contain)
            .accessibilityLabel(Text(CheinCopy(zh: "截图 \(number)", en: "Screenshot \(number)").text(lang)))
    }
}

/// Prototype `undo-toast`: label + white 撤销 pill; closes itself after `CheinUndo.window`.
fileprivate struct L16RepUndoBar: View {
    @Environment(\.cheinLang) private var lang
    let text: CheinCopy
    let undo: () -> Void

    init(text: CheinCopy, undo: @escaping () -> Void) {
        self.text = text
        self.undo = undo
    }

    var body: some View {
        HStack(spacing: CheinRadius.s) {
            Text(text.text(lang))
                .font(.chein(.subhead, weight: .medium))
                .foregroundStyle(CheinColor.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
            Button(action: undo) {
                Text(CheinCopy(zh: "撤销", en: "Undo").text(lang))
                    .font(.chein(.footnote, weight: .semibold))
                    .foregroundStyle(CheinColor.primaryText)
                    .padding(.horizontal, CheinRadius.s)
                    .frame(minHeight: CheinHit.minimum - CheinRadius.s)
                    .background(CheinColor.primaryFill, in: Capsule())
                    .frame(minHeight: CheinHit.minimum)
                    .contentShape(Rectangle())
            }
            .buttonStyle(L16Press())
        }
        .padding(.leading, CheinSpace.side + CheinRadius.xs / 2)
        .padding(.trailing, CheinRadius.xs)
        .background(CheinColor.surface.opacity(0.94), in: Capsule())
        .overlay { Capsule().stroke(CheinColor.textPrimary.opacity(0.14), lineWidth: 0.5) }
        .padding(.horizontal, CheinSpace.side)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
        .accessibilityAction(named: Text(CheinCopy(zh: "撤销", en: "Undo").text(lang))) { undo() }
    }
}

/// Prototype tabs `cyt-fill`: equal columns, a 36 pt thumb that springs between tabs.
fileprivate struct L16RepTabs: View {
    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let titles: [CheinCopy]
    @Binding var index: Int
    @Namespace private var thumb
    @State private var taps = 0

    init(titles: [CheinCopy], index: Binding<Int>) {
        self.titles = titles
        self._index = index
    }

    var body: some View {
        HStack(alignment: .bottom, spacing: 0) {
            ForEach(titles.indices, id: \.self) { i in
                Button {
                    guard index != i else { return }
                    taps += 1
                    withAnimation(reduceMotion ? nil : CheinMotion.pop) { index = i }
                } label: {
                    Text(titles[i].text(lang))
                        .font(.chein(.subhead, weight: index == i ? .bold : .semibold))
                        .foregroundStyle(index == i ? CheinColor.textPrimary : CheinColor.textTertiary)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.horizontal, CheinRadius.xs / 4)
                        .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                        .overlay(alignment: .bottom) {
                            if index == i {
                                Capsule()
                                    .fill(CheinColor.textPrimary)
                                    .frame(width: CheinSpace.titleToContent + CheinRadius.s, height: CheinRadius.xs * 3 / 8)
                                    .matchedGeometryEffect(id: "thumb", in: thumb)
                            }
                        }
                        .contentShape(Rectangle())
                }
                .buttonStyle(L16Press())
                .accessibilityAddTraits(index == i ? [.isSelected, .isButton] : .isButton)
            }
        }
        .overlay(alignment: .bottom) {
            Rectangle()
                .fill(CheinColor.textPrimary.opacity(0.08))
                .frame(height: 1)
        }
        .cheinHaptic(.selection, trigger: taps)
    }
}

/// Prototype `member-tl`: dots joined by a rail; the current node is blue with a soft ring. New nodes slide in.
fileprivate struct L16RepTimeline: View {
    let nodes: [(String, String)]

    init(nodes: [(String, String)]) {
        self.nodes = nodes
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(nodes.indices, id: \.self) { i in
                let current = i == nodes.count - 1
                HStack(alignment: .top, spacing: CheinRadius.xs) {
                    VStack(spacing: CheinRadius.xs / 4) {
                        Circle()
                            .fill(current ? CheinColor.accent : CheinColor.textTertiary)
                            .frame(width: CheinRadius.xs + CheinRadius.xs / 4, height: CheinRadius.xs + CheinRadius.xs / 4)
                            .background {
                                if current {
                                    Circle()
                                        .fill(CheinColor.accent.opacity(0.22))
                                        .frame(width: CheinSpace.side + CheinRadius.xs / 4, height: CheinSpace.side + CheinRadius.xs / 4)
                                }
                            }
                            .padding(.top, CheinRadius.xs * 5 / 8)
                        if !current {
                            Rectangle()
                                .fill(CheinColor.secondaryFill)
                                .frame(width: CheinRadius.xs / 4)
                                .frame(maxHeight: .infinity)
                        }
                    }
                    .frame(width: CheinSpace.side + CheinRadius.xs / 2)
                    VStack(alignment: .leading, spacing: CheinRadius.xs / 4) {
                        Text(nodes[i].0)
                            .font(.chein(.subhead, weight: .semibold))
                            .foregroundStyle(CheinColor.textPrimary)
                            .fixedSize(horizontal: false, vertical: true)
                        Text(nodes[i].1)
                            .font(.chein(.caption))
                            .foregroundStyle(CheinColor.textTertiary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.bottom, current ? 0 : CheinSpace.side)
                }
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityElement(children: .combine)
                .transition(.opacity.combined(with: .offset(y: CheinRadius.xs)))
            }
        }
        .padding(.vertical, CheinRadius.xs / 2)
        .animation(CheinMotion.push, value: nodes.count)
    }
}

/// Sheet with the prototype `ios-sh` header (clubs-a/00-shared.js upgrades every sheet `h4`):
/// a glass ✕ top-left that closes the top layer, the centred title, and a blue ✓ that runs the sheet's primary
/// action (hidden when the sheet has none). The whole header row drags the sheet like the grabber.
fileprivate struct L16RepSheet<Content: View>: View {
    @Environment(\.cheinLang) private var lang
    let title: CheinCopy
    let close: () -> Void
    let ok: (() -> Void)?
    let okHaptic: CheinHaptic
    let content: () -> Content
    @State private var okTaps = 0

    init(title: CheinCopy, close: @escaping () -> Void, ok: (() -> Void)? = nil, okHaptic: CheinHaptic = .medium, @ViewBuilder content: @escaping () -> Content) {
        self.title = title
        self.close = close
        self.ok = ok
        self.okHaptic = okHaptic
        self.content = content
    }

    var body: some View {
        VStack(alignment: .leading, spacing: CheinSpace.side) {
            HStack(alignment: .center, spacing: CheinRadius.xs) {
                CheinGlassClose(action: close)
                Text(title.text(lang))
                    .font(.chein(.title3, weight: .semibold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                    .accessibilityAddTraits(.isHeader)
                if let ok {
                    Button {
                        okTaps += 1
                        ok()
                    } label: {
                        Image(systemName: "checkmark")
                            .font(.chein(.subhead, weight: .bold))
                            .foregroundStyle(CheinColor.textPrimary)
                            .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                            .background(CheinColor.accent, in: Circle())
                            .shadow(color: CheinColor.accent.opacity(0.35), radius: CheinRadius.xs - 1, x: 0, y: CheinRadius.xs / 2)
                            .contentShape(Circle())
                    }
                    .buttonStyle(L16RepCirclePress())
                    .cheinHaptic(okHaptic, trigger: okTaps)
                    .accessibilityLabel(Text(CheinCopy(zh: "完成", en: "Done").text(lang)))
                } else {
                    Color.clear
                        .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                        .accessibilityHidden(true)
                }
            }
            .contentShape(Rectangle())
            .l16HeaderDrag()
            ScrollView {
                VStack(alignment: .leading, spacing: CheinSpace.side) {
                    content()
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.bottom, CheinSpace.sectionTop)
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }
}

fileprivate struct L16RepShotUndo: Equatable {
    let shot: Int
    let index: Int
    let nonce: Int
}

// MARK: - report (report-sheet flow)

struct L16MissingReportTarget: View {
    let canViewHistory: Bool
    @Environment(\.cheinLang) private var lang
    @EnvironmentObject private var bus: L16Bus

    var body: some View {
        L16Page(title: CheinCopy(zh: "举报", en: "Report")) {
            L16RepResult(
                kind: .bad,
                title: CheinCopy(zh: "无法确认举报对象", en: "Report target unavailable"),
                detail: CheinCopy(zh: "举报未提交。请从要举报的内容或用户主页重新进入。",
                                  en: "No report was submitted. Open the content or profile you want to report and try again.")
            ) {
                L16RepPill(CheinCopy(zh: "返回", en: "Back").text(lang), haptic: .selection) { bus.pop() }
                if canViewHistory {
                    L16RepPill(CheinCopy(zh: "查看我的举报", en: "View my reports").text(lang), kind: .secondary, haptic: .selection) {
                        bus.push(CheinLink.to("report-list"), lang: lang)
                    }
                }
            }
        }
        .l16EdgeBack()
    }
}

struct ReportPage: View {
    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @EnvironmentObject private var bus: L16Bus
    let state: String
    let target: String?
    @State private var phase: String
    @State private var reason: String = ""
    @State private var detail = ""
    @State private var shots: [Int] = []
    @State private var nextShot = 1
    @State private var fieldError = false
    @State private var warn = 0
    @State private var undo: L16RepShotUndo?
    @State private var undoNonce = 0
    @State private var removed = 0
    @State private var restored = 0
    @State private var picks = 0

    init(state: String, target: String?) {
        self.state = state
        self.target = target
        _phase = State(initialValue: state)
    }

    private var pageTitle: CheinCopy {
        switch target {
        case "帖文": CheinCopy(zh: "举报帖文", en: "Report post")
        case "用户": CheinCopy(zh: "举报用户", en: "Report user")
        case "活动", "activity": CheinCopy(zh: "举报活动", en: "Report event")
        case "俱乐部", "club": CheinCopy(zh: "举报俱乐部", en: "Report club")
        case "内容": CheinCopy(zh: "举报内容", en: "Report content")
        case let word? where !word.isEmpty: CheinCopy(zh: "举报\(word)", en: "Report \(word)")
        default: CheinCopy(zh: "举报", en: "Report")
        }
    }

    private var lead: CheinCopy {
        switch target {
        case "帖文": CheinCopy(zh: "你正在举报这个帖文，请选择原因", en: "You're reporting this post. Choose a reason.")
        case "用户": CheinCopy(zh: "你正在举报这个用户，请选择原因", en: "You're reporting this user. Choose a reason.")
        case "活动", "activity": CheinCopy(zh: "你正在举报这个活动，请选择原因", en: "You're reporting this event. Choose a reason.")
        case "俱乐部", "club": CheinCopy(zh: "你正在举报这个俱乐部，请选择原因", en: "You're reporting this club. Choose a reason.")
        default: CheinCopy(zh: "你正在举报这个内容，请选择原因", en: "You're reporting this content. Choose a reason.")
        }
    }

    private var chosen: (CheinCopy, CheinCopy, CheinCopy?)? {
        L16Library.reportReasons.first { $0.0.zh == reason }
    }

    private var formReady: Bool {
        detail.trimmingCharacters(in: .whitespacesAndNewlines).count >= 5
    }

    private var showsBar: Bool {
        phase == "normal" || phase == "form"
    }

    var body: some View {
        L16Page(title: pageTitle, footer: {
            if showsBar { bar }
        }) {
            content
                .id(phase)
                .transition(.opacity)
        }
        .l16EdgeBack()
        .overlay(alignment: .bottom) {
            if let undo {
                L16RepUndoBar(text: CheinCopy(zh: "已删除截图", en: "Screenshot deleted")) { restore(undo) }
                    .padding(.bottom, CheinSpace.cta + CheinSpace.sectionTop + CheinSpace.side * 2)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .cheinHaptic(.warning, trigger: warn)
        .cheinHaptic(.medium, trigger: removed)
        .cheinHaptic(.light, trigger: restored)
        .cheinHaptic(.selection, trigger: picks)
        .task(id: phase) {
            if phase == "loading" {
                try? await Task.sleep(nanoseconds: 1_200_000_000)
                guard !Task.isCancelled else { return }
                go("normal")
            } else if phase == "submitting" {
                try? await Task.sleep(nanoseconds: 1_100_000_000)
                guard !Task.isCancelled else { return }
                go("success")
            }
        }
    }

    private func go(_ next: String) {
        withAnimation(reduceMotion ? nil : CheinMotion.push) { phase = next }
    }

    @ViewBuilder
    private var content: some View {
        switch phase {
        case "loading":
            L16RepResult(kind: .wait, title: CheinCopy(zh: "正在读取举报原因", en: "Loading report reasons"))
        case "load-failed":
            L16RepResult(kind: .bad, title: CheinCopy(zh: "暂时无法举报", en: "Can't report right now"), detail: CheinCopy(zh: "举报原因没有加载出来，请检查网络", en: "Report reasons didn't load. Check your network")) {
                L16RepPill(CheinCopy(zh: "重试", en: "Retry").text(lang), busyFor: 0.9) { go("normal") }
                L16RepPill(CheinCopy(zh: "取消", en: "Cancel").text(lang), kind: .secondary, haptic: .selection) { bus.pop() }
            }
        case "submitting":
            L16RepResult(kind: .wait, title: CheinCopy(zh: "正在提交举报", en: "Submitting report"), detail: CheinCopy(zh: "请勿离开本页", en: "Please don't leave this page"))
        case "success":
            L16RepResult(kind: .ok, title: CheinCopy(zh: "举报已提交", en: "Report submitted"), detail: CheinCopy(zh: "受理编号 RP20261211-0231。处理进度会通过系统消息通知你。", en: "Case no. RP20261211-0231. You'll be notified of progress through system messages.")) {
                L16RepPill(CheinCopy(zh: "知道了", en: "Got it").text(lang), haptic: .light) { bus.pop() }
                L16RepPill(CheinCopy(zh: "查看我的举报", en: "View my reports").text(lang), kind: .secondary, haptic: .selection) {
                    bus.push(CheinLink.to("report-list"), lang: lang)
                }
            }
        case "failed":
            L16RepResult(kind: .bad, title: CheinCopy(zh: "举报没有提交成功", en: "Report couldn't be submitted"), detail: CheinCopy(zh: "说明里包含无法识别的内容，请修改后再试", en: "The description contains unrecognizable content. Edit it and try again")) {
                L16RepPill(CheinCopy(zh: "返回修改", en: "Back to edit").text(lang), haptic: .selection) { go("form") }
                L16RepPill(CheinCopy(zh: "取消", en: "Cancel").text(lang), kind: .secondary, haptic: .selection) { bus.pop() }
            }
        case "unknown":
            L16RepResult(kind: .bad, title: CheinCopy(zh: "提交结果未知", en: "Submission result unknown"), detail: CheinCopy(zh: "网络中断，暂时无法确认是否已提交。再试一次不会重复提交。", en: "Network interrupted; can’t confirm if it was submitted yet. Trying again won’t submit twice.")) {
                L16RepPill(CheinCopy(zh: "再试一次", en: "Try again").text(lang)) { go("submitting") }
                L16RepPill(CheinCopy(zh: "稍后再说", en: "Maybe later").text(lang), kind: .secondary, haptic: .selection) { bus.pop() }
            }
        case "form":
            form
        case "normal":
            reasons
        default:
            EmptyView()
        }
    }

    private var reasons: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(lead.text(lang))
                .font(.chein(.subhead))
                .foregroundStyle(CheinColor.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, CheinSpace.side)
                .padding(.top, CheinRadius.xs / 2)
                .padding(.bottom, CheinSpace.side + CheinRadius.xs / 4)
            L16Arrive(index: 0) {
                L16RepGroup {
                    ForEach(L16Library.reportReasons.indices, id: \.self) { i in
                        reasonRow(L16Library.reportReasons[i])
                    }
                }
            }
            .accessibilityElement(children: .contain)
            Text(CheinCopy(zh: "恶意举报会影响你的账号信誉", en: "Malicious reports affect your account reputation").text(lang))
                .font(.chein(.footnote))
                .foregroundStyle(CheinColor.textTertiary)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, CheinSpace.side * 2)
                .padding(.top, CheinRadius.xs)
        }
    }

    private func reasonRow(_ item: (CheinCopy, CheinCopy, CheinCopy?)) -> some View {
        let on = reason == item.0.zh
        return Button {
            picks += 1
            withAnimation(CheinMotion.glass) { reason = item.0.zh }
        } label: {
            HStack(alignment: .center, spacing: CheinRadius.s) {
                VStack(alignment: .leading, spacing: CheinRadius.xs / 4) {
                    Text(item.0.text(lang))
                        .font(.chein(.subhead))
                        .foregroundStyle(CheinColor.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                    if !item.1.zh.isEmpty {
                        Text(item.1.text(lang))
                            .font(.chein(.caption))
                            .foregroundStyle(CheinColor.textTertiary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                Image(systemName: "checkmark")
                    .font(.chein(.body, weight: .semibold))
                    .foregroundStyle(CheinColor.accent)
                    .opacity(on ? 1 : 0)
                    .frame(width: CheinSpace.titleToContent, height: CheinSpace.titleToContent)
                    .accessibilityHidden(true)
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.vertical, CheinRadius.s + CheinRadius.xs / 4)
            .frame(minHeight: CheinSpace.rowHeight)
            .contentShape(Rectangle())
        }
        // `.member-opt:active` is a background highlight, not a scale; every radio tap speaks `selection`.
        .buttonStyle(L16RepOptPress())
        .accessibilityAddTraits(on ? [.isSelected, .isButton] : .isButton)
    }

    private var form: some View {
        let current = chosen ?? L16Library.reportReasons[2]
        let shown = formHint
        return VStack(alignment: .leading, spacing: 0) {
            (
                Text(CheinCopy(zh: "举报原因：", en: "Report reason: ").text(lang))
                    .foregroundStyle(CheinColor.textSecondary)
                + Text(current.0.text(lang))
                    .fontWeight(.bold)
                    .foregroundStyle(CheinColor.textPrimary)
            )
            .font(.chein(.subhead))
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, CheinSpace.side)
            .padding(.top, CheinRadius.xs / 2)
            .padding(.bottom, CheinSpace.side + CheinRadius.xs / 4)
            if let note = current.2 {
                HStack(alignment: .center, spacing: CheinRadius.xs) {
                    Image(systemName: "exclamationmark.triangle")
                        .font(.chein(.subhead, weight: .semibold))
                        .accessibilityHidden(true)
                    Text(note.text(lang))
                        .font(.chein(.footnote))
                        .fixedSize(horizontal: false, vertical: true)
                }
                .foregroundStyle(CheinColor.warning)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, CheinRadius.s + CheinRadius.xs / 4)
                .padding(.vertical, CheinRadius.s)
                .background(CheinColor.warning.opacity(0.14), in: CheinRadius.continuous(CheinRadius.s))
                .padding(.horizontal, CheinSpace.side)
                .padding(.bottom, CheinRadius.s)
            }
            VStack(alignment: .leading, spacing: CheinRadius.xs) {
                L16RepTextArea(
                    label: CheinCopy(zh: "具体说明", en: "Details"),
                    placeholder: CheinCopy(zh: "写一下具体发生了什么，便于平台核实", en: "Describe what happened so we can verify").text(lang),
                    text: $detail,
                    limit: 300,
                    minHeight: CheinSpace.fieldHeight * 2 + CheinRadius.xs,
                    fill: CheinColor.surface,
                    radius: CheinRadius.card
                )
                .onChange(of: detail) { _, _ in
                    if fieldError { withAnimation(CheinMotion.glass) { fieldError = false } }
                }
                HStack(alignment: .firstTextBaseline, spacing: CheinRadius.xs) {
                    Text(shown.0)
                        .foregroundStyle(shown.1 ? CheinColor.destructive : CheinColor.textTertiary)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    Text("\(detail.count)/300")
                        .foregroundStyle(shown.1 ? CheinColor.destructive : CheinColor.textTertiary)
                        .monospacedDigit()
                }
                .font(.chein(.caption))
                .padding(.horizontal, CheinRadius.xs * 3 / 4)
                .accessibilityElement(children: .combine)
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.bottom, CheinSpace.side)
            VStack(alignment: .leading, spacing: CheinRadius.xs) {
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: CheinRadius.xs), count: 3), spacing: CheinRadius.xs) {
                    ForEach(Array(shots.enumerated()), id: \.element) { pos, shot in
                        L16RepShotTile(number: pos + 1) { removeShot(shot) }
                            // `member-in`: rise 8 pt from 0.98 while fading in.
                            .transition(.opacity.combined(with: .offset(y: CheinRadius.xs)).combined(with: .scale(scale: 0.98)))
                    }
                    addTile
                }
                Text(CheinCopy(zh: "被举报方看不到你的身份。", en: "The reported party can’t see your identity.").text(lang))
                    .font(.chein(.caption))
                    .foregroundStyle(CheinColor.textTertiary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.horizontal, CheinSpace.side)
        }
    }

    private var addTile: some View {
        L16HitButton(haptic: .light) {
            if shots.count >= 3 {
                bus.say(CheinCopy(zh: "最多 3 张截图", en: "Up to 3 screenshots"), lang: lang)
            } else {
                withAnimation(reduceMotion ? nil : CheinMotion.pop) {
                    shots.append(nextShot)
                    nextShot += 1
                }
            }
        } label: {
            VStack(spacing: CheinRadius.xs / 2) {
                Image(systemName: "camera")
                    .font(.chein(.title3))
                    .accessibilityHidden(true)
                Text(CheinCopy(zh: "添加截图", en: "Add screenshot").text(lang))
                    .font(.chein(.caption))
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .foregroundStyle(CheinColor.textSecondary)
            .padding(CheinRadius.xs / 2)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .aspectRatio(1, contentMode: .fit)
            .background(CheinColor.textPrimary.opacity(0.07), in: CheinRadius.continuous(CheinRadius.s))
            .overlay {
                CheinRadius.continuous(CheinRadius.s)
                    .stroke(CheinColor.textPrimary.opacity(0.2), style: StrokeStyle(lineWidth: 1, dash: [CheinRadius.xs / 2, CheinRadius.xs / 2]))
            }
            .contentShape(Rectangle())
        }
        .accessibilityHint(Text(CheinCopy(zh: "最多 3 张", en: "Up to 3").text(lang)))
    }

    private func removeShot(_ shot: Int) {
        guard let index = shots.firstIndex(of: shot) else { return }
        withAnimation(reduceMotion ? nil : CheinMotion.pop) {
            _ = shots.remove(at: index)
        }
        removed += 1
        undoNonce += 1
        let nonce = undoNonce
        withAnimation(reduceMotion ? nil : CheinMotion.pop) {
            undo = L16RepShotUndo(shot: shot, index: index, nonce: nonce)
        }
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: UInt64(CheinUndo.window * 1_000_000_000))
            if undo?.nonce == nonce {
                withAnimation(reduceMotion ? nil : CheinMotion.pop) { undo = nil }
            }
        }
    }

    private func restore(_ item: L16RepShotUndo) {
        restored += 1
        withAnimation(reduceMotion ? nil : CheinMotion.pop) {
            if !shots.contains(item.shot) && shots.count < 3 {
                shots.insert(item.shot, at: min(item.index, shots.count))
            }
            undo = nil
        }
    }

    private var formHint: (String, Bool) {
        if fieldError {
            return (CheinCopy(zh: "请至少写 5 个字说明", en: "Write at least 5 characters").text(lang), true)
        }
        if formReady {
            return (CheinCopy(zh: "描述清晰会更快处理", en: "A clear description gets handled faster").text(lang), false)
        }
        return (CheinCopy(zh: "至少 5 个字", en: "At least 5 characters").text(lang), false)
    }

    @ViewBuilder
    private var bar: some View {
        Group {
            if phase == "form" {
                HStack(spacing: CheinRadius.s) {
                    L16RepPill(CheinCopy(zh: "换个原因", en: "Choose another reason").text(lang), kind: .secondary, haptic: .selection) { go("normal") }
                    L16RepPill(CheinCopy(zh: "提交举报", en: "Submit report").text(lang), dim: !formReady) {
                        if formReady {
                            fieldError = false
                            go("submitting")
                        } else {
                            warn += 1
                            withAnimation(CheinMotion.glass) { fieldError = true }
                        }
                    }
                }
            } else {
                VStack(alignment: .leading, spacing: CheinRadius.xs) {
                    L16RepPill(CheinCopy(zh: "下一步", en: "Next").text(lang), enabled: !reason.isEmpty) { go("form") }
                    if reason.isEmpty {
                        Text(CheinCopy(zh: "请选择原因", en: "Choose a reason").text(lang))
                            .font(.chein(.footnote))
                            .foregroundStyle(CheinColor.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                            .frame(maxWidth: .infinity, alignment: .center)
                            .transition(.opacity)
                    }
                }
                .animation(CheinMotion.glass, value: reason.isEmpty)
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, CheinSpace.side + CheinRadius.xs / 4)
        .padding(.bottom, CheinSpace.sectionTop)
        .background(CheinColor.ground.ignoresSafeArea(edges: .bottom))
    }
}

// MARK: - report-list (report-mine)

struct ReportListPage: View {
    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @EnvironmentObject private var bus: L16Bus
    let state: String
    @State private var phase: String
    @State private var tab = 0
    @State private var more = false
    @State private var loadingMore = false
    /// Live reports (L16GrowthData); nil keeps the prototype sample. Shown 20 at a time, as the app list.
    @State private var liveReports: [L16Report]?
    @State private var liveShown = 20
    @State private var liveTick = 0

    init(state: String) {
        self.state = state
        _phase = State(initialValue: state)
    }

    private func loadLive() async {
        guard state == "normal", let data = L16Live.data else { return }
        guard data.isSignedIn else { phase = "signed-out"; return }
        phase = "loading"
        let result = await data.reports()
        guard !Task.isCancelled else { return }
        switch result {
        case .loaded(let value):
            liveReports = value.map(L16LiveMap.report)
            liveShown = 20
            more = value.count <= 20
            phase = value.isEmpty ? "empty" : "normal"
        case .empty:
            liveReports = []
            phase = "empty"
        case .failed(let message):
            phase = message == "signed-out" || message == "not-open" ? message : "error"
        case .loading:
            break
        }
    }

    var body: some View {
        L16Page(title: CheinCopy(zh: "我的举报", en: "My reports")) {
            Group {
                switch phase {
                case "signed-out":
                    L16RepStateBox(symbol: "person", title: CheinCopy(zh: "登录后查看", en: "Sign in to view"), detail: CheinCopy(zh: "登录后查看举报进度", en: "Sign in to view report progress"), actionTitle: CheinCopy(zh: "登录", en: "Sign in")) {
                        bus.push(CheinLink.to("login"), lang: lang)
                    }
                case "loading":
                    L16RepSkeleton(cards: false)
                case "not-open":
                    CheinUnavailable()
                case "error":
                    L16RepStateBox(symbol: "exclamationmark.triangle", title: CheinCopy(zh: "举报记录加载失败", en: "Report history failed to load"), detail: L16Network.detail, actionTitle: CheinCopy(zh: "重试", en: "Retry"), busy: true) {
                        if L16Live.data != nil, state == "normal" { liveTick += 1; return }
                        withAnimation(reduceMotion ? nil : CheinMotion.push) { phase = "normal" }
                    }
                case "empty":
                    L16RepStateBox(symbol: "shield", title: CheinCopy(zh: "还没有举报记录", en: "No reports yet"), detail: CheinCopy(zh: "在帖文、用户或活动的「更多」里可以举报", en: "You can report from “More” on a post, user, or event"))
                case "normal":
                    VStack(alignment: .leading, spacing: CheinRadius.s + CheinRadius.xs / 4) {
                        L16RepTabs(titles: [
                            CheinCopy(zh: "全部", en: "All"),
                            CheinCopy(zh: "处理中", en: "Processing"),
                            CheinCopy(zh: "已有结论", en: "Concluded"),
                        ], index: $tab)
                        list
                            .id(tab)
                            .transition(.opacity)
                    }
                default:
                    EmptyView()
                }
            }
            .id(phase)
            .transition(.opacity)
        }
        .l16EdgeBack()
        .task(id: liveTick) { await loadLive() }
    }

    private var rows: [L16Report] {
        let all: [L16Report]
        if let liveReports {
            all = Array(liveReports.prefix(liveShown))
        } else if L16Live.data != nil {
            all = []
        } else {
            all = L16Library.reports + (more ? L16Library.moreReports : [])
        }
        switch tab {
        case 1: return all.filter { !$0.decided }
        case 2: return all.filter { $0.decided }
        default: return all
        }
    }

    @ViewBuilder
    private var list: some View {
        let shown = rows
        if shown.isEmpty {
            L16RepStateBox(symbol: "tray", title: tab == 2
                ? CheinCopy(zh: "还没有已出结论的举报", en: "No reports with a ruling yet")
                : CheinCopy(zh: "没有处理中的举报", en: "No reports in progress"))
        } else {
            VStack(spacing: 0) {
                L16Arrive(index: 0) {
                    L16RepGroup {
                        ForEach(Array(shown.enumerated()), id: \.element.id) { index, report in
                            row(report, first: index == 0)
                                .transition(.opacity.combined(with: .offset(y: CheinRadius.xs)))
                        }
                    }
                }
                if tab == 0 && !more {
                    loadMore
                } else {
                    Text(CheinCopy(zh: "已经到底了", en: "You've reached the end").text(lang))
                        .font(.chein(.caption))
                        .foregroundStyle(CheinColor.textTertiary)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, CheinSpace.side)
                }
            }
        }
    }

    private func row(_ report: L16Report, first: Bool) -> some View {
        Button {
            bus.push(CheinLink.to("report-detail"), param: report.id, lang: lang)
        } label: {
            HStack(alignment: .center, spacing: CheinRadius.s) {
                VStack(alignment: .leading, spacing: CheinRadius.xs / 4) {
                    HStack(alignment: .firstTextBaseline, spacing: CheinRadius.xs) {
                        Text("\(report.target.text(lang)) · \(report.reason.text(lang))")
                            .font(.chein(.subhead, weight: .medium))
                            .foregroundStyle(CheinColor.textPrimary)
                            .fixedSize(horizontal: false, vertical: true)
                            .frame(maxWidth: .infinity, alignment: .leading)
                        L16RepChip(text: report.stage.text(lang), tone: report.tone)
                    }
                    Text(report.created)
                        .font(.chein(.footnote))
                        .foregroundStyle(CheinColor.textTertiary)
                        .fixedSize(horizontal: false, vertical: true)
                    if let eta = report.eta {
                        Text(eta.text(lang))
                            .font(.chein(.footnote))
                            .foregroundStyle(CheinColor.textTertiary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                Image(systemName: "chevron.right")
                    .font(.chein(.footnote, weight: .semibold))
                    .foregroundStyle(CheinColor.textTertiary)
                    .accessibilityHidden(true)
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.vertical, CheinRadius.s + CheinRadius.xs / 4)
            .frame(minHeight: CheinSpace.rowHeight)
            .contentShape(Rectangle())
        }
        .buttonStyle(L16RepRowPress())
        .overlay(alignment: .top) {
            if !first { L16RepHairline() }
        }
        .l16Settle()
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
    }

    private var loadMore: some View {
        L16HitButton {
            guard !loadingMore else { return }
            if let liveReports {
                withAnimation(reduceMotion ? nil : CheinMotion.push) {
                    liveShown += 20
                    more = liveShown >= liveReports.count
                }
                return
            }
            loadingMore = true
            Task { @MainActor in
                try? await Task.sleep(nanoseconds: 800_000_000)
                withAnimation(reduceMotion ? nil : CheinMotion.push) {
                    more = true
                    loadingMore = false
                }
            }
        } label: {
            HStack(spacing: CheinRadius.xs) {
                if loadingMore {
                    L16RepRing(tint: CheinColor.textSecondary, size: CheinRadius.m)
                }
                Text(loadingMore ? CheinCopy(zh: "正在加载…", en: "Loading…").text(lang) : CheinCopy(zh: "加载更多", en: "Load more").text(lang))
                    .font(.chein(.body, weight: .semibold))
                    .foregroundStyle(loadingMore ? CheinColor.textSecondary : CheinColor.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
            .padding(.vertical, CheinRadius.xs)
            .contentShape(Rectangle())
        }
        .disabled(loadingMore)
    }
}

// MARK: - report-detail

private enum AppealSheet: Identifiable, Equatable {
    case form, confirm, busy, ok, fail, unknown
    var id: String {
        switch self {
        case .form: "form"
        case .confirm: "confirm"
        case .busy: "busy"
        case .ok: "ok"
        case .fail: "fail"
        case .unknown: "unknown"
        }
    }
}

struct ReportDetailPage: View {
    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @EnvironmentObject private var bus: L16Bus
    let state: String
    let reportID: String?
    @State private var phase: String
    @State private var covers: [AppealSheet] = []
    @State private var dismissSignal = 0
    /// The one layer a `dismissSignal` bump is meant for, so the layer uncovered next never inherits it.
    @State private var closeTarget: AppealSheet?
    @State private var clearAll = false
    @State private var afterClose: AppealSheet?
    @State private var finishAppeal = false
    @State private var draft = ""
    @State private var hint = ""
    @State private var warn = 0
    /// Live report (L16GrowthData); nil keeps the prototype sample.
    @State private var liveReport: L16Report?
    @State private var liveTimeline: [L16LiveReportEvent] = []
    @State private var liveTick = 0

    init(state: String, reportID: String?) {
        self.state = state
        self.reportID = reportID
        // Live (or Release): the frame waits for the report read; the prototype sample is never drawn first.
        _phase = State(initialValue: Self.readsLive ? "loading" : state)
    }

    /// The page shows only the read report: a live provider is registered, or samples are not allowed.
    private static var readsLive: Bool { L16Live.data != nil || !CheinData.samplesAllowed }

    private var report: L16Report {
        if let liveReport { return liveReport }
        if phase == "investigating" { return L16Library.reports[1] }
        return L16Library.report(id: reportID)
    }

    private func loadLive() async {
        guard Self.readsLive else { return }
        guard let data = L16Live.data else { phase = "error"; return }
        guard let reportID, !reportID.isEmpty else { phase = "missing-param"; return }
        guard data.isSignedIn else { phase = "no-permission"; return }
        phase = "loading"
        let result = await data.report(id: reportID)
        guard !Task.isCancelled else { return }
        switch result {
        case .loaded(let value):
            liveReport = L16LiveMap.report(value)
            liveTimeline = value.timeline
            phase = "normal"
        case .empty:
            phase = "missing-param"
        case .failed(let message):
            phase = message == "not-open" ? message : (message == "no-permission" || message == "signed-out" ? "no-permission" : "error")
        case .loading:
            break
        }
    }

    private var appealing: Bool { phase == "appealing" }
    private var missing: String { CheinCopy(zh: "请至少写 10 个字说明异议", en: "Write at least 10 characters explaining your objection").text(lang) }
    private var draftReady: Bool { draft.trimmingCharacters(in: .whitespacesAndNewlines).count >= 10 }

    var body: some View {
        L16Page(title: CheinCopy(zh: "举报进度", en: "Report progress")) {
            Group {
                switch phase {
                case "loading":
                    L16RepSkeleton(cards: true)
                case "missing-param":
                    L16RepStateBox(symbol: "exclamationmark.triangle", title: CheinCopy(zh: "链接已失效", en: "Link has expired"), actionTitle: CheinCopy(zh: "返回", en: "Back")) { bus.pop() }
                case "no-permission":
                    L16RepStateBox(symbol: "lock", title: CheinCopy(zh: "暂时不能查看这条举报", en: "Can't view this report right now"), detail: CheinCopy(zh: "仅举报人可查看", en: "Visible only to the reporter"), actionTitle: CheinCopy(zh: "返回", en: "Back")) { bus.pop() }
                case "not-open":
                    CheinUnavailable()
                case "error":
                    L16RepStateBox(symbol: "exclamationmark.triangle", title: CheinCopy(zh: "举报进度加载失败", en: "Report progress failed to load"), detail: CheinCopy(zh: "服务暂时不可用", en: "Service temporarily unavailable"), actionTitle: CheinCopy(zh: "重试", en: "Retry"), busy: true) {
                        if Self.readsLive { liveTick += 1; return }
                        withAnimation(reduceMotion ? nil : CheinMotion.push) { phase = "normal" }
                    }
                case "normal", "appealing", "investigating", "no-timeline", "appeal-fail", "appeal-unknown":
                    detail
                default:
                    EmptyView()
                }
            }
            .id(phase == "appealing" ? "normal" : phase)
            .transition(.opacity)
        }
        .onAppear(perform: openEntrySheet)
        .l16EdgeBack(enabled: covers.isEmpty)
        .task(id: liveTick) { await loadLive() }
        .cheinHaptic(.warning, trigger: warn)
        .overlay {
            ZStack {
                ForEach(Array(covers.enumerated()), id: \.element.id) { index, item in
                    L16MotionSheet(
                        full: item == .form,
                        recessed: index < covers.count - 1,
                        dismissSignal: item == closeTarget ? dismissSignal : 0,
                        onDismiss: { closedCover() }
                    ) {
                        appealCover(item)
                    }
                }
            }
        }
    }

    @ViewBuilder
    private func appealCover(_ item: AppealSheet) -> some View {
        switch item {
        case .form:
            L16RepSheet(title: CheinCopy(zh: "提交申诉", en: "Submit appeal"), close: closeTop, ok: nextAppeal) {
                VStack(alignment: .leading, spacing: CheinRadius.xs) {
                    L16RepTextArea(
                        placeholder: CheinCopy(zh: "说明你对处理结论的异议和相关事实", en: "Explain your objection to the decision and the relevant facts").text(lang),
                        text: $draft,
                        limit: 300,
                        minHeight: CheinSpace.rowHeight * 2 + CheinSpace.titleToContent + CheinRadius.xs / 4,
                        fill: CheinColor.textPrimary.opacity(0.07),
                        radius: CheinRadius.m
                    )
                    .onChange(of: draft) { _, _ in
                        if !hint.isEmpty && draftReady { withAnimation(CheinMotion.glass) { hint = "" } }
                    }
                    Text("\(draft.count)/300")
                        .font(.chein(.caption))
                        .foregroundStyle(CheinColor.textTertiary)
                        .monospacedDigit()
                        .frame(maxWidth: .infinity, alignment: .trailing)
                    if !hint.isEmpty {
                        Text(hint)
                            .font(.chein(.caption))
                            .foregroundStyle(CheinColor.destructive)
                            .fixedSize(horizontal: false, vertical: true)
                            .padding(.horizontal, CheinRadius.xs / 2)
                            .transition(.opacity)
                    }
                }
                L16RepPill(CheinCopy(zh: "下一步", en: "Next").text(lang), dim: !draftReady, action: nextAppeal)
                    .padding(.top, CheinRadius.xs / 2)
            }
        case .confirm:
            L16RepSheet(title: CheinCopy(zh: "确认提交申诉", en: "Confirm appeal submission"), close: closeTop, ok: submitAppeal) {
                Text(CheinCopy(zh: "提交后举报会进入「申诉中」，申诉说明提交后不能修改。", en: "After submitting, the report moves to \"Appeal in progress.\" Appeal notes can't be edited once submitted.").text(lang))
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                HStack(alignment: .top, spacing: 0) {
                    Rectangle()
                        .fill(CheinColor.textTertiary)
                        .frame(width: CheinRadius.xs * 3 / 8)
                    Text(draft)
                        .font(.chein(.footnote))
                        .foregroundStyle(CheinColor.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, CheinRadius.s)
                        .padding(.vertical, CheinRadius.xs)
                }
                .fixedSize(horizontal: false, vertical: true)
                .background(CheinColor.textPrimary.opacity(0.04))
                .clipShape(UnevenRoundedRectangle(topLeadingRadius: 0, bottomLeadingRadius: 0, bottomTrailingRadius: CheinRadius.s, topTrailingRadius: CheinRadius.s, style: .continuous))
                HStack(spacing: CheinRadius.s) {
                    L16RepPill(CheinCopy(zh: "返回修改", en: "Back to edit").text(lang), kind: .secondary, haptic: .selection) {
                        if covers.last != .form { covers.append(.form) }
                    }
                    L16RepPill(CheinCopy(zh: "确认提交", en: "Confirm submission").text(lang), action: submitAppeal)
                }
            }
        case .busy:
            L16RepSheet(title: CheinCopy(zh: "提交申诉", en: "Submit appeal"), close: closeTop) {
                L16RepResult(kind: .wait, title: CheinCopy(zh: "正在提交申诉…", en: "Submitting appeal…")) {
                    L16RepPill(CheinCopy(zh: "提交中", en: "Submitting").text(lang), enabled: false) {}
                }
            }
        case .ok:
            L16RepSheet(title: CheinCopy(zh: "申诉已受理", en: "Appeal accepted"), close: closeTop, ok: acknowledgeAppeal, okHaptic: .light) {
                L16RepResult(kind: .ok, title: CheinCopy(zh: "申诉已受理", en: "Appeal accepted"), detail: CheinCopy(zh: "受理编号 AP-0931。平台会重新调查，结果会更新在举报进度里。", en: "Case no. AP-0931. The platform will investigate again, and results will be updated in report progress.")) {
                    L16RepPill(CheinCopy(zh: "知道了", en: "Got it").text(lang), haptic: .light, action: acknowledgeAppeal)
                }
            }
        case .fail:
            L16RepSheet(title: CheinCopy(zh: "申诉没有提交成功", en: "The appeal wasn't submitted"), close: closeTop) {
                Text(CheinCopy(zh: "申诉没有提交成功，请稍后再试", en: "The appeal wasn't submitted. Try again later").text(lang))
                    .font(.chein(.subhead))
                    .foregroundStyle(CheinColor.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                L16RepPill(CheinCopy(zh: "知道了", en: "Got it").text(lang), haptic: .light, action: closeTop)
            }
        case .unknown:
            L16RepSheet(title: CheinCopy(zh: "还没确认申诉是否提交", en: "Not sure the appeal went through"), close: closeTop) {
                Text(CheinCopy(zh: "网络异常，暂时没读到申诉记录。再试一次不会重复提交。", en: "Network error. The appeal record isn't available yet. Trying again won't submit a duplicate.").text(lang))
                    .font(.chein(.subhead))
                    .foregroundStyle(CheinColor.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                HStack(spacing: CheinRadius.s) {
                    L16RepPill(CheinCopy(zh: "稍后再看", en: "Later").text(lang), kind: .secondary, haptic: .selection, action: closeTop)
                    L16RepPill(CheinCopy(zh: "再试一次", en: "Try again").text(lang), action: retryAppeal)
                }
            }
        }
    }

    private func openEntrySheet() {
        guard covers.isEmpty, !Self.readsLive else { return }
        if state == "appeal-fail" {
            covers = [.fail]
        } else if state == "appeal-unknown" {
            covers = [.unknown]
        }
    }

    private func closedCover() {
        // Once the appeal has been sent (busy / accepted layer), any way out of the stack lands on 申诉中:
        // the prototype would otherwise uncover a spinner that never resolves.
        let sent = covers.contains(.busy) || covers.contains(.ok)
        if finishAppeal || (sent && !clearAll) {
            finishAppeal = false
            clearAll = true
            afterClose = nil
            withAnimation(reduceMotion ? nil : CheinMotion.push) { phase = "appealing" }
        }
        if clearAll {
            clearAll = false
            let next = afterClose
            afterClose = nil
            covers = next.map { [$0] } ?? []
        } else if !covers.isEmpty {
            covers.removeLast()
        }
    }

    /// ✕ / scrim / drag close only the top layer (proto `data-close`), with the sheet's own dismiss motion.
    private func closeTop() {
        closeTarget = covers.last
        dismissSignal += 1
    }

    private func submitAppeal() {
        guard covers.last == .confirm else { return }
        covers.append(.busy)
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 1_100_000_000)
            guard covers.last == .busy else { return }
            if state == "appeal-fail" {
                covers = [.fail]
            } else if state == "appeal-unknown" {
                covers = [.unknown]
            } else {
                covers.append(.ok)
            }
        }
    }

    private func retryAppeal() {
        covers = [.busy]
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 1_100_000_000)
            guard covers.last == .busy else { return }
            covers.append(.ok)
        }
    }

    private func acknowledgeAppeal() {
        finishAppeal = true
        clearAll = true
        closeTop()
    }

    private func groupTitle(_ copy: CheinCopy) -> some View {
        Text(copy.text(lang))
            .font(.chein(.subhead, weight: .semibold))
            .foregroundStyle(CheinColor.textSecondary)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, CheinSpace.side + CheinRadius.xs / 2)
            .padding(.top, CheinSpace.sectionTop - CheinRadius.s)
            .accessibilityAddTraits(.isHeader)
    }

    private func card<Content: View>(@ViewBuilder _ content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: CheinRadius.xs) {
            content()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, CheinSpace.side)
        .padding(.vertical, CheinSpace.side + CheinRadius.xs / 4)
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
        .padding(.horizontal, CheinSpace.side)
    }

    private var detail: some View {
        let stage = appealing ? CheinCopy(zh: "申诉中", en: "Appeal in progress") : report.stage
        let tone: L16Tone = appealing ? .warning : report.tone
        return VStack(alignment: .leading, spacing: CheinRadius.s) {
            L16Arrive(index: 0) {
                card {
                    HStack(alignment: .firstTextBaseline, spacing: CheinRadius.s) {
                        Text("\(report.target.text(lang)) · \(report.reason.text(lang))")
                            .font(.chein(.body, weight: .bold))
                            .foregroundStyle(CheinColor.textPrimary)
                            .fixedSize(horizontal: false, vertical: true)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .accessibilityAddTraits(.isHeader)
                        L16RepChip(text: stage.text(lang), tone: tone)
                            .id(stage.zh)
                            .transition(.scale(scale: 0.6).combined(with: .opacity))
                    }
                    .padding(.bottom, CheinRadius.xs / 4)
                    Text(appealing
                        ? CheinCopy(zh: "申诉已受理，平台会重新调查", en: "Appeal accepted; the platform will investigate again").text(lang)
                        : report.hint.text(lang))
                        .font(.chein(.subhead))
                        .foregroundStyle(CheinColor.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                    VStack(alignment: .leading, spacing: CheinRadius.xs / 4) {
                        Text(CheinCopy(zh: "提交于 \(report.created)", en: "Submitted \(report.created)").text(lang))
                        if let eta = report.eta, !appealing {
                            Text(eta.text(lang))
                        }
                    }
                    .font(.chein(.caption))
                    .foregroundStyle(CheinColor.textTertiary)
                    .fixedSize(horizontal: false, vertical: true)
                    HStack(alignment: .firstTextBaseline, spacing: CheinRadius.xs / 2) {
                        Image(systemName: "lock")
                            .accessibilityHidden(true)
                        Text(CheinCopy(zh: "被举报方看不到你的身份和举报内容", en: "The reported party can’t see your identity or report content").text(lang))
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .font(.chein(.caption))
                    .foregroundStyle(CheinColor.success)
                    .padding(.top, CheinRadius.xs / 2)
                }
            }
            if let decision = report.decision {
                groupTitle(CheinCopy(zh: "处理结论", en: "Outcome"))
                L16Arrive(index: 1) {
                    card {
                        Text(decision.text(lang))
                            .font(.chein(.subhead))
                            .foregroundStyle(CheinColor.textPrimary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
            if let desc = report.desc, !desc.zh.isEmpty {
                groupTitle(CheinCopy(zh: "你的举报说明", en: "Your report details"))
                L16Arrive(index: 2) {
                    card {
                        Text(desc.text(lang))
                            .font(.chein(.subhead))
                            .foregroundStyle(CheinColor.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
            groupTitle(CheinCopy(zh: "处理进度", en: "Progress"))
            L16Arrive(index: 3) {
                card {
                    if phase == "no-timeline" {
                        Text(CheinCopy(zh: "暂时还没有进度记录", en: "No progress yet").text(lang))
                            .font(.chein(.subhead))
                            .foregroundStyle(CheinColor.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    } else {
                        L16RepTimeline(nodes: nodes)
                    }
                }
            }
            Group {
                if report.appealable && !appealing {
                    L16RepPill(CheinCopy(zh: "提交申诉", en: "Submit appeal").text(lang), kind: .secondary, haptic: .light) {
                        hint = ""
                        covers = [.form]
                    }
                    .transition(.opacity)
                } else if appealing {
                    Text(CheinCopy(zh: "申诉已受理，复核结果会更新在这里", en: "Appeal accepted; review results will be updated here").text(lang))
                        .font(.chein(.footnote))
                        .foregroundStyle(CheinColor.textSecondary)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity)
                        .transition(.opacity.combined(with: .offset(y: CheinRadius.xs)))
                }
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.top, CheinRadius.xs / 2)
            L16TextButton(title: CheinCopy(zh: "查看我的全部举报", en: "View all my reports").text(lang)) {
                bus.push(CheinLink.to("report-list"), lang: lang)
            }
            .padding(.vertical, CheinRadius.xs)
        }
        .animation(reduceMotion ? nil : CheinMotion.pop, value: appealing)
    }

    private var nodes: [(String, String)] {
        if liveReport != nil {
            var live: [(CheinCopy, String)] = [(CheinCopy(zh: "举报已提交", en: "Report submitted"), report.created)]
            for event in liveTimeline {
                guard let key = event.stageKey, key != "SUBMITTED" else { continue }
                let stage = L16LiveMap.stage(key).0
                live.append((CheinCopy(zh: "进入「\(stage.zh)」", en: "Enter \"\(stage.en)\""), event.time ?? ""))
            }
            return live.map { ($0.0.text(lang), $0.1) }
        }
        var list: [(CheinCopy, String)] = [(CheinCopy(zh: "举报已提交", en: "Report submitted"), report.created)]
        if report.stage.zh == "已受理" || report.stage.zh == "调查中" || report.decided {
            list.append((CheinCopy(zh: "进入「已受理」", en: "Enter \"Accepted\""), acceptedStamp(report.created)))
        }
        if report.stage.zh == "调查中" || report.decided {
            list.append((CheinCopy(zh: "进入「调查中」", en: "Enter \"Under investigation\""), "2026-12-09 10:00"))
        }
        if report.decided {
            list.append((CheinCopy(zh: "进入「\(report.stage.zh)」", en: "Enter \"\(report.stage.en)\""), "2026-12-05 18:20"))
        }
        if appealing {
            list.append((CheinCopy(zh: "已提交申诉", en: "Appeal submitted"), CheinCopy(zh: "刚刚", en: "Just now").text(lang)))
        }
        return list.map { ($0.0.text(lang), $0.1) }
    }

    private func acceptedStamp(_ created: String) -> String {
        guard let range = created.range(of: #"\d{2}:\d{2}$"#, options: .regularExpression) else { return created }
        return created.replacingCharacters(in: range, with: "22:30")
    }

    private func nextAppeal() {
        let text = draft.trimmingCharacters(in: .whitespacesAndNewlines)
        if text.count < 10 {
            warn += 1
            withAnimation(CheinMotion.glass) { hint = missing }
            return
        }
        hint = ""
        draft = text
        afterClose = .confirm
        clearAll = true
        closeTop()
    }
}
