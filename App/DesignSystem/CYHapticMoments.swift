import SwiftUI

// Haptics by moment (docs/design-ref/DESIGN-MOTION-SPEC.md §6.5; table in docs/parity-g11/motion.md).
// A page names the moment; it never picks a generator. Every moment that `HapticsService` knows goes through it
// (system setting, in-app switch, 120 ms cooldown). `snap` and `step` have no UIKit generator, so they use the
// system `.sensoryFeedback` and stop when the in-app switch is off.

/// | moment | `.sensoryFeedback` | when |
/// | `select` | `.selection` | pick, switch, tab, chip |
/// | `primaryPress` | `.impact(weight: .light)` | the primary button goes down |
/// | `success` | `.success` | success, arrival, completion |
/// | `error` | `.error` | wrong answer, failure |
/// | `warning` | `.warning` | about to delete, blocked |
/// | `snap` | `.alignment` | a drag snaps to a guide or a side |
/// | `step` | `.increase` | a slider or stepper passes a notch |
/// | `medalDrop` | `.impact(weight: .heavy)` | a medal lands |
enum CYHapticMoment: String, CaseIterable, Sendable {
    case select, primaryPress, success, error, warning, snap, step, medalDrop

    /// The `HapticsService` event of this moment. `snap` and `step` fall back to the selection tick there.
    var haptic: CYHaptics {
        switch self {
        case .select, .snap, .step: return .selection
        case .primaryPress: return .impactLight
        case .success: return .success
        case .error: return .error
        case .warning: return .warning
        case .medalDrop: return .impactHeavy
        }
    }

    /// The system feedback named by the spec.
    var sensory: SensoryFeedback {
        switch self {
        case .select: return .selection
        case .primaryPress: return .impact(weight: .light)
        case .success: return .success
        case .error: return .error
        case .warning: return .warning
        case .snap: return .alignment
        case .step: return .increase
        case .medalDrop: return .impact(weight: .heavy)
        }
    }

    /// True for the two moments that only the system feedback can play.
    var usesSystemFeedback: Bool { self == .snap || self == .step }

    /// Imperative form (a button action, the end of a task).
    @MainActor func play() { haptic.play() }
}

/// The imperative helpers, one per row of §6.5.
@MainActor enum CYHaptic {
    static func select() { CYHapticMoment.select.play() }
    static func primaryPress() { CYHapticMoment.primaryPress.play() }
    static func success() { CYHapticMoment.success.play() }
    static func error() { CYHapticMoment.error.play() }
    static func warning() { CYHapticMoment.warning.play() }
    static func snap() { CYHapticMoment.snap.play() }
    static func step() { CYHapticMoment.step.play() }
    static func medalDrop() { CYHapticMoment.medalDrop.play() }
}

extension View {
    /// Plays `moment` whenever `trigger` changes.
    func cyFeedback<T: Equatable>(_ moment: CYHapticMoment, trigger: T) -> some View {
        modifier(CYHapticMomentModifier(moment: moment, trigger: trigger))
    }

    /// Plays `moment` for the changes that `condition(old, new)` accepts (see `CYHapticTransition`).
    func cyFeedback<T: Equatable>(_ moment: CYHapticMoment, trigger: T, where condition: @escaping (T, T) -> Bool) -> some View {
        cyHaptic(moment.haptic, trigger: trigger, where: condition)
    }
}

private struct CYHapticMomentModifier<T: Equatable>: ViewModifier {
    let moment: CYHapticMoment
    let trigger: T
    /// Advances only while haptics are allowed, so the system feedback honours the in-app switch too.
    @State private var tick = 0

    @ViewBuilder func body(content: Content) -> some View {
        if moment.usesSystemFeedback {
            content
                .onChange(of: trigger) { _, _ in
                    if HapticsService.shared.isEnabled { tick += 1 }
                }
                .sensoryFeedback(moment.sensory, trigger: tick)
        } else {
            content.cyHaptic(moment.haptic, trigger: trigger)
        }
    }
}
