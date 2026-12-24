#if DEBUG
import Foundation
import CheinRoute
import L02Discover
import L03RoamLive
import L04Passport
import L05Journey
import L06Messages
import L08Clubs
import L09ClubOffice
import L12Passes
import L13Orders
import L14Wallet
import L19Games

/// DEBUG `--fixture-world` for every non-game domain (F11, wave-1224): after the live providers are registered for a
/// session, the fixture providers replace them for the requested domains (`--fixture-domains`, default all), seen as
/// `--fixture-role` (default member). Files: handoff/fixtures/fixture-<domain>-1224.json, bundled in Debug only.
/// Gameplay keeps its own fixture (`L19FixtureWorld`, same argument). Docs: handoff/fixtures/README.md.
/// Release: this file compiles out, and `tools/ci/check_release_fixture_free.sh` proves it.
@MainActor enum CheinDataFixtureWorldRegistration {
    @discardableResult
    static func install(arguments: [String] = ProcessInfo.processInfo.arguments, bundle: Bundle = .main) -> Set<CheinFixtureDomain> {
        var docs: [CheinFixtureDomain: CheinFixtureNode] = [:]
        let loaded = CheinFixtureInstall.run(arguments: arguments, bundle: bundle) { domain, doc in docs[domain] = doc }
        if let doc = docs[.clubs] {
            let clubs = L08ClubsFixtureData(doc)
            CheinData.register(L08ClubsData.self, clubs)
            CheinData.register(L08ClubAdminData.self, L08ClubAdminFixtureData(sharing: clubs))
        }
        if let doc = docs[.events] {
            CheinData.register(L12PassesData.self, L12PassesFixtureData(doc))
        }
        if let doc = docs[.orders] {
            // QA-290 (#618): with the gameplay fixture on, 票夹 keeps its k1–k3 tickets over the orders fixture.
            let orders = L13OrdersFixtureData(doc)
            let tickets: L13OrdersData = L19FixtureWorld.active ? L13FixtureOrders(base: orders) : orders
            CheinData.register(L13OrdersData.self, tickets)
        }
        if let doc = docs[.merchant] {
            let office = L09ClubOfficeFixtureData(doc)
            CheinData.register(L09ClubOfficeData.self, office)
            CheinData.register(L09PayoutData.self, office)
            CheinData.register(L09EventOpsData.self, office)
            CheinData.register(L14WalletData.self, L14WalletFixtureData(doc))
        }
        if let doc = docs[.social] {
            CheinData.register((any L06MessagesData).self, L06MessagesFixtureData(doc))
            CheinData.register((any CheinCommunityData).self, CheinCommunityFixtureData(doc))
        }
        if docs[.social] != nil || docs[.notifications] != nil {
            CheinData.register(L02DiscoverSocialData.self,
                               L02DiscoverSocialFixtureData(social: docs[.social], notifications: docs[.notifications]))
        }
        if let doc = docs[.passport] {
            let passport = L04PassportFixtureData(doc)
            CheinData.register(L04PassportData.self, passport as L04PassportData)
            CheinData.register((any CheinCityStampGateData).self, passport as any CheinCityStampGateData)
            CheinData.register(L05JourneyData.self, L05JourneyFixtureData(doc))
        }
        if let doc = docs[.roam] {
            CheinData.register(L03RoamLiveData.self, L03RoamLiveFixtureData(doc))
        }
        return loaded
    }
}
#endif
