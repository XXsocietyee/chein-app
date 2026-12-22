import SwiftUI
import CoreLocation
#if canImport(QuestifyCore)
import QuestifyCore
#endif

/// Signed-out 我的, and the hand-off that lets a first open land on 首页.
/// The live mini-program has no welcome wall: a cold start opens the home page, and the privacy gate
/// covers it when consent is missing. 我的, while signed out, is the empty state
/// `登录后查看我的主页` with 登录. That button shows the privacy gate first, then the sign-in sheet.
struct WelcomeView: View {
    @EnvironmentObject private var session: AppSession
    var onBrowse: (() -> Void)? = nil
    /// A caller that already chose sign-in opens the same player sheet once.
    var opensSignIn = false
    @State private var openedSignIn = false
    /// Launch is player-first (owner decision): the merchant choice is hidden here. Merchants still reach their
    /// flow through Settings / the Me tab; flip to `true` to restore the second role button.
    static let showsMerchantChoice = false
    private enum Destination: Identifiable {
        case login(RegistrationIntent)
        var id: String {
            switch self {
            case .login(let intent): return "login-" + intent.rawValue
            }
        }
        var registration: RegistrationIntent {
            switch self {
            case .login(let intent): return intent
            }
        }
    }
    @State private var destination: Destination?
    /// mp-nav r3: MP 设置 = navigateTo pages/shezhi/shezhi, a page: pushed on this stack (system back, no 完成).
    @State private var showsSettings = false
    /// Set once the player has entered as a guest, so a later cold launch opens the tabs.
    @AppStorage("onboarding.completed.v1") private var onboardingCompleted = false
    /// 我的 登录 always shows the privacy gate first, including when consent is already stored.
    @State private var showsMineConsent = false

    private var consentPolicy: UsageConsentPolicy { UsageConsentEnvironment.policy }

    var body: some View {
        NavigationStack {
            Group {
                if onBrowse == nil {
                    signedOutMine.cyRootHeader(.mine)
                } else {
                    Color.clear
                        .navigationBarTitleDisplayMode(.inline)
                        .accessibilityIdentifier("welcome.handoff")
                }
            }
            .modifier(WelcomeRootTitle(isTabRoot: onBrowse == nil))
            .toolbar {
                if onBrowse == nil {
                    ToolbarItem(placement: .topBarTrailing) { moreMenu }
                }
            }
            .navigationDestination(isPresented: $showsSettings) {
                SettingsView(isPushed: true).themeDomain(.player).cyPushedChrome()
            }
            .cySheet(item: $destination) { destination in
                LoginView(intent: destination.registration)
            }
            .cySheet(isPresented: $showsMineConsent) {
                UsageConsentGateView(
                    market: session.operationalMarket,
                    includesLocation: false,
                    onAgree: agreeMineConsent,
                    onDecline: declineMineConsent
                )
                .presentationDetents([.large])
                .presentationDragIndicator(.hidden)
            }
        }
        .themeDomain(.player)
        .onAppear(perform: handOffLaunch)
    }

    /// pages/member/index/index.wxml: signed out, 我的 is `cy-empty` title 登录后查看我的主页, cta 登录.
    private var signedOutMine: some View {
        ContentUnavailableView {
            Label("fixr9.ap.mine.signedOutTitle", systemImage: "person.crop.circle.badge.questionmark")
        } description: {
            if let key = WelcomeSessionPresentation.upgradeNoticeKey(errorKey: session.errorKey, accountID: session.account?.id) {
                Text(LocalizedStringKey(key))
                    .accessibilityIdentifier("welcome.upgradeRequired")
            }
        } actions: { CYStateActions {
            Button(action: { showsMineConsent = true }) { Text("fixr9.ap.mine.signIn") }
                .buttonStyle(.cy(.primary, fullWidth: false))
                .accessibilityIdentifier("welcome.player")
        } }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .cyDomainPageBackground()
    }

    /// Language, saved drafts and settings live in one toolbar menu.
    private var moreMenu: some View {
        Menu {
            NavigationLink { OwnerDraftGuestView() } label: { Label("ownerDraft.title", systemImage: "doc.on.doc") }
                .accessibilityIdentifier("ownerDraft.guestEntry")
            Button("settings.title", systemImage: "gearshape") { showsSettings = true }
                .accessibilityIdentifier("welcome.settings")
            LanguageSwitcher(showsMenuTitle: true)
        } label: {
            Image(systemName: "ellipsis.circle").accessibilityLabel(Text("settings.title"))
        }
        .accessibilityIdentifier("welcome.more")
    }

    /// First open does not stay on a welcome wall. Sign-in requested by a caller still opens the sheet.
    private func handOffLaunch() {
        guard onBrowse != nil else { return }
        if opensSignIn, !openedSignIn {
            openedSignIn = true
            destination = .login(.player)
            return
        }
        onboardingCompleted = true
        onBrowse?()
    }

    private func agreeMineConsent() {
        try? consentPolicy.agree(agreementChecked: true)
        showsMineConsent = false
        destination = .login(.player)
    }

    private func declineMineConsent() {
        consentPolicy.decline()
        showsMineConsent = false
    }
}

#Preview("English") { WelcomeView(onBrowse: {}).environmentObject(AppSession()).environment(\.locale, Locale(identifier: "en")) }
#Preview("简体中文 · Large type") {
    WelcomeView(onBrowse: {}).environmentObject(AppSession()).environment(\.locale, Locale(identifier: "zh-Hans"))
        .environment(\.dynamicTypeSize, .accessibility3)
}
#Preview("Dark") { WelcomeView(onBrowse: {}).environmentObject(AppSession()).preferredColorScheme(.dark) }

/// The signed-out 我的 tab root takes the shared large root title; the launch welcome keeps an inline bar.
private struct WelcomeRootTitle: ViewModifier {
    let isTabRoot: Bool
    func body(content: Content) -> some View {
        if isTabRoot {
            content.cyRootHeader(.mine)
        } else {
            content.navigationBarTitleDisplayMode(.inline)
        }
    }
}

/// G2-launch (MP guest-browse rule): the MP opens straight on 首页 for a guest and asks for sign-in only on a write.
/// The welcome screen is the first-run onboarding only. Once the player chose 先逛一逛 or 创建账号
/// (`onboarding.completed.v1`), a later cold launch without an account (signed out, a restoration that failed
/// offline) opens the tabs as a guest instead of the welcome wall. The launch consent gate is separate and unchanged.
enum WelcomeGuestLaunch {
    static let completedKey = "onboarding.completed.v1"

    /// True when a cold launch should start browsing as a guest. UI-test launches (`--uitesting…` arguments) keep the
    /// welcome screen so their flows stay deterministic.
    static func startsAsGuest(defaults: UserDefaults = .standard,
                              arguments: [String] = ProcessInfo.processInfo.arguments) -> Bool {
        #if DEBUG
        if arguments.contains(where: { $0.hasPrefix("--uitesting") }) { return false }
        #endif
        return defaults.bool(forKey: completedKey)
    }
}

// MARK: - First-launch onboarding (cloud-1205, lane `onboarding`)

/// The designed five-step onboarding (`OnboardingFlow`, App/DesignSystem/CYOnboarding.swift), shown once in front of
/// `WelcomeView` on a first launch. Skip and the last step both end where the welcome screen leads: 创建账号 opens
/// the same sign-in sheet, 先逛一逛 starts guest browsing, Skip shows the welcome screen itself.
enum FirstLaunchOnboarding {
    /// The live mini-program has no first-open pager. `false` keeps that pager off and hides the replay row.
    static let isEnabled = false

    /// Set when the player skips or finishes. Never cleared by the app.
    static let seenKey = "onboarding.flow.seen.v1"

    /// DEBUG: launch with this argument to see the flow again. It clears `seenKey` and the returning-guest flag
    /// (`WelcomeGuestLaunch.completedKey`), so a signed-out launch starts from the first run.
    static let resetArgument = "--reset-onboarding"
    /// DEBUG: UI-test launches (`--uitesting…`) skip the flow so existing tests still open on the welcome screen.
    /// A test that wants the flow adds this argument.
    static let uiTestArgument = "--uitesting-onboarding"

    static func shouldPresent(enabled: Bool = isEnabled, defaults: UserDefaults = .standard,
                              arguments: [String] = ProcessInfo.processInfo.arguments) -> Bool {
        guard enabled else { return false }
        #if DEBUG
        if arguments.contains(where: { $0.hasPrefix("--uitesting") }), !arguments.contains(uiTestArgument) { return false }
        #endif
        return !defaults.bool(forKey: seenKey)
    }

    static func markSeen(defaults: UserDefaults = .standard) { defaults.set(true, forKey: seenKey) }

    /// Does nothing outside DEBUG.
    static func resetIfRequested(defaults: UserDefaults = .standard,
                                 arguments: [String] = ProcessInfo.processInfo.arguments) {
        #if DEBUG
        guard arguments.contains(resetArgument) else { return }
        defaults.removeObject(forKey: seenKey)
        defaults.removeObject(forKey: WelcomeGuestLaunch.completedKey)
        #endif
    }
}

/// Hosts the flow for the first launch (root) and for the replay row in Settings › About.
struct FirstLaunchOnboardingHost: View {
    enum Outcome: Equatable { case register, guest, skip }
    /// Replay never writes a flag and ends with Done.
    var replay = false
    let onFinish: (Outcome) -> Void
    @AppStorage(FirstLaunchOnboarding.seenKey) private var seen = false
    /// The same flag `WelcomeView` sets on 创建账号 and 先逛一逛 (a later signed-out launch opens the tabs).
    @AppStorage(WelcomeGuestLaunch.completedKey) private var welcomeCompleted = false
    @QuestifyReduceMotion private var reduceMotion

    var body: some View {
        OnboardingFlow(replay: replay, finalContent: AnyView(FirstLaunchPermissionList()),
                       onSkip: { finish(.skip) }, onRegister: { finish(.register) }, onGuest: { finish(.guest) })
            .cyScreenStyle()
    }

    private func finish(_ outcome: Outcome) {
        if !replay {
            seen = true
            if outcome != .skip { welcomeCompleted = true }
        }
        // The scene hands over with one cross-fade (no travel, so it is the same under Reduce Motion).
        CYMotion.animate(.smooth, reduceMotion: reduceMotion) { onFinish(outcome) }
    }
}

/// Last onboarding step: location, notifications and camera, each with its reason and its own control.
/// Nothing is requested until the player presses a row's Allow, and the reason is on that row.
struct FirstLaunchPermissionList: View {
    @StateObject private var model = FirstLaunchPermissionModel()
    @Environment(\.locale) private var locale
    @Environment(\.openURL) private var openURL
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        VStack(spacing: CYSpacing.sm) {
            OnboardingPermissionRow(glyph: glyph(.location), titleKey: "onboarding.permissions.location",
                                    reasonKey: "onboarding.permissions.location.reason", state: model.location,
                                    identifier: "onboarding.permissions.location") {
                if model.location == .off { CYPermissionPrimer.openSettings(using: openURL) } else { model.allowLocation() }
            }
            OnboardingPermissionRow(glyph: glyph(.notification), titleKey: "onboarding.permissions.notifications",
                                    reasonKey: "onboarding.permissions.notifications.reason", state: model.notification,
                                    identifier: "onboarding.permissions.notifications") {
                if model.notification == .off { CYPermissionPrimer.openSettings(using: openURL) } else { model.allowNotifications() }
            }
            // Camera is asked by the first stamp photo or scan, behind the app's existing camera primer.
            OnboardingPermissionRow(glyph: glyph(.camera), titleKey: "onboarding.permissions.camera",
                                    reasonKey: "onboarding.permissions.camera.reason", state: .whenNeeded,
                                    identifier: "onboarding.permissions.camera")
        }
        .accessibilityIdentifier("onboarding.permissions")
        .task { await model.refresh() }
        .onChange(of: scenePhase) { _, phase in
            // Back from the Settings app: read the answer again.
            if phase == .active { Task { await model.refresh() } }
        }
    }

    /// The glyphs of the app's own permission primers (`CYPermissionPrimerContent`).
    private func glyph(_ kind: CYPermissionPromptKind) -> String {
        CYPermissionPrimerContent.content(for: kind, denied: false, locale: locale).glyph
    }
}

/// Reads the OS status and asks only from a row's own button. Location is When-In-Use only; no fix is read here.
@MainActor final class FirstLaunchPermissionModel: NSObject, ObservableObject, @preconcurrency CLLocationManagerDelegate {
    @Published private(set) var location: OnboardingPermissionState = .unknown
    @Published private(set) var notification: OnboardingPermissionState = .unknown
    private var manager: CLLocationManager?
    private var requestingNotifications = false

    override init() { super.init() }

    func refresh() async {
        if let snapshot = try? await RoamSystemLocationSettingsProvider().readStatus() {
            location = Self.state(snapshot)
        }
        if let snapshot = try? await NativeNotificationPermissionAdapter().read() {
            notification = Self.state(snapshot.authorization)
        }
    }

    func allowLocation() {
        guard location == .notAsked, manager == nil else { return }
        Task { [weak self] in
            guard await UsageConsentLocationGate.ensure(), let self, self.location == .notAsked, self.manager == nil else { return }
            // The reason is on the row, so the roam primer does not repeat it before the same system prompt.
            CYPermissionSystemPrompt.notePrimed(.location)
            let manager = CLLocationManager()
            self.manager = manager
            manager.delegate = self
            manager.requestWhenInUseAuthorization()
        }
    }

    func allowNotifications() {
        guard notification == .notAsked, !requestingNotifications else { return }
        requestingNotifications = true
        CYPermissionSystemPrompt.notePrimed(.notification)
        Task { [weak self] in
            guard let self else { return }
            try? await NativeNotificationPermissionAdapter().requestFromUserAction()
            self.requestingNotifications = false
            await self.refresh()
        }
    }

    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        guard self.manager === manager else { return }
        let status = manager.authorizationStatus
        // Setting the delegate reports the undecided status once; keep waiting for the player's answer.
        guard status != .notDetermined else { return }
        location = Self.state(RoamLocationSettingsSnapshot(
            authorization: RoamSystemLocationSettingsProvider.map(status), servicesEnabled: true))
        manager.delegate = nil
        self.manager = nil
    }

    nonisolated static func state(_ snapshot: RoamLocationSettingsSnapshot) -> OnboardingPermissionState {
        guard snapshot.servicesEnabled else { return .off }
        switch snapshot.authorization {
        case .notDetermined: return .notAsked
        case .whenInUse, .always: return .allowed
        case .denied, .restricted: return .off
        default: return .unknown
        }
    }

    nonisolated static func state(_ authorization: NativeNotificationPermissionAuthorization) -> OnboardingPermissionState {
        switch authorization {
        case .notDetermined: return .notAsked
        case .authorized, .provisional, .ephemeral: return .allowed
        case .denied: return .off
        case .unknown: return .unknown
        }
    }
}
