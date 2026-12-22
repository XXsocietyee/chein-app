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

/// One reviewer note. The server today has ONE feedback text per version and no position; `chapterID` and `sentence`
/// are for later. A note without both is shown above the chapters, without marking a sentence.
public struct Studio2VersionsNote: Equatable, Sendable {
    public var chapterID: String?
    public var sentence: String?
    public var text: String

    public init(chapterID: String? = nil, sentence: String? = nil, text: String) {
        self.chapterID = chapterID
        self.sentence = sentence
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

/// An appeal against a returned version, decided by another reviewer. Not on the server yet: optional.
public struct Studio2VersionsAppeal: Equatable, Sendable {
    public enum State: String, Sendable, Equatable {
        case sent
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
    /// Notes with a chapter and a sentence. Not on the server yet.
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
    /// Sends one appeal for a returned version. Not on the server yet.
    func appeal(draftID: String, versionID: String, text: String) async throws -> Studio2VersionsAppeal
    /// Withdraws a sent appeal. Not on the server yet.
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

    /// An appeal must say something.
    static func appealIsValid(_ text: String) -> Bool {
        !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    /// 我不同意 is offered once per returned version, and only when the server takes appeals.
    static func canAppeal(_ version: Studio2VersionsVersion, in list: Studio2VersionsList) -> Bool {
        list.appealsOpen && version.status == .returned && version.appeal == nil
    }

    /// How many places the reviewer asks to change.
    static func noteCount(_ version: Studio2VersionsVersion) -> Int {
        if let notes = version.notes, !notes.isEmpty { return notes.count }
        return hasText(version.feedback) ? 1 : 0
    }

    /// How the review note is laid out.
    struct NoteLayout: Equatable {
        /// Notes without a usable position, shown above the chapters. The server's one feedback text lands here.
        var loose: [String]
        /// Chapter indices whose text is shown: those with a marked sentence, or every chapter when nothing is marked.
        var shown: [Int]
        /// Chapters without notes, in one short row. Empty when a note has no position (then it is not known).
        var quiet: [Int]
        /// Placed notes per chapter index, in order.
        var placed: [Int: [Studio2VersionsNote]]
    }

    static func noteLayout(_ version: Studio2VersionsVersion) -> NoteLayout {
        let chapters = version.chapters ?? []
        var notes = version.notes ?? []
        if notes.isEmpty, let feedback = version.feedback, hasText(feedback) {
            notes = [Studio2VersionsNote(text: feedback)]
        }
        var placed: [Int: [Studio2VersionsNote]] = [:]
        var loose: [String] = []
        for note in notes {
            if let index = placement(note, in: chapters) {
                placed[index, default: []].append(note)
            } else {
                loose.append(note.text)
            }
        }
        let all = Array(chapters.indices)
        if placed.isEmpty {
            return NoteLayout(loose: loose, shown: all, quiet: [], placed: [:])
        }
        let shown = placed.keys.sorted()
        let quiet = loose.isEmpty ? all.filter { placed[$0] == nil } : []
        return NoteLayout(loose: loose, shown: shown, quiet: quiet, placed: placed)
    }

    /// The chapter a note belongs under: it names a chapter of this version and its sentence is in that chapter's text.
    static func placement(_ note: Studio2VersionsNote, in chapters: [Studio2VersionsChapterText]) -> Int? {
        guard let chapterID = note.chapterID, let sentence = note.sentence, hasText(sentence),
              let index = chapters.firstIndex(where: { $0.id == chapterID }),
              chapters[index].text.contains(sentence) else { return nil }
        return index
    }

    /// The range of `sentence` in `text`, for the white-on-black mark.
    static func markRange(in text: String, sentence: String?) -> Range<String.Index>? {
        guard let sentence, hasText(sentence) else { return nil }
        return text.range(of: sentence)
    }

    static func hasText(_ value: String?) -> Bool {
        guard let value else { return false }
        return !value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }
}
