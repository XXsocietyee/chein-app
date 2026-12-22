import Foundation

/// r17-L10 #15 scripted cast moments (owner decision D7 = B): Cast is the single source of who speaks;
/// message strip and call card live outside the story text and never imitate the system call UI.
/// Reactions use server facts only: node coordinates/completion (`/nodes`), `answerWrong` replies,
/// station `trustChanged` replies. Same rules as `pages/play/utils/cast-moments.js`.
public enum CastMomentEvent: String, CaseIterable, Sendable { case near, dwell, wrong1, wrong2, trust, offroute }

public enum CastMomentLook: String, CaseIterable, Sendable {
    case stardust, paper, survival, cyber
    public init(style: String?) { self = CastMomentLook(rawValue: (style ?? "").lowercased()) ?? .stardust }
}

public struct CastMomentReactionState: Sendable {
    public var seen: Set<String> = []
    public var dwellSince: TimeInterval?
    public var dwellNode = ""
    public var offrouteAt: TimeInterval?
    public init() { }
}

public enum CastMomentRules {
    public static let nearMeters: Double = 150, dwellMeters: Double = 50, dwellSeconds: TimeInterval = 90
    public static let offRouteMeters: Double = 200, offRouteCooldown: TimeInterval = 300, globalGap: TimeInterval = 60

    public static func wrongEvent(count: Int) -> CastMomentEvent? { count == 1 ? .wrong1 : (count == 2 ? .wrong2 : nil) }

    /// Distance from a point to the segment a→b in metres (local equirectangular projection).
    public static func distanceToSegment(lat: Double, lng: Double, from a: (lat: Double, lng: Double), to b: (lat: Double, lng: Double)) -> Double {
        let k = 111_320.0, c = cos(lat * Double.pi / 180)
        let ax = (a.lng - lng) * k * c, ay = (a.lat - lat) * k, bx = (b.lng - lng) * k * c, by = (b.lat - lat) * k
        let dx = bx - ax, dy = by - ay, len = dx * dx + dy * dy
        let t = len > 0 ? max(0, min(1, -(ax * dx + ay * dy) / len)) : 0
        return hypot(ax + t * dx, ay + t * dy)
    }

    public struct Target: Sendable {
        public let id: String, latitude: Double, longitude: Double, done: Bool
        public init(id: String, latitude: Double, longitude: Double, done: Bool) { self.id = id; self.latitude = latitude; self.longitude = longitude; self.done = done }
    }

    public static func reaction(_ state: inout CastMomentReactionState, latitude: Double, longitude: Double,
                                target: Target, from: (lat: Double, lng: Double)?, now: TimeInterval) -> CastMomentEvent? {
        guard !target.done else { return nil }
        let d = CorridorVoiceEngine.haversine(latitude, longitude, target.latitude, target.longitude)
        if d <= dwellMeters {
            if state.dwellSince == nil || state.dwellNode != target.id { state.dwellSince = now; state.dwellNode = target.id }
            if now - (state.dwellSince ?? now) >= dwellSeconds, state.seen.insert("dwell:" + target.id).inserted { return .dwell }
            return nil
        }
        state.dwellSince = nil
        if d <= nearMeters, state.seen.insert("near:" + target.id).inserted { return .near }
        if let from, distanceToSegment(lat: latitude, lng: longitude, from: from, to: (target.latitude, target.longitude)) > offRouteMeters,
           state.offrouteAt.map({ now - $0 >= offRouteCooldown }) ?? true {
            state.offrouteAt = now; return .offroute
        }
        return nil
    }
}

/// `/api/play/companionLine` reply. Old servers send only `{slot, line}`.
public struct CompanionLine: Equatable, Sendable {
    public let slot: String, line: String, castID: String, speaker: String, audioURL: String, asCall: Bool, ai: Bool
    public init?(_ raw: PlayWireValue) {
        let text = (raw["line"].text ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return nil }
        line = text; slot = raw["slot"].text ?? ""; castID = raw["castId"].text ?? ""; speaker = raw["speaker"].text ?? ""
        let audio = raw["audioUrl"].text ?? ""; audioURL = audio.hasPrefix("https://") ? audio : ""
        asCall = raw["as"].text == "call"; ai = raw["ai"].bool == true
    }
}

public struct CastMoment: Equatable, Sendable {
    public enum Kind: String, Sendable { case message, call }
    public let kind: Kind, look: CastMomentLook, castID: String, name: String, initial: String
    public let colorHex: String, avatarURL: String?, text: String, audioURL: String, ai: Bool
    /// Cast config wins for name/colour/avatar; a deleted cast member keeps the line without a face.
    public init(line: CompanionLine, cast: [CastMember], look: CastMomentLook) {
        let member = cast.first { $0.id == line.castID }
        kind = line.asCall && !line.audioURL.isEmpty ? .call : .message
        self.look = look; castID = member?.id ?? ""; name = member?.name ?? line.speaker
        initial = name.first.map { String($0) } ?? ""; colorHex = member?.color ?? "#8E8E93"; avatarURL = member?.avatarURL
        text = line.line; audioURL = line.audioURL; ai = line.ai
    }
}
