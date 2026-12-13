import CheinAssets
import CheinDesign
import SwiftUI

/// Prototype photos (`assets/gameplay/<name>.jpg`) for the hub cards, the orient picker and the replay maps.
struct FidDPhoto: View {
    let name: String

    @ViewBuilder var body: some View {
        ZStack {
            CheinColor.surface
            CheinPicture("gameplay/\(name).jpg")
        }
        .clipped()
        .accessibilityHidden(true)
    }
}

/// Card press: `.pf-game:active { transform: scale(.985) }` — scale only, no dimming.
struct FidDCardPress: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.985 : 1)
            .animation(CheinMotion.press, value: configuration.isPressed)
    }
}

/// `.pf-active .dot` — green dot with a 2 s breathing ring; paused runs are orange and still.
struct FidDLiveDot: View {
    @Environment(\.accessibilityReduceMotion) private var reduce
    var paused = false

    @ViewBuilder var body: some View {
        let tint = paused ? CheinColor.warning : CheinColor.success
        let dot = CheinRadius.xs + CheinRadius.xs / 4
        TimelineView(.animation(minimumInterval: nil, paused: paused || reduce)) { context in
            let phase = (paused || reduce) ? 0 : context.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 2) / 2
            let wave = CGFloat(sin(phase * Double.pi))
            Circle()
                .fill(tint)
                .frame(width: dot, height: dot)
                .background {
                    Circle()
                        .fill(tint.opacity(0.2 * (1 - wave)))
                        .padding(-(dot * 0.4 + dot * 0.4 * wave))
                }
        }
        .frame(width: dot * 2, height: dot * 2)
        .accessibilityHidden(true)
    }
}
