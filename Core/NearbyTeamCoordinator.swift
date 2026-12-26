import Foundation

public struct NearbyTeamReview: Identifiable, Equatable {
    public let id: UUID
    public let action: NearbyTeamAction
    public let session: NearbyTeamSession
    public let revision: UInt64
    public let team: NearbyTeam?
    public let applicant: NearbyApplicant?
    public let application: NearbyMyApplication?
    public var note: String?
    public init(id: UUID, action: NearbyTeamAction, session: NearbyTeamSession, revision: UInt64,
                team: NearbyTeam?, applicant: NearbyApplicant?, application: NearbyMyApplication?, note: String? = nil) {
        self.id = id; self.action = action; self.session = session; self.revision = revision
        self.team = team; self.applicant = applicant; self.application = application; self.note = note
    }
}
@MainActor public final class NearbyTeamCoordinator {
    public private(set) var teams: [NearbyTeam] = []
    public private(set) var myApplications: [NearbyMyApplication] = []
    /// A completed current-binding read, not a backend membership or write grant.
    public private(set) var hasLoadedMine = false
    public private(set) var applicants: [NearbyApplicant] = []
    public private(set) var applicantsTeamID: NearbyTeamID?
    public private(set) var review: NearbyTeamReview?
    public private(set) var busy = false
    public private(set) var messageKey: String?
    public private(set) var serverMessage = ""
    public private(set) var errorCode = ""
    public private(set) var revision: UInt64 = 0
    public private(set) var context: NearbyQueryContext?
    public private(set) var refreshRequired = false
    public private(set) var session: NearbyTeamSession?
    private let service: NearbyTeamService
    private var generation: UInt64 = 0
    private var bindingGeneration: UInt64 = 0
    // The read contract has no application ID/version. This is a local, session-scoped
    // withdrawal barrier, not a server terminal state or a cross-instance receipt.
    private var withdrawnApplications: Set<NearbyTeamID> = []
    private var active = true
    private let locks: NearbyTeamLockStore
    private var settledActions: Set<NearbyTeamActionKey> = []
    private let clock: () -> Date
    public init(service: NearbyTeamService, session: NearbyTeamSession? = nil, locks: NearbyTeamLockStore? = nil,
                clock: @escaping () -> Date = Date.init) {
        self.service = service; self.session = session; self.locks = locks ?? NearbyTeamLockStore(defaults: .standard); self.clock = clock
    }
    public var synthetic: Bool { service.synthetic }
    public var canSubmit: Bool { service.canSubmit }
    public var configured: Bool { service.configured }
    public var authenticated: Bool { session?.valid == true }
    public var uncertain: Bool { session.map { locks.contains(accountKey($0)) } ?? false }
    public var locked: Bool { busy || uncertain || refreshRequired || !active }
    public func bind(_ session: NearbyTeamSession?) {
        guard self.session != session else { return }; generation &+= 1; bindingGeneration &+= 1; revision &+= 1; self.session = session
        withdrawnApplications = []
        hasLoadedMine = false
        teams = []; myApplications = []; applicants = []; applicantsTeamID = nil; context = nil; review = nil; busy = false; active = true; refreshRequired = false; messageKey = nil; serverMessage = ""; errorCode = ""; settledActions = []
    }
    public func leave() { generation &+= 1; active = false; review = nil; busy = false }
    public func resume() { active = true }
    public func cancelReview() { review = nil }
    private func accountKey(_ session: NearbyTeamSession) -> String { "\(session.region):\(session.namespace):\(session.accountID)" }
    private func valid(_ captured: NearbyTeamSession, _ generation: UInt64) -> Bool { active && session == captured && self.generation == generation }
    private func begin() -> (NearbyTeamSession, UInt64)? {
        guard !busy, active, let session, session.valid else { messageKey = "nearby.signIn"; return nil }
        busy = true; review = nil; messageKey = nil; serverMessage = ""; errorCode = ""; return (session, generation)
    }
    /// A write without an answer locks the account's team actions. A server read that began after it ends the lock: at once
    /// when it shows the write's effect, otherwise once the request can no longer be under way.
    private struct LockRead { let write: NearbyTeamPendingWrite; let began: Date }
    private static let requestWindow: TimeInterval = 120
    private func lockRead(_ session: NearbyTeamSession) -> LockRead? {
        locks.pending(accountKey(session)).map { LockRead(write: $0, began: clock()) }
    }
    private func settleLock(_ read: LockRead?, session: NearbyTeamSession, shows effect: (NearbyTeamPendingWrite) -> Bool) {
        // The same write as when the read began: a read older than the write proves nothing.
        guard let read, locks.pending(accountKey(session)) == read.write else { return }
        let age = read.began.timeIntervalSince(read.write.sentAt)
        let shown = effect(read.write)
        guard !(0..<Self.requestWindow).contains(age) || shown else { return }
        locks.remove(accountKey(session))
        // A read that shows the write is as good as its answer: the opposite action is open again.
        guard shown else { return }
        switch read.write.operation {
        case "apply": settledActions.remove(.init(.withdraw(read.write.team)))
        case "withdraw": settledActions.remove(.init(.apply(read.write.team)))
        default: break
        }
    }
    public func loadNearby(_ context: NearbyQueryContext) async {
        guard !Task.isCancelled else { return }
        guard context.valid else { messageKey = "nearby.context.invalid"; return }
        guard let (session, generation) = begin() else { return }
        defer { if valid(session, generation) { busy = false } }
        let lock = lockRead(session)
        do {
            let rows = try await service.nearby(context, session: session); guard valid(session, generation) else { return }
            guard Set(rows.map(\.id)).count == rows.count else { throw NearbyTeamFailure.contract }
            if rows.contains(where: { withdrawnApplications.contains($0.id) && $0.viewerStatus == .pending }) { messageKey = "nearby.stale" }
            teams = rows.map(applyingWithdrawalBarrier); self.context = context; revision &+= 1
            applicants = []; applicantsTeamID = nil; refreshRequired = false
            settleLock(lock, session: session) { write in
                guard let status = rows.first(where: { $0.id == write.team })?.viewerStatus, status != .unknown else { return false }
                switch write.operation {
                case "apply": return status != NearbyViewerStatus.none && !withdrawnApplications.contains(write.team)
                case "withdraw": return status != .pending
                default: return false
                }
            }
        } catch { if !Task.isCancelled, !(error is CancellationError), valid(session, generation) { failure(error) } }
    }
    public func loadMine() async {
        guard !Task.isCancelled else { return }
        guard let (session, generation) = begin() else { return }
        hasLoadedMine = false
        defer { if valid(session, generation) { busy = false } }
        let lock = lockRead(session)
        do {
            let rows = try await service.myApplications(session: session); guard valid(session, generation) else { return }
            var seen: Set<NearbyTeamID> = []
            if rows.contains(where: { withdrawnApplications.contains($0.id) && $0.status == .pending }) { messageKey = "nearby.stale" }
            myApplications = rows.filter { !(withdrawnApplications.contains($0.id) && $0.status == .pending) && [.pending, .rejected].contains($0.status) && seen.insert($0.id).inserted }; hasLoadedMine = true; revision &+= 1
            // This list says nothing about a decision on somebody else's application.
            if lock?.write.operation != "handle" {
                settleLock(lock, session: session) { write in
                    let pending = rows.contains { $0.id == write.team && $0.status == .pending }
                    switch write.operation {
                    case "apply": return pending && !withdrawnApplications.contains(write.team)
                    case "withdraw": return !pending
                    default: return false
                    }
                }
            }
        } catch { if !Task.isCancelled, !(error is CancellationError), valid(session, generation) { failure(error) } }
    }
    public func loadApplicants(teamID: NearbyTeamID) async {
        guard !Task.isCancelled else { return }
        guard teams.first(where: { $0.id == teamID })?.viewerStatus == .leader else { messageKey = "nearby.role"; return }
        guard let (session, generation) = begin() else { return }
        defer { if valid(session, generation) { busy = false } }
        let lock = lockRead(session)
        do {
            let rows = try await service.applications(teamID, session: session); guard valid(session, generation) else { return }
            guard Set(rows.map(\.id)).count == rows.count else { throw NearbyTeamFailure.contract }
            applicants = rows; applicantsTeamID = teamID; revision &+= 1
            settleLock(lock, session: session) { _ in false }
        } catch { if !Task.isCancelled, !(error is CancellationError), valid(session, generation) { applicants = []; applicantsTeamID = nil; failure(error) } }
    }
    /// RTEAMS-3c (MP subpackageRoam/my-teams/index.js:139-155 `_loadPending`): one quiet `POST /api/team/applications {teamId}`
    /// per recruiting team the viewer leads. Does not touch `busy`, `applicants` or `messageKey`; any failure is `.unread`.
    public func leaderApplicantFact(team: OwnedTeam) async -> NearbyLeaderApplicantFact? {
        guard let session, session.valid, NearbyLeaderApplicantFact.asks(team: team, viewerAccountID: session.accountID) else { return nil }
        let rows = try? await service.applications(NearbyTeamID(team.id), session: session)
        guard self.session == session else { return nil }
        return NearbyLeaderApplicantFact.interpret(rows)
    }
    /// The view already posted `api/team/command`. This only retires the review row.
    public func adoptContractHandle(_ snapshot: NearbyTeamReview, sent: Bool) {
        guard review == snapshot, case .handle(_, let id, let approved) = snapshot.action else { return }
        review = nil
        if sent {
            applicants.removeAll { $0.id == id }
            refreshRequired = approved
            settledActions.insert(.init(snapshot.action))
            messageKey = "nearby.acknowledged"
        } else {
            messageKey = "nearby.actionFailed"
        }
        revision &+= 1
    }
    public func allowed(_ action: NearbyTeamAction, now: Date = Date()) -> Bool {
        guard authenticated, !locked, !settledActions.contains(.init(action)) else { return false }
        let team = teams.first { $0.id == action.teamID }
        switch action {
        case .apply: return team?.viewerStatus == NearbyViewerStatus.none && team?.viewerHasTicket == true
        case .withdraw:
            if let team { return team.viewerStatus == .pending }; return myApplications.contains { $0.id == action.teamID && $0.status == .pending }
        case .handle(_, let applicant, _):
            guard team?.viewerStatus == .leader, applicantsTeamID == action.teamID, let row = applicants.first(where: { $0.id == applicant }) else { return false }
            // Expired displayed data cannot authorize a decision. Missing expiry is not invented.
            if let expiry = row.applyExpireTime?.date() { return expiry > now }; return true
        }
    }
    public func prepare(_ action: NearbyTeamAction, note: String? = nil, now: Date = Date()) {
        guard allowed(action, now: now), let session else { messageKey = "nearby.actionUnavailable"; return }
        let applicant: NearbyApplicant?
        if case .handle(_, let id, _) = action { applicant = applicants.first { $0.id == id } } else { applicant = nil }
        review = .init(id: UUID(), action: action, session: session, revision: revision, team: teams.first { $0.id == action.teamID }, applicant: applicant, application: myApplications.first { $0.id == action.teamID }, note: note)
    }
    public func confirm(_ snapshot: NearbyTeamReview, now: Date = Date(), note: String? = nil) async {
        var snapshot = snapshot
        if let note, review == snapshot {
            snapshot.note = note
            review?.note = note
        }
        guard review == snapshot, snapshot.session == session, snapshot.revision == revision, allowed(snapshot.action, now: now) else { review = nil; messageKey = "nearby.stale"; return }
        guard canSubmit else { messageKey = "nearby.dormant"; review = nil; return }
        let capturedGeneration = generation; let capturedSession = snapshot.session
        let capturedBindingGeneration = bindingGeneration
        review = nil; busy = true
        // Register before suspension, preserving an account-scoped lock across logout/navigation.
        let write = NearbyTeamPendingWrite(operation: snapshot.action.operation, team: snapshot.action.teamID, sentAt: clock())
        guard locks.insert(accountKey(capturedSession), write) else { busy = false; messageKey = "nearby.unknown"; return }
        let outcome = await service.submit(snapshot.action, session: capturedSession, review: snapshot)
        switch outcome { case .unknown: break; default: locks.remove(accountKey(capturedSession)) }
        // Navigation retires presentation work, not a known withdrawal receipt. A late
        // acknowledgment may update this same binding's barrier without clearing a newer
        // read's busy state. Logout/rebinding must never import it into another lifetime.
        if session == capturedSession, bindingGeneration == capturedBindingGeneration {
            switch outcome {
            case .simulated, .acknowledged:
                recordApplicationReceipt(snapshot.action)
            default: break
            }
        }
        guard valid(capturedSession, capturedGeneration) else { return }
        busy = false; revision &+= 1
        switch outcome {
        case .notSent: messageKey = "nearby.dormant"
        case .unknown: messageKey = "nearby.unknown"
        case .rejected(let code, let message):
            errorCode = code; serverMessage = message; messageKey = NearbyErrorEffect.messageKey(operation: snapshot.action.operation, errorCode: code)
            let effect = NearbyErrorEffect.resolve(operation: snapshot.action.operation, errorCode: code)
            if effect.dropTeam { teams.removeAll { $0.id == snapshot.action.teamID } }
            else if let index = teams.firstIndex(where: { $0.id == snapshot.action.teamID }) {
                teams[index].patch(status: effect.status, ticket: effect.ticket)
                teams[index] = applyingWithdrawalBarrier(teams[index])
            }
            if effect.dropApplicant, case .handle(_, let id, _) = snapshot.action { applicants.removeAll { $0.id == id } }
            refreshRequired = effect.refresh
        case .simulated(let expiry), .acknowledged(let expiry):
            settledActions.insert(.init(snapshot.action))
            if case .acknowledged = outcome { messageKey = "nearby.acknowledged" } else { messageKey = "nearby.simulated" }
            switch snapshot.action {
            case .apply(let id):
                if let index = teams.firstIndex(where: { $0.id == id }) { teams[index].patch(status: .pending, expiry: expiry, replaceExpiry: true) }
            case .withdraw: break // Recorded above, including late same-binding receipts.
            case .handle(_, let id, let approved): applicants.removeAll { $0.id == id }; refreshRequired = approved
            }
        }
        // No speculative count/member increment. Source requires a server refresh after approval/full.
        if refreshRequired, let context {
            let savedKey = messageKey, savedCode = errorCode, savedMessage = serverMessage
            await loadNearby(context)
            if valid(capturedSession, capturedGeneration), !savedCode.isEmpty { messageKey = savedKey; errorCode = savedCode; serverMessage = savedMessage }
        }
    }
    private func applyingWithdrawalBarrier(_ row: NearbyTeam) -> NearbyTeam {
        guard withdrawnApplications.contains(row.id), row.viewerStatus == .pending else { return row }
        var row = row
        // An unversioned PENDING row cannot distinguish the withdrawn application from
        // a new external one. Require verification instead of inventing a server NONE.
        // Non-pending reads remain authoritative; this is not a membership-retirement fence.
        row.patch(status: .unknown, replaceExpiry: true)
        return row
    }
    private func recordApplicationReceipt(_ action: NearbyTeamAction) {
        switch action {
        case .withdraw(let id):
            withdrawnApplications.insert(id)
            settledActions.remove(.init(.apply(id))) // That application is over: the player may apply again.
            if let index = teams.firstIndex(where: { $0.id == id }), teams[index].viewerStatus == .pending {
                teams[index].patch(status: NearbyViewerStatus.none, replaceExpiry: true)
            }
            myApplications.removeAll { $0.id == id && $0.status == .pending }
        case .apply(let id):
            // Only an explicit successful new apply supersedes this local barrier.
            // Read payloads (including a different expiry) cannot prove a new lifecycle.
            // A late apply only removes the local barrier. Its old presentation must
            // never overwrite a newer JOINED/LEADER (or other non-pending) source read.
            withdrawnApplications.remove(id)
            settledActions.remove(.init(.withdraw(id))) // A new application can be withdrawn in its turn.
        case .handle: return
        }
        settledActions.insert(.init(action))
        revision &+= 1
        if review?.action.teamID == action.teamID { review = nil }
    }
    private func failure(_ error: Error) {
        if error as? NearbyTeamFailure == .unauthorized { bind(nil); busy = false; messageKey = "nearby.signIn"; return }
        if error as? NearbyTeamFailure == .role { messageKey = "nearby.w208.denied"; return }
        if case NearbyTeamFailure.rejected(let code, let message) = error { errorCode = code; serverMessage = message }
        messageKey = error as? NearbyTeamFailure == .unconfigured ? "nearby.unconfigured" : "nearby.loadFailed"
    }
}
private struct NearbyTeamActionKey: Hashable {
    let team: NearbyTeamID; let operation: String; let applicant: NearbyApplicantID?
    init(_ action: NearbyTeamAction) { team = action.teamID; operation = action.operation; if case .handle(_, let id, _) = action { applicant = id } else { applicant = nil } }
}

/// A team write whose answer never came: which operation, for which team, and when it was sent.
struct NearbyTeamPendingWrite: Equatable {
    let operation: String
    let team: NearbyTeamID
    let sentAt: Date
}

/// Stores only a namespaced unresolved intent (operation, team id, time), never names, applicant data, tokens or coordinates.
/// The source exposes no idempotency or operation-receipt endpoint: a later read of the lists ends it (`settleLock`).
@MainActor public final class NearbyTeamLockStore {
    private let defaults: UserDefaults?
    private var values: [String: NearbyTeamPendingWrite] = [:]
    public init(defaults: UserDefaults? = nil) { self.defaults = defaults }
    private func key(_ account: String) -> String { "questify.nearby.unresolved.v1." + Data(account.utf8).base64EncodedString() }
    public func contains(_ account: String) -> Bool { pending(account) != nil }
    /// A lock of an earlier app version holds only `true`: its write is long over.
    func pending(_ account: String) -> NearbyTeamPendingWrite? {
        guard let defaults else { return values[account] }
        guard let stored = defaults.object(forKey: key(account)) else { return nil }
        guard let fields = stored as? [String: Any], let operation = fields["operation"] as? String,
              let team = fields["team"] as? Int, let sentAt = fields["sentAt"] as? Double else {
            return NearbyTeamPendingWrite(operation: "", team: NearbyTeamID(0), sentAt: Date(timeIntervalSinceReferenceDate: 0))
        }
        return NearbyTeamPendingWrite(operation: operation, team: NearbyTeamID(team), sentAt: Date(timeIntervalSinceReferenceDate: sentAt))
    }
    func insert(_ account: String, _ write: NearbyTeamPendingWrite) -> Bool {
        guard let defaults else { values[account] = write; return true }
        defaults.set(["operation": write.operation, "team": write.team.rawValue,
                      "sentAt": write.sentAt.timeIntervalSinceReferenceDate] as [String: Any], forKey: key(account))
        return pending(account) == write
    }
    func remove(_ account: String) { values[account] = nil; defaults?.removeObject(forKey: key(account)) }
}
