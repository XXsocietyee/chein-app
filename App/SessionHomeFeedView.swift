import SwiftUI

@MainActor struct SessionHomeFeedView:View {
    @EnvironmentObject private var session:AppSession
    var onSignIn:(()->Void)? = nil
    /// Call sites still pass this. `pages/index/index.wxml` at de13d8e3 does not paint a roam rail, so the home does not call it.
    var onStartRoam:(()->Void)? = nil
    @State private var router = AppRouter()
    /// R8-PC-A1-1 MP-first: the 首页 city is a local label only (MP `onManualCityChange`), never the global roam centre.
    /// mp-home r3: kept on the device like MP `homeCity.saveLastCity` / `readLastCity`, so the pick survives relaunch.
    @AppStorage("homeIndex.manualCity") private var homeCityStored: String = ""
    private var homeCityLabel: String? { homeCityStored.isEmpty ? nil : homeCityStored }
    /// One hero namespace for the Explore stack: feed cards are zoom sources, the pushed detail is the destination.
    @Namespace private var hero
    @State private var todayTicket:HomeTodayCandidate?=nil
    @State private var showsTodayTickets=false
    @State private var showsOfficialEvents=false
    @State private var showsClubApplication=false
    @State private var showsMerchantApplication=false
    @State private var showsMiniGames = false
    /// mp-nav r3: a link / notification page pushed on this stack (see `HomeLanding`).
    @State private var landingRoute: MPParityRoute?
    @Environment(RootPresentationCoordinator.self) private var presentation: RootPresentationCoordinator?
    @Environment(\.locale) private var locale
    @StateObject private var cityConsent = HomeCityLocationConsentModel()
    @State private var showsHomeCitySettings = false
    @State private var homeCitySettingsOffered = false
    var body:some View {
        navigationRoot
        .id(session.homeFeedReader.scope)
        .task(id:session.ticketWalletReader.scope) { await reloadTodayTicket() }
        .task(id:session.homeFeedReader.scope) { await cityConsent.refresh(session) }
        .task(id:session.sessionRevision) { await cityConsent.refresh(session) }
        .cyToast(message: $cityConsent.toast)
        .modifier(HomeCityLocationSettingsPrompt(isPresented: $showsHomeCitySettings, onGranted: locateHomeCityAfterSettings))
        .onChange(of:session.homeFeedReader.scope) { _,_ in resetForHomeScopeChange() }
        .onChange(of:session.officialEventReader.scope) { _,_ in showsOfficialEvents=false }
        .onChange(of:session.sessionRevision) { _,_ in resetForSessionRevisionChange() }
    }
    /// Opens a landed link page as the only page above 首页, so back returns to the feed (MP home button).
    private func openHomeLanding() {
        guard let presentation, let landing = presentation.homeLanding else { return }
        presentation.homeLanding = nil
        showsOfficialEvents = false
        showsClubApplication = false
        router.resetHome()
        switch landing.target {
        case .page(let route):
            landingRoute = route
        case .topic(let id):
            landingRoute = nil
            router.pushHome(.topic(id))
        case .tab:
            landingRoute = nil
        }
    }
    private var navigationRoot: some View {
        NavigationStack(path:$router.homePath) {
            // Unzoned content needs a separately verified event/backend timezone.
            // Market and interface language alone do not establish one.
            HomeFeedView(
                reader:session.homeFeedReader,
                unavailableMessageKey: session.homeReadAvailability.messageKey,
                viewerNickname: session.account?.nickname,
                viewerAvatar: session.account?.avatar,
                viewerIsMerchant: session.account?.role == "merchant",
                selectedCity: homeCityLabel ?? session.roamArea?.label,
                showsHeroBanners: true,
                onActionBanner: handleActionBanner,
                todayTicket: todayTicket,
                onOpenTodayTicket: { showsTodayTickets=true },
                // R7-PC-A1-1 (r1 PC-A-1-3): MP `onManualCityChange` — the 首页 city menu is live.
                onSelectCity: { city, nationwide in selectHomeCity(city, nationwide: nationwide) },
                onLocateCity: session.account == nil ? nil : { relocateHomeCity() },
                cityLocationConsent: cityConsent.asks ? (agree: { agreeAndLocateHomeCity() }, decline: { cityConsent.decline() }) : nil
            ) { router.pushHome($0) }
                .cyHeroNamespace(hero)
                .navigationDestination(for:AppRoute.self) { route in
                    Group {
                        switch route.homeFeedDestination {
                        case .activity(let id): ActivityDetailView(id:id,reader:session,playReaderForActivity:{ session.playReader(for:.activity($0)) },registrationEnabled:true)
                                .cyHeroDestinationWithFallback(HomeFeedDestination.activity(id), in: hero)
                        case .topic(let id): SessionTopicDetailView(id: id, session: session)
                                .cyHeroDestinationWithFallback(HomeFeedDestination.topic(id), in: hero)
                        case nil: EmptyView()
                        }
                    }
                    .cyPushedChrome()
                }
                // mp-nav r3: MP banners navigateTo /pages/activity/list/index and /pages/club/apply/index (full pages): push.
                .navigationDestination(isPresented:$showsOfficialEvents) {
                    OfficialEventsBrowserView(reader:session.officialEventReader,actions:session.officialActionCoordinator,onLogin:{
                        showsOfficialEvents=false
                        onSignIn?()
                    },topicLinks:OfficialTopicLinks(reader:session.topicReader,destination:{ AnyView(SessionTopicDetailView(id:$0,session:session)) }))
                        .id(session.officialEventReader.scope)
                        .cyPushedChrome()
                }
                .navigationDestination(isPresented:$showsClubApplication) {
                    clubApplicationPage
                }
                .navigationDestination(item: $landingRoute) { route in
                    MPParityDestination(route: route)
                        .cyPushedChrome()
                }
                // mp-nav r3: today's ticket opens the MP 票夹 page (subpackageMember/signup/index, navigateTo): a push like 我的 → 票夹.
                .navigationDestination(isPresented:$showsTodayTickets) {
                    SessionTicketWalletHost(isPushed: true).environmentObject(session)
                        .cyPushedChrome()
                }
                // mp-nav r3: the 小游戏 banner opens a page like the other 首页 banners (activity list, club apply): push, system back.
                .navigationDestination(isPresented: $showsMiniGames) {
                    ScrollView { ExternalGameLibrarySection(store: ExternalGameStore()).padding(.horizontal, CYSpacing.pageHorizontal) }
                        .navigationTitle(Text(verbatim: HomeIndexParityPresentation.miniGamesBanner.title(locale: locale)))
                        .navigationBarTitleDisplayMode(.inline)
                        .accessibilityIdentifier("homeIndex.miniGames")
                        .cyPushedChrome()
                }
        }
        .onChange(of: presentation?.homeLanding, initial: true) { _, _ in openHomeLanding() }
        .cySheet(isPresented:$showsMerchantApplication) { merchantApplicationSheet.themeDomain(.merchant).cySheet(detents: [.large]) }
    }
    /// R7-PC-A1-2 (r1 PC-A-1-5): MP `/pages/club/apply/index` — the club host application, the same screen the
    /// deep link opens, not the club browser.
    private var clubApplicationPage: some View {
        MPReviewedPageScreen(page: "pages/club/apply/index", query: [:])
            .environmentObject(session)
            .id(session.sessionRevision)
            .cyPushedChrome()
    }
    private var merchantApplicationSheet: some View {
        NavigationStack {
            MerchantOnboardingView(
                session: session,
                coordinator: session.merchantOnboardingCoordinator
            )
            .toolbar {
                ToolbarItem(placement:.cancellationAction) {
                    Button("action.close") { showsMerchantApplication = false }
                }
            }
        }.id(session.sessionRevision)
    }
    private func resetForHomeScopeChange() {
        router.resetHome()
        showsOfficialEvents=false
        showsClubApplication=false
        showsMerchantApplication=false
    }
    private func resetForSessionRevisionChange() {
        showsClubApplication=false
        showsMerchantApplication=false
    }
    /// Function audit P2-3b, MP `getHomeCityLocation` after 同意: record consent, then one foreground fix (the tap is the
    /// permission ask) matched on the device to the nearest supported 首页 city. The coordinate is not sent anywhere;
    /// no fix or no city within range keeps the current label.
    private func agreeAndLocateHomeCity() {
        cityConsent.agree(session)
        let capture = session.cityCaptureFix()
        Task {
            guard let fix = try? await capture() else { return }
            guard let city = HomeCityCentre.nearest(to: fix.coordinate) else { return }
            homeCityStored = city
        }
    }
    /// MP `onTapHomeCity` (pages/index/index.js:1438): the city menu's 使用当前位置 asks the consent read first, then
    /// takes the same one foreground fix as 同意 (matched on the device; the coordinate is never sent).
    /// mp-nav r3 (19): user-initiated failures are told, as the MP `showHomeCityLocationError` / `offerLocationSettings`
    /// (index.js:120-125, 1402, 1459-1481): a denied permission asks 去设置 once per page, then the 定位 toast; another
    /// failure shows the 定位 toast; a fix with no supported city shows the 手动选择 toast.
    private func relocateHomeCity() {
        Task {
            guard await cityConsent.userAsksToLocate(session) else { return }
            let capture = session.cityCaptureFix()
            let fix: RoamDeviceFix
            do { fix = try await capture() }
            catch is CancellationError { return }
            catch {
                let denied = (error as? RoamActionFailure) == .locationDenied
                if denied && !homeCitySettingsOffered {
                    homeCitySettingsOffered = true
                    showsHomeCitySettings = true
                } else {
                    cityConsent.toast = LocalizedStringKey("homeCity.locate.device")
                }
                return
            }
            guard let city = HomeCityCentre.nearest(to: fix.coordinate) else {
                cityConsent.toast = LocalizedStringKey("homeCity.locate.empty")
                return
            }
            homeCityStored = city
        }
    }
    /// After 去设置 granted the permission: one silent locate, as the MP re-runs `getHomeCityLocation()` without a toast.
    private func locateHomeCityAfterSettings() {
        let capture = session.cityCaptureFix()
        Task {
            guard let fix = try? await capture() else { return }
            guard let city = HomeCityCentre.nearest(to: fix.coordinate) else { return }
            homeCityStored = city
        }
    }
    /// MP `onManualCityChange` (pages/index/index.js:1430-1435): 仅本地展示 — store the city name for the 首页 label only.
    /// It does not move `session.roamArea` (search map / roam centre). 全国 keeps the current label.
    private func selectHomeCity(_ city: String?, nationwide: Bool) {
        guard !nationwide, let city, !city.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return }
        homeCityStored = city
    }
    private func handleActionBanner(_ banner: HomeIndexParityPresentation.ActionBanner) {
        switch banner.id {
        case "activity_list":
            // R7-PC-A1-2: MP `/pages/activity/list/index` — the activity list, not a feed-tab flip.
            showsOfficialEvents = true
        case "club_apply":
            if session.account == nil { onSignIn?() } else { showsClubApplication = true }
        case "merchant_apply" where PlayerLaunch.merchantCenterEnabled: // Lane G: hidden in Release
            if session.account == nil { onSignIn?() } else { showsMerchantApplication = true }
        case "mini_games":
            if session.account == nil { onSignIn?() } else { showsMiniGames = true }
        default:
            break
        }
    }
    /// Ticket-within-24h from the wallet read. Not configured, signed out, failed or cancelled => nil.
    /// There is no club-event input: the club home read carries id/title/cover/clubId with no start date, so "today" is unknown.
    private func reloadTodayTicket() async {
        let reader = session.ticketWalletReader
        guard reader.isConfigured, reader.isAuthenticated else { todayTicket = nil; return }
        do {
            let snapshot = try await reader.ticketWallet()
            guard !Task.isCancelled else { return }
            todayTicket = HomeTodayCandidate.nextTicket(from: snapshot.tickets, now: Date())
            QuestWidgetBoardPublisher.nextTicket(todayTicket)
        } catch is CancellationError { return } catch { todayTicket = nil }
    }
}

/// City centres for every `HomeHeroCityNames.manualOptions` city. WGS-84, city-hall level.
/// A fix at a city's own centre maps back to that city. The coordinate is never sent.
enum HomeCityCentre {
    private static let table: [String: (Double, Double)] = [
        "上海": (31.2304, 121.4737), "北京": (39.9042, 116.4074), "杭州": (30.2741, 120.1551),
        "成都": (30.5728, 104.0668), "深圳": (22.5431, 114.0579), "广州": (23.1291, 113.2644),
        "重庆": (29.5630, 106.5516), "武汉": (30.5928, 114.3055), "西安": (34.3416, 108.9398),
        "南京": (32.0603, 118.7969), "苏州": (31.2989, 120.5853), "天津": (39.3434, 117.3616),
        "长沙": (28.2282, 112.9388), "郑州": (34.7466, 113.6254), "青岛": (36.0671, 120.3826),
        "厦门": (24.4798, 118.0894), "昆明": (25.0389, 102.7183), "沈阳": (41.8057, 123.4315),
        "济南": (36.6512, 117.1201), "合肥": (31.8206, 117.2272),
    ]
    static func coordinate(for city: String) -> RoamCoordinate? {
        let key = city.trimmingCharacters(in: .whitespacesAndNewlines).replacingOccurrences(of: HomeIndexParityPresentation.citySuffix, with: "")
        guard let pair = table[key] else { return nil }
        return RoamCoordinate(latitude: pair.0, longitude: pair.1)
    }
    /// The supported city whose centre is nearest, if within `maxKilometres` (great-circle). Nil otherwise.
    static func nearest(to point: RoamCoordinate, maxKilometres: Double = 100) -> String? {
        var best: String?
        var bestKm = maxKilometres
        for (city, pair) in table {
            let km = distanceKilometres(point.latitude, point.longitude, pair.0, pair.1)
            if km <= bestKm {
                bestKm = km
                best = city
            }
        }
        return best
    }
    static func distanceKilometres(_ lat1: Double, _ lon1: Double, _ lat2: Double, _ lon2: Double) -> Double {
        let radians = Double.pi / 180
        let dLat = (lat2 - lat1) * radians
        let dLon = (lon2 - lon1) * radians
        let a = sin(dLat / 2) * sin(dLat / 2) + cos(lat1 * radians) * cos(lat2 * radians) * sin(dLon / 2) * sin(dLon / 2)
        return 6_371 * 2 * atan2(sqrt(a), sqrt(1 - a))
    }
}
