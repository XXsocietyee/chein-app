#if canImport(CoreMotion) && canImport(UIKit)
import CoreMotion

/// 手机歪了多少、摇得多猛。deviceMotion 不要权限；没有传感器就一直是 nil，用手指也能玩。
@MainActor final class SRHealMotion {
    private let manager = CMMotionManager()
    func start() {
        guard manager.isDeviceMotionAvailable, !manager.isDeviceMotionActive else { return }
        manager.deviceMotionUpdateInterval = 1 / 60.0
        manager.startDeviceMotionUpdates()
    }
    func stop() { manager.stopDeviceMotionUpdates() }

    /// 只按竖着拿来算，这一页不转屏。
    var input: SRHealInput? {
        guard let m = manager.deviceMotion else { return nil }
        // 系统报的加速度和手真正推的方向相反（平放时 z 报 -1），翻回来。真机上要看一眼：手往右带，球该往左跑。
        return .tilt(x: m.gravity.x, y: -m.gravity.y, shake: DGVec3(-m.userAcceleration.x * 9.81, -m.userAcceleration.y * 9.81, 0))
    }
}
#endif
