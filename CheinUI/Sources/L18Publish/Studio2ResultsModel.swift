import CheinRoute
import Foundation

// studio2-results · the rules behind 试玩结果和复测. Pure values and functions, no UI, so they are unit-tested.
// HTML: proto/pages/studio2/zz-studio2-results.js (`P.s2results`), spec handoff/ui2-1222/r2-phones.html #rs.
// Numbers (R2-RULES): the server gives ranges, never counts; anything built on fewer than 5 groups is pending;
// one closed week (Monday to Sunday) at a time; no percentages, averages or rankings.

/// A share of groups, as the server sends it: none · few (below 40 %) · about half (40–69 %) · most (70 % and up),
/// or pending (待积累) when fewer than 5 groups are behind it or behind its remainder.
/// `noData` is for the self-reported facts (left midway, opened the second hint): no group chose to say. It is never
/// ranked or compared, and it is not the same as `none` or `pending`.
public enum Studio2ResultsShare: String, Codable, Sendable, CaseIterable {
    case pending, noData, none, few, half, most

    /// Order of the readable shares; nil for pending and noData, which are never compared.
    public var rank: Int? {
        switch self {
        case .pending, .noData: return nil
        case .none: return 0
        case .few: return 1
        case .half: return 2
        case .most: return 3
        }
    }

    public var isReadable: Bool { rank != nil }

    /// Filled steps of the three-step meter.
    public var steps: Int {
        switch self {
        case .pending, .noData, .none: return 0
        case .few: return 1
        case .half: return 2
        case .most: return 3
        }
    }

    /// Road width as a part of the road column (the HTML's 46 / 25 / 9 / 3 of 92 pt). Pending is 0: dotted line only.
    public var roadWidth: Double {
        switch self {
        case .pending, .noData: return 0
        case .none: return 3.0 / 92
        case .few: return 9.0 / 92
        case .half: return 25.0 / 92
        case .most: return 46.0 / 92
        }
    }

    public func word(en: Bool) -> String {
        switch self {
        case .pending: return en ? "Pending" : "待积累"
        case .noData: return en ? "Nobody said" : "没人说"
        case .none: return en ? "None" : "没有"
        case .few: return en ? "Few" : "少数"
        case .half: return en ? "About half" : "一半左右"
        case .most: return en ? "Most" : "多数"
        }
    }

    /// The next band up: the default goal of a re-test.
    public var nextUp: Studio2ResultsShare {
        switch self {
        case .pending, .noData, .none: return .few
        case .few: return .half
        case .half, .most: return .most
        }
    }
}

/// A number of groups, as a range.
public enum Studio2ResultsGroups: String, Codable, Sendable, CaseIterable {
    case under5, from5, from10, from25, from100

    public var isPending: Bool { self == .under5 }

    public func text(en: Bool) -> String {
        switch self {
        case .under5: return en ? "Under 5 groups" : "不到 5 组"
        case .from5: return en ? "5–9 groups" : "5–9 组"
        case .from10: return en ? "10–24 groups" : "10–24 组"
        case .from25: return en ? "25–99 groups" : "25–99 组"
        case .from100: return en ? "100+ groups" : "100 组以上"
        }
    }
}

/// One chapter (scene) of one closed week. Every field is a range or pending.
public struct Studio2ResultsChapterStats: Codable, Equatable, Sendable {
    public var chapterID: String
    public var passed: Studio2ResultsShare
    /// Nil for a game nobody can get wrong (a sealed note, a coin flip): the row is left out.
    public var wrong: Studio2ResultsShare?
    /// Stayed over 120 seconds.
    public var slow: Studio2ResultsShare
    /// Left midway. Self-reported: known only from groups that chose to say (`noData` when none did).
    public var left: Studio2ResultsShare
    /// Opened the second hint. Self-reported, like `left`.
    public var deepHint: Studio2ResultsShare

    public init(chapterID: String, passed: Studio2ResultsShare = .pending, wrong: Studio2ResultsShare? = .pending, slow: Studio2ResultsShare = .pending, left: Studio2ResultsShare = .pending, deepHint: Studio2ResultsShare = .pending) {
        self.chapterID = chapterID
        self.passed = passed
        self.wrong = wrong
        self.slow = slow
        self.left = left
        self.deepHint = deepHint
    }
}

/// One version's latest closed week.
public struct Studio2ResultsWeek: Codable, Equatable, Sendable {
    public var version: Int
    /// The week's Monday, `yyyy-MM-dd`. The week starts Monday 00:00 UTC (08:00 in China); the page shows the dates
    /// as they are. The current week is never sent.
    public var monday: String
    /// How many groups started, as a range.
    public var started: Studio2ResultsGroups
    /// The share of the started groups that finished.
    public var finished: Studio2ResultsShare
    public var chapters: [Studio2ResultsChapterStats]

    public init(version: Int, monday: String, started: Studio2ResultsGroups, finished: Studio2ResultsShare, chapters: [Studio2ResultsChapterStats]) {
        self.version = version
        self.monday = monday
        self.started = started
        self.finished = finished
        self.chapters = chapters
    }
}

/// The three things an author may change in a chapter, one at a time. A gameplay template is never edited inside a
/// story (owner, 22 Dec): 玩法 swaps the chapter's template, it never touches the question or hints inside it.
public enum Studio2ResultsChange: String, Codable, Sendable, CaseIterable, Identifiable {
    case story, game, place

    public var id: String { rawValue }

    /// Plans saved before 22 Dec may hold `question` or `hint`: they read as 玩法.
    public init(from decoder: Decoder) throws {
        let raw = try decoder.singleValueContainer().decode(String.self)
        self = Studio2ResultsChange(rawValue: raw) ?? .game
    }

    /// Whether `raw` is a choice from before 22 Dec (question, hint).
    static func isLegacy(_ raw: String) -> Bool { Studio2ResultsChange(rawValue: raw) == nil }

    public func word(en: Bool) -> String {
        switch self {
        case .story: return en ? "Story" : "故事"
        case .game: return en ? "Gameplay" : "玩法"
        case .place: return en ? "Place" : "地点"
        }
    }

    public var symbol: String {
        switch self {
        case .story: return "text.alignleft"
        case .game: return "dice"
        case .place: return "mappin.and.ellipse"
        }
    }

    /// The gameplay template the chapter refers to, if any.
    public static func gameRef(in chapter: Studio2Chapter?) -> Studio2GameRef? {
        chapter?.blocks.lazy.compactMap { block -> Studio2GameRef? in
            if case .game(let ref) = block { return ref }
            return nil
        }.first
    }

    /// What this change touches in a chapter, for the before / after pair: the chapter's text, the place's name,
    /// or the gameplay template's name (only its name: nothing from inside the template).
    public func text(in chapter: Studio2Chapter?, en: Bool) -> String {
        guard let chapter else { return "" }
        switch self {
        case .story:
            return chapter.blocks.compactMap { block -> String? in
                if case .text(let paragraph) = block { return paragraph.runs.map(\.text).joined() }
                return nil
            }.filter { !$0.isEmpty }.joined(separator: "\n")
        case .place:
            return chapter.place?.name ?? ""
        case .game:
            // The template's name. Older drafts without a `.game` block fall back to their puzzle's kind.
            if let ref = Studio2ResultsChange.gameRef(in: chapter) { return ref.title }
            let kind = chapter.blocks.lazy.compactMap { block -> Studio2Puzzle.Kind? in
                if case .puzzle(let p) = block { return p.kind }
                return nil
            }.first
            switch kind {
            case .text?: return en ? "Text answer" : "文字作答"
            case .choice?: return en ? "Multiple choice" : "选择题"
            case .photo?: return en ? "Photo" : "拍照"
            case .scan?: return en ? "Scan" : "扫码"
            case nil: return ""
            }
        }
    }
}

/// A re-test: what was seen, the one thing changed, the version that carries the change, the goal, and whether the
/// author has settled it. Kept on the device until the server stores it.
public struct Studio2ResultsPlan: Codable, Equatable, Sendable, Identifiable {
    public var id: String
    public var chapterID: String
    /// Observation: the version and pass share that prompted the change.
    public var observedVersion: Int
    public var observed: Studio2ResultsShare
    public var change: Studio2ResultsChange
    public var beforeText: String
    /// Filled from the draft when the comparison opens, if the plan has none yet.
    public var afterText: String?
    /// 玩法 only: the template pictures before and after (URLs), nil when the template has none.
    public var beforeCover: String?
    public var afterCover: String?
    public var targetVersion: Int
    public var goal: Studio2ResultsShare
    public var resolved: Bool

    public init(id: String = UUID().uuidString, chapterID: String, observedVersion: Int, observed: Studio2ResultsShare, change: Studio2ResultsChange, beforeText: String, afterText: String? = nil, beforeCover: String? = nil, afterCover: String? = nil, targetVersion: Int, goal: Studio2ResultsShare, resolved: Bool = false) {
        self.id = id
        self.chapterID = chapterID
        self.observedVersion = observedVersion
        self.observed = observed
        self.change = change
        self.beforeText = beforeText
        self.afterText = afterText
        self.beforeCover = beforeCover
        self.afterCover = afterCover
        self.targetVersion = targetVersion
        self.goal = goal
        self.resolved = resolved
    }

    private enum CodingKeys: String, CodingKey {
        case id, chapterID, observedVersion, observed, change, beforeText, afterText, beforeCover, afterCover, targetVersion, goal, resolved
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id)
        chapterID = try c.decode(String.self, forKey: .chapterID)
        observedVersion = try c.decode(Int.self, forKey: .observedVersion)
        observed = try c.decode(Studio2ResultsShare.self, forKey: .observed)
        let raw = try c.decode(String.self, forKey: .change)
        change = Studio2ResultsChange(rawValue: raw) ?? .game
        // An old question / hint text came from inside a template: it is not shown as a 玩法 before / after.
        let legacy = Studio2ResultsChange.isLegacy(raw)
        beforeText = try legacy ? "" : c.decode(String.self, forKey: .beforeText)
        afterText = try legacy ? nil : c.decodeIfPresent(String.self, forKey: .afterText)
        beforeCover = try c.decodeIfPresent(String.self, forKey: .beforeCover)
        afterCover = try c.decodeIfPresent(String.self, forKey: .afterCover)
        targetVersion = try c.decode(Int.self, forKey: .targetVersion)
        goal = try c.decode(Studio2ResultsShare.self, forKey: .goal)
        resolved = try c.decode(Bool.self, forKey: .resolved)
    }
}

public enum Studio2ResultsHeadline: Equatable, Sendable {
    /// Nothing readable yet, or no single finding (three or more chapters tie for lowest).
    case unknown
    /// Every readable chapter is passed by most groups.
    case even
    /// One chapter has the lowest share (index into the draft's chapters).
    case stuck(Int)
    /// Two chapters tie for the lowest share.
    case pair(Int, Int)
}

public enum Studio2ResultsVerdict: Equatable, Sendable {
    /// Either side is pending: no verdict.
    case pending
    /// Both sides read the same range: no comparison can be made.
    case same
    case reached
    case notReached
}

public enum Studio2Results {
    /// A chapter's pass share in a week. Pending when the week started with fewer than 5 groups, when the server
    /// says so, or when the server sent nothing for the chapter. Never derived from the other chapters.
    public static func passed(_ week: Studio2ResultsWeek?, chapterID: String) -> Studio2ResultsShare {
        fact(week, chapterID: chapterID, \.passed)
    }

    public static func fact(_ week: Studio2ResultsWeek?, chapterID: String, _ key: KeyPath<Studio2ResultsChapterStats, Studio2ResultsShare>) -> Studio2ResultsShare {
        guard let week, !week.started.isPending,
              let stats = week.chapters.first(where: { $0.chapterID == chapterID }) else { return .pending }
        return stats[keyPath: key]
    }

    /// The answered-wrong share, or nil when the chapter's game cannot be answered wrong (the row is left out).
    /// Pending when the week started with fewer than 5 groups or the server sent nothing for the chapter.
    public static func wrong(_ week: Studio2ResultsWeek?, chapterID: String) -> Studio2ResultsShare? {
        guard let week, let stats = week.chapters.first(where: { $0.chapterID == chapterID }) else { return .pending }
        guard let value = stats.wrong else { return nil }
        return week.started.isPending ? .pending : value
    }

    /// The share of started groups that finished; pending when fewer than 5 started.
    public static func finished(_ week: Studio2ResultsWeek?) -> Studio2ResultsShare {
        guard let week, !week.started.isPending else { return .pending }
        return week.finished
    }

    public static func started(_ week: Studio2ResultsWeek?) -> Studio2ResultsGroups {
        week?.started ?? .under5
    }

    /// The finding, by rule: the chapter with the lowest share, two equal lowest, or nothing readable yet.
    public static func headline(_ week: Studio2ResultsWeek?, chapterIDs: [String]) -> Studio2ResultsHeadline {
        let ranks = chapterIDs.enumerated().compactMap { index, id in passed(week, chapterID: id).rank.map { (index, $0) } }
        guard let low = ranks.map(\.1).min() else { return .unknown }
        if low == Studio2ResultsShare.most.rank { return .even }
        let at = ranks.filter { $0.1 == low }.map(\.0)
        switch at.count {
        case 1: return .stuck(at[0])
        case 2: return .pair(at[0], at[1])
        default: return .unknown
        }
    }

    /// The chapters to emphasise in the list.
    public static func lows(_ headline: Studio2ResultsHeadline) -> Set<Int> {
        switch headline {
        case .stuck(let a): return [a]
        case .pair(let a, let b): return [a, b]
        case .unknown, .even: return []
        }
    }

    public static func headlineText(_ headline: Studio2ResultsHeadline, count: Int, en: Bool) -> String {
        switch headline {
        case .stuck(let a):
            return en ? "Stuck at chapter \(a + 1)" : "卡在第 \(a + 1) 章"
        case .pair(let a, let b):
            if b == a + 1, b == count - 1 { return en ? "The last two are harder" : "后两章难一点" }
            if a == 0, b == 1 { return en ? "The first two are harder" : "前两章难一点" }
            return en ? "Chapters \(a + 1) and \(b + 1) are harder" : "第 \(a + 1)、\(b + 1) 章难一点"
        case .even:
            return en ? "Most groups passed every chapter" : "各章多数通过"
        case .unknown:
            return en ? "Too early to tell" : "还看不出来"
        }
    }

    /// The closed week as a range: 12月7日–13日 · 11月30日–12月6日 · Dec 7–13 · Nov 30 – Dec 6.
    /// Nil when `monday` is not a `yyyy-MM-dd` date.
    public static func weekText(_ monday: String, en: Bool) -> String? {
        let parts = monday.split(separator: "-").compactMap { Int($0) }
        guard parts.count == 3 else { return nil }
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC") ?? calendar.timeZone
        guard let start = calendar.date(from: DateComponents(year: parts[0], month: parts[1], day: parts[2])),
              let end = calendar.date(byAdding: .day, value: 6, to: start) else { return nil }
        let a = calendar.dateComponents([.month, .day], from: start)
        let b = calendar.dateComponents([.month, .day], from: end)
        guard let am = a.month, let ad = a.day, let bm = b.month, let bd = b.day else { return nil }
        if en {
            let names = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]
            return am == bm ? "\(names[am - 1]) \(ad)–\(bd)" : "\(names[am - 1]) \(ad) – \(names[bm - 1]) \(bd)"
        }
        return am == bm ? "\(am)月\(ad)日–\(bd)日" : "\(am)月\(ad)日–\(bm)月\(bd)日"
    }

    /// The version control's label: 第 N 版 up to three versions, vN from four up so five fit beside the back button.
    public static func versionLabel(_ v: Int, count: Int, en: Bool) -> String {
        en || count >= 4 ? "v\(v)" : "第 \(v) 版"
    }

    /// The line under the headline: the week, after 开局不到 5 组 when the week started with fewer than 5 groups.
    public static func subline(_ week: Studio2ResultsWeek, en: Bool) -> String {
        let range = weekText(week.monday, en: en) ?? week.monday
        guard week.started.isPending else { return range }
        return (en ? "Under 5 groups started · " : "开局不到 5 组 · ") + range
    }

    /// Before and after. Different ranges are the only basis for a comparison; a pending (or noData) side gives no verdict.
    public static func verdict(before: Studio2ResultsShare, after: Studio2ResultsShare, goal: Studio2ResultsShare) -> Studio2ResultsVerdict {
        guard let b = before.rank, let a = after.rank else { return .pending }
        if a == b { return .same }
        if a > b, let g = goal.rank, a >= g { return .reached }
        return .notReached
    }

    /// Road widths, top to bottom: start, each chapter, finish. Parts of the road column; 0 is the dotted line.
    public static func roadWidths(_ week: Studio2ResultsWeek?, chapterIDs: [String]) -> [Double] {
        let chapters = chapterIDs.map { passed(week, chapterID: $0).roadWidth }
        let start = started(week).isPending ? 0 : Studio2ResultsShare.most.roadWidth
        // The finish is its own share, and never wider than the last chapter.
        let done = finished(week).roadWidth
        let last = chapters.last.flatMap { $0 > 0 ? $0 : nil } ?? done
        let finish = min(done, last)
        return [start] + chapters + [finish]
    }
}
