import CheinRoute
import Foundation

/// Creator studio data: mini templates, walk-to-record, fork with credit, creator page.
/// Contract: chengyin `docs/api/mini-template.md` (#421, #427), behind the server flag `miniTemplate` (default off).
/// Prototype pages (`proto/bets-clubs-creators`: mini-template, walk-record, template-fork, creator-page) still need
/// the owner's HTML review, so no native screen reads this yet.
///
/// The app registers `L18CreatorStudioLive` (App/CheinDataL18CreatorStudioLive.swift). Previews and CheinHost use
/// `L18CreatorStudioSample`; a live app without the provider treats the feature as off.
@MainActor
public protocol L18CreatorStudioData: AnyObject {
    /// The server flag `miniTemplate`. False hides every entry.
    func l18CreatorStudioEnabled() async -> Bool

    /// `mini-template/validate`, after the same rules ran on device. `.done([])` = fine.
    func l18ValidateMini(_ draft: L18MiniTemplateDraft) async -> CheinFeatureResult<[CheinFieldIssue]>
    /// `mini-template/submit` (`publish` = SUBMIT, else DRAFT). One request id per draft until it lands, so a retry
    /// replays instead of creating a second topic.
    func l18SubmitMini(_ draft: L18MiniTemplateDraft, publish: Bool) async -> CheinFeatureResult<L18MiniSubmitted>
    func l18SetAllowForks(topicID: Int, allow: Bool) async -> CheinFeatureResult<Bool>

    /// Location-history consent of its own (scene `walk_record_location`).
    func l18WalkConsent() async -> CheinFeatureResult<L18WalkConsent>
    /// Revoking also wipes the geometry of every walk draft on the server.
    func l18SetWalkConsent(_ agree: Bool) async -> CheinFeatureResult<L18WalkConsent>
    /// Simplifies the in-memory track (Douglas–Peucker 8 m, ≤ 500 points) and saves only that line.
    func l18SaveWalk(_ walk: L18WalkRecording) async -> CheinFeatureResult<L18WalkSaved>
    func l18Walks() async -> CheinLoad<[L18WalkRow]>
    func l18DeleteWalk(_ id: Int) async -> CheinFeatureResult<Bool>
    /// A mini-template prefill from a saved walk (no write; tasks still empty).
    func l18WalkToMini(_ id: Int) async -> CheinFeatureResult<L18MiniTemplateDraft>

    func l18Fork(topicID: Int, cityCode: String) async -> CheinFeatureResult<L18ForkCreated>
    func l18ForkCredits(topicID: Int) async -> CheinLoad<L18ForkCredits>
    /// nil = me.
    func l18CreatorStats(memberID: Int?) async -> CheinLoad<L18CreatorStats>
    func l18CreatorTemplates(forkedFromMe: Bool) async -> CheinLoad<[L18CreatorTemplateRow]>
}

public struct L18GeoPoint: Sendable, Equatable {
    public var lat: Double
    public var lng: Double
    public init(lat: Double, lng: Double) { self.lat = lat; self.lng = lng }
}

public struct L18MiniTask: Sendable, Equatable {
    public enum Kind: String, Sendable, CaseIterable { case question = "QUESTION", photo = "PHOTO", scan = "SCAN" }
    public var kind: Kind
    public var prompt: String
    /// Typed answer (QUESTION without options).
    public var answer: String
    /// 2–4 options (QUESTION with options); `correct` is the option index.
    public var options: [String]
    public var correct: Int?
    public init(kind: Kind, prompt: String, answer: String = "", options: [String] = [], correct: Int? = nil) {
        self.kind = kind; self.prompt = prompt; self.answer = answer; self.options = options; self.correct = correct
    }
}

public struct L18MiniStop: Sendable, Equatable {
    public var name: String
    public var point: L18GeoPoint
    public var address: String
    public var task: L18MiniTask?
    /// From an earlier submit, so an edit updates the same stop.
    public var templateID: Int?
    public var nodeID: Int?
    public init(name: String, point: L18GeoPoint, address: String = "", task: L18MiniTask?, templateID: Int? = nil, nodeID: Int? = nil) {
        self.name = name; self.point = point; self.address = address; self.task = task; self.templateID = templateID; self.nodeID = nodeID
    }
}

public struct L18MiniTemplateDraft: Sendable, Equatable {
    /// Device-side identity of this draft (keys the submit request id).
    public var localID: String
    public var topicID: Int?
    public var title: String
    public var about: String
    public var coverURL: String
    /// `EASY` / `NORMAL` / `HARD`.
    public var difficulty: String
    public var cityCode: String
    public var allowForks: Bool
    public var trackDraftID: Int?
    public var stops: [L18MiniStop]
    /// Walk line from `walk/to-mini` (shown on the map, not sent back).
    public var route: [L18GeoPoint]

    public init(localID: String = UUID().uuidString, topicID: Int? = nil, title: String, about: String = "", coverURL: String = "",
                difficulty: String = "NORMAL", cityCode: String = "", allowForks: Bool = true, trackDraftID: Int? = nil,
                stops: [L18MiniStop], route: [L18GeoPoint] = []) {
        self.localID = localID; self.topicID = topicID; self.title = title; self.about = about; self.coverURL = coverURL
        self.difficulty = difficulty; self.cityCode = cityCode; self.allowForks = allowForks; self.trackDraftID = trackDraftID
        self.stops = stops; self.route = route
    }
}

public struct L18MiniSubmitted: Sendable, Equatable {
    public var topicID: Int
    /// Server words (`已提交审核` …).
    public var message: String
    /// `PENDING` / `ESCALATED` / … as the topic chain returned it.
    public var reviewState: String
    public var published: Bool
    public var stopTemplateIDs: [Int]
    public var replayed: Bool
    public init(topicID: Int, message: String, reviewState: String, published: Bool, stopTemplateIDs: [Int], replayed: Bool) {
        self.topicID = topicID; self.message = message; self.reviewState = reviewState; self.published = published
        self.stopTemplateIDs = stopTemplateIDs; self.replayed = replayed
    }
}

public struct L18WalkConsent: Sendable, Equatable {
    public var agreed: Bool
    public var docVersion: String
    public init(agreed: Bool, docVersion: String) { self.agreed = agreed; self.docVersion = docVersion }
}

/// One finished walk, held in memory until saved or discarded.
public struct L18WalkRecording: Sendable, Equatable {
    public struct Stop: Sendable, Equatable {
        public var point: L18GeoPoint
        public var name: String
        public var note: String
        public init(point: L18GeoPoint, name: String = "", note: String = "") { self.point = point; self.name = name; self.note = note }
    }
    public var name: String
    public var track: [L18GeoPoint]
    public var durationSeconds: Int
    public var stops: [Stop]
    public init(name: String, track: [L18GeoPoint], durationSeconds: Int, stops: [Stop]) {
        self.name = name; self.track = track; self.durationSeconds = durationSeconds; self.stops = stops
    }
}

public struct L18WalkSaved: Sendable, Equatable {
    public var trackDraftID: Int
    public var storedPoints: Int
    public var distanceMeters: Int
    public init(trackDraftID: Int, storedPoints: Int, distanceMeters: Int) {
        self.trackDraftID = trackDraftID; self.storedPoints = storedPoints; self.distanceMeters = distanceMeters
    }
}

public struct L18WalkRow: Sendable, Equatable, Identifiable {
    public var id: Int
    public var name: String
    public var distanceMeters: Int
    public var durationSeconds: Int
    public var stops: Int
    /// Already turned into a mini template.
    public var converted: Bool
    public var createdAt: Date?
    public init(id: Int, name: String, distanceMeters: Int, durationSeconds: Int, stops: Int, converted: Bool, createdAt: Date?) {
        self.id = id; self.name = name; self.distanceMeters = distanceMeters; self.durationSeconds = durationSeconds
        self.stops = stops; self.converted = converted; self.createdAt = createdAt
    }
}

public struct L18ForkCreated: Sendable, Equatable {
    public var topicID: Int
    public var forkedFromTopicID: Int
    public var depth: Int
    public var newCity: Bool
    /// Stops still to rebind in the new city before submit.
    public var pendingRebindSlots: [String]
    public init(topicID: Int, forkedFromTopicID: Int, depth: Int, newCity: Bool, pendingRebindSlots: [String]) {
        self.topicID = topicID; self.forkedFromTopicID = forkedFromTopicID; self.depth = depth; self.newCity = newCity
        self.pendingRebindSlots = pendingRebindSlots
    }
}

public struct L18ForkCredits: Sendable, Equatable {
    public struct Author: Sendable, Equatable {
        public var topicID: Int
        public var memberID: Int
        public var nickname: String
        public var avatarURL: String
        public var cityCode: String
        public init(topicID: Int, memberID: Int, nickname: String, avatarURL: String, cityCode: String) {
            self.topicID = topicID; self.memberID = memberID; self.nickname = nickname; self.avatarURL = avatarURL; self.cityCode = cityCode
        }
    }
    public var topicID: Int
    public var allowForks: Bool
    /// Root first ("based on @…").
    public var chain: [Author]
    public var runningCities: Int
    public var cityCodes: [String]
    public var forkCount: Int
    public init(topicID: Int, allowForks: Bool, chain: [Author], runningCities: Int, cityCodes: [String], forkCount: Int) {
        self.topicID = topicID; self.allowForks = allowForks; self.chain = chain; self.runningCities = runningCities
        self.cityCodes = cityCodes; self.forkCount = forkCount
    }
}

public struct L18CreatorStats: Sendable, Equatable {
    public var memberID: Int
    public var templates: Int
    public var plays: Int
    public var completions: Int
    public var cities: Int
    public var forks: Int
    public var isNew: Bool
    public init(memberID: Int, templates: Int, plays: Int, completions: Int, cities: Int, forks: Int, isNew: Bool) {
        self.memberID = memberID; self.templates = templates; self.plays = plays; self.completions = completions
        self.cities = cities; self.forks = forks; self.isNew = isNew
    }
}

public struct L18CreatorTemplateRow: Sendable, Equatable, Identifiable {
    public var id: Int
    public var title: String
    public var cityCode: String
    public var coverURL: String
    /// `BUILDER` / `WALK` / `FORK`.
    public var origin: String
    public var allowForks: Bool
    /// `DRAFT` / `PENDING` / `REJECTED` / `PUBLISHED`.
    public var reviewState: String
    public var forkedFromTopicID: Int?
    public init(id: Int, title: String, cityCode: String, coverURL: String, origin: String, allowForks: Bool,
                reviewState: String, forkedFromTopicID: Int?) {
        self.id = id; self.title = title; self.cityCode = cityCode; self.coverURL = coverURL; self.origin = origin
        self.allowForks = allowForks; self.reviewState = reviewState; self.forkedFromTopicID = forkedFromTopicID
    }
}

@MainActor
public enum L18CreatorStudio {
    /// The registered provider, or the sample one in previews / CheinHost.
    public static var data: L18CreatorStudioData {
        CheinData.resolve(L18CreatorStudioData.self) ?? L18CreatorStudioSample.shared
    }
}

/// Prototype data (`proto/pages/zz-bets-clubs/*.js`). Enabled only where no live provider is registered at all
/// (previews, CheinHost); in the app a missing provider means off.
@MainActor
public final class L18CreatorStudioSample: L18CreatorStudioData {
    public static let shared = L18CreatorStudioSample()
    public init() {}

    public static let bund = L18MiniTemplateDraft(localID: "sample-bund", title: "外滩老建筑 20 分钟", about: "三栋楼三个问题",
        coverURL: "https://oss.example/cover.jpg", difficulty: "EASY", cityCode: "310100", stops: [
            L18MiniStop(name: "和平饭店", point: .init(lat: 31.2400, lng: 121.4905), address: "南京东路20号",
                        task: .init(kind: .question, prompt: "门口铜牌上写的年份?", answer: "1929")),
            L18MiniStop(name: "海关大楼", point: .init(lat: 31.2385, lng: 121.4912),
                        task: .init(kind: .question, prompt: "钟楼几面钟?", options: ["2", "4", "6"], correct: 1)),
            L18MiniStop(name: "外滩源", point: .init(lat: 31.2425, lng: 121.4890), task: .init(kind: .photo, prompt: "拍下拱门和天空")),
            L18MiniStop(name: "情人墙", point: .init(lat: 31.2360, lng: 121.4930), task: .init(kind: .scan, prompt: "找到站牌二维码扫一扫")),
        ])

    public func l18CreatorStudioEnabled() async -> Bool { !CheinData.isLive }
    public func l18ValidateMini(_ draft: L18MiniTemplateDraft) async -> CheinFeatureResult<[CheinFieldIssue]> { .done([]) }
    public func l18SubmitMini(_ draft: L18MiniTemplateDraft, publish: Bool) async -> CheinFeatureResult<L18MiniSubmitted> {
        .done(.init(topicID: 7002, message: publish ? "已提交审核" : "已保存", reviewState: publish ? "PENDING" : "DRAFT",
                    published: false, stopTemplateIDs: [88101, 88102, 88103, 88104], replayed: false))
    }
    public func l18SetAllowForks(topicID: Int, allow: Bool) async -> CheinFeatureResult<Bool> { .done(allow) }
    public func l18WalkConsent() async -> CheinFeatureResult<L18WalkConsent> { .done(.init(agreed: false, docVersion: "2026-11-01")) }
    public func l18SetWalkConsent(_ agree: Bool) async -> CheinFeatureResult<L18WalkConsent> { .done(.init(agreed: agree, docVersion: "2026-11-01")) }
    public func l18SaveWalk(_ walk: L18WalkRecording) async -> CheinFeatureResult<L18WalkSaved> {
        .done(.init(trackDraftID: 501, storedPoints: 214, distanceMeters: 1834))
    }
    public func l18Walks() async -> CheinLoad<[L18WalkRow]> {
        .loaded([.init(id: 501, name: "周六外滩", distanceMeters: 1834, durationSeconds: 1260, stops: 1, converted: false, createdAt: nil)])
    }
    public func l18DeleteWalk(_ id: Int) async -> CheinFeatureResult<Bool> { .done(true) }
    public func l18WalkToMini(_ id: Int) async -> CheinFeatureResult<L18MiniTemplateDraft> {
        .done(.init(localID: "sample-walk-\(id)", title: "周六外滩", trackDraftID: id,
                    stops: [.init(name: "和平饭店", point: .init(lat: 31.2400, lng: 121.4905), task: nil)]))
    }
    public func l18Fork(topicID: Int, cityCode: String) async -> CheinFeatureResult<L18ForkCreated> {
        .done(.init(topicID: 7105, forkedFromTopicID: topicID, depth: 1, newCity: cityCode != "310100", pendingRebindSlots: ["n1", "n2", "n3", "n4"]))
    }
    public func l18ForkCredits(topicID: Int) async -> CheinLoad<L18ForkCredits> {
        .loaded(.init(topicID: topicID, allowForks: true, chain: [
            .init(topicID: 7002, memberID: 12, nickname: "小鹿", avatarURL: "", cityCode: "310100"),
            .init(topicID: 7105, memberID: 34, nickname: "阿森", avatarURL: "", cityCode: "110100"),
        ], runningCities: 6, cityCodes: ["310100"], forkCount: 9))
    }
    public func l18CreatorStats(memberID: Int?) async -> CheinLoad<L18CreatorStats> {
        .loaded(.init(memberID: memberID ?? 12, templates: 4, plays: 312, completions: 201, cities: 6, forks: 9, isNew: false))
    }
    public func l18CreatorTemplates(forkedFromMe: Bool) async -> CheinLoad<[L18CreatorTemplateRow]> {
        forkedFromMe ? .empty : .loaded([.init(id: 7002, title: "外滩老建筑 20 分钟", cityCode: "310100", coverURL: "", origin: "BUILDER",
                                               allowForks: true, reviewState: "PENDING", forkedFromTopicID: nil)])
    }
}
