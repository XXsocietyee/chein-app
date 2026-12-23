import CheinDesign
import CheinRoute

/// Registers every lane's live data provider for a signed-in session (12-17 data wave).
/// Pages resolve these through `CheinData`; with nothing registered (guest) they show the prototype fixtures.
@MainActor enum CheinDataLiveRegistry {
    private static weak var current: AppSession?
    static var isSignedIn: Bool { current?.account != nil }

    /// Idempotent per session: SwiftUI re-creates the root view often; providers keep their caches.
    static func register(_ session: AppSession) {
        guard current !== session || !CheinData.isLive else { return }
        current = session
        CheinData.reset()
        CheinAgeGateLive.install()
        // QA-414: the support sheets offer what this player can use: China the phone, US the e-mail once set; no chat yet.
        CheinSupportLine.source = { [weak session] in
            CheinDataLiveRegistry.supportContact(market: UserMarketMemory.legalDocumentMarket(deployment: session?.operationalMarket))
        }
        L01FrameLiveRegistration.register(session)
        L02DiscoverLiveRegistration.register(session)
        L02DiscoverSocialLiveRegistration.register(session)
        L03RoamLiveLiveRegistration.register(session)
        L04PassportLiveRegistration.register(session)
        L05JourneyLiveRegistration.register(session)
        L06MessagesLiveRegistration.register(session)
        L08ClubsLiveRegistration.register(session)
        CheinData.register(CheinDirectorDesk.self, CheinDirectorDeskLive(session: session))
        L09ClubOfficeLiveRegistration.register(session)
        L10TeamsLiveRegistration.register(session)
        let clubLoopFlags = ClubLoopFlags(session: session)
        L08ClubLoopLiveRegistration.register(session, flags: clubLoopFlags)
        L10PickupLiveRegistration.register(session, flags: clubLoopFlags)
        L11CheckoutLiveRegistration.register(session)
        L12PassesLiveRegistration.register(session)
        L13OrdersLiveRegistration.register(session)
        L14WalletLiveRegistration.register(session)
        L15AccountProfileLiveRegistration.register(session)
        L15SettingsLiveRegistration.register(session)
        SignedInDevicesLiveRegistration.register(session)
        SupportRequestsLiveRegistration.register(session) // st-support: 客服记录
        L15LoginPasswordLive.register(session) // 设置 → 登录密码
        PrivacyYourDataLiveRegistration.register(session)
        L16GrowthLiveRegistration.register(session)
        L17TopicsLiveRegistration.register(session)
        CheinUsageLiveRegistration.register(session)
        L18PublishLiveRegistration.register(session)
        L20PlayLiveRegistration.register(session)
        CheinSafetyLiveRegistration.register(session)
        CheinCommunityLiveRegistration.register(session)
        L19FinishLiveRegistration.register(session)
        L19GameReportLiveRegistration.register(session) // G6
        L19CityPlayLiveRegistration.register(session)
        L19CityPetLiveRegistration.register(session)
        #if DEBUG
        // `--fixture-world`: fixture data sources for the non-game domains replace the live ones (handoff/fixtures).
        CheinDataFixtureWorldRegistration.install()
        #endif
    }

    /// What the support sheets may offer a player of `market`. No support conversation exists in the app yet.
    static func supportContact(market: RegionalMarket?, address: String = SettingsSourceContact.usSupportEmail) -> CheinSupportContact {
        CheinSupportContact(
            phone: SettingsSourceContact.phone(market: market) != nil,
            email: SettingsSourceContact.email(market: market, address: address),
            chat: false
        )
    }

    static func clear() {
        current = nil
        CheinSupportLine.source = nil
        CheinData.reset()
        CheinBlocked.shared.replace([])
        L19CityPlayLiveRegistration.clear()
    }
}
