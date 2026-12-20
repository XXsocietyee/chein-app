import CheinDesign
import CheinRoute
import SwiftUI

// MARK: - Live data seam for `club-live-board` (队伍状态)
//
// The app registers a provider (App/CheinDataL09ClubOfficeLiveBoard.swift) that reads the director projection
// (`api/game/session/view?perspective=CLUB`) for the session the director opened. Previews keep the prototype's four
// teams (`proto/pages/clubs-b/club-live-board.js` TEAMS); live never shows them.

/// Where a team is (`ST` in club-live-board.js): 未出发 / 在路上 / 答题中 / 已完成, plus 暂停 for a paused team.
public enum L09BoardTeamState: String, Sendable, Equatable {
    case notStarted
    case moving
    case answering
    case finished
    case paused
}

public struct L09BoardTeam: Sendable, Equatable, Identifiable {
    public let id: String
    public let name: String
    public let state: L09BoardTeamState
    /// Stops finished.
    public let done: Int
    /// The server's stop count for this team (nil when unknown).
    public let total: Int?
    /// 第 4 站 · 邮政大楼 / 已到终点 / 集合点 (nil when the server sent no node name).
    public let whereText: String?
    /// 1:12:25 elapsed, server text.
    public let elapsedText: String?
    public let memberCount: Int?
    /// 1 分钟前 (time since the last update), server text.
    public let updatedText: String?
    /// The issue the server flags (blocked reason).
    public let issue: String?

    public init(id: String, name: String, state: L09BoardTeamState, done: Int, total: Int?, whereText: String?,
                elapsedText: String?, memberCount: Int?, updatedText: String?, issue: String?) {
        self.id = id
        self.name = name
        self.state = state
        self.done = done
        self.total = total
        self.whereText = whereText
        self.elapsedText = elapsedText
        self.memberCount = memberCount
        self.updatedText = updatedText
        self.issue = issue
    }
}

public struct L09LiveBoard: Sendable, Equatable {
    /// 外滩夜行 · 霓虹拾光.
    public let title: String?
    /// RUNNING / PAUSED / FINISHED … the session status code.
    public let running: Bool
    public let ended: Bool
    /// One glyph per stop for the seal row (first character of each stop name; numbers when unnamed).
    public let stopGlyphs: [String]
    public let teams: [L09BoardTeam]
    public let checkedIn: Int?
    public let expected: Int?

    public init(title: String?, running: Bool, ended: Bool, stopGlyphs: [String], teams: [L09BoardTeam],
                checkedIn: Int?, expected: Int?) {
        self.title = title
        self.running = running
        self.ended = ended
        self.stopGlyphs = stopGlyphs
        self.teams = teams
        self.checkedIn = checkedIn
        self.expected = expected
    }
}

@MainActor public protocol L09LiveBoardData: AnyObject {
    /// The director projection for `activityID` mapped to the board; `.failed(L09LoadMessage.*)` on refusal.
    func l09LiveBoard(activityID: Int) async -> CheinLoad<L09LiveBoard>
}

enum L09LiveBoardFixture {
    static let glyphs = ["外", "礼", "上", "邮", "四", "乍", "苏", "天"]
    static let faces = ["clubs-b/memoji-1.webp", "clubs-b/memoji-2.webp", "clubs-b/memoji-3.webp", "avatar.jpg",
                        "city-camera.jpg", "flavor-tour.jpg", "treasure-hunter.jpg", "clubs-b/d_profile.webp"]

    /// Preview only — the prototype's TEAMS in its order (二队 · 三队 · 一队 · 四队).
    static let board = L09LiveBoard(
        title: "外滩夜行 · 霓虹拾光",
        running: true,
        ended: false,
        stopGlyphs: glyphs,
        teams: [
            L09BoardTeam(id: "t2", name: "二队 · 霓虹", state: .answering, done: 3, total: 8, whereText: "第 4 站 · 邮政大楼",
                         elapsedText: "1:12:25", memberCount: 4, updatedText: "1 分钟前", issue: nil),
            L09BoardTeam(id: "t3", name: "三队 · 苏河", state: .moving, done: 2, total: 8, whereText: "第 3 站 · 上海大厦",
                         elapsedText: "1:04:29", memberCount: 5, updatedText: "1 分钟前", issue: nil),
            L09BoardTeam(id: "t1", name: "一队 · 梧桐", state: .finished, done: 8, total: 8, whereText: "已到终点",
                         elapsedText: "1:58:46", memberCount: 3, updatedText: "1 分钟前", issue: nil),
            L09BoardTeam(id: "t4", name: "四队 · 夜灯", state: .notStarted, done: 0, total: 8, whereText: "集合点",
                         elapsedText: nil, memberCount: 4, updatedText: nil, issue: nil)
        ],
        checkedIn: 16,
        expected: 18
    )
}
