import CheinRoute
import CheinDesign
import Foundation
import SwiftUI

// 确认年龄 / 未成年模式 / 监护授权 (proto member/zz-1219c-minor.js + zzzzz-forms-1219g/10-forms.js, owner v4).
// Owner rules (OWNER-DECISIONS-1219): unknown age is not adult (#11); under 14 blocked, 14–17 through the guardian
// flow (#22); the under-18 block stays until the legal text carries #22's bands (#42) — `guardianFlowOpen`.
// No backend route exists yet for birth date or guardian records: without a provider, live builds show the honest
// unavailable state; DEBUG builds without live data (CheinHost, previews) use the prototype's sample family.

public struct L15BirthDate: Sendable, Hashable {
    public var year: Int
    public var month: Int
    public var day: Int

    public init(year: Int, month: Int, day: Int) {
        self.year = year
        self.month = month
        self.day = day
    }

    public init(_ date: Date, calendar: Calendar = .current) {
        let parts = calendar.dateComponents([.year, .month, .day], from: date)
        self.init(year: parts.year ?? 2000, month: parts.month ?? 1, day: parts.day ?? 1)
    }

    public var date: Date {
        Calendar.current.date(from: DateComponents(year: year, month: month, day: day)) ?? Date()
    }

    /// Full years on `today` (the prototype's `age()`).
    public func age(on today: Date = Date()) -> Int {
        let now = L15BirthDate(today)
        var years = now.year - year
        if now.month < month || (now.month == month && now.day < day) { years -= 1 }
        return max(0, years)
    }

    public var eighteenth: L15BirthDate { L15BirthDate(year: year + 18, month: month, day: day) }

    func text(_ lang: CheinLang) -> String {
        lang == .zh ? "\(year)年\(month)月\(day)日" : String(format: "%04d-%02d-%02d", year, month, day)
    }
}

/// Where a signed-in player stands (未成年模式 hub).
public enum L15MinorStatus: Sendable, Equatable {
    case unknown
    case adult(L15BirthDate)
    /// Under 18 with no active authorisation.
    case minor(L15BirthDate)
    /// Under 18 with an active guardian authorisation.
    case authorised(L15BirthDate, guardian: String)
}

public struct L15GuardianRecord: Sendable, Identifiable, Hashable {
    public var id: String
    public var childName: String
    public var childBirth: L15BirthDate
    /// Masked name and relation, e.g. "王** · 父母".
    public var guardian: String
    public var since: String
    public var revokedAt: String?

    public init(id: String, childName: String, childBirth: L15BirthDate, guardian: String, since: String, revokedAt: String? = nil) {
        self.id = id
        self.childName = childName
        self.childBirth = childBirth
        self.guardian = guardian
        self.since = since
        self.revokedAt = revokedAt
    }
}

/// Who is asking, read from a child's invite code (child-confirm).
public struct L15GuardianInvite: Sendable, Hashable {
    public var code: String
    public var guardianName: String
    /// "父母 · 138****0000".
    public var guardianLine: String
    public var childBirth: L15BirthDate

    public init(code: String, guardianName: String, guardianLine: String, childBirth: L15BirthDate) {
        self.code = code
        self.guardianName = guardianName
        self.guardianLine = guardianLine
        self.childBirth = childBirth
    }
}

/// The app registers this once the backend has the age / guardian routes (kit request in the PR).
@MainActor public protocol L15MinorData: AnyObject {
    var isSignedIn: Bool { get }
    /// #42: false until the legal text carries the 14–17 guardian band. Defaults to the per-market age policy
    /// (`CheinAgeGate.current.guardianFlowOpen`: CN and teen access on), so it stays false in phase 1.
    var guardianFlowOpen: Bool { get }
    func minorStatus() async -> CheinLoad<L15MinorStatus>
    func minorSaveBirthDate(_ birth: L15BirthDate) async -> Bool
    func guardianCreateCode(childName: String, birth: L15BirthDate, relation: String) async -> CheinLoad<String>
    func guardianRecords() async -> CheinLoad<[L15GuardianRecord]>
    func guardianRevoke(id: String) async -> Bool
    func childReadCode(_ code: String) async -> CheinLoad<L15GuardianInvite>
    func childConfirm(code: String) async -> Bool
}

public extension L15MinorData {
    var guardianFlowOpen: Bool { CheinAgeGate.current.guardianFlowOpen }
}

@MainActor enum L15MinorSource {
    static var data: L15MinorData? { CheinData.resolve(L15MinorData.self) }
    /// Sample family only where the build allows samples (DEBUG without live data, previews).
    static func source(_ page: String) -> CheinSource<L15MinorData> { CheinData.source(L15MinorData.self, page: page) }
}

/// The prototype's family (`P.minor`) — DEBUG/preview only, never in a live build.
enum L15MinorSample {
    static let me = L15BirthDate(year: 2010, month: 6, day: 15)
    /// The age-gate f-error fixture's impossible date (proto forms-1219g: 2010 / 02 / 31).
    static let badDay = L15BirthDate(year: 2010, month: 2, day: 31)
    static let child = L15BirthDate(year: 2011, month: 3, day: 8)
    static let childName = C("小柚", "Xiaoyou")
    static let code = "305118"
    static let guardian = C("王** · 父母", "Wang** · parent")
    static let since = C("12月19日 12:06", "Dec 19, 12:06")
    static let revoked = C("12月19日 12:20", "Dec 19, 12:20")
}

/// Age bands from the owner's rules.
enum L15AgeBand: Equatable {
    case adult
    /// 14–17: the guardian flow (when open, #42).
    case guardian
    /// Under 14: blocked (#22).
    case blocked

    init(age: Int) {
        if age >= 18 { self = .adult } else if age >= 14 { self = .guardian } else { self = .blocked }
    }
}

/// The rules sheet behind 规则 (rows, not paragraphs).
enum L15MinorRules {
    static let rows: [(CheinCopy, CheinCopy?)] = [
        (C("按出生日期算年龄", "Age comes from the date of birth"), C("没有出生日期不按成年人处理", "No date of birth = not treated as adult")),
        (C("未满 14 周岁暂不能报名", "Under 14: sign-up isn’t available"), nil),
        (C("14–17 周岁报名需授权一次", "14–17: authorize once to sign up"), C("姓名 + 手机号，仅用于报名", "Name + phone, for sign-up only")),
        (C("下单付款不需要授权", "Checkout needs no authorization"), nil),
        (C("满 18 周岁当天自动结束", "Ends on the 18th birthday"), nil),
        (C("夜间等规则由服务端检查", "Nighttime and other rules are checked for you"), C("不符合时只提示一句", "One-line notice when they apply"))
    ]
}
