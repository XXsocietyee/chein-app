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
    /// The chapter has a gameplay template.
    public let hadGame: Bool
    /// The author skipped the template in this run (完成 otherwise).
    public let skipped: Bool
    /// Metres walked to this chapter's place (0 without a place).
    public let legMetres: Double
    /// The same leg along the street grid (`Studio2Place.walkMetres(to:)`): what the route length adds up.
    public let walkMetres: Double
    /// The leg began at the simulated start, not at a place of the story: it is not part of the route.
    public let fromSimulatedStart: Bool
    /// Estimate: walk at `walkMetresPerMinute`, read, and the template's minutes (`gameMinutes` when unknown).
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

    /// 已完成: templates played to the end in this run.
    public var completed: Int { passages.filter { $0.hadGame && !$0.skipped }.count }
    /// 已跳过: templates the author skipped.
    public var skipped: Int { passages.filter { $0.hadGame && $0.skipped }.count }

    /// Chapters that still need work before the story can be submitted.
    public var chaptersToFix: Int { problems.count }
}

public struct Studio2TestEngine: Sendable, Equatable {
    public enum Phase: Sendable, Equatable {
        /// Before a chapter with a place: the map and the distance.
        case gate
        /// 模拟到达 is moving the avatar along the line.
        case walking
        /// The chapter's text, and its gameplay card with 开始.
        case story
        /// The template is being played: 完成 or 跳过.
        case playing
        /// The template was completed or skipped (or the chapter has none and was read).
        case solved
        /// The chapter ends in a fork: pick a way.
        case choosing
        case finished
    }

    /// The simulated start, this far from chapter 1's place. A test never reads the real location.
    public static let startMetres = 320
    public static let walkMetresPerMinute = 80
    public static let readCharactersPerMinute = 300
    /// A template without a known length.
    public static let gameMinutes = 3

    public let draft: Studio2Draft
    public let problems: [Studio2TestProblem]
    public private(set) var index = 0
    public private(set) var phase: Phase = .finished
    /// Metres left to the current place.
    public private(set) var distance = 0
    /// Metres from where the walk starts to the current place.
    public private(set) var leg: Double = 0
    /// The template of this chapter was skipped in this run.
    public private(set) var skipped = false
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
    /// The chapter's gameplay template (its first one).
    public var game: Studio2GameRef? { chapter.flatMap(Self.game(in:)) }
    public var fork: [Studio2Choice]? { chapter.flatMap(Self.fork(in:)) }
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

    /// 开始: the template starts. The template itself is played in the games section's player; a test run only
    /// records whether the author went through it.
    public mutating func startGame() {
        guard phase == .story, game != nil else { return }
        phase = .playing
    }

    /// 完成.
    public mutating func completeGame() {
        guard phase == .playing else { return }
        skipped = false
        phase = .solved
    }

    /// 跳过.
    public mutating func skipGame() {
        guard phase == .story || phase == .playing, game != nil else { return }
        skipped = true
        phase = .solved
    }

    /// Leaves the chapter: to its fork, the next chapter, or the report.
    public mutating func advance() {
        guard phase == .solved || (phase == .story && game == nil) else { return }
        if fork != nil {
            phase = .choosing
            return
        }
        finishChapter()
        let next = index + 1
        if next < draft.chapters.count { enter(next) } else { phase = .finished }
    }

    public mutating func choose(_ choice: Int) {
        guard phase == .choosing || (phase == .story && game == nil), let fork, fork.indices.contains(choice) else { return }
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
        skipped = false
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
        let hadGame = game != nil
        passages.removeAll { $0.index == index }
        passages.append(Studio2TestPassage(
            index: index,
            chapterID: chapter.id,
            hadGame: hadGame,
            skipped: hadGame && skipped,
            legMetres: leg,
            walkMetres: walkLeg,
            fromSimulatedStart: legFromSimulatedStart,
            minutes: Self.minutes(chapter, leg: walkLeg)
        ))
        if let place = chapter.place { walkFrom = place }
    }

    // MARK: Rules

    public static func game(in chapter: Studio2Chapter) -> Studio2GameRef? {
        for case let .game(game) in chapter.blocks { return game }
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
        // A puzzle saved before 22 Dec reads as its question (nothing writes a puzzle any more).
        case .puzzle(let puzzle): return puzzle.question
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
        let solve = Double(game(in: chapter).map { $0.minutes ?? gameMinutes } ?? 0)
        return max(1, Int((walk + read + solve).rounded(.up)))
    }
}
