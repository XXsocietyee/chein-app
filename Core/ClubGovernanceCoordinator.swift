import Foundation

public struct ClubGovernanceReview: Identifiable, Equatable {
    public let id: UUID
    public let identity: ClubReadIdentity
    public let storageNamespace: String
    public let journalRealm: String
    public let authorizationGeneration: UUID?
    public let command: ClubGovernanceCommand
    public let snapshot: ClubGovernanceSnapshot
    public let supportingMembers: ClubGovernanceSnapshot?
    fileprivate init(identity: ClubReadIdentity, storageNamespace: String, journalRealm: String, authorizationGeneration: UUID?, command: ClubGovernanceCommand, snapshot: ClubGovernanceSnapshot, supportingMembers: ClubGovernanceSnapshot?) {
        id = UUID(); self.identity = identity; self.storageNamespace = storageNamespace; self.journalRealm = journalRealm; self.authorizationGeneration = authorizationGeneration; self.command = command; self.snapshot = snapshot; self.supportingMembers = supportingMembers
    }
}
/// Only the retained coordinator can mint a ticket after reserving its journal.
/// Prepared reviews and public access APIs cannot manufacture or reuse one.
@MainActor public final class ClubGovernanceDispatchAuthorization {
    private let review: ClubGovernanceReview
    private var consumed = false
    private let validity: () throws -> Void
    fileprivate init(_ review: ClubGovernanceReview, check: @escaping () throws -> Void) { self.review = review; validity = check }
    func consume(_ review: ClubGovernanceReview) throws {
        guard !consumed, self.review == review else { throw ClubGovernanceFailure.staleReview }
        consumed = true; try validity()
    }
    func validate(_ command: ClubGovernanceCommand) throws {
        guard consumed, review.command == command else { throw ClubGovernanceFailure.staleReview }
        try validity()
    }
}
public enum ClubGovernanceWriteState: Equatable { case idle, reviewing, preflighting, submitting, acknowledged, rejected, conflict, unknown }

/// What 查看结果 found for an unconfirmed series create, series edit or attendance mark.
public enum ClubGovernanceSettlement: Equatable {
    /// createSeries: the original was applied. The lock is released. `ownRequest` is false when the stored request
    /// is an older one than the form's (another `requestId`): the form's values were never sent.
    case applied(ownRequest: Bool)
    /// createSeries: the server holds no such request. The lock is released; the same `requestId` may be sent again.
    case absent
    /// createSeries: the stored request is more than 24 hours old, its identical resend was refused with a definite
    /// answer, and the series list was read after it. Released; the page shows the list, says nothing about the old
    /// request, and the next create gets a new `requestId`.
    case refusedLongAfter
    /// createSeries: the identical stored request, sent again, was refused with 409 (`requestId` already used): the
    /// first one arrived. Released; read the series list, never create another. `ownRequest` as for `applied`.
    case arrivedElsewhere(ownRequest: Bool)
    /// updateSeries / correctAttendance: read again and released; `changed` when the version moved on.
    case current(changed: Bool)
    /// No clear answer: the lock stays.
    case unknown
}

/// A review owns exact values + account epoch + all target facts. Unknown writes are
/// locked by account/operation/scope even after same-account sign-out/sign-in.
@MainActor public final class ClubGovernanceCoordinator {
    private let access: any ClubGovernanceAccess
    private let journal: (any ClubGovernanceIntentStoring)?
    /// Optional exact original-role recovery. Missing configuration keeps role writes closed.
    public let roleAssignment: ClubRoleAssignmentRecovery?
    public let roleRevocation: ClubRoleRevocationRecovery?
    private let seriesRequests: (any ClubSeriesOriginalRequestStoring)?
    private let seriesResults: ClubSeriesOriginalResultReader?
    private var review: ClubGovernanceReview?
    private var generation: UInt64 = 0
    private var busy = false
    private var locked: Set<String> = []
    /// While 查看结果 sends a stored create again: its reserved key, which prepare / confirm may pass.
    private var resending: String?
    private let now: () -> Date
    /// When a host application was last sent, by its reserved key. In memory only: after a restart the lock counts as old.
    private var sentAt: [String: Date] = [:]
    public private(set) var state: ClubGovernanceWriteState = .idle
    /// Writes whose lock a definite answer releases. Default: never released. An operation opts in with one line here
    /// once its server makes a repeat harmless (a repeated `requestId` returns the same result or 409, or the body
    /// carries `expectedVersion`). Cancel and every money write stay out: their server can refuse a retry while the
    /// first request is still being carried out.
    public static let releasableOperations: Set<ClubGovernanceMutation> = [
        .createSeries,
        .updateSeries,
        .correctAttendance,
        // ClubEventNotificationServiceImpl.send: a repeated requestId returns the first campaign.
        .sendNotification,
        // ClubCrmAppServiceImpl.saveTagRemark overwrites tags and remark; the customer detail shows them.
        .saveCustomer,
        // ClubEventNotificationServiceImpl.retryFailed claims only deliveries still pending or failed.
        .retryNotification,
        // GroupCodeServiceImpl.issue signs a new code (VerifyDynCodeUtil.issue, an HMAC) and stores nothing.
        .issueGroupCode,
        // ClubServiceImpl.saveLeaderProfileWithinIdentityMutex overwrites the profile and sets the club role.
        .hostApply,
        // ClubGovernanceServiceImpl.ban: one transaction; a second ban while one is active is refused with 409.
        .ban,
        // ClubGovernanceServiceImpl.unban: one transaction; unbanCas compares the version.
        .unban,
        // ClubGovernanceServiceImpl.submitAppeal: one transaction; a second appeal on the same ban is refused with 409.
        .appeal,
    ]
    /// Writes whose server can answer 409 after it already acted: `sendNotification` creates the campaign before
    /// `dispatch` and its read-back can still answer 409. Such a 409 keeps the lock, so nobody is notified twice.
    static let conflictKeepsLock: Set<ClubGovernanceMutation> = [.sendNotification]
    /// Writes that leave nothing behind on the server, whatever the answer: every answer, and no answer, releases.
    /// `issueGroupCode` signs a code (an HMAC with an expiry) without storing it, counting it or limiting its use.
    static let releasedOnAnyAnswer: Set<ClubGovernanceMutation> = [.issueGroupCode]
    /// Writes whose in-transaction refusal (HTTP 200, code 500 / 501, a Chinese sentence; see
    /// `ClubGovernanceService.transactionalRefusal`) is a definite answer: the write runs in one transaction that
    /// rolls back on any exception. Default: none. An operation opts in with one line, and must be releasable too.
    public static let transactionRefusalOperations: Set<ClubGovernanceMutation> = [
        .createSeries,
        .updateSeries,
        .correctAttendance,
        // ClubGovernanceServiceImpl.ban / unban / submitAppeal: @Transactional(rollbackFor = Exception.class).
        .ban,
        .unban,
        .appeal,
        // ApiClubController.becomeLeader refuses before any write; the write is
        // ClubServiceImpl.saveLeaderProfileWithinIdentityMutex, @Transactional(rollbackFor = Exception.class).
        .hostApply,
    ]
    /// A definite answer from the server: a refusal (400–499, not 408) or a conflict (409). For an operation in
    /// `transactionRefusalOperations` also its in-transaction refusal, which only that operation's dispatch produces.
    static func isDefinite(_ failure: ClubGovernanceFailure, operation: ClubGovernanceMutation? = nil) -> Bool {
        switch failure {
        case .rejected(let code, let message):
            guard let code, code != 408 else { return false }
            if (400..<500).contains(code) { return true }
            guard code == 500 || code == 501, let operation, transactionRefusalOperations.contains(operation),
                  releasableOperations.contains(operation), let message,
                  message != ClubGovernanceService.generalErrorText, ClubGovernanceService.containsChinese(message) else { return false }
            return true
        case .conflict: return true
        default: return false
        }
    }
    /// A definite answer for this operation: `isDefinite`, except a 409 for an operation in `conflictKeepsLock`.
    static func isDefinite(_ failure: ClubGovernanceFailure, for operation: ClubGovernanceMutation) -> Bool {
        if case .conflict = failure, conflictKeepsLock.contains(operation) { return false }
        return isDefinite(failure, operation: operation)
    }
    /// "Not found" for an unconfirmed create counts only once the first send is this old; until then it can arrive.
    public static let absentAfter: TimeInterval = 60
    /// A definite refusal of the identical resend releases a create only once its first send is this old (counted
    /// from the stored `sentAtEpochMs`; without one it stays locked), and only after the series list was read.
    public static let refusedResendAfter: TimeInterval = 24 * 60 * 60
    /// Marks a create `requestId` that is being sent again after "not found": a refusal of a resend can't prove the
    /// first one never arrived (the server checks permission, leader and capacity before it looks up `requestId`).
    private static func resendMark(_ lock: String) -> String { lock + "|resend" }
    public init(access: any ClubGovernanceAccess, journal: (any ClubGovernanceIntentStoring)? = nil,
                roleAssignment: ClubRoleAssignmentRecovery? = nil, roleRevocation: ClubRoleRevocationRecovery? = nil,
                seriesRequests: (any ClubSeriesOriginalRequestStoring)? = nil,
                seriesResults: ClubSeriesOriginalResultReader? = nil, now: @escaping () -> Date = Date.init) {
        self.now = now
        self.access = access; self.journal = journal
        self.roleAssignment = roleAssignment; self.roleRevocation = roleRevocation
        self.seriesRequests = seriesRequests; self.seriesResults = seriesResults
    }
    private func journalKey(_ command: ClubGovernanceCommand, accountID: Int, namespace: String) -> String {
        // Navigation scopes can carry unrelated IDs. They must not create another
        // replay identity for the same source entity/action.
        let keys: [String]
        switch command.operation {
        case .hostApply: keys = []
        case .saveCustomer: keys = ["clubId", "memberId"]
        case .createSeries: keys = ["clubId", "topicId"]
        case .updateSeries: keys = ["clubId", "seriesId"]
        case .cancelOccurrence, .issueGroupCode: keys = ["clubId", "activityId"]
        case .correctAttendance: keys = ["clubId", "activityId", "memberId"]
        case .ban: keys = ["clubId", "targetMemberId"]
        case .unban: keys = ["clubId", "banId"]
        case .transferOwner, .appeal, .dissolve: keys = ["clubId"]
        case .report: keys = ["clubId", "targetType", "targetId"]
        case .assignRole: keys = ["clubId", "activityId", "targetMemberId"]
        case .revokeRole: keys = ["clubId", "assignmentId"]
        case .sendNotification: keys = ["clubId", "activityId"]
        case .retryNotification: keys = ["clubId", "campaignId"]
        case .saveTopicSettings, .endTopic, .reportHours, .submitEvidence: keys = ["clubId", "topicId"]
        case .chapterRecruit, .chapterFinish: keys = ["clubId", "chapterId"]
        }
        let fields = command.scope.ids.merging(command.fields) { _, value in value }
        let target = keys.sorted().map { "\($0)=\(fields[$0]?.text ?? "")" }.joined(separator: "&")
        return "\(namespace)|\(accountID)|\(command.operation.rawValue)|\(target)"
    }
    public func canReadOriginalSeriesResult(scope: ClubGovernanceScope, identity: ClubReadIdentity?) -> Bool {
        let originalScope = ClubGovernanceScope(clubID: scope.clubID, topicID: scope.topicID)
        return seriesRequests != nil && seriesResults?.canRead(scope: originalScope, identity: identity, realm: access.journalRealm) == true
    }
    /// Reads the retained ORIGINAL, never the new form draft. All generic/typed locks remain intact.
    public func readOriginalSeriesResult(scope: ClubGovernanceScope, identity: ClubReadIdentity?,
                                         check externalCheck: () throws -> Void) async throws -> ClubSeriesOriginalResult {
        guard let identity, let account = identity.accountID, account > 0,
              let club = scope.clubID, club > 0, let topic = scope.topicID, topic > 0,
              access.identity == identity,
              canReadOriginalSeriesResult(scope: scope, identity: identity), let seriesRequests, let seriesResults else {
            throw ClubSeriesOriginalResultFailure.unavailable
        }
        let originalScope = ClubGovernanceScope(clubID: club, topicID: topic)
        let realm = access.journalRealm, namespace = access.storageNamespace, authorization = access.authorizationGeneration
        func check() throws {
            try externalCheck()
            guard access.identity == identity, access.journalRealm == realm, access.storageNamespace == namespace,
                  access.authorizationGeneration == authorization,
                  canReadOriginalSeriesResult(scope: scope, identity: identity), !Task.isCancelled else {
                throw ClubSeriesOriginalResultFailure.stale
            }
        }
        try check()
        let fresh = try await access.read(.access, scope: .init(clubID: club), options: [:], check: check)
        try check()
        guard let permissions = fresh.permissions, permissions.allows(ClubGovernanceMutation.createSeries.permission, scope: originalScope),
              permissions.roleCodes.contains("CLUB_OWNER") || permissions.roleCodes.contains("CLUB_CO_OWNER") else {
            throw ClubSeriesOriginalResultFailure.forbidden
        }
        // Same monotonic key as createSeries, independent of replacement form request IDs.
        let key = "\(realm)|\(account)|createSeries|clubId=\(club)&topicId=\(topic)"
        guard let original = try seriesRequests.read(lockKey: key, realm: realm, accountID: account) else {
            return .legacyUnknown
        }
        guard original.fields["clubId"] == .integer(club), original.fields["topicId"] == .integer(topic) else {
            throw ClubSeriesOriginalResultFailure.malformed
        }
        try check()
        let result = try await seriesResults.read(original, identity: identity, check: check)
        try check(); return result
    }
    /// Drops a lock: the journal first, then the series original, then memory. A failed removal keeps the lock
    /// (the journal or the original still answers `isLocked`).
    /// `lock` is the key that was reserved (the review's realm and account), never one rebuilt from the session.
    /// `keepResendMark`: a create released after "not found" is sent again with the same `requestId`.
    private func release(_ lock: String, operation: ClubGovernanceMutation, keepResendMark: Bool = false) -> Bool {
        guard Self.releasableOperations.contains(operation) else { return false }
        do {
            try journal?.release(lock)
            if ClubSeriesOriginalRequest.operations.contains(operation) { try seriesRequests?.release(lockKey: lock) }
            if !keepResendMark, try journal?.contains(Self.resendMark(lock)) == true { try journal?.release(Self.resendMark(lock)) }
        } catch { return false }
        locked.remove(lock); return true
    }
    /// True when this send is the first one of its request. Unreadable: not first (the lock stays).
    private func isFirstSend(_ lock: String) -> Bool {
        do { return try journal?.contains(Self.resendMark(lock)) != true } catch { return false }
    }
    /// 查看结果 for an unconfirmed create, edit or mark. A create reads its original result; an edit reads the
    /// series, a mark the roster. A clear answer releases the lock; anything else keeps it. Nothing is sent.
    public func settleUnconfirmed(_ command: ClubGovernanceCommand) async -> ClubGovernanceSettlement {
        guard Self.releasableOperations.contains(command.operation), !busy,
              let identity = access.identity, let accountID = identity.accountID else { return .unknown }
        let realm = access.journalRealm, namespace = access.storageNamespace, authorization = access.authorizationGeneration
        let lock = journalKey(command, accountID: accountID, namespace: realm)
        let outcome: ClubGovernanceSettlement
        switch command.operation {
        case .createSeries:
            let scope = ClubGovernanceScope(clubID: command.scope.clubID, topicID: command.scope.topicID)
            guard let original = try? seriesRequests?.read(lockKey: lock, realm: realm, accountID: accountID) else { return .unknown }
            // The lock is per club and theme: the stored request may be an older one than this form's.
            let own: Bool = original.fields["requestId"] == command.fields["requestId"]
            // A missing route, a 404, a network error or any other answer is unclear: never a release. 查看结果 then
            // sends the identical stored request again (same requestId, same fields).
            guard let result = try? await readOriginalSeriesResult(scope: scope, identity: identity, check: {}) else {
                return await resendOriginal(original, lock: lock, identity: identity, own: own)
            }
            switch result {
            case .applied:
                outcome = .applied(ownRequest: own)
            case .unknown:
                // Not found counts only when the first send is old enough that it can't still arrive.
                guard let sent = original.sentAtEpochMs,
                      now().timeIntervalSince1970 * 1000 - Double(sent) > Self.absentAfter * 1000 else { return .unknown }
                // The form sends the same requestId again; that resend's refusal must not release.
                do {
                    if try journal?.contains(Self.resendMark(lock)) != true { try await journal?.reserve(Self.resendMark(lock)) }
                } catch { return .unknown }
                outcome = .absent
            case .legacyUnknown:
                return .unknown
            }
        case .updateSeries:
            guard let snapshot = try? await access.read(.seriesDetail, scope: command.scope, options: [:]),
                  snapshot.value["id"].int == command.scope.seriesID, case .integer = snapshot.value["version"] else { return .unknown }
            outcome = .current(changed: snapshot.value["version"] != command.fields["expectedVersion"])
        case .correctAttendance:
            guard let snapshot = try? await access.read(.roster, scope: command.scope, options: [:]) else { return .unknown }
            let rows = ["registered", "waitlist", "arrived", "noShow"].flatMap { snapshot.value[$0].array ?? [] }
            guard let row = rows.first(where: { $0["memberId"].int == command.scope.memberID }),
                  case .integer = row["correctionVersion"] else { return .unknown }
            outcome = .current(changed: row["correctionVersion"] != command.fields["expectedVersion"])
        case .sendNotification:
            // Only this account's and realm's stored original is read and sent again.
            guard let original = try? seriesRequests?.read(lockKey: lock, realm: realm, accountID: accountID) else { return .unknown }
            return await resendNotification(original, lock: lock, identity: identity,
                                            own: original.fields["requestId"] == command.fields["requestId"])
        case .issueGroupCode:
            // Nothing is stored: a lock left by an older build is released without a read.
            outcome = .current(changed: false)
        case .saveCustomer:
            // Review: reading the customer detail settles it. The tags and remark that were sent: applied. Anything
            // else: released as well (`changed`), because a repeat only overwrites them. No read: the lock stays.
            guard let snapshot = try? await access.read(.customer, scope: command.scope, options: [:]),
                  snapshot.value["summary"]["memberId"].int == command.scope.memberID else { return .unknown }
            let saved = (snapshot.value["tags"].array ?? []).compactMap(\.string) == (command.fields["tags"]?.array ?? []).compactMap(\.string)
                && (snapshot.value["remark"].string ?? "") == (command.fields["remark"]?.string ?? "")
            outcome = saved ? .applied(ownRequest: true) : .current(changed: true)
        case .retryNotification:
            // The campaign status shows the deliveries as they are now; a repeat sends only those still not delivered.
            guard let snapshot = try? await access.read(.notificationStatus, scope: command.scope, options: [:]),
                  snapshot.value["id"].int == command.scope.campaignID else { return .unknown }
            outcome = .current(changed: false)
        case .ban:
            // The ban list: an active ban for that member is applied. None: a late first request is refused with 409
            // (该成员已在有效封禁期内) once another ban is active, so the member can't be banned twice.
            guard let target = command.fields["targetMemberId"]?.int,
                  let snapshot = try? await access.read(.bans, scope: command.scope, options: [:]),
                  let rows = snapshot.value.array else { return .unknown }
            let banned: Bool = rows.contains(where: { $0["targetMemberId"].int == target && $0["status"].string == "ACTIVE" })
            outcome = banned ? .applied(ownRequest: true) : .current(changed: false)
        case .unban:
            // The ban list: that ban no longer active with the sent version is applied. Still the same: a late first
            // request and a new one compare the same version, so only one can apply.
            guard let banID = command.fields["banId"]?.int, let version = command.fields["version"]?.int,
                  let snapshot = try? await access.read(.bans, scope: command.scope, options: [:]),
                  let rows = snapshot.value.array else { return .unknown }
            // No such row: the list is shown and the lock released, without saying the ban was lifted.
            guard let row: ClubGovernanceValue = rows.first(where: { $0["id"].int == banID }) else {
                outcome = .current(changed: true)
                break
            }
            let unchanged = row["status"].string == "ACTIVE" && row["version"].int == version
            outcome = unchanged ? .current(changed: false) : .applied(ownRequest: true)
        case .appeal:
            // My cases: a pending appeal is applied. None: a late first request and a new one can't both be pending
            // (该封禁已有待处理申诉).
            guard let snapshot = try? await access.read(.cases, scope: command.scope, options: [:]),
                  let rows = snapshot.value.array ?? snapshot.value["data"].array else { return .unknown }
            let pending: Bool = rows.contains(where: { $0["caseType"].string == "APPEAL" && $0["status"].string == "PENDING" })
            outcome = pending ? .applied(ownRequest: true) : .current(changed: false)
        case .hostApply:
            // The status read carries the account's current role: "club" once the application arrived.
            let snapshot = try? await access.read(.hostStatus, scope: ClubGovernanceScope(), options: [:])
            if let snapshot, snapshot.value["accountID"].int == accountID, snapshot.value["accountRole"].string == "club" {
                outcome = .applied(ownRequest: true)
            } else {
                // Review: otherwise released only once the first send is more than 60 seconds old, so a late first
                // request can't overwrite a corrected application. After a restart the send time is gone and the
                // lock counts as old.
                let age: TimeInterval = sentAt[lock].map { now().timeIntervalSince($0) } ?? .infinity
                guard age > Self.absentAfter else { return .unknown }
                outcome = .current(changed: false)
            }
        default:
            return .unknown
        }
        guard access.identity == identity, access.journalRealm == realm, access.storageNamespace == namespace,
              access.authorizationGeneration == authorization, !busy, !Task.isCancelled,
              release(lock, operation: command.operation, keepResendMark: outcome == .absent) else { return .unknown }
        return outcome
    }
    /// The receipt of the last notification 查看结果 sent again and the server accepted (its first notice).
    public private(set) var settledReceipt: ClubGovernanceValue?
    /// Sends a stored notification again, exactly as first sent (same `requestId`, same text, whatever the form holds
    /// now). ClubEventNotificationServiceImpl.send answers a repeated `requestId` with the first notice. Success:
    /// applied, released, `settledReceipt` holds it. A 409, a refusal, 408, 5xx or no answer: the lock stays (no read
    /// shows the notice, so the 24-hour rule of a create has nothing to read).
    private func resendNotification(_ original: ClubSeriesOriginalRequest, lock: String, identity: ClubReadIdentity,
                                    own: Bool) async -> ClubGovernanceSettlement {
        settledReceipt = nil
        guard original.mutation == .sendNotification, let again = try? original.command(),
              let accountID = identity.accountID,
              journalKey(again, accountID: accountID, namespace: access.journalRealm) == lock else { return .unknown }
        resending = lock
        defer { resending = nil }
        do {
            let review = try await prepare(again)
            let receipt = try await confirm(review)
            guard access.identity == identity else { return .unknown }
            settledReceipt = receipt
            return .applied(ownRequest: own)
        } catch {
            return .unknown
        }
    }
    /// Sends a stored create again, exactly as first sent. Success: applied, released. 409 (`requestId` already used
    /// with other content): the first arrived, released. Any other answer, 408, 5xx or no answer: the lock stays.
    private func resendOriginal(_ original: ClubSeriesOriginalRequest, lock: String, identity: ClubReadIdentity,
                                own: Bool) async -> ClubGovernanceSettlement {
        guard let club = original.fields["clubId"]?.int, let topic = original.fields["topicId"]?.int else { return .unknown }
        var values = original.fields
        values.removeValue(forKey: "clubId"); values.removeValue(forKey: "topicId")
        guard let again = try? ClubGovernanceCommand(operation: .createSeries, scope: .init(clubID: club, topicID: topic), values: values),
              again.fields == original.fields,
              let accountID = identity.accountID,
              journalKey(again, accountID: accountID, namespace: access.journalRealm) == lock else { return .unknown }
        resending = lock
        defer { resending = nil }
        do {
            let review = try await prepare(again)
            _ = try await confirm(review)
            return .applied(ownRequest: own)
        } catch {
            guard let failure = error as? ClubGovernanceFailure, access.identity == identity, !Task.isCancelled else { return .unknown }
            if case .conflict(let message) = failure, Self.isRequestIDReplay(message) {
                guard release(lock, operation: .createSeries) else { return .unknown }
                state = .conflict
                return .arrivedElsewhere(ownRequest: own)
            }
            // A definite refusal of a resend proves nothing for WEEKLY (the server builds the dates from today before
            // it looks the request up). Only past 24 hours, and only once the list was read, does it release.
            guard Self.isDefinite(failure, operation: .createSeries), let sent = original.sentAtEpochMs,
                  now().timeIntervalSince1970 * 1000 - Double(sent) > Self.refusedResendAfter * 1000,
                  (try? await access.read(.series, scope: .init(clubID: club), options: [:])) != nil,
                  access.identity == identity, !Task.isCancelled,
                  release(lock, operation: .createSeries) else { return .unknown }
            state = .rejected
            return .refusedLongAfter
        }
    }
    /// A 409 on a create resend proves the first request arrived only when it is the server's `requestId` replay
    /// answer. `ClubEventOpsServiceImpl.createSeries` gives that only from `exactSeriesReplay`
    /// (「requestId 已用于不同系列配置」); its other 409s (系列创建失败, 系列创建冲突, 系列场次创建失败, 系列场次关联失败,
    /// 默认负责人绑定失败) can come when nothing was created, so they keep the lock.
    static func isRequestIDReplay(_ message: String?) -> Bool {
        message?.contains("requestId") == true
    }
    public func canDispatch(_ command: ClubGovernanceCommand) -> Bool {
        guard access.canDispatch(command) else { return false }
        if access.allowsOfflineWrites { return true }
        if command.operation == .assignRole { return roleAssignment?.canDispatch(command) == true }
        if command.operation == .revokeRole { return roleRevocation?.canDispatch(command) == true }
        return true
    }
    public func cancelReview() { generation &+= 1; review = nil; if !busy { state = .idle } }
    public func isLocked(_ command: ClubGovernanceCommand, identity: ClubReadIdentity) -> Bool {
        guard let accountID = identity.accountID else { return true }
        if !access.allowsOfflineWrites, command.operation == .assignRole,
           roleAssignment?.isLocked(command) == true { return true }
        if !access.allowsOfflineWrites, command.operation == .revokeRole,
           roleRevocation?.isLocked(command) == true { return true }
        if locked.contains(journalKey(command, accountID: accountID, namespace: access.journalRealm)) { return true }
        do {
            if ClubSeriesOriginalRequest.operations.contains(command.operation),
               try seriesRequests?.contains(lockKey: journalKey(command, accountID: accountID, namespace: access.journalRealm)) == true { return true }
        } catch { return true }
        do { return try journal?.contains(journalKey(command, accountID: accountID, namespace: access.journalRealm)) == true }
        catch { return true }
    }
    public func prepare(_ command: ClubGovernanceCommand) async throws -> ClubGovernanceReview {
        guard !busy else { throw ClubGovernanceFailure.busy }
        guard let identity = access.identity, let accountID = identity.accountID else { throw ClubGovernanceFailure.signedOut }
        guard !isLocked(command, identity: identity) || isResending(command, accountID: accountID, realm: access.journalRealm) else {
            throw ClubGovernanceFailure.outcomeLocked
        }
        generation &+= 1; let revision = generation; let namespace = access.storageNamespace; let authorization = access.authorizationGeneration; review = nil
        let snapshot: ClubGovernanceSnapshot
        if command.skipsReviewRead { snapshot = command.unreadReviewSnapshot }
        else {
            snapshot = try await access.read(command.operation.reviewRead, scope: command.scope, options: command.reviewOptions)
            try command.validateReview(snapshot, accountID: accountID)
        }
        let members = try await memberProof(command)
        guard access.identity == identity, access.storageNamespace == namespace, access.authorizationGeneration == authorization, generation == revision, !Task.isCancelled else { throw ClubGovernanceFailure.staleReview }
        let prepared = ClubGovernanceReview(identity: identity, storageNamespace: namespace, journalRealm: access.journalRealm, authorizationGeneration: authorization, command: command, snapshot: snapshot, supportingMembers: members)
        review = prepared; state = .reviewing; return prepared
    }
    /// The stored create 查看结果 is sending again (its key is already reserved).
    private func isResending(_ command: ClubGovernanceCommand, accountID: Int, realm: String) -> Bool {
        ClubSeriesOriginalRequest.operations.contains(command.operation) && resending != nil
            && resending == journalKey(command, accountID: accountID, namespace: realm)
    }
    private func memberProof(_ command: ClubGovernanceCommand) async throws -> ClubGovernanceSnapshot? {
        guard [.createSeries, .updateSeries, .assignRole].contains(command.operation) else { return nil }
        let members = try await access.read(.members, scope: command.scope, options: [:])
        let target = command.fields[command.operation == .assignRole ? "targetMemberId" : "defaultLeadMemberId"]?.int
        if command.operation == .createSeries, command.fields["defaultLeadMemberId"] == .null {
            // Explicit owner default: the fresh member list must still show the owner the server will resolve.
            guard (members.value.array ?? []).contains(where: { ($0["memberId"].int ?? 0) > 0 && $0["isOwner"] == .bool(true) }) else { throw ClubGovernanceFailure.targetChanged }
            return members
        }
        guard let target, (members.value.array ?? []).contains(where: { $0["memberId"].int == target && (command.operation != .assignRole || $0["isOwner"] == .bool(false)) }) else { throw ClubGovernanceFailure.targetChanged }
        return members
    }
    public func confirm(_ pending: ClubGovernanceReview) async throws -> ClubGovernanceValue {
        guard canDispatch(pending.command), access.allowsOfflineWrites || journal?.isDurable == true else { throw ClubGovernanceFailure.notConfigured }
        guard !busy else { throw ClubGovernanceFailure.busy }
        guard review == pending, access.identity == pending.identity, access.storageNamespace == pending.storageNamespace, access.authorizationGeneration == pending.authorizationGeneration, let accountID = pending.identity.accountID else { throw ClubGovernanceFailure.staleReview }
        // 查看结果 sending a stored create again passes its own reserved lock; nothing else does.
        let resend = isResending(pending.command, accountID: accountID, realm: pending.journalRealm)
        guard !isLocked(pending.command, identity: pending.identity) || resend else { throw ClubGovernanceFailure.outcomeLocked }
        if pending.command.operation == .createSeries { guard AgeSessionGate.shared.enter(.studioPublishing) else { throw ClubGovernanceFailure.notConfigured } }
        busy = true; state = .preflighting; let revision = generation
        defer { busy = false }
        do {
            let fresh: ClubGovernanceSnapshot
            if pending.command.skipsReviewRead { fresh = pending.command.unreadReviewSnapshot }
            else {
                fresh = try await access.read(pending.command.operation.reviewRead, scope: pending.command.scope, options: pending.command.reviewOptions)
                guard let permissions = fresh.permissions, permissions.allows(pending.command.operation.permission, scope: pending.command.scope) else {
                    throw ClubGovernanceFailure.forbidden
                }
                try pending.command.validateReview(fresh, accountID: accountID)
            }
            let members = try await memberProof(pending.command)
            guard fresh == pending.snapshot, members == pending.supportingMembers, generation == revision, access.identity == pending.identity, access.storageNamespace == pending.storageNamespace, access.authorizationGeneration == pending.authorizationGeneration, !Task.isCancelled else { throw ClubGovernanceFailure.staleReview }
        } catch { review = nil; state = .rejected; throw error }
        if !access.allowsOfflineWrites, pending.command.operation == .assignRole {
            guard let roleAssignment else { throw ClubGovernanceFailure.notConfigured }
            func check() throws {
                guard self.generation == revision, self.access.identity == pending.identity,
                      self.access.storageNamespace == pending.storageNamespace, self.access.journalRealm == pending.journalRealm,
                      self.access.authorizationGeneration == pending.authorizationGeneration,
                      self.canDispatch(pending.command), !Task.isCancelled else { throw ClubGovernanceFailure.staleReview }
            }
            review = nil; state = .submitting
            do {
                let result = try await roleAssignment.execute(pending, check: check) {
                    try await self.access.send(pending, authorization: ClubGovernanceDispatchAuthorization(pending, check: check), check: check)
                }
                try check(); state = .acknowledged; return result
            } catch { state = .unknown; throw error }
        }
        if !access.allowsOfflineWrites, pending.command.operation == .revokeRole {
            guard let roleRevocation else { throw ClubGovernanceFailure.notConfigured }
            func check() throws {
                guard self.generation == revision, self.access.identity == pending.identity,
                      self.access.storageNamespace == pending.storageNamespace, self.access.journalRealm == pending.journalRealm,
                      self.access.authorizationGeneration == pending.authorizationGeneration,
                      self.canDispatch(pending.command), !Task.isCancelled else { throw ClubGovernanceFailure.staleReview }
            }
            review = nil; state = .submitting
            do {
                let result = try await roleRevocation.execute(pending, check: check) {
                    try await self.access.send(pending, authorization: ClubGovernanceDispatchAuthorization(pending, check: check), check: check)
                }
                try check(); state = .acknowledged; return result
            } catch { state = .unknown; throw error }
        }
        let lock = journalKey(pending.command, accountID: accountID, namespace: pending.journalRealm)
        if !access.allowsOfflineWrites {
            guard let journal else { throw ClubGovernanceFailure.notConfigured }
            do {
                // A resend keeps the first send's reservation (and its send time).
                if !resend {
                    if ClubSeriesOriginalRequest.operations.contains(pending.command.operation), let seriesRequests {
                        try seriesRequests.reserve(.init(realm: pending.journalRealm, accountID: accountID,
                            lockKey: lock, command: pending.command, sentAt: now()))
                    }
                    try await journal.reserve(lock)
                }
            }
            catch { review = nil; state = .rejected; throw error }
            // Reservation can suspend. Dismissal, role/account/token changes and cancellation
            // during persistence must never be followed by a write.
            guard generation == revision, review == pending, access.identity == pending.identity,
                  access.storageNamespace == pending.storageNamespace, access.authorizationGeneration == pending.authorizationGeneration,
                  access.canDispatch(pending.command), !Task.isCancelled else {
                // Nothing was sent: the releasable writes drop the reservation just made (a resend made none, and a
                // resend mark stays). Every other operation keeps its lock.
                if !resend { _ = release(lock, operation: pending.command.operation, keepResendMark: true) }
                review = nil; state = .rejected; throw ClubGovernanceFailure.staleReview
            }
        }
        // A refusal releases only when it answers the first send of this request.
        let firstSend = !resend && isFirstSend(lock)
        if pending.command.operation == .hostApply { sentAt[lock] = now() }
        locked.insert(lock); review = nil; state = .submitting
        do {
            func check() throws {
                guard self.generation == revision, self.access.identity == pending.identity,
                      self.access.storageNamespace == pending.storageNamespace, self.access.authorizationGeneration == pending.authorizationGeneration,
                      !Task.isCancelled else { throw ClubGovernanceFailure.staleReview }
            }
            let receipt = try await access.send(pending, authorization: ClubGovernanceDispatchAuthorization(pending, check: check), check: check)
            guard access.identity == pending.identity, access.storageNamespace == pending.storageNamespace, access.authorizationGeneration == pending.authorizationGeneration, !Task.isCancelled else { state = .unknown; throw ClubGovernanceFailure.unknown(message: nil) }
            state = .acknowledged
            // Keep the lock: no generic receipt proves reconciliation. Reads remain available.
            // Series create / edit and attendance marks: the accepted receipt is the definite answer.
            if Self.releasableOperations.contains(pending.command.operation) { _ = release(lock, operation: pending.command.operation) }
            return receipt
        } catch {
            if !access.allowsOfflineWrites {
                // Nothing is stored, so no answer can leave anything behind.
                if Self.releasedOnAnyAnswer.contains(pending.command.operation), release(lock, operation: pending.command.operation) {
                    if let failure = error as? ClubGovernanceFailure, Self.isDefinite(failure, for: pending.command.operation) {
                        if case .conflict = failure { state = .conflict } else { state = .rejected }
                    } else { state = .unknown }
                    throw error
                }
                // A definite refusal or conflict releases these three; no answer, a changed account or a cancelled
                // task keeps the lock.
                if let failure = error as? ClubGovernanceFailure, Self.isDefinite(failure, for: pending.command.operation), firstSend,
                   Self.releasableOperations.contains(pending.command.operation),
                   access.identity == pending.identity, access.storageNamespace == pending.storageNamespace,
                   access.authorizationGeneration == pending.authorizationGeneration, !Task.isCancelled,
                   release(lock, operation: pending.command.operation) {
                    if case .conflict = failure { state = .conflict } else { state = .rejected }
                    throw error
                }
                state = .unknown; throw error
            }
            if let failure = error as? ClubGovernanceFailure {
                switch failure {
                case .notConfigured, .invalidRequest, .forbidden, .staleReview, .signedOut: locked.remove(lock); state = .rejected
                case .rejected: locked.remove(lock); state = .rejected
                case .conflict: locked.remove(lock); state = .conflict
                default: state = .unknown
                }
            } else { state = .unknown }
            throw error
        }
    }
}
