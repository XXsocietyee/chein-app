import CoreMotion
import SwiftUI

/// G5 wave2 hint charge ritual (MP `pages/play/play-help.wxml:27-35`, `utils/play-help-panel.js:204-266`):
/// a free first unlock is charged by tapping the orb or shaking the phone `targetTaps` times; at 100 % the hint opens
/// with no further confirm. Cost rows keep the 查看将消耗 N 积分 confirm.
@MainActor struct NativeGameHintChargeView: View {
    let label: String
    let challenge: PlayHintChallenge
    let complete: () -> Void
    let cancel: () -> Void
    @State private var charge: PlayHintCharge
    @State private var shaker = NativeGameHintShakeListener()
    @State private var fired = false
    @QuestifyReduceMotion private var reduceMotion

    init(label: String, challenge: PlayHintChallenge, complete: @escaping () -> Void, cancel: @escaping () -> Void) {
        self.label = label; self.challenge = challenge; self.complete = complete; self.cancel = cancel
        _charge = State(initialValue: PlayHintCharge(target: challenge.targetTaps))
    }

    var body: some View {
        VStack(spacing: CYSpacing.xl) {
            Text("playHelp.charge.title \(label)")
                .font(.headline)
                .multilineTextAlignment(.center)
                .accessibilityAddTraits(.isHeader)
                .accessibilityIdentifier("playHelp.charge.title")
            Button { add { charge.tap() } } label: {
                ZStack {
                    Circle().fill(.tint.opacity(0.18))
                    Circle().fill(.tint)
                        .scaleEffect(orbScale)
                        .animation(reduceMotion ? nil : .spring(duration: 0.25), value: charge.taps)
                    Text(verbatim: "\(charge.progress)%")
                        .font(.title2.weight(.semibold).monospacedDigit())
                        .foregroundStyle(.white)
                }
                .frame(width: 160, height: 160)
                .contentShape(Circle())
            }
            .buttonStyle(.plain)
            .disabled(charge.complete)
            .accessibilityLabel(Text("playHelp.charge.orb \(charge.progress)"))
            .accessibilityIdentifier("playHelp.charge.orb")
            Group {
                if let prompt = challenge.prompt { Text(verbatim: prompt) }
                else { Text("playHelp.charge.prompt \(charge.target)") }
            }
            .font(.subheadline).foregroundStyle(.secondary)
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityIdentifier("playHelp.charge.prompt")
            Button("playHelp.cancel", action: stop)
                .accessibilityLabel(Text("playHelp.charge.cancel"))
                .accessibilityIdentifier("playHelp.charge.cancel")
        }
        .padding(CYSpacing.xl)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(.systemGroupedBackground))
        // MP: a light buzz per tap, a medium one at 100 %.
        .sensoryFeedback(.impact(weight: .light), trigger: charge.taps) { _, _ in !charge.complete }
        .sensoryFeedback(.impact(weight: .medium), trigger: charge.complete) { _, done in done }
        .onAppear { shaker.start { x, y, z, time in add { charge.ingest(x: x, y: y, z: z, time: time) } } }
        .onDisappear { shaker.stop() }
    }

    /// MP orb `scale(0.35 + 0.65 * p / 100)`; Reduce Motion keeps it full size (the % still counts up).
    private var orbScale: CGFloat { reduceMotion ? 1 : 0.35 + 0.65 * CGFloat(charge.progress) / 100 }

    private func add(_ step: () -> Bool) {
        guard !fired, step() else { return }
        fired = true
        shaker.stop()
        complete()
    }

    private func stop() {
        shaker.stop()
        cancel()
    }
}

/// Accelerometer at the UI rate; samples arrive in g on the main queue. No permission is needed.
@MainActor final class NativeGameHintShakeListener {
    private var manager: CMMotionManager?

    func start(_ sample: @escaping @MainActor (Double, Double, Double, Double) -> Void) {
        let motion = manager ?? CMMotionManager()
        guard motion.isAccelerometerAvailable else { return }
        manager = motion
        motion.accelerometerUpdateInterval = 1.0 / 30
        motion.startAccelerometerUpdates(to: .main) { reading, error in
            guard let reading, error == nil else { return }
            let a = reading.acceleration, time = reading.timestamp
            Task { @MainActor in sample(a.x, a.y, a.z, time) }
        }
    }

    func stop() { manager?.stopAccelerometerUpdates() }
}
