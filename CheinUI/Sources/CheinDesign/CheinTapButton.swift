import SwiftUI

extension View {
    /// Makes this view a `Button` with no press effect, so VoiceOver, Full Keyboard Access and pointer users can
    /// activate it. Use it where the view itself is the tap target (a card face, a field shell) instead of `onTapGesture`.
    public func cheinTapButton(action: @escaping () -> Void) -> some View {
        Button(action: action) { self }
            .buttonStyle(CheinBareButtonStyle())
    }

    /// The dimmed backdrop behind a sheet, menu or dialog: tapping it closes the layer above, and VoiceOver reads it as
    /// a Close button.
    public func cheinScrimButton(action: @escaping () -> Void) -> some View {
        modifier(CheinScrimButton(action: action))
    }
}

/// The touch target of a control drawn smaller than `CheinHit.minimum`: the same middle, at least 44 pt each way. It
/// takes no room; a control that is large enough already keeps its own frame.
struct CheinHitArea: Shape {
    func path(in rect: CGRect) -> Path {
        let dx = max(0, (CheinHit.minimum - rect.width) / 2)
        let dy = max(0, (CheinHit.minimum - rect.height) / 2)
        return Path(rect.insetBy(dx: -dx, dy: -dy))
    }
}

private struct CheinBareButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
    }
}

private struct CheinScrimButton: ViewModifier {
    @Environment(\.cheinLang) private var lang
    let action: () -> Void

    func body(content: Content) -> some View {
        content
            .cheinTapButton(action: action)
            .accessibilityLabel(Text(CheinCopy(zh: "关闭", en: "Close").text(lang)))
    }
}
