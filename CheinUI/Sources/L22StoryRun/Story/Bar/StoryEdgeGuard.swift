import CheinDesign
import SRCore
import SRStory
import SwiftUI
#if os(iOS)
import UIKit
#endif

/// 页面拿着这一个（`@StateObject`），用 `.environment(\.storyEdgeGuard, guard)` 往下传，
/// 再把 `isLocked` 交给 `StoryBarView(dragging:)`。
@MainActor
public final class StoryEdgeGuard: ObservableObject {
    @Published public private(set) var isLocked = false
    private var lock = StoryEdgeLock()

    public init() {}

    func update(_ grip: inout StoryEdgeGrip, active: Bool, alive: Bool) {
        grip.update(active: active, alive: alive, lock: &lock)
        publish()
    }

    /// 页面消失时调一次。
    public func releaseAll() {
        lock.releaseAll()
        publish()
    }

    private func publish() {
        if isLocked != lock.isLocked { isLocked = lock.isLocked }
    }
}

private struct StoryEdgeGuardKey: EnvironmentKey { static let defaultValue: StoryEdgeGuard? = nil }

public extension EnvironmentValues {
    var storyEdgeGuard: StoryEdgeGuard? {
        get { self[StoryEdgeGuardKey.self] }
        set { self[StoryEdgeGuardKey.self] = newValue }
    }
}

public extension View {
    /// 骰子、选项这些能拖的东西挂上它：`active` 从手指按住起为真（用 `@GestureState`，被系统打断会自己变回假）。
    /// 松手、被打断、切到后台、从画面上消失，都会马上还掉。
    func storyHoldsEdge(_ active: Bool) -> some View { modifier(StoryHoldsEdge(active: active)) }
}

private struct StoryHoldsEdge: ViewModifier {
    let active: Bool
    @Environment(\.storyEdgeGuard) private var edge
    @Environment(\.scenePhase) private var phase
    @State private var grip = StoryEdgeGrip()
    @State private var shown = false
    /// 只听变化，不看初值：嵌在 UIHostingController 里时 scenePhase 的初值不可靠，看了会一直锁不上。
    @State private var awake = true

    func body(content: Content) -> some View {
        content
            .onAppear { shown = true; sync(active: active, alive: awake) }
            .onDisappear { shown = false; sync(active: active, alive: false) }
            .onChange(of: active) { _, now in sync(active: now, alive: shown && awake) }
            .onChange(of: phase) { _, now in awake = now == .active; sync(active: active, alive: shown && now == .active) }
    }

    private func sync(active: Bool, alive: Bool) {
        guard let edge else { return }
        var next = grip
        edge.update(&next, active: active, alive: alive)
        grip = next
    }
}

#if os(iOS)
/// 从左边缘往右滑。装在这一页自己的视图上，弹层里的滑动不会碰到它；`enabled` 一变假，正在滑的也立刻取消。
/// 系统自己的返回手势不能先问一句，所以那一个在这一页关掉（`cheinSystemSwipeBack(false)`），由它代替。
struct StoryEdgeSwipe: UIViewControllerRepresentable {
    let enabled: Bool
    let onSwipe: () -> Void

    func makeUIViewController(context: Context) -> Probe {
        let probe = Probe()
        probe.onSwipe = onSwipe
        probe.pan.isEnabled = enabled
        return probe
    }

    func updateUIViewController(_ probe: Probe, context: Context) {
        probe.onSwipe = onSwipe
        if probe.pan.isEnabled != enabled { probe.pan.isEnabled = enabled }
    }

    static func dismantleUIViewController(_ probe: Probe, coordinator: ()) { probe.uninstall() }

    final class Probe: UIViewController, UIGestureRecognizerDelegate {
        var onSwipe: () -> Void = {}
        let pan = UIScreenEdgePanGestureRecognizer()

        override func viewDidLoad() {
            super.viewDidLoad()
            view.isUserInteractionEnabled = false
            pan.edges = .left
            pan.delegate = self
            pan.addTarget(self, action: #selector(panned))
        }

        override func viewDidAppear(_ animated: Bool) {
            super.viewDidAppear(animated)
            var page: UIViewController = self
            while let parent = page.parent, !(parent is UINavigationController) { page = parent }
            if pan.view !== page.view { page.view.addGestureRecognizer(pan) }
        }

        override func viewWillDisappear(_ animated: Bool) {
            super.viewWillDisappear(animated)
            uninstall()
        }

        func uninstall() { pan.view?.removeGestureRecognizer(pan) }

        @objc private func panned() {
            guard pan.state == .ended, let page = pan.view else { return }
            let moved = pan.translation(in: page), speed = pan.velocity(in: page)
            if StoryLeave.swipeCommits(x: moved.x, y: moved.y, velocity: speed.x, width: page.bounds.width) { onSwipe() }
        }

        /// 从边缘开始的滑动，正文的滚动让它先认。
        func gestureRecognizer(_ gesture: UIGestureRecognizer, shouldBeRequiredToFailBy other: UIGestureRecognizer) -> Bool {
            other.view is UIScrollView && other is UIPanGestureRecognizer
        }
    }
}
#endif

public extension View {
    /// 故事页里的半屏弹层：能拉到最高，不给顶栏留位置。
    func storySheetHeights() -> some View {
        presentationDetents([.medium, .large]).presentationDragIndicator(.visible)
    }
}
