import SwiftUI
#if canImport(QuestifyCore)
import QuestifyCore
#endif

/// mp-journey r3: MP 游玩工具 `loadSessionStats` (`pages/play/utils/play-hud-overlays.js`). Reads
/// `GET /api/orient/scoring/session/{id}` and then the optional `/leaderboard` with the same c6 service and live token as
/// the 本局成绩 page (`CloudB3SessionBridge.orientRoundsLoader`, `OrientScoreBoardRead`). A nil result hides the rows
/// (scoring off for this round, MP `ORIENT_SCORING_DISABLED` / `ORIENT_SCORING_NOT_APPLICABLE`).
typealias PlayToolsSessionStatsLoader = (_ sessionID: Int, _ scope: OrientSessionScope) async -> PlayToolsSessionStats?

@MainActor enum PlayToolsSessionStatsRead {
    static func make(session: AppSession) -> PlayToolsSessionStatsLoader? {
        guard let configuration = session.regionalConfiguration?.apiConfiguration else { return nil }
        let service = OrientSessionService(configuration: configuration, transport: session.runtimeHTTPTransport, contract: .currentC6)
        let access = session.squareGovernanceAccess()
        return { sessionID, scope in
            guard let token = access.token, AuthRequestBuilder.isValidToken(token) else { return .failed }
            let score: OrientSessionScore
            do {
                score = try await service.score(sessionID: sessionID, scope: scope, token: token)
            } catch {
                return PlayToolsSessionStats.hidesRows(for: error) ? nil : .failed
            }
            let board = try? await service.leaderboard(sessionID: sessionID, token: token)
            return PlayToolsSessionStats.project(score: score, board: board)
        }
    }
}

/// MP `openScoreOverlay`: the same two reads, projected into the full 本局成绩 screen. Nil = 成绩暂时没有读到.
typealias PlayScoreScreenLoader = (_ sessionID: Int, _ scope: OrientSessionScope, _ done: Int?, _ nodes: Int?) async -> PlayScoreScreen?

extension PlayToolsSessionStatsRead {
    static func makeScreen(session: AppSession) -> PlayScoreScreenLoader? {
        guard let configuration = session.regionalConfiguration?.apiConfiguration else { return nil }
        let service = OrientSessionService(configuration: configuration, transport: session.runtimeHTTPTransport, contract: .currentC6)
        let access = session.squareGovernanceAccess()
        return { sessionID, scope, done, nodes in
            guard let token = access.token, AuthRequestBuilder.isValidToken(token),
                  let score = try? await service.score(sessionID: sessionID, scope: scope, token: token) else { return nil }
            let board = try? await service.leaderboard(sessionID: sessionID, token: token)
            return PlayScoreScreen.project(score: score, board: board, done: done, nodes: nodes)
        }
    }
}

private struct PlayScoreScreenLoaderKey: EnvironmentKey {
    static let defaultValue: PlayScoreScreenLoader? = nil
}

private struct PlayToolsSessionStatsLoaderKey: EnvironmentKey {
    static let defaultValue: PlayToolsSessionStatsLoader? = nil
}

/// MP `openBoard` orient branch: the 同行者榜 read for a city-orientation round (`OrientScoreBoardRead`).
private struct PlayOrientBoardLoaderKey: EnvironmentKey {
    static let defaultValue: ((Int) async throws -> OrientSessionLeaderboard)? = nil
}

extension EnvironmentValues {
    var playScoreScreenLoader: PlayScoreScreenLoader? {
        get { self[PlayScoreScreenLoaderKey.self] }
        set { self[PlayScoreScreenLoaderKey.self] = newValue }
    }
    var playToolsSessionStatsLoader: PlayToolsSessionStatsLoader? {
        get { self[PlayToolsSessionStatsLoaderKey.self] }
        set { self[PlayToolsSessionStatsLoaderKey.self] = newValue }
    }
    var playOrientBoardLoader: ((Int) async throws -> OrientSessionLeaderboard)? {
        get { self[PlayOrientBoardLoaderKey.self] }
        set { self[PlayOrientBoardLoaderKey.self] = newValue }
    }
}

