import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

extension OrientSessionFailure {
    /// True when the scoring service itself said no, so nothing was written. It answers a refusal (past the deadline, one
    /// already open, round not ended, tasks in review) with HTTP 200, `code` 500 and its own `errorCode`. Same rule as MP
    /// `orient-score-view.js` `rejected`. A 5xx without such a code stays unknown.
    var refusedByScoring: Bool {
        let named = errorCode ?? err ?? ""
        if named.hasPrefix("ORIENT_") || named.hasPrefix("FORBIDDEN") { return true }
        if let status = httpStatus { return (400..<500).contains(status) }
        if let code { return (400..<500).contains(code) }
        return false
    }
}

/// Owner-approved orient score appeal and dispute.
/// The request id stays locked until a confirmed 2xx or a refusal (`refusedByScoring`). An unknown outcome,
/// including a transport failure after the request is built, keeps that id and
/// re-reads `api/orient/scoring/receipt`. This type does not call sync, settle,
/// purchase, or payout, and it does not report success without a matching record.
@MainActor public final class OrientScoreReviewWriter {
    public static let appealPath = "api/orient/scoring/appeal"
    public static let disputePath = "api/orient/scoring/dispute"
    public static let receiptPath = "api/orient/scoring/receipt"

    private let service: OrientSessionService
    private let token: () -> String?
    private let owner: OrientSessionRecoveryOwner
    private struct Saved {
        let pending: OrientSessionPending
        var built = false
    }

    private var score: OrientSessionScore
    private var saved: Saved?

    public var lockedKey: String? { saved?.pending.key }

    public init(configuration: APIConfiguration, transport: any HTTPTransport, token: @escaping () -> String?,
                ownerNamespace: String, accountID: Int, role: String, score: OrientSessionScore,
                grantedPaths: Set<String>) throws {
        guard grantedPaths.contains(Self.appealPath), grantedPaths.contains(Self.disputePath),
              grantedPaths.contains(where: { $0.hasSuffix("/sync") || $0.hasSuffix("/settle") || $0.contains("purchase") || $0.contains("payout") }) == false
        else { throw APIError.invalidConfiguration }
        self.service = OrientSessionService(configuration: configuration, transport: transport, contract: .currentC6)
        self.token = token
        self.owner = try OrientSessionRecoveryOwner(namespace: ownerNamespace, accountID: accountID, role: role)
        self.score = score
    }

    /// A later score read can open a dispute after the round ends. It does not replace a locked id.
    public func note(_ score: OrientSessionScore) {
        guard score.sessionID == self.score.sessionID, score.scope == self.score.scope else { return }
        self.score = score
    }

    public func submit(kind: OrientScoreReviewModel.Kind, reason: String, key: String, entryID: Int?, nodeID: Int? = nil) async throws {
        if let saved {
            guard saved.pending.key == key else { throw OrientScoreReviewOutcome.unknown }
            // The locked request keeps its own text. When the player has changed theirs since, only the earlier one can be
            // on the server, so this one is never reported as sent.
            let same = try operation(kind: kind, reason: reason, entryID: entryID, nodeID: nodeID) == saved.pending.operation
            if try await confirmed(saved.pending) {
                self.saved = nil
            } else {
                do {
                    try await transmit(saved.pending)
                } catch OrientScoreReviewOutcome.rejected(_) where !same {
                    throw OrientScoreReviewOutcome.rejected(W8Text.t("这次的内容还没有提交，请再提交一次", "This wasn't sent yet. Submit it again."))
                }
            }
            guard same else {
                throw OrientScoreReviewOutcome.rejected(W8Text.t("上一次的内容已提交，这次的没有提交", "Your earlier text was submitted. This one was not."))
            }
            return
        }
        let pending = try makePending(kind: kind, reason: reason, key: key, entryID: entryID, nodeID: nodeID)
        try await transmit(pending)
    }

    /// What the player asks for, before any check against the ledger. Nil when an appeal names neither an entry nor a stop.
    private func operation(kind: OrientScoreReviewModel.Kind, reason: String, entryID: Int?, nodeID: Int?) throws -> OrientSessionOperation? {
        let text = try OrientSessionScoreReason.normalized(reason)
        switch kind {
        case .appeal:
            // MP submitReview: a selected ledger row wins; otherwise the 漏记任务 node id.
            if let entryID, entryID > 0 {
                return .appeal(sessionID: score.sessionID, entryID: entryID, nodeID: nil, reason: text)
            }
            guard let nodeID, nodeID > 0 else { return nil }
            return .appeal(sessionID: score.sessionID, entryID: nil, nodeID: nodeID, reason: text)
        case .dispute:
            return .dispute(sessionID: score.sessionID, reason: text)
        }
    }

    private func makePending(kind: OrientScoreReviewModel.Kind, reason: String, key: String, entryID: Int?, nodeID: Int?) throws -> OrientSessionPending {
        guard let asked = try operation(kind: kind, reason: reason, entryID: entryID, nodeID: nodeID) else {
            throw OrientScoreReviewOutcome.rejected(W8Text.t("请选择一条计分记录", "Choose a score entry"))
        }
        if case .appeal(_, let entry?, _, _) = asked, !timelineEntryIDs().contains(entry) {
            throw OrientScoreReviewOutcome.rejected(W8Text.t("请选择一条计分记录", "Choose a score entry"))
        }
        if kind == .dispute, score.status != 1, score.status != 2 {
            throw OrientScoreReviewOutcome.rejected(W8Text.t("对局结束后才能提交争议", "A dispute can be sent after the round ends"))
        }
        return try OrientSessionPending(owner: owner, scope: score.scope, key: key, operation: asked)
    }

    private func transmit(_ pending: OrientSessionPending) async throws {
        guard let token = token(), AuthRequestBuilder.isValidToken(token) else {
            if saved?.built == true { throw OrientScoreReviewOutcome.unknown }
            saved = nil
            throw APIError.unauthorized
        }
        saved = Saved(pending: pending, built: true)
        do {
            let receipt = try await service.write(pending, token: token)
            guard case .review(let review) = receipt, review.record.matches(pending) else {
                try await finishUnknown(pending)
                return
            }
            saved = nil
        } catch let outcome as OrientScoreReviewOutcome {
            throw outcome
        } catch let failure as OrientSessionFailure where failure.refusedByScoring {
            saved = nil
            // The server's own sentence on a Chinese page when it is one for players; our line everywhere else.
            let said = W8Text.isChinese ? PlayerSafeMessage.display(failure.message) : nil
            throw OrientScoreReviewOutcome.rejected(said ?? Self.refusalLine(failure))
        } catch is CancellationError {
            throw CancellationError()
        } catch {
            try await finishUnknown(pending)
        }
    }

    /// Receipt re-read. A matching record is the only unknown-path success. Anything else stays locked.
    private func finishUnknown(_ pending: OrientSessionPending) async throws {
        if try await confirmed(pending) {
            saved = nil
            return
        }
        throw OrientScoreReviewOutcome.unknown
    }

    private func confirmed(_ pending: OrientSessionPending) async throws -> Bool {
        guard let token = token(), AuthRequestBuilder.isValidToken(token) else { return false }
        do {
            let receipt = try await service.scoringReviewReceipt(pending, token: token)
            guard case .review(let review) = receipt else { return false }
            return review.record.matches(pending)
        } catch is CancellationError {
            throw CancellationError()
        } catch {
            return false
        }
    }

    private func timelineEntryIDs() -> Set<Int> {
        var ids: Set<Int> = []
        for row in score.timeline {
            guard case .object(let fields) = row, let id = fields["entryId"]?.exactInteger, id > 0 else { continue }
            ids.insert(id)
        }
        return ids
    }

    /// Our own line for a refusal, by the server's code.
    private static func refusalLine(_ failure: OrientSessionFailure) -> String {
        switch failure.errorCode ?? failure.err {
        case "ORIENT_WINDOW_CLOSED": return W8Text.t("已超过提交期限", "The deadline has passed")
        case "ORIENT_ALREADY_OPEN": return W8Text.t("已有一条申请在处理中", "One request is already being reviewed")
        default: return W8Text.t("服务器没有接受这次提交。", "The server did not accept this.")
        }
    }
}
