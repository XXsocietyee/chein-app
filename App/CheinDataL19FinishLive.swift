import Foundation
import CheinRoute
import L19Games
#if canImport(QuestifyCore)
import QuestifyCore
#endif

/// L07: the play-session result from the server run report (`GET /api/play/player-journey/report`, the read the
/// old settle page used, projected by `PlayerJourneyProjection.report`). Read only; the same run reads the same on
/// every device. `earnedXp` is taken only when the report carries it (topic_completion_xp_award), never estimated.
@MainActor final class L19FinishLive: L19FinishRecordData {
    private weak var session: AppSession?

    init(session: AppSession) {
        self.session = session
    }

    func l19FinishRecord(scope: L19PlayScope) async -> CheinLoad<L19FinishRecord> {
        guard let session, let token = session.token, AuthRequestBuilder.isValidToken(token),
              let source = session.composition.playerJourneySource() else { return .empty }
        var run = JourneyRunScope()
        switch scope {
        case .activity(let id): run.activityID = String(id)
        case .topic(let id): run.topicID = String(id)
        }
        let envelope: JourneyEnvelope
        do {
            envelope = try await source.report(activityID: run.activityID, topicID: run.topicID, runID: nil, token: token)
        } catch {
            return .failed(message: "")
        }
        switch PlayerJourneyProjection.report(envelope, scope: run) {
        case .ready(let report):
            return .loaded(Self.record(report, xp: Self.earnedXP(envelope.dataJSON), solved: Self.solvedStops(envelope.dataJSON)))
        case .failed, .loading:
            return .failed(message: "")
        case .auth, .gone, .denied, .missing:
            return .empty
        }
    }

    static func record(_ report: JourneyReport, xp: Int?, solved: Set<String> = []) -> L19FinishRecord {
        let outcome: L19FinishRecord.Outcome
        switch report.result {
        case .legitimate: outcome = .cleared
        case .assisted: outcome = .assisted
        case .ended: outcome = .ended
        case .inProgress, .notStarted, nil: outcome = report.finished ? .ended : .inProgress
        }
        let stamps = report.nodes.map { node in
            L19FinishStamp(id: node.id, name: text(node.name) ?? "", way: way(node, solved: solved),
                           score: node.score.map { max(0, $0) })
        }.filter { !$0.name.isEmpty }
        return L19FinishRecord(
            outcome: outcome,
            dateText: text(report.dateLabel),
            stationsText: text(report.nodesText),
            elapsedText: text(report.elapsedText),
            score: report.score,
            rank: report.rank,
            earnedXP: xp,
            medalName: text(report.medalName),
            endingQuote: text(report.endingQuote),
            stamps: stamps,
            topicID: report.topicID.flatMap { Int($0) }.flatMap { $0 > 0 ? $0 : nil }
        )
    }

    /// 看了答案 / 跳过 from the report's own mode, 解开 only where the server says SOLVED (MP finish-result.js `recapRows`).
    private static func way(_ node: JourneyNodeRow, solved: Set<String>) -> L19FinishStamp.Way? {
        switch node.mode {
        case .revealed: return .revealed
        case .skipped: return .skipped
        case nil: return solved.contains(node.id) ? .solved : nil
        }
    }

    /// The stops the report calls SOLVED. The shared report model keeps only the two assisted modes.
    static func solvedStops(_ data: Data?) -> Set<String> {
        guard let data, let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { return [] }
        let object = (root["data"] as? [String: Any]) ?? root
        let rows = (object["nodes"] as? [Any] ?? []).compactMap { $0 as? [String: Any] }
        return Set(rows.compactMap { (row: [String: Any]) -> String? in
            guard row["completionMode"] as? String == "SOLVED" else { return nil }
            if let id = row["nodeId"] as? String { return id }
            return (row["nodeId"] as? NSNumber)?.stringValue
        })
    }

    /// `earnedXp` on the report object, a non-negative integer only.
    static func earnedXP(_ data: Data?) -> Int? {
        guard let data, let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { return nil }
        let object = (root["data"] as? [String: Any]) ?? root
        guard let number = object["earnedXp"] as? NSNumber, CFGetTypeID(number) != CFBooleanGetTypeID() else { return nil }
        let value = number.doubleValue
        guard value.isFinite, value >= 0, value == value.rounded(), value < 1e9 else { return nil }
        return Int(value)
    }

    private static func text(_ value: String?) -> String? {
        guard let trimmed = value?.trimmingCharacters(in: .whitespacesAndNewlines), !trimmed.isEmpty else { return nil }
        return trimmed
    }
}

@MainActor enum L19FinishLiveRegistration {
    static func register(_ session: AppSession) {
        CheinData.register(L19FinishRecordData.self, L19FinishLive(session: session))
    }
}
