import SwiftUI
import CheinDesign

enum L04Feel {
    static func spring(response: Double, dampingFraction: Double, velocity: CGFloat) -> Animation {
        let omega = 2 * Double.pi / response
        let stiffness = omega * omega
        let damping = dampingFraction * 2 * omega
        return .interpolatingSpring(mass: 1, stiffness: stiffness, damping: damping, initialVelocity: Double(velocity))
    }

    /// 1:1 inside range. Past either end, resistance. Live finger only — the settled target stays inside the legal range.
    static func resist(_ raw: CGFloat, range: ClosedRange<CGFloat>) -> CGFloat {
        if raw < range.lowerBound {
            let past = range.lowerBound - raw
            return range.lowerBound - pow(past, 0.7)
        }
        if raw > range.upperBound {
            let past = raw - range.upperBound
            return range.upperBound + pow(past, 0.7)
        }
        return raw
    }
}

/// Motion pieces the prototype draws with CSS keyframes, rebuilt from CheinMotion springs.
/// Every modifier settles at its end state at once when Reduce Motion is on.

/// `rjin`: a card rises 16pt and fades in on a spring. `step` is the stagger between siblings
/// (history cards 0.06 s, anniversary cards 0.08 s).
struct L04Rise: ViewModifier {
    var index: Int = 0
    var step: Double = 0.08
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var on = false

    func body(content: Content) -> some View {
        content
            .opacity(on ? 1 : 0)
            .offset(y: on ? 0 : CheinSpace.side)
            .onAppear {
                if reduceMotion {
                    on = true
                } else {
                    withAnimation(CheinMotion.push.delay(Double(index) * step)) { on = true }
                }
            }
    }
}

extension View {
    func l04Rise(_ index: Int = 0, step: Double = 0.08) -> some View {
        modifier(L04Rise(index: index, step: step))
    }
}

/// `rppFill`: a progress bar grows from the leading edge to its value when it first appears.
struct L04GrowBar: View {
    var fraction: CGFloat
    var delay: Double = 0
    var tint: Color = CheinColor.primaryFill
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var grown = false

    var body: some View {
        GeometryReader { geo in
            let target = geo.size.width * min(1, max(0, fraction))
            ZStack(alignment: .leading) {
                Capsule().fill(CheinColor.secondaryFill)
                Capsule().fill(tint).frame(width: grown ? target : 0)
            }
        }
        .frame(height: CheinRadius.xs)
        .onAppear {
            if reduceMotion {
                grown = true
            } else {
                withAnimation(CheinMotion.push.delay(delay)) { grown = true }
            }
        }
        .accessibilityValue(Text("\(Int((fraction * 100).rounded()))%"))
    }
}

/// `rjsway`: the live camera frame drifts slowly (scale 1.08, a few points across) and back, forever.
struct L04Sway: ViewModifier {
    var active: Bool = true
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var out = false

    func body(content: Content) -> some View {
        content
            .scaleEffect(out ? 1.08 : 1)
            .offset(x: out ? -CheinRadius.xs : 0, y: out ? CheinRadius.xs * 0.75 : 0)
            .onAppear { start() }
            .onChange(of: active) { _, _ in start() }
    }

    private func start() {
        guard active, reduceMotion == false else {
            var still = Transaction()
            still.disablesAnimations = true
            withTransaction(still) { out = false }
            return
        }
        // CheinMotion.sheet slowed to the prototype's 6 s drift.
        withAnimation(CheinMotion.sheet.speed(0.06).repeatForever(autoreverses: true)) { out = true }
    }
}

/// Numbers that change in place roll like the system counters (export %, goal stepper, QR countdown).
extension View {
    func l04Counter(_ value: Int) -> some View {
        contentTransition(.numericText(value: Double(value)))
            .animation(CheinMotion.push, value: value)
    }
}

/// `.sk`: skeleton blocks fade in after 0.3 s (`skIn`) and a soft light band sweeps across them on a loop
/// (`sk 1.2s ease infinite`). Applied to the container that holds a page's skeleton shapes; the band is
/// masked to those shapes so the gaps stay dark.
struct L04Shimmer: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var shown = false
    @State private var phase: CGFloat = 0

    func body(content: Content) -> some View {
        content
            .overlay {
                GeometryReader { geo in
                    let band: CGFloat = geo.size.width * 0.6
                    let travel: CGFloat = geo.size.width + band
                    LinearGradient(
                        colors: [
                            CheinColor.textPrimary.opacity(0),
                            CheinColor.textPrimary.opacity(0.06),
                            CheinColor.textPrimary.opacity(0)
                        ],
                        startPoint: .leading,
                        endPoint: .trailing
                    )
                    .frame(width: band, height: geo.size.height)
                    .offset(x: -band + phase * travel)
                }
                .mask(content)
                .allowsHitTesting(false)
                .opacity(reduceMotion ? 0 : 1)
            }
            .opacity(shown ? 1 : 0)
            .onAppear {
                if reduceMotion {
                    shown = true
                    return
                }
                withAnimation(CheinMotion.glass.delay(0.3)) { shown = true }
                // CheinMotion.sheet slowed to the prototype's 1.2 s sweep, restarting from the leading edge.
                withAnimation(CheinMotion.sheet.speed(0.28).repeatForever(autoreverses: false)) { phase = 1 }
            }
            .accessibilityHidden(true)
    }
}

extension View {
    func l04Shimmer() -> some View {
        modifier(L04Shimmer())
    }
}
