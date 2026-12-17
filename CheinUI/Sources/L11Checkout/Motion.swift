import SwiftUI
import CheinDesign

/// Staggered entrance used by lists in the prototype (`taUp` / `taIn` with `animation-delay: i * step`).
/// `fromX` slides in horizontally (`taIn`, 24 pt), otherwise rises vertically (`taUp`, 14 pt).
struct L11Stagger: ViewModifier {
    var index: Int
    var step: Double
    var fromX: Bool
    @State private var on = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content
            .opacity(on ? 1 : 0)
            .offset(x: on || fromX == false ? 0 : 24, y: on || fromX ? 0 : 14)
            .onAppear {
                guard on == false else { return }
                if reduceMotion {
                    on = true
                } else {
                    withAnimation(CheinMotion.push.delay(Double(index) * step)) { on = true }
                }
            }
    }
}

/// The prototype's `taShake` (0.4 s, ±5 pt at 20/40/60/80 %). Fires each time `trigger` grows,
/// so resetting a counter to 0 never shakes.
struct L11Shake: ViewModifier {
    var trigger: Int
    @State private var token = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        if reduceMotion {
            content
        } else {
            content
                .onChange(of: trigger) { old, new in
                    if new > old { token += 1 }
                }
                .keyframeAnimator(initialValue: CGFloat(0), trigger: token) { view, x in
                    view.offset(x: x)
                } keyframes: { _ in
                    LinearKeyframe(-5, duration: 0.08)
                    LinearKeyframe(5, duration: 0.08)
                    LinearKeyframe(-5, duration: 0.08)
                    LinearKeyframe(5, duration: 0.08)
                    LinearKeyframe(0, duration: 0.08)
                }
        }
    }
}

/// The prototype's `taRoll` on the pay-bar total: the new figure rises 40 % from below while fading in.
struct L11Roll: ViewModifier {
    var value: Double
    @State private var shift: CGFloat = 0
    @State private var fade: Double = 1
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content
            .offset(y: shift)
            .opacity(fade)
            .onChange(of: value) { _, _ in
                guard reduceMotion == false else { return }
                var start = Transaction()
                start.disablesAnimations = true
                withTransaction(start) {
                    shift = 10
                    fade = 0.2
                }
                withAnimation(CheinMotion.pop) {
                    shift = 0
                    fade = 1
                }
            }
    }
}

/// The prototype's `taPop` on result rings: scale .3 → 1 with the pop spring.
struct L11PopIn: ViewModifier {
    @State private var on = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content
            .scaleEffect(on ? 1 : 0.3)
            .opacity(on ? 1 : 0)
            .onAppear {
                if reduceMotion {
                    on = true
                } else {
                    withAnimation(CheinMotion.pop) { on = true }
                }
            }
    }
}

extension View {
    func l11PopIn() -> some View {
        modifier(L11PopIn())
    }

    func l11Stagger(_ index: Int, step: Double = 0.06, fromX: Bool = false) -> some View {
        modifier(L11Stagger(index: index, step: step, fromX: fromX))
    }

    func l11Shake(_ trigger: Int) -> some View {
        modifier(L11Shake(trigger: trigger))
    }

    func l11Roll(_ value: Double) -> some View {
        modifier(L11Roll(value: value))
    }
}

enum L11Feel {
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
