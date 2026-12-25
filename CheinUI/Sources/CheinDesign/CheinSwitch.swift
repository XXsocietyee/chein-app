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
        // QA-433: the touch target is at least 44 × 44 pt (`CheinSwitchHost`), centred on the drawn switch; the extra
        // height is taken back here, so the switch and every row keep their size.
        CheinSwitchControl(isOn: $isOn, player: CheinPalette.resolved(palette, scheme: scheme).side == .player, enabled: isEnabled)
            .fixedSize()
            .padding(.vertical, -CheinSwitchMetrics.overhang)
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

/// What the switch must do so it shows the page's value: `nil` leaves it, a value is the state to set.
public enum CheinSwitchSync {
    public static func correction(shown: Bool, wanted: Bool) -> Bool? {
        shown == wanted ? nil : wanted
    }
}

#if os(iOS)

/// The drawn switch and its touch target.
@MainActor enum CheinSwitchMetrics {
    /// The system switch's own height on this system (31 pt before iOS 26, less on iOS 26).
    static let switchHeight: CGFloat = UISwitch().intrinsicContentSize.height
    /// The target: at least `CheinHit.minimum`, and at least 8 pt above and below the drawn switch.
    static let targetHeight: CGFloat = max(CheinHit.minimum, switchHeight + 16)
    /// What the target reaches above (and below) the switch; `CheinSwitch` takes it back from the layout.
    static var overhang: CGFloat { (targetHeight - switchHeight) / 2 }
}

/// A plain container as tall as the touch target, with the `UISwitch` in its centre. Every touch inside it goes to the
/// switch, so drag, tap and haptic stay the system's own.
final class CheinSwitchHost: UIView {
    let control = UISwitch()

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = .clear
        addSubview(control)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { nil }

    override var intrinsicContentSize: CGSize {
        let drawn = control.intrinsicContentSize
        return CGSize(width: max(drawn.width, CheinHit.minimum), height: CheinSwitchMetrics.targetHeight)
    }

    override func sizeThatFits(_ size: CGSize) -> CGSize { intrinsicContentSize }

    override func layoutSubviews() {
        super.layoutSubviews()
        let drawn = control.intrinsicContentSize
        control.frame = CGRect(
            x: ((bounds.width - drawn.width) / 2).rounded(),
            y: ((bounds.height - drawn.height) / 2).rounded(),
            width: drawn.width,
            height: drawn.height
        )
    }

    override func hitTest(_ point: CGPoint, with event: UIEvent?) -> UIView? {
        guard !isHidden, alpha > 0.01, isUserInteractionEnabled, self.point(inside: point, with: event) else { return nil }
        // A touch on the switch goes through as it is. One above or below it counts as a touch on its middle line: the
        // switch's edge can belong to another inner view (iOS 26), the middle line is the one a normal tap reaches.
        let inner = convert(point, to: control)
        let area = control.bounds.insetBy(dx: 1, dy: 1)
        let onSwitch = inner.y >= area.minY && inner.y <= area.maxY
        let clamped = CGPoint(x: min(max(inner.x, area.minX), area.maxX), y: onSwitch ? inner.y : area.midY)
        return control.hitTest(clamped, with: event) ?? control
    }
}

private struct CheinSwitchControl: UIViewRepresentable {
    @Binding var isOn: Bool
    let player: Bool
    let enabled: Bool

    func makeCoordinator() -> Coordinator { Coordinator(isOn: $isOn) }

    func makeUIView(context: Context) -> CheinSwitchHost {
        let host = CheinSwitchHost()
        let control = host.control
        control.isOn = isOn
        control.isEnabled = enabled
        control.addTarget(context.coordinator, action: #selector(Coordinator.changed(_:)), for: .valueChanged)
        context.coordinator.player = player
        context.coordinator.enabled = enabled
        Self.paint(control, player: player)
        return host
    }

    func sizeThatFits(_ proposal: ProposedViewSize, uiView: CheinSwitchHost, context: Context) -> CGSize? {
        uiView.intrinsicContentSize
    }

    func updateUIView(_ host: CheinSwitchHost, context: Context) {
        let control = host.control
        context.coordinator.isOn = $isOn
        context.coordinator.player = player
        context.coordinator.enabled = enabled
        // While the finger is on the switch, its state and look stay the switch's own; `changed(_:)` applies the
        // page's enabled state and the tints after the read-back (a page may switch the control off while it saves).
        guard !control.isTracking else { return }
        if let value = CheinSwitchSync.correction(shown: control.isOn, wanted: isOn) { control.setOn(value, animated: true) }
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
        /// The page's latest enabled state, applied after a touch ends.
        var enabled = true

        init(isOn: Binding<Bool>) {
            self.isOn = isOn
        }

        /// `UISwitch` flips by itself. Write what the person asked for, then, once the page has had its turn (a setter
        /// may refuse, ask first or fail on the server), show what the binding holds. The read-back never writes the
        /// binding; `updateUIView` follows later changes the same way.
        @objc func changed(_ control: UISwitch) {
            isOn.wrappedValue = control.isOn
            CheinSwitchControl.paint(control, player: player)
            Task { @MainActor [weak self, weak control] in
                guard let self, let control else { return }
                if let value = CheinSwitchSync.correction(shown: control.isOn, wanted: self.isOn.wrappedValue) {
                    control.setOn(value, animated: true)
                }
                control.isEnabled = self.enabled
                CheinSwitchControl.paint(control, player: self.player)
            }
        }
    }
}
#endif
