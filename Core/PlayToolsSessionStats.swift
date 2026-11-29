import Foundation

/// mp-journey r3: MP 游玩工具 本局用时 · 当前得分 · 同行者榜 第 N 名 (`pages/play/index.wxml:349-357` `sessStats`), built
/// the way `pages/play/utils/play-hud-overlays.js` `loadSessionStats` / `scoreScreen` build it from
/// `GET /api/orient/scoring/session/{id}` plus the optional `/leaderboard` read.
public enum PlayToolsSessionStats: Equatable {
    /// MP `state: 'loading'`: one static row 本局用时 · 当前得分 …
    case loading
    /// MP `state: 'ok'`. `elapsed` nil hides 本局用时 (MP `wx:if="{{sessStats.elapsed}}"`); `rank` nil leaves 同行者榜
    /// without a value.
    case ready(elapsed: String?, score: String, rank: Int?, provisional: Bool)
    /// MP `state: 'error'`: 暂时没有读到 · 重试.
    case failed

    /// MP `scoreScreen`: the board counts only when it is for the same session; elapsed is the board's own `me.elapsedMs`.
    /// `final` is ended (status 1 or 2) with no open dispute window; anything else is 暂列 (provisional).
    public static func project(score: OrientSessionScore, board: OrientSessionLeaderboard?, now: Date = Date()) -> PlayToolsSessionStats {
        let sameBoard = board.flatMap { $0.sessionID == score.sessionID ? $0 : nil }
        let me = sameBoard?.me
        let ended = score.status == 1 || score.status == 2
        let windowOpen: Bool = {
            guard ended, let deadline = score.disputeWindowDeadline else { return false }
            guard let date = parseDeadline(deadline) else { return true }
            return date > now
        }()
        let rank = me.flatMap { $0.rank > 0 ? $0.rank : nil }
        // MP `scoreScreen` fallback without the board's `me.elapsedMs`: startedAt → now while running,
        // startedAt → endedAt once ended; an ended round without endedAt hides 本局用时.
        let fallbackMs: Int? = {
            guard let start = score.startedAt else { return nil }
            let end: Date? = ended ? score.endedAt : now
            guard let end else { return nil }
            return Int((end.timeIntervalSince(start) * 1000).rounded())
        }()
        let elapsedMs = me?.elapsedMs ?? fallbackMs
        return .ready(elapsed: elapsedMs.map(clock(milliseconds:)), score: points(centi: score.totalCenti),
                      rank: rank, provisional: !(ended && !windowOpen))
    }

    /// MP: `ORIENT_SCORING_DISABLED` / `ORIENT_SCORING_NOT_APPLICABLE` mean scoring is off here, so no row shows (not an error).
    public static func hidesRows(for error: Error) -> Bool {
        guard let failure = error as? OrientSessionFailure else { return false }
        let off: Set<String> = ["ORIENT_SCORING_DISABLED", "ORIENT_SCORING_NOT_APPLICABLE"]
        return off.contains(failure.errorCode ?? "") || off.contains(failure.err ?? "")
    }

    /// MP `points`: centi / 100, whole numbers without decimals, otherwise one decimal (17, 17.5, -3).
    public static func points(centi: Int) -> String {
        let tenths = (Double(centi) / 10).rounded()
        if Int(tenths) % 10 == 0 { return String(Int(tenths) / 10) }
        return String(format: "%.1f", tenths / 10)
    }

    /// MP `play-board-view.js` `clock`: mm:ss, or h:mm:ss from one hour; negative is 00:00.
    public static func clock(milliseconds: Int) -> String {
        guard milliseconds > 0 else { return "00:00" }
        let seconds = milliseconds / 1000
        let hours = seconds / 3600, minutes = (seconds % 3600) / 60, rest = seconds % 60
        let mm = String(format: "%02d", minutes), ss = String(format: "%02d", rest)
        return hours > 0 ? "\(hours):\(mm):\(ss)" : "\(mm):\(ss)"
    }

    /// ISO 8601 or the backend's `yyyy-MM-dd HH:mm:ss` in China time (MP `toTimestamp`).
    static func parseDeadline(_ text: String) -> Date? {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        let iso = ISO8601DateFormatter()
        if let date = iso.date(from: trimmed) { return date }
        iso.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        if let date = iso.date(from: trimmed) { return date }
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone(identifier: "Asia/Shanghai")
        for pattern in ["yyyy-MM-dd HH:mm:ss", "yyyy-MM-dd'T'HH:mm:ss", "yyyy-MM-dd HH:mm", "yyyy/MM/dd HH:mm:ss"] {
            formatter.dateFormat = pattern
            if let date = formatter.date(from: trimmed) { return date }
        }
        return nil
    }
}

/// mp-journey r3: MP 同行者榜 on a city-orientation round (`pages/play/index.js` `openBoard`, mode 1 with an orient session)
/// reads `/api/orient/scoring/session/{id}/leaderboard`; `play-board-view.js` `project` names rows 我 / 同行者 and shows the
/// SCORE points or the ROUTE 已到 / 未到结局 flag, plus mm:ss or 用时待确认.
public struct PlayOrientBoardRow: Equatable, Identifiable {
    public let id: String
    public let rank: Int
    public let mine: Bool
    /// SCORE mode points text (two decimals); nil in ROUTE mode.
    public let scoreText: String?
    public let reachedEnding: Bool
    /// mm:ss; nil is 用时待确认.
    public let elapsed: String?

    public static func rows(_ board: OrientSessionLeaderboard) -> (list: [PlayOrientBoardRow], me: PlayOrientBoardRow?) {
        func item(_ row: OrientSessionLeaderboard.Row) -> PlayOrientBoardRow {
            PlayOrientBoardRow(id: row.rowKey, rank: row.rank, mine: row.mine,
                               scoreText: board.mode == .score ? OrientScoreFormat.centi(row.scoreCenti) : nil,
                               reachedEnding: row.reachedEnding,
                               elapsed: row.elapsedMs.map(PlayToolsSessionStats.clock(milliseconds:)))
        }
        return (board.list.map(item), board.me.map(item))
    }
}
