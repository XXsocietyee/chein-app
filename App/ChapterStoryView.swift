import SwiftUI
import UIKit

/// A chapter belongs to the live play session. Native scrolling, type scaling and Back
/// replace source animation chrome; gameplay stays embedded when the server says inline.
@MainActor struct ChapterStoryView: View {
    let chapterID: Int
    let nodeID: Int
    @Bindable var model: PlayExperienceCoordinator
    var advancedModel: ((Int) -> PlayAdvancedCoordinator?)? = nil
    var journeyModel: ((Int) -> JourneyCheckCoordinator?)? = nil
    var deviceModel: ((Int) -> PlayDeviceCaptureCoordinator)? = nil
    var mediaScope: UUID = UUID()
    var makeAudio: (@MainActor () -> PlatformAudioPlayback)? = nil
    var approvedArtworkHosts: Set<String> = []
    var makeSensorProvider: (@MainActor () -> any PlayKitSensorProviding)? = nil
    var spatialApproval = PlayKitSpatialApproval()
    var imageReader: (any RetainedPublicImageReading)? = nil
    /// Nil for callers that have no cast. The play host passes the run's coordinator.
    var castModel: CastCoordinator? = nil
    let nodeDestination: (Int) -> AnyView
    /// r17 #6 「去起点」 card: the run-scoped foreground location session, Apple Maps, and 我到起点了 (opens the punch sheet).
    /// All nil (free exploration, previews): no card.
    var startLocation: CityOrientationLocationObserver? = nil
    var makeExternalMaps: (@MainActor () -> PlatformExternalMaps)? = nil
    var onArriveAtStart: ((Int) -> Void)? = nil
    @State private var advancedVariables: [String: PlayWireValue] = [:]
    @State private var dirtyNodes = Set<Int>()
    @State private var confirmLeave = false
    /// MP pages/play `leavePop` (原型 core.js leaveConfirm): the story page's back asks 回到主题列表？ before leaving.
    @State private var confirmTopicReturn = false
    @State private var activeInlineNodeID: Int?
    @State private var audioURL: String?
    @State private var audioMounted = false
    @State private var audioPresentationID = UUID()
    /// Counts the player's own taps on a clip, so the mini player starts it; the state comes back from that player.
    @State private var audioPlayRequest = 0
    @State private var audioState: PlatformAudioState = .gated
    @State private var thoughtReadRevision = UUID()
    /// Chapter opening gate (mini-program chapter-gate): once per visit of this chapter.
    @State private var showGate = false
    @State private var gateSeen = false
    /// MP index.wxml:598-608 初始状态 (statsIntro): the run's starting values, once per run (native r2 reader only).
    @State private var showStartState = false
    @State private var startStateRows: [PlayRouteAttribute] = []
    /// U04-04 reading resume: the segment at the top of the viewport, restored once per visit.
    @State private var readingSegmentID: String?
    @State private var resumeTried = false
    @State private var zoomedImage: ChapterStoryZoomedImage?
    @State private var castCard: ChapterStoryCastCard?
    /// MP story-narration.js: one narrator per open reader; read lines are remembered for this visit.
    @State private var narrator: PlayStoryNarrator?
    /// MP look-transition: how much of the reader the chapter transition covers (0 = none).
    @State private var transitionCoverage: Double = 0
    /// MP index.js:4858-4877 「开机」: the opening sweep, once per run on the first reader open (nil = not playing).
    @State private var bootStage: CYBootSweep.Stage?
    /// cloud-1209 (`NativeR2Flags.gameplayPieces`): the opening (boot line → cloud descent → chapter cube) in place of
    /// the boot sweep, once per run on the first reader open.
    @State private var showOpening = false
    /// cloud-1209 (`NativeR2Flags.gameplayPieces`): story paragraphs that have reached the viewport and play the look's
    /// line entrance (星尘 focus, 纸本 ink, 末世 fog, 城市 typed). Reset per chapter.
    @State private var enteredSegments = Set<String>()
    @Environment(\.playThemePresentationReader) private var themeReader
    /// MP theme-look.js `storyFont` for the story paragraphs; nil when the route has no look (legacy app font).
    private var storyFont: String? {
        themeLook?.storyFont
    }
    /// The route's own transition when it names one, else the signature of its look (`CYThemeMotion`).
    private var lookTransition: String {
        if reduceMotion || playReducedMotion { return CYThemeMotion.Transition.reducedKind }
        return themeLook?.transition ?? "IRIS"
    }
    @State private var transitionUncovering = false
    /// The play page's own 减少动态效果 switch (MP motion-preference.js).
    @AppStorage(PlayReducedMotionPreference.storageKey) private var playReducedMotion = false
    @State private var viewportHeight: CGFloat = 0
    private var sound: PlaySoundSettings { PlaySoundSettings.shared }
    /// MP story-kit-card.js `storyTasks.show`: the 延伸任务 half sheet.
    @State private var showsStoryTasks = false
    /// Reading rhythm (mini-program reading-motion.js): fade, then settle. Tap shows the rest at once.
    @State private var revealSettled = false
    /// VIDEO-r11-1: the chapter film shown once when the chapter opens.
    @State private var chapterVideo: ChapterVideoItem?
    /// G11 mp-5: haptic trigger for the persistent top-left mini-map radar button.
    @State private var radarTapCount = 0
    @Environment(\.locale) private var locale
    /// r17-L04: chapter_enter / chapter_end_shown / chapter_continue_tap / tap_dead (same as the mini program).
    @State private var chapterAnalytics: PlayChapterAnalyticsTracker?
    @Environment(\.analyticsEventClient) private var analytics
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private let readingStore = ChapterReadingPositionStore()
    private var readingKey: String? {
        ChapterReadingPositionStore.key(runIdentity: model.identity, contentVersion: model.contentVersion, chapterID: chapterID)
    }
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var scenePhase
    /// P-082: the domain of the page that opened the reader (the story route). Native r2 reads in that same domain.
    @Environment(\.themeDomain) private var hostDomain
    private var chapter: ChapterStoryDocument? { model.chapterStories[chapterID] }
    private var gameStage: PlayGameStage? {
        guard let result = model.snapshot?.result else { return nil }
        return PlayGameStage.resolve(nodeID: nodeID, nodes: result.nodes, chapters: result.chapters)
    }
    private var visible: Bool {
        guard model.hasCurrentMediaSnapshot, let snapshot = model.snapshot,
              snapshot.availability == .active || snapshot.availability == .completed,
              let node = snapshot.visibleNodes.first(where: { $0.id == nodeID && $0.chapterID == chapterID }) else { return false }
        return !snapshot.isLocked(node)
    }
    private var segments: [ChapterStorySegment] {
        guard visible, let chapter, let snapshot = model.snapshot else { return [] }
        return ChapterStoryProjection.segments(chapter: chapter, snapshot: snapshot,
            variables: model.storyVariables.merging(advancedVariables) { _, new in new },
            thoughts: model.storyThoughts, storyVoices: model.storyVoices, activeInlineNodeID: activeInlineNodeID,
            cast: castModel?.context)
    }
    /// Position of this chapter in the run (1-based) and the run's chapter count.
    private var chapterPosition: (number: Int, total: Int, name: String?, next: String?)? {
        guard let chapters = model.snapshot?.result.chapters, let index = chapters.firstIndex(where: { $0.id == chapterID }) else { return nil }
        // MP chapter-flip-data.js:43: 下一站 is the next chapter's first stop not yet done (its name), not the chapter name.
        var next: String?
        if chapters.indices.contains(index + 1), let snapshot = model.snapshot {
            let nextID = chapters[index + 1].id
            next = snapshot.visibleNodes.first(where: { $0.chapterID == nextID && !snapshot.isDone($0) })?.name
                .flatMap { $0.isEmpty ? nil : $0 }
        }
        return (index + 1, chapters.count, chapters[index].name, next)
    }
    /// MP chapter-flip-data.js:46-57 rows: 用时 (the run clock, hidden when unread), 本章得分 (only when this chapter has
    /// scored puzzles: the sum of done stops' puzzleScore held to 0…100), and the D-82 chapter reward.
    private var chapterEndFacts: (elapsed: String?, puzzleScore: Int?, reward: String?) {
        let seconds = model.clock.elapsedSeconds
        let elapsed = seconds > 0 ? PlayRunElapsedText.format(seconds) : nil
        var score = 0, count = 0
        if let snapshot = model.snapshot {
            for node in snapshot.visibleNodes where node.chapterID == chapterID && snapshot.isDone(node) {
                guard let value = node.puzzleScore else { continue }
                score += min(max(value, 0), 100); count += 1
            }
        }
        let reward = model.snapshot?.result.chapters.first(where: { $0.id == chapterID })?.rewardText
        return (elapsed, count > 0 ? score : nil, reward)
    }
    /// MP chapter-flip-data.js:62-71: 站 (stop count), 距离 (`totalMileage` km), 预计 (`totalTime`, minutes).
    private var chapterOpeningStats: [CYStoryStat] {
        guard let snapshot = model.snapshot else { return [] }
        let stops = snapshot.visibleNodes.filter { $0.chapterID == chapterID }.count
        let info = snapshot.result.chapters.first { $0.id == chapterID }
        let km = info?.totalMileage.map { $0.formatted(.number.precision(.fractionLength(0...1))) + " km" }
        let minutes = info?.totalTimeSeconds.map { appLocalized("chapterFlip.minutes \(Int(($0 + 30) / 60))", locale: .current) }
        return [
            CYStoryStat(key: "chapterFlip.stat.stops", value: stops > 0 ? String(stops) : nil),
            CYStoryStat(key: "chapterFlip.stat.distance", value: km),
            CYStoryStat(key: "chapterFlip.stat.eta", value: minutes),
        ]
    }
    /// Stops of this chapter that the player can see, and how many of them are done.
    private var chapterProgress: (done: Int, total: Int)? {
        guard visible, let snapshot = model.snapshot else { return nil }
        let nodes = snapshot.visibleNodes.filter { $0.chapterID == chapterID }
        guard !nodes.isEmpty else { return nil }
        return (nodes.filter { snapshot.isDone($0) }.count, nodes.count)
    }
    private var currentAudioURLs: Set<String> {
        guard visible else { return [] }
        var urls = Set(segments.compactMap { segment -> String? in
            if case .audio(let url) = segment.content { return url }
            return nil
        })
        if let selection = PlatformChapterAudioSelection.resolve(snapshot: model.snapshot, nodeID: nodeID, extras: model.extras, currentRead: visible) {
            if let narration = selection.narrationURL { urls.insert(narration) }
            if let guide = selection.guideURL { urls.insert(guide) }
        }
        return urls
    }
    /// Native r2 mini player queue: narration, guide, then the chapter's audio blocks in reading order.
    /// Same members as `currentAudioURLs`, so a skip can never select a clip the reader would refuse.
    private var orderedAudioURLs: [String] {
        guard visible else { return [] }
        var ordered: [String] = []
        if let selection = PlatformChapterAudioSelection.resolve(snapshot: model.snapshot, nodeID: nodeID, extras: model.extras, currentRead: visible) {
            if let narration = selection.narrationURL { ordered.append(narration) }
            if let guide = selection.guideURL, !ordered.contains(guide) { ordered.append(guide) }
        }
        for segment in segments {
            if case .audio(let url) = segment.content, !ordered.contains(url) { ordered.append(url) }
        }
        return ordered
    }
    private struct ThoughtReadTaskKey: Hashable {
        let identity: String?
        let chapterID: Int
        let nodeID: Int
        let revision: UUID
        let active: Bool
    }
    private var thoughtReadTaskKey: ThoughtReadTaskKey {
        .init(identity: model.identity, chapterID: chapterID, nodeID: nodeID,
              revision: thoughtReadRevision, active: scenePhase == .active)
    }
    /// MP `openChapterFull` → `playChapterVideo` when no chapter gate is up (pages/play/index.js:4062).
    private func presentChapterVideoIfNeeded() {
        guard chapterVideo == nil, visible, model.hasCurrentMediaSnapshot,
              let row = model.snapshot?.result.chapters.first(where: { $0.id == chapterID }),
              let item = ChapterVideoItem.make(chapterID: chapterID, video: row.videoURL, poster: row.videoPosterURL,
                                               approvedHosts: approvedArtworkHosts),
              ChapterVideoSeen.claim(item.id) else { return }
        chapterVideo = item
    }
    var body: some View {
        // Split so the type checker does not infer one chapter column plus its modifier chain.
        // MP look-tokens: the route's look (STARDUST / PAPER / SURVIVAL / CYBER × palette) paints the story surface too.
        // G10-looks: the look scope sits INSIDE the domain screen. Outside it, the domain's own tint and palette (set
        // closer to the content) won, so the look accent never reached the reader's controls.
        // P-082: native r2 reads in the route's domain (no dark route → light reader jump); r1 keeps the player domain.
        chapterStoryWatched
            .modifier(CYStoryLookBar(look: themeLook))
            .cyThemePlay(themeLook)
            .cyDomainScreen(NativeR2Flags.storyFlow ? hostDomain : .player)
    }
    private var themeLook: CYThemeLook? {
        // G10-looks: the look of the `/api/play/nodes` response this reader shows (MP `_applyLook(d.look)`).
        let facts = PlayThemePresentationFacts.resolve(result: model.snapshot?.result, reader: themeReader)
        // MP play-look.js:55-57: a look without a palette keeps each chapter's own atmosphere palette.
        return facts?.look?.resolved(chapterPalette: chapter?.atmosphere?.rawValue)
    }

    private var chapterStoryWatched: some View {
        chapterStoryLifecycle
            .onChange(of: model.snapshot) { _, _ in thoughtReadRevision = UUID() }
            .onChange(of: model.storyVariables) { _, next in advancedVariables.merge(next) { _, new in new } }
            .onChange(of: currentAudioURLs) { _, available in
                if let selected = audioURL, !available.contains(selected) { audioURL = nil }
            }
            .onChange(of: mediaScope) { _, _ in audioPresentationID = UUID(); audioURL = nil; zoomedImage = nil }
            .onChange(of: chapterID) { _, _ in audioPresentationID = UUID(); audioURL = nil; resumeTried = false; readingSegmentID = nil; zoomedImage = nil }
            .onChange(of: nodeID) { _, _ in audioPresentationID = UUID(); audioURL = nil; zoomedImage = nil }
            .onChange(of: model.identity) { _, _ in audioPresentationID = UUID(); advancedVariables = [:]; dirtyNodes = []; activeInlineNodeID = nil; audioURL = nil; resumeTried = false; readingSegmentID = nil; zoomedImage = nil }
            .onChange(of: narrator?.playbackState) { _, state in narrator?.playbackChanged(state) }
            .onChange(of: chapterID) { _, _ in narrator?.stop(); enteredSegments = []; runLookTransition(fromCovered: false) }
            .onAppear { if !playBootOnce() { runLookTransition(fromCovered: true) } }
            .onDisappear { narrator?.dispose(); narrator = nil }
            .onChange(of: sound.voiceOn) { _, _ in narrator?.setOn(false) }
            .onChange(of: scenePhase) { _, phase in
                // MP wave2 story-narration.js: the background pauses narration and keeps its queue; coming back within
                // 60 s with the flow uncovered resumes the same line (index.js:889-893).
                if phase == .background { narrator?.pause() }
                else if phase == .active { narrator?.resume(covered: showGate || showStartState || zoomedImage != nil) }
                // P-083: native r2 narration continues in the background (the mini player owns that rule); r1 stops it.
                if NativeR2Flags.storyFlow { if phase != .active { zoomedImage = nil }; return }
                audioPresentationID = UUID(); if phase != .active { audioURL = nil; zoomedImage = nil }
            }
            .onDisappear { audioMounted = false; audioURL = nil; audioPresentationID = UUID(); advancedVariables = [:]; dirtyNodes = []; zoomedImage = nil }
    }

    /// MP index.js:1917-1922: a voiced paragraph inside the viewport (below the top band, above the bottom edge) counts as
    /// read and is narrated, unless the chapter gate covers the flow. The cap opening voice goes with the first paragraph.
    private func revealNarration(_ offsets: [String: CGFloat]) {
        // Decision #57: narration never auto-plays. The player starts a clip from the audio control.
        _ = offsets
    }

    /// cloud-1209: paragraphs whose top has come above the bottom edge start their line entrance (once per chapter).
    private func enterLines(_ offsets: [String: CGFloat]) {
        guard lineEntranceStyle != nil, viewportHeight > 0 else { return }
        let lower = viewportHeight - 40
        let entering = segments.map(\.id).filter { id in
            !enteredSegments.contains(id) && (offsets[id].map { $0 < lower } ?? false)
        }
        if !entering.isEmpty { enteredSegments.formUnion(entering) }
    }

    /// cloud-1209 (`NativeR2Flags.gameplayPieces`): the look whose line entrance the story paragraphs play; nil (no
    /// flag, no look, or the play page's own Reduce Motion) shows them at once. System Reduce Motion is handled inside.
    private var lineEntranceStyle: CYThemeLook.Style? {
        guard NativeR2Flags.gameplayPieces, !playReducedMotion else { return nil }
        return themeLook?.style
    }

    /// The first story paragraph enters at the look's own pace; later ones faster (prototype `intro.js` inkIO).
    private func lineEntranceSpeed(_ segment: ChapterStorySegment) -> Double {
        let first = segments.first { if case .text = $0.content { return true } else { return false } }
        return first?.id == segment.id ? 1 : CYGameplayLineEntrance.laterSpeed(lineEntranceStyle)
    }

    /// A paragraph plays its entrance once it reached the viewport and nothing covers the flow.
    private func lineRevealed(_ segment: ChapterStorySegment) -> Bool {
        enteredSegments.contains(segment.id) && !showOpening && !showGate
    }

    /// The run's stops for the opening's route map (walking order, stops without coordinates left out).
    private var openingRoutePoints: [CGPoint] {
        let stops = (model.snapshot?.visibleNodes ?? []).compactMap { node -> (latitude: Double, longitude: Double)? in
            guard let latitude = node.latitude, let longitude = node.longitude else { return nil }
            return (latitude, longitude)
        }
        return CYGameplayRouteSketch.unitPoints(stops)
    }

    /// The theme chapter transition (`CYThemeMotion.run`, look.js `tx`): cover → swap → uncover. Opening the reader
    /// starts covered and only uncovers. Reduce Motion (system or play setting): a 0.2 s cross-fade layer.
    private func runLookTransition(fromCovered: Bool) {
        let reduced = reduceMotion || playReducedMotion
        Task { @MainActor in
            await CYThemeMotion.run(fromCovered: fromCovered, reduceMotion: reduced, apply: applyLookTransition)
        }
    }

    private func applyLookTransition(_ step: CYThemeMotion.Step) {
        transitionUncovering = step.uncovering
        transitionCoverage = step.coverage
    }

    /// MP index.js:4858, 4870-4877: on → line (30 ms) → open (+180 ms) → fade (+180 ms) → gone (+320 ms). Reduce Motion
    /// (system or the play setting) never plays it. Returns false when it does not play.
    private func playBootOnce() -> Bool {
        guard NativeR2Flags.storyFlow, !(reduceMotion || playReducedMotion), visible,
              !readingStore.runOnceSeen(runIdentity: model.identity, flag: "boot") else { return false }
        readingStore.markRunOnceSeen(runIdentity: model.identity, flag: "boot")
        if NativeR2Flags.gameplayPieces {
            showOpening = true
            return true
        }
        bootStage = .on
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 30_000_000)
            withAnimation(CYMotion.exit) { bootStage = .line }
            try? await Task.sleep(nanoseconds: 180_000_000)
            withAnimation(CYMotion.exit) { bootStage = .open }
            try? await Task.sleep(nanoseconds: 180_000_000)
            withAnimation(CYMotion.enter) { bootStage = .fade }
            try? await Task.sleep(nanoseconds: 320_000_000)
            bootStage = nil
        }
        return true
    }

    private func mountNarrator() {
        sound.sync(member: model.soundMember)
        guard narrator == nil, let makeAudio else { return }
        narrator = PlayStoryNarrator(on: false, scope: mediaScope, makeAudio: makeAudio)
    }

    /// MP story-resume.js `gates`: the opening gate shows once per chapter per run, also across re-entry.
    private func openGateOnce() {
        gateSeen = true
        let seenBefore = readingStore.gateSeen(readingKey)
        showGate = !NativeR2Flags.storyFlow && !seenBefore
        if showGate { readingStore.markGateSeen(readingKey) }
        // r17-L04: no gate on screen (story-flow reader, or seen before), so the chapter is entered at once.
        if !showGate { chapterEnter() }
    }

    /// MP index.js:197-204, 4645-4651: rows the run carries in (the visible route attributes); no rows, no page.
    /// Read-only: the page is remembered on this device, nothing is written to the server.
    private func openStartStateOnce() {
        guard NativeR2Flags.storyFlow, !showStartState, visible, chapter != nil else { return }
        let rows = model.snapshot?.result.routeState?.attributes ?? []
        guard !rows.isEmpty, !readingStore.runOnceSeen(runIdentity: model.identity, flag: "stats") else { return }
        readingStore.markRunOnceSeen(runIdentity: model.identity, flag: "stats")
        startStateRows = rows
        showStartState = true
    }

    private var chapterStoryLifecycle: some View {
        chapterStoryChrome
            .onAppear {
                mountNarrator()
                audioMounted = true; if !gateSeen && visible && chapter != nil { openGateOnce() }
                openStartStateOnce()
                if !showGate && !showStartState { presentChapterVideoIfNeeded() }
            }
            .onChange(of: showGate) { _, shown in if !shown { presentChapterVideoIfNeeded() } }
            .onChange(of: showStartState) { _, shown in if !shown { presentChapterVideoIfNeeded() } }
            // Tier 3 (std-common §7): the chapter film is a full-screen glass cover; drag down = skip.
            .cyFullScreenGlassCover(isPresented: Binding(get: { chapterVideo != nil }, set: { if !$0 { chapterVideo = nil } })) {
                if let item = chapterVideo {
                    ChapterVideoCover(item: item, onClose: { chapterVideo = nil })
                }
            }
            .task(id: segments.map(\.id).joined(separator: "\u{1e}")) {
                guard !reduceMotion, !segments.isEmpty else { revealSettled = true; return }
                revealSettled = false
                let steps = min(segments.count, 6)
                let seconds = CYMotion.Duration.quick + Double(steps) * (CYMotion.Stagger.rewrite.dropFirst().first ?? 0.04)
                try? await Task.sleep(nanoseconds: UInt64(seconds * 1_000_000_000))
                if !Task.isCancelled { revealSettled = true }
            }
            .onChange(of: visible) { _, now in
                if !now { zoomedImage = nil }
                if now && !gateSeen && chapter != nil { openGateOnce() }
            }
            .privacySensitive().accessibilityIdentifier("chapterStory.body")
            .interactiveDismissDisabled(!dirtyNodes.isEmpty)
            // G11: the discard confirm is a sheet with pinned buttons (was a system action sheet); same copy.
            .modifier(PlayConfirmSheet(isPresented: $confirmLeave, title: "chapterStory.discardQuestion",
                                       message: "chapterStory.discardBody", confirmTitle: "chapterStory.discard",
                                       cancelTitle: "chapterStory.keepEditing", identifier: "chapterStory.discard",
                                       onConfirm: { dirtyNodes = []; dismiss() }))
            .cyRevolutConfirmModal(isPresented: $confirmTopicReturn,
                                   title: appLocalized("pqPublish.story.leave.title", locale: locale),
                                   message: appLocalized("pqPublish.story.leave.body", locale: locale),
                                   primaryTitle: appLocalized("pqPublish.story.leave.confirm", locale: locale),
                                   secondaryTitle: appLocalized("pqPublish.story.leave.stay", locale: locale),
                                   onPrimary: { confirmTopicReturn = false; dismiss() })
            .task(id: thoughtReadTaskKey) {
                guard !Task.isCancelled, scenePhase == .active, visible else { return }
                await model.claimVisibleThoughts(chapterID: chapterID)
            }
    }

    private var chapterStoryChrome: some View {
        chapterStoryCovers
            .scrollDismissesKeyboard(.interactively)
            .safeAreaInset(edge: .top, spacing: 0) {
                VStack(alignment: .leading, spacing: CYDS.Space.x2) {
                    PlayReaderHUD(model: model)
                    miniMapRadarButton
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            } // G8 map_hud + G11 mp-5 top-left radar below HUD (no overlap with chapter opener)
            .cyPageTitle(verbatim: readerTitle)
            // Unsaved answers: the one exit guard (system-look back + confirm), swipe back blocked while dirty.
            // pq-publish: MP AU-06 — the story back (button and swipe) always asks 回到主题列表？ first; unsaved answers
            // still get the discard confirm instead.
            .cyGuardedBack(when: visible && !showGate, onBack: askTopicReturn)
            .overlay { chapterGateOverlay }
            .cyFullScreenGlassCover(isPresented: $showStartState) { chapterStartState }
            .overlay {
                if transitionCoverage > 0 { CYLookTransition(kind: lookTransition, coverage: transitionCoverage, uncovering: transitionUncovering).ignoresSafeArea() }
            }
            .overlay { if let bootStage { CYBootSweep(stage: bootStage) } }
            .cyGameplayOpening(isPresented: $showOpening, look: themeLook, chapter: chapterPosition?.number ?? 1,
                               chapterTitle: chapterPosition?.name ?? chapter?.title ?? "") {
                CYGameplayRouteSketch(look: themeLook, points: openingRoutePoints)
            }
            .toolbar(showGate || showOpening ? .hidden : .automatic, for: .navigationBar)
            .toolbar {
                if visible && !showGate {
                    ToolbarItem(placement: .topBarTrailing) {
                        Menu {
                            // MP tools-sheet `tsh-row--leave`: 回到主题列表 · 进度会保存在这一站.
                            Button(action: askTopicReturn) {
                                Label("pqPublish.story.leave.row", systemImage: "rectangle.portrait.and.arrow.right")
                            }
                            .accessibilityIdentifier("chapterStory.leaveToTopic")
                        } label: {
                            Image(systemName: "ellipsis.circle")
                                .accessibilityLabel(Text("pqPublish.story.leave.row"))
                        }
                        .accessibilityIdentifier("chapterStory.moreMenu")
                    }
                }
            }
            .modifier(PlayWave2DockHost(model: model, chapterID: chapterID, hidden: showGate || chapterVideo != nil || zoomedImage != nil || !visible, onMap: leave, nodeDestination: nodeDestination, ground: storyGround)) // G8 tools_popups #18-#20; G10-polish 1
    }

    /// G11 mp-5: MP `pages/play/index.wxml` L77-85 persistent top-left GTA-style mini-map radar button.
    /// Always visible while reading the story flow; tapping toggles back to the full map.
    @ViewBuilder private var miniMapRadarButton: some View {
        if visible && !showGate && !showStartState && chapterVideo == nil && zoomedImage == nil {
            Button {
                radarTapCount += 1
                leave()
            } label: {
                HStack(spacing: CYDS.Space.x2) {
                    ZStack {
                        Circle()
                            .fill(storyGround.opacity(0.75))
                            .frame(width: 30, height: 30)
                        Circle()
                            .strokeBorder(CYDS.Tone.text.opacity(0.28), lineWidth: 1)
                            .frame(width: 30, height: 30)
                        Circle()
                            .strokeBorder(CYDS.Tone.text.opacity(0.14), lineWidth: 1)
                            .frame(width: 18, height: 18)
                        Image(systemName: "location.north.fill")
                            .imageScale(.small)
                            .foregroundStyle(CYDS.Tone.text)
                            .accessibilityHidden(true)
                    }
                    if let dist = miniMapRadarDistance {
                        Text(verbatim: dist)
                            .cyText(.meta)
                            .monospacedDigit()
                            .foregroundStyle(CYDS.Tone.text)
                            .padding(.trailing, CYDS.Space.x1)
                    }
                }
                .padding(CYDS.Space.x1)
                .frame(minWidth: 44, minHeight: 44)
                .cyGlass(in: Capsule())
            }
            .buttonStyle(.plain)
            .cyHaptic(.impactLight, trigger: radarTapCount)
            .padding(.leading, CYDS.Space.pageX)
            .padding(.top, CYDS.Space.x2)
            .accessibilityLabel(Text("chapterHold.backToMap"))
            .accessibilityValue(Text(verbatim: miniMapRadarDistance ?? ""))
            .accessibilityIdentifier("chapterStory.miniMapRadar")
        }
    }

    private var miniMapRadarDistance: String? {
        guard model.hasCurrentMediaSnapshot, !model.unresolved, let snapshot = model.snapshot,
              let id = PlayTaskSummaryPresentation(snapshot: snapshot).currentNodeID,
              let node = snapshot.visibleNodes.first(where: { $0.id == id }) else { return nil }
        let stop = PlayHUDReading.nextStop(
            node: node,
            snapshot: snapshot,
            elapsedSeconds: 0,
            heading: nil,
            fix: SessionBackgroundLocationTracker.shared.freshFix(maxAge: 10),
            chinese: locale.language.languageCode?.identifier == "zh",
            unnamed: appLocalized("playRoute.unnamedStop", locale: locale)
        )
        return stop.distanceText
    }

    private var chapterStartState: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: CYSpacing.md) {
                Text("chapterStory.startState.title").font(.subheadline).foregroundStyle(.secondary)
                    .accessibilityAddTraits(.isHeader)
                ForEach(Array(startStateRows.enumerated()), id: \.offset) { _, row in
                    LabeledContent {
                        Text(verbatim: row.valueText).font(.title3.monospacedDigit())
                    } label: {
                        Text(verbatim: row.label).font(.title3)
                    }
                    .accessibilityElement(children: .combine)
                }
            }
            .frame(maxWidth: 480).frame(maxWidth: .infinity)
            .padding(CYSpacing.pageHorizontal)
        }
        .defaultScrollAnchor(.center)
        .scrollBounceBehavior(.basedOnSize)
        .safeAreaInset(edge: .bottom) {
            Button { showStartState = false } label: {
                Text("chapterStory.startState.go").frame(maxWidth: .infinity)
            }
            .buttonStyle(.cy(.primary))
            .frame(maxWidth: 480)
            .accessibilityIdentifier("chapterStory.startState.go")
            .padding(CYSpacing.pageHorizontal)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background { chapterStoryBackground }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("chapterStory.startState")
        .cyThemePlay(themeLook)
    }

    /// VoiceOver name of a picture: its caption, otherwise the chapter's name. Nil keeps the general name.
    private func pictureName(_ caption: String?) -> String? {
        [caption, chapterPosition?.name, chapter?.title].compactMap { $0?.trimmingCharacters(in: .whitespacesAndNewlines) }
            .first { !$0.isEmpty }
    }

    /// MP index.wxml:200 top bar 「{topicName} · {chapter.name}」 (the topic only when it differs from the chapter name);
    /// with neither known the page keeps 「章节故事」.
    private var readerTitle: String {
        let chapterName = (chapterPosition?.name ?? chapter?.title ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        let topic = (model.snapshot?.result.topicName ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        let parts = [topic.isEmpty || topic == chapterName ? "" : topic, chapterName].filter { !$0.isEmpty }
        return parts.isEmpty ? appLocalized("chapterStory.title", locale: .current) : parts.joined(separator: " · ")
    }

    @ViewBuilder private var chapterGateOverlay: some View {
        if showGate {
            let position = chapterPosition
            CYChapterGate(number: position?.number ?? 1, total: position?.total ?? 1,
                          title: chapter?.title ?? position?.name, subtitle: chapter?.description,
                          onContinue: {
                              chapterTap(endScreen: false)
                              withAnimation(CYMotion.fade) { showGate = false }
                              chapterEnter()
                          }, look: themeLook)
            .transition(.opacity)
            .onAppear { chapterEmit { tracker in tracker.shown(end: false).map { [$0] } ?? [] } }
        }
    }

    private var chapterStoryCovers: some View {
        chapterScroll
            // Pinch-zoom viewer: a 2-D pan surface, so it keeps the plain cover (the glass cover's drag-to-dismiss would
            // fight panning a zoomed image); it closes from its toolbar. Allowed in tools/v3_standard_baseline.json.
            .cyFullScreenCover(item: $zoomedImage) { item in
                if visible, scenePhase == .active, imageReader?.enabled == true {
                    ChapterStoryImageViewer(image: item.image, alt: item.alt)
                }
            }
            .safeAreaInset(edge: .bottom, spacing: 0) { chapterMiniPlayer }
            .background { chapterStoryBackground }
            .modifier(ChapterAtmosphereScheme(atmosphere: !NativeR2Flags.storyFlow && visible ? chapter?.atmosphere : nil))
            .environment(\.questifyCast, castModel?.context)
            .environment(\.playGameStage, gameStage)
            .cySheet(item: $castCard) { target in
                if let member = castModel?.config?.member(target.memberID) {
                    CastCharacterCard(member: member, trust: castModel?.trust[member.id] ?? 0,
                                      reachedChapters: reachedChapters, line: target.line, chapterID: chapterID,
                                      cast: castModel, mediaScope: mediaScope, makeAudio: makeAudio, imageReader: imageReader)
                }
            }
    }

    @ViewBuilder private var chapterMiniPlayer: some View {
        // P-083: native r2 keeps the mini player mounted when the app leaves the foreground so narration goes on.
        if NativeR2Flags.storyFlow, visible, audioMounted, makeAudio != nil, !orderedAudioURLs.isEmpty {
            NR2MiniAudioPlayer(title: chapter?.title ?? chapterPosition?.name, urls: orderedAudioURLs,
                               selected: audioURL.flatMap { currentAudioURLs.contains($0) ? $0 : nil },
                               scope: mediaScope, makeAudio: makeAudio, select: scopedAudioSelection(),
                               playRequest: audioPlayRequest, stateChanged: { audioState = $0 },
                               ducked: narrator?.ducked ?? false)
                .id(audioPresentationID)
        }
    }

    /// The flat colour of the story page: the look ground, the native r2 system ground, the r1 chapter atmosphere,
    /// else the page colour. Also the ground of the bottom dock band (G10-polish 1), so the two never differ.
    private var storyGround: Color {
        if let themeLook { return themeLook.colors.bg.swiftUIColor }
        if NativeR2Flags.storyFlow { return Color(uiColor: .systemBackground) }
        if visible, let atmosphere = chapter?.atmosphere { return CYPackedRGB.color(atmosphere.backgroundRGB) }
        return CYColor.bgPage
    }

    @ViewBuilder private var chapterStoryBackground: some View {
        storyGround.ignoresSafeArea()
        .overlay {
            if visible {
                CYStoryAtmosphereBackground(
                    look: themeLook,
                    scene: storyScene,
                    reduceMotion: reduceMotion || playReducedMotion
                )
                .ignoresSafeArea()
            }
        }
    }

    /// The scene for the paragraph at the top of the reader: the chapter atmosphere, or `awake` inside a dream block.
    private var storyScene: PlayStoryScene {
        let reading = segments.first { $0.id == readingSegmentID }
        var inDream = false
        if let reading, case .dream = reading.content { inDream = true }
        return PlayStoryScene.scene(for: chapter?.atmosphere, inDream: inDream)
    }

    private var chapterScroll: some View {
        ScrollViewReader { reader in
            ScrollView {
                VStack(spacing: 0) {
                    chapterFullBleedHero
                    chapterColumn
                        .padding(CYSpacing.pageHorizontal)
                        .padding(.bottom, CYDS.Size.tabBar + CYDS.Space.x6)
                        .frame(maxWidth: 720).frame(maxWidth: .infinity)
                }
                .simultaneousGesture(TapGesture().onEnded { revealSettled = true })
            }
            .ignoresSafeArea(edges: .top)
            .coordinateSpace(.named(Self.scrollSpace))
            .background(GeometryReader { proxy in
                Color.clear
                    .onAppear { viewportHeight = proxy.size.height }
                    .onChange(of: proxy.size.height) { _, height in viewportHeight = height }
            })
            .onPreferenceChange(ChapterSegmentOffsetKey.self) { offsets in
                revealNarration(offsets)
                enterLines(offsets)
                // The last segment whose top has reached the upper band is where the reader is.
                let order = segments.map(\.id)
                let reached = order.last { (offsets[$0] ?? .infinity) <= 120 } ?? order.first
                guard visible, let reached, reached != readingSegmentID, resumeTried else { return }
                readingSegmentID = reached
                readingStore.save(reached, key: readingKey)
            }
            .task(id: "\(readingKey ?? ""):\(segments.count)") {
                guard !Task.isCancelled, !resumeTried, visible, !segments.isEmpty, let capturedKey = readingKey else { return }
                resumeTried = true
                await Task.yield()
                guard !Task.isCancelled, visible, capturedKey == readingKey else { return }
                if let target = ChapterReadingPositionStore.resumeTarget(saved: readingStore.read(capturedKey), rendered: segments.map(\.id)) {
                    reader.scrollTo(target, anchor: .top)
                }
            }
        }
    }

    /// G11 mp-5: Full-bleed edge-to-edge cover or atmosphere art at top of story reading mode (0 pt horizontal margins,
    /// progressive blur + gradient melt into `storyGround`).
    @ViewBuilder private var chapterFullBleedHero: some View {
        if visible, chapter != nil, !model.leadHolds(chapterID: chapterID) {
            if let coverURL = chapterHeroCoverURL, NativeR2Flags.gameplayPieces, themeLook != nil {
                // cloud-1209: the hero melts into the page (elliptical mask + fade into the look ground).
                CYGameplayHeroBlend(look: themeLook, height: 280) {
                    CYAsyncImage(url: coverURL) { image in
                        image.resizable().scaledToFill()
                    } placeholder: {
                        storyGround
                    }
                }
            } else if let coverURL = chapterHeroCoverURL {
                CYFullBleedHero(height: 280, blurStart: 0.36) {
                    CYAsyncImage(url: coverURL) { image in
                        image.resizable().scaledToFill()
                    } placeholder: {
                        storyGround
                    }
                } caption: {
                    EmptyView()
                }
                .overlay(alignment: .bottom) {
                    LinearGradient(
                        stops: [
                            .init(color: .clear, location: 0.55),
                            .init(color: storyGround, location: 1.0)
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                    .allowsHitTesting(false)
                }
                .accessibilityHidden(true)
            } else {
                // Transparent top clearance below the status bar + mini-map radar so the full-screen
                // CYStoryAtmosphereBackground (Stardust snow / Paper fibres / Survival / Cyber grid) flows unbroken from y=0.
                Color.clear
                    .frame(maxWidth: .infinity)
                    .frame(height: 176)
                    .accessibilityHidden(true)
            }
        }
    }

    private var chapterHeroCoverURL: URL? {
        let topicCover = model.snapshot?.result.themeFacts.coverURL?.absoluteString
        if let url = PlayThemeCoverResolver.url(chapterCover: chapter?.cover, topicCover: topicCover) {
            return url
        }
        return PlayThemePresentationFacts.resolve(result: model.snapshot?.result, reader: themeReader)?.coverURL
    }

    /// Same column (leading). Each child is its own expression; empty pieces add no row.
    /// Native r2: MP `.chfull .st-line` paragraph gap (24 pt); r1 keeps 28 pt.
    private var chapterColumn: some View {
        VStack(alignment: .leading, spacing: NativeR2Flags.storyFlow ? CYStoryMetrics.paragraphGap : 28) {
            if visible, chapter != nil, model.leadHolds(chapterID: chapterID) {
                chapterLeadHold
            } else if visible, let chapter {
                chapterProgressBar
                chapterFlowOpener(chapter)
                chapterFlowEmpty
                chapterSegments
                chapterLockedStop(chapter)
                chapterGoToStart
                chapterStationFooter
                chapterThoughtSyncing
                chapterThoughtReadback
                chapterNarrationOrSelection
                chapterAudioGated
                chapterInlineAudio
                chapterStoryTasks
                chapterEnding(chapter)
            } else {
                chapterMissing
            }
        }
    }

    /// MP story-kit-card.js:41-80 (V3-15): this chapter's unfinished extension stops (sortId ≥ 100), or the several
    /// small stops of a chapter without a block flow, other than the stop being played.
    private var storyTaskNodes: [PlayNode] {
        guard let snapshot = model.snapshot, model.snapshot?.availability == .active else { return [] }
        let legacy = segments.isEmpty
        let nodes = snapshot.visibleNodes.enumerated().filter { index, node in
            node.chapterID == chapterID && !snapshot.isDone(node) && node.done != true
                && ((node.sortID ?? index + 1) >= 100 || legacy) && node.id != activeInlineNodeID
        }.map(\.element)
        let show = nodes.contains { ($0.sortID ?? 0) >= 100 } || nodes.count > 1
        return show ? nodes : []
    }

    private func storyTaskTitle(_ index: Int, _ node: PlayNode) -> String {
        let name = node.name ?? ""
        return "\(index + 1) · " + (name.isEmpty ? appLocalized("playRoute.unnamedStop", locale: locale) : name)
    }

    /// One row at the end of the flow, 延伸任务 · N; opens a half sheet listing each stop; a row opens that stop.
    @ViewBuilder private var chapterStoryTasks: some View {
        let tasks = storyTaskNodes
        if !tasks.isEmpty {
            Button { showsStoryTasks = true } label: {
                HStack(spacing: CYSpacing.sm) {
                    Image(systemName: "flag").foregroundStyle(CYColor.brand).accessibilityHidden(true)
                    Text("storyTasks.title").cyText(.bodyMedium)
                    Spacer()
                    Text(verbatim: String(tasks.count))
                        .cyNumericRoll(Double(tasks.count))
                        .foregroundStyle(.secondary)
                    Image(systemName: "chevron.right").font(.footnote).foregroundStyle(.tertiary).accessibilityHidden(true)
                }
                .frame(minHeight: CYSpacing.minTouchTarget)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(Text("storyTasks.a11y \(tasks.count)"))
            .accessibilityIdentifier("chapterStory.storyTasks")
            .sheet(isPresented: $showsStoryTasks) {
                NavigationStack {
                    List(Array(tasks.enumerated()), id: \.element.id) { index, node in
                        NavigationLink { nodeDestination(node.id) } label: {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(verbatim: storyTaskTitle(index, node)).cyText(.bodyMedium)
                                if let address = node.address, !address.isEmpty, node.addressHidden != true {
                                    Text(verbatim: address).cyText(.caption).foregroundStyle(.secondary)
                                }
                                if let desc = node.description, !desc.isEmpty {
                                    Text(verbatim: desc).cyText(.caption).foregroundStyle(.secondary)
                                        .fixedSize(horizontal: false, vertical: true)
                                }
                            }
                        }
                        .accessibilityIdentifier("chapterStory.storyTask.\(node.id)")
                    }
                    .navigationTitle(Text("storyTasks.title"))
                    .navigationBarTitleDisplayMode(.inline)
                    .toolbar {
                        ToolbarItem(placement: .confirmationAction) { Button("action.done") { showsStoryTasks = false } }
                    }
                }
                .presentationDetents([.large])
                .presentationDragIndicator(.visible)
            }
        }
    }

    /// MP pages/play/index.wxml:556-561 (P-08): the captain has not released this chapter — 等待放行, three breathing dots
    /// (still under Reduce Motion) and 返回地图. When the release lands the chapter opens in place.
    private var chapterLeadHold: some View {
        VStack(spacing: CYSpacing.lg) {
            Text("chapterHold.title").cyText(.sectionTitle)
                .cyShimmer(active: true)
                .accessibilityAddTraits(.isHeader)
                // MP index.wxml:614-624: no copy on this screen beyond 等待放行 and 返回地图; VoiceOver still hears why.
                .accessibilityHint(Text("chapterHold.detail"))
            Image(systemName: "ellipsis")
                .font(.title)
                .foregroundStyle(.secondary)
                .symbolEffect(.variableColor.iterative, options: .repeating, isActive: !(reduceMotion || playReducedMotion))
                .accessibilityHidden(true)
            Button { leave() } label: { Text("chapterHold.backToMap").frame(maxWidth: .infinity) }
                .buttonStyle(.cy(.secondary))
                .accessibilityIdentifier("chapterHold.back")
        }
        .frame(maxWidth: .infinity)
        .padding(.top, CYSpacing.xl)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("chapterHold")
    }

    /// Moonly-inspired segmented chapter progress bar (`— — — — —`) at the top of the story column.
    @ViewBuilder private var chapterProgressBar: some View {
        if let position = chapterPosition, position.total > 1 {
            let accent = themeLook?.colors.a.swiftUIColor ?? CYDS.Tone.text
            let ink = themeLook?.colors.ink.swiftUIColor ?? CYDS.Tone.text
            let glows = themeLook?.style == .stardust || themeLook?.style == .cyber
            HStack(spacing: CYDS.Space.x1) {
                ForEach(1...position.total, id: \.self) { index in
                    Capsule()
                        .fill(
                            index < position.number
                                ? accent.opacity(0.6)
                                : index == position.number
                                    ? accent
                                    : ink.opacity(0.16)
                        )
                        .frame(height: 3)
                        .shadow(color: glows && index == position.number ? accent.opacity(0.55) : .clear, radius: 4)
                }
            }
            .frame(maxWidth: .infinity)
            .accessibilityHidden(true)
            .accessibilityIdentifier("chapterStory.progressBar")
        }
    }

    @ViewBuilder private func chapterFlowOpener(_ chapter: ChapterStoryDocument) -> some View {
        if NativeR2Flags.storyFlow {
            let position = chapterPosition
            NR2ChapterOpener(number: position?.number, total: position?.total,
                             // Content-render item 1: caps now lead the flow; the opener keeps the chapter description.
                             title: chapter.title ?? position?.name, opening: chapter.description,
                             stats: chapterOpeningStats)
        } else if let title = chapter.title {
            CYHeroHeader(verbatim: title)
        }
    }

    @ViewBuilder private var chapterFlowEmpty: some View {
        if segments.isEmpty {
            if NativeR2Flags.storyFlow {
                CYEmptyState(systemImage: "book.closed", "chapterStory.empty")
            } else {
                CYEmptyState(systemImage: "book.closed", "chapterStory.empty")
            }
        }
    }

    private var chapterSegments: some View {
        ForEach(Array(segments.enumerated()), id: \.element.id) { index, segment in
            chapterSegmentRow(index: index, segment: segment)
        }
    }

    private func chapterSegmentRow(index: Int, segment: ChapterStorySegment) -> some View {
        // G10-looks: no stroke around a paragraph. MP `.chfull__para` is flowing text (index.wxss:445, 1685-1689);
        // the per-segment `cyThemeEdge` overlay drew a box around every paragraph, divider and button.
        let insets = storyTextInsets(segment)
        return segmentBody(segment)
            .padding(.leading, insets.leading)
            .padding(.trailing, insets.trailing)
            .frame(maxWidth: .infinity, alignment: .leading)
            .modifier(ChapterReadingReveal(index: index, settled: NativeR2Flags.storyFlow || revealSettled || reduceMotion))
            .modifier(ChapterSegmentScrollPop(enabled: !(reduceMotion || playReducedMotion)))
            .accessibilityIdentifier("chapterStory.segment." + segment.id)
            .id(segment.id)
            .background(GeometryReader { proxy in
                Color.clear.preference(key: ChapterSegmentOffsetKey.self,
                                       value: [segment.id: proxy.frame(in: .named(Self.scrollSpace)).minY])
            })
    }

    /// MP index.wxss:1686: a text paragraph reads in a book column (48 pt left, 32 pt right); wide blocks (games, images)
    /// and a line with a speaker in the margin keep the page inset. Native r2 only.
    private func storyTextInsets(_ segment: ChapterStorySegment) -> (leading: CGFloat, trailing: CGFloat) {
        guard NativeR2Flags.storyFlow else { return (0, 0) }
        let insets = CYStoryMetrics.textInsets(page: CYSpacing.pageHorizontal)
        switch segment.content {
        case .text: return insets
        case .line(let line):
            if marginName(line) == nil { return insets }
            return (0, insets.trailing)
        default: return (0, 0)
        }
    }

    @ViewBuilder private func chapterLockedStop(_ chapter: ChapterStoryDocument) -> some View {
        if let snapshot = model.snapshot, let stop = ChapterStoryProjection.lockedStop(chapter: chapter, snapshot: snapshot) {
            // Lock reason is the server's text; without one the reader still learns the flow is waiting, not over.
            Label {
                let fromServer = (snapshot.route?.lockReasons[stop.id] ?? stop.lockReason) != nil
                if readsChinese || !fromServer, let reason = snapshot.lockReason(stop), !reason.isEmpty { Text(verbatim: reason) }
                else { Text("chapterStory.lockedStop", tableName: "PlayFullStory") }
            } icon: { Image(systemName: "lock") }
            .font(CYTypography.caption).foregroundStyle(CYColor.textSecondary)
            .accessibilityIdentifier("chapterStory.lockedStop")
        }
    }

    /// r17 #6: the 「去起点」 card at the end of the chapter that holds the run's start (city orientation, run not started).
    @ViewBuilder private var chapterGoToStart: some View {
        if let snapshot = model.snapshot, let startLocation,
           let start = PlayFirstArrival.startStop(snapshot: snapshot, chapterID: chapterID) {
            ChapterGoToStartCard(node: start, location: startLocation, scope: mediaScope,
                                 makeExternalMaps: makeExternalMaps, onArrive: onArriveAtStart)
        }
    }

    /// MP utils/cast-play.js:196-200, 361-365: cast routes only, 「{章名} · 第N站 / 共M站」 where N is this chapter's done
    /// stops + 1 held to 1…M; a chapter without stops shows only its name. (The run-end chapter is not read in the app.)
    @ViewBuilder private var chapterStationFooter: some View {
        if castModel?.config != nil, let position = chapterPosition {
            let name = (position.name ?? chapter?.title ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            let progress = chapterProgress
            Group {
                if let progress, progress.total > 0 {
                    let at = min(max(progress.done + 1, 1), progress.total)
                    Text(verbatim: name.isEmpty ? "" : name + " · ") + Text("chapterStory.footer.station \(at) \(progress.total)")
                } else {
                    Text(verbatim: name)
                }
            }
            .font(.footnote.monospacedDigit())
            .cyTextSwap(value: progress?.done ?? -1)
            .cyNumericRoll(Double(progress?.done ?? 0))
            .foregroundStyle(.secondary)
            .frame(maxWidth: .infinity, alignment: .center)
            .accessibilityIdentifier("chapterStory.footer")
        }
    }

    @ViewBuilder private var chapterThoughtSyncing: some View {
        if model.thoughtSyncPhase == .syncing {
            ProgressView { Text("chapterStory.thought.syncing").cyShimmer(active: true) }
                .transition(.cyBlurSwap(distance: 0, reduceMotion: reduceMotion))
        }
    }

    @ViewBuilder private var chapterThoughtReadback: some View {
        if model.thoughtSyncPhase == .needsReadback {
            VStack(alignment: .leading, spacing: 8) {
                Text("chapterStory.thought.readback")
                Button("playx.refresh") { Task { await model.load() } }
                    .buttonStyle(.cy(.secondary, fullWidth: false))
            }
            .transition(.cyBlurSwap(distance: 0, reduceMotion: reduceMotion))
            .accessibilityIdentifier("chapterStory.thought.readback")
        }
    }

    @ViewBuilder private var chapterNarrationOrSelection: some View {
        if !NativeR2Flags.storyFlow {
            audioSelection
        }
    }

    @ViewBuilder private var chapterAudioGated: some View {
        if makeAudio == nil, !currentAudioURLs.isEmpty {
            Label("platform.audio.gated", systemImage: "speaker.slash")
                .font(CYTypography.caption).foregroundStyle(CYColor.textSecondary)
        }
    }

    @ViewBuilder private var chapterInlineAudio: some View {
        if !NativeR2Flags.storyFlow, let audioURL, audioMounted, scenePhase == .active, currentAudioURLs.contains(audioURL) {
            PlatformAudioHost(rawURL: audioURL, scope: mediaScope, makeModel: makeAudio)
        }
    }

    /// Multi-line endings keep the column's 28 pt gap via the same stack metrics.
    @ViewBuilder private func chapterEnding(_ chapter: ChapterStoryDocument) -> some View {
        if NativeR2Flags.storyFlow, let progress = chapterProgress, progress.done == progress.total {
            let position = chapterPosition
            let facts = chapterEndFacts
            // Content-render item 1: the closing cap is now the last paragraph of the flow, not a footer line.
            NR2ChapterFooter(closing: nil, done: progress.done, total: progress.total,
                             nextTitle: position?.next, number: position?.number, title: position?.name ?? chapter.title,
                             elapsed: facts.elapsed, puzzleScore: facts.puzzleScore,
                             reward: facts.reward, onContinue: { chapterTap(endScreen: true); leave() })
                .onAppear { chapterEndShown(isFinal: position?.next == nil) }
        } else if NativeR2Flags.storyFlow {
            VStack(alignment: .leading, spacing: 28) {
                Text("chapterStory.end").font(.footnote).foregroundStyle(.secondary)
                Button { leave() } label: { Text("chapterStory.return").frame(maxWidth: .infinity) }
                    .buttonStyle(.cy(.secondary))
            }
        } else if let progress = chapterProgress, progress.done == progress.total {
            VStack(alignment: .leading, spacing: 28) {
                // Mini-program chapter-flip end card: the chapter is complete, the next stop is named.
                let position = chapterPosition
                let facts = chapterEndFacts
                // MP chapter-flip-data.js:51-55 order: 用时 · 本章得分 · 站; a fact the run can't read is left out.
                CYChapterEndCard(number: position?.number ?? 1, title: position?.name ?? chapter.title,
                    stats: [
                        CYStoryStat(key: "chapterFlip.stat.time", value: facts.elapsed),
                        CYStoryStat(key: "chapterFlip.stat.chapterScore", value: facts.puzzleScore.map(String.init)),
                        CYStoryStat(key: "chapterFlip.stat.stops", value: "\(progress.done)/\(progress.total)"),
                    ].filter { $0.value != nil },
                    nextTitle: position?.next, reward: facts.reward, onContinue: { chapterTap(endScreen: true); leave() })
                .onAppear { chapterEndShown(isFinal: position?.next == nil) }
            }
        } else {
            VStack(alignment: .leading, spacing: 28) {
                Text("chapterStory.end").cyText(.meta).foregroundStyle(CYColor.textTertiary)
                // Same as the story-flow end above: returning is the stroked secondary, not a white primary.
                CYPillButton("chapterStory.return", style: .secondary) { leave() }
            }
        }
    }

    private var missingState: ChapterMissingState {
        .resolve(phase: model.phase, offline: model.showsLastGoodRead || model.storyArchiveSource == .offline
                 || !SharedNetworkReachabilityState.shared.isOnline)
    }

    @ViewBuilder private var chapterMissing: some View {
        Group {
            switch missingState {
            case .loading:
                CYSkeleton(variant: .detail, label: "homeFeed.loading")
                    .transition(.cyBlurSwap(distance: 0, reduceMotion: reduceMotion))
                    .accessibilityIdentifier("chapterStory.loading")
            case .offline:
                CYEmptyState(systemImage: "wifi.slash", "offline.recovery.headline",
                             actionTitle: "homeFeed.retry", actionIdentifier: "chapterStory.offline.retry", kind: .offline, action: reload)
                    .transition(.cyBlurSwap(distance: 0, reduceMotion: reduceMotion))
                    .accessibilityIdentifier("chapterStory.offline")
            case .failed:
                CYEmptyState(systemImage: "exclamationmark.triangle", "chapterStory.unavailable", detailVerbatim: failureDetail,
                             actionTitle: "homeFeed.retry", actionIdentifier: "chapterStory.error.retry", kind: .failure, action: reload)
                    .transition(.cyBlurSwap(distance: 0, reduceMotion: reduceMotion))
                    .accessibilityIdentifier("chapterStory.error")
            case .unavailable:
                // The read has settled and this chapter is not in it (locked, withdrawn): the page says so and can read again.
                CYEmptyState(systemImage: "lock", "chapterStory.unavailable", detail: "chapterStory.unavailable.detail",
                             actionTitle: "playx.refresh", actionIdentifier: "chapterStory.gate.refresh", action: reload)
                    .transition(.cyBlurSwap(distance: 0, reduceMotion: reduceMotion))
                    .accessibilityIdentifier("chapterStory.gate")
            }
        }
        .cyMotion(.smooth, value: model.phase)
    }
    private func reload() { Task { await model.load() } }
    private var readsChinese: Bool { locale.language.languageCode?.identifier == "zh" }
    /// The server's own reason in Chinese; our line in English and for anything that is not a sentence for a player.
    private var failureDetail: String {
        if readsChinese, case .rejected(_, let message)? = model.issue, let reason = PlayerSafeMessage.display(message) { return reason }
        if model.issue == .staleSession { return appLocalized("playx.session.changed", locale: locale) }
        return appLocalized("playx.error.mp", locale: locale)
    }

    /// r1 paragraph. G10-looks: with a look or a 「[手写]」 mark the story face sits on the Text itself; before, the outer
    /// `.font` lost to the inner `cyText` font, so `storyFont` and the hand face never showed.
    @ViewBuilder private func legacyStoryText(_ text: String, hand: Bool) -> some View {
        if hand || storyFont != nil {
            Text(verbatim: text).cyStoryParagraph(hand: hand, storyFont: storyFont)
                .fixedSize(horizontal: false, vertical: true).textSelection(.enabled)
        } else {
            Text(verbatim: text).cyText(.body)
                .foregroundStyle(CYColor.textPrimary).fixedSize(horizontal: false, vertical: true).textSelection(.enabled)
        }
    }

    @ViewBuilder private func segmentBody(_ segment: ChapterStorySegment) -> some View {
        switch segment.content {
        case .text(let text) where NativeR2Flags.storyFlow:
            NR2NarrationText(text: text, hand: segment.hand, storyFont: storyFont)
                .cyLookLineEntrance(lineEntranceStyle, characters: text.count, revealed: lineRevealed(segment),
                                    speed: lineEntranceSpeed(segment))
        case .text(let text):
            legacyStoryText(text, hand: segment.hand)
                .cyLookLineEntrance(lineEntranceStyle, characters: text.count, revealed: lineRevealed(segment),
                                    speed: lineEntranceSpeed(segment))
        case .image(let url):
            ChapterStoryArtwork(url: url, alt: segment.alt, reader: imageReader, name: pictureName(segment.alt)) { image in
                zoomedImage = .init(image: image, alt: pictureName(segment.alt))
            }
                .id(mediaScope)
        case .audio(let url):
            let selectAudio = scopedAudioSelection()
            let active = audioURL == url && audioState == .playing
            VStack(alignment: .leading, spacing: 8) {
                // MP index.wxml:291 「播放这段音频」. Pause shows only while this clip really plays.
                Button { selectAudio(url) } label: {
                    Label {
                        Text(active ? "platform.audio.pause" : "chapterStory.playAudio")
                    } icon: {
                        Image(systemName: active ? "pause.fill" : "speaker.wave.2")
                            .cyIconSwap(value: active)
                    }
                }
                .buttonStyle(.cy(.secondary, fullWidth: false))
                .disabled(makeAudio == nil)
                if NativeR2Flags.storyFlow, audioURL == url, audioState == .failed || audioState == .gated {
                    Text(audioState == .failed ? "platform.audio.failed" : "platform.audio.gated")
                        .font(CYTypography.caption).foregroundStyle(CYColor.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                if let transcript = segment.alt {
                    // MP index.wxml:293 (#18): the transcript 「文字稿：…」 stays visible under the button.
                    Text("chapterStory.transcript.line \(transcript)")
                        .cyText(.body).foregroundStyle(CYColor.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                        .textSelection(.enabled).frame(maxWidth: .infinity, alignment: .leading)
                        .accessibilityIdentifier("chapterStory.transcript." + segment.id)
                }
            }
        case .divider:
            CYStoryGlowDivider()
        case .unsupported:
            Label { Text("chapterStory.unsupportedBlock", tableName: "PlayFullStory") } icon: { Image(systemName: "square.dashed") }
                .font(CYTypography.caption).foregroundStyle(CYColor.textSecondary)
                .accessibilityIdentifier("chapterStory.unsupported")
        case .voice(let speaker, let text) where NativeR2Flags.storyFlow:
            NR2VoiceText(speaker: speaker, text: text, color: NR2VoiceText.color(for: speaker))
        case .voice(let speaker, let text):
            VStack(alignment: .leading, spacing: 8) {
                if !speaker.isEmpty { Text(verbatim: speaker).font(CYTypography.caption).foregroundStyle(CYColor.textSecondary) }
                Text(verbatim: text).cyText(.body).italic().foregroundStyle(CYColor.textPrimary)
                    .fixedSize(horizontal: false, vertical: true).textSelection(.enabled)
            }.frame(maxWidth: .infinity, alignment: .leading).cyStoryCard()
                .accessibilityElement(children: .combine)
        case .reveal(let speaker, let lines):
            // MP index.wxml:313-316: the reply on the left like a received bubble; the name only when set; every line shown.
            VStack(alignment: .leading, spacing: 6) {
                if !speaker.isEmpty { Text(verbatim: speaker).font(.caption).foregroundStyle(.secondary) }
                ForEach(Array(lines.enumerated()), id: \.offset) { _, line in
                    Text(verbatim: line)
                        .font(storyFont != nil ? CYStoryFont.font(storyFont: storyFont, hand: true) : .body)
                        .fixedSize(horizontal: false, vertical: true).textSelection(.enabled)
                        .padding(.horizontal, 14).padding(.vertical, 10)
                        .background(CYStoryInk.card(themeLook), in: RoundedRectangle(cornerRadius: CYRadius.xl, style: .continuous))
                        .frame(maxWidth: 520, alignment: .leading)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityIdentifier("chapterStory.reveal")
        case .dream(let title, let images):
            let albumTitle = title.flatMap { $0.isEmpty ? nil : $0 } ?? appLocalized("chapterStory.album.untitled", locale: .current)
            // MP index.wxml:271-283: one strip of the album's photos and 「{title 或 相册} · N 张 · 点开看」; a tile opens it.
            VStack(alignment: .leading, spacing: 10) {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(alignment: .top, spacing: 10) {
                        ForEach(Array(images.enumerated()), id: \.offset) { _, item in
                            VStack(alignment: .leading, spacing: 6) {
                                ChapterStoryArtwork(url: item.url, alt: item.line, reader: imageReader, name: pictureName(item.line)) { image in
                                    zoomedImage = .init(image: image, alt: pictureName(item.line))
                                }
                                    .id(mediaScope)
                                    .frame(width: 200, height: 150)
                                if let line = item.line, !line.isEmpty {
                                    Text(verbatim: line).font(.footnote).foregroundStyle(.secondary)
                                        .fixedSize(horizontal: false, vertical: true).textSelection(.enabled)
                                }
                            }
                            .frame(width: 200, alignment: .leading)
                        }
                    }
                }
                .scrollClipDisabled()
                Text("chapterStory.album.caption \(albumTitle) \(images.count)")
                    .font(.footnote).foregroundStyle(.secondary).monospacedDigit()
                    .accessibilityAddTraits(.isHeader)
            }
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier("chapterStory.album")
        case .thought(let name, let description):
            VStack(alignment: .leading, spacing: 8) {
                // MP index.wxml:325 kicker 「得到一个念头」 above the name.
                Text("chapterStory.thought.kicker", tableName: "PlayFullStory").font(.caption).foregroundStyle(.secondary)
                Label { Text(verbatim: name).cyText(.cardTitle) } icon: { Image(systemName: "lightbulb") }
                if let description {
                    Text(verbatim: description).cyText(.body).foregroundStyle(CYColor.textSecondary)
                        .fixedSize(horizontal: false, vertical: true).textSelection(.enabled)
                }
            }.frame(maxWidth: .infinity, alignment: .leading).cyStoryCard()
                .accessibilityElement(children: .combine)
        case .line(let line) where NativeR2Flags.storyFlow:
            let member = marginMember(line)
            VStack(alignment: .leading, spacing: 6) {
                NR2RoleLineRow(name: marginName(line), text: line.text, member: member,
                               openCard: member.map { picked in { castCard = ChapterStoryCastCard(memberID: picked.id, line: line) } },
                               hand: segment.hand, storyFont: storyFont)
                if member != nil || line.audioURL != nil || line.blockKey != nil {
                    CastVoiceButton(line: line, member: member, chapterID: chapterID, cast: castModel,
                                    mediaScope: mediaScope, makeAudio: makeAudio, compact: true)
                        .padding(.leading, marginName(line) == nil ? 0 : 72)
                }
                CastRememberedLines(members: (castModel?.config).map { config in
                    line.rememberedBy.compactMap { config.member($0) }
                } ?? [])
            }
        case .line(let line):
            let member = marginMember(line)
            VStack(alignment: .leading, spacing: 6) {
                ChapterStoryLineView(name: marginName(line), text: line.text, margin: marginName(line) == nil ? 0 : 72,
                                     onTapName: member.map { picked in { castCard = ChapterStoryCastCard(memberID: picked.id, line: line) } })
                if member != nil || line.audioURL != nil || line.blockKey != nil {
                    CastVoiceButton(line: line, member: member, chapterID: chapterID, cast: castModel,
                                    mediaScope: mediaScope, makeAudio: makeAudio, compact: true)
                }
                CastRememberedLines(members: (castModel?.config).map { config in
                    line.rememberedBy.compactMap { config.member($0) }
                } ?? [])
            }
        case .optionalReading(let subtitle, let paragraphs):
            ChapterOptionalReadingCard(subtitle: subtitle, paragraphs: paragraphs)
        case .choice(let choice):
            VStack(alignment: .leading, spacing: 10) {
                if let question = choice.question {
                    Text(verbatim: question).font(.body).fixedSize(horizontal: false, vertical: true)
                }
                ForEach(Array(choice.options.enumerated()), id: \.offset) { index, option in
                    Button {
                        CYHaptic.select()
                        Task { await castModel?.pick(choice, optionIndex: index) }
                    } label: {
                        HStack(alignment: .firstTextBaseline, spacing: 10) {
                            Text(verbatim: String(index + 1)).font(.body.monospacedDigit()).foregroundStyle(.secondary)
                            Text(verbatim: option.text).font(.body).multilineTextAlignment(.leading)
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }
                    }
                    .buttonStyle(.cy(.secondary))
                    .accessibilityIdentifier("chapterStory.choice.\(index)")
                }
            }
        case .game(let id):
            if let journey = journeyModel?(id) {
                JourneyRoleViewInlineHost(model: journey.roleContent, sessionIdentity: model.identity,
                    runID: model.snapshot?.route?.sessionID, stateVersion: model.snapshot?.route?.version)
            }
            if let node = model.snapshot?.visibleNodes.first(where: { $0.id == id }),
               node.hasAdvancedPrerequisite, let advanced = advancedModel?(id) {
                PlayInteractionBoundContent(context: model.interactionContext) { advancedContext in
                ChapterStoryGameHost(advanced: advanced, device: deviceModel?(id), mediaScope: mediaScope,
                    makeAudio: makeAudio, approvedArtworkHosts: approvedArtworkHosts, makeSensorProvider: makeSensorProvider, spatialApproval: spatialApproval, fallback: { nodeDestination(id) },
                    variables: { advancedVariables.merge($0) { _, new in new } },
                    ready: { try? model.acceptAdvanced($0, context: advancedContext) },
                    inline: { activeInlineNodeID = id },
                    dirty: { value in if value { dirtyNodes.insert(id) } else { dirtyNodes.remove(id) } })
                }.id(id)
            } else {
                NavigationLink { nodeDestination(id) } label: { Label("chapterStory.play", systemImage: "play.circle") }
                    .buttonStyle(.cy(.secondary))
            }
        }
    }
    @ViewBuilder private var audioSelection: some View {
        if let selection = PlatformChapterAudioSelection.resolve(snapshot: model.snapshot, nodeID: nodeID, extras: model.extras, currentRead: visible) {
            let selectAudio = scopedAudioSelection()
            VStack(alignment: .leading, spacing: 12) {
                if let url = selection.narrationURL {
                    Button { selectAudio(url) } label: {
                        Label {
                            Text("chapterStory.narration")
                        } icon: {
                            Image(systemName: audioURL == url ? "pause.fill" : "headphones")
                                .cyIconSwap(value: audioURL == url)
                        }
                    }
                }
                if let url = selection.guideURL {
                    Button { selectAudio(url) } label: {
                        Label {
                            Text("chapterStory.guide")
                        } icon: {
                            Image(systemName: audioURL == url ? "pause.fill" : "location.circle")
                                .cyIconSwap(value: audioURL == url)
                        }
                    }
                }
            }
            .cyHaptic(.selection, trigger: audioURL)
            .disabled(makeAudio == nil)
        }
    }
    private func scopedAudioSelection() -> (String) -> Void {
        let expectedIdentity = model.identity
        let expectedPresentationID = audioPresentationID
        return { url in
            guard let expectedIdentity, expectedIdentity == model.identity else { return }
            guard expectedPresentationID == audioPresentationID else { return }
            selectAudio(url)
        }
    }
    private func selectAudio(_ url: String) {
        guard makeAudio != nil else { return }
        // P-083: native r2 also accepts the Lock Screen "next" while in the background.
        guard audioMounted, scenePhase == .active || NativeR2Flags.storyFlow, currentAudioURLs.contains(url) else { return }
        audioURL = url
        audioPlayRequest += 1
    }
    private func leave() { if dirtyNodes.isEmpty { dismiss() } else { confirmLeave = true } }

    // MARK: r17-L04 chapter analytics (records only; never changes navigation)

    private func chapterEmit(_ body: (inout PlayChapterAnalyticsTracker) -> [PlayChapterAnalyticsTracker.Emission]) {
        guard PlayStageAnalyticsGate.enabled, let analytics else { return }
        let scopeTopic: Int? = { if case .topic(let id) = model.scope { return id }; return nil }()
        var tracker = chapterAnalytics ?? PlayChapterAnalyticsTracker(topicID: model.snapshot?.result.topicID ?? scopeTopic,
            runID: model.snapshot?.route?.sessionID, chapterID: chapterID, chapterIndex: chapterPosition?.number ?? 0)
        let emissions = body(&tracker)
        chapterAnalytics = tracker
        for emission in emissions { PlayChapterAnalyticsTracker.send(emission, via: analytics, chapterID: chapterID) }
    }

    private func chapterEnter() { chapterEmit { tracker in tracker.enter(look: nil).map { [$0] } ?? [] } }
    private func chapterTap(endScreen: Bool) { chapterEmit { tracker in tracker.tap(blocked: .none, endScreen: endScreen) } }
    private func chapterEndShown(isFinal: Bool) { chapterEmit { tracker in tracker.shown(end: true, isFinal: isFinal).map { [$0] } ?? [] } }
    /// MP `openLeaveConfirm`: unsaved answers keep the discard confirm; otherwise ask 回到主题列表？.
    private func askTopicReturn() { if dirtyNodes.isEmpty { confirmTopicReturn = true } else { confirmLeave = true } }
    private var reachedChapters: Set<Int> {
        guard let snapshot = model.snapshot else { return [] }
        return Set(snapshot.visibleNodes.compactMap { snapshot.isDone($0) ? $0.chapterID : nil })
    }
    private func marginName(_ line: ChapterStoryLine) -> String? {
        switch line.speaker {
        case .cast(let id): return castModel?.config?.member(id)?.name
        case .player: return castModel?.profile?.name ?? CastStoryVariables.playerFallback
        case .named(let name): return name
        case nil: return nil
        }
    }
    private func marginMember(_ line: ChapterStoryLine) -> CastMember? {
        if case .cast(let id) = line.speaker { return castModel?.config?.member(id) }
        return nil
    }
}

@MainActor private struct ChapterStoryGameHost: View {
    @Bindable var advanced: PlayAdvancedCoordinator
    let device: PlayDeviceCaptureCoordinator?
    let mediaScope: UUID
    let makeAudio: (@MainActor () -> PlatformAudioPlayback)?
    var approvedArtworkHosts: Set<String> = []
    var makeSensorProvider: (@MainActor () -> any PlayKitSensorProviding)? = nil
    var spatialApproval = PlayKitSpatialApproval()
    let fallback: () -> AnyView
    let variables: ([String: PlayWireValue]) -> Void
    let ready: (PlayAdvancedState) -> Void
    let inline: () -> Void
    let dirty: (Bool) -> Void
    @State private var selection = ChapterInlineKitSelection()
    @State private var hasDraft = false
    @State private var requestedKind: PlayKitScreenKind?
    @State private var confirmSwitch = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            if let state = advanced.state, advanced.isCurrent {
                if state.inline, let kind = selection.selected ?? ChapterInlineKitSelection.preferred(in: state) {
                    kindNavigation(state, current: kind)
                    PlayKitInlineHost(model: advanced, kind: kind, device: device, mediaScope: mediaScope,
                        makeAudio: makeAudio, approvedArtworkHosts: approvedArtworkHosts, reportDirty: { value in
                            // A disappearing previous form must not clear a newer form's draft flag.
                            guard selection.sessionID == state.sessionID, selection.selected == kind else { return }
                            hasDraft = value; dirty(value)
                        }, makeSensorProvider: makeSensorProvider, spatialApproval: spatialApproval)
                        .id("\(state.sessionID):\(kind.rawValue)")
                        .transition(.cyBlurSwap(distance: 0, reduceMotion: reduceMotion))
                } else {
                    if state.inline && !state.isMultiplayer && state.config["leaderboard"]["enabled"].bool != true {
                        CYEmptyState(systemImage: "rectangle.slash", "playkit.unavailable")
                    }
                    NavigationLink { fallback() } label: { Label("chapterStory.play", systemImage: "play.circle") }
                    .buttonStyle(.cy(.secondary))
                }
                if state.inline && (state.isMultiplayer || state.config["leaderboard"]["enabled"].bool == true) {
                    PlayAdvancedInlineTeamHost(model: advanced)
                }
            } else if advanced.phase == "loading" {
                ProgressView { Text("chapterStory.loadingGame").cyShimmer(active: true) }
                    .transition(.cyBlurSwap(distance: 0, reduceMotion: reduceMotion))
            } else {
                if let issue = advanced.issue { PlayExperienceIssueView(issue: issue) }
                Button("chapterStory.loadGame") { Task { await advanced.start() } }
                    .buttonStyle(.cy(.secondary))
                    .transition(.cyBlurSwap(distance: 0, reduceMotion: reduceMotion))
            }
        }
        .cyMotion(.smooth, value: advanced.phase)
        .task { await advanced.start(); publish() }
        .onChange(of: advanced.state) { _, _ in publish() }
        // G11: the switch confirm is a sheet with pinned buttons (was a system action sheet); same copy.
        .modifier(PlayConfirmSheet(isPresented: $confirmSwitch, title: "chapterStory.switchQuestion",
                                   message: "chapterStory.switchBody", confirmTitle: "chapterStory.switchDiscard",
                                   cancelTitle: "chapterStory.keepEditing", identifier: "chapterStory.switch",
                                   onConfirm: confirmKindSwitch, onCancel: { requestedKind = nil }))
        // PLAY-r11-1: inline station 背景音乐 (MP pages/play/index.js:7948 `_syncStationBgm(view.playKit.backgroundMusic)`).
        .task(id: PlayThemeMusicKey(url: advanced.state?.playKit["backgroundMusic"]["audioUrl"].text,
                                    enabled: PlatformBGMPreference.isEnabled(in: .standard))) {
            let music = advanced.state.map { $0.inline ? $0.playKit["backgroundMusic"] : .null }
            PlayBackgroundMusic.shared.syncStation(rawURL: music?["audioUrl"].text, loop: music?["loop"].bool != false,
                                                   enabled: PlatformBGMPreference.isEnabled(in: .standard), approvedHosts: approvedArtworkHosts)
        }
        .onDisappear { dirty(false); PlayBackgroundMusic.shared.stopStation() }
        // QA-093: the chapter page is pushed; the inline kit hosts its own camera / library sheets. A stop page pushed
        // from here shares `device` and keeps a capture it started.
        .modifier(PlayNativeDeviceSheets(provider: device?.nativeDeviceHost, onLeave: { device?.cancel() }))
    }
    @ViewBuilder private func kindNavigation(_ state: PlayAdvancedState, current: PlayKitScreenKind) -> some View {
        let kinds = PlayKitScreenKind.present(in: state)
        if !kinds.isEmpty && (kinds.count > 1 || !kinds.contains(current)) {
            Menu {
                ForEach(kinds) { kind in
                    Button { requestKind(kind) } label: {
                        Label(LocalizedStringKey("playkit.kind." + kind.rawValue), systemImage: kind == current ? "circle.inset.filled" : ChapterInlineKitSelection.complete(kind, in: state) ? "checkmark.circle" : "circle")
                    }
                }
            } label: {
                Label("chapterStory.chooseTask", systemImage: "list.bullet")
                    .frame(minHeight: CYSpacing.minTouchTarget).contentShape(Rectangle())
            }
                .disabled(advanced.pending != nil || advanced.phase != "ready")
                .accessibilityIdentifier("chapterStory.chooseTask")
            if ChapterInlineKitSelection.complete(current, in: state),
               let next = ChapterInlineKitSelection.preferred(in: state, excluding: current) {
                Button("chapterStory.nextTask") { requestKind(next) }
                    .buttonStyle(.cy(.secondary, fullWidth: false))
                    .disabled(advanced.pending != nil || advanced.phase != "ready")
                    .accessibilityIdentifier("chapterStory.nextTask")
            }
        }
    }
    private func requestKind(_ kind: PlayKitScreenKind) {
        guard kind != selection.selected, advanced.isCurrent, advanced.pending == nil, advanced.phase == "ready" else { return }
        if hasDraft { requestedKind = kind; confirmSwitch = true }
        else { switchKind(kind) }
    }
    private func confirmKindSwitch() {
        if let requestedKind { switchKind(requestedKind) }
        requestedKind = nil
    }
    private func switchKind(_ kind: PlayKitScreenKind) {
        guard advanced.isCurrent, advanced.pending == nil, advanced.phase == "ready", let state = advanced.state,
              selection.select(kind, in: state) else { return }
        device?.cancel(); hasDraft = false; dirty(false)
        // Only this local form's identity changes. The authoritative state and pending journal are untouched.
    }
    private func publish() {
        guard advanced.isCurrent, let state = advanced.state else { return }
        if selection.sessionID != state.sessionID { hasDraft = false; requestedKind = nil; confirmSwitch = false; dirty(false) }
        // Keep the frozen action's recovery screen even if a readback removes its segment.
        selection.reconcile(state, preservingDraft: hasDraft || advanced.pending != nil)
        if state.inline { inline() }
        variables(state.storyVariables)
        if state.readyForBase { ready(state) }
    }
}
/// What the reader shows while its chapter can't be read. A running read or send is never "not available".
enum ChapterMissingState: Equatable {
    case loading, offline, failed, unavailable
    static func resolve(phase: PlayExperienceCoordinator.Phase, offline: Bool) -> ChapterMissingState {
        switch phase {
        case .loading, .reviewing, .submitting: return .loading
        case .failed: return offline ? .offline : .failed
        case .needsReadback, .unknown: return offline ? .offline : .unavailable
        case .idle, .ready: return .unavailable
        }
    }
}

private struct ChapterSegmentOffsetKey: PreferenceKey {
    static let defaultValue: [String: CGFloat] = [:]
    static func reduce(value: inout [String: CGFloat], nextValue: () -> [String: CGFloat]) { value.merge(nextValue()) { $1 } }
}
extension ChapterStoryView { static let scrollSpace = "chapterStory.scroll" }

struct ChapterStoryZoomedImage: Identifiable {
    let id = UUID()
    let image: UIImage
    let alt: String?
}

/// U04-04 image zoom: pinch / double-tap, alt text kept as the label, Close always reachable.
@MainActor private struct ChapterStoryImageViewer: View {
    let image: UIImage
    let alt: String?
    @Environment(\.dismiss) private var dismiss
    @State private var scale: CGFloat = 1
    @State private var settled: CGFloat = 1
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    var body: some View {
        NavigationStack {
            GeometryReader { proxy in
                ScrollView([.horizontal, .vertical]) {
                    Image(uiImage: image).resizable().scaledToFit()
                        .frame(width: proxy.size.width * scale)
                        .frame(minHeight: proxy.size.height)
                        .accessibilityLabel(alt.map { Text(verbatim: $0) } ?? Text("chapterStory.artwork"))
                        .accessibilityIdentifier("chapterStory.zoom.image")
                        // G6-a11y: VoiceOver's three-finger zoom stands in for the pinch and the double tap.
                        .accessibilityZoomAction { action in
                            switch action.direction {
                            case .zoomIn: scale = min(4, scale + 1)
                            case .zoomOut: scale = max(1, scale - 1)
                            @unknown default: break
                            }
                            settled = scale
                        }
                }
            }
            .gesture(MagnifyGesture().onChanged { scale = min(4, max(1, settled * $0.magnification)) }.onEnded { _ in settled = scale })
            .onTapGesture(count: 2) { withAnimation(reduceMotion ? nil : CYMotion.fade) { scale = scale > 1 ? 1 : 2; settled = scale } }
            .background(CYColor.bgPage.ignoresSafeArea())
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button { dismiss() } label: { Text("chapterStory.zoom.close", tableName: "PlayFullStory") }
                        .accessibilityIdentifier("chapterStory.zoom.close")
                }
            }
            .navigationBarTitleDisplayMode(.inline)
        }
    }
}

@MainActor private struct ChapterStoryArtwork: View {
    let url: String
    var alt: String? = nil
    let reader: (any RetainedPublicImageReading)?
    /// Spoken name of the loaded picture; `alt` is the caption shown when it is missing.
    var name: String? = nil
    var zoom: ((UIImage) -> Void)? = nil
    @State private var image: UIImage?
    @State private var loading = false
    @State private var failed = false
    @State private var attempt = 0
    @State private var imageRequestID = UUID()
    @State private var loadedURL: String?
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private struct RequestKey: Hashable {
        let url: String
        let attempt: Int
        let enabled: Bool
        let active: Bool
    }
    private var requestKey: RequestKey {
        .init(url: url, attempt: attempt, enabled: reader?.enabled == true, active: scenePhase == .active)
    }
    var body: some View {
        Group {
            if !requestKey.enabled || !requestKey.active {
                VStack(alignment: .leading, spacing: 8) {
                    Label("chapterStory.imageGated", systemImage: "photo")
                    if let alt { Text(verbatim: alt).cyText(.body).foregroundStyle(CYColor.textPrimary) }
                }.frame(maxWidth: .infinity, alignment: .leading)
            }
            else if let image, loadedURL == url {
                Button { zoom?(image) } label: { Image(uiImage: image).resizable().scaledToFit() }
                    .buttonStyle(.plain)
                    .accessibilityLabel(name.map { Text(verbatim: $0) } ?? Text("chapterStory.artwork"))
                    .accessibilityHint(Text("chapterStory.zoom.hint", tableName: "PlayFullStory"))
                    .accessibilityIdentifier("chapterStory.image")
            }
            else if loading { ProgressView("chapterStory.loadingImage").cyShimmer(active: true).transition(.cyBlurSwap(distance: 0, reduceMotion: reduceMotion)) }
            else if failed {
                // Slow or failed media: the alt text still carries the evidence, and the reader can retry.
                VStack(alignment: .leading, spacing: 8) {
                    Label("chapterStory.imageFailed", systemImage: "photo")
                    if let alt { Text(verbatim: alt).cyText(.body).foregroundStyle(CYColor.textPrimary) }
                    Button { attempt += 1 } label: { Text("chapterStory.image.retry", tableName: "PlayFullStory") }
                        .buttonStyle(.cy(.secondary, fullWidth: false))
                        .accessibilityIdentifier("chapterStory.image.retry")
                }.frame(maxWidth: .infinity, alignment: .leading)
            }
            else {
                VStack(alignment: .leading, spacing: 8) {
                    Label("chapterStory.imageGated", systemImage: "photo")
                    if let alt { Text(verbatim: alt).cyText(.body).foregroundStyle(CYColor.textPrimary) }
                }.frame(maxWidth: .infinity, alignment: .leading)
            }
        }.frame(maxWidth: .infinity).clipShape(RoundedRectangle(cornerRadius: CYRadius.card))
        .task(id: requestKey) {
            guard !Task.isCancelled else { return }
            let captured = requestKey
            let requestID = UUID()
            imageRequestID = requestID
            image = nil; loadedURL = nil; failed = false; loading = false
            guard captured.enabled, captured.active, let reader, let source = URL(string: captured.url) else { return }
            loading = true
            defer { if imageRequestID == requestID { loading = false } }
            do {
                let bytes = try await reader.image(url: source)
                try Task.checkCancellation()
                guard imageRequestID == requestID else { return }
                guard captured == requestKey else { return }
                let sanitized = try RetainedImageSanitizer.sanitize(bytes)
                try Task.checkCancellation()
                guard imageRequestID == requestID else { return }
                guard captured == requestKey else { return }
                guard let decoded = UIImage(data: sanitized.jpeg) else {
                    if imageRequestID == requestID && captured == requestKey { failed = true }
                    return
                }
                loadedURL = captured.url; image = decoded
            } catch RetainedImageFailure.disabled {
                // The host is not approved: the plain placeholder stays, without a Retry that cannot work.
            } catch { if imageRequestID == requestID && captured == requestKey && !Task.isCancelled { failed = true } }
        }.onDisappear { imageRequestID = UUID(); image = nil; loadedURL = nil; loading = false; failed = false }
    }
}

/// 「延伸阅读」. Collapsed until the reader opens it. Shared with the journey ending chapter.
public struct ChapterOptionalReadingCard: View {
    public let subtitle: String?
    public let paragraphs: [String]
    public init(subtitle: String?, paragraphs: [String]) {
        self.subtitle = subtitle
        self.paragraphs = paragraphs
    }
    public var body: some View {
        DisclosureGroup {
            VStack(alignment: .leading, spacing: 12) {
                ForEach(Array(paragraphs.enumerated()), id: \.offset) { _, text in
                    Text(verbatim: text).font(.body).fixedSize(horizontal: false, vertical: true).textSelection(.enabled)
                }
            }
        } label: {
            VStack(alignment: .leading, spacing: 2) {
                Text("chapterStory.optionalReading").font(.headline)
                if let subtitle { Text(verbatim: subtitle).font(.subheadline).foregroundStyle(.secondary) }
            }
            .frame(minHeight: CYSpacing.minTouchTarget, alignment: .leading)
        }
        .accessibilityIdentifier("chapterStory.optionalReading")
    }
}

private struct ChapterStoryCastCard: Identifiable, Equatable {
    let memberID: String
    let line: ChapterStoryLine?
    var id: String { memberID }
}

/// White chapters stay light. Every other painted chapter is the night reading scheme.
private struct ChapterAtmosphereScheme: ViewModifier {
    let atmosphere: ProjectChapterAtmosphere?
    func body(content: Content) -> some View {
        if let atmosphere {
            content.environment(\.colorScheme, atmosphere == .white ? .light : .dark)
        } else {
            content
        }
    }
}

/// One fade, staggered at most 40ms, capped at six steps. Reduce Motion is already settled by the caller.
private struct ChapterReadingReveal: ViewModifier {
    let index: Int
    let settled: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    func body(content: Content) -> some View {
        let step = CYMotion.Stagger.rewrite.dropFirst().first ?? 0.04
        content
            .opacity(settled || reduceMotion ? 1 : 0)
            .animation(reduceMotion ? nil : CYMotion.fade.delay(Double(min(index, 6)) * step), value: settled)
    }
}

/// Paragraph scroll-pop motion: as a paragraph enters from the bottom edge, it smoothly springs in.
private struct ChapterSegmentScrollPop: ViewModifier {
    let enabled: Bool
    func body(content: Content) -> some View {
        if enabled {
            content.scrollTransition(.interactive.threshold(.visible(0.15))) { view, phase in
                view
                    .opacity(phase.isIdentity ? 1 : 0.08)
                    .scaleEffect(phase.isIdentity ? 1 : 0.94)
                    .offset(y: phase.isIdentity ? 0 : 18)
            }
        } else {
            content
        }
    }
}

/// r17 #6 (c1 P0-2) end of the first chapter: where the run starts, how far it is (foreground fix only; the
/// session never asks for permission), Apple Maps, and 我到起点了 (the punch sheet, where 我已到达 and the
/// 300–500 m start rule are unchanged). Mirrors the mini program `gostart` card.
@MainActor struct ChapterGoToStartCard: View {
    let node: PlayNode
    @ObservedObject var location: CityOrientationLocationObserver
    let scope: UUID
    var makeExternalMaps: (@MainActor () -> PlatformExternalMaps)?
    var onArrive: ((Int) -> Void)?
    private var distance: Double? { location.distance(toLatitude: node.latitude, longitude: node.longitude) }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("firstArrival.kicker").font(.footnote.weight(.semibold)).foregroundStyle(.secondary)
            Text(verbatim: PlayFirstArrival.stopName(node.name)).font(.headline)
            if let address = node.address, !address.isEmpty {
                Text(verbatim: address).font(.subheadline).foregroundStyle(.secondary)
            }
            if let distance {
                Text("firstArrival.distance \(CityOrientationFormat.distance(distance)) \(PlayFirstArrival.walkMinutes(distance))")
                    .font(.subheadline.monospacedDigit())
                    .accessibilityIdentifier("firstArrival.distance")
            }
            PlatformExternalMapHost(destination: .init(name: PlayFirstArrival.stopName(node.name), address: node.address,
                                                       latitude: node.latitude, longitude: node.longitude),
                                    scope: scope, makeModel: makeExternalMaps)
            if let onArrive {
                Button { onArrive(node.id) } label: { Text("firstArrival.arrived").frame(maxWidth: .infinity) }
                    .buttonStyle(.cy(.primary))
                    .controlSize(.large)
                    .accessibilityIdentifier("firstArrival.arrived")
            }
        }
        .padding()
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("chapterStory.goToStart")
        .onAppear { location.start() }
    }
}
