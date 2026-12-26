import SwiftUI
import CheinDesign
import CheinRoute

// MARK: - poi-detail parts (std-poi-detail-1223)
//
// The parts of the place page that the node read (`L03PlaceDetailData`) does not carry: the merchant, 我的进度 (check-in
// and its pending journal), reviews and sources, and which entries may show. The app registers `L03PlaceDetailParts`
// (App/CheinDataL03PlaceDetailPartsLive.swift) with the reads and writes of the old screen `RoamItemDetailView`. A part
// without data from the server is left out; a part whose read failed shows its own short error and 重试.

/// The answer of one part read.
public enum L03PartRead<Value: Equatable & Sendable>: Equatable, Sendable {
    case loaded(Value)
    /// The server has nothing for this part: the part is left out.
    case empty
    /// The read failed: the part shows its own error and 重试; the rest of the page stays.
    case failed
}

/// The public merchant behind a node (`api/merchant/public-detail`). It carries no contact details: the server's
/// public whitelist has no phone, so the page has no phone row.
public struct L03LiveMerchant: Equatable, Sendable {
    public enum Business: Equatable, Sendable { case open, closed, unknown }
    /// 1 = 收费承接, 0 = 免费承接; anything else is unknown and its row is left out.
    public enum Charge: Equatable, Sendable { case paid, free, unknown }
    /// The merchant's explicit feature: an activity (`featuredType` 1 with an id) or the coupon wallet (type 2).
    public enum Featured: Equatable, Sendable { case nothing, activity(Int), couponWallet }

    public let id: Int
    public let name: String?
    public let business: Business
    public let hours: String?
    public let cityRole: String?
    public let tags: [String]
    public let categories: [String]
    public let charge: Charge
    public let address: String?
    /// https photos only, in the server's order; the first is the hero.
    public let photos: [URL]
    public let storyTitle: String?
    public let story: String?
    public let featuredName: String?
    public let featured: Featured

    public init(
        id: Int, name: String?, business: Business, hours: String?, cityRole: String?, tags: [String], categories: [String],
        charge: Charge, address: String?, photos: [URL], storyTitle: String?, story: String?, featuredName: String?,
        featured: Featured
    ) {
        self.id = id
        self.name = L03LivePlaceDetail.clean(name)
        self.business = business
        self.hours = L03LivePlaceDetail.clean(hours)
        self.cityRole = L03LivePlaceDetail.clean(cityRole)
        self.tags = tags.compactMap { L03LivePlaceDetail.clean($0) }
        self.categories = categories.compactMap { L03LivePlaceDetail.clean($0) }
        self.charge = charge
        self.address = L03LivePlaceDetail.clean(address)
        self.photos = photos.filter { $0.scheme?.lowercased() == "https" }
        self.storyTitle = L03LivePlaceDetail.clean(storyTitle)
        self.story = L03LivePlaceDetail.clean(story)
        let featureName = L03LivePlaceDetail.clean(featuredName)
        self.featuredName = featureName
        self.featured = featureName == nil ? .nothing : featured
    }
}

// MARK: 我的进度

/// How the node checks a visit (`validationMethod`, as `RoamPOIActionRows.startCheckIn` routes it).
public enum L03CheckInMethod: Equatable, Sendable {
    /// No evidence beyond the location.
    case plain
    /// 1: an answer or code word typed in.
    case answer
    /// 3 with options: one of the A–D options.
    case choice
    /// 2: a photo.
    case photo
    /// 4: a QR code scanned on site.
    case code
}

public struct L03CheckInOption: Equatable, Sendable, Identifiable {
    public let id: String
    public let text: String

    public init(id: String, text: String) {
        self.id = id
        self.text = text
    }
}

/// The node's check-in rule as the server sends it.
public struct L03CheckInRule: Equatable, Sendable {
    public let method: L03CheckInMethod
    /// `photoRequired`: a photo first, then the method.
    public let photoFirst: Bool
    public let question: String?
    public let options: [L03CheckInOption]
    public let photoNote: String?
    /// The check-in radius in metres, only when the server sends one above 0.
    public let radiusMeters: Int?

    public init(method: L03CheckInMethod, photoFirst: Bool, question: String?, options: [L03CheckInOption], photoNote: String?, radiusMeters: Int?) {
        self.method = method == .choice && options.isEmpty ? .plain : method
        self.photoFirst = photoFirst
        self.question = L03LivePlaceDetail.clean(question)
        self.options = options
        self.photoNote = L03LivePlaceDetail.clean(photoNote)
        self.radiusMeters = radiusMeters.flatMap { $0 > 0 ? $0 : nil }
    }

    public static let plain = L03CheckInRule(method: .plain, photoFirst: false, question: nil, options: [], photoNote: nil, radiusMeters: nil)

    /// The native `poi-challenge` can finish this node. It sends a photo and a quiz option only (`answer` is the option,
    /// `code` is always empty: App `ChallengePOIRequestBuilder`), and opens only for a photo node or a quiz. A node that
    /// also needs a typed answer or a scanned code is finished from 我的进度 (the photo cover, then the answer sheet or
    /// the scanner), so its card stays a plain card and the dock has no 开始挑战 (std-poi-parts-1224, #1026 Open 3).
    var challengeFinishes: Bool {
        switch method {
        case .choice: return true
        case .plain, .photo: return photoFirst
        case .answer, .code: return false
        }
    }

    /// The challenge words of the HTML card line (拍照 · 观察题) that this rule really asks for; empty when neither.
    var challengeParts: [CheinCopy] {
        var parts: [CheinCopy] = []
        if photoFirst || method == .photo { parts.append(L03PartsCopy.photoPart) }
        if method == .choice { parts.append(L03PartsCopy.quizPart) }
        return parts
    }
}

/// What a check-in sends (`completeNode(answer, photoUrl, code)`); empty strings where the method uses none.
public struct L03CheckInEvidence: Equatable, Sendable {
    public var answer: String
    public var photoURL: String
    public var code: String

    public init(answer: String = "", photoURL: String = "", code: String = "") {
        self.answer = answer
        self.photoURL = photoURL
        self.code = code
    }
}

public enum L03CheckInFailure: Equatable, Sendable {
    case locationDenied, locationUnavailable, rejected(String), network, signIn
    /// The server refused the uploaded photo (its words): only a new photo can help.
    case photoRejected(String)
}

/// Sending a failed check-in again.
enum L03CheckInAgain {
    /// An open attempt (the pending journal) takes only a 重新核验; a fresh check-in would be refused without a word.
    static func reusesOpenAttempt(_ snapshot: L03ProgressSnapshot) -> Bool { snapshot.pending }
}

public enum L03CheckInReceipt: Equatable, Sendable {
    case done, already, needRedeem
}

/// 我的进度 as the app's check-in model holds it. Overrides are nil until a write or a reread settled them.
public struct L03ProgressSnapshot: Equatable, Sendable {
    public var completed: Bool?
    public var needRedeem: Bool?
    public var working: Bool
    public var failure: L03CheckInFailure?
    public var receipt: L03CheckInReceipt?
    /// An attempt whose result is not confirmed yet (the pending journal): only 查询 / 重新现场核验 are offered.
    public var pending: Bool
    /// The pending journal cannot be read or written: no check-in is sent.
    public var storageFailed: Bool
    /// After a reread that left the attempt open: true = 尚未显示完成或待核销, false = 还无法确认.
    public var pendingNotShown: Bool?
    /// A reread settled the attempt; the value is `needRedeem`.
    public var recovered: Bool?

    public init(
        completed: Bool? = nil, needRedeem: Bool? = nil, working: Bool = false, failure: L03CheckInFailure? = nil,
        receipt: L03CheckInReceipt? = nil, pending: Bool = false, storageFailed: Bool = false, pendingNotShown: Bool? = nil,
        recovered: Bool? = nil
    ) {
        self.completed = completed
        self.needRedeem = needRedeem
        self.working = working
        self.failure = failure
        self.receipt = receipt
        self.pending = pending
        self.storageFailed = storageFailed
        self.pendingNotShown = pendingNotShown
        self.recovered = recovered
    }
}

/// The check-in of one node. The app subclasses it around its own model (pending journal, location fix, write); the
/// base does nothing, so a page without the subclass shows no check-in.
@MainActor open class L03PlaceProgress: ObservableObject {
    @Published public var snapshot = L03ProgressSnapshot()

    public init() {}

    /// Sends the check-in with this evidence (the location is read once by the app).
    open func checkIn(_ evidence: L03CheckInEvidence) {}
    /// Sends the last evidence again.
    open func retry() {}
    /// 重新现场核验: the next check-in reuses the open attempt.
    open func armReverify() {}
    open func disarmReverify() {}
    /// After 查询当前状态 reread the node: settles or keeps the open attempt.
    open func noteReloaded(completed: Bool, needRedeem: Bool) {}
    /// A photo can be taken and uploaded here (the photo upload is approved).
    open var photoAvailable: Bool { false }
    /// A QR code can be scanned here.
    open var scannerAvailable: Bool { false }
    /// The app's camera and upload for one photo, drawn by the module's photo cover (`L03PhotoCapturePage`). Nil: no
    /// photo check-in here.
    open func photoEngine() -> L03PhotoEngine? { nil }
    /// The app's QR scanner session and camera, drawn by the module's scanner cover (`L03ScannerPage`). Nil: no code
    /// check-in here.
    open func scanEngine() -> L03ScanEngine? { nil }
    /// 打开设置 after the location was denied.
    open func openSettings() {}
}

// MARK: 玩家评价 · 资料来源

public struct L03LiveReview: Equatable, Sendable, Identifiable {
    public let id: String
    public let memberID: Int?
    public let name: String?
    public let time: String?
    /// 1…5, nil when the server sent none.
    public let stars: Int?
    public let text: String

    public init(id: String, memberID: Int?, name: String?, time: String?, stars: Int?, text: String) {
        self.id = id
        self.memberID = memberID
        self.name = L03LivePlaceDetail.clean(name)
        self.time = L03LivePlaceDetail.clean(time)
        self.stars = stars.flatMap { (1...5).contains($0) ? $0 : nil }
        self.text = text
    }
}

/// A cited excerpt (网上怎么说), never shown as a player.
public struct L03LiveQuote: Equatable, Sendable, Identifiable {
    public var id: URL { url }
    public let url: URL
    public let text: String
    public let source: String

    public init(url: URL, text: String, source: String) {
        self.url = url
        self.text = text
        self.source = source
    }
}

public struct L03ExtrasSnapshot: Equatable, Sendable {
    public var reviews: [L03LiveReview]
    /// The review read finished (the empty line waits for it).
    public var reviewsLoaded: Bool
    /// The review read returned no list: 评价暂时无法读取 · 重试.
    public var reviewsFailed: Bool
    /// 写评价 is offered: the place challenge is done and the player has not reviewed it yet.
    public var canWrite: Bool
    public var busy: Bool
    /// The last write's error as the server or the app worded it.
    public var error: String?
    /// Counts reviews that went out, so the page can close the sheet and say 评价已发布.
    public var published: Int
    public var sources: [URL]
    public var credit: String?
    public var quotes: [L03LiveQuote]

    public init(
        reviews: [L03LiveReview] = [], reviewsLoaded: Bool = false, reviewsFailed: Bool = false, canWrite: Bool = false,
        busy: Bool = false, error: String? = nil, published: Int = 0, sources: [URL] = [], credit: String? = nil,
        quotes: [L03LiveQuote] = []
    ) {
        self.reviews = reviews
        self.reviewsLoaded = reviewsLoaded
        self.reviewsFailed = reviewsFailed
        self.canWrite = canWrite
        self.busy = busy
        self.error = error
        self.published = published
        self.sources = sources
        self.credit = L03LivePlaceDetail.clean(credit)
        self.quotes = quotes
    }
}

/// Reviews, 写评价 and sources of one node. The app subclasses it around its review read and write.
@MainActor open class L03PlaceExtras: ObservableObject {
    /// Nil until the first read finished.
    @Published public var snapshot: L03ExtrasSnapshot?

    public init() {}

    open func load() {}
    open func publish(stars: Int, text: String) {}
    /// The player's own review can be deleted here (`api/comment/delete`).
    open var canDeleteReviews: Bool { false }
    /// 删除我的评价: `.done` only when the server accepted it; the review is then gone from `snapshot`.
    open func delete(_ review: L03LiveReview) async -> CheinSafetyResult { .failed(message: nil) }
    /// The review card (its ⋯ 屏蔽 / 举报 is the module's), hidden by the app when the author is blocked. The base keeps it.
    open func review(_ review: L03LiveReview, card: AnyView) -> AnyView { card }
}

/// 删除我的评价 on the live place page.
enum L03OwnReview {
    /// The trash stands only on the player's own review, with the server's id to delete.
    static func deletable(_ review: L03LiveReview, viewerID: Int?, open: Bool) -> Bool {
        guard open, let viewerID, viewerID > 0, review.memberID == viewerID else { return false }
        return (Int(review.id) ?? 0) > 0
    }

    /// The line after it: 评价已删除 only when the server accepted it.
    static func reply(_ result: CheinSafetyResult) -> CheinCopy {
        guard result != .done else { return L03Text.deleted }
        let text = CheinSafety.failureText(result)
        return CheinCopy(zh: text.zh, en: text.en)
    }
}

// MARK: The parts provider

@MainActor
public protocol L03PlaceDetailParts: AnyObject {
    /// The public merchant behind the node.
    func merchant(id: Int) async -> L03PartRead<L03LiveMerchant>
    /// Nil while check-in writes are not approved or the player is signed out: no check-in on the page.
    func progress(poiID: Int) -> L03PlaceProgress?
    /// Nil hides reviews and sources.
    func extras(poiID: Int) -> L03PlaceExtras?
    /// The native `poi-challenge` reads live data: the challenge card and 开始挑战 open it.
    var challengeOpen: Bool { get }
    /// The live city-node code can be issued: 出示据点核销码 opens `citynode-code`; otherwise it is left out.
    var codeOpen: Bool { get }
    /// The activity and coupon pages read live data: 招牌主推 may open them.
    var activityOpen: Bool { get }
    var couponWalletOpen: Bool { get }
    /// The public link (`PublicContentShareLink.poi(id:)`); nil leaves 分享 out.
    func shareURL(poiID: Int) -> URL?
}

enum L03PlaceDetailPartsWire {
    @MainActor static var data: L03PlaceDetailParts? { l03Live(L03PlaceDetailParts.self) }

    /// A 核销码 entry for this place id: previews and the review host keep it; live it needs the code source and a
    /// real node id, or the page could never issue a code.
    @MainActor static func codeEntry(_ poiID: String) -> Bool {
        if CheinData.samplesAllowed { return true }
        return codeEntry(poiID, open: data?.codeOpen == true)
    }

    static func codeEntry(_ poiID: String, open: Bool) -> Bool {
        open && L03PlaceDetailWire.poiID(poiID) != nil
    }
}

/// Words of the live place page that the R4 sample page does not have. Old-screen sentences are kept word for word
/// (Localizable `roam.poi.*`, `roam.citynodeCode.open`, `roam.featured`, `roamEvent.openActivity`).
enum L03PartsCopy {
    static let photoPart = CheinCopy(zh: "拍照", en: "Photo")
    static let quizPart = CheinCopy(zh: "观察题", en: "Observation")
    static let progress = CheinCopy(zh: "我的进度", en: "Your progress")
    static let completed = CheinCopy(zh: "已完成", en: "Completed")
    static let notCompleted = CheinCopy(zh: "尚未完成", en: "Not completed")
    static let checkIn = CheinCopy(zh: "到店打卡", en: "Check in here")
    static let checkInRedeem = CheinCopy(zh: "待核销", en: "Ready to redeem")
    static let checkInFooter = CheinCopy(zh: "打卡只在应用打开时获取一次当前位置，且需要在打卡范围内。", en: "Check-in reads your location once, only while the app is open. You must be within the check-in radius.")
    static let radius = CheinCopy(zh: "打卡半径", en: "Check-in radius")
    static let pendingTitle = CheinCopy(zh: "打卡结果待确认", en: "Check-in result pending")
    static let pendingMessage = CheinCopy(zh: "可查询当前结果，或重新到现场按当前任务核验；旧记录保留到确认完成。", en: "Check the current result, or verify again on site with the current task. The earlier record stays until the result is confirmed.")
    static let storageTitle = CheinCopy(zh: "打卡记录暂时无法读取或保存", en: "Check-in record can't be read or saved right now")
    static let storageMessage = CheinCopy(zh: "本地存储异常，暂不提交打卡。请恢复存储后查询当前状态。", en: "Local storage isn't working, so no check-in is sent. Check the current status once storage is back.")
    static let notShown = CheinCopy(zh: "当前尚未显示完成或待核销，不能据此判断上次请求未执行。", en: "The place doesn't show as completed or ready to redeem yet. That doesn't mean the last request wasn't applied.")
    static let unresolved = CheinCopy(zh: "当前结果还无法确认，请继续查询。", en: "The result can't be confirmed yet. Please check again.")
    static let recoveredRedeem = CheinCopy(zh: "已确认当前待核销", en: "Confirmed: ready to redeem")
    static let recoveredDone = CheinCopy(zh: "已确认当前已完成", en: "Confirmed: completed")
    static let deniedTitle = CheinCopy(zh: "定位未开启", en: "Location is off")
    static let deniedMessage = CheinCopy(zh: "到“设置”里允许定位，就能打卡。只有你点“打卡”时才会读取位置。", en: "Allow location in Settings to check in. We only read it when you tap Check in.")
    static let openSettings = CheinCopy(zh: "打开设置", en: "Open Settings")
    static let locationUnavailable = CheinCopy(zh: "暂时无法获取位置，请重试。", en: "Couldn't get your location. Try again.")
    static let signInNeeded = CheinCopy(zh: "登录后才能收藏或打卡。", en: "Sign in to save or check in.")
    static let actionFailed = CheinCopy(zh: "操作没有完成，请检查网络后重试。", en: "Couldn't finish that. Check your connection and try again.")
    static let receiptRedeem = CheinCopy(zh: "已验证，请到店出示核销码完成。", en: "Verified. Show your code at the venue to redeem.")
    static let receiptAlready = CheinCopy(zh: "你已完成过这一站。", en: "You have already completed this stop.")
    static let receiptDone = CheinCopy(zh: "盖章成功，算你来过", en: "Stamped. You were here.")
    static let answerTitle = CheinCopy(zh: "完成互动", en: "Finish the interaction")
    static let answerHint = CheinCopy(zh: "输入答案 / 暗号", en: "Enter the answer / code word")
    static let code = CheinCopy(zh: "出示据点核销码", en: "Show redemption code")
    static let featured = CheinCopy(zh: "招牌", en: "Signature")
    static let openActivity = CheinCopy(zh: "查看活动详情", en: "View event details")
    static let openWallet = CheinCopy(zh: "查看我的券夹", en: "View my coupon wallet")
    static let brandStory = CheinCopy(zh: "品牌故事", en: "Brand story")
    static let open = CheinCopy(zh: "营业中", en: "Open")
    static let closed = CheinCopy(zh: "已打烊", en: "Closed")
    static let paid = CheinCopy(zh: "收费承接", en: "Paid hosting")
    static let free = CheinCopy(zh: "免费承接", en: "Free to host")
    static let merchantFailed = CheinCopy(zh: "商家信息加载失败 · 轻点重试", en: "Couldn't load shop info · Tap to retry")
    static let reviewsFailed = CheinCopy(zh: "评价加载失败", en: "Couldn’t load reviews")
    static let reviewsEmpty = CheinCopy(zh: "还没有评价。完成挑战后来写第一条。", en: "No reviews yet. Finish the challenge and write the first one.")
    static let player = CheinCopy(zh: "玩家", en: "Player")
    static let writeReview = CheinCopy(zh: "写评价", en: "Write a review")
    static let reviewPublished = CheinCopy(zh: "评价已发布", en: "Review published")
    static let quotes = CheinCopy(zh: "网上怎么说", en: "What people say online")
    static let offline = CheinCopy(zh: "已下线 · 保留历史记录", en: "Offline · history kept")
    static let readSource = CheinCopy(zh: "查看原文", en: "Read source")
    static let sourcesShow = CheinCopy(zh: "资料来源 展开", en: "Sources · Show")
    static let sourcesHide = CheinCopy(zh: "资料来源 收起", en: "Sources · Hide")
    static let challengeDoneToast = CheinCopy(zh: "地点挑战已完成", en: "Place challenge completed")

    static func source(_ index: Int) -> CheinCopy {
        CheinCopy(zh: "来源 \(index)", en: "Source \(index)")
    }

    /// 4.8 分 · 12 条评价: nil without a rating, without the count only the rating.
    static func score(_ rating: String?, count: Int?) -> CheinCopy? {
        guard let rating else { return nil }
        guard let count else { return CheinCopy(zh: "\(rating) 分", en: "★ \(rating)") }
        let word: String = count == 1 ? "review" : "reviews"
        return CheinCopy(zh: "\(rating) 分 · \(count) 条评价", en: "★ \(rating) · \(count) \(word)")
    }

    static func stars(_ count: Int) -> CheinCopy {
        CheinCopy(zh: "\(count) 星", en: "\(count) \(count == 1 ? "star" : "stars")")
    }

    static func meters(_ value: Int) -> CheinCopy {
        CheinCopy(zh: "\(value) 米", en: "\(value) m")
    }
}

#if DEBUG
/// `poi-detail@live` (CheinHost and previews only): scripted, public answers that arrive after the node, so the picture
/// shows every part loading while it is still empty. No player data: the review list answers empty.
@MainActor final class L03LiveSampleParts: L03PlaceDetailParts {
    /// `poi-detail@live-review`: one made-up review with its ⋯.
    private let review: Bool

    init(review: Bool = false) {
        self.review = review
    }

    func merchant(id: Int) async -> L03PartRead<L03LiveMerchant> {
        try? await Task.sleep(nanoseconds: 900_000_000)
        return .loaded(L03LiveMerchant(
            id: id, name: "苏州河书店", business: .open, hours: "10:00–21:00", cityRole: nil, tags: ["书店"],
            categories: ["书店", "咖啡"], charge: .free, address: "北苏州路 470 号", photos: [], storyTitle: nil,
            story: nil, featuredName: nil, featured: .nothing
        ))
    }

    func progress(poiID: Int) -> L03PlaceProgress? { L03LiveSampleProgress() }

    func extras(poiID: Int) -> L03PlaceExtras? { L03LiveSampleExtras(review: review) }

    var challengeOpen: Bool { false }
    var codeOpen: Bool { false }
    var activityOpen: Bool { false }
    var couponWalletOpen: Bool { false }

    func shareURL(poiID: Int) -> URL? { nil }
}

/// 我的进度 whose state arrives late: the row starts as 尚未完成 and the model answers after a second.
@MainActor final class L03LiveSampleProgress: L03PlaceProgress {
    override init() {
        super.init()
        Task { @MainActor [weak self] in
            try? await Task.sleep(nanoseconds: 1_100_000_000)
            self?.snapshot = L03ProgressSnapshot(completed: false, needRedeem: false)
        }
    }
}

/// Reviews that answer late: empty (no player data in a picture), or one made-up review for `@live-review`.
@MainActor final class L03LiveSampleExtras: L03PlaceExtras {
    private let review: Bool

    init(review: Bool = false) {
        self.review = review
        super.init()
    }

    override func load() {
        let reviews = review
            ? [L03LiveReview(id: "1", memberID: 9001, name: "林野", time: "12月20日", stars: 5, text: "二楼靠窗的位置很好，题目也有意思。")]
            : []
        Task { @MainActor [weak self] in
            try? await Task.sleep(nanoseconds: 1_300_000_000)
            self?.snapshot = L03ExtrasSnapshot(reviews: reviews, reviewsLoaded: true)
        }
    }
}
#endif
