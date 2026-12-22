import CheinDesign
import Foundation
import SwiftUI

// studio2-games · page state: the game on the stage, the search text, what the author has typed per game, and the
// review states. Nothing leaves the device: the finished pick goes back through the screen's completion closure.

public enum Studio2GamesPhase: Equatable, Sendable {
    case loading
    case ready
    case failed
}

public enum Studio2GamesMode: String, CaseIterable, Sendable {
    case write
    case tryIt
}

/// The write page pushed from 加入.
public struct Studio2GamesWriteRoute: Identifiable, Hashable, Sendable {
    public let id: String
}

@MainActor
public final class Studio2GamesModel: ObservableObject {
    @Published public var phase: Studio2GamesPhase = .loading
    @Published public var selected = "diceRoll"
    @Published public var query = ""
    @Published public var writing: Studio2GamesWriteRoute?
    @Published public var mode: Studio2GamesMode = .write
    /// After the check mark was tapped on a form with issues: show them under their rows until they are fixed.
    @Published public var showIssues = false
    @Published public var questions: [String: String] = [:]
    @Published public var contents: [String: Studio2GamesContent] = [:]
    /// 试一下: the order on screen (shuffled once when 试一下 opens).
    @Published public var tryOrder: [String] = []
    /// A state from the review panel; `loading` and `error` stay put instead of loading.
    let reviewState: String
    /// Scroll the grid to this group once (review state `group`).
    @Published var scrollTarget: String?
    var lang: CheinLang = .zh

    public init(state: String = "normal") {
        reviewState = state
        apply(state)
    }

    public var visibleGroups: [Studio2GamesGroup] { Studio2GamesCatalog.search(query) }

    /// Something was typed or marked that closing the sheet would lose.
    public var hasChanges: Bool {
        if questions.values.contains(where: { !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }) { return true }
        return contents.contains { id, content in
            guard let game = Studio2GamesCatalog.game(id) else { return false }
            return content != Studio2GamesContent.blank(for: game, lang: lang)
        }
    }

    public var stageGame: Studio2GamesGame { Studio2GamesCatalog.game(selected) ?? Studio2GamesCatalog.all[0] }

    public func pick(_ id: String) {
        guard Studio2GamesCatalog.game(id) != nil else { return }
        selected = id
    }

    public func add() {
        showIssues = false
        mode = .write
        writing = Studio2GamesWriteRoute(id: selected)
    }

    public func question(_ id: String) -> String { questions[id] ?? "" }

    public func content(_ id: String) -> Studio2GamesContent {
        if let c = contents[id] { return c }
        guard let game = Studio2GamesCatalog.game(id) else { return Studio2GamesContent() }
        return Studio2GamesContent.blank(for: game, lang: lang)
    }

    public func setQuestion(_ id: String, _ text: String) { questions[id] = text; recheck(id) }

    public func update(_ id: String, _ change: (inout Studio2GamesContent) -> Void) {
        var c = content(id)
        change(&c)
        contents[id] = c
        recheck(id)
    }

    /// Issues clear on their own once the form is right.
    private func recheck(_ id: String) {
        guard showIssues, let game = Studio2GamesCatalog.game(id) else { return }
        if Studio2GamesValidator.isReady(game, question: question(id), content: content(id)) { showIssues = false }
    }

    public func issue(_ id: String, _ kind: Studio2GamesRow.Kind) -> Studio2GamesIssue? {
        guard showIssues, let game = Studio2GamesCatalog.game(id), let row = game.row(kind) else { return nil }
        return Studio2GamesValidator.issue(row, question: question(id), content: content(id))
    }

    // MARK: order rows (write and try)

    public func moveOrder(_ id: String, from: IndexSet, to: Int) {
        update(id) { $0.order.move(fromOffsets: from, toOffset: to) }
    }

    public func addOrderRow(_ id: String) {
        guard let row = Studio2GamesCatalog.game(id)?.row(.order) else { return }
        update(id) { if $0.order.count < row.range.upperBound { $0.order.append("") } }
    }

    public func removeOrderRow(_ id: String, at index: Int) {
        update(id) { if $0.order.indices.contains(index), $0.order.count > 1 { $0.order.remove(at: index) } }
    }

    /// The authored rows, filled only, in the right order.
    public func solvedOrder(_ id: String) -> [String] {
        content(id).order.map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty }
    }

    public func startTry(_ id: String) {
        tryOrder = Studio2GamesShuffle.shuffled(solvedOrder(id))
    }

    public func moveTry(from: IndexSet, to: Int) { tryOrder.move(fromOffsets: from, toOffset: to) }

    public func trySolved(_ id: String) -> Bool { !tryOrder.isEmpty && tryOrder == solvedOrder(id) }

    // MARK: options

    public func toggleCorrect(_ id: String, _ index: Int) {
        guard let row = Studio2GamesCatalog.game(id)?.row(.options), row.correct > 0 else { return }
        update(id) { c in
            if c.correct.contains(index) {
                c.correct.removeAll { $0 == index }
            } else if row.correct == 1 {
                c.correct = [index]
            } else {
                c.correct = Array((c.correct + [index]).suffix(row.correct))
            }
        }
    }

    public func addOption(_ id: String) {
        guard let row = Studio2GamesCatalog.game(id)?.row(.options), row.fixed.isEmpty else { return }
        update(id) { c in
            guard c.options.count < row.range.upperBound else { return }
            c.options.append("")
            if row.outcomes { c.outcomes.append("") }
        }
    }

    public func removeOption(_ id: String, at index: Int) {
        update(id) { c in
            guard c.options.indices.contains(index) else { return }
            c.options.remove(at: index)
            if c.outcomes.indices.contains(index) { c.outcomes.remove(at: index) }
            c.correct = c.correct.filter { $0 != index }.map { $0 > index ? $0 - 1 : $0 }
        }
    }

    // MARK: pairs

    public func addPair(_ id: String) {
        guard let row = Studio2GamesCatalog.game(id)?.row(.pairs) else { return }
        update(id) { c in
            if c.pairs.count < row.range.upperBound { c.pairs.append(Studio2GamesPair(level: row.levels?.lowerBound ?? 0)) }
        }
    }

    public func removePairs(_ id: String, at offsets: IndexSet) {
        guard let row = Studio2GamesCatalog.game(id)?.row(.pairs) else { return }
        update(id) { c in
            for index in offsets.sorted(by: >) where c.pairs.indices.contains(index) {
                c.pairs.remove(at: index)
                if row.pick { c.correct = c.correct.map { $0 == index ? -1 : ($0 > index ? $0 - 1 : $0) } }
            }
        }
    }

    /// barter: one right item on each side (`side` 0 = 你有的, 1 = 能换的). Tapping the marked one again clears it.
    public func markBarter(_ id: String, side: Int, index: Int) {
        guard side == 0 || side == 1 else { return }
        update(id) { c in
            var marks = Array(c.correct.prefix(2))
            while marks.count < 2 { marks.append(-1) }
            marks[side] = marks[side] == index ? -1 : index
            c.correct = marks
        }
    }

    // MARK: finish

    /// The pick when the form is right; otherwise shows the issues and returns nil.
    public func finish(_ id: String) -> Studio2GamesPick? {
        guard let game = Studio2GamesCatalog.game(id) else { return nil }
        let q = question(id)
        var c = content(id)
        guard Studio2GamesValidator.isReady(game, question: q, content: c) else {
            showIssues = true
            mode = .write
            return nil
        }
        c.order = solvedOrder(id).isEmpty ? c.order : solvedOrder(id)
        if game.row(.answer)?.code != nil { c.answer = c.answer.trimmingCharacters(in: .whitespacesAndNewlines).uppercased() }
        showIssues = false
        return Studio2GamesPick(gameID: id, question: q.trimmingCharacters(in: .whitespacesAndNewlines), content: c)
    }

    // MARK: loading

    public func load() async {
        guard reviewState != "loading", reviewState != "error" else { return }
        phase = Studio2GamesCatalog.problems.isEmpty ? .ready : .failed
    }

    public func retry() async {
        phase = .loading
        await Task.yield()
        phase = Studio2GamesCatalog.problems.isEmpty ? .ready : .failed
    }

    // MARK: review states

    private func apply(_ state: String) {
        switch state {
        case "loading": phase = .loading
        case "error": phase = .failed
        case "group":
            selected = "scratchCard"
            scrollTarget = Studio2GamesCatalog.group(of: "scratchCard")?.id
        case "search": query = "排"
        case "none": query = "滑雪"
        case "write", "dup", "nook", "few", "try", "solved":
            let id = state == "nook" ? "qa" : "sort"
            selected = id
            writing = Studio2GamesWriteRoute(id: id)
            mode = state == "try" || state == "solved" ? .tryIt : .write
            showIssues = ["dup", "nook", "few"].contains(state)
            #if DEBUG
            seedReview(state)
            #endif
            if mode == .tryIt { tryOrder = state == "solved" ? solvedOrder(id) : Studio2GamesShuffle.shuffled(solvedOrder(id)) }
        default: break
        }
    }

    #if DEBUG
    /// Review content for the write states (Debug builds only; a real build opens an empty form).
    private func seedReview(_ state: String) {
        let route = ["外白渡桥", "外滩源 33 号", "和平饭店", "海关大楼"]
        questions["sort"] = "从北往南，把它们排好。"
        var sort = Studio2GamesContent()
        switch state {
        case "dup": sort.order = ["外白渡桥", "外滩源 33 号", "外白渡桥", "海关大楼"]
        case "few": sort.order = ["外白渡桥"]
        default: sort.order = route
        }
        contents["sort"] = sort
        if state == "nook" {
            questions["qa"] = "海关大楼的钟，三点会敲几下？"
            var qa = Studio2GamesContent()
            qa.options = ["一下", "三下", "十二下"]
            contents["qa"] = qa
        }
    }
    #endif
}
