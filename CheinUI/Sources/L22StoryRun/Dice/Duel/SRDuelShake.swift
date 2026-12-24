#if canImport(CoreMotion) && canImport(UIKit)
import Combine
import CoreMotion

/// 摇手机就掷。不要权限；没有传感器（模拟器）就一直没动静，引导写「往上划」，用手照常扔。
/// 只在轮到你掷、App 又在前台的时候开着，掷出去就关，由 SRDuelStage 开关。
@MainActor final class SRDuelShake: ObservableObject {
    private let manager = CMMotionManager()
    private var rule = SRDuelShakeRule()
    private weak var director: SRDuelDirector?
    private var patience: Task<Void, Never>?, hasHeard = false

    /// 这台手机读得到动作吗。
    var isAvailable: Bool { manager.isDeviceMotionAvailable }

    func start(for director: SRDuelDirector) {
        self.director = director
        guard manager.isDeviceMotionAvailable, !manager.isDeviceMotionActive else { return }
        rule = SRDuelShakeRule()
        hasHeard = false
        manager.deviceMotionUpdateInterval = 1 / 60.0
        // 一下猛的只有几十毫秒，等画面那只钟来取会漏掉，所以每次读数都收。
        manager.startDeviceMotionUpdates(to: .main) { [weak self] motion, _ in
            guard let motion else { return }
            let a = motion.userAcceleration, g = motion.gravity, now = motion.timestamp * 1000
            let own = SRDuelShakeRule.push(gX: a.x, gY: a.y, gZ: a.z), whole = SRDuelShakeRule.push(gX: a.x + g.x, gY: a.y + g.y, gZ: a.z + g.z)
            MainActor.assumeIsolated { self?.hear(whole, own: own, now) }
        }
        // 开了这么久一个读数都没有：换成「往上划」；后来又有了再换回来。
        patience?.cancel()
        patience = Task { [weak self] in
            try? await Task.sleep(for: .seconds(SRDuelGuide.mute))
            guard !Task.isCancelled, let self, !hasHeard else { return }
            self.director?.canShake = false
        }
    }

    /// 切后台、按返回、掷出去了都叫它。摇到一半的骰子放回手边，不掷。
    func stop() {
        patience?.cancel()
        patience = nil
        manager.stopDeviceMotionUpdates()
        director?.shakeStopped()
        director = nil
    }

    private func hear(_ push: SRDuelShakeRule.Push, own: SRDuelShakeRule.Push, _ now: Double) {
        // 关掉以后，已经排上队的那一次读数还会到。
        guard let director else { return }
        if !hasHeard { hasHeard = true; director.canShake = true }
        guard director.canHearShake else { return rule.reset() }
        if let heard = rule.feed(push, at: now) { director.shaken(heard) } else if let s = SRDuelShakeRule.rocked(own) { director.slosh(x: s.x, y: s.y) }
    }
}
#endif
