import Foundation

enum StudioField {
    static let keys = ["site", "director", "sound", "beacon", "dial", "walk", "filter", "tape", "clip", "duet"]
}

extension StudioStory {
    private struct Document: Codable {
        let format: String
        let story: StudioStory
    }
    enum FileError: Error { case invalid }
    static let fileLimit = 512 * 1024
    static let documentFormat = "chein.studio/1"
    private var format: String { hasEcho ? "chein.studio/2" : Self.documentFormat }

    /// Only authored data crosses this boundary. Never import runtime state or a server grant.
    static func decodeDocument(_ data: Data) throws -> StudioStory {
        try decodeDocument(data, forLocalRepair: false)
    }

    private static func decodeDocument(_ data: Data, forLocalRepair: Bool) throws -> StudioStory {
        // Parse before Codable so duplicate keys and an explicit null echo cannot collapse
        // into a valid-looking optional. All other keys are required by the decoder.
        let sceneKeys = Set(["id", "game", "prompt", "items", "payoff", "route", "hint", "clueA", "clueB"].map { Data($0.utf8) })
        let echoKeys = Set(["source", "first", "second"].map { Data($0.utf8) })
        let echoKey = Data("echo".utf8)
        guard data.count <= fileLimit, let text = String(data: data, encoding: .utf8),
              case let .object(root) = try ContentDraftJSON.parse(text), root.count == 2,
              case let .object(body) = root[Data("story".utf8)], body.count == 3,
              case let .array(nodes) = body[Data("scenes".utf8)], (1...128).contains(nodes.count),
              nodes.allSatisfy({ node in
                  guard case let .object(fields) = node else { return false }
                  guard let value = fields[echoKey] else { return Set(fields.keys) == sceneKeys }
                  guard case let .object(echo) = value, Set(echo.keys) == echoKeys else { return false }
                  return Set(fields.keys).subtracting([echoKey]) == sceneKeys
              }) else { throw FileError.invalid }
        let doc = try JSONDecoder().decode(Document.self, from: data)
        guard doc.format == doc.story.format, doc.story.portable, doc.story.storedIssue == nil,
              forLocalRepair || doc.story.kitPromptIssue == nil else { throw FileError.invalid }
        return doc.story
    }

    private var portable: Bool {
        let values = [title] + scenes.flatMap { [$0.prompt, $0.items, $0.payoff, $0.hint, $0.clueA, $0.clueB] }
        return title.unicodeScalars.count <= 96 && scenes.count <= 128 && values.allSatisfy {
            $0.unicodeScalars.count <= 4096 && !$0.contains("://") && !$0.utf8.contains(0)
        }
    }

    func encodedFile() throws -> Data {
        guard portable, issue == nil else { throw FileError.invalid }
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
        let bytes = try encoder.encode(Document(format: format, story: self))
        guard bytes.count <= Self.fileLimit else { throw FileError.invalid }
        return bytes
    }

    static func readFile(_ url: URL) throws -> StudioStory {
        guard url.isFileURL, url.pathExtension.lowercased() == "json" else { throw FileError.invalid }
        let attrs = try url.resourceValues(forKeys: [.fileSizeKey, .isRegularFileKey, .isSymbolicLinkKey])
        guard attrs.isRegularFile == true, attrs.isSymbolicLink != true,
              let size = attrs.fileSize, (1...fileLimit).contains(size) else { throw FileError.invalid }
        let file = try FileHandle(forReadingFrom: url)
        defer { try? file.close() }
        guard let bytes = try file.read(upToCount: fileLimit + 1), bytes.count == size else { throw FileError.invalid }
        // A legacy export may contain a kit prompt the player cannot display.
        var value = try decodeDocument(bytes, forLocalRepair: true)
        value.reidentify()
        return value
    }

    static let examples: [StudioStory] = {
        let urls = Bundle.main.urls(forResourcesWithExtension: "json", subdirectory: "StudioStories") ?? []
        return urls.sorted { $0.lastPathComponent < $1.lastPathComponent }.compactMap { try? readFile($0) }
    }()
}
