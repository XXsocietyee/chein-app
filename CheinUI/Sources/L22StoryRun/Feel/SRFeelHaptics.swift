#if canImport(UIKit)
import CoreHaptics
import UIKit

/// 所有震动从这里出去。开关从外面传进来；关了就一下都不震，引擎也不开。
@MainActor final class SRFeelHaptics: DGFeelSink {
    private let isEnabled: () -> Bool
    weak var sound: SRFeelSoundSink?
    private var gate = SRFeelGate(), engine: CHHapticEngine?, isRunning = false, resting: Task<Void, Never>?
    private let hasEngine = CHHapticEngine.capabilitiesForHardware().supportsHaptics
    private lazy var plain = UIImpactFeedbackGenerator(style: .medium)

    init(isEnabled: @escaping () -> Bool) { self.isEnabled = isEnabled }

    /// 快要用了先开好，第一下不迟到。
    func prepare() { if isEnabled() { hasEngine ? start() : plain.prepare() } }

    func feel(_ name: DGFeel, strength: Double) {
        sound?.sound(name, strength: strength)
        guard gate.allow(name, at: ProcessInfo.processInfo.systemUptime, enabled: isEnabled()) else { return }
        let pattern = SRFeelTable.pattern(name, strength: strength)
        guard hasEngine else { plain.impactOccurred(intensity: CGFloat(pattern.beats.map(\.intensity).max() ?? 0.5)); return }
        start()
        // 被电话打断过，引擎可能已经停了：重开一次再试，还不行就算了，下一下再说。
        if !play(pattern) { isRunning = false; start(); _ = play(pattern) }
        rest()
    }

    private func play(_ pattern: SRFeelPattern) -> Bool {
        guard let engine, isRunning else { return false }
        let events = pattern.beats.map { b in
            CHHapticEvent(eventType: b.duration > 0 ? .hapticContinuous : .hapticTransient,
                          parameters: [CHHapticEventParameter(parameterID: .hapticIntensity, value: Float(b.intensity)), CHHapticEventParameter(parameterID: .hapticSharpness, value: Float(b.sharpness))],
                          relativeTime: b.time, duration: b.duration)
        }
        do {
            try engine.makePlayer(with: CHHapticPattern(events: events, parameters: [])).start(atTime: CHHapticTimeImmediate)
            return true
        } catch { return false }
    }
    private func start() {
        guard !isRunning else { return }
        if engine == nil {
            engine = try? CHHapticEngine()
            engine?.playsHapticsOnly = true
            engine?.stoppedHandler = { [weak self] _ in Task { @MainActor in self?.isRunning = false } }
            engine?.resetHandler = { [weak self] in Task { @MainActor in self?.isRunning = false } }
        }
        do { try engine?.start(); isRunning = engine != nil } catch { engine = nil }
    }
    /// 五秒没人用就关掉，省电。
    private func rest() {
        resting?.cancel()
        resting = Task { [weak self] in
            try? await Task.sleep(for: .seconds(5))
            guard !Task.isCancelled, let self else { return }
            self.isRunning = false
            try? await self.engine?.stop()
        }
    }
    /// 离开这一页。
    func stop() { resting?.cancel(); isRunning = false; engine?.stop(completionHandler: nil); engine = nil }
}
#endif
