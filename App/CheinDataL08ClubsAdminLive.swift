import Foundation
import CheinRoute
import L08Clubs

/// Wave 3 state kept between calls of the clubs lane's admin pages.
@MainActor
final class L08AdminLiveState {
    /// Revoke anchors (`assignmentId` + `version` + display names) from the last `api/club/roles/list` read, by assignment id.
    var roleSeeds: [Int: [String: ClubGovernanceValue]] = [:]
    /// The notice the last preview reviewed; `notifySend` confirms exactly this review.
    var notifyReview: ClubGovernanceReview?
    /// The notice whose send had no clear answer, exactly as sent (its `requestId`), for 查看结果.
    var notifyUnconfirmed: ClubGovernanceCommand?
    /// One badge flow per club, rebuilt when the app's badge host (approval / session / configuration) changes.
    var badgeFlows: [Int: ClubBadgeManagementFlow] = [:]
    var badgeHostIDs: [Int: String] = [:]
}

/// Wave 3 — club-roles, club-notify, club-badges. Same Core paths the retired host screens used:
/// - club-roles: `ClubGovernanceRead.roles` (`api/club/roles/list`) + `.members` for names, decoded by `ClubOpsRoleRoster`;
///   assign / revoke through `ClubGovernanceFormDraft(.assignRole / .revokeRole)` and `clubGovernanceCoordinator.prepare/confirm`
///   (was `ClubOpsRoleSection` + `ClubRoleAssignmentPicker` + `ClubGovernanceCommandForm` behind `pages/club/workbench/index`).
///   Role writes keep the coordinator's original-request recovery (`roleAssignment` / `roleRevocation`): `canDispatch` is
///   false while it is not configured, and the page shows "not sent".
/// - club-notify: `.audienceCounts` (`ClubOpsNotifyPresentation.audienceRows` + `ClubNotifyCapability`), the
///   `.sendNotification` review (`api/club/event-notification/preview`) and its confirm (`/send`), `.notificationStatus`
///   and `.retryNotification` (was `ClubGovernanceCommandForm(.sendNotification)` + its retry link).
/// - club-badges: `AppSession.clubBadgeHost(clubID:)` (badge approval gate) → `ClubBadgeManagementFlow` with the app's
///   original-request journal (was `ClubBadgeManagementView`). Create / grant are refused by the flow itself unless the
///   viewer owns the club, writes are approved, the journal is available and nothing is unresolved.
extension L08ClubsLive {
    // MARK: shared

    private static func positive(_ text: String?) -> Int? {
        guard let text, let value = Int(text), value > 0 else { return nil }
        return value
    }

    private static func governanceFailure(_ error: Error) -> String {
        if let failure = error as? ClubGovernanceFailure {
            switch failure {
            case .signedOut: return L08LiveFail.signedOut
            case .forbidden: return L08LiveFail.forbidden
            case .targetChanged: return L08LiveFail.gone
            default: return failure.message ?? failure.localizationKey
            }
        }
        if error is URLError { return L08LiveFail.offline }
        return "club.gov.unknown"
    }

    /// `clubID` when given, otherwise the viewer's first owned club (as the old workbench did).
    private func targetClub(_ clubID: String?) async -> Result<Int?, L08AdminLiveError> {
        if let id = Self.positive(clubID) { return .success(id) }
        guard let session else { return .failure(L08AdminLiveError(message: "club.read.failed")) }
        do {
            let owned: [ClubRecord] = try await session.clubOwned()
            return .success(owned.first?.id)
        } catch {
            return .failure(L08AdminLiveError(message: Self.readFailure(error)))
        }
    }

    // MARK: club-roles

    func clubRoles(clubID: String?, activityID: String?) async -> CheinLoad<L08LiveRoleBoard> {
        guard let session else { return .failed(message: "club.gov.unavailable") }
        let access = session.clubGovernanceAccess
        guard session.account != nil, access.identity?.isSignedIn == true else { return .failed(message: L08LiveFail.signedOut) }
        guard access.isConfigured else { return .failed(message: "club.gov.unavailable") }
        let club: Int
        switch await targetClub(clubID) {
        case .success(let id):
            guard let id else { return .empty }
            club = id
        case .failure(let failure):
            return .failed(message: failure.message)
        }
        let activity: Int? = Self.positive(activityID)
        let scope = ClubGovernanceScope(clubID: club, activityID: activity)
        let roles: ClubGovernanceSnapshot
        do {
            roles = try await access.read(.roles, scope: scope, options: [:])
            guard roles.operation == .roles, roles.scope == scope else { return .failed(message: L08LiveFail.gone) }
        } catch {
            return .failed(message: Self.governanceFailure(error))
        }
        // A role change whose answer was lost keeps its member locked: ask for its receipt when the page opens.
        let coordinator = session.clubGovernanceCoordinator
        await coordinator.roleAssignment?.settleUnconfirmed(scope: scope, identity: access.identity)
        await coordinator.roleRevocation?.settleUnconfirmed(scope: scope, identity: access.identity)
        // A failed member read only loses names and the picker (ClubOpsRoleMemberNames).
        var members: ClubGovernanceSnapshot?
        if let read = try? await access.read(.members, scope: scope, options: [:]), read.operation == .members, read.scope == scope {
            members = read
        }
        let roster: ClubOpsRoleRoster
        do {
            roster = try ClubOpsRoleRoster(roles: roles, members: members)
        } catch {
            return .failed(message: Self.governanceFailure(error))
        }
        let phoneRows: [ClubGovernanceValue] = roles.value["assignments"].array ?? []
        var seeds: [Int: [String: ClubGovernanceValue]] = [:]
        let rows: [L08LiveRoleAssignment] = roster.assignments.map { (row: ClubOpsRoleAssignmentRow) -> L08LiveRoleAssignment in
            seeds[row.id] = row.revokeSeed
            let phone: Bool = phoneRows.contains { (raw: ClubGovernanceValue) -> Bool in
                raw["id"].int == row.id && raw["customerPhoneVisible"] == .bool(true)
            }
            return L08LiveRoleAssignment(id: String(row.id), memberID: String(row.targetMemberID), memberName: row.memberName,
                                         roleCode: row.roleCode, roleName: row.roleName, until: row.expiresMonthDay,
                                         phoneVisible: phone)
        }
        adminState.roleSeeds = seeds
        var people: [L08LiveRoleMember] = []
        var known = false
        if let members, let directory = try? ClubOpsGovernanceMembers(snapshot: members) {
            known = true
            people = directory.members.map { (member: ClubOpsGovernanceMember) -> L08LiveRoleMember in
                L08LiveRoleMember(id: String(member.id), name: member.nickname ?? "—")
            }
        }
        return .loaded(L08LiveRoleBoard(clubID: String(club), activityID: activity.map { (id: Int) -> String in String(id) },
                                        ownerName: roster.ownerName, assignments: rows, members: people, membersKnown: known))
    }

    func assignRole(clubID: String, activityID: String?, memberID: String, roleCode: String, phoneVisible: Bool) async -> L08WriteResult {
        guard let club = Self.positive(clubID), let member = Self.positive(memberID) else { return .notSent(message: nil) }
        let scope = ClubGovernanceScope(clubID: club, activityID: Self.positive(activityID))
        var draft = ClubGovernanceFormDraft(operation: .assignRole, scope: scope)
        draft.applyClubRolePicker(memberID: String(member), roleCode: roleCode)
        if roleCode == "EVENT_CHECKIN" { draft.flags["customerPhoneVisible"] = phoneVisible }
        return await governanceSend(draft)
    }

    func revokeRole(clubID: String, activityID: String?, assignmentID: String) async -> L08WriteResult {
        guard let club = Self.positive(clubID), let assignment = Self.positive(assignmentID),
              let seed = adminState.roleSeeds[assignment] else { return .notSent(message: nil) }
        let scope = ClubGovernanceScope(clubID: club, activityID: Self.positive(activityID))
        // The draft keeps only the immutable anchors from the seed and the fixed revoke reason.
        let draft = ClubGovernanceFormDraft(operation: .revokeRole, scope: scope, seed: seed)
        let result: L08WriteResult = await governanceSend(draft)
        if result == .done { adminState.roleSeeds.removeValue(forKey: assignment) }
        return result
    }

    // MARK: club-notify

    func notifyBoard(clubID: String?, activityID: String?) async -> CheinLoad<L08NotifyBoard> {
        guard let session else { return .failed(message: "club.gov.unavailable") }
        let access = session.clubGovernanceAccess
        guard session.account != nil, access.identity?.isSignedIn == true else { return .failed(message: L08LiveFail.signedOut) }
        guard access.isConfigured else { return .failed(message: "club.gov.unavailable") }
        let club: Int
        switch await targetClub(clubID) {
        case .success(let id):
            guard let id else { return .failed(message: L08LiveFail.forbidden) }
            club = id
        case .failure(let failure):
            return .failed(message: failure.message)
        }
        let activity: Int? = Self.positive(activityID)
        let scope = ClubGovernanceScope(clubID: club, activityID: activity)
        do {
            let snapshot: ClubGovernanceSnapshot = try await access.read(.audienceCounts, scope: scope, options: [:])
            guard snapshot.operation == .audienceCounts, snapshot.scope == scope else { return .failed(message: L08LiveFail.gone) }
            let capability = ClubNotifyCapability(permissions: snapshot.permissions, scope: scope)
            guard capability.canBroadcast else { return .failed(message: L08LiveFail.forbidden) }
            let rows: [ClubOpsNotifyAudienceRow] = try ClubOpsNotifyPresentation.audienceRows(snapshot.value)
            let audiences: [L08NotifyAudience] = rows.map { (row: ClubOpsNotifyAudienceRow) -> L08NotifyAudience in
                L08NotifyAudience(id: row.id, count: row.count)
            }
            return .loaded(L08NotifyBoard(clubID: String(club), activityID: activity.map { (id: Int) -> String in String(id) },
                                          audiences: audiences))
        } catch {
            return .failed(message: Self.governanceFailure(error))
        }
    }

    private func notifyCommand(club: Int, activity: Int?, audience: String, title: String, content: String) -> ClubGovernanceCommand? {
        var draft = ClubGovernanceFormDraft(operation: .sendNotification, scope: ClubGovernanceScope(clubID: club, activityID: activity))
        draft.text["audienceType"] = audience
        draft.text["title"] = title
        draft.text["content"] = content
        return try? draft.command()
    }

    func notifyPreview(clubID: String, activityID: String?, audience: String, title: String, content: String) async -> L08NotifyPreview {
        adminState.notifyReview = nil
        guard let session else { return .failed(message: nil) }
        guard session.account != nil else { return .signedOut }
        guard let club = Self.positive(clubID),
              let command = notifyCommand(club: club, activity: Self.positive(activityID), audience: audience, title: title, content: content) else {
            return .failed(message: nil)
        }
        let coordinator = session.clubGovernanceCoordinator
        guard coordinator.canDispatch(command) else { return .failed(message: "club.gov.unavailable") }
        do {
            let review: ClubGovernanceReview = try await coordinator.prepare(command)
            adminState.notifyReview = review
            return .ready(recipients: ClubOpsNotifyPresentation.previewCount(review.snapshot.value))
        } catch let failure as ClubGovernanceFailure {
            return Self.previewFailure(failure)
        } catch {
            return .failed(message: nil)
        }
    }

    private static func campaign(_ value: ClubGovernanceValue) -> L08NotifyCampaign? {
        guard let campaign = try? ClubOpsNotifyCampaign(value: value) else { return nil }
        return L08NotifyCampaign(id: String(campaign.id), total: campaign.totalCount, delivered: campaign.successCount,
                                 failed: campaign.failedCount, pending: campaign.pendingCount,
                                 finished: campaign.phase != .delivering)
    }

    private static func sendFailure(_ failure: ClubGovernanceFailure, dispatched: Bool) -> L08NotifySendResult {
        switch failure {
        case .signedOut:
            return .signedOut
        case .rejected(_, let message), .conflict(let message):
            return .rejected(message: message)
        case .unknown(let message):
            return .unknown(message: message)
        case .outcomeLocked:
            return .unknown(message: nil)
        default:
            return dispatched ? .unknown(message: failure.message) : .notSent(message: failure.message)
        }
    }

    func notifySend(clubID: String, activityID: String?, audience: String, title: String, content: String) async -> L08NotifySendResult {
        guard let session else { return .notSent(message: nil) }
        guard session.account != nil else { return .signedOut }
        guard let review = adminState.notifyReview, let club = Self.positive(clubID) else { return .notSent(message: nil) }
        // Only the previewed notice goes out: same club, activity, audience, title and content.
        let command = review.command
        guard command.operation == .sendNotification, command.scope.clubID == club,
              command.scope.activityID == Self.positive(activityID),
              command.fields["audienceType"]?.string == audience,
              command.fields["title"]?.string == title.trimmingCharacters(in: .whitespacesAndNewlines),
              command.fields["content"]?.string == content.trimmingCharacters(in: .whitespacesAndNewlines) else {
            return .notSent(message: nil)
        }
        adminState.notifyReview = nil
        do {
            let receipt: ClubGovernanceValue = try await session.clubGovernanceCoordinator.confirm(review)
            if let campaign = Self.campaign(receipt) { return .sent(campaign) }
            return .sentUnread
        } catch let failure as ClubGovernanceFailure {
            // A 409 can come after the campaign was created: the notice stays locked, so it is not confirmed.
            let result: L08NotifySendResult
            if case .conflict = failure { result = .unknown(message: nil) } else { result = Self.sendFailure(failure, dispatched: false) }
            // Failures before the write (stale review, preflight) are not sent; the coordinator locks an unknown write.
            if case .unknown = result { adminState.notifyUnconfirmed = command }
            return result
        } catch {
            adminState.notifyUnconfirmed = command
            return .unknown(message: nil)
        }
    }

    func notifyStatus(clubID: String, activityID: String?, campaignID: String) async -> CheinLoad<L08NotifyCampaign> {
        guard let session else { return .failed(message: "club.gov.unavailable") }
        guard let club = Self.positive(clubID), let campaign = Self.positive(campaignID) else { return .failed(message: "club.gov.invalid") }
        let scope = ClubGovernanceScope(clubID: club, activityID: Self.positive(activityID), campaignID: campaign)
        do {
            let snapshot: ClubGovernanceSnapshot = try await session.clubGovernanceAccess.read(.notificationStatus, scope: scope, options: [:])
            guard snapshot.value["id"].int == campaign, let row = Self.campaign(snapshot.value) else { return .failed(message: "club.gov.malformed") }
            return .loaded(row)
        } catch {
            return .failed(message: Self.governanceFailure(error))
        }
    }

    func notifyRetry(clubID: String, activityID: String?, campaignID: String) async -> L08NotifySendResult {
        guard let session else { return .notSent(message: nil) }
        guard session.account != nil else { return .signedOut }
        guard let club = Self.positive(clubID), let campaign = Self.positive(campaignID) else { return .notSent(message: nil) }
        let scope = ClubGovernanceScope(clubID: club, activityID: Self.positive(activityID), campaignID: campaign)
        let draft = ClubGovernanceFormDraft(operation: .retryNotification, scope: scope)
        let command: ClubGovernanceCommand
        do {
            command = try draft.command()
        } catch {
            return .notSent(message: nil)
        }
        let coordinator = session.clubGovernanceCoordinator
        guard coordinator.canDispatch(command) else { return .notSent(message: nil) }
        var dispatched = false
        do {
            let review: ClubGovernanceReview = try await coordinator.prepare(command)
            dispatched = true
            let receipt: ClubGovernanceValue = try await coordinator.confirm(review)
            if let row = Self.campaign(receipt) { return .sent(row) }
            return .sentUnread
        } catch let failure as ClubGovernanceFailure {
            return Self.sendFailure(failure, dispatched: false)
        } catch {
            return dispatched ? .unknown(message: nil) : .notSent(message: nil)
        }
    }

    func notifyCheckSend(clubID: String, activityID: String?, audience: String, title: String, content: String) async -> L08NotifyCheck {
        guard let session, session.account != nil, let club = Self.positive(clubID) else { return .noResult }
        let activity: Int? = Self.positive(activityID)
        // The notice this page sent, with its requestId; after a restart the form's text (another requestId).
        let kept: ClubGovernanceCommand? = adminState.notifyUnconfirmed.flatMap { (command: ClubGovernanceCommand) -> ClubGovernanceCommand? in
            command.scope.clubID == club && command.scope.activityID == activity ? command : nil
        }
        guard let command = kept ?? notifyCommand(club: club, activity: activity, audience: audience, title: title, content: content) else {
            return .noResult
        }
        // The lock goes by club and event: the coordinator sends its stored notice, not this form's text.
        let coordinator = session.clubGovernanceCoordinator
        let settlement: ClubGovernanceSettlement = await coordinator.settleUnconfirmed(command)
        if case .applied = settlement { adminState.notifyUnconfirmed = nil }
        return Self.notifyCheck(settlement, receipt: coordinator.settledReceipt,
                                formMatches: Self.notifyFormMatches(command, audience: audience, title: title, content: content))
    }

    /// The form still holds the notice that was sent: same audience, title and text.
    static func notifyFormMatches(_ command: ClubGovernanceCommand, audience: String, title: String, content: String) -> Bool {
        command.fields["audienceType"]?.string == audience
            && command.fields["title"]?.string == title.trimmingCharacters(in: .whitespacesAndNewlines)
            && command.fields["content"]?.string == content.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// A preview that can't open: the lock of an unconfirmed notice (after leaving the page or a restart) is 未确认.
    static func previewFailure(_ failure: ClubGovernanceFailure) -> L08NotifyPreview {
        if failure == .signedOut { return .signedOut }
        if failure == .outcomeLocked { return .unconfirmed }
        return .failed(message: failure.message)
    }

    /// 查看结果's answer: this form's notice (same requestId) is painted; an earlier one is only named.
    /// `formMatches` false: the form was edited since, so the notice sent is an earlier one for this page.
    static func notifyCheck(_ settlement: ClubGovernanceSettlement, receipt: ClubGovernanceValue?, formMatches: Bool = true) -> L08NotifyCheck {
        guard case .applied(let own) = settlement else { return .noResult }
        guard own, formMatches else { return .earlierSent }
        if let receipt, let campaign = campaign(receipt) { return .sent(.sent(campaign)) }
        return .sent(.sentUnread)
    }

    func notifyCheckRetry(clubID: String, activityID: String?, campaignID: String) async -> Bool {
        guard let session, let club = Self.positive(clubID), let campaign = Self.positive(campaignID) else { return false }
        let scope = ClubGovernanceScope(clubID: club, activityID: Self.positive(activityID), campaignID: campaign)
        guard let command: ClubGovernanceCommand = try? ClubGovernanceFormDraft(operation: .retryNotification, scope: scope).command() else { return false }
        let settlement: ClubGovernanceSettlement = await session.clubGovernanceCoordinator.settleUnconfirmed(command)
        return settlement != .unknown
    }

    // MARK: club-badges

    /// The current flow for `club`, or nil when the app's badge approval gate is closed for it.
    private func badgeFlow(_ club: Int) -> ClubBadgeManagementFlow? {
        guard let session, let host: ClubBadgeHost = session.clubBadgeHost(clubID: club) else {
            adminState.badgeFlows[club]?.invalidate()
            adminState.badgeFlows.removeValue(forKey: club)
            adminState.badgeHostIDs.removeValue(forKey: club)
            return nil
        }
        if let flow = adminState.badgeFlows[club], adminState.badgeHostIDs[club] == host.id, flow.isCurrent { return flow }
        adminState.badgeFlows[club]?.invalidate()
        guard let flow = host.make() else {
            adminState.badgeFlows.removeValue(forKey: club)
            adminState.badgeHostIDs.removeValue(forKey: club)
            return nil
        }
        adminState.badgeFlows[club] = flow
        adminState.badgeHostIDs[club] = host.id
        return flow
    }

    private static func board(_ flow: ClubBadgeManagementFlow) -> L08LiveBadgeBoard {
        let rows: [L08LiveBadge] = flow.badges.map { (badge: ClubBadgeRecord) -> L08LiveBadge in
            L08LiveBadge(id: badge.badgeCode, name: badge.displayName,
                         detail: badge.badgeDesc?.trimmingCharacters(in: .whitespacesAndNewlines) ?? "")
        }
        var notes: [String] = []
        if let refresh = flow.refreshError { notes.append(refresh) }
        if !flow.unresolved.isEmpty { notes.append(flow.operationMessage ?? ClubBadgeManagementFailure.pending.message) }
        return L08LiveBadgeBoard(clubID: String(flow.clubID), owner: flow.isOwner, canManage: flow.canGrant, badges: rows,
                                 notice: notes.isEmpty ? nil : notes.joined(separator: "\n"))
    }

    private static func badgeResult(_ flow: ClubBadgeManagementFlow) -> L08BadgeWriteResult {
        switch flow.resultPresentation {
        case .confirmed(let receipt):
            return .done(message: receipt.message)
        case .needsReview:
            return .needsReview(message: flow.operationMessage)
        case .notSent:
            return .notSent(message: flow.operationMessage)
        case .storageUnavailable:
            return .notSent(message: ClubBadgeManagementFailure.persistence.message)
        case .unknown:
            return .unknown(message: flow.operationMessage ?? ClubBadgeManagementFailure.unknown.message)
        case .none, .historical:
            if let message = flow.operationMessage { return .needsReview(message: message) }
            return .unknown(message: nil)
        }
    }

    /// The app's badge approval gate for this club (the same gate `clubBadges` reads).
    func badgesOpen(clubID: String) -> Bool {
        guard let session, let club = Self.positive(clubID) else { return false }
        return session.clubBadgeHost(clubID: club) != nil
    }

    func clubBadges(clubID: String) async -> CheinLoad<L08LiveBadgeBoard> {
        guard let session else { return .failed(message: L08LiveFail.unavailable) }
        guard session.account != nil else { return .failed(message: L08LiveFail.signedOut) }
        guard let club = Self.positive(clubID) else { return .failed(message: L08LiveFail.gone) }
        guard let flow = badgeFlow(club) else { return .failed(message: L08LiveFail.unavailable) }
        await flow.refresh()
        switch flow.screenState {
        case .notAvailable:
            return .failed(message: L08LiveFail.unavailable)
        case .error:
            return .failed(message: flow.error ?? "club.read.failed")
        case .loading:
            return .loading
        case .empty, .ready:
            return .loaded(Self.board(flow))
        }
    }

    func createBadge(clubID: String, name: String, about: String) async -> L08BadgeWriteResult {
        guard let session else { return .notSent(message: nil) }
        guard session.account != nil else { return .signedOut }
        guard let club = Self.positive(clubID), let flow = adminState.badgeFlows[club], flow.isCurrent else { return .notSent(message: nil) }
        guard flow.canCreate else { return .notSent(message: flow.operationMessage) }
        var draft = ClubBadgeCreateDraft()
        draft.name = name
        draft.description = about
        if let problem = draft.validation { return .notSent(message: problem) }
        await flow.create(draft)
        return Self.badgeResult(flow)
    }

    func badgeMembers(clubID: String, badgeID: String) async -> CheinLoad<[L08LiveBadgeMember]> {
        guard let club = Self.positive(clubID), let flow = adminState.badgeFlows[club], flow.isCurrent else {
            return .failed(message: L08LiveFail.unavailable)
        }
        guard flow.canGrant, let badge = flow.badges.first(where: { (row: ClubBadgeRecord) -> Bool in row.badgeCode == badgeID }) else {
            return .failed(message: L08LiveFail.forbidden)
        }
        await flow.openGrant(badge)
        switch flow.memberPickerState {
        case .error, .closed:
            return .failed(message: flow.memberError ?? flow.operationMessage ?? "club.read.failed")
        case .loading:
            return .loading
        case .empty:
            return .empty
        case .ready:
            let rows: [L08LiveBadgeMember] = flow.members.map { (member: ClubMember) -> L08LiveBadgeMember in
                L08LiveBadgeMember(id: String(member.memberId), name: member.trimmedNickname ?? cheinLiveText("chein.live.member.fallbackName \(member.memberId)"),
                                   avatarURL: member.avatar ?? "", owner: member.isOwner)
            }
            return .loaded(rows)
        }
    }

    func grantBadge(clubID: String, badgeID: String, memberID: String) async -> L08BadgeWriteResult {
        guard let session else { return .notSent(message: nil) }
        guard session.account != nil else { return .signedOut }
        guard let club = Self.positive(clubID), let member = Self.positive(memberID),
              let flow = adminState.badgeFlows[club], flow.isCurrent else { return .notSent(message: nil) }
        guard flow.selectedBadgeName != nil,
              flow.badges.contains(where: { (row: ClubBadgeRecord) -> Bool in row.badgeCode == badgeID }),
              let target = flow.members.first(where: { (row: ClubMember) -> Bool in row.memberId == member }) else {
            return .needsReview(message: nil)
        }
        flow.selectMember(target)
        // The page already asked "颁给 X？"; the flow binds that exact badge + member and re-checks ownership,
        // the badge list and the roster before the journalled original request.
        guard let review = flow.review, review.member.memberId == member, review.badge.badgeCode == badgeID else {
            return .needsReview(message: flow.operationMessage)
        }
        await flow.confirmGrant(review)
        return Self.badgeResult(flow)
    }
}

struct L08AdminLiveError: Error {
    let message: String
}
