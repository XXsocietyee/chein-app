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

    /// 骰子停在几。掷出 20 落定那一下不一样，可是骰子报名字时不带点数，由输赢那一层把骰子接过来看。
    var landedFace: () -> Int? = { nil }

    func feel(_ name: DGFeel, strength: Double) {
        if name == .dieSettle, landedFace() == 20 { return buzz(.settleTwenty) }
        sound?.sound(name, strength: strength)
        guard gate.allow(name, at: ProcessInfo.processInfo.systemUptime, enabled: isEnabled()) else { return }
        send(SRFeelTable.pattern(name, strength: strength))
    }

    /// 网页里的某一处，毫秒照抄。
    func buzz(_ buzz: SRFeelBuzz) {
        sound?.sound(buzz.nearest, strength: 1)
        guard gate.allow(buzz, at: ProcessInfo.processInfo.systemUptime, enabled: isEnabled()) else { return }
        send(buzz.pattern)
    }

    private func send(_ pattern: SRFeelPattern) {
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

extension DGFeelSink {
    /// 报网页里的某一处。认得的照毫秒震，不认得的（替身、预览）收最近的那个名字。
    @MainActor func buzz(_ buzz: SRFeelBuzz) {
        if let haptics = self as? SRFeelHaptics { haptics.buzz(buzz) } else { feel(buzz.nearest, strength: 1) }
    }
}
#endif
