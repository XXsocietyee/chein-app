import CheinDesign
import SwiftUI

/// The glass key drawn natively. The prototype plays baked webp frames (membership: a 24-frame
/// sprite every 2.4 s; reveal: 28 intro frames at 166 ms, then 24 idle frames at 125 ms on loop).
/// The lane cannot ship those images, so the same timeline drives a turning SF key.
struct L12KeyArt: View {
    enum Mode {
        /// membership hero: one full turn every 2.4 s, forever
        case spin
        /// reveal: 4.65 s intro (grows in and turns twice, easing out), then the idle loop
        case intro
        /// reveal after the intro / active state: 3 s sway and bob loop
        case idle
    }

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let mode: Mode
    var size: CGFloat = CheinSpace.rowHeight
    @State private var start = Date()

    var body: some View {
        TimelineView(.animation(minimumInterval: nil, paused: reduceMotion)) { context in
            let t = context.date.timeIntervalSince(start)
            let pose = L12KeyArt.pose(mode: mode, time: reduceMotion ? 0 : t)
            glyph
                .scaleEffect(pose.scale)
                .rotation3DEffect(.degrees(pose.turn), axis: (x: 0, y: 1, z: 0), perspective: 0.6)
                .offset(y: pose.lift)
                .opacity(pose.alpha)
        }
        .frame(width: size * 2, height: size * 2)
        .accessibilityHidden(true)
        .onAppear { start = Date() }
    }

    private var glyph: some View {
        Image(systemName: "key.fill")
            .resizable()
            .scaledToFit()
            .frame(width: size, height: size)
            .rotationEffect(.degrees(-35))
            .foregroundStyle(
                LinearGradient(
                    colors: [CheinColor.textPrimary, CheinColor.warning, CheinColor.warning.opacity(0.55)],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            )
            .shadow(color: CheinColor.warning.opacity(0.45), radius: size / 4)
    }

    static let introLength: TimeInterval = 4.65

    struct Pose {
        var scale: CGFloat = 1
        var turn: Double = 0
        var lift: CGFloat = 0
        var alpha: Double = 1
    }

    static func pose(mode: Mode, time: TimeInterval) -> Pose {
        switch mode {
        case .spin:
            let p = time.truncatingRemainder(dividingBy: 2.4) / 2.4
            return Pose(turn: p * 360)
        case .intro where time < introLength:
            let p = time / introLength
            let ease = 1 - pow(1 - p, 3)
            return Pose(
                scale: 0.55 + 0.45 * CGFloat(ease),
                turn: (1 - ease) * 720,
                lift: CGFloat(1 - ease) * CheinSpace.sectionTop,
                alpha: min(1, p * 4)
            )
        case .intro:
            return pose(mode: .idle, time: time - introLength)
        case .idle:
            let w = time / 3 * 2 * Double.pi
            return Pose(turn: sin(w) * 18, lift: CGFloat(sin(w * 2)) * L12Metric.hair * 1.5)
        }
    }
}
