import Foundation

// Per-market age policy (owner decision 2026-12-22). Configured per `RegionalMarket` and gated by age band and
// feature, never one global switch.
//
// Phase 1 (launch): 18+ only in both markets — `teenAccessEnabled == false`, exactly as shipped.
// Phase 2: teen access (CN 14–17 with a guardian, US 13–17), behind `teenAccessEnabled`, which only a reviewed
// deployment configuration or a server flag may turn on (`AgePolicyTeenAccessSource`), never user input.
//
// Storage: only the age band and the date of the 18th birthday (`AgeRecord`) leave the device; the full birth date
// is never sent to or kept by the server. Backend mirror: chengyin `age_band` / `adult_from` + `AgeGatePolicy`.
// Docs: handoff/AGE-POLICY.md.

/// Age bands. Raw values are the wire values shared with the backend (`age_band`).
public enum AgeBand: String, CaseIterable, Hashable, Sendable, Codable {
    /// No date of birth / declined to share. Treated as a minor (owner rule #11): never adult, strictest gates.
    case unknown = "UNKNOWN"
    /// Below the market's youngest teen band (CN < 14, US < 13). Always blocked.
    case underMinimum = "UNDER_MINIMUM"
    /// CN 14–15, US 13–15.
    case teenEarly = "TEEN_EARLY"
    /// 16–17 in both markets.
    case teenLate = "TEEN_LATE"
    /// 18 and over.
    case adult = "ADULT"

    public var isMinor: Bool { self != .adult }
    public var isTeen: Bool { self == .teenEarly || self == .teenLate }
}

/// Features with per-band gates. Raw values are shared with the backend (`AgeGatedFeature`).
public enum AgeGatedFeature: String, CaseIterable, Hashable, Sendable, Codable {
    case clubJoin = "CLUB_JOIN"
    case eventRegistration = "EVENT_REGISTRATION"
    case directMessagesWithNonConnections = "DM_NON_CONNECTION"
    case publicLocationVisibility = "PUBLIC_LOCATION"
    case paidOrders = "PAID_ORDER"
    case merchantSide = "MERCHANT_SIDE"
    case studioPublishing = "STUDIO_PUBLISH"
}

/// What a feature's own flow must still enforce before an allowed minor goes ahead.
public enum AgeGateRequirement: String, CaseIterable, Hashable, Sendable, Codable {
    /// An active in-app guardian authorisation (CN guardian flow).
    case guardianConsent = "GUARDIAN_CONSENT"
    /// The guardian registers together with the teen (CN events).
    case guardianCoRegistration = "GUARDIAN_CO_REGISTRATION"
    /// Only events the organiser flagged family-friendly.
    case familyFlaggedEventOnly = "FAMILY_FLAGGED_EVENT"
    /// The store's parental consent (US: Ask to Buy / PermissionKit significant-change consent).
    case storeParentalConsent = "STORE_PARENTAL_CONSENT"
}

public enum AgeGateDecision: Hashable, Sendable {
    case allowed
    case allowedWith(Set<AgeGateRequirement>)
    case denied

    public var isAllowed: Bool { self != .denied }
}

/// Who may turn teen access on. There is deliberately no case for anything the player types or toggles.
public enum AgePolicyTeenAccessSource: Hashable, Sendable {
    /// Reviewed deployment configuration (build metadata reviewed in a PR).
    case reviewedDeploymentConfiguration
    /// A server-side flag read from the TEST/production backend config.
    case serverFlag
}

/// CN minor-mode time policy (CAC 2024 《移动互联网未成年人模式建设指南》). All values guardian-overridable.
public struct MinorTimePolicy: Hashable, Sendable {
    public var dailyLimitMinutes: Int
    public var breakReminderMinutes: Int
    /// Local hour the quiet period starts (inclusive) and ends (exclusive); wraps midnight.
    public var quietHoursStart: Int
    public var quietHoursEnd: Int
    public var guardianOverridable: Bool

    public init(dailyLimitMinutes: Int, breakReminderMinutes: Int = 30,
                quietHoursStart: Int = 22, quietHoursEnd: Int = 6, guardianOverridable: Bool = true) {
        self.dailyLimitMinutes = dailyLimitMinutes
        self.breakReminderMinutes = breakReminderMinutes
        self.quietHoursStart = quietHoursStart
        self.quietHoursEnd = quietHoursEnd
        self.guardianOverridable = guardianOverridable
    }

    public func isQuiet(hour: Int) -> Bool {
        quietHoursStart > quietHoursEnd
            ? hour >= quietHoursStart || hour < quietHoursEnd
            : hour >= quietHoursStart && hour < quietHoursEnd
    }
}

/// The only age data that is stored or sent: the band and the date of the 18th birthday.
public struct AgeRecord: Hashable, Sendable, Codable {
    public var band: AgeBand
    /// Start of the day the person turns 18 (`adult_from`). Nil when the age is unknown.
    public var adultFrom: Date?

    public init(band: AgeBand, adultFrom: Date?) {
        self.band = band
        self.adultFrom = adultFrom
    }

    public static let unknown = AgeRecord(band: .unknown, adultFrom: nil)
}

public struct AgePolicy: Hashable, Sendable {
    public static let adultAge = 18
    public static let lateTeenAge = 16

    public let market: RegionalMarket
    public let teenAccessEnabled: Bool

    /// Phase 1 default: teen access off.
    public init(market: RegionalMarket) {
        self.market = market
        self.teenAccessEnabled = false
    }

    /// Phase 2 switch. Only a reviewed deployment configuration or a server flag may pass `true`.
    public init(market: RegionalMarket, teenAccessEnabled: Bool, source: AgePolicyTeenAccessSource) {
        self.market = market
        self.teenAccessEnabled = teenAccessEnabled
    }

    /// The youngest teen band's lower bound in this market (CN 14, US 13).
    public var teenMinimumAge: Int { market == .china ? 14 : 13 }

    /// The youngest age that may sign up: 18 while teen access is off.
    public var minimumAge: Int { teenAccessEnabled ? teenMinimumAge : Self.adultAge }

    /// Lower bounds of each band, ascending (CN [14, 16, 18], US [13, 16, 18]). Matches Texas SB 2420's categories
    /// for the US (under 13, 13–15, 16–17, 18+) and the Declared Age Range gates.
    public var bandLowerBounds: [Int] { [teenMinimumAge, Self.lateTeenAge, Self.adultAge] }

    /// Declared Age Range gates to request: US asks [13, 16, 18]; CN (birth-date path) [18].
    public var declaredAgeGates: [Int] { market == .unitedStates ? bandLowerBounds : [Self.adultAge] }

    /// In-app guardian authorisation flow: CN only, and only with teen access on. US uses the store's parental consent.
    public var guardianFlowOpen: Bool { teenAccessEnabled && market == .china }

    public func band(age: Int?) -> AgeBand {
        guard let age, age >= 0 else { return .unknown }
        if age >= Self.adultAge { return .adult }
        if age >= Self.lateTeenAge { return .teenLate }
        if age >= teenMinimumAge { return .teenEarly }
        return .underMinimum
    }

    /// Band on `date` from a stored `adult_from` (the 18th birthday); every band boundary is a whole number of years
    /// before it. Nil → unknown.
    public func band(adultFrom: Date?, on date: Date = Date(), calendar: Calendar = Self.calendar) -> AgeBand {
        guard let adultFrom else { return .unknown }
        let today = calendar.startOfDay(for: date)
        if today >= adultFrom { return .adult }
        guard let late = calendar.date(byAdding: .year, value: Self.lateTeenAge - Self.adultAge, to: adultFrom),
              let early = calendar.date(byAdding: .year, value: teenMinimumAge - Self.adultAge, to: adultFrom) else { return .unknown }
        if today >= late { return .teenLate }
        if today >= early { return .teenEarly }
        return .underMinimum
    }

    /// Whether a band may hold an account at all.
    public func admits(_ band: AgeBand) -> Bool {
        switch band {
        case .adult: return true
        case .teenEarly, .teenLate: return teenAccessEnabled
        case .unknown, .underMinimum: return false
        }
    }

    /// Per-band feature gate. Adults are always allowed; with teen access off every minor band is denied.
    public func decision(_ feature: AgeGatedFeature, for band: AgeBand) -> AgeGateDecision {
        if band == .adult { return .allowed }
        guard teenAccessEnabled, band.isTeen else { return .denied }
        switch feature {
        case .clubJoin:
            return market == .china ? .allowedWith([.guardianConsent]) : .allowed
        case .eventRegistration:
            return market == .china
                ? .allowedWith([.familyFlaggedEventOnly, .guardianCoRegistration])
                : .allowedWith([.familyFlaggedEventOnly])
        case .paidOrders:
            return market == .china ? .allowedWith([.guardianConsent]) : .allowedWith([.storeParentalConsent])
        case .directMessagesWithNonConnections, .publicLocationVisibility, .merchantSide, .studioPublishing:
            return .denied
        }
    }

    public func featureAllowed(_ feature: AgeGatedFeature, for band: AgeBand) -> Bool {
        decision(feature, for: band).isAllowed
    }

    /// CN minor time policy; nil for adults and for the US market.
    public func timePolicy(for band: AgeBand) -> MinorTimePolicy? {
        guard market == .china, band.isMinor else { return nil }
        // Unknown / under-minimum get the strictest limit.
        return MinorTimePolicy(dailyLimitMinutes: band == .teenLate ? 120 : 60)
    }

    /// The record to store for a birth date entered on device. The birth date itself is not kept.
    /// A 29 February birthday turns 18 on 1 March in a common year (never earlier than the real 18th birthday).
    public func record(birthDate: Date, on date: Date = Date(), calendar: Calendar = Self.calendar) -> AgeRecord {
        let parts = calendar.dateComponents([.year, .month, .day], from: birthDate)
        guard let year = parts.year, let month = parts.month, let day = parts.day else { return .unknown }
        var target = DateComponents(year: year + Self.adultAge, month: month, day: day)
        if month == 2, day == 29, !Self.isLeap(year + Self.adultAge) {
            target.month = 3
            target.day = 1
        }
        guard let adultFrom = calendar.date(from: target) else { return .unknown }
        let start = calendar.startOfDay(for: adultFrom)
        return AgeRecord(band: band(adultFrom: start, on: date, calendar: calendar), adultFrom: start)
    }

    /// Gregorian, fixed to UTC so the stored date does not move with the device time zone.
    public static var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC") ?? .current
        return calendar
    }

    private static func isLeap(_ year: Int) -> Bool {
        (year % 4 == 0 && year % 100 != 0) || year % 400 == 0
    }
}

// MARK: - The system's age range at first start (US storefront)

/// Whether the system says age features apply to this person.
public enum SystemAgeEligibility: Hashable, Sendable {
    case applies, doesNotApply, unavailable
}

/// What the system answered. Kept in memory for the running app only: never stored, logged or sent, so not `Codable`.
public enum SystemAgeReply: Hashable, Sendable {
    case range(lower: Int?, upper: Int?)
    case declined
    /// An error, an older system, a missing permission.
    case unavailable
}

/// What this session may do after the system's answer.
public enum AgeAccess: Hashable, Sendable {
    case open
    case closed
    /// No answer from the system: the app's own question at sign-in decides.
    case ownQuestion
}

public enum SignInAgeStep: Hashable, Sendable {
    case ask, proceed, blocked
}

/// Market, eligibility and the system's answer → what this session may do. Pure; the app runs the system calls.
public enum SystemAgeCheck {
    /// Only the US storefront. China and an unknown market never reach the system.
    public static func runs(in market: RegionalMarket?) -> Bool { market == .unitedStates }

    public static func asks(market: RegionalMarket?, eligibility: SystemAgeEligibility) -> Bool {
        runs(in: market) && eligibility == .applies
    }

    /// `reply` is nil until the system has answered.
    public static func access(market: RegionalMarket?, eligibility: SystemAgeEligibility, reply: SystemAgeReply?) -> AgeAccess {
        guard asks(market: market, eligibility: eligibility), let reply else { return .ownQuestion }
        switch reply {
        case .range(let lower?, _) where lower >= AgePolicy.adultAge: return .open
        // Under 18, or a range that does not show 18 or over. Never adult.
        case .range, .declined: return .closed
        case .unavailable: return .ownQuestion
        }
    }

    /// The person may ask the system again, unless the range already shows under 18. The system reports the next gate
    /// above the age as the upper bound, so 16–17 arrives as 16...18.
    public static func canAskAgain(_ reply: SystemAgeReply?) -> Bool {
        switch reply {
        case .declined: return true
        case .range(let lower, let upper): return (lower ?? 0) < AgePolicy.adultAge && (upper ?? .max) > AgePolicy.adultAge
        case .unavailable, nil: return false
        }
    }

    /// An error while asking again does not replace an answer.
    public static func latest(_ reply: SystemAgeReply, after earlier: SystemAgeReply?) -> SystemAgeReply {
        reply == .unavailable ? earlier ?? reply : reply
    }

    /// The step before sign-in. The answers stored earlier by the app's own question count only without a system answer.
    public static func signInStep(_ access: AgeAccess, confirmedEarlier: Bool, declinedEarlier: Bool) -> SignInAgeStep {
        switch access {
        case .open: return .proceed
        case .closed: return .blocked
        case .ownQuestion: return declinedEarlier ? .blocked : confirmedEarlier ? .proceed : .ask
        }
    }
}
