import SwiftUI

/// MP `components/look-transition` + `utils/play-look.js` `_withLookTransition`: when the play page swaps what it
/// shows (a chapter switch), the theme's transition covers the screen, the content changes while it is covered, then
/// it uncovers. Timings are the MP's (34 ms set-up, 140 ms cover, 170 ms reveal). Reduce Motion: no layer at all.
/// The transition is the look style's default (`theme-look.js` STYLES: 星尘 IRIS, 纸本 PAGE, 末世 GUST, 夜城 SURGE);
/// legacy topics use FADE.
enum PlayLookTransitionKind: String {
    case fade, iris, page, gust, surge

    init(look: CYThemeLook?) {
        switch look?.style {
        case .stardust?: self = .iris
        case .paper?: self = .page
        case .survival?: self = .gust
        case .cyber?: self = .surge
        case nil: self = .fade
        }
    }
}

private struct PlayLookTransitionModifier<Trigger: Equatable>: ViewModifier {
    let kind: PlayLookTransitionKind
    let color: Color
    let trigger: Trigger
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var covered: CGFloat = 0
    @State private var visible = false

    func body(content: Content) -> some View {
        content
            .overlay {
                if visible {
                    GeometryReader { proxy in
                        cover(in: proxy.size).allowsHitTesting(true)
                    }
                    .ignoresSafeArea()
                    .accessibilityHidden(true)
                }
            }
            .onChange(of: trigger) { _, _ in
                guard !reduceMotion else { return }
                Task { @MainActor in
                    covered = 0; visible = true
                    try? await Task.sleep(for: .milliseconds(34))
                    withAnimation(.easeIn(duration: 0.14)) { covered = 1 }
                    try? await Task.sleep(for: .milliseconds(140))
                    withAnimation(.easeOut(duration: 0.17)) { covered = 0 }
                    try? await Task.sleep(for: .milliseconds(170))
                    visible = false
                }
            }
    }

    @ViewBuilder private func cover(in size: CGSize) -> some View {
        let diagonal = sqrt(size.width * size.width + size.height * size.height)
        switch kind {
        case .fade, .surge:
            color.opacity(Double(covered))
        case .iris:
            color.mask {
                Circle().frame(width: diagonal * covered, height: diagonal * covered)
                    .position(x: size.width / 2, y: size.height / 2)
            }
        case .page:
            color.frame(width: size.width * covered).frame(maxWidth: .infinity, alignment: .trailing)
        case .gust:
            color.frame(width: size.width * covered).frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

extension View {
    /// Runs the theme's look transition each time `trigger` changes.
    func playLookTransition<Trigger: Equatable>(_ look: CYThemeLook?, on trigger: Trigger) -> some View {
        modifier(PlayLookTransitionModifier(kind: PlayLookTransitionKind(look: look),
                                            color: (look?.colors.bg ?? CYThemeLook.legacyColors.bg).swiftUIColor,
                                            trigger: trigger))
    }
}

/// MP wave2 `.corridor-cue`: the walking-sync caption pill under the navigation bar — speaker, then the line. A tap
/// dismisses it; the page hides it after seven seconds.
struct PlayCorridorCuePill: View {
    let speaker: String
    let text: String
    let onDismiss: () -> Void
    var body: some View {
        Button(action: onDismiss) {
            HStack(alignment: .firstTextBaseline, spacing: CYSpacing.sm) {
                if !speaker.isEmpty { Text(verbatim: speaker).cyText(.label).foregroundStyle(CYColor.brand) }
                Text(verbatim: text).cyText(.bodyCompact).foregroundStyle(CYColor.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.horizontal, CYSpacing.lg)
            .padding(.vertical, CYSpacing.sm)
            .background(.regularMaterial, in: Capsule())
        }
        .buttonStyle(.plain)
        .padding(.horizontal, CYSpacing.lg)
        .accessibilityHint(Text("playCorridor.dismiss.a11y"))
        .accessibilityIdentifier("playCorridor.cue")
    }
}
