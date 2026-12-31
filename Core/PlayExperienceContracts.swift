import Foundation

/// JSON scalar fidelity for source-backed payloads. Never log these values: answers and
/// evidence can be private. Numeric strings are tolerated only by explicit accessors.
public indirect enum PlayWireValue: Codable, Equatable, Sendable {
    case object([String: PlayWireValue]), array([PlayWireValue]), string(String), integer(Int64), number(Double), bool(Bool), null
    public init(from decoder: Decoder) throws {
        let c = try decoder.singleValueContainer()
        if c.decodeNil() { self = .null }
        else if let v = try? c.decode(Bool.self) { self = .bool(v) }
        else if let v = try? c.decode(Int64.self) { self = .integer(v) }
        else if let v = try? c.decode(Double.self), v.isFinite { self = .number(v) }
        else if let v = try? c.decode(String.self) { self = .string(v) }
        else if let v = try? c.decode([String: Self].self) { self = .object(v) }
        else { self = .array(try c.decode([Self].self)) }
    }
    public func encode(to encoder: Encoder) throws {
        var c = encoder.singleValueContainer()
        switch self {
        case .null: try c.encodeNil()
        case .object(let v): try c.encode(v)
        case .array(let v): try c.encode(v)
        case .string(let v): try c.encode(v)
        case .integer(let v): try c.encode(v)
        case .number(let v): guard v.isFinite else { throw APIError.invalidRequest }; try c.encode(v)
        case .bool(let v): try c.encode(v)
        }
    }
    public subscript(_ key: String) -> Self { object?[key] ?? .null }
    public var object: [String: Self]? { if case .object(let v) = self { return v }; return nil }
    public var array: [Self]? { if case .array(let v) = self { return v }; return nil }
    public var text: String? { if case .string(let v) = self { return v }; return nil }
    public var bool: Bool? { if case .bool(let v) = self { return v }; return nil }
    public var integer: Int? {
        if case .integer(let v) = self, abs(Double(v)) <= 9_007_199_254_740_991 { return Int(exactly: v) }
        return nil
    }
    public var tolerantInteger: Int? { integer ?? text.flatMap { Int($0.trimmingCharacters(in: .whitespacesAndNewlines)) } }
    public var double: Double? {
        switch self { case .integer(let v): return Double(v); case .number(let v): return v; default: return nil }
    }
    static func int(_ v: Int) -> Self { .integer(Int64(v)) }
    func decoded<T: Decodable>(_ type: T.Type = T.self) throws -> T { try JSONDecoder().decode(type, from: JSONEncoder().encode(self)) }
}

public struct PlayExperienceSession: Equatable {
    public let accountID: Int
    public let epoch: UInt64
    /// Supplied from RegionalSessionStorageScope.service, never from UI language.
    public let namespace: String
    public let role: String
    let token: String
    public init(accountID: Int, epoch: UInt64, namespace: String, token: String, role: String = "player") throws {
        guard accountID > 0, !namespace.isEmpty, !role.isEmpty, role.utf8.count <= 128, AuthRequestBuilder.isValidToken(token) else { throw APIError.invalidRequest }
        self.accountID = accountID; self.epoch = epoch; self.namespace = namespace; self.token = token; self.role = role
    }
}
extension PlayExperienceSession {
    public static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.accountID == rhs.accountID && lhs.epoch == rhs.epoch && lhs.namespace.utf8.elementsEqual(rhs.namespace.utf8) &&
        lhs.role.utf8.elementsEqual(rhs.role.utf8) && lhs.token.utf8.elementsEqual(rhs.token.utf8)
    }
}
public struct PlayRouteAdvance: Codable, Equatable {
    public let actionID: String
    public let expectedVersion: Int
    /// UG-09 / U05-03: original run identity from `GET /api/play/action-context`, journaled with the
    /// action id so an exact retry and a receipt read name the same run. Nil on journals written
    /// before this binding existed; those requests keep their original shape.
    public let routeSessionID: Int?
    public let runtimeInstance: String?
    public let authorityEpoch: Int?
    public init(actionID: String, expectedVersion: Int) throws {
        try self.init(actionID: actionID, expectedVersion: expectedVersion, routeSessionID: nil, runtimeInstance: nil, authorityEpoch: nil)
    }
    public init(actionID: String, expectedVersion: Int, routeSessionID: Int?, runtimeInstance: String?, authorityEpoch: Int?) throws {
        let id = actionID.trimmingCharacters(in: .whitespacesAndNewlines)
        // The backend accepts `[A-Za-z0-9:_-]{1,80}` action ids; UUID strings satisfy it.
        guard !id.isEmpty, id.count <= 96, expectedVersion >= 0, routeSessionID.map({ $0 >= 0 }) ?? true,
              (runtimeInstance == nil) == (authorityEpoch == nil) else { throw APIError.invalidRequest }
        self.actionID = id; self.expectedVersion = expectedVersion
        self.routeSessionID = routeSessionID; self.runtimeInstance = runtimeInstance; self.authorityEpoch = authorityEpoch
    }
    /// Bound from the server's action context (not minted from a local route snapshot).
    public var isContextBound: Bool { routeSessionID != nil }
    var fields: [String: String] {
        var fields = ["routeActionId": actionID, "expectedRouteVersion": String(expectedVersion)]
        if let routeSessionID { fields["routeSessionId"] = String(routeSessionID) }
        if let runtimeInstance, let authorityEpoch { fields["runtimeInstance"] = runtimeInstance; fields["authorityEpoch"] = String(authorityEpoch) }
        return fields
    }
}
public enum PlayExperienceError: Error, Equatable {
    case disabled, staleSession, busy, invalidAction, unknownResult, unsupported, malformed, persistenceUnavailable
    case rejected(Int, String?), unauthorized
}
public struct PlayExperienceDocument: Decodable, Equatable {
    public let base: PlayNodesResult
    public let extras: [Int: PlayNodeExtras]
    public let chapterStories: [Int: ChapterStoryDocument]
    public let storyVariables: [String: PlayWireValue]
    public let storyVoices: [String: PlayWireValue]
    public let storyThoughts: [PlayWireValue]
    /// U04-03 server verdict; nil when the server sends none.
    public let compatibility: PlayContentCompatibility?
    /// Content identity (frozen run snapshot version, else published config version). Nil is unknown, never 0.
    public let contentVersion: String?
    /// Cast fields from this nodes read. `.null` when the route has no cast.
    public let castPayload: PlayWireValue
    /// G3: MP `utils/walking-sync.js` corridor beats; root first, else `chapters[0].corridorBeats`. Empty when absent.
    public let corridorBeats: [PlayCorridorBeat]
    public let walkingBeats: [CorridorBeat]
    public let carol: Bool
    public init(from decoder: Decoder) throws {
        base = try PlayNodesResult(from: decoder)
        let raw = try PlayWireValue(from: decoder)
        var rows: [Int: PlayNodeExtras] = [:]
        for row in raw["nodes"].array ?? [] {
            guard let id = row["nodeId"].tolerantInteger, id > 0 else { throw APIError.malformedResponse }
            rows[id] = PlayNodeExtras(raw: row)
        }
        extras = rows
        var chapters: [Int: ChapterStoryDocument] = [:]
        for rawChapter in raw["chapters"].array ?? [] {
            let chapter = try ChapterStoryDocument(raw: rawChapter)
            guard chapters[chapter.chapterID] == nil else { throw APIError.malformedResponse }
            chapters[chapter.chapterID] = chapter
        }
        chapterStories = chapters
        storyVariables = raw["vars"].object ?? [:]
        storyVoices = raw["storyVoices"].object ?? [:]
        storyThoughts = raw["routeState"]["thoughts"].array ?? []
        compatibility = PlayContentCompatibility(raw: raw["compatibility"])
        if let frozen = raw["contentSnapshotVersion"].tolerantInteger, frozen > 0 { contentVersion = "s\(frozen)" }
        else if let published = raw["publishedConfigVersion"].tolerantInteger, published > 0 { contentVersion = "p\(published)" }
        else { contentVersion = nil }
        castPayload = CastRuntimeFacts.payload(from: raw)
        carol = raw["carol"].bool == true || PlayXmasFinale.isCarol(base.topicID)
        func beats(_ raw: PlayWireValue) -> [CorridorBeat] {
            if let json = raw.text, let decoded = try? JSONDecoder().decode(PlayWireValue.self, from: Data(json.utf8)) {
                return CorridorBeat.parse(decoded)
            }
            return CorridorBeat.parse(raw)
        }
        let walking = beats(raw["corridorBeats"])
        walkingBeats = walking.isEmpty ? beats(raw["chapters"].array?.first?["corridorBeats"] ?? .null) : walking
        let rootBeats = PlayCorridorBeat.parse(raw["corridorBeats"])
        corridorBeats = rootBeats.isEmpty ? PlayCorridorBeat.parse(raw["chapters"].array?.first?["corridorBeats"] ?? .null) : rootBeats
    }
}
public struct PlayNodeExtras: Equatable {
    public let merchantID: Int?
    public let hint1: String?
    public let hint2: String?
    public let hintCost: Int?
    public let hintLocked: Bool?
    public let hintCount: Int?
    public let puzzleScoring: Bool?
    public let puzzleHintLevel: Int?
    public let puzzleScoreCap: Int?
    /// r17 #9: what answering costs before the first try (server `answerCost`). Nil on older servers.
    public let answerCost: PlayAnswerCost?
    /// Only a received array can establish that a station used zero hints.
    public let hintRecord: [String]?
    public var usedHints: [String] { hintRecord ?? [] }
    public let skipped: Bool
    public let doneAt: Int64?
    public let locationRequired: Bool?

    static func completionTime(_ value: PlayWireValue) -> Int64? {
        let text = value.text?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        if let time = value.double ?? ([10, 13].contains(text.count) && text.allSatisfy(\.isNumber) ? Double(text) : nil) {
            let seconds = time.rounded() == time && (1_000_000_000..<10_000_000_000).contains(time)
            let ms = seconds ? time * 1000 : time
            return ms > 0 && ms <= 8_640_000_000_000_000 ? Int64(ms) : nil
        }
        guard !text.isEmpty else { return nil }
        let iso = ISO8601DateFormatter()
        let date = iso.date(from: text)
        iso.formatOptions.insert(.withFractionalSeconds)
        if let instant = date ?? iso.date(from: text), instant.timeIntervalSince1970 > 0 {
            return Int64((instant.timeIntervalSince1970 * 1000).rounded())
        }
        let china = DateFormatter()
        china.locale = Locale(identifier: "en_US_POSIX")
        china.timeZone = TimeZone(secondsFromGMT: 8 * 3600)
        china.dateFormat = "yyyy-MM-dd HH:mm:ss"
        guard let instant = china.date(from: text), instant.timeIntervalSince1970 > 0 else { return nil }
        return Int64(instant.timeIntervalSince1970 * 1000)
    }
    public let sensorConfig: PlayWireValue
    public let uploadedImage: String?
    public let storyImage: String?
    public let audioURL: String?
    public let medalName: String?
    public let medalImage: String?
    /// MP `pages/play/index.js:5296` `medalStyle: n.medalStyle || 'glow'`: `glow` (二维发光) or `enamel` (3D 珐琅).
    public let medalStyle: String
    public var medalIsEnamel: Bool { medalStyle == "enamel" }
    public let couponID: Int?
    public let dispatchedTask: PlayRandomDispatchedTask?
    /// `photoCheck.mode`. `"RECORD"` is the skippable photo record; anything else is an ordinary photo.
    public let photoCheckMode: String?
    /// G3: author `mistakeCooldownSec` (server clamps 0–15). Nil = not set; use `PlayMistakeCooldown.seconds`.
    public let mistakeCooldownSec: Double?
    /// G3: MP `remoteFallbackImage` (现场被围挡/找不到？查看实景参考图继续). Raw ref; may be `media-asset:<id>`.
    public let remoteFallbackImage: String?
    init(raw: PlayWireValue) {
        merchantID = raw["merchantId"].tolerantInteger
        hint1 = raw["hint1"].text; hint2 = raw["hint2"].text; hintCost = raw["hintCost"].tolerantInteger
        hintLocked = raw["hintLocked"].bool; hintCount = raw["hintCount"].tolerantInteger
        puzzleScoring = raw["puzzleScoring"].bool; puzzleHintLevel = raw["puzzleHintLevel"].tolerantInteger
        puzzleScoreCap = raw["puzzleScoreCap"].tolerantInteger
        answerCost = PlayAnswerCost(raw["answerCost"])
        let hints = raw["usedHints"].array
        hintRecord = hints?.allSatisfy { $0.text != nil } == true ? hints?.compactMap(\.text) : nil
        doneAt = Self.completionTime(raw["doneAt"])
        skipped = raw["skipped"].bool == true
        locationRequired = raw["locationRequired"].bool
        sensorConfig = raw["sensorConfig"]; uploadedImage = raw["imgUrl"].text; storyImage = raw["storyImg"].text; audioURL = raw["audioUrl"].text
        medalName = raw["medalName"].text; medalImage = raw["medalImg"].text
        medalStyle = raw["medalStyle"].text.flatMap { $0.isEmpty ? nil : $0 } ?? "glow"; couponID = raw["couponId"].tolerantInteger
        dispatchedTask = PlayRandomDispatchedTask(wire: raw["dispatchedTask"])
        photoCheckMode = raw["photoCheck"]["mode"].text
        mistakeCooldownSec = raw["mistakeCooldownSec"].parityNumber
        let fallback = raw["remoteFallbackImage"].parityText
        remoteFallbackImage = fallback.isEmpty ? nil : fallback
    }
}

/// Photo-record body for a station whose `photoCheck.mode` is `RECORD`.
/// The kit submit that posts this body belongs to P4 (`PlayKitInputContract`); this only decides what is legal.
public enum PlayPhotoRecordError: Error, Equatable {
    case submitPhotoCheckOnRecord
    case textConfirmedOnOrdinary
    case imageURL
    case missing
}

public enum PlayPhotoRecordSubmission: Equatable {
    case image(String)
    case textConfirmed
    /// `submitPhotoCheck` is the ordinary photo-check write. RECORD rejects it.
    /// `textConfirmed` is legal only on RECORD. An image must be https and at most 512 characters.
    public static func validate(mode: String?, imageURL: String?, textConfirmed: Bool, submitPhotoCheck: Bool) -> Result<PlayPhotoRecordSubmission, PlayPhotoRecordError> {
        if mode == "RECORD" {
            if submitPhotoCheck { return .failure(.submitPhotoCheckOnRecord) }
            if textConfirmed {
                guard imageURL == nil else { return .failure(.missing) }
                return .success(.textConfirmed)
            }
            guard let imageURL, imageURL.count <= 512, let url = URL(string: imageURL), url.scheme == "https" else { return .failure(.imageURL) }
            return .success(.image(imageURL))
        }
        if textConfirmed { return .failure(.textConfirmedOnOrdinary) }
        return .failure(.missing)
    }
    /// QA-412 C: at a checked stop (mode not RECORD) the player may go on without a photo when the photo agreement
    /// was declined, or where the market has no AI photo check. Server `submitPhotoRecord`: SUBMIT_PHOTO_RECORD with
    /// `textConfirmed` true and no `imageUrl`; it counts as recorded, never as verified. A photo is never sent this way.
    /// A RECORD stop keeps `validate`.
    public static func validateCheckedStopWithoutPhoto(mode: String?, imageURL: String?, textConfirmed: Bool) -> Result<PlayPhotoRecordSubmission, PlayPhotoRecordError> {
        if mode == "RECORD" { return validate(mode: mode, imageURL: imageURL, textConfirmed: textConfirmed, submitPhotoCheck: false) }
        guard textConfirmed else { return .failure(.missing) }
        guard imageURL == nil else { return .failure(.imageURL) }
        return .success(.textConfirmed)
    }
}

public struct PlayEvidenceCard: Equatable, Identifiable {
    public let id: Int
    public let title: String?
    public let text: String
}

public struct PlayRunPhoto: Equatable, Identifiable {
    public let id: Int
    public let title: String?
    public let url: String
}

/// Finished unlocked nodes' `feedbackText`, and finished stations' `picUrl`.
public enum PlayRunKeepsakes {
    public static func evidence(in snapshot: PlaySnapshot) -> [PlayEvidenceCard] {
        snapshot.visibleNodes.compactMap { node in
            guard node.done == true, !snapshot.isStoryLocked(node) else { return nil }
            guard let text = node.feedbackText?.trimmingCharacters(in: .whitespacesAndNewlines), !text.isEmpty else { return nil }
            return PlayEvidenceCard(id: node.id, title: node.playerName, text: String(text.prefix(4_000)))
        }
    }
    /// PLAY-r11-2: the 游玩工具 证据卡 — finished stations' `passText` (MP pages/play/utils/evidence-cards.js:1-6).
    public static func passTextEvidence(in snapshot: PlaySnapshot) -> [PlayEvidenceCard] {
        snapshot.visibleNodes.compactMap { node in
            guard snapshot.isDone(node), let text = node.passText?.trimmingCharacters(in: .whitespacesAndNewlines), !text.isEmpty else { return nil }
            return PlayEvidenceCard(id: node.id, title: node.playerName, text: String(text.prefix(4_000)))
        }
    }
    public static func photos(in snapshot: PlaySnapshot) -> [PlayRunPhoto] {
        snapshot.visibleNodes.compactMap { node in
            guard node.done == true, let url = node.photoURL?.trimmingCharacters(in: .whitespacesAndNewlines), !url.isEmpty else { return nil }
            return PlayRunPhoto(id: node.id, title: node.playerName, url: url)
        }
    }
}
/// mp-journey r3: one 旅程手记 row (MP pages/play/index.js `buildJournal`, `.jkv` key · title · first line).
public struct PlayJournalRow: Equatable, Identifiable {
    public enum Key: Equatable {
        /// City run, finished station: 第 N 站 (title = station name, shown as 已抵达).
        case station(Int)
        /// Free exploration, finished place in the player's own order: 我的第 K 步.
        case step(Int)
        /// The next place to go: 此刻.
        case now
        /// City run, a station after the next one: 前路未知 (no detail entry).
        case ahead
        /// Free exploration, not visited yet: 未到 (name only).
        case notYet
    }
    public let id: Int
    public let key: Key
    public let title: String
    /// First paragraph, at most 40 characters (MP `kvS`). Nil when the MP writes none.
    public let excerpt: String?
    /// True for a station further ahead: the MP shows a scrambled line instead of the text.
    public let redacted: Bool
    /// Chapter title before the first row of each chapter, only on multi-chapter routes.
    public let chapterHead: String?
    /// Full story for the detail page (MP `openStory`); nil for rows without a detail entry.
    public let story: String?
    public let coverURL: String?
    public var opensStory: Bool { key != .ahead && key != .notYet }
}

public enum PlayJournal {
    /// MP 旅程手记 head rows (`journeyAttributes` = `routeState.attributes`), before the station rows.
    public static func attributes(in snapshot: PlaySnapshot) -> [PlayRouteAttribute] {
        (snapshot.authority ?? snapshot.result.routeState)?.attributes ?? []
    }
    /// MP `buildJournal`: branch routes in the MP `orderedJourneyNodes` order, city runs in station order,
    /// free exploration finished-first.
    public static func rows(in snapshot: PlaySnapshot) -> [PlayJournalRow] {
        let cityRun = snapshot.result.mode == 1
        let branchRoute = snapshot.route?.isBranch == true
        let visible = snapshot.visibleNodes
        let ordered: [PlayNode]
        let focusIndex: Int?
        if let route = snapshot.route, branchRoute {
            ordered = branchOrder(visible, route: route, snapshot: snapshot)
            focusIndex = branchFocus(ordered, route: route, snapshot: snapshot)
        } else if cityRun {
            ordered = visible.enumerated().sorted { lhs, rhs in
                (lhs.element.sortID ?? Int.max, lhs.offset) < (rhs.element.sortID ?? Int.max, rhs.offset)
            }.map { $0.element }
            focusIndex = ordered.firstIndex { !snapshot.isDone($0) }
        } else {
            ordered = visible.filter { snapshot.isDone($0) } + visible.filter { !snapshot.isDone($0) }
            focusIndex = ordered.firstIndex { !snapshot.isDone($0) }
        }
        let chapterIDs = ordered.compactMap { $0.chapterID }
        let multiChapter = chapterIDs.count == ordered.count && Set(chapterIDs).count > 1
        var chapterNames: [Int: String] = [:]
        for chapter in snapshot.result.chapters { chapterNames[chapter.id] = chapter.name ?? "" }
        var previousChapter: Int? = nil
        var rows: [PlayJournalRow] = []
        for (index, node) in ordered.enumerated() {
            let done = snapshot.isDone(node)
            let paragraph = firstParagraph(node.playerDescription ?? node.playerLead)
            let key: PlayJournalRow.Key
            var excerpt: String? = paragraph
            var redacted = false
            if done {
                key = cityRun && !branchRoute ? .station(index + 1) : .step(index + 1)
            } else if index == focusIndex {
                key = .now
            } else if cityRun {
                key = .ahead
                let gap = index - (focusIndex ?? ordered.count) - 1
                if gap > 0 { excerpt = nil; redacted = true }
            } else {
                key = .notYet
                excerpt = nil
            }
            var head: String? = nil
            if multiChapter, let chapterID = node.chapterID, chapterID != previousChapter {
                head = chapterNames[chapterID] ?? ""
                previousChapter = chapterID
            }
            let opens = key != .ahead && key != .notYet
            let cover = node.imgHidden == true ? nil : PlayStationImageResolver.first(node.imageURL)
            rows.append(PlayJournalRow(id: node.id, key: key, title: node.playerName ?? "", excerpt: excerpt, redacted: redacted,
                                       chapterHead: head, story: opens ? (node.playerLead ?? "") : nil,
                                       coverURL: opens ? cover : nil))
        }
        return rows
    }

    /// MP `play-route-state.js` `orderedJourneyNodes`: finished first, then the current / recommended stop, then the
    /// rest; inside each group by the decision-log order, then `sortId`.
    static func branchOrder(_ nodes: [PlayNode], route: PlayRouteState, snapshot: PlaySnapshot) -> [PlayNode] {
        var decisionOrder: [Int: Int] = [:]
        if let log = route.decisionLog {
            for (position, entry) in log.entries.enumerated() {
                let index = position < log.sourceIndices.count ? log.sourceIndices[position] : position
                if decisionOrder[entry.fromNodeID] == nil { decisionOrder[entry.fromNodeID] = index * 2 }
                if decisionOrder[entry.toNodeID] == nil { decisionOrder[entry.toNodeID] = index * 2 + 1 }
            }
        }
        func rank(_ node: PlayNode) -> Int {
            if snapshot.isDone(node) { return 0 }
            if node.id == route.currentNodeID || node.id == route.recommendedNodeID { return 1 }
            return 2
        }
        return nodes.enumerated().sorted { lhs, rhs in
            let left = (rank(lhs.element), decisionOrder[lhs.element.id] ?? Int.max, lhs.element.sortID ?? 0, lhs.offset)
            let right = (rank(rhs.element), decisionOrder[rhs.element.id] ?? Int.max, rhs.element.sortID ?? 0, rhs.offset)
            return left < right
        }.map { $0.element }
    }

    /// MP `resolveNextRouteNode` for a branch route: the recommended, else the current stop, only while it is
    /// unfinished and PLAYABLE; otherwise there is no 此刻 row.
    static func branchFocus(_ ordered: [PlayNode], route: PlayRouteState, snapshot: PlaySnapshot) -> Int? {
        for candidate in [route.recommendedNodeID, route.currentNodeID] {
            guard let candidate, let index = ordered.firstIndex(where: { $0.id == candidate }) else { continue }
            let node = ordered[index]
            if !snapshot.isDone(node), route.nodeStates[node.id] == "PLAYABLE" { return index }
        }
        return nil
    }

    static func firstParagraph(_ text: String?) -> String? {
        guard let text else { return nil }
        let first = text.split(separator: "\n", omittingEmptySubsequences: false).first.map(String.init) ?? ""
        let trimmed = first.trimmingCharacters(in: .whitespaces)
        return trimmed.isEmpty ? nil : String(trimmed.prefix(40))
    }
}

public enum PlayNodeTask: String, CaseIterable {
    case answer, photo, scan, arrive, preference, sensor, merchantScan, merchantPhoto, merchantVerify, unsupported
    public static func resolve(mode: Int?, node: PlayNode) -> Self {
        if mode == 2 {
            if node.arrived != true { return .merchantScan }
            if node.selfReported != true { return .merchantPhoto }
            return .merchantVerify
        }
        guard mode == 1 else { return .unsupported }
        switch node.validationMethod {
        // MP pages/play/index.js onAdvancedReady and client-capabilities.js: 8/9/10
        // (estimate, price pair, hidden object) finish by arrival after the kit, same as 0/5.
        case 0, 5, 8, 9, 10: return .arrive
        case 1, 3: return .answer
        case 2: return .photo
        case 4: return .scan
        case 6: return .preference
        case 7: return .sensor
        case nil:
            if node.needAnswer == true { return .answer }
            if node.needScan == true { return .scan }
            return .arrive
        default: return .unsupported
        }
    }
}
public struct PlayHintReceipt: Equatable {
    public let hints: [String]
    public let cost: Int?
    public let level: Int?
    public let hintCount: Int?
    public let scoreCap: Int?
    init(_ raw: PlayWireValue) throws {
        guard raw.object != nil else { throw PlayExperienceError.malformed }
        let hints = raw["hints"].array?.compactMap(\.text) ?? [raw["hint1"].text, raw["hint2"].text, raw["hint"].text].compactMap { $0 }
        self.hints = hints.filter { !$0.isEmpty }; cost = raw["cost"].tolerantInteger
        level = raw["level"].tolerantInteger; hintCount = raw["hintCount"].tolerantInteger; scoreCap = raw["scoreCap"].tolerantInteger
        guard !self.hints.isEmpty, [cost, level, hintCount, scoreCap].compactMap({ $0 }).allSatisfy({ $0 >= 0 }) else { throw PlayExperienceError.malformed }
    }
}
public struct PlayEndingDocument: Decodable, Equatable {
    public struct Fragment: Decodable, Equatable, Identifiable {
        public let step: Int; public let name: String; public let nodeId: Int?; public let text: String?
        public var id: Int { step }
    }
    public let opener: String
    public let fragments: [Fragment]
    public var hasStory: Bool { !fragments.isEmpty }
}
public struct PlayCompanionLeaderboard: Equatable {
    public struct Row: Equatable, Identifiable {
        public let id: Int; public let rank: Int?; public let name: String?; public let score: Int; public let rankPercentage: String?
        /// G8 tools_popups #23 (MP index.wxml:2016-2017): the member's avatar, https only; nil shows the grey placeholder.
        public let avatar: String?
        init(_ raw: PlayWireValue) throws {
            guard let id = raw["memberId"].integer, id > 0, let score = raw["score"].integer, score >= 0 else { throw PlayExperienceError.malformed }
            self.id = id; self.score = score; rank = raw["rank"].integer; name = raw["nickname"].text; rankPercentage = raw["rankPercentage"].text
            avatar = raw["avatar"].text.map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
                .flatMap { $0.lowercased().hasPrefix("https://") ? $0 : nil }
            guard raw["rank"] == .null || (rank ?? 0) > 0 else { throw PlayExperienceError.malformed }
        }
    }
    public let entries: [Row]
    public let me: Row
    init(_ raw: PlayWireValue) throws {
        guard let list = raw["list"].array, list.count <= 50 else { throw PlayExperienceError.malformed }
        entries = try list.map(Row.init); me = try Row(raw["me"])
        guard Set(entries.map(\.id)).count == entries.count,
              entries.enumerated().allSatisfy({ $0.element.rank == $0.offset + 1 }) else { throw PlayExperienceError.malformed }
        if let ranked = entries.first(where: { $0.id == me.id }) {
            guard ranked.rank == me.rank, ranked.score == me.score else { throw PlayExperienceError.malformed }
        } else if me.rank != nil { throw PlayExperienceError.malformed }
    }
}
/// MP pages/play/utils/lead-chapter-hold.js (P-08 / P-35). The real gate stays on the server; this only says it first.
public enum PlayLeadChapterHold {
    /// A running led team (status 2) whose released chapter is earlier than `chapterID` in the route's chapter order.
    public static func holds(lead: PlayLeadProgress?, chapterID: Int?, chapterOrder: [Int]) -> Bool {
        guard let lead, lead.exists, lead.status == 2, let current = lead.currentChapterID, let chapterID,
              current != chapterID, let mine = chapterOrder.firstIndex(of: chapterID),
              let released = chapterOrder.firstIndex(of: current) else { return false }
        return mine > released
    }

    /// 队长放行了「name」 / 队长放行了下一章 when the released chapter changed between two reads. A first read is not a release.
    public static func releaseCue(previous: PlayLeadProgress?, next: PlayLeadProgress?) -> String? {
        guard let previous, let next, previous.exists, next.exists, let before = previous.currentChapterID,
              let after = next.currentChapterID, before != after else { return nil }
        let name = (next.chapterName ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        return name.isEmpty ? W8Text.t("队长放行了下一章", "The captain opened the next chapter")
                            : W8Text.t("队长放行了「\(name)」", "The captain opened “\(name)”")
    }
}

public struct PlayLeadProgress: Equatable {
    public struct Member: Equatable, Identifiable {
        public let id: Int; public let name: String?; public let done: Int?; public let arrived: Bool; public let isLeader: Bool
        /// mp-journey-b r3: MP 集合屏 `item.avatar` (an image only when set; dimmed until the member arrives).
        public var avatar: String? = nil
    }
    public let exists: Bool
    public let isLeader: Bool
    public let leaderMemberID: Int?
    public let status: Int?
    public let chapterName: String?
    public let broadcast: String?
    public let arrived: Int?
    public let meArrived: Bool
    public let members: [Member]
    /// WP-02 (`leadUnlock` / `_leadSkipRequests`): current and next chapter ids; nil current means none released yet.
    public let currentChapterID: Int?
    public let nextChapterID: Int?
    /// Members stuck at a sensor station who asked to skip it. At most eight, as the mini-program shows.
    public let skipRequests: [SkipRequest]
    /// mp-journey r3: MP `lead.total` (the whole team; `members` is capped at eight), `sessionEnded`, `freeEntry` (P-13).
    public let total: Int?
    public let ended: Bool
    public let freeEntry: Bool
    /// The run is led from the club's desk: the server refuses 解锁下一章 from the team's page.
    public let directorRun: Bool
    /// MP `hud.topBanner` leadbar: a team in progress (status 2) or an ended session; a free-entry team only once ended.
    public var showsLeadBar: Bool { exists && (status == 2 || ended) && (!freeEntry || ended) }
    public struct SkipRequest: Equatable, Identifiable {
        public var id: String { "\(memberID):\(nodeID)" }
        public let memberID: Int; public let nodeID: Int; public let nickname: String?
    }
    /// `arrived` counts ticket holders only, while `members` also holds a leader without a ticket; then everybody listed must
    /// have arrived, and the list (eight at most) must be the whole team.
    public var allArrived: Bool {
        guard !members.isEmpty else { return false }
        if (arrived ?? -1) >= members.count { return true }
        return (total ?? members.count) <= members.count && members.allSatisfy(\.arrived)
    }
    /// MP 集合屏 (`index.wxml:1090`): the team is gathering and not a free-entry team.
    public var isGathering: Bool { exists && status == 1 && !freeEntry }
    init(_ raw: PlayWireValue) throws {
        guard let exists = raw["exists"].bool else { throw PlayExperienceError.malformed }
        self.exists = exists; isLeader = raw["isLeader"].bool == true; leaderMemberID = raw["leaderMemberId"].integer
        status = raw["status"].integer; chapterName = raw["chapterName"].text; broadcast = raw["broadcast"].text
        total = raw["total"].integer; ended = raw["sessionEnded"].bool == true; freeEntry = raw["freeEntry"].bool == true
        directorRun = raw["directorRun"].bool == true
        arrived = raw["arrived"].integer; meArrived = raw["meArrived"].bool == true || raw["meArrived"].integer == 1
        members = try (raw["members"].array ?? []).map { item in
            guard let id = item["memberId"].integer, id > 0 else { throw PlayExperienceError.malformed }
            return Member(id: id, name: item["nickname"].text, done: item["done"].integer, arrived: item["arrived"].bool == true, isLeader: item["isLeader"].bool == true,
                          avatar: item["avatar"].text.flatMap { $0.isEmpty ? nil : $0 })
        }
        guard Set(members.map(\.id)).count == members.count else { throw PlayExperienceError.malformed }
        currentChapterID = raw["currentChapterId"].integer.flatMap { $0 > 0 ? $0 : nil }
        nextChapterID = raw["nextChapterId"].integer.flatMap { $0 > 0 ? $0 : nil }
        skipRequests = Array((raw["skipRequests"].array ?? []).compactMap { row -> SkipRequest? in
            guard let member = row["memberId"].integer, member > 0, let node = row["nodeId"].integer, node > 0 else { return nil }
            return SkipRequest(memberID: member, nodeID: node, nickname: row["nickname"].text.flatMap { $0.isEmpty ? nil : $0 })
        }.prefix(8))
    }
    public func allows(_ action: PlayLeadAction, accountID: Int) -> Bool {
        if action == .arrive { return exists && !meArrived }
        guard isLeader, leaderMemberID == accountID else { return false }
        // MP index.wxml:1103 / index.js:6189 (`leadStart`): the leader also starts from the gathering screen
        // (`lead.exists && status == 1 && !freeEntry`) with 开始行程.
        if action == .start { return !exists || isGathering }
        guard exists else { return false }
        return action != .unlockChapter || ChapterArrivalLock.opens(arrivedAtStop: meArrived && allArrived, chapterLocked: false)
    }
}
public enum PlayLeadAction: String, CaseIterable {
    case start, arrive, broadcast, unlockChapter = "unlock-chapter", settle, editTime = "edit-ops"
}
/// WP-02 `leadUnlock`: one frozen chapter command. The same `commandId` is resent or read back, never replaced
/// while its outcome is unknown. `expectedChapterID` 0 means no chapter has been released yet.
public struct PlayLeadUnlockCommand: Codable, Equatable {
    public let commandID: String
    public let activityID: Int
    public let expectedChapterID: Int
    public let targetChapterID: Int
    public var receiptOnly = false
    public init?(commandID: String = UUID().uuidString.lowercased(), activityID: Int, expectedChapterID: Int?, targetChapterID: Int?) {
        guard activityID > 0, let targetChapterID, targetChapterID > 0, (expectedChapterID ?? 0) >= 0,
              commandID.range(of: "^[A-Za-z0-9:_-]{1,80}$", options: .regularExpression) != nil else { return nil }
        self.commandID = commandID; self.activityID = activityID; self.expectedChapterID = expectedChapterID ?? 0; self.targetChapterID = targetChapterID
    }
    var fields: [String: String] {
        ["activityId": String(activityID), "commandId": commandID,
         "expectedChapterId": String(expectedChapterID), "targetChapterId": String(targetChapterID)]
    }
    /// The server's replayed receipt names this command and its chapters.
    public func confirms(_ data: PlayWireValue) -> Bool {
        data["commandId"].text == commandID && data["expectedChapterId"].tolerantInteger == expectedChapterID
            && data["targetChapterId"].tolerantInteger == targetChapterID
    }
}

/// Dispatched mystery task revealed on store entry / check-in (`node_task_pool`).
public struct PlayRandomDispatchedTask: Equatable, Decodable, Sendable {
    public let poolID: Int?
    public let poolName: String?
    public let nodeID: Int
    public let nodeName: String?
    public let dispatchDate: String?
    public let ruleInstructions: String?
    public let randomReceiptID: String?

    enum CodingKeys: String, CodingKey {
        case poolID = "poolId"
        case poolName
        case nodeID = "nodeId"
        case nodeName
        case dispatchDate
        case ruleInstructions = "rule"
        case randomReceiptID = "randomReceiptId"
    }

    public init(
        poolID: Int? = nil,
        poolName: String? = nil,
        nodeID: Int,
        nodeName: String? = nil,
        dispatchDate: String? = nil,
        ruleInstructions: String? = nil,
        randomReceiptID: String? = nil
    ) {
        self.poolID = poolID
        self.poolName = poolName
        self.nodeID = nodeID
        self.nodeName = nodeName
        self.dispatchDate = dispatchDate
        self.ruleInstructions = ruleInstructions
        self.randomReceiptID = randomReceiptID
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        func intOrString(_ key: CodingKeys) -> Int? {
            if let value = try? c.decode(Int.self, forKey: key) { return value > 0 ? value : nil }
            if let text = try? c.decode(String.self, forKey: key),
               let value = Int(text.trimmingCharacters(in: .whitespacesAndNewlines)), value > 0 {
                return value
            }
            return nil
        }
        guard let nodeID = intOrString(.nodeID) else {
            throw DecodingError.dataCorruptedError(forKey: .nodeID, in: c, debugDescription: "Missing positive nodeId")
        }
        self.poolID = intOrString(.poolID)
        self.poolName = (try? c.decodeIfPresent(String.self, forKey: .poolName))?.trimmingCharacters(in: .whitespacesAndNewlines)
        self.nodeID = nodeID
        self.nodeName = (try? c.decodeIfPresent(String.self, forKey: .nodeName))?.trimmingCharacters(in: .whitespacesAndNewlines)
        self.dispatchDate = (try? c.decodeIfPresent(String.self, forKey: .dispatchDate))?.trimmingCharacters(in: .whitespacesAndNewlines)
        self.ruleInstructions = (try? c.decodeIfPresent(String.self, forKey: .ruleInstructions))?.trimmingCharacters(in: .whitespacesAndNewlines)
        self.randomReceiptID = (try? c.decodeIfPresent(String.self, forKey: .randomReceiptID))?.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    public init?(wire: PlayWireValue) {
        guard wire.object != nil, let nodeID = wire["nodeId"].tolerantInteger, nodeID > 0 else { return nil }
        self.init(
            poolID: wire["poolId"].tolerantInteger.flatMap { $0 > 0 ? $0 : nil },
            poolName: Self.nonEmpty(wire["poolName"].text),
            nodeID: nodeID,
            nodeName: Self.nonEmpty(wire["nodeName"].text ?? wire["title"].text ?? wire["name"].text),
            dispatchDate: Self.nonEmpty(wire["dispatchDate"].text),
            ruleInstructions: Self.nonEmpty(wire["rule"].text ?? wire["ruleInstructions"].text),
            randomReceiptID: Self.nonEmpty(wire["randomReceiptId"].text)
        )
    }

    public static func fromResponse(_ response: PlayWireValue) -> PlayRandomDispatchedTask? {
        PlayRandomDispatchedTask(wire: response["dispatchedTask"])
    }

    public var displayName: String {
        if let nodeName, !nodeName.isEmpty { return nodeName }
        return "#\(nodeID)"
    }

    public func revealTitle(locale: Locale = .current) -> String {
        Self.isEnglish(locale) ? "Today's Mystery Task: \(displayName)" : "今日盲盒任务：\(displayName)"
    }

    private static func nonEmpty(_ raw: String?) -> String? {
        guard let trimmed = raw?.trimmingCharacters(in: .whitespacesAndNewlines), !trimmed.isEmpty else { return nil }
        return trimmed
    }

    fileprivate static func isEnglish(_ locale: Locale) -> Bool {
        locale.identifier.lowercased().hasPrefix("en")
    }
}

/// mp-journey r3: M2 夜间提示. A self-play completion between 22:00 and 06:00 comes back with `nightWarning: true`
/// (MP pages/play/index.js `_flashNightHint`); the player shows one non-blocking line that fades on its own.
public enum PlayNightWarning {
    /// MP shows the line for 4.6 s.
    public static let displaySeconds: Double = 4.6
    /// Only a literal true (or 1) turns it on; a missing or malformed field never does.
    public static func isOn(_ receipt: PlayWireValue?) -> Bool {
        guard let receipt else { return false }
        return receipt["nightWarning"].bool == true || receipt["nightWarning"].integer == 1
    }
}

/// mp-journey r3: MP `pages/play/index` `.play-timebar` (路线恢复横幅, `_routeNoticeForState`) by route status.
/// The route notice wins over the 非阻断 time line (`timeNote` while `playable == false`).
public enum PlayRunRouteNotice: String, Equatable {
    case withdrawn, ended, fallback

    public static func of(_ route: PlayRouteState?) -> PlayRunRouteNotice? {
        switch route?.status ?? "" {
        case "UNAVAILABLE", "WITHDRAWN", "CONFIG_WITHDRAWN": return .withdrawn
        case "ENDED", "CANCELLED", "EXPIRED": return .ended
        case "FALLBACK": return .fallback
        default: return nil
        }
    }

    public var key: String { "playx.routeNotice." + rawValue }

    /// The time line under the route notice: only when the run is not playable and the server wrote one.
    public static func timeLine(_ result: PlayNodesResult) -> String? {
        guard result.playable == false else { return nil }
        let note = (result.timeNote ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        return note.isEmpty ? nil : note
    }
}

/// mp-journey r3: MP `pages/play/utils/play-puzzle-summary.js` for the finish grid 解谜分: the sum of the done stops'
/// `puzzleScore` (each held to 0…100); `count` is how many done stops carried one (0 hides the cell).
public struct PlayPuzzleSummary: Equatable {
    public let score: Int
    public let count: Int

    public init(snapshot: PlaySnapshot) {
        var score = 0
        var count = 0
        for node in snapshot.visibleNodes where snapshot.isDone(node) {
            guard let value = node.puzzleScore else { continue }
            score += min(max(value, 0), 100)
            count += 1
        }
        self.score = score
        self.count = count
    }

    /// mp-journey-b r3: MP `_puzzlePersonalBest` → finish grid `个人最佳 N` (`finishPuzzleBest > 0`). The latest completion
    /// receipt's `puzzlePersonalBest` wins (MP `index.js:7472`), else the `/api/play/nodes` value (`index.js:4608`).
    public static func personalBest(result: PlayNodesResult?, receipt: PlayWireValue?) -> Int? {
        let fromReceipt = receipt?["puzzlePersonalBest"].tolerantInteger
        let value = fromReceipt ?? result?.puzzlePersonalBest ?? 0
        return value > 0 ? value : nil
    }
}

public struct PlayWonNodeMedal: Equatable, Sendable {
    public let nodeID: Int
    public let name: String?
    public let imageURL: String?
    public let rank: Int
}

/// MP `pages/play/utils/play-milestone.js` `buildMilestone(count)`: the finish 城市探索 rail over the player's cumulative
/// completed topics. Tiers 1 / 5 / 10 / 30 / 100. Nil count (no read) means no rail, never a pretend 0.
public struct PlayMilestone: Equatable {
    public enum TierState: Equatable { case past, current, future }
    public struct Tier: Equatable { public let value: Int; public let state: TierState }
    public struct Next: Equatable { public let value: Int; public let remaining: Int }
    public static let tierValues = [1, 5, 10, 30, 100]
    public let count: Int
    public let tiers: [Tier]
    public let next: Next?
    /// 0…100: where the fill stops on an evenly spaced rail.
    public let progress: Int

    public init?(count: Int?) {
        guard let count, count >= 0 else { return nil }
        let values = Self.tierValues
        let currentIndex = values.lastIndex(where: { count >= $0 }) ?? -1
        self.count = count
        tiers = values.enumerated().map { index, value in
            Tier(value: value, state: index < currentIndex ? .past : (index == currentIndex ? .current : .future))
        }
        let nextValue = values.first(where: { $0 > count })
        next = nextValue.map { Next(value: $0, remaining: $0 - count) }
        if currentIndex < 0 {
            progress = 0
        } else {
            let lower = Double(values[currentIndex])
            let interval = nextValue.map { (Double(count) - lower) / max(1, Double($0) - lower) } ?? 1
            let raw = (Double(currentIndex) + interval) / Double(max(1, values.count - 1)) * 100
            progress = min(100, max(0, Int(raw.rounded())))
        }
    }

    /// 你已完成第 N 个主题 / 第一个主题还没完成 (play-milestone.js:42).
    public var title: String {
        count > 0 ? W8Text.t("你已完成第 \(count) 个主题", "You have finished \(count) themes")
                  : W8Text.t("第一个主题还没完成", "Your first theme isn't finished yet")
    }

    /// pages/play/index.wxml:1464-1465: 下一档 N 个主题 / 再完成 N 个到 M 个 / 已到达当前最高里程碑.
    public var nextText: String {
        guard let next else { return W8Text.t("已到达当前最高里程碑", "You've reached the top milestone") }
        return next.remaining == next.value
            ? W8Text.t("下一档 \(next.value) 个主题", "Next tier: \(next.value) themes")
            : W8Text.t("再完成 \(next.remaining) 个到 \(next.value) 个", "\(next.remaining) more to reach \(next.value)")
    }

    /// MP `loadMilestone`: distinct `topicId`s from `/api/play/my-completed`, plus this run's topic when the server
    /// has just judged it complete. A malformed read is nil.
    public static func completedTopicCount(_ rows: PlayWireValue, currentTopicID: Int?, currentCompleted: Bool) -> Int? {
        guard let list = rows.array else { return nil }
        var ids = Set(list.compactMap { $0["topicId"].tolerantInteger.map(String.init) ?? $0["topicId"].text })
        ids.remove("")
        if currentCompleted, let topic = currentTopicID, topic > 0 { ids.insert(String(topic)) }
        return ids.count
    }
}

/// mp-journey r3: MP 飞分 `+N 探索值` at the completion moment (pages/play/index.js `_onCompleted`): `xp`, else `score`,
/// only when positive and not a repeat completion (`firstTime == false`).
public enum PlayFlyScore {
    /// MP `RM.CAPS.waitMs` (the celebrate motion, originally 1100 ms).
    public static let displaySeconds: Double = 1.1
    public static func points(_ receipt: PlayWireValue?) -> Int? {
        guard let receipt else { return nil }
        if receipt["firstTime"].bool == false { return nil }
        let value = receipt["xp"].tolerantInteger ?? receipt["score"].tolerantInteger
        guard let value, value > 0 else { return nil }
        return value
    }
}

/// mp-journey r3: MP `coupontoast` — 已放入卡券包 · 到店出示核销 · 点击查看, 5 s, when the node just completed carries a
/// coupon (`couponId` > 0). Mode 2 (shop day) never does (MP maps its `couponId` to 0).
public enum PlayCouponToast {
    public static let displaySeconds: Double = 5
    public static func shows(receipt: PlayWireValue?, snapshot: PlaySnapshot?) -> Bool {
        guard let receipt, let snapshot, snapshot.result.mode != 2,
              let nodeID = receipt["nodeId"].tolerantInteger,
              let node = snapshot.result.nodes.first(where: { $0.id == nodeID }) else { return false }
        return (node.couponID ?? 0) > 0
    }
}

/// mp-journey r3: MP `cy-ai-score-card` (AI 参考分). The photo receipt (`/api/play/photo` data) may carry
/// `aiScore {score, comment, note}`; MP `_applyAiScore` keeps it on that node only when `score > 0` and never invents a
/// placeholder. Display only: it does not decide completion (最终以商家审核为准).
public struct PlayAIScoreCard: Equatable, Sendable {
    public let nodeID: Int
    public let score: Double
    public let comment: String
    /// Server note; nil means the MP default (最终以商家审核为准), localized by the view.
    public let note: String?

    public init?(receipt: PlayWireValue?) {
        guard let receipt, let nodeID = receipt["nodeId"].tolerantInteger else { return nil }
        let ai = receipt["aiScore"]
        let raw: Double? = ai["score"].double ?? ai["score"].text.flatMap { Double($0.trimmingCharacters(in: .whitespacesAndNewlines)) }
        guard let score = raw, score.isFinite, score > 0 else { return nil }
        self.nodeID = nodeID
        self.score = score
        self.comment = (ai["comment"].text ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        let note = (ai["note"].text ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        self.note = note.isEmpty ? nil : note
    }
}

/// Reward drop receipt attached to completion responses (`reward["drop"]`).
public struct PlayRewardDrop: Equatable, Sendable {
    public let dropType: Int
    public let label: String
    public let extraXp: Int?
    public let mult: Int?
    public let badgeCode: String?
    public let couponTemplateID: Int?
    public let randomReceiptID: String?

    public init(
        dropType: Int,
        label: String,
        extraXp: Int? = nil,
        mult: Int? = nil,
        badgeCode: String? = nil,
        couponTemplateID: Int? = nil,
        randomReceiptID: String? = nil
    ) {
        self.dropType = dropType
        self.label = label
        self.extraXp = extraXp
        self.mult = mult
        self.badgeCode = badgeCode
        self.couponTemplateID = couponTemplateID
        self.randomReceiptID = randomReceiptID
    }

    public init?(wire: PlayWireValue) {
        guard wire.object != nil else { return nil }
        let type = wire["dropType"].tolerantInteger ?? 0
        let rawLabel = wire["label"].text?.trimmingCharacters(in: .whitespacesAndNewlines)
        guard type > 0 || (rawLabel?.isEmpty == false) else { return nil }
        let fallbackLabel: String
        switch type {
        case 1: fallbackLabel = "探索值加倍"
        case 2: fallbackLabel = "徽章碎片"
        case 3: fallbackLabel = "商家彩蛋券"
        default: fallbackLabel = "神秘奖励"
        }
        self.dropType = type
        self.label = (rawLabel?.isEmpty == false ? rawLabel! : fallbackLabel)
        self.extraXp = wire["extraXp"].tolerantInteger
        self.mult = wire["mult"].tolerantInteger
        self.badgeCode = wire["badgeCode"].text?.trimmingCharacters(in: .whitespacesAndNewlines)
        self.couponTemplateID = wire["couponTemplateId"].tolerantInteger
        self.randomReceiptID = wire["randomReceiptId"].text?.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    public static func fromReward(_ reward: PlayWireValue) -> PlayRewardDrop? {
        PlayRewardDrop(wire: reward["drop"])
    }

    public func toastMessage(locale: Locale = .current) -> String {
        let en = PlayRandomDispatchedTask.isEnglish(locale)
        let summary = detailText(locale: locale)
        return en ? "Bonus drop: \(summary)" : "随机掉落：\(summary)"
    }

    public func detailText(locale: Locale = .current) -> String {
        let en = PlayRandomDispatchedTask.isEnglish(locale)
        var parts = [label]
        if let extraXp, extraXp > 0 {
            parts.append(en ? "+\(extraXp) XP" : "+\(extraXp) 探索值")
        }
        return parts.joined(separator: " ")
    }
}
