import SwiftUI

/// Cross-lane page lookup. Lanes only know their own pages; when a lane is asked for a page it
/// does not own, it shows `CheinRoutedPage`, which asks the app (`CheinApp`) for the owning lane.
@MainActor
public enum CheinRoute {
    public typealias Resolver = @MainActor (_ id: String, _ state: String, _ params: [String: String]) -> AnyView?

    public static var resolver: Resolver?
    /// True when some lane owns `id` (set by the app together with `resolver`).
    nonisolated(unsafe) public static var owns: ((String) -> Bool)?

    /// Set by the frame while it has pushed pages: pops the outer page. A lane whose own stack is
    /// already at its root calls `exitRoute()` from its back action, so the back button on a page
    /// opened from another lane returns to that lane instead of doing nothing.
    nonisolated(unsafe) public static var exit: (() -> Void)? {
        didSet { exitRevision &+= 1 }
    }
    /// A delayed action must not pop a replacement frame.
    nonisolated(unsafe) public private(set) static var exitRevision: UInt64 = 0
    nonisolated public static var hasExit: Bool { exit != nil }
    @discardableResult
    nonisolated public static func exitRoute() -> Bool {
        guard let exit else { return false }
        let revision = exitRevision
        DispatchQueue.main.async {
            guard revision == exitRevision else { return }
            exit()
        }
        return true
    }

    nonisolated public static func canOpen(_ id: String) -> Bool { owns?(id) ?? false }

    public static func view(_ id: String, state: String = "normal", params: [String: String] = [:]) -> AnyView? {
        resolver?(id, state, params)
    }
}

/// Drop-in for a lane's "unknown page" branch: renders the owning lane's screen, or `fallback`
/// when no lane owns `id` (previews and unit tests run without the app resolver).
public struct CheinRoutedPage<Fallback: View>: View {
    private let id: String
    private let state: String
    private let params: [String: String]
    private let fallback: Fallback

    public init(id: String, state: String = "normal", params: [String: String] = [:], @ViewBuilder fallback: () -> Fallback) {
        self.id = id
        self.state = state
        self.params = params
        self.fallback = fallback()
    }

    public var body: some View {
        if let routed = CheinRoute.view(id, state: state, params: params) {
            routed
        } else {
            fallback
        }
    }
}

extension CheinRoutedPage where Fallback == EmptyView {
    public init(id: String, state: String = "normal", params: [String: String] = [:]) {
        self.init(id: id, state: state, params: params) { EmptyView() }
    }
}
