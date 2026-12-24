#if canImport(Network)
import CheinDesign
import Network
import Observation
import SRStory
import SwiftUI

/// 听系统说网断没断，不要权限。进了这一局才开，离开就关。
@MainActor @Observable public final class StoryNetMonitor {
    /// 从断到通了几回；切回前台时通着也算一回。
    public private(set) var backs = 0
    /// 系统说现在没有网。
    public private(set) var isOff = false
    @ObservationIgnored private var watch = StoryNetWatch()
    @ObservationIgnored private var monitor: NWPathMonitor?

    public init() {}

    public func start() {
        guard monitor == nil else { return }
        let new = NWPathMonitor()
        // 在主线程上报，先后不会乱
        new.pathUpdateHandler = { [weak self] path in
            let isOn = path.status == .satisfied
            MainActor.assumeIsolated { self?.heard(isOn) }
        }
        monitor = new
        new.start(queue: .main)
    }

    public func stop() {
        monitor?.cancel()
        monitor = nil; watch = StoryNetWatch(); isOff = false
    }

    /// 切回前台时看一眼。
    public func look() {
        guard let monitor else { return }
        let isOn = monitor.currentPath.status == .satisfied
        if watch.returned(isOn) { backs += 1 }
        show(isOn)
    }

    private func heard(_ isOn: Bool) {
        guard monitor != nil else { return }
        if watch.heard(isOn) { backs += 1 }
        show(isOn)
    }
    private func show(_ isOn: Bool) { if isOff == isOn { isOff = !isOn } }
}

enum StoryNetCopy {
    static let cut = CheinCopy(zh: "没连上", en: "No connection")
    static let hint = CheinCopy(zh: "没连上，提示没有拿到，可以再点", en: "No connection. Tap again for the hint")
}

/// 网好了几回：停在「没送到」的题听它，自己交一次。
private struct StoryNetBacksKey: EnvironmentKey { static let defaultValue = 0 }
extension EnvironmentValues { var storyNetBacks: Int { get { self[StoryNetBacksKey.self] } set { self[StoryNetBacksKey.self] = newValue } } }
#endif
