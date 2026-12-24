import CheinRoute
import Foundation
import L09ClubOffice
import Network
import SwiftUI

/// Live `club-director` (活动导演台) for lane L09ClubOffice, around the existing `PlayDirectorCoordinator`
/// (`AppSession.playDirector(activityID:)`): the CLUB projection, the director commands and their receipts. No new
/// request: reads and commands are `PlayExperienceService.directorProjection` / `directorCommand` / `directorReceipt`,
/// and the recap export is `exportRecap()`. Nothing else: the old screen keeps its own default ending.
///
/// The page gets value types only. A write is offered only when the server lists the action in `availableActions`,
/// `PlayDirectorProjection.allows` admits a command for it, and the coordinator's service may send that action in this
/// build (`PlayDirectorGate.capability(for:enabled:)`). A success is reported only after the receipt said APPLIED and the projection was read again.
@MainActor final class L09DirectorLive: L09DirectorData, CheinDirectorAccess {
    /// Per activity: the receipt of a lost answer could not be read, so the exact same request may go again.
    private var resend: [Int: Bool] = [:]
    private let path: L09DirectorPath?
    /// The retained coordinator for an activity (`AppSession.playDirector`); tests pass one on a fake transport.
    private let director: (Int) -> PlayDirectorCoordinator?
    private let isSignedIn: () -> Bool
    /// The session's cover and dates from the app's activity read (`AppSession.activityDetail`), once per session.
    private let heroRead: ((Int) async -> L09DirectorHero?)?
    private var hero: [Int: L09DirectorHero] = [:]
    /// Tests only: a fixed list in place of what the coordinator's service may send.
    private let admittedOverride: Set<PlayDirectorAction>?
    /// This build may read the CLUB view (`PlayDirectorGate.admitsClubView`).
    let readsClubView: Bool

    init(session: AppSession) {
        path = L09DirectorPath()
        admittedOverride = nil
        readsClubView = PlayDirectorGate.admitsClubView
        director = { [weak session] (activityID: Int) -> PlayDirectorCoordinator? in session?.playDirector(activityID: activityID) }
        isSignedIn = { [weak session] () -> Bool in
            guard let session else { return false }
            return session.token != nil && session.clubIdentity.isSignedIn
        }
        heroRead = { [weak session] (activityID: Int) -> L09DirectorHero? in
            guard let session, case .allowed(let detail)? = try? await session.activityDetail(id: activityID) else { return nil }
            return L09DirectorHero(detail.summary)
        }
    }

    /// Tests: the coordinator without an `AppSession` (no default-ending reads, no network path).
    init(director: @escaping (Int) -> PlayDirectorCoordinator?, signedIn: @escaping () -> Bool,
         admitted: Set<PlayDirectorAction>? = nil, readsClubView: Bool = true) {
        path = nil
        self.director = director
        isSignedIn = signedIn
        heroRead = nil
        admittedOverride = admitted
        self.readsClubView = readsClubView
    }

    /// What this build may send on this coordinator: per action, `PlayDirectorGate.capability(for:enabled:)` on the
    /// service the app gave it (`.clubDirectorConsole` sends exactly `PlayDirectorGate.admittedActions`).
    func admitted(_ model: PlayDirectorCoordinator) -> Set<PlayDirectorAction> {
        if let admittedOverride { return admittedOverride }
        return Self.admitted(enabled: model.service.enabled)
    }

    static func admitted(enabled: Set<PlayExperienceCapability>) -> Set<PlayDirectorAction> {
        Set(PlayDirectorAction.allCases.filter { (action: PlayDirectorAction) -> Bool in
            PlayDirectorGate.capability(for: action, enabled: enabled) != nil
        })
    }

    var l09CanRead: Bool { readsClubView }
    var canReadDirector: Bool { readsClubView }

    // MARK: L09DirectorData

    func l09Director(activityID: Int) async -> L09DirLiveState {
        guard activityID > 0 else { return L09DirLiveState(desk: nil, failure: .missingParam, write: .idle) }
        guard isSignedIn() else { return L09DirLiveState(desk: nil, failure: .signedOut, write: .idle) }
        // The gate refuses the CLUB read in this build: send nothing, say 读取失败.
        guard readsClubView, let model = director(activityID) else {
            return L09DirLiveState(desk: nil, failure: .error, write: .idle)
        }
        await model.load()
        if hero[activityID] == nil, model.projection != nil, let heroRead, let read = await heroRead(activityID) {
            hero[activityID] = read
        }
        return state(model, activityID: activityID, write: nil)
    }

    func l09DirectorSend(activityID: Int, _ intent: L09DirIntent) async -> L09DirLiveState {
        guard isSignedIn(), let model = director(activityID) else {
            return L09DirLiveState(desk: nil, failure: .signedOut, write: .idle)
        }
        if model.pending == nil, model.phase != "ready", model.phase != "submitting" {
            // A read is running (the 15 s poll) or the last one failed: read once, then decide on that projection.
            await model.load()
        }
        guard model.phase == "ready", model.pending == nil, let projection = model.projection else {
            // Nothing was sent: a lost answer is still open, or the read failed.
            return state(model, activityID: activityID, write: model.phase == "unknown" ? nil : .rejected)
        }
        guard let command = L09DirectorMap.command(intent, projection: projection),
              admitted(model).contains(command.action), projection.allows(command) else {
            // The control is really gone on the server's newest projection: say so, show that projection.
            return state(model, activityID: activityID, write: .conflict)
        }
        resend[activityID] = false
        await model.submit(command)
        return await settled(model, activityID: activityID)
    }

    func l09DirectorSettle(activityID: Int) async -> L09DirLiveState {
        guard isSignedIn(), let model = director(activityID) else {
            return L09DirLiveState(desk: nil, failure: .signedOut, write: .idle)
        }
        guard model.phase == "unknown" else { return state(model, activityID: activityID, write: nil) }
        if resend[activityID] == true {
            await model.retryExact()
        } else {
            await model.recover()
        }
        if model.phase == "unknown", model.issue != nil {
            // The receipt could not be read (a PENDING receipt leaves no issue): offer the exact same request again,
            // which the server applies at most once for its request id.
            resend[activityID] = true
        }
        return await settled(model, activityID: activityID)
    }

    func l09DirectorRecapExport(activityID: Int) async -> String? {
        guard isSignedIn(), let model = director(activityID) else { return nil }
        return await model.exportRecap()
    }

    // MARK: Writes

    /// After `submit` / `recover` / `retryExact`: the receipt decides what the page may say.
    private func settled(_ model: PlayDirectorCoordinator, activityID: Int) async -> L09DirLiveState {
        switch model.phase {
        case "ready":
            // `accept` sets `ready` only after an APPLIED receipt and the projection read that follows it.
            resend[activityID] = false
            return state(model, activityID: activityID, write: model.receipt?.outcome == "APPLIED" ? .applied : .idle)
        case "unknown":
            return state(model, activityID: activityID, write: .unknown(resend: resend[activityID] ?? false))
        case "rejected", "disabled":
            let reason = Self.refusal(model)
            resend[activityID] = false
            if reason == .forbidden {
                // The right is gone: the page shows 当前身份不能使用导演台, not 活动已更新.
                return L09DirLiveState(desk: nil, failure: .noPermission, write: .idle)
            }
            await model.load()
            return state(model, activityID: activityID, write: reason == .conflict ? .conflict : .rejected)
        default:
            return state(model, activityID: activityID, write: nil)
        }
    }

    // MARK: State

    /// The coordinator in the page's words. `write` nil: what the coordinator's phase says on its own.
    /// A read that failed is always returned as a failure: with the last desk when the console may stay (加载失败 on a
    /// pull), with none when the right or the session is gone or the event is not prepared for this person.
    private func state(_ model: PlayDirectorCoordinator, activityID: Int, write: L09DirWrite?) -> L09DirLiveState {
        let phaseWrite: L09DirWrite
        switch model.phase {
        case "submitting": phaseWrite = .sending
        case "unknown": phaseWrite = .unknown(resend: resend[activityID] ?? false)
        default: phaseWrite = .idle
        }
        let shown: L09DirWrite
        if case .unknown = phaseWrite { shown = phaseWrite } else { shown = write ?? phaseWrite }
        if model.phase == "stale" {
            return L09DirLiveState(desk: nil, failure: isSignedIn() ? .error : .signedOut, write: .idle)
        }
        let readFailed = model.pending == nil && ["failed", "rejected", "disabled"].contains(model.phase)
        if readFailed {
            let failure = Self.readFailure(model.issue, offline: path?.offline ?? false)
            if [.noPermission, .signedOut, .notPrepared].contains(failure.0) {
                return L09DirLiveState(desk: nil, failure: failure.0, write: .idle, detail: failure.1)
            }
            let desk = model.projection.map { (projection: PlayDirectorProjection) -> L09DirDesk in
                var kept = L09DirectorMap.desk(projection, admitted: admitted(model), recapReady: false)
                kept.coverURL = hero[activityID]?.cover
                kept.datesText = hero[activityID]?.dates
                kept.datesTextEn = hero[activityID]?.datesEn
                return kept
            }
            return L09DirLiveState(desk: desk, failure: failure.0, write: shown, detail: failure.1)
        }
        guard let projection = model.projection else {
            if model.phase == "loading" || model.phase == "idle" { return .loading }
            let failure = Self.readFailure(model.issue, offline: path?.offline ?? false)
            return L09DirLiveState(desk: nil, failure: failure.0, write: .idle, detail: failure.1)
        }
        var desk = L09DirectorMap.desk(projection, admitted: admitted(model), recapReady: model.phase == "ready")
        desk.coverURL = hero[activityID]?.cover
        desk.datesText = hero[activityID]?.dates
        desk.datesTextEn = hero[activityID]?.datesEn
        return L09DirLiveState(desk: desk, failure: nil, write: shown)
    }

    /// A failed read in the page's words, with the server's sentence as the detail of an ordinary refusal.
    static func readFailure(_ issue: PlayExperienceError?, offline: Bool) -> (L09DirFailure, String?) {
        switch issue {
        case .unauthorized?: return (.signedOut, nil)
        case .rejected(let code, _)? where code == 401: return (.signedOut, nil)
        case .rejected(let code, _)? where code == 403: return (.noPermission, nil)
        case .rejected(let code, let message)?:
            let text = L09DirectorServerWords.clean(message)
            if let text, L09DirectorServerWords.forbidden.contains(text) { return (.noPermission, nil) }
            if code == L09DirectorServerWords.notPreparedCode || text == L09DirectorServerWords.notPrepared { return (.notPrepared, nil) }
            return (.error, text)
        default: return (offline ? .offline : .error, nil)
        }
    }

    static func failure(_ issue: PlayExperienceError?, offline: Bool) -> L09DirFailure { readFailure(issue, offline: offline).0 }

    enum Refusal: Equatable { case forbidden, conflict, other }

    /// Why a command (or its receipt) was refused, by the server's own sentence: the refusal's `msg`, or the words of a
    /// FAILED receipt (its `result`). The client error keeps only `code` and `msg`, so the sentences are the key.
    static func refusal(_ model: PlayDirectorCoordinator) -> Refusal {
        var words: [String] = []
        if case .rejected(_, let message)? = model.issue, let text = L09DirectorServerWords.clean(message) { words.append(text) }
        if let receipt = model.receipt, receipt.outcome == "FAILED" {
            let result = receipt.result
            let values: [PlayWireValue] = [result] + (result.object.map { Array($0.values) } ?? [])
            words += values.compactMap { (value: PlayWireValue) -> String? in L09DirectorServerWords.clean(value.text) }
        }
        return refusal(words: words)
    }

    static func refusal(words: [String]) -> Refusal {
        if words.contains(where: { L09DirectorServerWords.forbidden.contains($0) }) { return .forbidden }
        if words.contains(where: { L09DirectorServerWords.stale.contains($0) }) { return .conflict }
        return .other
    }
}

/// The hero's cover and dates from the app's activity read (only values the read has).
struct L09DirectorHero: Equatable {
    let cover: String?
    let dates: String?
    let datesEn: String?

    init(_ summary: ActivitySummary) {
        let image = summary.imageURL?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        cover = image.hasPrefix("https://") ? image : nil
        dates = Self.dates(start: summary.startDate, end: summary.endDate, english: false)
        datesEn = Self.dates(start: summary.startDate, end: summary.endDate, english: true)
    }

    /// 12月26日 – 12月27日 / Dec 26 – Dec 27 (one day: 12月26日); nil when the read has no start.
    static func dates(start: String?, end: String?, english: Bool) -> String? {
        let months = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]
        func day(_ raw: String?) -> String? {
            let parts = (raw ?? "").prefix(10).split(separator: "-").compactMap { Int($0) }
            guard parts.count == 3, (1...12).contains(parts[1]) else { return nil }
            return english ? "\(months[parts[1] - 1]) \(parts[2])" : "\(parts[1])月\(parts[2])日"
        }
        guard let first = day(start) else { return nil }
        guard let last = day(end), last != first else { return first }
        return "\(first) – \(last)"
    }
}

/// The sentences the server sends (chengyin `GameSessionRuntimeServiceImpl`, `fd13c067`) with the reason codes the
/// client error does not keep (`PlayExperienceError.rejected(code, msg)`), so the page decides by them.
enum L09DirectorServerWords {
    /// GAME_FORBIDDEN_SCOPE: `requireClubOwner` (CLUB view, recap, director commands), `preauthorize` (CLUB_ACTIONS from
    /// another perspective), `requireRunStaff`, and `view` for a perspective it doesn't serve.
    static let forbidden: Set<String> = ["仅该场俱乐部主理人可操作", "仅俱乐部主理人可执行该操作", "当前账号没有本场操作权限", "无权查看该游戏视图"]
    /// GAME_SESSION_NOT_PREPARED: the view answers it with code 601 (`AjaxResult.warn`); a command with this sentence.
    static let notPrepared = "本场游戏尚未准备"
    static let notPreparedCode = 601
    /// GAME_STATE_CONFLICT for a stale `expectedRevision` (`command`): 客户端版本已过期; a changed shared run: 本局已更新.
    static let stale: Set<String> = ["客户端版本已过期，请刷新后重试", "本局已更新"]

    static func clean(_ text: String?) -> String? {
        guard let value = text?.trimmingCharacters(in: .whitespacesAndNewlines), !value.isEmpty else { return nil }
        return value
    }
}

/// The CLUB projection in the page's value types (tested in `L09DirectorMapTests`).
enum L09DirectorMap {
    /// A reason long enough for the pause / reject checks; used only to ask `allows` whether a mode exists.
    static let probeReason = "现场处理"

    /// One page intent as the existing command, or nil when the projection has nothing it could act on.
    static func command(_ intent: L09DirIntent, projection: PlayDirectorProjection) -> PlayDirectorCommand? {
        func make(_ action: PlayDirectorAction, _ payload: [String: PlayWireValue], node: Int? = nil) -> PlayDirectorCommand? {
            try? PlayDirectorCommand(activityID: projection.activityID, nodeID: node, expectedRevision: projection.revision,
                                     action: action, payload: payload)
        }
        switch intent {
        case .prepare: return make(.prepare, [:])
        case .start: return make(.start, [:])
        case .finish: return make(.finish, [:])
        case .unlock(let chapterID, let reason):
            return make(.unlock, PlayDirectorChapterRelease.payload(chapterID: chapterID, reason: reason))
        case .assign(let teamID, let memberID, let roleCode):
            return PlayDirectorRoles.assignPayload(teamID: teamID, memberID: memberID, roleCode: roleCode).flatMap { make(.assign, $0) }
        case .takeover(let teamID, let sourceMemberID, let targetMemberID, let reason):
            guard let source = PlayDirectorRoles.takeoverSources(projection).first(where: { $0.teamID == teamID && $0.memberID == sourceMemberID }),
                  let payload = PlayDirectorRoles.takeoverPayload(projection, source: source, targetMemberID: targetMemberID, reason: reason) else { return nil }
            return make(.takeover, payload)
        case .broadcast(let audience, let content):
            let text = content.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !text.isEmpty, text.count <= PlayDirectorBroadcastAudience.contentLimit else { return nil }
            switch audience {
            case .all: return make(.broadcast, ["targetType": .string("ALL"), "content": .string(text)])
            case .team(let id): return make(.broadcast, ["targetType": .string("TEAM"), "targetId": .int(id), "content": .string(text)])
            case .role(let code): return make(.broadcast, ["targetType": .string("ROLE"), "roleCode": .string(code), "content": .string(text)])
            }
        case .leaderboard(let visible): return make(.visibility, ["visible": .bool(visible)])
        case .pauseStation(let nodeID, let reason, let withPlan):
            // 暂停本站 sends no plan; 兜底完成 binds the stop's one approved plan (director.js submitIncident).
            guard let row = PlayDirectorIncidents.rows(projection).first(where: { $0.kind == .backlog && $0.nodeID == nodeID }) else { return nil }
            let text = reason.trimmingCharacters(in: .whitespacesAndNewlines)
            guard text.count >= 2 else { return nil }
            var payload: [String: PlayWireValue] = ["reasonCode": .string("ONSITE"), "reason": .string(text),
                                                    "resumeEta": .string(PlayDirectorIncidents.resumeETA())]
            if withPlan {
                let plans = PlayDirectorIncidents.plans(row)
                guard plans.count == 1, let plan = plans.first, let code = plan["planCode"].text else { return nil }
                payload["fallbackPlanCode"] = .string(code)
                payload["fallbackPlanVersion"] = plan["version"]
            }
            return make(.pause, payload, node: nodeID)
        case .resumeStation(let nodeID):
            guard let row = PlayDirectorIncidents.rows(projection).first(where: { $0.kind == .paused && $0.nodeID == nodeID }) else { return nil }
            return PlayDirectorIncidents.command(row, mode: .resume, reason: "", projection: projection)
        case .reject(let submissionID, let reason):
            guard let row = PlayDirectorIncidents.rows(projection).first(where: { $0.kind == .pendingSubmit && $0.submissionID == submissionID }) else { return nil }
            return PlayDirectorIncidents.command(row, mode: .reject, reason: reason, projection: projection)
        }
    }

    static func stage(_ status: String) -> L09DirStage {
        switch status.uppercased() {
        case "PREPARING", "READY": return .preparing
        case "RUNNING": return .running
        case "PAUSED": return .paused
        case "FINISHED", "ENDED", "COMPLETED", "CANCELLED": return .ended
        default: return .notStarted
        }
    }

    /// `admitted`: what this build may send. A control is the server's list ∩ `allows` ∩ `admitted`; 暂停本站 and 兜底完成
    /// also need CLUB_STATION_RESUME (a stop must never be paused with no way back).
    static func desk(_ projection: PlayDirectorProjection, admitted: Set<PlayDirectorAction>, recapReady: Bool) -> L09DirDesk {
        func sendable(_ intent: L09DirIntent) -> Bool {
            guard let command = command(intent, projection: projection), admitted.contains(command.action) else { return false }
            return projection.allows(command)
        }
        let teamNames: [Int: String] = Dictionary(projection.teams.compactMap { (team: PlayWireValue) -> (Int, String)? in
            guard let id = team["teamId"].integer, let name = text(team, ["name", "teamName"]) else { return nil }
            return (id, name)
        }, uniquingKeysWith: { first, _ in first })
        let members: [L09DirMemberLive] = PlayDirectorRoles.members(projection).map { (member: PlayDirectorRoles.Member) -> L09DirMemberLive in
            L09DirMemberLive(teamID: member.teamID, memberID: member.memberID, name: member.name, teamName: teamNames[member.teamID],
                             roleCode: member.roleCode, roleName: member.roleName, confirmed: member.confirmed)
        }
        let roles: [L09DirRoleLive] = PlayDirectorRoles.options(projection).map { (option: PlayDirectorRoles.Option) -> L09DirRoleLive in
            L09DirRoleLive(code: option.code, label: option.label,
                           count: PlayDirectorBroadcastAudience.roleCount(option.code, roles: projection.roles))
        }
        let chapters: [L09DirChapterLive] = PlayDirectorChapterRelease.chapters(projection).filter { (chapter: PlayDirectorChapterRelease.Chapter) -> Bool in
            sendable(.unlock(chapterID: chapter.id, reason: ""))
        }.map { (chapter: PlayDirectorChapterRelease.Chapter) -> L09DirChapterLive in
            L09DirChapterLive(id: chapter.id, title: chapter.title, waitingTeams: chapter.waitingTeams)
        }
        let incidents: [L09DirIncidentLive] = PlayDirectorIncidents.rows(projection).map { (row: PlayDirectorIncidents.Row) -> L09DirIncidentLive in
            incident(row, projection: projection, admitted: admitted)
        }
        var controls: Set<L09DirControl> = []
        if sendable(.prepare) { controls.insert(.prepare) }
        if sendable(.start) { controls.insert(.start) }
        if sendable(.finish) { controls.insert(.finish) }
        if !chapters.isEmpty { controls.insert(.unlock) }
        if admitted.contains(.assign), canAssign(projection) { controls.insert(.assign) }
        if admitted.contains(.takeover), canTakeover(projection) { controls.insert(.takeover) }
        if sendable(.broadcast(.all, content: probeReason)) { controls.insert(.broadcast) }
        if let visible = projection.leaderboardVisible, sendable(.leaderboard(visible: !visible)) { controls.insert(.leaderboard) }
        for incident in incidents {
            for mode in incident.modes {
                switch mode {
                case .pause, .fallback: controls.insert(.pause)
                case .resume: controls.insert(.resume)
                case .reject: controls.insert(.reject)
                }
            }
        }
        if recapReady, projection.club["recap"]["exportAvailable"].bool == true { controls.insert(.recapExport) }
        let readiness = projection.club["readiness"]
        return L09DirDesk(
            stage: stage(projection.status),
            title: text(projection.club, ["topicName", "activityName", "title", "name"]),
            topicID: projection.club["topicId"].integer.flatMap { (id: Int) -> Int? in id > 0 ? id : nil },
            controls: controls,
            readyStations: readiness["readyStations"].integer,
            requiredStations: readiness["requiredStations"].integer,
            blockers: (readiness["blockers"].array ?? []).compactMap { (line: PlayWireValue) -> String? in
                line.text.flatMap { (value: String) -> String? in
                    let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
                    return trimmed.isEmpty ? nil : trimmed
                }
            },
            stations: projection.stations.compactMap(station),
            teams: projection.teams.enumerated().map { (pair: (offset: Int, element: PlayWireValue)) -> L09DirTeamLive in team(pair.element, index: pair.offset) },
            members: members,
            roles: roles,
            chapters: chapters,
            incidents: incidents,
            broadcasts: ClubDirectorTeamSheetRows.broadcasts(projection).map(broadcast),
            leaderboardVisible: projection.leaderboardVisible,
            recap: recap(projection)
        )
    }

    static func allows(_ intent: L09DirIntent, _ projection: PlayDirectorProjection) -> Bool {
        command(intent, projection: projection).map(projection.allows) ?? false
    }

    /// The modes a 现场事件 row offers, in the page's chip order (恢复本站 / 暂停本站, 兜底完成, 驳回重交).
    static func modes(_ row: PlayDirectorIncidents.Row, projection: PlayDirectorProjection,
                      admitted: Set<PlayDirectorAction>) -> [L09DirIncidentLive.Mode] {
        func ok(_ intent: L09DirIntent, _ action: PlayDirectorAction) -> Bool {
            admitted.contains(action) && allows(intent, projection)
        }
        switch row.kind {
        case .paused:
            guard let node = row.nodeID, ok(.resumeStation(nodeID: node), .resume) else { return [] }
            return [.resume]
        case .backlog:
            // The pair: no pause where this build could not resume the stop again.
            guard let node = row.nodeID, admitted.contains(.resume) else { return [] }
            var modes: [L09DirIncidentLive.Mode] = []
            if ok(.pauseStation(nodeID: node, reason: probeReason, fallbackPlan: false), .pause) { modes.append(.pause) }
            if ok(.pauseStation(nodeID: node, reason: probeReason, fallbackPlan: true), .pause) { modes.append(.fallback) }
            return modes
        case .pendingSubmit:
            guard let id = row.submissionID, ok(.reject(submissionID: id, reason: probeReason), .reject) else { return [] }
            return [.reject]
        case .rejected:
            return []
        }
    }

    private static func canAssign(_ projection: PlayDirectorProjection) -> Bool {
        let options = PlayDirectorRoles.options(projection)
        guard let option = options.first else { return false }
        return PlayDirectorRoles.members(projection).contains { (member: PlayDirectorRoles.Member) -> Bool in
            allows(.assign(teamID: member.teamID, memberID: member.memberID, roleCode: option.code), projection)
        }
    }

    private static func canTakeover(_ projection: PlayDirectorProjection) -> Bool {
        PlayDirectorRoles.takeoverSources(projection).contains { (source: PlayDirectorRoles.Member) -> Bool in
            PlayDirectorRoles.takeoverTargets(projection, source: source).contains { (target: PlayDirectorRoles.Member) -> Bool in
                allows(.takeover(teamID: source.teamID, sourceMemberID: source.memberID, targetMemberID: target.memberID, reason: probeReason), projection)
            }
        }
    }

    private static func incident(_ row: PlayDirectorIncidents.Row, projection: PlayDirectorProjection, admitted: Set<PlayDirectorAction>) -> L09DirIncidentLive {
        let kind: L09DirIncidentLive.Kind
        switch row.kind {
        case .paused: kind = .paused
        case .backlog: kind = .backlog
        case .pendingSubmit: kind = .pendingSubmit
        case .rejected: kind = .rejected
        }
        let modes: [L09DirIncidentLive.Mode] = self.modes(row, projection: projection, admitted: admitted)
        let isStation = row.nodeID != nil
        let place = isStation ? text(row.station, ["nodeName", "stationName", "name"]) : text(row.submission, ["nodeName"])
        let detail: String?
        if isStation {
            detail = text(row.station, ["pauseReason", "blockedReason", "issue"])
        } else {
            detail = text(row.submission, ["teamName", "decisionReason"])
        }
        return L09DirIncidentLive(id: row.id, kind: kind, place: place, detail: detail, nodeID: row.nodeID,
                                  submissionID: row.submissionID, modes: modes)
    }

    private static func station(_ raw: PlayWireValue) -> L09DirStationLive? {
        guard let id = raw["nodeId"].integer, id > 0 else { return nil }
        let state: L09DirStationState
        switch (raw["status"].text ?? "").uppercased() {
        case "INVITED": state = .invited
        case "ACCEPTED": state = .accepted
        case "READY": state = .ready
        case "ACTIVE", "RUNNING": state = .active
        case "PAUSED": state = .paused
        case "CLOSED": state = .closed
        default: state = .unknown
        }
        return L09DirStationLive(id: id, name: text(raw, ["nodeName", "stationName", "name"]), state: state,
                                 pendingCount: raw["pendingVerificationCount"].integer,
                                 note: text(raw, ["pauseReason", "blockedReason", "issue"]))
    }

    private static func team(_ raw: PlayWireValue, index: Int) -> L09DirTeamLive {
        let state: L09DirTeamState
        switch (raw["status"].text ?? "").uppercased() {
        case "PREPARING": state = .preparing
        case "RUNNING": state = .running
        case "COMPLETED", "FINISHED": state = .completed
        case "BLOCKED": state = .blocked
        case "PAUSED": state = .paused
        case "ERROR": state = .error
        default: state = .unknown
        }
        let teamID = raw["teamId"].integer
        return L09DirTeamLive(id: teamID.map(String.init) ?? "i\(index)", teamID: teamID, name: text(raw, ["name", "teamName"]),
                              state: state, memberCount: raw["memberCount"].integer ?? raw["members"].array?.count,
                              done: raw["completedNodes"].integer, total: raw["totalNodes"].integer,
                              issue: text(raw, ["blockedReason", "issue"]))
    }

    private static func broadcast(_ row: ClubDirectorBroadcastRow) -> L09DirBroadcastLive {
        let delivery: L09DirBroadcastLive.Delivery
        switch row.receiptCode {
        case "CONFIRMED": delivery = .delivered
        case "REJECTED": delivery = .failed
        case "PENDING", "SENDING", "SENT", "PARTIAL": delivery = .sending
        default: delivery = .unknown
        }
        return L09DirBroadcastLive(id: row.id, content: row.content, target: row.targetName, delivery: delivery)
    }

    private static func recap(_ projection: PlayDirectorProjection) -> L09DirRecapLive? {
        guard let recap = try? PlayDirectorRecap.normalize(projection.club["recap"]) else { return nil }
        let funnel = recap["funnel"], collaboration = recap["collaboration"]
        return L09DirRecapLive(
            paid: funnel["paidPlayers"].integer ?? 0,
            arrived: funnel["arrivedPlayers"].integer ?? 0,
            submitted: funnel["taskSubmitters"].integer ?? 0,
            completedTeams: collaboration["completedTeams"].integer ?? 0,
            eligibleTeams: collaboration["eligibleTeams"].integer ?? 0,
            normalCompleters: funnel["normalCompleters"].integer ?? 0,
            fallbackCompleters: funnel["fallbackCompleters"].integer ?? 0
        )
    }

    private static func text(_ value: PlayWireValue, _ keys: [String]) -> String? {
        for key in keys {
            if let text = value[key].text?.trimmingCharacters(in: .whitespacesAndNewlines), !text.isEmpty { return text }
        }
        return nil
    }
}

/// Whether the device has a network path, so a failed first read says 网络连接失败 rather than 加载失败.
@MainActor final class L09DirectorPath {
    private(set) var offline = false
    private let monitor = NWPathMonitor()

    init() {
        monitor.pathUpdateHandler = { [weak self] path in
            let down = path.status != .satisfied
            Task { @MainActor in self?.offline = down }
        }
        monitor.start(queue: DispatchQueue(label: "l09.director.path"))
    }

    deinit { monitor.cancel() }
}
