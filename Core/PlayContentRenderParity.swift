import Foundation

// G3 content-render: pure decoders for city-route content fields the MP renders and the app used to drop.
// MP references are feature/wave2-integrated-1130 (chengyinhub-xcx). Views adopt these in their own lanes.

/// MP `pages/play/utils/story-font.js` `handPara` / `handParas`: a paragraph that starts with `[手写]`
/// (optionally followed by one ASCII or full-width space) renders in the handwriting style; the marker is never shown.
public struct StoryHandwritingParagraph: Equatable {
    public let text: String
    public let handwriting: Bool
    public init(text: String, handwriting: Bool) { self.text = text; self.handwriting = handwriting }
}
public enum StoryHandwriting {
    public static let marker = "[手写]"
    /// Nil when the paragraph is only the marker (MP drops it).
    public static func paragraph(_ raw: String) -> StoryHandwritingParagraph? {
        guard raw.hasPrefix(marker) else { return .init(text: raw, handwriting: false) }
        var rest = Substring(raw.dropFirst(marker.count))
        if let first = rest.first, first == " " || first == "\u{3000}" { rest = rest.dropFirst() }
        let text = rest.trimmingCharacters(in: .whitespacesAndNewlines)
        return text.isEmpty ? nil : .init(text: text, handwriting: true)
    }
    /// Splits on line breaks, trims each line, drops empty and marker-only paragraphs.
    public static func paragraphs(_ raw: String?) -> [StoryHandwritingParagraph] {
        (raw ?? "").components(separatedBy: .newlines).compactMap { line in
            guard let p = paragraph(line.trimmingCharacters(in: .whitespaces)), !p.text.isEmpty else { return nil }
            return p
        }
    }
}

extension PlayWireValue {
    /// MP `toNum`: a finite number or a numeric string.
    var parityNumber: Double? {
        if let d = double, d.isFinite { return d }
        if let t = text?.trimmingCharacters(in: .whitespacesAndNewlines), !t.isEmpty, let d = Double(t), d.isFinite { return d }
        return nil
    }
    var parityText: String { (text ?? "").trimmingCharacters(in: .whitespacesAndNewlines) }
}

/// MP `utils/walking-sync.js` `parseCorridorBeats`. `/api/play/nodes` sends `corridorBeats` at the root and on `chapters[0]`.
public struct PlayCorridorBeat: Equatable {
    public enum Trigger: String, Equatable { case landmark = "LANDMARK", progress = "PROGRESS", dwell = "DWELL" }
    public let id: String
    public let trigger: Trigger
    public let text: String
    public let fallbackText: String
    public let audioURL: String
    public let speaker: String
    public let bgmCue: String
    public let lat: Double?
    public let lng: Double?
    public let radiusM: Double
    public let bearing: Double?
    public let bearingTolerance: Double
    public let dwellSec: Double
    public let progressMin: Double

    /// Accepts an array or a JSON string of an array; malformed rows are skipped, never a failed route.
    public static func parse(_ raw: PlayWireValue) -> [PlayCorridorBeat] {
        var list = raw.array
        if list == nil, let s = raw.text, let data = s.data(using: .utf8) {
            list = (try? JSONDecoder().decode(PlayWireValue.self, from: data))?.array
        }
        return (list ?? []).enumerated().compactMap { index, b in
            guard b.object != nil else { return nil }
            let first: ([String]) -> String = { keys in keys.lazy.map { b[$0].parityText }.first { !$0.isEmpty } ?? "" }
            let text = first(["text", "subtitle", "content", "line"])
            let fallback = first(["fallbackText", "fallbackSubtitle"])
            let audio = first(["audioUrl", "voice"])
            guard !text.isEmpty || !fallback.isEmpty || !audio.isEmpty else { return nil }
            let positive: (String, Double) -> Double = { key, def in
                if let v = b[key].parityNumber, v > 0 { return v }; return def
            }
            let id = b["id"].parityText.isEmpty ? (b["id"].parityNumber.flatMap { Int(exactly: $0) }.map(String.init) ?? "beat_\(index)") : b["id"].parityText
            return PlayCorridorBeat(
                id: id,
                trigger: Trigger(rawValue: b["triggerType"].parityText.uppercased()) ?? .landmark,
                text: text, fallbackText: fallback, audioURL: audio,
                speaker: b["speaker"].parityText, bgmCue: b["bgmCue"].parityText,
                lat: b["lat"].parityNumber, lng: b["lng"].parityNumber,
                radiusM: positive("radiusM", 35), bearing: b["bearing"].parityNumber,
                bearingTolerance: positive("bearingTolerance", 55), dwellSec: positive("dwellSec", 45),
                progressMin: b["progressMin"].parityNumber ?? 0.5)
        }
    }
}

/// MP `utils/walking-sync.js` `createWalkingSync().update` (driven from `pages/play/index.js:4103` `_onWalkingLocation`):
/// each location fix may fire at most one corridor beat, each beat at most once. LANDMARK fires inside `radiusM` of
/// the beat; PROGRESS once `doneCount / total` reaches `progressMin`; DWELL after `dwellSec` within 12 m. Without a
/// compass heading, the walking direction (from fixes at least 6 m apart) decides whether the left/right wording fits.
public struct PlayWalkingSync {
    public struct Hit: Equatable {
        public let id: String
        public let text: String
        public let speaker: String
        public let audioURL: String
        public let aligned: Bool
    }
    public private(set) var beats: [PlayCorridorBeat]
    public private(set) var fired: Set<String> = []
    private var lastFix: (lat: Double, lng: Double, at: TimeInterval)?
    private var anchor: (lat: Double, lng: Double, at: TimeInterval)?

    public init(beats: [PlayCorridorBeat]) { self.beats = beats }

    /// `now` is in seconds; `heading` below 0 or nil means none.
    public mutating func update(latitude: Double?, longitude: Double?, heading: Double? = nil, progress: Double?,
                                now: TimeInterval) -> Hit? {
        guard !beats.isEmpty else { return nil }
        let lat = latitude.flatMap { $0.isFinite ? $0 : nil }, lng = longitude.flatMap { $0.isFinite ? $0 : nil }
        var heading = heading.flatMap { $0.isFinite && $0 >= 0 ? $0 : nil }
        if heading == nil, let last = lastFix, let lat, let lng, Self.haversine(last.lat, last.lng, lat, lng) >= 6 {
            heading = Self.bearing(last.lat, last.lng, lat, lng)
        }
        if let lat, let lng {
            if anchor.map({ Self.haversine($0.lat, $0.lng, lat, lng) > 12 }) ?? true { anchor = (lat, lng, now) }
            lastFix = (lat, lng, now)
        }
        let dwell = anchor.map { now - $0.at } ?? 0
        for beat in beats where !fired.contains(beat.id) {
            let hit: Bool
            switch beat.trigger {
            case .landmark:
                if let lat, let lng, let bLat = beat.lat, let bLng = beat.lng { hit = Self.haversine(lat, lng, bLat, bLng) <= beat.radiusM }
                else { hit = false }
            case .progress: hit = progress.map { $0 >= beat.progressMin } ?? false
            case .dwell: hit = dwell >= beat.dwellSec
            }
            guard hit else { continue }
            fired.insert(beat.id)
            let line = Self.line(beat, heading: heading)
            guard !line.text.isEmpty || !beat.audioURL.isEmpty else { continue }
            return Hit(id: beat.id, text: line.text, speaker: beat.speaker, audioURL: beat.audioURL, aligned: line.aligned)
        }
        return nil
    }

    /// `resolveBeatLine`: the authored line when the player faces the beat's bearing (or no bearing / heading is known);
    /// otherwise the fallback, else the line without its left/right/ahead phrase.
    static func line(_ beat: PlayCorridorBeat, heading: Double?) -> (text: String, aligned: Bool) {
        let aligned: Bool
        if let heading, let bearing = beat.bearing {
            aligned = angleDiff(heading, bearing) <= (beat.bearingTolerance > 0 ? beat.bearingTolerance : 55)
        } else { aligned = true }
        if aligned { return (beat.text.isEmpty ? beat.fallbackText : beat.text, true) }
        if !beat.fallbackText.isEmpty { return (beat.fallbackText, false) }
        let stripped = beat.text
            .replacingOccurrences(of: "(?:在?你的?)?(?:左手边|右手边|左侧|右侧|左边|右边|左手|右手|正前方|前方|身后|背后)[，,、\\s]*",
                                  with: "", options: .regularExpression)
            .replacingOccurrences(of: "^[，,、\\s]+", with: "", options: .regularExpression)
            .trimmingCharacters(in: .whitespacesAndNewlines)
        return (stripped, false)
    }
    static func haversine(_ lat1: Double, _ lng1: Double, _ lat2: Double, _ lng2: Double) -> Double {
        let rad = Double.pi / 180, dLat = (lat2 - lat1) * rad, dLng = (lng2 - lng1) * rad
        let s1 = sin(dLat / 2), s2 = sin(dLng / 2)
        let h = s1 * s1 + cos(lat1 * rad) * cos(lat2 * rad) * s2 * s2
        return 2 * 6_371_000 * asin(min(1, sqrt(h)))
    }
    static func bearing(_ lat1: Double, _ lng1: Double, _ lat2: Double, _ lng2: Double) -> Double {
        let rad = Double.pi / 180, f1 = lat1 * rad, f2 = lat2 * rad, dl = (lng2 - lng1) * rad
        let y = sin(dl) * cos(f2), x = cos(f1) * sin(f2) - sin(f1) * cos(f2) * cos(dl)
        return (atan2(y, x) * 180 / Double.pi + 360).truncatingRemainder(dividingBy: 360)
    }
    static func angleDiff(_ a: Double, _ b: Double) -> Double {
        abs(((a - b).truncatingRemainder(dividingBy: 360) + 540).truncatingRemainder(dividingBy: 360) - 180)
    }
}

/// MP `pages/playkit/utils/mistake-cooldown.js` `cooldownSecondsFor`: seconds the submit stays locked after a wrong answer.
public enum PlayMistakeCooldown {
    public static let maxSeconds = 30
    public static func seconds(explicit: Double?, difficulty: String?, enabled: Bool? = nil) -> Int {
        if let explicit, explicit.isFinite, explicit >= 0 { return min(maxSeconds, Int(explicit.rounded(.down))) }
        if enabled == false { return 0 }
        let raw = (difficulty ?? "").trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if raw.isEmpty { return enabled == true ? 3 : 0 }
        if ["light", "easy", "1"].contains(raw) || raw.contains("轻松") { return 3 }
        if ["movie", "hardcore", "medium", "hard", "2", "3"].contains(raw) || raw.contains("电影") || raw.contains("深度") { return 8 }
        return enabled == true ? 3 : 0
    }
}
