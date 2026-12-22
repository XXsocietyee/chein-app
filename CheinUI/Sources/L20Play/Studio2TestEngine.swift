import CheinRoute
import Foundation

// studio2-test: the author's test run of a Studio2Draft.
//
// A pure value: it takes a draft and nothing else. It has no network client, no data provider, no location manager
// and no clock, so a test run can never write progress, points, check-ins, stamps or usage events, and never reads
// the real location (Studio2TestEngineTests checks this file's imports and symbols).

/// A problem the system can detect in a draft. Nothing here is a judgement of the story.
public enum Studio2TestIssue: String, Sendable, CaseIterable, Equatable {
    case noPlace
    case noText
    case puzzleNoQuestion
    case puzzleNoAnswer
    case forkNowhere
    case unreachable

    /// Issues the run cannot play past. A chapter without a place is played without the walk.
    var blocksRun: Bool { self != .noPlace && self != .unreachable }
}

public struct Studio2TestProblem: Sendable, Equatable {
    public let index: Int
    public let chapterID: String
    public let issues: [Studio2TestIssue]
}

/// How one chapter went in this run.
public struct Studio2TestPassage: Sendable, Equatable {
    public let index: Int
    public let chapterID: String
    public let hadPuzzle: Bool
    public let hints: Int
    public let wrong: Int
    /// A photo or scan puzzle the author marked as passed: nothing judged it.
    public let unchecked: Bool
    public let points: Int
    /// Metres walked to this chapter's place (0 without a place).
    public let legMetres: Double
    /// The same leg along the street grid (`Studio2Place.walkMetres(to:)`): what the route length adds up.
    public let walkMetres: Double
    /// The leg began at the simulated start, not at a place of the story: it is not part of the route.
    public let fromSimulatedStart: Bool
    /// Estimate: walk at `walkMetresPerMinute`, read, and `puzzleMinutes` for a puzzle.
    public let minutes: Int
}

public struct Studio2TestClue: Sendable, Equatable {
    public let title: String
    public let body: String
}

public struct Studio2TestReport: Sendable, Equatable {
    public let passed: Int
    public let total: Int
    /// `Studio2Place.routeMetres` (street grid) of the places walked, leaving out legs from the simulated start.
    public let routeMetres: Double
    public let minutes: Int
    public let problems: [Studio2TestProblem]
    public let passages: [Studio2TestPassage]

    /// Chapters that still need work before the story can be submitted.
    public var chaptersToFix: Int { problems.count }
}

public struct Studio2TestEngine: Sendable, Equatable {
    public enum Phase: Sendable, Equatable {
        /// Before a chapter with a place: the map and the distance.
        case gate
        /// 模拟到达 is moving the avatar along the line.
        case walking
        /// The chapter's text and its puzzle.
        case story
        /// The puzzle was answered (or marked as passed).
        case solved
        /// The chapter ends in a fork: pick a way.
        case choosing
        case finished
    }

    /// Points. The native play code has no points rule (the server scores a real run); these follow the approved
    /// play page: 当前最高 100 解谜分, 10 fewer for each hint seen.
    public static let fullPoints = 100
    public static let hintCost = 10
    /// The simulated start, this far from chapter 1's place. A test never reads the real location.
    public static let startMetres = 320
    public static let walkMetresPerMinute = 80
    public static let readCharactersPerMinute = 300
    public static let puzzleMinutes = 3

    public let draft: Studio2Draft
    public let problems: [Studio2TestProblem]
    public private(set) var index = 0
    public private(set) var phase: Phase = .finished
    /// Metres left to the current place.
    public private(set) var distance = 0
    /// Metres from where the walk starts to the current place.
    public private(set) var leg: Double = 0
    public private(set) var hintsShown = 0
    public private(set) var wrongAnswers = 0
    public private(set) var lastAnswerWrong = false
    public private(set) var unchecked = false
    public private(set) var passages: [Studio2TestPassage] = []
    public private(set) var clues: [Studio2TestClue] = []
    /// Where the current walk starts: the last place visited, nil for the simulated start.
    public private(set) var walkFrom: Studio2Place?
    /// The current leg began at the simulated start.
    public private(set) var legFromSimulatedStart = false
    /// The current leg along the street grid; `leg` stays the straight line for the countdown and the arrival circle.
    public private(set) var walkLeg: Double = 0
    /// Bumped on every chapter entry (also when the same chapter is entered again), so a view or a walk started
    /// for an earlier entry can tell it is stale.
    public private(set) var entry = 0

    public init(draft: Studio2Draft, startAt chapterID: String? = nil) {
        self.draft = draft
        problems = Self.problems(in: draft)
        guard !draft.chapters.isEmpty else { return }
        let start = chapterID.flatMap { id in draft.chapters.firstIndex { $0.id == id } } ?? 0
        jump(to: start)
    }

    // MARK: Reading

    public var isEmpty: Bool { draft.chapters.isEmpty }
    public var chapter: Studio2Chapter? { draft.chapters.indices.contains(index) ? draft.chapters[index] : nil }
    public var puzzle: Studio2Puzzle? { chapter.flatMap(Self.puzzle(in:)) }
    public var fork: [Studio2Choice]? { chapter.flatMap(Self.fork(in:)) }
    public var maxPoints: Int { Self.maxPoints(hints: hintsShown) }
    public var shownHints: [String] { Array((puzzle?.hints ?? []).prefix(hintsShown)) }
    public var hasMoreHints: Bool { hintsShown < (puzzle?.hints.count ?? 0) }
    /// Photo and scan puzzles cannot be judged on a test run.
    public var needsMark: Bool { puzzle.map { $0.kind == .photo || $0.kind == .scan } ?? false }
    public func isPassed(_ index: Int) -> Bool { passages.contains { $0.index == index } }
    /// After this chapter, is there another one to go to (without a fork)?
    public var hasNext: Bool { fork == nil && index + 1 < draft.chapters.count }

    // MARK: Run

    /// 模拟到达 starts.
    public mutating func startWalk() {
        guard phase == .gate else { return }
        phase = .walking
    }

    /// The avatar's place on the line, 0…1, while 模拟到达 runs. Arrives at 1.
    public mutating func walk(progress: Double) {
        guard phase == .walking else { return }
        let p = min(max(progress, 0), 1)
        distance = Int((leg * (1 - p)).rounded())
        if p >= 1 { arrive() }
    }

    /// Inside the arrival circle (the avatar is drawn as arrived before the chapter opens).
    public var insideCircle: Bool { chapter?.place.map { distance <= $0.radius } ?? true }

    public mutating func arrive() {
        guard phase == .gate || phase == .walking, let chapter else { return }
        distance = 0
        phase = .story
        for case let .clue(title, body) in chapter.blocks where !clues.contains(where: { $0.title == title && $0.body == body }) {
            clues.append(Studio2TestClue(title: title, body: body))
        }
    }

    /// 看提示: the next hint, and the highest possible points drop.
    @discardableResult
    public mutating func revealHint() -> String? {
        guard phase == .story, let puzzle, hintsShown < puzzle.hints.count else { return nil }
        hintsShown += 1
        return puzzle.hints[hintsShown - 1]
    }

    /// Text and choice puzzles. A wrong answer stays on the chapter.
    @discardableResult
    public mutating func submit(_ answer: String) -> Bool {
        guard phase == .story, let puzzle, puzzle.kind == .text || puzzle.kind == .choice else { return false }
        if Self.accepts(puzzle, answer) {
            lastAnswerWrong = false
            phase = .solved
            return true
        }
        wrongAnswers += 1
        lastAnswerWrong = true
        return false
    }

    /// Photo and scan puzzles: the author marks the step as passed; the report counts it as unchecked.
    public mutating func markPassed() {
        guard phase == .story, needsMark else { return }
        unchecked = true
        lastAnswerWrong = false
        phase = .solved
    }

    /// Leaves the chapter: to its fork, the next chapter, or the report.
    public mutating func advance() {
        guard phase == .solved || (phase == .story && puzzle == nil) else { return }
        if fork != nil {
            phase = .choosing
            return
        }
        finishChapter()
        let next = index + 1
        if next < draft.chapters.count { enter(next) } else { phase = .finished }
    }

    public mutating func choose(_ choice: Int) {
        guard phase == .choosing || (phase == .story && puzzle == nil), let fork, fork.indices.contains(choice) else { return }
        finishChapter()
        guard let target = fork[choice].chapterID, let next = draft.chapters.firstIndex(where: { $0.id == target }) else {
            phase = .finished
            return
        }
        enter(next)
    }

    /// Tapping a chapter in the stepper.
    public mutating func jump(to target: Int) {
        guard draft.chapters.indices.contains(target) else { return }
        walkFrom = draft.chapters[..<target].last { $0.place != nil }?.place
        enter(target)
    }

    public mutating func restart() {
        let last = entry
        self = Studio2TestEngine(draft: draft)
        entry = last &+ 1
    }

    public var report: Studio2TestReport {
        let route = passages.filter { !$0.fromSimulatedStart }.reduce(0.0) { $0 + $1.walkMetres }
        return Studio2TestReport(
            passed: passages.count,
            total: draft.chapters.count,
            routeMetres: route,
            minutes: passages.reduce(0) { $0 + $1.minutes },
            problems: problems,
            passages: passages
        )
    }

    private mutating func enter(_ target: Int) {
        index = target
        entry &+= 1
        hintsShown = 0
        wrongAnswers = 0
        lastAnswerWrong = false
        unchecked = false
        let chapter = draft.chapters[target]
        if let place = chapter.place {
            // The one studio2 distance (`Studio2Account.swift`), so this route matches the editor's.
            leg = walkFrom.map { $0.metres(to: place) } ?? Double(Self.startMetres)
            legFromSimulatedStart = walkFrom == nil
            walkLeg = walkFrom.map { $0.walkMetres(to: place) } ?? Double(Self.startMetres)
        } else {
            leg = 0
            legFromSimulatedStart = false
            walkLeg = 0
        }
        distance = Int(leg.rounded())
        let blocked = problems.first { $0.index == target }?.issues.contains { $0.blocksRun } ?? false
        if blocked {
            phase = .finished
        } else {
            phase = chapter.place == nil ? .story : .gate
        }
    }

    private mutating func finishChapter() {
        guard let chapter else { return }
        let hadPuzzle = puzzle != nil
        passages.removeAll { $0.index == index }
        passages.append(Studio2TestPassage(
            index: index,
            chapterID: chapter.id,
            hadPuzzle: hadPuzzle,
            hints: hintsShown,
            wrong: wrongAnswers,
            unchecked: unchecked,
            points: hadPuzzle && !unchecked ? maxPoints : 0,
            legMetres: leg,
            walkMetres: walkLeg,
            fromSimulatedStart: legFromSimulatedStart,
            minutes: Self.minutes(chapter, leg: walkLeg)
        ))
        if let place = chapter.place { walkFrom = place }
    }

    // MARK: Rules

    public static func maxPoints(hints: Int) -> Int { max(0, fullPoints - hintCost * max(0, hints)) }

    /// Trimmed, inner spaces collapsed, full-width folded to half-width, case ignored.
    public static func normalized(_ text: String) -> String {
        var scalars = String.UnicodeScalarView()
        for scalar in text.unicodeScalars {
            switch scalar.value {
            case 0xFF01...0xFF5E: scalars.append(Unicode.Scalar(scalar.value - 0xFEE0) ?? scalar)
            case 0x3000: scalars.append(" ")
            default: scalars.append(scalar)
            }
        }
        return String(scalars)
            .lowercased()
            .split(whereSeparator: { $0.isWhitespace })
            .joined(separator: " ")
    }

    public static func accepts(_ puzzle: Studio2Puzzle, _ answer: String) -> Bool {
        let given = normalized(answer)
        guard !given.isEmpty else { return false }
        return puzzle.answers.contains { normalized($0) == given }
    }

    public static func puzzle(in chapter: Studio2Chapter) -> Studio2Puzzle? {
        for case let .puzzle(puzzle) in chapter.blocks { return puzzle }
        return nil
    }

    public static func fork(in chapter: Studio2Chapter) -> [Studio2Choice]? {
        for case let .fork(choices) in chapter.blocks { return choices }
        return nil
    }

    static func text(of block: Studio2Block) -> String {
        switch block {
        case .text(let paragraph): return paragraph.runs.map(\.text).joined()
        case .dialogue(_, let line): return line
        case .clue(_, let body): return body
        default: return ""
        }
    }

    static func hasText(_ chapter: Studio2Chapter) -> Bool {
        chapter.blocks.contains { !text(of: $0).trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
    }

    /// Chapters reachable from chapter 1: the next chapter, or the fork's targets when the chapter ends in a fork.
    static func next(in draft: Studio2Draft, after index: Int) -> [Int] {
        if let fork = fork(in: draft.chapters[index]) {
            return fork.compactMap { choice in choice.chapterID.flatMap { id in draft.chapters.firstIndex { $0.id == id } } }
        }
        return index + 1 < draft.chapters.count ? [index + 1] : []
    }

    public static func problems(in draft: Studio2Draft) -> [Studio2TestProblem] {
        var reached = Set<Int>()
        var queue = draft.chapters.isEmpty ? [] : [0]
        while let current = queue.popLast() {
            guard reached.insert(current).inserted else { continue }
            queue.append(contentsOf: next(in: draft, after: current))
        }
        let ids = Set(draft.chapters.map(\.id))
        return draft.chapters.enumerated().compactMap { offset, chapter in
            var issues: [Studio2TestIssue] = []
            if chapter.place == nil { issues.append(.noPlace) }
            if !hasText(chapter) { issues.append(.noText) }
            if let puzzle = puzzle(in: chapter) {
                if puzzle.question.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { issues.append(.puzzleNoQuestion) }
                if puzzle.kind == .text || puzzle.kind == .choice,
                   !puzzle.answers.contains(where: { !normalized($0).isEmpty }) {
                    issues.append(.puzzleNoAnswer)
                }
            }
            if let fork = fork(in: chapter), fork.isEmpty || fork.contains(where: { $0.chapterID.map { !ids.contains($0) } ?? true }) {
                issues.append(.forkNowhere)
            }
            if !reached.contains(offset) { issues.append(.unreachable) }
            return issues.isEmpty ? nil : Studio2TestProblem(index: offset, chapterID: chapter.id, issues: issues)
        }
    }

    public static func minutes(_ chapter: Studio2Chapter, leg: Double) -> Int {
        let characters = chapter.blocks.reduce(0) { $0 + text(of: $1).count }
        let walk = leg / Double(walkMetresPerMinute)
        let read = Double(characters) / Double(readCharactersPerMinute)
        let solve = Double(puzzle(in: chapter) == nil ? 0 : puzzleMinutes)
        return max(1, Int((walk + read + solve).rounded(.up)))
    }
}
