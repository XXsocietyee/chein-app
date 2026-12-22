import Foundation
import CheinRoute
import CheinDesign

// Native v4 (owner review 12-19, `CheinFeature.v4Review1219`): 队伍进度 matrix, 本场队伍排名 and 本场招募.
//
// Mini-program sources (XXsocietyee/chengyin chengyinhub-xcx):
// - pages/team/detail `_loadBoard` → GET /api/orient/team/detail {teamId}: tasks[] {taskId, name, completedCount, teamDone},
//   members[] {memberId, name, role, doneTaskIds, mine}, threshold {ratio, activeCount, required}, summary {teamDoneCount, totalTasks},
//   team {ownerType, ownerId}; `_loadRanking` → GET /api/orient/team/ranking {ownerType, ownerId}.
// - subpackageRoam/my-teams `loadLobby` → GET /api/orient/team/lobby {ownerType, ownerId}; full teams are not listed;
//   a team the viewer is in shows 已加入 · 进入队伍, the rest 可申请 · 申请加入 (same apply as the map).
// The app registers `L10TeamProgressData` (App/CheinDataL10TeamsLive.swift). Without it, Debug previews and CheinHost
// show the prototype sample (`clubs-b/team.js` BOARD) and Release shows the unavailable state.

/// One node (task) of the team board.
public struct L10BoardTaskData: Sendable, Equatable, Identifiable {
    public let id: Int
    public let name: String
    /// Server `completedCount` (在岗 members who finished it). Nil when omitted.
    public let completedCount: Int?
    /// Server `teamDone`. Nil when omitted (the 全队 cell then falls back to the prototype rule).
    public let teamDone: Bool?

    public init(id: Int, name: String, completedCount: Int?, teamDone: Bool?) {
        self.id = id
        self.name = name
        self.completedCount = completedCount
        self.teamDone = teamDone
    }
}

/// One member row of the team board.
public struct L10BoardMemberData: Sendable, Equatable, Identifiable {
    public let id: Int
    public let name: String
    public let captain: Bool
    public let me: Bool
    /// 不在岗. The server lists only active members, so live rows are always on duty (false).
    public let away: Bool
    public let doneTaskIDs: Set<Int>

    public init(id: Int, name: String, captain: Bool, me: Bool, away: Bool, doneTaskIDs: Set<Int>) {
        self.id = id
        self.name = name
        self.captain = captain
        self.me = me
        self.away = away
        self.doneTaskIDs = doneTaskIDs
    }
}

/// 本场队伍排名 row.
public struct L10TeamRankData: Sendable, Equatable, Identifiable {
    public var id: Int { teamID }
    public let teamID: Int
    public let title: String
    public let rank: Int
    public let teamDoneCount: Int
    public let totalTasks: Int
    public let mine: Bool

    public init(teamID: Int, title: String, rank: Int, teamDoneCount: Int, totalTasks: Int, mine: Bool) {
        self.teamID = teamID
        self.title = title
        self.rank = rank
        self.teamDoneCount = teamDoneCount
        self.totalTasks = totalTasks
        self.mine = mine
    }
}

/// /api/orient/team/detail (+ ranking) for one of the viewer's teams.
public struct L10TeamProgress: Sendable, Equatable {
    public let tasks: [L10BoardTaskData]
    public let members: [L10BoardMemberData]
    /// threshold.ratio (0…1). Nil when the server sent none (the rule line then omits the percentage).
    public let ratio: Double?
    /// threshold.activeCount (在岗人数). Nil → counted from the member rows.
    public let activeCount: Int?
    /// threshold.required (每项需完成人数). Nil → ceil(ratio × 在岗), as the prototype.
    public let required: Int?
    /// summary.teamDoneCount. Nil → counted from the 全队 row.
    public let teamDoneCount: Int?
    /// summary.totalTasks. Nil → tasks.count.
    public let totalTasks: Int?
    /// 本场队伍排名; nil when the ranking read failed (the board still shows).
    public let ranking: [L10TeamRankData]?

    public init(tasks: [L10BoardTaskData], members: [L10BoardMemberData], ratio: Double?, activeCount: Int?, required: Int?,
                teamDoneCount: Int?, totalTasks: Int?, ranking: [L10TeamRankData]?) {
        self.tasks = tasks
        self.members = members
        self.ratio = ratio
        self.activeCount = activeCount
        self.required = required
        self.teamDoneCount = teamDoneCount
        self.totalTasks = totalTasks
        self.ranking = ranking
    }
}

/// Why the board is not shown. `notApplicable` hides the whole section (MP: disabled / not-orient / not-member).
public enum L10TeamProgressUnavailable: String, Sendable, Equatable {
    case notApplicable
    case signIn
    case failed
}

public enum L10TeamProgressLoad: Sendable, Equatable {
    case loaded(L10TeamProgress)
    case unavailable(L10TeamProgressUnavailable)
}

/// 本场招募 row (/api/orient/team/lobby).
public struct L10LobbyTeamData: Sendable, Equatable, Identifiable {
    public let id: Int
    public let title: String
    public let leaderName: String
    public let joinedCount: Int?
    public let maxMembers: Int?
    /// Start time text (HH:mm) when the server sent one; nil otherwise.
    public let startText: String?
    /// The viewer is already in this team (from /api/team/my).
    public let joined: Bool

    public init(id: Int, title: String, leaderName: String, joinedCount: Int?, maxMembers: Int?, startText: String?, joined: Bool) {
        self.id = id
        self.title = title
        self.leaderName = leaderName
        self.joinedCount = joinedCount
        self.maxMembers = maxMembers
        self.startText = startText
        self.joined = joined
    }

    /// MP `loadLobby`: a team with a known cap that is full is not listed.
    public var isFull: Bool {
        guard let maxMembers, maxMembers > 0, let joinedCount else { return false }
        return joinedCount >= maxMembers
    }
}

@MainActor
public protocol L10TeamProgressData: AnyObject {
    /// /api/orient/team/detail then /api/orient/team/ranking for the team's owner.
    func teamProgress(teamID: Int) async -> L10TeamProgressLoad
    /// /api/orient/team/lobby. Full teams are dropped by the page. `.failed(message: "team.signIn")` for a guest.
    func sessionLobby(ownerType: Int, ownerID: Int) async -> CheinLoad<[L10LobbyTeamData]>
    /// POST /api/team/report {teamId, reason} (MP team-report-sheet). `reason` is one of `L10TeamReport.reasons` (zh).
    func reportTeam(teamID: Int, reason: String) async -> L10TeamWriteResult
}

/// MP subpackageMember/components/cy/team-report-sheet REASONS, sent as written (zh).
enum L10TeamReport {
    static let reasons: [CheinCopy] = [
        CheinCopy(zh: "广告或营销骚扰", en: "Ads or marketing spam"),
        CheinCopy(zh: "色情低俗或违法内容", en: "Sexual, vulgar or illegal content"),
        CheinCopy(zh: "诈骗或虚假信息", en: "Scam or false information"),
        CheinCopy(zh: "辱骂或人身攻击", en: "Abuse or personal attacks"),
        CheinCopy(zh: "其他问题", en: "Other issue")
    ]
}

/// Prototype rule (`P.teamMatrix`): required = ceil(ratio × 在岗), at least 1 when anyone is on duty.
enum L10BoardRule {
    static func required(ratio: Double, active: Int) -> Int {
        guard active > 0 else { return 0 }
        let need = Int((ratio * Double(active) - 1e-9).rounded(.up))
        return max(1, min(active, need))
    }
}

extension L10TeamProgress {
    var onDuty: [L10BoardMemberData] { members.filter { !$0.away } }
    var activeNow: Int { activeCount ?? onDuty.count }
    var requiredNow: Int { required ?? L10BoardRule.required(ratio: ratio ?? 0.5, active: activeNow) }

    /// Members (on duty) who finished `task`.
    func count(_ task: L10BoardTaskData) -> Int {
        task.completedCount ?? onDuty.filter { $0.doneTaskIDs.contains(task.id) }.count
    }

    func teamDone(_ task: L10BoardTaskData) -> Bool {
        if let done = task.teamDone { return done }
        return requiredNow > 0 && count(task) >= requiredNow
    }

    var doneNow: Int { teamDoneCount ?? tasks.filter { teamDone($0) }.count }
    var totalNow: Int { totalTasks ?? tasks.count }
}

/// Prototype `clubs-b/team.js` BOARD: 8 nodes, 4 members, 周一一 不在岗 → 3 在岗, ratio 50% → 每项需 2 人.
enum L10BoardSample {
    static let tasks: [(zh: String, en: String)] = [
        ("外滩源", "Bund Origin"), ("外白渡桥", "Garden Bridge"), ("礼查饭店", "Astor House"), ("上海大厦", "Broadway Mansions"),
        ("邮政大楼", "Post Office"), ("四行仓库", "Sihang Warehouse"), ("乍浦路桥", "Zhapu Rd Bridge"), ("苏河湾", "Suhe Bay")
    ]

    /// `leaderView`: 探索者 is me (team-detail `running`); otherwise 林夏 is me (`running-member`).
    /// `ended`: every node done by every member. `linXiaArrived`: the prototype demo (林夏 → node 4).
    static func progress(lang: CheinLang, leaderView: Bool, ended: Bool, linXiaArrived: Bool) -> L10TeamProgress {
        let taskRows: [L10BoardTaskData] = tasks.enumerated().map { index, name in
            L10BoardTaskData(id: index + 1, name: lang == .en ? name.en : name.zh, completedCount: nil, teamDone: nil)
        }
        let all = Set(taskRows.map(\.id))
        var linXia: Set<Int> = [1, 2, 3]
        if linXiaArrived { linXia.insert(4) }
        let names: [(Int, String, String)] = [(1, "探索者", "Explorer"), (2, "林夏", "Lin Xia"), (3, "阿柚", "A-You"), (4, "周一一", "Mon Mon")]
        let done: [Int: Set<Int>] = [1: [1, 2, 3, 4], 2: linXia, 3: [1, 2], 4: [1]]
        let members: [L10BoardMemberData] = names.map { id, zh, en in
            L10BoardMemberData(
                id: id,
                name: lang == .en ? en : zh,
                captain: id == 1,
                me: leaderView ? id == 1 : id == 2,
                away: !ended && id == 4,
                doneTaskIDs: ended ? all : (done[id] ?? [])
            )
        }
        let base = L10TeamProgress(tasks: taskRows, members: members, ratio: 0.5, activeCount: nil, required: nil,
                                   teamDoneCount: nil, totalTasks: nil, ranking: nil)
        let mine = ended ? taskRows.count : base.doneNow
        let mineTitle = lang == .en ? "Explorer's team · my team" : "探索者的队伍 · 我的队伍"
        var rows: [(Int, String, Int, Bool)] = [
            (41, lang == .en ? "Neon Team 1" : "霓虹一队", 5, false),
            (31, mineTitle, mine, true),
            (43, lang == .en ? "Walk slowly by the river" : "江边慢慢走", 1, false)
        ]
        rows.sort { $0.2 > $1.2 }
        let ranking = rows.enumerated().map { index, row in
            L10TeamRankData(teamID: row.0, title: row.1, rank: index + 1, teamDoneCount: row.2, totalTasks: taskRows.count, mine: row.3)
        }
        return L10TeamProgress(tasks: taskRows, members: members, ratio: 0.5, activeCount: nil, required: nil,
                               teamDoneCount: nil, totalTasks: nil, ranking: ranking)
    }
}
