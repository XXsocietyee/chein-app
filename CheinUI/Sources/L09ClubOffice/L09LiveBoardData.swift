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
    /// 20:46 — when the session ended (server text; nil when unknown).
    public let endedAt: String?
    /// The session's theme (server `topicId`), so the title opens that theme; nil when the read carries none.
    public let topicID: Int?
    /// The stop names in order (the team view's 站点 list); empty when the read carries none.
    public let stopNames: [String]

    public init(title: String?, running: Bool, ended: Bool, stopGlyphs: [String], teams: [L09BoardTeam],
                checkedIn: Int?, expected: Int?, endedAt: String? = nil, topicID: Int? = nil, stopNames: [String] = []) {
        self.endedAt = endedAt
        self.topicID = topicID
        self.stopNames = stopNames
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
        expected: 18,
        stopNames: stopNames
    )

    /// Preview only — the prototype's STOPS.
    static let stopNames = ["外白渡桥", "礼查饭店", "上海大厦", "邮政大楼", "四行仓库", "乍浦路桥", "苏河湾", "天后宫"]
}

extension L09LiveBoardFixture {
    /// Preview only — `ended`: positions frozen at the last finished stop (`stopName(done - 1)`), ended 20:46.
    static var endedBoard: L09LiveBoard {
        let names = stopNames
        let teams = board.teams.map { team -> L09BoardTeam in
            guard team.state != .finished else { return team }
            let index = max(team.done - 1, 0)
            return L09BoardTeam(id: team.id, name: team.name, state: team.state, done: team.done, total: team.total,
                                whereText: "第 \(index + 1) 站 · \(names[index])", elapsedText: team.elapsedText,
                                memberCount: team.memberCount, updatedText: team.updatedText, issue: team.issue)
        }
        return L09LiveBoard(title: board.title, running: false, ended: true, stopGlyphs: board.stopGlyphs, teams: teams,
                            checkedIn: board.checkedIn, expected: board.expected, endedAt: "20:46", stopNames: stopNames)
    }

    struct Member {
        let name: CheinCopy
        let leader: Bool
        /// Minutes since the last position; negative = location sharing off.
        let ago: Int
        let face: String
    }

    struct TeamDetail {
        /// 邮政大楼附近 — where the members are reported.
        let place: CheinCopy
        let correct: Int
        let members: [Member]
    }

    private static func member(_ zh: String, _ en: String, leader: Bool = false, ago: Int, face: Int) -> Member {
        Member(name: CheinCopy(zh: zh, en: en), leader: leader, ago: ago, face: faces[face % faces.count])
    }

    /// Preview only — `teamCover` in club-live-board.js (members, 答对 count, `avOf` faces).
    #if DEBUG
    static let detail: [String: TeamDetail] = [
        "t2": TeamDetail(place: CheinCopy(zh: "邮政大楼附近", en: "near Post Office"), correct: 8, members: [
            member("阿柚", "Ayou", leader: true, ago: 1, face: 0), member("Kiki", "Kiki", ago: 2, face: 1),
            member("小满", "Xiaoman", ago: 1, face: 2), member("Momo", "Momo", ago: 3, face: 3)
        ]),
        "t3": TeamDetail(place: CheinCopy(zh: "上海大厦附近", en: "near Broadway Mansions"), correct: 8, members: [
            member("老周", "Lao Zhou", leader: true, ago: 1, face: 3), member("林小满", "Lin Xiaoman", ago: 1, face: 4),
            member("阿KEN", "A-Ken", ago: -1, face: 5), member("小鹿", "Xiaolu", ago: 2, face: 6), member("Leo", "Leo", ago: 1, face: 7)
        ]),
        "t1": TeamDetail(place: CheinCopy(zh: "天后宫附近", en: "near Tianhou Temple"), correct: 16, members: [
            member("林夏", "Lin Xia", leader: true, ago: 4, face: 6), member("周屿", "Zhou Yu", ago: 4, face: 7),
            member("许棠", "Xu Tang", ago: 5, face: 8)
        ]),
        "t4": TeamDetail(place: CheinCopy(zh: "集合点", en: "meeting point"), correct: 0, members: [
            member("豆豆", "Doudou", leader: true, ago: 6, face: 9), member("夜猫子", "Night Owl", ago: 6, face: 10),
            member("周一一", "Zhou Yiyi", ago: 7, face: 11), member("阿哲", "A-Zhe", ago: 8, face: 12)
        ])
    ]
    #else
    static let detail: [String: TeamDetail] = [:]
    #endif
}
