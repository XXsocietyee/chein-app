import CheinDesign
import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

/// The two app roles and the appearance each one owns.
/// Player surfaces are dark, merchant surfaces are light, regardless of the device appearance (G11: forced at the
/// role root for the whole window, sheets included).
/// This is a thin, additive layer over `ThemeDomain` (see `Theme.swift`); it adds no colours.
enum RoleTheme: String, CaseIterable, Equatable {
    case player, merchant

    /// The `ThemeDomain` whose generated tokens this role uses.
    var domain: ThemeDomain {
        switch self {
        case .player: return .player
        case .merchant: return .merchant
        }
    }

    var colorScheme: ColorScheme { domain.colorScheme }

    /// The scheme the role root applies: `colorScheme`, except that a debug launch with `--appearance light|dark`
    /// renders the whole role in that appearance so light mode can be reviewed (docs/design/appearance-20261210.md).
    var reviewScheme: ColorScheme {
        #if DEBUG
        return CYAppearanceArgument.requested() ?? colorScheme
        #else
        return colorScheme
        #endif
    }
}

private struct RoleThemeKey: EnvironmentKey {
    static let defaultValue = RoleTheme.player
}

extension EnvironmentValues {
    /// The role that owns the current view tree. Defaults to `.player`.
    var roleTheme: RoleTheme {
        get { self[RoleThemeKey.self] }
        set { self[RoleThemeKey.self] = newValue }
    }
}

extension View {
    /// Apply once at a role root (player shell or merchant console).
    /// Sets the role environment, the theme domain and the forced colour scheme.
    ///
    /// The root is the only place that sets the window's colour scheme: the role's own scheme, unless an in-window
    /// page has asked for another one through `themeDomain(_:)` (see `CYShellSchemeArbiter`). Before this, the root
    /// forced its scheme unconditionally and a light editor pushed from the dark player shell rendered in two themes.
    func roleTheme(_ role: RoleTheme) -> some View {
        modifier(RoleThemeRootModifier(role: role))
    }

    /// Apply to the content of a `.sheet`, `.fullScreenCover` or popover presented from a role root.
    /// Re-asserts the role's colour scheme so the sheet never follows the device appearance. Corners and
    /// background are the system sheet's (native-ios-r1 §3.4).
    func roleThemedPresentation() -> some View {
        modifier(RoleThemedPresentationModifier())
    }

    /// Apply player sheet glass (`rgba(44,44,46,.98)` + 24pt top corner radius) and dark player tokens
    /// directly onto a presented sheet hierarchy.
    /// Native restyle (native-ios-r1 §3.4): the system sheet in the player appearance. No custom corner radius
    /// or glass background; the name stays so call sites keep reading as "player sheet".
    func cyPlayerSheetGlass() -> some View {
        self.themeDomain(.player)
    }
}

private struct RoleThemeRootModifier: ViewModifier {
    let role: RoleTheme
    @State private var arbiter = CYShellSchemeArbiter()
    @Environment(\.cyInsideRoleRoot) private var insideRoleRoot

    func body(content: Content) -> some View {
        let scheme = arbiter.requestedScheme ?? role.reviewScheme
        content
            .environment(\.roleTheme, role)
            .themeDomainRoot(role.domain)
            .environment(\.cyShellSchemeArbiter, arbiter)
            .environment(\.cyInsideRoleRoot, true)
            .environment(\.colorScheme, scheme)
            .preferredColorScheme(scheme)
            // U10d: under the CheinUI shell the shell's scheme wins over this one; declare the role to the nearest
            // role boundary (`CheinRoleAppearance`) so the window follows this root while it is on screen.
            .cheinPageColorScheme(scheme)
            .toggleStyle(CYNativeSwitchToggleStyle())
            #if canImport(UIKit)
            // G11: the player is always dark and the merchant always light. `preferredColorScheme` stops at this
            // presentation, so sheets and covers used to follow the device appearance; the outermost role root
            // therefore also sets the window's own style, which every presentation in the window inherits.
            .background {
                if !insideRoleRoot {
                    CYRoleWindowSchemeHost(scheme: scheme)
                        .allowsHitTesting(false)
                        .accessibilityHidden(true)
                }
            }
            #endif
            #if canImport(UIKit)
            // Bar buttons (the system back chevron) follow UINavigationBar.tintColor, which the role root set for its
            // own domain. When a page of the other scheme is on top, tint them for that scheme, and back on pop.
            .onChange(of: arbiter.requestedScheme) { _, scheme in
                CYScreenChrome.retintNavigationBars(for: scheme ?? role.reviewScheme, role: role)
                CYScreenChrome.syncStatusBar(for: scheme ?? role.reviewScheme)
            }
            .onAppear { CYScreenChrome.syncStatusBar(for: arbiter.requestedScheme ?? role.reviewScheme) }
            #endif
    }
}

private struct CYInsideRoleRootKey: EnvironmentKey {
    static let defaultValue = false
}

extension EnvironmentValues {
    /// True below a `roleTheme(_:)` root. A nested role root does not touch the window's style.
    var cyInsideRoleRoot: Bool {
        get { self[CYInsideRoleRootKey.self] }
        set { self[CYInsideRoleRootKey.self] = newValue }
    }
}

#if canImport(UIKit)
/// Sets the hosting window's interface style to the role's scheme while its view is in that window.
private struct CYRoleWindowSchemeHost: UIViewRepresentable {
    let scheme: ColorScheme

    func makeUIView(context: Context) -> CYRoleWindowSchemeView {
        let view = CYRoleWindowSchemeView()
        view.isUserInteractionEnabled = false
        view.isAccessibilityElement = false
        view.backgroundColor = .clear
        view.scheme = scheme
        return view
    }

    func updateUIView(_ uiView: CYRoleWindowSchemeView, context: Context) {
        uiView.scheme = scheme
    }
}

private final class CYRoleWindowSchemeView: UIView {
    var scheme: ColorScheme = .dark {
        didSet { apply() }
    }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        apply()
    }

    private func apply() {
        guard let window else { return }
        let style: UIUserInterfaceStyle = scheme == .dark ? .dark : .light
        if window.overrideUserInterfaceStyle != style {
            window.overrideUserInterfaceStyle = style
        }
    }
}
#endif

private struct RoleThemedPresentationModifier: ViewModifier {
    @Environment(\.roleTheme) private var role

    func body(content: Content) -> some View {
        content
            .themeDomain(role.domain)
            // G11: a sheet never follows the device appearance; it keeps the role's scheme.
            .environment(\.colorScheme, role.reviewScheme)
            .preferredColorScheme(role.reviewScheme)
    }
}

#Preview("Player (dark)") {
    Text(verbatim: "Player")
        .padding()
        .roleTheme(.player)
}

#Preview("Merchant (light)") {
    Text(verbatim: "Merchant")
        .padding()
        .roleTheme(.merchant)
}

#Preview("Sheet inherits role") {
    Text(verbatim: "Sheet")
        .padding()
        .roleThemedPresentation()
        .roleTheme(.merchant)
}
