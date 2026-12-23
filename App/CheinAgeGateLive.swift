import CheinApp
import CheinDesign
import CheinRoute
import SwiftUI
import UIKit

/// Resolves Core `AgePolicy` for the storefront market and installs it for the CheinUI pages (`CheinAgeGate.current`).
///
/// Teen access stays off (phase 1): `AgePolicy(market:)` has no user-settable input. Turning it on is a reviewed
/// deployment configuration or server flag change (`AgePolicy(market:teenAccessEnabled:source:)`), not this file.
@MainActor enum CheinAgeGateLive {
    /// Called at launch and whenever the live session is registered (the storefront market can follow the account).
    static func install(market: RegionalMarket? = RegionalLaunchConfiguration.storefrontMarket) {
        var current = market.map { gate(AgePolicy(market: $0)) } ?? .adultsOnly
        if CheinAgeRangeLive.access(market: market) == .closed { current.viewerBand = .unknown }
        CheinAgeGate.current = current
    }

    static func gate(_ policy: AgePolicy) -> CheinAgeGate {
        var allowed: [CheinAgeBand: Set<CheinAgeFeature>] = [:]
        for band in AgeBand.allCases {
            guard let uiBand = CheinAgeBand(rawValue: band.rawValue) else { continue }
            allowed[uiBand] = Set(AgeGatedFeature.allCases.compactMap { feature in
                policy.featureAllowed(feature, for: band) ? CheinAgeFeature(rawValue: feature.rawValue) : nil
            })
        }
        return CheinAgeGate(
            market: policy.market.rawValue,
            minimumAge: policy.minimumAge,
            teenAccessEnabled: policy.teenAccessEnabled,
            guardianFlowOpen: policy.guardianFlowOpen,
            declaredAgeGates: policy.declaredAgeGates,
            allowed: allowed,
            // With teen access off the sign-in gate admits adults only. With it on, the band comes from the account
            // (`age_band`); until that read exists the player is unknown, which is treated as a minor.
            viewerBand: policy.teenAccessEnabled ? .unknown : .adult
        )
    }
}

/// The system's age range at the start of the app, US storefront only. The decision is Core `SystemAgeCheck`; the system
/// call is `CheinAgeRangeBridge`. The answer lives in this process and nowhere else.
@MainActor enum CheinAgeRangeLive {
    private static var privacySettled = false
    private static var started = false
    private static var asking = false
    private static var askedAgain = false
    private static var eligibility = SystemAgeEligibility.unavailable
    private static var reply: SystemAgeReply?

    static func access(market: RegionalMarket? = RegionalLaunchConfiguration.storefrontMarket) -> AgeAccess {
        SystemAgeCheck.access(market: market, eligibility: eligibility, reply: reply)
    }

    /// The first page is on screen and the first-start privacy page needs no answer (any more).
    static func start() {
        privacySettled = true
        begin()
    }

    /// The market can follow the account (`UserMarketMemory`): a session that becomes US asks now, one that leaves the US
    /// goes back to the app's own question.
    static func marketMayHaveChanged() {
        if reply != nil { install() }
        begin()
    }

    /// Once per app start; test launches never ask.
    private static func begin() {
        guard privacySettled, !started, SystemAgeCheck.runs(in: RegionalLaunchConfiguration.storefrontMarket),
              !UsageConsentEnvironment.isFixture else { return }
        started = true
        Task {
            await ColdStartAfterFirstFrame.waitUntilOpen()
            switch await CheinAgeRangeBridge.eligibility() {
            case .applies: eligibility = .applies
            case .doesNotApply: eligibility = .doesNotApply
            case .unavailable: eligibility = .unavailable
            }
            await ask()
        }
    }

    private static func ask() async {
        guard !asking else { return }
        asking = true
        defer { asking = false }
        guard SystemAgeCheck.asks(market: RegionalLaunchConfiguration.storefrontMarket, eligibility: eligibility) else { return }
        await CheinAgeRangeBridge.waitUntilPresentable()
        // The market can follow the account while the app waits.
        guard let market = RegionalLaunchConfiguration.storefrontMarket,
              SystemAgeCheck.asks(market: market, eligibility: eligibility) else { return }
        let answer: SystemAgeReply
        switch await CheinAgeRangeBridge.request(gates: AgePolicy(market: market).declaredAgeGates) {
        case .range(let lower, let upper): answer = .range(lower: lower, upper: upper)
        case .declined: answer = .declined
        case .unavailable: answer = .unavailable
        }
        reply = SystemAgeCheck.latest(answer, after: reply)
        install()
    }

    /// The button on the closed page. Declined again, or an error, changes the page's line, so the tap has a result.
    private static func askAgain() async {
        guard !asking else { return }
        await ask()
        askedAgain = true
        install()
    }

    private static func install() {
        let now = access()
        let shared: CheinAgeRangeReply? = switch reply {
        case .range(let lower, let upper): .range(lower: lower, upper: upper)
        case .declined: .declined
        case .unavailable, nil: nil
        }
        var checkAgain: (@MainActor () -> Void)?
        if now == .closed, SystemAgeCheck.canAskAgain(reply) { checkAgain = { Task { await askAgain() } } }
        CheinAgeSession.shared.install(
            signIn: .init(unanswered: step(now, confirmed: false, declined: false),
                          confirmed: step(now, confirmed: true, declined: false),
                          declined: step(now, confirmed: false, declined: true)),
            reply: shared,
            askedAgain: askedAgain && now == .closed,
            checkAgain: checkAgain
        )
        CheinAgeSession.shared.showClosed = { AgeClosedWindow.show() }
        AgeSessionGate.shared.onRefused { Task { @MainActor in AgeClosedWindow.show() } }
        AgeSessionGate.shared.set(closed: now == .closed)
        if now != .closed { AgeClosedWindow.hide() }
        CheinAgeGateLive.install()
    }

    private static func step(_ access: AgeAccess, confirmed: Bool, declined: Bool) -> CheinAgeSession.Step {
        switch SystemAgeCheck.signInStep(access, confirmedEarlier: confirmed, declinedEarlier: declined) {
        case .ask: .ask
        case .proceed: .proceed
        case .blocked: .blocked
        }
    }
}

/// The closed page in its own window, so it opens over any page or sheet and only once. While it is up it is the key
/// window, so the system's sheet for 重新确认 opens on it.
@MainActor private enum AgeClosedWindow {
    private static var window: UIWindow?
    private static weak var previous: UIWindow?

    static func show() {
        guard window == nil, AgeSessionGate.shared.closed,
              let scene = UIApplication.shared.connectedScenes.compactMap({ $0 as? UIWindowScene })
                .first(where: { $0.activationState == .foregroundActive }) else { return }
        let page = CheinAgeDeclinedPage(signedIn: CheinDataLiveRegistry.isSignedIn, onBack: { hide() })
            .environment(\.cheinLang, CheinNativeUI.currentLang)
        let controller = UIHostingController(rootView: page)
        controller.overrideUserInterfaceStyle = .dark
        controller.view.backgroundColor = .black
        controller.view.accessibilityViewIsModal = true
        let next = UIWindow(windowScene: scene)
        next.rootViewController = controller
        next.windowLevel = .alert + 1
        previous = scene.keyWindow
        next.makeKeyAndVisible()
        window = next
    }

    static func hide() {
        guard let shown = window else { return }
        shown.isHidden = true
        shown.rootViewController = nil
        window = nil
        previous?.makeKey()
    }
}
