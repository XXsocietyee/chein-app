import Foundation
import SRCore

/// 本局线索的一行。大字是玩家的答案或线索的内容，小字是站名或谁给的。
public struct StoryClueRow: Identifiable, Equatable, Sendable {
    public let id: String
    /// 圆圈里的字：第几站，或者给线索的那位的第一个字。
    public var mark: String?
    public var title: String?, note: String?

    public static func rows(_ read: StoryToolsRead) -> [StoryClueRow] {
        read.stops.enumerated().filter(\.element.done).map { i, stop in
            StoryClueRow(id: "stop:\(stop.id)", mark: "\(i + 1)", title: clean(stop.answer) ?? clean(stop.pass), note: stop.name)
        } + found(read)
    }

    /// 拿到的线索：开局赢来的那条，加上主题自己的。
    static func found(_ read: StoryToolsRead) -> [StoryClueRow] {
        let won = clean(read.run?.clue).map { [StoryClueRow(id: "run", mark: String(read.pet.name.prefix(1)), title: $0, note: read.pet.name)] } ?? []
        return won + read.clues.compactMap { clue in
            let name = clean(clue.name), text = clean(clue.text), from = clean(clue.from)
            guard name != nil || text != nil else { return nil }
            return StoryClueRow(id: "clue:" + clue.id, mark: (from ?? name).map { String($0.prefix(1)) }, title: text ?? name, note: from ?? (text == nil ? nil : name))
        }
    }
    static func clean(_ text: String?) -> String? {
        let t = text?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return t.isEmpty ? nil : t
    }
}

public struct StoryHintsView: Equatable, Sendable {
    public var stop: String, seen: [String]
    public init?(_ read: StoryToolsRead) {
        guard let at = read.hintStop else { return nil }
        stop = at.name
        seen = (at.hints ?? []).compactMap(StoryClueRow.clean).reduce(into: []) { if !$0.contains($1) { $0.append($1) } }
    }
}

public struct StoryRewardRow: Identifiable, Equatable, Sendable {
    public enum State: Equatable, Sendable { case claimed, got, ahead }
    public let id: Int
    public var number: Int, name: String, state: State
    public static func rows(_ read: StoryToolsRead) -> [StoryRewardRow] {
        read.stops.enumerated().map { i, s in StoryRewardRow(id: s.id, number: i + 1, name: s.name, state: !s.done ? .ahead : s.claimed ? .claimed : .got) }
    }
}

public enum StoryRecordRow: Equatable, Sendable {
    case time(minutes: Int)
    case stops(done: Int, all: Int)
    case answers(first: Int, wrong: Int)
    case photos(Int)

    /// 一次答对、答错几次只有掷骰局服务器记着。没有的主题这一行不出现，不在手机上自己数。
    public static func rows(_ read: StoryToolsRead) -> [StoryRecordRow] {
        [read.seconds.map { .time(minutes: minutes($0)) }, .stops(done: read.done.count, all: read.stops.count),
         read.run.map { .answers(first: $0.tally.first, wrong: $0.tally.wrong) }, .photos(read.photos.count)].compactMap { $0 }
    }
    public static func minutes(_ seconds: Int) -> Int { max(1, Int((Double(seconds) / 60).rounded())) }
}

/// 每走完一站收一枚。四套主题叫法和样子不同，数的是同一样东西。
public struct StoryStamp: Identifiable, Equatable, Sendable {
    public let id: Int
    public var number: Int, name: String, photo: URL?
    /// 第几章，车票上写成几号线。
    public var chapter = 1
    /// 没有照片时用这一章的配图。
    public var cover: URL?
    public static func all(_ read: StoryToolsRead) -> [StoryStamp] {
        var chapters: [String] = []
        for stop in read.stops where !chapters.contains(stop.chapterID) { chapters.append(stop.chapterID) }
        return read.stops.enumerated().filter(\.element.done).map {
            StoryStamp(id: $0.element.id, number: $0.offset + 1, name: $0.element.name, photo: $0.element.photo, chapter: (chapters.firstIndex(of: $0.element.chapterID) ?? 0) + 1,
                       cover: read.covers[$0.element.chapterID])
        }
    }
}

/// 我的状态：三条、雷达、走过几站、一次答对几题。最近几次变化。全是服务器的数；它没记的（行动次数）不出现。
public struct StoryStatusView: Equatable, Sendable {
    public struct Bar: Identifiable, Equatable, Sendable { public var kind: StatKind, value: Int, max: Int, part: Double; public var id: StatKind { kind } }
    public enum Axis: CaseIterable, Sendable { case hp, sta, luck, eye, pace }
    public var bars: [Bar], done: Int, all: Int, first: Int
    /// 最近四次变化，新的在前。服务器没给字的那条不出现。
    public var changes: [String]
    /// 五个角各走到几成，顺序同 `Axis`：生命、体力、幸运、眼力、脚程。
    public var radar: [Double]

    public init?(_ read: StoryToolsRead) {
        guard let run = read.run, let stat = run.stat else { return nil }
        bars = StatKind.allCases.map { Bar(kind: $0, value: stat[$0], max: run.caps[$0], part: run.caps[$0] > 0 ? min(1, Swift.max(0, Double(stat[$0]) / Double(run.caps[$0]))) : 0) }
        done = read.done.count; all = read.stops.count; first = run.tally.first
        changes = Array(run.log.compactMap { StoryClueRow.clean($0.text) }.prefix(4))
        func reach(_ v: Double) -> Double { min(1, Swift.max(0.15, v)) } // 再低也留一点，不然缩成一个点
        radar = bars.map(\.part) + [reach(done > 0 ? Double(first) / Double(done) : 0), reach(Double(done) / Double(Swift.max(1, all)) + 0.15)]
    }

    /// 五边形的一个角，边长 100 的方格里，`part` 1 是最外圈。
    public static func corner(_ i: Int, _ part: Double) -> (x: Double, y: Double) {
        let turn = -Double.pi / 2 + Double(i) * 2 * .pi / 5
        return (50 + cos(turn) * part * 38, 50 + sin(turn) * part * 38)
    }
}

/// 这一趟。
public struct StoryRecapView: Equatable, Sendable {
    public enum Fact: Equatable, Sendable { case stops(done: Int, all: Int), kilometres(String), minutes(Int), first(Int) }
    public enum Chip: Equatable, Sendable { case allFirst, noHint, hints(Int), fullHeart, photos(Int), medal(String) }
    public enum Verdict: Int, Equatable, Sendable { case slow, walked, steady, knows
        /// 分数占满分几成，四档。
        public init(_ part: Double) { self = part >= 0.9 ? .knows : part >= 0.7 ? .steady : part >= 0.4 ? .walked : .slow }
    }
    public struct Score: Equatable, Sendable { public var total: Int, full: Int; public var part: Double { full > 0 ? min(1, max(0, Double(total) / Double(full))) : 0 } }

    public var score: Score?, facts: [Fact], dice: [DieResult], ending: String?, verdict: Verdict?, chips: [Chip]

    public init(_ read: StoryToolsRead) {
        let scores = read.stops.compactMap(\.score), run = read.run, done = read.done
        score = scores.isEmpty ? nil : Score(total: scores.reduce(0, +), full: read.stops.count * 100)
        facts = [.stops(done: done.count, all: read.stops.count), StoryTrip.kilometres(read.kilometres).map(Fact.kilometres),
                 read.seconds.map { .minutes(StoryRecordRow.minutes($0)) }, run.map { .first($0.tally.first) }].compactMap { $0 }
        dice = StoryTrip.dice(run)
        ending = StoryClueRow.clean(read.ending).map { $0.replacingOccurrences(of: #"^结局\s*·\s*"#, with: "", options: .regularExpression) }
        verdict = score.map { Verdict($0.part) }
        // panel-run/recap 只认每站完整的 usedHints、换提示次数和支线记录。
        let hints = done.compactMap(\.hints)
        let count = hints.reduce(0) { $0 + $1.count }
        let confirmed = !done.isEmpty && hints.count == done.count && count == 0
            && run?.swaps == 0 && run?.side?.hints.isEmpty != false
        let hintChip: Chip? = confirmed ? .noHint : (count > 0 && hints.count == done.count ? .hints(count) : nil)
        chips = [run.flatMap { $0.tally.first > 0 && $0.tally.wrong == 0 && confirmed ? .allFirst : nil }, hintChip,
                 run?.stat.flatMap { $0.hp >= run!.caps.hp ? .fullHeart : nil }, read.photos.isEmpty ? nil : .photos(read.photos.count)].compactMap { $0 }
        for medal in read.medals.compactMap(StoryClueRow.clean) where !chips.contains(.medal(medal)) { chips.append(.medal(medal)) }
    }
}

/// 读到哪了。断网看旧的那份；换账号、换局，旧的那份当场收起来，迟到的回应不认。
public struct StoryToolsKeeper: Equatable, Sendable {
    public enum Phase: Equatable, Sendable { case loading, ready, failed }
    public private(set) var phase = Phase.loading, read: StoryToolsRead?
    public private(set) var scope: String, ticket = 0
    public init(scope: String) { self.scope = scope }

    public mutating func begin(scope next: String) -> Int {
        if next != scope { scope = next; read = nil }
        phase = .loading; ticket += 1
        return ticket
    }
    public mutating func finish(_ ticket: Int, _ result: StoryToolsRead?) {
        guard ticket == self.ticket else { return }
        guard let result, result.scope == scope else { phase = .failed; return }
        read = result; phase = .ready
    }
}
