import Foundation

/// Presentation and arrival hints for one pinned release. Neither a pack nor a device can advance a run.
public struct QuestRuntime {
    public struct Station: Decodable {
        public let nodeId: Int
        public let task, before, after: String
        fileprivate let trigger: Trigger
    }
    private struct Chapter: Decodable {
        let id: Int
        let stations: [Station]
    }
    private struct Theme: Decodable {
        let topicId: Int
        let contentVersion, style: String
        let chapters: [Chapter]
    }
    fileprivate struct Trigger: Decodable {
        struct Geo: Decodable { let lat, lng, unlockRadiusM, accuracyMaxM: Double }
        enum Mode: String, Decodable { case gps, qr, manual }
        let triggerMode: Mode
        let nonSequential: Bool
        let geo: Geo?
        let bearing, bearingTolerance, minSpeed: Double?
        let attemptLimit: Int?
        let releaseAt, expireAt: Date?

        var valid: Bool {
            if let attemptLimit, attemptLimit < 1 { return false }
            if let releaseAt, let expireAt, releaseAt >= expireAt { return false }
            guard triggerMode == .gps else {
                return geo == nil && bearing == nil && bearingTolerance == nil && minSpeed == nil
            }
            guard let geo, RoamCoordinate(latitude: geo.lat, longitude: geo.lng) != nil,
                  geo.unlockRadiusM > 0, geo.accuracyMaxM >= 0, (minSpeed ?? 0) >= 0 else { return false }
            if let bearing, let bearingTolerance {
                return (0..<360).contains(bearing) && (0...180).contains(bearingTolerance)
            }
            return bearing == nil && bearingTolerance == nil
        }
    }
    private let topicID: Int
    private let contentVersion, style: String
    private let stations: [Int: (Int, Station)]

    // Decodable skips unknown fields and treats null as absent. In v1 that could silently drop a trigger limit.
    private static func validShape(_ raw: ContentDraftJSON, studio: Bool) -> Bool {
        guard case .object(var root) = raw else { return false }
        let siteClue = studio ? root.removeValue(forKey: Data("siteClue".utf8)) : nil
        if studio {
            if let siteClue {
                guard case .string(let text) = siteClue, !text.isEmpty else { return false }
            }
            if let visit = root.removeValue(forKey: Data("visit".utf8)) {
                guard siteClue != nil, validPublicVisit(visit) else { return false }
            }
            if let hint = root.removeValue(forKey: Data("hint".utf8)) {
                guard case .string(let bytes) = hint, let text = String(data: bytes, encoding: .utf8),
                      text.unicodeScalars.count <= 4096 else { return false }
            }
            // The channel verifies the decoded values against the signed bytes. Check the wire shape first,
            // including nested keys that Decodable would otherwise silently ignore.
            let branch = root.removeValue(forKey: Data("lastRoute".utf8))
            func studioBranch(_ value: ContentDraftJSON?) -> Bool {
                value == .string(Data("first".utf8)) || value == .string(Data("second".utf8))
            }
            if branch != nil && !studioBranch(branch) { return false }
            if let recap = root.removeValue(forKey: Data("recap".utf8)) {
                guard case .object(let end) = recap, end.count == 3,
                      case .number = end[Data("stages".utf8)],
                      case .array(let partners) = end[Data("partners".utf8)], partners.count <= 128,
                      partners.allSatisfy({ if case .number = $0 { return true }; return false }),
                      case .array(let decisions) = end[Data("decisions".utf8)], decisions.count <= 4
                else { return false }
                var last: ContentDraftJSON?
                for decision in decisions {
                    guard case .object(let row) = decision, row.count == 3,
                          case .number = row[Data("scene".utf8)],
                          case .string = row[Data("text".utf8)],
                          studioBranch(row[Data("route".utf8)]) else { return false }
                    last = row[Data("route".utf8)]
                }
                guard last == branch else { return false }
            }
            if let fields = root.removeValue(forKey: Data("fieldAssets".utf8)) {
                guard case .array(let assets) = fields, assets.count <= 2 else { return false }
            }
            if let publication = root.removeValue(forKey: Data("publication".utf8)) {
                guard case .object(let reference) = publication,
                      Set(reference.keys) == Set(["workId", "revision", "topicId", "activityId", "nodeId"].map { Data($0.utf8) }),
                      reference[Data("topicId".utf8)] == root[Data("topicId".utf8)] else { return false }
            }
            if let kit = root.removeValue(forKey: Data("kit".utf8)) {
                guard case .object(let board) = kit,
                      Set(board.keys) == Set(["kind", "prompt", "number", "challengeId", "cards"].map { Data($0.utf8) })
                else { return false }
            }
        }
        guard root.count == 4, case .array(let chapters) = root[Data("chapters".utf8)] else { return false }
        let triggerFields = Set(["triggerMode", "nonSequential", "geo", "bearing", "bearingTolerance",
                                 "minSpeed", "attemptLimit", "releaseAt", "expireAt"].map { Data($0.utf8) })
        for chapter in chapters {
            guard case .object(let fields) = chapter, fields.count == 2,
                  case .array(let stations) = fields[Data("stations".utf8)] else { return false }
            for station in stations {
                guard case .object(let row) = station, row.count == 5,
                      case .object(let trigger) = row[Data("trigger".utf8)],
                      !studio || trigger.count == 2,
                      !studio || (siteClue != nil) == (row[Data("task".utf8)] == .string(Data("game.studiofieldsite@1".utf8))),
                      trigger.allSatisfy({ triggerFields.contains($0.key) && $0.value != .null }) else { return false }
                if let geo = trigger[Data("geo".utf8)] {
                    guard case .object(let point) = geo, point.count == 4 else { return false }
                }
            }
        }
        return true
    }

    // PublicVisit has three wire shapes: legacy, opening hours, or a complete site survey.
    // The channel also compares every displayed value against these signed bytes.
    private static func validPublicVisit(_ raw: ContentDraftJSON) -> Bool {
        guard case .object(var fields) = raw else { return false }
        func takeText(_ name: String) -> Bool {
            guard case .string(let text) = fields.removeValue(forKey: Data(name.utf8)) else { return false }
            return !text.isEmpty
        }
        // The app decodes these as Int / Int64 and only projects a visit whose revision and expiry
        // are positive, so a signed 0, negative, fractional or oversized value is never a valid visit.
        func takePositiveInteger(_ name: String) -> Bool {
            guard case .number(let negative, let digits, let exponent) = fields.removeValue(forKey: Data(name.utf8))
            else { return false }
            return !negative && digits != "0" && exponent >= 0 && digits.count + exponent <= 18
        }
        guard takePositiveInteger("revision"),
              ["landmark", "address", "observation", "alternative"].allSatisfy(takeText) else { return false }
        if fields.isEmpty { return true }
        if fields[Data("openUntil".utf8)] != nil {
            guard takePositiveInteger("openUntil") else { return false }
            return fields.isEmpty
        }
        guard takeText("safetyNotice"), takeText("indoorAlternative"),
              takePositiveInteger("verifiedUntil") else { return false }
        return fields.isEmpty
    }

    /// Pass the server's pinned package identity and preview authorization for the current player.
    public init(package: QuestPackage, id: String, version: String, preview: Bool) throws {
        try self.init(package: package, id: id, version: version, preview: preview, studio: false)
    }

    private init(package: QuestPackage, id: String, version: String, preview: Bool, studio: Bool) throws {
        let manifest = package.manifest
        guard manifest.id == id, manifest.semver == version, manifest.previewPack == preview,
              let data = package.assets["theme.json"], data.count <= 2 * 1024 * 1024,
              let text = String(data: data, encoding: .utf8), Self.validShape(try ContentDraftJSON.parse(text), studio: studio)
        else { throw QuestPackage.Failure.malformed }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let theme = try decoder.decode(Theme.self, from: data)
        guard theme.topicId > 0, theme.contentVersion.range(of: #"\A[ps][1-9][0-9]*\z"#, options: .regularExpression) != nil,
              ["STARDUST", "PAPER", "SURVIVAL", "CYBER"].contains(theme.style),
              !theme.chapters.isEmpty else { throw QuestPackage.Failure.malformed }
        topicID = theme.topicId
        contentVersion = theme.contentVersion
        style = theme.style
        var chapters = Set<Int>(), rows = [Int: (Int, Station)]()
        let declared = Set(manifest.capabilities.filter {
            $0.range(of: #"\Agame\.[a-z0-9]+@1\z"#, options: .regularExpression) != nil
        })
        for chapter in theme.chapters {
            guard chapter.id > 0, chapters.insert(chapter.id).inserted, !chapter.stations.isEmpty else {
                throw QuestPackage.Failure.malformed
            }
            for station in chapter.stations {
                guard station.nodeId > 0, rows[station.nodeId] == nil, rows.count < 512,
                      declared.contains(station.task),
                      station.before.unicodeScalars.count <= 4096, station.after.unicodeScalars.count <= 4096,
                      station.trigger.valid else { throw QuestPackage.Failure.malformed }
                rows[station.nodeId] = (chapter.id, station)
            }
        }
        stations = rows
    }

    /// Verify one TEST room projection without converting a rehearsal ID to a live topic.
    public static func studioStation(envelope: Data, theme: Data, pin: Data, appVersion: String,
                                     room: UUID, release: UUID, revision: Int, scene: Int,
                                     task: String) throws -> Station {
        guard (0...999_999_999).contains(revision), (0...128).contains(scene),
              task.hasPrefix("game.studio"), (scene == 0) == (task == "game.studioend@1")
        else { throw QuestPackage.Failure.malformed }
        let pack = try QuestPackage.verify(envelope, trustedKeys: ["studio.test.v1": pin],
            appVersion: appVersion, capabilities: ["theme.runtime@1", task],
            assets: ["theme.json": theme, "release.txt": Data(release.uuidString.lowercased().utf8)])
        // Studio emits only a required station and a detached binding to the player-visible edition.
        guard pack.manifest.offlineTier == .base, pack.manifest.assets.count == 2,
              pack.manifest.assets.allSatisfy({ $0.required && $0.tier == .base })
        else { throw QuestPackage.Failure.invalidAsset }
        let runtime = try QuestRuntime(package: pack, id: "studio." + room.uuidString.lowercased(),
                                       version: "1.0.\(revision)", preview: true, studio: true)
        guard runtime.contentVersion == "s\(revision + 1)", runtime.stations.count == 1,
              let (chapter, station) = runtime.stations.values.first, chapter == 1, station.task == task,
              station.trigger.triggerMode == .manual, !station.trigger.nonSequential,
              scene == 0 ? (2...129).contains(station.nodeId) : station.nodeId == scene
        else { throw QuestPackage.Failure.malformed }
        return station
    }

    /// Public, non-scoring stories shipped in the application. No URLs, downloaded packs or server snapshots.
    public static func bundledStory(folder: String, id: String, version: String, trustedKeys: [String: Data],
                                    files: [String]) throws -> [Int: Station] {
        guard let base = Bundle.main.resourceURL, let appVersion = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String,
              ([folder] + files).allSatisfy({ $0.range(of: #"\A[A-Za-z0-9][A-Za-z0-9._-]*\z"#, options: .regularExpression) != nil })
        else { throw QuestPackage.Failure.malformed }
        let directory = base.appendingPathComponent(folder, isDirectory: true)
        let envelope = try Data(contentsOf: directory.appendingPathComponent("release.qpkg"))
        var assets = [String: Data]()
        for name in files {
            assets[name] = try Data(contentsOf: directory.appendingPathComponent(name), options: .mappedIfSafe)
        }
        let package = try QuestPackage.verify(envelope, trustedKeys: trustedKeys, appVersion: appVersion,
                                              capabilities: Set(PlayClientCapabilities.tokens), assets: assets)
        let runtime = try QuestRuntime(package: package, id: id, version: version, preview: false)
        return runtime.stations.mapValues { $0.1 }
    }

    /// The server already supplies online stations. Never create a local release or advance progress from a trigger.
    public struct LiveStation {
        public let node: PlayNode
        public let task: PlayNodeTask
        public let done, locked, canReadStory: Bool
        public let story, passed: String?
    }

    public static func liveStation(nodeID: Int, in snapshot: PlaySnapshot) -> LiveStation? {
        guard let node = snapshot.visibleNode(id: nodeID) else { return nil }
        let done = snapshot.isDone(node)
        let available = snapshot.availability == .active || snapshot.availability == .completed
        let locked = !available || snapshot.result.leadSpectator == true || snapshot.isLocked(node)
            || (snapshot.availability == .completed && !done)
        let canRead = !locked && !snapshot.isStoryLocked(node)
        func trimmed(_ value: String?) -> String? {
            guard let text = value?.trimmingCharacters(in: .whitespacesAndNewlines), !text.isEmpty else { return nil }
            return text
        }
        let story = canRead ? (trimmed(node.storyText) ?? trimmed(node.hookText) ?? trimmed(node.description)) : nil
        return LiveStation(node: node, task: PlayNodeTask.resolve(mode: snapshot.result.mode, node: node),
                           done: done, locked: locked, canReadStory: canRead, story: story,
                           passed: canRead && done ? trimmed(node.passText) : nil)
    }

    public struct Step {
        public let chapterID: Int
        public let task, text: String
        public let trigger: QuestStationTrigger?
    }

    /// Consult the latest visible node on every read, including after a team branch changes.
    public func step(nodeID: Int, in snapshot: PlaySnapshot) -> Step? {
        guard snapshot.result.topicID == topicID, snapshot.result.contentVersion == contentVersion,
              snapshot.result.themeFacts.look?.style == style,
              let (chapterID, station) = stations[nodeID],
              let live = Self.liveStation(nodeID: nodeID, in: snapshot), live.canReadStory else { return nil }
        let node = live.node
        if live.done {
            return Step(chapterID: chapterID, task: station.task, text: station.after, trigger: nil)
        }
        guard snapshot.availability == .active, node.done == false else { return nil }
        let spec = station.trigger
        let method: QuestStationTrigger.Method
        switch spec.triggerMode {
        case .gps: method = .gps
        case .qr: method = .scan
        case .manual: method = .manual
        }
        var rule = QuestStationTrigger(nodeID: nodeID, ordered: !spec.nonSequential, methods: [method])
        if let geo = spec.geo {
            guard node.latitude == geo.lat, node.longitude == geo.lng else { return nil }
            rule.gps = (.gcj02, geo.unlockRadiusM, geo.accuracyMaxM)
        }
        rule.startsAt = spec.releaseAt
        rule.endsAt = spec.expireAt
        rule.attemptLimit = spec.attemptLimit
        rule.minimumSpeed = spec.minSpeed
        if let bearing = spec.bearing, let tolerance = spec.bearingTolerance { rule.direction = (bearing, tolerance) }
        return Step(chapterID: chapterID, task: station.task, text: station.before, trigger: rule)
    }
}
