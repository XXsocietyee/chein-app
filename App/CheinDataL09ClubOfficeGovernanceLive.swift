import CheinRoute
import Foundation
import L09ClubOffice

/// Live data for the native `club-governance` page (lane L09ClubOffice, wave 2).
///
/// Old path: L08 `club-governance` → `CheinSessionPage` bridge → `pages/club/workbench/index` → the 管理 tab's
/// 成员治理 reads in `ClubGovernanceReadView` (`ClubOpsGovernanceMembersSection`, `ClubOpsBanSection`,
/// `ClubOpsCaseSection`): `.members`, `.bans`, `.cases` through `session.clubGovernanceAccess`, projected with
/// `ClubOpsGovernanceMembers`, `ClubOpsBanList`, `ClubOpsCaseList`. Writes go through the same
/// `session.clubGovernanceCoordinator` prepare + confirm the old `ClubGovernanceCommandForm` used; a command the
/// coordinator cannot dispatch in this build is reported as `.unavailable` and nothing is sent.
extension L09ClubOfficeLive: L09GovernanceData {
    func l09Governance(clubID: Int) async -> CheinLoad<L09GovernanceSnapshot> {
        let scope: ClubGovernanceScope = ClubGovernanceScope(clubID: clubID)

        // 我的平台工单 + the viewer's own active ban: every active member (and a banned viewer) can read these.
        let caseList: ClubOpsCaseList
        do {
            let snapshot: ClubGovernanceSnapshot = try await l09GovernanceRead(.cases, scope: scope)
            caseList = try ClubOpsCaseList(snapshot: snapshot)
        } catch {
            return Self.l09GovernanceFailure(error)
        }

        // 治理记录: owner / co-owner with club:member:manage only. A refusal is the appeal-only view, not an error.
        var canManage: Bool = false
        var isOwner: Bool = false
        var bans: [L09GovBan] = []
        var members: [L09GovMember] = []
        do {
            let snapshot: ClubGovernanceSnapshot = try await l09GovernanceRead(.bans, scope: scope)
            let list: ClubOpsBanList = try ClubOpsBanList(snapshot: snapshot)
            canManage = snapshot.permissions?.canGovernMembers == true
            bans = list.rows.map { (row: ClubOpsBanRow) -> L09GovBan in Self.l09Ban(row) }
        } catch {
            if let failure = error as? ClubGovernanceFailure, Self.l09Refused(failure) {
                canManage = false
            } else {
                return Self.l09GovernanceFailure(error)
            }
        }
        if canManage {
            do {
                let snapshot: ClubGovernanceSnapshot = try await l09GovernanceRead(.members, scope: scope)
                let roster: ClubOpsGovernanceMembers = try ClubOpsGovernanceMembers(snapshot: snapshot)
                isOwner = roster.viewerIsOwner
                // The members read carries each member's picture; the Core list keeps only the name.
                var faces: [Int: String] = [:]
                for row in snapshot.value.array ?? [] {
                    if let id = row["memberId"].int, let face = row["avatar"].string, face.hasPrefix("http") { faces[id] = face }
                }
                members = roster.members.map { (member: ClubOpsGovernanceMember) -> L09GovMember in
                    L09GovMember(id: member.id, name: member.nickname ?? "", avatarURL: faces[member.id])
                }
            } catch {
                return Self.l09GovernanceFailure(error)
            }
        }

        let cases: [L09GovCase] = caseList.rows.map { (row: ClubOpsCaseRow) -> L09GovCase in Self.l09Case(row) }
        var activeBan: L09GovActiveBan?
        if case .ban(let ban) = caseList.appeal {
            let expiry: (String?, Bool) = Self.l09Expiry(ban.expiry)
            activeBan = L09GovActiveBan(platform: ban.source == .platform, bannedAt: ban.bannedAt ?? "—",
                                        until: expiry.0, platformPermanent: expiry.1, reason: ban.reason)
        }
        return .loaded(L09GovernanceSnapshot(
            canManage: canManage,
            isOwner: isOwner,
            members: members,
            bans: bans,
            cases: cases,
            activeBan: activeBan,
            canReport: caseList.canReport,
            writable: l09GovernanceWritable(clubID: clubID)
        ))
    }

    /// Which writes the coordinator would dispatch for this club (probe bodies; nothing is sent).
    private func l09GovernanceWritable(clubID: Int) -> Set<String>? {
        guard let session else { return nil }
        let coordinator: ClubGovernanceCoordinator = session.clubGovernanceCoordinator
        let probes: [(String, L09GovernanceWrite)] = [
            ("ban", .ban(memberID: 1, days: 1, reason: "probe")),
            ("unban", .unban(banID: 1, version: 0, note: "probe")),
            ("transfer", .transfer(memberID: 1, reason: "probe")),
            ("report", .report(memberID: 1, reason: "probe")),
            ("appeal", .appeal(reason: "probe"))
        ]
        var open: Set<String> = []
        for (key, write) in probes {
            guard let command: ClubGovernanceCommand = try? Self.l09GovernanceCommand(write, clubID: clubID, requestID: UUID().uuidString)
            else { continue }
            if coordinator.canDispatch(command) { open.insert(key) }
        }
        return open
    }

    func l09GovernanceSend(_ write: L09GovernanceWrite, clubID: Int) async -> L09GovernanceWriteResult {
        guard let session else { return .failed(message: "") }
        let coordinator: ClubGovernanceCoordinator = session.clubGovernanceCoordinator
        let command: ClubGovernanceCommand
        do {
            command = try Self.l09GovernanceCommand(write, clubID: clubID, requestID: UUID().uuidString)
        } catch {
            return .failed(message: "")
        }
        guard coordinator.canDispatch(command) else { return .unavailable }
        // Ban, unban and appeal: no clear answer is 未确认 until 查看结果 reads the result.
        let checkable: Bool = [.ban, .unban, .appeal].contains(command.operation)
        do {
            let review: ClubGovernanceReview = try await coordinator.prepare(command)
            _ = try await coordinator.confirm(review)
            return .done
        } catch {
            if error is URLError { return .failed(message: "") }
            if let failure = error as? ClubGovernanceFailure {
                if failure == .notConfigured { return .unavailable }
                if checkable, failure == .outcomeLocked { return .unconfirmed }
                if checkable, case .unknown = failure { return .unconfirmed }
                return .failed(message: failure.message ?? "")
            }
            return .failed(message: "")
        }
    }

    func l09GovernanceCheck(_ write: L09GovernanceWrite, clubID: Int) async -> Bool {
        guard let session else { return false }
        // The lock and the read go by the target, not by the request id.
        guard let command: ClubGovernanceCommand = try? Self.l09GovernanceCommand(write, clubID: clubID, requestID: UUID().uuidString),
              [.ban, .unban, .appeal].contains(command.operation) else { return false }
        let settlement: ClubGovernanceSettlement = await session.clubGovernanceCoordinator.settleUnconfirmed(command)
        return settlement != .unknown
    }

    private static func l09GovernanceCommand(_ write: L09GovernanceWrite, clubID: Int, requestID raw: String) throws -> ClubGovernanceCommand {
        let scope: ClubGovernanceScope = ClubGovernanceScope(clubID: clubID)
        let requestID: ClubGovernanceValue = .string(raw)
        let operation: ClubGovernanceMutation
        let values: [String: ClubGovernanceValue]
        switch write {
        case .ban(let memberID, let days, let reason):
            operation = .ban
            values = ["targetMemberId": .integer(memberID), "reason": .string(reason), "requestId": requestID,
                      "durationDays": .integer(days)]
        case .unban(let banID, let version, let note):
            operation = .unban
            values = ["banId": .integer(banID), "version": .integer(version), "reason": .string(note), "requestId": requestID]
        case .transfer(let memberID, let reason):
            operation = .transferOwner
            values = ["targetMemberId": .integer(memberID), "reason": .string(reason), "requestId": requestID]
        case .report(let memberID, let reason):
            operation = .report
            values = ["targetType": .string("MEMBER"), "targetId": .integer(memberID), "reason": .string(reason),
                      "requestId": requestID]
        case .appeal(let reason):
            operation = .appeal
            values = ["reason": .string(reason), "requestId": requestID]
        }
        return try ClubGovernanceCommand(operation: operation, scope: scope, values: values)
    }

    // MARK: mapping

    /// A local preflight refusal or the server's 403.
    private static func l09Refused(_ failure: ClubGovernanceFailure) -> Bool {
        if failure == .forbidden { return true }
        if case .rejected(let code, _) = failure, code == 403 { return true }
        return false
    }

    private static func l09Expiry(_ expiry: ClubOpsBanExpiry) -> (String?, Bool) {
        switch expiry {
        case .until(let text): return (text, false)
        case .platformPermanent: return (nil, true)
        case .unknown: return (nil, false)
        }
    }

    private static func l09Ban(_ row: ClubOpsBanRow) -> L09GovBan {
        let status: String
        switch row.status {
        case .active: status = "active"
        case .expired: status = "expired"
        case .unbanned: status = "lifted"
        }
        let expiry: (String?, Bool) = l09Expiry(row.expiry)
        let version: Int? = row.unbanSeed?["version"]?.int
        return L09GovBan(
            id: row.id,
            memberID: row.targetMemberID,
            name: row.nickname ?? "",
            platform: row.source == .platform,
            status: status,
            bannedAt: row.bannedAt ?? "—",
            until: expiry.0,
            platformPermanent: expiry.1,
            note: row.unbanReason,
            unbanVersion: version
        )
    }

    private static func l09Case(_ row: ClubOpsCaseRow) -> L09GovCase {
        let kind: String
        switch row.kind {
        case .appeal: kind = "APPEAL"
        case .report(let target): kind = "REPORT_" + target
        }
        let status: String
        switch row.status {
        case .pending: status = "pending"
        case .approved: status = "approved"
        case .rejected: status = "rejected"
        }
        return L09GovCase(id: row.id, kind: kind, reason: row.reason ?? "", submittedAt: row.submittedAt ?? "—",
                          decision: row.decisionReason, status: status)
    }
}
