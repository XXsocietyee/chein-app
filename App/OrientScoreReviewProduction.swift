import Foundation
#if canImport(QuestifyCore)
import QuestifyCore
#endif

/// Stub-ledger row 27. Builds the orient score appeal / dispute submitter from the
/// reports grant. Nil when that grant is absent, so the form stays hidden.
/// Sync, settle, purchase, and payout are not called.
@MainActor enum OrientScoreReviewProduction {
    private static var writers: [String: OrientScoreReviewWriter] = [:]

    static func make(_ context: OrientScoreReviewContext) -> (submitter: OrientScoreReviewModel.Submitter, makeKey: () -> String)? {
        guard let runtime = context.session.currentRuntimeDependencyContext,
              runtime.market == .china,
              runtime.role == "player" || runtime.role == "club",
              let grant = context.session.composition.playerWriteGrant(runtime),
              grant.reports.paths.contains(OrientScoreReviewLease.appeal),
              grant.reports.paths.contains(OrientScoreReviewLease.dispute),
              let api = context.session.regionalConfiguration?.apiConfiguration,
              let writer = open(session: context.session, score: context.score, runtime: runtime, api: api, paths: grant.reports.paths)
        else { return nil }
        let entryID = context.entryID
        let nodeID = context.nodeID
        let submitter: OrientScoreReviewModel.Submitter = { kind, reason, key in
            do {
                try await writer.submit(kind: kind, reason: reason, key: key, entryID: entryID(), nodeID: nodeID())
            } catch let outcome as OrientScoreReviewOutcome {
                throw outcome
            } catch is CancellationError {
                // It may have reached the server: the request id stays locked and is asked for again.
                throw OrientScoreReviewOutcome.unknown
            } catch {
                throw OrientScoreReviewNotSent()
            }
        }
        return (submitter, { writer.lockedKey ?? UUID().uuidString })
    }

    private static func open(session: AppSession, score: OrientSessionScore, runtime: RuntimeDependencyContext,
                             api: APIConfiguration, paths: Set<String>) -> OrientScoreReviewWriter? {
        let key = "\(runtime.session.accountID)|\(runtime.session.epoch)|\(runtime.session.namespace)|\(score.sessionID)|\(score.scope.topicID)|\(score.scope.activityID)"
        if let existing = writers[key] {
            existing.note(score)
            return existing
        }
        guard let created = try? OrientScoreReviewWriter(
            configuration: api, transport: session.runtimeHTTPTransport,
            token: { [weak session] in session?.token },
            ownerNamespace: runtime.session.namespace, accountID: runtime.session.accountID,
            role: runtime.role, score: score, grantedPaths: paths) else { return nil }
        writers[key] = created
        return created
    }
}

/// Nothing was sent. The form prints an error's description, so this one is a line for the player, not a system text.
struct OrientScoreReviewNotSent: LocalizedError {
    var errorDescription: String? { W8Text.t("没有提交成功，刷新后再试", "Not sent. Refresh and try again.") }
}

/// Passed into `OrientScoreReviewFactory.makeSubmitter`. The entry id is read at send time.
@MainActor struct OrientScoreReviewContext {
    let session: AppSession
    let score: OrientSessionScore
    let entryID: () -> Int?
    /// PLY-25-5: MP 申诉漏记任务 node id, read at send time. Used only when no ledger row is chosen.
    var nodeID: () -> Int? = { nil }
}

/// The stops a player can name in 申诉漏记任务: the ones their own play shows, with the `nodeId` the scoring service takes.
@MainActor enum OrientScoreStops {
    /// The open play when there is one, else one read of the same play. Nil without an answer.
    static func read(session: AppSession, topicID: Int, activityID: Int) async -> [OrientScoreStop]? {
        let scope: PlaySessionScope = activityID > 0 ? .activity(activityID) : .topic(topicID)
        if let open = session.playExperience(for: scope)?.snapshot { return list(open, topicID: topicID) }
        guard let snapshot = try? await session.playReader(for: scope).playSession() else { return nil }
        return list(snapshot, topicID: topicID)
    }

    /// A stop the play still hides stays out. One without a name for players is counted: 第 2 站.
    static func list(_ snapshot: PlaySnapshot, topicID: Int) -> [OrientScoreStop]? {
        if let named = snapshot.result.topicID, named != topicID { return nil }
        return snapshot.visibleNodes.enumerated().map { index, node in
            OrientScoreStop(id: node.id, name: node.playerName ?? W8Text.t("第 \(index + 1) 站", "Stop \(index + 1)"))
        }
    }
}
