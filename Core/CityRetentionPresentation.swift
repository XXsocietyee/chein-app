import Foundation

// r17-L16 pure presentation rules shared with the mini-program: the spoiler-free grid text, the streak row,
// funnel rates, the AUTHOR_CLEAR_REQUIRED refusal, the 「遇到问题」 ticket text, header clocks and the
// story ↔ game crossfade. No I/O.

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

/// §6: the server refuses an author publish until the author has finished the route once.
public enum AuthorClearRequirement {
    public static let code = "AUTHOR_CLEAR_REQUIRED"
    public static let defaultMessage = "请先自己完整玩一遍这条路线再发布"

    /// The refusal message when the envelope carries `data.code == AUTHOR_CLEAR_REQUIRED`; nil for any other answer.
    public static func message(in envelope: PlayWireValue) -> String? {
        guard envelope["code"].tolerantInteger != 200,
              envelope["data"]["code"].text?.trimmingCharacters(in: .whitespacesAndNewlines) == code else { return nil }
        let message = envelope["msg"].text?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return message.isEmpty ? defaultMessage : message
    }
}

/// §7 「遇到问题」 in play: one sentence goes to play feedback and, with the route ids attached, to a consult ticket.
public enum PlayIssueReport {
    public static let ticketType = "consult"
    public static let maxContent = PostGameFeedbackDraft.maxContent

    public static func categoryName(_ category: PostGameFeedbackCategory) -> String {
        switch category {
        case .place: return "地点"
        case .question: return "题目"
        case .other: return "其他"
        }
    }

    /// `【遇到问题·地点】text` then `topicId=… chapterId=… nodeId=…` for the ids that are known.
    public static func ticketContent(category: PostGameFeedbackCategory, text: String, topicID: Int?, chapterID: Int?, nodeID: Int?) -> String {
        let body = String(String.UnicodeScalarView(text.trimmingCharacters(in: .whitespacesAndNewlines).unicodeScalars.prefix(maxContent)))
        let pairs: [(String, Int?)] = [("topicId", topicID), ("chapterId", chapterID), ("nodeId", nodeID)]
        let ids = pairs.compactMap { pair -> String? in
            guard let value = pair.1, value > 0 else { return nil }
            return "\(pair.0)=\(value)"
        }
        let head = "【遇到问题·\(categoryName(category))】" + body
        return ids.isEmpty ? head : head + "\n" + ids.joined(separator: " ")
    }
}

/// JourneyRpg.clocks for the play header: small rings, at most three, never covering the bar's own controls.
public enum PlayHeaderClocks {
    public static let maximumShown = 3

    public static func shown(_ clocks: [CharacterRpgClock]) -> [CharacterRpgClock] {
        Array(clocks.filter { $0.segments > 0 }.prefix(maximumShown))
    }

    public static func fraction(_ clock: CharacterRpgClock) -> Double {
        guard clock.segments > 0 else { return 0 }
        return min(1, max(0, Double(clock.value) / Double(clock.segments)))
    }
}

/// Story ↔ full-screen game: a short crossfade, or an instant switch when Reduce Motion is on.
public enum StoryGameTransition {
    public static let crossfadeSeconds = 0.25

    public static func duration(reduceMotion: Bool) -> Double {
        reduceMotion ? 0 : crossfadeSeconds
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
