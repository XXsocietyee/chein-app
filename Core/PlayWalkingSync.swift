import Foundation

/// MP wave2 `utils/walking-sync.js` `parseCorridorBeats`: one caption beat. LANDMARK (default) fires within `radiusM`
/// (35 m) of its point; PROGRESS once route progress reaches `progressMin` (0.5); DWELL after staying within 12 m of
/// one spot for `dwellSec` (45 s). A beat without text, fallback text or audio is dropped.
public struct PlayCorridorBeat: Equatable, Sendable {
    public enum Trigger: String, Sendable { case landmark = "LANDMARK", progress = "PROGRESS", dwell = "DWELL" }
    public let id: String
    public let latitude: Double?
    public let longitude: Double?
    public let radiusM: Double
    public let bearing: Double?
    public let bearingTolerance: Double
    public let trigger: Trigger
    public let text: String
    public let fallbackText: String
    public let audioURL: String
    public let speaker: String
    public let dwellSec: Double
    public let progressMin: Double

    public static func parse(_ raw: PlayWireValue?) -> [PlayCorridorBeat] {
        var value = raw ?? .null
        if case .string(let text) = value, let decoded = try? JSONDecoder().decode(PlayWireValue.self, from: Data(text.utf8)) { value = decoded }
        guard let list = value.array else { return [] }
        return list.enumerated().compactMap { index, row in
            guard row.object != nil else { return nil }
            func string(_ keys: [String]) -> String {
                for key in keys { if let text = row[key].text?.trimmingCharacters(in: .whitespacesAndNewlines), !text.isEmpty { return text } }
                return ""
            }
            func number(_ key: String) -> Double? {
                if let d = row[key].double, d.isFinite { return d }
                if let t = row[key].text, let d = Double(t), d.isFinite { return d }
                return nil
            }
            let type = (row["triggerType"].text ?? "LANDMARK").uppercased()
            let text = string(["text", "subtitle", "content", "line"])
            let fallback = string(["fallbackText", "fallbackSubtitle"])
            let audio = string(["audioUrl", "voice"])
            guard !text.isEmpty || !fallback.isEmpty || !audio.isEmpty else { return nil }
            let radius = number("radiusM"), tolerance = number("bearingTolerance"), dwell = number("dwellSec")
            return PlayCorridorBeat(
                id: row["id"].text.flatMap { $0.isEmpty ? nil : $0 } ?? row["id"].integer.map(String.init) ?? "beat_\(index)",
                latitude: number("lat"), longitude: number("lng"),
                radiusM: (radius ?? 0) > 0 ? radius! : 35, bearing: number("bearing"),
                bearingTolerance: (tolerance ?? 0) > 0 ? tolerance! : 55,
                trigger: Trigger(rawValue: type) ?? .landmark,
                text: text, fallbackText: fallback, audioURL: audio,
                speaker: row["speaker"].text?.trimmingCharacters(in: .whitespacesAndNewlines) ?? "",
                dwellSec: (dwell ?? 0) > 0 ? dwell! : 45, progressMin: number("progressMin") ?? 0.5)
        }
    }
}

/// MP `createWalkingSync`: each beat fires once. Heading comes from the device, else from two fixes at least 6 m
/// apart. Facing within `bearingTolerance` of `bearing` shows `text`; otherwise `fallbackText`, or `text` with its
/// direction words (左手边 / 前方 / 身后 …) removed.
public struct PlayWalkingSync {
    public struct Hit: Equatable {
        public let id: String
        public let text: String
        public let speaker: String
        public let audioURL: String
        public let aligned: Bool
    }
    private struct Fix { let latitude: Double; let longitude: Double; let at: Date }
    public private(set) var beats: [PlayCorridorBeat]
    private var fired: Set<String> = []
    private var lastFix: Fix?
    private var anchor: Fix?

    public init(beats: [PlayCorridorBeat]) { self.beats = beats }
    public var isEmpty: Bool { beats.isEmpty }

    public mutating func update(latitude: Double?, longitude: Double?, heading: Double?, progress: Double?, now: Date) -> Hit? {
        guard !beats.isEmpty else { return nil }
        var heading = heading.flatMap { $0 >= 0 ? $0 : nil }
        if let lat = latitude, let lng = longitude {
            if heading == nil, let last = lastFix, Self.distance(last.latitude, last.longitude, lat, lng) >= 6 {
                heading = Self.bearing(last.latitude, last.longitude, lat, lng)
            }
            if anchor == nil || Self.distance(anchor!.latitude, anchor!.longitude, lat, lng) > 12 {
                anchor = Fix(latitude: lat, longitude: lng, at: now)
            }
            lastFix = Fix(latitude: lat, longitude: lng, at: now)
        }
        let dwell = anchor.map { now.timeIntervalSince($0.at) } ?? 0
        for beat in beats where !fired.contains(beat.id) {
            let hit: Bool
            switch beat.trigger {
            case .landmark:
                if let lat = latitude, let lng = longitude, let bLat = beat.latitude, let bLng = beat.longitude {
                    hit = Self.distance(lat, lng, bLat, bLng) <= beat.radiusM
                } else { hit = false }
            case .progress: hit = (progress ?? -1) >= beat.progressMin
            case .dwell: hit = dwell >= beat.dwellSec
            }
            guard hit else { continue }
            fired.insert(beat.id)
            let line = Self.line(beat, heading: heading)
            if line.text.isEmpty && beat.audioURL.isEmpty { continue }
            return Hit(id: beat.id, text: line.text, speaker: beat.speaker, audioURL: beat.audioURL, aligned: line.aligned)
        }
        return nil
    }

    static func line(_ beat: PlayCorridorBeat, heading: Double?) -> (text: String, aligned: Bool) {
        let aligned: Bool = {
            guard let heading, let target = beat.bearing else { return true }
            let diff = abs((((heading - target).truncatingRemainder(dividingBy: 360)) + 540).truncatingRemainder(dividingBy: 360) - 180)
            return diff <= beat.bearingTolerance
        }()
        if aligned { return (beat.text.isEmpty ? beat.fallbackText : beat.text, true) }
        if !beat.fallbackText.isEmpty { return (beat.fallbackText, false) }
        var stripped = beat.text.replacingOccurrences(
            of: "(?:在?你的?)?(?:左手边|右手边|左侧|右侧|左边|右边|左手|右手|正前方|前方|身后|背后)[，,、\\s]*",
            with: "", options: .regularExpression)
        stripped = stripped.replacingOccurrences(of: "^[，,、\\s]+", with: "", options: .regularExpression)
        return (stripped.trimmingCharacters(in: .whitespacesAndNewlines), false)
    }

    static func distance(_ lat1: Double, _ lng1: Double, _ lat2: Double, _ lng2: Double) -> Double {
        let rad = Double.pi / 180
        let dLat = (lat2 - lat1) * rad, dLng = (lng2 - lng1) * rad
        let h = sin(dLat / 2) * sin(dLat / 2) + cos(lat1 * rad) * cos(lat2 * rad) * sin(dLng / 2) * sin(dLng / 2)
        return 2 * 6_371_000 * asin(min(1, sqrt(h)))
    }

    static func bearing(_ lat1: Double, _ lng1: Double, _ lat2: Double, _ lng2: Double) -> Double {
        let rad = Double.pi / 180
        let f1 = lat1 * rad, f2 = lat2 * rad, dl = (lng2 - lng1) * rad
        let y = sin(dl) * cos(f2), x = cos(f1) * sin(f2) - sin(f1) * cos(f2) * cos(dl)
        return (atan2(y, x) * 180 / .pi + 360).truncatingRemainder(dividingBy: 360)
    }
}
