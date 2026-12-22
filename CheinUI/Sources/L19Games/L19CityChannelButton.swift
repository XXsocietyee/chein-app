import CheinDesign
import CheinRoute
import SwiftUI

/// Bottom leading over City Orienteering: the channel button and an arriving invite once the channel is available
/// (`playTogether` is on), until then the 队伍 button.
struct L19CityCorner: View {
    let pageID: String
    @ObservedObject private var play = L19CityPlay.shared
    @Environment(\.cheinLang) private var lang

    var body: some View {
        if play.available {
            ZStack(alignment: .top) {
                L19CityChannelButton(pageID: pageID)
                    .padding(.leading, 14)
                    .padding(.bottom, CheinRadius.xs)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomLeading)
                L19CityInviteNotice(visit: CheinCityShell.Visit(pageID: pageID, lang: lang))
            }
        } else {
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
    @ScaledMetric(relativeTo: .body) private var size: CGFloat = 48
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
        } label: { icon }
            .buttonStyle(L19Press())
            .accessibilityLabel(Text(L19CityChannelCopy.channel.text(lang)))
            .accessibilityValue(badge.map { Text(verbatim: String($0)) } ?? Text(verbatim: ""))
            .background { L19CityVisitMark(pageID: pageID).accessibilityHidden(true) }
            .onChange(of: scenePhase) { _, phase in play.setAppActive(phase == .active) }
            .modifier(L19CityFullPage(open: $open, closed: closed) { page })
            // The button stays for the whole visit, so the haptics live here once: a light tap on send, invite and
            // ✓ / ✕, success on "in the team". No sounds.
            .sensoryFeedback(.impact(weight: .light), trigger: play.tapped)
            .sensoryFeedback(.success, trigger: play.joined)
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

    private var icon: some View {
        let side = max(size, CheinHit.minimum)
        return Image(systemName: "person.2")
            .font(.chein(.body, weight: .medium))
            .foregroundStyle(Color.white)
            .frame(width: side, height: side)
            .background(L19TeamPanelPalette.control, in: Circle())
            .overlay(alignment: .topTrailing) {
                if let badge {
                    Text(verbatim: badge > 99 ? "99+" : String(badge))
                        .font(.chein(.caption, weight: .bold).monospacedDigit())
                        .foregroundStyle(Color.black)
                        .padding(.horizontal, 5)
                        .frame(minWidth: 19, minHeight: 19)
                        .background(Color.white, in: Capsule())
                        .overlay(Capsule().strokeBorder(Color.black, lineWidth: 2))
                        .offset(x: 2, y: -3)
                        .accessibilityHidden(true)
                }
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
/// Tells the channel that the game is open for exactly as long as the button exists. Not onAppear / onDisappear: those can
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
