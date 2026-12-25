import CheinRoute
import Foundation
import SwiftUI

// MARK: - Live data seam for `club-director` (活动导演台)
//
// The app registers `L09DirectorData` (App/CheinDataL09ClubOfficeDirectorLive.swift) around the existing
// `PlayDirectorCoordinator`: the CLUB projection (`api/game/session/view`), the director commands
// (`api/game/session/command`) and their receipts (`api/game/session/receipt`). The page only sees the value types
// below: no wire value, no server status word, no id, revision or request id is ever drawn. Ids are kept only to
// name what a command acts on.

/// Where the session is (H3 / D1 / H4 / H5 of the owner's Figma).
public enum L09DirStage: String, Sendable, Equatable {
    /// NOT_PREPARED / DRAFT: H3 已确认 · 开始准备.
    case notStarted
    /// PREPARING / READY: D1 准备总览 · 开始活动.
    case preparing
    /// RUNNING: H4 进行中 · 结束活动.
    case running
    /// PAUSED: H4 with 已暂停.
    case paused
    /// FINISHED / CANCELLED: H5 已结束 · 活动复盘.
    case ended
}

/// The writes the console can offer. The provider puts one here only when the server lists the action in
/// `availableActions` and `PlayDirectorProjection.allows` admits a command for it (and the build may send it).
public enum L09DirControl: String, Sendable, Hashable, CaseIterable {
    case prepare, start, finish, unlock, assign, takeover, broadcast, leaderboard, pause, resume, reject, recapExport
}

public enum L09DirStationState: String, Sendable, Equatable {
    case invited, accepted, ready, active, paused, closed, unknown
}

public enum L09DirTeamState: String, Sendable, Equatable {
    case preparing, running, completed, blocked, paused, error, unknown
}

public struct L09DirStationLive: Sendable, Equatable, Identifiable {
    public let id: Int
    public let name: String?
    public let state: L09DirStationState
    /// Submissions waiting for the merchant's check.
    public let pendingCount: Int?
    /// The pause reason the server sent (shown as written, never a code).
    public let note: String?

    public init(id: Int, name: String?, state: L09DirStationState, pendingCount: Int?, note: String?) {
        self.id = id
        self.name = name
        self.state = state
        self.pendingCount = pendingCount
        self.note = note
    }
}

public struct L09DirTeamLive: Sendable, Equatable, Identifiable {
    public let id: String
    /// The server's team id, for a 定向广播 to this team (nil when the read carries none).
    public let teamID: Int?
    public let name: String?
    public let state: L09DirTeamState
    public let memberCount: Int?
    public let done: Int?
    public let total: Int?
    /// The server's issue text for a stuck team.
    public let issue: String?

    public init(id: String, teamID: Int?, name: String?, state: L09DirTeamState, memberCount: Int?, done: Int?, total: Int?,
                issue: String?) {
        self.id = id
        self.teamID = teamID
        self.name = name
        self.state = state
        self.memberCount = memberCount
        self.done = done
        self.total = total
        self.issue = issue
    }
}

/// One member of a team, with the role the server holds for them.
public struct L09DirMemberLive: Sendable, Equatable, Identifiable {
    public var id: String { String(teamID) + ":" + String(memberID) }
    public let teamID: Int
    public let memberID: Int
    public let name: String?
    public let teamName: String?
    public let roleCode: String?
    public let roleName: String?
    public let confirmed: Bool

    public init(teamID: Int, memberID: Int, name: String?, teamName: String?, roleCode: String?, roleName: String?, confirmed: Bool) {
        self.teamID = teamID
        self.memberID = memberID
        self.name = name
        self.teamName = teamName
        self.roleCode = roleCode
        self.roleName = roleName
        self.confirmed = confirmed
    }
}

public struct L09DirRoleLive: Sendable, Equatable, Identifiable {
    public var id: String { code }
    public let code: String
    public let label: String
    /// Members holding the role (nil when the server did not send every count).
    public let count: Int?

    public init(code: String, label: String, count: Int?) {
        self.code = code
        self.label = label
        self.count = count
    }
}

public struct L09DirChapterLive: Sendable, Equatable, Identifiable {
    public let id: Int
    public let title: String?
    public let waitingTeams: Int?

    public init(id: Int, title: String?, waitingTeams: Int?) {
        self.id = id
        self.title = title
        self.waitingTeams = waitingTeams
    }
}

/// One 现场事件 row and the ways it may be handled (only the modes whose command the server would admit).
public struct L09DirIncidentLive: Sendable, Equatable, Identifiable {
    public enum Kind: String, Sendable, Equatable { case paused, backlog, pendingSubmit, rejected }
    /// 恢复本站 (paused stop), 暂停本站, 兜底完成 (a pause bound to the stop's one approved plan), 驳回重交.
    public enum Mode: String, Sendable, Equatable { case resume, pause, fallback, reject }
    public let id: String
    public let kind: Kind
    public let place: String?
    public let detail: String?
    public let nodeID: Int?
    public let submissionID: Int?
    public let modes: [Mode]

    public init(id: String, kind: Kind, place: String?, detail: String?, nodeID: Int?, submissionID: Int?, modes: [Mode]) {
        self.id = id
        self.kind = kind
        self.place = place
        self.detail = detail
        self.nodeID = nodeID
        self.submissionID = submissionID
        self.modes = modes
    }
}

public struct L09DirBroadcastLive: Sendable, Equatable, Identifiable {
    public enum Delivery: String, Sendable, Equatable { case delivered, failed, sending, unknown }
    public let id: String
    public let content: String?
    public let target: String?
    public let delivery: Delivery

    public init(id: String, content: String?, target: String?, delivery: Delivery) {
        self.id = id
        self.content = content
        self.target = target
        self.delivery = delivery
    }
}

/// D9 活动复盘, the privacy-safe recap (`PlayDirectorRecap.normalize`).
public struct L09DirRecapLive: Sendable, Equatable {
    public let paid: Int
    public let arrived: Int
    public let submitted: Int
    public let completedTeams: Int
    public let eligibleTeams: Int
    public let normalCompleters: Int
    public let fallbackCompleters: Int

    public init(paid: Int, arrived: Int, submitted: Int, completedTeams: Int, eligibleTeams: Int,
                normalCompleters: Int, fallbackCompleters: Int) {
        self.paid = paid
        self.arrived = arrived
        self.submitted = submitted
        self.completedTeams = completedTeams
        self.eligibleTeams = eligibleTeams
        self.normalCompleters = normalCompleters
        self.fallbackCompleters = fallbackCompleters
    }
}

/// The console for one session, as the server last confirmed it.
public struct L09DirDesk: Sendable, Equatable {
    public let stage: L09DirStage
    public let title: String?
    /// The theme (server `club.topicId`), for 编辑主题内容; nil when the read carries none.
    public let topicID: Int?
    public let controls: Set<L09DirControl>
    public let readyStations: Int?
    public let requiredStations: Int?
    /// The server's readiness lines (already human text).
    public let blockers: [String]
    public let stations: [L09DirStationLive]
    public let teams: [L09DirTeamLive]
    public let members: [L09DirMemberLive]
    public let roles: [L09DirRoleLive]
    public let chapters: [L09DirChapterLive]
    public let incidents: [L09DirIncidentLive]
    public let broadcasts: [L09DirBroadcastLive]
    public let leaderboardVisible: Bool?
    public let recap: L09DirRecapLive?

    public init(stage: L09DirStage, title: String?, topicID: Int?, controls: Set<L09DirControl>, readyStations: Int?,
                requiredStations: Int?, blockers: [String], stations: [L09DirStationLive], teams: [L09DirTeamLive],
                members: [L09DirMemberLive], roles: [L09DirRoleLive], chapters: [L09DirChapterLive],
                incidents: [L09DirIncidentLive], broadcasts: [L09DirBroadcastLive], leaderboardVisible: Bool?,
                recap: L09DirRecapLive?) {
        self.stage = stage
        self.title = title
        self.topicID = topicID
        self.controls = controls
        self.readyStations = readyStations
        self.requiredStations = requiredStations
        self.blockers = blockers
        self.stations = stations
        self.teams = teams
        self.members = members
        self.roles = roles
        self.chapters = chapters
        self.incidents = incidents
        self.broadcasts = broadcasts
        self.leaderboardVisible = leaderboardVisible
        self.recap = recap
    }
}

/// The hero's cover and dates from the event's own read (`api/activity/info`); a part is nil when the read has no value.
public struct L09DirHeroInfo: Sendable, Equatable {
    /// An https address.
    public let coverURL: String?
    /// 12月26日 – 12月27日
    public let dates: String?
    /// Dec 26 – Dec 27
    public let datesEn: String?

    public init(coverURL: String?, dates: String?, datesEn: String?) {
        self.coverURL = coverURL
        self.dates = dates
        self.datesEn = datesEn
    }
}

/// Who a 定向广播 goes to (the server's ALL / TEAM / ROLE).
public enum L09DirAudience: Sendable, Hashable {
    case all
    case team(Int)
    case role(String)
}

/// One director command, in the page's words. The provider turns it into the existing `PlayDirectorCommand`.
public enum L09DirIntent: Sendable, Equatable {
    case prepare
    case start
    case finish
    case unlock(chapterID: Int, reason: String)
    case assign(teamID: Int, memberID: Int, roleCode: String)
    case takeover(teamID: Int, sourceMemberID: Int, targetMemberID: Int, reason: String)
    case broadcast(L09DirAudience, content: String)
    case leaderboard(visible: Bool)
    /// 暂停本站; `fallbackPlan` true is 兜底完成 (the stop's one approved plan rides along).
    case pauseStation(nodeID: Int, reason: String, fallbackPlan: Bool)
    case resumeStation(nodeID: Int)
    case reject(submissionID: Int, reason: String)
}

/// Why the console could not be read.
public enum L09DirFailure: String, Sendable, Equatable {
    case error, offline, signedOut, noPermission, missingParam
    /// The event is not prepared and this person may not prepare it (`GAME_SESSION_NOT_PREPARED`, code 601).
    case notPrepared
}

/// The state of the last write.
public enum L09DirWrite: Sendable, Equatable {
    case idle
    case sending
    /// The answer got lost: the server may or may not have applied it. Locked until 查看结果 settles it.
    /// `resend` is true once the server confirmed it holds no result, so the exact same request may go again.
    case unknown(resend: Bool)
    /// The receipt said APPLIED and the read after it is what the page shows.
    case applied
    /// The server refused it (FAILED receipt or a refusal).
    case rejected
    /// Someone else changed the event meanwhile: the page read again.
    case conflict
}

public struct L09DirLiveState: Sendable, Equatable {
    public let desk: L09DirDesk?
    public let failure: L09DirFailure?
    public let write: L09DirWrite

    public init(desk: L09DirDesk?, failure: L09DirFailure?, write: L09DirWrite) {
        self.desk = desk
        self.failure = failure
        self.write = write
    }

    public static let loading = L09DirLiveState(desk: nil, failure: nil, write: .idle)
}

@MainActor public protocol L09DirectorData: AnyObject {
    /// This build may read the CLUB view (the request gate). False: no read is sent and the page says 读取失败.
    var l09CanRead: Bool { get }
    /// Reads the console again (first open, pull, and the poll while the event runs).
    func l09Director(activityID: Int) async -> L09DirLiveState
    /// Sends one command; answers after the receipt and the read that follows it.
    func l09DirectorSend(activityID: Int, _ intent: L09DirIntent) async -> L09DirLiveState
    /// 查看结果 for a lost answer: asks the server for the receipt of the pending command (or, once it holds none,
    /// sends exactly that request again).
    func l09DirectorSettle(activityID: Int) async -> L09DirLiveState
    /// The privacy-safe recap export as text, nil when it could not be made.
    func l09DirectorRecapExport(activityID: Int) async -> String?
    /// The hero's cover and dates (the event read); nil when it fails. The console never waits for it.
    func l09DirectorHero(activityID: Int) async -> L09DirHeroInfo?
}

public extension L09DirectorData {
    /// Default: no event read; the hero keeps the raised ground and no date line.
    func l09DirectorHero(activityID: Int) async -> L09DirHeroInfo? { nil }
}
