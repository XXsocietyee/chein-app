import Combine
import Foundation

/// Age bands as the pages see them. Raw values match Core `AgeBand` and the backend `age_band`.
public enum CheinAgeBand: String, CaseIterable, Sendable, Hashable {
    case unknown = "UNKNOWN"
    case underMinimum = "UNDER_MINIMUM"
    case teenEarly = "TEEN_EARLY"
    case teenLate = "TEEN_LATE"
    case adult = "ADULT"

    public var isMinor: Bool { self != .adult }
}

/// Features gated by age band. Raw values match Core `AgeGatedFeature` and the backend.
public enum CheinAgeFeature: String, CaseIterable, Sendable, Hashable {
    case clubJoin = "CLUB_JOIN"
    case eventRegistration = "EVENT_REGISTRATION"
    case directMessagesWithNonConnections = "DM_NON_CONNECTION"
    case publicLocationVisibility = "PUBLIC_LOCATION"
    case paidOrders = "PAID_ORDER"
    case merchantSide = "MERCHANT_SIDE"
    case studioPublishing = "STUDIO_PUBLISH"
}

/// The resolved per-market age policy, as data. CheinUI has no Core types: the app resolves Core `AgePolicy` for the
/// storefront market and installs the result here at launch (`App/CheinAgeGateLive.swift`). The logic lives in Core.
///
/// Without an install (previews, CheinHost, unit tests) this is `adultsOnly`: phase 1, 18+ only — the shipped behaviour.
public struct CheinAgeGate: Sendable, Equatable {
    /// "CN" / "US", or nil when the storefront market is not known.
    public var market: String?
    /// Youngest age that may sign up (18 while teen access is off).
    public var minimumAge: Int
    public var teenAccessEnabled: Bool
    /// In-app guardian flow (CN + teen access only).
    public var guardianFlowOpen: Bool
    /// Declared Age Range gates to request (US [13, 16, 18], CN [18]).
    public var declaredAgeGates: [Int]
    /// Features each band may open. Conditions (guardian consent, family-flagged events…) are enforced by the
    /// feature's own flow and by the server.
    public var allowed: [CheinAgeBand: Set<CheinAgeFeature>]
    /// The signed-in player's band. With teen access off only adults pass the sign-in gate, so this is `.adult`, or
    /// `.unknown` while the system's age range closes this app start.
    public var viewerBand: CheinAgeBand

    public init(market: String?, minimumAge: Int, teenAccessEnabled: Bool, guardianFlowOpen: Bool,
                declaredAgeGates: [Int], allowed: [CheinAgeBand: Set<CheinAgeFeature>], viewerBand: CheinAgeBand) {
        self.market = market
        self.minimumAge = minimumAge
        self.teenAccessEnabled = teenAccessEnabled
        self.guardianFlowOpen = guardianFlowOpen
        self.declaredAgeGates = declaredAgeGates
        self.allowed = allowed
        self.viewerBand = viewerBand
    }

    /// Phase 1: 18+ only, adults get every feature.
    public static let adultsOnly = CheinAgeGate(
        market: nil, minimumAge: 18, teenAccessEnabled: false, guardianFlowOpen: false,
        declaredAgeGates: [18], allowed: [.adult: Set(CheinAgeFeature.allCases)], viewerBand: .adult
    )

    /// Installed by the app; read from views and routing helpers.
    nonisolated(unsafe) public static var current: CheinAgeGate = .adultsOnly

    public func featureAllowed(_ feature: CheinAgeFeature, for band: CheinAgeBand) -> Bool {
        allowed[band]?.contains(feature) ?? false
    }

    /// The same check for a tap: when the feature is closed, the app shows its closed page.
    @MainActor public static func enter(_ feature: CheinAgeFeature) -> Bool {
        if featureAllowed(feature) { return true }
        CheinAgeSession.shared.showClosed?()
        return false
    }

    /// Entry-point check for the signed-in player. A no-op (always true) for adults.
    public static func featureAllowed(_ feature: CheinAgeFeature) -> Bool {
        current.featureAllowed(feature, for: current.viewerBand)
    }
}

/// What the system's age range means for this app start. The app resolves it with Core `SystemAgeCheck` and installs the
/// result (`App/CheinAgeGateLive.swift`). Memory only: a new start begins with the app's own question again.
@MainActor public final class CheinAgeSession: ObservableObject {
    public enum Step: Sendable, Equatable { case ask, proceed, blocked }

    /// The step before sign-in for each answer the app's own question may have stored on this phone.
    public struct SignIn: Sendable, Equatable {
        public var unanswered: Step
        public var confirmed: Step
        public var declined: Step

        public init(unanswered: Step, confirmed: Step, declined: Step) {
            self.unanswered = unanswered
            self.confirmed = confirmed
            self.declined = declined
        }

        /// Without an answer from the system.
        public static let ownQuestion = SignIn(unanswered: .ask, confirmed: .proceed, declined: .blocked)

        public func step(confirmed isConfirmed: Bool, declined isDeclined: Bool) -> Step {
            isDeclined ? declined : isConfirmed ? confirmed : unanswered
        }
    }

    public static let shared = CheinAgeSession()

    @Published public private(set) var signIn = SignIn.ownQuestion
    /// Asks the system again. Nil when there is nothing to ask again.
    @Published public private(set) var checkAgain: (@MainActor () -> Void)?
    /// The person asked the system again in this app start and the session is still closed.
    @Published public private(set) var askedAgain = false
    /// The system's answer in this app start; nil when it was not asked or gave an error.
    public private(set) var reply: CheinAgeRangeReply?

    /// The person did not share a range, so nothing is known about the age.
    public var notShared: Bool { reply == .declined }

    /// Shows the closed page over the current one. Set by the app.
    public var showClosed: (@MainActor () -> Void)?

    /// Sign-in is closed whatever was answered on this phone before.
    public var closed: Bool { signIn.confirmed == .blocked }

    public init() {}

    public func install(signIn: SignIn, reply: CheinAgeRangeReply?, askedAgain: Bool = false, checkAgain: (@MainActor () -> Void)?) {
        self.reply = reply == .unavailable ? nil : reply
        self.askedAgain = askedAgain
        self.checkAgain = checkAgain
        if signIn != self.signIn { self.signIn = signIn }
    }
}
