import Foundation
import SRCore

/// The gallery layout is authored, not inferred from the number of pictures.
public struct StoryAlbum: Equatable, Sendable {
    public struct Photo: Equatable, Sendable {
        public let url: URL, line: String
    }

    public let isGrid: Bool, title: String, altText: String, images: [Photo]
    public var slots: Range<Int> { 0..<(isGrid ? images.count : max(4, images.count)) }

    public init?(photos: [(URL, String)]) {
        guard !photos.isEmpty else { return nil }
        images = photos.map { Photo(url: $0.0, line: $0.1) }
        isGrid = true
        title = ""
        altText = ""
    }

    public init?(block: JSONValue, resolve: (String) -> URL?, substitute: (String) -> String = { $0 }) {
        guard case .object(let fields) = block, case .string(let type) = fields["type"],
              case .array(let entries) = fields["images"] else { return nil }
        let grid = type == "gallery" && fields["layout"] == .number(9)
        guard grid || type == "dream" else { return nil }
        func text(_ value: JSONValue?) -> String {
            if case .string(let s) = value { return s.trimmingCharacters(in: .whitespacesAndNewlines) }
            return ""
        }
        var photos: [Photo] = []
        for entry in entries {
            guard case .object(let row) = entry else { continue }
            let path = text(row["url"])
            guard !path.isEmpty, let url = resolve(path) else { continue }
            photos.append(Photo(url: url, line: grid ? "" : substitute(text(row["line"]))))
            if grid && photos.count == 9 { break }
        }
        guard !photos.isEmpty else { return nil }
        images = photos
        isGrid = grid
        title = text(fields["title"])
        altText = text(fields["altText"])
    }

    public func page(for slot: Int) -> Int? {
        guard slots.contains(slot) else { return nil }
        return slot % images.count
    }
}
