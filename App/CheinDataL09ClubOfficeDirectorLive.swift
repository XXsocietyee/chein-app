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
@MainActor final class L09DirectorLive: L09DirectorData, L09DirectorRunOps, CheinDirectorAccess {
    /// Per activity: the receipt of a lost answer could not be read, so the exact same request may go again.
    private var resend: [Int: Bool] = [:]
    private let path: L09DirectorPath?
    /// The retained coordinator for an activity (`AppSession.playDirector`); tests pass one on a fake transport.
    private let director: (Int) -> PlayDirectorCoordinator?
    private let isSignedIn: () -> Bool
    /// The event's cover and dates from the event page's own read (`AppSession.activityDetail`, `api/activity/info`).
    private let heroRead: ((Int) async -> L09DirHeroInfo?)?
    /// Tests only: a fixed list in place of what the coordinator's service may send.
    private let admittedOverride: Set<PlayDirectorAction>?
    /// This build may read the CLUB view (`PlayDirectorGate.admitsClubView`).
    let readsClubView: Bool
    /// Shared-run control (`PlayerGapService.sharedControl`); nil where this build has no China host or player grant.
    private let runControl: (@MainActor (Int) async -> SharedRunStaffRead?)?
    /// `popupCloseActions().submitSharedRunAction` (`PlayExperienceService.submitSharedRunAction`).
    private let runSubmit: (@MainActor (Int, Int, String, [String: PlayWireValue]) async -> Result<String, Error>?)?
    /// `popupCloseActions().submitPlanFallback` (`PlayExperienceService.submitPlanFallback`).
    private let fallbackSubmit: (@MainActor (Int, Int, String) async -> Result<PlayPlanFallbackResult, Error>?)?
    /// Who is signed in now: a read or an answer for someone else is dropped.
    private let accountKey: @MainActor () -> String?
    /// The last shared control per session and the account it was read for (forms are built from it).
    private var controls: [Int: (account: String, value: PlayWireValue)] = [:]
    /// 集合时间: the event read (`AppSession.activityDetail`, `api/activity/info`).
    private let meetDetail: (@MainActor (Int) async -> ActivityDetail?)?
    /// 集合时间: one edit-ops request on the app's runtime transport (the same transport and lease as the console's
    /// other writes); nil where this build has no API configuration or no token.
    private let meetSend: (@MainActor (ClubOpsTimeRequest) async -> Result<ClubOpsTimeReply, Error>?)?
    /// Sessions whose 集合时间 request is on its way: one request per tap.
    private var meetSending: Set<Int> = []

    init(session: AppSession) {
        path = L09DirectorPath()
        admittedOverride = nil
        readsClubView = PlayDirectorGate.admitsClubView
        director = { [weak session] (activityID: Int) -> PlayDirectorCoordinator? in session?.playDirector(activityID: activityID) }
        isSignedIn = { [weak session] () -> Bool in
            guard let session else { return false }
            return session.token != nil && session.clubIdentity.isSignedIn
        }
        heroRead = { [weak session] (activityID: Int) -> L09DirHeroInfo? in
            guard let session, case .allowed(let detail)? = try? await session.activityDetail(id: activityID) else { return nil }
            return L09DirectorHero.hero(detail.summary)
        }
        runControl = { [weak session] (activityID: Int) -> SharedRunStaffRead? in
            guard let service: PlayerGapService = session?.playerGapService else { return nil }
            return await service.sharedControl(activityID: activityID)
        }
        runSubmit = { [weak session] (activityID: Int, revision: Int, action: String, payload: [String: PlayWireValue]) -> Result<String, Error>? in
            guard let session, let send = session.popupCloseActions().submitSharedRunAction else { return nil }
            return await send(activityID, revision, action, payload)
        }
        fallbackSubmit = { [weak session] (activityID: Int, revision: Int, reason: String) -> Result<PlayPlanFallbackResult, Error>? in
            guard let session, let send = session.popupCloseActions().submitPlanFallback else { return nil }
            return await send(activityID, revision, reason)
        }
        meetDetail = { [weak session] (activityID: Int) -> ActivityDetail? in
            guard let session, case .allowed(let detail)? = try? await session.activityDetail(id: activityID) else { return nil }
            return detail
        }
        meetSend = { [weak session] (body: ClubOpsTimeRequest) -> Result<ClubOpsTimeReply, Error>? in
            guard let session, let api: APIConfiguration = session.regionalConfiguration?.apiConfiguration,
                  let token: String = session.token, AuthRequestBuilder.isValidToken(token) else { return nil }
            let request: URLRequest
            do {
                request = try body.urlRequest(baseURL: api.baseURL, token: token)
            } catch {
                return nil
            }
            do {
                let answer: (Data, Int) = try await session.runtimeHTTPTransport.send(request)
                return .success(ClubOpsTimeReply(data: answer.0, status: answer.1))
            } catch {
                return .failure(error)
            }
        }
        accountKey = { [weak session] () -> String? in session?.token }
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
        runControl = nil
        runSubmit = nil
        fallbackSubmit = nil
        accountKey = { () -> String? in nil }
        meetDetail = nil
        meetSend = nil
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

    func l09DirectorHero(activityID: Int) async -> L09DirHeroInfo? {
        guard activityID > 0, isSignedIn(), let heroRead else { return nil }
        return await heroRead(activityID)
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
            let failure = Self.readFailure(model.issue, reason: model.refusalReason, offline: path?.offline ?? false)
            if [.noPermission, .signedOut, .notPrepared].contains(failure) {
                return L09DirLiveState(desk: nil, failure: failure, write: .idle)
            }
            let desk = model.projection.map { (projection: PlayDirectorProjection) -> L09DirDesk in
                L09DirectorMap.desk(projection, admitted: admitted(model), recapReady: false)
            }
            return L09DirLiveState(desk: desk, failure: failure, write: shown)
        }
        guard let projection = model.projection else {
            if model.phase == "loading" || model.phase == "idle" { return .loading }
            let failure = Self.readFailure(model.issue, reason: model.refusalReason, offline: path?.offline ?? false)
            return L09DirLiveState(desk: nil, failure: failure, write: .idle)
        }
        let desk = L09DirectorMap.desk(projection, admitted: admitted(model), recapReady: model.phase == "ready")
        return L09DirLiveState(desk: desk, failure: nil, write: shown)
    }

    /// A failed read in the page's words, by the server's `reasonCode` only (`PlayDirectorRefusal`, kept by the
    /// coordinator as `refusalReason`). No server sentence reaches the page.
    static func readFailure(_ issue: PlayExperienceError?, reason: String?, offline: Bool) -> L09DirFailure {
        switch issue {
        case .unauthorized?: return .signedOut
        case .rejected(let code, _)? where code == 401: return .signedOut
        case .rejected(let code, _)? where code == 403: return .noPermission
        case .rejected(_, _)?:
            if reason == forbiddenScope { return .noPermission }
            // GAME_SESSION_NOT_PREPARED (601): not prepared, and this person may not prepare it (a leader gets the
            // NOT_PREPARED view with PREPARE instead). Its own state, not a loading error.
            if reason == notPrepared { return .notPrepared }
            return .error
        default: return offline ? .offline : .error
        }
    }

    static func failure(_ issue: PlayExperienceError?, reason: String? = nil, offline: Bool) -> L09DirFailure {
        readFailure(issue, reason: reason, offline: offline)
    }

    /// `ApiGameSessionController.gameError`: `AjaxResult.error(msg, {reasonCode})` (HTTP 200, code 500); 601 for an
    /// unprepared view (`AjaxResult.warn`). From chengyin `GameSessionRuntimeServiceImpl` (`fd13c067`).
    static let forbiddenScope = "GAME_FORBIDDEN_SCOPE"
    static let staleState = "GAME_STATE_CONFLICT"
    static let notPrepared = "GAME_SESSION_NOT_PREPARED"

    enum Refusal: Equatable { case forbidden, conflict, other }

    /// Why a command (or its receipt) was refused: the refusal's or the FAILED receipt's `reasonCode`.
    static func refusal(_ model: PlayDirectorCoordinator) -> Refusal { refusal(reason: model.refusalReason) }

    static func refusal(reason: String?) -> Refusal {
        switch reason {
        case forbiddenScope?: return .forbidden
        case staleState?: return .conflict
        default: return .other
        }
    }
}

/// The hero's cover and dates from the app's activity read (only values the read has).
enum L09DirectorHero {
    static func hero(_ summary: ActivitySummary) -> L09DirHeroInfo {
        let image = summary.imageURL?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        // The days at the event's place when the read names its zone (`CheinPlaceTime.wallText`), else the server's.
        let place: PlaceTimeFields = summary.placeTime
        let start: String? = CheinPlaceTime.wallText(utc: place.startAtUtc, chinaText: summary.startDate, timezone: place.timezone) ?? summary.startDate
        let end: String? = CheinPlaceTime.wallText(utc: place.endAtUtc, chinaText: summary.endDate, timezone: place.timezone) ?? summary.endDate
        return L09DirHeroInfo(coverURL: image.hasPrefix("https://") ? image : nil,
                          dates: dates(start: start, end: end, english: false),
                          datesEn: dates(start: start, end: end, english: true))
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

// MARK: - Shared-run control and the default ending (L09DirectorRunOps)

/// The old topic director's 通用玩法现场运营 and 默认结局收尾 (`ClubTopicGenericOpsSection`, `ClubTopicGenericOpsSheet`,
/// `ClubTopicPlanFallbackSection`) on the new console: the same reads and writes, the same checks before a send.
/// Offered only where this build may call both routes, the player grant built `PlayerGapService`, and the server's
/// shared control lists the action (`PlaySharedRunOps.offered`, `PlayPlanFallbackStatus.present`).
extension L09DirectorLive {
    static var runRoutesAdmitted: Bool {
        ChinaReviewedRouteCapability.admitsChinaProductionCall("/api/game/session/shared/control")
            && ChinaReviewedRouteCapability.admitsChinaProductionCall("/api/game/session/command")
    }

    func l09RunRead(activityID: Int) async -> L09DirRunRead {
        guard activityID > 0, Self.runRoutesAdmitted, isSignedIn(), let runControl, let account = accountKey() else {
            return .unavailable
        }
        guard let read: SharedRunStaffRead = await runControl(activityID) else { return .unavailable }
        // Signed out or another account meanwhile: this answer is not theirs.
        guard accountKey() == account else { return .unavailable }
        switch read {
        case .ready(let control):
            controls[activityID] = (account: account, value: control)
            return .ready(L09DirectorRunMap.desk(control, revision: director(activityID)?.projection?.revision))
        case .networkError:
            return .failed
        case .businessError, .invalid:
            // Not a shared run, or this person is not its staff: nothing to offer.
            controls[activityID] = nil
            return .unavailable
        }
    }

    func l09RunFields(activityID: Int, action: L09DirRunAction, draft: [String: String]) -> [L09DirRunField] {
        guard let control = currentControl(activityID) else { return [] }
        let projection: PlayDirectorProjection? = director(activityID)?.projection
        return L09DirectorRunMap.fields(action, draft: draft, control: control, projection: projection)
    }

    func l09RunSend(activityID: Int, action: L09DirRunAction, draft: [String: String]) async -> L09DirRunOutcome {
        guard Self.runRoutesAdmitted, isSignedIn(), let runControl, let runSubmit, let account = accountKey(),
              let control = currentControl(activityID) else { return .unavailable }
        guard PlaySharedRunOps.offered(control).contains(action.wire), let revision = control["revision"].integer,
              let epoch = control["run"]["authorityEpoch"].integer else { return .changed }
        let payload: [String: PlayWireValue]
        do {
            payload = try PlaySharedRunOps.payload(action: action.wire, draft: draft, control: control)
        } catch let failure as PlaySharedRunOps.Failure {
            return .invalid(L09DirectorRunMap.invalid(failure))
        } catch {
            return .invalid(.field("reason"))
        }
        // MP confirmGenericOps: the revision, epoch and offer must be unchanged on a fresh read, then one command.
        guard let fresh: SharedRunStaffRead = await runControl(activityID), accountKey() == account else { return .unavailable }
        guard case .ready(let now) = fresh else {
            if case .networkError = fresh { return .offline }
            return .changed
        }
        controls[activityID] = (account: account, value: now)
        guard now["revision"].integer == revision, now["run"]["authorityEpoch"].integer == epoch,
              PlaySharedRunOps.offered(now).contains(action.wire) else { return .changed }
        guard let result: Result<String, Error> = await runSubmit(activityID, revision, action.wire, payload) else { return .unavailable }
        controls[activityID] = nil
        guard accountKey() == account else { return .unavailable }
        switch result {
        case .success(let outcome): return outcome == "APPLIED" ? .applied : .pending
        case .failure(let error): return L09DirectorRunMap.outcome(error)
        }
    }

    func l09FallbackSend(activityID: Int, reason: String) async -> L09DirRunOutcome {
        guard Self.runRoutesAdmitted, isSignedIn(), let runControl, let fallbackSubmit, let account = accountKey() else {
            return .unavailable
        }
        guard (try? PlayPlanFallbackStatus.validatedReason(reason)) != nil else { return .invalid(.field("reason")) }
        guard let revision = director(activityID)?.projection?.revision else { return .changed }
        // ClubTopicPlanFallbackSection.submit: still available for the revision the console shows.
        guard let fresh: SharedRunStaffRead = await runControl(activityID), accountKey() == account else { return .unavailable }
        guard case .ready(let now) = fresh else {
            if case .networkError = fresh { return .offline }
            return .changed
        }
        controls[activityID] = (account: account, value: now)
        let status = PlayPlanFallbackStatus.present(control: now, expectedRevision: revision)
        guard status.available, status.controlRevision == revision else { return .changed }
        guard let result: Result<PlayPlanFallbackResult, Error> = await fallbackSubmit(activityID, revision, reason) else { return .unavailable }
        controls[activityID] = nil
        guard accountKey() == account else { return .unavailable }
        switch result {
        case .success: return .applied
        case .failure(let error): return L09DirectorRunMap.outcome(error)
        }
    }

    /// The cached control, only for the account that read it.
    private func currentControl(_ activityID: Int) -> PlayWireValue? {
        guard let entry = controls[activityID], let account = accountKey(), entry.account == account else { return nil }
        return entry.value
    }
}

/// The shared control in the page's value types (no wire value reaches the page).
enum L09DirectorRunMap {
    static func desk(_ control: PlayWireValue, revision: Int?) -> L09DirRunDesk {
        let actions: [L09DirRunAction] = L09DirRunAction.offered(PlaySharedRunOps.offered(control))
        let status: L09DirRunStatus?
        switch control["run"]["operationStatus"].text ?? "" {
        case "RUNNING": status = .running
        case "PAUSED": status = .paused
        case "INTERRUPTED": status = .stopped
        case "CANCELLED": status = .cancelled
        default: status = nil
        }
        let fallback: Bool
        if let revision {
            fallback = PlayPlanFallbackStatus.present(control: control, expectedRevision: revision).available
        } else {
            fallback = false
        }
        return L09DirRunDesk(status: status, actions: actions, fallback: fallback)
    }

    /// `PlaySharedRunOps.fields` as page fields: teams and backup stations as pickers with their names.
    static func fields(_ action: L09DirRunAction, draft: [String: String], control: PlayWireValue,
                       projection: PlayDirectorProjection?) -> [L09DirRunField] {
        let teamNames: [Int: String] = Dictionary((projection?.teams ?? []).compactMap { (team: PlayWireValue) -> (Int, String)? in
            guard let id = team["teamId"].integer, let name = name(team, ["name", "teamName"]) else { return nil }
            return (id, name)
        }, uniquingKeysWith: { (first: String, _: String) -> String in first })
        let teams: [L09DirRunChoice] = (control["teams"].array ?? []).compactMap { (team: PlayWireValue) -> L09DirRunChoice? in
            guard let id = team["teamId"].tolerantInteger, id > 0, team["exited"].bool != true else { return nil }
            return L09DirRunChoice(id: String(id), label: teamNames[id])
        }
        let stations: [L09DirRunChoice] = (projection?.stations ?? []).compactMap { (station: PlayWireValue) -> L09DirRunChoice? in
            guard let id = station["nodeId"].integer, id > 0 else { return nil }
            return L09DirRunChoice(id: String(id), label: name(station, ["nodeName", "stationName", "name"]))
        }
        let source: [PlaySharedRunOps.Field] = PlaySharedRunOps.fields(action: action.wire, draft: draft, control: control)
        return source.compactMap { (field: PlaySharedRunOps.Field) -> L09DirRunField? in
            guard !field.timestamp else { return nil }
            let prompt: L09DirRunField.Prompt
            if let guide = field.guide {
                let detail: L09DirGuideDetail
                switch guide.detail {
                case .typed: detail = .typed
                case .picked: detail = .picked
                case .item(let label): detail = .item(label)
                case .position(let n): detail = .position(n)
                }
                prompt = .guide(kind: guide.kind, title: guide.title, detail: detail)
            } else {
                prompt = .key(field.key)
            }
            let kind: L09DirRunField.Kind
            if field.boolean {
                kind = .toggle
            } else if !field.options.isEmpty {
                let choices: [L09DirRunChoice] = field.options.enumerated().map { (pair: (offset: Int, element: String)) -> L09DirRunChoice in
                    let label: String? = pair.offset < field.optionLabels.count ? field.optionLabels[pair.offset] : nil
                    return L09DirRunChoice(id: pair.element, label: label.flatMap { (text: String) -> String? in text.isEmpty ? nil : text })
                }
                kind = .choice(choices)
            } else if field.key == "teamId", !teams.isEmpty {
                kind = .choice(teams)
            } else if field.key == "nodeId", !stations.isEmpty {
                kind = .choice(stations)
            } else if field.key == "operationKind" {
                kind = .choice([L09DirRunChoice(id: "FACILITY", label: nil), L09DirRunChoice(id: "PLAN", label: nil)])
            } else {
                kind = .text(multiline: field.multiline)
            }
            return L09DirRunField(id: field.key, kind: kind, limit: field.maxLength, prompt: prompt)
        }
    }

    static func invalid(_ failure: PlaySharedRunOps.Failure) -> L09DirRunInvalid {
        switch failure {
        case .confirm(let key): return .field(key)
        case .nonce: return .nonce
        case .target: return .target
        case .guideTask: return .guideTask
        case .guideEmpty: return .guideEmpty
        case .guideIncomplete: return .guideIncomplete
        case .guideDuplicate: return .guideDuplicate
        default: return .field("reason")
        }
    }

    /// A failed command: a refusal keeps the server's short Chinese sentence (never a code); a request that was never
    /// sent is `.unavailable`; anything else may have been applied.
    static func outcome(_ error: Error) -> L09DirRunOutcome {
        switch error as? PlayExperienceError {
        case .rejected(_, let message)?: return .refused(message: refusalLine(message))
        case .disabled?, .invalidAction?, .unauthorized?: return .unavailable
        default: return .unclear
        }
    }

    /// The server's sentence when it is short Chinese text with no engineering words (the rule of
    /// `SharedRunStaffRead.safeMessage`, which Core keeps internal), else nil.
    static func refusalLine(_ raw: String?) -> String? {
        let text: String = (raw ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty, text.count <= 80,
              text.range(of: #"(?:/api/|exception|\.java\b|\bselect\b|[A-Z][A-Z0-9]*_[A-Z0-9_]+)"#,
                         options: [.regularExpression, .caseInsensitive]) == nil,
              text.unicodeScalars.contains(where: { (scalar: Unicode.Scalar) -> Bool in (0x4E00...0x9FFF).contains(scalar.value) }) else { return nil }
        return text
    }

    private static func name(_ value: PlayWireValue, _ keys: [String]) -> String? {
        for key in keys {
            if let text = value[key].text?.trimmingCharacters(in: .whitespacesAndNewlines), !text.isEmpty { return text }
        }
        return nil
    }
}

// MARK: - 集合时间 (L09DirectorMeetTime)

/// The mini-program's 集合时间 (pages/club/topic-detail `openOpsTimeSheet` / `confirmOpsTime`) on the new console:
/// the time from the event read, one edit-ops request, and the answer as the receipt says it. The page reads the
/// event again after an answer; it never changes the time itself. The server keeps the leader check and the
/// sold-session lock.
extension L09DirectorLive: L09DirectorMeetTime {
    static var meetRouteAdmitted: Bool {
        ChinaReviewedRouteCapability.admitsChinaProductionCall("/api/club/lead/edit-ops")
    }

    func l09MeetRead(activityID: Int) async -> L09DirMeetTime? {
        guard activityID > 0, Self.meetRouteAdmitted, isSignedIn(), let meetDetail, let account = accountKey() else { return nil }
        guard let detail: ActivityDetail = await meetDetail(activityID) else { return nil }
        // Signed out or another account meanwhile: this read is not theirs.
        guard accountKey() == account, detail.summary.id == activityID,
              let raw: String = detail.summary.startDate, let instant: Date = ClubOpsTimeRequest.date(raw) else { return nil }
        let zone: TimeZone = L09EventOpsZone.displayZone(sessionZone: detail.summary.placeTime.timezone, phone: TimeZone.current)
        return L09DirMeetTime(instant: instant, zone: zone, registrations: detail.people.registrationCount)
    }

    func l09MeetSave(activityID: Int, startDate: String) async -> L09DirMeetOutcome {
        guard Self.meetRouteAdmitted, isSignedIn(), let meetSend, let account = accountKey(),
              !meetSending.contains(activityID) else { return .unavailable }
        let body: ClubOpsTimeRequest
        do {
            body = try ClubOpsTimeRequest(activityID: activityID, startDate: startDate)
        } catch {
            return .unavailable
        }
        meetSending.insert(activityID)
        let result: Result<ClubOpsTimeReply, Error>? = await meetSend(body)
        meetSending.remove(activityID)
        // An answer for another account is dropped.
        guard accountKey() == account, let result else { return .unavailable }
        switch result {
        case .success(let reply):
            return L09DirMeetPlan.outcome(status: reply.status, code: reply.code, errorCode: reply.errorCode, message: reply.message,
                                          organizerNotified: reply.organizerNotified, noticeReceipt: reply.noticeReceipt)
        case .failure(let error):
            // The app's transport refused it before sending: nothing went out. Anything else may have been saved.
            if let refused = error as? APIError, refused == .notConfigured { return .unavailable }
            return .unclear
        }
    }
}
