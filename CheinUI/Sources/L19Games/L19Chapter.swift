import CheinDesign
import Foundation

// ui-1 play-chapter (design/ui1-1222 `ui1-play/index.html`, phone A2): the chapter page of a live run.
// Everything comes from the server's `PlayChapter` (/api/play/nodes `chapters`): name, description, the first picture of
// `imgArr`, `audioUrl`. Whether a chapter is open is decided by the live side with the app's one rule
// (`ChapterArrivalLock.opens`: a stop of that chapter reached and `chapterLocked != true`); this file never unlocks.

/// One chapter of the live run as the chapter page and the 章节 list need it.
public struct L19PlayChapter: Sendable, Equatable, Identifiable {
    public let id: Int
    /// 1-based position in the server's order (第 N 章).
    public let number: Int
    /// The server's name; nil when it sends none (the page then uses 第 N 章).
    public let title: String?
    /// The server's `description`, split into paragraphs. Always empty for a locked chapter.
    public let paragraphs: [String]
    /// The chapter's first picture (https only). Always nil for a locked chapter.
    public let pictureURL: URL?
    /// The chapter's recording. Always nil for a locked chapter.
    public let narration: L19ChapterNarration?
    public let open: Bool

    /// A locked chapter keeps only its number and the title the server sent: no text, picture or recording.
    public init(id: Int, number: Int, title: String?, text: String?, pictureURL rawPicture: String?,
                narration: L19ChapterNarration?, open: Bool) {
        self.id = id
        self.number = number
        self.title = Self.clean(title)
        self.open = open
        self.paragraphs = open ? Self.paragraphs(text) : []
        self.pictureURL = open ? Self.https(rawPicture) : nil
        self.narration = open ? narration : nil
    }

    /// The chapter has something to read or hear besides its number.
    public var hasContent: Bool { title != nil || !paragraphs.isEmpty || pictureURL != nil || narration != nil }

    /// Rows of 章节: every locked chapter (it is still ahead on the road), and the open ones that have something to show.
    /// Server order.
    public static func listed(_ chapters: [L19PlayChapter]) -> [L19PlayChapter] {
        chapters.filter { !$0.open || $0.hasContent }
    }

    /// The chapter the server unlocked between two reads of the same run, if any (the first in server order).
    /// No earlier read (the page just opened, a resumed run) opens nothing: only a change seen during the run does.
    public static func newlyOpened(before: [L19PlayChapter]?, after: [L19PlayChapter]) -> L19PlayChapter? {
        guard let before else { return nil }
        let wasLocked = Set(before.filter { !$0.open }.map(\.id))
        return after.first { $0.open && $0.hasContent && wasLocked.contains($0.id) }
    }

    /// The server's text as paragraphs: split on line breaks, trimmed, empty lines dropped.
    public static func paragraphs(_ text: String?) -> [String] {
        (text ?? "")
            .components(separatedBy: .newlines)
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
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

/// The open chapter page of the live run.
struct L19LiveChapterRef: Identifiable, Equatable {
    let id: Int
}

enum L19ChapterCopy {
    static let chapters = CheinCopy(zh: "章节", en: "Chapters")
    static let locked = CheinCopy(zh: "未解锁", en: "Locked")
    static let narrated = CheinCopy(zh: "有旁白", en: "Narrated")
    static let close = CheinCopy(zh: "关闭", en: "Close")
    private static let digits = ["一", "二", "三", "四", "五", "六", "七", "八", "九", "十"]

    /// 第二章 / Chapter 2. Past ten the Chinese uses the number (第 11 章), as the app's chapter list does elsewhere.
    static func mark(_ number: Int, lang: CheinLang) -> String {
        if lang == .en { return "Chapter \(number)" }
        if (1...10).contains(number) { return "第\(digits[number - 1])章" }
        return "第 \(number) 章"
    }
}
