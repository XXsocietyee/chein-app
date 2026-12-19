import Foundation
import CheinRoute
import L10Teams

/// Live 我的队伍 / 加入队伍 for the native L10Teams pages, from the same Core readers the old screens used:
/// - `SessionRoamNearbyTeamsView` (my-teams): `TeamCoordinator.loadTeams` (/api/team/my),
///   `NearbyTeamCoordinator.loadMine` / `loadNearby` / `leaderApplicantFact`, apply and withdraw.
/// - `TeamInvitationEntryView` + the invitation page (team-join): `TeamCoordinator.loadDetail(.invitation)`
///   and the direct join (`prepare(.join)` + `confirm`), exactly as `submitDirectly` does.
/// Writes go only through those coordinators; no new endpoints.
@MainActor
final class L10TeamsLive: L10TeamsData {
    private weak var session: AppSession?
    /// One coordinator per invitation lookup, kept for its join (the coordinator checks the same lookup).
    private var joinCoordinator: TeamCoordinator?
    private var joinCode: String?

    init(session: AppSession) {
        self.session = session
    }

    var isSignedIn: Bool { session?.account != nil }

    // MARK: my-teams

    func myTeams() async -> CheinLoad<[L10TeamRowData]> {
        guard let session else { return .failed(message: "team.unconfigured") }
        guard session.account != nil else { return .failed(message: "team.signIn") }
        let reader: TeamCoordinator = session.makeTeamCoordinator()
        await reader.loadTeams()
        if let key = reader.messageKey { return .failed(message: key) }
        guard reader.authenticated else { return .failed(message: "team.signIn") }
        guard reader.configured else { return .failed(message: "team.unconfigured") }
        let owned: [OwnedTeam] = reader.teams

        let nearby: NearbyTeamCoordinator = session.nearbyTeamCoordinator
        nearby.bind(session.nearbyTeamSession)
        nearby.resume()
        await nearby.loadMine()
        // A failed application read keeps the owned rows (the old page showed them with a retry line).
        let applications: [NearbyMyApplication] = nearby.hasLoadedMine ? nearby.myApplications : []

        let rows: [NearbyTeamOwnedRow] = NearbyTeamBridge.myRows(joined: owned, applications: applications)
        let viewer: Int? = nearby.session?.accountID
        let groups: [NearbyMyTeamGroup] = NearbyTeamBridge.myGroups(rows, viewerAccountID: viewer)
        var result: [L10TeamRowData] = []
        for group in groups {
            for row in group.rows {
                let mapped: L10TeamRowData = await Self.row(row, kind: group.kind, nearby: nearby)
                result.append(mapped)
            }
        }
        return result.isEmpty ? .empty : .loaded(result)
    }

    private static func row(_ row: NearbyTeamOwnedRow, kind: NearbyMyTeamGroup.Kind,
                            nearby: NearbyTeamCoordinator) async -> L10TeamRowData {
        let group: L10TeamGroupKind
        switch kind {
        case .leading: group = .lead
        case .approved: group = .ok
        case .pending: group = .wait
        case .rejected: group = .bad
        }
        switch row {
        case .joined(let team):
            var pending: Int? = nil
            var unread = false
            if kind == .leading, let fact = await nearby.leaderApplicantFact(team: team) {
                switch fact {
                case .count(let count): pending = count
                case .unread: unread = true
                }
            }
            let start: String = NearbyTeamPresentation.startText(team.expireTime) ?? ""
            return L10TeamRowData(
                id: team.id,
                group: group,
                title: team.title,
                subtitle: start,
                joinedCount: team.joinedCount,
                maxMembers: team.maxMembers,
                pendingApplicants: pending,
                applicantsUnread: unread
            )
        case .application(let application):
            let subtitle: String = !application.activityName.isEmpty ? application.activityName : application.leaderName
            return L10TeamRowData(
                id: application.id.rawValue,
                group: group,
                title: application.title,
                subtitle: subtitle,
                joinedCount: application.joinedCount,
                maxMembers: application.maxMembers,
                pendingApplicants: nil,
                applicantsUnread: false
            )
        }
    }

    func nearbyTeams() async -> CheinLoad<[L10NearbyTeamData]> {
        guard let session else { return .failed(message: "nearby.unconfigured") }
        guard session.account != nil else { return .failed(message: "nearby.signIn") }
        guard let area = session.nearbyTeamQueryContext else { return .failed(message: L10TeamsDataMessage.locationNeeded) }
        // my-teams reads its 附近招募 rows at a fixed 3 km (NearbyTeamPresentation.recruitingRadius).
        let context = NearbyQueryContext(latitude: area.latitude, longitude: area.longitude,
                                         radius: NearbyTeamPresentation.recruitingRadius)
        let nearby: NearbyTeamCoordinator = session.nearbyTeamCoordinator
        nearby.bind(session.nearbyTeamSession)
        nearby.resume()
        await nearby.loadNearby(context)
        if let key = nearby.messageKey, key != "nearby.stale" { return .failed(message: key) }
        let rows: [L10NearbyTeamData] = nearby.teams.map { team in
            L10NearbyTeamData(
                id: team.teamID.rawValue,
                title: team.title.isEmpty ? team.activityName : team.title,
                leaderName: team.leaderName,
                joinedCount: team.reportedJoinedCount,
                maxMembers: team.reportedMaxMembers,
                distanceMeters: team.distance,
                applied: team.viewerStatus == .pending,
                canApply: team.viewerStatus == NearbyViewerStatus.none && team.viewerHasTicket
            )
        }
        return rows.isEmpty ? .empty : .loaded(rows)
    }

    func applyToNearbyTeam(id: Int) async -> L10TeamWriteResult {
        await nearbyWrite(.apply(NearbyTeamID(id)))
    }

    func withdrawApplication(teamID: Int) async -> L10TeamWriteResult {
        await nearbyWrite(.withdraw(NearbyTeamID(teamID)))
    }

    private func nearbyWrite(_ action: NearbyTeamAction) async -> L10TeamWriteResult {
        guard let session else { return .notSent }
        guard session.account != nil else { return .signedOut }
        let nearby: NearbyTeamCoordinator = session.nearbyTeamCoordinator
        guard nearby.authenticated else { return .signedOut }
        nearby.prepare(action)
        guard let review = nearby.review else {
            return nearby.messageKey == "nearby.signIn" ? .signedOut : .rejected(message: nil)
        }
        guard nearby.canSubmit else {
            nearby.cancelReview()
            return .notSent
        }
        await nearby.confirm(review)
        switch nearby.messageKey {
        case "nearby.acknowledged", "nearby.simulated":
            return .done
        case "nearby.dormant":
            return .notSent
        case "nearby.unknown":
            return .unknown
        case "nearby.signIn":
            return .signedOut
        default:
            let message: String = nearby.serverMessage
            return .rejected(message: message.isEmpty ? nil : message)
        }
    }

    // MARK: team-join

    func lookUpInvite(code: String) async -> L10InviteLookupResult {
        guard let session else { return .failed(message: nil) }
        // MP submitCode: normalizeJoinCode (team-invite-qr.js). Any other shape stays on the field.
        guard let normalized = TeamInviteQRView.normalizeJoinCode(code),
              let route = try? TeamInvitationRoute(code: normalized) else { return .wrongCode(message: nil) }
        let coordinator: TeamCoordinator = session.makeTeamCoordinator()
        joinCoordinator = coordinator
        joinCode = route.code
        guard coordinator.authenticated else { return .signedOut }
        guard coordinator.configured else { return .failed(message: nil) }
        await coordinator.loadDetail(.invitation(route.code))
        guard joinCoordinator === coordinator else { return .failed(message: nil) }
        if coordinator.messageKey == "team.signIn" { return .signedOut }
        guard let detail = coordinator.detail else {
            // MP `_backToCodeEntry` precedence: network, then 401/403 and refusals stay on the code field.
            if coordinator.readFailure == .network { return .failed(message: nil) }
            return .wrongCode(message: nil)
        }
        return .found(Self.preview(detail, code: route.code))
    }

    private static func preview(_ detail: TeamDetail, code: String) -> L10InvitePreviewData {
        let status: L10InviteStatus
        if detail.joined == true {
            status = .member
        } else {
            switch detail.team.status {
            case .recruiting: status = .open
            case .full: status = .full
            default: status = .ended
            }
        }
        let publicRecruitment: Bool?
        switch detail.team.joinMode {
        case .publicApplication: publicRecruitment = true
        case .invitation: publicRecruitment = false
        case .unknown: publicRecruitment = nil
        }
        var expired = false
        var expiresText: String? = nil
        switch TeamSeatPresentation.inviteLine(detail.invite) {
        case .some(.unavailable): expired = true
        case .some(.expires(let raw)): expiresText = NearbyTeamPresentation.startText(raw) ?? raw
        case .none: break
        }
        let blocker: String? = TeamSeatPresentation.blockerKey(detail.viewer, entry: .join)
        let joined: Int? = detail.team.joinedCount ?? (detail.members.isEmpty ? nil : detail.members.count)
        return L10InvitePreviewData(
            teamID: detail.team.id,
            code: code,
            title: detail.team.title,
            joinedCount: joined,
            maxMembers: detail.team.maxMembers,
            publicRecruitment: publicRecruitment,
            inviteExpiresText: expiresText,
            status: status,
            ticketRequired: blocker == "team.blocker.TICKET_REQUIRED",
            expired: expired
        )
    }

    func joinTeam(teamID: Int, code: String) async -> L10TeamJoinResult {
        guard let coordinator = joinCoordinator, joinCode == code else { return .rejected(message: nil) }
        guard coordinator.authenticated else { return .signedOut }
        coordinator.prepare(.join(teamID: teamID, inviteCode: code))
        guard coordinator.canSubmit else {
            coordinator.cancelReview()
            return .notSent
        }
        guard let review = coordinator.review else {
            if coordinator.messageKey == "team.signIn" { return .signedOut }
            if coordinator.pending != nil { return .unknown }
            return .rejected(message: nil)
        }
        await coordinator.confirm(review)
        switch coordinator.writeState {
        case .acknowledged, .simulated:
            return .joined(teamID: teamID)
        case .notSent:
            return .notSent
        case .unknown:
            return .unknown
        case .rejected:
            switch coordinator.rejectionCode {
            case "TICKET_REQUIRED": return .ticketRequired
            case "TEAM_FULL": return .full
            default:
                let message: String? = coordinator.rejectionMessage
                return .rejected(message: (message?.isEmpty ?? true) ? nil : message)
            }
        case .idle, .checking, .submitting, .blocked:
            if coordinator.messageKey == "team.signIn" { return .signedOut }
            return .rejected(message: nil)
        }
    }

    // MARK: team-create
    // `ProfileOrderSourceDetailSections` → `SessionTeamCreateView`: an owned registration with `teamOpen`,
    // `teamCreateCoordinator(registrationID:)`, `loadCreation`, then `prepare(.create)` + `confirm`.

    /// One create coordinator per registration, kept for its create (the coordinator checks the same context).
    private var createCoordinator: (registrationID: Int, coordinator: TeamCoordinator)?

    func teamRegistrations() async -> CheinLoad<[L10TeamRegistrationData]> {
        guard let session else { return .failed(message: "team.unconfigured") }
        guard session.account != nil else { return .failed(message: "team.signIn") }
        do {
            var rows: [ProfileOrder] = []
            var page = 1
            while page <= 30 {
                let next = try await session.ownedOrderReader.profileOrderHistory(pageNum: page)
                rows.append(contentsOf: next.rows)
                if !next.hasMore { break }
                page += 1
            }
            let picked: [L10TeamRegistrationData] = rows.compactMap { row in
                guard row.teamOpen, let activityID = row.ownerID, activityID > 0 else { return nil }
                let start: String = NearbyTeamPresentation.startText(row.startDate) ?? ""
                let ticket: String = row.ticketName ?? ""
                let subtitle: String = [start, ticket].filter { !$0.isEmpty }.joined(separator: " · ")
                return L10TeamRegistrationData(id: row.id, activityID: activityID, title: row.title ?? "",
                                               subtitle: subtitle, started: row.teamStartedNow)
            }
            return picked.isEmpty ? .empty : .loaded(picked)
        } catch {
            return .failed(message: "team.network")
        }
    }

    func teamCreation(_ registration: L10TeamRegistrationData) async -> L10TeamCreationLoad {
        guard let session else { return .failed(message: nil) }
        let coordinator: TeamCoordinator = session.teamCreateCoordinator(registrationID: registration.id)
        createCoordinator = (registration.id, coordinator)
        guard coordinator.authenticated else { return .signedOut }
        await coordinator.loadCreation(ownerID: registration.activityID)
        guard createCoordinator?.coordinator === coordinator else { return .failed(message: nil) }
        if coordinator.messageKey == "team.signIn" { return .signedOut }
        guard let context = coordinator.creation else {
            return coordinator.readFailure == .network ? .failed(message: nil) : .ineligible
        }
        let sizes: [Int] = context.sizes.filter { L10TeamLimits.sizes.contains($0) }
        return sizes.isEmpty ? .ineligible : .ready(sizes: sizes)
    }

    func createTeam(_ registration: L10TeamRegistrationData, size: Int, inviteOnly: Bool) async -> L10TeamCreateResult {
        guard let session, let held = createCoordinator, held.registrationID == registration.id,
              let context = held.coordinator.creation, context.sizes.contains(size) else { return .rejected(message: nil) }
        let coordinator: TeamCoordinator = held.coordinator
        guard coordinator.authenticated else { return .signedOut }
        coordinator.prepare(.create(context: context, size: size, inviteOnly: inviteOnly || registration.started))
        guard let review = coordinator.review, case .create = review.action else {
            if coordinator.messageKey == "team.signIn" { return .signedOut }
            if coordinator.pending != nil { return .unknown }
            return .rejected(message: nil)
        }
        guard coordinator.canSubmit else {
            coordinator.cancelReview()
            return .notSent
        }
        await coordinator.confirm(review)
        switch coordinator.writeState {
        case .acknowledged:
            guard let teamID = coordinator.completedTeamID, teamID > 0 else { return .unknown }
            let reader: TeamCoordinator = session.makeTeamCoordinator()
            await reader.loadDetail(.id(teamID), requireMembership: true)
            let code: String? = reader.detail?.team.inviteCode.flatMap { $0.isEmpty ? nil : $0 }
            return .created(teamID: teamID, inviteCode: code)
        case .unknown:
            return .unknown
        case .rejected:
            let message: String? = coordinator.rejectionMessage
            return .rejected(message: (message?.isEmpty ?? true) ? nil : message)
        case .notSent, .simulated:
            return .notSent
        case .idle, .checking, .submitting, .blocked:
            if coordinator.messageKey == "team.signIn" { return .signedOut }
            return .rejected(message: nil)
        }
    }

    // MARK: team-detail
    // `TeamHomeView`: /api/team/info for the viewer's own team, then `prepare(.leave)` + `confirm` (/api/team/quit).

    /// The coordinator that read the shown team; leave goes through it (it checks the same detail).
    private var detailCoordinator: (teamID: Int, coordinator: TeamCoordinator)?

    func team(id: Int) async -> CheinLoad<L10TeamDetailData> {
        guard let session, id > 0 else { return .failed(message: "team.unconfigured") }
        guard session.account != nil else { return .failed(message: "team.signIn") }
        let coordinator: TeamCoordinator = session.makeTeamCoordinator()
        detailCoordinator = (id, coordinator)
        guard coordinator.configured else { return .failed(message: "team.unconfigured") }
        await coordinator.loadDetail(.id(id), requireMembership: true)
        guard detailCoordinator?.coordinator === coordinator else { return .failed(message: "team.stale") }
        if coordinator.messageKey == "team.signIn" { return .failed(message: "team.signIn") }
        guard let detail = coordinator.detail, detail.team.id == id else {
            return coordinator.readFailure == .network ? .failed(message: "team.network") : .empty
        }
        let members: [L10TeamMemberData] = detail.members.filter(\.identified).map {
            L10TeamMemberData(id: $0.id, name: $0.name, captain: $0.isCaptain)
        }
        let joined: Int? = detail.team.joinedCount ?? (detail.members.isEmpty ? nil : detail.members.count)
        return .loaded(L10TeamDetailData(
            id: detail.team.id,
            title: detail.team.title,
            joinedCount: joined,
            maxMembers: detail.team.maxMembers,
            inviteCode: detail.joined == true ? detail.team.inviteCode.flatMap { $0.isEmpty ? nil : $0 } : nil,
            members: members,
            leader: detail.leader == true,
            canLeave: TeamAction.leave(teamID: id).isAllowed(detail: detail)
        ))
    }

    func leaveTeam(id: Int) async -> L10TeamWriteResult {
        guard let held = detailCoordinator, held.teamID == id else { return .rejected(message: nil) }
        let coordinator: TeamCoordinator = held.coordinator
        guard coordinator.authenticated else { return .signedOut }
        coordinator.prepare(.leave(teamID: id))
        guard let review = coordinator.review else {
            if coordinator.messageKey == "team.signIn" { return .signedOut }
            if coordinator.pending != nil { return .unknown }
            return .rejected(message: nil)
        }
        guard coordinator.canSubmit else {
            coordinator.cancelReview()
            return .notSent
        }
        await coordinator.confirm(review)
        switch coordinator.writeState {
        case .acknowledged:
            return .done
        case .unknown:
            return .unknown
        case .rejected:
            let message: String? = coordinator.rejectionMessage
            return .rejected(message: (message?.isEmpty ?? true) ? nil : message)
        case .notSent, .simulated:
            return .notSent
        case .idle, .checking, .submitting, .blocked:
            if coordinator.messageKey == "team.signIn" { return .signedOut }
            return .rejected(message: nil)
        }
    }
}

/// Native v4 (owner review 12-19): 队伍进度 / 本场队伍排名 / 本场招募 / 举报队伍, from the same endpoints as the
/// mini-program (pages/team/detail `_loadBoard` / `_loadRanking`, subpackageRoam/my-teams `loadLobby`, team-report-sheet):
/// GET /api/orient/team/detail, GET /api/orient/team/ranking, GET /api/orient/team/lobby, POST /api/team/report.
@MainActor
final class L10TeamProgressLive: L10TeamProgressData {
    private weak var session: AppSession?

    init(session: AppSession) {
        self.session = session
    }

    func teamProgress(teamID: Int) async -> L10TeamProgressLoad {
        guard let session, teamID > 0 else { return .unavailable(.failed) }
        guard session.account != nil else { return .unavailable(.signIn) }
        guard let access = session.teamOrientBoardAccess else { return .unavailable(.failed) }
        let board: TeamOrientBoardDetail
        do {
            guard let read = try await access.loadBoard(teamID: teamID) else { return .unavailable(.failed) }
            board = read
        } catch let refusal as TeamOrientBoardRefusal {
            switch refusal.kind {
            case .notApplicable: return .unavailable(.notApplicable)
            case .login: return .unavailable(.signIn)
            case .error: return .unavailable(refusal.status == 401 ? .signIn : .failed)
            }
        } catch APIError.unauthorized {
            return .unavailable(.signIn)
        } catch {
            return .unavailable(.failed)
        }
        // MP: the viewer must be on the board's own roster, else the board does not apply.
        let viewer: Int? = session.account?.id
        guard board.members.contains(where: { $0.mine || $0.id == viewer }) else { return .unavailable(.notApplicable) }
        var ranking: [L10TeamRankData]? = nil
        if let ownerType = board.ownerType, let ownerID = board.ownerID,
           let rows = try? await access.loadRanking(ownerType: ownerType, ownerID: ownerID) {
            ranking = rows.map {
                L10TeamRankData(teamID: $0.teamID, title: $0.teamName, rank: $0.reportedRank ?? $0.rank,
                                teamDoneCount: $0.teamDoneCount ?? $0.completedCount, totalTasks: $0.totalTasks,
                                mine: $0.mine || $0.teamID == teamID)
            }
        }
        return .loaded(L10TeamProgress(
            tasks: board.tasks.map { L10BoardTaskData(id: $0.id, name: $0.title, completedCount: $0.completedCount, teamDone: $0.teamDone) },
            members: board.members.map {
                L10BoardMemberData(id: $0.id, name: $0.name.isEmpty ? "城瘾玩家" : $0.name, captain: $0.role == 1,
                                   me: $0.mine || $0.id == viewer, away: false, doneTaskIDs: $0.completedTaskIDs)
            },
            ratio: board.ratio,
            activeCount: board.activeCount,
            required: board.requiredPerTask,
            teamDoneCount: board.reportedCompletedCount,
            totalTasks: board.reportedTotalTasks,
            ranking: ranking
        ))
    }

    func sessionLobby(ownerType: Int, ownerID: Int) async -> CheinLoad<[L10LobbyTeamData]> {
        guard let session else { return .failed(message: "team.unconfigured") }
        guard session.account != nil, let token = session.token else { return .failed(message: "team.signIn") }
        guard let configuration = session.regionalConfiguration?.apiConfiguration else { return .failed(message: "team.unconfigured") }
        let service = OrientSessionService(configuration: configuration, transport: session.runtimeHTTPTransport, contract: .currentC6)
        let teams: [OrientSessionTeam]
        do {
            teams = try await service.lobby(ownerType: ownerType, ownerID: ownerID, token: token)
        } catch APIError.unauthorized {
            return .failed(message: "team.signIn")
        } catch {
            return .failed(message: "team.network")
        }
        // MP `_joinedIds()`: the viewer's own teams from /api/team/my.
        let reader: TeamCoordinator = session.makeTeamCoordinator()
        await reader.loadTeams()
        let mine = Set(reader.teams.map(\.id))
        let rows = teams.map {
            L10LobbyTeamData(id: $0.teamID, title: $0.name ?? $0.title ?? "", leaderName: $0.leaderName ?? "",
                             joinedCount: $0.joinedCount, maxMembers: $0.maxMembers, startText: nil,
                             joined: mine.contains($0.teamID))
        }
        return rows.isEmpty ? .empty : .loaded(rows)
    }

    func reportTeam(teamID: Int, reason: String) async -> L10TeamWriteResult {
        guard let session else { return .notSent }
        guard session.account != nil else { return .signedOut }
        guard let access = session.teamOrientBoardAccess else { return .notSent }
        do {
            try await access.reportTeam(teamID: teamID, reason: reason)
            return .done
        } catch let failure as TeamReportFailure {
            switch failure {
            case .unavailable: return .notSent
            case .invalid: return .rejected(message: nil)
            case .unauthorized: return .signedOut
            case .rejected(let message): return .rejected(message: message)
            case .network: return .unknown
            }
        } catch {
            return .unknown
        }
    }
}

@MainActor
enum L10TeamsLiveRegistration {
    static func register(_ session: AppSession) {
        CheinData.register(L10TeamsData.self, L10TeamsLive(session: session))
        if CheinFeature.v4Review1219 {
            CheinData.register(L10TeamProgressData.self, L10TeamProgressLive(session: session))
        }
    }
}
