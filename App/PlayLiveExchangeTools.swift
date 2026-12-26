import CheinDesign
import L19Games
import SwiftUI
#if canImport(QuestifyCore)
import QuestifyCore
#endif

/// The tools of a run that concern the other teams (`PlayLiveTools.swift` lists them, `L19LiveTools.swift` draws the rows).
/// Every page is the app's existing view on its existing coordinator. A row stands only after the server's answer for
/// this run names what its page shows.
extension PlayLiveTools {
    // MARK: 物资交换

    /// Only while the team's run names another team or an exchange.
    func tradeTool(_ run: PlayLiveToolsRun) -> L19LiveTool? {
        guard run.exchange.hasTrade else { return nil }
        return L19LiveTool(id: .trade, title: Self.words("playTeam.trade"), symbol: "arrow.left.arrow.right")
    }

    func tradePage(_ session: AppSession, _ run: PlayLiveToolsRun) -> AnyView? {
        AnyView(PlayLiveTradePage(page: run.exchange.team, imageReader: session.journeyNarrativeImageReader))
    }
}

/// What these tools know about one run. `look` is called once per read of the play and asks again, because offers
/// appear while the run goes on. The reads are the ones the hosted views make themselves.
@MainActor @Observable final class PlayLiveExchangeRun {
    /// The team's state of the run (`GET api/game/session/view`), shared with the exchange page.
    let team = PlayTeamBackpackPage()
    @ObservationIgnored private var tradeSeen = false

    /// A failed read keeps the row, and the page says what failed.
    var hasTrade: Bool {
        switch team.read {
        case .loaded(let snapshot):
            let trade = snapshot.trade
            tradeSeen = !trade.tradeTargets.isEmpty || !trade.tradeRows.isEmpty
        case .hidden: tradeSeen = false
        case .failed: break
        }
        return tradeSeen
    }

    /// Called while a view draws: nothing observed is written before the task runs.
    func look(session: AppSession, scope: PlaySessionScope, snapshot: PlaySnapshot) {
        let gap = PlayRuntimeGapBridge.binding(session: session, scope: scope, topicID: snapshot.result.topicID)
        if case .activity = scope { Task { await team.reload(gap) } }
    }
}

/// `PlayTeamBackpackSections` with its host, as `PlayThemeBackpackView` mounts them: the team's things, the hints of its
/// tasks, the other teams, the exchanges and their preview.
@MainActor private struct PlayLiveTradePage: View {
    let page: PlayTeamBackpackPage
    let imageReader: (any RetainedPublicImageReading)?
    @Environment(\.playRuntimeGap) private var runtimeGap
    @Environment(\.cheinLang) private var lang

    var body: some View {
        List {
            if case .hidden = page.read {
                CYEmptyState(systemImage: "arrow.left.arrow.right",
                             verbatimTitle: CheinCopy(zh: "现在没有可以交换的队伍", en: "No team to exchange with right now").text(lang))
                    .listRowBackground(Color.clear)
                    .accessibilityIdentifier("play.live.trade.none")
            }
            PlayTeamBackpackSections(page: page, imageReader: imageReader)
        }
        .modifier(PlayTeamBackpackHost(page: page))
        .scrollContentBackground(.hidden)
        .background(CYColor.bgPage)
        .refreshable { await page.reload(runtimeGap) }
        .cyPageTitle("playTeam.trade")
        .accessibilityIdentifier("play.live.trade")
    }
}
