import SwiftUI

// G11 design system: the three page templates (DESIGN-SYSTEM.md §2b), derived from the mini-program.
// They wrap the chrome that already exists (`cyRootHeader`, `cyPushedChrome`, `cyPageTitle`, `cyHeroChrome`,
// `CYFooterBar`), so every screen names one template instead of assembling its own bars.
//
//   L1  first-level page (tab root)   MP tab-root pages + custom tabBar   `cyPageL1(_:)`
//   L2  second-level page (pushed)    MP cy-nav-bar                       `cyPageL2(_:)`, overlay: `cyPageL2Overlay(...)`
//   L3  full-screen flow / overlay    MP play / roam live / camera        `cyPageL3(onClose:)`
//
// Page states (list, grouped detail, form, map + sheet, gallery, empty, loading, error, guest) are states of a
// template, drawn with `CYSkeleton`, `CYEmptyState`, `CYErrorState` and `CYSignInRequiredState`.

extension View {
    /// L1 first-level page: big left-aligned title, no back button, tab bar visible, content in grouped sections,
    /// round glass actions top right (put them in the trailing toolbar).
    func cyPageL1(_ tab: RootTab, titleKey: String? = nil) -> some View {
        cyRootHeader(tab, titleKey: titleKey).cyPageBackground()
    }

    /// L2 second-level page: system back chevron, centred inline title, optional trailing actions, tab bar hidden.
    func cyPageL2(_ title: String.LocalizationValue) -> some View {
        cyPushedChrome().cyPageTitle(title).cyPageBackground()
    }

    /// L2 with an already-resolved title (an object's own name).
    func cyPageL2(verbatim title: String) -> some View {
        cyPushedChrome().cyPageTitle(verbatim: title).cyPageBackground()
    }

    /// L2 overlay variant over a hero photo or map: transparent bar with the glass back button
    /// (`CYHeroBackButton` in the hero's top-leading overlay) until the hero has scrolled away.
    func cyPageL2Overlay(heroScrolledAway: Bool) -> some View {
        cyHeroChrome(heroScrolledAway: heroScrolledAway).cyPageBackground()
    }

    /// The one primary action of a page, FLOATING over the content at the bottom (§6.3): no bar, gradient or
    /// background behind the button. At most one per page; secondary actions and confirmations open a `CYSheet`.
    /// The content keeps scrolling under it and gets the bottom inset it needs to clear the button.
    func cyFloatingPrimary<Actions: View>(@ViewBuilder _ actions: @escaping () -> Actions) -> some View {
        // MP `cy-footer-bar` (owner 12-11): page-coloured bar, `--cy-comp-footer-pad-y` above and below, pill buttons.
        safeAreaInset(edge: .bottom, spacing: 0) {
            VStack(spacing: 0) {
                actions()
                    .padding(.horizontal, CYDS.Space.pageX)
                    .padding(.top, CYMP.Length.compFooterPadY)
                    .padding(.bottom, CYMP.Length.compFooterPadY)
            }
            .background(CYDS.Tone.bg)
            .environment(\.cyMPBottomBar, true)
        }
    }

    /// v1 name of `cyFloatingPrimary`.
    func cyPinnedPrimary<Actions: View>(@ViewBuilder _ actions: @escaping () -> Actions) -> some View {
        cyFloatingPrimary(actions)
    }

    /// L3 full-screen flow / overlay (play, roam live, camera, finish): no navigation bar, no tab bar, a glass ✕
    /// top left, immersive content.
    func cyPageL3(onClose: @escaping () -> Void) -> some View {
        modifier(CYPageL3Modifier(onClose: onClose))
    }
}

private struct CYPageL3Modifier: ViewModifier {
    let onClose: () -> Void

    func body(content: Content) -> some View {
        content
            .cyHideTabBar(true)
            .toolbar(.hidden, for: .navigationBar)
            .cyPageBackground()
            .overlay(alignment: .topLeading) {
                CYGlassIconButton.close(action: onClose)
                    .padding(.leading, CYDS.Space.pageX)
                    .padding(.top, CYDS.Space.x2)
            }
    }
}
