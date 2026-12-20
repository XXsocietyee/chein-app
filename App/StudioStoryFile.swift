import Foundation

enum StudioField {
    static let keys = ["site", "director", "sound", "beacon", "dial", "walk", "filter", "tape", "duet"]
}

extension StudioStory {
    private struct Document: Codable {
        let format: String
        let story: StudioStory
    }
    enum FileError: Error { case invalid }
    static let fileLimit = 512 * 1024
    static let documentFormat = "chein.studio/1"

    /// Only authored data crosses this boundary. Never import runtime state or a server grant.
    static func decodeDocument(_ data: Data) throws -> StudioStory {
        guard data.count <= fileLimit, let text = String(data: data, encoding: .utf8),
              case let .object(root) = try ContentDraftJSON.parse(text), root.count == 2,
              case let .object(body) = root[Data("story".utf8)], body.count == 3,
              case let .array(nodes) = body[Data("scenes".utf8)], (1...128).contains(nodes.count),
              nodes.allSatisfy({ node in
                  guard case let .object(fields) = node else { return false }
                  return fields.count == 9
              }) else { throw FileError.invalid }
        let doc = try JSONDecoder().decode(Document.self, from: data)
        guard doc.format == documentFormat, doc.story.issue == nil, doc.story.portable else { throw FileError.invalid }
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
        let bytes = try encoder.encode(Document(format: Self.documentFormat, story: self))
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
        var value = try decodeDocument(bytes)
        for i in value.scenes.indices { value.scenes[i].id = UUID() }
        return value
    }

    static let examples: [StudioStory] = {
        let urls = Bundle.main.urls(forResourcesWithExtension: "json", subdirectory: "StudioStories") ?? []
        return urls.sorted { $0.lastPathComponent < $1.lastPathComponent }.compactMap { try? readFile($0) }
    }()
}
