import Foundation

/// MP `pages/play/utils/play-hud-overlays.js` `scoreScreen`: the 本局成绩 overlay built from
/// `GET /api/orient/scoring/session/{id}` plus the optional same-session `/leaderboard`.
public struct PlayScoreScreen: Equatable {
    public struct Row: Equatable, Identifiable {
        public let id: String
        /// Dimension label key suffix (`TASK`, `PUZZLE`, …) or `wait` for 照片 × N 审核中.
        public let dimension: String
        /// TASK × N when more than one timeline row scored the task dimension; photos waiting for review for `wait`.
        public let count: Int
        /// Signed points (+17, -3); nil for the waiting row.
        public let value: String?
    }
    public struct BoardRow: Equatable, Identifiable {
        public let id: String
        public let rank: Int
        public let mine: Bool
        public let time: String?
        public let score: String
    }
    public let sessionID: Int
    /// 最终名次 (ended and no open dispute window) vs 暂列.
    public let final: Bool
    public let rank: Int?
    public let total: String
    public let elapsed: String?
    public let done: Int?
    public let nodes: Int?
    public let rows: [Row]
    public let board: [BoardRow]
    public let canDispute: Bool

    /// MP `DIMENSION_LABEL` order.
    public static let dimensions = ["TASK", "PUZZLE", "BONUS", "PENALTY", "ADJUSTMENT"]

    public static func project(score: OrientSessionScore, board: OrientSessionLeaderboard?, done: Int?, nodes: Int?,
                               now: Date = Date()) -> PlayScoreScreen {
        let sameBoard = board.flatMap { $0.sessionID == score.sessionID ? $0 : nil }
        let ended = score.status == 1 || score.status == 2
        let windowOpen: Bool = {
            guard ended, let deadline = score.disputeWindowDeadline else { return false }
            guard let date = PlayToolsSessionStats.parseDeadline(deadline) else { return true }
            return date > now
        }()
        var rows: [Row] = []
        for key in dimensions {
            guard let centi = score.byDimension[key], centi != 0 else { continue }
            let count = score.timeline.filter { row in
                if case .object(let fields) = row, case .string(let dimension)? = fields["dimension"] { return dimension == key }
                return false
            }.count
            let value = PlayToolsSessionStats.points(centi: centi)
            rows.append(Row(id: key, dimension: key, count: key == "TASK" && count > 1 ? count : 0,
                            value: (value.hasPrefix("-") ? "" : "+") + value))
        }
        if let pending = score.pendingReviewCount, pending > 0 {
            rows.append(Row(id: "wait", dimension: "wait", count: pending, value: nil))
        }
        let me = sameBoard?.me
        let fallbackMs: Int? = {
            guard let start = score.startedAt else { return nil }
            let end: Date? = ended ? score.endedAt : now
            guard let end else { return nil }
            return Int((end.timeIntervalSince(start) * 1000).rounded())
        }()
        let elapsedMs = me?.elapsedMs ?? fallbackMs
        let disputed = score.disputes.contains { row in
            if case .object(let fields) = row { return fields["status"]?.exactInteger == 0 }
            return false
        }
        return PlayScoreScreen(
            sessionID: score.sessionID, final: ended && !windowOpen,
            rank: me.flatMap { $0.rank > 0 ? $0.rank : nil },
            total: PlayToolsSessionStats.points(centi: score.totalCenti),
            elapsed: elapsedMs.map(PlayToolsSessionStats.clock(milliseconds:)),
            done: done, nodes: nodes, rows: rows,
            board: (sameBoard?.list ?? []).prefix(5).map {
                BoardRow(id: $0.rowKey, rank: $0.rank, mine: $0.mine,
                         time: $0.elapsedMs.map(PlayToolsSessionStats.clock(milliseconds:)),
                         score: PlayToolsSessionStats.points(centi: $0.scoreCenti))
            },
            canDispute: windowOpen && !disputed)
    }
}
