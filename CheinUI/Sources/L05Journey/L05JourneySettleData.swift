import Foundation
import CheinRoute

// Live data for journey-settle (结算: the result of one finished run).
//
// The app registers `L05JourneySettleData` (App/CheinDataL05JourneySettleLive.swift), a thin adapter around the
// older settle model: the same report read, rank reads, rating write (with its kept request id) and the share link
// issued on tap, behind the same guards. The page gets plain values only; nothing here is a Core type. A link the
// share issues (it carries a referral token) is handed to the share sheet as one value and kept nowhere else.

/// Which run the page shows. Built only from the page's own link params; every id is plain decimal digits.
public struct JourneySettleAsk: Hashable, Sendable {
    public var activityID: String?
    public var topicID: String?
    public var runID: String?
    /// The viewer's team in a team run (opens 队内). The server's own answer wins when it names one.
    public var teamID: String?

    public init(activityID: String? = nil, topicID: String? = nil, runID: String? = nil, teamID: String? = nil) {
        self.activityID = activityID
        self.topicID = topicID
        self.runID = runID
        self.teamID = teamID
    }

    /// The link params this page reads (`journey-settle?activityId=…&topicId=…&runId=…&teamId=…`).
    public static let paramKeys = ["activityId", "topicId", "runId", "teamId"]

    /// Only the keys this page reads, and only with a plain decimal id; the hosted root passes these through.
    public static func params(_ raw: [String: String]) -> [String: String] {
        raw.filter { paramKeys.contains($0.key) && JourneyReportAsk.isID($0.value) }
    }

    /// Nil when the link names neither an activity nor a topic (the page's `missing-param` state).
    /// An id that is not a plain decimal id drops the whole ask rather than reading another run.
    public static func from(_ params: [String: String]) -> JourneySettleAsk? {
        var ask = JourneySettleAsk()
        for key in paramKeys {
            guard let raw = params[key] else { continue }
            let value = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !value.isEmpty else { continue }
            guard JourneyReportAsk.isID(value) else { return nil }
            switch key {
            case "activityId": ask.activityID = value
            case "topicId": ask.topicID = value
            case "runId": ask.runID = value
            default: ask.teamID = value
            }
        }
        guard ask.activityID != nil || ask.topicID != nil else { return nil }
        return ask
    }

    /// The page link for this run (ids only, as the report hands them on to 结算).
    public var link: String {
        var parts: [String] = []
        if let activityID { parts.append("activityId=" + activityID) }
        if let topicID { parts.append("topicId=" + topicID) }
        if let runID { parts.append("runId=" + runID) }
        if let teamID { parts.append("teamId=" + teamID) }
        return parts.isEmpty ? "journey-settle" : "journey-settle?" + parts.joined(separator: "&")
    }
}

/// The run's result as the server reports it.
public enum L05SettleResult: String, Sendable, Equatable {
    case cleared, assisted, ended
}

/// How the run was started, when the server says it was not the usual start.
public enum L05SettleStart: Sendable, Equatable {
    /// 桌面完成.
    case desk
    /// 替代站开局.
    case alternate
    /// Any other label, as the server sent it.
    case other(String)
}

public struct L05SettleContent: Sendable, Equatable {
    /// The route or topic name; nil draws 本局.
    public var title: String?
    public var result: L05SettleResult?
    /// The finish day as the server wrote it (China time).
    public var dateText: String?
    public var score: Int?
    /// "6/6" as the server projection writes it.
    public var nodesText: String?
    /// This run's place; nil when the server gave none (the rank number is then left out).
    public var rank: Int?
    /// Stops finished with help (skipped or revealed); 0 hides the row.
    public var assistedCount: Int
    /// 零提示 · 全站满分.
    public var flawless: Bool
    public var start: L05SettleStart?
    /// The cover of the route (https only); nil leaves the picture out of the ticket.
    public var coverURL: String?
    /// The route's finish medal (https only) and its name; nil keeps the seal.
    public var medalURL: String?
    public var medalName: String?
    /// The closing line of the route's story (the server sends it only after a pass); the ticket's quote.
    public var quote: String?
    /// A share link can be issued for this run (the link itself comes only on tap).
    public var canShare: Bool

    public init(title: String? = nil, result: L05SettleResult? = nil, dateText: String? = nil, score: Int? = nil,
                nodesText: String? = nil, rank: Int? = nil, assistedCount: Int = 0, flawless: Bool = false,
                start: L05SettleStart? = nil, coverURL: String? = nil, canShare: Bool = false,
                medalURL: String? = nil, medalName: String? = nil, quote: String? = nil) {
        self.title = title
        self.result = result
        self.dateText = dateText
        self.score = score
        self.nodesText = nodesText
        self.rank = rank
        self.assistedCount = assistedCount
        self.flawless = flawless
        self.start = start
        self.coverURL = coverURL
        self.canShare = canShare
        self.medalURL = medalURL
        self.medalName = medalName
        self.quote = quote
    }
}

/// The settle as the page draws it.
public enum L05SettleLive: Sendable, Equatable {
    case loading
    /// No usable run in the link: 链接已失效.
    case missing
    /// Not signed in: 登录后查看结算.
    case signedOut
    /// The run does not exist or is not the viewer's.
    case gone
    /// The read failed: 结算暂未加载 · 重新加载.
    case failed
    /// This build cannot read runs (outside the China market): 此页面暂不可用, without a retry that could not help.
    case unavailable
    /// The run is still going: 这一局还没结束.
    case notFinished
    case ready(L05SettleContent)
}

// MARK: - Rank board

public enum L05SettleRankKind: String, Sendable, Equatable {
    /// 全体: everyone on this route.
    case everyone
    /// 队内: the members of the viewer's team.
    case team
    /// 队伍: the teams of this route or event against each other (the report only, where the server has team rows).
    case teams
    /// 世界榜, under 更多 (the report only).
    case world
}

public enum L05SettleRankPeriod: String, Sendable, Equatable, CaseIterable {
    /// 累计.
    case all
    /// 本周.
    case week
}

public struct L05SettleRankEntry: Sendable, Equatable, Identifiable {
    public var id: String
    public var place: Int?
    public var name: String?
    /// https only; nil draws the name's first letter.
    public var avatarURL: String?
    /// The score as the server formats it.
    public var score: String
    public var mine: Bool

    public init(id: String, place: Int?, name: String?, avatarURL: String?, score: String, mine: Bool) {
        self.id = id
        self.place = place
        self.name = name
        self.avatarURL = avatarURL
        self.score = score
        self.mine = mine
    }
}

public enum L05SettleRankPhase: Sendable, Equatable {
    case loading
    case failed
    /// The server refuses the team board to anyone outside the team: reading it again changes nothing.
    case membersOnly
    case empty
    case ready([L05SettleRankEntry])
}

/// What the numbers of a board count.
public enum L05SettleRankBasis: String, Sendable, Equatable {
    /// 完成节点数.
    case stops
    /// 完成任务数.
    case tasks
    /// 全队完成任务.
    case teamTasks
}

public struct L05SettleRank: Sendable, Equatable {
    public var tabs: [L05SettleRankKind]
    /// The boards under 更多. Empty on the settle, which has 全体 and 队内 only.
    public var more: [L05SettleRankKind]
    public var scope: L05SettleRankKind?
    public var period: L05SettleRankPeriod
    public var phase: L05SettleRankPhase
    /// My own place and 前 N% as the server counts them, also when my row is not among the ones it sent.
    public var myPlace: Int?
    public var topPercent: Int?
    /// What the score counts, only when the server names it.
    public var basis: L05SettleRankBasis?
    /// The week of a 本周 board as the server set it, "2026.12.21 – 2026.12.27"; nil for 累计.
    public var windowText: String?

    public init(tabs: [L05SettleRankKind] = [], scope: L05SettleRankKind? = nil, period: L05SettleRankPeriod = .all,
                phase: L05SettleRankPhase = .loading, myPlace: Int? = nil, topPercent: Int? = nil,
                basis: L05SettleRankBasis? = nil, windowText: String? = nil, more: [L05SettleRankKind] = []) {
        self.tabs = tabs
        self.more = more
        self.scope = scope
        self.period = period
        self.phase = phase
        self.myPlace = myPlace
        self.topPercent = topPercent
        self.basis = basis
        self.windowText = windowText
    }

    /// 累计 / 本周 apply to 全体 and 世界榜 (the server has no period for a team board).
    public var hasPeriod: Bool { scope == .everyone || scope == .world }
}

// MARK: - Rating

/// One rating as the player made it. The app turns it into the text the server stores (prefix tokens, tags, line).
public struct L05SettleReview: Sendable, Equatable {
    public var stars: Int
    /// 故事氛围 · 互动玩法 · 路线实景, 1…5 each (0: not rated).
    public var dims: [Int]
    public var spoiler: Bool
    /// The chosen tags in the page's language, in the page's order.
    public var tags: [String]
    public var text: String

    public init(stars: Int, dims: [Int], spoiler: Bool, tags: [String], text: String) {
        self.stars = stars
        self.dims = dims
        self.spoiler = spoiler
        self.tags = tags
        self.text = text
    }

    public static let textLimit = 500

    /// What the page asks for before anything is sent: 先选星级, then 写一句再提交 (a tag counts as a line).
    public enum Missing: Equatable { case stars, line }

    public var missing: Missing? {
        guard (1...5).contains(stars) else { return .stars }
        if tags.isEmpty && text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { return .line }
        return nil
    }
}

public enum L05SettleRateNote: Sendable, Equatable {
    /// The answer never came: 网络异常，星级和文字已保留，请重试. A retry sends the same request again.
    case kept
    /// 这一局暂时不能评价 (the run has no owner to rate).
    case blocked
    /// 评价暂时无法提交 (refused without a reason).
    case denied
    /// The server's own short sentence (content check, rate limit).
    case server(String)
}

public enum L05SettleRate: Sendable, Equatable {
    case idle
    case busy
    case failed(L05SettleRateNote)
    /// The server accepted the rating. A second 提交 sends nothing.
    case thanks
}

// MARK: - Provider

/// The boards of one run: what 榜单 of the report and 排行榜 of the settle read.
@MainActor public protocol L05RankRun: AnyObject {
    var l05Live: L05SettleLive { get }
    var l05Rank: L05SettleRank { get }
    /// The sign-in sheet is open. The page reads the run again once it closes.
    var l05SignInShown: Bool { get }
    /// Reads the run (again).
    func l05Load()
    /// Opens sign-in with the page's reason.
    func l05SignIn()
    func l05LoadRank()
    func l05SelectRankScope(_ kind: L05SettleRankKind)
    func l05SelectRankPeriod(_ period: L05SettleRankPeriod)
}

/// One opened settle. The app's adapter wraps the older model; the page reads these values in its body, so it
/// redraws whenever the model changes (Observation).
@MainActor public protocol L05SettleRun: L05RankRun {
    var l05Rate: L05SettleRate { get }
    /// Reads the board again and returns once the answer is in (pull to refresh): whether it came back.
    func l05RefreshRank() async -> L05SettleRefresh
    /// Sends the rating. Only from the player's tap on 提交.
    func l05Submit(_ review: L05SettleReview)
    /// Issues the share link for this run on the player's tap; nil when none can be issued (the picture is shared
    /// alone). The value goes straight into the share sheet.
    func l05IssueShareLink() async -> String?
}

@MainActor public protocol L05JourneySettleData: AnyObject {
    /// Opens the settle of one run. Nil only when this build cannot read runs.
    func l05OpenSettle(_ ask: JourneySettleAsk) -> (any L05SettleRun)?
    /// Opens 榜单 of the report for one run: 全体 · 队内 · 队伍, and 世界榜 under 更多 (MP report `rank-board`).
    func l05OpenReportRank(_ ask: JourneySettleAsk) -> (any L05RankRun)?
    /// This build can read runs, seats and invitations at all. Outside the China market it cannot, and no retry helps.
    var l05ReadsRuns: Bool { get }
    /// Changes on a real sign-out or another account (read in the page's body, Observation): the open page then
    /// drops what it shows, the rating draft included, and reads the run again for the new account.
    var l05SettleAccountEpoch: Int { get }
    /// Changes when the same person signs in again after an expired sign-in: the open page keeps its step and the
    /// rating draft and only reads the run again.
    var l05SettleReadAgain: Int { get }
}

public extension L05JourneySettleData {
    /// Samples and test doubles always can.
    var l05ReadsRuns: Bool { true }

    /// Samples and test doubles show the settle's boards.
    func l05OpenReportRank(_ ask: JourneySettleAsk) -> (any L05RankRun)? {
        guard let run = l05OpenSettle(ask) else { return nil }
        return run
    }
}

/// How a pull to refresh of the board ended.
public enum L05SettleRefresh: Sendable, Equatable {
    /// The board came back (rows or empty).
    case done
    /// No answer, or a failed one: the shown rows stay and the page says 刷新失败，请重试 once.
    case failed
    /// The sign-in is gone: a refusal, not a failed refresh. The page reads the run again (登录后查看结算).
    case signedOut
    /// The pull was left (the board went away and the read was cancelled): nothing is said.
    case cancelled
}

/// What an account change does to an open settle page (the app reads `held` from its expired-page hold).
public enum L05SettleAccountChange: Sendable, Equatable {
    /// The sign-in expired: the page stays as it is, with the rating draft.
    case keep
    /// The same person signed in again after the expiry: keep the draft, read the run again.
    case readAgain
    /// A real sign-out, another account, or a first sign-in: clear the page and read again.
    case clear

    /// `held`: the app still holds the open pages of an expired sign-in (it is released by a sign-out or another
    /// account, and kept when the same account signs in again).
    public static func decide(old: Int?, new: Int?, held: Bool) -> L05SettleAccountChange {
        guard old != new else { return .keep }
        if held {
            // Expired: the account went away but its pages are held. Back: the held account signed in again.
            return new == nil ? .keep : (old == nil ? .readAgain : .clear)
        }
        return .clear
    }
}
