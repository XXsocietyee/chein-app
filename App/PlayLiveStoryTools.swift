import CheinDesign
import L19Games
import SwiftUI
#if canImport(QuestifyCore)
import QuestifyCore
#endif

/// The story tools of the live play page's menu (`PlayLiveTools`): what they know about one run, and their wrappers.
/// Every page is the app's existing view on the coordinator `AppSession` already makes for the full play page.
@MainActor @Observable final class PlayLiveStoryRun {
    /// The player's own game of this activity (角色, 站点任务, 提示). Nil for a play without an activity.
    @ObservationIgnored private(set) var player: PlayPlayerGameCoordinator?

    /// The server has answered with this player's game, or a command of an earlier visit still waits for its result.
    var hasPlayerGame: Bool {
        guard let player else { return false }
        return (player.projection != nil && player.hasCurrentProjection) || player.pending != nil
    }

    /// Once per read of the play, as `PlayLiveToolsRun.look`: asks only for what has not answered yet, with the reads
    /// the hosted pages make themselves.
    func look(session: AppSession, scope: PlaySessionScope) {
        player = session.playPlayer(scope: scope)
        if let player, player.projection == nil, player.phase != "loading" { Task { await player.load() } }
    }
}

/// 本局线索 of a run with a player game: the game page with the player's commands; 线索册 stands in the bar while it holds something.
struct PlayLiveCluesPage: View {
    let player: PlayPlayerGameCoordinator
    let device: (Int) -> PlayDeviceCaptureCoordinator
    let book: AnyView?

    var body: some View {
        PlayPlayerSessionView(model: player, deviceModel: device)
            .toolbar {
                if let book {
                    ToolbarItem(placement: .topBarTrailing) {
                        NavigationLink { book } label: { Text("play.clues.title") }
                            .accessibilityIdentifier("play.live.clues.book")
                    }
                }
            }
    }
}
