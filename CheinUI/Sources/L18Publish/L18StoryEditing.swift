import Foundation

/// The mini-program's pro-editor-story, theme-cast and theme-corridor rules.
public enum L18StoryEditing {
    public static let styles = ["STARDUST", "PAPER", "SURVIVAL", "CYBER"]
    public static let palettes = ["DEFAULT", "YELLOW", "BLUE", "WHITE", "RED"]
    public static let layouts = [1, 2, 3, 4, 9]
    public static let colors = ["#E8604C", "#3D8BFD", "#2FB57A", "#B98AF0", "#F2B33D", "#8E8E93"]
    public static let maxPeople = 6
    public static let maxCast = 12
    public static let maxVoices = 32

    public static func layout(_ value: Int) -> Int { layouts.contains(value) ? value : 1 }

    public static func replies(_ raw: [String]) -> [String] {
        raw.prefix(3).map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty }
    }

    public enum SaveState: Equatable, Sendable {
        case synced, needsConnection, retry, changed
    }

    /// A local-only save is durable but still needs a cloud write. An edit made in flight
    /// supersedes that result and must be saved even when the network remains down.
    public static func afterSave(saved: Bool, cloud: Bool, edited: Bool) -> SaveState {
        if edited { return .changed }
        guard saved else { return .retry }
        return cloud ? .synced : .needsConnection
    }

    public static func visibleCount(_ kinds: [String], through: Int) -> Int {
        guard let next = kinds.indices.first(where: { $0 > through && (kinds[$0] == "node" || kinds[$0] == "branch") }) else {
            return kinds.count
        }
        return next + 1
    }

    /// The author's deterministic local rehearsal in utils/game-preview-action.js.
    public struct Roll: Equatable, Encodable, Sendable {
        public let values: [Int]
        public let kept: Int
        public let total: Int
        public let success: Bool
    }

    public static func previewRoll(mode: String, modifier: Int, dc: Int, confirmed: Bool) -> Roll? {
        guard confirmed else { return nil }
        let kept = mode == "disadvantage" ? 7 : 12
        let (total, overflow) = kept.addingReportingOverflow(modifier)
        guard !overflow else { return nil }
        return Roll(values: mode == "normal" ? [12] : [12, 7], kept: kept, total: total, success: total >= dc)
    }

    public static func selecting(_ id: String, in ids: [String]) -> [String] {
        if ids.contains(id) { return ids.filter { $0 != id } }
        return ids.count < maxPeople ? ids + [id] : ids
    }

    /// Local row keys survive saves. Only the server's positive id can scope a beat.
    public static func station(_ key: String) -> Int? {
        guard key.first == "s", let id = Int(key.dropFirst()), id > 0 else { return nil }
        return id
    }

    public static func owner(node: Int?, chapter: Int?, stations: [[Int]], chapters: [Int?]) -> Int {
        if let node, let index = stations.firstIndex(where: { $0.contains(node) }) { return index }
        if let chapter, let index = chapters.firstIndex(of: chapter) { return index }
        return 0
    }
}

public struct L18StoryPhoto: Codable, Equatable, Sendable {
    public var url: String
    public var line: String
    public init(url: String, line: String = "") { self.url = url; self.line = line }
}

public struct L18StoryMember: Codable, Equatable, Identifiable, Sendable {
    public var id: String
    public var name: String
    public var identity: String
    public var color: String

    public init(id: String, name: String, identity: String, color: String) {
        self.id = id
        self.name = name
        self.identity = identity
        self.color = color
    }
}

public struct L18StoryBeat: Codable, Equatable, Identifiable, Sendable {
    public var id: String
    public var nodeId: Int?
    public var phase: String?
    public var lat: Double?
    public var lng: Double?
    public var triggerType = "LANDMARK"
    public var text = ""
    public var castId = ""
    public var speaker = ""
    public var audioUrl = ""
    public var aiVoice: Bool?
    public var radiusM: Double? = 35
    public var dwellSec: Double?

    public init(id: String) { self.id = id }

    public mutating func attach(to station: Int, latitude: Double?, longitude: Double?) {
        guard station > 0 else { return }
        nodeId = station
        if phase == nil { phase = "enroute" }
        lat = longitude == nil ? nil : latitude
        lng = latitude == nil ? nil : longitude
    }

    public mutating func edit(text: String, speakerID: String) {
        if text != self.text || speakerID != castId {
            if aiVoice == true { audioUrl = ""; aiVoice = nil }
            if speakerID != castId { speaker = "" }
        }
        self.text = text
        castId = speakerID
    }

    public enum Issue: String { case text, point, radius }
    public var issues: [Issue] {
        var result = [Issue]()
        if !(1...500).contains(text.trimmingCharacters(in: .whitespacesAndNewlines).utf16.count) { result.append(.text) }
        if triggerType.uppercased() != "PROGRESS", (nodeId ?? 0) <= 0, lat == nil || lng == nil { result.append(.point) }
        if let radiusM, !(5...1000).contains(radiusM) { result.append(.radius) }
        return result
    }
}
