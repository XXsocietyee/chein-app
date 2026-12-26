import L19Games
import MapKit
import SwiftUI

// games-1226 S: hints, report and a refused arrival on the live stop sheet (CheinUI `L19LiveStopSheet`, a plain stop).
// Everything shown here is an existing view on the run's own coordinator: `PlayHelpLadderPanel` with the team pool,
// `PlayReportIssueSheet`, `PlayArrivalFailureSection` and `PlayGuardAppealSection`. No request of its own.

/// Builds the hosted views for one stop and keeps the ladder it read, so opening 提示 does not read it a second time.
@MainActor final class PlayLiveStopHelp {
    /// The live data's instance. `L19GamesUsage` wraps the live data and only forwards what it names; the extension at
    /// the end of this file answers the new requirements through this.
    private(set) static weak var current: PlayLiveStopHelp?
    private weak var session: AppSession?
    private var stop: PlayLiveStopLadder?

    init(session: AppSession) {
        self.session = session
        Self.current = self
    }

    /// The server's own answer for this stop (`help.enabled`), read as the station page reads it when it opens.
    func offersHelp(scope: PlaySessionScope, nodeID: Int) async -> Bool {
        guard let stop = ladder(scope: scope, nodeID: nodeID) else { return false }
        if await stop.load() { return true }
        // A read that failed says nothing about the help: without this 提示 stayed away until the stop was opened again.
        for pause in PlayCheckRuntimeLoader.pauses {
            guard stop.help?.readFailed == true else { return false }
            do { try await Task.sleep(for: pause) } catch { return false }
            if await stop.load() { return true }
        }
        return false
    }

    func helpPage(scope: PlaySessionScope, nodeID: Int, changed: @escaping () -> Void, close: @escaping () -> Void) -> AnyView? {
        guard let stop = ladder(scope: scope, nodeID: nodeID) else { return nil }
        return AnyView(PlayLiveStopHelpPage(stop: stop, changed: changed, close: close))
    }

    /// Nil while there is nothing to say: no refused arrival at this stop and no appeal kept for it.
    func refusedArrival(scope: PlaySessionScope, nodeID: Int, ways: L19RefusedArrivalWays) -> AnyView? {
        guard let session, let runtime = session.playExperience(for: scope) else { return nil }
        let refused = runtime.arrivalFailure?.nodeID == nodeID
        // Reads the saved appeal of this run only; the server is asked by the appeal host.
        let flow = session.playerGapService.flatMap {
            PlayGuardAppealFlow(service: $0, store: PlayCreatorTailDefaultsStore(), session: PlayGuardAppealHost.sessionKey(scope))
        }
        guard refused || flow?.entry?.reference.nodeID == String(nodeID) else { return nil }
        return AnyView(PlayLiveRefusedArrival(runtime: runtime, nodeID: nodeID, ways: ways, saved: flow))
    }

    func reportSheet(scope: PlaySessionScope, nodeID: Int, close: @escaping () -> Void) -> AnyView? {
        guard let session, let runtime = session.playExperience(for: scope) else { return nil }
        // The sheet keeps the first context it gets, so a read that runs meanwhile changes nothing in it.
        return AnyView(PlayReportIssueSheet(client: CityRetentionBridge.client(for: session),
                                            context: PlayReportIssueContext(snapshot: runtime.snapshot, nodeID: nodeID), onClose: close))
    }

    private func ladder(scope: PlaySessionScope, nodeID: Int) -> PlayLiveStopLadder? {
        guard nodeID > 0, let session, let runtime = session.playExperience(for: scope) else { return nil }
        if let stop, stop.runtime === runtime, stop.nodeID == nodeID { return stop }
        let next = PlayLiveStopLadder(runtime: runtime, nodeID: nodeID, artworkHosts: session.playKitArtworkHosts) { [weak session] in
            // As `PlayLiveStationPage`: nil unless this is a team run and the pool is served.
            session?.teamPoolHint(topicID: runtime.snapshot?.result.topicID, nodeID: nodeID, runTeamID: runtime.snapshot?.result.teamID)
        }
        stop = next
        return next
    }
}

/// The help ladder and the team pool of one stop, read the way `PlayExperienceNodeView.loadHelp` reads them.
@MainActor @Observable final class PlayLiveStopLadder {
    let runtime: PlayExperienceCoordinator
    let nodeID: Int
    let artworkHosts: Set<String>
    private(set) var help: PlayHelpLadderModel?
    private(set) var teamPool: TeamPoolHintModel?
    /// A read has ended, with or without a ladder.
    private(set) var settled = false
    @ObservationIgnored private let makeTeamPool: () -> TeamPoolHintModel?
    @ObservationIgnored private var client: PlayHelpClient?
    @ObservationIgnored private var reading: Task<Void, Never>?

    init(runtime: PlayExperienceCoordinator, nodeID: Int, artworkHosts: Set<String>, makeTeamPool: @escaping () -> TeamPoolHintModel?) {
        self.runtime = runtime; self.nodeID = nodeID; self.artworkHosts = artworkHosts; self.makeTeamPool = makeTeamPool
    }

    /// A failed read keeps the panel: it says so and has its own retry.
    var panel: PlayHelpLadderModel? {
        guard let help, help.enabled || help.readFailed else { return nil }
        return help
    }

    /// True when the server offers help here. A ladder belongs to one read of the run: after a new read it drops every
    /// reply, so it is read again then, and only then.
    @discardableResult func load() async -> Bool {
        defer { settled = true }
        guard let snapshot = runtime.snapshot, let node = snapshot.visibleNodes.first(where: { $0.id == nodeID }),
              !snapshot.isDone(node), !snapshot.isLocked(node), let next = runtime.helpClient(nodeID: nodeID) else { return false }
        if let help, let client, client.identity == next.identity, client.isCurrent(), !help.readFailed {
            if help.loaded { await teamPool?.load() } else { await reading?.value }
            return self.help?.enabled == true
        }
        if teamPool == nil { teamPool = makeTeamPool() }
        let fresh = PlayHelpLadderModel(client: next, store: PlayHelpDefaultsRequestStore.shared)
        client = next
        help = fresh
        let pool = teamPool
        // Not tied to the view that asked: the sheet's own refresh would cancel it and read as "no network".
        let read = Task { await fresh.load(); await pool?.load() }
        reading = read
        await read.value
        return help?.enabled == true
    }

    /// Free directions to the stop in Maps, as on the station page; nil without a place.
    var openDirections: (() -> Void)? {
        guard let node = runtime.snapshot?.visibleNodes.first(where: { $0.id == nodeID }),
              let latitude = node.latitude, let longitude = node.longitude else { return nil }
        let name = node.name
        return {
            let item = MKMapItem(placemark: MKPlacemark(coordinate: CLLocationCoordinate2D(latitude: latitude, longitude: longitude)))
            item.name = name
            item.openInMaps(launchOptions: [MKLaunchOptionsDirectionsModeKey: MKLaunchOptionsDirectionsModeWalking])
        }
    }

    /// Help rows the player has opened; one more means the run's score or points moved.
    var openedRows: Int { help?.rows.filter { $0.content != nil || $0.state == .review }.count ?? 0 }
}

/// 提示 for a plain stop: the station page's `PlayHelpLadderPanel`, same model, costs and questions.
@MainActor private struct PlayLiveStopHelpPage: View {
    let stop: PlayLiveStopLadder
    let changed: () -> Void
    let close: () -> Void

    var body: some View {
        // A container that is always there: the read and the change checks never sit on a view that draws nothing.
        ZStack {
            if let help = stop.panel {
                PlayHelpLadderPanel(model: help, teamPool: stop.teamPool, approvedArtworkHosts: stop.artworkHosts,
                                    analyticsNodeID: stop.nodeID, openDirections: stop.openDirections, showsClose: true, close: close)
                    .id(ObjectIdentifier(help))
            } else if stop.settled {
                waiting {
                    CYEmptyState(systemImage: "lightbulb", "mp.common.loadFailed", actionTitle: "mp.common.reload",
                                 actionIdentifier: "play.live.help.reload", action: { Task { await stop.load() } })
                }
            } else {
                waiting {
                    CYSkeleton(variant: .detail, label: "playx.loading")
                        .padding()
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                }
            }
        }
        .task(id: stop.runtime.interactionContext) { await stop.load() }
        .onChange(of: stop.openedRows) { old, new in if new > old { changed() } }
        .onChange(of: stop.teamPool?.hint) { _, hint in if hint != nil { changed() } }
        .onChange(of: stop.teamPool?.isNodeSolvedByTeam == true, initial: true) { _, solved in if solved { changed() } }
        // The server settled the skip (0 points): back to the stop, which reads the run again.
        .onChange(of: stop.help?.skipped == true) { _, skipped in if skipped { changed(); close() } }
        .onChange(of: stop.teamPool?.skipResult) { _, skipped in if skipped != nil { changed(); close() } }
    }

    /// Before the ladder is there: the same title and Close as the ladder's own sheet.
    private func waiting(@ViewBuilder _ content: () -> some View) -> some View {
        VStack(spacing: 0) {
            CYSheetHeader(title: Text("playHelp.title"), style: .automatic, onClose: close)
            content()
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .presentationDetents([.medium, .large])
    }
}

/// Under a refused arrival: the reason and the next step, the approved replacement stop, and the appeal with its own
/// check-again. Laid out in a stack, as on the city orientation punch sheet.
@MainActor private struct PlayLiveRefusedArrival: View {
    let runtime: PlayExperienceCoordinator
    let nodeID: Int
    let ways: L19RefusedArrivalWays
    @State private var appeal: PlayGuardAppealHost

    /// `saved` draws a kept appeal at once, so the loader below always sits on something that is drawn.
    init(runtime: PlayExperienceCoordinator, nodeID: Int, ways: L19RefusedArrivalWays, saved: PlayGuardAppealFlow?) {
        self.runtime = runtime; self.nodeID = nodeID; self.ways = ways
        let host = PlayGuardAppealHost()
        host.flow = saved
        _appeal = State(initialValue: host)
    }

    private var failure: PlayArrivalFailure? {
        runtime.arrivalFailure?.nodeID == nodeID ? runtime.arrivalFailure : nil
    }

    var body: some View {
        VStack(alignment: .leading, spacing: CYSpacing.md) {
            if let failure {
                PlayArrivalFailureSection(failure: failure, onRelocate: ways.arriveAgain, onScan: ways.scan,
                                          onRefresh: ways.refresh, onOpenNode: ways.openStation)
            }
            PlayGuardAppealSection(scope: runtime.scope, nodeID: nodeID, reference: failure?.guardReference, host: appeal)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .playGuardAppealHost(appeal, scope: runtime.scope, reference: failure?.guardReference)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("play.live.refusedArrival")
    }
}

extension PlayReportIssueContext {
    /// The stop the player has open, which need not be the run's current one.
    init(snapshot: PlaySnapshot?, nodeID: Int) {
        runID = snapshot?.route?.sessionID ?? snapshot?.result.routeState?.sessionID
        topicID = snapshot?.result.topicID
        chapterID = snapshot?.visibleNodes.first { $0.id == nodeID }?.chapterID
        self.nodeID = nodeID
    }
}

/// `L19GamesUsage` is the registered data and wraps the live one; without these the protocol's defaults would answer.
extension L19GamesUsage {
    func l19OffersHelp(scope: L19PlayScope, stationID: Int) async -> Bool {
        await PlayLiveStopHelp.current?.offersHelp(scope: scope.playSession, nodeID: stationID) ?? false
    }

    func l19StopHelp(scope: L19PlayScope, stationID: Int, changed: @escaping () -> Void, close: @escaping () -> Void) -> AnyView? {
        PlayLiveStopHelp.current?.helpPage(scope: scope.playSession, nodeID: stationID, changed: changed, close: close)
    }

    func l19RefusedArrival(scope: L19PlayScope, stationID: Int, ways: L19RefusedArrivalWays) -> AnyView? {
        PlayLiveStopHelp.current?.refusedArrival(scope: scope.playSession, nodeID: stationID, ways: ways)
    }

    func l19ReportIssue(scope: L19PlayScope, stationID: Int, close: @escaping () -> Void) -> AnyView? {
        PlayLiveStopHelp.current?.reportSheet(scope: scope.playSession, nodeID: stationID, close: close)
    }
}

extension L19PlayScope {
    var playSession: PlaySessionScope {
        switch self {
        case .activity(let id): return .activity(id)
        case .topic(let id): return .topic(id)
        }
    }
}
