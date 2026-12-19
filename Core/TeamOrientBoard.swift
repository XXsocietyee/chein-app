import Foundation
import CoreFoundation

/// Port of `pages/team/detail/index.js` loadOrientBoard & loadRanking:
/// fetches `/api/orient/team/detail?teamId=...` (member × task matrix + `"全队已完成 X / Y 个节点"`)
/// and `/api/orient/team/ranking?ownerType=...&ownerId=...` (`"本场队伍排名"`, `_isMe`).
public struct TeamOrientTask: Equatable, Identifiable {
    public let id: Int
    public let title: String
    /// MP `tasks[].completedCount` (members who finished this node). Nil when the server omitted it.
    public let completedCount: Int?
    /// MP `tasks[].teamDone`: the server's own call that the team cleared this node. Nil when omitted.
    public let teamDone: Bool?
    public init(id: Int, title: String, completedCount: Int? = nil, teamDone: Bool? = nil) {
        self.id = id
        self.title = title
        self.completedCount = completedCount.flatMap { $0 >= 0 ? $0 : nil }
        self.teamDone = teamDone
    }
}

public struct TeamOrientMemberProgress: Equatable, Identifiable {
    public let id: Int
    public let name: String
    public let completedTaskIDs: Set<Int>
    /// Server `members[].role` (1 = 队长). Nil when omitted.
    public let role: Int?
    /// Server `members[].mine`: this row is the viewer.
    public let mine: Bool
    public init(id: Int, name: String, completedTaskIDs: Set<Int>, role: Int? = nil, mine: Bool = false) {
        self.id = id
        self.name = name
        self.completedTaskIDs = completedTaskIDs
        self.role = role
        self.mine = mine
    }
    public func hasCompleted(taskID: Int) -> Bool {
        completedTaskIDs.contains(taskID)
    }
}

public struct TeamOrientBoardDetail: Equatable {
    public let tasks: [TeamOrientTask]
    public let members: [TeamOrientMemberProgress]
    public let completedCount: Int
    /// Server `completedCount` / `teamCompletedCount` only. Nil when omitted or negative.
    public let reportedCompletedCount: Int?
    /// MP `summary.totalTasks`. Nil when omitted; the task list length is used then.
    public let reportedTotalTasks: Int?
    /// MP `threshold.required`: members needed for a node to count for the team. Nil when omitted.
    public let requiredPerTask: Int?
    /// Server `threshold.activeCount` (在岗人数). Nil when omitted or negative.
    public let activeCount: Int?
    /// Server `threshold.ratio` (0…1). Nil when omitted or out of range.
    public let ratio: Double?
    /// Server `team.ownerType` / `team.ownerId` (1 主题 / 2 场次): the scope of `/api/orient/team/ranking`.
    public let ownerType: Int?
    public let ownerID: Int?

    public init(tasks: [TeamOrientTask], members: [TeamOrientMemberProgress], completedCount: Int, reportedCompletedCount: Int? = nil,
                reportedTotalTasks: Int? = nil, requiredPerTask: Int? = nil, activeCount: Int? = nil, ratio: Double? = nil,
                ownerType: Int? = nil, ownerID: Int? = nil) {
        self.tasks = tasks
        self.members = members
        self.completedCount = max(0, completedCount)
        self.reportedCompletedCount = reportedCompletedCount.flatMap { $0 >= 0 ? $0 : nil }
        self.reportedTotalTasks = reportedTotalTasks.flatMap { $0 >= 0 ? $0 : nil }
        self.requiredPerTask = requiredPerTask.flatMap { $0 >= 0 ? $0 : nil }
        self.activeCount = activeCount.flatMap { $0 >= 0 ? $0 : nil }
        self.ratio = ratio.flatMap { $0.isFinite && $0 >= 0 && $0 <= 1 ? $0 : nil }
        self.ownerType = ownerType.flatMap { $0 == 1 || $0 == 2 ? $0 : nil }
        self.ownerID = ownerID.flatMap { $0 > 0 ? $0 : nil }
    }

    /// MP summary denominator: `summary.totalTasks`, else the number of listed tasks.
    public var totalTaskCount: Int { reportedTotalTasks ?? tasks.count }
    /// MP wxml:130 `.tm-mx-foot` (全队 row) renders only from server facts: shown when any task carries `teamDone`.
    public var hasTeamFooter: Bool { tasks.contains { $0.teamDone != nil } }
    /// MP wxml:130 footer cell: 完成 when `teamDone`, else `completedCount/threshold.required` (missing numbers read 0, as the MP).
    /// Returns nil for the 完成 case so the view shows its localized word.
    public func footerFraction(for task: TeamOrientTask) -> String? {
        if task.teamDone == true { return nil }
        return "\(task.completedCount ?? 0)/\(requiredPerTask ?? 0)"
    }

    public var isEmpty: Bool { tasks.isEmpty }
    /// Page-ready count. Omitted and negative values are an em dash, never 0.
    public var completedCountText: String { TeamOrientBoardRules.metricText(reportedCompletedCount) }
    public var progressText: String {
        let total: Int? = tasks.isEmpty ? nil : tasks.count
        return TeamOrientBoardRules.fractionText(done: reportedCompletedCount, total: total)
    }
    public var summaryText: String {
        guard !tasks.isEmpty else { return "当前场次暂无定向任务" }
        return "全队已完成 \(completedCount) / \(totalTaskCount) 个节点"
    }
}

public struct TeamOrientRankingRow: Equatable, Identifiable {
    public let id: Int
    public let rank: Int
    public let teamID: Int
    public let teamName: String
    public let completedCount: Int
    public let totalTasks: Int
    public let durationText: String?
    /// Server rank. Nil when the row omitted it. The stored `rank` may still be positional.
    public let reportedRank: Int?
    public let reportedCompletedCount: Int?
    public let reportedTotalTasks: Int?
    /// MP team/detail ranking row `teamDoneCount` (`本场队伍排名` list field). Nil when the row omitted it or it is negative.
    public let teamDoneCount: Int?
    /// MP ranking row `mine === true` appends ` · 我的队伍`. Absent stays false.
    public let mine: Bool

    public init(rank: Int, teamID: Int, teamName: String, completedCount: Int, totalTasks: Int, durationText: String?, reportedRank: Int? = nil, reportedCompletedCount: Int? = nil, reportedTotalTasks: Int? = nil, teamDoneCount: Int? = nil, mine: Bool = false) {
        self.id = teamID > 0 ? teamID : rank
        self.rank = rank
        self.teamID = teamID
        self.teamName = teamName
        self.completedCount = completedCount
        self.totalTasks = totalTasks
        self.durationText = durationText
        self.reportedRank = reportedRank.flatMap { $0 >= 0 ? $0 : nil }
        self.reportedCompletedCount = reportedCompletedCount.flatMap { $0 >= 0 ? $0 : nil }
        self.reportedTotalTasks = reportedTotalTasks.flatMap { $0 >= 0 ? $0 : nil }
        self.teamDoneCount = teamDoneCount.flatMap { $0 >= 0 ? $0 : nil }
        self.mine = mine
    }

    /// MP wxml:142 `teamDoneCount / (totalTasks || 0)`. `teamDoneCount` wins; an older `completedCount` fills in only when it was omitted.
    public var paintedScore: String { "\(teamDoneCount ?? completedCount) / \(totalTasks)" }

    public var rankText: String { TeamOrientBoardRules.metricText(reportedRank) }
    public var progressText: String { TeamOrientBoardRules.fractionText(done: reportedCompletedCount, total: reportedTotalTasks) }

    public func isMyTeam(currentTeamID: Int) -> Bool {
        teamID > 0 && teamID == currentTeamID
    }
}

public enum TeamOrientBoardPhase: Equatable, Sendable {
    case loading, empty, error, unknown, ready
}

public enum TeamOrientBoardRules {
    public static let unknownMetricDisplay = "—"

    /// A literal zero stays "0". Nil and any negative value are an em dash.
    public static func metricText(_ value: Int?) -> String {
        guard let value, value >= 0 else { return unknownMetricDisplay }
        return String(value)
    }

    /// Both sides must be server numbers. One omission makes the whole fraction an em dash.
    public static func fractionText(done: Int?, total: Int?) -> String {
        let left = metricText(done)
        let right = metricText(total)
        guard left != unknownMetricDisplay, right != unknownMetricDisplay else { return unknownMetricDisplay }
        return "\(left) / \(right)"
    }

    /// Orient block on the team detail page. A missing completed count is `.unknown`, not zero.
    /// An empty task list is `.empty`. No payload after a failure is `.error`.
    public static func phase(loading: Bool, failed: Bool, detail: TeamOrientBoardDetail?) -> TeamOrientBoardPhase {
        if loading, detail == nil { return .loading }
        guard let detail else { return failed ? .error : .empty }
        if !detail.tasks.isEmpty, detail.reportedCompletedCount == nil { return .unknown }
        if detail.isEmpty { return .empty }
        if failed { return .error }
        return .ready
    }

    public static func formatDuration(seconds: Int?) -> String? {
        guard let seconds, seconds >= 0 else { return nil }
        let minutes = seconds / 60
        let secs = seconds % 60
        if minutes >= 60 {
            let hours = minutes / 60
            let remMin = minutes % 60
            return "\(hours)h \(remMin)m"
        }
        return minutes > 0 ? "\(minutes)m \(secs)s" : "\(secs)s"
    }

    public static func decodeDetail(_ data: Any?) -> TeamOrientBoardDetail? {
        guard let map = data as? [String: Any] else { return nil }
        let rawTasks = (map["tasks"] as? [[String: Any]]) ?? (map["nodes"] as? [[String: Any]]) ?? []
        let tasks: [TeamOrientTask] = rawTasks.enumerated().compactMap { idx, item in
            let id = intValue(item["id"]) ?? intValue(item["nodeId"]) ?? intValue(item["taskId"]) ?? (idx + 1)
            guard id > 0 else { return nil }
            let rawTitle = (item["name"] as? String) ?? (item["title"] as? String) ?? ""
            let trimmed = rawTitle.trimmingCharacters(in: .whitespacesAndNewlines)
            let teamDone = item["teamDone"] as? Bool
            // MP index.js:329 `t.name || '未命名任务'`. Empty stays empty so the board paints 未命名任务.
            return TeamOrientTask(id: id, title: trimmed,
                                  completedCount: intValue(item["completedCount"]), teamDone: teamDone)
        }
        let rawMembers = (map["members"] as? [[String: Any]]) ?? []
        let members: [TeamOrientMemberProgress] = rawMembers.enumerated().compactMap { idx, item in
            let id = intValue(item["memberId"]) ?? intValue(item["id"]) ?? (idx + 1)
            guard id > 0 else { return nil }
            let rawName = (item["nickname"] as? String) ?? (item["memberName"] as? String) ?? (item["name"] as? String) ?? ""
            // MP team/detail js:308 reads `doneTaskIds`; the older native names stay accepted.
            let idsArray = (item["doneTaskIds"] as? [Any]) ?? (item["completedTaskIds"] as? [Any]) ?? (item["completedNodeIds"] as? [Any]) ?? []
            let completed = Set(idsArray.compactMap(intValue))
            return TeamOrientMemberProgress(id: id, name: rawName.trimmingCharacters(in: .whitespacesAndNewlines), completedTaskIDs: completed,
                                            role: intValue(item["role"]), mine: flag(item["mine"]))
        }
        let allCompletedTaskIDs = members.reduce(into: Set<Int>()) { $0.formUnion($1.completedTaskIDs) }
        // MP team/detail js:305 `summary.teamDoneCount` / `summary.totalTasks`, js:302 `threshold.required`.
        let summary = map["summary"] as? [String: Any]
        let threshold = map["threshold"] as? [String: Any]
        let explicitCompleted = intValue(summary?["teamDoneCount"]) ?? intValue(map["completedCount"]) ?? intValue(map["teamCompletedCount"])
        let completedCount = explicitCompleted ?? tasks.filter { allCompletedTaskIDs.contains($0.id) }.count
        let team = map["team"] as? [String: Any]
        let ratio = (threshold?["ratio"] as? NSNumber).flatMap { CFGetTypeID($0) == CFBooleanGetTypeID() ? nil : $0.doubleValue }
        return TeamOrientBoardDetail(tasks: tasks, members: members, completedCount: completedCount, reportedCompletedCount: explicitCompleted,
                                     reportedTotalTasks: intValue(summary?["totalTasks"]), requiredPerTask: intValue(threshold?["required"]),
                                     activeCount: intValue(threshold?["activeCount"]), ratio: ratio,
                                     ownerType: intValue(team?["ownerType"]), ownerID: intValue(team?["ownerId"]))
    }

    public static func decodeRanking(_ data: Any?) -> [TeamOrientRankingRow] {
        let rows: [[String: Any]]
        if let list = data as? [[String: Any]] {
            rows = list
        } else if let map = data as? [String: Any], let list = (map["list"] as? [[String: Any]]) ?? (map["records"] as? [[String: Any]]) {
            rows = list
        } else {
            return []
        }
        return rows.enumerated().compactMap { idx, item in
            let explicitRank = intValue(item["rank"])
            let rank = explicitRank ?? (idx + 1)
            let teamID = intValue(item["teamId"]) ?? intValue(item["id"]) ?? 0
            let rawName = (item["teamName"] as? String) ?? (item["title"] as? String) ?? ""
            let explicitCompleted = intValue(item["completedCount"])
            let explicitTotal = intValue(item["totalTasks"]) ?? intValue(item["totalCount"])
            let completed = explicitCompleted ?? 0
            let total = explicitTotal ?? 0
            let duration = (item["durationText"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines)
                ?? formatDuration(seconds: intValue(item["durationSeconds"]) ?? intValue(item["duration"]))
            return TeamOrientRankingRow(
                rank: rank,
                teamID: teamID,
                teamName: rawName.trimmingCharacters(in: .whitespacesAndNewlines),
                completedCount: completed,
                totalTasks: total,
                durationText: duration?.isEmpty == true ? nil : duration,
                reportedRank: explicitRank,
                reportedCompletedCount: explicitCompleted,
                reportedTotalTasks: explicitTotal,
                teamDoneCount: intValue(item["teamDoneCount"]),
                mine: flag(item["mine"])
            )
        }
    }

    private static func flag(_ raw: Any?) -> Bool {
        if let value = raw as? Bool { return value }
        if let number = raw as? NSNumber, CFGetTypeID(number) == CFBooleanGetTypeID() { return number.boolValue }
        return false
    }

    private static func intValue(_ raw: Any?) -> Int? {
        if let n = raw as? NSNumber, CFGetTypeID(n) != CFBooleanGetTypeID() {
            return n.intValue
        }
        if let s = raw as? String, let v = Int(s.trimmingCharacters(in: .whitespacesAndNewlines)) {
            return v
        }
        return nil
    }
}

/// Why a team report was not recorded. Success is only ever a returned (non-throwing) `reportTeam`.
public enum TeamReportFailure: Error, Equatable {
    /// No signed-in, configured report path (or no service wired at all).
    case unavailable
    case invalid
    case unauthorized
    /// The server answered but did not accept the report.
    case rejected(String?)
    /// Transport failure or malformed answer: the report may or may not have been received.
    case network
}

@MainActor public protocol TeamOrientBoardAccess: AnyObject {
    var enabled: Bool { get }
    func loadBoard(teamID: Int) async throws -> TeamOrientBoardDetail?
    func loadRanking(ownerType: Int, ownerID: Int) async throws -> [TeamOrientRankingRow]
    /// `POST /api/team/report {teamId, reason}` (mini-program `pages/team/detail`). Returns only after the server accepted it.
    func reportTeam(teamID: Int, reason: String) async throws
}

/// UI state of one report attempt. `.submitted` is reachable only through a non-throwing service call.
public enum TeamReportState: Equatable {
    case idle, submitting, submitted
    /// No service is wired (or not signed in): honest "unavailable", never success.
    case unavailable
    /// Retryable: the report is not known to be recorded.
    case failed(TeamReportFailure)
}

public enum TeamReportSubmission {
    @MainActor public static func run(access: (any TeamOrientBoardAccess)?, teamID: Int, reason: String) async -> TeamReportState {
        guard let access, access.enabled else { return .unavailable }
        do {
            try await access.reportTeam(teamID: teamID, reason: reason)
            return .submitted
        } catch TeamReportFailure.unavailable {
            return .unavailable
        } catch is CancellationError {
            return .idle
        } catch let failure as TeamReportFailure {
            return .failed(failure)
        } catch {
            return .failed(.network)
        }
    }
}

public enum TeamReportRules {
    public static let reasonLimit = 200
    public static func trimmedReason(_ raw: String) -> String { raw.trimmingCharacters(in: .whitespacesAndNewlines) }
}

/// A refused or unreadable orient read. MP `_boardFailure`: ORIENT_DISABLED / ORIENT_NOT_ORIENTEERING /
/// ORIENT_TEAM_NOT_MEMBER hide the board; ORIENT_LOGIN_REQUIRED or a 401 asks to sign in again; anything else is an error.
public struct TeamOrientBoardRefusal: Error, Equatable, Sendable {
    public enum Kind: Equatable, Sendable { case notApplicable, login, error }
    public let errorCode: String?
    public let status: Int
    public let code: Int?
    public init(errorCode: String?, status: Int, code: Int?) { self.errorCode = errorCode; self.status = status; self.code = code }
    public var kind: Kind {
        switch errorCode {
        case "ORIENT_DISABLED", "ORIENT_NOT_ORIENTEERING", "ORIENT_TEAM_NOT_MEMBER": return .notApplicable
        case "ORIENT_LOGIN_REQUIRED": return .login
        default: return status == 401 || code == 401 ? .login : .error
        }
    }
}

@MainActor public final class TeamOrientBoardHTTPAccess: TeamOrientBoardAccess {
    private let configuration: APIConfiguration
    private let transport: any HTTPTransport
    private let session: @MainActor () -> (accountID: Int, token: String)?
    public var enabled: Bool { session() != nil }

    public init(
        configuration: APIConfiguration,
        transport: any HTTPTransport,
        session: @escaping @MainActor () -> (accountID: Int, token: String)?
    ) {
        self.configuration = configuration
        self.transport = transport
        self.session = session
    }

    private func get(_ path: String, query: [URLQueryItem]) async throws -> Any? {
        guard let token = session()?.token, AuthRequestBuilder.isValidToken(token) else {
            throw APIError.unauthorized
        }
        guard var components = URLComponents(url: configuration.baseURL.appendingPathComponent(path), resolvingAgainstBaseURL: false) else {
            throw APIError.invalidRequest
        }
        components.queryItems = query
        guard let url = components.url else { throw APIError.invalidRequest }
        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        request.timeoutInterval = 15
        request.cachePolicy = .reloadIgnoringLocalCacheData
        request.setValue(token, forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        let (data, status) = try await transport.send(request)
        let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any]
        let code = (obj?["code"] as? NSNumber)?.intValue ?? (obj?["code"] as? String).flatMap(Int.init)
        guard (200..<300).contains(status), let obj, code == 200 else {
            // MP team/detail `_boardFailure` reads `errorCode` (and the login state) from a refused read.
            throw TeamOrientBoardRefusal(errorCode: obj?["errorCode"] as? String, status: status, code: code)
        }
        return obj["data"]
    }

    public func loadBoard(teamID: Int) async throws -> TeamOrientBoardDetail? {
        guard teamID > 0 else { return nil }
        let data = try await get("api/orient/team/detail", query: [URLQueryItem(name: "teamId", value: String(teamID))])
        return TeamOrientBoardRules.decodeDetail(data)
    }

    public func loadRanking(ownerType: Int, ownerID: Int) async throws -> [TeamOrientRankingRow] {
        guard ownerType > 0, ownerID > 0 else { return [] }
        let data = try await get("api/orient/team/ranking", query: [
            URLQueryItem(name: "ownerType", value: String(ownerType)),
            URLQueryItem(name: "ownerId", value: String(ownerID))
        ])
        return TeamOrientBoardRules.decodeRanking(data)
    }

    public func reportTeam(teamID: Int, reason: String) async throws {
        let text = TeamReportRules.trimmedReason(reason)
        guard teamID > 0, !text.isEmpty, text.count <= TeamReportRules.reasonLimit else { throw TeamReportFailure.invalid }
        guard enabled, let token = session()?.token else { throw TeamReportFailure.unavailable }
        guard AuthRequestBuilder.isValidToken(token) else { throw TeamReportFailure.unauthorized }
        var request = URLRequest(url: configuration.baseURL.appendingPathComponent("api/team/report"))
        request.httpMethod = "POST"
        request.timeoutInterval = 20
        request.cachePolicy = .reloadIgnoringLocalCacheData
        request.httpBody = try JSONSerialization.data(withJSONObject: ["teamId": teamID, "reason": text], options: [.sortedKeys])
        request.setValue(token, forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        let data: Data, status: Int
        do { (data, status) = try await transport.send(request) }
        catch is CancellationError { throw CancellationError() }
        catch APIError.notConfigured { throw TeamReportFailure.unavailable }
        catch { throw TeamReportFailure.network }
        if status == 401 { throw TeamReportFailure.unauthorized }
        guard (200..<300).contains(status),
              let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let code = obj["code"] as? NSNumber, CFGetTypeID(code) != CFBooleanGetTypeID() else { throw TeamReportFailure.network }
        guard code.intValue == 200 else { throw TeamReportFailure.rejected(obj["msg"] as? String) }
    }
}
