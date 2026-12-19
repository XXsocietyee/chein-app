import Foundation

/// Creator mini-templates, walk-to-record, fork with credit and creator stats.
/// Contract: chengyin `docs/api/mini-template.md` (PR #421 `feature/mini-template-builder` §1–§2,
/// PR #427 `feature/mini-template-fork-stats` §3–§4). Every call is behind the server flag `miniTemplate`.
public enum MiniTemplateAPI {
    public static let validate = "api/creator/mini-template/validate"
    public static let submit = "api/creator/mini-template/submit"
    public static let allowForks = "api/creator/mini-template/allow-forks"
    public static let walkConsent = "api/creator/walk/consent"
    public static let walkConsentStatus = "api/creator/walk/consent-status"
    public static let walkSave = "api/creator/walk/save"
    public static let walkList = "api/creator/walk/list"
    public static let walkDetail = "api/creator/walk/detail"
    public static let walkDelete = "api/creator/walk/delete"
    public static let walkToMini = "api/creator/walk/to-mini"
    public static let fork = "api/creator/fork"
    public static let forkCredits = "api/creator/fork/credits"
    public static let stats = "api/creator/stats"
    public static let templates = "api/creator/templates"
}

public enum CreatorCoordSystem: String, Codable, Sendable, CaseIterable { case wgs84 = "WGS84", gcj02 = "GCJ02", bd09 = "BD09" }

// MARK: - §1 Mini template

public struct MiniTemplateTask: Codable, Equatable, Sendable {
    public enum Kind: String, Codable, Sendable, CaseIterable { case question = "QUESTION", photo = "PHOTO", scan = "SCAN" }
    public var type: Kind
    public var prompt: String
    /// QUESTION with a typed answer.
    public var answer: String?
    /// QUESTION with 2–4 options; `correctOption` is `A`–`D`.
    public var options: [String]?
    public var correctOption: String?

    public init(type: Kind, prompt: String, answer: String? = nil, options: [String]? = nil, correctOption: String? = nil) {
        self.type = type; self.prompt = prompt; self.answer = answer; self.options = options; self.correctOption = correctOption
    }
}

public struct MiniTemplateStop: Codable, Equatable, Sendable {
    public var name: String
    public var lng: Double
    public var lat: Double
    public var address: String?
    /// nil in a walk prefill until the author picks a task.
    public var task: MiniTemplateTask?
    /// Returned by an earlier submit; sent back on edit so the existing chain updates in place.
    public var templateId: Int?
    public var nodeId: Int?

    public init(name: String, lng: Double, lat: Double, address: String? = nil, task: MiniTemplateTask?,
                templateId: Int? = nil, nodeId: Int? = nil) {
        self.name = name; self.lng = lng; self.lat = lat; self.address = address; self.task = task
        self.templateId = templateId; self.nodeId = nodeId
    }
}

public struct MiniTemplateRequest: Codable, Equatable, Sendable {
    public enum Difficulty: String, Codable, Sendable, CaseIterable { case easy = "EASY", normal = "NORMAL", hard = "HARD" }
    public var topicId: Int?
    public var title: String
    public var description: String
    public var coverUrl: String
    public var difficulty: Difficulty
    public var cityCode: String?
    public var allowForks: Bool
    public var coordSystem: CreatorCoordSystem
    public var trackDraftId: Int?
    public var stops: [MiniTemplateStop]

    public init(topicId: Int? = nil, title: String, description: String = "", coverUrl: String, difficulty: Difficulty = .normal,
                cityCode: String? = nil, allowForks: Bool = true, coordSystem: CreatorCoordSystem = .wgs84,
                trackDraftId: Int? = nil, stops: [MiniTemplateStop]) {
        self.topicId = topicId; self.title = title; self.description = description; self.coverUrl = coverUrl
        self.difficulty = difficulty; self.cityCode = cityCode; self.allowForks = allowForks; self.coordSystem = coordSystem
        self.trackDraftId = trackDraftId; self.stops = stops
    }
}

/// `submit` body: the request plus `requestId` and `mode`.
public struct MiniTemplateSubmitBody: Encodable, Sendable {
    public enum Mode: String, Codable, Sendable { case draft = "DRAFT", submit = "SUBMIT" }
    public var request: MiniTemplateRequest
    public var requestId: String
    public var mode: Mode

    enum Keys: String, CodingKey { case requestId, mode }
    public func encode(to encoder: Encoder) throws {
        try request.encode(to: encoder)
        var container = encoder.container(keyedBy: Keys.self)
        try container.encode(requestId, forKey: .requestId)
        try container.encode(mode, forKey: .mode)
    }
}

public struct MiniTemplateValidation: Codable, Equatable, Sendable {
    public var valid: Bool
    public var issues: [FeatureAPIIssue]
}

public struct CreatorLineage: Codable, Equatable, Sendable {
    public enum Origin: String, Codable, Sendable { case builder = "BUILDER", walk = "WALK", fork = "FORK" }
    public var origin: Origin?
    public var allowForks: Bool?
    public var forkedFromTopicId: Int?
    public var forkedFromRevisionId: Int?
    public var rootTopicId: Int?
    public var depth: Int?
}

public struct MiniTemplateSubmitResult: Codable, Equatable, Sendable {
    public struct StopRef: Codable, Equatable, Sendable { public var index: Int; public var templateId: Int? }
    public var topicId: Int
    public var mode: MiniTemplateSubmitBody.Mode?
    public var message: String?
    /// Passed through from `/api/topic/v2/create|update` (`PENDING` / `ESCALATED` / …).
    public var reviewState: String?
    public var published: Bool?
    public var stops: [StopRef]?
    public var lineage: CreatorLineage?
    /// A retry with the same `requestId`.
    public var replayed: Bool?
}

public struct MiniTemplateAllowForks: Codable, Equatable, Sendable {
    public var topicId: Int
    public var allowForks: Bool
}

/// The server's validation rules, checked on device first so the author sees the same codes before any call.
public enum MiniTemplateRules {
    public static let stopCount = 3...5
    public static let minimumStopSpacingMeters = 20.0

    public static func issues(_ request: MiniTemplateRequest) -> [FeatureAPIIssue] {
        var out: [FeatureAPIIssue] = []
        func add(_ field: String, _ code: String) { out.append(FeatureAPIIssue(field: field, code: code, message: "")) }
        let title = request.title.trimmingCharacters(in: .whitespacesAndNewlines)
        if !(1...30).contains(title.count) { add("title", "TITLE") }
        if request.description.count > 500 { add("description", "DESCRIPTION") }
        if request.coverUrl.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { add("coverUrl", "COVER") }
        if !stopCount.contains(request.stops.count) { add("stops", "STOPS_COUNT") }
        let points = request.stops.map { WalkTrackPoint(lng: $0.lng, lat: $0.lat) }
        for (index, stop) in request.stops.enumerated() {
            let base = "stops[\(index)]"
            if !(1...30).contains(stop.name.trimmingCharacters(in: .whitespacesAndNewlines).count) { add(base + ".name", "STOP_NAME") }
            if !points[index].isUsable { add(base + ".lng", "STOP_COORD") }
            else if points[..<index].contains(where: { $0.isUsable && WalkTrackSimplifier.distance($0, points[index]) < minimumStopSpacingMeters }) {
                add(base, "STOP_TOO_CLOSE")
            }
            guard let task = stop.task else { add(base + ".task.type", "TASK_TYPE"); continue }
            let prompt = task.prompt.trimmingCharacters(in: .whitespacesAndNewlines)
            switch task.type {
            case .question:
                if !(1...200).contains(prompt.count) { add(base + ".task.prompt", "TASK_PROMPT") }
                let options = task.options ?? []
                if let answer = task.answer?.trimmingCharacters(in: .whitespacesAndNewlines), !answer.isEmpty, options.isEmpty {
                    if answer.count > 50 { add(base + ".task.answer", "TASK_ANSWER") }
                } else if options.isEmpty {
                    add(base + ".task.answer", "TASK_ANSWER")
                } else {
                    let letters = ["A", "B", "C", "D"].prefix(options.count)
                    if !(2...4).contains(options.count) || options.contains(where: { !(1...40).contains($0.trimmingCharacters(in: .whitespacesAndNewlines).count) })
                        || !letters.contains(task.correctOption ?? "") {
                        add(base + ".task.correctOption", "TASK_OPTIONS")
                    }
                }
            case .photo:
                if !(1...200).contains(prompt.count) { add(base + ".task.prompt", "TASK_PROMPT") }
            case .scan:
                if prompt.count > 200 { add(base + ".task.prompt", "TASK_PROMPT") }
            }
        }
        return out
    }
}

// MARK: - §2 Walk to record

public struct WalkConsentState: Codable, Equatable, Sendable {
    public var agreed: Bool
    public var docVersion: String?
    public var occurredAt: String?
    public var purgedDrafts: Int?
}

public struct WalkConsentBody: Codable, Equatable, Sendable {
    public enum Event: String, Codable, Sendable { case agree = "AGREE", revoke = "REVOKE" }
    public var event: Event
    public var requestId: String
}

public struct WalkStop: Codable, Equatable, Sendable {
    public var lng: Double
    public var lat: Double
    public var name: String?
    public var note: String?
    public init(lng: Double, lat: Double, name: String? = nil, note: String? = nil) {
        self.lng = lng; self.lat = lat; self.name = name; self.note = note
    }
}

/// `walk/save`. Build it with `simplified(...)`: the raw track never goes on the wire.
public struct WalkSaveBody: Codable, Equatable, Sendable {
    public static let maximumStops = 5
    public var name: String
    public var coordSystem: CreatorCoordSystem
    public var durationS: Int
    /// `[lng, lat]` pairs.
    public var points: [[Double]]
    public var stops: [WalkStop]

    public static func simplified(name: String, track: [WalkTrackPoint], durationS: Int, stops: [WalkStop],
                                  coordSystem: CreatorCoordSystem = .wgs84) -> WalkSaveBody? {
        let line = WalkTrackSimplifier.simplify(track)
        guard line.count >= 2 else { return nil }
        return WalkSaveBody(name: name, coordSystem: coordSystem, durationS: max(0, durationS),
                            points: line.map { [$0.lng, $0.lat] }, stops: Array(stops.prefix(maximumStops)))
    }
}

public struct WalkSaveResult: Codable, Equatable, Sendable {
    public var trackDraftId: Int
    public var pointCount: Int?
    public var storedPointCount: Int?
    public var distanceM: Double?
    public var durationS: Int?
    public var stops: Int?
}

public struct WalkDraftRow: Codable, Equatable, Sendable {
    public enum Status: String, Codable, Sendable { case draft = "DRAFT", converted = "CONVERTED" }
    public var trackDraftId: Int
    public var name: String?
    public var distanceM: Double?
    public var durationS: Int?
    public var stops: Int?
    public var status: Status?
    public var createdAt: String?
}

public struct WalkDraftDetail: Codable, Equatable, Sendable {
    public var trackDraftId: Int
    public var name: String?
    public var distanceM: Double?
    public var durationS: Int?
    public var status: WalkDraftRow.Status?
    public var createdAt: String?
    public var coordSystem: CreatorCoordSystem?
    public var polyline: [[Double]]
    public var stops: [WalkStop]
}

public struct WalkDraftRef: Codable, Equatable, Sendable { public var trackDraftId: Int }

/// `walk/to-mini`: a `MiniTemplateRequest` prefill (stops without tasks, no cover yet).
public struct MiniTemplatePrefill: Codable, Equatable, Sendable {
    public var trackDraftId: Int
    public var coordSystem: CreatorCoordSystem?
    public var title: String?
    public var stops: [MiniTemplateStop]
    public var routeGeometry: [[Double]]?
}

// MARK: - §3 Fork with credit

public struct ForkBody: Codable, Equatable, Sendable {
    public var requestId: String
    public var sourceTopicId: Int
    public var targetCityCode: String
}

public struct ForkResult: Codable, Equatable, Sendable {
    public var topicId: Int
    public var forkedFromTopicId: Int?
    public var forkedFromRevisionId: Int?
    public var rootTopicId: Int?
    public var depth: Int?
    public var cityCode: String?
    /// `SAME_CITY` / `NEW_CITY`.
    public var bindingIntent: String?
    public var pendingRebindSlotKeys: [String]?
    public var replayed: Bool?
}

public struct TopicRef: Codable, Equatable, Sendable { public var topicId: Int }

public struct ForkCredits: Codable, Equatable, Sendable {
    public struct Link: Codable, Equatable, Sendable {
        public var topicId: Int
        public var revisionId: Int?
        public var authorMemberId: Int?
        public var authorNickname: String?
        public var authorAvatar: String?
        public var cityCode: String?
    }
    public struct City: Codable, Equatable, Sendable {
        public var cityCode: String
        public var topicId: Int?
        public var authorNickname: String?
    }
    public struct RunningCities: Codable, Equatable, Sendable {
        public var count: Int
        public var cities: [City]
    }
    public var topicId: Int
    public var allowForks: Bool
    /// Root → … → this topic.
    public var chain: [Link]
    public var runningCities: RunningCities
    public var forkCount: Int
}

// MARK: - §4 Creator page

public struct CreatorStatsBody: Codable, Equatable, Sendable { public var memberId: Int? }

public struct CreatorStats: Codable, Equatable, Sendable {
    public var memberId: Int
    public var templates: Int
    public var templatesIncludingDrafts: Int?
    public var plays: Int
    public var completions: Int
    public var cities: Int
    public var forks: Int
    public var isNewCreator: Bool
}

public struct CreatorTemplatesBody: Codable, Equatable, Sendable {
    public enum Tab: String, Codable, Sendable { case mine = "MINE", forkedFromMe = "FORKED_FROM_ME" }
    public var tab: Tab
}

public struct CreatorTemplateRow: Codable, Equatable, Sendable {
    public var topicId: Int
    public var title: String?
    public var cityCode: String?
    public var coverUrl: String?
    public var origin: CreatorLineage.Origin?
    public var allowForks: Bool?
    /// `DRAFT` / `PENDING` / `REJECTED` / `PUBLISHED`.
    public var reviewState: String?
    public var published: Bool?
    public var forkedFromTopicId: Int?
    public var createdAt: String?
}

// MARK: - Errors

/// What the creator pages say for a refused call. Keys live in `tools/creators_collectibles_localizations.json`.
public enum MiniTemplateFailure: String, Sendable, CaseIterable {
    case featureOff, signedOut, notAdmitted, invalid, notOwner, consentRequired, notFound, forkClosed, forkOwn,
         noPublishedRevision, requestReused, outcomePending, network, server

    public var labelKey: String { "miniTemplate.error." + rawValue }

    public init(_ error: FeatureAPIError) {
        let message = error.serverMessage ?? ""
        switch error.kind {
        case .featureOff: self = .featureOff
        case .signedOut: self = .signedOut
        case .notAdmitted: self = .notAdmitted
        case .invalid:
            if message.contains("不能复刻自己") { self = .forkOwn }
            else if message.contains("尚无可采用") { self = .noPublishedRevision }
            else { self = .invalid }
        case .forbidden:
            if message.contains("同意") { self = .consentRequired }
            else if message.contains("关闭了复刻") { self = .forkClosed }
            else { self = .notOwner }
        case .notFound: self = .notFound
        case .conflict: self = message.contains("待确认") ? .outcomePending : .requestReused
        case .network: self = .network
        case .server, .malformed: self = .server
        }
    }
}

// MARK: - Client

/// The creator calls on one session. `featureOn` must read `miniTemplate` from `POST /api/config/features`.
public struct MiniTemplateClient: Sendable {
    public let api: FeatureAPIClient
    public init(api: FeatureAPIClient) { self.api = api }

    public func validate(_ request: MiniTemplateRequest) async throws -> MiniTemplateValidation {
        try await api.post(MiniTemplateAPI.validate, request)
    }
    public func submit(_ request: MiniTemplateRequest, mode: MiniTemplateSubmitBody.Mode, requestId: String) async throws -> MiniTemplateSubmitResult {
        try await api.post(MiniTemplateAPI.submit, MiniTemplateSubmitBody(request: request, requestId: requestId, mode: mode))
    }
    public func setAllowForks(topicId: Int, allowForks: Bool) async throws -> MiniTemplateAllowForks {
        try await api.post(MiniTemplateAPI.allowForks, MiniTemplateAllowForks(topicId: topicId, allowForks: allowForks))
    }

    public func walkConsentStatus() async throws -> WalkConsentState {
        try await api.call(.post, MiniTemplateAPI.walkConsentStatus)
    }
    /// `REVOKE` also purges every walk draft's geometry on the server.
    public func setWalkConsent(_ event: WalkConsentBody.Event, requestId: String = FeatureAPIClient.newRequestID("walk-consent")) async throws -> WalkConsentState {
        try await api.post(MiniTemplateAPI.walkConsent, WalkConsentBody(event: event, requestId: requestId))
    }
    public func saveWalk(_ body: WalkSaveBody) async throws -> WalkSaveResult {
        try await api.post(MiniTemplateAPI.walkSave, body)
    }
    public func walks() async throws -> [WalkDraftRow] {
        try await api.call(.post, MiniTemplateAPI.walkList)
    }
    public func walkDetail(_ id: Int) async throws -> WalkDraftDetail {
        try await api.post(MiniTemplateAPI.walkDetail, WalkDraftRef(trackDraftId: id))
    }
    public func deleteWalk(_ id: Int) async throws {
        let _: FeatureAPIEmpty = try await api.post(MiniTemplateAPI.walkDelete, WalkDraftRef(trackDraftId: id))
    }
    public func walkToMini(_ id: Int) async throws -> MiniTemplatePrefill {
        try await api.post(MiniTemplateAPI.walkToMini, WalkDraftRef(trackDraftId: id))
    }

    public func fork(sourceTopicId: Int, targetCityCode: String, requestId: String) async throws -> ForkResult {
        try await api.post(MiniTemplateAPI.fork, ForkBody(requestId: requestId, sourceTopicId: sourceTopicId, targetCityCode: targetCityCode))
    }
    public func forkCredits(topicId: Int) async throws -> ForkCredits {
        try await api.post(MiniTemplateAPI.forkCredits, TopicRef(topicId: topicId), anonymous: true)
    }
    /// nil = me.
    public func stats(memberId: Int?) async throws -> CreatorStats {
        try await api.post(MiniTemplateAPI.stats, CreatorStatsBody(memberId: memberId), anonymous: memberId != nil)
    }
    public func templates(_ tab: CreatorTemplatesBody.Tab) async throws -> [CreatorTemplateRow] {
        try await api.post(MiniTemplateAPI.templates, CreatorTemplatesBody(tab: tab))
    }
}
