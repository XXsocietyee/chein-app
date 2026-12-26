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

    /// The player's market as an ISO code (`RegionalLaunchConfiguration.storefrontMarket`: `CN` / `US`), nil when unknown.
    /// publish-topic uses it for the route's country until a place is picked.
    var l18StorefrontCountry: String? { get }

    /// `api/activity/publish_precheck` (old `ActivityPublishPrecheckGate`).
    func l18ActivityAccess() async -> L18PublishAccess

    /// Category / template / collaborator rows for the publish forms (old `PublishingService.read` +
    /// `PublishingContracts.options`). `.empty` when the server returns no rows.
    func l18Options(_ kind: L18PublishOptionKind) async -> CheinLoad<[L18PublishOption]>

    /// 时长 choices of a template in minutes (the old template editor's `app_template_duration` dictionary), in the
    /// server's order. Not offered (`.empty`) where no such read exists.
    func l18TemplateDurations() async -> CheinLoad<[Int]>

    /// Whether the merchant topic pages may open for this viewer (merchant center flag, sign-in, merchant role).
    func l18MerchantAccess() async -> L18MerchantAccess

    /// 活动地点 search: the old `ActivityPublishingView` place picker (`PublishingMapKitAdapter.playerPublishing`,
    /// Apple Maps local search). `.empty` when nothing matches, `.failed` when search is unavailable.
    func l18SearchPlaces(_ query: String) async -> CheinLoad<[L18PublishPlace]>

    /// 发布活动 submit through the existing publishing service (prepare + submit).
    func l18SubmitActivity(_ draft: L18ActivityDraft) async -> L18PublishWriteResult

    /// The server takes the place's zone with the times (its `clubEventTimezone` switch). False: times as today.
    func l18PlaceTimes() async -> Bool

    /// 编辑 of one of the account's own events (`api/activity/info`, `api/activity/update`).
    func l18LoadActivity(id: Int) async -> L18ActivityLoad
    /// `.published` = stored. After `.unknown` the same form may be saved again; the server stores it once.
    func l18SaveActivity(id: Int, draft: L18ActivityDraft) async -> L18PublishWriteResult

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

    /// 故事流 audio: one picked MP3 / M4A / AAC file (≤ 10 MB, `L18TopicAudio`) through the mini-program's plain
    /// upload (`api/common/uploadOSS`, `fileType` + `fileName` + file). `fileName` keeps the picked file's name.
    func l18UploadAudio(_ audio: Data, fileName: String) async -> L18CoverUploadResult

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

    // publish-topic saving and sending (types and defaults in L18TopicSend.swift).

    /// After a send: how many files `publish-check` only warns about (no source on record). 0 when it can't be read.
    func l18SourceNotes(topicID: Int) async -> Int

    /// Changes when the signed-in account changes (nil when signed out).
    var l18AccountKey: String? { get }
    /// `api/publisher/identity/status` for the signed-in account.
    func l18PublisherIdentity() async -> L18PublisherIdentityStatus
    /// The consent wording of the app's registration view.
    func l18PublisherConsentText() -> L18PublisherConsent
    /// `api/publisher/identity` with name, ID number and the explicit consent. Nothing of it is kept.
    func l18RegisterPublisher(_ registration: L18PublisherRegistration) async -> L18PublisherRegisterResult
    /// The route has a price (`ProjectEditIdentityRule.requiresIdentity`).
    func l18TopicNeedsIdentity(_ draft: L18TopicDraft) -> Bool
    /// The draft saved for a new route on this account (device or cloud), offered when publish-topic opens.
    func l18SavedTopicDraft() async -> L18TopicSavedDraft?
    /// 保存草稿: this device first, then the cloud draft when the route can have one. `topicID` is the route's cloud
    /// draft or the existing route; `loaded` is the route as the page loaded it (fields equal to it keep the stored
    /// route's values), nil for a route the page created.
    func l18SaveTopicDraft(_ draft: L18TopicDraft, page: Data, topicID: Int?, loaded: L18TopicDraft?) async -> L18TopicDraftSaveResult
    /// 清空本地草稿: removes this device's copy (a cloud draft stays on the server).
    func l18DiscardSavedTopicDraft(topicID: Int?) async
    /// 发布: the cloud draft, the country, then the draft's publish; an existing route: the country, then the change.
    /// A send whose answer is unknown is read first and never sent twice.
    func l18SendTopic(_ draft: L18TopicDraft, page: Data, countryCode: String?, topicID: Int?, loaded: L18TopicDraft?) async -> L18TopicSendResult
    /// An existing route's edit detail.
    func l18TopicEditSeed(topicID: Int) async -> CheinLoad<L18TopicEditSeed>
    /// 归属俱乐部: the clubs the signed-in author owns (`api/club/my`, owned ones only, not joined ones).
    func l18OwnedClubs() async -> CheinLoad<[L18PublishOption]>
    /// May this account create a club here (club-mine's `createEligibility()`)? Creating is China only.
    func l18ClubCreation() async -> L18ClubCreation

    /// 创建玩法 / 保存草稿 / 发布 (`template-editor`): `POST api/template/draft` / `api/template/publish` with a
    /// `requestId`. One `visit` is one template: a new `requestId` per save, the same one when the same body is sent
    /// again (after `.unknown`, or 完成 again after a refusal with nothing changed); a later change is an update with
    /// the returned id. After `.unknown` the original write is sent again first, then a changed form as an update.
    func l18SaveTemplate(_ draft: L18TemplateDraft, as mode: L18TemplateSaveMode, visit: UUID) async -> L18TemplateSaveResult

    /// The editor visit ended; what the provider kept for it is dropped.
    func l18EndTemplateVisit(_ visit: UUID)

    /// One of the author's own templates as the form (`api/template/author-myinfo`, my scope), for editing in this
    /// `visit`. The provider keeps the template as the server sent it; a save of the visit then sends back only what
    /// the form changed, and every field the form doesn't show unchanged.
    func l18LoadTemplate(id: Int, visit: UUID) async -> L18TemplateLoadResult

    /// 应用 a library template (`sourceID`, its library id; never an own template's member-template id): the server
    /// copies it into a draft of this account (`TemplateAdoptionService.adopt`, one request id per adoption until its answer is known), and the
    /// draft is read into the form for this `visit` as `l18LoadTemplate` does, so every later save updates that draft.
    func l18AdoptTemplate(sourceID: Int, visit: UUID) async -> L18TemplateAdoptResult

    /// Whether a game of the 创建玩法 form only plays full screen: 呈现方式 then says 整屏 and offers no choice.
    func l18GameNeedsFullscreen(_ game: String) -> Bool
}

/// Copying a template into a draft of the signed-in account and opening that draft.
public enum L18TemplateAdoptResult: Sendable, Equatable {
    /// The copy is a draft of this account (`id`), read into the form.
    case loaded(L18TemplateDraft, id: Int)
    /// Sent, the answer is not known yet: opening it again (or 重新加载) continues the same adoption, never a second copy.
    case pending
    /// Refused: this account may not use the template.
    case refused
    /// No library template by that id.
    case invalid
    case signedOut
    /// Nothing is pending (no readable answer, or the template changed since it was listed); trying again is safe.
    case failed
}

/// Reading one of the author's own templates into the 创建玩法 form.
public enum L18TemplateLoadResult: Sendable, Equatable {
    /// `isDraft`: the template is still a draft (`draftStatus` 0); only then is 保存草稿 offered, since a draft save
    /// takes a published template or one in review offline.
    case loaded(L18TemplateDraft, isDraft: Bool)
    case signedOut
    /// Not one of this account's templates (or no longer there).
    case notOwn
    /// No readable answer.
    case failed
}

/// How the editor saves: from a story (`from=story`, MP `from=fabu`), or from the games section.
public enum L18TemplateSaveMode: String, Sendable, Equatable {
    /// 完成: only the title and the chosen game are checked; a draft (status 0, isSync 0) handed back to the story.
    case story
    /// 保存草稿 (`/api/template/draft`).
    case draft
    /// 发布 (`/api/template/publish`, everything checked, goes to review).
    case publish
}

/// One step of 剧情故事.
public struct L18TemplateBeat: Sendable, Equatable {
    public var text: String
    public var tag: String
    /// Uploaded picture URLs.
    public var images: [String]

    public init(text: String, tag: String = "", images: [String] = []) {
        self.text = text
        self.tag = tag
        self.images = images
    }
}

public struct L18TemplateOption: Sendable, Equatable {
    public var text: String
    public var correct: Bool

    public init(text: String, correct: Bool) {
        self.text = text
        self.correct = correct
    }
}

/// One choice of 分支剧情: the line the player taps and the ending it leads to. The ids are the server's own (empty on a
/// new choice), so a save changes that option and that ending and nothing else; `outcome` is kept, not shown.
public struct L18TemplateBranchChoice: Sendable, Equatable {
    public var label: String
    public var ending: String
    public var endingText: String
    public var optionID: String
    public var stepID: String
    /// The ending's outcome code as the server has it (empty: `COMPLETED`).
    public var outcome: String

    public init(label: String = "", ending: String = "", endingText: String = "", optionID: String = "", stepID: String = "",
                outcome: String = "") {
        self.label = label
        self.ending = ending
        self.endingText = endingText
        self.optionID = optionID
        self.stepID = stepID
        self.outcome = outcome
    }
}

public extension L18PublishData {
    func l18TemplateDurations() async -> CheinLoad<[Int]> { .empty }
}

/// What the 创建玩法 form holds, as plain values (the page's own `EditorDraft`, keys unchanged).
/// Pictures are URLs: the page uploads a picture the user picked before it saves (and saves nothing if that fails);
/// a picture the page started with is a sample, not the user's work, and arrives empty.
public struct L18TemplateDraft: Sendable, Equatable {
    public var title: String
    public var cover: String
    /// 玩法看点.
    public var highlights: String
    /// 玩法类别 keys of the page's own list (`city`, `culture`, …; samples).
    public var categories: [String]
    /// 玩法类别 from the server's list (`l18Options(.topicCategories)`, `/api/category/list`), by id.
    public var categoryIDs: [Int]
    /// 需要准备.
    public var materials: String
    public var rules: [String]
    /// Added modules: `finish`, `reward`, `story`, `voice`.
    public var modules: [String]
    /// `EditorGames` key; empty when no game is chosen.
    public var game: String
    /// `inline` / `fullscreen`.
    public var present: String
    /// `direct` / `gps` / `scan`.
    public var join: String
    public var scanReply: Bool
    public var scanText: String
    public var question: String
    /// Accepted answers, separated by `、` or `,`.
    public var answer: String
    public var options: [L18TemplateOption]
    public var questionImage: String
    public var questionAudio: Bool
    /// 拍照 prompt.
    public var photoPrompt: String
    public var dc: Int
    public var bonus: Int
    /// `normal` / `advantage` / `disadvantage`.
    public var roll: String
    /// `easy` / `medium` / `hard`.
    public var tier: String
    public var passText: String
    public var failText: String
    public var heads: String
    public var tails: String
    public var faces: [String]
    public var cards: [String]
    public var guess: String
    public var feedbackPass: Bool
    public var feedbackFail: Bool
    public var feedbackPassText: String
    public var feedbackFailText: String
    public var beats: [L18TemplateBeat]
    public var rewardCoupon: Bool
    public var coupon: String
    public var rewardMedal: Bool
    public var medalImage: String
    public var medalName: String
    /// `glow` / `enamel`.
    public var medalStyle: String
    public var voice: String
    /// 0 = unlimited.
    public var tries: Int
    public var revealAnswer: Bool
    public var hints: Bool
    public var hint1: String
    public var hint2: String
    public var hint3: String
    /// Game tools: `cost`, `reward`, `clue`, `uses`, `vote`, `voice`, `music`.
    public var tools: [String]
    /// An own template whose game part the form can't show (two games, a game the form has none for, an old question in
    /// the root fields): the game part is not editable and nothing of it is sent changed.
    public var gameLocked: Bool = false
    /// An own photo game's own title, kept when it differs from the template's title (empty: the template's title).
    public var gameTitle: String = ""
    /// 分支剧情: the opening scene (the question is its title), its step id (empty: `start`) and the choices.
    public var branchLead: String = ""
    public var branchStart: String = ""
    public var branch: [L18TemplateBranchChoice] = []
    /// 时长 in minutes; nil when not set (nothing is sent, an own template keeps the server's).
    public var minutes: Int? = nil

    public init(title: String = "", cover: String = "", highlights: String = "", categories: [String] = [],
                categoryIDs: [Int] = [], materials: String = "", rules: [String] = [], modules: [String] = ["finish", "reward"], game: String = "",
                present: String = "inline", join: String = "gps", scanReply: Bool = false, scanText: String = "",
                question: String = "", answer: String = "", options: [L18TemplateOption] = [], questionImage: String = "",
                questionAudio: Bool = false, photoPrompt: String = "", dc: Int = 12, bonus: Int = 0, roll: String = "normal",
                tier: String = "medium", passText: String = "", failText: String = "", heads: String = "", tails: String = "",
                faces: [String] = Array(repeating: "", count: 6), cards: [String] = ["", ""], guess: String = "",
                feedbackPass: Bool = false, feedbackFail: Bool = false, feedbackPassText: String = "",
                feedbackFailText: String = "", beats: [L18TemplateBeat] = [], rewardCoupon: Bool = false,
                coupon: String = "", rewardMedal: Bool = false, medalImage: String = "", medalName: String = "",
                medalStyle: String = "glow", voice: String = "", tries: Int = 0, revealAnswer: Bool = false,
                hints: Bool = false, hint1: String = "", hint2: String = "", hint3: String = "", tools: [String] = []) {
        self.title = title
        self.cover = cover
        self.highlights = highlights
        self.categories = categories
        self.categoryIDs = categoryIDs
        self.materials = materials
        self.rules = rules
        self.modules = modules
        self.game = game
        self.present = present
        self.join = join
        self.scanReply = scanReply
        self.scanText = scanText
        self.question = question
        self.answer = answer
        self.options = options
        self.questionImage = questionImage
        self.questionAudio = questionAudio
        self.photoPrompt = photoPrompt
        self.dc = dc
        self.bonus = bonus
        self.roll = roll
        self.tier = tier
        self.passText = passText
        self.failText = failText
        self.heads = heads
        self.tails = tails
        self.faces = faces
        self.cards = cards
        self.guess = guess
        self.feedbackPass = feedbackPass
        self.feedbackFail = feedbackFail
        self.feedbackPassText = feedbackPassText
        self.feedbackFailText = feedbackFailText
        self.beats = beats
        self.rewardCoupon = rewardCoupon
        self.coupon = coupon
        self.rewardMedal = rewardMedal
        self.medalImage = medalImage
        self.medalName = medalName
        self.medalStyle = medalStyle
        self.voice = voice
        self.tries = tries
        self.revealAnswer = revealAnswer
        self.hints = hints
        self.hint1 = hint1
        self.hint2 = hint2
        self.hint3 = hint3
        self.tools = tools
    }
}

/// Where a saved template stands.
public enum L18TemplateStatus: Sendable, Equatable {
    /// Saved as a draft (status 0).
    case draft
    /// Published and waiting for review.
    case review
}

public enum L18TemplateSaveResult: Sendable, Equatable {
    /// The server took it; `id` is the template id it answered with.
    case saved(id: Int, title: String, cover: String, players: String, minutes: Int?, status: L18TemplateStatus)
    /// The server refused it; its own line when it sent one.
    case rejected(message: String?)
    /// Nothing was sent (no write in this build, or the form did not pass the core's own check).
    case notSent
    /// Sent, no answer: the same call sends the original write again (same body, same `requestId`).
    case unknown
    case signedOut
    /// Parts of the form the template has no place for, by key (`EditorGames` game key, module key, tool key
    /// or a field name); nothing was sent.
    case unsupported([String])
}

extension L18PublishData {
    public func l18PlaceTimes() async -> Bool { false }
    public func l18LoadActivity(id: Int) async -> L18ActivityLoad { .failed }
    public func l18SaveActivity(id: Int, draft: L18ActivityDraft) async -> L18PublishWriteResult { .failed(message: nil) }
    public func l18ClubCreation() async -> L18ClubCreation { .unknown }
    public func l18GameNeedsFullscreen(_ game: String) -> Bool { false }
    public var l18StorefrontCountry: String? { nil }
    public func l18UploadAudio(_ audio: Data, fileName: String) async -> L18CoverUploadResult { .unavailable }
    /// 创建玩法 save (`template-editor`). Conformers without a template write keep the form and send nothing.
    public func l18SaveTemplate(_ draft: L18TemplateDraft, as mode: L18TemplateSaveMode, visit: UUID) async -> L18TemplateSaveResult {
        .notSent
    }
    /// Leaving the editor: what the provider kept for the visit is dropped.
    public func l18EndTemplateVisit(_ visit: UUID) {}
    /// Conformers without a template read open nothing.
    public func l18LoadTemplate(id: Int, visit: UUID) async -> L18TemplateLoadResult { .failed }
    /// Conformers without the adoption route copy nothing.
    public func l18AdoptTemplate(sourceID: Int, visit: UUID) async -> L18TemplateAdoptResult { .failed }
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
    /// 创建玩法 pictures (cover, question image, badge, story): uploaded as they are (`image_free`, no crop).
    case templatePicture
    /// 发布主题 故事流 pictures: the mini-program's plain upload (`api/common/uploadOSS`, `image_free`, no crop).
    case storyPicture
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
    /// False when the server sent no order counts: the 核销 figures are left out (never 0).
    public var countsKnown: Bool = true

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

/// topic-merchant-info for a co-op partner whose invite was accepted (合作已达成): hosting (`done`) until the day after
/// the topic's last day (`closed`). Both days are China days at their start.
public enum L18MerchantCoop {
    public static func state(endDay: Date?, today: Date) -> String {
        guard let endDay, today > endDay else { return "done" }
        return "closed"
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
    /// False when the server sent no share rate (mode 1) or fee (mode 2): the figure is left out (never 0).
    public var termsKnown: Bool = true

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
    /// The page's stop id; `L18TopicStoryBlock.stopID` of a node block refers to it.
    public var id: String
    /// From the picked place exactly as Apple Maps gave them; nil when no place was picked for this stop.
    public var latitude: Double?
    public var longitude: Double?
    /// ISO 3166 alpha-2 of the picked place (`US`, `CN`), nil when unknown.
    public var countryCode: String?
    /// The chosen gameplay template (`templateId`), nil when none.
    public var templateID: Int?
    /// The stop's one photo (`imgUrl`), nil when none.
    public var photoURL: String?
    /// IANA zone of the picked place (`L18PublishPlace.timeZone`), nil when unknown.
    public var timeZone: String?

    public init(name: String, address: String, about: String, minutes: Int, id: String = "",
                latitude: Double? = nil, longitude: Double? = nil, countryCode: String? = nil, templateID: Int? = nil,
                photoURL: String? = nil, timeZone: String? = nil) {
        self.name = name
        self.address = address
        self.about = about
        self.minutes = minutes
        self.id = id
        self.latitude = latitude
        self.longitude = longitude
        self.countryCode = countryCode
        self.templateID = templateID
        self.photoURL = photoURL
        self.timeZone = CheinPlaceTime.zone(timeZone)?.identifier
    }
}

public struct L18TopicChapter: Sendable, Equatable {
    public var title: String
    public var story: String
    public var stops: [L18TopicStop]
    /// 章节奖励 (`rewardText`, one line on the chapter-end card; empty = none).
    public var reward: String
    /// The row's id: the stored chapter's key for a loaded route, the page's own id for a new chapter.
    public var id: String
    /// 故事流 in page order (city routes). Empty for 自由探索, which sends `story` only.
    public var blocks: [L18TopicStoryBlock]
    /// 序章 (city routes, first chapter only; its stops are story games without a place) and 结局 (no stops).
    public var opening: Bool
    public var ending: Bool

    public init(title: String, story: String, stops: [L18TopicStop], reward: String = "", blocks: [L18TopicStoryBlock] = [],
                opening: Bool = false, ending: Bool = false, id: String = "") {
        self.title = title
        self.story = story
        self.stops = stops
        self.reward = reward
        self.blocks = blocks
        self.opening = opening
        self.ending = ending
        self.id = id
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
    /// The row's id: the stored ticket's key for a loaded route, the page's own id for a new ticket.
    public var id: String
    /// 集合地点 (city routes; `ProjectEditTicket.meetingPoint`). Empty for 自由探索.
    public var meetingPoint: String

    public init(name: String, price: String, stock: String, saleStart: String, saleEnd: String, note: String, meetingPoint: String = "", id: String = "") {
        self.name = name
        self.price = price
        self.stock = stock
        self.saleStart = saleStart
        self.saleEnd = saleEnd
        self.note = note
        self.meetingPoint = meetingPoint
        self.id = id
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
    /// 通行证 route (country not CN): no tickets; the app sends the pass fields (`selfPlay`, `selfPlayPrice`,
    /// `saleEndAt` = `end`) and no `recruitDeadline`.
    public var pass: Bool = false
    /// 归属俱乐部: a club the author owns (`clubId`); a pass route needs one. Nil when none is chosen.
    public var clubID: Int? = nil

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
    /// 玩法类别 of a stop game (`/api/category/list`, type 4), as the old template editor reads them.
    case templateCategories
    case templates(keyword: String)
    case collaborators(keyword: String)
}

public struct L18PublishOption: Sendable, Equatable, Identifiable {
    public var id: Int
    public var name: String
    public var detail: String
    /// A template row's cover (an `https` address); nil when it has none.
    public var picture: String? = nil
    /// A template row's minutes; nil when not sent.
    public var minutes: Int? = nil
    /// A template still in review (审核中): listed, not pickable.
    public var reviewing: Bool = false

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
    /// A ticket the event already has (its server id); nil for a new one.
    public var serverID: Int?

    public init(name: String, price: String, stock: String, serverID: Int? = nil) {
        self.name = name
        self.price = price
        self.stock = stock
        self.serverID = serverID
    }
}

/// One 活动地点 / 节点地点 search result; the activity request sends `name` as `addressName`.
public struct L18PublishPlace: Sendable, Equatable {
    public var name: String
    public var address: String
    /// Exactly as Apple Maps returned them (no datum conversion); nil when the source has none.
    public var latitude: Double?
    public var longitude: Double?
    /// ISO 3166 alpha-2 from the map item's placemark, nil when missing or not two capital letters.
    public var countryCode: String?
    /// IANA zone of the place from the map item (`CheinPlaceTime.zone`), nil when unknown. Never guessed.
    public var timeZone: String?

    public init(name: String, address: String, latitude: Double? = nil, longitude: Double? = nil, countryCode: String? = nil,
                timeZone: String? = nil) {
        self.name = name
        self.address = address
        self.latitude = latitude
        self.longitude = longitude
        self.countryCode = L18PublishPlace.normalizedCountry(countryCode)
        self.timeZone = CheinPlaceTime.zone(timeZone)?.identifier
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
    /// The place picked in the search, with its address and coordinates; `nil` for a sample place.
    public var place: L18PublishPlace?
    /// IANA zone `start` and `end` are picked in, set only while the server takes one (`l18PlaceTimes`). Nil: the
    /// texts go out as today.
    public var timeZone: String?

    public init(name: String, about: String, placeName: String, start: String, end: String,
                categoryIDs: [Int], templateID: Int?, collaboratorIDs: [Int],
                tickets: [L18ActivityTicket], coverURL: String?, place: L18PublishPlace? = nil, timeZone: String? = nil) {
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
        self.place = place
        self.timeZone = timeZone
    }
}

/// One of the account's own events as 发布活动 opens it for editing.
public struct L18ActivitySeed: Sendable, Equatable {
    public var draft: L18ActivityDraft
    /// The event's own rows, in case the pickers' lists do not carry them.
    public var categories: [L18PublishOption]
    public var template: L18PublishOption?
    public var collaborators: [L18PublishOption]
    /// Someone holds a ticket: time and place stay as they are.
    public var locked: Bool

    public init(draft: L18ActivityDraft, categories: [L18PublishOption], template: L18PublishOption?,
                collaborators: [L18PublishOption], locked: Bool) {
        self.draft = draft
        self.categories = categories
        self.template = template
        self.collaborators = collaborators
        self.locked = locked
    }
}

public enum L18ActivityLoad: Sendable, Equatable {
    case loaded(L18ActivitySeed)
    case signedOut
    /// Not this account's event, or no readable answer.
    case failed
}

public enum L18PublishWriteResult: Sendable, Equatable {
    /// The server took the activity (published or queued for review).
    case published
    case review
    case signedOut
    case denied(reason: String?)
    /// Not sent or rejected; `message` is the server / local reason when there is one.
    case failed(message: String?)
    /// Sent, no clear answer. Sending again is safe: the server stores the event once.
    case unknown
    /// An earlier send, whose answer was lost, has stored its event; this form was not stored.
    case earlierCreated
    /// 保存 only: the event changed somewhere else since it was opened; nothing was sent.
    case changed
}

/// The answer of the club-creation check. `unknown`: the check failed or there is none; that is not `closed`.
public enum L18ClubCreation: Sendable, Equatable {
    case allowed
    case closed
    case unknown
}

/// 归属俱乐部 in the topic editor with live data, where creating a club may be closed (outside China).
enum L18ClubEntry {
    /// 去创建俱乐部 (in the sheet, and the row's direct opening): only once the check answered, never for `closed`.
    static func offersCreate(_ answer: L18ClubCreation?) -> Bool {
        guard let answer else { return false }
        return answer != .closed
    }

    /// The row goes only when it would offer nothing: no owned club, creating closed, and a route that publishes
    /// without a club. A pass route (any country other than CN, so every US route) needs one (`SALE_CLUB_REQUIRED`):
    /// its row stays.
    static func showsRow(_ answer: L18ClubCreation?, owned: [L18PublishOption]?, pass: Bool) -> Bool {
        !(answer == .closed && owned?.isEmpty == true && !pass)
    }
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
