import Foundation

/// L13 reactive content system (#17). Mirror of the backend `ReactiveVocabulary` client concepts/channels
/// and of the mini-program renderer `pages/play/utils/reactive-line.js`. The server selects every line from
/// its own facts; clients only render it. Judgement concepts (KIT_PASS / KIT_FAIL / HINT_REQUEST) are
/// server-only and are deliberately absent from `clientConcepts`.
public enum ReactiveVocabulary {
    public static let clientConcepts: [String] = ["ARRIVE", "NAV_PROGRESS", "IDLE", "RUN_END", "RETURN_HOME", "SHARE"]
    public static let channels: [String] = ["npc", "companion", "hint", "wrongReply", "finale", "share"]
}

/// Server payload `reactiveLine = {text, speaker?, channel, concept, ruleId, lineId, voice?}`.
/// Additive fields only; unknown keys are ignored. Text is plain server text, never Markdown/HTML.
public struct ReactiveLine: Equatable, Sendable {
    public let text: String
    public let speaker: String?
    public let channel: String
    public let concept: String
    public let ruleID: String
    public let lineID: String
    public let voice: String?

    public init?(wire: PlayWireValue) {
        guard wire.object != nil else { return nil }
        let text = (wire["text"].text ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return nil }
        func optional(_ key: String) -> String? {
            let value = (wire[key].text ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            return value.isEmpty ? nil : value
        }
        self.text = text
        speaker = optional("speaker")
        channel = wire["channel"].text ?? ""
        concept = wire["concept"].text ?? ""
        ruleID = wire["ruleId"].text ?? ""
        lineID = wire["lineId"].text ?? ""
        voice = optional("voice")
    }

    /// Legacy `/api/play/companionLine` only carries `line`; newer servers add `reactiveLine`.
    public static func companion(_ data: PlayWireValue) -> ReactiveLine? {
        if let line = ReactiveLine(wire: data["reactiveLine"]) { return line }
        guard let legacy = data["line"].text else { return nil }
        return ReactiveLine(wire: .object(["text": .string(legacy), "channel": .string("companion")]))
    }

    /// One-line bubble, same text as the mini program: "说话人：台词".
    public var bubbleText: String { speaker.map { "\($0)：\(text)" } ?? text }
}

extension PlayExperienceService {
    /// `GET /api/play/companionLine`: the walking companion's line for the current run.
    func companionLine(scope: PlaySessionScope, token: String) async throws -> ReactiveLine? {
        guard scope.isValid else { throw APIError.invalidRequest }
        return ReactiveLine.companion(try await request("api/play/companionLine", query: scope.fields, capability: .reads, token: token))
    }
    /// `POST /api/play/reactive/line`: the server picks the line from its own facts; it judges and rewards nothing.
    func reactiveLine(scope: PlaySessionScope, concept: String, channel: String, nodeID: Int? = nil, token: String) async throws -> ReactiveLine? {
        guard scope.isValid, ReactiveVocabulary.clientConcepts.contains(concept),
              ReactiveVocabulary.channels.contains(channel), nodeID.map({ $0 > 0 }) ?? true else { throw APIError.invalidRequest }
        var form = scope.fields
        form["concept"] = concept; form["channel"] = channel
        if let nodeID { form["nodeId"] = String(nodeID) }
        return ReactiveLine(wire: try await request("api/play/reactive/line", form: form, capability: .reads, token: token)["reactiveLine"])
    }
}
