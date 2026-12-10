import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

// Motion + haptics kit (E1). Spec: docs/release/motion-spec.md.
// Every moving piece is gated on Reduce Motion (system, in-app setting, or the DEBUG `--uitesting-reduce-motion`
// launch argument); the fallback is an instant change or a short cross-fade, never a slide or scale.

// MARK: - Haptics

/// The one haptics map. Pages never pick a generator themselves.
/// | case | use |
/// | `.selection` | tab change, chip / segment pick, pager page |
/// | `.success` | join, save, order paid, badge unlock, stamp |
/// | `.warning` | blocked action, validation stop |
/// | `.error` | wrong answer, rejected validation, lost CITY challenge (City Monopoly spec §5; validation stops stay `.warning`) |
/// | `.impactLight` | pull-to-refresh trigger, sheet detent snap |
/// | `.impactMedium` | primary commit (register, check-in) |
/// | `.impactHeavy` | GO press |
/// | `.impactRigid` | CITY defense held (City Monopoly spec §5) |
enum CYHaptics: Equatable, Sendable {
    case selection, success, warning, error, impactLight, impactMedium, impactHeavy, impactRigid

    var event: HapticEvent {
        switch self {
        case .selection: return .selection
        case .success: return .success
        case .warning: return .warning
        case .error: return .error
        case .impactLight: return .impactLight
        case .impactMedium: return .impactMedium
        case .impactHeavy: return .impactHeavy
        case .impactRigid: return .impactRigid
        }
    }

    var sensory: SensoryFeedback {
        switch self {
        case .selection: return .selection
        case .success: return .success
        case .warning: return .warning
        case .error: return .error
        case .impactLight: return .impact(weight: .light)
        case .impactMedium: return .impact(weight: .medium)
        case .impactHeavy: return .impact(weight: .heavy)
        case .impactRigid: return .impact(flexibility: .rigid)
        }
    }

    /// Imperative form routed through `HapticsService` with 120 ms cooldown and in-app/system gating.
    @MainActor func play() {
        UIKitHapticsDriver.ensureInstalled()
        HapticsService.shared.play(event)
    }
}

extension View {
    /// Declarative haptic routed through `HapticsService`: plays `haptic` whenever `trigger` changes.
    func cyHaptic<T: Equatable>(_ haptic: CYHaptics, trigger: T) -> some View {
        cyHapticEvent(haptic.event, trigger: trigger)
    }
    /// Plays `haptic` through `HapticsService` only for transitions accepted by `condition(old, new)`.
    func cyHaptic<T: Equatable>(_ haptic: CYHaptics, trigger: T, where condition: @escaping (T, T) -> Bool) -> some View {
        cyHapticEvent(haptic.event, trigger: trigger, where: condition)
    }
}

/// Typed Bool transitions for `cyHaptic(_:trigger:where:)` and `sensoryFeedback(_:trigger:condition:)` (coordinator
/// 04:20 compile rule: no untyped `{ old, new in }` closures in view bodies).
enum CYHapticTransition {
    /// false → true.
    static func turnedOn(_ old: Bool, _ new: Bool) -> Bool { !old && new }
    /// Any change that ends true.
    static func isOn(_ old: Bool, _ new: Bool) -> Bool { new }
    /// Any change that ends false.
    static func turnedOff(_ old: Bool, _ new: Bool) -> Bool { !new }
    /// Any change that ends with a value.
    static func isSet<Value>(_ old: Value?, _ new: Value?) -> Bool { new != nil }
    /// nil → a value.
    static func becameSet<Value>(_ old: Value?, _ new: Value?) -> Bool { old == nil && new != nil }
    /// The count went up.
    static func increased(_ old: Int, _ new: Int) -> Bool { new > old }
    /// Any change that ends non-empty (a new face, a new roll).
    static func nonEmpty<Value: Collection>(_ old: Value, _ new: Value) -> Bool { !new.isEmpty }
    /// A change from one value to another (not the first set, not a clear).
    static func bothSet<Value>(_ old: Value?, _ new: Value?) -> Bool { old != nil && new != nil }
}

// MARK: - Tokens

/// THE motion token set (docs/design-ref/DESIGN-MOTION-SPEC.md §6.2; table in docs/parity-g11/motion.md). Pages use
/// only these: no `.spring(` / `.easeOut(` / duration number outside `App/DesignSystem` (tools/check_design_lint.py).
///
/// | token | SwiftUI | use | Reduce Motion |
/// | `press` | spring 0.20, bounce 0 | touch-down, toggle, small indicator | 0.10 s dim, no scale |
/// | `snappy` | snappy 0.26, extra bounce 0.04 | icon swap, selection highlight | 0.15 s cross-fade |
/// | `smooth` | smooth 0.35, bounce 0 | panel, height, progress, layout move, number landing | 0.20 s cross-fade |
/// | `morph` | spring 0.42, bounce 0.12 | shared element, shape change (tab bar, card → detail) | 0.20 s cross-fade |
/// | `enter` | cubic (0.16, 1, 0.3, 1) 0.30 | something arrives | 0.20 s fade in |
/// | `exit` | cubic (0.7, 0, 0.84, 0) 0.18 | something leaves (always shorter than `enter`) | 0.15 s fade out |
/// | `celebrate` | spring 0.50, bounce 0.35 | celebration only: medal, finish, confetti | 0.20 s cross-fade |
///
/// Each token carries its own fallback (`CYMotion.Token.reduced`). `cyMotion(_:value:)`, `CYMotion.animate(_:reduceMotion:_:)`
/// and `CYMotion.token(_:reduceMotion:)` pick it; the catalogue in `CYMotionCatalog.swift` also drops the movement.
enum CYMotion {
    /// The seven curves as values, so a component can take "which token" as a parameter.
    enum Token: String, CaseIterable, Sendable {
        case press, snappy, smooth, morph, enter, exit, celebrate

        var animation: Animation {
            switch self {
            case .press: return CYMotion.press
            case .snappy: return CYMotion.snappy
            case .smooth: return CYMotion.smooth
            case .morph: return CYMotion.morph
            case .enter: return CYMotion.enter
            case .exit: return CYMotion.exit
            case .celebrate: return CYMotion.celebrate
            }
        }

        /// The Reduce Motion version of this token: a short fade, never a spring, never an overshoot.
        var reduced: Animation {
            switch self {
            case .press: return Animation.linear(duration: CYMotion.Duration.reducedPress)
            case .snappy, .exit: return Animation.easeOut(duration: CYMotion.Duration.reducedExit)
            case .smooth, .morph, .enter, .celebrate: return CYMotion.fade
            }
        }

        /// Reports a state (toggle, progress, height, landing number): must not overshoot (§6.1 rule 4).
        var overshoots: Bool { self == .morph || self == .celebrate || self == .snappy }

        func resolved(reduceMotion: Bool) -> Animation { reduceMotion ? reduced : animation }
    }

    enum Duration {
        static let instant: Double = 0.12    // press-down, chip tick, toggle
        static let quick: Double = 0.20      // fades, reveals, cross-fades, skeleton to content, tab swap
        static let standard: Double = 0.35   // list insert/delete, hero entrance, ring fill
        static let slow: Double = 0.60       // celebration land, flip, count-up
        /// Alias kept for existing callers; it is `standard` on the four-step grid.
        static let emphasized: Double = standard
        /// `.contentTransition(.numericText(value:))` roll of 积分, totals and stats (only on a real change).
        static let numericRoll: Double = 0.30
        /// Exits and hides are always shorter than the entrance (reveal 250 → hide 200).
        static let hide: Double = 0.20
        /// The hold ring: `linear(duration: 0.8)`; letting go early snaps back on `release`.
        static let hold: Double = 0.80
        /// `CYWave` single pass on 圈下了 / 拿下 (rare tier only).
        static let successWave: Double = 0.45
        /// Rent arriving: 0 → total in three steps.
        static let countUp: Double = 0.80
        /// §6.2 token lengths.
        static let press: Double = 0.20
        static let snappy: Double = 0.26
        static let smooth: Double = 0.35
        static let morph: Double = 0.42
        static let enter: Double = 0.30
        static let exit: Double = 0.18
        static let celebrate: Double = 0.50
        /// Reduce Motion fallbacks.
        static let reducedPress: Double = 0.10
        static let reducedExit: Double = 0.15
        /// A value that follows a sensor or a clock tick (compass needle, level band, timer ring).
        static let track: Double = 0.16
        /// A ring redrawn on every clock frame (timed challenge): short enough not to lag the clock.
        static let clock: Double = 0.05
        /// A keyframe that jumps to its value at once (the first frame of a flash).
        static let jump: Double = 0.001
        /// The lifetime of one particle burst (dust, confetti).
        static let burst: Double = 1.2
        /// Chance games: the coin or wheel spin, and a dice tumble or deck advance.
        static let spin: Double = 2.2
        static let tumble: Double = 0.9
        /// A sample route drawing itself on a map.
        static let routeDraw: Double = 2.0
        /// One turn of an idle 3D turntable (badge wall).
        static let turntable: Double = 12
        /// A once-per-second countdown bar: one linear second per tick.
        static let second: Double = 1.0
        /// A long reveal of a result number or a drawn route (count-up, score, fog report).
        static let reveal: Double = 1.0
        /// One sweep of the shimmer over an in-progress label.
        static let shimmer: Double = 1.4
        /// One half of a live ambient loop (breathing presence, drifting gradient).
        static let breathe: Double = 2.4
        /// One expanding ring of a live pulse (my location, waiting on a peer).
        static let pulse: Double = 1.8
        /// The edge glow: in, hold, out.
        static let glowIn: Double = 0.20
        static let glowHold: Double = 0.60
        static let glowOut: Double = 0.35
        /// A toast stays this long (with undo: `toastUndo`).
        static let toast: Double = 2.5
        static let toastUndo: Double = 4.0
        /// The submit button shows ✓ this long before it settles.
        static let doneHold: Double = 0.60
        /// Theme chapter transition (look.js `tx`): cover 0.46, swap, uncover 0.56; Reduce Motion: 0.2 cross-fade.
        static let themeCover: Double = 0.46
        static let themeUncover: Double = 0.56
        static let themeReduced: Double = 0.20
    }
    /// Delays measured from the cause (seconds).
    enum Delay {
        /// The deed band starts 250 ms after the photo starts moving (not after it lands).
        static let heroBand: Double = 0.25
        /// The success wave starts at the seal's contact.
        static let successWave: Double = 0.78
        /// An in-place Done holds 600 ms, then its sheet dismisses.
        static let sheetDismiss: Double = 0.60
        /// Moment beats.
        static let momentDeed: Double = 0.35
        static let momentSeal: Double = 0.60
        static let momentText: Double = 0.95
        static let momentActions: Double = 1.25
        /// A toast's trailing action (查看) enters 300 ms after its state change.
        static let toastAction: Double = 0.30
        /// The dice total rolls 400 ms after the die lands.
        static let totalRoll: Double = 0.40
        /// The second beat of one choreographed entrance (content after its container, ripple after the landing).
        static let beat: Double = 0.12
        /// Content that waits for its container to finish arriving (sheet body, history list after the hero).
        static let afterEnter: Double = 0.25
        /// The settle glow fades in 400 ms after the result lands.
        static let glow: Double = 0.40
        /// Onboarding copy: one line every 80 ms (§6.3).
        static let line: Double = 0.08
    }
    /// Staggers (seconds). `item` / `char` are the §6.2 tokens; the lists are the non-uniform short groups.
    enum Stagger {
        /// List entrance: 35 ms per item, the whole list inside 0.4 s.
        static let item: Double = 0.035
        static let itemCap: Double = 0.40
        /// Story title: 16 ms per character.
        static let char: Double = 0.016
        /// Moment chips: 0 / 50 / 90 ms.
        static let chips: [Double] = [0, 0.05, 0.09]
        /// Per digit, from the cause side; the whole number lands inside 300 ms.
        static let digit: Double = 0.045
        /// AI rewrite fields from the top: 0 / 40 / 70 / 90 ms.
        static let rewrite: [Double] = [0, 0.04, 0.07, 0.09]
        /// The delay of item `index` in a capped list (the last value repeats).
        static func delay(_ index: Int, in list: [Double] = chips) -> Double {
            guard let last = list.last else { return 0 }
            return index < list.count ? list[max(0, index)] : last
        }
        /// `stagger.item` for row `index`, capped so a long list never waits past `itemCap`.
        static func itemDelay(_ index: Int) -> Double { min(itemCap, Double(max(0, index)) * item) }
        /// `stagger.char` for character `index`.
        static func charDelay(_ index: Int) -> Double { Double(max(0, index)) * char }
    }
    enum Scale {
        /// Press dip. Never below 0.95.
        static let press: CGFloat = 0.97
        /// A centred modal enters from / leaves to this scale.
        static let modal: CGFloat = 0.96
        /// A selected map pin.
        static let pinSelected: CGFloat = 1.15
    }
    /// Blur radii for a content cross-switch (pt).
    enum Blur {
        static let subtle: CGFloat = 2
        static let soft: CGFloat = 4
        static let text: CGFloat = 8
    }
    /// Travel distances (pt): text swap, page slide, text rise.
    enum Distance {
        static let micro: CGFloat = 4
        static let base: CGFloat = 8
        static let medium: CGFloat = 12
    }

    // The seven tokens.

    /// Touch-down, toggle, small indicator. No bounce.
    static let press = Animation.spring(duration: Duration.press, bounce: 0)
    /// Icon swap, selection highlight.
    static let snappy = Animation.snappy(duration: Duration.snappy, extraBounce: 0.04)
    /// Panels, height, progress, layout moves, numbers landing. No bounce: it reports a state.
    static let smooth = Animation.smooth(duration: Duration.smooth)
    /// Shared element and shape change (tab bar expanding, card into detail).
    static let morph = Animation.spring(duration: Duration.morph, bounce: 0.12)
    /// Something arrives.
    static let enter = Animation.timingCurve(0.16, 1, 0.3, 1, duration: Duration.enter)
    /// Something leaves. Always shorter than `enter`.
    static let exit = Animation.timingCurve(0.7, 0, 0.84, 0, duration: Duration.exit)
    /// Celebration only: medal, finish, confetti. The one curve that bounces.
    static let celebrate = Animation.spring(duration: Duration.celebrate, bounce: 0.35)

    // Named helpers for what the seven curves do not cover (opacity only, live values, loops).

    /// Opacity or colour only, 0.20 s: a tone change, a dim, a plain cross-fade. Also the Reduce Motion fallback.
    static let fade = Animation.easeInOut(duration: Duration.quick)
    /// A value that follows a sensor or a clock tick (compass, level band, timer ring): linear, 0.16 s.
    static let track = Animation.linear(duration: Duration.track)
    /// A ring redrawn on every clock frame: linear, 0.05 s.
    static let clock = Animation.linear(duration: Duration.clock)
    /// A countdown bar that loses one step per second: linear, 1 s.
    static let second = Animation.linear(duration: Duration.second)
    /// A long reveal: count-up, score, drawn route, fog report. No bounce.
    static let reveal = Animation.smooth(duration: Duration.reveal)
    /// Live ambient loop (breathing presence, drifting gradient). Live state only; never start it under Reduce Motion.
    static let breathe = Animation.easeInOut(duration: Duration.breathe).repeatForever(autoreverses: true)
    /// Live pulse ring (my location, waiting on a peer). Live state only; never start it under Reduce Motion.
    static let pulse = Animation.easeOut(duration: Duration.pulse).repeatForever(autoreverses: false)
    /// The light that sweeps an in-progress label. Linear, loops.
    static let shimmer = Animation.linear(duration: Duration.shimmer).repeatForever(autoreverses: false)

    /// One pass of a light around or across a surface (edge glow comet, foil sheen): ease in-out, 0.45 s.
    static let sweep = Animation.easeInOut(duration: Duration.successWave)

    /// Linear progress over a time the caller owns (hold ring, audio position, a timed bar).
    static func progress(_ seconds: Double) -> Animation { Animation.linear(duration: max(0, seconds)) }
    /// A long move that decelerates into its resting place over a time the caller owns (wheel, slot, route camera).
    static func settle(_ seconds: Double) -> Animation { Animation.timingCurve(0.2, 0.62, 0.14, 1, duration: max(0, seconds)) }
    /// A move that accelerates away over a time the caller owns (the first half of a flip).
    static func accelerate(_ seconds: Double) -> Animation { Animation.easeIn(duration: max(0, seconds)) }
    /// `breathe` for item `index` of a group, each on its own period so the group never moves in step.
    static func breathe(index: Int) -> Animation {
        let slower = Double(abs(index) % 3) * 0.15
        return breathe.speed(1 - slower)
    }
    /// `reveal` over a time the caller owns (a replay leg, a score that scales with its size).
    static func revealOver(_ seconds: Double) -> Animation { Animation.smooth(duration: max(0, seconds)) }

    /// A dragged row settling with the gesture's release velocity handed over (interruptible, no jump on reverse).
    /// `relativeVelocity` is the release velocity divided by the distance still to travel.
    static func handoff(relativeVelocity: Double) -> Animation {
        let clamped = min(max(relativeVelocity, -20), 20)
        return Animation.interpolatingSpring(mass: 1, stiffness: 300, damping: 26, initialVelocity: clamped)
    }

    // Old names. They compile and point at the token that now does their job.

    @available(*, deprecated, renamed: "snappy")
    static var release: Animation { snappy }
    @available(*, deprecated, renamed: "smooth")
    static var standard: Animation { smooth }
    @available(*, deprecated, renamed: "enter")
    static var entrance: Animation { enter }
    @available(*, deprecated, renamed: "smooth")
    static var sheet: Animation { smooth }
    @available(*, deprecated, renamed: "morph")
    static var moment: Animation { morph }
    @available(*, deprecated, renamed: "celebrate")
    static var seal: Animation { celebrate }
    @available(*, deprecated, renamed: "morph")
    static var hero: Animation { morph }
    @available(*, deprecated, renamed: "smooth")
    static var numericRoll: Animation { smooth }
    @available(*, deprecated, renamed: "exit")
    static var hide: Animation { exit }
    @available(*, deprecated, renamed: "fade")
    static var reduced: Animation { fade }

    /// `animation` normally, the cross-fade when Reduce Motion is on. Prefer the token form below.
    static func resolve(_ animation: Animation, reduceMotion: Bool) -> Animation { reduceMotion ? fade : animation }
    /// The token, or its own Reduce Motion fallback. (Not an overload of `resolve`: `.smooth` would be ambiguous.)
    static func token(_ token: Token, reduceMotion: Bool) -> Animation { token.resolved(reduceMotion: reduceMotion) }

    /// `withAnimation` with a token and its fallback.
    static func animate(_ token: Token, reduceMotion: Bool, _ body: () -> Void) {
        withAnimation(token.resolved(reduceMotion: reduceMotion), body)
    }
    /// `animate` after a delay from the cause (`CYMotion.Delay`).
    static func animate(_ token: Token, delay: Double, reduceMotion: Bool, _ body: () -> Void) {
        let animation = token.resolved(reduceMotion: reduceMotion)
        withAnimation(reduceMotion ? animation : animation.delay(delay), body)
    }
}

// MARK: - Spring strengths (app and mini-program, cloud-1205 wallet-springs)

extension CYMotion {
    /// The three spring strengths the app shares with the mini-program (mass 1; motion-components prototype
    /// `SPRINGS`). They are the physics under the tokens' jobs, not a second token set: `soft` does `morph`'s job
    /// (large surfaces), `standard` does `snappy`'s (controls), `bouncy` the small pops (< 48 pt). The seven tokens
    /// keep their values; components in `App/DesignSystem` that need exact physics (velocity hand-off, two edges on
    /// two springs, a pop to a set peak) read these. Entrances may overshoot, exits never: exits are plain fades.
    enum Strength: String, CaseIterable, Sendable {
        /// 260 / 26: about 2 % overshoot. Ticket wallet, dialogs, toasts, the trailing edge of an indicator.
        case soft
        /// 400 / 30: about 3 to 5 %. Button release, the leading edge of an indicator, menus.
        case standard
        /// 300 / 20: about 10 %. Tab icon, heart, count badge.
        case bouncy

        var stiffness: Double {
            switch self {
            case .soft: return 260
            case .standard: return 400
            case .bouncy: return 300
            }
        }

        var damping: Double {
            switch self {
            case .soft: return 26
            case .standard: return 30
            case .bouncy: return 20
            }
        }

        /// Undamped angular frequency √k (mass 1).
        var omega: Double { stiffness.squareRoot() }
        /// c / 2√k.
        var dampingRatio: Double { damping / (2 * omega) }

        /// The same spring as a SwiftUI animation: response 2π/√k, damping fraction c/2√k.
        var animation: Animation {
            Animation.spring(response: 2 * Double.pi / omega, dampingFraction: dampingRatio)
        }

        /// This spring starting from a release velocity. `relativeVelocity` is the velocity divided by the distance
        /// still to travel (SwiftUI's unit for `initialVelocity`).
        func released(relativeVelocity: Double) -> Animation {
            let clamped = min(max(relativeVelocity, -20), 20)
            return Animation.interpolatingSpring(mass: 1, stiffness: stiffness, damping: damping, initialVelocity: clamped)
        }

        /// The animation for this strength, or the token's short fade under Reduce Motion.
        func resolved(reduceMotion: Bool) -> Animation { reduceMotion ? CYMotion.fade : animation }
    }

    /// The first 80 ms of a press (prototype `pressable`: cubic (0.2, 0, 0, 1)). The release is a `Strength` spring.
    static let pressIn = Animation.timingCurve(0.2, 0, 0, 1, duration: Duration.pressIn)

    /// cloud-1209 (springs items 5 to 9): how a pop-up leaves. A plain 150 ms ease-out, never a spring, so an exit
    /// never overshoots (motion plan: "Entrances may overshoot. Exits never do.").
    static let popupExit = Animation.easeOut(duration: Duration.popupExit)

    /// A changed count or balance pops to this scale and settles on the bouncy spring (motion plan: count badges).
    static let numberPopScale: CGFloat = 1.15
}

extension CYMotion.Duration {
    /// Press-down of a squashing button or a dipping tab icon.
    static let pressIn: Double = 0.08
    /// A dialog, dropdown or toast fading out (motion plan: "Exit stays a plain 150 ms fade").
    static let popupExit: Double = 0.15
}

/// One value moved by a `CYMotion.Strength` spring, solved in closed form so it can be drawn at any date
/// (`TimelineView`), caught where it is by a new touch, and retargeted without losing its velocity.
/// Units are the caller's (carousel steps, points). All three strengths are underdamped.
struct CYSpringRun: Equatable {
    var from: Double
    var velocity: Double
    var to: Double
    var start: Date
    var strength: CYMotion.Strength

    /// A run that is already at rest at `value`.
    static func rest(_ value: Double, strength: CYMotion.Strength = .soft) -> CYSpringRun {
        CYSpringRun(from: value, velocity: 0, to: value, start: .distantPast, strength: strength)
    }

    private func coefficients() -> (a: Double, b: Double, decay: Double, wd: Double) {
        let w0 = strength.omega
        let zeta = min(strength.dampingRatio, 0.999)
        let wd = w0 * (1 - zeta * zeta).squareRoot()
        let decay = zeta * w0
        let a = from - to
        let b = (velocity + decay * a) / wd
        return (a, b, decay, wd)
    }

    /// Position at `elapsed` seconds after `start`.
    func value(elapsed: Double) -> Double {
        let t = max(0, elapsed)
        let c = coefficients()
        return to + exp(-c.decay * t) * (c.a * cos(c.wd * t) + c.b * sin(c.wd * t))
    }

    /// Velocity (units per second) at `elapsed` seconds after `start`.
    func velocity(elapsed: Double) -> Double {
        let t = max(0, elapsed)
        let c = coefficients()
        let e = exp(-c.decay * t)
        return e * ((c.b * c.wd - c.decay * c.a) * cos(c.wd * t) - (c.a * c.wd + c.decay * c.b) * sin(c.wd * t))
    }

    /// Seconds until the motion stays within `epsilon` of the target.
    func settleTime(epsilon: Double) -> Double {
        let c = coefficients()
        let amplitude = (c.a * c.a + c.b * c.b).squareRoot()
        guard amplitude > epsilon, epsilon > 0 else { return 0 }
        return log(amplitude / epsilon) / c.decay
    }

    func value(at date: Date) -> Double { value(elapsed: date.timeIntervalSince(start)) }
    func velocity(at date: Date) -> Double { velocity(elapsed: date.timeIntervalSince(start)) }
    func isSettled(at date: Date, epsilon: Double) -> Bool {
        date.timeIntervalSince(start) >= settleTime(epsilon: epsilon)
    }

    /// A new run towards `target` that starts where this one is at `date`, at its velocity.
    func retargeted(to target: Double, strength: CYMotion.Strength, at date: Date) -> CYSpringRun {
        CYSpringRun(from: value(at: date), velocity: velocity(at: date), to: target, start: date, strength: strength)
    }
}

// MARK: - Token transitions

extension AnyTransition {
    /// Arrives with `enter` from `distance` below (fade only under Reduce Motion), leaves with `exit` as a fade.
    static func cyEnter(distance: CGFloat = CYMotion.Distance.base, reduceMotion: Bool) -> AnyTransition {
        let fadeIn = AnyTransition.opacity.animation(CYMotion.Token.enter.resolved(reduceMotion: reduceMotion))
        let fadeOut = AnyTransition.opacity.animation(CYMotion.Token.exit.resolved(reduceMotion: reduceMotion))
        if reduceMotion { return .asymmetric(insertion: fadeIn, removal: fadeOut) }
        let rise = AnyTransition.offset(y: distance).combined(with: .opacity)
        return .asymmetric(insertion: rise.animation(CYMotion.enter), removal: fadeOut)
    }

    /// A centred modal: scale from `Scale.modal` with a fade; fade only under Reduce Motion.
    static func cyModal(reduceMotion: Bool) -> AnyTransition {
        let fadeIn = AnyTransition.opacity.animation(CYMotion.Token.enter.resolved(reduceMotion: reduceMotion))
        let fadeOut = AnyTransition.opacity.animation(CYMotion.Token.exit.resolved(reduceMotion: reduceMotion))
        if reduceMotion { return .asymmetric(insertion: fadeIn, removal: fadeOut) }
        let pop = AnyTransition.scale(scale: CYMotion.Scale.modal).combined(with: .opacity)
        // cloud-1209: in on the soft spring (about 1 % past full size, once), out as a plain 150 ms fade and shrink.
        return .asymmetric(insertion: pop.animation(CYMotion.Strength.soft.animation),
                           removal: pop.animation(CYMotion.popupExit))
    }
}

extension View {
    /// A number that rolls in fixed-width digits when `value` really changes (xrefs-1 Adopt 3): `.monospacedDigit()`,
    /// `.contentTransition(.numericText(value:))` and `CYMotion.smooth`. Reduce Motion: the digits cross-fade.
    /// Never use it on a live counter (HUD timer, distance): those are plain tabular digits.
    func cyNumericRoll(_ value: Double) -> some View { modifier(CYNumericRoll(value: value)) }

    /// `.animation(_, value:)` that degrades to a cross-fade under Reduce Motion.
    func cyAnimation<V: Equatable>(_ animation: Animation = CYMotion.smooth, value: V) -> some View {
        modifier(CYAnimationModifier(animation: animation, value: value))
    }

    /// `.animation(token, value:)` with the token's own Reduce Motion fallback. The page form of every token.
    func cyMotion<V: Equatable>(_ token: CYMotion.Token, value: V) -> some View {
        modifier(CYMotionTokenModifier(token: token, delay: 0, value: value))
    }

    /// `cyMotion` delayed from its cause (`CYMotion.Delay`, `CYMotion.Stagger`). Reduce Motion: no delay.
    func cyMotion<V: Equatable>(_ token: CYMotion.Token, delay: Double, value: V) -> some View {
        modifier(CYMotionTokenModifier(token: token, delay: delay, value: value))
    }
}

private struct CYMotionTokenModifier<V: Equatable>: ViewModifier {
    let token: CYMotion.Token
    let delay: Double
    let value: V
    @QuestifyReduceMotion private var reduceMotion
    private var animation: Animation {
        let base = token.resolved(reduceMotion: reduceMotion)
        return reduceMotion || delay <= 0 ? base : base.delay(delay)
    }
    func body(content: Content) -> some View {
        content.animation(animation, value: value)
    }
}

private struct CYNumericRoll: ViewModifier {
    let value: Double
    @QuestifyReduceMotion private var reduceMotion
    /// cloud-1209 (springs item 9): a real change pops the number to `numberPopScale` in 80 ms, then the bouncy
    /// spring settles it. Reduce Motion: no pop, the digits cross-fade.
    @State private var pop: CGFloat = 1
    func body(content: Content) -> some View {
        content
            .monospacedDigit()
            .contentTransition(reduceMotion ? .opacity : .numericText(value: value))
            .animation(CYMotion.resolve(CYMotion.smooth, reduceMotion: reduceMotion), value: value)
            .scaleEffect(pop)
            .onChange(of: value) { old, new in
                guard !reduceMotion, old != new else { return }
                withAnimation(CYMotion.pressIn) {
                    pop = CYMotion.numberPopScale
                } completion: {
                    withAnimation(CYMotion.Strength.bouncy.animation) { pop = 1 }
                }
            }
    }
}

private struct CYAnimationModifier<V: Equatable>: ViewModifier {
    let animation: Animation
    let value: V
    @QuestifyReduceMotion private var reduceMotion
    func body(content: Content) -> some View {
        content.animation(CYMotion.resolve(animation, reduceMotion: reduceMotion), value: value)
    }
}

// MARK: - Press feedback

private struct CYPressHandledKey: EnvironmentKey { static let defaultValue = false }
extension EnvironmentValues {
    /// True inside a `CYPressableStyle` button, so kit cards do not scale a second time.
    var cyPressHandled: Bool {
        get { self[CYPressHandledKey.self] }
        set { self[CYPressHandledKey.self] = newValue }
    }
}

/// THE press feel: scale 0.97 on a 120 ms spring, released on a 250 ms spring. Reduce Motion: a dim, no scale.
/// Kit views (`CYImageCard`, `CYListRow`, `CYPillButton`) apply it themselves; use this style (or `.cyPressable()`)
/// for custom tappable cards.
struct CYPressableStyle: ButtonStyle {
    var scale: CGFloat = 0.97
    @QuestifyReduceMotion private var reduceMotion
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .environment(\.cyPressHandled, true)
            .cyPressEffect(configuration.isPressed && isEnabled, scale: scale, reduceMotion: reduceMotion)
    }
}

extension ButtonStyle where Self == CYPressableStyle {
    static var cyPressable: CYPressableStyle { CYPressableStyle() }
}

extension View {
    /// `.buttonStyle(CYPressableStyle())`.
    func cyPressable() -> some View { buttonStyle(CYPressableStyle()) }

    /// The shared scale/dim response for a pressed state.
    func cyPressEffect(_ pressed: Bool, scale: CGFloat = 0.97, reduceMotion: Bool) -> some View {
        self
            .scaleEffect(pressed && !reduceMotion ? scale : 1)
            .opacity(pressed && reduceMotion ? 0.7 : 1)
            .animation(CYMotion.token(.press, reduceMotion: reduceMotion), value: pressed)
    }

    /// Press feedback for kit views (`CYImageCard`, `CYListRow`, ...). Gesture-free: it reads the pressed state that an
    /// enclosing `CYPressButtonStyle` publishes, so it can never compete with a NavigationLink/Button/List tap (a
    /// simultaneous LongPressGesture here swallowed every List NavigationLink tap on the iOS 27 runtime). Without that
    /// style it does nothing and the parent's own highlight (List row, `.plain` dim) is the feedback.
    func cyPressTracking() -> some View { modifier(CYPressTracking()) }
}

private struct CYPressedKey: EnvironmentKey { static let defaultValue = false }
extension EnvironmentValues {
    /// True while the enclosing `CYPressButtonStyle` button is held down.
    var cyIsPressed: Bool {
        get { self[CYPressedKey.self] }
        set { self[CYPressedKey.self] = newValue }
    }
}

/// Publishes the button's pressed state to `cyPressTracking()` views in its label and draws nothing itself, so only the
/// kit card scales (not the label's surrounding chrome); disabled dims like `.plain`. Use it on Buttons/NavigationLinks outside a List row, or on
/// borderless buttons inside one; a List NavigationLink row keeps the system row highlight instead.
struct CYPressButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .opacity(isEnabled ? 1 : 0.5)
            .environment(\.cyIsPressed, configuration.isPressed && isEnabled)
    }
}

extension ButtonStyle where Self == CYPressButtonStyle {
    static var cyPressTracked: CYPressButtonStyle { CYPressButtonStyle() }
}

private struct CYPressTracking: ViewModifier {
    @Environment(\.cyIsPressed) private var pressed
    @Environment(\.cyPressHandled) private var handled
    @QuestifyReduceMotion private var reduceMotion

    func body(content: Content) -> some View {
        if handled {
            content
        } else {
            content.cyPressEffect(pressed, reduceMotion: reduceMotion)
        }
    }
}

// MARK: - Hero transition (card to detail)

extension View {
    /// Mark the card that a detail zooms out of. iOS 18+, and not under Reduce Motion; iOS 17 keeps the default push.
    func cyHeroSource<ID: Hashable>(_ id: ID, in namespace: Namespace.ID, cornerRadius: CGFloat = CYRadius.lg) -> some View {
        modifier(CYHeroSource(id: id, namespace: namespace, cornerRadius: cornerRadius))
    }
    /// Apply to the detail's root view. Pairs with `cyHeroSource` on the same `id` and namespace.
    func cyHeroDestination<ID: Hashable>(_ id: ID, in namespace: Namespace.ID) -> some View {
        modifier(CYHeroDestination(id: id, namespace: namespace))
    }
}

private struct CYHeroSource<ID: Hashable>: ViewModifier {
    let id: ID
    let namespace: Namespace.ID
    var cornerRadius: CGFloat = CYRadius.lg
    @QuestifyReduceMotion private var reduceMotion
    @State private var size: CGSize = .zero
    /// The clip never exceeds half the source's shorter side. The pill token (`CYRadius.pill`, 499.5) on a 44 pt button
    /// left the resting source invisible on iOS 27 (activity footer 立即报名, integ-r3 verify): the configuration also
    /// clips the resting source, and a radius that far past the shape does not clamp to a capsule there.
    private var clampedRadius: CGFloat {
        guard size.width > 0, size.height > 0 else { return min(cornerRadius, CYRadius.xl) }
        return min(cornerRadius, min(size.width, size.height) / 2)
    }
    @ViewBuilder func body(content: Content) -> some View {
        if #available(iOS 18.0, *), !reduceMotion {
            // matchedTransitionSource only accepts RoundedRectangle clips (not CYFoilClip): the .circular corner style
            // keeps radius = side / 2 a true circle (a .continuous one turns into a diamond).
            // No `.background` here: the configuration also applies to the resting source and replaced the seal's own fill.
            content
                .onGeometryChange(for: CGSize.self) { $0.size } action: { size = $0 }
                .matchedTransitionSource(id: id, in: namespace) { source in
                    source.clipShape(RoundedRectangle(cornerRadius: clampedRadius, style: .circular))
                }
        } else {
            content
        }
    }
}

private struct CYHeroDestination<ID: Hashable>: ViewModifier {
    let id: ID
    let namespace: Namespace.ID
    @QuestifyReduceMotion private var reduceMotion
    @ViewBuilder func body(content: Content) -> some View {
        if #available(iOS 18.0, *), !reduceMotion {
            content.navigationTransition(.zoom(sourceID: id, in: namespace))
        } else {
            content
        }
    }
}

// MARK: - Scroll-driven effects

extension View {
    /// Header artwork that stretches and scales when pulled down and parallaxes (moves at half speed) when scrolled up.
    /// Put it on the first view inside a `ScrollView`; pass the header's resting height.
    func cyHeroParallax(height: CGFloat) -> some View { modifier(CYHeroParallax(height: height)) }

    /// Cards in a vertical scroll ease in from 0.96 scale and 0.6 opacity at the screen edges. LazyVStack/ScrollView only.
    func cyScrollReveal() -> some View { modifier(CYScrollReveal()) }

    /// Pinned bar at the top of a scroll view. Material blur (solid surface under Reduce Transparency) that fades in
    /// once the content scrolls beneath it. Apply to the `ScrollView` / `List`.
    func cyStickyHeader<Header: View>(@ViewBuilder _ header: () -> Header) -> some View {
        modifier(CYStickyHeader(header: header()))
    }
}

private struct CYHeroParallax: ViewModifier {
    let height: CGFloat
    @QuestifyReduceMotion private var reduceMotion
    func body(content: Content) -> some View {
        if reduceMotion {
            content.frame(height: height)
        } else {
            content
                .frame(height: height)
                .visualEffect { view, proxy in
                    let y = proxy.frame(in: .scrollView).minY
                    let stretch = max(0, y)
                    let scale = 1 + stretch / max(height, 1)
                    return view
                        .scaleEffect(scale, anchor: .bottom)
                        .offset(y: y > 0 ? -stretch : -y * 0.5)
                }
        }
    }
}

private struct CYScrollReveal: ViewModifier {
    @QuestifyReduceMotion private var reduceMotion
    func body(content: Content) -> some View {
        if reduceMotion {
            content
        } else {
            content.scrollTransition(.animated(CYMotion.fade).threshold(.visible(0.15))) { view, phase in
                view
                    .opacity(phase.isIdentity ? 1 : 0.6)
                    .scaleEffect(phase.isIdentity ? 1 : 0.96)
            }
        }
    }
}

private struct CYStickyHeader<Header: View>: ViewModifier {
    let header: Header
    @State private var scrolled = false
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.cyPalette) private var palette

    func body(content: Content) -> some View {
        tracked(content)
            .safeAreaInset(edge: .top, spacing: 0) {
                header
                    .frame(maxWidth: .infinity)
                    .background {
                        ZStack {
                            if reduceTransparency { palette.bgElevated } else { Rectangle().fill(.ultraThinMaterial) }
                        }
                        .opacity(scrolled ? 1 : 0)
                        .overlay(alignment: .bottom) { Divider().opacity(scrolled ? 1 : 0) }
                        .ignoresSafeArea(edges: .top)
                    }
                    .cyAnimation(CYMotion.fade, value: scrolled)
            }
    }

    @ViewBuilder private func tracked(_ content: Content) -> some View {
        if #available(iOS 18.0, *) {
            content.onScrollGeometryChange(for: Bool.self) { $0.contentOffset.y + $0.contentInsets.top > 4 } action: { _, new in scrolled = new }
        } else {
            content.onAppear { scrolled = true }
        }
    }
}

// MARK: - List motion

/// Remembers which first-screen cards already appeared, so the stagger plays once per screen (hold in `@State`).
@MainActor final class CYStaggerGate {
    fileprivate var shown: Set<Int> = []
    init() {}
}

extension View {
    /// First screen of cards fades and rises in, 50 ms apart, for the first six items only and only once per `gate`.
    func cyStaggeredAppear(index: Int, gate: CYStaggerGate) -> some View {
        modifier(CYStaggeredAppear(index: index, gate: gate))
    }
    /// Insert: scale from 0.96 and fade. Delete: fade. Reduce Motion: fade only. Drive with `.cyAnimation(value: ids)`.
    func cyRowTransition() -> some View { modifier(CYRowTransition()) }
}

private struct CYStaggeredAppear: ViewModifier {
    static let maxItems = 6
    let index: Int
    let gate: CYStaggerGate
    @State private var visible: Bool
    @QuestifyReduceMotion private var reduceMotion

    init(index: Int, gate: CYStaggerGate) {
        self.index = index
        self.gate = gate
        _visible = State(initialValue: index >= Self.maxItems || gate.shown.contains(index))
    }

    func body(content: Content) -> some View {
        content
            .opacity(visible || reduceMotion ? 1 : 0)
            .offset(y: visible || reduceMotion ? 0 : 14)
            .onAppear {
                guard !visible else { return }
                gate.shown.insert(index)
                withAnimation(CYMotion.enter.delay(CYMotion.Stagger.itemDelay(index))) { visible = true }
            }
    }
}

private struct CYRowTransition: ViewModifier {
    @QuestifyReduceMotion private var reduceMotion
    func body(content: Content) -> some View {
        content.transition(reduceMotion ? .opacity : .asymmetric(insertion: .scale(scale: 0.96).combined(with: .opacity), removal: .opacity))
    }
}

/// Skeleton to content: a cross-blur of 2 pt on `smooth` (§6.3 "加载 → 内容"). Under Reduce Motion the swap is instant.
struct CYContentSwap<Skeleton: View, Content: View>: View {
    let isLoading: Bool
    @ViewBuilder var skeleton: () -> Skeleton
    @ViewBuilder var content: () -> Content
    @QuestifyReduceMotion private var reduceMotion

    var body: some View {
        ZStack {
            if isLoading {
                skeleton().transition(.cyBlurSwap(distance: 0, reduceMotion: reduceMotion))
            } else {
                content().transition(.cyBlurSwap(distance: 0, reduceMotion: reduceMotion))
            }
        }
        .animation(reduceMotion ? nil : CYMotion.smooth, value: isLoading)
    }
}

// MARK: - Pull to refresh

extension View {
    /// `.refreshable` with a light tick at release and a floor of 0.45 s so a fast reload never flashes the spinner.
    func cyRefreshable(_ action: @escaping @Sendable () async -> Void) -> some View {
        refreshable {
            await MainActor.run { CYHaptics.impactLight.play() }
            let start = ContinuousClock.now
            await action()
            let floor = Duration.milliseconds(450)
            let elapsed = ContinuousClock.now - start
            if elapsed < floor { try? await Task.sleep(for: floor - elapsed) }
        }
    }
}

// MARK: - Entrance

extension View {
    /// One-shot entrance: fade, small rise and scale from 0.9. Reduce Motion: appears at once.
    func cyEntrance(delay: Double = 0, scale: CGFloat = 0.9) -> some View { modifier(CYEntrance(delay: delay, scale: scale)) }
}

private struct CYEntrance: ViewModifier {
    let delay: Double
    let scale: CGFloat
    @State private var shown = false
    @QuestifyReduceMotion private var reduceMotion
    func body(content: Content) -> some View {
        content
            .opacity(shown || reduceMotion ? 1 : 0)
            .scaleEffect(shown || reduceMotion ? 1 : scale)
            .offset(y: shown || reduceMotion ? 0 : 10)
            .onAppear {
                guard !shown else { return }
                withAnimation(CYMotion.enter.delay(delay)) { shown = true }
            }
    }
}

/// `cyHeroSource` when the host supplied a namespace, otherwise nothing.
struct CYOptionalHeroSource<ID: Hashable>: ViewModifier {
    let id: ID
    let namespace: Namespace.ID?
    @ViewBuilder func body(content: Content) -> some View {
        if let namespace { content.cyHeroSource(id, in: namespace) } else { content }
    }
}


// MARK: - Shared hero namespace (continuity)

private struct CYHeroNamespaceKey: EnvironmentKey { static let defaultValue: Namespace.ID? = nil }

extension EnvironmentValues {
    /// The tab root's hero namespace. A host owns one `@Namespace`, publishes it with `cyHeroNamespace(_:)`, and every card
    /// below marks itself with `cyHeroSourceInherited(_:)` without threading the namespace through initializers.
    /// nil (previews, fixtures that do not publish one) means "no continuity": cards behave as plain buttons.
    var cyHeroNamespace: Namespace.ID? {
        get { self[CYHeroNamespaceKey.self] }
        set { self[CYHeroNamespaceKey.self] = newValue }
    }
}

extension View {
    func cyHeroNamespace(_ namespace: Namespace.ID) -> some View { environment(\.cyHeroNamespace, namespace) }

    /// `cyHeroSource` using the inherited namespace. `isEnabled: false` lets one of several copies of the same item opt out,
    /// so a namespace never holds two sources for one id.
    func cyHeroSourceInherited<ID: Hashable>(_ id: ID, isEnabled: Bool = true, cornerRadius: CGFloat = CYRadius.lg) -> some View {
        modifier(CYInheritedHeroSource(id: id, isEnabled: isEnabled, cornerRadius: cornerRadius))
    }

    /// `cyHeroDestination` plus the iOS 17 / Reduce-Motion-free fallback: where the zoom is unavailable the plain push gets
    /// a short rise-and-fade entrance so the detail still lands instead of snapping in.
    func cyHeroDestinationWithFallback<ID: Hashable>(_ id: ID, in namespace: Namespace.ID) -> some View {
        modifier(CYHeroFallbackEntrance()).cyHeroDestination(id, in: namespace)
    }

    /// Detail title that settles from just below its resting place while the hero zooms, so the card's title reads as
    /// travelling into the page title. Offset-led: the title never drops below half opacity, so it does not blink.
    func cyHeroTitleRise(delay: Double = 0.06) -> some View { modifier(CYHeroTitleRise(delay: delay)) }
}

private struct CYInheritedHeroSource<ID: Hashable>: ViewModifier {
    let id: ID
    let isEnabled: Bool
    let cornerRadius: CGFloat
    @Environment(\.cyHeroNamespace) private var namespace
    @ViewBuilder func body(content: Content) -> some View {
        if isEnabled, let namespace { content.cyHeroSource(id, in: namespace, cornerRadius: cornerRadius) } else { content }
    }
}

/// iOS 17 only (the zoom needs iOS 18): the detail enters with a short rise + fade. Reduce Motion: nothing.
private struct CYHeroFallbackEntrance: ViewModifier {
    @QuestifyReduceMotion private var reduceMotion
    @State private var shown = false
    @ViewBuilder func body(content: Content) -> some View {
        if #available(iOS 18.0, *) {
            content
        } else if reduceMotion {
            content
        } else {
            content
                .opacity(shown ? 1 : 0)
                .offset(y: shown ? 0 : 28)
                .onAppear {
                    guard !shown else { return }
                    withAnimation(CYMotion.enter) { shown = true }
                }
        }
    }
}

private struct CYHeroTitleRise: ViewModifier {
    let delay: Double
    @QuestifyReduceMotion private var reduceMotion
    @State private var settled = false
    func body(content: Content) -> some View {
        content
            .offset(y: settled || reduceMotion ? 0 : 16)
            .opacity(settled || reduceMotion ? 1 : 0.5)
            .onAppear {
                guard !settled else { return }
                withAnimation(CYMotion.enter.delay(delay)) { settled = true }
            }
    }
}


// MARK: - Zoom destination background

extension View {
    /// Page background for a zoom destination. On iOS 18 (zoom, no Reduce Motion) it starts transparent and fades in after the
    /// zoom has opened, so the destination never lays an opaque ink rounded blob over the source page while it is still
    /// visible. iOS 17 (plain push) and Reduce Motion get the opaque background at once: a sliding page must not be see-through.
    func cyHeroZoomPageBackground() -> some View { modifier(CYHeroZoomPageBackground()) }
}

private struct CYHeroZoomPageBackground: ViewModifier {
    @Environment(\.cyPalette) private var palette
    @QuestifyReduceMotion private var reduceMotion
    @State private var settled = false
    private var zooms: Bool { if #available(iOS 18.0, *) { return !reduceMotion } else { return false } }
    func body(content: Content) -> some View {
        content
            .background(palette.bgPage.ignoresSafeArea().opacity(zooms && !settled ? 0 : 1))
            .onAppear {
                guard zooms, !settled else { return }
                withAnimation(CYMotion.fade.delay(CYMotion.Duration.enter)) { settled = true }
            }
    }
}
