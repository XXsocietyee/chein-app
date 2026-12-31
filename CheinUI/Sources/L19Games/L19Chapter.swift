import CheinDesign
import Foundation
import SRStory

// ui-1 play-chapter (design/ui1-1222 `ui1-play/index.html`, phone A2): the chapter page of a live run.
// Everything comes from the server's `PlayChapter` (/api/play/nodes `chapters`): name, description, the first picture of
// `imgArr`, `audioUrl`. Whether a chapter is open is decided by the live side with the app's one rule
// (`ChapterArrivalLock.opens`: a stop of that chapter reached and `chapterLocked != true`); this file never unlocks.

/// One piece of a chapter's story in the author's order, as far as the run has reached (the app cuts it at the first
/// unfinished stop, `ChapterStoryProjection`).
public enum L19ChapterPiece: Sendable, Equatable {
    /// `speaker`: the name over the paragraph, when the author gave one.
    case text(String, speaker: String?)
    /// `label`: the author's description, spoken by VoiceOver.
    case picture(URL, label: String?)
    case divider

    /// https only; anything else is no picture.
    public static func remotePicture(_ raw: String?, label: String?) -> L19ChapterPiece? {
        guard let url = L19PlayChapter.https(raw) else { return nil }
        return L19ChapterPiece.picture(url, label: L19PlayChapter.clean(label))
    }
}

/// One projected block. A station keeps its own place in the text even after completion.
public struct L19ChapterEntry: Equatable, Sendable {
    public let key: String
    public var pieces: [L19ChapterPiece]
    public let station: Int?
    public let event: L19StoryEvent?
    public var pickupIDs: Set<String> = []

    public init(key: String, pieces: [L19ChapterPiece] = [], station: Int? = nil, event: L19StoryEvent? = nil) {
        self.key = key
        self.pieces = pieces
        self.station = station
        self.event = event
    }
}

/// Keep the author's key on the whole paragraph group for StoryWeave.afterPara.
enum L19ChapterFlow {
    static func blocks(chapter: String, entries: [L19ChapterEntry], fallback: [L19ChapterPiece],
                       cover: StoryBlock?, station: (Int) -> [StoryBlock]) -> [StoryBlock] {
        var result = cover.map { [$0] } ?? []
        var used = Set(result.map(\.id))
        let rows = entries.isEmpty ? fallback.enumerated().map {
            L19ChapterEntry(key: "p\($0.offset)", pieces: [$0.element])
        } : entries
        for entry in rows {
            defer {
                if !result.isEmpty { result[result.count - 1].pickupIDs.formUnion(entry.pickupIDs) }
            }
            if let node = entry.station {
                result += station(node)
                continue
            }
            let start = result.count
            if case .album(let album)? = entry.event, let first = album.images.first {
                var block = StoryBlock(id: StoryWeave.blockID(chapter: chapter, key: entry.key),
                                       kind: .image(first.url, alt: album.altText, aspect: 4.0 / 3))
                if used.insert(block.id).inserted {
                    block.events = [.album(album)]
                    result.append(block)
                    continue
                }
            }
            var lines: [String] = []
            var serial = 0
            func append(_ kind: StoryBlock.Kind) {
                let base = StoryWeave.blockID(chapter: chapter, key: entry.key)
                var id = base
                while !used.insert(id).inserted {
                    serial += 1
                    id = "\(base)/part\(serial)"
                }
                result.append(StoryBlock(id: id, kind: kind))
            }
            func flush() {
                if !lines.isEmpty { append(.text(lines.joined(separator: "\n"))); lines = [] }
            }
            for piece in entry.pieces {
                switch piece {
                case .text(let line, _): lines.append(line)
                case .picture(let url, let label):
                    flush()
                    append(.image(url, alt: label ?? "", aspect: 4.0 / 3))
                case .divider: flush()
                }
            }
            flush()
            if case .line(let line)? = entry.event, result.count > start {
                // The first line has no prior paragraph. Bind to its own visible row.
                let index = start > 0 && !line.precedingLine.isEmpty ? start - 1 : start
                result[index].events.append(.line(line))
            }
        }
        return result
    }
}

/// One chapter of the live run as the chapter page and the 章节 list need it.
public struct L19PlayChapter: Sendable, Equatable, Identifiable {
    public let id: Int
    /// 1-based position in the server's order (第 N 章).
    public let number: Int
    /// The server's name; nil when it sends none (the page then uses 第 N 章).
    public let title: String?
    /// The server's `description`, split into paragraphs. Always empty for a locked chapter.
    public let paragraphs: [String]
    /// The authored story with its pictures. Empty when the read has none, and always for a locked chapter.
    public let story: [L19ChapterPiece]
    public let entries: [L19ChapterEntry]
    /// The chapter's first picture (https only). Always nil for a locked chapter.
    public let pictureURL: URL?
    /// The chapter's recording. Always nil for a locked chapter.
    public let narration: L19ChapterNarration?
    public let open: Bool

    /// A locked chapter keeps only its number and the title the server sent: no text, picture or recording.
    public init(id: Int, number: Int, title: String?, text: String?, pictureURL rawPicture: String?,
                narration: L19ChapterNarration?, open: Bool, story: [L19ChapterPiece] = [], entries: [L19ChapterEntry] = []) {
        self.id = id
        self.number = number
        self.title = Self.clean(title)
        self.open = open
        self.paragraphs = open ? Self.paragraphs(text) : []
        self.story = open ? story : []
        self.entries = open ? entries : []
        self.pictureURL = open ? Self.https(rawPicture) : nil
        self.narration = open ? narration : nil
    }

    /// The chapter has something to read or hear besides its number.
    public var hasContent: Bool { title != nil || canBeRead }

    /// There is a page to open: text, a picture or a recording, more than the name.
    var canBeRead: Bool { !pieces.isEmpty || pictureURL != nil || narration != nil }

    /// What the chapter page shows: the story, or the chapter's own text when the read has no story.
    var pieces: [L19ChapterPiece] {
        story.isEmpty ? paragraphs.map { L19ChapterPiece.text($0, speaker: nil) } : story
    }

    /// The story says more than the text already on the play page.
    var hasMoreToRead: Bool {
        !story.isEmpty && story != paragraphs.map { L19ChapterPiece.text($0, speaker: nil) }
    }

    /// Rows of 章节: every locked chapter (it is still ahead on the road), and the open ones that have something to show.
    /// Server order.
    public static func listed(_ chapters: [L19PlayChapter]) -> [L19PlayChapter] {
        chapters.filter { !$0.open || $0.hasContent }
    }

    /// The mark an author puts before a handwritten note (`ChapterStoryHand` in Core); it is never shown.
    private static let handMark = "[手写]"

    /// The server's text as paragraphs: split on line breaks, trimmed, the note mark taken off, empty lines dropped.
    public static func paragraphs(_ text: String?) -> [String] {
        (text ?? "")
            .components(separatedBy: .newlines)
            .map { (line: String) -> String in
                let trimmed = line.trimmingCharacters(in: .whitespacesAndNewlines)
                guard trimmed.hasPrefix(handMark) else { return trimmed }
                return trimmed.dropFirst(handMark.count).trimmingCharacters(in: .whitespacesAndNewlines)
            }
            .filter { !$0.isEmpty }
    }

    static func clean(_ text: String?) -> String? {
        guard let value = text?.trimmingCharacters(in: .whitespacesAndNewlines), !value.isEmpty else { return nil }
        return value
    }

    static func https(_ raw: String?) -> URL? {
        guard let raw = clean(raw), let url = URL(string: raw), url.scheme?.lowercased() == "https",
              url.host?.isEmpty == false else { return nil }
        return url
    }
}

/// Chapters that open by themselves (owner review on #769, point 4). A chapter the server unlocks during the run waits
/// here and opens only when the play page is in front and free: no sheet, camera, answer field, dialog, other chapter
/// or running narration. If several unlock before it can open, only the newest (last in server order) waits; the
/// others are in 章节. The first read of a run (launch, relaunch, resumed run) only learns what is already open, so a
/// chapter that was open before never opens again.
public struct L19ChapterUnlocks: Sendable, Equatable {
    /// Open chapters already known in this run; nil before the first read.
    public private(set) var known: Set<Int>?
    /// The chapter that opens as soon as the page is free.
    public private(set) var waiting: Int?

    public init() {}

    /// A read of the run (server order).
    public mutating func read(_ chapters: [L19PlayChapter]) {
        let open = chapters.filter(\.open)
        let openIDs = Set(open.map(\.id))
        guard let known else {
            self.known = openIDs
            return
        }
        if let newest = open.last(where: { !known.contains($0.id) && $0.hasContent }) {
            waiting = newest.id
        }
        // A waiting chapter the server no longer lists as open does not open.
        if let waiting, !openIDs.contains(waiting) { self.waiting = nil }
        self.known = known.union(openIDs)
    }

    /// The chapter to open now, when the page is free; it then stops waiting. A busy page keeps it.
    public mutating func take(pageFree: Bool) -> Int? {
        guard pageFree, let id = waiting else { return nil }
        waiting = nil
        return id
    }

    /// The player opened this chapter from 章节: if it was waiting, it no longer opens by itself after Close.
    public mutating func opened(_ id: Int) {
        if waiting == id { waiting = nil }
    }

    /// Another account or content version: start again (the next read only learns).
    public mutating func reset() {
        known = nil
        waiting = nil
    }
}

extension L19PlayRead {
    /// The chapter is open and every stop of it the player can see is done. A chapter without stops (the ending) is
    /// finished with the run.
    func finished(_ chapter: L19PlayChapter) -> Bool {
        guard chapter.open else { return false }
        let own = stations.filter { $0.chapterID == chapter.id }
        return own.isEmpty ? availability == .completed : own.allSatisfy { $0.done && !$0.locked }
    }

    /// The newest finished chapter in the server's order.
    var lastFinishedChapter: L19PlayChapter? {
        chapters.last { finished($0) }
    }
}

/// When a chapter may open by itself (owner reviews on #769 / #771): the play page (or, after the last stop, the
/// finished page) is in front and nothing covers it or plays. A chapter page that is already open is never swapped.
public struct L19ChapterGate: Sendable, Equatable {
    public enum Page: Sendable, Equatable {
        /// The live run (`L19LivePlay`).
        case run
        /// The run was completed by this read: the finished page, before or while it is used.
        case finished
        /// Loading, error, sign-up, recovery, ended: nothing opens.
        case other
    }

    public var page: Page
    /// A page of this run is on screen (not covered by a pushed page or another tab).
    public var inFront: Bool
    /// The station sheet (camera, answer field, code entry, fork, playkit) is up.
    public var stationSheet: Bool
    /// A chapter page is already open.
    public var chapterOpen: Bool
    /// Any other sheet, dialog, seal, poster or pushed page over the play page.
    public var otherCover: Bool
    /// A narration is playing.
    public var narrating: Bool

    public init(page: Page, inFront: Bool, stationSheet: Bool = false, chapterOpen: Bool = false,
                otherCover: Bool = false, narrating: Bool = false) {
        self.page = page
        self.inFront = inFront
        self.stationSheet = stationSheet
        self.chapterOpen = chapterOpen
        self.otherCover = otherCover
        self.narrating = narrating
    }

    public var free: Bool {
        page != .other && inFront && !stationSheet && !chapterOpen && !otherCover && !narrating
    }
}

/// The open chapter page of the live run.
struct L19LiveChapterRef: Identifiable, Equatable {
    let id: Int
}

enum L19ChapterCopy {
    static let chapters = CheinCopy(zh: "章节", en: "Chapters")
    static let locked = CheinCopy(zh: "未解锁", en: "Locked")
    static let narrated = CheinCopy(zh: "有旁白", en: "Narrated")
    static let close = CheinCopy(zh: "关闭", en: "Close")
    static let read = CheinCopy(zh: "阅读本章", en: "Read this chapter")
    static let recap = CheinCopy(zh: "本局回顾", en: "Run recap")

    /// 第一章 · 已完成 / Chapter 1 · Done
    static func done(_ number: Int, lang: CheinLang) -> String {
        "\(mark(number, lang: lang)) · \(L19LiveCopy.done.text(lang))"
    }

    private static let digits = ["一", "二", "三", "四", "五", "六", "七", "八", "九", "十"]

    /// 第二章 / Chapter 2. Past ten the Chinese uses the number (第 11 章), as the app's chapter list does elsewhere.
    static func mark(_ number: Int, lang: CheinLang) -> String {
        if lang == .en { return "Chapter \(number)" }
        if (1...10).contains(number) { return "第\(digits[number - 1])章" }
        return "第 \(number) 章"
    }
}
