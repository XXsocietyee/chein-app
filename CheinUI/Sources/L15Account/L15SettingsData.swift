import CheinRoute
import Foundation

// L15Account part b — live data for 设置 · 关于 · 营销消息与优惠券 · 隐私保护 · 用户服务协议 · 账号注销.
// The app registers `L15SettingsData` (App/CheinDataL15SettingsSource.swift). When nothing is registered
// (previews, CheinHost, tests) every page keeps its prototype sample data and states.
// Strings coming from the server are shown as they are in both languages.

// MARK: 设置

/// Rows that no build shows in 1.0 (owner, 2026-12-26). The code behind them stays; a person's own records stay in the
/// data copy and are removed with the account.
enum L15NotInV1 {
    /// 附近的人位置分享
    static let nearbySharing = false
    /// AI 对话记录
    static let aiChats = false
}

public enum L15SettingsAccess: Sendable, Equatable {
    case signedOut
    /// 403 on the account read: 当前身份不能查看账号信息.
    case denied
    /// The account read failed (network); the page shows its offline banner.
    case failed
    case ready(isClubLeader: Bool)
}

/// QA-160 (OWNER-DECISIONS-1219 #3): the merchant row on 设置.
public enum L15SettingsMerchantEntry: Sendable, Equatable {
    /// 成为商家: the intro that links to the mini-program.
    case become
    /// A merchant account: 切换到商家端. `inApp` false means the merchant side lives in the mini-program (the intro).
    case merchant(inApp: Bool)
}

public enum L15SettingsClubRoute: Sendable, Equatable {
    case apply
    case create
    case manage(clubID: String)
    case failed(message: String)
}

// MARK: 关于

public struct L15SettingsAbout: Sendable, Equatable {
    public let version: String?
    public let build: String?
    /// `/api/config/features → aigcFilingNo`; nil hides the line.
    public let filingNumber: String?
    /// CN service number; nil in other markets.
    public let contactPhone: String?
    /// ICP 备案号 from the build config; nil hides the row.
    public let icpFiling: String?
    /// US support e-mail; nil in China and while the owner has not set one. Nil hides the row.
    public let contactEmail: String?

    public init(version: String?, build: String?, filingNumber: String?, contactPhone: String?, icpFiling: String? = nil,
                contactEmail: String? = nil) {
        self.version = version
        self.build = build
        self.filingNumber = filingNumber
        self.contactPhone = contactPhone
        self.icpFiling = icpFiling
        self.contactEmail = contactEmail
    }
}

// MARK: 协议

public enum L15SettingsLegalKind: String, Sendable, Equatable {
    case service
    case privacy
    case deregister
}

public struct L15SettingsLegalSection: Sendable, Equatable {
    public let heading: String
    public let body: String

    public init(heading: String, body: String) {
        self.heading = heading
        self.body = body
    }
}

public struct L15SettingsLegalDocument: Sendable, Equatable {
    public let title: String
    public let intro: String
    public let version: String
    public let effectiveDate: String
    public let sections: [L15SettingsLegalSection]

    public init(title: String, intro: String, version: String, effectiveDate: String, sections: [L15SettingsLegalSection]) {
        self.title = title
        self.intro = intro
        self.version = version
        self.effectiveDate = effectiveDate
        self.sections = sections
    }
}

// MARK: 营销消息与优惠券

public struct L15SettingsMerchant: Sendable, Equatable, Identifiable {
    public let id: String
    public let name: String
    public let eventOn: Bool
    public let couponOn: Bool
    /// False while a write for this merchant is still unresolved on the server.
    public let editable: Bool

    public init(id: String, name: String, eventOn: Bool, couponOn: Bool, editable: Bool) {
        self.id = id
        self.name = name
        self.eventOn = eventOn
        self.couponOn = couponOn
        self.editable = editable
    }
}

public enum L15SettingsMarketingWrite: Sendable, Equatable {
    case saved([L15SettingsMerchant])
    case failed(message: String)
}

// MARK: 隐私保护

public enum L15SettingsRoamConsent: Sendable, Equatable {
    case unknown
    case agreed
    /// The server holds no current agreement: withdrawn, or never given (its answer does not tell which).
    case withdrawn
}

public struct L15SettingsPrivacy: Sendable, Equatable {
    /// nil when there is nothing to read or the read failed (`homeCityReadFailed` tells which).
    public let homeCity: Bool?
    /// nil when there is no roam session to read or the read failed (`nearbyReadFailed` tells which).
    public let nearby: Bool?
    public let roam: L15SettingsRoamConsent
    /// True when there was a value to read and the read failed (network, server); false when there was nothing to read.
    public let homeCityReadFailed: Bool
    public let nearbyReadFailed: Bool
    /// True while a roam on this phone holds the location now.
    public let roamCollecting: Bool

    public init(homeCity: Bool?, nearby: Bool?, roam: L15SettingsRoamConsent,
                homeCityReadFailed: Bool = false, nearbyReadFailed: Bool = false, roamCollecting: Bool = false) {
        self.homeCity = homeCity
        self.nearby = nearby
        self.roam = roam
        self.homeCityReadFailed = homeCityReadFailed
        self.nearbyReadFailed = nearbyReadFailed
        self.roamCollecting = roamCollecting
    }
}

public enum L15SettingsMediaStatus: Sendable, Equatable {
    case reviewing
    case rejected
    case approved
    case unavailable
}

public enum L15SettingsMediaKind: Sendable, Equatable {
    case image
    case audio
    case model
    case other
}

public struct L15SettingsMedia: Sendable, Equatable, Identifiable {
    public let id: String
    public let kind: L15SettingsMediaKind
    /// `yyyy-MM-dd`, empty when unknown.
    public let date: String
    public let status: L15SettingsMediaStatus
    public let reason: String?

    public init(id: String, kind: L15SettingsMediaKind, date: String, status: L15SettingsMediaStatus, reason: String?) {
        self.id = id
        self.kind = kind
        self.date = date
        self.status = status
        self.reason = reason
    }
}

/// A small picture of the person's own photo. It lives in memory only and is asked for again after `until`.
public struct L15SettingsMediaPicture: Sendable {
    /// Sign-out or another account: every picture on screen goes at once.
    public static let dropped = Notification.Name("chein.l15.mediaPicture.dropped")

    public let data: Data
    public let until: ContinuousClock.Instant

    public init(data: Data, until: ContinuousClock.Instant) {
        self.data = data
        self.until = until
    }
}

public struct L15SettingsMediaPage: Sendable, Equatable {
    public let items: [L15SettingsMedia]
    /// Pass back to read older rows; nil when there are none.
    public let nextCursor: String?

    public init(items: [L15SettingsMedia], nextCursor: String?) {
        self.items = items
        self.nextCursor = nextCursor
    }
}

// MARK: 账号注销

public enum L15SettingsDeregisterStage: Sendable, Equatable {
    /// Eligible: the form. `viaApple` = no bound phone, the account reconfirms with Sign in with Apple.
    case form(viaApple: Bool)
    /// st-wechat-reconfirm: no bound phone, the signed-in member reconfirms with WeChat (WECHAT_APP).
    case formViaWeChat
    case blocked(reasons: [String])
    /// Seven-day cooling-off. `executeAfter` is the server time text.
    case pending(executeAfter: String, ended: Bool)
    case completed
    /// The application was accepted and this session was signed out; sign in again to see it.
    case signInAgain
    case signedOut
    case noPermission
    /// This device cannot complete the server's verification method.
    case verificationUnavailable
    /// The result of an earlier request is still unconfirmed, or the read failed.
    case failed(message: String)
}

public enum L15SettingsCodeResult: Sendable, Equatable {
    /// `hint` is the server's "sent to the number ending …" line when it has one.
    case sent(hint: String?)
    case noPhone
    /// The precheck found blockers or another stage; the page moves to it.
    case moved(L15SettingsDeregisterStage)
    case failed(message: String)
}

// MARK: 帖文处置与申诉

public enum L15SettingsGovernanceTone: Sendable, Equatable {
    case alert
    case pending
    case reversed
    case expired
}

/// One of my own post / account dispositions (`GET /api/v1/community/me/enforcements`), already worded in both languages.
public struct L15SettingsGovernanceRecord: Sendable, Equatable, Identifiable {
    public let id: String
    public let typeZh: String
    public let typeEn: String
    public let labelZh: String
    public let labelEn: String
    public let metaZh: String
    public let metaEn: String
    public let noteZh: String?
    public let noteEn: String?
    /// The server's review note (upheld / reversed), shown as it is.
    public let reason: String?
    public let canAppeal: Bool
    public let tone: L15SettingsGovernanceTone

    public init(id: String, typeZh: String, typeEn: String, labelZh: String, labelEn: String, metaZh: String, metaEn: String,
                noteZh: String?, noteEn: String?, reason: String?, canAppeal: Bool, tone: L15SettingsGovernanceTone) {
        self.id = id
        self.typeZh = typeZh
        self.typeEn = typeEn
        self.labelZh = labelZh
        self.labelEn = labelEn
        self.metaZh = metaZh
        self.metaEn = metaEn
        self.noteZh = noteZh
        self.noteEn = noteEn
        self.reason = reason
        self.canAppeal = canAppeal
        self.tone = tone
    }
}

public enum L15SettingsGovernanceRead: Sendable, Equatable {
    case signedOut
    case failed(message: String)
    case loaded([L15SettingsGovernanceRecord])
}

public enum L15SettingsAppealResult: Sendable, Equatable {
    /// The server acknowledged the appeal; the page reads the list again.
    case submitted
    /// The result is not known yet; the page reads the list again to check.
    case unconfirmed(message: String)
    case failed(message: String)
}

/// The 设置 account row's passport line (护照 · N 枚印章 · Lv.N) and the account's avatar URL.
/// nil fields are unknown and are left out of the line, never shown as a placeholder.
public struct L15SettingsPassport: Sendable, Equatable {
    public var stamps: Int?
    public var level: Int?
    public var avatarURL: String?
    /// The account's own name, for a page the host's `cheinMe` does not reach (QA-587).
    public var nickname: String?

    public init(stamps: Int?, level: Int?, avatarURL: String?, nickname: String? = nil) {
        self.nickname = nickname
        self.stamps = stamps
        self.level = level
        self.avatarURL = avatarURL
    }
}

// MARK: Protocol

@MainActor public protocol L15SettingsData: AnyObject {
    var isSignedIn: Bool { get }

    // 设置
    func settingsAccess() async -> L15SettingsAccess
    func settingsClubRoute(isClubLeader: Bool) async -> L15SettingsClubRoute
    /// Bytes held by the app's download cache.
    func settingsCacheBytes() async -> Int64
    func settingsClearCache() async
    /// True when this device is signed out afterwards.
    func settingsSignOut() async -> Bool

    // 关于
    func settingsAbout() async -> L15SettingsAbout
    /// What the app knows without a request (version, contact, ICP); nil when it has nothing yet.
    func settingsAboutNow() -> L15SettingsAbout?

    // 协议
    func settingsLegal(_ kind: L15SettingsLegalKind) async -> CheinLoad<L15SettingsLegalDocument>

    // 营销消息与优惠券
    func settingsMarketing() async -> CheinLoad<[L15SettingsMerchant]>
    /// False while the server has no route that proves a change: the page shows what it holds and offers no switch.
    var settingsMarketingWritable: Bool { get }
    func settingsSetMarketing(merchantID: String, coupon: Bool, on: Bool) async -> L15SettingsMarketingWrite

    // 隐私保护
    /// The usage consent recorded on this device (隐私保护 pending vs settled).
    var privacyConsentGranted: Bool { get }
    /// Records 同意并继续; true when consent is now granted.
    func privacyAgree() -> Bool
    func privacyDecline()
    func privacySettings() async -> L15SettingsPrivacy
    /// Returns the confirmed value, or nil when the write failed.
    func privacySetHomeCity(_ on: Bool) async -> Bool?
    /// Turns 附近的人位置分享 off; true when the server confirmed.
    func privacyDisableNearby() async -> Bool
    /// 撤回漫游定位授权; true when the server confirmed and tracking stopped.
    func privacyWithdrawRoam() async -> Bool
    func privacyMedia(before cursor: String?) async -> CheinLoad<L15SettingsMediaPage>
    /// The small picture of an own photo in that list; nil for every other type and for every failure.
    func privacyMediaPicture(_ id: String) async -> L15SettingsMediaPicture?
    /// False when this account can't read its uploaded media at all; the page leaves the list out.
    var privacyMediaOffered: Bool { get }

    // 账号注销
    func deregisterStatus() async -> L15SettingsDeregisterStage
    /// Runs the precheck (after 我已阅读并理解注销后果), then sends the code to the bound phone.
    func deregisterSendCode() async -> L15SettingsCodeResult
    /// Submits with the SMS code (or Sign in with Apple when the stage is `.form(viaApple: true)`).
    func deregisterSubmit(code: String) async -> L15SettingsDeregisterStage
    func deregisterCancel() async -> L15SettingsDeregisterStage
    /// st-wechat-reconfirm: the delete page closed. A running WeChat confirmation ends and nothing more is sent.
    func deregisterClosed()
    /// The page is on top again (back from 注销须知). True when the read, the agreement and a sent code still stand, so the
    /// form stays as it was; false asks for a new `deregisterStatus()`.
    func deregisterResumed() -> Bool

    // 帖文处置与申诉
    func governanceRecords() async -> L15SettingsGovernanceRead
    /// Plain-text appeal for one record (`POST /api/v1/community/appeals`).
    func governanceAppeal(recordID: String, reason: String) async -> L15SettingsAppealResult

    // 帮助与反馈
    /// False when the app has no reader for this 帮助与反馈 route ("appeal" / "report-list"); the row is hidden.
    func settingsHelpAvailable(_ route: String) -> Bool

    // AI 对话记录
    /// A new source for one visit to the sheet.
    func settingsChats() -> L15SettingsChatSource
    /// Whether this account has records. The app decides if the server is asked or the last answer is enough.
    func settingsChatsAnswer() async -> L15SettingsChatAnswer
    /// The last answer this phone has for this account; nil without one.
    var settingsChatsLast: Bool? { get }

    /// 成为商家 for players; 切换到商家端 for a merchant account (QA-160).
    func settingsMerchantEntry() -> L15SettingsMerchantEntry

    /// The account row's stamp count, level and avatar URL; nil when signed out or unreadable.
    func settingsPassport() async -> L15SettingsPassport?
}

public extension L15SettingsData {
    func settingsAboutNow() -> L15SettingsAbout? { nil }
    var settingsMarketingWritable: Bool { true }
    var privacyMediaOffered: Bool { true }
    func privacyMediaPicture(_ id: String) async -> L15SettingsMediaPicture? { nil }
    func deregisterClosed() {}
    func deregisterResumed() -> Bool { false }
    func settingsHelpAvailable(_ route: String) -> Bool { true }
    func settingsMerchantEntry() -> L15SettingsMerchantEntry { .become }
    func settingsPassport() async -> L15SettingsPassport? { nil }
}

@MainActor enum L15SettingsSource {
    static var data: L15SettingsData? { CheinData.resolve(L15SettingsData.self) }
}
