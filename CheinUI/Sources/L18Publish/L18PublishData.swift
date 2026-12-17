import CheinRoute
import Foundation

/// Live data for the L18 publish pages (`publish-template`, `publish-activity`, `publish-topic`,
/// `topic-pricing-partner`, `topic-merchant-info`, `topic-merchant-apply`).
///
/// The app registers `L18PublishLive` (App/CheinDataL18PublishLive.swift); previews, CheinHost and
/// tests resolve `nil` and keep the prototype sample data.
@MainActor
public protocol L18PublishData: AnyObject {
    /// True when the app has a signed-in account (the old screens' sign-in gate).
    var l18SignedIn: Bool { get }

    /// `api/activity/publish_precheck` (old `ActivityPublishPrecheckGate`).
    func l18ActivityAccess() async -> L18PublishAccess

    /// Category / template / collaborator rows for the publish forms (old `PublishingService.read` +
    /// `PublishingContracts.options`). `.empty` when the server returns no rows.
    func l18Options(_ kind: L18PublishOptionKind) async -> CheinLoad<[L18PublishOption]>

    /// Whether the merchant topic pages may open for this viewer (merchant center flag, sign-in, merchant role).
    func l18MerchantAccess() async -> L18MerchantAccess

    /// 发布活动 submit through the existing publishing service (prepare + submit).
    func l18SubmitActivity(_ draft: L18ActivityDraft) async -> L18PublishWriteResult

    /// 活动封面: centre-crops the picked photo to 16:9 and uploads it through the existing activity cover
    /// service (old `ActivityCoverAuthoringOwner`: prepare → upload → apply). `image` is the picked file's bytes.
    func l18UploadActivityCover(_ image: Data) async -> L18CoverUploadResult

    /// 发布主题 submit through the existing project editor (`AppSession.projectEditor(product:)` →
    /// `ProjectEditCoordinator.load` / `prepare` / `confirm`, the old topicadd → fabu path). The coordinator's own
    /// validation, preflight (quota / capability), durable lock and outcome reading apply unchanged.
    func l18SubmitTopic(_ draft: L18TopicDraft) async -> L18TopicSubmitResult

    /// 合作方 (`pages/topic/pricing/partner/index?topicId&toId&toType`): the partner's profile and its terms in the
    /// topic's live lineup (old `PublisherPartnerView` → `PublisherLifecycleHTTP.partner`). `.empty` when the
    /// partner has neither a name nor profile rows (缺少合作方信息).
    func l18Partner(topicID: Int, type: String, partnerID: Int) async -> CheinLoad<L18PartnerInfo>
}

public struct L18PartnerRow: Sendable, Equatable {
    public var label: String
    public var value: String
    /// The address row opens the map (the profile has coordinates).
    public var mapLink: Bool

    public init(label: String, value: String, mapLink: Bool = false) {
        self.label = label
        self.value = value
        self.mapLink = mapLink
    }
}

public struct L18PartnerInfo: Sendable, Equatable {
    public var partnerID: Int
    public var club: Bool
    public var name: String
    public var about: String
    public var rows: [L18PartnerRow]
    /// 0 引流型 · 1 分成型 · 2 固定型.
    public var mode: Int
    /// Percent (mode 1).
    public var shareRate: Double
    /// Yuan per person (mode 2).
    public var fixedFee: Double
    public var foot: String

    public init(partnerID: Int, club: Bool, name: String, about: String, rows: [L18PartnerRow],
                mode: Int, shareRate: Double, fixedFee: Double, foot: String) {
        self.partnerID = partnerID
        self.club = club
        self.name = name
        self.about = about
        self.rows = rows
        self.mode = mode
        self.shareRate = shareRate
        self.fixedFee = fixedFee
        self.foot = foot
    }
}

public struct L18TopicStop: Sendable, Equatable {
    public var name: String
    public var address: String
    public var about: String
    /// Minutes at this stop (`nodeTime`).
    public var minutes: Int

    public init(name: String, address: String, about: String, minutes: Int) {
        self.name = name
        self.address = address
        self.about = about
        self.minutes = minutes
    }
}

public struct L18TopicChapter: Sendable, Equatable {
    public var title: String
    public var story: String
    public var stops: [L18TopicStop]

    public init(title: String, story: String, stops: [L18TopicStop]) {
        self.title = title
        self.story = story
        self.stops = stops
    }
}

public struct L18TopicTicket: Sendable, Equatable {
    public var name: String
    public var price: String
    public var stock: String
    /// `yyyy-MM-dd HH:mm`, or empty.
    public var saleStart: String
    public var saleEnd: String
    public var note: String

    public init(name: String, price: String, stock: String, saleStart: String, saleEnd: String, note: String) {
        self.name = name
        self.price = price
        self.stock = stock
        self.saleStart = saleStart
        self.saleEnd = saleEnd
        self.note = note
    }
}

/// The 发布主题 form in wire shape. Dates are `yyyy-MM-dd HH:mm` (deadline `yyyy-MM-dd`), empty when unset.
public struct L18TopicDraft: Sendable, Equatable {
    public var name: String
    public var about: String
    public var categoryIDs: [Int]
    /// An uploaded cover URL; `nil` while the cover is still a local / sample picture.
    public var coverURL: String?
    /// 自由探索 (`productType` 2) instead of 城市路线 (1).
    public var freeExplore: Bool
    public var start: String
    public var end: String
    public var recruitDeadline: String
    public var chapters: [L18TopicChapter]
    public var tickets: [L18TopicTicket]

    public init(name: String, about: String, categoryIDs: [Int], coverURL: String?, freeExplore: Bool,
                start: String, end: String, recruitDeadline: String,
                chapters: [L18TopicChapter], tickets: [L18TopicTicket]) {
        self.name = name
        self.about = about
        self.categoryIDs = categoryIDs
        self.coverURL = coverURL
        self.freeExplore = freeExplore
        self.start = start
        self.end = end
        self.recruitDeadline = recruitDeadline
        self.chapters = chapters
        self.tickets = tickets
    }
}

public enum L18TopicSubmitResult: Sendable, Equatable {
    /// The server took the theme into review.
    case review
    case signedOut
    /// The project editor's own validation stopped it; each line names a missing / invalid field (zh).
    case invalid(missing: [String])
    /// Preflight refused (no publish capability, shelf full, editor not configured); `message` is the reason.
    case blocked(message: String?)
    /// Rejected by the server or not sent; nothing was created.
    case failed(message: String?)
    /// Sent but the outcome is unknown; the editor keeps its durable lock (check 我的项目 later).
    case unknown
}

public enum L18CoverUploadResult: Sendable, Equatable {
    /// The uploaded picture's URL (goes into the draft's `coverURL`).
    case uploaded(url: String)
    case signedOut
    /// This account / build cannot upload activity covers (not a club or merchant host, or the picker is off).
    case unavailable
    /// An earlier upload's outcome is still unknown; the service keeps re-uploads locked.
    case locked
    case failed(message: String?)
}

/// Activity publish gate.
public enum L18PublishAccess: Sendable, Equatable {
    case allowed
    case signedOut
    /// Server 403 with its reason (shown under 暂时不能发布活动).
    case denied(reason: String?)
    /// Network / server failure (暂时无法确认身份 · 重试).
    case failed(message: String?)
}

/// Merchant topic page gate.
public enum L18MerchantAccess: Sendable, Equatable {
    case allowed
    case signedOut
    case notMerchant
    /// The merchant center is off in this build.
    case unavailable
}

public enum L18PublishOptionKind: Sendable, Equatable {
    case activityCategories
    case topicCategories
    case templates(keyword: String)
    case collaborators(keyword: String)
}

public struct L18PublishOption: Sendable, Equatable, Identifiable {
    public var id: Int
    public var name: String
    public var detail: String

    public init(id: Int, name: String, detail: String = "") {
        self.id = id
        self.name = name
        self.detail = detail
    }
}

public struct L18ActivityTicket: Sendable, Equatable {
    public var name: String
    public var price: String
    public var stock: String

    public init(name: String, price: String, stock: String) {
        self.name = name
        self.price = price
        self.stock = stock
    }
}

/// The 发布活动 form in wire shape. Dates are `yyyy-MM-dd HH:mm`.
public struct L18ActivityDraft: Sendable, Equatable {
    public var name: String
    public var about: String
    public var placeName: String
    public var start: String
    public var end: String
    public var categoryIDs: [Int]
    public var templateID: Int?
    public var collaboratorIDs: [Int]
    public var tickets: [L18ActivityTicket]
    /// An uploaded cover URL; `nil` when the cover is still a local picture.
    public var coverURL: String?

    public init(name: String, about: String, placeName: String, start: String, end: String,
                categoryIDs: [Int], templateID: Int?, collaboratorIDs: [Int],
                tickets: [L18ActivityTicket], coverURL: String?) {
        self.name = name
        self.about = about
        self.placeName = placeName
        self.start = start
        self.end = end
        self.categoryIDs = categoryIDs
        self.templateID = templateID
        self.collaboratorIDs = collaboratorIDs
        self.tickets = tickets
        self.coverURL = coverURL
    }
}

public enum L18PublishWriteResult: Sendable, Equatable {
    /// The server took the activity (published or queued for review).
    case published
    case review
    case signedOut
    case denied(reason: String?)
    /// Not sent or rejected; `message` is the server / local reason when there is one.
    case failed(message: String?)
    /// Sent but the outcome is unknown (the old screen's 刷新发布结果 path).
    case unknown
}

/// Live entry state for the merchant topic pages. The app's bridge opens these pages without a topic /
/// partner id and no Core reader is wired for their content yet, so a live viewer never sees the sample
/// topic: they get the page's own gate (signed-out / not a merchant) or its missing-param state.
/// Returns nil when there is no live provider or the page was opened in a prototype state.
enum L18MerchantGate {
    @MainActor
    static func liveState(page: String, initial: String) async -> String? {
        guard initial == "normal", let data = CheinData.resolve(L18PublishData.self) else { return nil }
        if page == "topic-pricing-partner" { return "missing-param" }
        let access: L18MerchantAccess = await data.l18MerchantAccess()
        switch access {
        case .signedOut:
            return "signed-out"
        case .notMerchant:
            return page == "topic-merchant-apply" ? "not-merchant" : "no-permission"
        case .allowed, .unavailable:
            return "missing-param"
        }
    }
}
