import CheinDesign
import SwiftUI
#if os(iOS)
import UIKit
#endif
#if DEBUG && os(iOS)
import os
#endif

/// QA-501: a page pushed while the keyboard is up gets the keyboard back on the return without its height, and the
/// input row of the page below lies behind it. So the keyboard closes before a push, at once (a `FocusState` only acts
/// in the next update). A pushed page that focuses its own field still brings the keyboard up.
@MainActor
public enum CheinPushKeyboard {
    public static func close(from old: Int, to new: Int) {
        #if os(iOS)
        guard new > old else { return }
        UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
        #endif
    }
}

/// The one `NavigationStack` of a presentation (tab root, sheet, cover). SwiftUI traps
/// (`AnyNavigationPath.Error.comparisonTypeMismatch` in `NavigationColumnState.boundPathChange`) when a
/// stack is nested inside another stack's destination, so a lane opened inside a stack never builds its
/// own: it pushes its typed routes into this type-erased path instead.
@MainActor
public final class CheinStackHost: ObservableObject {
    /// A push starts the `page.open` interval; the pushed page's first committed frame ends it (O6).
    @Published public var path = NavigationPath() {
        didSet {
            CheinPushKeyboard.close(from: oldValue.count, to: path.count)
            if path.count > oldValue.count { CheinPerf.beginPending(.openPage) }
        }
    }
    private var pages: [UUID: (Any) -> AnyView] = [:]

    public init() {}

    /// FRAME-STACK-29: a stack that starts on pages already pushed (no push animation, no root frame first).
    init(path: NavigationPath) {
        self.path = path
    }

    /// Pops until `count` entries remain.
    public func pop(toCount count: Int) {
        let extra = path.count - max(0, count)
        if extra > 0 { path.removeLast(extra) }
    }

    func register(_ owner: UUID, page: @escaping (Any) -> AnyView) {
        pages[owner] = page
    }

    func page(_ owner: UUID, route: Any) -> AnyView? {
        pages[owner]?(route)
    }
}

private enum CheinStackHostKey: EnvironmentKey {
    static let defaultValue: CheinStackHost? = nil
}

private enum CheinLanePopKey: EnvironmentKey {
    static let defaultValue: (@MainActor @Sendable () -> Void)? = nil
}

/// QA-349: a page that a lane shows in place (swapped, not pushed: `L20Router`, the wallet's own host) and the lane's
/// one-step back to the page under it. A frame page uses it only when `id` is its own page, so a page that a lane inside
/// it pushes later never takes it by mistake.
public struct CheinInPlacePage {
    public let id: String
    public let back: @MainActor @Sendable () -> Void

    public init(id: String, back: @escaping @MainActor @Sendable () -> Void) {
        self.id = id
        self.back = back
    }
}

private enum CheinInPlacePageKey: EnvironmentKey {
    static let defaultValue: CheinInPlacePage? = nil
}

extension EnvironmentValues {
    /// Set inside a `CheinLaneStack` / `CheinNavigationRoot`: content is already in a navigation stack.
    public var cheinStackHost: CheinStackHost? {
        get { self[CheinStackHostKey.self] }
        set { self[CheinStackHostKey.self] = newValue }
    }

    /// Set on a lane root that another lane pushed: pops that page. Nil at a stack's own root.
    public var cheinLanePop: (@MainActor @Sendable () -> Void)? {
        get { self[CheinLanePopKey.self] }
        set { self[CheinLanePopKey.self] = newValue }
    }

    /// Set by a lane on a page it shows in place (`CheinInPlacePage`). Nil elsewhere; a new presentation resets it.
    public var cheinInPlacePage: CheinInPlacePage? {
        get { self[CheinInPlacePageKey.self] }
        set { self[CheinInPlacePageKey.self] = newValue }
    }
}

extension View {
    /// System sheets and covers start a new presentation: lanes inside them own their stack again, and the presentation
    /// takes the role of the page it shows (`cheinRolePresentation`; the presenting page's role until one asks).
    public func cheinOwnsNavigation() -> some View {
        modifier(CheinOwnsNavigation())
    }
}

/// S2 (wave-1224): a sheet or cover follows the role of the page that presents it. The sheet's environment carries the
/// presenter's `cheinPalette`; a plain boundary asks for `.dark` while nothing inside declares a role, so a sheet opened
/// from a merchant page came up with dark system chrome (white status bar, dark keyboard, dark menus) over merchant
/// paper. From a merchant presenter the root is a fixed light role boundary instead (the U10d `cheinMerchantSide()`
/// boundary); from a player presenter it stays the plain boundary, and a page inside may still declare its own role.
private struct CheinOwnsNavigation: ViewModifier {
    @Environment(\.cheinPalette) private var palette

    func body(content: Content) -> some View {
        Group {
            if palette.side == .merchant {
                content.cheinRoleBoundary(fixed: .light)
            } else {
                content.cheinRoleBoundary()
            }
        }
        .cheinRolePresentation()
        .environment(\.cheinStackHost, nil)
        .environment(\.cheinPushedPage, false)
        .environment(\.cheinInPlacePage, nil)
    }
}

/// A lane route on the shared path. The owner keeps two instances of the same lane apart.
struct CheinLaneEntry<Route: Hashable>: Hashable {
    let owner: UUID
    let route: Route
}

/// How a lane's own path maps onto the shared path. The lane's entries sit at `base ..< base + pushed.count`;
/// anything above them was pushed from the lane's pages by lanes it hosts.
enum CheinLanePath {
    /// The lane changed its path from `pushed` to `next`: drop that many entries from the top, then append.
    static func plan<Route: Equatable>(pushed: [Route], next: [Route], hostCount: Int, base: Int) -> (drop: Int, append: [Route]) {
        var kept = 0
        while kept < pushed.count, kept < next.count, pushed[kept] == next[kept] { kept += 1 }
        let drop = kept < pushed.count ? max(0, hostCount - (base + kept)) : 0
        return (drop, Array(next[kept...]))
    }

    /// A hosted lane's page at `index` was popped (system back, swipe, its own back): it and everything above go.
    static func popped<Route>(_ path: [Route], at index: Int) -> [Route] {
        Array(path.prefix(max(0, index)))
    }

    /// The shared path shrank (system back, swipe, `dismiss`): the lane's entries that are left, or nil if all are.
    static func trimmed<Route>(pushed: [Route], hostCount: Int, base: Int) -> [Route]? {
        guard hostCount < base + pushed.count else { return nil }
        return Array(pushed.prefix(max(0, hostCount - base)))
    }

    /// QA-109: a system pop reached the shared path before the lane path heard of it. While the lane path still lists
    /// the popped pages (`previous`), it follows the pop (`left`) and keeps only routes pushed after `previous`;
    /// re-appending the popped pages left a blank page that needed a second back.
    static func following<Route: Equatable>(pop left: [Route], previous: [Route], path: [Route]) -> [Route] {
        guard path.starts(with: previous) else { return path }
        return left + path.dropFirst(previous.count)
    }
}

/// A lane's navigation root. Owns a `NavigationStack` only when nothing above it does; inside another
/// stack it pushes into that one, so a lane pushed by another lane keeps swipe-back and its back buttons.
/// `chrome` carries the lane's environment and overlays; inside a host it is applied to every page.
public struct CheinLaneStack<Route: Hashable, Root: View, Page: View, Chrome: View>: View {
    @Binding private var path: [Route]
    private let root: Root
    private let page: (Route) -> Page
    private let chrome: (AnyView) -> Chrome
    private let startsOnPath: Bool
    @Environment(\.cheinStackHost) private var host

    /// `startsOnPath`: a stack this lane owns opens on the pages already in `path`, in its first frame and without a
    /// push animation (FRAME-STACK-29: the frame's booted page). Off, the path is pushed after the root appears.
    public init(path: Binding<[Route]>, startsOnPath: Bool = false, @ViewBuilder root: () -> Root,
                @ViewBuilder destination: @escaping (Route) -> Page, @ViewBuilder chrome: @escaping (AnyView) -> Chrome) {
        _path = path
        self.root = root()
        self.page = destination
        self.chrome = chrome
        self.startsOnPath = startsOnPath
    }

    public var body: some View {
        if host != nil {
            // The page below may have been pushed by anything (a path entry, `isPresented`, a view-based link), so a
            // hosted lane never counts on the shared path: each of its pages is presented by the one below it.
            CheinHostedLane(path: $path, root: chrome(AnyView(root)), page: { chrome(AnyView(page($0))) })
        } else {
            CheinOwnedStack(seed: { owner in
                startsOnPath ? NavigationPath(path.map { CheinLaneEntry(owner: owner, route: $0) }) : NavigationPath()
            }) { host, owner in
                CheinLaneSegment(host: host, path: $path, root: root, page: page, seededBy: startsOnPath ? owner : nil)
            }
            .modifier(CheinChromeModifier(chrome: chrome))
        }
    }
}

extension CheinLaneStack where Chrome == AnyView {
    public init(path: Binding<[Route]>, startsOnPath: Bool = false, @ViewBuilder root: () -> Root,
                @ViewBuilder destination: @escaping (Route) -> Page) {
        self.init(path: path, startsOnPath: startsOnPath, root: root, destination: destination) { $0 }
    }
}

/// `NavigationStack { content }` for a page that may also be shown inside another stack.
public struct CheinNavigationRoot<Content: View>: View {
    private let content: Content
    @Environment(\.cheinStackHost) private var host

    public init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    public var body: some View {
        if host != nil {
            content
        } else {
            CheinOwnedStack { _, _ in content }
        }
    }
}

/// The navigation container of a sheet: its own stack with a transparent inline bar for `cheinSheetBar`.
public struct CheinSheetRoot<Content: View>: View {
    private let content: () -> Content

    public init(@ViewBuilder content: @escaping () -> Content) {
        self.content = content
    }

    public var body: some View {
        // A system sheet starts a new presentation, so it owns its stack (no raw NavigationStack: QA-015).
        CheinNavigationRoot {
            content()
                #if os(iOS)
                .navigationBarTitleDisplayMode(.inline)
                .toolbarBackground(.hidden, for: .navigationBar)
                #endif
        }
        .cheinOwnsNavigation()
    }
}

private struct CheinChromeModifier<Chrome: View>: ViewModifier {
    let chrome: (AnyView) -> Chrome
    func body(content: Content) -> some View { chrome(AnyView(content)) }
}

private struct CheinOwnedStack<Content: View>: View {
    @StateObject private var host: CheinStackHost
    /// The owner of the entries the stack starts with (`seed`); a lane segment that is seeded takes it as its own.
    @State private var seedOwner: UUID
    /// A page (typed or a view-based `NavigationLink`) covers the root, so this stack owns edge-back.
    @State private var rootCovered = false
    private let content: (CheinStackHost, UUID) -> Content

    /// `seed`: the path the stack starts with, built for the owner it is given. Read once, when the stack is created.
    init(seed: (UUID) -> NavigationPath = { _ in NavigationPath() },
         @ViewBuilder content: @escaping (CheinStackHost, UUID) -> Content) {
        let owner = UUID()
        let start = seed(owner)
        _seedOwner = State(initialValue: owner)
        _host = StateObject(wrappedValue: CheinStackHost(path: start))
        self.content = content
    }

    var body: some View {
        NavigationStack(path: $host.path) {
            content(host, seedOwner)
                .environment(\.cheinPushedPage, false)
                // QA-227: the app's top banner sits under this stack's bar, not over its back button.
                .cheinStackTopBanner()
                #if os(iOS)
                .background(CheinRootCoverProbe(covered: $rootCovered))
                #endif
                #if DEBUG && os(iOS)
                .background(CheinNestedStackProbe())
                #endif
        }
        .environment(\.cheinStackHost, host)
        .background { Color.clear.preference(key: CheinInnerNavigation.self, value: rootCovered || !host.path.isEmpty) }
        .background { Color.clear.preference(key: CheinStackShowsTopBanner.self, value: true) }
    }
}

#if os(iOS)
/// The root page's appearance: covered after a push lands on top of it, uncovered once it is back on screen
/// (an interactive pop keeps it covered until it finishes, so an outer edge swipe never runs alongside).
private struct CheinRootCoverProbe: UIViewControllerRepresentable {
    @Binding var covered: Bool

    func makeUIViewController(context: Context) -> Probe {
        let probe = Probe()
        probe.report = { value in if covered != value { covered = value } }
        return probe
    }

    func updateUIViewController(_ probe: Probe, context: Context) {
        probe.report = { value in if covered != value { covered = value } }
    }

    final class Probe: UIViewController {
        var report: (Bool) -> Void = { _ in }

        override func viewDidAppear(_ animated: Bool) {
            super.viewDidAppear(animated)
            report(false)
        }

        override func viewDidDisappear(_ animated: Bool) {
            super.viewDidDisappear(animated)
            report(isRootCovered)
        }

        /// Gone because a page was pushed over the root, not because the whole stack left the screen.
        private var isRootCovered: Bool {
            var page: UIViewController? = self
            while let current = page, !(current.parent is UINavigationController) { page = current.parent }
            guard let page, let navigation = page.parent as? UINavigationController else { return false }
            return navigation.viewControllers.first === page && navigation.viewControllers.count > 1
        }
    }
}
#endif

private struct CheinLaneSegment<Route: Hashable, Root: View, Page: View>: View {
    @ObservedObject var host: CheinStackHost
    @Binding var path: [Route]
    let root: Root
    let page: (Route) -> Page
    @State private var owner = UUID()
    /// Entries below this lane's root, fixed when the root is built (its own page is already on the path).
    @State private var base: Int
    @State private var pushed: [Route] = []
    @Environment(\.cheinLocalBack) private var localBack

    /// `seededBy`: the stack started on this lane's path with entries of that owner (`startsOnPath`); the segment takes
    /// them as its own pushes instead of pushing them again.
    init(host: CheinStackHost, path: Binding<[Route]>, root: Root, page: @escaping (Route) -> Page, seededBy: UUID? = nil) {
        self.host = host
        if let seededBy {
            _owner = State(initialValue: seededBy)
            _base = State(initialValue: max(0, host.path.count - path.wrappedValue.count))
            _pushed = State(initialValue: path.wrappedValue)
        } else {
            _base = State(initialValue: host.path.count)
        }
        _path = path
        self.root = root
        self.page = page
    }

    var body: some View {
        let _ = host.register(owner) { route in AnyView(page(route as! Route)) }
        root
            .navigationDestination(for: CheinLaneEntry<Route>.self) { entry in
                (host.page(entry.owner, route: entry.route) ?? AnyView(page(entry.route)))
                    .cheinStackTopBanner()
                    .environment(\.cheinPushedPage, true)
                    // U10d: each pushed page sets the window's scheme by its own role while it is on top.
                    .cheinRoleBoundary()
                    .onAppear { CheinPerf.endPendingAfterCommit(.openPage) }
            }
            .environment(\.cheinLocalBack, rootPop ?? localBack)
            .environment(\.cheinLanePop, rootPop)
            .onAppear { sync() }
            .onChange(of: path) { _, _ in sync() }
            .onChange(of: host.path.count) { _, count in
                guard let left = CheinLanePath.trimmed(pushed: pushed, hostCount: count, base: base) else { return }
                pushed = left
                if path != left { path = left }
            }
    }

    /// A lane root on a pushed page leaves by popping that page, not the outer frame.
    private var rootPop: (@MainActor @Sendable () -> Void)? {
        guard base > 0 else { return nil }
        let host = host, base = base
        return { host.pop(toCount: base - 1) }
    }

    private func sync() {
        // A pop and the lane's own path change can land in either order.
        if let left = CheinLanePath.trimmed(pushed: pushed, hostCount: host.path.count, base: base) {
            let next = CheinLanePath.following(pop: left, previous: pushed, path: path)
            pushed = left
            if next != path { path = next }
        }
        let step = CheinLanePath.plan(pushed: pushed, next: path, hostCount: host.path.count, base: base)
        guard step.drop > 0 || !step.append.isEmpty else { return }
        if step.drop > 0 { host.path.removeLast(min(step.drop, host.path.count)) }
        for route in step.append { host.path.append(CheinLaneEntry(owner: owner, route: route)) }
        pushed = path
    }
}

#if DEBUG && os(iOS)
/// Debug backstop: an owned stack's root must be the first page of its navigation controller.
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
                "A NavigationStack is nested inside another stack; host it with CheinLaneStack / CheinNavigationRoot and reset presentations with cheinOwnsNavigation()."
            )
        }
    }
}
#endif

/// A lane shown inside another stack's page. Its root pops that page (`dismiss`, whatever pushed it); `path[i]` is
/// presented by the page below it, so system back and edge swipe pop exactly one level and trim the lane path there.
private struct CheinHostedLane<Route: Hashable, Root: View, Page: View>: View {
    @Binding var path: [Route]
    let root: Root
    let page: (Route) -> Page
    @Environment(\.dismiss) private var dismiss
    @Environment(\.isPresented) private var isPresented
    @Environment(\.cheinLocalBack) private var localBack
    @Environment(\.cheinPushedPage) private var pushed

    var body: some View {
        root
            .modifier(CheinChainedPush(path: $path, index: 0, page: page))
            .onChange(of: path.count) { old, new in CheinPushKeyboard.close(from: old, to: new) }
            .environment(\.cheinLocalBack, rootPop ?? localBack)
            .environment(\.cheinLanePop, rootPop)
            // QA-257: a hosted root that something pushed is a pushed page; the bar already shows the system back.
            // A plain `navigationDestination` from a lane root carried `cheinPushedPage == false` up here, so the
            // root (member 主页, a DM) drew its lane back too: two back buttons, two bars.
            .environment(\.cheinPushedPage, pushed || rootPop != nil)
    }

    private var rootPop: (@MainActor @Sendable () -> Void)? {
        guard isPresented else { return nil }
        let dismiss = dismiss
        return { dismiss() }
    }
}

private struct CheinChainedPush<Route: Hashable, Page: View>: ViewModifier {
    @Binding var path: [Route]
    let index: Int
    let page: (Route) -> Page

    func body(content: Content) -> some View {
        content.navigationDestination(isPresented: shown) { destination }
    }

    private var shown: Binding<Bool> {
        let path = $path, index = index
        return Binding(
            get: { path.wrappedValue.count > index },
            set: { if !$0 { CheinChainedPush.pop(path, at: index) } }
        )
    }

    @ViewBuilder private var destination: some View {
        if index < path.count {
            AnyView(page(path[index]).modifier(CheinChainedPush(path: $path, index: index + 1, page: page)))
                .cheinStackTopBanner()
                .environment(\.cheinLocalBack, back)
                .environment(\.cheinLanePop, nil)
                .environment(\.cheinPushedPage, true)
                .cheinRoleBoundary()
        }
    }

    private var back: @MainActor @Sendable () -> Void {
        let path = $path, index = index
        return { CheinChainedPush.pop(path, at: index) }
    }

    private static func pop(_ path: Binding<[Route]>, at index: Int) {
        if path.wrappedValue.count > index { path.wrappedValue = CheinLanePath.popped(path.wrappedValue, at: index) }
    }
}
