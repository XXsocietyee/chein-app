import SwiftUI
#if os(iOS)
import UIKit
#endif

extension View {
    /// Turns the system edge swipe-back on (a pushed page that hides the system back for its own chevron) or off
    /// (a page whose own in-screen stack pops first) while this page is on top; nil and other pages keep UIKit's rule.
    public func cheinSystemSwipeBack(_ enabled: Bool? = true) -> some View {
        #if os(iOS)
        background(CheinSwipeBackProbe(enabled: enabled).frame(width: 0, height: 0).accessibilityHidden(true))
        #else
        self
        #endif
    }
}

#if os(iOS)
private struct CheinSwipeBackProbe: UIViewControllerRepresentable {
    let enabled: Bool?

    func makeUIViewController(context: Context) -> Probe {
        let probe = Probe()
        probe.enabled = enabled
        return probe
    }

    func updateUIViewController(_ probe: Probe, context: Context) {
        probe.enabled = enabled
    }

    final class Probe: UIViewController {
        var enabled: Bool? = true {
            didSet { if enabled != oldValue { register() } }
        }

        override func viewDidAppear(_ animated: Bool) {
            super.viewDidAppear(animated)
            register()
        }

        private func register() {
            var page: UIViewController? = self
            while let current = page, !(current.parent is UINavigationController) { page = current.parent }
            guard let page, let navigation = page.parent as? UINavigationController,
                  let gesture = navigation.interactivePopGestureRecognizer else { return }
            let gate: CheinSwipeBackGate
            if let installed = gesture.delegate as? CheinSwipeBackGate {
                gate = installed
            } else {
                gate = CheinSwipeBackGate(navigation: navigation, original: gesture.delegate)
                objc_setAssociatedObject(navigation, &CheinSwipeBackGate.key, gate, .OBJC_ASSOCIATION_RETAIN_NONATOMIC)
                gesture.delegate = gate
            }
            if let enabled { gate.rules.setObject(NSNumber(value: enabled), forKey: page) } else { gate.rules.removeObject(forKey: page) }
        }
    }
}

/// Applies opted-in pages' rule to the interactive pop; forwards everything else to UIKit's original delegate.
final class CheinSwipeBackGate: NSObject, UIGestureRecognizerDelegate {
    nonisolated(unsafe) static var key: UInt8 = 0
    weak var navigation: UINavigationController?
    weak var original: UIGestureRecognizerDelegate?
    let rules = NSMapTable<UIViewController, NSNumber>.weakToStrongObjects()

    init(navigation: UINavigationController, original: UIGestureRecognizerDelegate?) {
        self.navigation = navigation
        self.original = original
    }

    func gestureRecognizerShouldBegin(_ gesture: UIGestureRecognizer) -> Bool {
        guard let navigation, navigation.viewControllers.count > 1 else { return false }
        if let top = navigation.topViewController, let rule = rules.object(forKey: top) { return rule.boolValue }
        return original?.gestureRecognizerShouldBegin?(gesture) ?? true
    }

    override func responds(to selector: Selector!) -> Bool {
        super.responds(to: selector) || (original?.responds(to: selector) ?? false)
    }

    override func forwardingTarget(for selector: Selector!) -> Any? {
        if let original, original.responds(to: selector) { return original }
        return super.forwardingTarget(for: selector)
    }
}
#endif
