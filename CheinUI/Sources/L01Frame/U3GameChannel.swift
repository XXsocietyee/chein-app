import CheinDesign
import CheinRoute
import SwiftUI

/// The channel page over a game (`CheinCityShell.channelPage`): the same page as the channel tab, opened on the game's own
/// server, with a way back to the game, its own navigation stack and no tab bar.
public struct L01GameChannel: View {
    private let visit: CheinCityShell.Visit
    @StateObject private var session: L01Session
    @State private var path: [U3GameChannelRoute] = []
    @ObservedObject private var guests = CheinChannelGuests.shared

    public init(visit: CheinCityShell.Visit) {
        self.visit = visit
        _session = StateObject(wrappedValue: {
            let session = L01Session()
            session.channelServer = CheinChannelGuests.shared.all.first?.id ?? U3ChannelLiveRules.messages
            return session
        }())
    }

    public var body: some View {
        CheinLaneStack(path: $path) {
            U3ChannelLivePage(place: U3ChannelLivePage.Place(
                backTitle: guests.all.first?.name ?? CheinCopy(zh: "游戏", en: "Game"),
                backLabel: CheinCopy(zh: "返回游戏", en: "Back to the game"),
                back: { visit.close() },
                open: { path.append(U3GameChannelRoute(id: $0, params: $1)) },
                signIn: { visit.signIn() }
            ))
            #if os(iOS)
            // native-ok: the approved page brings its own back bar; pushed pages keep the system bar and the edge swipe
            .toolbar(.hidden, for: .navigationBar)
            #endif
        } destination: { route in
            U3GameChannelPage(route: route)
        }
        .modifier(U3GameChannelNotes())
        .environmentObject(session)
        .environment(\.cheinLang, visit.lang)
        // The stack of the page under the game does not reach into the cover.
        .cheinOwnsNavigation()
    }
}

struct U3GameChannelRoute: Hashable {
    let id: String
    let params: [String: String]
}

private struct U3GameChannelPage: View {
    let route: U3GameChannelRoute
    @Environment(\.cheinSessionPage) private var sessionPage

    var body: some View {
        if let sessionPage, let path = L01HostedPage.sessionPath(for: route.id, params: route.params) {
            sessionPage(path).id(path)
        } else {
            CheinRoutedPage(id: route.id, params: route.params)
        }
    }
}

/// The questions, menus and short notes the app's shell shows for its pages; the shell is behind the game here.
private struct U3GameChannelNotes: ViewModifier {
    @EnvironmentObject private var session: L01Session
    @Environment(\.accessibilityReduceMotion) private var reduce

    func body(content: Content) -> some View {
        content
            .modifier(L01Popups(active: true))
            .overlay(alignment: .bottom) {
                if let outcome = session.outcome {
                    L01Text(outcome)
                        .font(.chein(.footnote, weight: .semibold))
                        .foregroundStyle(CheinColor.primaryText)
                        .padding(.horizontal, CheinSpace.side)
                        .frame(minHeight: CheinHit.minimum)
                        .background(CheinColor.primaryFill, in: Capsule())
                        .padding(.bottom, CheinSpace.side)
                        .allowsHitTesting(false)
                        .transition(.opacity)
                        .accessibilityAddTraits(.isStaticText)
                }
            }
            .animation(reduce ? nil : CheinMotion.sheet, value: session.outcome?.zh)
            .task(id: session.outcome?.zh) {
                guard session.outcome != nil, (try? await Task.sleep(for: .seconds(CheinUndo.window / 2))) != nil else { return }
                session.outcome = nil
            }
    }
}
