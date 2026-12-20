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

    /// Pass the server's pinned package identity and preview authorization for the current player.
    public init(package: QuestPackage, id: String, version: String, preview: Bool) throws {
        let manifest = package.manifest
        guard manifest.id == id, manifest.semver == version, manifest.previewPack == preview,
              let data = package.assets["theme.json"], data.count <= 2 * 1024 * 1024,
              let text = String(data: data, encoding: .utf8), case .object = try ContentDraftJSON.parse(text)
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
        let declared = Set(manifest.capabilities)
        for chapter in theme.chapters {
            guard chapter.id > 0, chapters.insert(chapter.id).inserted, !chapter.stations.isEmpty else {
                throw QuestPackage.Failure.malformed
            }
            for station in chapter.stations {
                guard station.nodeId > 0, rows[station.nodeId] == nil, rows.count < 512,
                      station.task.hasPrefix("game."), declared.contains(station.task),
                      station.before.unicodeScalars.count <= 4096, station.after.unicodeScalars.count <= 4096,
                      station.trigger.valid else { throw QuestPackage.Failure.malformed }
                rows[station.nodeId] = (chapter.id, station)
            }
        }
        stations = rows
    }

    public struct Step {
        public let chapterID: Int
        public let task, text: String
        public let trigger: QuestStationTrigger?
    }

    /// Consult the latest visible node on every read, including after a team branch changes.
    public func step(nodeID: Int, in snapshot: PlaySnapshot) -> Step? {
        guard snapshot.result.topicID == topicID, snapshot.result.contentVersion == contentVersion,
              snapshot.result.themeFacts.look?.style == style, snapshot.result.leadSpectator != true,
              snapshot.availability == .active || snapshot.availability == .completed,
              let (chapterID, station) = stations[nodeID],
              let node = snapshot.visibleNodes.first(where: { $0.id == nodeID }), !snapshot.isLocked(node),
              !snapshot.isStoryLocked(node) else { return nil }
        if snapshot.isDone(node) {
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
