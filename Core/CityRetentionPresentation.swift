import Foundation

// r17-L16 pure presentation rules shared with the mini-program: the spoiler-free grid text, the streak row,
// funnel rates and festival days. No I/O.

public enum DailyGridFormatter {
    public static let days = 7

    public static func symbol(_ cell: DailyGridCell) -> String {
        switch cell {
        case .hit: return "🟩"
        case .miss: return "🟥"
        case .blank: return "⬜"
        }
    }

    /// Exactly seven cells, Monday first. Missing days are blank; extra cells are dropped.
    public static func normalized(_ cells: [DailyGridCell]) -> [DailyGridCell] {
        let head = Array(cells.prefix(days))
        return head + Array(repeating: .blank, count: days - head.count)
    }

    public static func row(_ cells: [DailyGridCell]) -> String {
        normalized(cells).map(symbol).joined()
    }

    /// Same text as the server's `grid.text`: `城瘾日课 #7 · 连签3周` then the row.
    public static func text(no: Int, streak: Int, cells: [DailyGridCell]) -> String {
        "城瘾日课 #\(max(0, no)) · 连签\(max(0, streak))周\n" + row(cells)
    }

    /// The server text when it sent one; otherwise the same format built locally. Never the question or the answer.
    public static func shareText(_ grid: DailyGrid, no: Int) -> String {
        grid.text.isEmpty ? text(no: no, streak: grid.streak, cells: grid.cells) : grid.text
    }
}

public enum RetentionStreakFormatter {
    public static let weeksShown = 8

    /// `❄ 1/2`.
    public static func freezeText(_ streak: RetentionStreak) -> String {
        "❄ \(streak.freezes)/\(streak.freezeMax)"
    }

    /// The last eight weeks, oldest first. Weeks the server did not send are nil (drawn empty, not as a miss).
    public static func row(_ streak: RetentionStreak) -> [RetentionWeekState?] {
        let tail = streak.weeks.suffix(weeksShown).map { Optional($0.state) }
        return Array(repeating: nil, count: weeksShown - tail.count) + tail
    }

    public static func symbol(_ state: RetentionWeekState?) -> String {
        switch state {
        case .done?: return "🟩"
        case .frozen?: return "❄"
        case .miss?: return "⬜"
        case .open?: return "◻︎"
        case nil: return "·"
        }
    }
}

public enum AuthorFunnelFormatter {
    /// Whole percent, or nil when there is nothing to divide by.
    public static func percent(_ part: Int, of whole: Int) -> String? {
        guard whole > 0, part >= 0 else { return nil }
        return "\(Int((Double(min(part, whole)) / Double(whole) * 100).rounded()))%"
    }

    /// The stop after which most runs stopped. Nil when no stop lost a run.
    public static func largestDrop(_ funnel: AuthorFunnel) -> Int? {
        guard let node = funnel.nodes.max(by: { ($0.dropAfter, -$0.order) < ($1.dropAfter, -$1.order) }), node.dropAfter > 0 else { return nil }
        return node.nodeID
    }
}

/// Festival days in Asia/Shanghai as `M/d`, so the calendar reads the same in either app language.
public enum FestivalCalendarFormatter {
    public static let timeZone = TimeZone(identifier: "Asia/Shanghai") ?? TimeZone(secondsFromGMT: 8 * 3600) ?? .current

    public static func monthDay(_ date: Date) -> String {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        let parts = calendar.dateComponents([.month, .day], from: date)
        return "\(parts.month ?? 0)/\(parts.day ?? 0)"
    }

    /// `2/17–2/21` for `[2027-02-17, 2027-02-22)`. Nil when the window does not parse.
    public static func dayRange(_ window: FestivalWindow) -> String? {
        guard let days = window.days else { return nil }
        let first = monthDay(days.first), last = monthDay(days.last)
        return first == last ? first : first + "–" + last
    }

    /// Whole days left in the active window, rounded up. Nil without `endsInSec`.
    public static func daysLeft(_ window: FestivalWindow) -> Int? {
        window.endsInSec.map { max(0, ($0 + 86_399) / 86_400) }
    }
}
