import CheinDesign
import CheinRoute
import CoreLocation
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
        CheinData.register(L19StopTaskData.self, self)
    }

    /// The server's own answer for this stop (`help.enabled`), read as the station page reads it when it opens.
    func offersHelp(scope: PlaySessionScope, nodeID: Int) async -> Bool {
        guard let stop = ladder(scope: scope, nodeID: nodeID) else { return false }
        if await stop.load() { return true }
        // The ladder is off for this stop: the hints its author wrote, when the server sends them open.
        if stop.openHints != nil { return true }
        // A read that failed says nothing about the help: without this 提示 stayed away until the stop was opened again.
        for pause in PlayCheckRuntimeLoader.pauses {
            guard stop.help?.readFailed == true else { return false }
            do { try await Task.sleep(for: pause) } catch { return false }
            if await stop.load() { return true }
            if stop.openHints != nil { return true }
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
    /// The last read that got an answer said the ladder is off. Kept while the next read runs.
    private(set) var ladderOff = false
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
        if help === fresh, !fresh.readFailed { ladderOff = fresh.loaded && !fresh.enabled }
        return help?.enabled == true
    }

    /// The stop's own hints without the ladder (mini-program `useHint`), only those the server sends open and free.
    /// A hint that costs points or score is a request; those stay with the station page.
    var openHints: [String]? {
        guard ladderOff, let snapshot = runtime.snapshot, snapshot.result.mode == 1,
              let node = snapshot.visibleNodes.first(where: { $0.id == nodeID }), !snapshot.isDone(node), !snapshot.isLocked(node),
              let extra = runtime.extras[nodeID] else { return nil }
        let hints = PlayLiveStopRules.openHints(first: extra.hint1, second: extra.hint2, locked: extra.hintLocked == true, scored: extra.puzzleScoring == true)
        return hints.isEmpty ? nil : hints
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
            } else if let hints = stop.openHints {
                PlayLiveOpenHints(hints: hints, close: close)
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

/// The hints the author wrote for the stop, one at a time.
@MainActor private struct PlayLiveOpenHints: View {
    let hints: [String]
    let close: () -> Void
    @State private var opened = 1

    var body: some View {
        VStack(spacing: 0) {
            CYSheetHeader(title: Text("playHelp.title"), style: .automatic, onClose: close)
            ScrollView {
                VStack(alignment: .leading, spacing: CYSpacing.md) {
                    ForEach(Array(hints.prefix(opened).enumerated()), id: \.offset) { _, hint in
                        Text(verbatim: hint).cyText(.body).foregroundStyle(CYColor.textPrimary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    if opened < hints.count {
                        CYPillButton("playx.hints.requestCount \(opened + 1) \(hints.count)", style: .secondary) {
                            opened += 1
                            AccessibilityNotification.Announcement(hints[opened - 1]).post()
                        }
                        .accessibilityIdentifier("play.live.hints.next")
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding()
            }
        }
        .presentationDetents([.medium, .large])
        .accessibilityIdentifier("play.live.openHints")
    }
}

// MARK: What the stop asks for (games wave 6)

/// The decisions of the views below, apart from them so that a test can read them.
enum PlayLiveStopRules {
    static func openHints(first: String?, second: String?, locked: Bool, scored: Bool) -> [String] {
        guard !locked, !scored else { return [] }
        return [first, second].compactMap { text($0) }
    }

    /// Whole seconds until the server takes an answer again; 0 when it does now.
    static func wait(until: Date?, now: Date) -> Int {
        guard let until else { return 0 }
        return max(0, Int(ceil(until.timeIntervalSince(now))))
    }

    /// 换个方式开局 (mini-program run-start-mode.js): only after the start was refused here, or without the position.
    static func offersAnotherStart(choices: Bool, refused: Bool, locationDenied: Bool) -> Bool {
        choices && (refused || locationDenied)
    }

    static func text(_ raw: String?) -> String? {
        guard let trimmed = raw?.trimmingCharacters(in: .whitespacesAndNewlines), !trimmed.isEmpty else { return nil }
        return trimmed
    }
}

extension PlayLiveStopHelp: L19StopTaskData {
    /// An open stop of the run, else nil: a locked or finished stop asks for nothing.
    private func openStop(_ scope: L19PlayScope, _ stationID: Int) -> (run: PlayExperienceCoordinator, node: PlayNode)? {
        guard let run = session?.playExperience(for: scope.playSession), let snapshot = run.snapshot,
              let node = snapshot.visibleNodes.first(where: { $0.id == stationID }), !snapshot.isDone(node), !snapshot.isLocked(node) else { return nil }
        return (run, node)
    }

    func l19StopFacts(scope: L19PlayScope, stationID: Int) -> AnyView? {
        guard let stop = openStop(scope, stationID) else { return nil }
        let held = stop.node.chapterID.map { stop.run.leadHolds(chapterID: $0) } ?? false
        let view = PlayLiveStopFacts(node: stop.node, held: held)
        return view.isEmpty ? nil : AnyView(view)
    }

    func l19StopQuestion(scope: L19PlayScope, stationID: Int) -> AnyView? {
        guard let stop = openStop(scope, stationID) else { return nil }
        let picture = PlayLiveStopRules.text(stop.node.questionImage)
        let sound = PlayLiveStopRules.text(stop.node.questionAudio)
        let reference = PlayLiveStopRules.text(stop.run.extras[stationID]?.remoteFallbackImage) ?? picture
        guard picture != nil || sound != nil || reference != nil else { return nil }
        return AnyView(PlayLiveStopQuestion(nodeID: stationID, picture: picture, sound: sound, reference: reference,
                                            artworkHosts: session?.playKitArtworkHosts ?? []))
    }

    func l19AnswerNote(scope: L19PlayScope, stationID: Int) -> AnyView? {
        guard let stop = openStop(scope, stationID) else { return nil }
        let until = stop.run.answerCooldowns[stationID]
        let cost = stop.run.answerCost(nodeID: stationID)?.line
        guard until != nil || cost != nil else { return nil }
        return AnyView(PlayLiveAnswerNote(cost: cost, until: until))
    }

    func l19AnotherStart(scope: L19PlayScope, stationID: Int, refused: Bool, changed: @escaping () -> Void) -> AnyView? {
        guard let stop = openStop(scope, stationID) else { return nil }
        let choices = PlayArrivalService(runtime: stop.run, location: nil).startChoices(for: stationID) != nil
        let denied = [.denied, .restricted].contains(CLLocationManager().authorizationStatus)
        let refusedHere = refused || stop.run.arrivalFailure?.nodeID == stationID
        guard PlayLiveStopRules.offersAnotherStart(choices: choices, refused: refusedHere, locationDenied: denied) else { return nil }
        return AnyView(PlayLiveAnotherStart(runtime: stop.run, nodeID: stationID, changed: changed))
    }
}

/// The place and the task's rules, as the station page shows them: the stop's own picture, distance and hours, the
/// author's rules and materials. Each only when the server sends it.
@MainActor private struct PlayLiveStopFacts: View {
    let node: PlayNode
    /// The captain has not released this chapter yet.
    let held: Bool
    @Environment(\.locale) private var locale

    private var picture: String? { node.imgHidden == true ? nil : PlayStationImageResolver.first(node.imageURL) }
    private var materials: String? { PlayLiveStopRules.text(node.requiredMaterials) }

    var isEmpty: Bool {
        !held && picture == nil && materials == nil && node.playerRuleInstructions == nil && meters == nil
            && PlayPlaceFacts.hours(node.businessTime) == nil
    }

    /// From a reading the app already holds; nothing is asked for here.
    private var meters: Double? {
        guard node.arrived != true, let latitude = node.latitude, let longitude = node.longitude,
              let here = PlayHUDReading.gcj02(SessionBackgroundLocationTracker.shared.freshFix(maxAge: 30)) else { return nil }
        return PlayHUDGeometry.distanceMeters(fromLatitude: here.latitude, longitude: here.longitude, toLatitude: latitude, longitude: longitude)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: CYSpacing.md) {
            if held {
                Label("chapterHold.detail", systemImage: "hourglass").cyText(.body).foregroundStyle(CYColor.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("play.live.held")
            }
            if let picture {
                PlayStationArtwork(image: PlayStationImage(source: picture, tier: .station), title: node.playerName ?? "")
            }
            let facts = PlayPlaceFacts.make(node: node, distanceMeters: meters, locale: locale)
            if !facts.isEmpty { PlayPlaceFactsRow(facts: facts) }
            if let rules = node.playerRuleInstructions {
                Text(verbatim: rules).cyText(.body).foregroundStyle(CYColor.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("play.live.rules")
            }
            if let materials {
                VStack(alignment: .leading, spacing: CYSpacing.xs) {
                    Text("play.materials").cyText(.meta).foregroundStyle(CYColor.textSecondary)
                    Text(verbatim: materials).cyText(.body).foregroundStyle(CYColor.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .accessibilityElement(children: .combine)
                .accessibilityIdentifier("play.live.materials")
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// The question's picture and sound, and the reference picture for a place that is blocked off. The sound plays only
/// when the player taps it.
@MainActor private struct PlayLiveStopQuestion: View {
    let nodeID: Int
    let picture: String?
    let sound: String?
    let reference: String?
    let artworkHosts: Set<String>

    var body: some View {
        VStack(alignment: .leading, spacing: CYSpacing.sm) {
            if let picture {
                PlayKitArtwork(source: picture, approvedHosts: artworkHosts)
                    .clipShape(RoundedRectangle(cornerRadius: CYRadius.md, style: .continuous))
                    .accessibilityIdentifier("play.live.question.picture")
            }
            if let sound { NodeNarrationAVPlayer(rawURL: sound).frame(minHeight: CYSpacing.minTouchTarget) }
            if let reference {
                PlayKitReferenceButton(source: reference, approvedHosts: artworkHosts, nodeID: nodeID, title: "playkit.reference.remoteFallback")
                    .accessibilityLabel(Text("playkit.reference.remoteFallbackA11y"))
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// What the next answer costs, in the server's words, and how long the server still waits after a wrong one.
@MainActor private struct PlayLiveAnswerNote: View {
    let cost: String?
    let until: Date?
    @Environment(\.locale) private var locale

    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { timeline in
            let wait = PlayLiveStopRules.wait(until: until, now: timeline.date)
            VStack(alignment: .leading, spacing: CYSpacing.xs) {
                if let line = PlayServerText.shown(cost, locale: locale) { Text(verbatim: line).accessibilityIdentifier("play.live.answer.cost") }
                if wait > 0 { Text("playx.answer.cooldown \(wait)").monospacedDigit().accessibilityIdentifier("play.live.answer.wait") }
            }
            .cyText(.meta).foregroundStyle(CYColor.textSecondary)
        }
    }
}

/// 换个方式开局: another start station, or 桌面完成 after its question. One arrival through the run's own service; the
/// server decides, and its refusal is told by `PlayLiveRefusedArrival`.
@MainActor private struct PlayLiveAnotherStart: View {
    let runtime: PlayExperienceCoordinator
    let nodeID: Int
    let changed: () -> Void
    @State private var arrival: PlayArrivalService
    @State private var choosing = false
    @State private var asksDesk = false

    init(runtime: PlayExperienceCoordinator, nodeID: Int, changed: @escaping () -> Void) {
        self.runtime = runtime; self.nodeID = nodeID; self.changed = changed
        _arrival = State(initialValue: PlayArrivalService(runtime: runtime, location: RuntimeNativeLocationProvider(enabled: true)))
    }

    private var stations: [PlayAltStation] { arrival.startChoices(for: nodeID) ?? [] }

    /// A start that never reached the server says why; the server's own refusal has its section.
    private var failure: LocalizedStringKey? {
        switch arrival.phase {
        case .rejected(let refusal): return refusal.checkedLocally ? LocalizedStringKey(refusal.reason.localizationKey) : nil
        case .locationUnavailable: return "playArrival.location.unavailable"
        case .unavailable: return "playArrival.unavailable"
        default: return nil
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: CYSpacing.sm) {
            if let failure {
                Text(failure).cyText(.body).foregroundStyle(CYColor.textSecondary).fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("play.live.anotherStart.failed")
            }
            CYPillButton("playStart.modes.action", style: .secondary) { choosing = true }
                .disabled(arrival.isBusy || !runtime.canSubmitArrival)
                .accessibilityIdentifier("play.live.anotherStart")
            if arrival.isBusy {
                ProgressView { Text(arrival.phase == .locating ? LocalizedStringKey("playArrival.locating") : LocalizedStringKey("playArrival.submitting")) }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .confirmationDialog(Text("playStart.modes.action"), isPresented: $choosing, titleVisibility: .visible) {
            ForEach(stations) { station in
                Button("playStart.modes.alt \(station.name ?? "")") {
                    start(try? PlayRunStartRequest(mode: .alt, altStationID: station.id, offered: stations))
                }
            }
            Button("playStart.modes.desk") {
                // The system drops an alert that opens while the menu is still closing.
                Task { await CheinSystemPopupGate.closed(); asksDesk = true }
            }
            Button("playx.cancel", role: .cancel) {}
        }
        .alert("playStart.modes.desk", isPresented: $asksDesk) {
            Button("playStart.modes.deskCancel", role: .cancel) {}
            Button("playStart.modes.deskStart") { start(try? PlayRunStartRequest(mode: .desk)) }
        } message: {
            Text("playStart.modes.deskNote")
        }
    }

    private func start(_ request: PlayRunStartRequest?) {
        guard let request else { return }
        let context = runtime.interactionContext, service = self.arrival, stop = nodeID, done = self.changed
        // Not the view's task: the view goes away once the run has started.
        Task {
            // An earlier unsettled start is read again first, never sent twice.
            if service.phase == .unknown { await service.reread() }
            else { await service.arrive(nodeID: stop, context: context, start: request) }
            switch service.phase {
            case .succeeded, .unknown, .idle: done()
            default: break
            }
        }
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
