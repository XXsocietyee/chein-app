import CheinDesign
import CheinRoute
import Combine
import Foundation

// u3 · 12-22: 游玩记录 on `topic-detail` with the account's own runs. Approved row and sheet (zzz-r2-1219f-a.js,
// zz-opt.js `tto-history`); the server sends each run's result and end, not its stops, distance or rank.

/// One ended run of a theme (`api/play/theme/history`). `id` is the session id, which is also the report's `runId`.
public struct L17LiveRun: Sendable, Equatable, Identifiable {
    public enum Result: Sendable, Equatable {
        case cleared, stopped
        /// The name of the ending the player reached.
        case ending(String)
    }

    public let id: Int
    public let result: Result
    public let endedAt: Date?
    /// False when the server sent only a day.
    public let hasTime: Bool
    public let scene: String?
    public let summary: String?

    public init(id: Int, result: Result, endedAt: Date?, hasTime: Bool, scene: String?, summary: String?) {
        self.id = id
        self.result = result
        self.endedAt = endedAt
        self.hasTime = hasTime
        self.scene = scene
        self.summary = summary
    }
}

/// Newest first. `next` is the id to read older runs from; nil at the end.
public struct L17LiveRunPage: Sendable, Equatable {
    public let runs: [L17LiveRun]
    public let next: Int?

    public init(runs: [L17LiveRun], next: Int?) {
        self.runs = runs
        self.next = next
    }
}

/// One row of the sheet.
struct L17RunRow: Identifiable, Equatable {
    let id: Int
    let when: CheinCopy
    let line: CheinCopy
    let won: Bool
    /// What `journey-report` is opened with.
    let report: [String: String]
}

enum L17RunText {
    /// 12月6日 19:40 in the phone's time zone (`CheinZone` rule 1, the same day `PlayThemeRecordsView` shows); the year is
    /// added when it is not this year. A run the server dates by the day only stays on that Beijing day (rule 3).
    static func when(_ run: L17LiveRun, now: Date = Date(), phone: TimeZone = CheinZone.player) -> CheinCopy? {
        guard let date = run.endedAt else { return nil }
        let calendar = CheinZone.calendar(run.hasTime ? phone : CheinZone.beijing)
        let part = calendar.dateComponents([.year, .month, .day, .hour, .minute], from: date)
        guard let year = part.year, let month = part.month, let day = part.day, (1...12).contains(month) else { return nil }
        let other = year != calendar.component(.year, from: now)
        let time = run.hasTime ? String(format: "%02d:%02d", part.hour ?? 0, part.minute ?? 0) : nil
        let name = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"][month - 1]
        let zh = (other ? "\(year)年" : "") + "\(month)月\(day)日" + (time.map { " \($0)" } ?? "")
        let en = "\(name) \(day)" + (other ? ", \(year)" : "") + (time.map { ", \($0)" } ?? "")
        return CheinCopy(zh: zh, en: en)
    }

    static func result(_ result: L17LiveRun.Result) -> CheinCopy {
        switch result {
        case .cleared: CheinCopy(zh: "通关", en: "Cleared")
        case .stopped: CheinCopy(zh: "中途结束", en: "Stopped midway")
        case .ending(let name): CheinCopy(zh: name, en: name)
        }
    }

    static func row(_ run: L17LiveRun, topicID: Int, now: Date = Date(), phone: TimeZone = CheinZone.player) -> L17RunRow {
        let result = result(run.result)
        let rest = [run.scene, run.summary].compactMap { $0?.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty }
        let line = CheinCopy(zh: ([result.zh] + rest).joined(separator: " · "), en: ([result.en] + rest).joined(separator: " · "))
        let when = when(run, now: now, phone: phone)
        // Without an end the result is the title, and the second line keeps what is left.
        let left = rest.joined(separator: " · ")
        return L17RunRow(id: run.id, when: when ?? result, line: when == nil ? CheinCopy(zh: left, en: left) : line,
                         won: run.result != .stopped, report: ["topicId": String(topicID), "runId": String(run.id)])
    }

    /// 2 次 · 最近通关. `more`: the server has older runs that are not read yet.
    static func subtitle(count: Int, more: Bool, last: L17LiveRun, now: Date = Date(), phone: TimeZone = CheinZone.player) -> CheinCopy {
        let number = more ? "\(count)+" : "\(count)"
        let runs = CheinCopy(zh: "\(number) 次", en: count == 1 && !more ? "1 run" : "\(number) runs")
        let tail: CheinCopy? = switch last.result {
        case .cleared: CheinCopy(zh: "最近通关", en: "cleared last time")
        case .stopped: CheinCopy(zh: "最近中途结束", en: "stopped midway last time")
        case .ending: when(last, now: now, phone: phone).map { CheinCopy(zh: "最近 \($0.zh)", en: "last on \($0.en)") }
        }
        guard let tail else { return runs }
        return CheinCopy(zh: "\(runs.zh) · \(tail.zh)", en: "\(runs.en) · \(tail.en)")
    }
}

/// The runs of one theme, owned by its page. Another account starts empty, and a late answer of the old one is dropped.
@MainActor final class L17RunStore: ObservableObject {
    @Published private(set) var runs: [L17LiveRun] = []
    @Published private(set) var next: Int?
    @Published private(set) var readsMore = false
    @Published private(set) var moreFailed = false
    private(set) var topicID = 0
    private var turn = 0

    func clear() {
        turn += 1
        runs = []
        next = nil
        readsMore = false
        moreFailed = false
    }

    /// The first page again. A failed read keeps what is shown: the page itself is loaded, so it says nothing.
    func read(topicID: Int, from data: any L17TopicsData) async {
        guard data.l17SignedIn else { return clear() }
        if self.topicID != topicID { clear() }
        self.topicID = topicID
        turn += 1
        let mine = turn
        readsMore = false
        let answer = await data.l17Runs(topicID: topicID, before: nil)
        guard mine == turn else { return }
        switch answer {
        case .loaded(let page):
            runs = page.runs
            next = page.next
            moreFailed = false
        case .empty: clear()
        case .failed, .loading: break
        }
    }

    func readMore(from data: any L17TopicsData) async {
        guard let next, !readsMore else { return }
        let mine = turn
        readsMore = true
        moreFailed = false
        let answer = await data.l17Runs(topicID: topicID, before: next)
        guard mine == turn else { return }
        readsMore = false
        switch answer {
        case .loaded(let page):
            let known = Set(runs.map(\.id))
            runs += page.runs.filter { !known.contains($0.id) }
            // An answer that leads nowhere ends the list instead of asking for ever.
            self.next = page.next == next ? nil : page.next
        case .empty: self.next = nil
        case .failed, .loading: moreFailed = true
        }
    }
}
