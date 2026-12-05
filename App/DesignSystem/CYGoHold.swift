import Combine
import SwiftUI
import UIKit

/// GO press-and-hold (Night-city light, wave 3 / B4).
///
/// Hold the 72 pt pill for 600 ms: the lantern ring fills in three segments, so the two gaps read as ticks at 200 ms and
/// 400 ms (impactLight each), and the commit lands at 600 ms (impactHeavy). Releasing early drains the ring and cancels.
/// Reduce Motion replaces the hold with tap-to-start plus a confirmation. VoiceOver activation starts directly (a hold is
/// not an accessible gesture, and VoiceOver activation is already deliberate).
struct CYGoHoldPill: View {
    var enabled = true
    /// DEBUG fixtures drive a scripted press with this; live callers leave it false.
    var demoPress = false
    var onCommit: () -> Void

    static let holdDuration: Double = 0.6
    static let size = CGSize(width: 176, height: 72)

    @QuestifyReduceMotion private var reduceMotion
    @State private var progress: CGFloat = 0
    @State private var holding = false
    @State private var committed = false
    @State private var holdTask: Task<Void, Never>?
    @State private var tickA = 0
    @State private var tickB = 0
    @State private var commitTick = 0
    @State private var pulse: CGFloat = 1
    @State private var confirming = false

    var body: some View {
        VStack(spacing: CYSpacing.sm) {
            pill
            Text(reduceMotion ? "roam.go.hint.tap" : "roam.go.hint.hold")
                .cyText(.bodyMedium)
                .foregroundStyle(CYColor.textSecondary)
                .accessibilityHidden(true)
        }
        .confirmationDialog("roam.go.confirm.title", isPresented: $confirming, titleVisibility: .visible) {
            Button("roam.go.confirm.action") { onCommit() }
            Button("roam.go.confirm.cancel", role: .cancel) {}
        }
        .cyHaptic(.impactLight, trigger: tickA)
        .cyHaptic(.impactLight, trigger: tickB)
        .cyHaptic(.impactHeavy, trigger: commitTick)
        .onChange(of: demoPress) { _, pressed in pressed ? begin() : end() }
        .onDisappear { holdTask?.cancel() }
    }

    private var face: some View {
        Text("GO")
            .cyText(.dataXL)
            .foregroundStyle(.black)
            .frame(width: Self.size.width, height: Self.size.height)
            .background(Color.white, in: Capsule())
            .shadow(color: .black.opacity(0.4), radius: 16, y: 6)
            .overlay { if !reduceMotion { ring } }
            .scaleEffect((holding ? 0.96 : 1) * pulse)
            .animation(QuestifyMotion.press, value: holding)
            .contentShape(Capsule())
            .opacity(enabled ? 1 : 0.4)
    }

    @ViewBuilder private var pill: some View {
        if reduceMotion {
            Button { confirming = true } label: { face }
                .buttonStyle(.plain)
                .disabled(!enabled)
                .accessibilityIdentifier("roam.live.start")
                .accessibilityLabel(Text("GO"))
        } else {
            face
                .gesture(DragGesture(minimumDistance: 0)
                    .onChanged { value in
                        guard enabled else { return }
                        // Sliding well off the pill is a cancel, like lifting early.
                        if hypot(value.translation.width, value.translation.height) > 64 { end() } else if !holding && !committed { begin() }
                    }
                    .onEnded { _ in end() })
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(Text("GO"))
                .accessibilityHint(Text("roam.go.hint.hold"))
                .accessibilityAddTraits(.isButton)
                .accessibilityAction { if enabled { commit() } }
                .accessibilityIdentifier("roam.live.start")
                // Until the player has agreed, the dimmed pill reports itself as disabled (it was only drawn faded).
                .disabled(!enabled)
        }
    }

    /// Three arc segments around the capsule. The gaps are the two ticks.
    private var ring: some View {
        GoHoldRingShape(progress: progress)
            .stroke(CYNight.lantern, style: StrokeStyle(lineWidth: 4, lineCap: .round))
            .shadow(color: CYNight.lantern.opacity(0.7), radius: 8)
            .padding(-6)
            .allowsHitTesting(false)
    }

    private func begin() {
        guard enabled, !holding, !committed else { return }
        holding = true
        progress = 0
        withAnimation(CYMotion.progress(Self.holdDuration)) { progress = 1 }
        holdTask?.cancel()
        holdTask = Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(200))
            guard !Task.isCancelled else { return }
            tickA += 1; tick()
            try? await Task.sleep(for: .milliseconds(200))
            guard !Task.isCancelled else { return }
            tickB += 1; tick()
            try? await Task.sleep(for: .milliseconds(200))
            guard !Task.isCancelled else { return }
            commit()
        }
    }

    private func tick() {
        withAnimation(QuestifyMotion.press) { pulse = 1.035 }
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(110))
            withAnimation(QuestifyMotion.release) { pulse = 1 }
        }
    }

    private func end() {
        holdTask?.cancel()
        guard holding else { return }
        holding = false
        if !committed { withAnimation(CYMotion.press) { progress = 0 } }
    }

    private func commit() {
        guard !committed else { return }
        committed = true
        holding = false
        commitTick += 1
        onCommit()
        // Re-arm in case the commit was refused and the pill stays on screen.
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(700))
            committed = false
            progress = 0
        }
    }
}

/// 44 pt walking puck, bottom-right. The pill shrinks into it (shared `matchedGeometryEffect` id owned by the caller).
/// The slow lantern halo breathes on the same 2.2 s clock as the fog edge; Reduce Motion keeps it still.
struct CYGoPuck: View {
    @QuestifyReduceMotion private var reduceMotion

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 20.0, paused: reduceMotion)) { timeline in
            let phase = reduceMotion ? 0 : sin(timeline.date.timeIntervalSinceReferenceDate * 2 * .pi / 2.2)
            Image(systemName: "figure.walk")
                .font(.title3.weight(.heavy))
                .foregroundStyle(.black)
                .frame(width: 44, height: 44)
                .background(Color.white, in: Circle())
                .background {
                    Circle().fill(CYNight.lantern.opacity(0.30 + 0.12 * phase))
                        .frame(width: 44, height: 44).scaleEffect(1.45 + 0.08 * phase).blur(radius: 8)
                }
                .shadow(color: .black.opacity(0.35), radius: 10, y: 4)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("roam.go.puck.a11y"))
        .accessibilityIdentifier("roam.live.puck")
    }
}

/// One lantern ring that crosses the map from the puck once per commit, then stops (<= 850 ms). Not a shader: a Canvas
/// ring keeps the frame cost flat and the one-shader-at-a-time budget free. Reduce Motion and Low Power draw nothing.
struct CYGoWave: View {
    var trigger: Int
    @QuestifyReduceMotion private var reduceMotion
    @State private var start: Date?
    private let duration = 0.85

    var body: some View {
        TimelineView(.animation(paused: start == nil)) { timeline in
            Canvas { ctx, size in
                guard let start, !reduceMotion, CYLightBudget.shadersAllowed else { return }
                let t = min(max(timeline.date.timeIntervalSince(start) / duration, 0), 1)
                guard t < 1 else { return }
                let c = CGPoint(x: size.width / 2, y: size.height / 2)
                let ease = 1 - pow(1 - t, 3)
                for (lag, width, color, alpha) in [(0.0, 5.0, CYNight.lanternHot, 0.75), (0.12, 14.0, CYNight.lantern, 0.35)] {
                    let tt = max(0, ease - lag)
                    let r = tt * min(size.width, size.height) / 2
                    guard r > 1 else { continue }
                    ctx.stroke(Path(ellipseIn: CGRect(x: c.x - r, y: c.y - r, width: r * 2, height: r * 2)),
                               with: .color(color.opacity(alpha * (1 - t))), lineWidth: width * (1 - t * 0.6))
                }
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        .onChange(of: trigger) { _, _ in
            let now = Date()
            start = now
            Task { @MainActor in
                try? await Task.sleep(for: .milliseconds(900))
                if start == now { start = nil }
            }
        }
    }
}

/// The hold ring: the capsule outline filled by `progress` in three segments separated by small gaps.
private struct GoHoldRingShape: Shape {
    var progress: CGFloat
    var animatableData: CGFloat {
        get { progress }
        set { progress = newValue }
    }
    func path(in rect: CGRect) -> Path {
        let outline = Capsule().path(in: rect)
        var result = Path()
        for i in 0..<3 {
            let start = CGFloat(i) / 3
            let lo = start + 0.012
            let hi = start + 1.0 / 3 - 0.012
            let to = min(hi, start + max(0, min(progress - start, 1.0 / 3)))
            if to > lo { result.addPath(outline.trimmedPath(from: lo, to: to)) }
        }
        return result
    }
}

// MARK: - Hold to end (mini-program `END_HOLD_MS` / `RUN_HOLD_MS`)

/// Timings of the mini-program hold-to-end (pages/roam/index.js `onCenterHoldStart`, pages/play/index.js
/// `onRunHoldStart`): the first 180 ms of a press is still a tap; after that the fill runs for 3 s.
enum CYHoldToEndTiming {
    /// Before this a press is a tap, and nothing fills (MP `setTimeout(..., 180)`).
    static let arm: Double = 0.18
    /// The fill, once armed (MP `END_HOLD_MS` = `RUN_HOLD_MS` = 3000).
    static let hold: Double = 3.0
    /// Sliding this far off the control cancels, like lifting.
    static let slop: CGFloat = 64
    /// How long the "hold to end" hint stays after a short tap.
    static let hint: Double = 1.6
    /// A completed control re-arms after this, in case the end was refused and the control is still on screen.
    static let rearm: Double = 0.7

    enum Outcome: Equatable { case tap, cancelled, completed }

    /// What a press of `seconds` means. Only a press held through the arm delay and the whole fill ends anything.
    static func outcome(heldFor seconds: Double, hold: Double = CYHoldToEndTiming.hold) -> Outcome {
        if seconds < arm { return .tap }
        return seconds >= arm + hold ? .completed : .cancelled
    }

    /// Fill fraction after `seconds` of pressing: 0 through the arm delay, then linear to 1.
    static func progress(heldFor seconds: Double, hold: Double = CYHoldToEndTiming.hold) -> Double {
        guard hold > 0 else { return seconds >= arm ? 1 : 0 }
        return min(max((seconds - arm) / hold, 0), 1)
    }
}

/// What the control is doing, handed to its label so the caller draws the face.
enum CYHoldToEndPhase: Equatable {
    case idle
    /// A short tap: the label may say "hold to end" for a moment.
    case hint
    /// Armed and filling: the label says "release to cancel".
    case holding
    /// The hold ran to the end; `onComplete` has been called.
    case completed
}

/// Hold-to-end: one control for the roam end button and the play end row.
///
/// Press and keep holding: after 180 ms `progress` runs linearly from 0 to 1 over 3 s. Lifting (or sliding 64 pt
/// away, or the app leaving the foreground) cancels, and `progress` springs back from wherever it was. A hold that
/// runs to the end plays one heavy haptic and calls `onComplete`. A short tap never ends anything.
///
/// Accessible alternative, built in: VoiceOver activation, Switch Control and Reduce Motion do not hold. They call
/// `onConfirmFallback`, which the caller wires to its existing confirm sheet.
struct CYHoldToEnd<Face: View>: View {
    /// 0...1. The caller draws it (`CYHoldToEndRing`, `CYHoldToEndFill`).
    @Binding var progress: CGFloat
    var duration: Double = CYHoldToEndTiming.hold
    var enabled = true
    let accessibilityLabel: Text
    let accessibilityHint: Text
    /// The tap-and-confirm path (the confirm sheet) for VoiceOver, Switch Control and Reduce Motion.
    let onConfirmFallback: () -> Void
    /// The hold ran to the end. The hold is the confirmation.
    let onComplete: () -> Void
    @ViewBuilder var face: (CYHoldToEndPhase) -> Face

    @QuestifyReduceMotion private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase
    @State private var phase: CYHoldToEndPhase = .idle
    @State private var pressing = false
    @State private var holdTask: Task<Void, Never>?
    @State private var hintTask: Task<Void, Never>?
    @State private var completeTick = 0
    @State private var switchControl = UIAccessibility.isSwitchControlRunning

    var body: some View {
        Group {
            if reduceMotion || switchControl {
                Button { onConfirmFallback() } label: { face(.idle) }
                    .buttonStyle(.plain)
                    .disabled(!enabled)
                    .accessibilityLabel(accessibilityLabel)
            } else {
                face(phase)
                    .contentShape(Rectangle())
                    .opacity(enabled ? 1 : 0.4)
                    // The task below is the clock; this gesture only reports finger down / up. Its own minimum is
                    // set past the hold so `perform` has nothing to do.
                    .onLongPressGesture(minimumDuration: CYHoldToEndTiming.arm + duration + 1,
                                        maximumDistance: CYHoldToEndTiming.slop,
                                        perform: {},
                                        onPressingChanged: pressingChanged)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(accessibilityLabel)
                    .accessibilityHint(accessibilityHint)
                    .accessibilityAddTraits(.isButton)
                    .accessibilityAction { if enabled { onConfirmFallback() } }
                    .disabled(!enabled)
            }
        }
        .cyHaptic(.impactHeavy, trigger: completeTick)
        .onReceive(NotificationCenter.default.publisher(for: UIAccessibility.switchControlStatusDidChangeNotification)) { _ in
            switchControl = UIAccessibility.isSwitchControlRunning
        }
        // MP L05-035: a hold never finishes in the background.
        .onChange(of: scenePhase) { _, next in if next != .active { release() } }
        .onChange(of: enabled) { _, isEnabled in if !isEnabled { release() } }
        .onDisappear {
            holdTask?.cancel()
            hintTask?.cancel()
            progress = 0
        }
    }

    private func pressingChanged(_ isPressing: Bool) {
        if isPressing { press() } else { release() }
    }

    private func press() {
        guard enabled, !pressing, phase != .completed else { return }
        pressing = true
        hintTask?.cancel()
        holdTask?.cancel()
        let seconds = duration
        holdTask = Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(Int(CYHoldToEndTiming.arm * 1000)))
            guard !Task.isCancelled else { return }
            phase = .holding
            // Linear, like the mini-program's fill, and it starts from wherever a spring-back had got to.
            withAnimation(CYMotion.progress(seconds)) { progress = 1 }
            try? await Task.sleep(for: .milliseconds(Int(seconds * 1000)))
            guard !Task.isCancelled else { return }
            complete()
        }
    }

    private func release() {
        guard pressing else { return }
        pressing = false
        holdTask?.cancel()
        switch phase {
        case .completed:
            return
        case .holding:
            // Cancelled part-way: a spring that continues from the current value. No overshoot on the way out.
            phase = .idle
            withAnimation(CYMotion.smooth) { progress = 0 }
        case .idle, .hint:
            // A tap. Say how the control works, end nothing.
            phase = .hint
            hintTask = Task { @MainActor in
                try? await Task.sleep(for: .milliseconds(Int(CYHoldToEndTiming.hint * 1000)))
                guard !Task.isCancelled else { return }
                if phase == .hint { phase = .idle }
            }
        }
    }

    private func complete() {
        guard phase == .holding else { return }
        phase = .completed
        pressing = false
        completeTick += 1
        onComplete()
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(Int(CYHoldToEndTiming.rearm * 1000)))
            guard phase == .completed else { return }
            phase = .idle
            withAnimation(CYMotion.smooth) { progress = 0 }
        }
    }
}

/// The ring face of `CYHoldToEnd` (MP `.hold`): a faint track and a 4 pt arc that starts at 12 o'clock and runs
/// clockwise, 5 pt outside the button. The arc turns red when the hold completes (MP `.is-holdfull`).
struct CYHoldToEndRing: View {
    var progress: CGFloat
    var completed = false

    var body: some View {
        ZStack {
            Circle().stroke(Color.white.opacity(0.28), lineWidth: 4)
            Circle()
                .trim(from: 0, to: min(max(progress, 0), 1))
                .stroke(completed ? CYDS.Tone.danger : Color.white, style: StrokeStyle(lineWidth: 4, lineCap: .round))
                .rotationEffect(.degrees(-90))
        }
        .padding(-7)
        .opacity(progress > 0 ? 1 : 0)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// The row face of `CYHoldToEnd` (MP `.drow__hold`): a tint that grows from the leading edge across the row.
/// The caller clips it to the row's shape.
struct CYHoldToEndFill: View {
    var progress: CGFloat
    var tint: Color = Color.white.opacity(0.10)

    var body: some View {
        Rectangle()
            .fill(tint)
            .scaleEffect(x: min(max(progress, 0), 1), y: 1, anchor: .leading)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}
