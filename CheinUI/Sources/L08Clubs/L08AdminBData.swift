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

    public init(clubID: String, name: String, city: String, keywords: String, style: String, intro: String, clubType: String,
                prefs: [String], logoURL: String, coverURL: String, memberFirst: Bool, quota: Int, needsReview: Bool,
                joinPolicySupported: Bool, owner: Bool, admin: Bool, canDissolve: Bool, canUpload: Bool) {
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
    case rejected
    case notSent
    /// It may have reached the server; the same field stays locked (no blind re-upload).
    case unknown
}

/// One row of `api/club/dissolution-blockers` (a deposit or a settlement still open).
public struct L08DissolveBlocker: Sendable, Equatable, Identifiable {
    public let id: String
    public let title: String
    public let detail: String
    /// `true` for a settlement (去处理), `false` for a deposit / sign-up refund (去退款).
    public let settlement: Bool

    public init(id: String, title: String, detail: String, settlement: Bool) {
        self.id = id
        self.title = title
        self.detail = detail
        self.settlement = settlement
    }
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
    /// The route's zone (`timezone` of the topic answer, IANA) when the server names one; nil keeps China time.
    public let timezone: String?

    public init(id: String, label: String, name: String? = nil, startDate: String? = nil, startTime: String? = nil,
                timezone: String? = nil) {
        self.id = id
        self.label = label
        self.name = name
        self.startDate = startDate
        self.startTime = startTime
        self.timezone = timezone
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
