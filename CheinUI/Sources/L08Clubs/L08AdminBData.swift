import CheinDesign
import Foundation
import CheinRoute

// MARK: - Live data for the owner tools of wave 3 (club-edit, club-ai-plan, club-group-code)
//
// A separate protocol from `L08ClubsData`, so the two wave-3 L08 routines touch different files. The app registers
// `L08ClubAdminLive` (App/CheinDataL08ClubAdminLive.swift); previews, CheinHost and tests register nothing, so the
// pages keep their prototype samples.

/// The club profile as `ClubOperationsSessionAccess.snapshot(.club(id))` reads it for the edit page.
public struct L08EditProfile: Sendable, Equatable {
    public let clubID: String
    public let name: String
    public let city: String
    public let keywords: String
    public let style: String
    public let intro: String
    /// Canonical zh catalogue value (may be a legacy value outside the catalogue).
    public let clubType: String
    /// Canonical zh direction values.
    public let prefs: [String]
    /// Remote URLs, empty when none.
    public let logoURL: String
    public let coverURL: String
    public let memberFirst: Bool
    public let quota: Int
    /// `joinPolicy == 1`.
    public let needsReview: Bool
    public let joinPolicySupported: Bool
    public let owner: Bool
    public let admin: Bool
    /// Owner with a governance context: 解散俱乐部 is offered.
    public let canDissolve: Bool
    /// Logo / cover uploads are available on this account (album permission and the upload grant).
    public let canUpload: Bool
    /// 开放设置 the server sent; nil when it sent none (the switch is left out, never shown as off).
    public let openSettings: L08OpenSettings

    public init(clubID: String, name: String, city: String, keywords: String, style: String, intro: String, clubType: String,
                prefs: [String], logoURL: String, coverURL: String, memberFirst: Bool, quota: Int, needsReview: Bool,
                joinPolicySupported: Bool, owner: Bool, admin: Bool, canDissolve: Bool, canUpload: Bool,
                openSettings: L08OpenSettings = L08OpenSettings()) {
        self.clubID = clubID
        self.name = name
        self.city = city
        self.keywords = keywords
        self.style = style
        self.intro = intro
        self.clubType = clubType
        self.prefs = prefs
        self.logoURL = logoURL
        self.coverURL = coverURL
        self.memberFirst = memberFirst
        self.quota = quota
        self.needsReview = needsReview
        self.joinPolicySupported = joinPolicySupported
        self.owner = owner
        self.admin = admin
        self.canDissolve = canDissolve
        self.canUpload = canUpload
        self.openSettings = openSettings
    }
}

// MARK: club-edit 开放设置 (owner)

/// The owner's switches on club-edit (`api/club/open-settings/public-visible`, `/member-post`).
public enum L08OpenSetting: String, Sendable, Equatable, CaseIterable {
    case publicVisible
    case memberPost
}

/// The club's 开放设置 and 入会欢迎语 as one read. Nil values were not sent: their rows are left out.
public struct L08OpenSettings: Sendable, Equatable {
    public let publicVisible: Bool?
    public let memberPost: Bool?
    /// The owner may change the switches here (owner, China host, writes approved).
    public let switchesWritable: Bool
    /// `welcomeNote` exactly as read (nil or "" when the club has none); sent back as the save's `previous`.
    public let welcomeNote: String?
    /// The owner may write the welcome note here (its own approval).
    public let noteWritable: Bool
    /// An earlier welcome-note save has no answer yet: the note is read-only until it settles.
    public let notePending: Bool

    public init(publicVisible: Bool? = nil, memberPost: Bool? = nil, switchesWritable: Bool = false, welcomeNote: String? = nil,
                noteWritable: Bool = false, notePending: Bool = false) {
        self.publicVisible = publicVisible
        self.memberPost = memberPost
        self.switchesWritable = switchesWritable
        self.welcomeNote = welcomeNote
        self.noteWritable = noteWritable
        self.notePending = notePending
    }

    public func value(_ setting: L08OpenSetting) -> Bool? {
        switch setting {
        case .publicVisible: return publicVisible
        case .memberPost: return memberPost
        }
    }

    /// The switches the page shows: only those the server sent, and only while the owner may change them.
    public var shownSwitches: [L08OpenSetting] {
        guard switchesWritable else { return [] }
        return L08OpenSetting.allCases.filter { (setting: L08OpenSetting) -> Bool in value(setting) != nil }
    }

    /// The welcome-note row is shown while the owner may write it (or a save is waiting for its answer).
    public var showsNote: Bool { noteWritable || notePending }

    /// The same read with one switch confirmed by the server.
    public func setting(_ setting: L08OpenSetting, to on: Bool) -> L08OpenSettings {
        L08OpenSettings(publicVisible: setting == .publicVisible ? on : publicVisible, memberPost: setting == .memberPost ? on : memberPost,
                        switchesWritable: switchesWritable, welcomeNote: welcomeNote, noteWritable: noteWritable, notePending: notePending)
    }

    /// The same read with the note the server read back after a save.
    public func note(_ saved: String) -> L08OpenSettings {
        L08OpenSettings(publicVisible: publicVisible, memberPost: memberPost, switchesWritable: switchesWritable, welcomeNote: saved,
                        noteWritable: noteWritable, notePending: false)
    }

    /// The server counts code points after trimming: at most 200.
    public static let noteLimit = 200

    public static func noteFits(_ text: String) -> Bool {
        text.trimmingCharacters(in: .whitespacesAndNewlines).unicodeScalars.count <= noteLimit
    }

    /// A save would clear a note the club has.
    public func clears(_ draft: String) -> Bool {
        draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && shownNote != nil
    }

    /// The draft differs from the note as read (both trimmed).
    public func noteChanged(_ draft: String) -> Bool {
        draft.trimmingCharacters(in: .whitespacesAndNewlines) != (welcomeNote ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// The note to show; nil when the club has none.
    public var shownNote: String? {
        let text: String = (welcomeNote ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        return text.isEmpty ? nil : text
    }
}

/// 入会欢迎语 save. `saved` carries the text the server read back.
public enum L08NoteResult: Sendable, Equatable {
    case saved(String)
    case signedOut
    /// Refused; `message` is the server's sentence when it sent one.
    case rejected(message: String?)
    case notSent
    /// It may have been saved: the row is read again, nothing is sent again.
    case unknown
}

/// 去重试退款 on a deposit blocker (`api/coop/deposit/refund/retry`).
public enum L08RefundRetryResult: Sendable, Equatable {
    /// The server answered; what it did with the refund is in the state.
    case answered(L08DepositRefundState)
    case signedOut
    case rejected(message: String?)
    case notSent
    case unknown
}

/// What the server says about the deposit after 重试退款. Only the first two started or continued a refund.
public enum L08DepositRefundState: Sendable, Equatable, CaseIterable {
    case registered, processing, refunded, paymentPending, unpaid, notRequired, deducted

    /// The server's own sentences.
    public var words: CheinCopy {
        switch self {
        case .registered: return CheinCopy(zh: "退款申请已登记，等待渠道处理", en: "Refund requested. Waiting for the payment provider")
        case .processing: return CheinCopy(zh: "保证金退款处理中，请稍后确认", en: "The deposit refund is processing. Check again later")
        case .refunded: return CheinCopy(zh: "渠道已确认保证金退款成功", en: "The payment provider confirmed the deposit refund")
        case .paymentPending: return CheinCopy(zh: "保证金支付待确认，尚未发起退款", en: "The deposit payment isn't confirmed yet. No refund was started")
        case .unpaid: return CheinCopy(zh: "保证金尚未缴纳，无需发起退款", en: "The deposit was never paid. No refund is needed")
        case .notRequired: return CheinCopy(zh: "该合作无需保证金退款", en: "This partnership needs no deposit refund")
        case .deducted: return CheinCopy(zh: "保证金已扣划，无法退款，请联系客服", en: "The deposit was deducted and can't be refunded. Contact support")
        }
    }

    /// False when nothing was refunded and nothing is on its way.
    public var isProgress: Bool {
        switch self {
        case .registered, .processing, .refunded, .unpaid, .notRequired: return true
        case .paymentPending, .deducted: return false
        }
    }
}

// MARK: club-create pictures

/// What club-create may upload: nil fields are not offered.
public struct L08CreatePictures: Sendable, Equatable {
    public let cover: Bool
    public let logo: Bool

    public init(cover: Bool, logo: Bool) {
        self.cover = cover
        self.logo = logo
    }
}

// MARK: club-apply 资质 / 案例图

public enum L08CertUploadResult: Sendable, Equatable {
    case uploaded(url: String)
    case signedOut
    /// The server refused this photo (its sentence when it sent one).
    case rejected(message: String?)
    /// Unreadable photo or no answer: nothing is attached, the tile offers 重试.
    case failed
}

/// Rules of the 9 credential / case photos sent as `certImages`.
public enum L08CertRules {
    public static let maximum = 9

    /// How many more photos may be picked.
    public static func remaining(_ count: Int) -> Int { max(0, maximum - count) }

    /// The uploaded URLs in order, joined as the server takes them; photos still uploading or failed are left out.
    public static func joined(_ urls: [String?]) -> String {
        urls.compactMap { (url: String?) -> String? in
            guard let url else { return nil }
            let trimmed: String = url.trimmingCharacters(in: .whitespacesAndNewlines)
            return trimmed.isEmpty ? nil : trimmed
        }.prefix(maximum).joined(separator: ",")
    }
}

/// What the page sends back on 保存修改. Owner-only fields are ignored by the provider for an admin.
public struct L08EditForm: Sendable, Equatable {
    public var name: String
    public var city: String
    public var keywords: String
    public var style: String
    public var intro: String
    public var clubType: String
    public var prefs: [String]
    public var memberFirst: Bool
    public var quota: Int
    public var needsReview: Bool

    public init(name: String, city: String, keywords: String, style: String, intro: String, clubType: String, prefs: [String],
                memberFirst: Bool, quota: Int, needsReview: Bool) {
        self.name = name
        self.city = city
        self.keywords = keywords
        self.style = style
        self.intro = intro
        self.clubType = clubType
        self.prefs = prefs
        self.memberFirst = memberFirst
        self.quota = quota
        self.needsReview = needsReview
    }
}

public enum L08ImageField: String, Sendable, Equatable {
    /// 1:1 club avatar.
    case logo
    /// 16:9 club cover.
    case cover
}

public enum L08ImageUploadResult: Sendable, Equatable {
    /// Uploaded and staged for the next save; `url` previews it.
    case staged(url: String)
    /// The upload is held for review; it is not attached to the club.
    case underReview
    case signedOut
    /// The image could not be read or cropped, or uploads are not available.
    case unreadable
    /// Refused; `message` is the server's sentence when it sent one.
    case rejected(message: String?)
    case notSent
    /// It may have reached the server; the same field stays locked (no blind re-upload).
    case unknown
}

/// One row of `api/club/dissolution-blockers` (a deposit or a settlement still open).
public struct L08DissolveBlocker: Sendable, Equatable, Identifiable {
    public let id: String
    public let title: CheinCopy
    public let detail: CheinCopy
    /// `true` for a settlement (去处理), `false` for a deposit / sign-up refund (去退款).
    public let settlement: Bool
    /// A deposit whose refund can be tried again here (the row's `id` is the invite id; the server says `retryable`).
    public let refundInviteID: String?
    /// An older refund without proof (`depositStatus` 4): the same request only checks it, so the button says so.
    public let checksRefund: Bool

    public init(id: String, title: CheinCopy, detail: CheinCopy, settlement: Bool, refundInviteID: String? = nil,
                checksRefund: Bool = false) {
        self.id = id
        self.title = title
        self.detail = detail
        self.settlement = settlement
        self.refundInviteID = refundInviteID
        self.checksRefund = checksRefund
    }

    /// The word on the refund button.
    public var refundTitle: CheinCopy {
        checksRefund ? CheinCopy(zh: "核对退款结果", en: "Check refund") : CheinCopy(zh: "重试退款", en: "Retry refund")
    }

    /// One `deposits` row (`{id, topicId, depositStatus, amount, retryable}`): the server sends no title or status text.
    /// `refunds`: this build may send the retry.
    public static func deposit(id: Int, status: Int?, amount: Double?, retryable: Bool, refunds: Bool) -> L08DissolveBlocker {
        let words: CheinCopy? = depositWords(status, retryable: retryable)
        let offered: Bool = refunds && retryable && id > 0
        return L08DissolveBlocker(id: "d-\(id)", title: CheinCopy(zh: "保证金 #\(id)", en: "Deposit #\(id)"),
                                  detail: line(words, amount: amount), settlement: false,
                                  refundInviteID: offered ? String(id) : nil, checksRefund: status == 4)
    }

    /// One `settlements` row (`{id, topicId, amount, direction}`).
    public static func openSettlement(id: Int, amount: Double?) -> L08DissolveBlocker {
        L08DissolveBlocker(id: "s-\(id)", title: CheinCopy(zh: "结算 #\(id)", en: "Settlement #\(id)"),
                           detail: line(CheinCopy(zh: "未结清", en: "Not settled"), amount: amount), settlement: true)
    }

    private static func depositWords(_ status: Int?, retryable: Bool) -> CheinCopy? {
        switch status {
        case 1: return CheinCopy(zh: "支付待确认", en: "Payment not confirmed")
        case 2: return CheinCopy(zh: "冻结中", en: "Held")
        case 3: return CheinCopy(zh: "已扣划", en: "Deducted")
        case 4: return retryable ? CheinCopy(zh: "退款结果待核对", en: "Refund to be checked")
                                 : CheinCopy(zh: "联系平台核验", en: "Contact support to verify")
        case 5: return CheinCopy(zh: "未缴纳", en: "Not paid")
        default: return nil
        }
    }

    private static func line(_ words: CheinCopy?, amount: Double?) -> CheinCopy {
        let money: String? = amount.flatMap { (value: Double) -> String? in
            value.isFinite && value >= 0 ? "¥" + String(format: "%.2f", value) : nil
        }
        let zh: [String] = [words?.zh, money].compactMap { $0 }
        let en: [String] = [words?.en, money].compactMap { $0 }
        return CheinCopy(zh: zh.joined(separator: " · "), en: en.joined(separator: " · "))
    }

    /// Where 去处理 / 去退款 leads. The settlement page (club-settlement) is closed in 1.0, so every row opens the workbench.
    public static let handlePage: String = "club-workbench"
}

// MARK: club-ai-plan

public struct L08AIPlanCard: Sendable, Equatable {
    public let title: String
    /// Short facts (duration, tags) under the title.
    public let meta: [String]
    /// Route stops / storyline lines.
    public let steps: [String]

    public init(title: String, meta: [String], steps: [String]) {
        self.title = title
        self.meta = meta
        self.steps = steps
    }
}

public enum L08AIPlanResult: Sendable, Equatable {
    case plans([L08AIPlanCard])
    /// The daily quota is used up.
    case quota
    case signedOut
    /// Generation is not available on this account / build.
    case unavailable
    case failed
}

// MARK: club-group-code

public struct L08CodeSession: Sendable, Equatable, Identifiable {
    /// Activity (session) id.
    public let id: String
    /// 「活动名 · M月D日 HH:mm」, Chinese only (samples, and what an older provider sends). The page shows `name` and
    /// `startDate` / `startTime` when the server sent them (`L08LiveText.codeSession`).
    public let label: String
    /// The session's name as the server sends it; nil when it sent none.
    public let name: String?
    /// The server's start: `startDate` ("yyyy-MM-dd", maybe with a time) and `startTime` ("HH:mm"), China time.
    public let startDate: String?
    public let startTime: String?
    /// The place's zone (the play's `timezone`, else the topic answer's; IANA) when the server names one; nil keeps
    /// China time.
    public let timezone: String?
    /// The play's start as a UTC instant (`startAtUtc`) when the server sends it.
    public let startAtUtc: String?

    public init(id: String, label: String, name: String? = nil, startDate: String? = nil, startTime: String? = nil,
                timezone: String? = nil, startAtUtc: String? = nil) {
        self.id = id
        self.label = label
        self.name = name
        self.startDate = startDate
        self.startTime = startTime
        self.timezone = timezone
        self.startAtUtc = startAtUtc
    }

    /// True when the server's fields were passed (else only `label` is known).
    var hasFields: Bool { name != nil || startDate != nil || startTime != nil }
}

public struct L08GroupCodeTicket: Sendable, Equatable {
    public let code: String
    /// Inline PNG from the issuer (preferred); nil when only `imageURL` came back.
    public let imagePNG: Data?
    public let imageURL: String
    /// Seconds until the code expires (re-issued at 0).
    public let seconds: Int

    public init(code: String, imagePNG: Data?, imageURL: String, seconds: Int) {
        self.code = code
        self.imagePNG = imagePNG
        self.imageURL = imageURL
        self.seconds = seconds
    }
}

public enum L08GroupCodeResult: Sendable, Equatable {
    case issued(L08GroupCodeTicket)
    case noPermission
    case signedOut
    case failed
}

/// Live data for the wave-3 owner tools. Resolve with `CheinData.resolve(L08ClubAdminData.self)`.
@MainActor
public protocol L08ClubAdminData: AnyObject {
    // club-edit
    /// `clubID` nil → the viewer's first owned club. `.failed(L08LiveFail.forbidden)` when the viewer may not edit it.
    func editProfile(clubID: String?) async -> CheinLoad<L08EditProfile>
    /// Uploads a picked photo (cropped to the field's aspect) and stages it for the next save.
    func uploadClubImage(clubID: String, field: L08ImageField, image: Data) async -> L08ImageUploadResult
    /// 保存修改 through `ClubOperationsCoordinator` (`api/club/update-mine`), with any staged images.
    func saveProfile(clubID: String, form: L08EditForm) async -> L08WriteResult
    /// `.empty` = nothing blocks dissolving.
    func dissolveBlockers(clubID: String) async -> CheinLoad<[L08DissolveBlocker]>
    /// `api/club/dissolve` through the governance coordinator's review + confirm (blockers re-read before the write).
    func dissolveClub(clubID: String) async -> L08WriteResult

    // club-ai-plan
    /// The app's AI switch. False hides the 项目工具 row and closes the page.
    var offersAIPlan: Bool { get }
    func aiPlan(clubID: String?, idea: String, people: Int?) async -> L08AIPlanResult

    // club-group-code
    /// Sessions of one theme (`api/topic/info-to-user` activityList). `.empty` = no sessions to lead.
    func codeSessions(clubID: String?, topicID: String) async -> CheinLoad<[L08CodeSession]>
    /// `api/verify/groupcode/issue` through the governance coordinator. `topicID` nil: opened by a session link.
    func issueGroupCode(clubID: String?, topicID: String?, activityID: String) async -> L08GroupCodeResult

    // club-edit 开放设置 / 入会欢迎语 (owner)
    /// One switch through `ClubOperationsCoordinator` (`.openSetting`). `.done` only after the server confirmed.
    func saveOpenSetting(clubID: String, setting: L08OpenSetting, on: Bool, previous: Bool) async -> L08WriteResult
    /// Re-reads only the switches and the note (after an unclear answer), without rebuilding the form.
    func openSettings(clubID: String) async -> CheinLoad<L08OpenSettings>
    /// `api/club/open-settings/welcome-note`; `previous` is the note as read.
    func saveWelcomeNote(clubID: String, note: String, previous: String?) async -> L08NoteResult

    // club-edit 解散前待处理
    /// `api/coop/deposit/refund/retry` for a deposit blocker that offers it.
    func retryDepositRefund(clubID: String, inviteID: String) async -> L08RefundRetryResult

    // club-create pictures
    /// Nil when this account and build cannot upload a cover or logo while creating.
    func createPictures() async -> L08CreatePictures?
    func uploadCreateImage(field: L08ImageField, image: Data) async -> L08ImageUploadResult
    /// Drops the uploaded pictures (the field was cleared or the page left).
    func discardCreateImages()
    /// `api/club/create` with the uploaded pictures; nil when no picture is staged (the page sends its usual create).
    func createClubWithPictures(_ form: L08ClubDraft) async -> L08CreateResult?

    // club-apply 资质 / 案例图
    /// False hides the photo grid (no upload on this account or build).
    var offersHostCertPhotos: Bool { get }
    func uploadHostCert(image: Data) async -> L08CertUploadResult
    /// `api/club/become-leader` with `certImages`.
    func applyHost(_ application: L08HostApplication, certImages: String) async -> L08HostApplyResult
    /// 查看结果 for an application sent with `certImages`.
    func checkHostApply(_ application: L08HostApplication, certImages: String) async -> Bool
}

/// Providers without these functions (previews, tests) hide them.
public extension L08ClubAdminData {
    func saveOpenSetting(clubID: String, setting: L08OpenSetting, on: Bool, previous: Bool) async -> L08WriteResult { .notSent(message: nil) }
    func openSettings(clubID: String) async -> CheinLoad<L08OpenSettings> { .failed(message: L08LiveFail.unavailable) }
    func saveWelcomeNote(clubID: String, note: String, previous: String?) async -> L08NoteResult { .notSent }
    func retryDepositRefund(clubID: String, inviteID: String) async -> L08RefundRetryResult { .notSent }
    func createPictures() async -> L08CreatePictures? { nil }
    func uploadCreateImage(field: L08ImageField, image: Data) async -> L08ImageUploadResult { .notSent }
    func discardCreateImages() {}
    func createClubWithPictures(_ form: L08ClubDraft) async -> L08CreateResult? { nil }
    var offersHostCertPhotos: Bool { false }
    func uploadHostCert(image: Data) async -> L08CertUploadResult { .failed }
    func applyHost(_ application: L08HostApplication, certImages: String) async -> L08HostApplyResult { .notSent(message: nil) }
    func checkHostApply(_ application: L08HostApplication, certImages: String) async -> Bool { false }
}

extension L08Clubs {
    /// False without the app's live data too, so previews show the same rows as the app.
    @MainActor static var offersAIPlan: Bool { CheinData.resolve(L08ClubAdminData.self)?.offersAIPlan == true }

    /// Wave-3 owner tools that render natively once the app registers `L08ClubAdminData`.
    static let adminLivePages: Set<String> = ["club-edit", "club-ai-plan", "club-group-code"]

    @MainActor static func isAdminLiveNative(_ pageID: String) -> Bool {
        adminLivePages.contains(pageID) && CheinData.resolve(L08ClubAdminData.self) != nil
    }
}

/// club-group-code params from the opener (活动 card › 出示团码 passes the theme; 场次工具 passes the session).
/// Set right before `session.open(...)`; the page reads them once when created.
enum L08AdminLaunch {
    static var topicID: String?
    static var activityID: String?
}
