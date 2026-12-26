import CheinApp
import CheinRoute
import CheinDesign
import L15Account
import SwiftUI

@main
struct QuestifyApp: App {
    @StateObject private var sessionContainer = AppSessionContainer()
    @AppStorage(AppLanguage.storageKey) private var storedLanguage = RegionalLaunchConfiguration.language(nil).rawValue
    init() {
        // Critical path only. Live Activities and plan-activity observation run on the next main
        // turn (`ColdStartDeferredLaunch`), after this frame can commit.
        ColdStartSignpost.begin()
        // Photos seen before stay on the phone after a restart. The default disk size skips large photos. iOS may still empty it.
        URLCache.shared.diskCapacity = 300 * 1024 * 1024
        MetricKitReporter.shared.start()
        MPNotificationTapRouter.shared.attach()
        QuestWidgetBoardPublisher.installControlRoute()
        MyDataCopyCleanup.purge() // st-data-copy: no data-copy file survives a launch
        CheinAgeGateLive.install() // per-market AgePolicy, teen access off (phase 1)
        CheinRoutePrice.market = { RegionalLaunchConfiguration.storefrontMarket?.rawValue }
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
            // The native player UI (CheinUI) is the app. The old Questify screens were retired 12-16.
            Group {
                #if DEBUG
                if let preview = sessionContainer.preview {
                    CheinPreviewLaunchRoot(selection: preview)
                } else {
                    appRoot
                }
                #else
                appRoot
                #endif
            }
            .onAppear { ColdStartSignpost.end() }
            .modifier(AppLanguageEnvironment(stored: storedLanguage))
            .cheinAppUpdateCover(lang: CheinNativeUI.lang(storedLanguage))
            // UI-STANDARD-1220 §2.1: the app-wide tint is our accent token (player dark / merchant light), never system blue.
            .cheinAccentTint()
        }
    }

    @ViewBuilder private var appRoot: some View {
        if let session = sessionContainer.session {
            NativeSessionRoot(session: session, language: storedLanguage)
        } else {
            CheinAppRoot(lang: CheinNativeUI.lang(storedLanguage), account: nil,
                         destination: { _ in AnyView(NativeLoginHost(session: nil)) },
                         login: { AnyView(NativeLoginHost(session: nil)) })
            .onAppear { CheinDataLiveRegistry.clear() }
        }
    }
}

/// Preserve the app-scoped production session without constructing it in fixture mode.
@MainActor
final class AppSessionContainer: ObservableObject {
    let session: AppSession?
    #if DEBUG
    let integratedAcceptance: IntegratedNativeAcceptanceFixture?
    let couponRuntime: CouponRuntimeFixture?
    /// `--design-fixture <id>` mounts a fixture screen with its own readers; the root keeps its theme rule as before.
    let isDesignFixture: Bool
    /// `--cheinui-preview`: the offline CheinHost root with the gameplay fixture world, no session (journey UI tests).
    let preview: CheinPreviewLaunch.Selection?
    #endif

    init(composition: AppCompositionRoot? = nil, arguments: [String] = ProcessInfo.processInfo.arguments) {
        #if DEBUG
        let previewSelection = composition == nil ? CheinPreviewLaunch.selected(arguments: arguments) : nil
        preview = previewSelection
        if previewSelection != nil {
            CheinPreviewLaunch.installWorld(arguments: arguments)
            integratedAcceptance = nil
            couponRuntime = nil
            isDesignFixture = false
            session = nil
            return
        }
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

private struct OwnFaceNeed: Equatable {
    let revision: UInt64
    let wanted: Bool
}

@MainActor struct NativeSessionRoot: View {
    @ObservedObject var session: AppSession
    let language: String
    @Environment(\.scenePhase) private var phase
    @State private var visibility = ProfileSavedMediaVisibility()
    @State private var avatar: NativeSessionAvatar?
    @State private var open: CheinOpenRequest?

    init(session: AppSession, language: String) {
        self.session = session
        self.language = language
        CheinDataLiveRegistry.register(session)
    }

    var body: some View {
        let scope = phase == .active ? NativeSessionAvatar.scope(session, visibility) : nil
        CheinAppRoot(lang: CheinNativeUI.lang(language),
                     account: session.account.map {
                         CheinCurrentAccount(id: $0.id, nickname: $0.nickname, avatarData: avatar?.data(for: scope, session: session),
                                             avatarURL: $0.avatar, nicknameKnown: session.ownFaceKnown)
                     },
                     open: open,
                     destination: { path in
                         AnyView(NativeSessionDestination(session: session, path: path).id(NativeSessionPageIdentity.revision(for: path, session: session)))
                     },
                     login: { AnyView(NativeLoginHost(session: session)) })
            .environment(\.cheinSetLang) { lang in
                UserDefaults.standard.set((lang == .en ? AppLanguage.english : AppLanguage.simplifiedChinese).rawValue, forKey: AppLanguage.storageKey)
            }
            // QA-196: CheinNavigationRoot reuses the shell's own NavigationStack, so a page a session destination pushes
            // (`navigationDestination`, e.g. 商家工作台 › 更多 › 管理优惠券 / 收款账户) is built in the stack's environment, above
            // NativeSessionDestination's `.environmentObject(session)`. Injecting the session at the shell root gives every
            // pushed page, sheet and cover the same AppSession ("No ObservableObject of type AppSession found").
            .environmentObject(session)
            .modifier(NativeSessionServices(session: session))
            // S-1: the one player sign-in host for every native page (PlayerJourneySignInBridge.request()).
            .modifier(PlayerJourneySignInRootHost(bridge: .shared, session: session))
            .modifier(PlayPhotoModelConsentEnvironment(session: session)) // QA-412 photo agreement gate for every play page
            .modifier(ApplePassSessionTasks(session: session)) // the pass sold through Apple (US)
            .modifier(CityRetentionRootModifier(session: session)) // r17-L16 festival overlay, daily lesson, author funnel, 遇到问题
            .modifier(SessionRestorationRetryAlert(session: session))
            .modifier(NativeSessionLinkIntake(session: session, open: $open))
            .modifier(QuestAppIntentIntake(open: $open))
            .modifier(PlatformDiagnosticsUploadTrigger(session: session))
            .modifier(UsageConsentRecordTrigger(session: session, accountID: session.account?.id))
            // st-privacy: a 使用数据 choice made while signed out goes out with /set as soon as an account is active.
            .modifier(PrivacyAnalyticsSignInSync(session: session))
            // QA-195: no link outlives the account that received it — a shell built after sign-out sees no request.
            // QA-273: an expired or ended session also drops the account's blocked-member list, so no page keeps it.
            .onChange(of: session.account == nil) { _, signedOut in
                if signedOut { open = nil; CheinBlocked.shared.replace([]) }
                // #791: a notification tap still waiting at sign-out never opens the old account's page for the next person.
                if signedOut { _ = QuestAppIntentInbox.shared.take() }
            }
            .task { await session.bootstrap() }
            // QA-517: the own name and photo, once for each sign-in; asked again in front while they are still unknown.
            .task(id: OwnFaceNeed(revision: session.ownFaceRevision, wanted: phase == .active && session.account != nil && !session.ownFaceKnown)) {
                guard phase == .active, session.account != nil, !session.ownFaceKnown else { return }
                await session.loadOwnFace()
            }
            .onAppear { visibility.appear(active: phase == .active) }
            .onChange(of: phase) { _, next in
                visibility.scene(active: next == .active)
                avatar = nil
                // QA-174: an account restored offline reads its profile again once the app is back in front.
                if next == .active, session.accountRestoredOffline { Task { await session.refreshOwnAccount() } }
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

/// Session pages are rebuilt with each session change. Two keep their identity: the scanner always, and the import form
/// while an expired session is being renewed. The other pages reload in place, because their models belong to one session.
@MainActor enum NativeSessionPageIdentity {
    static func revision(for path: String, session: AppSession) -> UInt64? {
        switch path {
        case "scan-entry": nil
        case CheinSessionPage.externalGameImport: session.expiredPages.pageRevision(current: session.sessionRevision)
        default: session.sessionRevision
        }
    }
}

/// A player's native 主页 on live data.
@MainActor struct SessionMemberPage: View {
    let memberID: Int
    @Environment(\.cheinLang) private var lang
    var body: some View {
        L15AccountScreen(pageID: "user-profile", params: ["id": String(memberID)], lang: lang)
            // The App host draws the back in this bar (`CheinSessionChrome`), or the stack's system back.
            .environment(\.cheinPushedPage, true)
    }
}

/// QA-554: a shop code or link with only the shop's own number. The public shop read names the member behind it, whose
/// page then opens (`opened`, or here when nil). A shop that is closed or has no member says so.
@MainActor struct ShopMemberPage: View {
    let session: AppSession
    let row: PublicMerchantRowID
    var opened: ((Int) -> Void)?
    @State private var memberID: Int?
    @State private var failure: PublicMerchantHomeFailure?
    @State private var reads = 0

    var body: some View {
        Group {
            if let memberID {
                SessionMemberPage(memberID: memberID)
            } else if let failure {
                ContentUnavailableView {
                    Image(systemName: "person.crop.circle.badge.questionmark").accessibilityHidden(true)
                } description: {
                    Text(LocalizedStringKey(failure.localizationKey))
                } actions: {
                    if failure == .retryable {
                        Button { self.failure = nil; reads += 1 } label: { Text("action.retry") }
                            .buttonStyle(.cy(.primary, fullWidth: false)).controlSize(.large)
                    }
                }
            } else {
                CYSkeleton(variant: .detail, label: "merchant.publicHome.loading")
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            }
        }
        .task(id: reads) { await read() }
    }

    private func read() async {
        guard memberID == nil else { return }
        let reader = session.publicMerchantHomeContext.reader
        guard reader.isConfigured else { failure = .notConfigured; return }
        do {
            let shop = try await reader.home(.legacyMerchantRowID(row))
            guard !Task.isCancelled else { return }
            guard let owner = shop.memberId.flatMap(PublicMerchantOwnerID.init) else { failure = .unavailable; return }
            if let opened { opened(owner.rawValue) } else { memberID = owner.rawValue }
        } catch {
            guard !Task.isCancelled else { return }
            failure = (error as? PublicMerchantHomeFailure) ?? .retryable
        }
    }
}

@MainActor private struct NativeSessionDestination: View {
    @ObservedObject var session: AppSession
    let path: String
    @State private var showsLogin = false
    @State private var openedSignedIn = false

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
        case "my-posts":
            if let account = session.account, account.id > 0 {
                if let capabilities = session.socialRoamCapabilities(), let service = capabilities.squareMine {
                    SquareMineListView(list: .posts, service: service, token: capabilities.token,
                                       detailReader: session.squareReader, detailActions: session.socialActionCoordinator)
                } else {
                    List {
                        ProfileAuthorPostsSection(memberID: account.id, accountReader: session.socialAccountReader,
                                                  squareReader: session.squareReader, actions: session.socialActionCoordinator)
                    }
                    .navigationTitle(Text(verbatim: lang == .zh ? "我的帖文" : "My posts"))
                }
            } else {
                NativeLoginHost(session: session)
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
        case CheinSessionPage.roamOfficialEvent:
            RoamPassportOfficialEventEntry()
        case let record where record.hasPrefix("roam-record/"):
            // QA-063: 漫游记录 rows carry `server:<sessionId>` (api/roam/passport/history) or a local walk's ts.
            let id = String(record.dropFirst("roam-record/".count))
            if id.hasPrefix("server:"), RoamPassportHistoryContract.isSessionID(String(id.dropFirst("server:".count))) {
                RoamPassportRecordView(reader: session.roamPassportHistoryReader, sessionID: String(id.dropFirst("server:".count)),
                                       localReader: session.roamExperienceReader)
            } else if let ts = Int64(id), ts > 0 {
                RoamHistoryDetailView(reader: session.roamExperienceReader, timestamp: ts)
            } else {
                MPParityDestination(route: .nativeEntry(path))
            }
        case "merchant-home":
            // QA-160: 切换到商家端 from 设置. Lane G keeps the in-app merchant side out of Release (the row opens the
            // mini-program intro there instead); a direct link without it shows the unavailable state.
            if PlayerLaunch.merchantCenterEnabled, session.account?.effectiveRole == "merchant" {
                SessionMerchantWorkbenchView(session: session)
            } else {
                RouteUnavailableState()
            }
        case "subpackageJourney/pages/xmas/index":
            PlayerChristmasRoutes(session: session)
        case "pages/play/circle/index":
            PlayCircleRetiredLinkView { rootTab?("home", nil, nil) }
        case let chat where chat.hasPrefix("club-chat/"):
            if let id = Int(chat.dropFirst("club-chat/".count)), id > 0 {
                SessionClubChatView(clubID: id, session: session)
            } else {
                MPParityDestination(route: .nativeEntry(path))
            }
        case CheinSessionPage.externalGameImport:
            // QA-175 (owner #16 / #50): 导入游戏 from the publish menu / 我的模板 — link, QR or package file, 提交审核, 我的提交.
            // A form that was open when the session expired stays, with what was typed (`ExpiredPageHold`).
            // Owner 2026-12-22 (#823): hidden in the App Store build; a direct call does not open the form either.
            if !CheinSessionPage.gameImportLive {
                CheinUnavailable()
            } else if session.account == nil && !(openedSignedIn && session.expiredPages.isHeld) {
                NativeLoginHost(session: session)
            } else {
                PlayerGameImport(session: session)
            }
        case let member where member.hasPrefix("member-profile/"):
            if let id = Int(member.dropFirst("member-profile/".count)), id > 0 {
                // PAGE-STANDARD (account): another player's 主页 is the native `user-profile` of the approved HTML, on
                // live data (`L15AccountMemberLive`), a merchant's too (QA-554: the shop page comes after 1.0).
                SessionMemberPage(memberID: id)
                    .id(member)
            } else {
                MPParityDestination(route: .nativeEntry(path))
            }
        default:
            MPParityDestination(route: .nativeEntry(path))
        }
    }

    var body: some View {
        Group {
            if path == "pages/index/index" {
                SessionHomeFeedView(onSignIn: { showsLogin = true })
            } else {
                CheinNavigationRoot { destination }
            }
        }
        .onAppear { if session.account != nil { openedSignedIn = true } }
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

/// QA-175: the app's external game library and import, with the signed-in viewer's api/external-game bridge.
@MainActor private struct PlayerGameImport: View {
    let session: AppSession
    @Environment(\.cheinLang) private var lang
    @State private var store = ExternalGameStore()

    var body: some View {
        ScrollView {
            ExternalGameLibrarySection(store: store, session: ExternalGameSessionRead.bridge(session))
                .padding(.horizontal, CYSpacing.pageHorizontal)
        }
        .navigationTitle(Text(verbatim: lang == .zh ? "导入游戏" : "Import game"))
        .navigationBarTitleDisplayMode(.inline)
        .accessibilityIdentifier("publish.gameImport")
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

/// MP xmas/index.js: the hunt is the bundled catalogue ("不发请求"); a route's topic is read when it opens.
@MainActor private struct PlayerChristmasRoutes: View {
    let session: AppSession

    var body: some View {
        XmasHuntHomeView(account: session.account.map { String($0.id) } ?? "",
            topicDestination: { AnyView(SessionTopicDetailView(id: $0, session: session)) })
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
        .cyFullScreenCover(isPresented: $scanning, onDismiss: openScannedPage) {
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
        // links-native-1224: a scanned code asks the one link table first; a native page opens through the inbox
        // notification taps use (the shell takes it, the same page is not stacked twice), not the entry sheet.
        if let request = NativeSessionLinkPage.request(intent) {
            QuestAppIntentInbox.shared.post(request)
            return
        }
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

    /// The language on screen now, for a window outside the app's root view.
    static var currentLang: CheinLang { lang(UserDefaults.standard.string(forKey: AppLanguage.storageKey) ?? "") }

    static func lang(_ stored: String) -> CheinLang {
        if stored == AppLanguage.english.rawValue { return .en }
        if stored == AppLanguage.simplifiedChinese.rawValue { return .zh }
        return Locale.preferredLanguages.first?.hasPrefix("zh") == false ? .en : .zh
    }
}
