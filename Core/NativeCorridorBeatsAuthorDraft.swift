import Foundation

/// r17-L10 #11 editor "沿途语音" (route voice), mirror of the mini program
/// `pages/publish/utils/publish/story-corridor.js`. Edits only `journeyStory.corridorBeats`; every other
/// journeyStory key (call / stages / ending / lines …) is carried over byte-for-byte. The server validates
/// with the same rules (CorridorBeatRules / JourneyStoryValidator); this only stops obvious mistakes.
public struct NativeCorridorBeatsAuthorDraft {
    /// `approach` / `arrival` are L29's content-draft names (= enroute / station); kept as written so a round trip changes nothing.
    public enum Phase: String, CaseIterable, Sendable {
        case enroute, station, after, approach, arrival
        /// The three the picker offers; L29 names show as their equivalent until the author picks another.
        public static let pickable: [Phase] = [.enroute, .station, .after]
        public var canonical: Phase { self == .approach ? .enroute : (self == .arrival ? .station : self) }
    }
    public struct Beat: Identifiable, Equatable {
        public let id: String
        /// Kept as stored (LANDMARK / APPROACH / PROGRESS …); new beats are LANDMARK.
        public var triggerType = "LANDMARK"
        public var nodeID: Int?
        public var phase: Phase?
        public var latitude = ""
        public var longitude = ""
        public var radius = "35"
        public var dwell = ""
        public var text = ""
        public var castID = ""
        public var audioURL = ""
        public var aiVoice = false
        /// Original keys this editor does not show (bearing, fallbackText, …) survive untouched.
        fileprivate var extra: [String: ProjectEditJSON] = [:]
        public init(id: String) { self.id = id }
        var isProgress: Bool { triggerType.uppercased() == "PROGRESS" }
        /// Free `speaker` kept from L29 proposals (no Cast yet); shown when the cast id has no Cast member.
        public var looseSpeaker: String? { extra["speaker"]?.text }
        /// The author picked a speaker: the old free speaker no longer applies (same as the mini program).
        public mutating func choose(castID id: String) { castID = id; extra["speaker"] = nil }
        /// Distance triggers need a point or a station (coordinates come from the station when stored); PROGRESS needs neither.
        var needsPoint: Bool { !isProgress && !((nodeID ?? 0) > 0) }
    }
    public enum Failure: Error, Equatable { case unsupported, changed, invalid }
    public enum Issue: String, CaseIterable, Sendable { case textMissing, textTooLong, pointMissing, radiusOutOfRange, tooMany }
    public static let maxBeats = 32, maxText = 500
    private static let shown: Set<String> = ["id", "triggerType", "nodeId", "phase", "lat", "lng", "radiusM", "dwellSec", "text", "castId", "audioUrl", "aiVoice", "speaker"]

    public var beats: [Beat] = []
    private let originalDraftBytes: Data
    private let root: [String: ProjectEditJSON]

    public init(draft: ProjectEditDraft) throws {
        guard let bytes = ProjectEditPendingMaterials.exactData(draft) else { throw Failure.unsupported }
        originalDraftBytes = bytes
        let stored = draft.preserved["journeyStory"]
        if stored == nil || stored == .null || stored?.text?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty == true { root = [:] }
        else {
            guard let raw = stored?.text, raw.utf8.count <= 32 * 1024,
                  let parsed = try? JSONDecoder().decode([String: ProjectEditJSON].self, from: Data(raw.utf8)) else { throw Failure.unsupported }
            root = parsed
        }
        guard let list = root["corridorBeats"] else { return }
        guard case .array(let rows) = list, rows.count <= Self.maxBeats else { throw Failure.unsupported }
        for (index, value) in rows.enumerated() {
            guard let row = value.object else { throw Failure.unsupported }
            var beat = Beat(id: row["id"]?.text ?? "beat_\(index)")
            if let trigger = row["triggerType"]?.text?.trimmingCharacters(in: .whitespacesAndNewlines), !trigger.isEmpty { beat.triggerType = trigger }
            beat.nodeID = row["nodeId"]?.integer
            beat.phase = (row["phase"]?.text).flatMap(Phase.init(rawValue:))
            beat.latitude = Self.decimalText(row["lat"]); beat.longitude = Self.decimalText(row["lng"])
            let storedRadius = Self.decimalText(row["radiusM"])
            beat.radius = storedRadius.isEmpty ? (beat.isProgress ? "" : "35") : storedRadius
            beat.dwell = Self.decimalText(row["dwellSec"])
            beat.text = row["text"]?.text ?? ""
            beat.castID = row["castId"]?.text ?? ""
            beat.audioURL = row["audioUrl"]?.text ?? ""
            beat.aiVoice = row["aiVoice"] == .bool(true)
            beat.extra = row.filter { !Self.shown.contains($0.key) }
            // Cast-table ids show the Cast name; L29 proposals (host, zhongbo …) have no Cast yet, so their speaker stays.
            if let speaker = row["speaker"], !Self.isCastTableID(beat.castID) { beat.extra["speaker"] = speaker }
            beats.append(beat)
        }
    }

    static func isCastTableID(_ id: String) -> Bool { id.range(of: "^c_[a-z0-9]{6,12}$", options: .regularExpression) != nil }

    private static func decimalText(_ value: ProjectEditJSON?) -> String {
        if case .number(let n)? = value { return NSDecimalNumber(decimal: n).stringValue }
        return ""
    }

    /// New beat following a saved station (en route, station coordinates) or an empty map point.
    public mutating func add(station: (id: Int, latitude: String, longitude: String)?, seed: String = UUID().uuidString.prefix(8).lowercased()) {
        guard beats.count < Self.maxBeats else { return }
        var beat = Beat(id: "b_" + seed)
        if let station { beat.nodeID = station.id; beat.phase = .enroute; beat.latitude = station.latitude; beat.longitude = station.longitude }
        beats.append(beat)
    }

    public func issues(_ beat: Beat) -> [Issue] {
        var out: [Issue] = []
        let text = beat.text.trimmingCharacters(in: .whitespacesAndNewlines)
        if text.isEmpty { out.append(.textMissing) } else if text.count > Self.maxText { out.append(.textTooLong) }
        if beat.needsPoint, Double(beat.latitude) == nil || Double(beat.longitude) == nil { out.append(.pointMissing) }
        if let r = Double(beat.radius), !(5...1000).contains(r) { out.append(.radiusOutOfRange) }
        return out
    }
    public var canApply: Bool { beats.count <= Self.maxBeats && beats.allSatisfy { issues($0).isEmpty } }

    public func applying(to draft: ProjectEditDraft) throws -> ProjectEditDraft {
        guard ProjectEditPendingMaterials.exactData(draft) == originalDraftBytes else { throw Failure.changed }
        guard canApply else { throw Failure.invalid }
        func number(_ text: String) throws -> ProjectEditJSON {
            guard let d = Double(text), d.isFinite, let value = Decimal(string: text, locale: Locale(identifier: "en_US_POSIX")) else { throw Failure.invalid }
            return .number(value)
        }
        var rows: [ProjectEditJSON] = []
        for beat in beats {
            var row = beat.extra
            row["id"] = .string(beat.id); row["triggerType"] = .string(beat.triggerType)
            if Double(beat.latitude) != nil, Double(beat.longitude) != nil { row["lat"] = try number(beat.latitude); row["lng"] = try number(beat.longitude) }
            if !(beat.isProgress && beat.radius.isEmpty) { row["radiusM"] = try number(beat.radius.isEmpty ? "35" : beat.radius) }
            if let id = beat.nodeID, id > 0 { row["nodeId"] = .number(Decimal(id)); if let phase = beat.phase { row["phase"] = .string(phase.rawValue) } }
            if let d = Double(beat.dwell), d > 0 { row["dwellSec"] = try number(beat.dwell) }
            row["text"] = .string(beat.text.trimmingCharacters(in: .whitespacesAndNewlines))
            if !beat.castID.isEmpty { row["castId"] = .string(beat.castID); if Self.isCastTableID(beat.castID) { row["speaker"] = nil } }
            if !beat.audioURL.isEmpty { row["audioUrl"] = .string(beat.audioURL); if beat.aiVoice { row["aiVoice"] = .bool(true) } }
            rows.append(.object(row))
        }
        var value = root
        if rows.isEmpty { value["corridorBeats"] = nil } else { value["corridorBeats"] = .array(rows) }
        if value.keys.allSatisfy({ $0 == "schemaVersion" }) {
            var result = draft; result.preserved["journeyStory"] = root.isEmpty ? draft.preserved["journeyStory"] : .string(""); return result
        }
        value["schemaVersion"] = .number(1)
        if ProjectEditPendingMaterials.exactData(ProjectEditJSON.object(value)) == ProjectEditPendingMaterials.exactData(ProjectEditJSON.object(root)) { return draft }
        let encoder = JSONEncoder(); encoder.outputFormatting = [.sortedKeys]
        let data = try encoder.encode(ProjectEditJSON.object(value))
        guard data.count <= 32 * 1024, let raw = String(data: data, encoding: .utf8) else { throw Failure.invalid }
        var result = draft; result.preserved["journeyStory"] = .string(raw); return result
    }
}
