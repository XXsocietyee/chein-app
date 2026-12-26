import CheinDesign
import CheinRoute
import Foundation

// publish-topic (ui2 1222): how the page saves and sends a route. The app's provider (`L18PublishLive`,
// App/CheinDataL18TopicSendLive.swift) does the work through the project editor's own coordinator; previews,
// CheinHost and tests resolve no provider (or a test double) and keep the prototype behaviour.

/// Where a saved draft is kept.
public enum L18TopicDraftPlace: String, Sendable, Equatable, Codable {
    case device
    case cloud
}

/// A saved draft the page can offer when it opens.
public struct L18TopicSavedDraft: Sendable, Equatable {
    /// The page's own form (`L18TopicForm.archive`), never holding the real name or the ID number.
    public var page: Data?
    /// The same draft in wire shape, for when `page` can't be read back (an older form version).
    public var draft: L18TopicDraft
    public var place: L18TopicDraftPlace
    /// The cloud draft's topic id (nil for a draft kept on this device only).
    public var topicID: Int?
    /// The theme values the page can show of the stored route.
    public var stored: L18TopicStoredTheme

    public init(page: Data?, draft: L18TopicDraft, place: L18TopicDraftPlace, topicID: Int?, stored: L18TopicStoredTheme = .newRoute) {
        self.page = page
        self.draft = draft
        self.place = place
        self.topicID = topicID
        self.stored = stored
    }
}

public enum L18TopicDraftSaveResult: Sendable, Equatable {
    /// Saved; `place` is where it is kept now (`.device` when the cloud copy was not confirmed).
    case saved(L18TopicDraftPlace, topicID: Int?)
    case signedOut
    /// Nothing was saved.
    case failed
}

/// The publishing steps, in order. A retry continues from the step that did not complete.
public enum L18TopicStep: String, Sendable, Equatable {
    case identity
    case draft
    case country
    case publish
}

/// What `publish-status` says after sending (`sale.onSale`, `sale.nextStepCode`).
public enum L18TopicOutcome: String, Sendable, Equatable {
    /// On sale.
    case published
    /// `PROJECT_REVIEW`, `SALE_REVIEW`, or anything not on sale yet.
    case inReview
    /// `PRICING_NEEDED`.
    case pricingNeeded
    /// `RECRUITING`.
    case recruiting
}

/// One `publish-check` line, decided by its `code` (never by its text).
public struct L18TopicProblem: Sendable, Equatable {
    public var code: String?
    /// The stop it names, as the page's stop key (`s<nodeId>`), when it names one.
    public var stopID: String?
    /// The server's own text, shown only for a code the page doesn't know.
    public var message: String

    public init(code: String?, stopID: String? = nil, message: String = "") {
        self.code = code
        self.stopID = stopID
        self.message = message
    }

    /// The page sets the sale dates itself; this one came back after it did.
    public static let datesCode = "SALE_DATES_INVALID"
    public static let clubCode = "SALE_CLUB_REQUIRED"
}

public enum L18TopicSendResult: Sendable, Equatable {
    case sent(L18TopicOutcome, topicID: Int)
    /// The review refused the route; `reason` is the server's own text.
    case refused(reason: String?, topicID: Int)
    /// `publish-check` listed problems; nothing was sent. `topicID` is nil when the page's own check stopped it first.
    case problems([L18TopicProblem], topicID: Int?)
    case signedOut
    /// The editor's own validation stopped it; each line names a field (zh).
    case invalid(missing: [String])
    /// Not allowed for this account or build; `message` is the reason when there is one.
    case blocked(message: String?)
    /// `step` did not complete; the draft stays and a retry continues from `step`. `topicID` is the cloud draft
    /// created so far (the page sends it back on the retry, so no second route is created).
    case failed(step: L18TopicStep, topicID: Int?, network: Bool, message: String?)
    /// `step` was sent but its answer is unknown. Never shown as failed or as sent.
    case unconfirmed(step: L18TopicStep, topicID: Int?)
    /// A priced route needs the publisher's registration first.
    case identityNeeded
    /// This route opened view only.
    case readOnly
}

/// 发布者实名 status for the signed-in account.
public enum L18PublisherIdentityStatus: Sendable, Equatable {
    /// Outside mainland China, or this build has no registration.
    case notRequired
    case registered
    case unregistered
    /// This account can't register here (no access for its role or build).
    case unavailable
    case failed(network: Bool)
    /// An earlier registration's answer is unknown; no second registration is sent.
    case unconfirmed
}

/// The registration form. Never logged, never stored: its descriptions are redacted.
public struct L18PublisherRegistration: Sendable, CustomStringConvertible, CustomDebugStringConvertible, CustomReflectable {
    public var name: String
    public var idNumber: String
    public var consent: Bool

    public init(name: String, idNumber: String, consent: Bool) {
        self.name = name
        self.idNumber = idNumber
        self.consent = consent
    }

    public var description: String { "L18PublisherRegistration(redacted)" }
    public var debugDescription: String { description }
    public var customMirror: Mirror { Mirror(self, children: [:]) }
}

public enum L18PublisherRegisterResult: Sendable, Equatable {
    case registered
    /// The server refused (input or consent).
    case rejected
    case failed(network: Bool)
    /// Sent, answer unknown: no second registration until the status is read again.
    case unconfirmed
    case unavailable
    case signedOut
}

/// The consent wording, as the app's registration view shows it (a legal text: kept complete).
public struct L18PublisherConsent: Sendable, Equatable {
    public var text: CheinCopy

    public init(text: CheinCopy) {
        self.text = text
    }

    /// Same words as `consent` in Resources/PublisherIdentityRegistration.xcstrings.
    public static let standard = L18PublisherConsent(text: CheinCopy(
        zh: "我单独同意向城瘾提供真实姓名与身份证号，仅用于发布人身份核验，不对外展示。",
        en: "I separately consent to providing my real name and ID number to Chein solely for publisher identity checks, without public display."))
}

/// An existing route opened in publish-topic (`topicId`): its loaded content in wire shape.
public struct L18TopicEditSeed: Sendable, Equatable {
    public var topicID: Int
    public var draft: L18TopicDraft
    /// The route is still a cloud draft (publishing it is the draft's first publish).
    public var isCloudDraft: Bool
    /// Approved, not on sale, start in the future: only name, subtitle, description, cover, pictures and category change.
    public var limited: Bool
    /// The page can't edit everything in this route without losing content: it opens view only.
    public var readOnly: Bool
    /// A saved page form for this route (restored instead of `draft` when present).
    public var page: Data?
    /// `page` is what the last cloud save sent: nothing in it is unsaved.
    public var pageSaved: Bool
    /// The theme values the page can show of the stored route (a nil value: its control is hidden).
    public var stored: L18TopicStoredTheme

    public init(topicID: Int, draft: L18TopicDraft, isCloudDraft: Bool, readOnly: Bool, limited: Bool = false, page: Data? = nil, pageSaved: Bool = false,
                stored: L18TopicStoredTheme = .unknown) {
        self.stored = stored
        self.topicID = topicID
        self.draft = draft
        self.isCloudDraft = isCloudDraft
        self.limited = limited
        self.readOnly = readOnly
        self.page = page
        self.pageSaved = pageSaved
    }
}

extension L18PublishData {
    public var l18AccountKey: String? { nil }
    public func l18PublisherIdentity() async -> L18PublisherIdentityStatus { .notRequired }
    public func l18PublisherConsentText() -> L18PublisherConsent { .standard }
    public func l18RegisterPublisher(_ registration: L18PublisherRegistration) async -> L18PublisherRegisterResult { .unavailable }
    public func l18TopicNeedsIdentity(_ draft: L18TopicDraft) -> Bool { false }
    public func l18SavedTopicDraft() async -> L18TopicSavedDraft? { nil }
    public func l18SaveTopicDraft(_ draft: L18TopicDraft, page: Data, topicID: Int?, loaded: L18TopicDraft?) async -> L18TopicDraftSaveResult {
        .failed
    }
    public func l18DiscardSavedTopicDraft(topicID: Int?) async {}
    public func l18SendTopic(_ draft: L18TopicDraft, page: Data, countryCode: String?, topicID: Int?,
                             loaded: L18TopicDraft?) async -> L18TopicSendResult {
        .blocked(message: nil)
    }
    public func l18TopicEditSeed(topicID: Int) async -> CheinLoad<L18TopicEditSeed> { .empty }
    public func l18OwnedClubs() async -> CheinLoad<[L18PublishOption]> { .empty }
    public func l18SourceNotes(topicID: Int) async -> Int { 0 }
}

/// Page-side rules for publish-topic's saving and sending (kept out of the view so they can be tested).
enum L18TopicSend {
    /// `publish-topic?topicId=` (or `id=` when the link carries no `clubId`: the club page sends its own id as `id`).
    static func topicID(_ params: [String: String]) -> Int? {
        if let id = positive(params["topicId"]) { return id }
        if params["clubId"] == nil, let id = positive(params["id"]) { return id }
        return nil
    }

    private static func positive(_ raw: String?) -> Int? {
        guard let raw, let value = Int(raw.trimmingCharacters(in: .whitespaces)), value > 0 else { return nil }
        return value
    }

    /// The route's one country for `place-country`: the picked places' country, else the account's storefront
    /// (`L18TopicPass.country`, the same rule that makes a route a pass route). Nil when neither is known. An opened
    /// existing route passes no storefront: its country changes only through a picked place.
    static func countryCode(of draft: L18TopicDraft, storefront: String?) -> String? {
        let codes: [String] = draft.chapters.flatMap { chapter in chapter.stops.compactMap { $0.countryCode } }
        return L18TopicPass.country(placeCodes: codes, storefront: storefront)
    }

    /// 发布到创意广场 is offered only where a send carries it. A live publish always creates a cloud draft first, and the
    /// server posts to the plaza at a plain create only: no live send carries it, so a live page has no switch.
    static func offersCreativePlaza(live: Bool) -> Bool { !live }

    /// The words after 保存草稿: they say where the draft is now, never the cloud when only the device has it.
    static func savedWords(_ place: L18TopicDraftPlace) -> CheinCopy {
        switch place {
        case .device: return CheinCopy(zh: "已保存到本机", en: "Saved on this device")
        case .cloud: return CheinCopy(zh: "已保存到云端", en: "Saved to the cloud")
        }
    }

    /// The name-row save chip.
    static func chipWords(_ place: L18TopicDraftPlace?) -> CheinCopy {
        switch place {
        case .cloud: return CheinCopy(zh: "已存云端", en: "Saved to cloud")
        case .device: return CheinCopy(zh: "已存本机", en: "Saved on this device")
        case nil: return CheinCopy(zh: "未保存", en: "Not saved")
        }
    }

    /// The draft banner after 保存草稿.
    static func bannerWords(_ place: L18TopicDraftPlace) -> CheinCopy {
        switch place {
        case .device: return CheinCopy(zh: "草稿已保存到本机", en: "Draft saved on this device")
        case .cloud: return CheinCopy(zh: "草稿已保存到云端", en: "Draft saved to the cloud")
        }
    }

    static func stepWords(_ step: L18TopicStep) -> CheinCopy {
        switch step {
        case .identity: return CheinCopy(zh: "实名登记", en: "Identity registration")
        case .draft: return CheinCopy(zh: "云端草稿", en: "Cloud draft")
        case .country: return CheinCopy(zh: "国家或地区", en: "Country or region")
        case .publish: return CheinCopy(zh: "发布", en: "Publishing")
        }
    }

    /// The failed banner's line: which step did not complete.
    static func failureWords(step: L18TopicStep, network: Bool, message: String?) -> CheinCopy {
        if network { return CheinCopy(zh: "网络异常", en: "Network error") }
        let name = stepWords(step)
        let reason: CheinCopy = L18Reason.words(message, else: CheinCopy(zh: "", en: ""))
        return CheinCopy(zh: reason.zh.isEmpty ? "\(name.zh)未成功，请重试" : "\(name.zh)未成功：\(reason.zh)",
                         en: reason.en.isEmpty ? "\(name.en) didn't complete. Try again." : "\(name.en) didn't complete: \(reason.en)")
    }

    /// The not-confirmed banner: one title, one line, one action (查看结果). Never "failed", never "sent".
    static func unconfirmedWords(_ step: L18TopicStep) -> (title: CheinCopy, line: CheinCopy) {
        let name = stepWords(step)
        return (CheinCopy(zh: "未确认", en: "Not confirmed"),
                CheinCopy(zh: "\(name.zh)结果未确认", en: "\(name.en) result not confirmed"))
    }

    /// The result banner after sending.
    static func outcomeWords(_ outcome: L18TopicOutcome) -> (title: CheinCopy, line: CheinCopy, tag: CheinCopy) {
        switch outcome {
        case .published:
            return (CheinCopy(zh: "已发布", en: "Published"),
                    CheinCopy(zh: "路线已公开并开售", en: "The route is public and on sale"),
                    CheinCopy(zh: "已发布", en: "Published"))
        case .inReview:
            return (CheinCopy(zh: "审核中", en: "In review"),
                    CheinCopy(zh: "审核通过后公开", en: "Public once approved"),
                    CheinCopy(zh: "审核中", en: "In review"))
        case .pricingNeeded:
            return (CheinCopy(zh: "待定价", en: "Pricing needed"),
                    CheinCopy(zh: "定价后开售", en: "On sale once priced"),
                    CheinCopy(zh: "待定价", en: "Pricing needed"))
        case .recruiting:
            return (CheinCopy(zh: "招募中", en: "Recruiting"),
                    CheinCopy(zh: "招募完成后开售", en: "On sale once recruiting ends"),
                    CheinCopy(zh: "招募中", en: "Recruiting"))
        }
    }

    /// Refused: 未通过, the server's reason, and one action (修改).
    static func refusedWords(_ reason: String?) -> (title: CheinCopy, line: CheinCopy, action: CheinCopy) {
        let line: CheinCopy
        if let reason, !reason.isEmpty { line = CheinCopy(zh: reason, en: reason) } else { line = CheinCopy(zh: "修改后重新发布", en: "Edit and publish again") }
        return (CheinCopy(zh: "未通过", en: "Not approved"), line, CheinCopy(zh: "修改", en: "Edit"))
    }

    /// Where a picture of the page stands.
    enum PictureSpot: Equatable {
        case cover, wideCover
        case stop(chapter: Int, index: Int, name: String)
        case story(chapter: Int, title: String)
        case unknown
    }

    static let pictureSourceCode = "ASSET_LICENSE_MISSING"

    /// The stored picture a line names (`media-asset:<number>`), nil when it names none.
    static func pictureKey(_ message: String) -> String? {
        guard let hit = message.range(of: "media-asset:[0-9]+", options: .regularExpression) else { return nil }
        return String(message[hit])
    }

    /// A picture the server holds: a link, a site path or a stored picture. A stored theme's cover in any of these stays
    /// as it is on save; only the prototype's sample files are left out.
    static func isStoredPicture(_ reference: String) -> Bool {
        reference.hasPrefix("http") || reference.hasPrefix("/") || pictureKey(reference) == reference
    }

    static func namesPicture(_ problem: L18TopicProblem) -> Bool {
        problem.code == pictureSourceCode || pictureKey(problem.message) != nil
    }

    /// Finds the named picture among the page's own; one that is not on the page (a template's, say) is `unknown`.
    static func pictureSpot(_ problem: L18TopicProblem, in form: TopicEditorScreen.Draft) -> PictureSpot {
        guard let key = pictureKey(problem.message) else { return .unknown }
        if form.coverV == key { return .cover }
        if form.coversH.contains(key) { return .wideCover }
        for (chapter, row) in form.chapters.enumerated() {
            if let index = row.nodes.firstIndex(where: { $0.photoURL == key }) {
                return .stop(chapter: chapter, index: index, name: row.nodes[index].name)
            }
            if row.blocks.contains(where: { $0.type == "image" && $0.url == key }) { return .story(chapter: chapter, title: row.title) }
        }
        return .unknown
    }

    /// A picture without a source on record: which one.
    /// The server took the theme and only notes that some files have no source on record.
    static func sourceNote(_ count: Int) -> CheinCopy? {
        guard count > 0 else { return nil }
        return CheinCopy(zh: "\(count) 个素材的来源待确认", en: count == 1 ? "1 file has no source on record" : "\(count) files have no source on record")
    }

    static func pictureWords(_ spot: PictureSpot) -> CheinCopy {
        func line(_ zh: String, _ en: String) -> CheinCopy {
            CheinCopy(zh: "\(zh)缺少来源说明", en: "\(en) has no source on record")
        }
        switch spot {
        case .cover: return line("竖版封面", "The vertical cover")
        case .wideCover: return line("横版封面", "The landscape cover")
        case .stop(_, _, let name):
            return name.isEmpty ? line("节点图片", "A stop's picture") : line("节点「\(name)」的图片", "The picture of “\(name)”")
        case .story(_, let title):
            return title.isEmpty ? line("故事流图片", "A story picture") : line("「\(title)」的故事图片", "A story picture in “\(title)”")
        case .unknown: return line("有一张图片", "A picture")
        }
    }

    /// Our own words for a `publish-check` code; a code we don't know shows its reason in Chinese, else a general line.
    static func problemWords(_ problem: L18TopicProblem) -> CheinCopy {
        switch problem.code ?? "" {
        case L18TopicProblem.datesCode, "SALE_DATES_MISSING", "SALE_END_MISSING", "SALE_END_AFTER_ROUTE_END", "SALE_END_PASSED":
            return CheinCopy(zh: "有效期无效，请重试", en: "Dates not valid. Try again.")
        case L18TopicProblem.clubCode:
            return CheinCopy(zh: "请选择归属俱乐部", en: "Choose the owning club")
        case "NODE_COUNTRY_REQUIRED":
            return CheinCopy(zh: "请为节点选择地点", en: "Pick a place for the stop")
        case "NODE_POSITION_OUTSIDE_COUNTRY", "NODE_POSITION_INVALID":
            return CheinCopy(zh: "节点位置无效，请重新选择地点", en: "This stop's place isn't valid. Pick it again.")
        case "NODE_TIMEZONE_REQUIRED":
            return CheinCopy(zh: "无法确认节点所在时区，请重试或重新选择地点", en: "Couldn't confirm this stop's time zone. Try again or pick its place again.")
        case "QUESTION_UNANSWERABLE":
            return CheinCopy(zh: "题目无法作答，请补全题目、选项和正确答案",
                             en: "Players can't answer this stop yet. Add a question, at least two choices and the correct answer.")
        case "STOP_NOT_COMPLETABLE":
            return CheinCopy(zh: "玩家无法完成该节点，请更换玩法", en: "Players can't finish this stop. Choose another way to play.")
        default:
            return L18Reason.words(problem.message, else: CheinCopy(zh: "这一项还需修改，请修改后重试", en: "This needs a change. Edit it and try again."))
        }
    }

    /// What the page opens for a code: the club row, a stop's place, a stop, or nothing.
    enum ProblemPlace: Equatable { case club, place(stopID: String?), stop(stopID: String?), nothing }

    static func problemPlace(_ problem: L18TopicProblem) -> ProblemPlace {
        switch problem.code ?? "" {
        case L18TopicProblem.clubCode: return .club
        case "NODE_COUNTRY_REQUIRED", "NODE_POSITION_OUTSIDE_COUNTRY", "NODE_POSITION_INVALID", "NODE_TIMEZONE_REQUIRED":
            return .place(stopID: problem.stopID)
        case "QUESTION_UNANSWERABLE", "STOP_NOT_COMPLETABLE": return .stop(stopID: problem.stopID)
        default: return .nothing
        }
    }

    /// The key of a loaded route: the account and the topic id (0 for a new route). Nil without an account.
    static func routeKey(account: String?, topicID: Int?) -> String? {
        guard let account, !account.isEmpty else { return nil }
        return "\(account):\(topicID ?? 0)"
    }

    /// True when this page has already loaded the route for this account and topic (back from a pushed page): it is
    /// not read again and no saved draft is offered again. A read that did not finish left no key.
    static func routeLoaded(_ loadedKey: String?, account: String?, topicID: Int?) -> Bool {
        guard let loadedKey, let key = routeKey(account: account, topicID: topicID) else { return false }
        return loadedKey == key
    }

    /// 归属俱乐部: the club the page holds after the author's own clubs are read. `owned` nil = the read failed.
    /// - A failed read changes nothing.
    /// - A route opened by id keeps its stored club, always (only the author's pick changes it); an opened pass route
    ///   without a club gets the single owned club filled in.
    /// - A new route keeps a pick that is still owned, else gets the single owned club, else none.
    static func club(current: String, owned: [L18PublishOption]?, opened: Bool, pass: Bool) -> String {
        guard let owned else { return current }
        if opened {
            if !current.isEmpty { return current }
            return pass && owned.count == 1 ? String(owned[0].id) : ""
        }
        if owned.contains(where: { String($0.id) == current }) { return current }
        return owned.count == 1 ? String(owned[0].id) : ""
    }

    /// A status the page could not read (or a registration not confirmed): neither registered nor unregistered.
    static func identityUnknown(_ status: L18PublisherIdentityStatus) -> Bool {
        switch status {
        case .failed, .unconfirmed: return true
        case .notRequired, .registered, .unregistered, .unavailable: return false
        }
    }

    static func identityWords(_ status: L18PublisherIdentityStatus) -> CheinCopy? {
        switch status {
        case .registered: return CheinCopy(zh: "已实名登记", en: "Registered")
        case .unavailable: return CheinCopy(zh: "当前账号无法实名登记", en: "This account can't register")
        case .failed(let network):
            return network ? CheinCopy(zh: "网络异常", en: "Network error") : CheinCopy(zh: "实名状态未读取，请重试", en: "Status not read. Try again.")
        case .unconfirmed: return CheinCopy(zh: "实名登记未确认", en: "Registration not confirmed")
        case .notRequired, .unregistered: return nil
        }
    }

    static func registerWords(_ result: L18PublisherRegisterResult) -> CheinCopy {
        switch result {
        case .registered: return CheinCopy(zh: "已实名登记", en: "Registered")
        case .rejected: return CheinCopy(zh: "实名登记未成功，请重试", en: "Registration didn't complete. Try again.")
        case .failed(let network):
            return network ? CheinCopy(zh: "网络异常", en: "Network error") : CheinCopy(zh: "实名登记未成功，请重试", en: "Registration didn't complete. Try again.")
        case .unconfirmed: return CheinCopy(zh: "实名登记未确认", en: "Registration not confirmed")
        case .unavailable: return CheinCopy(zh: "当前账号无法实名登记", en: "This account can't register")
        case .signedOut: return CheinCopy(zh: "请先登录", en: "Sign in first")
        }
    }
}

/// One publish-topic visit's live route: which topic the page's draft is bound to (its cloud draft or the opened
/// route), where its draft is kept, the last publishing answer and the account it belongs to. Not observed: the
/// page mirrors what it shows into its own state after each call.
@MainActor final class L18TopicLive {
    let data: any L18PublishData
    /// The cloud draft created for this draft, or the existing route opened with its id.
    private(set) var topicID: Int?
    /// The existing route as the page loaded it (nil for a route the page created).
    private(set) var loaded: L18TopicDraft?
    private(set) var place: L18TopicDraftPlace?
    private(set) var outcome: L18TopicOutcome?
    /// The review's refusal reason (`.some(nil)`: refused without a reason).
    private(set) var refusal: String??
    /// Approved route: only its listing fields may change.
    private(set) var limited = false
    /// A step whose answer is unknown.
    private(set) var unconfirmed: L18TopicStep?
    private(set) var readOnly = false
    private(set) var cloudDraft = false
    private(set) var identity: L18PublisherIdentityStatus?
    private var account: String?
    /// Opened with a route id: nothing is saved or sent before that route's content is loaded.
    private let opened: Bool

    init(data: any L18PublishData, topicID: Int?) {
        self.data = data
        self.topicID = topicID
        opened = topicID != nil
        account = data.l18AccountKey
    }

    /// The page may save and send: not view only, and an opened route's content is loaded.
    var writable: Bool { !readOnly && (!opened || loaded != nil) }

    /// True once when the signed-in account differs from the one this visit started with: the visit then forgets the
    /// route, its draft place and the identity status (the page clears the identity fields).
    func accountChanged() -> Bool {
        let now = data.l18AccountKey
        guard now != account else { return false }
        account = now
        if loaded == nil { topicID = nil }
        place = nil
        outcome = nil
        refusal = nil
        unconfirmed = nil
        identity = nil
        return true
    }

    /// A saved draft the user chose to continue.
    func adopt(_ saved: L18TopicSavedDraft) {
        topicID = saved.topicID
        place = saved.place
        cloudDraft = saved.place == .cloud
    }

    /// An existing route opened with its id; `echo` is the page's own wire shape of it right after loading.
    func adopt(_ seed: L18TopicEditSeed, echo: L18TopicDraft) {
        topicID = seed.topicID
        loaded = echo
        readOnly = seed.readOnly
        limited = seed.limited
        cloudDraft = seed.isCloudDraft
        place = seed.isCloudDraft ? .cloud : nil
    }

    /// The page started over (清空本地草稿 on a new route): nothing is bound any more.
    func forgetDraft() {
        if loaded == nil {
            topicID = nil
            cloudDraft = false
        }
        place = nil
    }

    func save(_ draft: L18TopicDraft, form: TopicEditorScreen.Draft) async -> L18TopicDraftSaveResult {
        guard writable else { return .failed }
        let result = await data.l18SaveTopicDraft(draft, page: L18TopicForm.archive(form), topicID: topicID, loaded: loaded)
        if case .saved(let kept, let id) = result {
            place = kept
            if let id {
                topicID = id
                if kept == .cloud { cloudDraft = true }
            }
        }
        return result
    }

    func send(_ draft: L18TopicDraft, form: TopicEditorScreen.Draft) async -> L18TopicSendResult {
        guard writable else { return .readOnly }
        let result = await data.l18SendTopic(draft, page: L18TopicForm.archive(form), countryCode: L18TopicSend.countryCode(of: draft, storefront: loaded == nil ? data.l18StorefrontCountry : nil),
                                             topicID: topicID, loaded: loaded)
        switch result {
        case .sent(let value, let id):
            outcome = value
            refusal = nil
            topicID = id
            unconfirmed = nil
            cloudDraft = false
        case .refused(let reason, let id):
            outcome = nil
            refusal = .some(reason)
            topicID = id
            unconfirmed = nil
            cloudDraft = false
        case .problems(_, let id):
            if let id { topicID = id }
            unconfirmed = nil
        case .failed(_, let id, _, _):
            if let id { topicID = id }
            unconfirmed = nil
        case .unconfirmed(let step, let id):
            if let id { topicID = id }
            unconfirmed = step
        case .signedOut, .invalid, .blocked, .identityNeeded, .readOnly:
            break
        }
        return result
    }

    func readIdentity() async -> L18PublisherIdentityStatus {
        let status = await data.l18PublisherIdentity()
        identity = status
        return status
    }

    /// Registers once with what the page holds; the page clears the fields after any answer.
    func register(name: String, idNumber: String, consent: Bool) async -> L18PublisherRegisterResult {
        guard consent else { return .rejected }
        let result = await data.l18RegisterPublisher(L18PublisherRegistration(name: name, idNumber: idNumber, consent: true))
        switch result {
        case .registered: identity = .registered
        case .unconfirmed: identity = .unconfirmed
        case .signedOut, .unavailable, .rejected, .failed: break
        }
        return result
    }

    /// Whether this draft needs the registration and still lacks it.
    func needsRegistration(_ draft: L18TopicDraft) -> Bool {
        guard data.l18TopicNeedsIdentity(draft) else { return false }
        return identity != .registered && identity != .notRequired
    }
}

/// The reason of a refused write: the server's (or the app's own) sentence when a reader can use it, else our general
/// line. A Chinese sentence is for the Chinese page only; a code or a raw error never shows.
enum L18Reason {
    static func words(_ message: String?, else general: CheinCopy) -> CheinCopy {
        let text: String = (message ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        // The refusal of a template or a live theme: the code stands in the message itself, without the file.
        if text.contains(L18TopicSend.pictureSourceCode) { return L18TopicSend.pictureWords(.unknown) }
        let low: String = text.lowercased()
        guard !text.isEmpty, text.count <= 80, !low.contains("exception"), !low.contains("error"), !hasKey(text) else { return general }
        if hasChinese(text) { return CheinCopy(zh: text, en: general.en) }
        guard let first = text.first, first.isUppercase, text.contains(" "), !text.contains("(") else { return general }
        return CheinCopy(zh: general.zh, en: text)
    }

    /// True when the text carries a server key (`media-asset:12`, `SALE_DATES_MISSING`): it says nothing to an author.
    static func hasKey(_ text: String) -> Bool {
        text.range(of: "media-asset:[0-9]|[A-Z][A-Z0-9]*_[A-Z0-9_]+", options: .regularExpression) != nil
    }

    /// True when the text holds a CJK ideograph.
    static func hasChinese(_ text: String) -> Bool {
        text.unicodeScalars.contains { (scalar: Unicode.Scalar) -> Bool in
            (0x3400...0x4DBF).contains(scalar.value) || (0x4E00...0x9FFF).contains(scalar.value)
        }
    }
}
