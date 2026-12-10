import SwiftUI

/// Lane liquid-social (std-refs 12-10 "Liquid Dark"): the screen ground for clubs, channels, square, IM, friends,
/// teams and reports. Player (dark) screens get the shared `cyLiquidCanvas()` — black OLED canvas with one soft ambient
/// glow pooled low, tinted by the active theme look. Light domains (merchant / owner tools) keep their grouped page
/// colour, so a merchant screen never turns black. List and Form backgrounds are hidden so the canvas shows through.
private struct SocialLiquidCanvas: ViewModifier {
    @Environment(\.colorScheme) private var colorScheme

    @ViewBuilder
    func body(content: Content) -> some View {
        if colorScheme == .dark {
            content
                .scrollContentBackground(.hidden)
                .cyLiquidCanvas()
        } else {
            content
                .scrollContentBackground(.hidden)
                .background(CYDS.Tone.bg.ignoresSafeArea())
        }
    }
}

extension View {
    /// Liquid Dark ground for a social-area screen. Apply once per screen, inside any `cyDomainScreen` /
    /// `cyPushedChrome(domain:)` so the domain's colour scheme is already set here.
    func socialLiquidCanvas() -> some View {
        modifier(SocialLiquidCanvas())
    }
}
