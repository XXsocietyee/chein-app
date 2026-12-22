import Combine
import SwiftUI
import CheinRoute
import L19Games

/// Puts City Orienteering's three screens together (lane city-messages, design/ui1-1222 BRIEF-5): 消息 from this lane,
/// 故事 is the owner's page inside `L19CityPager`, 宠物 from lane city-pet, and the channel button and the invite pill from
/// lane city-channel. Started once per session from `CheinDataLiveRegistry.register` (PR "Shared entries").
///
/// At launch the shell gets the two side screens without `channel` and `notice`: an empty bar button would show as an empty
/// glass circle. Once `L19CityPlay.shared.available` is true (switch `playTogether` on), `fill` is called again with both;
/// an open visit keeps its game page and its screens.
@MainActor
enum CheinCityScreens {
    private static weak var session: AppSession?
    private static var watch: AnyCancellable?

    static func start(_ session: AppSession) {
        // CheinDataLiveRegistry resets every provider before it registers, so the phrases client goes in every time.
        CheinCityPhrasesLiveRegistration.register(session)
        guard self.session !== session || watch == nil else { return }
        self.session = session
        fill(available: false)
        L19CityPlay.shared.prepare()
        watch = observe(L19CityPlay.shared.$available.eraseToAnyPublisher())
    }

    /// The signed-in account, as text, for the 消息 screen's recent list; nil while signed out.
    static func accountKey() -> String? {
        session?.account.map { String($0.id) }
    }

    /// Fills again whenever `available` changes. On sign-out #758 turns `available` false first, so the shell's last fill
    /// is the one without the channel and the notice (CheinCityMessagesTests.testSignOutFillsWithoutTheChannel).
    static func observe(_ available: AnyPublisher<Bool, Never>, shell: CheinCityShell = .shared) -> AnyCancellable {
        available
            .removeDuplicates()
            .sink { on in MainActor.assumeIsolated { fill(available: on, shell: shell) } }
    }

    static func fill(available: Bool, shell: CheinCityShell = .shared) {
        let parts = CheinCityScreensRules.parts(available: available)
        shell.fill(
            messages: { AnyView(CheinCityMessagesScreen(visit: $0)) },
            pet: { AnyView(L19CityPetScreen(visit: $0)) },
            channel: parts.channel ? { AnyView(L19CityChannelButton(visit: $0)) } : nil,
            notice: parts.notice ? { AnyView(L19CityInviteNotice(visit: $0)) } : nil
        )
    }
}

enum CheinCityScreensRules {
    struct Parts: Equatable {
        let channel: Bool
        let notice: Bool
    }

    /// The channel button and the invite pill come only together, and only while the channel is available.
    static func parts(available: Bool) -> Parts {
        Parts(channel: available, notice: available)
    }
}

@MainActor
enum CheinCityPhrasesLiveRegistration {
    static func register(_ session: AppSession) {
        CheinData.register((any CheinCityPhrasesData).self, CheinCityPhrasesLive(session: session))
    }
}
