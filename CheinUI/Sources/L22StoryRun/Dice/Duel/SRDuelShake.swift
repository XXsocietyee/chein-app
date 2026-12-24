#if canImport(CoreMotion) && canImport(UIKit)
import Combine
import CoreMotion

/// 晃手机就掷。不要权限；没有传感器（模拟器）就一直没动静，用手照常扔。
/// 只在这一场还可能要掷、App 又在前台的时候开着，由 SRDuelStage 开关。
@MainActor final class SRDuelShake: ObservableObject {
    private let manager = CMMotionManager()
    private var rule = SRDuelShakeRule()
    private weak var director: SRDuelDirector?

    func start(for director: SRDuelDirector) {
        self.director = director
        guard manager.isDeviceMotionAvailable, !manager.isDeviceMotionActive else { return }
        rule = SRDuelShakeRule()
        manager.deviceMotionUpdateInterval = 1 / 60.0
        // 一下猛的只有几十毫秒，等画面那只钟来取会漏掉，所以每次读数都收。
        manager.startDeviceMotionUpdates(to: .main) { [weak self] motion, _ in
            guard let motion else { return }
            let a = motion.userAcceleration, x = a.x, y = a.y, z = a.z, now = motion.timestamp
            MainActor.assumeIsolated { self?.hear(SRDuelShakeRule.push(gX: x, gY: y, gZ: z), now) }
        }
    }
    func stop() { manager.stopDeviceMotionUpdates(); director = nil }

    private func hear(_ push: SRDuelShakeRule.Push, _ now: Double) {
        // 关掉以后，已经排上队的那一次读数还会到。
        guard let director else { return }
        let heard = rule.hear(push, at: now, listening: director.canHearShake)
        if let s = heard.slosh { director.slosh(x: s.x, y: s.y) }
        if let v = heard.toss { director.throwToward(vx: v.x, vy: v.y) }
    }
}

/// 晃手机要用到的骰子那两样。假骰子没有也行。
@MainActor protocol SRDuelShakenDie: AnyObject {
    var canBeThrown: Bool { get }
    func slosh(x: Double, y: Double)
}
extension SRDieController: SRDuelShakenDie {}
#endif
