import CheinDesign
import CheinRoute
import SwiftUI

// MARK: - topic-detail 开局前准备 of a live theme (mini-program `pages/topic/index` `_loadPrep`, `_buildPrep`, `startPrepPlay`)

/// What the author set for a theme: up to six items to tick and, when the theme is not open at any time, its hours.
public struct L17LivePrep: Equatable, Sendable {
    public enum Window: Equatable, Sendable {
        case day, night
        /// The author's own hours as the server has them (`18:00–22:00`).
        case hours(String)
    }

    public let items: [String]
    public let window: Window?
    /// The server says the theme is outside its hours now.
    public let closed: Bool

    public init(items: [String], window: Window?, closed: Bool) {
        self.items = items
        self.window = window
        self.closed = closed
    }
}

public enum L17PrepRead: Equatable, Sendable {
    /// The author set neither items nor hours (or this build has no such read): no row.
    case hidden
    case failed
    case loaded(L17LivePrep)
}

/// The server's word on starting now.
public enum L17PrepAnswer: Equatable, Sendable {
    case go
    /// A platform rule says no; only a neutral line is shown.
    case refused
    case retry(message: String?)
}

/// Implemented by the app's live topics provider. A DEBUG `@live` sample does not conform: the row stays hidden there.
@MainActor public protocol L17TopicPrepData: AnyObject {
    func l17Prep(topicID: Int) async -> L17PrepRead
    func l17PrepCheck(topicID: Int) async -> L17PrepAnswer
}

enum L17PrepRules {
    static func hours(_ window: L17LivePrep.Window) -> CheinCopy {
        switch window {
        case .day: return L17Copy("白天 06:00–20:00", "Daytime 06:00–20:00")
        case .night: return L17Copy("夜间 20:00–06:00", "Night 20:00–06:00")
        case .hours(let text): return L17Copy(text, text)
        }
    }

    /// The window to show: custom hours whose start or end is missing (`–`, `18:00–`, `–22:00`) show as none.
    static func shown(_ window: L17LivePrep.Window?) -> L17LivePrep.Window? {
        guard case .hours(let text) = window else { return window }
        let trimmed: String = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty { return nil }
        let dashes: Set<Character> = ["–", "—", "-", "~", "～"]
        let parts: [Substring] = trimmed.split(omittingEmptySubsequences: false) { (c: Character) -> Bool in dashes.contains(c) }
        if parts.count < 2 { return window }
        let filled: Bool = parts.allSatisfy { (part: Substring) -> Bool in !part.trimmingCharacters(in: .whitespaces).isEmpty }
        return filled ? window : nil
    }

    static func hoursLine(_ prep: L17LivePrep) -> CheinCopy? {
        guard let window = shown(prep.window) else { return nil }
        let hours: CheinCopy = hours(window)
        return prep.closed ? L17Copy("\(hours.zh) · 当前未开放", "\(hours.en) · not open now") : hours
    }

    /// The row's second line.
    static func rowLine(_ prep: L17LivePrep, ticked: Set<Int>) -> CheinCopy {
        if prep.closed { return closedLine(prep) }
        let left: Int = open(prep, ticked: ticked)
        return left == 0 ? L17Copy("已全部勾选", "All ticked") : L17Copy("还有 \(left) 项未勾选", "\(left) still unchecked")
    }

    static func closedLine(_ prep: L17LivePrep) -> CheinCopy {
        guard let window = shown(prep.window) else { return L17Copy("当前未开放", "Not open now") }
        let hours: CheinCopy = hours(window)
        return L17Copy("\(hours.zh) 开放", "Open: \(hours.en)")
    }

    static func open(_ prep: L17LivePrep, ticked: Set<Int>) -> Int {
        prep.items.indices.filter { (index: Int) -> Bool in !ticked.contains(index) }.count
    }

    static func ready(_ prep: L17LivePrep, ticked: Set<Int>) -> Bool { !prep.closed && open(prep, ticked: ticked) == 0 }
}

/// The preparation of the live theme on screen: one theme and one account at a time.
@MainActor final class L17PrepLive: ObservableObject {
    static let shared = L17PrepLive()

    enum Phase: Equatable { case hidden, loading, failed, loaded(L17LivePrep) }

    @Published private(set) var phase: Phase = .hidden
    @Published private(set) var ticked: Set<Int> = []
    @Published private(set) var refused = false
    private(set) var topicID: Int?
    private var account: String?
    private var ticket = 0

    var prep: L17LivePrep? {
        if case .loaded(let value) = phase { return value }
        return nil
    }

    /// Reads the author's preparation. A second read of the same theme keeps what is shown until the answer, and the
    /// ticks while the items are the same.
    func load(topicID id: Int, account who: String?, provider: (any L17TopicPrepData)?, current: () -> String?) async {
        let same: Bool = topicID == id && account == who
        topicID = id
        account = who
        ticket &+= 1
        let mine: Int = ticket
        // Opening the theme again asks again: a night-time refusal does not last until the next day.
        refused = false
        if !same { ticked = [] }
        guard let provider else {
            phase = .hidden
            return
        }
        if !same || prep == nil { phase = .loading }
        let read: L17PrepRead = await provider.l17Prep(topicID: id)
        guard mine == ticket, current() == who else { return }
        switch read {
        case .hidden: phase = .hidden
        case .failed: if prep == nil { phase = .failed }
        case .loaded(let value):
            if prep?.items != value.items, same { ticked = [] }
            phase = .loaded(value)
        }
    }

    func toggle(_ index: Int) {
        if ticked.contains(index) { ticked.remove(index) } else { ticked.insert(index) }
    }

    /// The server's pre-check; a refusal keeps the start off until the theme is opened again.
    func check(topicID id: Int, provider: (any L17TopicPrepData)?) async -> L17PrepAnswer {
        guard let provider, topicID == id else { return .retry(message: nil) }
        let answer: L17PrepAnswer = await provider.l17PrepCheck(topicID: id)
        if answer == .refused, topicID == id { refused = true }
        return answer
    }

    /// The page left or shows no bought ticket: nothing of the earlier theme stays.
    func clear() {
        ticket &+= 1
        topicID = nil
        account = nil
        ticked = []
        refused = false
        phase = .hidden
    }
}
