import Foundation
import CheinRoute
import L06Messages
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
            // `expireTime` is China time when it carries no zone; the page writes it in the phone's zone.
            return L10TeamRowData(
                id: team.id,
                group: group,
                title: team.title,
                subtitle: "",
                joinedCount: team.joinedCount,
                maxMembers: team.maxMembers,
                pendingApplicants: pending,
                applicantsUnread: unread,
                start: L10ServerTime.date(team.expireTime)
            )
        case .application(let application):
            // The session's name; without one the page writes 队长 and the leader.
            let subtitle: String = application.activityName
            return L10TeamRowData(
                id: application.id.rawValue,
                group: group,
                title: application.title,
                subtitle: subtitle,
                joinedCount: application.joinedCount,
                maxMembers: application.maxMembers,
                pendingApplicants: nil,
                applicantsUnread: false,
                leaderName: application.leaderName,
                leaderAvatar: application.leaderAvatar.isEmpty ? nil : URL(string: application.leaderAvatar)
            )
        }
    }

    func nearbyTeams() async -> CheinLoad<[L10NearbyTeamData]> {
        guard let session else { return .failed(message: "nearby.unconfigured") }
        guard session.account != nil else { return .failed(message: L10TeamsDataMessage.nearbySignedOut) }
        guard let area = session.nearbyTeamQueryContext else { return .failed(message: L10TeamsDataMessage.locationNeeded) }
        // my-teams reads its 附近招募 rows at a fixed 3 km (NearbyTeamPresentation.recruitingRadius).
        let context = NearbyQueryContext(latitude: area.latitude, longitude: area.longitude,
                                         radius: NearbyTeamPresentation.recruitingRadius)
        let nearby: NearbyTeamCoordinator = session.nearbyTeamCoordinator
        nearby.bind(session.nearbyTeamSession)
        nearby.resume()
        await nearby.loadNearby(context)
        if nearby.messageKey == "nearby.signIn" { return .failed(message: L10TeamsDataMessage.nearbySignedOut) }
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
                canApply: team.viewerStatus == NearbyViewerStatus.none && team.viewerHasTicket,
                needsTicket: !team.viewerHasTicket,
                activityID: team.activityID.flatMap { (id: Int) -> Int? in id > 0 ? id : nil },
                activityName: team.activityName.isEmpty ? nil : team.activityName,
                // A server text without a zone is China time; with the place's zone, the UTC moment when sent.
                start: Self.teamStart(team.startDate, utc: team.placeTime.startAtUtc, timezone: team.placeTime.timezone),
                leaderAvatar: team.leaderAvatar.isEmpty ? nil : URL(string: team.leaderAvatar),
                placeZone: CheinPlaceTime.zone(team.placeTime.timezone)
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
        case "nearby.acknowledged":
            return .done
        case "nearby.simulated":
            // A simulated write comes only from the DEBUG fixture transports; Release never shows it as done.
            return L10LiveSimulated.countsAsDone ? .done : .unknown
        case "nearby.dormant":
            return .notSent
        case "nearby.unknown":
            return .unknown
        case "nearby.signIn":
            return .signedOut
        default:
            // The machine code says why (`L10Refusal`); the sentence is only matched, never shown.
            let message: String = nearby.serverMessage
            let code: String = nearby.errorCode
            return .rejected(message: message.isEmpty ? nil : message, code: code.isEmpty ? nil : code)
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
        // The sheet counts down to the expiry (`23 小时后过期`); the server's text is never shown as sent.
        var expires: Date? = nil
        switch TeamSeatPresentation.inviteLine(detail.invite) {
        case .some(.unavailable): expired = true
        case .some(.expires(let raw)): expires = L10ServerTime.date(raw)
        case .none: break
        }
        let members: [L10InviteMemberData] = detail.members.map { (member: TeamMember) -> L10InviteMemberData in
            let avatar: URL? = member.memberAvatar.flatMap { (text: String) -> URL? in text.isEmpty ? nil : URL(string: text) }
            return L10InviteMemberData(name: member.name, avatar: avatar)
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
            inviteExpiresText: nil,
            status: status,
            ticketRequired: blocker == "team.blocker.TICKET_REQUIRED",
            expired: expired,
            activityID: detail.team.activityID,
            inviteExpires: expires,
            members: members
        )
    }

    func joinTeam(teamID: Int, code: String) async -> L10TeamJoinResult {
        // 收到的邀请 can hold several invitations; a later look-up replaced the held one: this code is read again first.
        if joinCoordinator == nil || joinCode != code {
            let again: L10InviteLookupResult = await lookUpInvite(code: code)
            switch again {
            case .found(let found) where found.teamID == teamID: break
            case .signedOut: return .signedOut
            case .failed: return .notSent
            default: return .rejected(message: nil)
            }
        }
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
        case .acknowledged:
            return .joined(teamID: teamID)
        case .simulated:
            // DEBUG fixture transports only; Release never shows it as joined.
            return L10LiveSimulated.countsAsDone ? .joined(teamID: teamID) : .unknown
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
                return .rejected(message: (message?.isEmpty ?? true) ? nil : message, code: coordinator.rejectionCode)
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
                // `startDate` is China time without a zone: the page writes it in the phone's zone (`startsAt`).
                let startsAt: Date? = L10ServerTime.date(row.startDate)
                let start: String = NearbyTeamPresentation.startText(row.startDate) ?? ""
                let ticket: String = row.ticketName ?? ""
                let subtitle: String = [start, ticket].filter { !$0.isEmpty }.joined(separator: " · ")
                return L10TeamRegistrationData(id: row.id, activityID: activityID, title: row.title ?? "",
                                               subtitle: subtitle, started: row.teamStartedNow, start: start,
                                               startsAt: startsAt)
            }
            return picked.isEmpty ? .empty : .loaded(picked)
        } catch {
            return .failed(message: "")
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
            let title: String = reader.detail?.team.title ?? ""
            return .created(teamID: teamID, inviteCode: code, title: title)
        case .unknown:
            return .unknown
        case .rejected:
            let message: String? = coordinator.rejectionMessage
            return .rejected(message: (message?.isEmpty ?? true) ? nil : message, code: coordinator.rejectionCode)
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
        guard detailCoordinator?.coordinator === coordinator else { return .failed(message: "") }
        if coordinator.messageKey == "team.signIn" { return .failed(message: "team.signIn") }
        guard let detail = coordinator.detail, detail.team.id == id else {
            return coordinator.readFailure == .network ? .failed(message: "") : .empty
        }
        // The viewer is the captain when the read says the viewer leads; no other member id of the viewer is sent.
        let viewerLeads: Bool = detail.leader == true
        let members: [L10TeamMemberData] = detail.members.filter(\.identified).map { (member: TeamMember) -> L10TeamMemberData in
            let avatar: URL? = member.memberAvatar.flatMap { (text: String) -> URL? in text.isEmpty ? nil : URL(string: text) }
            return L10TeamMemberData(id: member.id, name: member.name, captain: member.isCaptain,
                                     isMe: viewerLeads && member.isCaptain, avatar: avatar)
        }
        let inviteLine: TeamSeatPresentation.InviteLine? = TeamSeatPresentation.inviteLine(detail.invite)
        var inviteExpires: Date? = nil
        var inviteExpired = false
        switch inviteLine {
        case .some(.unavailable): inviteExpired = true
        case .some(.expires(let raw)): inviteExpires = L10ServerTime.date(raw)
        case .none: break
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
            canLeave: TeamAction.leave(teamID: id).isAllowed(detail: detail),
            phase: Self.phase(detail.team.status),
            publicRecruitment: detail.team.joinMode == .publicApplication ? true : detail.team.joinMode == .invitation ? false : nil,
            validTickets: detail.seats?.paidOccupied,
            pendingApplications: detail.seats?.pendingApplications,
            canDisband: TeamAction.disband(teamID: id).isAllowed(detail: detail),
            canChangeJoinMode: TeamAction.changeJoinMode(teamID: id, mode: detail.team.joinMode == .publicApplication ? .invitation : .publicApplication).isAllowed(detail: detail),
            activityID: detail.team.ownerType == 2 ? detail.team.ownerID.flatMap { (owner: Int) -> Int? in owner > 0 ? owner : nil } : nil,
            session: Self.session(detail.session),
            inviteExpires: inviteExpires,
            inviteExpired: inviteExpired
        ))
    }

    /// `session` of /api/team/info; `startDate` read exactly as /api/team/nearby rows are (same format, China time when the
    /// text has no zone). Nil when the server sent none.
    static func session(_ facts: TeamSessionFacts?) -> L10TeamSessionData? {
        guard let facts else { return nil }
        let start: Date? = teamStart(facts.startDate, utc: facts.startAtUtc, timezone: facts.timezone)
        return L10TeamSessionData(activityID: facts.activityID, name: facts.name, start: start, placeName: facts.placeName,
                                  placeZone: CheinPlaceTime.zone(facts.timezone))
    }

    /// A team's start: the server's text in China time, as today; with a known place zone, the UTC moment when it reads.
    static func teamStart(_ text: NearbyServerTime?, utc: String?, timezone: String?) -> Date? {
        let china: Date? = text?.date(timeZone: CheinZone.beijing)
        guard CheinPlaceTime.zone(timezone) != nil, let moment = CheinPlaceTime.utcMoment(utc) else { return china }
        return moment
    }

    static func phase(_ status: TeamStatus) -> L10TeamPhase? {
        switch status {
        case .recruiting: return .recruiting
        case .full: return .full
        case .inProgress: return .playing
        case .ended: return .ended
        case .disbanded: return .disbanded
        case .unknown: return nil
        }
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
            // O5: leaving stops this phone's team location uploads right away (TeamTrailSection).
            NotificationCenter.default.post(name: .cheinTeamLeft, object: nil)
            return .done
        case .unknown:
            return .unknown
        case .rejected:
            let message: String? = coordinator.rejectionMessage
            return .rejected(message: (message?.isEmpty ?? true) ? nil : message, code: coordinator.rejectionCode)
        case .notSent, .simulated:
            return .notSent
        case .idle, .checking, .submitting, .blocked:
            if coordinator.messageKey == "team.signIn" { return .signedOut }
            return .rejected(message: nil)
        }
    }

    func disbandTeam(id: Int) async -> L10TeamWriteResult {
        await leaderWrite(id: id, action: .disband(teamID: id))
    }

    func setPublicRecruitment(teamID: Int, on: Bool) async -> L10TeamWriteResult {
        await leaderWrite(id: teamID, action: .changeJoinMode(teamID: teamID, mode: on ? .publicApplication : .invitation))
    }

    /// 入队申请: `/api/team/applications` and `/api/team/command`, sent by this page's own `L10TeamApplicantsSender`.
    /// Offered only where the reviewed China deployment takes player writes; the US build has no host for them, so the
    /// block stays out there.
    private var applicantsSender: L10TeamApplicantsSender? {
        guard let session, L15SettingsLive.clubHostingOpen(session),
              ChinaReviewedRouteCapability.admitsChinaProductionCall("/api/team/applications"),
              ChinaReviewedRouteCapability.admitsChinaProductionCall("/api/team/command"),
              let account = session.account?.id, let baseURL = session.regionalConfiguration?.apiConfiguration?.baseURL,
              let token = session.token, AuthRequestBuilder.isValidToken(token) else { return nil }
        return L10TeamApplicantsSender(baseURL: baseURL, token: token, accountID: account, transport: session.runtimeHTTPTransport)
    }

    /// The request id of an answer whose result was lost: the same answer again is the same request for the server.
    private var openAnswers: [L10TeamApplicantAnswer: String] = [:]

    func teamApplicants(teamID: Int) async -> CheinLoad<[L10TeamApplicantData]>? {
        guard teamID > 0, let sender = applicantsSender else { return nil }
        guard let rows = await sender.applicants(teamID: teamID) else { return .failed(message: "") }
        let items: [L10TeamApplicantData] = rows.map { (row: NearbyApplicant) -> L10TeamApplicantData in
            L10TeamApplicantData(id: row.memberID.rawValue, name: row.name.isEmpty ? appLocalized("team.member.unnamed", locale: .current) : row.name,
                                 avatar: row.avatar.isEmpty ? nil : URL(string: row.avatar),
                                 message: row.message.isEmpty ? nil : row.message, appliedAt: row.appliedAt?.date(timeZone: CheinZone.beijing))
        }
        return items.isEmpty ? .empty : .loaded(items)
    }

    func handleApplicant(teamID: Int, memberID: Int, approve: Bool) async -> L10TeamWriteResult {
        guard teamID > 0, memberID > 0 else { return .notSent }
        guard isSignedIn else { return .signedOut }
        guard let sender = applicantsSender else { return .notSent }
        let answer = L10TeamApplicantAnswer(accountID: sender.accountID, teamID: teamID, memberID: memberID, approve: approve)
        let requestID: String = openAnswers[answer] ?? L10TeamApplicantsSender.newRequestID()
        openAnswers[answer] = requestID
        let result: L10TeamWriteResult = await sender.send(answer, requestID: requestID)
        if result != .unknown { openAnswers[answer] = nil }
        return result
    }

    /// 举报队伍 (`TeamReportSubmission`, as the old team sheet): offered only where the route is admitted.
    var reportsTeam: Bool {
        guard let session, session.account != nil,
              ChinaReviewedRouteCapability.admitsChinaProductionCall("/api/team/report") else { return false }
        return session.teamOrientBoardAccess?.enabled == true
    }

    func reportTeam(id: Int, reason: String) async -> L10TeamWriteResult {
        let text: String = TeamReportRules.trimmedReason(reason)
        guard id > 0, !text.isEmpty, text.count <= TeamReportRules.reasonLimit else { return .notSent }
        guard isSignedIn else { return .signedOut }
        guard reportsTeam, let session else { return .notSent }
        let state: TeamReportState = await TeamReportSubmission.run(access: session.teamOrientBoardAccess, teamID: id, reason: text)
        switch state {
        case .submitted:
            return .done
        case .failed(let failure):
            switch failure {
            case .unauthorized: return .signedOut
            case .rejected(let message): return .rejected(message: (message?.isEmpty ?? true) ? nil : message)
            case .network: return .unknown
            case .invalid, .unavailable: return .notSent
            }
        case .idle, .submitting, .unavailable:
            return .notSent
        }
    }

    /// The leader's writes on the team the detail page read (same coordinator, so the server's preflight sees it).
    private func leaderWrite(id: Int, action: TeamAction) async -> L10TeamWriteResult {
        guard let held = detailCoordinator, held.teamID == id else { return .rejected(message: nil) }
        let coordinator: TeamCoordinator = held.coordinator
        guard coordinator.authenticated else { return .signedOut }
        coordinator.prepare(action)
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
        case .simulated:
            // DEBUG fixture transports only; Release never shows it as done.
            return L10LiveSimulated.countsAsDone ? .done : .unknown
        case .unknown:
            return .unknown
        case .rejected:
            let message: String? = coordinator.rejectionMessage
            return .rejected(message: (message?.isEmpty ?? true) ? nil : message, code: coordinator.rejectionCode)
        case .notSent:
            return .notSent
        case .idle, .checking, .submitting, .blocked:
            if coordinator.messageKey == "team.signIn" { return .signedOut }
            return .rejected(message: nil)
        }
    }

    // MARK: 群聊
    // The team's group conversation is made by the server when the team is created or joined
    // (`ImServiceImpl.getOrCreateTeamGroup`); POST /api/im/conversations lists it with the counterparty key `team_<id>`.

    /// The chat page reads a real conversation only through these two sources (L06Messages `liveWired`).
    var opensTeamChat: Bool {
        CheinData.resolve((any L06MessagesData).self) != nil && CheinData.resolve((any U3ChatLiveData).self) != nil
    }

    func teamConversationID(teamID: Int) async -> CheinLoad<Int> {
        guard let session, teamID > 0 else { return .failed(message: "") }
        guard session.account != nil else { return .failed(message: L10TeamsDataMessage.signedOut) }
        let reader: MessagingSessionReader = session.messagingReader
        guard reader.isConfigured else { return .failed(message: "") }
        let rows: [MessagingConversation]
        do {
            rows = try await reader.messagingConversations()
        } catch APIError.unauthorized {
            return .failed(message: L10TeamsDataMessage.signedOut)
        } catch {
            return .failed(message: U3ChannelLiveAdapter.isOffline(error) ? L10TeamsDataMessage.offline : "")
        }
        // The list can still hold a team the viewer left (the server answers 已退出 there): membership is read too.
        let team: TeamCoordinator = session.makeTeamCoordinator()
        guard team.configured else { return .failed(message: "") }
        await team.loadDetail(.id(teamID), requireMembership: true)
        if team.messageKey == "team.signIn" { return .failed(message: L10TeamsDataMessage.signedOut) }
        guard let detail = team.detail, detail.team.id == teamID, detail.joined == true else {
            return .failed(message: team.readFailure == .network ? "" : L10TeamsDataMessage.notMember)
        }
        let candidates: [L10TeamChat.Row] = rows.map {
            L10TeamChat.Row(id: $0.id, isGroup: $0.kind == .group, key: $0.counterparty?.bizKey)
        }
        guard let id = L10TeamChat.conversationID(teamID: teamID, rows: candidates) else { return .failed(message: "") }
        return .loaded(id)
    }
}

@MainActor
enum L10TeamsLiveRegistration {
    static func register(_ session: AppSession) {
        CheinData.register(L10TeamsData.self, L10TeamsLive(session: session))
    }
}

extension Notification.Name {
    /// O5: posted once the server acknowledged leaving a team; every team location uploader stops.
    static let cheinTeamLeft = Notification.Name("chein.team.left")
}

/// A "simulated" write is made only by the DEBUG fixture transports (NearbyTeamSyntheticFixtures,
/// TeamSyntheticFixtures, RoamR3NearbyFixture). In Release it is never a success.
enum L10LiveSimulated {
    static var countsAsDone: Bool {
        #if DEBUG
        return true
        #else
        return false
        #endif
    }
}

/// One 同意 / 拒绝 of a leader.
struct L10TeamApplicantAnswer: Hashable {
    let accountID: Int
    let teamID: Int
    let memberID: Int
    let approve: Bool
}

/// The two requests of 入队申请 on 队伍详情 (MP pages/team/detail/index.js:340-376).
@MainActor struct L10TeamApplicantsSender {
    let baseURL: URL
    let token: String
    let accountID: Int
    let transport: any HTTPTransport

    static func newRequestID() -> String { UUID().uuidString.replacingOccurrences(of: "-", with: "").lowercased() }

    /// nil: not read (the page shows 加载失败, never 暂无申请).
    func applicants(teamID: Int) async -> [NearbyApplicant]? {
        var request = URLRequest(url: baseURL.appendingPathComponent("api/team/applications"))
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.setValue(token, forHTTPHeaderField: "Authorization")
        guard let body = try? JSONSerialization.data(withJSONObject: ["teamId": teamID], options: .sortedKeys) else { return nil }
        request.httpBody = body
        guard let (data, status) = try? await transport.send(request), (200..<300).contains(status),
              let answer = try? JSONDecoder().decode(Rows.self, from: data) else { return nil }
        return answer.rows
    }

    /// `.unknown`: the answer was lost, or it says neither applied nor refused.
    func send(_ answer: L10TeamApplicantAnswer, requestID: String) async -> L10TeamWriteResult {
        guard let request = try? AccountPublishMPContract.teamHandleRequest(
            baseURL: baseURL, memberID: String(answer.memberID), approved: answer.approve, targetID: String(answer.teamID),
            requestID: requestID, token: token) else { return .notSent }
        guard let (data, status) = try? await transport.send(request) else { return .unknown }
        if status == 401 { return .signedOut }
        guard (200..<300).contains(status), let receipt = AccountPublishMPContract.teamHandleReceipt(from: data) else { return .unknown }
        switch receipt.state {
        case "APPLIED": return .done
        case "REJECTED": return .rejected(message: receipt.message.isEmpty ? nil : receipt.message,
                                          code: receipt.errorCode.isEmpty ? nil : receipt.errorCode)
        default: return .unknown
        }
    }

    private struct Rows: Decodable {
        let rows: [NearbyApplicant]
        enum CodingKeys: String, CodingKey { case code, data }
        init(from decoder: Decoder) throws {
            let c = try decoder.container(keyedBy: CodingKeys.self)
            let code: Int? = (try? c.decode(Int.self, forKey: .code)) ?? (try? c.decode(String.self, forKey: .code)).flatMap { Int($0) }
            guard code == 200 else { throw APIError.invalidRequest }
            rows = try c.decode([NearbyApplicant].self, forKey: .data)
        }
    }
}
