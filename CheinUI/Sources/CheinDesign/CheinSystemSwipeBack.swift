import SwiftUI
#if os(iOS)
import UIKit
#endif

extension View {
    /// Keeps the system edge swipe-back on a pushed page that hides the system back button (it draws its own).
    /// Only pages that opt in are affected; every other page keeps UIKit's own rule.
    public func cheinSystemSwipeBack() -> some View {
        #if os(iOS)
        background(CheinSwipeBackProbe().frame(width: 0, height: 0).accessibilityHidden(true))
        #else
        self
        #endif
    }
}

#if os(iOS)
private struct CheinSwipeBackProbe: UIViewControllerRepresentable {
    func makeUIViewController(context: Context) -> Probe { Probe() }
    func updateUIViewController(_ probe: Probe, context: Context) {}

    final class Probe: UIViewController {
        override func viewDidAppear(_ animated: Bool) {
            super.viewDidAppear(animated)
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
            gate.allowed.add(page)
        }
    }
}

/// Lets the interactive pop begin on opted-in pages; forwards everything else to UIKit's original delegate.
final class CheinSwipeBackGate: NSObject, UIGestureRecognizerDelegate {
    nonisolated(unsafe) static var key: UInt8 = 0
    weak var navigation: UINavigationController?
    weak var original: UIGestureRecognizerDelegate?
    let allowed = NSHashTable<UIViewController>.weakObjects()

    init(navigation: UINavigationController, original: UIGestureRecognizerDelegate?) {
        self.navigation = navigation
        self.original = original
    }

    func gestureRecognizerShouldBegin(_ gesture: UIGestureRecognizer) -> Bool {
        guard let navigation, navigation.viewControllers.count > 1 else { return false }
        if let top = navigation.topViewController, allowed.contains(top) { return true }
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
