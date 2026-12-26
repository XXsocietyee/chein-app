import Foundation
import SwiftUI
import CheinRoute
import L19Games
#if canImport(QuestifyCore)
import QuestifyCore
#endif

/// The end of a live play for CheinUI's finish page (`L19GamesData`, the last requirements): the ending and its archive,
/// the next route, whether a post can be written, and play again. It reads through what the older play page uses:
/// - ending: `PlayExperienceCoordinator.loadEndingAndLeaderboard` / `loadFreeExplorationEnding` (`api/play/ending`),
///   its `storyArchive`, and `journeyNarrative(query: .ending)` (`api/play/journey/ending`);
/// - next route: the run report's `nextRoute` behind `finishNextRoute`, else the nearby one behind `finishNearbyRoute`
///   (`playFinishRouteReader`), exactly as the journey report picks it;
/// - play again: `PlayThemeReplayBridge`, one request id per run.
/// Nothing here finishes a run, publishes a post or signs anybody up.
@MainActor final class PlayLiveFinish {
    /// The registered live data, for `L19GamesUsage`, which wraps it and keeps it private.
    static weak var live: L19GamesLive?

    private weak var session: AppSession?
    /// Which run the coordinator's ending was read for: it keeps the last one across a replay.
    private var endingRuns: [L19PlayScope: Int] = [:]

    init(session: AppSession) {
        self.session = session
    }

    var canPost: Bool { session?.squareWorkspace()?.grants.live == true }

    // MARK: Ending

    func ending(_ scope: L19PlayScope) async -> CheinLoad<L19FinishEnding> {
        guard let session, let runtime = session.playExperience(for: Self.core(scope)), let snapshot = runtime.snapshot else { return .empty }
        let run = snapshot.route?.sessionID ?? 0
        let completed = snapshot.availability == .completed
        let previous = runtime.ending
        var readFailed = false
        if runtime.gameplayMode == .freeExploration {
            await runtime.loadFreeExplorationEnding()
            readFailed = runtime.freeEndingUnavailable
        } else if completed {
            // Both reads of this call are soft and only the board leaves a flag. A read ending is always set (a route
            // without a story reads as an empty one), so an ending that is still missing could not be read.
            await runtime.loadEndingAndLeaderboard()
            let missing = runtime.gameplayMode == .cityOrientation && runtime.ending == nil
            readFailed = runtime.leaderboardUnavailable || missing
        }
        if runtime.ending != nil, !readFailed || previous == nil || previous != runtime.ending { endingRuns[scope] = run }
        let current = endingRuns[scope] == run ? runtime.ending : nil
        let letter = current.map { FreeExplorationEndingLetter.hasVisibleContent($0) } ?? false
        let archive = runtime.storyArchive.map { !$0.isEmpty } ?? false
        let record = completed && narrative(scope, topicID: snapshot.result.topicID) != nil
        let failed = readFailed && current == nil
        guard letter || archive || record else { return failed ? .failed(message: "") : .empty }
        return .loaded(L19FinishEnding(letter: letter, archive: archive, record: record, letterFailed: failed))
    }

    func page(_ scope: L19PlayScope, part: L19FinishPart, toSquare: @escaping @MainActor () -> Void) -> AnyView? {
        guard let session, let runtime = session.playExperience(for: Self.core(scope)) else { return nil }
        switch part {
        case .letter:
            guard let ending = runtime.ending else { return nil }
            // The letter's 去广场 asks for the root tab; this page has none above it, so it goes through the router.
            return AnyView(FreeExplorationEndingLetter(ending: ending)
                .environment(\.rootTabSwitch, RootTabSwitch { _ in toSquare() }))
        case .archive:
            // Also asked by the ticket card, which draws its button only when there is something to read.
            guard runtime.storyArchive?.isEmpty == false else { return nil }
            // A refused play has no run: only the server's own history counts then, not the phone's offline copy.
            guard runtime.snapshot != nil || runtime.storyArchiveSource == .expired else { return nil }
            return AnyView(PlayLiveFinishArchivePage(model: runtime))
        case .record:
            guard let model = narrative(scope, topicID: runtime.snapshot?.result.topicID) else { return nil }
            return AnyView(JourneyNarrativeView(model: model, imageReader: session.journeyNarrativeImageReader,
                                                makeAudio: session.platformConsumers.audioFactory, mediaScope: session.platformConsumers.scope))
        }
    }

    private func narrative(_ scope: L19PlayScope, topicID: Int?) -> JourneyNarrativeCoordinator? {
        session?.journeyNarrative(scope: Self.core(scope), topicID: topicID, query: .ending)
    }

    // MARK: Next route

    func route(_ scope: L19PlayScope) async -> CheinLoad<L19FinishRoute> {
        guard let session, let account = session.account?.id,
              let snapshot = session.playExperience(for: Self.core(scope))?.snapshot, snapshot.availability == .completed else { return .empty }
        var failed = false
        if await session.finishNextRouteEnabled() {
            switch await nextRoute(scope) {
            case .loaded(let route): return session.account?.id == account ? .loaded(route) : .empty
            case .failed: failed = true
            case .empty, .loading: break
            }
        }
        if await session.finishNearbyRouteEnabled(), session.account?.id == account {
            switch await nearbyRoute(scope, snapshot: snapshot) {
            case .loaded(let route): return session.account?.id == account ? .loaded(route) : .empty
            case .failed: failed = true
            case .empty, .loading: break
            }
        }
        return failed ? .failed(message: "") : .empty
    }

    /// The route the server picked for this run (`nextRoute` of the run report). No price: the card opens the route's page.
    private func nextRoute(_ scope: L19PlayScope) async -> CheinLoad<L19FinishRoute> {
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
            guard let next = PostGameRunReport.decode(envelope.dataJSON)?.finishLoop?.nextRoute, String(next.topicID) != report.topicID else { return .empty }
            return .loaded(L19FinishRoute(target: .topic(next.topicID), title: Self.text(next.title), detail: Self.text(next.meta),
                                          cover: Self.https(next.cover)))
        case .failed, .loading:
            return .failed(message: "")
        case .auth, .gone, .denied, .missing:
            return .empty
        }
    }

    /// From the run's last located stop, never from the phone's position.
    private func nearbyRoute(_ scope: L19PlayScope, snapshot: PlaySnapshot) async -> CheinLoad<L19FinishRoute> {
        guard let reader = session?.playFinishRouteReader() else { return .empty }
        // The nodes carry no finish time: a stop's place in the route stands for it, so the last located one wins.
        let origin = PlayFinishOrigin.resolve(snapshot.visibleNodes.enumerated().map { index, node in
            (done: snapshot.isDone(node), latitude: node.latitude, longitude: node.longitude, doneAt: Double(index + 1) as Double?)
        })
        guard let origin else { return .empty }
        let rows: [PlayFinishRouteRow]
        do {
            rows = try await reader.rows(origin: origin)
        } catch {
            return .failed(message: "")
        }
        var activityID: Int?
        if case .activity(let id) = scope { activityID = id }
        guard let card = PlayFinishRouteCard.pick(rows, currentActivityID: activityID, currentTopicID: snapshot.result.topicID, now: Date()) else { return .empty }
        return .loaded(L19FinishRoute(target: .activity(card.activityID), title: Self.text(card.title), detail: Self.text(card.address),
                                      cover: Self.https(card.coverURL), distanceMeters: card.distanceMeters))
    }

    // MARK: Play again

    func replayOffer(_ scope: L19PlayScope) async -> L19ReplayOffer {
        guard let (binding, run) = replayBinding(scope) else { return .hidden }
        guard await binding.focus(sessionID: run) else { return .hidden }
        return binding.showsUnknown ? .unconfirmed : .offered
    }

    /// The binding asks the server again before it sends, and an unknown result is only ever read back, never sent twice.
    func replay(_ scope: L19PlayScope) async -> L19ReplayOutcome {
        guard let (binding, run) = replayBinding(scope) else { return .failed }
        guard await binding.focus(sessionID: run) else { return .failed }
        if await binding.replay() { return .started }
        return binding.showsUnknown ? .unconfirmed : .failed
    }

    private func replayBinding(_ scope: L19PlayScope) -> (PlayThemeReplayProduction, Int)? {
        let core = Self.core(scope)
        guard let session, let snapshot = session.playExperience(for: core)?.snapshot,
              let run = snapshot.route?.sessionID, run > 0,
              let binding = PlayThemeReplayBridge.binding(session: session, scope: core, topicID: snapshot.result.topicID) else { return nil }
        return (binding, run)
    }

    // MARK: Mapping

    private static func core(_ scope: L19PlayScope) -> PlaySessionScope {
        switch scope {
        case .activity(let id): return .activity(id)
        case .topic(let id): return .topic(id)
        }
    }

    private static func text(_ value: String?) -> String? {
        guard let trimmed = value?.trimmingCharacters(in: .whitespacesAndNewlines), !trimmed.isEmpty else { return nil }
        return trimmed
    }

    private static func https(_ value: String?) -> URL? {
        guard let value = text(value), let url = URL(string: value), url.scheme?.lowercased() == "https", url.host?.isEmpty == false else { return nil }
        return url
    }
}

/// What is kept of a free exploration: the places in the older page's own cards, then the chapters those leave out.
@MainActor private struct PlayLiveFinishArchivePage: View {
    let model: PlayExperienceCoordinator

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: CYSpacing.md) {
                FreeExplorationArchiveCards(model: model)
                ForEach(model.storyArchive?.chapters ?? []) { chapter in
                    chapterCard(chapter)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(CYSpacing.pageHorizontal)
        }
        .background(CYColor.bgPage)
        .accessibilityIdentifier("play.finish.archive.page")
        .cyDomainScreen(.player)
    }

    private func chapterCard(_ chapter: FreeExplorationStoryArchive.Chapter) -> some View {
        VStack(alignment: .leading, spacing: CYSpacing.sm) {
            Group {
                if let name = chapter.name, !PlayNode.isSeedLabel(name) {
                    Text(verbatim: name)
                } else {
                    Text("playFree.archive.untitledChapter")
                }
            }
            .font(.headline)
            .accessibilityAddTraits(.isHeader)
            ForEach(Array(chapter.paragraphs.enumerated()), id: \.offset) { _, paragraph in
                Text(verbatim: paragraph).font(.body)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .cyDomainCard(radius: CYRadius.md, padding: CYSpacing.lg)
        .accessibilityIdentifier("playFree.archive.chapter.\(chapter.id)")
    }
}

extension L19GamesLive {
    var l19CanPost: Bool { finish.canPost }
    func l19FinishEnding(scope: L19PlayScope) async -> CheinLoad<L19FinishEnding> { await finish.ending(scope) }
    func l19FinishPage(scope: L19PlayScope, part: L19FinishPart, toSquare: @escaping @MainActor () -> Void) -> AnyView? {
        finish.page(scope, part: part, toSquare: toSquare)
    }
    func l19FinishRoute(scope: L19PlayScope) async -> CheinLoad<L19FinishRoute> { await finish.route(scope) }
    func l19ReplayOffer(scope: L19PlayScope) async -> L19ReplayOffer { await finish.replayOffer(scope) }
    func l19Replay(scope: L19PlayScope) async -> L19ReplayOutcome {
        let outcome = await finish.replay(scope)
        if outcome == .started { forgetForks(scope: scope) }
        return outcome
    }
}

/// The usage wrapper is what the pages resolve. Without these the protocol's defaults would hide the live versions.
extension L19GamesUsage {
    var l19CanPost: Bool { PlayLiveFinish.live?.l19CanPost ?? false }
    func l19FinishEnding(scope: L19PlayScope) async -> CheinLoad<L19FinishEnding> {
        await PlayLiveFinish.live?.l19FinishEnding(scope: scope) ?? .empty
    }
    func l19FinishPage(scope: L19PlayScope, part: L19FinishPart, toSquare: @escaping @MainActor () -> Void) -> AnyView? {
        PlayLiveFinish.live?.l19FinishPage(scope: scope, part: part, toSquare: toSquare)
    }
    func l19FinishRoute(scope: L19PlayScope) async -> CheinLoad<L19FinishRoute> {
        await PlayLiveFinish.live?.l19FinishRoute(scope: scope) ?? .empty
    }
    func l19ReplayOffer(scope: L19PlayScope) async -> L19ReplayOffer {
        await PlayLiveFinish.live?.l19ReplayOffer(scope: scope) ?? .hidden
    }
    func l19Replay(scope: L19PlayScope) async -> L19ReplayOutcome {
        await PlayLiveFinish.live?.l19Replay(scope: scope) ?? .failed
    }
}
