import Foundation
import CheinRoute
import L08Clubs

/// Live data for the clubs lane (club-apply, club-create, club-enroll). Built from the same Core services
/// the retired screens used:
/// - club-apply: `ClubGovernanceSessionAccess.read(.hostStatus)` (`api/publisher/identity/status`) and the
///   `hostApply` command (`api/club/become-leader`) through `ClubGovernanceCoordinator.prepare/confirm`
///   (was `ClubGovernanceReadView(operation: .hostStatus)` + `ClubGovernanceCommandForm`).
/// - club-create: `ClubOperationsSessionAccess.snapshot(.create)`, `checkClubName` and `.create` through
///   `ClubOperationsCoordinator.prepare/confirm` (was `ClubOperationsWorkspaceView(target: .create)`).
/// - club-enroll: `club/access/me` permission, `api/club/topics`, `api/club/topic-registrations`
///   decoded by `ClubEnrollmentTeam` / `ClubEnrollmentRoster` (was `ClubEnrollmentView` + `ClubEnrollmentReader`).
@MainActor
final class L08ClubsLive: L08ClubsData {
    private weak var session: AppSession?
    /// Owner of this lane's create reviews in the retained operations coordinator.
    private let ownerID = UUID()
    private static let rosterPermission = "club:member:list:read"

    init(session: AppSession) {
        self.session = session
    }

    var isSignedIn: Bool { session?.account != nil }

    // MARK: club-apply

    func hostStatus() async -> CheinLoad<L08HostStatus> {
        guard let session else { return .failed(message: "club.gov.unavailable") }
        guard session.account != nil else { return .loaded(L08HostStatus(role: .signedOut)) }
        let access = session.clubGovernanceAccess
        guard access.isConfigured else { return .failed(message: "club.gov.unavailable") }
        do {
            let snapshot = try await access.read(.hostStatus, scope: ClubGovernanceScope(), options: [:])
            guard snapshot.operation == .hostStatus else { return .failed(message: "club.gov.unknownValue") }
            let value = snapshot.value
            let allowance = ClubHostApplyCount.parse(value["allowance"]).literal
            guard case .bool(let registered) = value["registered"] else { return .failed(message: "club.gov.unknownValue") }
            guard registered else { return .empty }
            switch value["accountRole"].string {
            case "player"?:
                return .loaded(L08HostStatus(role: .player, allowance: allowance))
            case "merchant"?:
                return .loaded(L08HostStatus(role: .merchant, allowance: allowance))
            case "club"?:
                return .loaded(L08HostStatus(role: .host, allowance: allowance))
            default:
                return .failed(message: "club.gov.unknownValue")
            }
        } catch let failure as ClubGovernanceFailure {
            if failure == .signedOut { return .loaded(L08HostStatus(role: .signedOut)) }
            return .failed(message: failure.message ?? failure.localizationKey)
        } catch {
            return .failed(message: "club.gov.unknown")
        }
    }

    func applyHost(_ application: L08HostApplication) async -> L08HostApplyResult {
        guard let session else { return .notSent(message: nil) }
        guard session.account != nil else { return .signedOut }
        var draft = ClubGovernanceFormDraft(operation: .hostApply, scope: ClubGovernanceScope())
        draft.text["leaderName"] = application.leaderName
        draft.text["phone"] = application.phone
        draft.text["identity"] = application.identity
        draft.text["coFounders"] = application.coFounders
        draft.text["experience"] = application.experience
        draft.text["maxEventSize"] = application.maxEventSize
        draft.text["avgEventSize"] = application.avgEventSize
        // The native page has no credential upload yet; the old screen also sends "" without photos.
        draft.text["certImages"] = ""
        for key in ClubHostApplyPort.capabilityKeys {
            draft.flags[key] = application.capabilities.contains(key)
        }
        draft.flags["hasGuideCert"] = application.hasGuideCert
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
            let review = try await coordinator.prepare(command)
            dispatched = true
            let value = try await coordinator.confirm(review)
            return .accepted(allowance: ClubHostApplyCount.parse(value["allowance"]).literal)
        } catch let failure as ClubGovernanceFailure {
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
                return .notSent(message: failure.message)
            }
        } catch {
            return dispatched ? .unknown(message: nil) : .notSent(message: nil)
        }
    }

    // MARK: club-create

    func createEligibility() async -> CheinLoad<L08CreateEligibility> {
        guard let session else { return .failed(message: "club.ops.readFailed") }
        let access = session.clubOperationsAccess
        guard session.account != nil, access.identity != nil else { return .loaded(.signedOut) }
        guard access.isConfigured else { return .loaded(.closed) }
        do {
            let snapshot = try await access.snapshot(target: .create)
            guard snapshot.target == .create else { return .failed(message: "club.ops.readFailed") }
            if snapshot.accountRole.isEmpty { return .failed(message: "club.ops.create.unknownCount") }
            if snapshot.accountRole != "club" { return .loaded(.notHost) }
            let ids = snapshot.ownedClubIDs
            guard ids.allSatisfy({ $0 > 0 }), Set(ids).count == ids.count else { return .failed(message: "club.ops.create.unknownCount") }
            if ids.count >= 2 { return .loaded(.limit) }
            guard snapshot.canCreate else { return .loaded(.notHost) }
            guard ClubCreationGate(access: access).isCreationAllowed else { return .loaded(.closed) }
            return .loaded(.allowed(ownedCount: ids.count))
        } catch let block as ClubOperationsBlock {
            if block == .signedOut { return .loaded(.signedOut) }
            return .failed(message: "club.ops.readFailed")
        } catch {
            return .failed(message: "club.ops.readFailed")
        }
    }

    func checkClubName(_ name: String) async -> L08NameCheck {
        guard let session, ClubNameCheck.shouldQuery(name) else { return .unchecked }
        switch await session.clubOperationsAccess.checkClubName(name) {
        case .available:
            return .available
        case .taken(let message):
            let text = message.trimmingCharacters(in: .whitespacesAndNewlines)
            return .taken(message: text.isEmpty ? ClubNameCheck.takenFallback : text)
        case .unchecked:
            return .unchecked
        }
    }

    func createClub(_ form: L08ClubDraft) async -> L08CreateResult {
        guard let session else { return .notSent(message: nil) }
        let coordinator = session.clubOperationsCoordinator
        guard session.account != nil, let identity = coordinator.identity else { return .signedOut }
        var draft = ClubOperationsDraft()
        draft.name = form.name
        draft.city = form.city
        draft.description = form.about
        draft.keywords = form.keywords
        draft.style = form.style
        draft.clubType = form.clubType
        draft.activityPrefs = form.prefs
        let review: ClubOperationsReview
        do {
            review = try await coordinator.prepare(.create(draft), target: .create, expectedIdentity: identity, ownerID: ownerID)
        } catch let block as ClubOperationsBlock {
            switch block {
            case .signedOut:
                return .signedOut
            case .pending:
                return .unknown(message: nil)
            default:
                return .notSent(message: nil)
            }
        } catch {
            return .notSent(message: nil)
        }
        await coordinator.confirm(review)
        switch coordinator.state(target: .create) {
        case .acknowledged(let receipt):
            let clubID = receipt.clubID.map { String($0) }
            if receipt.pendingReview == true { return .pendingReview(clubID: clubID) }
            return .created(clubID: clubID)
        case .rejected(let failure):
            if failure.isUnauthorized { return .signedOut }
            if let message = failure.message, message.contains("名称") || message == ClubNameCheck.takenFallback {
                return .nameTaken(message: message)
            }
            return .rejected(message: failure.message)
        case .notSent:
            return .notSent(message: nil)
        case .outcomeUnknown:
            return .unknown(message: nil)
        default:
            return .unknown(message: nil)
        }
    }

    // MARK: club-enroll

    func enrollBoard(clubID: String?) async -> CheinLoad<L08EnrollBoard> {
        guard let session else { return .failed(message: "club.gov.unavailable") }
        let access = session.clubGovernanceAccess
        guard session.account != nil, access.identity?.isSignedIn == true else { return .failed(message: "club.gov.signedOut") }
        guard access.isConfigured else { return .failed(message: "club.gov.unavailable") }
        var target: Int? = clubID.flatMap { Int($0) }.flatMap { $0 > 0 ? $0 : nil }
        var name: String?
        do {
            // CLB-enroll-08: no clubId → the first owned club. The owned list also names the club in the header.
            let owned = try await session.clubOwned()
            if target == nil {
                guard let first = owned.first else { return .empty }
                target = first.id
            }
            name = owned.first(where: { $0.id == target })?.name
        } catch {
            if target == nil { return .failed(message: "club.enroll.ownedFailed") }
        }
        guard let club = target else { return .empty }
        let scope = ClubGovernanceScope(clubID: club)
        let denied = L08EnrollBoard(clubID: String(club), clubName: name, permitted: false, teams: [])
        do {
            let permission = try await access.read(.access, scope: scope, options: [:])
            guard permission.operation == .access, permission.scope == scope else { return .failed(message: "club.gov.changed") }
            guard permission.permissions?.allows(Self.rosterPermission, scope: scope) == true else { return .loaded(denied) }
            let snapshot = try await access.read(.topics, scope: scope, options: [:])
            guard snapshot.operation == .topics, snapshot.scope == scope else { return .failed(message: "club.gov.changed") }
            guard snapshot.permissions?.allows(Self.rosterPermission, scope: scope) == true else { return .loaded(denied) }
            let teams = try ClubEnrollmentTeam.list(snapshot.value, clubID: club)
            let rows: [L08EnrollTeamRow] = teams.map { team in
                L08EnrollTeamRow(id: String(team.id), name: team.name ?? "—", date: team.date ?? "",
                                 signups: team.signupCount, imageURL: team.image ?? "")
            }
            return .loaded(L08EnrollBoard(clubID: String(club), clubName: name, permitted: true, teams: rows))
        } catch let failure as ClubGovernanceFailure {
            if ClubEnrollmentReader.failureTitle(for: failure) != nil { return .loaded(denied) }
            return .failed(message: failure.message ?? failure.localizationKey)
        } catch {
            return .failed(message: "club.gov.unknown")
        }
    }

    func enrollRoster(clubID: String, teamID: String) async -> CheinLoad<L08EnrollRoster> {
        guard let session else { return .failed(message: "club.gov.unavailable") }
        guard let club = Int(clubID), club > 0, let topic = Int(teamID), topic > 0 else { return .failed(message: "club.gov.invalid") }
        let access = session.clubGovernanceAccess
        let scope = ClubGovernanceScope(clubID: club, topicID: topic)
        do {
            let snapshot = try await access.read(.registrations, scope: scope, options: [:])
            guard snapshot.operation == .registrations, snapshot.scope == scope else { return .failed(message: "club.gov.changed") }
            guard snapshot.permissions?.allows(Self.rosterPermission, scope: scope) == true else {
                return .failed(message: ClubEnrollmentReader.permissionDeniedTitle)
            }
            let roster = try ClubEnrollmentRoster(value: snapshot.value, scope: scope)
            let money: [L08EnrollMoneyRow] = roster.sessionMoney.map { row in
                L08EnrollMoneyRow(id: String(row.id), label: row.label, received: row.paidText,
                                  refunded: row.refundedText, net: row.netText, cancelled: row.cancelled)
            }
            let tickets: [L08EnrollTicketRow] = roster.tickets.map { ticket in
                let people: [L08EnrollRegistrant] = ticket.registrants.map { person in
                    L08EnrollRegistrant(id: String(person.id), nickname: person.nickname ?? "—",
                                        avatarURL: person.avatar ?? "", redeemed: person.checkin == .done)
                }
                return L08EnrollTicketRow(id: String(ticket.id), name: ticket.name ?? "—", signups: ticket.signups,
                                          capacity: ticket.capacity, registrants: people)
            }
            return .loaded(L08EnrollRoster(paidCount: roster.paidCount, refundableCount: roster.refundableCount,
                                           deadline: roster.deadline, money: money, tickets: tickets))
        } catch let failure as ClubGovernanceFailure {
            return .failed(message: failure.message ?? failure.localizationKey)
        } catch {
            return .failed(message: "club.gov.unknown")
        }
    }
}

@MainActor
enum L08ClubsLiveRegistration {
    static func register(_ session: AppSession) {
        CheinData.register(L08ClubsData.self, L08ClubsLive(session: session))
    }
}
