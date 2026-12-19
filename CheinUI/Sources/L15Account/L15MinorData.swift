import CheinDesign
import CheinRoute
import Foundation

// L15Account v4 (owner review 12-19, gated by `CheinFeature.v4Review1219`): 确认年龄 · 未成年模式 · 监护授权.
// Prototype: proto/pages/member/zz-1219c-minor.js (age-gate, minor-mode, guardian-auth) on proto/integrated-1218.
//
// The provider is shaped to the backend's ApiMinorGuardianController (`/api/minor/*`, all POST, member token):
//   status            → ageBand (UNDER_8 / AGE_8_15 / AGE_16_17 / ADULT / UNKNOWN), guardianRequired
//   guardian/list     → [{ id, role GUARDIAN|WARD, relation PARENT|GUARDIAN, purpose, status, validFrom, validUntil }]
//   guardian/invite   → { requestId, purpose, relation, policyVersion, validDays } → inviteToken + inviteExpiresAt
//   guardian/accept   → { inviteToken, policyVersion }
//   guardian/revoke   → { id }
// The server answers `errorCode: MINOR_FEATURE_OFF` while `feature.flag.minorMode` is off (its default).
// There is no endpoint that writes the member's birth date (ums_member.birthday): the age gate cannot save
// in a live build — see handoff/NATIVE-V4-ME.md. No live provider is registered yet; Debug shows the sample.

public enum L15MinorAgeBand: String, Sendable, Equatable {
    case under8 = "UNDER_8"
    case age8to15 = "AGE_8_15"
    case age16to17 = "AGE_16_17"
    case adult = "ADULT"
    /// No birth date: never treated as an adult.
    case unknown = "UNKNOWN"

    public var isMinor: Bool { self == .under8 || self == .age8to15 || self == .age16to17 }
}

public struct L15MinorStatus: Sendable, Equatable {
    public let ageBand: L15MinorAgeBand
    public let guardianRequired: Bool
    /// The member's own birth date when the server sends it (it does not today); nil keeps the band only.
    public let birthDate: DateComponents?

    public init(ageBand: L15MinorAgeBand, guardianRequired: Bool, birthDate: DateComponents? = nil) {
        self.ageBand = ageBand
        self.guardianRequired = guardianRequired
        self.birthDate = birthDate
    }
}

public enum L15GuardianRole: String, Sendable, Equatable {
    case guardian = "GUARDIAN"
    case ward = "WARD"
}

public enum L15GuardianStatus: String, Sendable, Equatable {
    case pending = "PENDING"
    case active = "ACTIVE"
    case revoked = "REVOKED"
    case superseded = "SUPERSEDED"
}

public struct L15GuardianRecord: Sendable, Equatable, Identifiable {
    public let id: String
    public let role: L15GuardianRole
    /// PARENT or GUARDIAN.
    public let relation: String
    public let status: L15GuardianStatus
    /// Server-formatted; shown as is.
    public let validFrom: String?
    public let validUntil: String?
    /// The other party, masked by the server (never unmasked here). Nil when the server sends none.
    public let counterpart: String?

    public init(id: String, role: L15GuardianRole, relation: String, status: L15GuardianStatus,
                validFrom: String?, validUntil: String?, counterpart: String? = nil) {
        self.id = id
        self.role = role
        self.relation = relation
        self.status = status
        self.validFrom = validFrom
        self.validUntil = validUntil
        self.counterpart = counterpart
    }
}

public struct L15GuardianInvite: Sendable, Equatable {
    /// One-time invite code (shown once).
    public let code: String
    public let expiresAt: String?

    public init(code: String, expiresAt: String?) {
        self.code = code
        self.expiresAt = expiresAt
    }
}

public enum L15MinorRead<Value: Sendable>: Sendable {
    case loaded(Value)
    case signedOut
    /// `MINOR_FEATURE_OFF` (未成年模式暂未开放) or no reviewed route for this endpoint.
    case off
    case failed(message: String)
}

public enum L15MinorWrite<Value: Sendable>: Sendable {
    case done(Value)
    case signedOut
    /// The server refused it; `message` is the server's (already localized) line, `code` its errorCode.
    case refused(message: String, code: String?)
    /// The request may or may not have reached the server.
    case unknown
}

@MainActor public protocol L15MinorData: AnyObject {
    func minorStatus() async -> L15MinorRead<L15MinorStatus>
    func guardianList() async -> L15MinorRead<[L15GuardianRecord]>
    /// `relation`: PARENT or GUARDIAN. `requestID` makes a replay return the same pending invite.
    func guardianInvite(relation: String, requestID: String) async -> L15MinorWrite<L15GuardianInvite>
    func guardianAccept(code: String) async -> L15MinorWrite<L15GuardianRecord>
    func guardianRevoke(id: String) async -> L15MinorWrite<L15GuardianRecord>
}

@MainActor enum L15MinorSource {
    static var data: L15MinorData? { CheinData.resolve(L15MinorData.self) }

    /// Live provider, else the Debug review sample (owner review build), else unavailable (Release).
    static var source: CheinSource<L15MinorData> {
        if let data { return .live(data) }
        return CheinFeature.v4Review1219 ? .sample : .unavailable
    }
}

/// Age from a birth date, in whole years, on the device calendar (Gregorian, Beijing time on the server).
enum L15MinorAge {
    static func years(_ birth: DateComponents, today: Date = Date()) -> Int? {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Asia/Shanghai") ?? .current
        guard let date = calendar.date(from: birth), date <= today else { return nil }
        return calendar.dateComponents([.year], from: date, to: today).year
    }

    static func components(_ date: Date) -> DateComponents {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Asia/Shanghai") ?? .current
        return calendar.dateComponents([.year, .month, .day], from: date)
    }

    static func date(_ birth: DateComponents) -> Date {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Asia/Shanghai") ?? .current
        return calendar.date(from: birth) ?? Date()
    }

    /// 2010年6月15日 / 2010-06-15.
    static func format(_ birth: DateComponents) -> CheinCopy {
        let y = birth.year ?? 0, m = birth.month ?? 1, d = birth.day ?? 1
        return CheinCopy(zh: "\(y)年\(m)月\(d)日", en: String(format: "%04d-%02d-%02d", y, m, d))
    }

    static func eighteenth(_ birth: DateComponents) -> DateComponents {
        var next = birth
        next.year = (birth.year ?? 0) + 18
        return next
    }
}

/// Debug review sample (prototype `P.minor`): the player born 2010-06-15, the child 小柚 born 2011-03-08,
/// invite code K7Q2M9, guardian 王** · 父母 · 138****0000.
enum L15MinorSample {
    static let me = DateComponents(year: 2010, month: 6, day: 15)
    static let adultMe = DateComponents(year: 2000, month: 5, day: 1)
    static let child = DateComponents(year: 2011, month: 3, day: 8)
    static let childName = CheinCopy(zh: "小柚", en: "Xiaoyou")
    static let code = "K7Q2M9"
    static let badCode = "K7Q2M0"
    static let guardianMasked = CheinCopy(zh: "王** · 父母", en: "Wang** · parent")
    static let guardianPhone = "138****0000"
    static let since = CheinCopy(zh: "2026年12月19日 12:06", en: "2026-12-19 12:06")
    static let revokedAt = CheinCopy(zh: "2026年12月19日 12:20", en: "2026-12-19 12:20")
}
