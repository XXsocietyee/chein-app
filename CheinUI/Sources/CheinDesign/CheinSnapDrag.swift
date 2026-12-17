import SwiftUI

// Kits lane (12-17) — Apple-feel findings 2, 3, 5, after Vaul (Emil Kowalski's drawer with velocity snap points).
// - Follows the finger 1:1; rubber-bands past the first / last stop (resistance, not a hard stop).
// - On release the target is the stop nearest the PROJECTED end (`predictedEndTranslation`), so a fast flick skips
//   ahead or dismisses; a slow release settles to the nearest stop.
// - The settle is a CheinSpring that starts at the release velocity (closed-form spring driven by a TimelineView,
//   so the current position is always known).
// - Interruptible: a new touch during a settle takes over from the on-screen position.
// - ONE haptic when the view enters a stop's snap zone (`.selection` for small stops, `.rigid` for a card landing),
//   while dragging or at the moment the settle reaches the zone — never per frame.
// - Reduce Motion: the view jumps to the chosen stop (no spring), the haptic still fires once.

/// Draggable with snap points. Stops are offsets in points along the axis (e.g. a drawer: `[0, 260, 420]` where
/// 0 = fully open). Larger offsets are further down / right; with `onDismiss`, a flick past the largest stop by more
/// than `dismissDistance` dismisses.
public struct CheinSnapDrag: ViewModifier {
    public enum Axis: Sendable, Equatable {
        case vertical
        case horizontal
    }

    /// The haptic fired once when a stop's zone is entered.
    public enum Landing: Sendable, Equatable {
        /// `.selection` — small stops (slider ticks, chips, small detents).
        case selection
        /// `.rigid` impact — a card or drawer landing.
        case rigid
    }

    private struct Settle: Equatable {
        var from: Double
        var to: Double
        var velocity: Double
        var start: Date
        var isDismiss: Bool
        var zoneEntry: Double?
        var ticksOnEntry: Bool
    }

    private let stops: [CGFloat]
    @Binding private var selection: Int
    private let axis: Axis
    private let landing: Landing
    private let zone: CGFloat
    private let spring: CheinSpring
    private let dismissDistance: CGFloat
    private let onDismiss: (() -> Void)?

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var dragPosition: CGFloat? = nil
    @State private var dragBase: CGFloat = 0
    @State private var dragStart: CGPoint? = nil
    @State private var settle: Settle? = nil
    @State private var held: CGFloat? = nil
    @State private var selfSet: Int? = nil
    @State private var settleID: Int = 0
    @State private var zoneIndex: Int? = nil
    @State private var ticks: Int = 0
    @GestureState private var touching: Bool = false

    public init(
        stops: [CGFloat],
        selection: Binding<Int>,
        axis: Axis = .vertical,
        landing: Landing = .rigid,
        zone: CGFloat = 16,
        spring: CheinSpring = .sheet,
        dismissDistance: CGFloat = 90,
        onDismiss: (() -> Void)? = nil
    ) {
        let sorted: [CGFloat] = stops.sorted()
        self.stops = sorted.isEmpty ? [0] : sorted
        self._selection = selection
        self.axis = axis
        self.landing = landing
        self.zone = max(1, zone)
        self.spring = spring
        self.dismissDistance = dismissDistance
        self.onDismiss = onDismiss
    }

    private var lowest: CGFloat { stops[0] }
    private var highest: CGFloat { stops[stops.count - 1] }

    private var restingIndex: Int {
        min(max(selection, 0), stops.count - 1)
    }

    private func position(at date: Date) -> CGFloat {
        if let dragPosition {
            return dragPosition
        }
        if let settle {
            let t: Double = date.timeIntervalSince(settle.start)
            if t >= spring.settleDuration {
                return CGFloat(settle.to)
            }
            return CGFloat(spring.value(from: settle.from, to: settle.to, velocity: settle.velocity, time: t))
        }
        if let held {
            return held
        }
        return stops[restingIndex]
    }

    private func component(_ size: CGSize) -> CGFloat {
        axis == .vertical ? size.height : size.width
    }

    private func banded(_ raw: CGFloat) -> CGFloat {
        if raw < lowest {
            return lowest + cheinRubberBand(raw - lowest)
        }
        if raw > highest {
            if onDismiss != nil {
                return raw
            }
            return highest + cheinRubberBand(raw - highest)
        }
        return raw
    }

    private func zoneHit(_ value: CGFloat) -> Int? {
        for (index, stop) in stops.enumerated() where abs(value - stop) <= zone {
            return index
        }
        return nil
    }

    private func nearestIndex(_ value: CGFloat) -> Int {
        var best: Int = 0
        var bestDistance: CGFloat = .greatestFiniteMagnitude
        for (index, stop) in stops.enumerated() {
            let distance: CGFloat = abs(value - stop)
            if distance < bestDistance {
                bestDistance = distance
                best = index
            }
        }
        return best
    }

    /// First moment (seconds) the spring is within the snap zone of its target.
    private func zoneEntryTime(from: Double, to: Double, velocity: Double) -> Double? {
        if abs(from - to) <= Double(zone) {
            return nil
        }
        var t: Double = 0
        let step: Double = 1.0 / 120.0
        while t < spring.settleDuration {
            t += step
            let x: Double = spring.value(from: from, to: to, velocity: velocity, time: t)
            if abs(x - to) <= Double(zone) {
                return t
            }
        }
        return spring.settleDuration
    }

    private func startSettle(from: CGFloat, to: CGFloat, velocity: CGFloat, isDismiss: Bool, tick: Bool) {
        let entry: Double? = tick ? zoneEntryTime(from: Double(from), to: Double(to), velocity: Double(velocity)) : nil
        if tick && entry == nil {
            // Already inside the zone at release: the landing is now.
            ticks += 1
        }
        settle = Settle(
            from: Double(from),
            to: Double(to),
            velocity: Double(velocity),
            start: Date(),
            isDismiss: isDismiss,
            zoneEntry: entry,
            ticksOnEntry: tick && entry != nil
        )
        settleID += 1
    }

    private var drag: some Gesture {
        DragGesture(minimumDistance: 4, coordinateSpace: .global)
            .updating($touching) { _, state, _ in
                state = true
            }
            .onChanged { value in
                var base: CGFloat = dragBase
                var previousZone: Int? = zoneIndex
                if dragStart != value.startLocation {
                    // A new touch: take over from wherever the view is on screen right now (mid-settle too).
                    base = position(at: Date())
                    previousZone = zoneHit(base)
                    dragStart = value.startLocation
                    dragBase = base
                    settle = nil
                    held = nil
                    settleID += 1
                }
                let next: CGFloat = banded(base + component(value.translation))
                dragPosition = next
                let hit: Int? = zoneHit(next)
                if hit != previousZone {
                    if hit != nil {
                        ticks += 1
                    }
                    zoneIndex = hit
                }
            }
            .onEnded { value in
                let current: CGFloat = dragPosition ?? position(at: Date())
                let velocity: CGFloat = component(value.velocity)
                let projected: CGFloat = dragBase + component(value.predictedEndTranslation)
                dragPosition = nil
                dragStart = nil

                if let onDismiss, projected > highest + dismissDistance, current > highest {
                    zoneIndex = nil
                    if reduceMotion {
                        settle = nil
                        held = current
                    } else {
                        let away: CGFloat = max(projected, current + 600)
                        startSettle(from: current, to: away, velocity: velocity, isDismiss: true, tick: false)
                    }
                    onDismiss()
                    return
                }

                let target: Int = nearestIndex(min(max(projected, lowest), highest))
                let alreadyThere: Bool = zoneIndex == target
                zoneIndex = target
                if reduceMotion {
                    settle = nil
                    if !alreadyThere {
                        ticks += 1
                    }
                } else {
                    startSettle(from: current, to: stops[target], velocity: velocity, isDismiss: false, tick: !alreadyThere)
                }
                if selection != target {
                    selfSet = target
                    selection = target
                }
            }
    }

    public func body(content: Content) -> some View {
        TimelineView(.animation(minimumInterval: nil, paused: settle == nil || reduceMotion)) { context in
            let p: CGFloat = position(at: context.date)
            content
                .offset(x: axis == .horizontal ? p : 0, y: axis == .vertical ? p : 0)
        }
        .gesture(drag)
        .onChange(of: touching) { _, isTouching in
            // The system cancelled the drag (no onEnded): settle back to the current stop.
            if !isTouching, let stuck = dragPosition {
                dragPosition = nil
                dragStart = nil
                if !reduceMotion {
                    startSettle(from: stuck, to: stops[restingIndex], velocity: 0, isDismiss: false, tick: false)
                }
            }
        }
        .onChange(of: selection) { _, newValue in
            // Selection changed from outside (a button, VoiceOver): settle there.
            if selfSet == newValue {
                // Set by our own release: the settle (and its haptic) is already running.
                selfSet = nil
                return
            }
            selfSet = nil
            let index: Int = min(max(newValue, 0), stops.count - 1)
            if dragPosition != nil {
                return
            }
            if let settle, settle.to == Double(stops[index]), !settle.isDismiss {
                return
            }
            let from: CGFloat = position(at: Date())
            held = nil
            zoneIndex = index
            if reduceMotion {
                settle = nil
                ticks += 1
            } else {
                startSettle(from: from, to: stops[index], velocity: 0, isDismiss: false, tick: true)
            }
        }
        .task(id: settleID) {
            guard let current = settle else { return }
            var waited: Double = 0
            if let entry = current.zoneEntry, current.ticksOnEntry {
                try? await Task.sleep(for: .milliseconds(Int(entry * 1000)))
                if Task.isCancelled { return }
                ticks += 1
                waited = entry
            }
            let rest: Double = max(0, spring.settleDuration - waited)
            try? await Task.sleep(for: .milliseconds(Int(rest * 1000) + 16))
            if Task.isCancelled { return }
            if current.isDismiss {
                // Stay where the flick left it (the owner removes the view) without keeping the frame clock running.
                held = CGFloat(current.to)
            }
            settle = nil
        }
        .cheinHaptic(landing == .selection ? .selection : .rigid, trigger: ticks)
        .accessibilityAdjustableAction { direction in
            switch direction {
            case .increment:
                selection = max(restingIndex - 1, 0)
            case .decrement:
                selection = min(restingIndex + 1, stops.count - 1)
            @unknown default:
                break
            }
        }
    }
}

extension View {
    /// Vaul-style draggable with snap points (see `CheinSnapDrag`).
    public func cheinSnapDrag(
        stops: [CGFloat],
        selection: Binding<Int>,
        axis: CheinSnapDrag.Axis = .vertical,
        landing: CheinSnapDrag.Landing = .rigid,
        zone: CGFloat = 16,
        spring: CheinSpring = .sheet,
        dismissDistance: CGFloat = 90,
        onDismiss: (() -> Void)? = nil
    ) -> some View {
        modifier(
            CheinSnapDrag(
                stops: stops,
                selection: selection,
                axis: axis,
                landing: landing,
                zone: zone,
                spring: spring,
                dismissDistance: dismissDistance,
                onDismiss: onDismiss
            )
        )
    }
}

// MARK: - Previews

private struct CheinSnapDrawerDemo: View {
    @State private var stop: Int
    @State private var isShown: Bool = true
    let dismissable: Bool

    init(stop: Int, dismissable: Bool) {
        _stop = State(initialValue: stop)
        self.dismissable = dismissable
    }

    var body: some View {
        ZStack(alignment: .bottom) {
            CheinColor.ground.ignoresSafeArea()
            VStack(spacing: 12) {
                Text("stop \(stop)")
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.textSecondary)
                if !isShown {
                    CheinButton("Show drawer", kind: .secondary, haptic: .light) {
                        stop = 1
                        isShown = true
                    }
                    .padding(.horizontal, CheinSpace.side)
                }
            }
            .frame(maxHeight: .infinity, alignment: .top)
            .padding(.top, 60)
            if isShown {
                VStack(spacing: 14) {
                    Capsule().fill(CheinColor.textTertiary).frame(width: 36, height: 5).padding(.top, 8)
                    Text("Drawer").font(.chein(.title3, weight: .semibold))
                    Text("Drag or flick — snaps to 3 stops").font(.chein(.footnote))
                        .foregroundStyle(CheinColor.textSecondary)
                    Spacer()
                }
                .foregroundStyle(CheinColor.textPrimary)
                .frame(maxWidth: .infinity)
                .frame(height: 560)
                .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.sheet))
                .cheinSnapDrag(
                    stops: [0, 260, 420],
                    selection: $stop,
                    onDismiss: dismissable ? { isShown = false } : nil
                )
                .transition(.opacity)
            }
        }
        .animation(CheinMotion.sheet, value: isShown)
    }
}

private struct CheinSnapSliderDemo: View {
    @State private var stop: Int = 2

    var body: some View {
        VStack(spacing: 20) {
            Text("Step \(stop + 1) of 5").font(.chein(.body, weight: .semibold))
                .foregroundStyle(CheinColor.textPrimary)
            ZStack(alignment: .leading) {
                Capsule().fill(CheinColor.secondaryFill).frame(width: 264, height: 6)
                Circle()
                    .fill(CheinColor.primaryFill)
                    .frame(width: 28, height: 28)
                    .cheinSnapDrag(
                        stops: [0, 59, 118, 177, 236],
                        selection: $stop,
                        axis: .horizontal,
                        landing: .selection,
                        zone: 10,
                        spring: .pop
                    )
            }
            .frame(width: 264, alignment: .leading)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(CheinColor.ground)
    }
}

#Preview("Snap drag · drawer, half") {
    CheinSnapDrawerDemo(stop: 1, dismissable: false)
}

#Preview("Snap drag · drawer, open") {
    CheinSnapDrawerDemo(stop: 0, dismissable: false)
}

#Preview("Snap drag · drawer, flick to dismiss") {
    CheinSnapDrawerDemo(stop: 2, dismissable: true)
}

#Preview("Snap drag · slider stops") {
    CheinSnapSliderDemo()
}
