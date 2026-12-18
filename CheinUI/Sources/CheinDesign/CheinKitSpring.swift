import SwiftUI

// Kits lane (12-17): velocity handoff shared by the kit-derived components (CheinSnapDrag, CheinToastStack).
// WWDC18 "Designing Fluid Interfaces": velocity is state — a settle must start at the gesture's release velocity.
// Additive only: the existing CheinMotion tokens are untouched; these helpers use the same response / damping pairs.

/// A spring described like the CheinMotion tokens (response, damping fraction), usable with a release velocity.
public struct CheinSpring: Sendable, Equatable {
    public let response: Double
    public let damping: Double

    public init(response: Double, damping: Double) {
        self.response = max(0.01, response)
        self.damping = max(0.01, damping)
    }

    /// Same values as `CheinMotion.sheet` (0.33 / 1.0) — a card or drawer landing on a stop.
    public static let sheet = CheinSpring(response: 0.33, damping: 1)
    /// Same values as `CheinMotion.pop` (0.36 / 0.78) — a small, lively return.
    public static let pop = CheinSpring(response: 0.36, damping: 0.78)
    /// Same values as `CheinMotion.glass` (0.24 / 1.0).
    public static let glass = CheinSpring(response: 0.24, damping: 1)
    /// Same values as `CheinMotion.swipeBackCancel` (0.36 / 0.84).
    public static let swipeBackCancel = CheinSpring(response: 0.36, damping: 0.84)

    var omega: Double { 2 * Double.pi / response }

    /// A SwiftUI animation for this spring that starts moving at `velocity` (points per second) over a move of
    /// `distance` points (target − current). Use for settles after a drag:
    /// `withAnimation(CheinSpring.sheet.animation(distance: target - offset, velocity: value.velocity.height)) { offset = target }`.
    public func animation(distance: Double, velocity: Double) -> Animation {
        let stiffness: Double = omega * omega
        let dampingCoefficient: Double = 2 * damping * omega
        let normalized: Double = abs(distance) < 0.5 ? 0 : velocity / distance
        let clamped: Double = min(max(normalized, -40), 40)
        return Animation.interpolatingSpring(
            mass: 1,
            stiffness: stiffness,
            damping: dampingCoefficient,
            initialVelocity: clamped
        )
    }

    /// Closed-form position of a unit-mass spring released at `from` with `velocity`, `time` seconds later.
    public func value(from: Double, to: Double, velocity: Double, time: Double) -> Double {
        let t: Double = max(0, time)
        let x0: Double = from - to
        let w: Double = omega
        if damping >= 1 {
            let x: Double = (x0 + (velocity + w * x0) * t) * exp(-w * t)
            return to + x
        }
        let wd: Double = w * (1 - damping * damping).squareRoot()
        let decay: Double = exp(-damping * w * t)
        let x: Double = decay * (x0 * cos(wd * t) + (velocity + damping * w * x0) / wd * sin(wd * t))
        return to + x
    }

    /// Seconds after which the spring is visually at rest (used to end a manually driven settle).
    public var settleDuration: Double {
        min(1.6, 8 / (min(damping, 1) * omega))
    }
}

/// Rubber band (iOS scroll-view feel): `overshoot` points past an end move the view by less and less.
public func cheinRubberBand(_ overshoot: CGFloat, dimension: CGFloat = 120) -> CGFloat {
    guard overshoot != 0, dimension > 0 else { return 0 }
    let sign: CGFloat = overshoot < 0 ? -1 : 1
    let x: CGFloat = abs(overshoot)
    let banded: CGFloat = (1 - 1 / (x * 0.55 / dimension + 1)) * dimension
    return sign * banded
}
