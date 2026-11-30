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
