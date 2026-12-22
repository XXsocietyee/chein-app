import Foundation

/// The story draft that studio2-editor, studio2-place and studio2-test share.
/// The three pages are built on separate branches: this file must stay byte-identical on all of them.
public struct Studio2Draft: Codable, Equatable, Sendable, Identifiable {
    public var id: String
    public var title: String
    public var chapters: [Studio2Chapter]
    public var updatedAt: Date

    public init(id: String = UUID().uuidString, title: String = "", chapters: [Studio2Chapter] = [], updatedAt: Date = Date()) {
        self.id = id
        self.title = title
        self.chapters = chapters
        self.updatedAt = updatedAt
    }
}

public struct Studio2Chapter: Codable, Equatable, Sendable, Identifiable {
    public var id: String
    public var title: String
    public var place: Studio2Place?
    public var blocks: [Studio2Block]

    public init(id: String = UUID().uuidString, title: String = "", place: Studio2Place? = nil, blocks: [Studio2Block] = []) {
        self.id = id
        self.title = title
        self.place = place
        self.blocks = blocks
    }
}

public struct Studio2Place: Codable, Equatable, Sendable {
    /// Metres the player may be from the point and still count as arrived.
    public static let radiusRange = 20...200

    public var name: String
    public var address: String
    /// GCJ-02, the system the mini-program and the server use in mainland China.
    public var latitude: Double
    public var longitude: Double
    public var radius: Int

    public init(name: String, address: String = "", latitude: Double, longitude: Double, radius: Int = 50) {
        self.name = name
        self.address = address
        self.latitude = latitude
        self.longitude = longitude
        self.radius = min(max(radius, Self.radiusRange.lowerBound), Self.radiusRange.upperBound)
    }
}

/// One line or block of a chapter, in reading order.
public enum Studio2Block: Codable, Equatable, Sendable {
    case text(Studio2Paragraph)
    /// The story continues only after the player reaches the chapter's place.
    case placeGate
    /// Read only (older drafts); new chapters use `.game`.
    case puzzle(Studio2Puzzle)
    case fork([Studio2Choice])
    case dialogue(speaker: String, line: String)
    case clue(title: String, body: String)
    /// File name inside the draft's own media folder.
    case image(file: String, caption: String)
    /// A gameplay template the chapter uses. Templates are made in the games section; a story only refers to one.
    case game(Studio2GameRef)
}

/// A chapter's reference to a gameplay template, with what its card shows. The template itself is never edited
/// inside a story.
public struct Studio2GameRef: Codable, Equatable, Hashable, Sendable {
    public enum Status: String, Codable, Sendable, CaseIterable {
        /// Approved and usable.
        case ready
        /// Saved by its author, not sent for review yet (草稿).
        case draft
        /// Sent for review (审核中).
        case review
    }

    /// The server's template id.
    public var templateID: Int
    public var title: String
    /// Picture URL, nil when the template has none.
    public var cover: String?
    /// `2–4 人` as the server gives it, nil when unknown.
    public var players: String?
    /// Typical length, nil when unknown.
    public var minutes: Int?
    public var status: Status

    public init(templateID: Int, title: String, cover: String? = nil, players: String? = nil, minutes: Int? = nil, status: Status = .ready) {
        self.templateID = templateID
        self.title = title
        self.cover = cover
        self.players = players
        self.minutes = minutes
        self.status = status
    }
}

public struct Studio2Paragraph: Codable, Equatable, Sendable {
    public enum Style: String, Codable, Sendable, CaseIterable {
        case heading, subheading, body, narration, letter
    }

    public var style: Style
    public var runs: [Studio2Run]

    public init(style: Style = .body, runs: [Studio2Run] = []) {
        self.style = style
        self.runs = runs
    }
}

public struct Studio2Run: Codable, Equatable, Sendable {
    public var text: String
    public var bold = false
    public var italic = false
    public var underline = false
    public var strikethrough = false
    /// The black place chip inside a sentence; it opens studio2-place for this chapter.
    public var isPlace = false

    public init(_ text: String) {
        self.text = text
    }
}

/// Read only: drafts saved before 22 Dec may still hold a puzzle. Nothing writes one any more (a story picks a
/// gameplay template instead, `Studio2Block.game`).
public struct Studio2Puzzle: Codable, Equatable, Sendable {
    public enum Kind: String, Codable, Sendable, CaseIterable {
        case text, choice, photo, scan
    }

    public var kind: Kind
    public var question: String
    /// Every accepted answer.
    public var answers: [String]
    /// Shown for `.choice` only.
    public var options: [String]
    public var hints: [String]

    public init(kind: Kind = .text, question: String = "", answers: [String] = [], options: [String] = [], hints: [String] = []) {
        self.kind = kind
        self.question = question
        self.answers = answers
        self.options = options
        self.hints = hints
    }
}

public struct Studio2Choice: Codable, Equatable, Sendable {
    public var label: String
    public var chapterID: String?

    public init(label: String = "", chapterID: String? = nil) {
        self.label = label
        self.chapterID = chapterID
    }
}

/// Drafts on this device, one folder per account so a second person signing in never sees them.
public struct Studio2DraftStore: Sendable {
    public enum Failure: Error, Equatable {
        case invalidIdentifier
    }

    private let folder: URL

    public init(accountID: String, root: URL? = nil) throws {
        let base = try root ?? FileManager.default.url(for: .applicationSupportDirectory, in: .userDomainMask, appropriateFor: nil, create: true)
        folder = base.appendingPathComponent("Studio2Drafts", isDirectory: true)
            .appendingPathComponent(try Self.checked(accountID), isDirectory: true)
    }

    /// Nil when there is no such draft; throws when the file is there but cannot be read.
    public func load(_ id: String) throws -> Studio2Draft? {
        let url = try file(id)
        guard FileManager.default.fileExists(atPath: url.path) else { return nil }
        return try JSONDecoder().decode(Studio2Draft.self, from: Data(contentsOf: url))
    }

    public func save(_ draft: Studio2Draft) throws {
        let url = try file(draft.id)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        var stamped = draft
        stamped.updatedAt = Date()
        try JSONEncoder().encode(stamped).write(to: url, options: .atomic)
    }

    public func delete(_ id: String) throws {
        let url = try file(id)
        guard FileManager.default.fileExists(atPath: url.path) else { return }
        try FileManager.default.removeItem(at: url)
    }

    private func file(_ id: String) throws -> URL {
        folder.appendingPathComponent(try Self.checked(id)).appendingPathExtension("json")
    }

    /// Identifiers become file names, so only plain characters are allowed.
    private static func checked(_ id: String) throws -> String {
        let plain = id.unicodeScalars.allSatisfy { $0.isASCII && (CharacterSet.alphanumerics.contains($0) || $0 == "-" || $0 == "_") }
        guard !id.isEmpty, plain else { throw Failure.invalidIdentifier }
        return id
    }
}
