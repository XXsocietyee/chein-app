import Foundation

/// r17-L10 #15 scripted cast moments (owner decision D7 = B): Cast is the single source of who speaks;
/// message strip and call card live outside the story text and never imitate the system call UI.
/// Lines come from one place only: L13's reactive content system (`journeyStory.reactive{}`). The client reports
/// non-judgement triggers (`POST /api/play/reactive/line`, channel `npc`); wrong answers only show the
/// `reactiveLine` the server already picked in the judgement reply. Same rules as `pages/play/utils/cast-moments.js`.
public enum CastMomentEvent: String, CaseIterable, Sendable {
    case near, dwell
    /// L13 client concept (`ReactiveVocabulary.CLIENT_CONCEPTS`).
    public var concept: String { self == .near ? "ARRIVE" : "IDLE" }
}

public enum CastMomentLook: String, CaseIterable, Sendable {
    case stardust, paper, survival, cyber
    public init(style: String?) { self = CastMomentLook(rawValue: (style ?? "").lowercased()) ?? .stardust }
}

public struct CastMomentReactionState: Sendable {
    public var seen: Set<String> = []
    public var dwellSince: TimeInterval?
    public var dwellNode = ""
    public init() { }
}

public enum CastMomentRules {
    public static let nearMeters: Double = 150, dwellMeters: Double = 50, dwellSeconds: TimeInterval = 90
    public static let globalGap: TimeInterval = 60

    public struct Target: Sendable {
        public let id: String, latitude: Double, longitude: Double, done: Bool
        public init(id: String, latitude: Double, longitude: Double, done: Bool) { self.id = id; self.latitude = latitude; self.longitude = longitude; self.done = done }
    }

    public static func reaction(_ state: inout CastMomentReactionState, latitude: Double, longitude: Double,
                                target: Target, now: TimeInterval) -> CastMomentEvent? {
        guard !target.done else { return nil }
        let d = CorridorVoiceEngine.haversine(latitude, longitude, target.latitude, target.longitude)
        if d <= dwellMeters {
            if state.dwellSince == nil || state.dwellNode != target.id { state.dwellSince = now; state.dwellNode = target.id }
            if now - (state.dwellSince ?? now) >= dwellSeconds, state.seen.insert("dwell:" + target.id).inserted { return .dwell }
            return nil
        }
        state.dwellSince = nil
        if d <= nearMeters, state.seen.insert("near:" + target.id).inserted { return .near }
        return nil
    }
}

/// L13 `reactiveLine` (`{text, speaker, lineId, voice, ...}`); tolerant of `castId` / `audioUrl` / `as` / `ai` extras.
public struct CastMomentLine: Equatable, Sendable {
    public let line: String, castID: String, speaker: String, lineID: String, audioURL: String, asCall: Bool, ai: Bool
    public init?(_ raw: PlayWireValue) {
        let text = (raw["text"].text ?? raw["line"].text ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return nil }
        line = text; castID = raw["castId"].text ?? ""; lineID = raw["lineId"].text ?? ""
        speaker = (raw["speaker"].text ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        let audio = raw["audioUrl"].text ?? ""; audioURL = audio.hasPrefix("https://") ? audio : ""
        asCall = raw["as"].text == "call"; ai = raw["ai"].bool == true
    }
}

public struct CastMoment: Equatable, Sendable {
    public enum Kind: String, Sendable { case message, call }
    public let kind: Kind, look: CastMomentLook, castID: String, name: String, initial: String
    public let colorHex: String, avatarURL: String?, text: String, audioURL: String, ai: Bool
    /// Cast config wins for name/colour/avatar (matched by id, else by the reactive speaker name); unknown speakers keep the line without a face.
    public init(line: CastMomentLine, cast: [CastMember], look: CastMomentLook) {
        let member = cast.first { !line.castID.isEmpty && $0.id == line.castID } ?? cast.first { !line.speaker.isEmpty && $0.name == line.speaker }
        kind = line.asCall && !line.audioURL.isEmpty ? .call : .message
        self.look = look; castID = member?.id ?? ""; name = member?.name ?? line.speaker
        initial = name.first.map { String($0) } ?? ""; colorHex = member?.color ?? "#8E8E93"; avatarURL = member?.avatarURL
        text = line.line; audioURL = line.audioURL; ai = line.ai
    }
}
