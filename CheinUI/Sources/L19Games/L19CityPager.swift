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
struct L19CityPager: UIViewControllerRepresentable {
    @Binding var screen: CheinCityShell.Screen
    let messages: AnyView
    let story: AnyView
    let pet: AnyView
    var animated = true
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
final class L19CityPagerCoordinator: NSObject, UIPageViewControllerDataSource, UIPageViewControllerDelegate {
    weak var pager: UIPageViewController?
    private var hosts: [CheinCityShell.Screen: UIHostingController<AnyView>] = [:]
    private var settled: CheinCityShell.Screen = .story
    /// A screen change or a swipe is on its way. UIPageViewController loses pages when a second one starts before it ends.
    private var moving = false
    /// Chosen in the bar while another change was on its way.
    private var waiting: CheinCityShell.Screen?
    private var animated = true
    private var report: (CheinCityShell.Screen) -> Void = { _ in }
    private var select: (CheinCityShell.Screen) -> Void = { _ in }

    func update(_ shell: L19CityPager, environment: EnvironmentValues) {
        animated = shell.animated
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
        // No data source, no swipe: on Story every touch belongs to the game.
        pager?.dataSource = CheinCityShellRules.swipes(from: screen) ? self : nil
        // Next turn: `open` runs inside a SwiftUI update, where state may not change.
        DispatchQueue.main.async { [weak self] in
            MainActor.assumeIsolated {
                guard let self, self.settled == screen else { return }
                self.report(screen)
            }
        }
    }

    private func screen(of controller: UIViewController?) -> CheinCityShell.Screen? {
        hosts.first { $0.value === controller }?.key
    }

    // MARK: - UIPageViewController

    func pageViewController(_ pager: UIPageViewController, viewControllerBefore controller: UIViewController) -> UIViewController? {
        screen(of: controller).flatMap { CheinCityShellRules.neighbor(of: $0, forward: false) }.flatMap { hosts[$0] }
    }

    func pageViewController(_ pager: UIPageViewController, viewControllerAfter controller: UIViewController) -> UIViewController? {
        screen(of: controller).flatMap { CheinCityShellRules.neighbor(of: $0, forward: true) }.flatMap { hosts[$0] }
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
