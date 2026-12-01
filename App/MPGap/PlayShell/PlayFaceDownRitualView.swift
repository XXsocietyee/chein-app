import CoreMotion
import SwiftUI

/// MP wave2 `.fd-ritual` (`_openFaceDownRitual` / `_tickFaceDown`): 三十秒留白仪式. Turning the phone face down (accelerometer
/// z > 0.72) starts the count; lifting it pauses. 静默凝视 30 秒 starts it without the sensor. At zero: 完成, a medium
/// haptic (not under Reduce Motion), 此刻已被轻轻接住，继续回到故事 and 继续. 先收起 closes it at any time.
@MainActor struct PlayFaceDownRitualView: View {
    let ritual: PlayFaceDownRitual
    let onClose: () -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var left: Int
    @State private var active = false
    @State private var fallbackMode = false
    @State private var done = false
    @State private var motion = CMMotionManager()

    init(ritual: PlayFaceDownRitual, onClose: @escaping () -> Void) {
        self.ritual = ritual; self.onClose = onClose
        _left = State(initialValue: ritual.seconds)
    }

    private var hint: Text {
        if done { return Text("playRitual.done") }
        if active { return Text(fallbackMode ? "playRitual.activeFallback" : "playRitual.active") }
        if let custom = ritual.hint { return Text(verbatim: custom) }
        return Text("playRitual.hint \(ritual.seconds)")
    }

    var body: some View {
        VStack(spacing: CYSpacing.xl) {
            Group {
                if let title = ritual.title { Text(verbatim: title) } else { Text("playRitual.title") }
            }
            .cyText(.sectionTitle).accessibilityAddTraits(.isHeader)
            ZStack {
                Circle().stroke(CYColor.textTertiary.opacity(0.3), lineWidth: 6)
                Circle().trim(from: 0, to: CGFloat(ritual.seconds - left) / CGFloat(max(1, ritual.seconds)))
                    .stroke(done ? CYColor.successText : CYColor.brand, style: StrokeStyle(lineWidth: 6, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                    .animation(reduceMotion ? nil : .linear(duration: 1), value: left)
                Group { if done { Text("playRitual.finished") } else { Text(verbatim: "\(left)s") } }
                    .cyText(.dataXL).monospacedDigit()
            }
            .frame(width: 160, height: 160)
            .accessibilityElement(children: .combine)
            hint.cyText(.body).multilineTextAlignment(.center).foregroundStyle(CYColor.textSecondary)
            VStack(spacing: CYSpacing.sm) {
                if done {
                    Button("playRitual.continue", action: close).buttonStyle(.borderedProminent)
                        .accessibilityLabel(Text("playRitual.continue.a11y"))
                } else {
                    if !active {
                        Button("playRitual.fallback") { fallbackMode = true; active = true }.buttonStyle(.bordered)
                    }
                    Button("playRitual.skip", action: close).accessibilityLabel(Text("playRitual.skip.a11y"))
                }
            }
            .controlSize(.large)
        }
        .padding(CYSpacing.xl)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(CYColor.bgPage)
        .accessibilityIdentifier("playRitual")
        .sensoryFeedback(.impact(weight: .medium), trigger: done) { _, now in now && !reduceMotion }
        .onAppear(perform: startSensor)
        .onDisappear { motion.stopAccelerometerUpdates() }
        .task(id: active) {
            while active && !done && !Task.isCancelled {
                try? await Task.sleep(for: .seconds(1))
                guard active, !Task.isCancelled else { return }
                if left <= 1 { left = 0; active = false; done = true; motion.stopAccelerometerUpdates(); return }
                left -= 1
            }
        }
    }

    private func startSensor() {
        guard motion.isAccelerometerAvailable else { return }
        motion.accelerometerUpdateInterval = 0.2
        motion.startAccelerometerUpdates(to: .main) { reading, _ in
            guard let reading, !done, !fallbackMode else { return }
            let down = reading.acceleration.z > 0.72
            if down != active { active = down }
        }
    }

    private func close() {
        motion.stopAccelerometerUpdates()
        onClose()
    }
}
