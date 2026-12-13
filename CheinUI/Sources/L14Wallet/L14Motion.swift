import CheinDesign
import SwiftUI

// Lane motion that mirrors ticketing-b CSS:
// - `.ticketing-b-ins`: rise from 12pt below at 0.98 scale and fade in, on the lane spring.
// - `.ticketing-b-out`: slide 30pt left and fade while the row collapses.
// - `.ticketing-b-result .ring`: pop from 0.4 scale.
// All three fall back to a plain fade under Reduce Motion.

/// Inserted rows (load more, a new title) rise in. Removed rows slide left and fade.
struct L14RiseModifier: ViewModifier {
    let active: Bool

    func body(content: Content) -> some View {
        content
            .opacity(active ? 0 : 1)
            .scaleEffect(active ? 0.98 : 1)
            .offset(y: active ? CheinRadius.s : 0)
    }
}

struct L14OutModifier: ViewModifier {
    let active: Bool

    func body(content: Content) -> some View {
        content
            .opacity(active ? 0 : 1)
            .offset(x: active ? -CheinSpace.sectionTop : 0)
    }
}

extension AnyTransition {
    static var l14Rise: AnyTransition {
        .asymmetric(
            insertion: .modifier(active: L14RiseModifier(active: true), identity: L14RiseModifier(active: false)),
            removal: .opacity
        )
    }

    static var l14Row: AnyTransition {
        .asymmetric(
            insertion: .modifier(active: L14RiseModifier(active: true), identity: L14RiseModifier(active: false)),
            removal: .modifier(active: L14OutModifier(active: true), identity: L14OutModifier(active: false))
        )
    }
}

/// Plays the rise once when the view first appears (cards rendered with the page).
struct L14ArriveModifier: ViewModifier {
    var order = 0
    @State private var shown = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content
            .modifier(L14RiseModifier(active: !shown && !reduceMotion))
            .opacity(!shown && reduceMotion ? 0 : 1)
            .onAppear {
                guard !shown else { return }
                let motion = reduceMotion ? CheinMotion.glass : CheinMotion.pop.delay(Double(min(order, 6)) * 0.035)
                withAnimation(motion) { shown = true }
            }
    }
}

/// Result ring: scale from 0.4 with the bouncy spring.
struct L14PopInModifier: ViewModifier {
    @State private var shown = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content
            .scaleEffect(shown || reduceMotion ? 1 : 0.4)
            .opacity(shown ? 1 : 0)
            .onAppear {
                withAnimation(reduceMotion ? CheinMotion.glass : CheinMotion.pop) { shown = true }
            }
    }
}

extension View {
    func l14Arrive(_ order: Int = 0) -> some View { modifier(L14ArriveModifier(order: order)) }
    func l14PopIn() -> some View { modifier(L14PopInModifier()) }
}
