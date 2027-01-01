import Foundation

/// Pass only the current hit from CorridorVoiceEngine, after the host's media check.
/// A repeatable beat has a new occurrence on re-entry, even when its beat ID is the same.
public struct StoryWalkingVoice: Equatable, Sendable {
    public static let preference = "chein.play.audio"
    public let occurrence: String, text: String, speaker: String, castId: String
    public let audioUrl: URL?, aiVoice: Bool

    public init(occurrence: String, text: String, speaker: String = "", castId: String = "",
                approvedURL: URL? = nil, aiVoice: Bool = false) {
        self.occurrence = occurrence; self.text = text; self.speaker = speaker; self.castId = castId
        self.audioUrl = approvedURL?.scheme == "https" ? approvedURL : nil
        self.aiVoice = aiVoice
    }

    public var duration: Double { min(15, max(4, Double(text.unicodeScalars.count) * 0.25)) }

    public func playback(audioOn: Bool, foreground: Bool) -> URL? {
        audioOn && foreground ? audioUrl : nil
    }

    public func name(in people: [StoryToolsPerson]) -> String {
        people.first { !$0.id.isEmpty && $0.id == castId }?.name ?? speaker
    }
}
