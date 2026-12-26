import SwiftUI

// Kits lane (12-17) — after Sonner (Emil Kowalski's toast stack), Apple-feel findings 1, 2, 5.
// - Newest on top; up to three older toasts scale down and peek out behind it.
// - Swipe the front toast toward its edge or sideways to dismiss; the decision uses the projected end
//   (`predictedEndTranslation`) and the fling starts at the release velocity. Dragging away from the edge
//   rubber-bands.
// - Auto-dismiss timers pause while the stack is touched (and while VoiceOver is running).
// - Haptic: `.success` / `.warning` / `.error` only for result toasts, when they appear; info toasts are silent.
// - Reduce Motion: toasts fade in / out instead of sliding; the stack offsets are kept (layout, not motion).

/// One toast. `kind` decides the icon and whether a result haptic fires when it appears.
public struct CheinToast: Identifiable, Equatable, Sendable {
    public enum Kind: Sendable, Equatable {
        /// Neutral information (copied, queued …) — no haptic.
        case info
        /// A finished multi-step process (saved, paid, joined) — `.success` haptic.
        case success
        /// Finished with a caveat — `.warning` haptic.
        case warning
        /// Failed — `.error` haptic.
        case error
    }

    public let id: UUID
    public var title: String
    public var message: String?
    public var kind: Kind
    /// Seconds on screen (counted only while untouched).
    public var duration: Double

    public init(id: UUID = UUID(), title: String, message: String? = nil, kind: Kind = .info, duration: Double = 4) {
        self.id = id
        self.title = title
        self.message = message
        self.kind = kind
        self.duration = duration
    }

    var resultHaptic: CheinResultHaptic? {
        switch kind {
        case .info: return nil
        case .success: return .success
        case .warning: return .warning
        case .error: return .error
        }
    }

    var symbol: String {
        switch kind {
        case .info: return "info.circle.fill"
        case .success: return "checkmark.circle.fill"
        case .warning: return "exclamationmark.triangle.fill"
        case .error: return "xmark.octagon.fill"
        }
    }

    var tint: Color {
        switch kind {
        case .info: return CheinColor.accent
        case .success: return CheinColor.success
        case .warning: return CheinColor.warning
        case .error: return CheinColor.destructive
        }
    }
}

/// Sonner-style stacked toasts. Place it as an overlay and append to the array to show a toast
/// (the last element is the newest): `.overlay(alignment: .top) { CheinToastStack(toasts: $toasts) }`.
public struct CheinToastStack: View {
    @Binding private var toasts: [CheinToast]
    private let edge: VerticalEdge
    private let visibleCount: Int

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOver
    @Environment(\.cheinLang) private var lang
    @State private var remaining: [UUID: Double] = [:]
    @State private var touched: Bool = false
    @GestureState private var tracking: Bool = false
    @State private var drag: CGSize = .zero
    @State private var flungID: UUID? = nil
    @State private var flungOffset: CGSize = .zero
    @State private var seen: Set<UUID> = []
    @State private var resultKind: CheinResultHaptic = .success
    @State private var resultTicks: Int = 0

    public init(toasts: Binding<[CheinToast]>, edge: VerticalEdge = .top, visibleCount: Int = 3) {
        self._toasts = toasts
        self.edge = edge
        self.visibleCount = max(1, visibleCount)
    }

    private var towardEdge: CGFloat { edge == .top ? -1 : 1 }

    private var stackAnimation: Animation {
        reduceMotion ? Animation.easeOut(duration: 0.2) : CheinMotion.pop
    }

    private var insertion: AnyTransition {
        if reduceMotion {
            return AnyTransition.opacity
        }
        let from: Edge = edge == .top ? .top : .bottom
        return AnyTransition.move(edge: from).combined(with: .opacity)
    }

    public var body: some View {
        let live: [CheinToast] = toasts.filter { $0.id != flungID }
        ZStack(alignment: edge == .top ? .top : .bottom) {
            ForEach(Array(toasts.enumerated()), id: \.element.id) { index, toast in
                let depth: Int = depthOf(toast, in: live)
                let isFront: Bool = depth == 0 && toast.id != flungID
                let isFlung: Bool = toast.id == flungID
                let scale: CGFloat = isFlung ? 1 : 1 - 0.05 * CGFloat(min(depth, visibleCount))
                let peek: CGFloat = isFlung ? 0 : -towardEdge * 10 * CGFloat(min(depth, visibleCount - 1))
                let moved: CGSize = isFlung ? flungOffset : (isFront ? drag : CGSize.zero)
                let shown: Bool = isFlung || depth < visibleCount
                let layer: Double = isFlung ? 10_000 : Double(index)
                CheinToastCard(toast: toast)
                    .scaleEffect(scale, anchor: edge == .top ? UnitPoint.bottom : UnitPoint.top)
                    .offset(y: peek)
                    .offset(moved)
                    .opacity(shown ? 1 : 0)
                    .zIndex(layer)
                    .allowsHitTesting(isFront)
                    // With VoiceOver the timers stand still and there is no swipe: this closes the toast.
                    .accessibilityAction(named: closeLabel) { close(toast) }
                    .accessibilityHidden(!isFront)
                    .gesture(swipe(toast), including: isFront ? GestureMask.all : GestureMask.subviews)
                    .transition(insertion)
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(edge == .top ? .top : .bottom, 8)
        .animation(stackAnimation, value: toasts.map(\.id))
        .onChange(of: toasts.map(\.id)) { _, ids in
            arrived(ids)
        }
        .onAppear {
            arrived(toasts.map(\.id))
        }
        .onChange(of: tracking) { _, active in
            // The system took the touch away (no onEnded): the timers go on and the toast returns to its place.
            guard !active, touched else { return }
            touched = false
            withAnimation(stackAnimation) { drag = .zero }
        }
        .task(id: toasts.isEmpty) {
            await runTimers()
        }
        .cheinHaptic(resultKind.haptic, trigger: resultTicks)
    }

    private func depthOf(_ toast: CheinToast, in live: [CheinToast]) -> Int {
        guard let position = live.firstIndex(where: { $0.id == toast.id }) else { return 0 }
        return live.count - 1 - position
    }

    private func arrived(_ ids: [UUID]) {
        let fresh: [CheinToast] = toasts.filter { !seen.contains($0.id) }
        if let newest = fresh.last(where: { $0.resultHaptic != nil }), let result = newest.resultHaptic {
            resultKind = result
            resultTicks += 1
        }
        if voiceOver, let newest = fresh.last {
            let words = [newest.title, newest.message ?? ""].filter { !$0.isEmpty }
            AccessibilityNotification.Announcement(words.joined(separator: ", ")).post()
        }
        seen = Set(ids)
        remaining = remaining.filter { ids.contains($0.key) }
    }

    private var closeLabel: Text { Text(CheinCopy(zh: "关闭", en: "Close").text(lang)) }

    private func close(_ toast: CheinToast) {
        withAnimation(stackAnimation) {
            toasts.removeAll { $0.id == toast.id }
        }
    }

    private func runTimers() async {
        let tick: Double = 0.1
        while !Task.isCancelled && !toasts.isEmpty {
            try? await Task.sleep(for: .milliseconds(100))
            if Task.isCancelled { return }
            if touched || voiceOver || flungID != nil {
                continue
            }
            var expired: [UUID] = []
            for toast in toasts {
                let left: Double = (remaining[toast.id] ?? toast.duration) - tick
                remaining[toast.id] = left
                if left <= 0 {
                    expired.append(toast.id)
                }
            }
            if !expired.isEmpty {
                withAnimation(stackAnimation) {
                    toasts.removeAll { expired.contains($0.id) }
                }
            }
        }
    }

    private func swipe(_ toast: CheinToast) -> some Gesture {
        DragGesture(minimumDistance: 0)
            .updating($tracking) { _, state, _ in state = true }
            .onChanged { value in
                touched = true
                let t: CGSize = value.translation
                let toward: CGFloat = edge == .top ? min(t.height, 0) : max(t.height, 0)
                let away: CGFloat = edge == .top ? max(t.height, 0) : min(t.height, 0)
                drag = CGSize(width: t.width, height: toward + cheinRubberBand(away, dimension: 40))
            }
            .onEnded { value in
                touched = false
                let projected: CGSize = value.predictedEndTranslation
                let projectedToward: CGFloat = projected.height * towardEdge
                let sideways: Bool = abs(projected.width) > 140 && abs(projected.width) > abs(projected.height)
                let up: Bool = projectedToward > 60
                if sideways || up {
                    fling(toast, sideways: sideways, velocity: value.velocity)
                } else {
                    let dominant: Double = abs(drag.width) > abs(drag.height) ? Double(value.velocity.width) : Double(value.velocity.height)
                    let distance: Double = abs(drag.width) > abs(drag.height) ? Double(-drag.width) : Double(-drag.height)
                    withAnimation(reduceMotion ? nil : CheinSpring.pop.animation(distance: distance, velocity: dominant)) {
                        drag = .zero
                    }
                }
            }
    }

    private func fling(_ toast: CheinToast, sideways: Bool, velocity: CGSize) {
        let start: CGSize = drag
        drag = .zero
        if reduceMotion {
            withAnimation(stackAnimation) {
                toasts.removeAll { $0.id == toast.id }
            }
            return
        }
        flungID = toast.id
        flungOffset = start
        let target: CGSize
        let distance: Double
        let speed: Double
        if sideways {
            let direction: CGFloat = (velocity.width + start.width) < 0 ? -1 : 1
            target = CGSize(width: direction * 520, height: start.height)
            distance = Double(target.width - start.width)
            speed = Double(velocity.width)
        } else {
            target = CGSize(width: start.width, height: towardEdge * 220)
            distance = Double(target.height - start.height)
            speed = Double(velocity.height)
        }
        withAnimation(CheinSpring.glass.animation(distance: distance, velocity: speed)) {
            flungOffset = target
        }
        let id: UUID = toast.id
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(240))
            var quiet = Transaction()
            quiet.disablesAnimations = true
            withTransaction(quiet) {
                toasts.removeAll { $0.id == id }
                flungID = nil
                flungOffset = .zero
            }
        }
    }
}

private struct CheinToastCard: View {
    let toast: CheinToast

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: toast.symbol)
                .font(.system(size: 20, weight: .semibold))
                .foregroundStyle(toast.tint)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(toast.title)
                    .font(.chein(.subhead, weight: .semibold))
                    .foregroundStyle(CheinColor.textPrimary)
                if let message = toast.message, !message.isEmpty {
                    Text(message)
                        .font(.chein(.footnote))
                        .foregroundStyle(CheinColor.textSecondary)
                }
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
        .overlay(CheinRadius.continuous(CheinRadius.card).stroke(Color.white.opacity(0.08), lineWidth: 1))
        .shadow(color: Color.black.opacity(0.35), radius: 18, y: 8)
        .contentShape(CheinRadius.continuous(CheinRadius.card))
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Previews

private struct CheinToastDemo: View {
    @State private var toasts: [CheinToast]
    @State private var count: Int = 0
    let edge: VerticalEdge

    init(initial: [CheinToast], edge: VerticalEdge) {
        _toasts = State(initialValue: initial)
        self.edge = edge
    }

    var body: some View {
        VStack(spacing: 10) {
            Spacer()
            CheinButton("Info toast", kind: .secondary, haptic: .light) {
                count += 1
                toasts.append(CheinToast(title: "Link copied \(count)"))
            }
            CheinButton("Saved (success)", kind: .secondary, haptic: .light) {
                toasts.append(CheinToast(title: "Saved", message: "Your route is in Passport.", kind: .success))
            }
            CheinButton("Failed (error)", kind: .secondary, haptic: .light) {
                toasts.append(CheinToast(title: "Couldn’t pay", message: "Check your network and try again.", kind: .error))
            }
        }
        .padding(CheinSpace.side)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(CheinColor.ground)
        .overlay(alignment: edge == .top ? .top : .bottom) {
            CheinToastStack(toasts: $toasts, edge: edge)
        }
    }
}

#Preview("Toasts · empty") {
    CheinToastDemo(initial: [], edge: .top)
}

#Preview("Toasts · stacked (3)") {
    CheinToastDemo(
        initial: [
            CheinToast(title: "Queued", message: "Upload starts on Wi-Fi.", duration: 30),
            CheinToast(title: "Joined the club", kind: .success, duration: 30),
            CheinToast(title: "Ticket expires today", message: "Use it before 23:59.", kind: .warning, duration: 30),
        ],
        edge: .top
    )
}

#Preview("Toasts · bottom edge") {
    CheinToastDemo(initial: [CheinToast(title: "Couldn’t save", kind: .error, duration: 30)], edge: .bottom)
}
