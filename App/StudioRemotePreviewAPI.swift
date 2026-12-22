#if DEBUG
import Foundation
import CryptoKit

/// Only a previously saved, server-read version may be confirmed. Keep no script or answers in the sheet.
struct StudioReviewVersion {
    let vaultId: UUID
    let projectId: UUID
    let version: Int
    let title: String
    let digest: String

    init(index: StudioVaultIndex, project: StudioVaultIndex.Project, version: Int,
         copy: StudioVaultIndex.Copy) throws {
        guard index.valid, index.projects.contains(project), (1...project.latestVersion).contains(version),
              copy.projectId == project.id, copy.version == version else { throw APIError.malformedResponse }
        let data = Data(copy.document.utf8)
        let story = try StudioStory.decodeDocument(data)
        guard version != project.currentVersion || story.title == project.title else { throw APIError.malformedResponse }
        // A frozen copy with a local blocker cannot be offered for review.
        guard StudioTrialSimulation(story: story).publishable else { throw APIError.malformedResponse }
        self.vaultId = index.vaultId
        self.projectId = project.id
        self.version = version
        self.title = story.title
        self.digest = SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
    }

    init(history: StudioReviewHistory.Item) {
        vaultId = history.receipt.vaultId
        projectId = history.receipt.projectId
        version = history.receipt.version
        title = history.title
        digest = history.receipt.digest
    }

    var statusRoute: StudioRemoteRoute { .submissionStatus(vaultId, projectId, version) }

    func submit(requestId: UUID) -> StudioRemoteRoute {
        .submit(.init(vaultId: vaultId, projectId: projectId, version: version, requestId: requestId))
    }
}

struct StudioLayoutComparison: Decodable {
    let referenceId, candidateId: UUID
    let referenceScenes, candidateScenes: Int
    let sameLayout, sameDocument: Bool
    let changedScenes: [Int]

    func matches(_ reference: StudioReviewReceipt, _ candidate: StudioReviewReceipt) -> Bool {
        guard referenceId == reference.submissionId, candidateId == candidate.submissionId,
              referenceId != candidateId, sameDocument == (reference.digest == candidate.digest),
              (1...128).contains(referenceScenes), (1...128).contains(candidateScenes),
              sameLayout == changedScenes.isEmpty, !sameDocument || sameLayout else { return false }
        let maxScene = max(referenceScenes, candidateScenes)
        guard changedScenes.count <= maxScene, changedScenes == Set(changedScenes).sorted(),
              changedScenes.allSatisfy({ (1...maxScene).contains($0) }) else { return false }
        return Set((min(referenceScenes, candidateScenes)..<maxScene).map { $0 + 1 }).isSubset(of: changedScenes)
    }
}

struct StudioReviewHistory: Decodable {
    struct Item: Decodable, Identifiable {
        let id: Int
        let title: String
        let receipt: StudioReviewReceipt

        private enum Keys: CodingKey { case id, title }
        init(from decoder: Decoder) throws {
            let fields = try decoder.container(keyedBy: Keys.self)
            id = try fields.decode(Int.self, forKey: .id)
            title = try fields.decode(String.self, forKey: .title)
            receipt = try StudioReviewReceipt(from: decoder)
        }
    }
    let items: [Item]
    let hasMore: Bool

    func valid(after previous: [Item]) -> Bool {
        guard items.count <= 20, !hasMore || items.count == 20 else { return false }
        var seen = Set(previous.map(\.receipt.submissionId))
        var before = previous.last?.id
        for item in items {
            let receipt = item.receipt
            guard item.id > 0, before.map({ item.id < $0 }) ?? true, seen.insert(receipt.submissionId).inserted,
                  (1...Int(Int32.max)).contains(receipt.version), receipt.digest.utf8.count == 64,
                  receipt.digest.utf8.allSatisfy({ (48...57).contains($0) || (97...102).contains($0) }),
                  !item.title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
                  item.title.unicodeScalars.count <= 96 else { return false }
            before = item.id
        }
        return true
    }
}

struct StudioReviewReceipt: Decodable {
    enum Status: String, Decodable { case pending = "PENDING", approved = "APPROVED", rejected = "REJECTED", withdrawn = "WITHDRAWN" }
    let submissionId: UUID
    let vaultId: UUID
    let projectId: UUID
    let version: Int
    let status: Status
    let digest: String
    let feedback: String?

    func matches(_ target: StudioReviewVersion, previous: Self? = nil) -> Bool {
        guard vaultId == target.vaultId, projectId == target.projectId, version == target.version,
              digest == target.digest else { return false }
        guard let previous else { return true }
        return previous.submissionId == submissionId && (previous.status == .pending || previous.status == status)
    }
}

/// Only whole, non-overlapping UTC weeks are comparable. No rolling totals or caller-defined filters.
enum StudioWeekly {
    enum Band: String, Decodable {
        case none = "NONE", pending = "PENDING", five = "FIVE", ten = "TEN"
        case twentyFive = "TWENTY_FIVE", hundred = "HUNDRED"
        var label: String {
            switch self {
            case .none: "暂无数据"
            case .pending: "待积累"
            case .five: "5–9"
            case .ten: "10–24"
            case .twentyFive: "25–99"
            case .hundred: "100 及以上"
            }
        }
        func permits(_ share: Share) -> Bool {
            switch self {
            case .none: share == .none
            case .pending: share == .pending
            case .five: share == .pending || share == .zero
            default: share != .none
            }
        }
    }

    enum Share: String, Decodable {
        case none = "NONE", pending = "PENDING", zero = "ZERO"
        case low = "LOW", medium = "MEDIUM", high = "HIGH"
        var label: String {
            switch self {
            case .none: "暂无数据"
            case .pending: "待积累"
            case .zero: "0%"
            case .low: "大于 0%，低于 40%"
            case .medium: "40% 至不足 70%"
            case .high: "70% 及以上"
            }
        }
    }

    static func valid(_ dates: [String]) -> Bool {
        guard dates.count == 4 else { return false }
        var calendar = Calendar(identifier: .iso8601)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.calendar = calendar
        formatter.timeZone = calendar.timeZone
        formatter.dateFormat = "yyyy-MM-dd"
        var newer: Date?
        for text in dates {
            guard let day = formatter.date(from: text), formatter.string(from: day) == text,
                  calendar.component(.weekday, from: day) == 2 else { return false }
            if let newer, newer.timeIntervalSince(day) != 604800 { return false }
            newer = day
        }
        return true
    }
}

struct StudioJourney: Decodable {
    struct Week: Decodable {
        struct Scene: Decodable {
            let scene: Int, pass: StudioWeekly.Share
            var wrong: StudioWeekly.Share? = nil
            var slow: StudioWeekly.Share? = nil
            var reportedExit: StudioWeekly.Share? = nil
            var reportedDeepHint: StudioWeekly.Share? = nil

            func valid(in band: StudioWeekly.Band) -> Bool {
                let details = [wrong, slow, reportedExit, reportedDeepHint].compactMap { $0 }
                return band.permits(pass) && (details.isEmpty || details.count == 4 && details.allSatisfy(band.permits))
            }
        }
        let weekStart: String
        let rooms: StudioWeekly.Band
        let completion: StudioWeekly.Share
        let stages: [Scene]
    }
    struct Stage: Decodable { let scene: Int, entered: Int, passed: Int }
    let submissionId: UUID
    let digest: String
    let stages: [Stage]?
    var weeks: [Week]? = nil

    func matches(_ id: UUID, _ expected: String) -> Bool {
        guard submissionId == id, digest == expected else { return false }
        if let weeks {
            guard stages == nil, StudioWeekly.valid(weeks.map(\.weekStart)),
                  let size = weeks.first?.stages.count, (1...128).contains(size) else { return false }
            return weeks.allSatisfy { week in
                week.rooms.permits(week.completion) && week.stages.count == size &&
                week.stages.enumerated().allSatisfy { offset, item in
                    item.scene == offset + 1 && item.valid(in: week.rooms)
                }
            }
        }
        guard let stages, stages.count <= 128 else { return false }
        var last = 0
        for stage in stages {
            guard stage.scene > last, stage.scene <= 128, stage.entered > 0,
                  stage.passed >= 0, stage.passed <= stage.entered else { return false }
            last = stage.scene
        }
        return true
    }
}

struct StudioReleaseInfo: Decodable, Equatable {
    let submissionId: UUID
    let digest: String
    let revision: Int
    let listed: Bool
    let runs: Int?
    let completed: Int?

    var valid: Bool {
        guard digest.utf8.count == 64, digest.utf8.allSatisfy({ (48...57).contains($0) || (97...102).contains($0) }),
              revision >= 0 else { return false }
        if runs == nil && completed == nil { return true }
        guard let runs, let completed else { return false }
        return completed >= 0 && completed <= runs
    }

    func matches(id: UUID, digest expected: String, after previous: Self? = nil) -> Bool {
        guard valid, submissionId == id, digest == expected else { return false }
        guard let previous else { return true }
        return previous.submissionId == id && previous.digest == expected && revision >= previous.revision
            && (revision > previous.revision || listed == previous.listed)
    }
}

struct StudioReleasePointer: Decodable, Equatable {
    let inviteId, submissionId: UUID?
    let version, revision: Int
    let listed: Bool
    let reason: String

    struct Change: Codable {
        let submissionId: UUID
        let expectedRevision: Int
        let requestId: UUID
        let reason: String

        var valid: Bool {
            (0..<Int(Int32.max)).contains(expectedRevision) && StudioReleasePointer.validReason(reason)
        }
    }

    static func validReason(_ reason: String) -> Bool {
        (1...200).contains(reason.unicodeScalars.count) &&
            reason == reason.trimmingCharacters(in: .whitespacesAndNewlines) &&
            reason.unicodeScalars.allSatisfy { $0.value >= 32 && !(127...159).contains($0.value) }
    }

    var valid: Bool {
        if revision == 0 {
            return inviteId == nil && submissionId == nil && version == 0 && !listed && reason.isEmpty
        }
        return (1...Int(Int32.max)).contains(revision) && (1...Int(Int32.max)).contains(version) &&
            inviteId != nil && submissionId != nil && Self.validReason(reason)
    }

    func follows(_ previous: Self?) -> Bool {
        guard valid else { return false }
        guard let previous else { return true }
        guard revision >= previous.revision, previous.inviteId == nil || inviteId == previous.inviteId else { return false }
        // Delisting a version pauses this code without changing the project revision.
        return revision > previous.revision ||
            (submissionId == previous.submissionId && version == previous.version && reason == previous.reason)
    }

    func confirms(_ change: Change, from previous: Self, version expected: Int) -> Bool {
        change.valid && previous.valid && follows(previous) && previous.submissionId != change.submissionId &&
            previous.revision == change.expectedRevision && revision == change.expectedRevision + 1 &&
            submissionId == change.submissionId && version == expected &&
            listed && reason == change.reason
    }
}

enum StudioReleaseInvitation: Equatable {
    case fixed(UUID)
    case project(UUID)

    private static let prefix = "default:"

    init?(_ text: String) {
        let value = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if value.hasPrefix(Self.prefix) {
            guard let id = UUID(uuidString: String(value.dropFirst(Self.prefix.count))) else { return nil }
            self = .project(id)
        } else {
            guard let id = UUID(uuidString: value) else { return nil }
            self = .fixed(id)
        }
    }

    var code: String {
        switch self {
        case .fixed(let id): return id.uuidString
        case .project(let id): return Self.prefix + id.uuidString
        }
    }

    func launch(teamId: Int, requestId: UUID = UUID()) -> StudioRemoteRoute {
        switch self {
        case .fixed(let id): return .launch(id, teamId, requestId)
        case .project(let id): return .launchDefault(id, teamId, requestId)
        }
    }
}

struct StudioReleasePage: Decodable {
    struct Item: Decodable, Identifiable {
        let id: Int
        let submissionId: UUID
        let title: String
        let version: Int
        let digest: String
        let revision: Int
        let listed: Bool
        let runs: Int?
        let completed: Int?
        var info: StudioReleaseInfo {
            .init(submissionId: submissionId, digest: digest, revision: revision,
                  listed: listed, runs: runs, completed: completed)
        }
    }

    let items: [Item]
    let hasMore: Bool

    func valid(after previous: [Item]) -> Bool {
        var seen = Set(previous.map(\.submissionId))
        var before = previous.last?.id
        guard items.count <= 20, !hasMore || items.count == 20 else { return false }
        for item in items {
            guard item.id > 0, before.map({ item.id < $0 }) ?? true,
                  seen.insert(item.submissionId).inserted, item.info.valid, (1...Int(Int32.max)).contains(item.version),
                  !item.title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
                  item.title.unicodeScalars.count <= 96 else { return false }
            before = item.id
        }
        return true
    }
}

enum StudioRemoteRoute {
    struct Answer: Codable {
        let teamId: Int
        let roomId: UUID
        let revision: Int
        let requestId: UUID
        let answer: String

        func encoded() throws -> Data {
            guard teamId > 0, revision >= 0, !answer.isEmpty, answer.utf16.count <= 8192 else {
                throw APIError.invalidRequest
            }
            let encoder = JSONEncoder()
            encoder.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
            return try encoder.encode(self)
        }
    }

    struct Signal: Codable {
        let teamId: Int
        let roomId: UUID
        let revision: Int
        let requestId: UUID
        let toSlot: Int
        let kind: String
        var option: Int? = nil
        static let kinds = ["thanks", "help", "ready", "hint"]

        static func allows(_ kind: String, option: Int?) -> Bool {
            guard kinds.contains(kind) else { return false }
            guard let option else { return true }
            return kind != "thanks" && (1...8).contains(option)
        }
    }
    struct Mute: Codable {
        let teamId: Int
        let roomId: UUID
        let slot: Int
        let muted: Bool
        let expectedRevision: Int
        let requestId: UUID

        var valid: Bool { teamId > 0 && slot > 0 && (0..<Int(Int32.max)).contains(expectedRevision) }
    }
    struct Report: Codable {
        enum Reason: String, Codable, CaseIterable {
            case spam = "SPAM"
            case harassment = "HARASSMENT"
            case inappropriate = "INAPPROPRIATE"
        }
        let teamId: Int
        let roomId: UUID
        let signalId: UUID
        let reason: Reason
        let requestId: UUID
    }
    struct Submit: Codable {
        let vaultId: UUID
        let projectId: UUID
        let version: Int
        let requestId: UUID
    }
    struct Withdraw: Codable {
        let submissionId: UUID
        let requestId: UUID
    }
    private struct Listing: Codable {
        let submissionId: UUID
        let expectedRevision: Int
        let listed: Bool
    }
    private struct Launch: Codable {
        let submissionId: UUID
        let teamId: Int
        let requestId: UUID
    }
    private struct LaunchDefault: Codable {
        let inviteId: UUID
        let teamId: Int
        let requestId: UUID
    }
    case releaseDefault(UUID)
    case setDefault(StudioReleasePointer.Change)
    case launchDefault(UUID, Int, UUID)
    case launchPublic(StudioDirectoryRoute.Launch)
    case site(StudioSiteBindingRoute)
    case releaseMine(before: Int?)
    case journey(UUID)
    case releaseInfo(UUID)
    case listing(UUID, Int, Bool)
    case launch(UUID, Int, UUID)
    case compare(UUID, UUID)
    case submissionHistory(before: Int?)
    case manuscript(UUID)
    case revise(StudioRevisionDraft)
    case submissionStatus(UUID, UUID, Int)
    case submit(Submit)
    case withdraw(Withdraw)
    case signal(Signal)
    case mute(Mute)
    case report(Report)
    case signalReport(Int, UUID, UUID)
    case topics(before: Int?)
    case metrics(Int)
    case retestPlan(Int, Int)
    case releaseRetestPlan(UUID, String, Int)
    case retestSave(StudioRetestPlan.Save)
    case preview(StudioStory)
    case start(Int, UUID, StudioStory)
    case state(Int)
    case answer(Answer)
    case vault(StudioVaultRoute)

    var reportTarget: (teamId: Int, roomId: UUID, signalId: UUID)? {
        switch self {
        case .report(let input): return (input.teamId, input.roomId, input.signalId)
        case .signalReport(let team, let room, let signal): return (team, room, signal)
        default: return nil
        }
    }

    private static let media = "application/vnd.chein.studio+json"

    private static func jsonBody(_ value: some Encodable) throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
        return try encoder.encode(value)
    }

    func request(baseURL: URL, token: String) throws -> URLRequest {
        let path: String, body: Data?, type: String?
        switch self {
        case .launchPublic(let input):
            return try StudioDirectoryRoute.launch(input).request(baseURL: baseURL, token: token)
        case .site(let binding): return try binding.request(baseURL: baseURL, token: token)
        case .compare(let reference, let candidate):
            guard reference != candidate else { throw APIError.invalidRequest }
            path = "submissions/compare?referenceId=\(reference)&candidateId=\(candidate)"
            body = nil
            type = nil
        case .submissionHistory(let before):
            if let before, before <= 0 { throw APIError.invalidRequest }
            path = "submissions/history" + (before.map { "?beforeId=\($0)" } ?? "")
            body = nil
            type = nil
        case .releaseMine(let before):
            if let before, before <= 0 { throw APIError.invalidRequest }
            path = "releases/mine" + (before.map { "?beforeId=\($0)" } ?? "")
            body = nil
            type = nil
        case .releaseDefault(let submission):
            path = "releases/default?submissionId=\(submission)"
            body = nil
            type = nil
        case .setDefault(let change):
            guard change.valid else { throw APIError.invalidRequest }
            path = "releases/default"
            type = "application/json"
            body = try Self.jsonBody(change)
        case .launchDefault(let invite, let team, let requestId):
            guard team > 0 else { throw APIError.invalidRequest }
            path = "releases/launch-default"
            type = "application/json"
            body = try Self.jsonBody(LaunchDefault(inviteId: invite, teamId: team, requestId: requestId))
        case .journey(let submission):
            path = "releases/journey?submissionId=\(submission)"
            body = nil
            type = nil
        case .releaseInfo(let submission):
            path = "releases/info?submissionId=\(submission)"
            body = nil
            type = nil
        case .listing(let submission, let revision, let listed):
            guard revision >= 0 else { throw APIError.invalidRequest }
            path = "releases/listing"
            type = "application/json"
            body = try Self.jsonBody(Listing(submissionId: submission, expectedRevision: revision, listed: listed))
        case .launch(let submission, let team, let requestId):
            guard team > 0 else { throw APIError.invalidRequest }
            path = "releases/launch"
            type = "application/json"
            body = try Self.jsonBody(Launch(submissionId: submission, teamId: team, requestId: requestId))
        case .manuscript(let id):
            path = "submissions/copy?submissionId=\(id)"
            type = nil
            body = nil
        case .revise(let input):
            guard input.valid else { throw APIError.invalidRequest }
            path = "submissions/revise"
            type = "application/json"
            body = try Self.jsonBody(input)
        case .submissionStatus(let vault, let project, let version):
            guard (1...Int(Int32.max)).contains(version) else { throw APIError.invalidRequest }
            path = "submissions/status?projectId=\(project)&version=\(version)&vaultId=\(vault)"
            body = nil
            type = nil
        case .submit(let input):
            guard (1...6).contains(input.version) else { throw APIError.invalidRequest }
            path = "submissions/submit"
            type = "application/json"
            body = try Self.jsonBody(input)
        case .withdraw(let input):
            path = "submissions/withdraw"
            type = "application/json"
            body = try Self.jsonBody(input)
        case .topics(let before):
            if let before, before <= 0 { throw APIError.invalidRequest }
            path = "publisher/topics" + (before.map { "?beforeTopicId=\($0)" } ?? "")
            body = nil
            type = nil
        case .metrics(let topic):
            guard topic > 0 else { throw APIError.invalidRequest }
            path = "publisher/metrics?topicId=\(topic)"
            body = nil
            type = nil
        case .retestPlan(let topic, let node):
            guard topic > 0, node > 0 else { throw APIError.invalidRequest }
            path = "retest/plan?topicId=\(topic)&nodeId=\(node)"
            body = nil
            type = nil
        case .releaseRetestPlan(let id, let digest, let scene):
            guard StudioRetestScope.valid(digest, scene) else { throw APIError.invalidRequest }
            path = "retest/plan?submissionId=\(id)&digest=\(digest)&scene=\(scene)"
            body = nil
            type = nil
        case .retestSave(let input):
            guard input.valid else { throw APIError.invalidRequest }
            path = "retest/save"
            type = "application/json"
            body = try Self.jsonBody(input)
        case .mute(let input):
            guard input.valid else { throw APIError.invalidRequest }
            path = "channel/mute"
            type = "application/json"
            body = try Self.jsonBody(input)
        case .report(let input):
            guard input.teamId > 0 else { throw APIError.invalidRequest }
            path = "channel/report"
            type = "application/json"
            body = try Self.jsonBody(input)
        case .signalReport(let team, let room, let signal):
            guard team > 0 else { throw APIError.invalidRequest }
            path = "channel/report?teamId=\(team)&roomId=\(room)&signalId=\(signal)"
            type = nil
            body = nil
        case .signal(let event):
            guard event.teamId > 0, (0...Int(Int32.max)).contains(event.revision), event.toSlot > 0,
                  Signal.allows(event.kind, option: event.option) else { throw APIError.invalidRequest }
            path = "channel/signal"
            type = "application/json"
            body = try Self.jsonBody(event)
        case .preview(let story):
            path = "preview"
            type = Self.media
            body = try story.encodedFile()
        case .start(let team, let id, let story):
            guard team > 0 else { throw APIError.invalidRequest }
            path = "channel/start?teamId=\(team)&requestId=\(id.uuidString)"
            type = Self.media
            body = try story.encodedFile()
        case .state(let team):
            guard team > 0 else { throw APIError.invalidRequest }
            path = "channel/state?teamId=\(team)"
            type = nil
            body = nil
        case .answer(let answer):
            path = "channel/answer"
            type = "application/json"
            body = try answer.encoded()
        case .vault(let vault):
            path = try vault.path()
            body = vault.body
            type = body == nil ? nil : Self.media
        }
        guard AuthRequestBuilder.isValidToken(token), baseURL.scheme == "https",
              let url = URL(string: baseURL.appendingPathComponent("api/studio/").absoluteString + path)
        else { throw APIError.invalidRequest }
        var request = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData)
        switch self {
        case .releaseDefault, .releaseMine, .journey, .releaseInfo, .compare, .submissionHistory, .manuscript, .submissionStatus, .topics, .metrics, .retestPlan, .releaseRetestPlan, .state, .signalReport, .vault(.read): request.httpMethod = "GET"
        default: request.httpMethod = "POST"
        }
        request.httpShouldHandleCookies = false
        request.setValue(token, forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.setValue(type, forHTTPHeaderField: "Content-Type")
        request.httpBody = body
        return request
    }

    /// Reconstruct the one canonical request. Reject aliases, extra fields, alternate
    /// methods, cookies, streamed bodies and scripts containing local archive metadata.
    static func accepts(_ request: URLRequest, baseURL: URL) -> Bool {
        guard let url = request.url, url.absoluteString.hasPrefix(baseURL.appendingPathComponent("api/studio/").absoluteString),
              !request.httpShouldHandleCookies, request.httpBodyStream == nil,
              let token = request.value(forHTTPHeaderField: "Authorization"),
              let parts = URLComponents(url: url, resolvingAgainstBaseURL: false) else { return false }
        let group = url.deletingLastPathComponent().lastPathComponent
        if ["public-review", "directory", "trial"].contains(group) || url.lastPathComponent == "catalog" {
            return StudioDirectoryRoute.accepts(request, baseURL: baseURL)
        }
        if group == "phrases" || url.lastPathComponent == "phrases" {
            return StudioCrewPhraseRoute.accepts(request, baseURL: baseURL)
        }
        if group == "preview" {
            return StudioSchemaRoute.accepts(request, baseURL: baseURL)
        }
        if group == "adaptation" {
            return StudioAdaptationRoute.accepts(request, baseURL: baseURL)
        }
        if group == "crew" {
            return StudioCrewRoute.accepts(request, baseURL: baseURL)
        }
        if group == "releases", url.lastPathComponent == "observation" {
            return StudioJourneyObservation.accepts(request, baseURL: baseURL)
        }
        if group == "companion" {
            return StudioCompanionRoute.accepts(request, baseURL: baseURL)
        }
        if group == "memory" {
            return StudioMemoryRoute.accepts(request, baseURL: baseURL)
        }
        if group == "season" {
            return StudioSeasonRoute.accepts(request, baseURL: baseURL)
        }
        if ["status", "apply", "withdraw"].contains(url.lastPathComponent),
           url.deletingLastPathComponent().lastPathComponent == "publisher" {
            return StudioPublisherGrantRoute.accepts(request, baseURL: baseURL)
        }
        let route: Self
        let query = parts.queryItems ?? []
        switch url.lastPathComponent {
        case "photos" where url.path.hasSuffix("/sites/photos"),
             "search" where url.path.hasSuffix("/sites/search"),
             "landmarks" where url.path.hasSuffix("/sites/landmarks"),
             "bind" where url.path.hasSuffix("/sites/bind"), "status" where url.path.hasSuffix("/sites/status"):
            guard let binding = StudioSiteBindingRoute.parse(request) else { return false }
            route = .site(binding)
        case "plan" where query.count == 3:
            guard let id = UUID(uuidString: query[0].value ?? ""), let digest = query[1].value,
                  let scene = Int(query[2].value ?? "") else { return false }
            route = .releaseRetestPlan(id, digest, scene)
        case "plan":
            guard query.count == 2, let topic = Int(query[0].value ?? ""),
                  let node = Int(query[1].value ?? "") else { return false }
            route = .retestPlan(topic, node)
        case "save" where url.path.hasSuffix("/retest/save"):
            guard let body = request.httpBody, body.count <= 8192,
                  let input = try? JSONDecoder().decode(StudioRetestPlan.Save.self, from: body)
            else { return false }
            route = .retestSave(input)
        case "open", "save", "read", "restore", "delete":
            guard let vault = StudioVaultRoute.parse(url.lastPathComponent, query, request.httpBody) else { return false }
            route = .vault(vault)
        case "compare":
            guard query.count == 2, let reference = UUID(uuidString: query[0].value ?? ""),
                  let candidate = UUID(uuidString: query[1].value ?? "") else { return false }
            route = .compare(reference, candidate)
        case "history":
            if query.isEmpty { route = .submissionHistory(before: nil) }
            else if query.count == 1, let before = Int(query[0].value ?? "") { route = .submissionHistory(before: before) }
            else { return false }
        case "mine":
            if query.isEmpty { route = .releaseMine(before: nil) }
            else if query.count == 1, let before = Int(query[0].value ?? "") { route = .releaseMine(before: before) }
            else { return false }
        case "journey":
            guard query.count == 1, let id = UUID(uuidString: query[0].value ?? "") else { return false }
            route = .journey(id)
        case "info":
            guard query.count == 1, let id = UUID(uuidString: query[0].value ?? "") else { return false }
            route = .releaseInfo(id)
        case "default" where request.httpMethod == "GET":
            guard query.count == 1, let id = UUID(uuidString: query[0].value ?? "") else { return false }
            route = .releaseDefault(id)
        case "default":
            guard let body = request.httpBody, body.count <= 2048,
                  let change = try? JSONDecoder().decode(StudioReleasePointer.Change.self, from: body)
            else { return false }
            route = .setDefault(change)
        case "launch-default":
            guard let body = request.httpBody, body.count < 512,
                  let input = try? JSONDecoder().decode(LaunchDefault.self, from: body) else { return false }
            route = .launchDefault(input.inviteId, input.teamId, input.requestId)
        case "listing":
            guard let body = request.httpBody, body.count < 512,
                  let input = try? JSONDecoder().decode(Listing.self, from: body) else { return false }
            route = .listing(input.submissionId, input.expectedRevision, input.listed)
        case "launch":
            guard let body = request.httpBody, body.count < 512,
                  let input = try? JSONDecoder().decode(Launch.self, from: body) else { return false }
            route = .launch(input.submissionId, input.teamId, input.requestId)
        case "copy":
            guard query.count == 1, let id = UUID(uuidString: query[0].value ?? "") else { return false }
            route = .manuscript(id)
        case "revise":
            guard let body = request.httpBody, body.count < 1024,
                  let input = try? JSONDecoder().decode(StudioRevisionDraft.self, from: body)
            else { return false }
            route = .revise(input)
        case "status":
            guard query.count == 3, let project = UUID(uuidString: query[0].value ?? ""),
                  let version = Int(query[1].value ?? ""), let vault = UUID(uuidString: query[2].value ?? "")
            else { return false }
            route = .submissionStatus(vault, project, version)
        case "submit":
            guard let body = request.httpBody, body.count < 512,
                  let input = try? JSONDecoder().decode(Submit.self, from: body) else { return false }
            route = .submit(input)
        case "withdraw":
            guard let body = request.httpBody, body.count < 512,
                  let input = try? JSONDecoder().decode(Withdraw.self, from: body) else { return false }
            route = .withdraw(input)
        case "topics":
            if query.isEmpty { route = .topics(before: nil) }
            else if query.count == 1, let cursor = Int(query[0].value ?? "") { route = .topics(before: cursor) }
            else { return false }
        case "metrics":
            guard query.count == 1, let topic = Int(query[0].value ?? "") else { return false }
            route = .metrics(topic)
        case "mute":
            guard let body = request.httpBody, body.count < 512,
                  let input = try? JSONDecoder().decode(Mute.self, from: body) else { return false }
            route = .mute(input)
        case "report" where request.httpMethod == "GET":
            guard query.count == 3, let team = Int(query[0].value ?? ""),
                  let room = UUID(uuidString: query[1].value ?? ""),
                  let signal = UUID(uuidString: query[2].value ?? "") else { return false }
            route = .signalReport(team, room, signal)
        case "report":
            guard let body = request.httpBody, body.count < 512,
                  let input = try? JSONDecoder().decode(Report.self, from: body) else { return false }
            route = .report(input)
        case "signal":
            guard let data = request.httpBody, data.count < 1024,
                  let event = try? JSONDecoder().decode(Signal.self, from: data) else { return false }
            route = .signal(event)
        case "state":
            guard query.count == 1, let team = Int(query[0].value ?? "") else { return false }
            route = .state(team)
        case "answer":
            guard let body = request.httpBody, body.count <= 65536,
                  let answer = try? JSONDecoder().decode(Answer.self, from: body) else { return false }
            route = .answer(answer)
        case "preview", "start":
            guard let body = request.httpBody, let story = try? StudioStory.decodeDocument(body) else { return false }
            if url.lastPathComponent == "start" {
                guard query.count == 2, let team = Int(query[0].value ?? ""),
                      let id = UUID(uuidString: query[1].value ?? "") else { return false }
                route = .start(team, id, story)
            } else {
                route = .preview(story)
            }
        default: return false
        }
        guard let expected = try? route.request(baseURL: baseURL, token: token) else { return false }
        return expected.url?.absoluteString == url.absoluteString && expected.httpMethod == request.httpMethod
            && expected.httpBody == request.httpBody && expected.allHTTPHeaderFields == request.allHTTPHeaderFields
    }
}

struct StudioRemoteReport: Decodable {
    struct Capability: Decodable {
        let key, input, resolution, device, fallback: String
        let version, channelMembers: Int
    }
    var requiredGames: [Capability]? = nil
    struct Issue: Decodable { let scene: Int, code: String, message: String }
    struct Path: Decodable { let route: StudioRouteKey, scenes: [Int] }
    let playable: Bool
    let issues: [Issue]
    let paths: [Path]
    let suggestions: [Issue]

    init(playable: Bool, issues: [Issue], paths: [Path], suggestions: [Issue] = []) {
        self.playable = playable
        self.issues = issues
        self.paths = paths
        self.suggestions = suggestions
    }

    private enum CodingKeys: CodingKey { case playable, issues, paths, suggestions, requiredGames }

    init(from decoder: Decoder) throws {
        let data = try decoder.container(keyedBy: CodingKeys.self)
        // Older TEST hosts omit advisory content. Advice must never change the verdict.
        self.init(playable: try data.decode(Bool.self, forKey: .playable),
                  issues: try data.decode([Issue].self, forKey: .issues),
                  paths: try data.decode([Path].self, forKey: .paths),
                  suggestions: (try? data.decodeIfPresent([Issue].self, forKey: .suggestions)) ?? [])
        if data.contains(.requiredGames) {
            requiredGames = try data.decode([Capability].self, forKey: .requiredGames)
        }
    }

    func advice(for story: StudioStory) -> [Issue] {
        guard playable, matches(story) else { return [] }
        return suggestions.filter {
            (0...story.scenes.count).contains($0.scene) && !$0.code.isEmpty &&
                !$0.message.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        }
    }

    func matches(_ story: StudioStory) -> Bool {
        if !playable {
            return paths.isEmpty && !issues.isEmpty && issues.allSatisfy {
                (0...story.scenes.count).contains($0.scene) && !$0.code.isEmpty && !$0.message.isEmpty
            }
        }
        if let requiredGames {
            let expected = Set(story.scenes.map(\.capability))
            guard requiredGames.count == expected.count, Set(requiredGames.map(\.key)) == expected,
                  requiredGames.allSatisfy({ $0.version == 1 && $0.channelMembers == ($0.key == "partners" ? 2 : 1)
                      && ["local","server","choice","twoRoles"].contains($0.resolution) })
            else { return false }
        }
        guard issues.isEmpty, story.issue == nil else { return false }
        let expected = StudioRehearsalPlan(story: story).routes
        return paths.count == expected.count && zip(paths, expected).allSatisfy { received, route in
            received.route == route.id && received.scenes == route.numbers
        }
    }
}

extension StudioRemoteReport {
    /// Fold local blockers into the same check result. A server pass with a local blocker becomes
    /// "not playable" with no paths, which `matches(_:)` still accepts, so the view is unchanged.
    func applyingLocalChecks(_ local: StudioValidationReport, for story: StudioStory) -> StudioRemoteReport {
        let blockers = local.blockers
        guard !blockers.isEmpty else { return self }
        let added = blockers.map { issue in
            Issue(scene: StudioAuthoringGraph.sceneNumber(issue.target.id, in: story),
                  code: issue.code.rawValue, message: issue.code.message)
        }
        var seen = Set<String>()
        let merged = (playable ? [] : issues) + added
        return StudioRemoteReport(playable: false, issues: merged.filter {
            seen.insert("\($0.scene)|\($0.code)").inserted
        }, paths: [])
    }
}

struct StudioSignalReceipt: Decodable, Equatable {
    enum Status: String, Decodable {
        case pending = "PENDING"
        case upheld = "UPHELD"
        case dismissed = "DISMISSED"
    }
    let reportId, roomId, signalId: UUID
    let reason: StudioRemoteRoute.Report.Reason
    let status: Status

    func matches(_ route: StudioRemoteRoute, after previous: Self? = nil) -> Bool {
        guard let target = route.reportTarget, target.roomId == roomId, target.signalId == signalId else { return false }
        if case .report(let input) = route, reason != input.reason { return false }
        guard let previous else { return true }
        return previous.roomId == roomId && previous.signalId == signalId && previous.reportId == reportId &&
            previous.reason == reason && (previous.status == .pending || previous.status == status)
    }
}

struct StudioChannelState: Decodable {
    let roomId: UUID
    let revision: Int
    let scene: Int
    let game: String?
    let prompt: String?
    let options: [String]?
    let clue: String?
    let waiting: Bool
    let finished: Bool
    let feedback: String?
    let field: String?
    var directorA: String? = nil
    var directorB: String? = nil

    struct Peer: Decodable { let slot: Int, role: String }
    struct Interaction: Decodable {
        let id: UUID, fromSlot: Int, toSlot: Int, kind: String, scene: Int
        var option: Int? = nil
    }
    var mySlot: Int? = nil
    var peers: [Peer]? = nil
    var signals: [Interaction]? = nil
    var remainingSignals: Int? = nil
    var mutedSlots: [Int]? = nil
    var muteRevision: Int? = nil
    var releaseId: UUID? = nil
    var lastAnswerRequestId: UUID? = nil
    var kit: StudioKitBoard? = nil
    struct Publication: Decodable, Equatable, Sendable {
        let workId: UUID
        let revision, topicId, activityId: Int
        let nodeId: Int?
    }
    var publication: Publication? = nil
    struct Pack: Decodable { let envelope: Data, theme: Data }
    var stationPack: Pack? = nil
    struct Visit: Codable, Equatable {
        let landmark, address, observation, alternative: String
        let revision: Int
        var safetyNotice: String? = nil
        var indoorAlternative: String? = nil
        var verifiedUntil: Int64? = nil
        var openUntil: Int64? = nil

        var coherent: Bool {
            if safetyNotice == nil && indoorAlternative == nil && verifiedUntil == nil { return (openUntil ?? 1) > 0 }
            guard openUntil == nil else { return false }
            guard let safetyNotice, let indoorAlternative, let verifiedUntil, verifiedUntil > 0 else { return false }
            return StudioSiteBindingRoute.Search.visible(safetyNotice, limit: 200) &&
                StudioSiteBindingRoute.Search.visible(indoorAlternative, limit: 300)
        }

        var expiry: Date? { (verifiedUntil ?? openUntil).map { Date(timeIntervalSince1970: Double($0) / 1000) } }
        func expired(at now: Date) -> Bool { expiry.map { now >= $0 } ?? false }

        static func == (a: Self, b: Self) -> Bool {
            // Canonically equivalent Unicode strings can have different signed bytes.
            func same(_ lhs: String?, _ rhs: String?) -> Bool {
                guard let lhs, let rhs else { return lhs == nil && rhs == nil }
                return lhs.utf8.elementsEqual(rhs.utf8)
            }
            return a.revision == b.revision && a.verifiedUntil == b.verifiedUntil && a.openUntil == b.openUntil &&
            a.landmark.utf8.elementsEqual(b.landmark.utf8) && a.address.utf8.elementsEqual(b.address.utf8) &&
            a.observation.utf8.elementsEqual(b.observation.utf8) && a.alternative.utf8.elementsEqual(b.alternative.utf8) &&
            same(a.safetyNotice, b.safetyNotice) && same(a.indoorAlternative, b.indoorAlternative)
        }
    }
    var visit: Visit? = nil
    var style: StudioStory.Style? = nil
    var hint: String? = nil
    var lastRoute: StudioStory.Route? = nil
    var recap: StudioRecap? = nil
    var discussionEnabled: Bool? = nil

    func checkStation(pin: String?, version: String) async throws {
        guard let releaseId else {
            guard stationPack == nil, publication == nil else { throw APIError.malformedResponse }
            return
        }
        // Unsigned TEST rehearsals are allowed only when neither side has enabled signing.
        if publication == nil && pin == nil && stationPack == nil {
            guard visit?.verifiedUntil == nil, visit?.openUntil == nil else { throw APIError.malformedResponse }
            return
        }
        guard valid, let key = StudioDirectoryRoute.signingKey(pin), let pack = stationPack
        else { throw APIError.malformedResponse }
        let suffix = kit?.kind.lowercased() ?? field ?? ""
        let task = "game.studio" + (finished ? "end" : (game ?? "") + suffix) + "@1"
        let room = roomId, rev = revision, number = scene, before = prompt ?? "", after = feedback ?? ""
        let fields = Set([field].compactMap { $0 })
        let board = kit, reference = publication, expectedStyle = style?.rawValue.uppercased()
        let publicHint = hint ?? ""
        let confirmed = lastRoute, ending = recap, displayedVisit = visit
        let siteClue = field == "site" ? clue : nil
        try await Task.detached(priority: .userInitiated) {
            let station = try QuestRuntime.studioStation(envelope: pack.envelope, theme: pack.theme, pin: key,
                appVersion: version, room: room, release: releaseId, revision: rev, scene: number, task: task)
            struct SignedBoard: Decodable {
                let style: String
                let hint: String?
                let lastRoute: StudioStory.Route?
                let recap: StudioRecap?
                let kit: StudioKitBoard?
                let publication: Publication?
                let visit: Visit?
                let siteClue: String?
            }
            let signed = try JSONDecoder().decode(SignedBoard.self, from: pack.theme)
            if let ending {
                guard ending.stages + ending.decisions.count < station.nodeId,
                      (ending.partners.last ?? 0) < station.nodeId,
                      (ending.decisions.last?.scene ?? 0) < station.nodeId
                else { throw APIError.malformedResponse }
            }
            guard expectedStyle.map({ $0 == signed.style }) ?? (reference == nil),
                  (signed.hint ?? "").utf8.elementsEqual(publicHint.utf8),
                  StudioFieldAsset.validate(theme: pack.theme, fields: fields),
                  signed.kit == board, signed.publication == reference, signed.lastRoute == confirmed,
                  signed.recap == ending, signed.visit == displayedVisit,
                  signed.siteClue == siteClue, (signed.siteClue ?? "").utf8.elementsEqual((siteClue ?? "").utf8),
                  zip(signed.recap?.decisions ?? [], ending?.decisions ?? []).allSatisfy({ $0.0.text.utf8.elementsEqual($0.1.text.utf8) }),
                  zip(signed.kit?.cards ?? [], board?.cards ?? []).allSatisfy({ $0.0.utf8.elementsEqual($0.1.utf8) }),
                  station.before.utf8.elementsEqual(before.utf8), station.after.utf8.elementsEqual(after.utf8)
            else { throw APIError.malformedResponse }
        }.value
    }

    func received(_ signal: UUID) -> Bool {
        guard let mySlot else { return false }
        return signals?.contains { $0.id == signal && $0.toSlot == mySlot &&
            $0.fromSlot != mySlot && mutedSlots?.contains($0.fromSlot) != true } == true
    }

    // The server shuffles once per scene. Never derive candidate numbers from an
    // author's ordering, the private clue, or the user's own answer.
    private var discussionBoard: [String]? {
        guard discussionEnabled == true, !finished, kind == .partners, (1...128).contains(scene), let options,
              (2...8).contains(options.count), Set(options).count == options.count,
              options.allSatisfy({ !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty })
        else { return nil }
        return options
    }

    func discussionOptions(with slot: Int, leader: Bool) -> [String]? {
        // Seats are sorted by member ID, not by role. A is the verified team leader.
        guard let mySlot, slot != mySlot, let peers,
              peers.filter({ $0.role == "A" }).count == (leader ? 0 : 1),
              peers.contains(where: { $0.slot == slot && $0.role == (leader ? "B" : "A") })
        else { return nil }
        return discussionBoard
    }

    func canDiscuss(_ input: StudioRemoteRoute.Signal, team: Int, leader: Bool) -> Bool {
        guard team == input.teamId, input.roomId == roomId, input.revision == revision,
              let option = input.option, StudioRemoteRoute.Signal.allows(input.kind, option: option),
              let board = discussionOptions(with: input.toSlot, leader: leader) else { return false }
        return option <= board.count
    }

    func discussionText(_ event: Interaction, leader: Bool) -> String? {
        guard let option = event.option, let mySlot, event.scene == scene,
              StudioRemoteRoute.Signal.allows(event.kind, option: option),
              event.fromSlot == mySlot || (event.toSlot == mySlot && received(event.id)),
              let board = discussionOptions(with: event.fromSlot == mySlot ? event.toSlot : event.fromSlot, leader: leader),
              option <= board.count else { return nil }
        return board[option - 1]
    }

    private var validSignals: Bool {
        if mySlot == nil && peers == nil && signals == nil {
            return remainingSignals == nil && mutedSlots == nil && muteRevision == nil
        }
        if let remainingSignals, !(0...48).contains(remainingSignals) { return false }
        guard let mySlot, mySlot > 0, let peers, let signals, signals.count <= 24 else { return false }
        let slots = Set(peers.map(\.slot))
        guard slots.count == peers.count, !slots.contains(mySlot),
              (muteRevision == nil) == (mutedSlots == nil),
              (0...Int(Int32.max)).contains(muteRevision ?? 0),
              Set(mutedSlots ?? []).isSubset(of: slots),
              Set(mutedSlots ?? []).count == (mutedSlots?.count ?? 0),
              peers.allSatisfy({ $0.slot > 0 && ["A", "B"].contains($0.role) }),
              Set(signals.map(\.id)).count == signals.count else { return false }
        return signals.allSatisfy { event in
            let mine = event.fromSlot == mySlot && slots.contains(event.toSlot)
            let theirs = event.toSlot == mySlot && slots.contains(event.fromSlot) &&
                mutedSlots?.contains(event.fromSlot) != true
            guard mine || theirs, StudioRemoteRoute.Signal.allows(event.kind, option: event.option) else { return false }
            if let option = event.option {
                guard event.scene == scene, let board = discussionBoard else { return false }
                return option <= board.count
            }
            return (1...128).contains(event.scene) || (event.scene == 0 && event.kind == "thanks" && finished)
        }
    }

    /// Site evidence is projected without the final answer line. Never synthesize a local key.
    var site: (landmark: String, evidence: String)? {
        guard kind == .field, field == "site", let clue else { return nil }
        let lines = clue.split(whereSeparator: \.isNewline)
            .map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
        guard lines.count > 1, !lines.dropFirst().contains(where: { $0.hasPrefix("答案") }) else { return nil }
        if let visit {
            guard releaseId != nil, visit.coherent, visit.revision > 0, lines[0].utf8.elementsEqual(visit.landmark.utf8),
                  !visit.observation.isEmpty, !visit.alternative.isEmpty, !visit.address.isEmpty
            else { return nil }
        } else if releaseId != nil && lines[0] != "仅查档" { return nil }
        return (lines[0], lines.dropFirst().joined(separator: "\n"))
    }

    /// Only local actions receive an adapter scene, never a partner's clue or a site key.
    var interaction: StudioStory.Scene? {
        guard kind == .field, let field, field != "site", StudioField.keys.contains(field) else { return nil }
        let scene = StudioStory.Scene(id: roomId, game: .field, prompt: prompt ?? "", items: field,
                                      payoff: "", clueA: directorA ?? "", clueB: directorB ?? "")
        if field == "director" && (scene.clueA.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ||
            scene.clueB.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty) { return nil }
        return scene
    }

    var kind: StudioStory.Game? { game.flatMap(StudioStory.Game.init(rawValue:)) }
    var valid: Bool {
        guard revision >= 0, validSignals, visit == nil || field == "site", lastRoute != .both,
              (hint ?? "").unicodeScalars.count <= 4096, !finished || (hint ?? "").isEmpty,
              stationPack == nil || releaseId != nil else { return false }
        if let publication {
            guard style != nil, let releaseId, releaseId != publication.workId, releaseId != roomId, roomId != publication.workId,
                  stationPack != nil, (1...Int(Int32.max)).contains(publication.revision), publication.topicId > 0,
                  publication.activityId > 0, finished ? publication.nodeId == nil : (publication.nodeId ?? 0) > 0
            else { return false }
        }
        // A departing partner's partial turn can add a revision without advancing a scene.
        if let recap {
            guard finished, recap.valid, recap.lastRoute == lastRoute,
                  recap.stages + recap.partners.count <= revision else { return false }
        }
        if (kind == .kit) != (kit != nil) { return false }
        if kind != .field && !(field ?? "").isEmpty { return false }
        if field != "director" && (!(directorA ?? "").isEmpty || !(directorB ?? "").isEmpty) { return false }
        if finished {
            return scene == 0 && !waiting && (game ?? "").isEmpty && (clue ?? "").isEmpty &&
                (options ?? []).isEmpty && (prompt ?? "").isEmpty
        }
        guard (1...128).contains(scene), let kind, !(prompt ?? "").isEmpty,
              !waiting || kind == .partners else { return false }
        let choices = options ?? []
        switch kind {
        case .kit:
            guard let kit, let prompt, choices.isEmpty, (clue ?? "").isEmpty else { return false }
            return StudioKitProjection.valid(kit, prompt: prompt)
        case .field:
            guard choices.isEmpty else { return false }
            return field == "site" ? site != nil : interaction != nil && (clue ?? "").isEmpty
        case .scratch: return choices.isEmpty && !(clue ?? "").isEmpty
        case .shake: return choices.isEmpty
        case .find:
            let groups = Dictionary(grouping: choices, by: { $0 })
            return (2...8).contains(groups.count) && choices.count == max(9, 2 * groups.count - 1) &&
                groups[""] == nil && groups.values.filter { $0.count == 1 }.count == 1 &&
                groups.values.allSatisfy { $0.count == 1 || $0.count.isMultiple(of: 2) }
        default:
            return (2...8).contains(choices.count) && Set(choices).count == choices.count &&
                choices.allSatisfy { !$0.isEmpty } && (kind != .fork || choices.count == 2)
                && (kind != .partners || !(clue ?? "").isEmpty)
        }
    }

    func follows(_ previous: Self?, for route: StudioRemoteRoute) -> Bool {
        guard valid else { return false }
        if let previous, roomId == previous.roomId, scene == previous.scene, previous.kind == .partners,
           previous.discussionEnabled == true, discussionEnabled == true {
            // Accept a partner's first turn, but never reinterpret a number against a swapped board.
            guard kind == .partners, let options, let prior = previous.options,
                  options.count == prior.count,
                  zip(options, prior).allSatisfy({ $0.0.utf8.elementsEqual($0.1.utf8) }) else { return false }
        }
        if let previous, roomId == previous.roomId,
           revision < previous.revision || releaseId != previous.releaseId ||
           (previous.style != nil && previous.style != style) ||
           previous.publication?.workId != publication?.workId || previous.publication?.revision != publication?.revision ||
           previous.publication?.topicId != publication?.topicId || previous.publication?.activityId != publication?.activityId ||
           (previous.finished && (!finished || previous.revision != revision)) ||
           (previous.recap != nil && previous.recap != recap) ||
           (previous.revision == revision && (previous.kit != kit || previous.publication != publication ||
               (previous.lastRoute != nil && previous.lastRoute != lastRoute))) { return false }
        if let previous, roomId == previous.roomId, let priorMute = previous.muteRevision {
            guard let muteRevision, muteRevision >= priorMute, mySlot == previous.mySlot else { return false }
            if priorMute == muteRevision {
                let shared = Set((peers ?? []).map(\.slot)).intersection((previous.peers ?? []).map(\.slot))
                guard Set(mutedSlots ?? []).intersection(shared) ==
                        Set(previous.mutedSlots ?? []).intersection(shared) else { return false }
            }
        }
        switch route {
        case .report, .signalReport: return false
        case .mute(let input):
            guard input.valid, input.roomId == roomId, peers?.contains(where: { $0.slot == input.slot }) == true,
                  let muteRevision, let mutedSlots, mutedSlots.contains(input.slot) == input.muted else { return false }
            return muteRevision == input.expectedRevision + 1 || muteRevision == input.expectedRevision
        case .answer(let input): return roomId == input.roomId && revision > input.revision
        case .launchPublic(let input):
            return publication?.workId == input.workId && publication?.revision == input.revision
        case .launch(let id, _, _): return releaseId == id && publication == nil
        case .launchDefault: return releaseId != nil && publication == nil
        case .start: return releaseId == nil
        case .state: return true
        case .signal(let input):
            if let option = input.option {
                guard let previous, roomId == input.roomId, roomId == previous.roomId,
                      revision == input.revision, previous.revision == revision, previous.scene == scene,
                      previous.mySlot == mySlot, previous.waiting == waiting,
                      StudioRemoteRoute.Signal.allows(input.kind, option: option),
                      let board = discussionBoard, option <= board.count,
                      previous.discussionBoard != nil, let mySlot else { return false }
                return signals?.contains { $0.fromSlot == mySlot && $0.toSlot == input.toSlot &&
                    $0.kind == input.kind && $0.scene == scene && $0.option == option } == true
            }
            return roomId == input.roomId && revision >= input.revision && mySlot != nil
        case .site, .releaseDefault, .setDefault, .releaseMine, .journey, .releaseInfo, .listing, .compare, .submissionHistory, .manuscript, .submissionStatus, .submit, .revise, .withdraw,
             .topics, .metrics, .retestPlan, .releaseRetestPlan, .retestSave, .preview, .vault: return false
        }
    }
}

@MainActor struct StudioRemoteAPI {
    let session: AppSession
    let revision: UInt64
    private let context: RuntimeDependencyContext

    static func isTestScope(_ region: RegionalConfiguration, _ scope: RegionalSessionStorageScope) -> Bool {
        guard E2ETestHostOverride.active, TestHostOnlyRouteAdmission.testHostActive, region.market == .china,
              region.apiConfiguration?.baseURL.absoluteString == ReviewedMarketLaunch.chinaProductionBaseURL,
              let test = try? RegionalSessionStorageScope(configuration: region,
                  bundleIdentifier: Bundle.main.bundleIdentifier, realm: E2ETestHostOverride.realm)
        else { return false }
        return scope == test
    }

    init?(_ session: AppSession) {
        guard let region = session.regionalConfiguration, let scope = session.storageScope,
              Self.isTestScope(region, scope), let context = session.currentRuntimeDependencyContext,
              context.session.namespace == scope.service else { return nil }
        self.session = session
        self.revision = session.compositionViewerRevision
        self.context = context
    }

    var current: Bool {
        session.compositionViewerRevision == revision && session.currentRuntimeDependencyContext == context &&
            E2ETestHostOverride.active && TestHostOnlyRouteAdmission.testHostActive
    }

    private struct Envelope<T: Decodable>: Decodable { let code: Int, data: T? }

    static func decode<T: Decodable>(_ reply: (Data, Int)) throws -> T {
        if PlayExperienceService.isAuthenticationFailure(reply) { throw APIError.unauthorized }
        guard reply.1 == 200 else { throw APIError.httpStatus(reply.1) }
        // A read response wraps a 512 KiB UTF-8 document in a JSON string, escaping its contents.
        guard reply.0.count <= 2 * 1024 * 1024 else { throw APIError.malformedResponse }
        if T.self == StudioSchemaDocument.self { try StudioSchemaDocument.validateEnvelope(reply.0) }
        let envelope = try JSONDecoder().decode(Envelope<T>.self, from: reply.0)
        if envelope.code == 401 { throw APIError.unauthorized }
        guard envelope.code == 200 else { throw APIError.businessCode(envelope.code) }
        guard let data = envelope.data else { throw APIError.malformedResponse }
        return data
    }

    private func verifySigner(publicLaunch: Bool) async throws {
        if publicLaunch && !StudioDirectoryRoute.canLaunch { throw StudioSigningError.mismatch }
        let readiness: StudioSigningReadiness
        do {
            readiness = try await directory(.signing)
        } catch APIError.unauthorized {
            throw APIError.unauthorized
        } catch {
            guard current, !Task.isCancelled else { throw CancellationError() }
            throw StudioSigningError.unavailable
        }
        guard current, !Task.isCancelled else { throw CancellationError() }
        guard readiness.accepts(pin: StudioDirectoryRoute.signingPin, publicLaunch: publicLaunch)
        else { throw StudioSigningError.mismatch }
    }

    func send<T: Decodable>(_ route: StudioRemoteRoute) async throws -> T {
        guard current else { throw CancellationError() }
        switch route {
        case .launchPublic: try await verifySigner(publicLaunch: true)
        case .launch, .launchDefault: try await verifySigner(publicLaunch: false)
        default: break
        }
        try Task.checkCancellation()
        return try await dispatch(route.request(baseURL: context.baseURL, token: context.session.token))
    }

    func directory<T: Decodable>(_ route: StudioDirectoryRoute) async throws -> T {
        guard current else { throw CancellationError() }
        if case .launch = route { try await verifySigner(publicLaunch: true) }
        try Task.checkCancellation()
        return try await dispatch(route.request(baseURL: context.baseURL, token: context.session.token))
    }

    func schema(_ route: StudioSchemaRoute) async throws -> StudioSchemaDocument {
        guard current else { throw CancellationError() }
        try Task.checkCancellation()
        let document: StudioSchemaDocument = try await dispatch(route.request(baseURL: context.baseURL, token: context.session.token))
        guard current, !Task.isCancelled else { throw CancellationError() }
        guard document.route == route else { throw APIError.malformedResponse }
        return document
    }

    func adaptation<T: Decodable>(_ route: StudioAdaptationRoute) async throws -> T {
        guard current else { throw CancellationError() }
        try Task.checkCancellation()
        let reply: T = try await dispatch(route.request(baseURL: context.baseURL, token: context.session.token))
        guard current, !Task.isCancelled else { throw CancellationError() }
        return reply
    }

    func crew<T: Decodable>(_ route: StudioCrewRoute) async throws -> T {
        guard current else { throw CancellationError() }
        try Task.checkCancellation()
        return try await dispatch(route.request(baseURL: context.baseURL, token: context.session.token))
    }

    func crewPhrase<T: Decodable>(_ route: StudioCrewPhraseRoute) async throws -> T {
        guard current else { throw CancellationError() }
        try Task.checkCancellation()
        return try await dispatch(route.request(baseURL: context.baseURL, token: context.session.token))
    }

    func observeJourney(_ report: StudioJourneyObservation) async throws -> StudioJourneyObservation.Receipt {
        guard current else { throw CancellationError() }
        try Task.checkCancellation()
        return try await dispatch(report.request(baseURL: context.baseURL, token: context.session.token))
    }

    func personalMemory(_ route: StudioMemoryRoute) async throws -> StudioPersonalMemory {
        guard current else { throw CancellationError() }
        let result = try await route.perform(baseURL: context.baseURL, token: context.session.token) { request in
            guard current, !Task.isCancelled else { throw CancellationError() }
            return try await dispatch(request)
        }
        guard current, !Task.isCancelled else { throw CancellationError() }
        return result
    }

    func completionCards(_ route: StudioMemoryRoute) async throws -> StudioCompletionPage {
        guard current else { throw CancellationError() }
        let result = try await route.performCards(baseURL: context.baseURL, token: context.session.token) { request in
            guard current, !Task.isCancelled else { throw CancellationError() }
            return try await dispatch(request)
        }
        guard current, !Task.isCancelled else { throw CancellationError() }
        return result
    }

    func season<T: Decodable>(_ route: StudioSeasonRoute) async throws -> T {
        guard current else { throw CancellationError() }
        let result: T = try await route.perform(baseURL: context.baseURL, token: context.session.token) { request in
            guard current, !Task.isCancelled else { throw CancellationError() }
            return try await dispatch(request)
        }
        guard current, !Task.isCancelled else { throw CancellationError() }
        return result
    }

    func companion(_ route: StudioCompanionRoute) async throws -> StudioCompanionState {
        guard current else { throw CancellationError() }
        try Task.checkCancellation()
        return try await dispatch(route.request(baseURL: context.baseURL, token: context.session.token))
    }

    func publisherIdentityOnFile() async throws -> Bool {
        guard current, let configuration = session.regionalConfiguration?.apiConfiguration,
              configuration.baseURL == context.baseURL else { throw APIError.invalidRequest }
        let request = try StudioPersonalRegistration.status(configuration: configuration, token: context.session.token)
        try Task.checkCancellation()
        let result: StudioPersonalRegistration.Receipt = try await StudioPersonalRegistration.$intent.withValue(.status) {
            try await dispatch(request)
        }
        return result.registered
    }

    func registerPublisher(name: String, card: String, consent: Bool, prior: StudioPublisherGrant) async throws -> StudioPublisherGrant {
        guard current, prior.valid, !prior.identityRegistered, prior.status == .none, consent,
              let configuration = session.regionalConfiguration?.apiConfiguration,
              configuration.baseURL == context.baseURL else { throw APIError.invalidRequest }
        let request = try StudioPersonalRegistration.request(name: name, card: card, consent: consent,
            configuration: configuration, token: context.session.token)
        guard try await sendPublisher(.status) == prior, current,
              try await publisherIdentityOnFile() == false, current else { throw APIError.malformedResponse }
        try Task.checkCancellation()
        let receipt: StudioPersonalRegistration.Receipt = try await StudioPersonalRegistration.$intent.withValue(.register) {
            try await dispatch(request)
        }
        guard receipt.registered else { throw APIError.malformedResponse }
        var fresh = try await sendPublisher(.status)
        if fresh == prior {
            // A seconds-precision consent time can round up. Only reread status, never resubmit identity.
            try await Task.sleep(for: .seconds(1))
            fresh = try await sendPublisher(.status)
        }
        guard fresh.follows(prior), fresh.identityRegistered else { throw APIError.malformedResponse }
        return fresh
    }

    func sendPublisher(_ route: StudioPublisherGrantRoute) async throws -> StudioPublisherGrant {
        guard current else { throw CancellationError() }
        try Task.checkCancellation()
        return try await dispatch(route.request(baseURL: context.baseURL, token: context.session.token))
    }

    private func dispatch<T: Decodable>(_ request: URLRequest) async throws -> T {
        do {
            let response = try await session.runtimeHTTPTransport.send(request)
            try Task.checkCancellation()
            guard current else { throw CancellationError() }
            let decoded: T = try Self.decode(response)
            if let room = decoded as? StudioChannelState {
                do {
                    try await room.checkStation(pin: StudioDirectoryRoute.signingPin,
                        version: Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "")
                } catch {
                    guard current, !Task.isCancelled else { throw CancellationError() }
                    throw StudioSigningError.station
                }
                guard current, !Task.isCancelled else { throw CancellationError() }
            }
            return decoded
        } catch APIError.unauthorized {
            guard current, !Task.isCancelled else { throw CancellationError() }
            session.expireIfMatching(error: APIError.unauthorized, stamp: context.session.epoch,
                                     credential: context.session.token)
            throw APIError.unauthorized
        }
    }
}
#endif
