import CheinRoute
import Combine
import Foundation

/// One signed-in editor visit. The app owns the scoped Keychain item. Mutations are
/// synchronous on the main actor so other editor windows cannot interleave a save.
@MainActor public final class L18TopicNotebook {
    struct Entry: Codable, Equatable, Identifiable {
        let id: UUID
        let revision: UUID
        let sequence: Int
        let draft: TopicEditorScreen.Draft
    }
    private struct Archive: Codable {
        let schema: Int
        let entries: [Entry]
    }
    enum Failure: Error, Equatable { case expired, conflict, limit, invalid, unconfirmed }
    private static let maxBytes = 512 * 1024
    private static let maxDrafts = 8
    let changes: AnyPublisher<Void, Never>
    let current: () -> Bool
    private let read: () throws -> Data?
    private let replace: (Data?) throws -> Void

    public init(changes: AnyPublisher<Void, Never>, current: @escaping () -> Bool,
                read: @escaping () throws -> Data?, replace: @escaping (Data?) throws -> Void) {
        self.changes = changes
        self.current = current
        self.read = read
        self.replace = replace
    }

    func entries() throws -> [Entry] {
        guard current() else { throw Failure.expired }
        guard let bytes = try read() else { return [] }
        return try decode(bytes)
    }

    private func decode(_ bytes: Data) throws -> [Entry] {
        guard bytes.count <= Self.maxBytes else { throw Failure.limit }
        let archive = try JSONDecoder().decode(Archive.self, from: bytes)
        guard archive.schema == 1, archive.entries.count <= Self.maxDrafts,
              Set(archive.entries.map(\.id)).count == archive.entries.count,
              archive.entries.allSatisfy({ (40...1_000_000).contains($0.sequence) && $0.draft.canRestore })
        else { throw Failure.invalid }
        return archive.entries
    }

    func save(_ form: TopicEditorScreen.Draft, sequence: Int, replacing previous: Entry?) throws -> Entry {
        var items = try entries()
        if let previous {
            guard let index = items.firstIndex(of: previous) else { throw Failure.conflict }
            items.remove(at: index)
        }
        guard items.count < Self.maxDrafts else { throw Failure.limit }
        let entry = Entry(id: previous?.id ?? UUID(), revision: UUID(), sequence: sequence,
                          draft: form.localSnapshot)
        items.insert(entry, at: 0)
        try commit(items)
        return entry
    }

    func delete(_ entry: Entry) throws {
        var items = try entries()
        guard let index = items.firstIndex(of: entry) else { throw Failure.conflict }
        items.remove(at: index)
        try commit(items)
    }

    private func commit(_ items: [Entry]) throws {
        let bytes = try JSONEncoder().encode(Archive(schema: 1, entries: items))
        guard try decode(bytes) == items else { throw Failure.invalid }
        guard current() else { throw Failure.expired }
        try replace(items.isEmpty ? nil : bytes)
        guard try entries() == items else { throw Failure.unconfirmed }
    }
}

/// Live data for the L18 publish pages (`publish-template`, `publish-activity`, `publish-topic`,
/// `topic-pricing-partner`, `topic-merchant-info`, `topic-merchant-apply`).
///
/// The app registers `L18PublishLive` (App/CheinDataL18PublishLive.swift); previews, CheinHost and
/// tests resolve `nil` and keep the prototype sample data.
@MainActor
public protocol L18PublishData: AnyObject {
    /// True when the app has a signed-in account (the old screens' sign-in gate).
    var l18SignedIn: Bool { get }
    func l18TopicNotebook() -> L18TopicNotebook?

    /// `api/activity/publish_precheck` (old `ActivityPublishPrecheckGate`).
    func l18ActivityAccess() async -> L18PublishAccess

    /// Category / template / collaborator rows for the publish forms (old `PublishingService.read` +
    /// `PublishingContracts.options`). `.empty` when the server returns no rows.
    func l18Options(_ kind: L18PublishOptionKind) async -> CheinLoad<[L18PublishOption]>

    /// Whether the merchant topic pages may open for this viewer (merchant center flag, sign-in, merchant role).
    func l18MerchantAccess() async -> L18MerchantAccess

    /// 活动地点 search: the old `ActivityPublishingView` place picker (`PublishingMapKitAdapter.playerPublishing`,
    /// Apple Maps local search). `.empty` when nothing matches, `.failed` when search is unavailable.
    func l18SearchPlaces(_ query: String) async -> CheinLoad<[L18PublishPlace]>
    func l18TopicTemplates(_ query: String) async -> CheinLoad<[L18TopicTemplate]>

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

    /// Uploads one picked photo through the app's player-content uploader (`api/common/uploadOSS`, the MP
    /// `chooseImage` path), centre-cropped to `use`'s ratio. Topic covers / gallery and merchant on-site photos.
    func l18UploadImage(_ image: Data, use: L18ImageUse) async -> L18CoverUploadResult

    /// 主题 (merchant side, `pages/merchant/merchantinfo?topicId`): `MerchantContentService.load(.project(topicID:))`
    /// (`api/project/home`, scope MERCHANT), the old `MerchantContentDocumentView(.project)` join facts.
    func l18MerchantTopic(topicID: Int) async -> CheinLoad<L18MerchantTopicInfo>

    /// 商家报名 target (`pages/merchant/merchantapply?topicId&nodeId`): `.chapters(topicID:)` through a
    /// `MerchantContentCoordinator` plus the merchant's own store (`api/merchant/info`). `.empty` when the topic
    /// is not open for registration, already registered, or the node is not in it.
    func l18MerchantApplyTarget(topicID: Int, nodeID: Int) async -> CheinLoad<L18MerchantApplyTarget>

    /// 提交报名: `MerchantContentCommand.register` prepared and confirmed on the same coordinator (its review,
    /// journal lock and unknown-outcome handling unchanged).
    func l18SubmitMerchantApply(_ draft: L18MerchantApplyDraft) async -> L18MerchantApplyResult

    /// 修改报名 (`merchantapply?id=`): the registration's own read (`.registration(id:)`, `api/registration/merchant/info`)
    /// through a `MerchantContentCoordinator`, gated by `MerchantRegistrationEditEligibility`. `.empty` when it can't
    /// be edited any more.
    func l18MerchantEditSeed(registrationID: Int) async -> CheinLoad<L18MerchantEditSeed>

    /// 保存修改: `MerchantContentCommand.updateRegistration` on the coordinator `l18MerchantEditSeed` loaded (dates and
    /// availability keep the server's values; the old editor's availability picker is not ported).
    func l18SubmitMerchantEdit(registrationID: Int, draft: L18MerchantApplyDraft) async -> L18MerchantApplyResult
}

extension L18PublishData {
    public func l18TopicNotebook() -> L18TopicNotebook? { nil }
    public func l18TopicTemplates(_ query: String) async -> CheinLoad<[L18TopicTemplate]> { .empty }
    public func l18MerchantEditSeed(registrationID: Int) async -> CheinLoad<L18MerchantEditSeed> { .empty }
    public func l18SubmitMerchantEdit(registrationID: Int, draft: L18MerchantApplyDraft) async -> L18MerchantApplyResult {
        .failed(message: nil)
    }
}

/// A registration being edited: its target (topic / chapter / node / places) and the values it was sent with.
public struct L18MerchantEditSeed: Sendable, Equatable {
    public var registrationID: Int
    public var target: L18MerchantApplyTarget
    /// The registered place; also the first entry of `target.places`.
    public var place: L18MerchantPlace
    public var note: String
    public var photoURLs: [String]
    public var limit: String
    /// `yyyy-MM-dd` (read-only in the edit; empty when unknown).
    public var startDay: String
    public var endDay: String

    public init(registrationID: Int, target: L18MerchantApplyTarget, place: L18MerchantPlace, note: String,
                photoURLs: [String], limit: String, startDay: String, endDay: String) {
        self.registrationID = registrationID
        self.target = target
        self.place = place
        self.note = note
        self.photoURLs = photoURLs
        self.limit = limit
        self.startDay = startDay
        self.endDay = endDay
    }
}

/// What an uploaded picture is for (crop ratio + upload `bizType`, as the MP crop sheets).
public enum L18ImageUse: Sendable, Equatable {
    /// 竖版封面 3:4 (`image_3_4`).
    case topicCover
    /// 横版封面 16:9 (`image_16_9`).
    case topicGallery
    /// 承接图片 5:3 (`image_free`).
    case merchantPhoto
}

/// The merchant's side of one topic (`api/project/home`, scope MERCHANT).
public struct L18MerchantTopicInfo: Sendable, Equatable {
    public var topicID: Int
    public var title: String
    public var about: String
    /// First cover URL, empty when the topic has none.
    public var coverURL: String
    /// `yyyy-MM-dd`, empty when unknown.
    public var start: String
    public var end: String
    /// Page state for the join: `normal` (submitted, awaiting the host), `done` (confirmed / running),
    /// `closed` (ended, or a co-op partner without a station), `rejected`.
    public var state: String
    /// Server reason (rejected) or empty.
    public var reason: String
    public var chapterTitle: String
    public var nodeName: String
    public var nodeAddress: String
    /// The registration's node (0 when none).
    public var nodeID: Int
    public var total: Int
    public var verified: Int
    /// The merchant's registration on this topic (0 for chapter / co-op merchants without one).
    public var registrationID: Int = 0
    /// `MerchantRegistrationEditEligibility`: 修改并重新提交 opens the registration edit.
    public var canResubmit: Bool = false

    public init(topicID: Int, title: String, about: String, coverURL: String, start: String, end: String,
                state: String, reason: String, chapterTitle: String, nodeName: String, nodeAddress: String,
                nodeID: Int, total: Int, verified: Int) {
        self.topicID = topicID
        self.title = title
        self.about = about
        self.coverURL = coverURL
        self.start = start
        self.end = end
        self.state = state
        self.reason = reason
        self.chapterTitle = chapterTitle
        self.nodeName = nodeName
        self.nodeAddress = nodeAddress
        self.nodeID = nodeID
        self.total = total
        self.verified = verified
    }
}

/// A place the merchant can host at (their store, or the node's own address).
public struct L18MerchantPlace: Sendable, Equatable {
    public var name: String
    public var address: String
    /// Decimal strings, empty when unknown.
    public var latitude: String
    public var longitude: String

    public init(name: String, address: String, latitude: String, longitude: String) {
        self.name = name
        self.address = address
        self.latitude = latitude
        self.longitude = longitude
    }
}

public struct L18MerchantApplyTarget: Sendable, Equatable {
    public var topicID: Int
    public var nodeID: Int
    public var topicTitle: String
    public var chapterTitle: String
    public var nodeName: String
    /// The merchant's store (`api/merchant/info`), nil when it has none.
    public var shop: L18MerchantPlace?
    public var shopHours: String
    public var shopCoverURL: String
    /// Choices for 承接地点: the store first, then the node's address.
    public var places: [L18MerchantPlace]

    public init(topicID: Int, nodeID: Int, topicTitle: String, chapterTitle: String, nodeName: String,
                shop: L18MerchantPlace?, shopHours: String, shopCoverURL: String, places: [L18MerchantPlace]) {
        self.topicID = topicID
        self.nodeID = nodeID
        self.topicTitle = topicTitle
        self.chapterTitle = chapterTitle
        self.nodeName = nodeName
        self.shop = shop
        self.shopHours = shopHours
        self.shopCoverURL = shopCoverURL
        self.places = places
    }
}

/// The 商家报名 form in wire shape (`MerchantRegistrationContentDraft` + `cooperateDate`).
public struct L18MerchantApplyDraft: Sendable, Equatable {
    public var topicID: Int
    public var nodeID: Int
    public var place: L18MerchantPlace
    public var note: String
    /// Uploaded photo URLs (1–9).
    public var photoURLs: [String]
    /// `yyyy-MM-dd`.
    public var startDay: String
    public var endDay: String
    /// `HH:mm-HH:mm`, empty for 全天.
    public var cooperateDate: String
    /// Empty = no limit.
    public var limit: String

    public init(topicID: Int, nodeID: Int, place: L18MerchantPlace, note: String, photoURLs: [String],
                startDay: String, endDay: String, cooperateDate: String, limit: String) {
        self.topicID = topicID
        self.nodeID = nodeID
        self.place = place
        self.note = note
        self.photoURLs = photoURLs
        self.startDay = startDay
        self.endDay = endDay
        self.cooperateDate = cooperateDate
        self.limit = limit
    }
}

public enum L18MerchantApplyResult: Sendable, Equatable {
    /// The server took the registration (the host confirms it later).
    case submitted(message: String?)
    case signedOut
    /// The form or the loaded topic did not pass the command's own validation.
    case invalid(message: String?)
    /// Rejected by the server or not sent.
    case failed(message: String?)
    /// Sent but the outcome is unknown; the journal keeps the topic locked (no resend).
    case unknown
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

/// Reference to the personal shelf, separate from public-library and activity IDs.
public struct L18TopicTemplate: Sendable, Equatable, Identifiable {
    public let id: Int
    public let scope: UUID
    public let title: String
    public let detail: String
    public let minutes: Int?
    public let players: String
    public init(id: Int, scope: UUID, title: String, detail: String, minutes: Int?, players: String) {
        self.id = id
        self.scope = scope
        self.title = title
        self.detail = detail
        self.minutes = minutes
        self.players = players
    }
}

public struct L18TopicStop: Sendable, Equatable {
    public var name: String
    public var address: String
    public var about: String
    /// Minutes at this stop (`nodeTime`).
    public var minutes: Int
    public let selectedPlace: L18PublishPlace?
    public let selectedTemplate: L18TopicTemplate?
    public var confirmedPlace: L18PublishPlace? {
        guard let selectedPlace, selectedPlace.address == address,
              selectedPlace.latitude != nil, selectedPlace.longitude != nil else { return nil }
        return selectedPlace
    }

    public init(name: String, address: String, about: String, minutes: Int, selectedPlace: L18PublishPlace? = nil,
                selectedTemplate: L18TopicTemplate? = nil) {
        self.name = name
        self.address = address
        self.about = about
        self.minutes = minutes
        self.selectedPlace = selectedPlace
        self.selectedTemplate = selectedTemplate
    }
}

public struct L18TopicChapter: Sendable, Equatable {
    public var title: String
    public var story: String
    public var stops: [L18TopicStop]
    /// 章节奖励 (`rewardText`, one line on the chapter-end card; empty = none).
    public var reward: String

    public init(title: String, story: String, stops: [L18TopicStop], reward: String = "") {
        self.title = title
        self.story = story
        self.stops = stops
        self.reward = reward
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
    /// Uploaded 16:9 cover URLs (`imgArr`), in order.
    public var galleryURLs: [String]

    public init(name: String, about: String, categoryIDs: [Int], coverURL: String?, freeExplore: Bool,
                start: String, end: String, recruitDeadline: String,
                chapters: [L18TopicChapter], tickets: [L18TopicTicket], galleryURLs: [String] = []) {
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
        self.galleryURLs = galleryURLs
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

/// One 活动地点 search result; the activity request sends `name` as `addressName`.
public struct L18PublishPlace: Sendable, Hashable, Codable {
    public var name: String
    public let address: String
    public let latitude: Double?
    public let longitude: Double?

    public init(name: String, address: String) {
        self.name = name
        self.address = address
        self.latitude = nil
        self.longitude = nil
    }

    /// Retain the selected MapKit result as a pair, never a point inferred from address text.
    public init?(name: String, address: String, latitude: Double, longitude: Double) {
        guard latitude != 0, longitude != 0, (-90...90).contains(latitude), (-180...180).contains(longitude) else { return nil }
        self.name = name
        self.address = address.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? name : address
        self.latitude = latitude
        self.longitude = longitude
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

/// Live entry gate for the merchant topic pages. Returns the page state a live viewer sees before any content
/// read — signed-out, not a merchant, or missing-param when the page was opened without its ids — or `"load"`
/// when the page should read its live content. Returns nil when there is no live provider or the page was opened
/// in a prototype state (previews / CheinHost keep the sample topic).
enum L18MerchantGate {
    @MainActor
    static func liveState(page: String, initial: String, params: [String: String] = [:]) async -> String? {
        guard initial == "normal", let data = CheinData.resolve(L18PublishData.self) else { return nil }
        if page == "topic-pricing-partner" { return "missing-param" }
        let access: L18MerchantAccess = await data.l18MerchantAccess()
        switch access {
        case .signedOut:
            return "signed-out"
        case .notMerchant:
            return page == "topic-merchant-apply" ? "not-merchant" : "no-permission"
        case .unavailable:
            return "missing-param"
        case .allowed:
            break
        }
        let topicID: Int = l18ID(params, "topicId", "topic", "id")
        if topicID <= 0 { return "missing-param" }
        // 修改报名 reads its node from the registration itself.
        if page == "topic-merchant-apply", l18ID(params, "registrationId") <= 0, l18ID(params, "nodeId", "node") <= 0 {
            return "missing-param"
        }
        return "load"
    }

    /// The first positive integer among `keys` (MP links use `topicId` / `nodeId`; some callers send `id`).
    static func l18ID(_ params: [String: String], _ keys: String...) -> Int {
        for key in keys {
            if let raw = params[key], let value = Int(raw.trimmingCharacters(in: .whitespaces)), value > 0 { return value }
        }
        return 0
    }
}
