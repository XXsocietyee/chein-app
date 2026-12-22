import Combine
import Foundation
import CheinRoute
import L05Journey
import L19Games

/// Live data for the City Orienteering pet screen (`L19CityPetScreen`). Reads only what the app already reads, through the
/// L05 provider (same readers, same approved picture origins): object cards (`api/object-card/list`) and the roam stamp
/// album (`api/roam/stamp/list`). No new endpoint, no write. Story endings are not on the shelf: the app has no
/// account-wide endings read (only per topic and run).
///
/// 它记得 and the letters stay on this phone (`L19CityPetStore`); this provider removes an account's box when that account
/// signs out, expires or is deleted (all three end with `session.account` leaving that account).
@MainActor final class L19CityPetLive: L19CityPetData {
    private weak var session: AppSession?
    private var lastAccount: String?
    private var watch: AnyCancellable?

    init(session: AppSession) {
        self.session = session
        lastAccount = Self.key(session.account)
        watch = session.$account
            .map { Self.key($0) }
            .removeDuplicates()
            .sink { [weak self] key in
                MainActor.assumeIsolated { self?.accountChanged(to: key) }
            }
    }

    private static func key(_ account: Account?) -> String? {
        account.map { String($0.id) }
    }

    private func accountChanged(to key: String?) {
        if let old = lastAccount, old != key { L19CityPetStore.shared.forget(account: old) }
        lastAccount = key
    }

    var l19CityPetAccount: String? {
        guard let session, session.isSignedIn else { return nil }
        return Self.key(session.account)
    }

    func l19CityPetShelf() async -> CheinLoad<[L19CityPetFind]> {
        guard l19CityPetAccount != nil else { return .failed(message: L19CityPetSignedOut) }
        guard let journey = CheinData.resolve(L05JourneyData.self) else { return .failed(message: "unavailable") }
        var finds: [L19CityPetFind] = []
        var failures = 0
        switch await journey.l05Objects(category: "all") {
        case .loaded(let page):
            finds += page.objects.filter { !$0.generating }.map {
                L19CityPetFind(id: "o" + $0.id, kind: .objectCard, title: $0.title, picture: $0.picture)
            }
        case .failed(let message):
            if message == L05JourneySignedOut { return .failed(message: L19CityPetSignedOut) }
            failures += 1
        case .empty, .loading:
            break
        }
        switch await journey.l05Stamps(page: 1, pageSize: 24) {
        case .loaded(let page):
            finds += page.stamps.map { L19CityPetFind(id: "s" + $0.id, kind: .stamp, title: $0.caption, picture: $0.picture) }
        case .failed(let message):
            if message == L05JourneySignedOut { return .failed(message: L19CityPetSignedOut) }
            failures += 1
        case .empty, .loading:
            break
        }
        if failures == 2 { return .failed(message: "network") }
        return finds.isEmpty ? .empty : .loaded(finds)
    }

    /// The app records no distance this screen can read for City Orienteering (the old play screen's
    /// `CityOrientationLocationObserver` is not reachable from L19), so the letter leaves the distance line out.
    func l19CityPetWalkedMeters(pageID: String) -> Double? { nil }

    func l19CityPetSignIn() {
        PlayerJourneySignInBridge.shared.request()
    }
}

@MainActor enum L19CityPetLiveRegistration {
    static func register(_ session: AppSession) {
        CheinData.register(L19CityPetData.self, L19CityPetLive(session: session) as L19CityPetData)
    }
}
