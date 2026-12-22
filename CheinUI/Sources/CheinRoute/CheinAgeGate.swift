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
    /// The signed-in player's band. With teen access off only adults pass the sign-in gate, so this is `.adult`.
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

    /// Entry-point check for the signed-in player. A no-op (always true) for adults.
    public static func featureAllowed(_ feature: CheinAgeFeature) -> Bool {
        current.featureAllowed(feature, for: current.viewerBand)
    }
}
