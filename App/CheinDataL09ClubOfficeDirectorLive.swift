import CheinRoute
import Foundation
import L09ClubOffice
import Network
import SwiftUI

/// Live `club-director` (活动导演台) for lane L09ClubOffice, around the existing `PlayDirectorCoordinator`
/// (`AppSession.playDirector(activityID:)`): the CLUB projection, the director commands and their receipts. No new
/// request: reads and commands are `PlayExperienceService.directorProjection` / `directorCommand` / `directorReceipt`,
/// the recap export is `exportRecap()`, the default ending is `planFallbackStatus` / `submitPlanFallback` as the old
/// `PlayDirectorView` sent them.
///
/// The page gets value types only. A write is offered only when the server lists the action in `availableActions`,
/// `PlayDirectorProjection.allows` admits a command for it, and the coordinator's service may send director commands
/// in this build. A success is reported only after the receipt said APPLIED and the projection was read again.
@MainActor final class L09DirectorLive: L09DirectorData {
    private weak var session: AppSession?
    /// Per activity: the server answered 查看结果 without a receipt, so the exact same request may go again.
    private var resend: [Int: Bool] = [:]
    /// Per activity: the last 默认结局 eligibility (`api/game/session/shared/control`); nil when it could not be read.
    private var fallback: [Int: PlayPlanFallbackStatus] = [:]
    /// Per activity: a 默认结局 write whose answer got lost (the command has no receipt read of its own).
    private var fallbackUnknown: Set<Int> = []
    private let path: L09DirectorPath?
    /// The retained coordinator for an activity (`AppSession.playDirector`); tests pass one on a fake transport.
    private let director: (Int) -> PlayDirectorCoordinator?
    private let isSignedIn: () -> Bool

    init(session: AppSession) {
        self.session = session
        path = L09DirectorPath()
        director = { [weak session] (activityID: Int) -> PlayDirectorCoordinator? in session?.playDirector(activityID: activityID) }
        isSignedIn = { [weak session] () -> Bool in
            guard let session else { return false }
            return session.token != nil && session.clubIdentity.isSignedIn
        }
    }

    /// Tests: the coordinator without an `AppSession` (no default-ending reads, no network path).
    init(director: @escaping (Int) -> PlayDirectorCoordinator?, signedIn: @escaping () -> Bool) {
        session = nil
        path = nil
        self.director = director
        isSignedIn = signedIn
    }

    // MARK: L09DirectorData

    func l09Director(activityID: Int) async -> L09DirLiveState {
        guard activityID > 0 else { return L09DirLiveState(desk: nil, failure: .missingParam, write: .idle) }
        guard isSignedIn() else { return L09DirLiveState(desk: nil, failure: .signedOut, write: .idle) }
        guard let model = director(activityID) else {
            return L09DirLiveState(desk: nil, failure: .error, write: .idle)
        }
        await model.load()
        await readFallback(activityID: activityID, model: model)
        return state(model, activityID: activityID, write: nil)
    }

    func l09DirectorSend(activityID: Int, _ intent: L09DirIntent) async -> L09DirLiveState {
        guard isSignedIn(), let model = director(activityID) else {
            return L09DirLiveState(desk: nil, failure: .signedOut, write: .idle)
        }
        if case .fallback(let reason) = intent {
            guard let session else { return state(model, activityID: activityID, write: .rejected) }
            return await sendFallback(activityID: activityID, reason: reason, model: model, session: session)
        }
        guard model.phase == "ready", model.pending == nil, let projection = model.projection,
              Self.writesOpen(model), let command = L09DirectorMap.command(intent, projection: projection),
              projection.allows(command) else {
            // Nothing was sent: the control is stale. Read again so the page shows what the server holds now.
            await model.load()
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
        if fallbackUnknown.contains(activityID) {
            // PLAN_FALLBACK has no receipt read: settle it by reading the session and its eligibility again.
            await model.load()
            await readFallback(activityID: activityID, model: model)
            guard model.projection != nil, model.phase == "ready" else {
                return state(model, activityID: activityID, write: .unknown(resend: false))
            }
            fallbackUnknown.remove(activityID)
            return state(model, activityID: activityID, write: .idle)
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
            await readFallback(activityID: activityID, model: model)
            return state(model, activityID: activityID, write: model.receipt?.outcome == "APPLIED" ? .applied : .idle)
        case "unknown":
            return state(model, activityID: activityID, write: .unknown(resend: resend[activityID] ?? false))
        case "rejected", "disabled":
            let conflict = Self.isConflict(model)
            resend[activityID] = false
            await model.load()
            return state(model, activityID: activityID, write: conflict ? .conflict : .rejected)
        default:
            return state(model, activityID: activityID, write: nil)
        }
    }

    /// 默认结局收尾, as the old screen sent it (`AppSession+PopupsClose.swift` `submitPlanFallback`). The reply does
    /// not say APPLIED apart from PENDING, so the page says nothing but what the read after it shows.
    private func sendFallback(activityID: Int, reason: String, model: PlayDirectorCoordinator, session: AppSession) async -> L09DirLiveState {
        guard model.phase == "ready", let projection = model.projection, fallback[activityID]?.available == true,
              fallback[activityID]?.controlRevision == projection.revision,
              (try? PlayPlanFallbackStatus.validatedReason(reason)) != nil,
              let api = session.regionalConfiguration?.apiConfiguration, let token = session.token,
              AuthRequestBuilder.isValidToken(token) else {
            await model.load()
            await readFallback(activityID: activityID, model: model)
            return state(model, activityID: activityID, write: .conflict)
        }
        let service = PlayExperienceService(configuration: api, transport: session.runtimeHTTPTransport, enabled: [.reads, .directorCommands])
        do {
            _ = try await service.submitPlanFallback(activityID: activityID, expectedRevision: projection.revision, reason: reason, token: token)
            await model.load()
            await readFallback(activityID: activityID, model: model)
            return state(model, activityID: activityID, write: .idle)
        } catch PlayExperienceError.rejected(let code, _) {
            await model.load()
            await readFallback(activityID: activityID, model: model)
            return state(model, activityID: activityID, write: code == 409 ? .conflict : .rejected)
        } catch {
            fallbackUnknown.insert(activityID)
            return state(model, activityID: activityID, write: .unknown(resend: false))
        }
    }

    private func readFallback(activityID: Int, model: PlayDirectorCoordinator) async {
        guard let session, let projection = model.projection, projection.sessionID != nil,
              ["RUNNING", "PAUSED"].contains(projection.status.uppercased()),
              let api = session.regionalConfiguration?.apiConfiguration, let token = session.token,
              AuthRequestBuilder.isValidToken(token) else {
            fallback[activityID] = nil
            return
        }
        let service = PlayExperienceService(configuration: api, transport: session.runtimeHTTPTransport, enabled: [.reads, .directorCommands])
        fallback[activityID] = try? await service.planFallbackStatus(activityID: activityID, expectedRevision: projection.revision, token: token)
    }

    // MARK: State

    /// The coordinator in the page's words. `write` nil: what the coordinator's phase says on its own.
    private func state(_ model: PlayDirectorCoordinator, activityID: Int, write: L09DirWrite?) -> L09DirLiveState {
        let phaseWrite: L09DirWrite
        if fallbackUnknown.contains(activityID) {
            phaseWrite = .unknown(resend: false)
        } else {
            switch model.phase {
            case "submitting": phaseWrite = .sending
            case "unknown": phaseWrite = .unknown(resend: resend[activityID] ?? false)
            default: phaseWrite = .idle
            }
        }
        let shown: L09DirWrite
        if case .unknown = phaseWrite { shown = phaseWrite } else { shown = write ?? phaseWrite }
        if model.phase == "stale" {
            return L09DirLiveState(desk: nil, failure: isSignedIn() ? .error : .signedOut, write: .idle)
        }
        guard let projection = model.projection else {
            if model.phase == "loading" || model.phase == "idle" { return .loading }
            return L09DirLiveState(desk: nil, failure: Self.failure(model.issue, offline: path?.offline ?? false), write: .idle)
        }
        let desk = L09DirectorMap.desk(projection, writesOpen: Self.writesOpen(model), fallback: fallback[activityID],
                                       recapReady: model.phase == "ready")
        return L09DirLiveState(desk: desk, failure: nil, write: shown)
    }

    static func failure(_ issue: PlayExperienceError?, offline: Bool) -> L09DirFailure {
        switch issue {
        case .unauthorized?: return .signedOut
        case .rejected(let code, _)? where code == 401: return .signedOut
        case .rejected(let code, _)? where code == 403: return .noPermission
        default: return offline ? .offline : .error
        }
    }

    /// The build may send director commands (`ReviewedProductionGateLeases.playCapabilities` decides in Release).
    static func writesOpen(_ model: PlayDirectorCoordinator) -> Bool {
        model.service.enabled.contains(.directorCommands)
    }

    /// A refusal for a stale `expectedRevision`: the MP's 409, or a FAILED receipt naming the revision.
    static func isConflict(_ model: PlayDirectorCoordinator) -> Bool {
        if case .rejected(let code, _)? = model.issue, code == 409 { return true }
        guard let receipt = model.receipt, receipt.outcome == "FAILED" else { return false }
        let reason = [receipt.result["reason"].text, receipt.result["code"].text, receipt.result["errorCode"].text]
            .compactMap { $0?.uppercased() }.joined(separator: " ")
        return reason.contains("REVISION") || reason.contains("CONFLICT") || reason.contains("STALE")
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
        case .pauseStation(let nodeID, let reason):
            guard let row = PlayDirectorIncidents.rows(projection).first(where: { $0.kind == .backlog && $0.nodeID == nodeID }) else { return nil }
            return PlayDirectorIncidents.command(row, mode: .pause, reason: reason, projection: projection)
        case .resumeStation(let nodeID):
            guard let row = PlayDirectorIncidents.rows(projection).first(where: { $0.kind == .paused && $0.nodeID == nodeID }) else { return nil }
            return PlayDirectorIncidents.command(row, mode: .resume, reason: "", projection: projection)
        case .reject(let submissionID, let reason):
            guard let row = PlayDirectorIncidents.rows(projection).first(where: { $0.kind == .pendingSubmit && $0.submissionID == submissionID }) else { return nil }
            return PlayDirectorIncidents.command(row, mode: .reject, reason: reason, projection: projection)
        case .fallback: return nil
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

    static func desk(_ projection: PlayDirectorProjection, writesOpen: Bool, fallback: PlayPlanFallbackStatus?, recapReady: Bool) -> L09DirDesk {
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
            allows(.unlock(chapterID: chapter.id, reason: ""), projection)
        }.map { (chapter: PlayDirectorChapterRelease.Chapter) -> L09DirChapterLive in
            L09DirChapterLive(id: chapter.id, title: chapter.title, waitingTeams: chapter.waitingTeams)
        }
        let incidents: [L09DirIncidentLive] = PlayDirectorIncidents.rows(projection).map { (row: PlayDirectorIncidents.Row) -> L09DirIncidentLive in
            incident(row, projection: projection, writesOpen: writesOpen)
        }
        var controls: Set<L09DirControl> = []
        if writesOpen {
            if allows(.prepare, projection) { controls.insert(.prepare) }
            if allows(.start, projection) { controls.insert(.start) }
            if allows(.finish, projection) { controls.insert(.finish) }
            if !chapters.isEmpty { controls.insert(.unlock) }
            if canAssign(projection) { controls.insert(.assign) }
            if canTakeover(projection) { controls.insert(.takeover) }
            if allows(.broadcast(.all, content: probeReason), projection) { controls.insert(.broadcast) }
            if let visible = projection.leaderboardVisible, allows(.leaderboard(visible: !visible), projection) { controls.insert(.leaderboard) }
            for incident in incidents {
                for mode in incident.modes {
                    switch mode {
                    case .pause: controls.insert(.pause)
                    case .resume: controls.insert(.resume)
                    case .reject: controls.insert(.reject)
                    }
                }
            }
        }
        if recapReady, projection.club["recap"]["exportAvailable"].bool == true { controls.insert(.recapExport) }
        if let fallback, fallback.available, fallback.controlRevision == projection.revision { controls.insert(.fallback) }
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

    private static func incident(_ row: PlayDirectorIncidents.Row, projection: PlayDirectorProjection, writesOpen: Bool) -> L09DirIncidentLive {
        let kind: L09DirIncidentLive.Kind
        switch row.kind {
        case .paused: kind = .paused
        case .backlog: kind = .backlog
        case .pendingSubmit: kind = .pendingSubmit
        case .rejected: kind = .rejected
        }
        let modes: [L09DirIncidentLive.Mode] = writesOpen ? PlayDirectorIncidents.modes(row).compactMap { (mode: PlayDirectorIncidents.Mode) -> L09DirIncidentLive.Mode? in
            guard let command = PlayDirectorIncidents.command(row, mode: mode, reason: probeReason, projection: projection),
                  projection.allows(command) else { return nil }
            switch mode {
            case .resume: return .resume
            case .pause: return .pause
            case .reject: return .reject
            }
        } : []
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
