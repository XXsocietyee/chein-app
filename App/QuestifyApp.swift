import CheinApp
import CheinDesign
import SwiftUI

@main
struct QuestifyApp: App {
    @StateObject private var sessionContainer = AppSessionContainer()
    @AppStorage(AppLanguage.storageKey) private var storedLanguage = RegionalLaunchConfiguration.language(nil).rawValue
    init() {
        // Critical path only. Live Activities and plan-activity observation run on the next main
        // turn (`ColdStartDeferredLaunch`), after this frame can commit.
        MPNotificationTapRouter.shared.attach()
        QuestWidgetBoardPublisher.installControlRoute()
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("--uitesting-reset-language") {
            UserDefaults.standard.set(AppLanguage.system.rawValue,forKey:"preferences.language")
            UserDefaults.standard.removeObject(forKey:"roamLivePurposeAcceptedV1") // tests start on the first-GO consent card
        }
        if ProcessInfo.processInfo.arguments.contains("--uitesting-first-launch-language") {
            UserDefaults.standard.removeObject(forKey:"preferences.language")
        }
        FirstLaunchOnboarding.resetIfRequested() // `--reset-onboarding`: show the first-launch flow again
        #endif
    }
    var body: some Scene {
        WindowGroup {
            if CheinNativeUI.enabled {
                Group {
                    if let session = sessionContainer.session {
                        NativeSessionRoot(session: session, language: storedLanguage)
                    } else {
                        CheinAppRoot(lang: CheinNativeUI.lang(storedLanguage), account: nil,
                                     destination: { _ in AnyView(NativeLoginHost(session: nil)) },
                                     login: { AnyView(NativeLoginHost(session: nil)) })
                    }
                }
                .modifier(AppLanguageEnvironment(stored: storedLanguage))
            } else {
            Group {
                #if DEBUG
                if let designFixture = AppStoreScreenshotHarness.mountedFixtureID(arguments: ProcessInfo.processInfo.arguments) ?? fixtureArgument("--design-fixture") {
                    // Shared views inside fixtures (wallet, club me pages) read `@EnvironmentObject AppSession`.
                    if let session = sessionContainer.session {
                        DesignFixtureRegistry.make(designFixture).environmentObject(session).cyFixtureAppearance(designFixtureScheme(designFixture))
                    } else {
                        DesignFixtureRegistry.make(designFixture).cyFixtureAppearance(designFixtureScheme(designFixture))
                    }
                } else if ProcessInfo.processInfo.arguments.contains("--owner-draft-fixture") {
                    OwnerDraftFixtureHost(mode: fixtureArgument("--owner-draft-fixture") ?? "ready")
                } else if ProcessInfo.processInfo.arguments.contains("--ops-safety-fixture") {
                    OpsSafetyFixtureHost(scenario: fixtureArgument("--ops-safety-fixture") ?? "theme")
                } else if ProcessInfo.processInfo.arguments.contains("--group-poll-fixture") {
                    GroupPollFixtureRoot(scenario: fixtureArgument("--group-poll-fixture") ?? "success")
                } else if ProcessInfo.processInfo.arguments.contains("--native-navigation-fixture") {
                    NativeNavigationFixtureView(mode: fixtureArgument("--native-navigation-fixture") ?? "error")
                } else if ProcessInfo.processInfo.arguments.contains("--native-verification-fixture") {
                    NativeVerificationFixtureView(scenario: fixtureArgument("--native-verification-fixture") ?? "success")
                } else if ProcessInfo.processInfo.arguments.contains("--merchant-npc-fixture") {
                    NavigationStack { MerchantNPCFixtureView() }
                } else if ProcessInfo.processInfo.arguments.contains("--merchant-ai-commerce-fixture") {
                    MerchantAICommerceFixtureHost()
                } else if ProcessInfo.processInfo.arguments.contains("--publisher-lifecycle-fixture") {
                    PublisherLifecycleFixtureRoot()
                } else if ProcessInfo.processInfo.arguments.contains("--retained-images-fixture") {
                    RetainedImageFixtureView(mode: fixtureArgument("--retained-images-fixture") ?? "success")
                } else if ProcessInfo.processInfo.arguments.contains("--square-governance-fixture") {
                    SquareGovernanceFixtureHost()
                } else if ProcessInfo.processInfo.arguments.contains("--shop-npc-fixture") {
                    ShopNPCFixtureView(enabled: fixtureArgument("--shop-npc-fixture") == "enabled")
                } else if ProcessInfo.processInfo.arguments.contains("--club-community-fixture") {
                    ClubCommunityFixtureRoot()
                } else if ProcessInfo.processInfo.arguments.contains("--public-merchant-home-fixture") {
                    PublicMerchantHomeFixtureView(scenario: fixtureArgument("--public-merchant-home-fixture") ?? "profile")
                } else if ProcessInfo.processInfo.arguments.contains("--door-referral-fixture") {
                    DoorReferralFixtureView()
                } else if ProcessInfo.processInfo.arguments.contains("--merchant-marketing-fixture") {
                    MerchantMarketingFixtureHost(scenario: fixtureArgument("--merchant-marketing-scenario") ?? "normal", initialSurface: MerchantMarketingCoordinator.Surface(rawValue: fixtureArgument("--merchant-marketing-fixture") ?? "dashboard") ?? .dashboard)
                } else if ProcessInfo.processInfo.arguments.contains("--im-expanded-fixture") {
                    IMExpandedFixtureRoot(scenario: ProcessInfo.processInfo.arguments.last ?? "dormant")
                } else if ProcessInfo.processInfo.arguments.contains("--ui-coupon-management") {
                    CouponManagementFixtureHost()
                } else if WalletCommerceFixtureHost.selected {
                    WalletCommerceFixtureHost()
                } else if ProcessInfo.processInfo.arguments.contains("--ui-publishing-modes") {
                    PublishingModesFixtureHost()
                } else if ProcessInfo.processInfo.arguments.contains("--nearby-team-fixture") {
                    NearbyTeamFixtureRoot()
                } else if ProcessInfo.processInfo.arguments.contains("--official-action-fixture") {
                    OfficialActionFixtureHost()
                } else if ProcessInfo.processInfo.arguments.contains("--second-registration-fixture") {
                    SecondRegistrationFixtureHost(scenario: fixtureArgument("--second-registration-fixture") ?? "mature")
                } else if ProcessInfo.processInfo.arguments.contains("--uitesting-merchant-engagement-fixture") {
                    MerchantEngagementFixtureHostView()
                } else if ProcessInfo.processInfo.arguments.contains("--uitesting-merchant-business-fixture") {
                    MerchantBusinessFixtureHostView()
                } else if ProcessInfo.processInfo.arguments.contains("--merchant-city-template-handoff-fixture") {
                    MerchantCityTemplateHandoffFixtureHost()
                } else if ProcessInfo.processInfo.arguments.contains("--uitesting-merchant-content-fixture") {
                    MerchantContentFixtureScenarioView()
                } else if ProcessInfo.processInfo.arguments.contains("--cooperation-flow-fixture") {
                    CoopFlowFixtureHost()
                } else if ProcessInfo.processInfo.arguments.contains("--uitesting-club-governance") {
                    ClubGovernanceFixtureHost()
                } else if ProcessInfo.processInfo.arguments.contains("--ui-template-authoring") {
                    TemplateAuthoringFixtureHostView()
                } else if ProcessInfo.processInfo.arguments.contains("--uitesting-order-lifecycle-fixture") {
                    OrderLifecycleFixtureHostView()
                } else if RoamSubpageFixtureHost.selected {
                    RoamSubpageFixtureHost()
                } else if RoamExperienceFixtureHostView.selected {
                    RoamExperienceFixtureHostView()
                } else if RoamHomeFixtureHostView.selected {
                    RoamHomeFixtureHostView()
                } else if let scenario=ActivityFixtureScenario.selected(arguments:ProcessInfo.processInfo.arguments) {
                    ActivityFixtureRootView(scenario:scenario)
                } else if let merchant=MerchantFixtureScenario.selected(arguments:ProcessInfo.processInfo.arguments) {
                    MerchantFixtureRootView(scenario:merchant)
                } else if ProcessInfo.processInfo.arguments.contains("--uitesting-merchant-operations-fixture") {
                    MerchantOperationsFixtureHostView()
                } else if let onboarding=MerchantOnboardingFixtureRoot.selected(arguments:ProcessInfo.processInfo.arguments) {
                    MerchantOnboardingFixtureRoot(name:onboarding)
                } else if let club=ClubFixtureScenario.selected(arguments:ProcessInfo.processInfo.arguments) {
                    ClubFixtureRootView(scenario:club)
                } else if let clubOperations = ClubOperationsFixtureHostView.selected(arguments: ProcessInfo.processInfo.arguments) {
                    ClubOperationsFixtureHostView(scenario: clubOperations)
                } else if let clubManagement=ClubManagementFixtureScenario.selected(arguments:ProcessInfo.processInfo.arguments) {
                    ClubManagementFixtureRootView(scenario:clubManagement)
                } else if ProcessInfo.processInfo.arguments.contains("--uitesting-profile-invite-reward-review") {
                    ProfileInviteRewardReviewFixtureHost(scenario: fixtureArgument("--profile-invite-reward-review-scenario") ?? "complete")
                } else if ProcessInfo.processInfo.arguments.contains("--uitesting-profile-participation-schedule") {
                    ProfileParticipationScheduleFixtureHost(scenario: fixtureArgument("--profile-participation-schedule-scenario") ?? "near")
                } else if ProcessInfo.processInfo.arguments.contains("--uitesting-profile-order-filters") {
                    ProfileOrderFilterFixtureHost(empty: ProcessInfo.processInfo.arguments.contains("--profile-order-filters-empty"))
                } else if ProcessInfo.processInfo.arguments.contains("--uitesting-profile-self-orders") {
                    ProfileSelfOrdersFixtureHost(scenario: fixtureArgument("--profile-self-orders-scenario") ?? "content")
                } else if ProcessInfo.processInfo.arguments.contains("--uitesting-profile-complaint") {
                    ProfileComplaintPreparationFixtureView(scenario: fixtureArgument("--profile-complaint-scenario") ?? "content")
                } else if ProcessInfo.processInfo.arguments.contains("--uitesting-profile-local-cover") {
                    ProfileLocalCoverFixtureHost()
                } else if ProcessInfo.processInfo.arguments.contains("--uitesting-profile-favorite-removal") {
                    ProfileFavoriteRemovalFixtureHost(scenario: fixtureArgument("--profile-favorite-removal-scenario") ?? "content")
                } else if ProcessInfo.processInfo.arguments.contains("--uitesting-profile-self-edit-return") {
                    ProfileSelfEditFixtureHost(scenario: fixtureArgument("--profile-self-edit-scenario") ?? "own")
                } else if ProcessInfo.processInfo.arguments.contains("--uitesting-profile-self-medals") {
                    ProfileSelfMedalsFixtureHost(scenario: fixtureArgument("--profile-self-medals-scenario") ?? "content")
                } else if MemberParityFixture.isSelected {
                    MemberParityFixtureRouter()
                } else if ProcessInfo.processInfo.arguments.contains("--uitesting-profile-self-growth") {
                    ProfileSelfGrowthFixtureHost(scenario: fixtureArgument("--profile-self-growth-scenario") ?? "content")
                } else if ProcessInfo.processInfo.arguments.contains("--uitesting-profile-self-projects") {
                    ProfileSelfProjectsFixtureHost(scenario: fixtureArgument("--profile-self-projects-scenario") ?? "content")
                } else if ProcessInfo.processInfo.arguments.contains("--uitesting-profile-author-posts-refresh") {
                    ProfileAuthorPostsRefreshFixtureHost(scenario: fixtureArgument("--profile-author-posts-scenario") ?? "content")
                } else if let profileEdit=ProfileEditFixtureScenario.selected(arguments:ProcessInfo.processInfo.arguments) {
                    ProfileEditFixtureHost(scenario:profileEdit)
                } else if let clubAction=ClubActionFixtureScenario.selected(arguments:ProcessInfo.processInfo.arguments) {
                    ClubActionFixtureRootView(scenario:clubAction)
                } else if let registration=RegistrationFixtureScenario.selected(arguments:ProcessInfo.processInfo.arguments) {
                    RegistrationFixtureHostView(scenario:registration)
                } else if ProcessInfo.processInfo.arguments.contains("--uitesting-map-core-entry") {
                    MapCoreEntryFixtureHost()
                } else if let module=ModuleFixture.selected {
                    ModuleFixtureRootView(module:module)
                } else if let session=sessionContainer.session {
                    SessionRootView(session:session).questPlanTokenRegistration(session)
                        .safeAreaInset(edge: .bottom) {
                            if let fixture = sessionContainer.couponRuntime {
                                CouponRuntimeEvidence(fixture: fixture, session: session)
                            }
                            if let fixture = sessionContainer.integratedAcceptance {
                                IntegratedNativeAcceptanceEvidence(fixture: fixture, session: session)
                            }
                        }
                }
                #else
                if let session=sessionContainer.session {
                    SessionRootView(session:session).questPlanTokenRegistration(session)
                }
                #endif
            }
            .modifier(ColdStartDeferredLaunch())
            .cyPresentationBackdropHost()
            .modifier(AppLanguageEnvironment(stored: storedLanguage))
            .tint(CYColor.brand)
            .islandRoot()
            #if DEBUG
            .modifier(FixtureThemeDomainModifier(isFixture: sessionContainer.session == nil && !sessionContainer.isDesignFixture))
            #endif
            }
        }
    }
}

#if DEBUG
/// Fixture roots skip the session roots, so they apply the same merchant-light, player-dark rule here.
/// A test that sets its own appearance through launch arguments keeps it.
private struct FixtureThemeDomainModifier: ViewModifier {
    let isFixture: Bool
    private var domain: ThemeDomain? {
        let arguments = ProcessInfo.processInfo.arguments
        guard isFixture, !arguments.contains("--uitesting-dark"), !arguments.contains("--uitesting-light") else { return nil }
        return arguments.joined(separator: " ").lowercased().contains("merchant") ? .merchant : .player
    }
    func body(content: Content) -> some View {
        if let domain { content.themeDomain(domain).cyScreenStyle() } else { content }
    }
}
#endif

/// Preserve the app-scoped production session without constructing it in fixture mode.
@MainActor
final class AppSessionContainer: ObservableObject {
    let session: AppSession?
    #if DEBUG
    let integratedAcceptance: IntegratedNativeAcceptanceFixture?
    let couponRuntime: CouponRuntimeFixture?
    /// `--design-fixture <id>` mounts a fixture screen with its own readers; the root keeps its theme rule as before.
    let isDesignFixture: Bool
    #endif

    init(composition: AppCompositionRoot? = nil, arguments: [String] = ProcessInfo.processInfo.arguments) {
        #if DEBUG
        AppStoreScreenshotHarness.applyStoredLanguage(arguments: arguments)
        if AppStoreScreenshotHarness.mountedFixtureID(arguments: arguments) != nil {
            integratedAcceptance = nil
            couponRuntime = nil
            isDesignFixture = false
            session = nil
            return
        }
        // mp-home r3 (16:53 sweep, d2-home dimmed under the launch screen): a design fixture never shows the session
        // root, so building the production session (account restore, network clients) only delayed the first frame.
        let designIndex = arguments.firstIndex(of: "--design-fixture")
        let designFixture = composition == nil && designIndex.map { arguments.indices.contains($0 + 1) && !arguments[$0 + 1].hasPrefix("--") } == true
        isDesignFixture = designFixture
        // Coordinator 18:30: the session is still built for design fixtures. Fixtures such as d4-badges, d4-stamps and
        // e4-tickets read `@EnvironmentObject AppSession`; skipping it trapped them at launch ("No ObservableObject of
        // type AppSession"). The slow first frame in the 16:53/17:3x sweeps was machine load, not the session.
        let fixture = composition == nil ? IntegratedNativeAcceptanceFixture.selected(arguments: arguments) : nil
        integratedAcceptance = fixture
        let coupon = composition == nil ? CouponRuntimeFixture.selected(arguments) : nil
        couponRuntime = coupon
        if let coupon {
            let acceptedSession = coupon.composition().makeSession()
            session = acceptedSession; coupon.session = acceptedSession
            return
        }
        if let fixture {
            let acceptedSession = fixture.makeComposition().makeSession()
            session = acceptedSession
            fixture.session = acceptedSession
            return
        }
        if ProcessInfo.processInfo.arguments.contains("--owner-draft-fixture") || ProcessInfo.processInfo.arguments.contains("--group-poll-fixture") || ProcessInfo.processInfo.arguments.contains("--native-navigation-fixture") || ProcessInfo.processInfo.arguments.contains("--native-verification-fixture") || ProcessInfo.processInfo.arguments.contains("--merchant-npc-fixture") || ProcessInfo.processInfo.arguments.contains("--publisher-lifecycle-fixture") || ProcessInfo.processInfo.arguments.contains("--retained-images-fixture") || ProcessInfo.processInfo.arguments.contains("--square-governance-fixture") || ProcessInfo.processInfo.arguments.contains("--shop-npc-fixture") || ProcessInfo.processInfo.arguments.contains("--club-community-fixture") || ProcessInfo.processInfo.arguments.contains("--public-merchant-home-fixture") || ProcessInfo.processInfo.arguments.contains("--door-referral-fixture") || ProcessInfo.processInfo.arguments.contains("--merchant-marketing-fixture") || ProcessInfo.processInfo.arguments.contains("--im-expanded-fixture") || ProcessInfo.processInfo.arguments.contains("--ui-coupon-management") || WalletCommerceFixtureHost.selected || ProcessInfo.processInfo.arguments.contains("--ui-publishing-modes") ||
           ProcessInfo.processInfo.arguments.contains("--nearby-team-fixture") ||
           ProcessInfo.processInfo.arguments.contains("--official-action-fixture") ||
           ProcessInfo.processInfo.arguments.contains("--uitesting-club-governance") ||
           ProcessInfo.processInfo.arguments.contains("--ui-template-authoring") ||
           ProcessInfo.processInfo.arguments.contains("--uitesting-order-lifecycle-fixture") ||
           ProcessInfo.processInfo.arguments.contains("--uitesting-merchant-engagement-fixture") ||
           ProcessInfo.processInfo.arguments.contains("--uitesting-merchant-business-fixture") ||
           ProcessInfo.processInfo.arguments.contains("--uitesting-merchant-content-fixture") ||
           ProcessInfo.processInfo.arguments.contains("--cooperation-flow-fixture") ||
           RoamExperienceFixtureHostView.selected || RoamHomeFixtureHostView.selected || RoamSubpageFixtureHost.selected || ActivityFixtureScenario.selected(arguments:ProcessInfo.processInfo.arguments) != nil ||
           MerchantFixtureScenario.selected(arguments:ProcessInfo.processInfo.arguments) != nil || ModuleFixture.selected != nil ||
           ProcessInfo.processInfo.arguments.contains("--uitesting-merchant-operations-fixture") ||
           MerchantOnboardingFixtureRoot.selected(arguments:ProcessInfo.processInfo.arguments) != nil ||
           ClubFixtureScenario.selected(arguments:ProcessInfo.processInfo.arguments) != nil ||
           ClubActionFixtureScenario.selected(arguments:ProcessInfo.processInfo.arguments) != nil ||
           ClubOperationsFixtureHostView.selected(arguments: ProcessInfo.processInfo.arguments) != nil ||
           ClubManagementFixtureScenario.selected(arguments:ProcessInfo.processInfo.arguments) != nil ||
           ProcessInfo.processInfo.arguments.contains("--uitesting-profile-invite-reward-review") ||
           ProcessInfo.processInfo.arguments.contains("--uitesting-profile-participation-schedule") ||
           ProcessInfo.processInfo.arguments.contains("--uitesting-profile-order-filters") ||
           ProcessInfo.processInfo.arguments.contains("--uitesting-profile-self-orders") ||
           ProcessInfo.processInfo.arguments.contains("--uitesting-profile-complaint") ||
           ProcessInfo.processInfo.arguments.contains("--uitesting-profile-local-cover") ||
           ProcessInfo.processInfo.arguments.contains("--uitesting-profile-favorite-removal") ||
           ProcessInfo.processInfo.arguments.contains("--uitesting-profile-self-edit-return") ||
           ProcessInfo.processInfo.arguments.contains("--uitesting-profile-self-medals") ||
           MemberParityFixture.isSelected ||
           ProcessInfo.processInfo.arguments.contains("--uitesting-profile-self-growth") ||
           ProcessInfo.processInfo.arguments.contains("--uitesting-profile-self-projects") ||
           ProcessInfo.processInfo.arguments.contains("--uitesting-profile-author-posts-refresh") ||
           ProfileEditFixtureScenario.selected(arguments:ProcessInfo.processInfo.arguments) != nil ||
           RegistrationFixtureScenario.selected(arguments:ProcessInfo.processInfo.arguments) != nil {
            session=nil
            return
        }
        #endif
        session=(composition ?? RegionalLaunchConfiguration.composition).makeSession()
    }
}

/// Identity of the signed-in account for the one-shot merchant-mode request. A refresh with the same values does not retry.
private struct MerchantModeBoot: Equatable {
    let accountID: Int?
    let revision: UInt64
    let role: String
    let userType: Int?
    let isSignedIn: Bool
    let isConfigured: Bool
}

/// Only the normal root starts account restoration.
@MainActor
struct SessionRootView: View {
    @Environment(\.scenePhase) private var personalShareScenePhase
    @ObservedObject var session: AppSession
    @StateObject private var merchantRootCoordinator = MerchantRootModeCoordinator()
    /// G2-launch: a returning guest opens on the tabs (MP: no sign-in on open); first run shows the welcome.
    @State private var browsingAsGuest=WelcomeGuestLaunch.startsAsGuest()
    /// cloud-1205 onboarding: the designed flow in front of the welcome screen, once (`FirstLaunchOnboarding.isEnabled`).
    @State private var showsFirstLaunchOnboarding=FirstLaunchOnboarding.shouldPresent()
    /// The flow ended on 创建账号: the welcome screen opens its own sign-in sheet once.
    @State private var welcomeOpensSignIn=false
    @State private var selectedTab=RootTab.home
    /// W3-6: one-shot presentation requests from a chein:// link; the owning screen clears them when it consumes them.
    @State private var deepLinkTicketPass=false
    /// mp-nav r3: the wallet ticket a chein://ticket/<id> link (event-countdown widget) names; the pass sheet leads with it.
    @State private var deepLinkTicketID: Int?
    @State private var deepLinkClubID: Int?
    /// mp-nav r3: `talent/list?tab=feed|club` from a link / notification preselects the 发现 top tab.
    @State private var deepLinkClubTopTab: ClubTabPresentation.TopTab?
    @State private var showsAreaPicker=false
    @State private var presentation = RootPresentationCoordinator()
    @State private var reachability = NetworkReachability()
    @State private var homeTabBarVisibility = CYTabBarVisibility()
    @State private var roamTabBarVisibility = CYTabBarVisibility()
    @State private var publishTabBarVisibility = CYTabBarVisibility()
    @State private var clubTabBarVisibility = CYTabBarVisibility()
    @State private var mineTabBarVisibility = CYTabBarVisibility()
    @State private var isTabBarHidden = false
    /// L1 P-004: sign-in opens as one sheet over the current tab; the optional action resumes after it.
    @State private var showsRootSignIn = false
    @State private var resumeAfterSignIn: (@MainActor () -> Void)?
    /// Location monitor and a parked control route wait until the first frame has had a turn.
    @State private var pastFirstFrame = false
    /// Roam, publish, club, and mine stay out of the first tab body.
    @State private var nonHomeTabsArmed = false
    @State private var nonHomeTabsReady = false
    #if DEBUG
    @State private var showsScannerFixture = false
    #endif

    @ViewBuilder private var homeTab: some View {
                    SessionHomeFeedView(onSignIn:{ requestSignIn() },onStartRoam:{ selectedTab = .roam })
                        .environment(\.cyTabBarVisibility, homeTabBarVisibility)
                        .modifier(activeSessionBar)
                        .onAppear {
                            guard !nonHomeTabsArmed else { return }
                            nonHomeTabsArmed = true
                            DispatchQueue.main.async { nonHomeTabsReady = true }
                        }
    }

    /// The home tab is built with the first tab body. The other four wait until that body has appeared,
    /// or until the player selects one of them.
    @ViewBuilder private func deferredTab<Content: View>(_ tab: RootTab, @ViewBuilder content: () -> Content) -> some View {
        if selectedTab == tab || nonHomeTabsReady {
            content()
        } else {
            Color.clear.accessibilityHidden(true)
        }
    }

    /// 漫游 tab root. Native r2 (`NativeR2Flags.mapHome`, default on): the Apple-Maps-style map home, with the
    /// City board as a map mode. Flag off: the City Monopoly map (owner Q9, P 210:8322); hold to start opens the live roam.
    @ViewBuilder private var roamTab: some View {
        deferredTab(.roam) {
        if NativeR2Flags.mapHome {
                    RoamMapHomeView(dependencies: roamMapHomeDependencies)
                        .environment(\.roamPOIActions, session.makeRoamPOIActions())
                        .environment(\.roamReceivedStampReader, session.roamReceivedStampReader)
                        .environment(\.roamPassportHistoryReader, session.roamPassportHistoryReader)
                        .environment(\.roamPlaceExtrasProvider, { poiID in poiID > 0 ? RoamPlaceExtrasProduction(poiID: poiID, session: session) : nil })
                        .environment(\.inGameChannelHost, session.inGameChannelHost)
                        .themeDomain(.player)
                        .environment(\.cyTabBarVisibility, roamTabBarVisibility)
                        .modifier(activeSessionBar)
        } else {
                    SessionCityRoamRoot(liveDestination: { AnyView(RoamLiveSessionView(controller: session.makeRoamLiveSessionController(), localHistoryReader: session.roamExperienceReader, albumMetadataReader: session.roamAlbumMetadataReader, tileMemoryReader: session.roamTileMemoryReader, featureFlags: { await session.roamFeatureFlags() }).environment(\.inGameChannelHost, session.inGameChannelHost).environment(\.roamOfficialArrival, RoamOfficialArrivalDeps(reader: session.officialEventReader, actions: session.officialActionCoordinator)).environment(\.roamRunnerActions, session.roamRunnerActions).environment(\.roamPresenceVisibility, { [weak presenceOwner = session] in await presenceOwner?.setRoamPresenceVisibility(sessionID: $0, visible: $1) }).environment(\.roamClearLocal, { [weak clearOwner = session] in clearOwner?.clearRoamLocalHistory() ?? false }).environment(\.roamDiscoverDestinations, session.roamDiscoverDestinations).environment(\.roamFinishedRecordsArchive, RoamFinishedRecordsUpload.install(on: session))) },
                                        passportDestination: { AnyView(roamBrowser) }, onChooseArea: { showsAreaPicker = true })
                        .environment(\.cyTabBarVisibility, roamTabBarVisibility)
                        .modifier(activeSessionBar)
        }
        }
    }

    private var roamLiveDestination: AnyView { session.playerLiveRoam() }

    private func roamEventDestination(_ target: RoamEventDestination) -> AnyView {
        switch target {
        case .activity(let id): return AnyView(ActivityDetailView(id: id, reader: session, playReaderForActivity: { session.playReader(for: .activity($0)) }, registrationEnabled: true))
        case .topic(let id): return AnyView(SessionTopicDetailView(id: id, session: session))
        }
    }

    /// Native r2 map home: the readers and destinations the City root and `roamBrowser` already use.
    private var roamMapHomeDependencies: RoamMapHomeDependencies {
        let session = session
        let signIn: () -> Void = { requestSignIn() }
        let openAccount: () -> Void = { openAccountOrSignIn() }
        return RoamMapHomeDependencies(
            roamReader: session.roamReader,
            entryReader: session.roamEntryNearbyReader,
            entryTeams: { await session.roamEntryTeams(area: $0) },
            officialRouteReader: session.officialRouteReader,
            locationSettings: RoamSystemLocationSettingsProvider(),
            mediaScope: session.platformConsumers.scope,
            makeExternalMaps: session.platformConsumers.mapsFactory,
            liveDestination: { roamLiveDestination },
            passportDestination: { AnyView(roamBrowser) },
            cityBoardDestination: {
                AnyView(SessionCityRoamRoot(liveDestination: { roamLiveDestination }, passportDestination: { AnyView(roamBrowser) },
                                            onChooseArea: { showsAreaPicker = true }))
            },
            placeDetailDestination: { item in
                AnyView(RoamItemDetailView(item: item, reader: session.roamReader, mediaScope: session.platformConsumers.scope,
                    makeExternalMaps: session.platformConsumers.mapsFactory, stampDestination: { AnyView(SessionRoamStampCameraView()) },
                    posterDestination: { AnyView(SessionRoamPosterView(node: $0)) }, eventDestination: roamEventDestination,
                    playerProfileDestination: { memberID in
                        AnyView(SocialPublicProfileView(memberID: memberID, reader: session.socialAccountReader,
                            squareReader: session.squareReader, actions: nil).id(session.socialAccountReader.identity))
                    },
                    couponWalletDestination: session.makeRoamCouponWalletDestination(reader: session.roamReader)))
            },
            eventDestination: roamEventDestination,
            myTeamsDestination: { AnyView(SessionRoamNearbyTeamsView(initialTab: 1, onSignIn: signIn)) },
            nearbyTeamsDestination: { AnyView(SessionRoamNearbyTeamsView().environment(\.nearbyTeamsSignIn, signIn)) },
            nearbyTeamDestination: { AnyView(SessionRoamNearbyTeamsView(focusTeamID: $0, onSignIn: signIn)) },
            searchReader: session.searchMapReader,
            onChooseArea: { showsAreaPicker = true },
            locateArea: { try await session.locateRoamArea() },
            onOpenAccount: openAccount,
            signInToStart: session.account == nil ? { resume in requestSignIn(then: resume) } : nil,
            experienceReader: session.roamExperienceReader,
            xmasTopicDestination: { AnyView(SessionTopicDetailView(id: $0, session: session)) },
            xmasHuntLive: { @MainActor [weak xmasOwner = session] in
                // Live once the first route's topic reads (the 31 topics are published together).
                guard let session = xmasOwner, let first = XmasHuntCatalogSource.topicIDs.min() else { return false }
                return (try? await session.topicReader.topicDetail(id: first)) != nil
            },
            xmasAccount: session.account.map { String(describing: $0.id) } ?? "")
    }

    /// The shipped roam page (走起, 漫游护照, tools). Owner Q9: the 漫游 root is the map; this page opens from it.
    @ViewBuilder private var roamBrowser: some View {
                    RoamBrowserView(reader:session.roamReader,nearbyEventsReader:session.roamNearbyEventsReader,nearbyPlayersReader:session.roamNearbyPlayersReader,onChooseArea:{ showsAreaPicker=true },onOpenAccount:{ openAccountOrSignIn() },experienceReader:session.roamExperienceReader, albumMetadataReader:session.roamAlbumMetadataReader, tileMemoryReader:session.roamTileMemoryReader, sessionFactReader:session.roamSessionFactReader, cityDestination: { AnyView(SessionCityPlayerView()) }, territoryDestination: { AnyView(SessionRoamTerritoryView()) }, nearbyTeamsDestination: { AnyView(SessionRoamNearbyTeamsView().environment(\.nearbyTeamsSignIn, { requestSignIn() })) }, stampDestination: { AnyView(SessionRoamStampCameraView()) }, liveDestination: { AnyView(RoamLiveSessionView(controller: session.makeRoamLiveSessionController(), localHistoryReader: session.roamExperienceReader, albumMetadataReader: session.roamAlbumMetadataReader, tileMemoryReader: session.roamTileMemoryReader, featureFlags: { await session.roamFeatureFlags() }).environment(\.inGameChannelHost, session.inGameChannelHost).environment(\.roamOfficialArrival, RoamOfficialArrivalDeps(reader: session.officialEventReader, actions: session.officialActionCoordinator)).environment(\.roamRunnerActions, session.roamRunnerActions).environment(\.roamPresenceVisibility, { [weak presenceOwner = session] in await presenceOwner?.setRoamPresenceVisibility(sessionID: $0, visible: $1) }).environment(\.roamClearLocal, { [weak clearOwner = session] in clearOwner?.clearRoamLocalHistory() ?? false }).environment(\.roamDiscoverDestinations, session.roamDiscoverDestinations).environment(\.roamFinishedRecordsArchive, RoamFinishedRecordsUpload.install(on: session))) }, posterDestination: { AnyView(SessionRoamPosterView(node: $0)) }, eventDestination: { target in
                        switch target {
                        case .activity(let id): return AnyView(ActivityDetailView(id: id, reader: session, playReaderForActivity: { session.playReader(for: .activity($0)) }, registrationEnabled: true))
                        case .topic(let id): return AnyView(SessionTopicDetailView(id: id, session: session))
                        }
                    }, nearbyEventDestination: { target in
                        AnyView(RoamNearbyEventsDetailHost(target: target, session: session))
                    }, playerProfileDestination: { memberID in
                        AnyView(SocialPublicProfileView(memberID: memberID, reader: session.socialAccountReader,
                            squareReader: session.squareReader, actions: nil).id(session.socialAccountReader.identity))
                    }, couponWalletDestination: session.makeRoamCouponWalletDestination(reader: session.roamReader), officialRouteReader: session.officialRouteReader, mediaScope:session.platformConsumers.scope, makeExternalMaps:session.platformConsumers.mapsFactory, entryReader: session.roamEntryNearbyReader, entryTeams: { await session.roamEntryTeams(area: $0) }, myTeamsDestination: { AnyView(SessionRoamNearbyTeamsView(initialTab: 1, onSignIn: { requestSignIn() })) }, nearbyTeamDestination: { AnyView(SessionRoamNearbyTeamsView(focusTeamID: $0, onSignIn: { requestSignIn() })) }, toolsReader: session.roamPassportToolsReader, passportToolsReader: session.roamPassportToolsReader, privateToolsReader: session.roamPrivateToolsReader, anniversaryRouteDestination: { topicID in
                        guard let id = Int(topicID), id > 0, String(id) == topicID else {
                            return AnyView(TopicIssueView(issue: .unavailable))
                        }
                        return AnyView(SessionTopicDetailView(id: id, session: session))
                    }, locationSettings: RoamSystemLocationSettingsProvider(), featureFlags: { await session.roamFeatureFlags() }, presentedAsSheet: true)
                        .environment(\.roamPOIActions, session.makeRoamPOIActions())
                        .environment(\.roamReceivedStampReader, session.roamReceivedStampReader)
                        .environment(\.roamPassportHistoryReader, session.roamPassportHistoryReader)
                        .environment(\.roamPlaceExtrasProvider, { poiID in poiID > 0 ? RoamPlaceExtrasProduction(poiID: poiID, session: session) : nil })
                        .environment(\.inGameChannelHost, session.inGameChannelHost)
    }

    @ViewBuilder private var publishTab: some View {
        deferredTab(.publish) {
                    NavigationStack { PublishTabRootView() }
                        .id(session.sessionRevision)
                        .environment(\.cyTabBarVisibility, publishTabBarVisibility)
                        .modifier(activeSessionBar)
        }
    }

    @ViewBuilder private var clubTab: some View {
        deferredTab(.club) {
                    NavigationStack { ClubHomeView(reader:session,onSignIn:{ requestSignIn() },actionCoordinator:session.clubActionCoordinator,management:session.clubManagementContext, community:session.clubCommunityContext, publicRoster:session.clubPublicRosterReader, topicDestination: { AnyView(SessionTopicDetailView(id: $0, session: session)) }, requestedClubID: $deepLinkClubID, authorSquare: session.squareReader, requestedTopTab: $deepLinkClubTopTab).modifier(SessionMessagingToolbarEntry(session: session)) }
                        .id(session.sessionRevision)
                        .environment(\.cyTabBarVisibility, clubTabBarVisibility)
                        .modifier(activeSessionBar)
        }
    }

    @ViewBuilder private var mineTab: some View {
        deferredTab(.mine) {
                    Group {
                        if let account=session.account { PassportView(account:account,privateHomeCoordinator:session.privateHomeCoordinator,nativeHomeReturnSelection:session.nativeHomeReturnSelection,onOpenGuideDestination:{ destination in selectedTab = destination == .roam ? .roam : .home },ticketPassFocusID:deepLinkTicketID,presentsTicketPass:$deepLinkTicketPass).id(session.sessionRevision) }
                        else { WelcomeView() }
                    }
                        .environment(\.cyTabBarVisibility, mineTabBarVisibility)
                        .modifier(activeSessionBar)
        }
    }

    /// L1 P-004: present sign-in in place (no tab switch). Already signed in: run the action now.
    private func requestSignIn(then resume: (@MainActor () -> Void)? = nil) {
        guard session.account == nil else { resume?(); return }
        resumeAfterSignIn = resume
        showsRootSignIn = true
    }

    /// The passport / account entries: the 我的 tab when signed in, the in-place sign-in sheet otherwise.
    private func openAccountOrSignIn() {
        if session.account == nil { requestSignIn() } else { selectedTab = .mine }
    }

    /// The sheet closed. With an account, the waiting action resumes and VoiceOver hears that sign-in finished.
    private func finishRootSignIn() {
        let resume = resumeAfterSignIn
        resumeAfterSignIn = nil
        guard session.account != nil else { return }
        let signedInTitle = appLocalized("nativeR2.shell.signedIn", locale: Locale.current)
        CYGlobalToast.post(
            title: signedInTitle,
            subtitle: session.account?.nickname,
            icon: "checkmark.circle.fill",
            tone: .success
        )
        if IslandCenter.isEnabled {
            IslandCenter.shared.status(.key("nativeR2.shell.signedIn"), tone: .success)
        } else {
            AccessibilityNotification.Announcement(signedInTitle).post()
        }
        resume?()
    }

    /// P21: the running roam / city run / game as a mini bar above the tab bar on every tab; it expands into the HUD.
    private var activeSessionBar: ActiveSessionMiniBarHost {
        ActiveSessionMiniBarHost(isTabBarHidden: isTabBarHidden, roamHUD: { roamLiveDestination }, playScreen: activeSessionPlayScreen)
    }

    /// Plan audit H-02b: the running game's own screen, the same `SessionPlayRuntimeView` the topic / activity entries push.
    private func activeSessionPlayScreen(_ key: String) -> AnyView? {
        guard let scope = QuestLiveActivityCenter.shared.playScope(forKey: key) else { return nil }
        return AnyView(SessionPlayRuntimeView(session: session, destination: .journey(scope)))
    }

    /// Native r2: the system tab bar (`TabView` + `Tab`, SF Symbols, system tint). No custom bar, pill or haptic.
    /// iOS 17 keeps the same five tabs through `.tabItem`. The UIKit identifier pass keeps `rootTabBar.tab.player.N`.
    /// 频道 has no tab of its own: it opens the existing square / channel browser (MP `pages/square/list`).
    private var playerTabBarHost: CYPlayerTabBarHost<SessionSquareBrowserView> {
        let avatar = URL(string: session.account?.avatar ?? "")
        let name = session.account?.nickname ?? ""
        return CYPlayerTabBarHost(selection: $selectedTab, avatarURL: avatar, avatarName: name) { close in
            SessionSquareBrowserView(session: session, onClose: close, onSignIn: { close(); requestSignIn() })
        }
    }

    @ViewBuilder private var playerTabs: some View {
        Group {
            if #available(iOS 18, *) {
                TabView(selection:$selectedTab) {
                    Tab("tabBar.home", systemImage: RootTab.home.nativeSystemImage, value: RootTab.home) { homeTab.cyCapsuleTabRoot() }
                    Tab("tabBar.roam", systemImage: RootTab.roam.nativeSystemImage, value: RootTab.roam) { roamTab.cyCapsuleTabRoot() }
                    Tab("tabBar.publish", systemImage: RootTab.publish.nativeSystemImage, value: RootTab.publish) { publishTab.cyCapsuleTabRoot() }
                    Tab("tabBar.club", systemImage: RootTab.club.nativeSystemImage, value: RootTab.club) { clubTab.cyCapsuleTabRoot() }
                    Tab("tabBar.mine", systemImage: RootTab.mine.nativeSystemImage, value: RootTab.mine) { mineTab.cyCapsuleTabRoot() }
                }
            } else {
                TabView(selection:$selectedTab) {
                    homeTab.tabItem { rootTabLabel(.home).accessibilityIdentifier("rootTabBar.tab.player.0") }.tag(RootTab.home).cyCapsuleTabRoot()
                    roamTab.tabItem { rootTabLabel(.roam).accessibilityIdentifier("rootTabBar.tab.player.1") }.tag(RootTab.roam).cyCapsuleTabRoot()
                    publishTab.tabItem { rootTabLabel(.publish).accessibilityIdentifier("rootTabBar.tab.player.2") }.tag(RootTab.publish).cyCapsuleTabRoot()
                    clubTab.tabItem { rootTabLabel(.club).accessibilityIdentifier("rootTabBar.tab.player.3") }.tag(RootTab.club).cyCapsuleTabRoot()
                    mineTab.tabItem { rootTabLabel(.mine).accessibilityIdentifier("rootTabBar.tab.player.4") }.tag(RootTab.mine).cyCapsuleTabRoot()
                }
            }
        }
                // G11 v2 (§6.9): the capsule tab bar floats over the system TabView, whose own bar is hidden.
                .modifier(playerTabBarHost)
                // L1 P-002: no `.id(account)`; signing in keeps every tab's navigation and scroll state.
                .environment(\.rootTabSwitch, RootTabSwitch { selectedTab = $0 })
                .environment(\.rootSignIn, RootSignIn { requestSignIn(then: $0) })
                .cySheet(isPresented: $showsRootSignIn, onDismiss: { finishRootSignIn() }) {
                    LoginView(intent: .player).environmentObject(session)
                }
                .sensoryFeedback(.success, trigger: session.account?.id, condition: CYHapticTransition.becameSet)
                .environment(\.growthSessionProfile, session.account.map { GrowthSessionProfile(name: $0.nickname, avatar: $0.avatar) })
                // G1-collect: badge / stamp / object entries open the MP 收集册 (album-head) on their segment.
                .environment(\.collectionAlbumHost, { segment, badgeCode in
                    AnyView(SessionCollectionAlbumView(initial: segment, focusBadgeCode: badgeCode).environmentObject(session))
                })
                // cloud-1205 reward-moments: the one celebration queue of the app (badge, stamp, roam summary).
                .modifier(RewardMomentsRootHost(session: session))
                .environment(\.publisherIdentityRegistrationSource, session.publishingSession.map { account in
                    PublisherIdentityRegistrationSource(account: account, make: { session.makePublisherIdentityRegistrationService() })
                })
                .environment(\.topicPlaySetupSource, session.currentRuntimeDependencyContext.map { runtime in
                    TopicPlaySetupSource(ownerKey: String(runtime.session.accountID), make: { CreatorEditorProduction.topicEditor(session: session) })
                })
                .sessionOfflineBanner(reachability: reachability, session: session)
                .modifier(CYGlobalDynamicIslandToastHost())
                .cyScreenStyle()
                .cyTabBarAccessibilityIdentifiers(["rootTabBar.tab.player.0", "rootTabBar.tab.player.1", "rootTabBar.tab.player.2", "rootTabBar.tab.player.3", "rootTabBar.tab.player.4"])
                .environment(\.cyTabBarHidden, isTabBarHidden)
                .onPreferenceChange(CYTabBarHiddenPreferenceKey.self) { isTabBarHidden = $0 }
                .environment(\.imRecipientPreviewLeases, session.imRecipientPreviewLeaseSource)
                .environment(\.squareDeletion, SquarePlayerDeletionHost.coordinator(session))
                .modifier(AIExperienceRootEnvironment(session: session))
                .onChange(of: selectedTab) { _, tab in if !tab.isPlayerTab { selectedTab = .home } }
                .roleTheme(.player)
    }

    var body: some View {
        let _ = AccountPublishContractLane.install(session)
        let base = Group {
            if session.account != nil || browsingAsGuest {
                if let access = merchantRootCoordinator.activeMerchantAccess(accountID: session.account?.id, isSignedIn: session.isSignedIn, isConfigured: session.isConfigured, revision: session.sessionRevision) {
                    SessionMerchantRootContainerView(session: session, coordinator: merchantRootCoordinator, access: access, onReturnToConsumer: { destination in
                        merchantRootCoordinator.switchToConsumerMode()
                        if let destination { selectedTab = destination.isPlayerTab ? destination : .home }
                    })
                    .sessionOfflineBanner(reachability: reachability, session: session)
                } else {
                playerTabs
                }
            } else if showsFirstLaunchOnboarding {
                FirstLaunchOnboardingHost(onFinish: { outcome in
                    showsFirstLaunchOnboarding = false
                    switch outcome {
                    case .guest: browsingAsGuest = true
                    case .register: welcomeOpensSignIn = true
                    case .skip: break
                    }
                })
                    .roleTheme(.player)
                    .sessionOfflineBanner(reachability: reachability, session: session)
                    .transition(.opacity)
            } else {
                WelcomeView(onBrowse:{ browsingAsGuest=true }, opensSignIn: welcomeOpensSignIn)
                    .cyScreenStyle()
                    .roleTheme(.player)
                    .sessionOfflineBanner(reachability: reachability, session: session)
                    .transition(.opacity)
            }
        }
        .linkedMiniProgramAccountNote(session: session)
        .onAppear { reachability.start() }
        // A restored or new account is not a first-run player: the flow never comes back for them after sign-out.
        .onChange(of: session.account != nil) { _, signedIn in
            if signedIn, showsFirstLaunchOnboarding { showsFirstLaunchOnboarding = false; FirstLaunchOnboarding.markSeen() }
        }
        return chain6(chain5(chain4(chain3(chain2(chain1(chain0(base)))))))
    }

    private func replayDeepLink() {
        guard let link = presentation.takeLink(tabsVisible: session.account != nil || browsingAsGuest, signedIn: session.account != nil) else { return }
        selectedTab = link.rootTab
        switch link {
        case .ticket(let id):
            // Pass sheet only, led by the linked ticket; the ticket wallet reader keeps its own gating.
            deepLinkTicketID = id; deepLinkTicketPass = true
        case .clubJoin(let id): deepLinkClubID = id // club detail only; joining still needs the detail's confirmation
        case .roamGo: break
        case .referral, .gift, .seat:
            // Intake only. The landing does not claim a seat, claim a gift, pay, or start a run.
            if let intake = link.journeyIntake { presentation.noteJourney(intake); session.openJourneyLanding(intake) }
        }
    }

    /// mp-nav r3: page links, universal links and notification taps with a native player screen push on the 首页 stack
    /// (MP launches them as the first page with a home button). They wait, like chein:// links, for consent and any
    /// open tab-level sheet; other intents keep the entry sheet.
    private func landsOnHome(_ entry: NativeEntryPresentation?) -> Bool {
        guard let entry else { return false }
        return HomeLanding(intent: entry.intent) != nil
    }

    private func landNativeEntryOnHome() {
        guard presentation.allowsSecondaryRootSheet, !presentation.hasBlockingSheet,
              let entry = session.nativeEntry, let landing = HomeLanding(intent: entry.intent) else { return }
        session.dismissNativeEntry()
        if session.account == nil { browsingAsGuest = true }
        if case .tab(let tab) = landing.target {
            if tab == .club, case .miniProgramPage(let link) = entry.intent, let raw = link.query["tab"] {
                deepLinkClubTopTab = ClubTabPresentation.TopTab(rawValue: raw)
            }
            selectedTab = tab
            return
        }
        selectedTab = .home
        presentation.homeLanding = landing
    }

    private func chain0<V: View>(_ v: V) -> some View {
        v
        .modifier(CloudB3RootModifier(session: session))
        .modifier(CloudSquareStubModifier(session: session))
        .modifier(TicketWalletCompletionRootModifier())
        .environment(\.merchantRootModeSwitch, merchantRootCoordinator.makeModeSwitch(session: session))
        .environment(presentation)
        .onChange(of: session.pendingDeepLink, initial: true) { _, _ in
            // W3-6: chein:// links resolve in one presentation, the owning root tab. The coordinator keeps one pending
            // link (last wins, five minutes) until the tabs, sign-in and any open Passport sheet allow it.
            if let link = session.consumeDeepLink() { presentation.enqueue(link); replayDeepLink() }
        }
        .onChange(of: presentation.hasBlockingSheet) { _, _ in replayDeepLink(); landNativeEntryOnHome() }
        .onChange(of: presentation.consentActive) { _, _ in replayDeepLink(); landNativeEntryOnHome() }
        .onChange(of: session.nativeEntry?.id) { _, _ in landNativeEntryOnHome() }
        .onChange(of: browsingAsGuest) { _, _ in replayDeepLink() }
        .onChange(of: session.account?.id) { previous, accountID in
            replayDeepLink()
            QuestWidgetBoardPublisher.accountChanged(from: previous, to: accountID)
            merchantRootCoordinator.handleSessionChange(accountID: accountID, isSignedIn: session.isSignedIn, isConfigured: session.isConfigured, revision: session.sessionRevision)
        }
        .onChange(of: session.sessionRevision) { _, revision in
            merchantRootCoordinator.handleSessionChange(accountID: session.account?.id, isSignedIn: session.isSignedIn, isConfigured: session.isConfigured, revision: revision)
        }
        .task(id: MerchantModeBoot(
            accountID: session.account?.id,
            revision: session.sessionRevision,
            role: session.account?.role ?? "",
            userType: session.account?.userType,
            isSignedIn: session.isSignedIn,
            isConfigured: session.isConfigured
        )) {
            await merchantRootCoordinator.adoptSignedInAccount(
                reader: session,
                accountID: session.account?.id,
                role: session.account?.role ?? "",
                userType: session.account?.userType,
                isSignedIn: session.isSignedIn,
                isConfigured: session.isConfigured,
                revision: session.sessionRevision
            )
        }
        .background {
            if session.account != nil { RetainedImagePresenterHost(host: session.retainedImagePickerHost).frame(width: 0, height: 0) }
        }
        .modifier(ExternalGameCatalogLaunch())
        .environmentObject(session)
        // K40: 用这个模板 opens pages/publish/fabu?id= from home search, the create sheet and square 看看模板,
        // the same destination the 发布 tab already injects. Merchant scope stays behind PlayerLaunch.
        .environment(\.topicEditorDestination, PublishTabRootView.topicEditorDestination(session: session))
        .environment(\.passOrderWriteSession, session)
        .environment(\.profileIMStartWire, ProfileIMStartWire(
            baseURL: { session.currentRuntimeDependencyContext?.baseURL },
            token: { session.passReadToken() },
            send: { request in try await session.runtimeHTTPTransport.send(request) }
        ))
        .environment(\.challengePOIPhotoUploader, { session.makeChallengePOIPhotoUploader(poiID: $0) })
        .environment(\.playerContentImageUploader, session.makePlayerContentImageUploader())
        .environment(\.topicRouteGapService, { session.makeTopicRouteGapService() })
        .environment(\.merchantApplyShopService, { session.makeMerchantApplyShopService() })
        .environment(\.walletWithdrawPermission, {
            let reader = session.memberHomeReader
            guard reader.isSignedIn, reader.isConfigured, reader.roleInfoAvailable else { return nil }
            return try await reader.roleInfo().permission.withdrawable == true
        })
        .environment(\.roamShareSnapshotPublisher, { session.makeRoamShareSnapshotPublisher() })
        .environment(\.externalGameSession, ExternalGameSessionRead.bridge(session))
        .modifier(MPParityPassEnvironment(session: session))
        .modifier(SocialRoamCapabilityRoot(session: session)) // G4/G5 entries (mount-g45)
        .onAppear { MPNotificationTapRouter.shared.install(session) }
        .modifier(PassMarketPointsRootModifier(session: session))
        .modifier(NativeOriginalUnreadBadgeLifecycle(session: session))
        .environment(\.cityMerchantOperationsFactory, { session.makeCityMerchantOperationsController() })
        .environment(\.merchantLedgerInboxDestination, { AnyView(SessionMerchantLedgerInboxView(session: session, source: $0)) })
        .environment(\.orderTeamCreate, { activityID, registrationID, started in
            AnyView(SessionTeamCreateView(activityID: activityID, registrationID: registrationID, sessionStarted: started))
        })
        .environment(\.orderActivityDestination, { activityID in
            AnyView(ActivityDetailView(id: activityID, reader: session, playReaderForActivity: { session.playReader(for: .activity($0)) }, registrationEnabled: true))
        })
    }

    private func chain1<V: View>(_ v: V) -> some View {
        v
        .environment(\.merchantCityNodeHubDestination, { AnyView(session.merchantCityNodeHub()) })
        .environment(\.merchantGameNodeDestination, { $1.view(service: $0) })
        .environment(\.merchantCityTemplateHandoffFactory, {
            .init(reader: session.merchantOperationsReader, imageHost: session.retainedMerchantImages,
                  templateAssistFactory: { session.merchantTemplateAssistFlow(coordinator: $0) })
        })
        .environment(\.merchantCustomerContactFactory, { session.merchantCustomerContactFlow($0, sourceIsCurrent: $1) })
        .environment(\.personalLocationShareHost, pastFirstFrame ? session.personalLocationShareHost : nil)
        .task {
            await ColdStartAfterFirstFrame.waitUntilOpen()
            pastFirstFrame = true
        }
        .onChange(of: pastFirstFrame) { _, ready in
            guard ready else { return }
            session.personalLocationShareHost.sceneChanged(personalShareScenePhase)
            if personalShareScenePhase == .active { QuestWidgetBoardPublisher.openParkedControlRoute() }
        }
        .onChange(of: personalShareScenePhase, initial: true) { _, phase in
            guard pastFirstFrame else { return }
            session.personalLocationShareHost.sceneChanged(phase)
            if phase == .active { QuestWidgetBoardPublisher.openParkedControlRoute() }
        }
        .environment(\.nativeAttributeAuthorProjectFactory, session.nativeAttributeAuthorProjectFactory)
        .environment(\.projectCategoryReader, session)
        .environment(\.projectEditClubCatalog, ProjectEditClubCatalog {
            guard let configuration = session.regionalConfiguration?.apiConfiguration, let token = session.token else { return [] }
            let clubs = (try? await ClubService(configuration: configuration, transport: session.runtimeHTTPTransport).owned(token: token)) ?? []
            return clubs.map { ProjectEditClubOption(id: $0.id, name: $0.name) }
        })
            .environment(\.projectNodePlaceReader, session.searchMapReader)
    }

    private func chain2<V: View>(_ v: V) -> some View {
        v
        .environment(\.projectChapterAudioPlayback, session.platformConsumers.audioFactory)
        .environment(\.projectBoundTemplateCopy, ProjectBoundTemplateCopyClient(
            authorDetail: { id, scope in
                guard let client = session.playerCapabilityClient() else { throw PlayerCapabilityFailure.signedOut }
                let raw = try await TemplateAdoptionService(client: client).authorDetail(templateID: id, myScope: scope)
                guard let object = ProjectEditBoundTemplate.project(raw).object else { throw PlayerCapabilityFailure.malformed }
                return object
            },
            postDraft: { body in
                guard let client = session.playerCapabilityClient() else { throw PlayerCapabilityFailure.signedOut }
                guard case .object(let json) = ProjectEditBoundTemplate.governance(.object(body)) else { throw PlayerCapabilityFailure.invalid }
                let raw = try await TemplateAdoptionService(client: client).postDraft(json)
                return ProjectEditBoundTemplate.project(raw)
            }
        ))
        .environment(\.projectNodeTemplateCreationFactory, {
            .init(coordinator: session.templateAuthoringEditor(), sessionRevision: session.sessionRevision, metadataReader: session,
                  imageSelectionApproved: { session.retainedImagePickerHost.nativeSelectionEnabled })
        })
        // cloud-1209: 仅为本站另存副本 (MP onCopyBoundTemplate: author-myinfo → /api/template/draft).
        .environment(\.projectEditTemplateCopy, { sourceID, scope in
            guard let client = session.playerCapabilityClient() else { throw ProjectEditSharedTemplate.CopyFailure.sourceUnavailable }
            return try await TemplateAdoptionService(client: client).copyForNode(sourceID: sourceID, scope: scope)
        })
        .environment(\.clubBadgeHostFactory, { session.clubBadgeHost(clubID: $0) })
        .environment(\.clubOperationsFactory, {
            let management = session.clubManagementContext
            return management.operations.map { ($0, management.governance) }
        })
        .environment(\.playerGapService, session.playerGapService)
        .environment(\.playRoamGapService, session.playRoamGapService)
        // r8 A2-03b: 发消息 opens the chat in place from every SocialPublicProfileView host (square, club, activity…).
        .environment(\.socialConversationDestination, session.socialConversationDestination)
        .environment(\.analyticsEventClient, session.analyticsEventClient)
        .environment(\.roamSquareShare, session.roamSquareShare)
        .environment(\.verificationCodeFactory, { session.makeVerificationCodeCoordinator(target: $0) })
        .environment(\.cityNodeReceiptFactory, { session.makeCityNodeReceiptReader() })
        .environment(\.withdrawalSupportReader, session.withdrawalSupportReader)
        .environment(\.coopWalletReader, session.walletCommerceReader)
        .environment(\.squareRelatedTopic, .init(squareScope: session.squareReader.scope, reader: session.topicReader))
        .environment(\.ugcSafetyContext, session.makeUGCSafetyContext())
        // R8-PC-D9-1: chat 举报对方 (MP cy-report-sheet MEMBER).
        .environment(\.communityMemberReportContext, session.makeCommunityMemberReportContext())
    }

    private func chain3<V: View>(_ v: V) -> some View {
        chain3_7(chain3_6(chain3_5(chain3_4(chain3_3(chain3_2(chain3_1(chain3_0(v))))))))
    }

    private func chain3_0<V: View>(_ v: V) -> some View {
        let destination: (@MainActor () -> AnyView)?
        if session.regionalConfiguration?.showsRoute("/api/withdrawal/create") == true {
            destination = { AnyView(SessionBankWithdrawalView()) }
        } else {
            destination = nil
        }
        return v.environment(\.bankWithdrawalDestination, destination)
    }

    private func chain3_1<V: View>(_ v: V) -> some View {
        let session = session
        var readiness: (@MainActor () async -> RegistrationPaymentReadiness?)?
        var payExecutor: RegistrationPayExecutor?
        if PayoutReceiverBridge.paymentsOpen(session) {
            readiness = { await PayoutReceiverBridge.paymentReadiness(session) }
            payExecutor = { registrationID, channel, verifiedReadiness in
                await RegistrationPayBridge.pay(
                    session,
                    registrationID: registrationID,
                    channel: channel,
                    readiness: verifiedReadiness,
                    quoteUsable: true,
                    quoteFresh: true,
                    consented: true
                )
            }
        }
        return v
        .environment(\.couponCodeFactory, { session.makeCouponCodeCoordinator(historyID: $0) })
        .environment(\.registrationPaymentReadiness, readiness)
        .environment(\.registrationPayExecutor, payExecutor)
        .environment(\.registrationAppPay, RegistrationAppPayBridge.context(session))
        // fix-1128-alipay (P0-4): Alipay app pay for CNY registrations. Nil with money payments closed.
        .environment(\.registrationAlipayPay, RegistrationAlipayBridge.context(session))
        // US launch r1 (app-pay): Stripe / Apple Pay for USD orders. Nil outside the US market or with payments closed.
        .environment(\.stripePayContext, StripePayBridge.context(session))
    }

    private func chain3_2<V: View>(_ v: V) -> some View {
        v
        .environment(\.merchantPersonalIncomeDestination, { AnyView(SessionMerchantPersonalIncomeView(session: session, source: $0)) })
    }

    private func chain3_3<V: View>(_ v: V) -> some View {
        v
        .environment(\.merchantLedgerAssetsDestination, { AnyView(SessionMerchantLedgerAssetsView(session: session, source: $0)) })
        // fix/r3-merchant-coop-a: MerchantDeniedState offers 申请入驻 only when access/me has no active merchant.
        .environment(\.merchantCoopProfitDestination, { AnyView(CoopFinanceProfitView(reader: session.cooperationFlowReader).cyPushedChrome(domain: .merchant)) })
        // MC7-06-9: 收入明细 coop-share rows → pages/coop/settlement-detail/index?source=ledger&id= (Cursor's route).
        .environment(\.merchantCoopSettlementDetailDestination, { id in
            AnyView(CoopSettlementDetailRoute(reader: session.cooperationFlowReader, query: ["source": "ledger", "id": String(id)])
                .cyPushedChrome(domain: .merchant))
        })
        // Lane G: no 申请入驻 (merchant onboarding) from a denied state in Release.
        .environment(\.merchantGateActions, PlayerLaunch.merchantCenterEnabled ? MerchantGateActions(
            hasMerchantIdentity: { (try? await session.merchantAccess())?.active == true },
            applicationDestination: { AnyView(MerchantOnboardingView(session: session, coordinator: session.merchantOnboardingCoordinator)) }) : nil)
    }

    private func chain3_4<V: View>(_ v: V) -> some View {
        v
        .environment(\.merchantAcceptedProjectDestination, { AnyView(SessionMerchantAcceptedProjectView(session: session, source: $0)) })
    }

    private func chain3_5<V: View>(_ v: V) -> some View {
        v
        .environment(\.merchantOfficialRecruitmentDestination, { AnyView(SessionMerchantOfficialRecruitmentView(session: session, source: $0)) })
    }

    private func chain3_6<V: View>(_ v: V) -> some View {
        v
        .environment(\.merchantCoopCenterDestination, { session.merchantCoopCenterDestination(initialTab: $0, focusTopicID: $1) })
        // mp-nav r3 (B lane): square/detail 试玩 = MP navigateTo pages/play/index?topicId= (index.js:186-193).
        .environment(\.squarePlayDestination, { (topicID: Int) -> AnyView in AnyView(SessionPlayRuntimeView(session: session, destination: .journey(.topic(topicID)))) })
    }

    private func chain3_7<V: View>(_ v: V) -> some View {
        v
        .environment(\.cooperationNearbyDestination, { AnyView(SessionNearbyMerchantsView(session: session)) })
        .modifier(MerchantCoopR8SessionEnvironment(session: session))
        // MC8-30-6: coop/list 再邀别人 opens 找商家 scoped to that topic.
        .environment(\.cooperationTopicNearbyDestination, { AnyView(SessionNearbyMerchantsView(session: session, topic: $0)) })
    }

    private func chain4<V: View>(_ v: V) -> some View {
        v
        .environment(\.cooperationRelationDiscovery, { AnyView(SessionCoopRelationDiscoveryView(session: session, reader: $0)) })
        .environment(\.coopFlowPreviewWrite, CoopFlowPreviewWriteFactory.live(session))
        // MC7-32-5: after 联系对方 succeeds, the preview opens the returned conversation.
        .environment(\.coopConversationDestination, { id in
            AnyView(MessagingHistoryView(conversationID: id, reader: session.messagingReader,
                sender: session.messageSender(for: id), mediaReader: session.socialMessageMediaReader,
                expanded: session.imExpandedNavigation))
        })
        .environment(\.merchantCoopInboxDestination, {
            // MC8-32-1/-4: the workbench inbox passes the topic destination so 进入项目 / 主题详情 are links.
            AnyView(CooperationBrowserView(reader: session.cooperationReader, peerReader: session.cooperationFlowReader,
                                           operationScope: "MERCHANT",
                                           topicDestination: { AnyView(SessionTopicDetailView(id: $0, session: session)) },
                                           embedsNavigationStack: false)
                .environment(\.coopTopicPublishDestination, { scope in
                    // MC8-31-3: 先发布主题 → pages/publish/fabu/index (`?scope=MERCHANT` on the merchant surface).
                    AnyView(MPReviewedPageScreen(page: "pages/publish/fabu/index", query: scope.map { ["scope": $0] } ?? [:]).environmentObject(session))
                }))
        })
        .environment(\.merchantInboxSources, MerchantInboxSources(
            accountKey: session.account.map { String($0.id) } ?? "",
            conversations: { try await session.messagingReader.messagingConversations() },
            receivedInvites: { try await session.cooperationReader.inviteList().received },
            inboxDestination: { AnyView(SessionMessagingHome(session: session)) },
            inviteDestination: { id in
                AnyView(CooperationInviteDetailView(key: CooperationInviteKey(id: id, direction: .received),
                                                    reader: session.cooperationReader, peerReader: session.cooperationFlowReader))
            },
            markConversationRead: { id in
                do { try await session.imExpandedWriter.markInboxConversationRead(conversationID: id) }
                catch APIError.notConfigured {}
                catch {}
            }))
        .environment(\.merchantDeskManualCode, MerchantDeskManualCodeAction { code in
            guard let configuration = session.regionalConfiguration?.apiConfiguration, let token = session.token else {
                throw MerchantBusinessFailure.disabled
            }
            return try await MerchantDeskManualCodeClient(configuration: configuration, transport: session.runtimeHTTPTransport, gate: .live)
                .resolve(code: code, token: token)
        })
        .environment(\.merchantOwnedClubHandover, MerchantOwnedClubHandoverAction(
            read: { try await session.memberHomeReader.ownedClubs() },
            destination: { clubID in
                AnyView(MPReviewedPageScreen(page: "pages/club/governance/index", query: ["clubId": String(clubID)])
                    .environmentObject(session))
            }))
        .environment(\.merchantDeskTodayArrivals, MerchantDeskTodayArrivalsAction {
            guard let configuration = session.regionalConfiguration?.apiConfiguration, let token = session.token else {
                throw MerchantBusinessFailure.disabled
            }
            return try await MerchantDeskTodayArrivalsClient(configuration: configuration, transport: session.runtimeHTTPTransport)
                .read(token: token)
        })
        .environment(\.complianceSignupDestination, { AnyView(SessionComplianceSignupView(session: session)) })
        .environment(\.merchantCouponManagementDestination, { AnyView(SessionCouponManagementView()) })
        .environment(\.merchantOpsWp03Bridge, MerchantOpsWp03Bridge(
            baseURL: session.regionalConfiguration?.apiConfiguration?.baseURL,
            token: session.token,
            host: session.regionalConfiguration?.apiConfiguration?.baseURL.host,
            accountID: session.account?.id ?? 0,
            transport: session.runtimeHTTPTransport))
        .environment(\.registrationMySignupsDestination, {
            // goMySignups: navigateTo /pages/member/index/index (the 我的 page), not the participation list.
            guard let account = session.account else {
                return AnyView(MemberMissingLinkState(identifier: "registration.baoming.signups"))
            }
            return AnyView(AccountView(account: account).environmentObject(session))
        })
        .environment(\.objectCardMedia, session.makeObjectCardImageLoader())
        .task { await session.bootstrap() }
        .onAppear { session.setPrivateHomePresentationActive(true) }
        .onAppear { session.setOwnerDraftPresentationActive(true) }
        .onAppear { session.setWorkshopOwnedPresentationActive(true) }
    }

    private func chain5<V: View>(_ v: V) -> some View {
        v
        .onDisappear { session.setPrivateHomePresentationActive(false) }
        .onDisappear { session.setOwnerDraftPresentationActive(false) }
        .onDisappear { session.setWorkshopOwnedPresentationActive(false) }
        .onOpenURL { session.receiveNativeURL($0) }
        .modifier(DebugOpenURLLaunchArgument(session: session))
        .onContinueUserActivity(NSUserActivityTypeBrowsingWeb) { session.receiveUniversalLink($0) }
        // One presentation at a time: the consent gate goes first, native entry and the area picker queue behind it.
        .cySheet(item: Binding(get: { presentation.allowsSecondaryRootSheet && !landsOnHome(session.nativeEntry) ? session.nativeEntry : nil }, set: { if $0 == nil, presentation.allowsSecondaryRootSheet { session.dismissNativeEntry() } })) { entry in
            NativeEntryLandingView(entry: entry, session: session, goHome: { browsingAsGuest = true; selectedTab = .home })
                .cyPlayerSheetGlass()
        }
        .cySheet(isPresented:Binding(get: { showsAreaPicker && presentation.allowsSecondaryRootSheet && session.nativeEntry == nil }, set: { showsAreaPicker = $0 })) { Group {
            RoamAreaPicker(onSelect:{ session.roamArea=$0 })
                .cyPlayerSheetGlass()
            }
            .presentationDetents([.medium, .large])
            .presentationDragIndicator(.visible)
        }
        .usageConsentLaunchGate(signedIn: session.account != nil, market: session.operationalMarket, presentation: presentation, onDecline: { browsingAsGuest = true })
    }

    private func chain6<V: View>(_ v: V) -> some View {
        v
        .sessionExpiryNotice(session: session, onContinueAsGuest: { browsingAsGuest = true })
        #if DEBUG
        .cySheet(isPresented: $showsScannerFixture) { Group {
            NativeQRScanner { _ in }
                .cyPlayerSheetGlass()
            }
            .presentationDetents([.large])
            .presentationDragIndicator(.visible)
        }
        .onAppear {
            if ProcessInfo.processInfo.arguments.contains("--uitesting-scanner") {
                showsScannerFixture = true
            }
        }
        #endif
    }


    /// iOS 17 fallback label: the same title key and SF Symbol as the iOS 18 `Tab`.
    @ViewBuilder private func rootTabLabel(_ tab: RootTab) -> some View {
        if NativeR2Flags.motion2TabBounce {
            // Motion r2 R5 (sub-flag, default off until a simulator check): the symbol bounces when selected.
            MotionR2TabLabel(titleKey: tab.playerTitleKey, systemImage: tab.nativeSystemImage, selected: selectedTab == tab)
        } else {
            Label(LocalizedStringKey(tab.playerTitleKey), systemImage: tab.nativeSystemImage)
        }
    }
}

#if DEBUG
private func fixtureArgument(_ flag: String) -> String? {
    let args = ProcessInfo.processInfo.arguments
    guard let index = args.firstIndex(of: flag), args.indices.contains(index + 1), !args[index + 1].hasPrefix("--") else { return nil }
    return args[index + 1]
}
#endif

// MARK: - Global Dynamic Island Toast Bus

extension Notification.Name {
    static let cyGlobalDynamicIslandToast = Notification.Name("cy.globalDynamicIslandToast")
}

/// Global Dynamic Island toast dispatcher so any player view can trigger `CYDynamicIslandToast`
/// without prop drilling through navigation stacks or sheets.
enum CYGlobalToast {
    enum Tone: String {
        case success
        case info
        case warning
        case danger

        var color: Color {
            switch self {
            case .success: return CYDS.Tone.success
            case .info: return CYDS.Tone.accent
            case .warning: return CYDS.Tone.warning
            case .danger: return CYDS.Tone.danger
            }
        }
    }

    static func post(
        title: String,
        subtitle: String? = nil,
        icon: String = "checkmark.circle.fill",
        tone: Tone = .success
    ) {
        var info: [String: Any] = [
            "title": title,
            "icon": icon,
            "tone": tone.rawValue
        ]
        if let subtitle, !subtitle.isEmpty {
            info["subtitle"] = subtitle
        }
        NotificationCenter.default.post(
            name: .cyGlobalDynamicIslandToast,
            object: nil,
            userInfo: info
        )
    }
}

// MARK: - Reward moments (cloud-1205)

/// Asks for one badge re-read after a flow that can earn a badge (play finish, roam finish, joining a club).
/// nil outside the player root (fixtures, merchant shell): callers simply skip it.
struct RewardBadgeCheck {
    let run: @MainActor () -> Void
}
private struct RewardBadgeCheckKey: EnvironmentKey { static let defaultValue: RewardBadgeCheck? = nil }
extension EnvironmentValues {
    var rewardBadgeCheck: RewardBadgeCheck? {
        get { self[RewardBadgeCheckKey.self] }
        set { self[RewardBadgeCheckKey.self] = newValue }
    }
}

/// Where "View badge" / "See my stamps" lands: the existing 收集册 on its segment.
struct RewardAlbumTarget: Identifiable, Equatable {
    let id = UUID()
    let segment: CollectionAlbumSegment
    let badgeCode: String?

    init?(_ payload: CYCelebrationPayload) {
        switch payload {
        case .stamp: segment = .stamp; badgeCode = nil
        case .badge(let badge): segment = .medal; badgeCode = badge.id
        case .roamSummary: return nil
        }
    }
}

/// Watches the badge list with the existing `GrowthBadgeUnlockTracker` (the mini-program rule: a badge is new only
/// against the previous successful read in the same scope; the first read never celebrates). It reads the existing
/// growth-center overview and nothing else, decides nothing about what is earned, and hands new badges to the queue,
/// which dedupes by badge code against every other caller (the Growth Center, a play receipt).
@MainActor final class RewardBadgeWatcher {
    private var tracker = GrowthBadgeUnlockTracker()
    private var scope: UUID?
    private var owner: Int?
    private var reading = false
    private var again = false

    func check(reader: any GrowthCenterReading, owner: Int?, into celebrations: CYCelebrationCenter) async {
        guard reader.isAuthenticated, reader.isConfigured, !reader.isOfflineExample, let owner else { return }
        if reading { again = true; return }
        reading = true
        defer { reading = false }
        repeat {
            again = false
            let captured = reader.scope
            // Another scope or another account is another baseline: its first read never celebrates.
            if scope != captured || self.owner != owner { tracker.reset(); scope = captured; self.owner = owner }
            // A failed read keeps the baseline (dedupe matters more than coverage).
            guard let overview = try? await reader.overview(), !Task.isCancelled, reader.scope == captured,
                  let growth = overview.center.value else { continue }
            for badge in tracker.observe(growth.badges) {
                guard let name = badge.displayName else { continue }
                celebrations.enqueue(.badge(CYBadgePayload(id: GrowthBadgeUnlockTracker.code(badge) ?? name, name: name, artURL: badge.iconURL)))
            }
        } while again
    }
}

/// Mounted once on the player root. Owns the app-level `CYCelebrationCenter`, the badge watcher and the sheet that the
/// moments' collection exits open.
private struct RewardMomentsRootHost: ViewModifier {
    @ObservedObject var session: AppSession
    @State private var celebrations = CYCelebrationCenter()
    @State private var badges = RewardBadgeWatcher()
    @State private var album: RewardAlbumTarget?

    @MainActor private func checkBadges(after delay: TimeInterval) {
        let reader = session.growthCenterReader, owner = session.account?.id
        Task {
            // The server grants rule badges after the completing write; give it a beat before the one read.
            try? await Task.sleep(for: .seconds(delay))
            guard !Task.isCancelled else { return }
            await badges.check(reader: reader, owner: owner, into: celebrations)
        }
    }

    func body(content: Content) -> some View {
        content
            .environment(\.rewardBadgeCheck, RewardBadgeCheck { checkBadges(after: 1.5) })
            .cyCelebrationRoot(celebrations)
            .cySheet(item: $album) { target in
                Group {
                    NavigationStack {
                        SessionCollectionAlbumView(initial: target.segment, focusBadgeCode: target.badgeCode)
                            .environmentObject(session)
                            .toolbar {
                                ToolbarItem(placement: .cancellationAction) {
                                    Button("action.close") { album = nil }
                                        .accessibilityIdentifier("rewardMoments.album.close")
                                }
                            }
                    }
                }
                .cySheet(detents: [.large])
            }
            .onAppear { celebrations.openCollection = { payload in album = RewardAlbumTarget(payload) } }
            // Baseline: one quiet read per signed-in account, after launch has settled. It never celebrates.
            .task(id: session.account?.id) { checkBadges(after: 3) }
    }
}

private struct CYGlobalDynamicIslandToastHost: ViewModifier {
    @State private var isPresented = false
    @State private var title = ""
    @State private var subtitle: String?
    @State private var icon = "checkmark.circle.fill"
    @State private var tone: CYGlobalToast.Tone = .success

    func body(content: Content) -> some View {
        content
            .cyDynamicIslandToast(
                isPresented: $isPresented,
                title: title,
                subtitle: subtitle,
                systemImage: icon,
                tint: tone.color,
                trailingSystemImage: nil
            )
            .onReceive(NotificationCenter.default.publisher(for: .cyGlobalDynamicIslandToast).receive(on: RunLoop.main)) { notification in
                guard let userInfo = notification.userInfo,
                      let nextTitle = userInfo["title"] as? String,
                      !nextTitle.isEmpty else { return }
                title = nextTitle
                subtitle = userInfo["subtitle"] as? String
                icon = (userInfo["icon"] as? String) ?? "checkmark.circle.fill"
                if let rawTone = userInfo["tone"] as? String,
                   let parsedTone = CYGlobalToast.Tone(rawValue: rawTone) {
                    tone = parsedTone
                } else {
                    tone = .success
                }
                if isPresented {
                    isPresented = false
                    DispatchQueue.main.async {
                        isPresented = true
                    }
                } else {
                    isPresented = true
                }
            }
    }
}

#if DEBUG
/// Player fixtures render dark like the shipping player root (`roleTheme(.player)`); merchant / organizer fixtures
/// keep the device appearance (their root is light). Sweep r1 12-10: 93 player fixtures showed light.
func designFixtureScheme(_ id: String) -> ColorScheme? {
    let lightPrefixes = ["merchant", "business", "ops", "admin", "t12-", "t13-"]
    return lightPrefixes.contains(where: { id.hasPrefix($0) || id.contains("-" + $0) }) ? nil : .dark
}
#endif

/// Only a currently approved, saved portrait may reach the native shell. The shell never sees its URL.
@MainActor struct NativeSessionAvatar {
    struct Scope: Equatable {
        let accountID: Int
        let epoch, viewerRevision: UInt64
        let approval, lifetime: UUID
        let avatarDigest: String
    }

    private let owner: Scope
    private let key: ProfileCurrentAvatarReadKey
    private let reader: ProfileCurrentAvatarReader
    private let jpeg: Data

    static func scope(_ session: AppSession, _ visibility: ProfileSavedMediaVisibility) -> Scope? {
        guard visibility.active, let account = session.account, account.id > 0 else { return nil }
        let media = session.profileSavedMediaIdentity(.avatar)
        guard let approval = media.approvalRevision else { return nil }
        return Scope(accountID: account.id, epoch: session.sessionRevision, viewerRevision: media.viewerRevision,
                     approval: approval, lifetime: visibility.lifetime,
                     avatarDigest: ProfileAvatarExact.hash(Data(account.avatar.utf8)))
    }

    func data(for current: Scope?, session: AppSession) -> Data? {
        guard owner == current, session.account?.id == owner.accountID, session.sessionRevision == owner.epoch else { return nil }
        let edit = session.profileEditCoordinator
        guard let snapshot = edit.currentAvatarReadSnapshot,
              reader.key(snapshot: snapshot, identity: edit.identity, viewerRevision: edit.viewerRevision) == key else { return nil }
        return jpeg
    }

    static func load(_ owner: Scope, session: AppSession, visibility: ProfileSavedMediaVisibility,
                     reader: ProfileCurrentAvatarReader) async -> Self? {
        let edit = session.profileEditCoordinator
        func current() -> Bool {
            !Task.isCancelled && visibility.matches(owner.lifetime) && scope(session, visibility) == owner && reader.isConfigured
        }
        guard current() else { return nil }
        // Reuse the saved snapshot even during edits. Never refresh a draft or supersede a confirmation.
        if let saved = edit.currentAvatarReadSnapshot {
            if let avatar = session.account?.avatar, !avatar.isEmpty,
               !avatar.utf8.elementsEqual(saved.avatar.utf8) { return nil }
        } else {
            guard !edit.isBusy, !edit.isLocked, edit.confirmation == nil, await edit.load() else { return nil }
        }
        guard current(), let snapshot = edit.currentAvatarReadSnapshot,
              let key = reader.key(snapshot: snapshot, identity: edit.identity, viewerRevision: edit.viewerRevision),
              key.identity.accountID == owner.accountID, key.approvalRevision == owner.approval,
              key.viewerRevision == owner.viewerRevision else { return nil }
        let latest = { current() ? edit.currentAvatarReadSnapshot : nil }
        guard let bytes = try? await reader.image(snapshot: snapshot, key: key, currentSnapshot: latest),
              current(), let clean = try? RetainedImageSanitizer.sanitize(bytes), current() else { return nil }
        return Self(owner: owner, key: key, reader: reader, jpeg: clean.jpeg)
    }
}

@MainActor private struct NativeSessionRoot: View {
    @ObservedObject var session: AppSession
    let language: String
    @Environment(\.scenePhase) private var phase
    @State private var visibility = ProfileSavedMediaVisibility()
    @State private var avatar: NativeSessionAvatar?

    var body: some View {
        let scope = phase == .active ? NativeSessionAvatar.scope(session, visibility) : nil
        CheinAppRoot(lang: CheinNativeUI.lang(language),
                     account: session.account.map {
                         CheinCurrentAccount(id: $0.id, nickname: $0.nickname, avatarData: avatar?.data(for: scope, session: session))
                     },
                     destination: { path in
                         AnyView(NativeSessionDestination(session: session, path: path).id(path == "scan-entry" ? nil : session.sessionRevision))
                     },
                     login: { AnyView(NativeLoginHost(session: session)) })
            .task { await session.bootstrap() }
            .onAppear { visibility.appear(active: phase == .active) }
            .onChange(of: phase) { _, next in
                visibility.scene(active: next == .active)
                avatar = nil
            }
            .onDisappear { visibility.disappear(); avatar = nil }
            .task(id: scope) {
                guard !Task.isCancelled else { return }
                avatar = nil
                guard let scope, let reader = session.profileSavedMediaReaders?.avatar,
                      let result = await NativeSessionAvatar.load(scope, session: session, visibility: visibility, reader: reader),
                      !Task.isCancelled, scope == NativeSessionAvatar.scope(session, visibility) else { return }
                avatar = result
            }
    }
}

extension MPParityRoute {
    /// Only fixed paths from CheinSessionPage. A prototype order, gift or payment is never a receipt.
    static func nativeEntry(_ path: String) -> Self {
        switch path {
        case "subpackageMember/market/passes/index": .passes(tab: .shop)
        case "subpackageMember/market/pass-order/index": .passes(tab: .orders)
        case "subpackageMember/market/membership/index": .membership
        case "subpackageMember/market/library/index": .library(kind: .all)
        case "subpackageMember/market/gift/index": .gift(token: "")
        case "subpackagePass/reveal/index": .reveal(paid: nil)
        case "subpackageA/pages/video-bounty/index": .videoBounty(campaignKey: nil, topicID: nil)
        case "subpackageJourney/pages/promo/index": .journeyPromo
        case "pages/club/settlement/index": .clubSettlement(clubID: nil, mine: true, personal: false)
        case "post-compose": .screen(page: "pages/square/list/index", query: [:])
        default: .screen(page: path, query: [:])
        }
    }
}

@MainActor private extension AppSession {
    /// Flags for the live roam map. The `return` stays in this method so a view builder does not treat it as a view.
    func roamFeatureFlags() async -> LaunchFeatureFlags {
        guard let reader = g6FeatureFlagsReader() else { return .allOff }
        if case .loaded(let flags) = await reader.load(token: g6Token()) { return flags }
        return .allOff
    }

    func playerLiveRoam() -> AnyView {
        let session = self
        return AnyView(RoamLiveSessionView(controller: session.makeRoamLiveSessionController(), localHistoryReader: session.roamExperienceReader, albumMetadataReader: session.roamAlbumMetadataReader, tileMemoryReader: session.roamTileMemoryReader, featureFlags: { await session.roamFeatureFlags() }).environment(\.inGameChannelHost, session.inGameChannelHost).environment(\.roamOfficialArrival, RoamOfficialArrivalDeps(reader: session.officialEventReader, actions: session.officialActionCoordinator)).environment(\.roamRunnerActions, session.roamRunnerActions).environment(\.roamPresenceVisibility, { [weak presenceOwner = session] in await presenceOwner?.setRoamPresenceVisibility(sessionID: $0, visible: $1) }).environment(\.roamClearLocal, { [weak clearOwner = session] in clearOwner?.clearRoamLocalHistory() ?? false }).environment(\.roamDiscoverDestinations, session.roamDiscoverDestinations).environment(\.roamFinishedRecordsArchive, RoamFinishedRecordsUpload.install(on: session)))
    }
}

@MainActor private struct NativeSessionDestination: View {
    @ObservedObject var session: AppSession
    let path: String
    @State private var showsLogin = false

    @Environment(\.cheinRootTab) private var rootTab
    @Environment(\.cheinLang) private var lang

    @ViewBuilder private var destination: some View {
        switch path {
        case "post-compose":
            if let workspace = session.squareWorkspace() {
                SquareWorkspaceView(coordinator: workspace).id(workspace.session)
            } else {
                MPParityDestination(route: .nativeEntry(path))
            }
        case "follow-list", "follow-list-followers":
            if session.account == nil {
                NativeLoginHost(session: session)
            } else {
                ProfileFollowListView(flow: session.makeProfileFollowListFlow(
                    initialKind: path == "follow-list-followers" ? .followers : .following),
                    squareReader: session.squareReader, actions: session.socialActionCoordinator)
                    .id(session.contentDetailRevision)
            }
        case "user-profile-self":
            if let id = session.account?.id, id > 0 {
                MPReviewedPageScreen(page: "pages/userinfo/userinfo", query: ["userId": String(id)])
            } else {
                NativeLoginHost(session: session)
            }
        case "notifications":
            SessionMessagingHome(session: session)
                .toolbar {
                    NavigationLink {
                        PlayerNotificationSettings(session: session)
                    } label: {
                        Label(lang == .zh ? "通知设置" : "Notification settings", systemImage: "gearshape")
                    }
                }
        case "notify-settings":
            PlayerNotificationSettings(session: session)
        case "scan-entry":
            PlayerCodeEntry(session: session)
        case "roam-start":
            session.playerLiveRoam()
        case "roam-passport":
            RoamExperienceHubView(reader: session.roamExperienceReader, albumMetadataReader: session.roamAlbumMetadataReader,
                tileMemoryReader: session.roamTileMemoryReader, sessionFactReader: session.roamSessionFactReader,
                stampDestination: { AnyView(SessionRoamStampCameraView().environmentObject(session)) },
                liveDestination: { session.playerLiveRoam() }, toolsReader: session.roamPassportToolsReader,
                privateToolsReader: session.roamPrivateToolsReader,
                anniversaryRouteDestination: { raw in
                    guard let id = Int(raw), id > 0, String(id) == raw else { return AnyView(TopicIssueView(issue: .unavailable)) }
                    return AnyView(SessionTopicDetailView(id: id, session: session))
                })
                .environment(\.roamPassportHistoryReader, session.roamPassportHistoryReader)
        case "subpackageJourney/pages/xmas/index":
            PlayerChristmasRoutes(session: session)
        case "pages/play/circle/index":
            PlayCircleRetiredLinkView { rootTab?("home", nil, nil) }
        default:
            MPParityDestination(route: .nativeEntry(path))
        }
    }

    var body: some View {
        Group {
            if path == "pages/index/index" {
                SessionHomeFeedView(onSignIn: { showsLogin = true })
            } else {
                NavigationStack { destination }
            }
        }
        .modifier(MPParityPassEnvironment(session: session))
        .environmentObject(session)
        .environment(\.rootSignIn, RootSignIn { resume in
            guard session.account == nil else { resume?(); return }
            // A new session reloads this destination. Never replay an action from the old session.
            showsLogin = true
        })
        .cySheet(isPresented: $showsLogin) {
            LoginView(intent: .player).environmentObject(session)
        }
    }
}

@MainActor private struct PlayerNotificationSettings: View {
    let session: AppSession
    @Environment(\.cheinLang) private var lang
    @State private var permission = NativeNotificationPermissionState(provider: NativeNotificationPermissionAdapter())

    var body: some View {
        List {
            NativeNotificationPermissionEntry()
            if session.account != nil {
                NativeChannelNotificationEntry(permission: permission) { scope in
                    session.makeNativeChannelNotificationFlow(scope: scope)
                }
            }
        }
        .navigationTitle(lang == .zh ? "通知设置" : "Notification settings")
        .navigationBarTitleDisplayMode(.inline)
    }
}

@MainActor private struct PlayerChristmasRoutes: View {
    let session: AppSession
    @Environment(\.cheinLang) private var lang
    @State private var live: Bool?

    var body: some View {
        Group {
            if live == true {
                XmasHuntHomeView(account: session.account.map { String($0.id) } ?? "",
                    topicDestination: { AnyView(SessionTopicDetailView(id: $0, session: session)) })
            } else if live == false {
                ContentUnavailableView {
                    Label(lang == .zh ? "暂时无法查看圣诞路线" : "Christmas routes unavailable", systemImage: "map")
                } actions: {
                    CYStateActions {
                        Button(lang == .zh ? "重试" : "Retry") { live = nil }
                    }
                }
            } else {
                ProgressView().task {
                    guard let first = XmasHuntCatalogSource.topicIDs.min() else { live = false; return }
                    let available = (try? await session.topicReader.topicDetail(id: first)) != nil
                    if !Task.isCancelled { live = available }
                }
            }
        }
    }
}

@MainActor private struct PlayerCodeEntry: View {
    @ObservedObject var session: AppSession
    @Environment(\.cheinLang) private var lang
    @Environment(\.cheinRootTab) private var rootTab
    @State private var scanning = false
    @State private var invalid = false
    @State private var pending: NativeEntryIntent?
    @State private var entry: NativeEntryPresentation?

    var body: some View {
        VStack(spacing: CheinSpace.titleToContent) {
            Image(systemName: "qrcode.viewfinder").font(.largeTitle).accessibilityHidden(true)
            if invalid {
                Text(lang == .zh ? "未识别到可打开的城瘾链接" : "No supported Chein link found")
                    .multilineTextAlignment(.center)
            }
            Button(lang == .zh ? "扫一扫" : "Scan code") {
                invalid = false
                scanning = true
            }.buttonStyle(CYPrimaryButtonStyle())
        }
        .padding(CheinSpace.side)
        .onChange(of: session.account?.id) { old, _ in
            pending = nil
            scanning = false
            guard let owned = entry else { return }
            if old == nil, case .teamInvitation = owned.intent, session.nativeEntry?.id == owned.id { return }
            if session.nativeEntry?.id == owned.id { session.dismissNativeEntry() }
            entry = nil
        }
        .cySheet(isPresented: $scanning, onDismiss: openScannedPage) {
            NativeQRScanner { raw in
                let router = ScanRouter(links: NativeEntryLinkPolicy(verifiedHTTPSOrigins: AppSession.verifiedLinkOrigins()))
                switch router.route(raw) {
                case .entry(let intent):
                    switch intent {
                    case .content, .teamInvitation, .publicMerchant, .badge: pending = intent
                    default: invalid = true
                    }
                case .unrecognized: invalid = true
                }
            }
            .cySheet(detents: [.large])
        }
        .cySheet(item: Binding<NativeEntryPresentation?>(
            get: { entry },
            set: { next in
                if next == nil, let owned = entry, session.nativeEntry?.id == owned.id {
                    session.dismissNativeEntry()
                }
                entry = next
            }
        )) { target in
            NativeEntryLandingView(entry: target, session: session, goHome: { rootTab?("home", nil, nil) })
                .onChange(of: session.nativeEntry?.id) { _, id in
                    if id != target.id { entry = nil }
                }
                .cySheet(detents: [.large])
        }
    }

    private func openScannedPage() {
        guard let intent = pending else { return }
        pending = nil
        session.receiveNativeIntent(intent)
        entry = session.nativeEntry
    }
}

/// The native player UI built from the approved prototype (`CheinUI`). Off by default until the owner
/// signs off; turn on with the `--chein-ui` launch argument or the `chein.nativeUI` default.
enum CheinNativeUI {
    static var enabled: Bool {
        ProcessInfo.processInfo.arguments.contains("--chein-ui") || UserDefaults.standard.bool(forKey: "chein.nativeUI")
    }

    static func lang(_ stored: String) -> CheinLang {
        if stored == AppLanguage.english.rawValue { return .en }
        if stored == AppLanguage.simplifiedChinese.rawValue { return .zh }
        return Locale.preferredLanguages.first?.hasPrefix("zh") == false ? .en : .zh
    }
}
