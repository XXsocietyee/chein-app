import SwiftUI
#if os(iOS)
import UIKit
#endif

/// The bare switch of `.toggleStyle(.chein)` (no label): the system's own `UISwitch`, coloured so on and off read apart
/// without hue, as in the approved HTML (owner review on #900). Player side: on = white track, black knob; off = the
/// system's dark track, white knob. Merchant side the other way round: on = black track, white knob; off = the system's
/// light track, black knob. VoiceOver reads a real `Toggle` (`accessibilityRepresentation`).
public struct CheinSwitch: View {
    @Binding private var isOn: Bool
    @Environment(\.cheinPalette) private var palette
    @Environment(\.colorScheme) private var scheme
    @Environment(\.isEnabled) private var isEnabled

    public init(isOn: Binding<Bool>) {
        self._isOn = isOn
    }

    public var body: some View {
        #if os(iOS)
        CheinSwitchControl(isOn: $isOn, player: CheinPalette.resolved(palette, scheme: scheme).side == .player, enabled: isEnabled)
            .fixedSize()
            .accessibilityRepresentation {
                Toggle(isOn: $isOn) { EmptyView() }.toggleStyle(.switch)
            }
        #else
        // macOS keeps the present look: the tinted SwiftUI switch.
        Toggle(isOn: $isOn) { EmptyView() }
            .labelsHidden()
            .toggleStyle(.switch)
            .tint(CheinPalette.resolved(palette, scheme: scheme).switchOn)
        #endif
    }
}

#if os(iOS)

private struct CheinSwitchControl: UIViewRepresentable {
    @Binding var isOn: Bool
    let player: Bool
    let enabled: Bool

    func makeCoordinator() -> Coordinator { Coordinator(isOn: $isOn) }

    func makeUIView(context: Context) -> UISwitch {
        let control = UISwitch()
        control.isOn = isOn
        control.addTarget(context.coordinator, action: #selector(Coordinator.changed(_:)), for: .valueChanged)
        context.coordinator.player = player
        Self.paint(control, player: player)
        return control
    }

    func updateUIView(_ control: UISwitch, context: Context) {
        context.coordinator.isOn = $isOn
        context.coordinator.player = player
        if control.isOn != isOn { control.setOn(isOn, animated: true) }
        control.isEnabled = enabled
        Self.paint(control, player: player)
    }

    /// On: the ink of the side as the track, the ground of the side as the knob; off: the system track, the knob in ink.
    static func paint(_ control: UISwitch, player: Bool) {
        let ink: UIColor = player ? .white : .black
        let ground: UIColor = player ? .black : .white
        control.onTintColor = ink
        control.thumbTintColor = control.isOn ? ground : ink
    }

    @MainActor final class Coordinator: NSObject {
        var isOn: Binding<Bool>
        var player = true

        init(isOn: Binding<Bool>) {
            self.isOn = isOn
        }

        @objc func changed(_ control: UISwitch) {
            isOn.wrappedValue = control.isOn
            CheinSwitchControl.paint(control, player: player)
        }
    }
}
#endif
