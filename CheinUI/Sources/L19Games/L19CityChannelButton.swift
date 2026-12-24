import CheinDesign
import CheinRoute
import SwiftUI

/// When the shell draws the corner over City Orienteering. Also while `playTogether` is still unknown and the player has no
/// team: only the corner's visit mark reads the switch again (when the game opens and 30 s later), so without it the
/// channel button would stay away after the switch turned on.
enum L19CityCornerRules {
    static func draws(hasTeam: Bool, available: Bool, playSwitch: L19CitySwitch) -> Bool {
        hasTeam || available || playSwitch == .unknown
    }
}

/// Over City Orienteering: the channel button and an arriving invite once the channel is available (`playTogether` is on),
/// until then the 队伍 button when there is a team. The visit mark lives here, not in the button: a switch read as unknown
/// is read again when the game opens and 30 s later, while no button is shown.
struct L19CityCorner: View {
    let pageID: String
    /// The 队伍 button stands here while the channel is not available; without a team nothing is shown.
    var showsTeam = true
    @ObservedObject private var play = L19CityPlay.shared
    @ObservedObject private var gameBack = L19GameBackState.shared
    @Environment(\.cheinLang) private var lang

    var body: some View {
        // A sibling, not a background: with no team and no channel the content is empty, and an empty view gets no background.
        ZStack {
            L19CityVisitMark(pageID: pageID)
                .frame(width: 0, height: 0)
                .accessibilityHidden(true)
            content
        }
    }

    @ViewBuilder private var content: some View {
        if play.available {
            ZStack(alignment: .top) {
                // Hidden, not removed, while a sheet or the panel of the game is open: removing it means "the player left" (L19CityVisitMark).
                L19CityChannelButton(pageID: pageID)
                    .opacity(gameBack.now.panel ? 0 : 1)
                    .allowsHitTesting(!gameBack.now.panel)
                    .accessibilityHidden(gameBack.now.panel)
                    .padding(.trailing, L19GameColumn.trailing)
                    .padding(.bottom, L19GameColumn.bottom)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing)
                L19CityInviteNotice(visit: CheinCityShell.Visit(pageID: pageID, lang: lang))
                    // Below the back button and the game's first row.
                    .padding(.top, CheinHit.minimum)
            }
        } else if showsTeam {
            L19TeamPanelOverlay()
        }
    }
}

/// The round channel button with its number (open invites, else how many others are in this game now). Opens the channel
/// as a full page over the game; the game stays loaded and pauses while the page is open.
struct L19CityChannelButton: View {
    let pageID: String
    @ObservedObject private var play = L19CityPlay.shared
    @State private var open = false
    /// 登录 was tapped: the sign-in opens once the channel page is gone, so two full pages never move at the same time.
    @State private var opensSignIn = false
    /// The channel closed for 登录; it opens again once the player has signed in.
    @State private var returnAfterSignIn: String?
    @Environment(\.cheinLang) private var lang
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.cheinFrameOpen) private var frameOpen

    private var visit: CheinCityShell.Visit {
        CheinCityShell.Visit(pageID: pageID, lang: lang, close: { open = false }, signIn: {
            returnAfterSignIn = "channel"
            opensSignIn = true
            open = false
        })
    }

    private var badge: Int? {
        L19CityPlayRules.badge(invites: play.invites.count, people: play.people.filter { $0.relation != .team }.count,
                               available: play.available)
    }

    var body: some View {
        Button {
            returnAfterSignIn = nil
            open = true
        } label: {
            // The size and place of the game's round button, which the app hides; the kit's style keeps at least 44 pt.
            Image(systemName: "bubble.left.and.bubble.right").frame(width: L19GameColumn.size, height: L19GameColumn.size)
        }
            .buttonStyle(CheinPaperGlassStyle())
            .overlay(alignment: .topTrailing) { number }
            .accessibilityLabel(Text(L19CityChannelCopy.channel.text(lang)))
            .accessibilityValue(badge.map { Text(verbatim: String($0)) } ?? Text(verbatim: ""))
            .onChange(of: scenePhase) { _, phase in play.setAppActive(phase == .active) }
            .modifier(L19CityFullPage(open: $open, closed: closed) { page })
            // The button stays for the whole visit, so the haptics live here once: a light tap on send, invite and
            // ✓ / ✕, success on "in the team". No sounds.
            .cheinHaptic(.light, trigger: play.tapped)
            .cheinHaptic(.success, trigger: play.joined)
            .cheinResumesAfterSignIn($returnAfterSignIn) { _ in
                play.retry()
                open = true
            }
    }

    private var page: some View {
        let visit = visit
        return Group {
            if let channelPage = CheinCityShell.shared.channelPage {
                channelPage(visit)
            } else {
                L19CityChannel(visit: visit, close: { visit.close() }, signIn: { visit.signIn() })
            }
        }
        .cheinHoldsCityGame(while: true)
    }

    private func closed() {
        guard opensSignIn else { return }
        opensSignIn = false
        frameOpen?("login")
    }

    @ViewBuilder private var number: some View {
        if let badge {
            Text(verbatim: badge > 99 ? "99+" : String(badge))
                .font(.chein(.caption, weight: .bold).monospacedDigit())
                .foregroundStyle(Color.black)
                .padding(.horizontal, 5)
                .frame(minWidth: 19, minHeight: 19)
                .background(Color.white, in: Capsule())
                .overlay(Capsule().strokeBorder(Color.black, lineWidth: 2))
                .offset(x: 2, y: -3)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
        }
    }
}

/// The system's full page; macOS builds of the package have only the sheet.
private struct L19CityFullPage<Page: View>: ViewModifier {
    @Binding var open: Bool
    let closed: () -> Void
    @ViewBuilder let page: () -> Page

    func body(content: Content) -> some View {
        #if os(iOS)
        content.fullScreenCover(isPresented: $open, onDismiss: closed, content: page)
        #else
        content.sheet(isPresented: $open, onDismiss: closed, content: page)
        #endif
    }
}

/// Which visits have the channel button now. Pure, tested in L19GamesTests/CityCornerTests.
struct L19CityVisits {
    private var open: Set<ObjectIdentifier> = []

    mutating func opened(_ visit: ObjectIdentifier) { open.insert(visit) }

    /// True when it was the last one: the player left the game. A visit that ends after the next one began changes nothing.
    mutating func closed(_ visit: ObjectIdentifier) -> Bool {
        open.remove(visit) != nil && open.isEmpty
    }
}

#if os(iOS)
/// Tells the channel that the game is open for exactly as long as the corner exists. Not onAppear / onDisappear: those can
/// also fire when the full page covers the button, and leaving the game ends this player's open invites on the server.
private struct L19CityVisitMark: UIViewRepresentable {
    let pageID: String

    final class Visit {}

    @MainActor private static var visits = L19CityVisits()

    func makeCoordinator() -> Visit { Visit() }

    func makeUIView(context: Context) -> UIView {
        Self.visits.opened(ObjectIdentifier(context.coordinator))
        // The next turn of the main queue: a SwiftUI update must not publish.
        DispatchQueue.main.async { [pageID] in
            MainActor.assumeIsolated { L19CityPlay.shared.gameOpened(pageID: pageID) }
        }
        let view = UIView()
        view.isUserInteractionEnabled = false
        return view
    }

    func updateUIView(_ view: UIView, context: Context) {}

    static func dismantleUIView(_ view: UIView, coordinator: Visit) {
        guard visits.closed(ObjectIdentifier(coordinator)) else { return }
        DispatchQueue.main.async {
            MainActor.assumeIsolated { L19CityPlay.shared.gameClosed() }
        }
    }
}
#else
private struct L19CityVisitMark: View {
    let pageID: String

    var body: some View {
        Color.clear
            .onAppear { L19CityPlay.shared.gameOpened(pageID: pageID) }
            .onDisappear { L19CityPlay.shared.gameClosed() }
    }
}
#endif
