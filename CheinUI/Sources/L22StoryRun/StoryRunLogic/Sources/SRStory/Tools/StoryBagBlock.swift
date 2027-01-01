import Foundation
import SRCore

/// Only call for a block the chapter reader has already made available.
/// The host supplies its existing media resolver and story-variable expansion.
public enum StoryBagBlock: Equatable, Sendable {
    case line(StoryBagLine)
    case album(StoryAlbum)

    public init?(block: JSONValue, chapterId: String, chapterName: String, precedingLine: String,
                 readOnly: Bool, carol: Bool, resolve: (String) -> URL?, substitute: (String) -> String) {
        guard !carol, case .object(let fields) = block else { return nil }
        if let album = StoryAlbum(block: block, resolve: resolve, substitute: substitute) {
            self = .album(album)
            return
        }
        guard !readOnly, fields["type"] == .string("line"), case .string(let speaker) = fields["speaker"],
              case .string(let content) = fields["content"] else { return nil }
        var key = "", replies: [String] = []
        if case .string(let raw) = fields["key"] { key = raw }
        if case .array(let options) = fields["replies"] {
            var distinct: [JSONValue] = []
            for value in options where !distinct.contains(value) {
                distinct.append(value)
                if case .string(let text) = value { replies.append(substitute(text)) }
                if distinct.count == 3 { break }
            }
        }
        guard let line = StoryBagLine(key: key, chapterId: chapterId, chapterName: chapterName,
                                      speaker: speaker, content: substitute(content),
                                      precedingLine: precedingLine, replies: replies) else { return nil }
        self = .line(line)
    }
}

extension StoryToolsPerson {
    /// Player-side castConfig may be either the JSON column or its decoded object.
    public static func roster(from raw: JSONValue, resolve: (String) -> URL?) -> [Self] {
        let config: JSONValue
        if case .string(let json) = raw {
            guard let value = try? JSONDecoder().decode(JSONValue.self, from: Data(json.utf8)) else { return [] }
            config = value
        } else { config = raw }
        guard case .object(let root) = config, root["enabled"] == .bool(true),
              case .array(let members) = root["cast"] else { return [] }

        func text(_ value: JSONValue?) -> String? {
            guard case .string(let raw) = value else { return nil }
            return StoryClueRow.clean(raw)
        }
        var result: [Self] = []
        for member in members {
            guard case .object(let row) = member, let id = text(row["id"]), let name = text(row["name"]),
                  !result.contains(where: { $0.id == id }) else { continue }
            var clues: [Clue] = []
            if case .array(let entries) = row["clues"] {
                for entry in entries {
                    guard case .object(let clue) = entry else { continue }
                    var chapter: String?
                    switch clue["chapterId"] {
                    case .number(let value): chapter = Int(exactly: value).map(String.init)
                        if chapter == nil { continue }
                    case .string(let value): chapter = value
                    case nil, .null: break
                    default: continue
                    }
                    clues.append(Clue(text: text(clue["text"]) ?? "", chapterId: chapter))
                    if clues.count == 6 { break }
                }
            }
            let avatar = text(row["avatarUrl"]).flatMap { $0.hasPrefix("media-asset:") ? nil : resolve($0) }
            let redacted: Bool
            if case .number = row["lockedCount"] { redacted = true } else { redacted = false }
            result.append(Self(id: id, name: name, role: text(row["identity"]), avatarURL: avatar,
                               gender: text(row["gender"]), clues: clues, redacted: redacted))
            if result.count == 6 { break }
        }
        return result
    }
}
