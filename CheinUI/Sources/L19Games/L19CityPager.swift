import CheinDesign
import CheinRoute
import SwiftUI
#if os(iOS)
import UIKit

/// The three screens of City Orienteering (owner, 12-22) as the system's page view controller. The owner's game page is
/// the Story screen, unchanged.
///
/// Why UIPageViewController and not a paging ScrollView: without a data source it takes no swipe at all, so every touch
/// on Story reaches the game; it says when a screen has settled; and the screens it is not showing stay in memory with
/// their hosting controllers, so the game's web view is made once per visit and never reloaded.
///
/// With `edgeSwipe` Story has a data source too, and two recognizers decide who gets a touch: `L19EdgeHold` keeps a touch
/// from the edge back from the game until it is clearly a swipe or not, so the game never sees a touch that is taken away
/// from it; `L19StoryGate` holds the pager's own pan back for every other touch on Story.
struct L19CityPager: UIViewControllerRepresentable {
    @Binding var screen: CheinCityShell.Screen
    let messages: AnyView
    let story: AnyView
    let pet: AnyView
    var animated = true
    var edgeSwipe = false
    /// A screen came to rest (also after a swipe that was let go early: then it is the old one).
    var onSettled: (CheinCityShell.Screen) -> Void = { _ in }

    func makeCoordinator() -> L19CityPagerCoordinator {
        L19CityPagerCoordinator()
    }

    func makeUIViewController(context: Context) -> UIPageViewController {
        let pager = UIPageViewController(transitionStyle: .scroll, navigationOrientation: .horizontal)
        pager.view.backgroundColor = .clear
        let coordinator = context.coordinator
        coordinator.pager = pager
        pager.delegate = coordinator
        coordinator.guardStory()
        coordinator.update(self, environment: context.environment)
        coordinator.open(screen)
        return pager
    }

    func updateUIViewController(_ pager: UIPageViewController, context: Context) {
        context.coordinator.update(self, environment: context.environment)
        context.coordinator.go(to: screen)
    }

    /// The visit ended: the hosting controllers go now, so the game's web view is parked by L19GameKeeper at once.
    static func dismantleUIViewController(_ pager: UIPageViewController, coordinator: L19CityPagerCoordinator) {
        pager.dataSource = nil
        pager.delegate = nil
        coordinator.close()
    }
}

/// Holds the pager's pan back while a finger is on Story, until `open()`. Takes nothing away from the game.
final class L19StoryGate: UIGestureRecognizer {
    var guarding = false

    override init(target: Any?, action: Selector?) {
        super.init(target: target, action: action)
        cancelsTouchesInView = false
        delaysTouchesEnded = false
    }

    convenience init() { self.init(target: nil, action: nil) }

    func open() {
        if state == .possible { state = .failed }
    }

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent) {
        if !guarding { state = .failed }
    }

    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent) {
        if numberOfTouches <= touches.count, state == .possible { state = .failed }
    }

    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent) {
        if state == .possible { state = .failed }
    }
}

/// Keeps a touch that begins at the edge of Story back from the game until it is a swipe (the game never hears of it) or
/// not (the game gets it from its beginning). Every other touch passes at once.
final class L19EdgeHold: UIGestureRecognizer {
    var guarding = false
    weak var gate: L19StoryGate?
    private var start: CGPoint?

    override init(target: Any?, action: Selector?) {
        super.init(target: target, action: action)
        cancelsTouchesInView = true
        delaysTouchesBegan = true
        delaysTouchesEnded = false
    }

    convenience init() { self.init(target: nil, action: nil) }

    override func reset() {
        super.reset()
        start = nil
    }

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent) {
        guard guarding, let view, start == nil, touches.count == 1, let touch = touches.first,
              CheinCityShellRules.startsAtEdge(x: touch.location(in: view).x, width: view.bounds.width) else {
            state = .failed
            return
        }
        start = touch.location(in: view)
    }

    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent) {
        guard state == .possible, let view, let start, let touch = touches.first else { return }
        let at = touch.location(in: view)
        switch CheinCityShellRules.edgeTouch(startX: start.x, width: view.bounds.width,
                                             moved: CGSize(width: at.x - start.x, height: at.y - start.y)) {
        case .waiting: break
        case .game: state = .failed
        case .swipe:
            state = .began
            gate?.open()
        }
    }

    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent) {
        state = state == .possible ? .failed : .ended
    }

    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent) {
        state = state == .possible ? .failed : .cancelled
    }
}

/// The bar over the three screens: the system Close comes from L19RunClose, the system segmented control names the
/// screens, and the owner lane's channel button ends the bar.
struct L19CityBar: ViewModifier {
    @Binding var screen: CheinCityShell.Screen
    let channel: AnyView?
    @Environment(\.cheinLang) private var lang

    func body(content: Content) -> some View {
        content
            .toolbar {
                ToolbarItem(placement: .principal) {
                    CheinSegmentedChoice(CheinCopy(zh: "屏幕", en: "Screen").text(lang), selection: $screen,
                                         options: CheinCityShell.Screen.allCases.map { ($0, $0.title.text(lang)) })
                }
                if let channel {
                    ToolbarItem(placement: .topBarTrailing) { channel }
                }
            }
            // The game draws a clock strip at its very top; the bar stands in front of it, so it may not be see-through.
            .toolbarBackground(CheinColor.settingsGround, for: .navigationBar)
            .toolbarBackground(.visible, for: .navigationBar)
    }
}

@MainActor
final class L19CityPagerCoordinator: NSObject, UIPageViewControllerDataSource, UIPageViewControllerDelegate, UIGestureRecognizerDelegate {
    weak var pager: UIPageViewController?
    private var hosts: [CheinCityShell.Screen: UIHostingController<AnyView>] = [:]
    private var settled: CheinCityShell.Screen = .story
    /// A screen change or a swipe is on its way. UIPageViewController loses pages when a second one starts before it ends.
    private var moving = false
    /// Chosen in the bar while another change was on its way.
    private var waiting: CheinCityShell.Screen?
    private var animated = true
    private var edgeSwipe = false
    private let gate = L19StoryGate()
    private let hold = L19EdgeHold()
    private var report: (CheinCityShell.Screen) -> Void = { _ in }
    private var select: (CheinCityShell.Screen) -> Void = { _ in }

    /// The pager's pan waits for the gate, and the gate lets go only when the edge touch became a swipe.
    func guardStory() {
        guard let pager, let scroll = pager.view.subviews.lazy.compactMap({ $0 as? UIScrollView }).first else { return }
        hold.gate = gate
        hold.delegate = self
        gate.delegate = self
        pager.view.addGestureRecognizer(gate)
        pager.view.addGestureRecognizer(hold)
        scroll.panGestureRecognizer.require(toFail: gate)
        // Touches reach the game at once, as without the pager around it.
        scroll.delaysContentTouches = false
    }

    func gestureRecognizer(_ recognizer: UIGestureRecognizer, shouldRecognizeSimultaneouslyWith other: UIGestureRecognizer) -> Bool {
        true
    }

    func update(_ shell: L19CityPager, environment: EnvironmentValues) {
        animated = shell.animated
        if edgeSwipe != shell.edgeSwipe {
            edgeSwipe = shell.edgeSwipe
            if !moving { allowSwipes(on: settled) }
        }
        report = shell.onSettled
        select = { shell.screen = $0 }
        // A hosting controller starts with an empty environment: language, session and models come from the shell.
        set(.messages, shell.messages, environment)
        set(.story, shell.story, environment)
        set(.pet, shell.pet, environment)
    }

    private func set(_ screen: CheinCityShell.Screen, _ content: AnyView, _ environment: EnvironmentValues) {
        let view = AnyView(content.environment(\.self, environment))
        if let host = hosts[screen] {
            host.rootView = view
            return
        }
        let host = UIHostingController(rootView: view)
        host.view.backgroundColor = .clear
        // The keyboard of the messages screen must not resize the game: its page lays itself out again on every resize.
        if screen == .story { host.safeAreaRegions = .container }
        hosts[screen] = host
    }

    func open(_ screen: CheinCityShell.Screen) {
        guard let host = hosts[screen] else { return }
        pager?.setViewControllers([host], direction: .forward, animated: false)
        rest(on: screen)
    }

    func close() {
        report = { _ in }
        select = { _ in }
        waiting = nil
        hosts.values.forEach { $0.rootView = AnyView(EmptyView()) }
        hosts = [:]
    }

    func go(to screen: CheinCityShell.Screen) {
        guard !moving else {
            waiting = screen
            return
        }
        guard screen != settled, let pager, let host = hosts[screen] else { return }
        moving = true
        let direction: UIPageViewController.NavigationDirection =
            CheinCityShellRules.isForward(from: settled, to: screen) ? .forward : .reverse
        pager.setViewControllers([host], direction: direction, animated: animated) { [weak self] _ in
            MainActor.assumeIsolated { self?.arrived(at: screen) }
        }
    }

    private func arrived(at screen: CheinCityShell.Screen) {
        moving = false
        rest(on: screen)
        let next = waiting
        waiting = nil
        if let next, next != screen { go(to: next) }
    }

    private func rest(on screen: CheinCityShell.Screen) {
        settled = screen
        allowSwipes(on: screen)
        // Next turn: `open` runs inside a SwiftUI update, where state may not change.
        DispatchQueue.main.async { [weak self] in
            MainActor.assumeIsolated {
                guard let self, self.settled == screen else { return }
                self.report(screen)
            }
        }
    }

    /// No data source, no swipe: on Story every touch belongs to the game, except from the edge when that is allowed.
    private func allowSwipes(on screen: CheinCityShell.Screen) {
        let swipes = CheinCityShellRules.swipes(from: screen, edgeSwipe: edgeSwipe)
        pager?.dataSource = swipes ? self : nil
        gate.guarding = screen == .story && swipes
        hold.guarding = gate.guarding
    }

    private func screen(of controller: UIViewController?) -> CheinCityShell.Screen? {
        hosts.first { $0.value === controller }?.key
    }

    // MARK: - UIPageViewController

    func pageViewController(_ pager: UIPageViewController, viewControllerBefore controller: UIViewController) -> UIViewController? {
        screen(of: controller).flatMap { CheinCityShellRules.neighbor(of: $0, forward: false, edgeSwipe: true) }.flatMap { hosts[$0] }
    }

    func pageViewController(_ pager: UIPageViewController, viewControllerAfter controller: UIViewController) -> UIViewController? {
        screen(of: controller).flatMap { CheinCityShellRules.neighbor(of: $0, forward: true, edgeSwipe: true) }.flatMap { hosts[$0] }
    }

    func pageViewController(_ pager: UIPageViewController, willTransitionTo pending: [UIViewController]) {
        moving = true
    }

    func pageViewController(
        _ pager: UIPageViewController, didFinishAnimating finished: Bool,
        previousViewControllers: [UIViewController], transitionCompleted completed: Bool
    ) {
        let now = screen(of: pager.viewControllers?.first) ?? settled
        // A choice made in the bar during the swipe wins over where the swipe ended.
        if waiting == nil || waiting == settled { select(now) }
        if waiting == settled { waiting = nil }
        arrived(at: now)
    }
}
#endif
