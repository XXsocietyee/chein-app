import CheinDesign
import CheinRoute
import SwiftUI

/// The round channel button at the end of the city game's bar, with its number (open invites, else how many others are in
/// this game now). Opens the channel as a full-height sheet over the game; the game is held while the sheet is open.
/// While it is in the bar the channel reads who is here (`L19CityPlay.gameOpened` / `gameClosed`), and only while the app
/// is active. Supplied through `CheinCityShell.fill(channel:)` by lane city-messages once `L19CityPlay.shared.available`.
public struct L19CityChannelButton: View {
    let visit: CheinCityShell.Visit
    @ObservedObject private var play = L19CityPlay.shared
    @State private var open = false
    /// The channel closed for 登录; it opens again once the player has signed in.
    @State private var returnAfterSignIn: String?
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.cheinFrameOpen) private var frameOpen

    public init(visit: CheinCityShell.Visit) {
        self.visit = visit
    }

    private var lang: CheinLang { visit.lang }

    private var badge: Int? {
        L19CityPlayRules.badge(invites: play.invites.count, people: play.people.filter { $0.relation != .team }.count,
                               available: play.available)
    }

    public var body: some View {
        Group {
            if play.available {
                Button { open = true } label: { icon }
                    .accessibilityLabel(Text(L19CityChannelCopy.channel.text(lang)))
                    .accessibilityValue(badge.map { Text(verbatim: String($0)) } ?? Text(verbatim: ""))
            } else {
                // Keeps onAppear / onDisappear; city-messages supplies the button only once the channel is available.
                Color.clear.frame(width: 0, height: 0).accessibilityHidden(true)
            }
        }
        .onAppear { play.gameOpened(pageID: visit.pageID) }
        .onDisappear { play.gameClosed() }
        .onChange(of: scenePhase) { _, phase in play.setAppActive(phase == .active) }
        .sheet(isPresented: $open) {
            L19CityChannel(visit: visit, close: { open = false }, signIn: signIn)
        }
        .cheinHoldsCityGame(while: open)
        // The button stays in the bar for the whole visit, so the haptics live here once: a light tap on send, invite and
        // ✓ / ✕, success on "in the team". No sounds.
        .sensoryFeedback(.impact(weight: .light), trigger: play.tapped)
        .sensoryFeedback(.success, trigger: play.joined)
        .cheinResumesAfterSignIn($returnAfterSignIn) { _ in
            play.retry()
            open = true
        }
    }

    private func signIn() {
        returnAfterSignIn = "channel"
        open = false
        frameOpen?("login")
    }

    @ViewBuilder private var icon: some View {
        let glyph = Image(systemName: "person.2")
            .font(.body.weight(.semibold))
            .foregroundStyle(Color.white)
            .frame(minWidth: 44, minHeight: 44)
        Group {
            if #available(iOS 26.0, macOS 26.0, *) {
                // The bar's own glass; no second background.
                glyph
            } else {
                glyph.background(Circle().fill(L19CityChannelPalette.control).frame(width: 34, height: 34))
            }
        }
        .overlay(alignment: .topTrailing) {
            if let badge {
                Text(verbatim: badge > 99 ? "99+" : String(badge))
                    .font(.caption2.weight(.bold))
                    .monospacedDigit()
                    .foregroundStyle(Color.black)
                    .padding(.horizontal, 4)
                    .frame(minWidth: 17, minHeight: 17)
                    .background(Capsule().fill(Color.white))
                    .offset(x: -2, y: 4)
                    .accessibilityHidden(true)
            }
        }
    }
}
