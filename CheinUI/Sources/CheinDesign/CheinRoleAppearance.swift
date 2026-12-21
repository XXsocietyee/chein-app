import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

// U10d (QA-193 / QA-182, OWNER-DECISIONS-1219 #12): the colour scheme follows the role of the PRESENTED page — player
// pages always dark, merchant pages always light, never the system appearance.
//
// One source of truth: a page states its role with `cheinMerchantSide()` (or `cheinPageColorScheme(_:)`); a player page
// states nothing. Every presentation boundary — a lane's navigation destination, a page the frame pushes, the root of a
// sheet or cover (`cheinOwnsNavigation()`) — is a `cheinRoleBoundary()`: it reads the role of the page inside it and,
// while that page is on screen, asks its presentation's `CheinRoleArbiter` for the page's scheme. The presentation root
// (`cheinRolePresentation(default:)`, set by CheinAppRoot and by each sheet / cover) applies the winner with
// `.preferredColorScheme`, so the status bar, bar titles, glass buttons, menus, alerts and keyboard all take the page's
// scheme, and each boundary pins its own navigation bar to the role (`toolbarColorScheme` / `toolbarBackground`).
//
// A preference alone could not do this: `.preferredColorScheme` set by a parent replaces a child's, and a preference
// does not reliably cross a NavigationStack destination or a sheet. The arbiter is reached through the environment
// instead, and a request only counts while its page is in the window (UIKit takes covered stack pages out of it).

/// The scheme a page asks for (`cheinMerchantSide()` asks for `.light`). Read by the boundaries around the page; the
/// deepest one on screen decides, so a page nested in another (a hosted lane's push) wins over its host.
public struct CheinPageColorSchemeKey: PreferenceKey {
    public static let defaultValue: ColorScheme? = nil
    public static func reduce(value: inout ColorScheme?, nextValue: () -> ColorScheme?) {
        value = nextValue() ?? value
    }
}

/// One presentation's scheme (the window, or a sheet / cover). Among the boundaries in the window, the deepest wins (a
/// merchant page root inside the destination that shows it); among equals, the one that came on screen last (a push
/// registers above the page it covers; a pop puts the covered page back in the window and it registers again).
@MainActor
@Observable
public final class CheinRoleArbiter {
    private struct Request { let depth: Int; let scheme: ColorScheme; let order: Int }
    // Only `scheme` is observed; the bookkeeping is written from UIKit callbacks and must not re-run SwiftUI updates.
    @ObservationIgnored private var requests: [UUID: Request] = [:]
    @ObservationIgnored private var counter = 0
    /// The scheme of the page on top, nil while no boundary is on screen (the presentation's default applies).
    public private(set) var scheme: ColorScheme?

    public init() {}

    func register(_ token: UUID, depth: Int, scheme: ColorScheme) {
        if let existing = requests[token], existing.depth == depth, existing.scheme == scheme { return }
        counter += 1
        // A page that only changes its role keeps its place; one that comes back on screen re-registers as new.
        requests[token] = Request(depth: depth, scheme: scheme, order: requests[token]?.order ?? counter)
        resolve()
    }

    func unregister(_ token: UUID) {
        guard requests.removeValue(forKey: token) != nil else { return }
        resolve()
    }

    private func resolve() {
        let winner = requests.values.max { lhs, rhs in
            lhs.depth != rhs.depth ? lhs.depth < rhs.depth : lhs.order < rhs.order
        }?.scheme
        if scheme != winner { scheme = winner }
    }
}

extension EnvironmentValues {
    /// The arbiter of the presentation this view is in (nil outside a `cheinRolePresentation` root).
    @Entry public var cheinRoleArbiter: CheinRoleArbiter?
    /// True on a page the frame keeps drawn under the pushed one (its parallax layer): it never asks for the scheme.
    @Entry public var cheinRoleCovered: Bool = false
    /// How many role boundaries enclose this view.
    @Entry var cheinRoleDepth: Int = 0
}

extension View {
    /// Asks the presentation for `scheme` while this page is shown (nil: the page's role default, player dark).
    public func cheinPageColorScheme(_ scheme: ColorScheme?) -> some View {
        preference(key: CheinPageColorSchemeKey.self, value: scheme)
    }

    /// A presentation boundary (navigation destination, pushed frame page, sheet or cover root): the page inside sets
    /// the presentation's scheme while it is on screen, and its navigation bar takes the page's role.
    public func cheinRoleBoundary() -> some View {
        modifier(CheinRoleBoundary(fixed: nil, bar: true))
    }

    /// A page root of a fixed role (`cheinMerchantSide()`): a boundary that does not wait for the page to declare it,
    /// and pins its bar to the role (paper ground, dark ink, dark status bar on the merchant side).
    public func cheinRoleBoundary(fixed scheme: ColorScheme) -> some View {
        modifier(CheinRoleBoundary(fixed: scheme, bar: true))
    }

    /// The root of a presentation (the window, a sheet, a cover): applies the scheme of the page on top, `fallback`
    /// while none has asked (nil: the role of the page that presents it, `cheinPalette`). Also a boundary for its content.
    public func cheinRolePresentation(default fallback: ColorScheme? = nil) -> some View {
        modifier(CheinRolePresentation(fallback: fallback))
    }

    /// A page drawn under the pushed one (kept for the swipe-back parallax): it does not take part in the scheme.
    public func cheinRoleCovered(_ covered: Bool = true) -> some View {
        environment(\.cheinRoleCovered, covered)
            .transformPreference(CheinPageColorSchemeKey.self) { if covered { $0 = nil } }
    }
}

private struct CheinRolePresentation: ViewModifier {
    let fallback: ColorScheme?
    @State private var arbiter = CheinRoleArbiter()
    @Environment(\.cheinPalette) private var palette

    func body(content: Content) -> some View {
        let scheme = arbiter.scheme ?? fallback ?? palette.colorScheme
        content
            // The root boundary leaves the bars alone: a change there must never touch the whole shell's structure.
            .modifier(CheinRoleBoundary(fixed: nil, bar: false))
            .environment(\.cheinRoleArbiter, arbiter)
            .environment(\.cheinRoleCovered, false)
            .environment(\.cheinRoleDepth, 0)
            .preferredColorScheme(scheme)
    }
}

private struct CheinRoleBoundary: ViewModifier {
    let fixed: ColorScheme?
    let bar: Bool
    @State private var declared: ColorScheme?
    @Environment(\.cheinRoleArbiter) private var arbiter
    @Environment(\.cheinRoleCovered) private var covered
    @Environment(\.cheinRoleDepth) private var depth

    func body(content: Content) -> some View {
        let scheme = fixed ?? declared ?? .dark
        content
            .environment(\.cheinRoleDepth, depth + 1)
            .onPreferenceChange(CheinPageColorSchemeKey.self) { value in
                if fixed == nil, declared != value { declared = value }
            }
            // The bar's view structure depends only on `fixed` (never on a declared value arriving later), so a role
            // arriving through the preference never rebuilds the page it wraps.
            .modifier(CheinRoleBar(scheme: scheme, paper: bar && fixed == .light, applies: bar))
            .background {
                #if canImport(UIKit)
                if let arbiter, !covered {
                    CheinRoleRequestHost(arbiter: arbiter, depth: depth + 1, scheme: scheme)
                        .allowsHitTesting(false)
                        .accessibilityHidden(true)
                }
                #endif
            }
    }
}

/// The page's navigation bar in its role. A merchant page root (`paper`) gives the bar the paper ground and the light
/// scheme; other boundaries only set the bar's scheme. Every page keeps its own bar background visibility.
private struct CheinRoleBar: ViewModifier {
    let scheme: ColorScheme
    let paper: Bool
    let applies: Bool

    func body(content: Content) -> some View {
        #if os(iOS)
        if paper {
            // The colour only shows where the bar draws a background (scrolled content); a page that runs its hero under
            // a clear bar keeps it. Dark ink and status bar come from the presentation's light scheme.
            content
                .toolbarBackground(CheinPalette.merchant.ground, for: .navigationBar)
                .toolbarColorScheme(.light, for: .navigationBar)
        } else if applies {
            content.toolbarColorScheme(scheme, for: .navigationBar)
        } else {
            content
        }
        #else
        content
        #endif
    }
}

#if canImport(UIKit)
/// Registers its page's scheme while it is in a window; covered stack pages leave the window and withdraw.
private struct CheinRoleRequestHost: UIViewRepresentable {
    let arbiter: CheinRoleArbiter
    let depth: Int
    let scheme: ColorScheme

    func makeUIView(context: Context) -> CheinRoleRequestView {
        let view = CheinRoleRequestView()
        view.isUserInteractionEnabled = false
        view.isAccessibilityElement = false
        view.backgroundColor = .clear
        view.configure(arbiter: arbiter, depth: depth, scheme: scheme)
        return view
    }

    func updateUIView(_ uiView: CheinRoleRequestView, context: Context) {
        uiView.configure(arbiter: arbiter, depth: depth, scheme: scheme)
    }

    static func dismantleUIView(_ uiView: CheinRoleRequestView, coordinator: ()) {
        uiView.withdraw()
    }
}

final class CheinRoleRequestView: UIView {
    private let token = UUID()
    private weak var arbiter: CheinRoleArbiter?
    private var depth = 0
    private var scheme: ColorScheme = .dark

    func configure(arbiter: CheinRoleArbiter, depth: Int, scheme: ColorScheme) {
        if self.arbiter !== arbiter {
            let token = token
            DispatchQueue.main.async { [weak old = self.arbiter] in old?.unregister(token) }
        }
        self.arbiter = arbiter
        self.depth = depth
        self.scheme = scheme
        sync()
    }

    func withdraw() {
        let token = token
        DispatchQueue.main.async { [weak arbiter] in arbiter?.unregister(token) }
    }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        sync()
    }

    /// Deferred to the next main-queue turn: the presentation's scheme must not change in the middle of a SwiftUI update,
    /// and the requests of one pass settle together in the order they were made.
    private func sync() {
        DispatchQueue.main.async { [weak self] in
            guard let self, let arbiter = self.arbiter else { return }
            if self.window != nil {
                arbiter.register(self.token, depth: self.depth, scheme: self.scheme)
            } else {
                arbiter.unregister(self.token)
            }
        }
    }
}
#endif
