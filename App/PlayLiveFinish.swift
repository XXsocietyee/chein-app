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
            await runtime.loadEndingAndLeaderboard()
            readFailed = runtime.endingUnavailable
        }
        if runtime.ending != nil, !readFailed || previous == nil || previous != runtime.ending { endingRuns[scope] = run }
        let current = endingRuns[scope] == run ? runtime.ending : nil
        let letter = current.map { FreeExplorationEndingLetter.hasVisibleContent($0) } ?? false
        let archive = runtime.storyArchive.map { !$0.isEmpty } ?? false
        var record = false
        if completed { record = await hasRecord(narrative(scope, topicID: snapshot.result.topicID)) }
        let failed = readFailed && current == nil
        guard letter || archive || record else { return failed ? .failed(message: "") : .empty }
        return .loaded(L19FinishEnding(letter: letter, archive: archive, record: record, letterFailed: failed))
    }

    /// 旅程结局 stands while the server's ending holds something. A route without an ending answers with nothing (MP
    /// `_loadLifeEnding`), and a row would open an empty page. A read that failed keeps the row: its page reads again.
    private func hasRecord(_ model: JourneyNarrativeCoordinator?) async -> Bool {
        guard let model else { return false }
        await model.load()
        guard case .ending(let ending)? = model.document else { return true }
        return Self.hasContent(ending)
    }

    /// What `JourneyNarrativeView` draws for an ending.
    static func hasContent(_ ending: JourneyEndingDocument) -> Bool {
        if ending.title != nil || ending.summary != nil || ending.badgeTitle != nil || ending.total > 0 { return true }
        if !ending.epilogues.isEmpty || !ending.exhibits.isEmpty || !ending.costs.isEmpty { return true }
        return !ending.identity.isEmpty || !ending.notes.isEmpty || !ending.photos.isEmpty || ending.chapter.object != nil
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

/// The chapters of a run with their authored story, for the chapter page and 章节 (CheinUI L19ChapterPage.swift).
/// The story is the text the older play page reads (`ChapterStoryProjection`, MP pages/play `openChapterFull`): it ends
/// at the first unfinished stop, and the server cuts it there as well.
@MainActor enum PlayLiveChapters {
    static func read(_ snapshot: PlaySnapshot, runtime: PlayExperienceCoordinator?, hosts: Set<String> = []) -> [L19PlayChapter] {
        let stories: [Int: ChapterStoryDocument] = runtime?.chapterStories ?? [:]
        let variables: [String: PlayWireValue] = runtime?.storyVariables ?? [:]
        let open: Set<Int> = openChapters(snapshot, stories: stories)
        return snapshot.result.chapters.enumerated().map { (pair: (offset: Int, element: PlayChapter)) -> L19PlayChapter in
            let chapter: PlayChapter = pair.element
            let title: String = chapter.name?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            // A led team: the captain has not released this chapter yet (MP `_leadHolds`).
            let opens: Bool = open.contains(chapter.id) && runtime?.leadHolds(chapterID: chapter.id) != true
            var entries: [L19ChapterEntry] = []
            if opens, let runtime, let story = stories[chapter.id] {
                entries = ordered(story, snapshot: snapshot, runtime: runtime, hosts: hosts)
            }
            return L19PlayChapter(
                id: chapter.id,
                number: pair.offset + 1,
                title: title.isEmpty ? nil : title,
                text: chapter.description.map { ChapterStoryProjection.substitute($0, variables: variables) },
                pictureURL: chapter.images.first,
                narration: L19ChapterNarration(id: chapter.id, title: title, rawURL: chapter.audioURL,
                    followsStoryAudio: L19StoryTrail.active(topic: snapshot.result.topicID, carol: runtime?.isCarol == true)),
                open: opens,
                story: entries.flatMap(\.pieces),
                entries: stories[chapter.id]?.blocks.isEmpty == false ? entries : []
            )
        }
    }

    /// The app's one rule (`ChapterArrivalLock`): a stop of the chapter was reached and the server has not locked it.
    /// City orientation adds what no arrival can open: the first chapter, where every run starts (as
    /// `FreeExplorationStoryArchive(orientationSnapshot:)`), and a chapter without stops once every stop before it is
    /// done (MP chapter-trail.js `gapBefore`).
    static func openChapters(_ snapshot: PlaySnapshot, stories: [Int: ChapterStoryDocument]) -> Set<Int> {
        let city: Bool = snapshot.result.mode == 1
        var doneBefore = true
        var open: Set<Int> = []
        for (index, chapter) in snapshot.result.chapters.enumerated() {
            let nodes: [PlayNode] = snapshot.visibleNodes.filter { $0.chapterID == chapter.id }
            var reached: Bool = nodes.contains { node in
                (snapshot.isVisited(node) && !snapshot.isStoryLocked(node)) || snapshot.isDone(node) || node.arrived == true
            }
            if city, index == 0 { reached = true }
            if city, nodes.isEmpty, let story = stories[chapter.id], !story.blocks.contains(where: { $0["type"].text == "node" }) {
                reached = reached || doneBefore || snapshot.availability == .completed
            }
            if ChapterArrivalLock.opens(arrivedAtStop: reached, chapterLocked: chapter.chapterLocked) { open.insert(chapter.id) }
            doneBefore = doneBefore && nodes.allSatisfy { snapshot.isDone($0) }
        }
        return open
    }

    static func pieces(_ story: ChapterStoryDocument, snapshot: PlaySnapshot, runtime: PlayExperienceCoordinator) -> [L19ChapterPiece] {
        let cast = CastRuntimeFacts(raw: runtime.castPayload)
        return ChapterStoryProjection.segments(chapter: story, snapshot: snapshot, variables: runtime.storyVariables,
            thoughts: runtime.storyThoughts, storyVoices: runtime.storyVoices)
            .filter { $0.id != "cover" }.flatMap { rows($0, story: story, cast: cast) }
    }

    /// Only the already-projected prefix is eligible. Never walk raw blocks to discover
    /// a gallery or line beyond a missing, locked or unfinished station.
    private static func ordered(_ story: ChapterStoryDocument, snapshot: PlaySnapshot,
                                runtime: PlayExperienceCoordinator, hosts: Set<String>) -> [L19ChapterEntry] {
        let active = L19StoryTrail.active(topic: snapshot.result.topicID, carol: runtime.isCarol)
        let flow = ChapterStoryProjection.segments(chapter: story, snapshot: snapshot,
            variables: runtime.storyVariables, thoughts: runtime.storyThoughts,
            storyVoices: runtime.storyVoices, includeCompletedStops: true, includePickupMarkers: active)
        return entries(flow, story: story, cast: CastRuntimeFacts(raw: runtime.castPayload),
                       variables: runtime.storyVariables, hosts: hosts,
                       carol: !active)
    }

    nonisolated static func entries(_ flow: [ChapterStorySegment], story: ChapterStoryDocument, cast: CastRuntimeFacts,
                                    variables: [String: PlayWireValue], hosts: Set<String>, carol: Bool) -> [L19ChapterEntry] {
        var result: [L19ChapterEntry] = []
        var previous = ""
        var lastIndex: Int?
        for segment in flow where segment.id != "cover" {
            let parts = segment.id.split(separator: ".")
            let index = parts.first == "block" && parts.count > 1 ? Int(parts[1]) : nil
            let block = index.flatMap { story.blocks.indices.contains($0) ? story.blocks[$0] : nil }
            if !carol, let block, block["type"].text == "storyPickup" || block["storyPickup"].bool == true
                || block["pickupSurprise"].bool == true || block["source"].text == "story_pickup" {
                let item = block["item"].object == nil ? block : block["item"]
                if let id = item["id"].text ?? item["id"].integer.map(String.init), !result.isEmpty {
                    let clean = id.trimmingCharacters(in: .whitespacesAndNewlines)
                    if !clean.isEmpty { result[result.count - 1].pickupIDs.insert(clean) }
                }
                if block["type"].text == "storyPickup" { continue }
            }
            // Completed station prose is already included in the collapsible stop.
            if block?["type"].text == "node", parts.dropFirst(2).first == "note" { continue }
            let key = block?["key"].text.flatMap { $0.isEmpty ? nil : $0 } ?? segment.id
            let content = rows(segment, story: story, cast: cast)
            if case .game(let id) = segment.content {
                result.append(L19ChapterEntry(key: key, station: id))
                previous = ""
                lastIndex = nil
                continue
            }
            guard !content.isEmpty else { continue }
            if let index, lastIndex == index, !result.isEmpty {
                result[result.count - 1].pieces += content
            } else {
                let event = block.flatMap { raw -> L19StoryEvent? in
                    guard ["line", "gallery", "dream"].contains(raw["type"].text ?? "") else { return nil }
                    return L19StoryEvent(block: L19GamesLive.storyJSON(raw), chapterId: String(story.chapterID),
                        chapterName: story.title ?? "", precedingLine: previous, readOnly: false, carol: carol,
                        resolve: { PlayKitCameraAssets.approvedURL($0, hosts: hosts) },
                        substitute: { source in
                            let value = ChapterStoryProjection.substitute(source, variables: variables)
                            return cast.config.map { CastStoryVariables.fill(value, profile: cast.profile, config: $0) } ?? value
                        })
                }
                result.append(L19ChapterEntry(key: key, pieces: content, event: event))
            }
            lastIndex = index
            for case .text(let line, _) in content { previous = line }
        }
        return result
    }

    nonisolated private static func rows(_ segment: ChapterStorySegment, story: ChapterStoryDocument, cast: CastRuntimeFacts) -> [L19ChapterPiece] {
        func said(_ text: String, by speaker: String? = nil) -> L19ChapterPiece {
            let line: String = cast.config.map { CastStoryVariables.fill(text, profile: cast.profile, config: $0) } ?? text
            return L19ChapterPiece.text(line, speaker: speaker?.isEmpty == false ? speaker : nil)
        }
        func all(_ lines: [String], by speaker: String?) -> [L19ChapterPiece] {
            lines.enumerated().map { said($0.element, by: $0.offset == 0 ? speaker : nil) }
        }
        switch segment.content {
        case .text(let text):
            return [said(text)]
        case .line(let line):
            return [said(line.text, by: name(of: line.speaker, segment: segment, story: story, cast: cast))]
        case .voice(let speaker, let text):
            return [said(text, by: speaker)]
        case .reveal(let speaker, let lines):
            return all(lines, by: speaker)
        case .optionalReading(let subtitle, let paragraphs):
            return all(paragraphs, by: subtitle)
        case .thought(let name, let description):
            return [description.map { said($0, by: name) } ?? said(name)]
        case .image(let url):
            return [L19ChapterPiece.remotePicture(url, label: segment.alt)].compactMap { $0 }
        case .dream(let title, let images):
            var dream: [L19ChapterPiece] = title.map { [said($0)] } ?? []
            for image in images {
                if let picture = L19ChapterPiece.remotePicture(image.url, label: nil) { dream.append(picture) }
                if let line = image.line, !line.isEmpty { dream.append(said(line)) }
            }
            return dream
        case .audio:
            // The author's transcript of the recording, when there is one.
            return segment.alt.map { [said($0)] } ?? []
        case .divider:
            return [L19ChapterPiece.divider]
        case .game, .choice, .unsupported:
            return []
        }
    }

    /// The projection names no cast member without a cast context, so the block says who speaks (`block.<index>`).
    nonisolated private static func name(of speaker: ChapterStoryLine.Speaker?, segment: ChapterStorySegment, story: ChapterStoryDocument,
                             cast: CastRuntimeFacts) -> String? {
        switch speaker {
        case .named(let name)?:
            return name
        case .player?:
            return cast.profile?.name ?? (AppLanguage.interfaceIsChinese(.current) ? "你" : "You")
        case .cast(let id)?:
            return cast.config?.member(id)?.name
        case nil:
            guard segment.id.hasPrefix("block."), let index = Int(segment.id.dropFirst("block.".count)),
                  story.blocks.indices.contains(index) else { return nil }
            return cast.config?.member(story.blocks[index]["speaker"].text)?.name
        }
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
