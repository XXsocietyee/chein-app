#if DEBUG
import CheinRoute
import Foundation
import SwiftUI

/// The live 活动导演台 with scripted answers: `club-director` states `live-before`, `live-running`, `live-paused` and
/// `live-ended` (and `live-recap`, the D9 push from `live-ended`) in CheinHost and previews, beside the approved page's
/// sample states. Debug builds only; the app itself never shows it. A write answers after a short delay with APPLIED
/// and the session as the server would read it next.
@MainActor
final class L09DirectorLiveSample: L09DirectorData {
    static let activityID = 4101
    let l09CanRead = true
    private static var made: [String: L09DirectorLiveSample] = [:]

    static func shared(for state: String) -> L09DirectorLiveSample {
        if let sample = made[state] { return sample }
        let sample = L09DirectorLiveSample(state: state)
        made[state] = sample
        return sample
    }

    private var stage: L09DirStage
    /// `live-no-permission`: the server refuses this person (仅该场俱乐部主理人可操作).
    private let refused: Bool
    private var stations: [L09DirStationLive]
    private var teams: [L09DirTeamLive]
    private var members: [L09DirMemberLive]
    private var chapters: [L09DirChapterLive]
    private var incidents: [L09DirIncidentLive]
    private var broadcasts: [L09DirBroadcastLive]
    private var leaderboardVisible: Bool?

    private init(state: String) {
        let first: L09DirStage
        switch state {
        case "live-before": first = .notStarted
        case "live-preparing": first = .preparing
        case "live-paused": first = .paused
        case "live-ended", "live-recap": first = .ended
        default: first = .running
        }
        stage = first
        refused = state == "live-no-permission"
        stations = Self.stations(for: first)
        teams = Self.teams(for: first)
        members = Self.members
        chapters = first == .running || first == .paused ? Self.chapters : []
        incidents = first == .running ? Self.incidents : (first == .paused ? [Self.pausedIncident] : [])
        broadcasts = first == .notStarted ? [] : Self.broadcasts
        leaderboardVisible = first == .ended ? true : nil
    }

    // MARK: L09DirectorData

    func l09Director(activityID: Int) async -> L09DirLiveState {
        try? await Task.sleep(for: .milliseconds(450))
        if refused { return L09DirLiveState(desk: nil, failure: .noPermission, write: .idle) }
        return L09DirLiveState(desk: desk, failure: nil, write: .idle)
    }

    func l09DirectorSend(activityID: Int, _ intent: L09DirIntent) async -> L09DirLiveState {
        try? await Task.sleep(for: .milliseconds(700))
        apply(intent)
        return L09DirLiveState(desk: desk, failure: nil, write: .applied)
    }

    func l09DirectorSettle(activityID: Int) async -> L09DirLiveState {
        L09DirLiveState(desk: desk, failure: nil, write: .idle)
    }

    func l09DirectorHero(activityID: Int) async -> L09DirHeroInfo? {
        L09DirHeroInfo(coverURL: "topic-template/covers/topic-fe-night.jpg", dates: "12月26日 – 12月27日", datesEn: "Dec 26 – Dec 27")
    }

    func l09DirectorRecapExport(activityID: Int) async -> String? {
        "外滩夜行 · 霓虹拾光 · 活动复盘\n付费 24 · 到场 18 · 提交 16\n完成队伍 3 / 4"
    }

    // MARK: Scripted answers

    private func apply(_ intent: L09DirIntent) {
        switch intent {
        case .prepare:
            stage = .preparing
            stations = stations.map { L09DirStationLive(id: $0.id, name: $0.name, state: $0.id == 703 ? .accepted : .ready, pendingCount: nil, note: nil) }
        case .start:
            stage = .running
            stations = Self.stations(for: .running)
            teams = Self.teams(for: .running)
            chapters = Self.chapters
            incidents = Self.incidents
            broadcasts = Self.broadcasts
        case .finish:
            stage = .ended
            chapters = []
            incidents = []
            leaderboardVisible = true
        case .leaderboard(let visible):
            leaderboardVisible = visible
        case .unlock(let id, _):
            chapters.removeAll { $0.id == id }
        case .assign(let team, let member, let code):
            let label = Self.roles.first { $0.code == code }?.label
            members = members.map { (row: L09DirMemberLive) -> L09DirMemberLive in
                guard row.teamID == team, row.memberID == member else { return row }
                return L09DirMemberLive(teamID: row.teamID, memberID: row.memberID, name: row.name, teamName: row.teamName,
                                        roleCode: code, roleName: label, confirmed: false)
            }
        case .takeover(let team, let source, let target, _):
            let from = members.first { $0.teamID == team && $0.memberID == source }
            members = members.map { (row: L09DirMemberLive) -> L09DirMemberLive in
                if row.teamID == team, row.memberID == target {
                    return L09DirMemberLive(teamID: team, memberID: target, name: row.name, teamName: row.teamName,
                                            roleCode: from?.roleCode, roleName: from?.roleName, confirmed: true)
                }
                if row.teamID == team, row.memberID == source {
                    return L09DirMemberLive(teamID: team, memberID: source, name: row.name, teamName: row.teamName,
                                            roleCode: nil, roleName: nil, confirmed: false)
                }
                return row
            }
        case .broadcast(_, let content):
            broadcasts.insert(L09DirBroadcastLive(id: "b\(broadcasts.count + 1)", content: content, target: nil, delivery: .delivered), at: 0)
        case .pauseStation(let node, let reason, _):
            incidents.removeAll { $0.nodeID == node }
            stations = stations.map { $0.id == node ? L09DirStationLive(id: node, name: $0.name, state: .paused, pendingCount: $0.pendingCount, note: reason) : $0 }
            if let station = stations.first(where: { $0.id == node }) {
                incidents.insert(L09DirIncidentLive(id: "pause:\(node)", kind: .paused, place: station.name, detail: reason,
                                                    nodeID: node, submissionID: nil, modes: [.resume]), at: 0)
            }
        case .resumeStation(let node):
            incidents.removeAll { $0.nodeID == node }
            stations = stations.map { $0.id == node ? L09DirStationLive(id: node, name: $0.name, state: .active, pendingCount: nil, note: nil) : $0 }
        case .reject(let id, let reason):
            incidents = incidents.map { (row: L09DirIncidentLive) -> L09DirIncidentLive in
                guard row.submissionID == id else { return row }
                return L09DirIncidentLive(id: row.id, kind: .rejected, place: row.place, detail: reason, nodeID: nil, submissionID: id, modes: [])
            }
        }
    }

    private var desk: L09DirDesk {
        var controls: Set<L09DirControl> = []
        switch stage {
        case .notStarted: controls = [.prepare, .assign, .broadcast]
        case .preparing:
            controls = [.assign, .takeover, .broadcast]
            if stations.allSatisfy({ $0.state == .ready }) { controls.insert(.start) }
        case .running:
            controls = [.finish, .assign, .takeover, .broadcast]
            if !chapters.isEmpty { controls.insert(.unlock) }
            for incident in incidents {
                for mode in incident.modes {
                    switch mode {
                    case .pause, .fallback: controls.insert(.pause)
                    case .resume: controls.insert(.resume)
                    case .reject: controls.insert(.reject)
                    }
                }
            }
        case .paused: controls = [.finish, .broadcast, .resume]
        case .ended: controls = [.leaderboard, .recapExport]
        }
        let ready = stations.filter { $0.state == .ready || $0.state == .active }.count
        return L09DirDesk(
            stage: stage, title: "外滩夜行 · 霓虹拾光", topicID: 3021, controls: controls,
            readyStations: ready, requiredStations: stations.count,
            blockers: stage == .preparing && ready < stations.count ? ["第 3 站 上海大厦 商家未确认物料"] : [],
            stations: stations, teams: teams, members: members, roles: Self.roles, chapters: chapters,
            incidents: incidents, broadcasts: broadcasts, leaderboardVisible: leaderboardVisible,
            recap: stage == .ended
                ? L09DirRecapLive(paid: 24, arrived: 18, submitted: 16, completedTeams: 3, eligibleTeams: 4,
                                  normalCompleters: 14, fallbackCompleters: 3)
                : nil
        )
    }

    // MARK: The session (外滩, real places; members in Chinese and English)

    private static let stopNames: [(Int, String)] = [(701, "外白渡桥"), (702, "礼查饭店"), (703, "上海大厦"), (704, "邮政大楼"), (705, "四行仓库")]

    private static func stations(for stage: L09DirStage) -> [L09DirStationLive] {
        stopNames.map { (stop: (Int, String)) -> L09DirStationLive in
            let state: L09DirStationState
            switch stage {
            case .notStarted: state = stop.0 <= 702 ? .accepted : .invited
            case .preparing: state = stop.0 == 703 ? .accepted : .ready
            case .running: state = stop.0 == 703 ? .paused : .active
            case .paused: state = .paused
            case .ended: state = .closed
            }
            return L09DirStationLive(id: stop.0, name: stop.1, state: state, pendingCount: stage == .running && stop.0 == 704 ? 3 : nil,
                                     note: stage == .running && stop.0 == 703 ? "商家临时排队，预计 15 分钟" : nil)
        }
    }

    private static func teams(for stage: L09DirStage) -> [L09DirTeamLive] {
        func team(_ id: Int, _ name: String, _ people: Int, _ done: Int, _ state: L09DirTeamState, _ issue: String? = nil) -> L09DirTeamLive {
            L09DirTeamLive(id: String(id), teamID: id, name: name, state: state, memberCount: people, done: done, total: 5, issue: issue)
        }
        switch stage {
        case .notStarted, .preparing:
            return [team(61, "一队 · 梧桐", 4, 0, .preparing), team(62, "二队 · 霓虹", 5, 0, .preparing),
                    team(63, "三队 · 苏河", 4, 0, .preparing), team(64, "四队 · 夜灯", 3, 0, .preparing)]
        case .running:
            return [team(61, "一队 · 梧桐", 4, 3, .running), team(62, "二队 · 霓虹", 5, 5, .completed),
                    team(63, "三队 · 苏河", 4, 2, .blocked, "第 3 站待提交"), team(64, "四队 · 夜灯", 3, 1, .running)]
        case .paused:
            return [team(61, "一队 · 梧桐", 4, 3, .paused), team(62, "二队 · 霓虹", 5, 5, .completed),
                    team(63, "三队 · 苏河", 4, 2, .paused), team(64, "四队 · 夜灯", 3, 1, .paused)]
        case .ended:
            return [team(61, "一队 · 梧桐", 4, 5, .completed), team(62, "二队 · 霓虹", 5, 5, .completed),
                    team(63, "三队 · 苏河", 4, 4, .completed), team(64, "四队 · 夜灯", 3, 3, .running)]
        }
    }

    private static let roles: [L09DirRoleLive] = [
        L09DirRoleLive(code: "GUIDE", label: "向导", count: 3),
        L09DirRoleLive(code: "WIRE", label: "电报员", count: 3),
        L09DirRoleLive(code: "NOTE", label: "记录员", count: 1)
    ]

    private static let members: [L09DirMemberLive] = {
        func member(_ team: Int, _ teamName: String, _ id: Int, _ name: String, _ code: String?, _ role: String?, _ confirmed: Bool) -> L09DirMemberLive {
            L09DirMemberLive(teamID: team, memberID: id, name: name, teamName: teamName, roleCode: code, roleName: role, confirmed: confirmed)
        }
        return [
            member(61, "一队 · 梧桐", 9101, "林夏", "GUIDE", "向导", true),
            member(61, "一队 · 梧桐", 9102, "Kiki Zhang", "WIRE", "电报员", true),
            member(61, "一队 · 梧桐", 9103, "周屿", nil, nil, false),
            member(62, "二队 · 霓虹", 9201, "阿KEN", "GUIDE", "向导", true),
            member(62, "二队 · 霓虹", 9202, "Momo Li", "NOTE", "记录员", true),
            member(63, "三队 · 苏河", 9301, "许棠", nil, nil, false),
            member(63, "三队 · 苏河", 9302, "Leo Chen", "GUIDE", "向导", false),
            member(64, "四队 · 夜灯", 9401, "老周", "WIRE", "电报员", true),
            member(64, "四队 · 夜灯", 9402, "小鹿", nil, nil, false)
        ]
    }()

    private static let chapters: [L09DirChapterLive] = [
        L09DirChapterLive(id: 82, title: "第二章 · 霓虹拾光", waitingTeams: 2),
        L09DirChapterLive(id: 83, title: "第三章 · 苏河湾夜话", waitingTeams: nil)
    ]

    private static let pausedIncident = L09DirIncidentLive(id: "pause:703", kind: .paused, place: "上海大厦", detail: "商家临时排队，预计 15 分钟",
                                                           nodeID: 703, submissionID: nil, modes: [.resume])

    private static let incidents: [L09DirIncidentLive] = [
        pausedIncident,
        L09DirIncidentLive(id: "backlog:704", kind: .backlog, place: "邮政大楼", detail: "3 条待核验", nodeID: 704, submissionID: nil, modes: [.pause, .fallback]),
        L09DirIncidentLive(id: "sub:5512", kind: .pendingSubmit, place: "礼查饭店", detail: "三队 · 苏河", nodeID: nil, submissionID: 5512, modes: [.reject]),
        L09DirIncidentLive(id: "sub:5508", kind: .rejected, place: "外白渡桥", detail: "四队 · 夜灯 · 照片不符", nodeID: nil, submissionID: 5508, modes: [])
    ]

    private static let broadcasts: [L09DirBroadcastLive] = [
        L09DirBroadcastLive(id: "b2", content: "第 3 站商家临时排队，先去第 4 站，回头再补。", target: "三队 · 苏河", delivery: .sending),
        L09DirBroadcastLive(id: "b1", content: "19:30 在外白渡桥北侧集合。", target: nil, delivery: .delivered)
    ]
}

#Preview("club-director live running") {
    OfficeHost { DirectorScreen(state: "live-running") }
}

#Preview("club-director live preparing") {
    OfficeHost { DirectorScreen(state: "live-preparing") }
}

#Preview("club-director live before") {
    OfficeHost { DirectorScreen(state: "live-before") }
}

#Preview("club-director live paused") {
    OfficeHost { DirectorScreen(state: "live-paused") }
}

#Preview("club-director live ended") {
    OfficeHost { DirectorScreen(state: "live-ended") }
}
#endif
