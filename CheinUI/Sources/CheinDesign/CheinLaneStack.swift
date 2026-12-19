import SwiftUI
#if DEBUG && os(iOS)
import os
import UIKit
#endif

private enum CheinInLaneStackKey: EnvironmentKey {
    static let defaultValue = false
}

extension EnvironmentValues {
    /// True inside some lane's `NavigationStack`. Sheets and covers inherit it, so a presentation that
    /// shows another lane's root must reset it with `cheinPresentationRoot()`.
    public var cheinInLaneStack: Bool {
        get { self[CheinInLaneStackKey.self] }
        set { self[CheinInLaneStackKey.self] = newValue }
    }
}

extension View {
    /// Content of a sheet / cover that renders a lane root: that lane owns a fresh stack again.
    public func cheinPresentationRoot() -> some View {
        environment(\.cheinInLaneStack, false)
    }
}

/// A lane root's navigation. At a tab / sheet / cover root it owns a bound `NavigationStack`.
/// Pushed inside another lane's stack it must not nest one: SwiftUI merges a nested stack's typed path
/// into the host's and traps (`AnyNavigationPath.Error.comparisonTypeMismatch`). There, every path
/// element is pushed onto the host stack instead, keeping system back and edge swipe-back.
public struct CheinLaneStack<Route: Hashable, Root: View, Page: View>: View {
    @Environment(\.cheinInLaneStack) private var hosted
    @Binding private var path: [Route]
    private let root: Root
    private let page: (Route) -> Page

    public init(path: Binding<[Route]>, @ViewBuilder root: () -> Root, @ViewBuilder page: @escaping (Route) -> Page) {
        _path = path
        self.root = root()
        self.page = page
    }

    public var body: some View {
        if hosted {
            root.modifier(CheinHostedPush(path: $path, index: 0, page: page))
        } else {
            NavigationStack(path: $path) {
                root
                    .navigationDestination(for: Route.self, destination: page)
                    #if DEBUG && os(iOS)
                    .background(CheinNestedStackProbe())
                    #endif
            }
            .environment(\.cheinInLaneStack, true)
        }
    }
}

/// Presents `path[index]` on the host stack while it exists; popping it (back / swipe) trims the path.
private struct CheinHostedPush<Route: Hashable, Page: View>: ViewModifier {
    @Binding var path: [Route]
    let index: Int
    let page: (Route) -> Page

    func body(content: Content) -> some View {
        content.navigationDestination(isPresented: Binding(
            get: { path.count > index },
            set: { shown in if !shown, path.count > index { path.removeSubrange(index...) } }
        )) {
            if index < path.count {
                page(path[index]).modifier(CheinHostedPush(path: $path, index: index + 1, page: page))
            }
        }
    }
}

#if DEBUG && os(iOS)
/// Debug check: a lane's own stack root must be the first page of its navigation controller.
private struct CheinNestedStackProbe: UIViewControllerRepresentable {
    func makeUIViewController(context: Context) -> Probe { Probe() }
    func updateUIViewController(_ controller: Probe, context: Context) {}

    final class Probe: UIViewController {
        override func viewDidAppear(_ animated: Bool) {
            super.viewDidAppear(animated)
            var page: UIViewController? = self
            while let current = page, !(current.parent is UINavigationController) { page = current.parent }
            guard let page, let navigation = page.parent as? UINavigationController,
                  navigation.viewControllers.first !== page else { return }
            Logger(subsystem: "CheinUI", category: "navigation").fault(
                "A lane NavigationStack is nested inside another stack; host it with CheinLaneStack and reset presentations with cheinPresentationRoot()."
            )
        }
    }
}
#endif
