import CheinDesign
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

/// The warm paper ground of the CheinUI player pages, for the older profile, report and broken-link screens. A light
/// domain keeps its own page colour.
private struct PlayerPaperCanvas: ViewModifier {
    @Environment(\.colorScheme) private var colorScheme

    func body(content: Content) -> some View {
        content
            .scrollContentBackground(.hidden)
            .background((colorScheme == .dark ? CheinPaper.ground : CYDS.Tone.bg).ignoresSafeArea())
    }
}

/// A list row on that ground.
struct PlayerPaperRow: View {
    @Environment(\.colorScheme) private var colorScheme
    var body: some View { colorScheme == .dark ? CheinPaper.card : CYDS.Tone.card }
}

extension View {
    func playerPaperCanvas() -> some View { modifier(PlayerPaperCanvas()) }

    /// Liquid Dark ground for a social-area screen. Apply once per screen, inside any `cyDomainScreen` /
    /// `cyPushedChrome(domain:)` so the domain's colour scheme is already set here.
    func socialLiquidCanvas() -> some View {
        modifier(SocialLiquidCanvas())
    }
}
