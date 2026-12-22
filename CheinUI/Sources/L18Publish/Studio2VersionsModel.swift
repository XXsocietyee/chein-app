import Foundation

// studio2-versions · 版本和审核: the data the page needs and the rules it follows.
// HTML: proto/pages/studio2/zz-studio2-versions.js (engine `E`), spec handoff/ui2-1222/r2-phones.html §vr.
// Nothing here talks to a server. `Studio2VersionsSource` is the seam the app fills in once the routes exist.

/// Where a version stands with review.
public enum Studio2VersionsStatus: String, Sendable, Equatable {
    /// Passed review. It can be the live (default) version, or an older one that can be put back.
    case approved
    /// Sent back by the reviewer, with feedback. Never live.
    case returned
    /// Waiting for review. Never live.
    case inReview
}

/// One reviewer note, at most one per chapter (draft server contract, test server only).
/// `start` and `length` count Unicode code points (`unicodeScalars`) in the chapter's reviewed text; `quote` is the
/// marked text as it was. A note without a position (the server today keeps ONE feedback text per version) is shown
/// above the chapters, without marking anything.
public struct Studio2VersionsNote: Equatable, Sendable {
    public var chapterID: String?
    public var start: Int?
    public var length: Int?
    public var quote: String?
    public var text: String

    public init(chapterID: String? = nil, start: Int? = nil, length: Int? = nil, quote: String? = nil, text: String) {
        self.chapterID = chapterID
        self.start = start
        self.length = length
        self.quote = quote
        self.text = text
    }
}

/// The reviewed text of one chapter of a version (not the author's current draft). Not on the server yet: optional.
public struct Studio2VersionsChapterText: Equatable, Sendable, Identifiable {
    public var id: String
    public var title: String
    public var text: String

    public init(id: String, title: String, text: String) {
        self.id = id
        self.title = title
        self.text = text
    }
}

/// An appeal against a returned version, decided by another reviewer. One per returned version: withdrawing it uses
/// up that chance. Accepted means the version goes back to review (its status becomes `.inReview`), not approved.
/// Not on the main server yet: optional.
public struct Studio2VersionsAppeal: Equatable, Sendable {
    public enum State: String, Sendable, Equatable {
        case sent
        case withdrawn
        case accepted
        case refused
    }

    public var state: State
    public var text: String
    /// The second reviewer's answer, when refused.
    public var reply: String?

    public init(state: State, text: String, reply: String? = nil) {
        self.state = state
        self.text = text
        self.reply = reply
    }
}

public struct Studio2VersionsVersion: Identifiable, Equatable, Sendable {
    public var id: String
    /// 第 N 版. Unique within one story; the newest has the highest number.
    public var number: Int
    /// One line saying what changed.
    public var change: String
    public var status: Studio2VersionsStatus
    public var date: Date?
    /// A server URL, or (samples only) a bundled asset path.
    public var coverURL: String?
    /// The one feedback text the server keeps per version.
    public var feedback: String?
    /// Notes with a position, one per chapter. Not on the main server yet.
    public var notes: [Studio2VersionsNote]?
    /// The reviewed text, per chapter. Not on the server yet.
    public var chapters: [Studio2VersionsChapterText]?
    public var appeal: Studio2VersionsAppeal?

    public init(id: String, number: Int, change: String, status: Studio2VersionsStatus, date: Date? = nil, coverURL: String? = nil,
                feedback: String? = nil, notes: [Studio2VersionsNote]? = nil, chapters: [Studio2VersionsChapterText]? = nil,
                appeal: Studio2VersionsAppeal? = nil) {
        self.id = id
        self.number = number
        self.change = change
        self.status = status
        self.date = date
        self.coverURL = coverURL
        self.feedback = feedback
        self.notes = notes
        self.chapters = chapters
        self.appeal = appeal
    }
}

public struct Studio2VersionsList: Equatable, Sendable {
    public var versions: [Studio2VersionsVersion]
    /// The server's default version: the one new groups play. The page never derives a second one.
    public var defaultID: String?
    /// Whether the server accepts appeals. False until that route exists; then 我不同意 is not offered.
    public var appealsOpen: Bool

    public init(versions: [Studio2VersionsVersion], defaultID: String?, appealsOpen: Bool = false) {
        self.versions = versions
        self.defaultID = defaultID
        self.appealsOpen = appealsOpen
    }
}

/// Why an older version is put back. One must be chosen; the server stores it.
public enum Studio2VersionsReason: String, CaseIterable, Sendable, Identifiable {
    case liveHasProblem = "live-has-problem"
    case compareAgain = "compare-again"
    case other

    public var id: String { rawValue }

    func title(live: Int?, en: Bool) -> String {
        switch self {
        case .liveHasProblem:
            if let live { return en ? "Version \(live) has a problem" : "第 \(live) 版有问题" }
            return en ? "The live version has a problem" : "上线的版本有问题"
        case .compareAgain: return en ? "Compare again" : "想再比一次"
        case .other: return en ? "Other reason" : "其他原因"
        }
    }
}

public enum Studio2VersionsFailure: Error, Equatable, Sendable {
    /// The routes are not on the server yet.
    case notOpen
    case signedOut
    /// Network or server error; the author can try again.
    case unavailable
}

/// What the page needs from the server. The app registers a live one with
/// `CheinData.register(Studio2VersionsSource.self, …)`; until the routes exist it registers nothing, or
/// `Studio2VersionsClosedSource`, and the page shows its "not open yet" state.
@MainActor
public protocol Studio2VersionsSource: AnyObject {
    /// Every version of the story, with its state, and which one is the default.
    func versions(draftID: String) async throws -> Studio2VersionsList
    /// Makes an older approved version the default. Groups already playing finish the version they started.
    /// Returns the list as the server now has it. Never touches the author's draft.
    func publish(draftID: String, versionID: String, reason: Studio2VersionsReason) async throws -> Studio2VersionsList
    /// Sends the one appeal of a returned version (1–1000 code points). Not on the main server yet.
    func appeal(draftID: String, versionID: String, text: String) async throws -> Studio2VersionsAppeal
    /// Withdraws a sent appeal; the version cannot be appealed again. Not on the main server yet.
    func withdrawAppeal(draftID: String, versionID: String) async throws
}

/// The live source until the server has these routes: every call reports "not open yet".
@MainActor
public final class Studio2VersionsClosedSource: Studio2VersionsSource {
    public init() {}
    public func versions(draftID: String) async throws -> Studio2VersionsList { throw Studio2VersionsFailure.notOpen }
    public func publish(draftID: String, versionID: String, reason: Studio2VersionsReason) async throws -> Studio2VersionsList {
        throw Studio2VersionsFailure.notOpen
    }
    public func appeal(draftID: String, versionID: String, text: String) async throws -> Studio2VersionsAppeal {
        throw Studio2VersionsFailure.notOpen
    }
    public func withdrawAppeal(draftID: String, versionID: String) async throws { throw Studio2VersionsFailure.notOpen }
}

/// The page's rules, ported from the HTML engine. Pure: no I/O, no SwiftUI.
enum Studio2VersionsLogic {
    enum Badge: Equatable {
        case live
        case notLive
        case older
    }

    /// The bottom button for the selected version.
    enum Action: Equatable {
        /// 看试玩结果
        case results
        /// 看审核意见
        case reviewNote
        /// 换回第 N 版
        case restore(number: Int)
        /// 审核中 (disabled)
        case waiting
    }

    /// Newest first.
    static func ordered(_ list: Studio2VersionsList) -> [Studio2VersionsVersion] {
        list.versions.sorted { $0.number > $1.number }
    }

    /// The live version: the server's default, but only when it names an approved version of this list.
    /// There is never more than one, and a returned or in-review version is never live.
    static func liveID(_ list: Studio2VersionsList) -> String? {
        guard let id = list.defaultID,
              list.versions.contains(where: { $0.id == id && $0.status == .approved }) else { return nil }
        return id
    }

    static func liveNumber(_ list: Studio2VersionsList) -> Int? {
        guard let id = liveID(list) else { return nil }
        return list.versions.first { $0.id == id }?.number
    }

    static func isLive(_ version: Studio2VersionsVersion, in list: Studio2VersionsList) -> Bool {
        liveID(list) == version.id
    }

    static func badge(_ version: Studio2VersionsVersion, in list: Studio2VersionsList) -> Badge {
        if isLive(version, in: list) { return .live }
        return version.status == .approved ? .older : .notLive
    }

    static func action(for version: Studio2VersionsVersion, in list: Studio2VersionsList) -> Action {
        if isLive(version, in: list) { return .results }
        switch version.status {
        case .returned: return .reviewNote
        case .inReview: return .waiting
        case .approved: return .restore(number: version.number)
        }
    }

    /// The version selected when the page opens: the live one, else the newest.
    static func initialSelection(_ list: Studio2VersionsList) -> String? {
        liveID(list) ?? ordered(list).first?.id
    }

    /// Put back is allowed for an approved version that is not live, and only with a reason.
    static func canRestore(_ versionID: String, in list: Studio2VersionsList, reason: Studio2VersionsReason?) -> Bool {
        guard reason != nil, let version = list.versions.first(where: { $0.id == versionID }) else { return false }
        return version.status == .approved && !isLive(version, in: list)
    }

    static let appealLimit = 1...1000

    /// An appeal is 1 to 1000 code points after trimming.
    static func appealLength(_ text: String) -> Int {
        text.trimmingCharacters(in: .whitespacesAndNewlines).unicodeScalars.count
    }

    static func appealIsValid(_ text: String) -> Bool {
        appealLimit.contains(appealLength(text))
    }

    /// 我不同意 is offered once per returned version (a withdrawn appeal uses it up), and only when the server takes appeals.
    static func canAppeal(_ version: Studio2VersionsVersion, in list: Studio2VersionsList) -> Bool {
        list.appealsOpen && version.status == .returned && version.appeal == nil
    }

    /// How many places the reviewer asks to change.
    static func noteCount(_ version: Studio2VersionsVersion) -> Int {
        if let notes = version.notes, !notes.isEmpty { return notes.count }
        return hasText(version.feedback) ? 1 : 0
    }

    /// Where a note goes.
    enum Placement: Equatable {
        /// The text at `start`/`length` still equals `quote`: mark it.
        case marked(chapter: Int, range: Range<String.Index>)
        /// The chapter is known but the text there changed: show the quote above the chapter text, mark nothing.
        case moved(chapter: Int)
        /// No position: above the chapters.
        case loose
    }

    static func placement(_ note: Studio2VersionsNote, in chapters: [Studio2VersionsChapterText]) -> Placement {
        guard let chapterID = note.chapterID, let index = chapters.firstIndex(where: { $0.id == chapterID }) else { return .loose }
        guard let start = note.start, let length = note.length, let quote = note.quote,
              let range = scalarRange(in: chapters[index].text, start: start, length: length),
              String(chapters[index].text.unicodeScalars[range]) == quote else { return .moved(chapter: index) }
        return .marked(chapter: index, range: range)
    }

    /// `start`/`length` in code points → a range of `text`, or nil when it falls outside or splits a character.
    static func scalarRange(in text: String, start: Int, length: Int) -> Range<String.Index>? {
        let scalars = text.unicodeScalars
        guard start >= 0, length > 0, start + length <= scalars.count else { return nil }
        let lower = scalars.index(scalars.startIndex, offsetBy: start)
        let upper = scalars.index(lower, offsetBy: length)
        // Only mark whole characters.
        guard lower.samePosition(in: text) != nil, upper.samePosition(in: text) != nil else { return nil }
        return lower..<upper
    }

    /// How the review note is laid out.
    struct NoteLayout: Equatable {
        /// Notes without a position, shown above the chapters. The server's one feedback text lands here.
        var loose: [String]
        /// Chapter indices whose text is shown: those with a note, or every chapter when no note has a chapter.
        var shown: [Int]
        /// Chapters without notes, in one short row. Empty when a note has no position (then it is not known).
        var quiet: [Int]
        /// The note of each chapter that has one (one per chapter; a second one for the same chapter is loose).
        var notes: [Int: Studio2VersionsNote]
        /// Chapters whose note still matches the text, with the range to mark.
        var marks: [Int: Range<String.Index>]
    }

    static func noteLayout(_ version: Studio2VersionsVersion) -> NoteLayout {
        let chapters = version.chapters ?? []
        var all = version.notes ?? []
        if all.isEmpty, let feedback = version.feedback, hasText(feedback) {
            all = [Studio2VersionsNote(text: feedback)]
        }
        var notes: [Int: Studio2VersionsNote] = [:]
        var marks: [Int: Range<String.Index>] = [:]
        var loose: [String] = []
        for note in all {
            switch placement(note, in: chapters) {
            case .marked(let index, let range) where notes[index] == nil:
                notes[index] = note
                marks[index] = range
            case .moved(let index) where notes[index] == nil:
                notes[index] = note
            default:
                loose.append(note.text)
            }
        }
        let every = Array(chapters.indices)
        if notes.isEmpty {
            return NoteLayout(loose: loose, shown: every, quiet: [], notes: [:], marks: [:])
        }
        let quiet = loose.isEmpty ? every.filter { notes[$0] == nil } : []
        return NoteLayout(loose: loose, shown: notes.keys.sorted(), quiet: quiet, notes: notes, marks: marks)
    }

    /// The first chapter with a note: where 去改这一句 opens the editor.
    static func editTarget(_ layout: NoteLayout) -> Int? { layout.shown.first { layout.notes[$0] != nil } }

    static func hasText(_ value: String?) -> Bool {
        guard let value else { return false }
        return !value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }
}
