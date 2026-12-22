import Foundation

// sys-spotlight (ui-1, 12-22): which public themes go into iPhone search, and what changes in the index.
// Pure values only: no CoreSpotlight, no network, no account. `App/TopicSpotlightIndexer.swift` applies the result.
//
// Privacy: the list a signed-in member reads also carries themes a club shows only to its members. Such a theme is
// never indexed: a row goes in only when it has no club, or the server marks it `clubMemberOnly == 0`. A club theme
// without that mark stays out (never guessed). So the index holds only what any visitor may see (title, city, one
// short line, cover URL), the same for every account and for guests; nothing about the member (likes, tickets,
// teams, walks, messages) is read. A theme read but left out is removed from the index at once.

/// One theme as it appears in iPhone search. The theme id is the only identifier.
public struct TopicSpotlightRecord: Codable, Equatable, Hashable, Sendable, Identifiable {
    public let id: Int
    public let title: String
    public let city: String?
    public let line: String?
    public let coverURL: String?

    public init(id: Int, title: String, city: String? = nil, line: String? = nil, coverURL: String? = nil) {
        self.id = id
        self.title = title
        self.city = city
        self.line = line
        self.coverURL = coverURL
    }
}

/// One list page split into what goes in and every theme id the page held (also the ones left out).
public struct TopicSpotlightPage: Equatable, Sendable {
    public let records: [TopicSpotlightRecord]
    public let readIDs: Set<Int>

    public init(records: [TopicSpotlightRecord], readIDs: Set<Int> = []) {
        self.records = records
        self.readIDs = readIDs.union(records.map(\.id))
    }
}

/// The themes read from the list since its last first page. `complete` is true once the server said there is
/// no further page, so a theme that is not in `records` is really gone from the list. `readIDs` holds every theme
/// id read in this pass, including the ones left out, so a theme now left out is removed at once.
public struct TopicSpotlightPass: Equatable, Sendable {
    public private(set) var records: [TopicSpotlightRecord] = []
    public private(set) var readIDs: Set<Int> = []
    public private(set) var complete = false
    public private(set) var started = false
    private var nextPage = 1

    public init() {}

    /// A list page as the app read it. Page 1 starts a new pass; a page out of order is ignored.
    public mutating func accept(page: Int, records rows: [TopicSpotlightRecord], hasMore: Bool) {
        accept(page: page, TopicSpotlightPage(records: rows), hasMore: hasMore)
    }

    public mutating func accept(page: Int, _ read: TopicSpotlightPage, hasMore: Bool) {
        if page == 1 {
            records = []
            readIDs = []
            complete = false
            started = true
            nextPage = 1
        }
        guard started, page == nextPage else { return }
        var seen = Set(records.map(\.id))
        records += read.records.filter { !readIDs.contains($0.id) && seen.insert($0.id).inserted }
        readIDs.formUnion(read.readIDs)
        complete = !hasMore
        nextPage = page + 1
    }
}

/// What the index holds after the last applied change (saved by the indexer, read back on the next change).
public struct TopicSpotlightState: Codable, Equatable, Sendable {
    public let language: String
    public let digest: String
    public let records: [TopicSpotlightRecord]

    public init(language: String, records: [TopicSpotlightRecord]) {
        self.language = language
        self.records = records
        self.digest = TopicSpotlightPlan.digest(records, language: language)
    }
}

/// The work for the system index: write `upsert`, delete `remove` (theme ids), then save `state`.
public struct TopicSpotlightChange: Equatable, Sendable {
    public let upsert: [TopicSpotlightRecord]
    public let remove: [Int]
    /// Nil when the whole index is removed (feature switched off).
    public let state: TopicSpotlightState?
}

public enum TopicSpotlightPlan {
    /// Domain of every theme item, so the whole set can be removed at once.
    public static let domain = "topic"
    /// Longest short line, in characters.
    public static let lineLimit = 80
    /// Items written to the index per call.
    public static let batchSize = 50

    // MARK: identity

    /// The item identifier, built from the theme id alone.
    public static func identifier(_ themeID: Int) -> String { "topic-\(themeID)" }

    /// The theme id back from an item identifier; nil for anything else.
    public static func themeID(_ identifier: String) -> Int? {
        guard identifier.hasPrefix("topic-"), let id = Int(identifier.dropFirst("topic-".count)), id > 0,
              identifier == Self.identifier(id) else { return nil }
        return id
    }

    // MARK: filter

    /// True when any visitor may see the theme: no club, or the server marks it not members-only (`0`).
    /// A club theme without the mark is treated as members-only.
    public static func isPublic(_ row: TopicSummary) -> Bool {
        row.clubID == nil || row.clubMemberOnly == 0
    }

    /// The record for one list row, nil when the row is not public, has no id or has no title.
    public static func record(_ row: TopicSummary) -> TopicSpotlightRecord? {
        guard row.id > 0, isPublic(row), let title = present(row.name) else { return nil }
        let city = present(row.feedFacts.cityName) ?? present(row.feedFacts.city)
        let line = shortLine(row.introduction) ?? shortLine(row.feedFacts.subtitle)
        return TopicSpotlightRecord(id: row.id, title: title, city: city, line: line, coverURL: webURL(row.imageURL))
    }

    /// Records for one page, in list order, each theme once. `hidden` holds the themes the app does not show
    /// (nothing passes any yet: the app has no such rule today).
    public static func records(_ rows: [TopicSummary], hidden: Set<Int> = []) -> [TopicSpotlightRecord] {
        page(rows, hidden: hidden).records
    }

    /// One page: the records that go in, and every theme id read (left-out ones included, so they are removed).
    public static func page(_ rows: [TopicSummary], hidden: Set<Int> = []) -> TopicSpotlightPage {
        var seen = Set<Int>()
        var read = Set<Int>()
        var records: [TopicSpotlightRecord] = []
        for row in rows where row.id > 0 {
            read.insert(row.id)
            // The first row for an id decides; a repeated row cannot bring back a theme left out.
            guard seen.insert(row.id).inserted, !hidden.contains(row.id), let record = record(row) else { continue }
            records.append(record)
        }
        return TopicSpotlightPage(records: records, readIDs: read)
    }

    // MARK: digest

    /// Stable fingerprint of what the index should hold (order of the list does not matter; language does).
    public static func digest(_ records: [TopicSpotlightRecord], language: String) -> String {
        var text = "v1\u{1e}" + language + "\u{1e}"
        for record in records.sorted(by: { $0.id < $1.id }) {
            let fields = [String(record.id), record.title, record.city ?? "", record.line ?? "", record.coverURL ?? ""]
            text += fields.joined(separator: "\u{1f}") + "\u{1e}"
        }
        var hash: UInt64 = 0xcbf2_9ce4_8422_2325
        for byte in text.utf8 {
            hash ^= UInt64(byte)
            hash = hash &* 0x0000_0100_0000_01b3
        }
        let hex = String(hash, radix: 16)
        return String(repeating: "0", count: max(0, 16 - hex.count)) + hex
    }

    // MARK: add / remove

    /// The change after a list read, nil when the index already matches (same digest, nothing to remove).
    /// While the pass is not complete, indexed themes that were not read yet stay: they may be on a later page.
    /// A theme read in this pass but left out (members-only, hidden) is removed at once.
    public static func change(from old: TopicSpotlightState?, pass: TopicSpotlightPass,
                              language: String) -> TopicSpotlightChange? {
        guard pass.started else { return nil }
        let oldRecords = old?.records ?? []
        var next = pass.records
        if !pass.complete {
            next += oldRecords.filter { !pass.readIDs.contains($0.id) }
        }
        let state = TopicSpotlightState(language: language, records: next)
        let keep = Set(next.map(\.id))
        let remove = oldRecords.map(\.id).filter { !keep.contains($0) }
        if let old, old.digest == state.digest, old.language == language, remove.isEmpty { return nil }
        let upsert: [TopicSpotlightRecord]
        if old?.language != language {
            upsert = next
        } else {
            let before = Dictionary(oldRecords.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
            upsert = next.filter { before[$0.id] != $0 }
        }
        return TopicSpotlightChange(upsert: upsert, remove: remove, state: state)
    }

    /// The same themes written again for a new language; nil when nothing is indexed or the language is the same.
    public static func rebuild(_ old: TopicSpotlightState?, language: String) -> TopicSpotlightChange? {
        guard let old, old.language != language, !old.records.isEmpty else { return nil }
        return TopicSpotlightChange(upsert: old.records, remove: [],
                                    state: TopicSpotlightState(language: language, records: old.records))
    }

    /// Everything out of the index (feature switched off).
    public static func removal(_ old: TopicSpotlightState?) -> TopicSpotlightChange {
        TopicSpotlightChange(upsert: [], remove: old?.records.map(\.id) ?? [], state: nil)
    }

    // MARK: text

    /// The word added as a search keyword next to the city, in the app language (`en…` English, else Chinese).
    public static func kindWord(language: String) -> String {
        language.hasPrefix("en") ? "Theme" : "主题"
    }

    /// The text under the title: city and the short line, whichever exist.
    public static func description(_ record: TopicSpotlightRecord) -> String? {
        let parts = [record.city, record.line].compactMap { $0 }
        return parts.isEmpty ? nil : parts.joined(separator: " · ")
    }

    static func present(_ raw: String?) -> String? {
        guard let trimmed = raw?.trimmingCharacters(in: .whitespacesAndNewlines), !trimmed.isEmpty else { return nil }
        return trimmed
    }

    /// First non-empty line, inner whitespace collapsed, at most `lineLimit` characters (ending in …).
    static func shortLine(_ raw: String?) -> String? {
        guard let raw else { return nil }
        guard let first = raw.split(whereSeparator: \.isNewline)
            .map({ $0.split(whereSeparator: \.isWhitespace).joined(separator: " ") })
            .first(where: { !$0.isEmpty }) else { return nil }
        guard first.count > lineLimit else { return first }
        return String(first.prefix(lineLimit - 1)) + "…"
    }

    static func webURL(_ raw: String?) -> String? {
        guard let text = present(raw), let url = URL(string: text),
              let scheme = url.scheme?.lowercased(), scheme == "https" || scheme == "http", url.host != nil else { return nil }
        return text
    }
}
