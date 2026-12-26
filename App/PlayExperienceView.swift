import CheinDesign
import CheinRoute
import SwiftUI
import MapKit
import CoreLocation

/// Integration entry for migrated runtime. Factories are scope-specific, optional, and
/// never create provider/network permissions as a side effect of opening the screen.
/// PLAY-r11-1: restart key for the theme music task.
struct PlayThemeMusicKey: Equatable {
    let url: String?
    let enabled: Bool
}

@MainActor struct PlayExperienceView: View {
    @Bindable var model: PlayExperienceCoordinator
    var deviceModel: ((Int) -> PlayDeviceCaptureCoordinator)? = nil
    var advancedModel: ((Int) -> PlayAdvancedCoordinator?)? = nil
    var motionModel: ((Int, PlayStillnessConfiguration) -> PlayStillnessCoordinator?)? = nil
    var preferenceModel: ((Int) -> PlayPreferenceCoordinator?)? = nil
    var summaryModel: ((Int) -> PlayOperatingSummaryCoordinator?)? = nil
    var playerModel: PlayPlayerGameCoordinator? = nil
    var circleModel: PlayCircleCoordinator? = nil
    var openingModel: PlayOpeningCompletionCoordinator? = nil
    var finishRouteModel: PlayFinishRouteRecommendationCoordinator? = nil
    /// The activity page behind the nearby route card (MP `finish-route-recommendation.js`).
    var finishRouteDestination: ((Int) -> AnyView)? = nil
    var themeRecordsModel: PlayThemeRecordsCoordinator? = nil
    var backpackModel: PlayThemeBackpackCoordinator? = nil
    var teamBackpackModel: PlayTeamBackpackCoordinator? = nil
    var entryCode: PlayEntryCodeContext? = nil
    /// W20 city business game on the real CITY read (`AppSession.playCityGame`). Nil (no CITY lease or no board) hides it.
    var cityGameModel: CityGameCoordinator? = nil
    var prefabModel: PlayPrefabRuntimeCoordinator? = nil
    var journeyModel: ((Int) -> JourneyCheckCoordinator?)? = nil
    var ambientModel: JourneyAmbientCoordinator? = nil
    var narrativeModel: ((JourneyNarrativeQuery) -> JourneyNarrativeCoordinator?)? = nil
    var narrativeImageReader: (any RetainedPublicImageReading)? = nil
    var shopNPCModel: ((Int) -> ShopNPCNodeHost?)? = nil
    var invalidateShopNPC: (() -> Void)? = nil
    var storeDayModel: ((Int) -> PlayStoreDayCoordinator?)? = nil
    /// Team run only: the shared hint pool for a stop (contract §4). Nil outside a team run.
    var teamPoolModel: ((Int) -> TeamPoolHintModel?)? = nil
    var mediaScope: UUID = UUID()
    var makeAudio: (@MainActor () -> PlatformAudioPlayback)? = nil
    var makeExternalMaps: (@MainActor () -> PlatformExternalMaps)? = nil
    var approvedArtworkHosts: Set<String> = []
    var makeSensorProvider: (@MainActor () -> any PlayKitSensorProviding)? = nil
    var spatialApproval = PlayKitSpatialApproval()
    var rewardCollectionDestination: ((PlayRewardBadgeTarget) -> AnyView)? = nil
    /// Session attachment. Nil leaves the map on the ids this view already holds.
    var routeActionRead: RouteActionPageReadRequest? = nil
    /// MP `loadHudCharacter`. Nil (previews and hosts that do not read a character) hides the d20 line.
    var characterReadback: ((Int, Int?) -> CharacterCardReadback?)? = nil
    @State private var selectedNode: Int?
    /// d20 HUD line (`hudChar`). Nil until a route with visible non-`sys.` attributes asks for it.
    @State private var attributeHUD: PlayAttributeHUDDisplay?
    @State private var showCharacterCard = false
    /// 提示 on the play HUD (401:4731): the stop opens with its hint ladder already up. Cleared once it is used.
    @State private var hintNode: Int?
    /// 背包 on the play HUD: the theme (or team) backpack pushed over the play map.
    @State private var showBackpack = false
    /// PLAY-1: MP 章节结算 half sheet (journey/stage-end) when a chapter's last place is done; 底部 = 继续.
    @State private var stageSettlement: PlayStageSettlementTarget?
    @State private var settledChapters: Set<Int>?
    @State private var showRouteMap = false
    @State private var confirmEnd = false
    /// fix/1128c: the play guide (游玩提示) sheet and its journal for this visit.
    @State private var guideShown = false
    @State private var guideJournal = AIGuideJournal()
    @State private var presentedMode: PlayGameplayMode?
    @State private var presentationMount = PlayExperiencePresentationMount()
    /// Run-complete medal screen (mini-program medal-screen); shown once per session when the run completes.
    @State private var finishScreen = false
    /// U08-01: the finish-screen result word comes from the server battle report, not local completion.
    @State private var finishReport: (any JourneyReportBinding)?
    @State private var finishShownFor: String?
    /// The run whose pages may be open; a read that names another run closes them.
    @State private var openRunID: Int?
    @State private var gatherCurtainClosed = false
    /// MP index.js:10458 / 10471: the medal page covers the finish when the whole topic is done; 「查看记录」 reveals it.
    @State private var finishMedalDismissed = false
    /// MP index.js:9574, 10514-10533: before the medal page, the all-done finale (not for store-visit days).
    @State private var finishFinaleDismissed = false
    @Environment(\.locale) private var locale
    @Environment(\.cyPalette) private var palette
    /// 切换章节: nil shows every chapter's places.
    @State private var chapterFilter: Int?
    @State private var showChapterPicker = false
    @State private var showEmergencyHelp = false
    /// PLAY-6a: MP 游玩工具 preferences sheet (pages/play/index.wxml 游玩工具).
    @State private var showPlayTools = false
    /// G8 tools_popups #2: a captain row tapped in 游玩工具 (the sheet closes first, then the review asks).
    @State private var toolsLeadIntent: PlayToolsLeadIntent?
    /// G8 tools_popups #28: 确认身份 on the role card opens the 本局线索 page.
    @State private var showPlayerSession = false
    /// MP `playContact` (联系主办 / 联系商家) for the 游玩工具 row; nil hides it.
    @State private var playContact: PlayContact?
    /// mp-journey r3: MP 游玩工具 `sessStats` (本局用时 · 当前得分 · 同行者榜 第 N 名), read when the sheet opens.
    @State private var sessionStats: PlayToolsSessionStats?
    @State private var sessionStatsOff = false
    @Environment(\.playToolsSessionStatsLoader) private var sessionStatsLoader
    @Environment(\.playScoreScreenLoader) private var scoreScreenLoader
    @Environment(\.playOrientBoardLoader) private var orientBoardLoader
    /// QA-410: the run values this page has, handed to each page it pushes (a push does not inherit them).
    @Environment(\.playPushedRuntime) private var pushedRuntime
    @AppStorage(PlatformBGMPreference.storageKey) private var playBGMOn = PlatformBGMPreference.defaultValue
    @StateObject private var musicLifetime = PlayBackgroundMusicLifetime()
    @AppStorage(PlatformNarrationAutoplayPreference.storageKey) private var playNarrationOn = PlatformNarrationAutoplayPreference.defaultValue
    @AppStorage(PlayReducedMotionPreference.storageKey) private var playReducedMotion = false
    @State private var showSupportContact = false
    @State private var titleCardTopic: Int?
    /// Cast for this run. Nil until a nodes read carries cast. Capabilities stay empty.
    @State private var castModel: CastCoordinator?
    @State private var castPlaybillSeen = false
    @State private var castCover = false
    @State private var showingCastRoster = false
    @State private var runTeamPool: TeamPoolHintModel?
    /// Native r2 city orientation (`NativeR2Flags.cityOrientation`): foreground position, the run sheet,
    /// teammates mirrored from `TeamTrailSection`, the punch sheet and the end dialog.
    @StateObject private var cityLocation = CityOrientationLocationObserver()
    @State private var cityRunSheet = false
    @State private var cityTeams: [TeamTrailTeam] = []
    @State private var cityPunchNode: CityOrientationPunchTarget?
    /// P-056: the stop whose hint ladder is open over the run map.
    @State private var cityHintNode: CityOrientationHintTarget?
    @State private var cityEndDialog = false
    /// 结束 did not go through.
    @State private var runEndLine: String?
    @State private var endingRun = false
    /// Native r2 route page: the chapter whose reader is pushed (Continue or a chapter row).
    @State private var nr2ReaderChapter: Int?
    /// G11 §6.10: fires the edge glow in the route's look colour when a station is completed.
    @State private var arrivalGlowTrigger = 0
    @State private var lastArrivalDoneCount: Int?
    /// 看路线，出发: the route fly-over sheet; `nr2FlyGo` opens the current chapter once it has closed.
    @State private var nr2Fly = false
    @State private var nr2FlyGo = false
    @Environment(\.playThemePresentationReader) private var themeReader
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.mpParity) private var mpParity
    @Environment(\.externalGameSession) private var externalGameSession
    @Environment(\.playerGapService) private var playToolsGapService
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// The play screen's way out (its back button); the team pause cover's 离开本局 uses it.
    @Environment(\.dismiss) private var dismissPlay

    private var playModeTransitionKey: String {
        let mode = (model.gameplayMode?.rawValue ?? presentedMode?.rawValue).map(String.init) ?? "none"
        let hasSnap = model.snapshot != nil ? "snap" : "nil"
        return "\(mode):\(hasSnap):\(model.phase.rawValue)"
    }
    /// r17-L16: festival overlay, header clocks and 「遇到问题」 (nil outside the signed-in root), heads-up layer.
    @Environment(\.cityRetention) private var retention
    @State private var headsUp = HeadsUpSafetyLayer(walkingReminderShown: HeadsUpReminderMemory.shown())
    @State private var showReportIssue = false
    private func chapterTitle(_ name: String?) -> String {
        let trimmed = name?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return trimmed
    }
    private func journeyRunScope(_ topicID: Int?, _ topicName: String?) -> JourneyRunScope {
        var scope = JourneyRunScope(topicID: topicID.map(String.init), topicName: topicName)
        if case .activity(let id) = model.scope { scope.activityID = String(id) }
        // Contract §5 item 17: a team run carries its play_team id, which opens the in-team (队内) board on report/settle.
        scope.teamID = model.snapshot?.result.teamID.map(String.init)
        return scope
    }
    /// Split from body so the type checker handles the modifier chain in parts.
    private var navigationLayer: some View {
        Group {
            if model.gameplayMode != .freeExploration, let blocked = PlayEmptyKind.blocking(model.snapshot?.availability) {
                PlayEmptyStateCard(kind: blocked, topicID: model.snapshot?.result.topicID)
            } else if model.gameplayMode == .freeExploration || (model.snapshot == nil && presentedMode == .freeExploration) {
                if NativeR2Flags.freeExplore && NativeR2Flags.freeExploreMapHome {
                    NativeFreeExploreMapView(model: model, storeDestination: { AnyView(freeStoreDestination($0)) },
                                             rewardCollectionDestination: rewardCollectionDestination,
                                             castConfig: castModel?.config, castEnding: model.castPayload,
                                             makeExternalMaps: makeExternalMaps, mediaScope: mediaScope,
                                             arrivalLocation: RuntimeNativeLocationProvider(enabled: true))
                } else {
                    FreeExplorationExperienceView(model: model, storeDestination: { AnyView(freeStoreDestination($0)) }, rewardCollectionDestination: rewardCollectionDestination, castConfig: castModel?.config, castEnding: model.castPayload,
                                                  contact: playContact, entryCodeRegistrationID: entryCode?.registrationID)
                }
            } else if model.gameplayMode == .cityOrientation {
                // G11: the play map, HUD, station half-sheet and in-play pop-ups are theme play: the route look only.
                Group {
                    if NativeR2Flags.cityOrientation { cityOrientationNative } else { orientationContent }
                }
                .transition(.cyBlurSwap(distance: 0, reduceMotion: reduceMotion))
                .cyThemePlay(themeFacts?.look)
                .cyEdgeGlow(trigger: arrivalGlowTrigger, look: themeFacts?.look)
                .onChange(of: cityDoneCount, initial: true) { _, next in
                    guard let next else { return }
                    guard let previous = lastArrivalDoneCount else { lastArrivalDoneCount = next; return }
                    lastArrivalDoneCount = next
                    if next > previous { arrivalGlowTrigger += 1 }
                }
            } else if model.snapshot == nil {
                if model.phase == .loading {
                    // design-r2-play P10: the first frame says what is happening. One loading indicator (P42): the
                    // page's own words sit in the skeleton's spinner label, never a second line above it.
                    // G8 tools_popups #26 (MP pages/play/index.wxml:1682): the skeleton reads 正在加载路线.
                    CYSkeleton(label: "topic.loading")
                        .padding(CYSpacing.lg)
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                        .transition(.cyBlurSwap(distance: 0, reduceMotion: reduceMotion))
                        .accessibilityIdentifier("playMode.loading")
                } else if model.storyArchive?.isEmpty == false {
                    // r17-L21 (cloud-5 P1-6): offline city orientation shows its read-only copy, not only the error.
                    PlayOrientationOfflineArchiveList(model: model)
                        .refreshable { if model.available && model.phase != .submitting { await model.load() } }
                } else {
                    VStack(spacing: CYSpacing.md) {
                        if model.available, let pass = PlayEmptyKind.failure(model.issue) {
                            PlayEmptyStateCard(kind: pass, topicID: { if case .topic(let id) = model.scope { return id }; return nil }())
                        } else if model.available {
                            CYEmptyState(systemImage: "exclamationmark.triangle", "playx.error.mp", actionTitle: "action.reload") {
                                if model.phase != .submitting { Task { await model.load() } }
                            }
                            if let issue = model.issue { PlayExperienceIssueView(issue: issue) }
                            PlayBackToDetailButton()
                        } else {
                            CYEmptyState(systemImage: "gamecontroller", "playx.disabled.title")
                            Text("playx.disabled").font(CYTypography.bodyCompact).foregroundStyle(CYColor.textSecondary)
                                .accessibilityIdentifier("playx.disabled")
                        }
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .transition(.cyBlurSwap(distance: 0, reduceMotion: reduceMotion))
                }
            } else {
                CYEmptyState(systemImage: "questionmark.circle", "playMode.unavailable")
                    .transition(.cyBlurSwap(distance: 0, reduceMotion: reduceMotion))
            }
        }
        .cyMotion(.smooth, value: playModeTransitionKey)
        .cyHaptic(.selection, trigger: chapterFilter)
        // L33 (mp: pages/play loadData keeps the route on an offline refresh): the last good read stays, read-only, with a retry.
        .safeAreaInset(edge: .top) {
            if model.showsLastGoodRead {
                PlayKeptReadNotice(model: model)
                    .padding(.horizontal, CYSpacing.lg).accessibilityIdentifier("playx.lastGoodRead")
            }
        }
        .environment(\.questifyCast, castModel?.context)
        .privacySensitive()
        // N-PLAY-DARK: system Light/Dark and the system accent (player domain) for every play mode.
        .cyDomainScreen(screenDomain)
        .cyPushedChrome(domain: screenDomain)
        .tint(CYColor.brand)
        .appNavigationTitle(key: model.gameplayMode == .freeExploration ? "playFree.title" : "playx.title")
        .navigationBarTitleDisplayMode(.inline)
        .navigationDestination(item: $selectedNode) { id in
            nodeDestination(id, opensHelp: hintNode == id,
                            openClues: hasBackpack ? { selectedNode = nil; showBackpack = true } : nil)
                .cyPushedChrome(domain: screenDomain)
        }
        .onChange(of: selectedNode) { _, id in if id == nil { hintNode = nil } }
        .navigationDestination(item: $nr2ReaderChapter) { chapterID in
            nr2ReaderDestination(chapterID)
                .environment(\.playReaderHUD, model.gameplayMode == .cityOrientation ? readerHUDContext : nil)
        }
        .navigationDestination(isPresented: $showCharacterCard) {
            characterCardDestination.cyPushedChrome(domain: screenDomain)
        }
        .task(id: attributeHUDToken) { await refreshAttributeHUD() }
        .sheet(isPresented: $nr2Fly, onDismiss: {
            guard nr2FlyGo else { return }
            nr2FlyGo = false
            if let snapshot = model.snapshot,
               let current = NR2StoryRoute.currentChapterID(rows: PlayChapterPickRow.rows(snapshot), readable: nr2ReadableChapters(snapshot)) {
                nr2ReaderChapter = current
            }
        }) {
            if let snapshot = model.snapshot {
                NR2RouteFlyView(title: NR2StoryRoute.title(snapshot.result.topicName), stops: nr2FlyStops(snapshot),
                                chapters: PlayChapterPickRow.rows(snapshot).map {
                                    NR2RouteFlyView.Chapter(id: $0.id, title: NR2StoryRoute.title($0.title), stops: $0.nodeCount)
                                },
                                tint: themeFacts?.look?.colors.a.swiftUIColor ?? CYColor.brand,
                                serverKilometres: snapshot.result.totalMileageKm,
                                totalTimeSeconds: snapshot.result.totalTimeSeconds,
                                onGo: { nr2FlyGo = true })
            }
        }
        .navigationDestination(isPresented: $showBackpack) {
            backpackDestination.playPushedRuntime(pushedRuntime).cyPushedChrome(domain: screenDomain)
        }
        .navigationDestination(isPresented: $showRouteMap) {
            PlayRouteMapView(
                model: model,
                nodeDestination: { AnyView(nodeDestination($0)) },
                actionRead: routeActionRead ?? heldRouteActionRead)
                .cyPushedChrome(domain: screenDomain)
        }
        // r17 L15 team social layer: leader pause cover, follow the leader, the team panel and 全队投票 for the
        // accusation kit. Nothing renders outside an activity or when the server says this player has no team.
        .modifier(TeamSocialHostModifier(activityID: { if case .activity(let id) = model.scope { return id }; return nil }(),
                                         nodeID: selectedNode, onFollow: { selectedNode = $0 }, onLeave: { dismissPlay() }))
    }
    private func openGuide() { guideShown = true }
    /// The stop the play guide talks about: the current task stop of the live snapshot.
    private var guideStop: PlayNode? {
        guard let snapshot = model.snapshot, let id = PlayTaskSummaryPresentation(snapshot: snapshot).currentNodeID else { return nil }
        return snapshot.visibleNodes.first(where: { $0.id == id })
    }
    private var guideContext: AIGuideContext {
        AIGuideContext(surface: .play, place: nil, stop: guideStop?.playerName, nodeKind: guideStop?.npc == nil ? nil : "shop",
                       weather: AIGuideWeatherMapping.weather(nil))
    }
    private var presentationLayer: some View {
        navigationLayer
        .toolbar {
            if PlayerLaunch.aiFeaturesEnabled {
                ToolbarItem(placement: .topBarTrailing) {
                    AIGuideToolbarButton(surface: .play, journal: guideJournal, open: openGuide)
                }
            }
            if castModel?.config != nil {
                ToolbarItem(placement: .topBarTrailing) {
                    CastRosterButton { showingCastRoster = true }
                }
            }
            // The play HUD carries the channel as its 队伍 circle; elsewhere it stays in the bar.
            if let scope = playChannelScope, hudStop == nil {
                ToolbarItem(placement: .topBarTrailing) {
                    InGameChannelToolbarButton(
                        scope: scope,
                        titleKey: playChannelTitleKey,
                        accessibilityID: "ingame.channel.play.entry",
                        reloadTrigger: model.snapshot?.result.teamID ?? 0
                    )
                }
            }
        }
        .modifier(PlaySystemConfirm(
            isPresented: confirmEnd,
            title: appLocalized("playx.run.end", locale: locale),
            message: cityEndRemaining > 0
                ? appLocalized("playx.run.end.remaining \(cityEndRemaining)", locale: locale) + "\n" + appLocalized("playx.run.end.detail", locale: locale)
                : appLocalized("playx.run.end.detail", locale: locale),
            cancelTitle: appLocalized("playx.cancel", locale: locale),
            confirmTitle: appLocalized("playx.run.end", locale: locale),
            isDestructive: true,
            onCancel: { confirmEnd = false },
            onConfirm: {
                confirmEnd = false
                Task { await endRunAndOpenFinish() }
            }
        ))
        .cySheet(isPresented: $showSupportContact) {
            // c1-P1-9: platform support fallback, available even when the organiser left no phone.
            NavigationStack {
                WithdrawalSupportContactView()
                    .toolbar { ToolbarItem(placement: .cancellationAction) { Button("action.close") { showSupportContact = false } } }
            }
            .cyPlayerSheetGlass()
        }
        .cySheet(isPresented: $showEmergencyHelp) {
            PlayEmergencyHelpSheet()
                .cyPlayerSheetGlass()
                .cyDomainSheet(detents: [.half, .full])
                .cyThemePlay(themeFacts?.look)
        }
        .sheet(isPresented: $showPlayTools) {
            // PlayToolsAndLeadSheetView sets the large detent and the grabber itself.
            playToolsSheet
                .cyPlayerSheetGlass().cyLookSheetSurface().cyThemePlay(themeFacts?.look)
        }
        .modifier(PlayToolsLeadConfirm(model: model, intent: $toolsLeadIntent))
        // G8 tools_popups #19: the reader's 线索册 reads the run's personal backpack clues.
        .environment(\.playClueBackpack, backpackModel)
        .modifier(PlayRoleCardHost(player: playerModel, look: themeFacts?.look, openConfirm: { showPlayerSession = true }))
        .navigationDestination(isPresented: $showPlayerSession) {
            if let playerModel { PlayPlayerSessionView(model: playerModel, deviceModel: deviceModel).cyPushedChrome(domain: screenDomain) }
        }
        .sheet(isPresented: $guideShown) { AIGuideSheet(context: guideContext, journal: guideJournal) }
        .modifier(PlayGuideJournalFeed(journal: guideJournal, stop: guideStop?.playerName, greeting: guideStop?.npc?.greeting))
        .modifier(PlayContactReader(
            currentNodeID: model.snapshot.flatMap { PlayTaskSummaryPresentation(snapshot: $0).currentNodeID },
            active: model.hasCurrentMediaSnapshot && model.snapshot != nil,
            finished: model.snapshot?.availability == .completed,
            contact: $playContact
        ))
        .cySheet(isPresented: $showChapterPicker) {
            if let snapshot = model.snapshot {
                PlayChapterPickerSheet(rows: PlayChapterPickRow.rows(snapshot), current: chapterFilter) { picked in
                    withAnimation(CYMotion.smooth) { chapterFilter = picked }
                    // G8 tools_popups #32 (MP index.js:2856-2877 `onPickChapter`): picking a chapter also opens its story,
                    // unless the captain still holds it.
                    if let picked, nr2ReadableChapters(snapshot).contains(picked), !model.leadHolds(chapterID: picked) {
                        nr2ReaderChapter = picked
                    }
                }
                .cyPlayerSheetGlass()
                .cyDomainSheet(detents: [.half, .full])
                .cyThemePlay(themeFacts?.look)
            }
        }
        .overlay { titleCardOverlay }
        .onChange(of: doneChapterIDs, initial: true) { _, done in
            // The first read only records what was already settled; a chapter finishing in this visit opens the sheet.
            guard let previous = settledChapters else { settledChapters = done; return }
            settledChapters = done
            // fix-1128b #20 (J-03/J-17): the stage-end sheet opens only when its read is switched on. Release keeps
            // journey reads off (story-flow theme paused), so a chapter finish no longer opens a sheet that can only fail.
            if let chapterID = done.subtracting(previous).sorted().first,
               narrativeModel?(.stage(chapterID: chapterID))?.available == true {
                stageSettlement = PlayStageSettlementTarget(chapterID: chapterID)
            }
        }
        .cySheet(item: $stageSettlement) { target in
            if let narrative = narrativeModel?(.stage(chapterID: target.chapterID)) {
                NavigationStack {
                    JourneyNarrativeView(model: narrative, imageReader: narrativeImageReader, makeAudio: makeAudio, mediaScope: mediaScope, nodeNames: journeyNodeNames)
                        .safeAreaInset(edge: .bottom) {
                            Button { stageSettlement = nil } label: { Text("playx.stage.continue").frame(maxWidth: .infinity) }
                                .buttonStyle(.cyPrimary(fullWidth: true))
                                .padding(.horizontal, CYSpacing.pageHorizontal).padding(.vertical, CYSpacing.md)
                                .accessibilityIdentifier("playx.stage.continue")
                        }
                }
                .presentationDetents([.large])
                .presentationDragIndicator(.visible)
            }
        }
    }
    var body: some View {
        playExperienceTail
            // light-mode 12-10: the play stage is dark by design; theme play (`cyThemePlay`) still sets the look's own
            // scheme inside (the PAPER look reads light).
            .cyDarkOnlyScreen()
    }

    private var playExperienceScene: some View {
        presentationLayer
        // fix/1128c-ai-weather: story weather (SURVIVAL look) or live weather + weather events over the play scene.
        .modifier(PlaySceneWeather(topicID: model.snapshot?.result.topicID, latitude: sceneWeatherPoint?.latitude,
                                   longitude: sceneWeatherPoint?.longitude, look: themeFacts?.look))
        .modifier(PlayNightHintOverlay(receipt: model.reward))
        .modifier(PlayFlyScoreOverlay(receipt: model.reward))
        .modifier(PlayCouponToastOverlay(receipt: model.reward, snapshot: model.snapshot))
        // mp-journey r3: MP loadData → loadTeamProgress after every nodes read, then the 4 s poll while a team exists.
        // One page-level host (the lead section used to own the poll, so it only ran while that row was on screen).
        .task(id: model.interactionContext) { await model.probeLead(context: model.interactionContext) }
        .modifier(PlayLeadProgressPollingModifier(model: model, context: model.interactionContext))
    }

    private var playExperienceLoads: some View {
        playExperienceScene
        .modifier(ActiveSessionPlayHostMarker())
        .onChange(of: model.snapshot?.result.topicID) { _, topicID in
            chapterFilter = nil
            presentTitleCardIfNeeded(topicID)
        }
        .onChange(of: model.chapterStories.count) { _, _ in presentTitleCardIfNeeded(model.snapshot?.result.topicID) }
        // PLAY-r11-1: theme music loops under the run and follows 背景音乐 (MP _startThemeBgm / toggleThemeBgm).
        // MP sound-prefs.js: 背景音乐 / 旁白 are stored per account on this device.
        .task(id: PlayThemeMusicKey(url: model.snapshot?.result.topicAudioURL, enabled: PlaySoundSettings.shared.musicOn)) {
            PlaySoundSettings.shared.sync(member: model.soundMember)
            PlayBackgroundMusic.shared.startTheme(rawURL: model.snapshot?.result.topicAudioURL, enabled: PlaySoundSettings.shared.musicOn,
                                                  approvedHosts: approvedArtworkHosts, owner: musicLifetime.id)
        }
        .task(id: model.phase == .loading ? nil : model.snapshot?.result.teamID ?? model.snapshot?.result.topicID) {
            if model.isRereading { return }
            if let next = teamPoolModel?(0) {
                next.onPoolUpdated = { _ in }
                await next.load()
                runTeamPool = next.isVisible ? next : nil
            } else {
                runTeamPool = nil
            }
        }
        .task(id: PlayExperiencePresentationKey(model: model)) {
            // This task also restarts when returning from a pushed store. Preserve
            // the same owner's mode host through refresh so its open card pack survives.
            if presentationMount.enter(model) { selectedNode = nil; presentedMode = nil }
            await model.load()
            // E2E-20261113b: the mode can switch to city orientation before the snapshot is ready, when restoreRun's
            // guard still fails, so the run record was never read and Start did nothing. Restore once the load is done.
            if model.gameplayMode == .cityOrientation { await model.restoreRun(); projectAmbient() }
        }
    }

    private var playExperienceOuter: some View {
        playExperienceLoads
        .onChange(of: model.gameplayMode) { _, mode in
            let previous = presentedMode
            if let mode { presentedMode = mode }
            if mode == .cityOrientation, previous != .cityOrientation {
                Task { await model.restoreRun(); projectAmbient() }
            }
            if let mode, mode != .cityOrientation { selectedNode = nil; confirmEnd = false }
        }
        .onChange(of: model.gameplayMode) { _, mode in
            if let mode, mode != .cityOrientation { showRouteMap = false }
        }
        .onChange(of: PlayExperiencePresentationKey(model: model)) { _, _ in showRouteMap = false; showChapterPicker = false; showEmergencyHelp = false }
        .onChange(of: model.snapshot?.result) { _, _ in if model.gameplayMode == .cityOrientation { projectAmbient() } }
        .onChange(of: model.snapshot) { _, _ in invalidateShopNPC?() }
        .onChange(of: model.snapshot?.availability) { old, new in
            // Present only on the live transition into completed, never for a run that was already complete on open.
            guard model.gameplayMode == .cityOrientation, old == .active, new == .completed,
                  model.hasCurrentMediaSnapshot, finishShownFor != model.identity else { return }
            finishShownFor = model.identity
            // The stop sheet stays open through the read: it says 已打卡 and its own button opens the result.
            guard cityPunchNode == nil else { return }
            // QA-457: the last stop can be opened from the route map. A cover raised under that page waits for 返回, so the
            // map leaves first and the result follows once the pop has settled.
            guard showRouteMap else { finishScreen = true; return }
            showRouteMap = false
            let finished = model.identity
            Task { @MainActor in
                try? await Task.sleep(for: .milliseconds(450))
                if model.identity == finished { finishScreen = true }
            }
        }
        .onChange(of: model.snapshot?.route?.sessionID, initial: true) { _, run in
            guard let run else { return }
            if let openRunID, openRunID != run { closeRunPages() }
            openRunID = run
        }
        .onChange(of: finishScreen) { _, shown in
            // MP chapter finish (`index.js:9039`): re-read `sessStats` for the 本局成绩 rank.
            if shown { finishMedalDismissed = false; finishFinaleDismissed = false; Task { await loadSessionStats() } }
        }
    }

    private var playExperienceTail: some View {
        playExperienceOuter
        .cyFullScreenCover(isPresented: $finishScreen) {
            if let xmas = xmasFinale { xmasFinaleScreen(xmas) }
            else if NativeR2Flags.cityOrientation {
                if model.snapshot?.result.allDone == true, model.snapshot?.result.mode != 2, !finishFinaleDismissed { finishFinale }
                else if model.snapshot?.result.allDone == true, !finishMedalDismissed { finishMedalScreen }
                else { cityFinishSummary }
            } else { finishMedalScreen }
        }
        .onChange(of: finishScreen) { _, shown in
            guard shown, let make = mpParity.journeyReport, let snapshot = model.snapshot else { return }
            let report = make(journeyRunScope(snapshot.result.topicID, snapshot.result.topicName))
            finishReport = report
            report.load()
        }
        .onChange(of: model.hasCurrentMediaSnapshot) { _, current in if !current { invalidateShopNPC?() } }
        .modifier(PlayExperienceCastMounts(host: self))
        .modifier(PlayRewardMoments(reward: model.reward, finished: finishScreen))
        .modifier(PlayRetentionLayer(model: model, speed: cityLocation.speed, headsUp: $headsUp, showReportIssue: $showReportIssue))
        .modifier(PlaySessionLocationHold(identity: model.identity, running: model.clock.phase == .running,
                                          currentIdentity: { [model] in model.identity }))
        // BGPAUSE-r11-1 (D-68/D-77): going to the background no longer pauses the city-orientation run. The run clock
        // keeps going and in-run audio keeps playing; only the explicit pause control or a real exit stops it.
        // MP pages/play/index.js:1210-1217 (`keepsRunningInBackground`).
        // P-050: city orientation distance is run-scoped. It keeps reading over pushed pages and, while the run is
        // started and not ended, in the background; the run's end stops it.
        .onChange(of: model.clock.phase, initial: true) { _, phase in syncCityRunTracking(phase) }
    }

    /// Another run took this one's place (再玩一次, or started elsewhere): nothing opened for the old run stays open.
    private func closeRunPages() {
        cityPunchNode = nil; cityHintNode = nil; cityEndDialog = false
        selectedNode = nil; nr2ReaderChapter = nil; showRouteMap = false; showBackpack = false; showPlayTools = false
        stageSettlement = nil; finishScreen = false; finishShownFor = nil
    }
    private func syncCityRunTracking(_ phase: PlayRunClock.Phase) {
        guard NativeR2Flags.cityOrientation, model.gameplayMode == .cityOrientation else { return }
        cityLocation.setRunActive(phase == .running || phase == .paused)
        if phase == .ended { cityLocation.stop() }
    }
    private var sceneWeatherPoint: (latitude: Double, longitude: Double)? {
        PlaySceneWeather.point(model.snapshot?.result.nodes ?? [])
    }
    private var themeFacts: PlayThemePresentationFacts? {
        PlayThemePresentationFacts.resolve(result: model.snapshot?.result, reader: themeReader)
    }
    /// 主题开场标题卡: once per topic on this device, only for a story route (chapters carry story blocks)
    /// or a product that skips the card pack.
    private func presentTitleCardIfNeeded(_ topicID: Int?) {
        // QA-455: the story flow draws no title card (`titleCardOverlay`), so nothing would ever clear this and the run
        // panel, with every stop sheet it presents, would stay hidden for the whole run.
        guard !NativeR2Flags.storyFlow,
              let topicID, topicID > 0, !PlayThemeTitleCardMemory.seen(topicID), model.hasCurrentMediaSnapshot,
              let snapshot = model.snapshot, (snapshot.result.topicName ?? "").isEmpty == false else { return }
        let story = !model.chapterStories.isEmpty
        let freeWithoutPack = model.gameplayMode == .freeExploration && themeFacts?.skipsCardPack == true
        guard story || freeWithoutPack else { return }
        titleCardTopic = topicID
    }
    @ViewBuilder private var titleCardOverlay: some View {
        // Native r2: the title card is the first section of the route page, not a full-screen overlay.
        if !NativeR2Flags.storyFlow, let topicID = titleCardTopic, let snapshot = model.snapshot, snapshot.result.topicID == topicID {
            PlayThemeTitleCard(title: snapshot.result.topicName ?? "", line: PlayThemeIntro.line(snapshot.result.topicDescription),
                               modeKey: model.gameplayMode == .freeExploration ? "playFree.title" : "mpd.mode.cityOrientation",
                               aiGenerated: themeFacts?.aiGenerated == true, coverURL: themeFacts?.coverURL) {
                PlayThemeTitleCardMemory.markSeen(topicID)
                withAnimation(reduceMotion ? nil : CYMotion.smooth) { titleCardTopic = nil }
            }
            .cyThemePlay(themeFacts?.look)
            .transition(.opacity)
            .zIndex(10)
        }
    }
    /// Action id and route session id already on the completion journal or receipt.
    /// Absent ids leave this read closed. Does not mint either id and does not set an approval.
    private var heldRouteActionRead: RouteActionPageReadRequest? {
        guard let held = model.heldRouteActionIdentity else { return nil }
        return RouteActionPageReadRequest(sessionID: held.routeSessionID, actionID: held.actionID)
    }
    /// Every stop the read makes visible (`PlayStationListPresentation`): done ones as completed,
    /// locked ones as locked, the rest openable. Nothing here filters to the current stop only.
    @ViewBuilder private func stationsSection(_ snapshot: PlaySnapshot) -> some View {
        let rows = PlayStationListPresentation.rows(snapshot, chapterID: chapterFilter)
        let doneCount = rows.filter { row in
            snapshot.visibleNodes.first(where: { $0.id == row.id }).map { snapshot.isDone($0) } == true
        }.count
        Section {
            ForEach(rows) { row in
                if let node = snapshot.visibleNodes.first(where: { $0.id == row.id }) {
                    Button { selectedNode = node.id } label: {
                        VStack(alignment: .leading, spacing: CYSpacing.xs) {
                            CYRouteNodeRow(
                                index: row.position,
                                title: node.playerName ?? "#\(node.id)",
                                distanceAndETA: [node.address, node.businessTime].compactMap { $0?.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty }.joined(separator: " · "),
                                requirement: PlayTaskStatusCardMapper.arrivalRequirement(for: node),
                                completion: PlayTaskStatusCardMapper.routeCompletion(row.state),
                                isFirst: row.position == 1,
                                isLast: row.position == rows.count
                            )
                            PlayTaskStatusBadge(node: node, snapshot: snapshot)
                            if let reason = snapshot.lockReason(node) {
                                Text(verbatim: reason).font(CYTypography.caption).foregroundStyle(palette.warning)
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.vertical, CYSpacing.xs)
                    }.accessibilityIdentifier("playx.node.\(node.id)")
                }
            }
        } header: {
            HStack(spacing: CYSpacing.sm) {
                if !rows.isEmpty {
                    CYChecklistRing(done: doneCount, total: rows.count, diameter: 24, lineWidth: 3)
                }
                Text("playx.nodes")
                if let chapterFilter, let chapter = snapshot.result.chapters.first(where: { $0.id == chapterFilter }) {
                    let title = chapterTitle(chapter.name)
                    if !title.isEmpty {
                        Text(verbatim: "· " + title).cyWrapText()
                            .cyTextSwap(value: chapterFilter)
                    }
                    Spacer()
                    Button("mpd.chapters.all") { withAnimation(CYMotion.smooth) { self.chapterFilter = nil } }
                        .font(CYTypography.meta).textCase(nil)
                        .accessibilityIdentifier("play.chapterPick.clear")
                }
            }
        }
    }
    private var orientationList: some View {
        List { orientationSections(native: false) }
        .refreshable { if model.available && model.phase != .submitting { await model.load() } }
        .toolbar { orientationToolbar }
        .accessibilityIdentifier("playx.overview")
    }
    /// The run panel sections. `native` (NativeR2Flags.cityOrientation) leaves out the current-goal card and the
    /// station rows, which the native run sheet replaces with its next-stop and legs sections.
    @ViewBuilder private func orientationSections(native: Bool) -> some View {
            if NativeR2Flags.storyFlow, model.hasDisplayableRun, let snapshot = model.snapshot, !model.chapterStories.isEmpty {
                NR2StoryRouteSections(snapshot: snapshot, coverURL: themeFacts?.coverURL,
                                      aiGenerated: themeFacts?.aiGenerated == true,
                                      cast: castModel?.config?.cast ?? [],
                                      readableChapterIDs: nr2ReadableChapters(snapshot),
                                      openChapter: { nr2ReaderChapter = $0 },
                                      openCast: castModel?.config == nil ? nil : { showingCastRoster = true },
                                      brief: PlayDepartureBrief.make(look: themeFacts?.lookTokens, result: snapshot.result),
                                      onFly: nr2FlyStops(snapshot).count >= 2 && themeFacts?.lookTokens?.isXmas != true ? { nr2Fly = true } : nil)
            }
            // Template 6 order: (1) Current goal + location/arrival + 6-state status + primary CTA FIRST,
            // (2) Progress & runtime header, (3) Ordered stops (`CYRouteNodeRow`) & recovery/records.
            if !native, model.hasCurrentMediaSnapshot, !model.unresolved, let snapshot = model.snapshot,
               let id = PlayTaskSummaryPresentation(snapshot: snapshot).currentNodeID,
               let node = snapshot.visibleNodes.first(where: { $0.id == id }) {
                Section("referenceTask.current") {
                    VStack(alignment: .leading, spacing: CYSpacing.md) {
                        HStack(alignment: .center, spacing: CYSpacing.sm) {
                            CYStatusChip(
                                LocalizedStringKey("playx.task." + PlayNodeTask.resolve(mode: snapshot.result.mode, node: node).rawValue),
                                tone: .info,
                                systemImage: "flag.fill"
                            )
                            CYStatusChip(
                                verbatim: node.arrived == true
                                    ? CoreLoopCopy(locale: locale).t("已到达", "Arrived")
                                    : (node.needGPS == true || node.needScan == true
                                        ? CoreLoopCopy(locale: locale).t("待到达", "Not arrived")
                                        : CoreLoopCopy(locale: locale).t("线上/现场均可", "Flexible")),
                                tone: node.arrived == true ? .success : .neutral,
                                systemImage: node.arrived == true ? "checkmark.circle.fill" : "location.fill"
                            )
                            Spacer(minLength: 0)
                            PlayTaskStatusBadge(node: node, snapshot: snapshot)
                        }
                        if let place = node.address, !place.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                            Label {
                                Text(verbatim: place)
                                    .fixedSize(horizontal: false, vertical: true)
                            } icon: {
                                Image(systemName: "mappin.and.ellipse")
                                    .foregroundStyle(palette.actionPrimaryBg)
                                    .accessibilityHidden(true)
                            }
                            .font(CYTypography.meta)
                            .foregroundStyle(palette.textSecondary)
                        }
                        CYTaskStatusCard(
                            title: node.playerName ?? "#\(node.id)",
                            state: PlayTaskStatusCardMapper.state(
                                node: node,
                                snapshot: snapshot,
                                model: model,
                                locale: locale,
                                ctaTitle: appLocalized("referenceTask.open", locale: locale),
                                onOpen: { selectedNode = id },
                                onRefresh: { Task { await model.load() } }
                            )
                        )
                        // The status card above carries the white primary CTA; this stays the secondary capsule (v3 §5).
                        Button("referenceTask.open") { selectedNode = id }
                            .buttonStyle(.cy(.secondary))
                            .accessibilityIdentifier("referenceTask.open")
                    }
                    .listRowBackground(Color.clear)
                    .listRowInsets(EdgeInsets(top: CYSpacing.xs, leading: 0, bottom: CYSpacing.xs, trailing: 0))
                }
            }
            Section {
                if let snapshot = model.snapshot {
                    PlayTaskSummaryView(snapshot: snapshot, phase: model.phase.rawValue)
                    if let note = snapshot.result.timeNote { Text(verbatim: note).foregroundStyle(palette.textSecondary) }
                }
                if !model.available { Text("playx.disabled").accessibilityIdentifier("playx.disabled") }
                if model.phase == .loading, model.snapshot == nil {
                    // design-r2-play P10 + P42: one indicator carrying the page's words; the leaf keeps its identifier.
                    CYSkeleton(label: "designR2Play.run.loading")
                        .transition(.cyBlurSwap(distance: 0, reduceMotion: reduceMotion))
                        .accessibilityIdentifier("playx.loading")
                }
                if let issue = model.issue { PlayExperienceIssueView(issue: issue) }
                if native, model.snapshot == nil, model.available, model.issue != nil, model.phase != .loading {
                    // All states: the city run's first-load failure gets the same 刷新 action as the legacy error card.
                    Button { Task { await model.load() } } label: {
                        Label("playx.refresh", systemImage: "arrow.clockwise")
                    }
                    .buttonStyle(.cy(.secondary))
                    .disabled(model.phase == .submitting)
                    .accessibilityIdentifier("playx.city.retry")
                }
                if PlayContentCompatibility.isUnsupportedRejection(model.issue) {
                    // The server refused to open this run for this build; nothing was skipped or started.
                    Text("playCompat.refused.next", tableName: "PlayFullStory").font(CYTypography.caption)
                        .foregroundStyle(palette.textSecondary).accessibilityIdentifier("playCompat.refused")
                }
                PlayResyncAction(model: model)
                if model.hasDisplayableRun, let notice = model.routeNotice { PlayRouteNoticeRow(notice: notice) }
                if model.remoteRunSaveFailed { Label("playx.run.saveFailed", systemImage: "exclamationmark.triangle.fill").font(CYTypography.caption).foregroundStyle(palette.warning) }
            }
            // pp6: the MP bottom-card slot (reward drop, then the 通关 banner) follows the progress header.
            // The native run panel puts it at the top of its own list instead.
            if !native { runBottomCardSections }
            // F-05: the ordered stops follow the progress header (Template 6), so every visible stop is
            // reachable in the half-height panel instead of sitting below records and downloads.
            if !native, let snapshot = model.snapshot { stationsSection(snapshot) }
            if let compatibility = model.compatibility, model.hasDisplayableRun {
                PlayCompatibilitySection(compatibility: compatibility)
            }
            if let runTeamPool, runTeamPool.isVisible {
                TeamPoolRunStatusSection(model: runTeamPool)
            }
            if let openingModel { PlayOpeningCompletionSection(model: openingModel) }
            // MP D1: 入场码 opens only from the 游玩工具 row (`openTicketFromTools`), not from the page.
            if let cityGameModel {
                Section { CityGamePanel(model: cityGameModel, read: cityGameModel.read, boardLayout: true) }
                    .listRowBackground(Color.clear).listRowInsets(EdgeInsets())
            }
            #if DEBUG
            // Not an MP section: endpoint coverage tools (device key, raw SMS send, product list). Debug builds only.
            Section {
                NavigationLink { PlayGapMiscSurfaces() } label: {
                    Text("playGap.entry", tableName: "PlayGapMisc")
                }
                .accessibilityIdentifier("playGap.entry")
            }
            #endif
            if model.unresolved {
                Section("playx.unknown.title") {
                    Text(LocalizedStringKey(model.hasModeRecoveryBlock ? "playMode.recoveryBlocked" : "playx.unknown.body"))
                    // U05-03: what the original receipt says; checking again re-reads it, never resubmits.
                    if let state = model.submitRecovery { PlaySubmitRecoveryRow(state: state) }
                    Button("playx.reconcile") { Task { await model.load() } }.accessibilityIdentifier("playx.reconcile")
                    if model.canRetryExactBranch {
                        Button("playx.retryExact") { Task { await model.retryExactBranchAfterReadback() } }
                            .accessibilityIdentifier("playx.retryExact")
                    }
                }
            }
            if model.hasCurrentMediaSnapshot, model.available {
                // U05-04: download for this run; the page states what is (not) usable offline.
                Section {
                    NavigationLink {
                        PlayOfflinePackHost(make: {
                            PlayOfflinePackEnvironment.store().flatMap {
                                model.makeOfflinePackModel(store: $0, fetch: PlayOfflinePackEnvironment.fetch(approvedHosts: approvedArtworkHosts))
                            }
                        })
                    } label: {
                        Label { Text("pack.entry", tableName: "PlayRecovery") } icon: { Image(systemName: "arrow.down.circle") }
                    }.accessibilityIdentifier("playRecovery.pack.open")
                }
            }
            if let ambientModel { PlayAmbientView(model: ambientModel) }
            if model.snapshot != nil {
                // games-1223 #3: journeyNarrative is nil for every query while journey reads are off; no header-only section.
                if let snapshot = model.snapshot, model.hasCurrentMediaSnapshot, narrativeModel?(.casebook) != nil {
                    Section("journey.record.title") {
                        narrativeLink(.casebook); narrativeLink(.backpack)
                        ForEach(snapshot.result.chapters) { chapter in
                            let nodes = snapshot.visibleNodes.filter { $0.chapterID == chapter.id }
                            if !nodes.isEmpty, nodes.allSatisfy({ snapshot.isDone($0) && !snapshot.isLocked($0) }) {
                                narrativeLink(.stage(chapterID: chapter.id), subtitle: chapter.name)
                            }
                        }
                        if snapshot.availability == .completed { narrativeLink(.ending) }
                    }
                }
                if !NativeR2Flags.storyFlow, let snapshot = model.snapshot, model.hasCurrentMediaSnapshot {
                    Section("chapterStory.title") {
                        ForEach(snapshot.result.chapters) { chapter in
                            if let node = snapshot.visibleNodes.first(where: { $0.chapterID == chapter.id && !snapshot.isLocked($0) }),
                               model.chapterStories[chapter.id] != nil {
                                NavigationLink {
                                    ChapterStoryView(chapterID: chapter.id, nodeID: node.id, model: model,
                                        advancedModel: advancedModel, journeyModel: journeyModel, deviceModel: deviceModel, mediaScope: mediaScope,
                                        makeAudio: makeAudio, approvedArtworkHosts: approvedArtworkHosts, makeSensorProvider: makeSensorProvider, spatialApproval: spatialApproval,
                                        imageReader: narrativeImageReader, castModel: castModel, nodeDestination: { AnyView(nodeDestination($0)) })
                                        .playPushedRuntime(pushedRuntime)
                                } label: {
                                    if let title = chapter.name { Label { Text(verbatim: title) } icon: { Image(systemName: "book") } }
                                    else { Label("chapterStory.title", systemImage: "book") }
                                }.accessibilityIdentifier("chapterStory.open.\(chapter.id)")
                            }
                        }
                    }
                }
                Section("playx.results") {
                    if let mode = model.snapshot?.result.runStartMode {
                        LabeledContent("playx.completion.start") {
                            Text(LocalizedStringKey(mode == .desk ? "playx.completion.desk" : "playx.completion.alternate"))
                        }
                        .accessibilityIdentifier("playx.runStartMode")
                    }
                    if let snapshot = model.snapshot {
                        let cards = PlayRunKeepsakes.evidence(in: snapshot)
                        if !cards.isEmpty {
                            Text("playx.evidence.title").cyText(.cardTitle)
                            ForEach(cards) { card in
                                VStack(alignment: .leading, spacing: 4) {
                                    if let title = card.title { Text(verbatim: title).cyText(.cardTitle) }
                                    Text(verbatim: card.text).cyText(.body)
                                }
                                    .accessibilityElement(children: .combine)
                                .accessibilityIdentifier("playx.evidence.\(card.id)")
                            }
                        }
                        let photos = PlayRunKeepsakes.photos(in: snapshot)
                        if !photos.isEmpty {
                            Text("playx.photos.title").cyText(.cardTitle)
                            ForEach(photos) { photo in
                                VStack(alignment: .leading, spacing: 4) {
                                    if let title = photo.title { Text(verbatim: title).cyText(.bodyCompact) }
                                    PlayStationArtwork(image: PlayStationImage(source: photo.url, tier: .station), title: photo.title ?? "")
                                }
                                .accessibilityIdentifier("playx.photos.\(photo.id)")
                            }
                        }
                    }
                    Button("playx.results.load") { Task { await model.loadEndingAndLeaderboard() } }.accessibilityIdentifier("playx.results.load")
                    NavigationLink("playx.stopwatch") { PlayStopwatchView() }
                    if let topicID = model.snapshot?.result.topicID, let factory = summaryModel, let summary = factory(topicID),
                       let source = PlayOperatingSummarySource(runtime: model, summary: summary) {
                        NavigationLink("playx.os.title") {
                            PlayOperatingSummaryView(model: summary,
                                sourceIsCurrent: { source.accepts(model, summary: summary, currentSummary: { factory(topicID) }) })
                        }.accessibilityIdentifier("playx.os.open")
                    }
                    #if DEBUG
                    if ProcessInfo.processInfo.environment["XCODE_RUNNING_FOR_PREVIEWS"] == "1",
                       PrefabPreviewState.isPrefabTopic(name: model.snapshot?.result.topicName), let prefabModel {
                        NavigationLink("playx.prefab.title") { PlayPrefabRuntimeView(model: prefabModel) }
                    }
                    #endif
                    if let playerModel { NavigationLink("playx.player.entry") { PlayPlayerSessionView(model: playerModel, deviceModel: deviceModel) } }
                    if case .activity(let activityID) = model.scope, model.hasCurrentMediaSnapshot {
                        NavigationLink("共同方案") {
                            PlaySharedPlanLifecycleEntry(activityID: activityID,
                                sourceCurrent: { model.available && model.hasCurrentMediaSnapshot })
                        }
                    }
                    if let circleModel { NavigationLink("playx.circle.title") { PlayCircleView(model: circleModel) } }
                    if circleModel != nil, let topicID = model.snapshot?.result.topicID, topicID > 0 { CircleThemeHostSection(topicID: topicID) }
                    if let card = finishRouteModel?.card {
                        PlayFinishRouteCardView(card: card, destination: finishRouteDestination)
                            .modifier(FinishRouteAnalyticsModifier(card: card, activityID: { if case .activity(let id) = model.scope { return id }; return nil }(),
                                topicID: model.snapshot?.result.topicID, runID: model.snapshot?.result.routeState?.sessionID, mode: model.snapshot?.result.mode))
                    }
                    if mpParity.journeyReport != nil, let snapshot = model.snapshot, snapshot.availability == .completed {
                        // Mini-program report/settle open at the end of a run; hidden until the journey binding exists.
                        NavigationLink { MPParityDestination(route: .journeyReport(journeyRunScope(snapshot.result.topicID, snapshot.result.topicName))) } label: {
                            Label("mp.entry.journeyReport", systemImage: "flag.checkered")
                        }
                        .accessibilityIdentifier("journeyReport.entry")
                    }
                    if let themeRecordsModel, themeRecordsModel.isAvailable {
                        NavigationLink("playx.themeRecords.title") { PlayThemeRecordsView(model: themeRecordsModel, title: model.snapshot?.result.topicName).playPushedRuntime(pushedRuntime) }
                            .accessibilityIdentifier("playx.themeRecords.open")
                    }
                    if let backpackModel {
                        NavigationLink("playx.backpack.title") {
                            PlayThemeBackpackView(model: backpackModel, externalGamesEnabled: ExternalGameSessionRead.externalGamesOpen(baseURL: externalGameSession?.baseURL))
                                .playPushedRuntime(pushedRuntime)
                        }
                            .accessibilityIdentifier("playx.backpack.open")
                    }
                    if let teamBackpackModel, isTeamRun {
                        NavigationLink("play.teamBackpack.title") { PlayTeamBackpackView(model: teamBackpackModel).playPushedRuntime(pushedRuntime) }
                            .accessibilityIdentifier("play.teamBackpack.open")
                    }
                }
                // 联系主办 / 联系商家 is the MP 游玩工具 row (read by `PlayContactReader` on this page).
                if model.hasCurrentMediaSnapshot, let snapshot = model.snapshot {
                    // 已完成章节 from `GET api/play/history` that the live route no longer lists.
                    PlayCompletedHistorySection(routeSessionID: snapshot.route?.sessionID,
                                                liveChapterIDs: Set(snapshot.result.chapters.map(\.id)))
                }
                if let ending = model.ending {
                    Section("playx.ending") {
                        if ending.hasStory {
                            if !ending.opener.isEmpty { Text(verbatim: ending.opener) }
                            ForEach(Array(ending.fragments.enumerated()), id: \.offset) { _, fragment in
                                VStack(alignment: .leading) { Text(verbatim: fragment.name).cyText(.cardTitle); if let text = fragment.text, !text.isEmpty { Text(verbatim: text) } }
                            }
                        } else { CYEmptyState(systemImage: "book.closed", "playx.ending.empty").accessibilityIdentifier("playx.ending.empty") }
                    }
                    if let config = castModel?.config {
                        CastEndingSection(config: config, result: CastEndingResult(raw: model.castPayload))
                    }
                }
                if let board = model.leaderboard {
                    Section("playx.leaderboard") {
                        ForEach(board.entries) { row in
                            LabeledContent { Text(verbatim: String(row.score)).monospacedDigit() } label: {
                                HStack(spacing: 10) {
                                    Text(verbatim: row.rank.map(String.init) ?? "—").cyText(.cardTitle, monospacedDigit: true).frame(minWidth: 28, alignment: .leading)
                                    if let name = row.name, !name.isEmpty { Text(verbatim: name) } else { Text("playx.player.unnamed") }
                                }
                            }
                        }
                        LabeledContent("playx.leaderboard.me") {
                            Text(verbatim: "\(board.me.rank.map(String.init) ?? "—") · \(board.me.score)")
                                .accessibilityLabel(PageTemplateVoiceOver.spoken(optional: board.me.rank.map(String.init)) + Text(verbatim: " · \(board.me.score)"))
                        }
                    }
                }
                if case .activity = model.scope { PlayLeadSection(model: model) }
            }
    }
    /// pp6 — MP pages/play/index.wxml bottom-card slot (`hud.bottomCard`): the reward drop card (`.rdrop`, it stays until
    /// the player handles it) sits above the 通关 banner (`.banner`, `allDone`): N 处旧址已点亮 over 领取你的城市足迹卡;
    /// mode 2: 本轮探索已完成 over 看看这一天的收获. Tapping the banner opens the finish (`openFinish`).
    @ViewBuilder private var runBottomCardSections: some View {
        if model.snapshot != nil, let reward = model.reward {
            PlayRewardSection(reward: reward, collectionDestination: rewardCollectionDestination,
                              stopHasCoupon: PlayCouponToast.shows(receipt: reward, snapshot: model.snapshot))
        }
        if let snapshot = model.snapshot, snapshot.availability == .completed, model.hasCurrentMediaSnapshot {
            let lit = snapshot.visibleNodes.filter { snapshot.isDone($0) }.count
            let shopDay = snapshot.result.mode == 2
            Section {
                Button { finishScreen = true } label: {
                    Label {
                        VStack(alignment: .leading, spacing: 2) {
                            (shopDay ? Text("playx.finish.banner.shopDay") : Text("playx.finish.banner.lit \(lit)"))
                                .font(.footnote).foregroundStyle(.secondary)
                                .cyNumericRoll(Double(lit))
                            Text(LocalizedStringKey(shopDay ? "playx.finish.banner.shopDay.claim" : "playx.finish.banner.claim")).font(.headline)
                        }
                    } icon: { Image(systemName: "rosette") }
                }
                .accessibilityIdentifier("medalScreen.open")
            }
        }
    }
    @ToolbarContentBuilder private var orientationToolbar: some ToolbarContent {
            ToolbarItem(placement: .topBarTrailing) {
                Button { Task { await model.load() } } label: { Label("playx.refresh", systemImage: "arrow.clockwise") }
                    .disabled(model.phase == .submitting || !model.available).accessibilityIdentifier("playx.refresh")
            }
            ToolbarItem(placement: .topBarTrailing) {
                // 游玩工具: 切换章节 when the route has more than one chapter (also after the run is done). 紧急求助 is gone (MP D-38).
                PlayToolsMenu(showsChapters: (model.snapshot?.result.chapters.count ?? 0) > 1, showsEmergency: false /* MP D-38: 紧急求助 removed from 游玩工具 */,
                              openChapters: { showChapterPicker = true }, openEmergency: { showEmergencyHelp = true },
                              openScanArrival: hudStop == nil ? nil : { if let id = hudStop?.node.id { selectedNode = id } },
                              openPreferences: openPlayTools,
                              openReportIssue: retention == nil || model.snapshot == nil ? nil : { showReportIssue = true },
                              openSupport: { showSupportContact = true })
            }
    }
    private func openPlayTools() {
        showPlayTools = true
        Task { await loadSessionStats() }
    }
    /// MP `loadSessionStats`: city orientation (mode 1) with an orient session only; keeps shown values while re-reading.
    private func loadSessionStats() async {
        guard let loader = sessionStatsLoader, let result = model.snapshot?.result, result.mode == 1,
              let sessionID = result.routeState?.sessionID, sessionID > 0,
              let topicID = result.topicID, topicID > 0 else { sessionStats = nil; return }
        var activityID = 0
        if case .activity(let id) = model.scope { activityID = id }
        guard let scope = try? OrientSessionScope(topicID: topicID, activityID: activityID, productType: 1) else { sessionStats = nil; return }
        var showsValues = false
        if case .some(.ready) = sessionStats { showsValues = true }
        if !showsValues { sessionStats = .loading }
        let read = await loader(sessionID, scope)
        sessionStatsOff = read == nil
        sessionStats = read
    }
    /// PLAY-6a / G8 tools_popups #2, #7-#10, #12, #14: the MP 游玩工具 rows, the captain rows first (f-play2).
    private var playToolsSheet: some View {
        let counts = model.snapshot.map(PlayToolsFacts.stationCounts) ?? (done: 0, remainingGames: 0)
        return PlayToolsAndLeadSheetView(
            lead: PlayToolsFacts.leadTools(model.lead, snapshot: model.snapshot),
            thoughts: PlayToolsFacts.thoughts(model.storyThoughts),
            chapterCount: model.snapshot?.result.chapters.count ?? 0,
            completedCount: counts.done,
            remainingGamesCount: counts.remainingGames,
            bgmEnabled: PlaySoundSettings.shared.musicBinding,
            narrationAutoplay: PlaySoundSettings.shared.voiceBinding,
            reduceMotionOverride: playReducedMotionBinding,
            onUnlockNextChapter: { showPlayTools = false; toolsLeadIntent = .unlock },
            onReleaseStation: { request in
                showPlayTools = false
                if let skip = model.lead?.skipRequests.first(where: { $0.memberID == request.memberID && $0.nodeID == request.nodeID }) {
                    toolsLeadIntent = .release(skip)
                }
            },
            onLeadSettle: { showPlayTools = false; toolsLeadIntent = .settle },
            onClose: { showPlayTools = false },
            showsContentRows: false,
            evidenceCards: model.snapshot.map(PlayRunKeepsakes.passTextEvidence(in:)) ?? [],
            locationOn: Self.locationAuthorized,
            onLocationRow: Self.openLocationSettings,
            teamLead: model.lead,
            journalRows: model.snapshot.map(PlayJournal.rows(in:)),
            journalAttributes: model.snapshot.map(PlayJournal.attributes(in:)) ?? [],
            boardDestination: model.snapshot == nil ? nil : { [model, sessionID = orientBoardSessionID, read = orientBoardLoader] in
                AnyView(PlayCompanionBoardView(model: model, orientSessionID: sessionID, orientRead: read)) },
            scoreDestination: orientScoreDestination,
            sessionStats: sessionStats,
            sessionStatsOff: sessionStatsOff,
            onRetrySessionStats: { Task { await loadSessionStats() } },
            entryCodeRegistrationID: entryCode?.registrationID,
            contact: playContact,
            onTeamBroadcast: teamBroadcast
        )
        .configured { sheet in
            sheet.showsMusic = PlayToolsFacts.musicAvailable(model.snapshot)
            if castModel?.config != nil {
                // MP 游玩工具 人物表 (`openCastBill`): the sheet closes first, then the roster opens.
                sheet.openCastBill = {
                    showPlayTools = false
                    Task { try? await Task.sleep(for: .milliseconds(350)); showingCastRoster = true }
                }
            }
            if let themeRecordsModel, themeRecordsModel.isAvailable {
                // MP 游玩工具 我的游玩记录.
                let title = model.snapshot?.result.topicName
                sheet.recordsDestination = { AnyView(PlayThemeRecordsView(model: themeRecordsModel, title: title)) }
            }
            if let playerModel {
                // MP 游玩工具 本局线索 (`gameModule.enabled`): the player's game-module page.
                let device = deviceModel
                sheet.gameModuleDestination = { AnyView(PlayPlayerSessionView(model: playerModel, deviceModel: device)) }
            }
            if model.snapshot?.result.topicID != nil, let narrative = narrativeModel?(.backpack) {
                // MP 游玩工具 各站奖励: GET /api/play/journey/backpack, rows named after the stations.
                let names = journeyNodeNames
                sheet.rewardsDestination = { [narrativeImageReader, makeAudio, mediaScope] in
                    AnyView(JourneyNarrativeView(model: narrative, imageReader: narrativeImageReader, makeAudio: makeAudio, mediaScope: mediaScope, nodeNames: names))
                }
            }
            sheet.showsNarration = PlayToolsFacts.narrationAvailable(extras: model.extras, stories: model.chapterStories)
            sheet.lowAccuracy = PlayArrivalAccuracy.isLow(Self.locationAuthorized ? CLLocationManager().location?.horizontalAccuracy : nil)
            sheet.leadBusy = model.leadToolBusy || !model.canWrite || model.leaderOutcomeUnknown
            sheet.leadUnlockReady = model.lead?.allArrived == true
            if case .activity(let activityID) = model.scope, activityID > 0 {
                sheet.leadTicketScan = AnyView(LeadMemberTicketScanButton(activityID: activityID, titleKey: "playTools.lead.scanMemberTicket"))
                sheet.leadGroupCodeDestination = {
                    AnyView(PlayLeadGroupCodePage(activityID: activityID))
                }
            }
            if let topicID = model.snapshot?.result.topicID, topicID > 0,
               let snapshot = model.snapshot, !PlayJournal.attributes(in: snapshot).isEmpty {
                // MP 我的角色 (`hudChar`, routes with visible attributes): the native character card for this topic.
                let route = MPParityRoute.screen(page: "subpackageMember/character/index", query: ["topicId": String(topicID)])
                sheet.characterDestination = { AnyView(MPParityDestination(route: route)) }
            }
            if let backpackModel, backpackModel.displayedBackpack?.sessionID != nil {
                let open = ExternalGameSessionRead.externalGamesOpen(baseURL: externalGameSession?.baseURL)
                let records = themeRecordsModel, topicName = model.snapshot?.result.topicName
                let result: (() -> AnyView)? = records.map { records in { AnyView(PlayThemeRecordsView(model: records, title: topicName)) } }
                sheet.backpackRow = PlayToolsBackpackRow(
                    subtitle: PlayToolsFacts.backpackSubtitle(backpackModel.displayedBackpack, locale: locale),
                    destination: { AnyView(PlayThemeBackpackView(model: backpackModel, externalGamesEnabled: open, resultDestination: result)) })
            }
        }
    }
    /// mp-journey-b r3: MP `leadBroadcast` from 游玩工具 队伍位置 — `POST /api/club/lead/broadcast {activityId, text}`,
    /// then the team progress is read again (MP `loadTeamProgress`); the line shown is the server's, else 已广播.
    private var teamBroadcast: ((String) async -> String)? {
        guard let service = playToolsGapService, case .activity(let activityID) = model.scope, activityID > 0 else { return nil }
        let context = model.interactionContext
        return { [model] text in
            let reply = await service.leadBroadcast(activityID: activityID, text: text)
            if reply.data != nil { await model.loadLead(context: context) }
            if let message = reply.message, !message.isEmpty { return message }
            return appLocalized(reply.data != nil ? "playerGap.lead.broadcasted" : "playerGap.lead.retry", locale: .current)
        }
    }
    /// mp-journey r3: MP `_orientSessionId` (mode 1 and `routeState.sessionId`) opens 本局成绩; natively that is the
    /// member orient-score page at this session.
    private var orientScoreDestination: (() -> AnyView)? {
        guard let result = model.snapshot?.result, result.mode == 1,
              let sessionID = result.routeState?.sessionID, sessionID > 0,
              let topicID = result.topicID, topicID > 0 else { return nil }
        var query = ["topicId": String(topicID), "sessionId": String(sessionID)]
        if case .activity(let activityID) = model.scope { query["activityId"] = String(activityID) }
        let route = MPParityRoute.screen(page: "subpackageMember/orient-score/index", query: query)
        // MP `openScoreOverlay`: 本局成绩 is a layer over the play page (play-overlays.wxml); 申诉 goes on to the score page.
        if let loader = scoreScreenLoader,
           let scope = try? OrientSessionScope(topicID: topicID, activityID: query["activityId"].flatMap { Int($0) } ?? 0, productType: 1) {
            let done = model.snapshot.map { PlayToolsFacts.stationCounts($0).done }
            let nodes = model.snapshot?.visibleNodes.count
            return { AnyView(PlayScoreScreenView(load: { await loader(sessionID, scope, done, nodes) },
                                                 disputeDestination: { AnyView(MPParityDestination(route: route)) })) }
        }
        return { AnyView(MPParityDestination(route: route)) }
    }
    /// mp-journey r3: MP `gpsOk` for the 游玩工具 location rows (when-in-use or always).
    private static var locationAuthorized: Bool {
        let status = CLLocationManager().authorizationStatus
        return status == .authorizedWhenInUse || status == .authorizedAlways
    }
    /// MP `onLocationRowTap` with location off: send the player to this app's location setting.
    private static func openLocationSettings() {
        guard let url = URL(string: UIApplication.openSettingsURLString) else { return }
        UIApplication.shared.open(url)
    }
    /// `utils/motion-preference.js`: writes the primary and the legacy key.
    private var playReducedMotionBinding: Binding<Bool> {
        Binding(get: { _ = playReducedMotion; return PlayReducedMotionPreference.isEnabled(in: .standard) },
                set: { on in PlayReducedMotionPreference.set(on, in: .standard); playReducedMotion = on })
    }
    private var playChannelScope: InGameChannelScope? {
        if let teamID = model.snapshot?.result.teamID, teamID > 0 {
            return .team(id: teamID)
        }
        switch model.scope {
        case .activity(let id):
            return .activity(id: id)
        case .topic(let id):
            return .topic(id: id)
        }
    }
    private var playChannelTitleKey: LocalizedStringKey {
        if let teamID = model.snapshot?.result.teamID, teamID > 0 {
            return "ingame.channel.team"
        }
        return "ingame.channel.activity"
    }
    /// Map-first play screen: static map ground, glass clock / route map / end on top, the one primary
    /// (pause / resume) above the panel, and the unchanged task list in a three-detent panel.
    // MARK: native r2 city orientation (NativeR2Flags.cityOrientation)

    /// N-PLAY-DARK (MP pages/play/index.wxml is a normal light page): the runtime shell, backpack, route map and node
    /// pages follow the system Light/Dark setting under the player domain. Only the focused kit stage stays dark.
    private var screenDomain: ThemeDomain { .player }

    /// Any other presentation of this screen hides the run sheet first; it comes back when that one closes.
    private var cityRunSheetBlocked: Bool {
        finishScreen || stageSettlement != nil || showEmergencyHelp || showChapterPicker || showRouteMap || showBackpack
            || selectedNode != nil || titleCardTopic != nil || castCover || showingCastRoster || gatherCurtainShown
            || showReportIssue || headsUp.askingPassenger || nr2Fly
    }
    private var cityPunchBinding: Binding<CityOrientationPunchTarget?> {
        Binding(get: { headsUp.triggersPaused ? nil : cityPunchNode }, set: { cityPunchNode = $0 })
    }
    /// MP `.leadgather` (index.wxml:1090): the gathering curtain is up while the team gathers, until the player closes it.
    private var gatherCurtainShown: Bool {
        model.gameplayMode == .cityOrientation && model.lead?.isGathering == true && !gatherCurtainClosed
    }
    private var cityRunSheetBinding: Binding<Bool> {
        Binding(get: { cityRunSheet && !cityRunSheetBlocked }, set: { shown in if shown { cityRunSheet = true } })
    }
    @ViewBuilder private var cityOrientationNative: some View {
        // The button stays while the run is read again; the route page waits for the new read itself.
        let routeOpen = !model.unresolved && (model.interactionContext != nil || model.isRereading)
            && model.snapshot.flatMap { PlayRouteMapPresentation(snapshot: $0) } != nil
        CityOrientationRunView(
            model: model, location: cityLocation, teammates: cityTeams, sheetShown: cityRunSheetBinding,
            onOpenRoute: routeOpen ? { showRouteMap = true } : nil,
            onEnd: model.snapshot == nil ? nil : { cityEndDialog = true },
            onPunch: { cityPunchNode = CityOrientationPunchTarget(id: $0) },
            channel: {
                // The nav bar carries the channel while there is no current stop; otherwise it sits on the map.
                if let scope = playChannelScope, hudStop != nil {
                    InGameChannelToolbarButton(scope: scope, titleKey: playChannelTitleKey,
                                               accessibilityID: "ingame.channel.play.entry",
                                               reloadTrigger: model.snapshot?.result.teamID ?? 0)
                }
            },
            panel: { cityRunPanel }, look: themeFacts?.look)
        .onAppear { cityRunSheet = true }
        .onDisappear { cityRunSheet = false; cityPunchNode = nil; cityHintNode = nil }
        // G11 mp-5: MP `hud-slots.wxs` single-slot top HUD contract — never stack overlapping top banners.
        .safeAreaInset(edge: .top, spacing: 0) { cityTopHUDSlot }
        .modifier(PlayNavBubbleOverlay(model: ambientModel, nodeID: hudStop?.node.id, meters: cityNextStopMeters))
        // MP `_onWalkingLocation` (index.js:4103): corridor beats fire on location fixes; progress = doneCount / total.
        .modifier(PlayCorridorCueOverlay(beats: model.hasCurrentMediaSnapshot ? model.corridorBeats : [],
                                         latitude: cityLocation.fix?.latitude, longitude: cityLocation.fix?.longitude,
                                         progress: model.snapshot.map { Double(max(0, $0.result.doneCount ?? 0)) / Double(max(1, $0.result.total ?? 1)) }))
        .cyFullScreenCover(isPresented: Binding(get: { gatherCurtainShown }, set: { shown in if !shown { gatherCurtainClosed = true } })) {
            PlayLeadGatherCurtain(model: model, onClose: { gatherCurtainClosed = true })
        }
        // A new gathering (or a new team read after it ended) brings the curtain back.
        .onChange(of: model.lead?.isGathering == true) { _, gathering in if !gathering { gatherCurtainClosed = false } }
    }

    /// G11 mp-5: Single-slot top HUD matching MP `pages/play/index.wxml` L43-68 (`hud-slots.wxs`):
    /// route/time notice takes priority; only when absent does the lead bar occupy the top slot.
    private var hasCityRunNotice: Bool {
        guard let snapshot = model.snapshot else { return false }
        return PlayRunRouteNotice.of(snapshot.route) != nil || PlayRunRouteNotice.timeLine(snapshot.result) != nil
    }

    @ViewBuilder private var cityTopHUDSlot: some View {
        Group {
            if hasCityRunNotice {
                PlayRunNoticeBanner(snapshot: model.snapshot)
                    .transition(.cyBlurSwap(distance: 0, reduceMotion: reduceMotion))
            } else {
                PlayLeadBar(model: model)
                    .transition(.cyBlurSwap(distance: 0, reduceMotion: reduceMotion))
            }
        }
        .animation(CYMotion.token(.smooth, reduceMotion: reduceMotion), value: hasCityRunNotice)
    }
    @ViewBuilder private var cityRunPanel: some View {
        VStack(spacing: 0) {
            if model.clock.phase == .paused {
                CityOrientationPausedPanelHeader(canEnd: model.canManageRun,
                                                 onEnd: model.snapshot == nil ? nil : { cityEndDialog = true },
                                                 onEndNow: model.snapshot == nil ? nil : { Task { await endRunAndOpenFinish() } })
            }
            CityOrientationRunMetricsRow(model: model, walkedMeters: cityLocation.walkedMeters, nextStopMeters: cityNextStopMeters,
                                         topPadding: model.clock.phase == .paused ? 8 : 20) {
                // Next round (motion): start / resume taps land with a medium impact, pause with a light one; a restored
                // paused record (idle → paused) stays silent.
                cityRunPrimary
                    .modifier(PlayClockHaptics(running: model.clock.phase == .running, paused: model.clock.phase == .paused))
            }
            NavigationStack {
                List {
                    // pp6 (MP pages/play/index.wxml `.rdrop` / `.banner`): the bottom-card slot leads the run panel.
                    runBottomCardSections
                    if model.hasDisplayableRun, !model.unresolved, let snapshot = model.snapshot,
                       let id = PlayTaskSummaryPresentation(snapshot: snapshot).currentNodeID,
                       let node = snapshot.visibleNodes.first(where: { $0.id == id }) {
                        CityOrientationNextStopSection(
                            node: node, snapshot: snapshot,
                            distance: cityLocation.distance(toLatitude: node.latitude, longitude: node.longitude),
                            onPunch: { cityPunchNode = CityOrientationPunchTarget(id: id) },
                            onHint: { openCityHint(id) },
                            makeExternalMaps: makeExternalMaps)
                    }
                    if let snapshot = model.snapshot, let route = PlayRouteMapPresentation(snapshot: snapshot) {
                        CityOrientationStepChecklistSection(route: route) { cityPunchNode = CityOrientationPunchTarget(id: $0) } // R-steps
                        CityOrientationLegsSection(route: route, onOpen: { cityPunchNode = CityOrientationPunchTarget(id: $0) })
                    } else if let snapshot = model.snapshot {
                        stationsSection(snapshot)
                    }
                    if case .activity = model.scope {
                        CityOrientationTeammatesSection(teams: cityTeams, total: model.snapshot?.visibleNodes.count ?? 0)
                    }
                    orientationSections(native: true)
                }
                .refreshable { if model.available && model.phase != .submitting { await model.load() } }
                .toolbar { orientationToolbar }
                // design-r2-play: the run screen's nav bar already reads 城市定向; the panel does not repeat it.
                .navigationBarTitleDisplayMode(.inline)
                .accessibilityIdentifier("playx.overview")
            }
        }
        .cyToast(verbatimMessage: $runEndLine)
        .environment(\.cityOrientationTeamsSink, { teams in cityTeams = teams })
        // r17-L16 heads-up layer: arrival punches stay closed while the passenger check pauses triggers.
        .onChange(of: headsUp.triggersPaused) { _, _ in cityPunchNode = nil }
        .cySheet(item: cityPunchBinding) { target in
            CityOrientationPunchSheet(
                model: model, nodeID: target.id, location: cityLocation,
                onOpenTask: { id in cityPunchNode = nil; selectedNode = id },
                onNext: { id in cityPunchNode = CityOrientationPunchTarget(id: id) },
                onFinish: { cityPunchNode = nil; finishScreen = true },
                onEnableLocation: { Self.openLocationSettings() },
                makeExternalMaps: makeExternalMaps, mediaScope: mediaScope)
            // The sheet covers the page's own notice, so a failed read is said here too.
            .safeAreaInset(edge: .top) {
                if model.showsLastGoodRead {
                    PlayKeptReadNotice(model: model).padding([.horizontal, .top], CYSpacing.lg)
                }
            }
            .nativeR2SheetBackdropSource()
        }
        .nativeR2SheetBackdrop(isPresented: cityPunchNode != nil && !headsUp.triggersPaused)
        // P-056: the hint ladder opens in place; the stop page is only for stops without a server ladder.
        .cySheet(item: $cityHintNode) { target in
            CityOrientationHintSheet(
                model: model, nodeID: target.id, makeTeamPool: teamPoolModel, approvedArtworkHosts: approvedArtworkHosts,
                onOpenStop: { id in cityHintNode = nil; hintNode = id; selectedNode = id })
        }
        // G11: the end-run confirm is a sheet with its buttons pinned at the bottom (was a system action sheet).
        // Same title, copy and actions.
        .cySheet(isPresented: $cityEndDialog) {
            CYSheet("playx.run.end") {
                cityEndMessage
                    .cyText(.body)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .accessibilityIdentifier("playx.run.end.message")
            } footer: {
                VStack(spacing: CYDS.Space.x2) {
                    CYButton("playx.run.end", variant: .destructive) {
                        cityEndDialog = false
                        Task { await endRunAndOpenFinish() }
                    }
                    .accessibilityIdentifier("playx.run.end.confirm")
                    CYButton("playx.cancel", variant: .secondary) { cityEndDialog = false }
                        .accessibilityIdentifier("playx.run.end.cancel")
                }
            }
        }
    }
    /// MP index.wxml:458: the end hold reads 「还有 N 站未完成」 while stops are left.
    private var cityEndMessage: Text {
        if cityEndRemaining > 0 {
            return Text("playx.run.end.remaining \(cityEndRemaining)") + Text(verbatim: "\n") + Text("playx.run.end.detail")
        }
        return Text("playx.run.end.detail")
    }
    /// Stations done in the current read; nil before the first read.
    private var cityDoneCount: Int? {
        guard let snapshot = model.snapshot else { return nil }
        return snapshot.visibleNodes.filter { snapshot.isDone($0) }.count
    }
    /// MP `runHoldLeft`: the stops not yet done (index.js:1577).
    private var cityEndRemaining: Int {
        guard let snapshot = model.snapshot else { return 0 }
        return snapshot.visibleNodes.filter { !snapshot.isDone($0) }.count
    }
    /// MP `_finishRun` (index.js:1596-1600): ending the run hands over to the finish screen. The finish view already
    /// words a run that is not all done (`finishResultKey`).
    private func endRunAndOpenFinish() async {
        // A second hold while the first one is still saving says nothing: the first one answers.
        guard !endingRun else { return }
        endingRun = true; defer { endingRun = false }
        let owner = model.identity
        await model.endRun(now: ProcessInfo.processInfo.systemUptime, savedAt: Self.milliseconds)
        // Signed out meanwhile, or another run is on screen: this answer belongs to nobody here.
        guard model.identity == owner else { return }
        guard model.clock.phase == .ended else {
            // Offline, or another run record is still being saved: the run goes on, and the page says so.
            let line = appLocalized("playx.run.end.failed", locale: locale)
            runEndLine = line
            PlayStationAnnouncement.post(line)
            return
        }
        guard model.hasCurrentMediaSnapshot else { return }
        finishShownFor = model.identity; finishScreen = true
    }
    /// design-r2-play P1: metres to the current stop, so the paused peek leads with a real value instead of "—".
    private var cityNextStopMeters: Double? {
        guard model.hasDisplayableRun, !model.unresolved, let snapshot = model.snapshot,
              let id = PlayTaskSummaryPresentation(snapshot: snapshot).currentNodeID,
              let node = snapshot.visibleNodes.first(where: { $0.id == id }) else { return nil }
        return cityLocation.distance(toLatitude: node.latitude, longitude: node.longitude)
    }
    /// P-056: a server hint ladder opens as a sheet over the map; without one, the stop page keeps its legacy hint rows.
    private func openCityHint(_ id: Int) {
        if model.helpClient(nodeID: id) != nil {
            cityHintNode = CityOrientationHintTarget(id: id)
        } else {
            hintNode = id; selectedNode = id
        }
    }
    /// Same actions and identifiers as `runPrimary`, as design-system M buttons in the metrics row.
    @ViewBuilder private var cityRunPrimary: some View {
        // MP index.wxml:453: the run toggle is gone once every stop is done (`!allDone`).
        if model.snapshot != nil, model.snapshot?.result.allDone != true {
            if model.clock.phase == .running {
                Button { Task { await model.pauseRun(now: ProcessInfo.processInfo.systemUptime, savedAt: Self.milliseconds) } } label: {
                    Label("playx.run.pause", systemImage: "pause.fill")
                        .cyIconSwap(value: model.clock.phase == .running)
                }
                .buttonStyle(.cy(.secondary, fullWidth: false))
                .disabled(!model.canManageRun)
                .accessibilityIdentifier("playx.run.pause")
            } else if model.clock.phase != .ended {
                Button { model.startRun(now: ProcessInfo.processInfo.systemUptime) } label: {
                    Label(model.clock.elapsedSeconds == 0 ? "playx.run.start" : "playx.run.resume", systemImage: "play.fill")
                        .cyIconSwap(value: model.clock.phase == .running)
                }
                .buttonStyle(.cy(.primary, fullWidth: false))
                .disabled(!model.canManageRun)
                .accessibilityIdentifier("playx.run.resume")
            }
        }
    }
    /// MP `openBoard`: `mode === 1` with `routeState.sessionId` reads the orient-scoring board.
    private var orientBoardSessionID: Int? {
        guard let result = model.snapshot?.result, result.mode == 1,
              let sessionID = result.routeState?.sessionID, sessionID > 0 else { return nil }
        return sessionID
    }
    /// MP `finish-journal-entry` value: `{{provisional ? '暂列' : ''}}第 N 名` once `sessStats` has a rank.
    private var finishScoreRank: CityOrientationScoreRank? {
        guard case .ready(_, _, let rank, let provisional)? = sessionStats, let rank else { return nil }
        return CityOrientationScoreRank(rank: rank, provisional: provisional)
    }
    @ViewBuilder private var cityFinishSummary: some View {
        let snapshot = model.snapshot
        let medals = (model.reward.map { PlayRewardSection.medals(in: $0, locale: locale) } ?? []) + nodeMedalItems(snapshot)
        let topic = snapshot?.result.topicName.flatMap { $0.isEmpty ? nil : $0 }
        let resultKey = finishResultKey(snapshot)
        // No result word while the report is unknown: the header falls back to the topic name, never an upgrade.
        let key = resultKey.isEmpty ? (topic ?? "") : resultKey
        let title = key.isEmpty ? "" : appLocalized(String.LocalizationValue(key), locale: locale)
        let earned = medals.isEmpty ? nil : appLocalized("medalScreen.earned \(medals.count)", locale: locale)
        CityOrientationFinishSummaryView(
            model: model, titleKey: key, subtitle: earned ?? "" /* MP finishHeader: the topic is the title, not repeated */,
            medals: medals, shareText: (topic.map { appLocalized("medalScreen.shareText \($0)", locale: locale) } ?? appLocalized("medalScreen.shareFallback", locale: locale)) /* MP play-menu-share.js:11 */,
            shareURL: Self.finishShareURL(snapshot), walkedMeters: cityLocation.walkedMeters, reportDestination: cityReportDestination,
            scoreDestination: (snapshot?.result.allDone ?? false) || sessionStatsOff ? nil : orientScoreDestination?(),
            scoreRank: finishScoreRank,
            collectionDestination: cityCollectionDestination,
            // MP index.wxml:1492-1505, 1614-1620: 本局结局, 他们怎么看你 and 回看旅程手记 from reads this page already holds.
            gameEnding: playerModel.flatMap { $0.hasCurrentProjection ? PlayFinishGameEnding(story: $0.projection?.story) : nil },
            castEnding: castModel?.config.map { AnyView(CastEndingSection(config: $0, result: CastEndingResult(raw: model.castPayload))) },
            journalRows: snapshot.map(PlayJournal.rows(in:)),
            journalAttributes: snapshot.map(PlayJournal.attributes(in:)) ?? [],
            // The finish loop names a topic; `finishRouteDestination` takes the activity of the nearby route card.
            finishLoop: finishLoop, routeDestination: { topicID in
                AnyView(MPParityDestination(route: .screen(page: "pages/topic/index/index", query: ["id": String(topicID)])))
            },
            onClose: { finishScreen = false })
    }
    /// Design pass roam (P8): the badge collection for the first badge this run awarded, through the same
    /// `rewardCollectionDestination` the reward rows use.
    private var cityCollectionDestination: AnyView? {
        guard let reward = model.reward, let target = PlayRewardBadgeTarget.targets(in: reward).first else { return nil }
        return rewardCollectionDestination?(target)
    }
    /// r17 L12: finish loop from the finish report read (completed runs only).
    private var finishLoop: PostGameFinishLoop? {
        if case .ready(let report)? = finishReport?.phase { return report.finishLoop }
        return nil
    }
    private var cityReportDestination: AnyView? {
        guard mpParity.journeyReport != nil, let snapshot = model.snapshot else { return nil }
        return AnyView(MPParityDestination(route: .journeyReport(journeyRunScope(snapshot.result.topicID, snapshot.result.topicName))))
    }
    private var orientationContent: some View {
        CYMapScaffold(detent: .medium, map: { PlayStoryMapGround(snapshot: model.snapshot).ignoresSafeArea() }, controls: { runHeader }, floating: { runFloating },
                      panel: { orientationList })
        .cyToast(verbatimMessage: $runEndLine)
    }
    /// The one current stop of a live run, for the play HUD (401:4731). nil while branches are a choice, before the
    /// read is current, after the run ends, or when the run is unresolved: then the floating area is the run primary.
    private var hudStop: (node: PlayNode, snapshot: PlaySnapshot)? {
        guard model.gameplayMode == .cityOrientation, model.hasDisplayableRun, !model.unresolved,
              model.clock.phase != .ended, let snapshot = model.snapshot,
              let id = PlayTaskSummaryPresentation(snapshot: snapshot).currentNodeID,
              let node = snapshot.visibleNodes.first(where: { $0.id == id }) else { return nil }
        return (node, snapshot)
    }
    @ViewBuilder private var runFloating: some View {
        if let hud = hudStop {
            PlayHUDView(node: hud.node, snapshot: hud.snapshot, elapsedSeconds: model.clock.elapsedSeconds,
                        onOpenStop: { selectedNode = hud.node.id },
                        onHint: { hintNode = hud.node.id; selectedNode = hud.node.id },
                        onBackpack: hasBackpack ? { showBackpack = true } : nil,
                        primary: { compactRunPrimary },
                        team: {
                            if let scope = playChannelScope {
                                InGameChannelToolbarButton(scope: scope, titleKey: playChannelTitleKey,
                                                           accessibilityID: "ingame.channel.play.entry",
                                                           reloadTrigger: model.snapshot?.result.teamID ?? 0)
                            }
                        })
        } else {
            runPrimary
        }
    }
    /// G8 map_hud: the reader's top stack (MP `wxml:135-229`) reuses this screen's backpack read, backpack page and
    /// 游玩工具 menu.
    private var readerHUDContext: PlayReaderHUDContext {
        var backpackPage: (() -> AnyView)?
        if hasBackpack {
            backpackPage = { AnyView(backpackDestination.playPushedRuntime(pushedRuntime).cyPushedChrome(domain: screenDomain)) }
        }
        return PlayReaderHUDContext(
            backpack: backpackModel,
            backpackDestination: backpackPage,
            tools: {
                AnyView(PlayToolsMenu(showsChapters: (model.snapshot?.result.chapters.count ?? 0) > 1, showsEmergency: false /* MP D-38: 紧急求助 removed from 游玩工具 */,
                                      openChapters: { showChapterPicker = true }, openEmergency: { showEmergencyHelp = true },
                                      openPreferences: openPlayTools,
                                      openReportIssue: retention == nil || model.snapshot == nil ? nil : { showReportIssue = true },
                                      // c1-P1-9: 遇到问题 stays in the reader's tools too.
                                      openSupport: { showSupportContact = true }))
            },
            attributeHUD: attributeHUD,
            onAttributeHUD: {
                switch attributeHUD {
                case .failed: Task { await refreshAttributeHUD() }
                case .ready: showCharacterCard = true
                default: break
                }
            })
    }
    /// MP `loadHudCharacter` gate: a topic whose route has a visible attribute that is not `sys.*`.
    private var attributeHUDToken: String {
        let topic = model.snapshot?.result.topicID ?? 0
        let activity: Int
        if case .activity(let id) = model.scope { activity = id } else { activity = 0 }
        // Every finished reload reads the attributes again, as when the reload cleared the page.
        return "\(topic)|\(activity)|\(Self.d20AttributeCount(model.snapshot))|\(model.phase == .loading)"
    }
    private static func d20AttributeCount(_ snapshot: PlaySnapshot?) -> Int {
        guard let snapshot else { return 0 }
        return PlayJournal.attributes(in: snapshot).filter(\.countsForAttributeHUD).count
    }
    @ViewBuilder private var characterCardDestination: some View {
        if let topicID = model.snapshot?.result.topicID, topicID > 0 {
            let route = MPParityRoute.screen(page: "subpackageMember/character/index", query: ["topicId": String(topicID)])
            MPParityDestination(route: route)
        }
    }
    /// GET `/api/play/character`. A missed read stays 属性暂时没有读到; an empty card hides the line.
    private func refreshAttributeHUD() async {
        if model.isRereading { return }
        guard Self.d20AttributeCount(model.snapshot) > 0,
              let topicID = model.snapshot?.result.topicID, topicID > 0,
              let make = characterReadback else {
            attributeHUD = nil
            return
        }
        if case .ready = attributeHUD {} else { attributeHUD = .loading }
        let activityID: Int? = {
            if case .activity(let id) = model.scope, id > 0 { return id }
            return nil
        }()
        guard let readback = make(topicID, activityID) else {
            attributeHUD = .failed
            return
        }
        await readback.load()
        guard !Task.isCancelled else { return }
        switch readback.pageModel.phase {
        case .ready:
            guard let card = readback.cardIfCurrent() else { attributeHUD = .failed; return }
            let rows = PlayAttributeHUDRow.make(from: card.attributes)
            if rows.isEmpty { attributeHUD = nil; return }
            let name = model.snapshot?.result.topicName ?? ""
            attributeHUD = .ready(initial: name.first.map(String.init) ?? "", rows: rows)
        case .empty:
            attributeHUD = nil
        case .loading:
            attributeHUD = .loading
        case .error, .unknown:
            attributeHUD = .failed
        }
    }
    /// The run is played by a team: only then does a team backpack exist.
    private var isTeamRun: Bool { (model.snapshot?.result.teamID ?? 0) > 0 }
    private var hasBackpack: Bool { backpackModel != nil || (teamBackpackModel != nil && isTeamRun) }
    @ViewBuilder private var backpackDestination: some View {
        if let teamBackpackModel, isTeamRun {
            PlayTeamBackpackView(model: teamBackpackModel)
        } else if let backpackModel {
            PlayThemeBackpackView(model: backpackModel, externalGamesEnabled: ExternalGameSessionRead.externalGamesOpen(baseURL: externalGameSession?.baseURL))
        }
    }
    /// Elapsed clock plus route map and end as glass controls (max three with the toolbar refresh).
    @ViewBuilder private var runHeader: some View {
        if model.snapshot != nil {
            let seconds = model.clock.elapsedSeconds
            VStack(alignment: .leading, spacing: CYSpacing.sm) {
            HStack(spacing: CYSpacing.sm) {
                // N-PLAY-MAP (r10): system clock label on a regular material capsule (MP pages/play/index.wxml run timer).
                Label {
                    Text(verbatim: PlayRunElapsedText.format(seconds))
                        .font(.title3.weight(.semibold))
                        .cyNumericRoll(Double(seconds))
                        .accessibilityAddTraits(.updatesFrequently)
                        .accessibilityIdentifier("playx.run.clock")
                } icon: { Image(systemName: "timer").accessibilityHidden(true) }
                .padding(.horizontal, CYSpacing.md).padding(.vertical, CYSpacing.sm)
                .cyGlass(in: Capsule())
                if let result = model.snapshot?.result, result.selfPlay != true {
                    PlayEndCountdownCapsule(until: PlayEndCountdown.date(result.playUntil), inGrace: result.playUntilInGrace == true)
                }
                Spacer(minLength: CYSpacing.sm)
                if !model.unresolved, model.interactionContext != nil, let snapshot = model.snapshot,
                   PlayRouteMapPresentation(snapshot: snapshot) != nil {
                    Button { showRouteMap = true } label: { Label("playRoute.open", systemImage: "map").labelStyle(.iconOnly) }
                        .buttonStyle(.cyGlassIcon)
                        .accessibilityIdentifier("playRoute.open")
                }
                if model.clock.phase != .ended {
                    Button { confirmEnd = true } label: { Label("playx.run.end", systemImage: "flag.checkered").labelStyle(.iconOnly) }
                        .buttonStyle(.cyGlassIcon)
                        .disabled(!model.canManageRun)
                        .accessibilityIdentifier("playx.run.end")
                }
            }
            // cloud-1209: MP hud2-line (d20 属性 HUD) on routes with character attributes.
            if let snapshot = model.snapshot, let topicID = snapshot.result.topicID, topicID > 0,
               !PlayJournal.attributes(in: snapshot).isEmpty {
                PlayHUDCharacterLine(topicID: topicID)
            }
            }
        }
    }
    /// Compact floating capsule run control for the map-overlay HUD row (avoids a full-width bar over the map).
    @ViewBuilder private var compactRunPrimary: some View {
        if model.snapshot != nil {
            let seconds = model.clock.elapsedSeconds
            if model.clock.phase == .running {
                PlayHUDCompactAction("playx.run.pause", systemImage: "pause.fill") {
                    Task { await model.pauseRun(now: ProcessInfo.processInfo.systemUptime, savedAt: Self.milliseconds) }
                }
                .disabled(!model.canManageRun)
                .pageTemplateControl(label: Text("playx.run.pause"), traits: .isButton)
                .accessibilityIdentifier("playx.run.pause")
            } else if model.clock.phase != .ended {
                PlayHUDCompactAction(seconds == 0 ? "playx.run.start" : "playx.run.resume", systemImage: "play.fill", prominent: true) {
                    model.startRun(now: ProcessInfo.processInfo.systemUptime)
                }
                .disabled(!model.canManageRun)
                .pageTemplateControl(label: Text(seconds == 0 ? "playx.run.start" : "playx.run.resume"), traits: .isButton)
                .accessibilityIdentifier("playx.run.resume")
            }
        }
    }
    @ViewBuilder private var runPrimary: some View {
        if model.snapshot != nil {
            let seconds = model.clock.elapsedSeconds
            Group {
                if model.clock.phase == .running {
                    Button { Task { await model.pauseRun(now: ProcessInfo.processInfo.systemUptime, savedAt: Self.milliseconds) } } label: {
                        Label("playx.run.pause", systemImage: "pause.fill")
                            .cyIconSwap(value: model.clock.phase == .running)
                            .frame(maxWidth: .infinity)
                    }
                    // Pause is the secondary capsule, as in `cityRunPrimary`; start / resume is the primary.
                    .buttonStyle(.cy(.secondary)).disabled(!model.canManageRun)
                    .pageTemplateControl(label: Text("playx.run.pause"), traits: .isButton)
                    .accessibilityIdentifier("playx.run.pause")
                } else if model.clock.phase != .ended {
                    Button { model.startRun(now: ProcessInfo.processInfo.systemUptime) } label: {
                        Label(seconds == 0 ? "playx.run.start" : "playx.run.resume", systemImage: "play.fill")
                            .cyIconSwap(value: model.clock.phase == .running)
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.cyPrimary).disabled(!model.canManageRun)
                    .pageTemplateControl(label: Text(seconds == 0 ? "playx.run.start" : "playx.run.resume"), traits: .isButton)
                    .accessibilityIdentifier("playx.run.resume")
                }
            }
            .frame(maxWidth: 280).padding(.horizontal, CYSpacing.lg)
        }
    }
    /// Chapters the native route page can open: a story document and a stop that is not locked (same rule as r1's list).
    private func nr2ReadableChapters(_ snapshot: PlaySnapshot) -> Set<Int> {
        Set(snapshot.result.chapters.compactMap { chapter in
            guard model.chapterStories[chapter.id] != nil,
                  snapshot.visibleNodes.contains(where: { $0.chapterID == chapter.id && !snapshot.isLocked($0) }) else { return nil }
            return chapter.id
        })
    }
    /// Stops in server order with real coordinates, numbered as the route card shows them.
    private func nr2FlyStops(_ snapshot: PlaySnapshot) -> [NR2RouteFlyView.Stop] {
        snapshot.result.nodes.enumerated().compactMap { index, node in
            guard let lat = node.latitude, let lng = node.longitude, lat.isFinite, lng.isFinite,
                  abs(lat) <= 90, abs(lng) <= 180, !(lat == 0 && lng == 0) else { return nil }
            return NR2RouteFlyView.Stop(id: node.id, order: index + 1, name: PlayDepartureBrief.stripOrdinal(node.name ?? ""),
                                        coordinate: CLLocationCoordinate2D(latitude: lat, longitude: lng))
        }
    }
    /// The same `ChapterStoryView` the r1 chapter link pushed, for the chapter's first unlocked stop.
    @ViewBuilder private func nr2ReaderDestination(_ chapterID: Int) -> some View {
        if let snapshot = model.snapshot,
           let node = snapshot.visibleNodes.first(where: { $0.chapterID == chapterID && !snapshot.isLocked($0) }) {
            ChapterStoryView(chapterID: chapterID, nodeID: node.id, model: model,
                advancedModel: advancedModel, journeyModel: journeyModel, deviceModel: deviceModel, mediaScope: mediaScope,
                makeAudio: makeAudio, approvedArtworkHosts: approvedArtworkHosts, makeSensorProvider: makeSensorProvider, spatialApproval: spatialApproval,
                imageReader: narrativeImageReader, castModel: castModel, nodeDestination: { AnyView(nodeDestination($0)) },
                // r17 #6: 「去起点」 card at the end of the chapter holding the start (city orientation, run not started).
                startLocation: model.gameplayMode == .cityOrientation ? cityLocation : nil, makeExternalMaps: makeExternalMaps,
                onArriveAtStart: { id in
                    nr2ReaderChapter = nil
                    // Present the punch sheet after the pop settles; a sheet raised mid-pop is dropped.
                    Task { @MainActor in try? await Task.sleep(for: .milliseconds(450)); cityPunchNode = CityOrientationPunchTarget(id: id) }
                })
                .playPushedRuntime(pushedRuntime)
        } else {
            ContentUnavailableView("play.nr2.reader.locked", systemImage: "lock",
                                   description: Text("play.nr2.reader.locked.detail"))
                .accessibilityIdentifier("chapterStory.lockedStop")
        }
    }
    @ViewBuilder private func freeStoreDestination(_ id: Int) -> some View {
        if model.gameplayMode == .freeExploration {
            FreeExplorationStoreView(nodeID: id, model: model, device: deviceModel?(id), shopNPC: shopNPCModel?(id), mediaScope: mediaScope,
                makeExternalMaps: makeExternalMaps, storyDestination: { node in
                    guard model.hasCurrentMediaSnapshot, let chapterID = node.chapterID,
                          model.chapterStories[chapterID] != nil else { return nil }
                    return AnyView(ChapterStoryView(chapterID: chapterID, nodeID: node.id, model: model,
                        mediaScope: mediaScope, makeAudio: makeAudio, approvedArtworkHosts: approvedArtworkHosts,
                        imageReader: narrativeImageReader, castModel: castModel,
                        nodeDestination: { AnyView(freeStoreDestination($0)) }).playPushedRuntime(pushedRuntime))
                }, storeDayModel: storeDayModel,
                arrivalLocation: RuntimeNativeLocationProvider(enabled: true))
        } else { Text("playMode.unavailable") }
    }
    /// Chapters whose visible places are all done and unlocked (the same rule as the 旅程记录 stage rows).
    private var doneChapterIDs: Set<Int> {
        guard let snapshot = model.snapshot, model.hasDisplayableRun else { return [] }
        return Set(snapshot.result.chapters.compactMap { chapter in
            let nodes = snapshot.visibleNodes.filter { $0.chapterID == chapter.id }
            return !nodes.isEmpty && nodes.allSatisfy({ snapshot.isDone($0) && !snapshot.isLocked($0) }) ? chapter.id : nil
        })
    }
    @ViewBuilder private func narrativeLink(_ query: JourneyNarrativeQuery, subtitle: String? = nil) -> some View {
        if let narrative = narrativeModel?(query) {
            NavigationLink {
                JourneyNarrativeView(model: narrative, imageReader: narrativeImageReader, makeAudio: makeAudio, mediaScope: mediaScope, nodeNames: journeyNodeNames)
            } label: {
                VStack(alignment: .leading) { Text(LocalizedStringKey(query.titleKey)); if let subtitle { Text(verbatim: subtitle).cyText(.meta) } }
            }.accessibilityIdentifier("journey.record.open." + query.key)
        }
    }
    @ViewBuilder private func nodeDestination(_ id: Int, opensHelp: Bool = false, openClues: (() -> Void)? = nil) -> some View {
        if model.gameplayMode == .cityOrientation {
        let configuration = try? PlayStillnessConfiguration(raw: model.extras[id]?.sensorConfig ?? .null)
        PlayExperienceNodeView(nodeID: id, model: model, device: deviceModel?(id), advanced: advancedModel.flatMap { $0(id) },
            stillness: configuration.flatMap { configuration in motionModel.flatMap { $0(id, configuration) } },
            preference: preferenceModel.flatMap { $0(id) }, journey: journeyModel.flatMap { $0(id) }, narrative: narrativeModel?(.questions(nodeID: id)), shopNPC: shopNPCModel?(id),
            mediaScope: mediaScope, makeAudio: makeAudio, makeExternalMaps: makeExternalMaps, approvedArtworkHosts: approvedArtworkHosts, makeSensorProvider: makeSensorProvider, spatialApproval: spatialApproval,
            makeTeamPool: teamPoolModel, openNode: { selectedNode = $0 }, opensHelp: opensHelp, openClues: openClues)
            .playPushedRuntime(pushedRuntime)
        } else { Text("playMode.unavailable") }
    }
    /// MP utils/chapter-flip-data.js:76-88 `buildFinale`: 全部完成, the topic (or 主题通关), and 站 / 用时 / 解谜分 that the run
    /// can read (探索值 needs per-stop earned XP, which this page does not hold).
    @ViewBuilder private var finishFinale: some View {
        let snapshot = model.snapshot
        let done = snapshot.map { snapshot in snapshot.visibleNodes.filter { snapshot.isDone($0) }.count } ?? 0
        let puzzle = snapshot.map(PlayPuzzleSummary.init(snapshot:))
        let topic = snapshot?.result.topicName.flatMap { $0.isEmpty ? nil : $0 }
        CYFinaleCard(title: topic ?? appLocalized("medalScreen.themeComplete", locale: locale),
                     stats: [
                        CYStoryStat(key: "chapterFlip.stat.stops", value: done > 0 ? String(done) : nil),
                        CYStoryStat(key: "chapterFlip.stat.time", value: Self.finishClockText(model.clock.elapsedSeconds)),
                        CYStoryStat(key: "mp.report.stat.score", value: (puzzle?.count ?? 0) > 0 ? puzzle.map { String($0.score) } : nil),
                     ].filter { $0.value != nil },
                     onContinue: { finishFinaleDismissed = true })
    }
    /// `xmas-play.js _xmasFinale`: the 星尘 · 圣诞 look replaces the finish screen once every stop is done.
    private var xmasFinale: (finale: PlayXmasFinale, run: NR2XmasCardRun)? {
        guard themeFacts?.lookTokens?.isXmas == true, let snapshot = model.snapshot, snapshot.result.allDone,
              let run = NR2XmasCardRun(member: model.soundMember, topicID: snapshot.result.topicID,
                                       sessionID: snapshot.route?.sessionID) else { return nil }
        let finale = PlayXmasFinale.make(topicID: snapshot.result.topicID, topicName: snapshot.result.topicName,
                                         nodes: snapshot.result.nodes, stored: NR2XmasCardMemory.shared.card(run))
        return (finale, run)
    }
    @ViewBuilder private func xmasFinaleScreen(_ xmas: (finale: PlayXmasFinale, run: NR2XmasCardRun)) -> some View {
        NR2XmasFinaleView(finale: xmas.finale, elapsedText: Self.finishClockText(model.clock.elapsedSeconds),
                          replay: xmas.finale.carol ? model.snapshot?.route?.sessionID.map { AnyView(PlayThemeReplayButton(sessionID: $0)) } : nil,
                          onClose: { finishScreen = false })
            .onAppear { NR2XmasCardMemory.shared.save(xmas.run, finale: xmas.finale) }
    }
    @ViewBuilder private var finishMedalScreen: some View {
        let snapshot = model.snapshot
        let nodes = snapshot?.visibleNodes ?? []
        let done = snapshot.map { snapshot in nodes.filter { snapshot.isDone($0) }.count }
        let medals = (model.reward.map { PlayRewardSection.medals(in: $0, locale: locale) } ?? []) + nodeMedalItems(snapshot)
        let topic = snapshot?.result.topicName.flatMap { $0.isEmpty ? nil : $0 }
        // Mini-program v13 medal screen: 主题通关 over `{topic} · 获得 N 枚勋章`; only stats it can read
        // (用时 h:mm:ss, 节点 done/total) — a missing one is left out rather than shown as a guess.
        // MP index.js:9958-9976 (v13 medal screen, opened only when every stop is done): title 主题通关 / 探店完成 (mode 2);
        // no medal returned → one item for the topic itself (sub 主题通关 / 全部到访); sub line
        // 「{topic} · 获得 N 枚勋章」 plus 「，点或拖动切换」 when there is more than one.
        let shop = snapshot?.result.mode == 2
        let title = appLocalized(String.LocalizationValue(shop ? "medalScreen.shopComplete" : "medalScreen.themeComplete"), locale: locale)
        let shown = medals.isEmpty
            ? [CYMedalItem(id: "theme", name: topic ?? title,
                           subtitle: appLocalized(String.LocalizationValue(shop ? "finishMedals.sub.allVisited" : "medalScreen.themeComplete"), locale: locale),
                           systemImage: "flag.fill", mpDefault: .trophy)]
            : medals
        let earned = appLocalized("medalScreen.earned \(shown.count)", locale: locale)
            + (shown.count > 1 ? appLocalized("finishMedals.swipeHint", locale: locale) : "")
        let subtitle = [topic, earned].compactMap { $0 }.joined(separator: " · ")
        // MP index.js:10462-10468: 用时, 步行 · 公里, 节点 / 去过 · 家, 解谜分 (city runs), at most four, each only when read.
        let walkedKm = cityLocation.walkedMeters > 0
            ? (cityLocation.walkedMeters / 1000).formatted(.number.precision(.fractionLength(1)).locale(locale)) : nil
        let puzzle = snapshot.map(PlayPuzzleSummary.init(snapshot:))
        let puzzleScore = !shop && (puzzle?.count ?? 0) > 0 ? puzzle?.score : nil
        let stats = Array([
            CYStoryStat(key: "medalScreen.stat.time", value: Self.finishClockText(model.clock.elapsedSeconds), systemImage: "stopwatch"),
            CYStoryStat(key: "medalScreen.stat.walkKm", value: walkedKm, systemImage: "figure.walk"),
            CYStoryStat(key: shop ? "medalScreen.stat.visited" : "medalScreen.stat.nodes",
                        value: done.flatMap { nodes.isEmpty ? nil : "\($0)/\(nodes.count)" }, systemImage: shop ? "storefront" : "book"),
            CYStoryStat(key: "mp.report.stat.score", value: puzzleScore.map(String.init), systemImage: "puzzlepiece"),
        ].filter { $0.value != nil }.prefix(4))
        // MP index.js:10469: 新纪录 only when this run's 解谜分 beats the personal best.
        let best = snapshot.flatMap { PlayPuzzleSummary.personalBest(result: $0.result, receipt: model.reward) } ?? 0
        let record = puzzleScore.flatMap { score -> CYMedalScreen.Record? in
            guard best > 0, score > best else { return nil }
            return CYMedalScreen.Record(label: appLocalized("medalScreen.record.label", locale: locale),
                                        text: appLocalized("medalScreen.record.more \(score - best)", locale: locale), tag: "BEST")
        }
        CYMedalScreen(items: shown, title: title, subtitle: subtitle, stats: stats, record: record,
                      // r17 L12: the spoiler-free grid text is the share text when the server sent one (sharing grants nothing).
                      shareText: finishLoop?.grid?.text ?? (topic.map { appLocalized("medalScreen.shareText \($0)", locale: locale) } ?? appLocalized("medalScreen.shareFallback", locale: locale)) /* MP play-menu-share.js:11 */,
                      shareURL: Self.finishShareURL(snapshot),
                      secondaryTitle: "medalScreen.records",
                      onSecondary: NativeR2Flags.cityOrientation ? { finishMedalDismissed = true } : nil,
                      onClose: { finishScreen = false })
    }
    /// mp-nav r3: MP settle `onShareAppMessage` (subpackageJourney/pages/settle/index.js:264-271) shares the topic page
    /// `/pages/topic/index/index?id=` when no referral token is issued; native issues none, so it shares that path.
    static func finishShareURL(_ snapshot: PlaySnapshot?) -> URL? {
        guard let id = snapshot?.result.topicID, id > 0 else { return nil }
        return PublicContentShareLink.topic(id: id)
    }
    /// `finish-result.js`: cleared only from the report's legitimate completion or the server route's own COMPLETED status;
    /// every stop done while the report is pending or unreadable has no result word.
    private func finishResultKey(_ snapshot: PlaySnapshot?) -> String {
        let state: PostGameFinishResult.ReportState
        switch finishReport?.phase {
        case .ready(let report)?: state = .loaded(report.result.flatMap { PostGameCompletion(rawValue: $0.rawValue) })
        case .loading?: state = .pending
        default: state = .failed
        }
        let result = PostGameFinishResult.resolve(report: state, topicCompleted: snapshot?.route?.status == "COMPLETED",
                                                  allDone: snapshot?.result.allDone ?? false, chapterDone: false)
        switch result {
        case .cleared: return "medalScreen.themeComplete"
        case .assisted: return "mp.report.result.assisted"
        case .ended: return "mp.report.result.ended"
        // MP finish-result.js:28-29: 本章完成 for a finished chapter; unknown (report pending or unreadable) has no word.
        case .chapterDone: return "finish.result.chapterDone"
        case .unknown: return ""
        }
    }
    /// MP finish-medals.js:46-53: rank medals this run really won, for stations still done — 「第 N 名 · 节点奖牌」,
    /// named 专属徽章 when the station gave no medal name.
    private func nodeMedalItems(_ snapshot: PlaySnapshot?) -> [CYMedalItem] {
        guard let snapshot else { return [] }
        return model.wonNodeMedals.compactMap { medal in
            guard let node = snapshot.visibleNodes.first(where: { $0.id == medal.nodeID }), snapshot.isDone(node) else { return nil }
            return CYMedalItem(id: "node-\(medal.nodeID)", name: medal.name ?? appLocalized("finishMedals.exclusive", locale: locale),
                               subtitle: appLocalized("finishMedals.sub.node \(medal.rank)", locale: locale),
                               imageURL: medal.imageURL, systemImage: "star.fill", mpDefault: .glassBadge)
        }
    }
    private var journeyNodeNames: [Int: String] {
        Dictionary((model.snapshot?.visibleNodes ?? []).compactMap { node in node.playerName.map { (node.id, $0) } }, uniquingKeysWith: { first, _ in first })
    }
    private static func finishClockText(_ seconds: Int) -> String? {
        guard seconds > 0 else { return nil }
        return PlayRunElapsedText.format(seconds)
    }
    private func projectAmbient() {
        guard let result = model.snapshot?.result else { return }
        ambientModel?.project(eggs: result.eggs, topicID: result.topicID)
    }
    private static var milliseconds: Int64 { Int64(Date().timeIntervalSince1970 * 1000) }
    /// Naming, then the playbill, only at the start of an active run that has not finished a station.
    private var castOpeningStep: CastOpeningFlow.Step? {
        guard let config = castModel?.config, model.snapshot?.availability == .active, let snapshot = model.snapshot else { return nil }
        let anyDone = snapshot.visibleNodes.contains { snapshot.isDone($0) }
        return CastOpeningFlow.step(config: config, profile: castModel?.profile, anyStationDone: anyDone, playbillSeen: castPlaybillSeen)
    }
    private func adoptCast() {
        let payload = model.castPayload
        guard payload != .null else {
            castModel?.invalidate()
            castModel = nil
            castCover = false
            return
        }
        let next = castModel ?? model.makeCastCoordinator()
        next.adopt(raw: payload, topicID: model.snapshot?.result.topicID, runID: model.snapshot?.route?.sessionID)
        if castModel !== next { castModel = next }
        if castOpeningStep != nil { castCover = true }
    }
}

/// QA-097: restart key for the recorded special-game read: the session play/nodes named and the game object's lifetime.
private struct RecordedAdvancedRestoreKey: Equatable {
    let sessionID: Int?
    let lifetimeID: String?
}

@MainActor private struct PlayExperienceNodeView: View {
    private var journeyNodeNames: [Int: String] {
        Dictionary((model.snapshot?.visibleNodes ?? []).compactMap { node in node.playerName.map { (node.id, $0) } }, uniquingKeysWith: { first, _ in first })
    }
    let nodeID: Int
    @Bindable var model: PlayExperienceCoordinator
    let device: PlayDeviceCaptureCoordinator?
    let advanced: PlayAdvancedCoordinator?
    let stillness: PlayStillnessCoordinator?
    let preference: PlayPreferenceCoordinator?
    let journey: JourneyCheckCoordinator?
    let narrative: JourneyNarrativeCoordinator?
    let shopNPC: ShopNPCNodeHost?
    let mediaScope: UUID
    var makeAudio: (@MainActor () -> PlatformAudioPlayback)? = nil
    var makeExternalMaps: (@MainActor () -> PlatformExternalMaps)? = nil
    var approvedArtworkHosts: Set<String> = []
    var makeSensorProvider: (@MainActor () -> any PlayKitSensorProviding)? = nil
    var spatialApproval = PlayKitSpatialApproval()
    var makeTeamPool: ((Int) -> TeamPoolHintModel?)? = nil
    /// Opens another stop from the outcome card ("Next stop"); nil hides that shortcut.
    var openNode: ((Int) -> Void)? = nil
    /// Opens a replacement stop the server approved for a refused arrival, on a page that offers no other way to a next stop.
    var openReplacement: ((Int) -> Void)? = nil
    /// Opened from 提示 on the play HUD: the hint ladder sheet comes up once the ladder has loaded (no ladder: the
    /// stop's own hint rows are on the page).
    var opensHelp = false
    /// MP p03 「线索册」 (index.wxml:1261; index.js:4050-4058): the theme backpack; nil hides the entry.
    var openClues: (() -> Void)? = nil
    @State private var helpOpenedOnce = false
    /// MP index.js:4139-4151, 7616-7625: the wrong-answer cooldown and the count of server-judged wrong answers.
    @State private var cooldown = PlayKitCooldownTicker()
    @State private var wrongCount = 0
    @Environment(\.cyPalette) private var palette
    @Environment(\.locale) private var locale
    @State private var answer = ""
    /// QA-381: the answer field's focus; the page scrolls 提交 above the keyboard and closes it for the confirmation.
    @FocusState private var answerFocused: Bool
    private static let answerSubmitRowID = "playx.answer.submitRow"
    /// cloud-1205 reward-moments: the app celebration queue (nil in fixtures); an arrive / scan check-in presses its stamp there.
    @Environment(\.cyCelebrationCenter) private var celebrations
    /// QA-410: the run values of this stop page, handed to the 特殊玩法 page it pushes.
    @Environment(\.playPushedRuntime) private var pushedRuntime
    @State private var review: PlayCompletionReview?
    @State private var showReview = false
    @State private var showHint = false
    @State private var showReveal = false
    @State private var hintContext: PlayInteractionContext?
    @State private var hintLevel: Int?
    /// F-05: why the last submit tap was refused. Shown beside the button and as a toast, never silently dropped.
    @State private var refusal: PlayReviewRefusal?
    /// UG-05…UG-09 ladder for this stop. When the server enables it, the legacy hint and reveal entries step aside.
    @State private var help: PlayHelpLadderModel?
    /// The team's shared pool for this stop, shown inside the hint dialog when the server enables it.
    @State private var teamPool: TeamPoolHintModel?
    @State private var showHelpPanel = false
    @State private var skippedHere = false
    @State private var showUnsavedDiscard = false
    @State private var nodeToastMessage: String?
    /// This screen's own submission settled as done (the button shows 已完成 in place).
    @State private var justSubmitted = false
    /// MP 扫码到达 fallback: location could not be read, so this stop's device section scans the station code.
    @State private var scanArrival = false
    /// Native r2: the stage result shown in place as a medium sheet after this screen's own submission.
    @State private var nr2Result: NR2StageResultTarget?
    /// The server's reason when this screen's answer was not accepted, shown above the button.
    @State private var rejectionText: String?
    /// 「我已到达」 on the existing completion channel. One when-in-use fix; no continuous roam.
    @State private var arrival: PlayArrivalService?
    /// The running question whether this stop wants a check.
    @State private var checkAsk = PlayCheckAsk()
    // games-1223 #2/#4: the server check and the guard appeal draw no row until they load, so their loaders (and the
    // appeal's compose sheet) live on this view's stable list host, not on the rows.
    @Environment(\.playRuntimeGap) private var runtimeGap
    @State private var checkRuntime: PlayCheckRuntime?
    @State private var guardAppeal = PlayGuardAppealHost()
    private var guardReference: PlayGuardAppealReference? {
        model.arrivalFailure?.nodeID == nodeID ? model.arrivalFailure?.guardReference : nil
    }
    private var answerPhase: CYResultPhase {
        if outcomeState == .submitting { return .loading }
        if justSubmitted && (outcomeState == .completed || nodeDone) { return .done }
        return .idle
    }
    private var node: PlayNode? { model.snapshot?.visibleNodes.first { $0.id == nodeID } }
    /// The stop's place in the route, counted as the L19 run counts its stations (visible order, from 1).
    private var stopNumber: Int? { model.snapshot?.visibleNodes.firstIndex { $0.id == nodeID }.map { $0 + 1 } }
    @Environment(\.accessibilityReduceMotion) private var helpReduceMotion
    /// r17 #10 "can't find the place": free directions to this stop in Maps, outside the paid hint ladder.
    private var directionsAction: (() -> Void)? {
        guard let lat = node?.latitude, let lng = node?.longitude else { return nil }
        let name = node?.name
        return {
            let item = MKMapItem(placemark: MKPlacemark(coordinate: CLLocationCoordinate2D(latitude: lat, longitude: lng)))
            item.name = name
            item.openInMaps(launchOptions: [MKLaunchOptionsDirectionsModeKey: MKLaunchOptionsDirectionsModeWalking])
        }
    }
    /// The server's done flag for this stop: node `done`, or a `COMPLETED` node or route state.
    private var nodeDone: Bool { node.map { model.snapshot?.isDone($0) == true } ?? false }
    private var activeDispatchedTask: PlayRandomDispatchedTask? {
        if let reward = model.reward, reward["nodeId"].tolerantInteger == nodeID,
           let dispatched = PlayRandomDispatchedTask.fromResponse(reward) {
            return dispatched
        }
        return model.extras[nodeID]?.dispatchedTask
    }
    private var helpEnabled: Bool { help?.enabled == true && help?.identity.nodeID == nodeID }
    private var gameStage: PlayGameStage? {
        guard let result = model.snapshot?.result else { return nil }
        guard PlayKitPilotGate.allows(eventID: result.topicID) else { return nil }
        return PlayGameStage.resolve(nodeID: nodeID, nodes: result.nodes, chapters: result.chapters)
    }
    /// MP `[topicName, placeNode.name].filter(Boolean).join(' · ')`.
    private var objectCardPlace: String? {
        guard let result = model.snapshot?.result else { return nil }
        let parts = [result.topicName, result.nodes.first(where: { $0.id == nodeID })?.playerName]
            .compactMap { $0?.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty }
        return parts.isEmpty ? nil : parts.joined(separator: " · ")
    }
    var body: some View {
        nodeExperienceOuter
    }

    private var nodeExperienceBase: some View {
        let context = model.interactionContext
        return nodeWithConfirms(context: context)
            .environment(\.playGameStage, gameStage)
            .environment(\.playObjectCardPlace, objectCardPlace)
            // Native r2 games: the kit shell shows the same ladder from its toolbar hint button.
            .environment(\.nativeGameHelp, helpEnabled ? help.map { NativeGameHelpContext(model: $0, teamPool: teamPool, approvedArtworkHosts: approvedArtworkHosts,
                onPoolTrimmed: { Task { await advanced?.refreshAuthoritative() } }) } : nil)
            // Design hand-off r1 PL-15: the hint ladder is a resizable sheet over the play screen.
            .cySheet(isPresented: Binding(get: { showHelpPanel && helpEnabled }, set: { if !$0 { showHelpPanel = false } })) {
                if let help {
                    PlayHelpLadderPanel(model: help, teamPool: teamPool, approvedArtworkHosts: approvedArtworkHosts,
                                         onPoolTrimmed: { Task { await advanced?.refreshAuthoritative() } },
                                         openDirections: directionsAction,
                                         close: { showHelpPanel = false })
                        .onAppear { help.clearPulse() }
                }
            }
            .cyModalOverlay(isPresented: showUnsavedDiscard) {
                PlayUnsavedEditModal(
                    onKeepEditing: { showUnsavedDiscard = false },
                    onDiscard: { showUnsavedDiscard = false; answer = "" }
                )
            }
            .cyToast(verbatimMessage: $nodeToastMessage)
            // Native r2 M4: a revealed hint (story or game stop) also shows as a hint island; "下一条提示" reopens the ladder.
    }

    private var nodeExperienceChrome: some View {
        nodeExperienceBase
            .islandHints(helpEnabled ? help : nil) { showHelpPanel = true }
            .onChange(of: answer) { _, _ in refusal = nil }
            // A new read (advanced step accepted, stop done, run resynced) replaces the reason from the last tap.
            .onChange(of: model.reviewRefusal(nodeID: nodeID)) { _, _ in refusal = nil }
            .onChange(of: help?.skipped) { _, skipped in
                // The server settled the skip (0 points, assisted). No success verdict; progress is re-read by the model.
                if skipped == true { skippedHere = true; showHelpPanel = false }
            }
            .onChange(of: teamPool?.skipResult) { _, skipped in
                if skipped != nil {
                    skippedHere = true
                    showHelpPanel = false
                    Task { await model.load() }
                }
            }
    }

    private var nodeExperienceOuter: some View {
        nodeExperienceChrome
            .onAppear { if arrival == nil { arrival = PlayArrivalService(runtime: model, location: RuntimeNativeLocationProvider(enabled: true)) } }
            // QA-097: on return, show what the server recorded for this stop's special game. A read only, never start.
            // The id has both parts: a new route read makes a new game object for the same session, and that
            // object must read again. `canRestoreRecorded` stops a second read on an object that already has a state.
            .task(id: RecordedAdvancedRestoreKey(sessionID: node?.recordedAdvancedSessionID, lifetimeID: advanced?.readLifetimeID)) {
                await restoreRecordedAdvanced()
            }
            .onDisappear { journey?.roleContent.close(); arrival?.cancel(); model.cancelReview(); review = nil; hintContext = nil; answer = ""; showHelpPanel = false; cooldown.clear() }
            // QA-093: this stop page hosts its own camera / library sheets (it is often pushed, so the play page's
            // environment never reaches it). 特殊玩法 pushed from here shares `device`; leaving keeps its capture.
            .modifier(PlayNativeDeviceSheets(provider: device?.nativeDeviceHost, onLeave: { device?.cancel() }))
    }


    /// QA-097: reads the session play/nodes named for this stop (no request when NOT_STARTED or not told).
    /// COMPLETED with the base task ready opens the plain question, as 继续 does today. A failed read changes nothing.
    private func restoreRecordedAdvanced() async {
        guard let advanced, let node, node.hasAdvancedPrerequisite else { return }
        guard let sessionID = node.recordedAdvancedSessionID else { return }
        let told = node.advancedGameState
        let restored = await advanced.restoreRecorded(sessionID: sessionID)
        guard PlayAdvancedRecordedRestore.opensBaseTask(told: told, restored: restored) else { return }
        guard let restored else { return }
        // The context is read after the read, and used only while this game object's read lifetime is still the
        // current one. A route read during the state read retires the lifetime: the coordinator then refuses the
        // state itself, and the new object reruns this task. `acceptAdvanced` still checks run, activity and stop.
        guard advanced.hasCurrentReadLifetime else { return }
        let context = model.interactionContext
        try? model.acceptAdvanced(restored, context: context)
    }

    @ViewBuilder
    private func nodeList(context: PlayInteractionContext?) -> some View {
        ScrollViewReader { proxy in
            nodeListRows(context: context)
                .scrollDismissesKeyboard(.interactively)
                .onChange(of: answerFocused) { _, focused in
                    guard focused else { return }
                    scrollToSubmit(proxy)
                }
        }
    }

    /// QA-381: keep 提交 visible while typing. The wait lets the keyboard's inset land first.
    private func scrollToSubmit(_ proxy: ScrollViewProxy) {
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(350))
            guard answerFocused else { return }
            withAnimation { proxy.scrollTo(Self.answerSubmitRowID, anchor: .bottom) }
        }
    }

    @ViewBuilder
    private func nodeListRows(context: PlayInteractionContext?) -> some View {
        List {
            Group { nodeRows(context: context) }
                .listRowBackground(Color.clear)
                .listRowSeparator(.hidden)
                .listSectionSeparator(.hidden)
                .listRowInsets(EdgeInsets(top: CYSpacing.xs, leading: CheinSpace.side, bottom: CYSpacing.xs, trailing: CheinSpace.side))
        }
        // play-session.js stop sheet (games lead 12-24): the List keeps its behaviour and draws as the plain sheet:
        // no grouped cards, no separators, rows on the page ground, 16 pt sides as L19LiveStopSheet.
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .background(CheinColor.ground)
        .environment(\.defaultMinListRowHeight, 0)
        // QA-095: the open stop has no 刷新 card, so pull to refresh reads again (same condition as the other lists).
        .refreshable { if model.available && model.phase != .submitting { await model.load() } }
    }

    /// The stop's rows, drawn by `nodeListRows` as the HTML's plain sheet.
    @ViewBuilder
    private func nodeRows(context: PlayInteractionContext?) -> some View {
            // QA-095: the result card only when there is something to report; an open stop starts with its story.
            if showsOutcomeCard {
                PlayTaskOutcomeSection(model: model, nodeID: nodeID, openNode: openNode)
            }
            // mp-journey r3 (MP p03 `gp2__right`, P-11): after this screen's own accepted answer, the author's
            // feedback (or 对了) and the stop's 碎片, read before moving on.
            if justSubmitted, nodeDone, let node {
                PlayTaskRightSection(passText: node.passText, fragment: node.fragmentText,
                                     reveal: model.reward?["nodeId"].tolerantInteger == nodeID ? model.reward?["answerReveal"].text : nil)
            }
            // Also shown at the top: the answer row can sit under the keyboard.
            if let refusal { Section { PlayReviewRefusalRow(refusal: refusal, identifier: "playx.review.refusal") } }
            if wrongAnswer == nil, !arrivalToldHere, let state = model.submitRecovery, state.nodeID == nodeID {
                Section { PlaySubmitRecoveryRow(state: state, onCheck: model.unresolved ? { Task { await model.load() } } : nil) }
            }
            if let failure = model.arrivalFailure, failure.nodeID == nodeID, node.map({ model.snapshot?.isDone($0) != true }) ?? false {
                PlayArrivalFailureSection(failure: failure,
                    onRelocate: device.map { device -> () -> Void in
                        // A new reading is a new input with a new action id; the settled one is never replayed.
                        { _ = Task { await device.capture(.location, interaction: .init(context: context, current: { model.interactionContext })) } }
                    },
                    onRefresh: { Task { await model.load() } },
                    onOpenNode: openNode ?? openReplacement)
            }
            // WP-02: the original-run guard appeal for this stop (kept across visits by owner and session).
            PlayGuardAppealSection(scope: model.scope, nodeID: nodeID, reference: guardReference, host: guardAppeal)
            if let reading = model.arrivalReading, model.reward?["nodeId"].tolerantInteger == nodeID {
                PlayArrivalReadingSection(reading: reading)
            }
            if let dispatched = activeDispatchedTask {
                Section {
                    VStack(alignment: .leading, spacing: CYSpacing.sm) {
                        CYStatusChip(
                            verbatim: CoreLoopCopy(locale: locale).t("今日盲盒任务", "Today's Mystery Task"),
                            tone: .neutral,
                            systemImage: "shippingbox.fill"
                        )
                        Text(verbatim: dispatched.displayName)
                            .cyText(.cardTitle)
                            .foregroundStyle(palette.textPrimary)
                        if let rule = dispatched.playerRuleInstructions {
                            Text(verbatim: rule)
                                .font(CYTypography.bodyCompact)
                                .foregroundStyle(palette.textSecondary)
                        }
                        if dispatched.nodeID != nodeID, let openNode {
                            Button(CoreLoopCopy(locale: locale).t("前往盲盒任务", "Open Mystery Task")) {
                                openNode(dispatched.nodeID)
                            }
                            .buttonStyle(.cy(.primary))
                            .accessibilityIdentifier("playx.random.openDispatched")
                        }
                    }
                    .accessibilityIdentifier("playx.random.dispatchedTask")
                }
            }
            if let node {
                nodeSections(node: node, context: context)
            } else if PlayTaskOutcomePresentation.showsNodeUnavailable(state: outcomeState, hasNode: false) {
                // Only after a finished read; during a reload the result card above says 正在核对当前进度.
                Text("playx.node.unavailable")
            }
    }

    /// The submit confirmation. Also on a page pushed over the stop (audio clip), so it opens where the button was tapped.
    private var reviewConfirm: PlaySystemConfirm {
        PlaySystemConfirm(
            isPresented: showReview,
            title: appLocalized("playx.review", locale: .current),
            message: appLocalized("playx.review.detail", locale: .current),
            cancelTitle: appLocalized("playx.cancel", locale: .current),
            confirmTitle: appLocalized("playx.submit", locale: .current),
            confirmIdentifier: "playx.confirm",
            onCancel: { showReview = false; model.cancelReview(); review = nil },
            onConfirm: {
                showReview = false
                guard let review else { return }
                self.review = nil // Consume before adaptive dismissal
                Task {
                    await model.submit(review)
                    // A review that no longer fits the run sends nothing and would keep 提交 closed: it opens again.
                    if model.phase == .reviewing { model.cancelReview() }
                    if let line = PlayUnsentLine.text(model.submitUnsent, locale: locale) {
                        nodeToastMessage = line
                        PlayStationAnnouncement.post(line)
                    }
                }
            }
        )
    }

    private func nodeWithConfirms(context: PlayInteractionContext?) -> some View {
        nodeWithOutcomes(context: context)
            .modifier(reviewConfirm)
            .onChange(of: showReview) { _, visible in
                // QA-381: the keyboard closes when the confirmation opens.
                if visible { answerFocused = false }
                // A popover's outside-tap dismissal has no visible Cancel button.
                if !visible, review != nil { model.cancelReview(); review = nil }
            }
            .modifier(PlaySystemConfirm(
                isPresented: showHint,
                title: appLocalized("playx.hints.request", locale: .current),
                message: appLocalized("playx.hints.consequence", locale: .current),
                cancelTitle: appLocalized("playx.cancel", locale: .current),
                confirmTitle: appLocalized("playx.hints.confirm", locale: .current),
                confirmIdentifier: "playx.hints.confirm",
                onCancel: { showHint = false },
                onConfirm: {
                    showHint = false
                    let context = hintContext, level = hintLevel
                    hintContext = nil
                    Task { await model.requestHint(nodeID: nodeID, level: level, context: context) }
                }
            ))
            .modifier(PlaySystemConfirm(
                isPresented: showReveal,
                title: appLocalized("playx.hints.reveal", locale: .current),
                message: appLocalized("playx.hints.revealDetail", locale: .current),
                cancelTitle: appLocalized("playx.cancel", locale: .current),
                confirmTitle: appLocalized("playx.hints.reveal", locale: .current),
                confirmIdentifier: "playx.hints.reveal.confirm",
                onCancel: { showReveal = false },
                onConfirm: {
                    showReveal = false
                    let context = hintContext
                    hintContext = nil
                    Task { await model.requestReveal(nodeID: nodeID, context: context) }
                }
            ))
    }

    private func nodeWithOutcomes(context: PlayInteractionContext?) -> some View {
        nodeList(context: context)
            .privacySensitive()
            // MP p03 title (index.wxml:1259; index.js:7131): the game title, else 本站任务.
            .navigationTitle(stopTitle)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                if let openClues {
                    ToolbarItem(placement: .primaryAction) {
                        Button(action: openClues) { Label("playx.task.clues", systemImage: "book.closed") }
                            .accessibilityIdentifier("playx.task.clues")
                    }
                }
            }
            .onChange(of: outcomeState) { old, new in
                // Only this screen's own submission produces a verdict; a later read never replays one.
                guard old == .submitting else { return }
                if new == .completed {
                    if let node {
                        let task = PlayNodeTask.resolve(mode: model.snapshot?.result.mode, node: node)
                        if task == .arrive || task == .scan {
                            if let celebrations {
                                // The check-in is one moment: the seal presses with its own single success haptic. It
                                // carries the stop's own photo when there is one, else the stop's initial. A play stop
                                // is not an album stamp, so no passport count and no album exit are shown (`inAlbum`).
                                let art = node.imgHidden == true ? nil : PlayStationImageResolver.first(node.imageURL)
                                celebrations.enqueue(.stamp(CYStampPayload(
                                    id: "play-\(model.snapshot?.result.topicID ?? 0)-\(nodeID)", place: node.playerName,
                                    passportCount: nil, artURL: art, inAlbum: false)))
                            } else {
                                UIKitHapticsDriver.ensureInstalled()
                                HapticsService.shared.play(.checkInSuccess)
                            }
                        }
                    }
                    // In place (xrefs-1 C2 / owner continuity pass): the submit button morphs to Done and the task card
                    // above updates where it is; no full-screen verdict for an ordinary stop.
                    justSubmitted = true
                    // The result is spoken when it arrives; an arrive / scan stop has its stamp moment instead.
                    if let text = PlayStationAnnouncement.right(node: node, mode: model.snapshot?.result.mode, locale: locale) {
                        PlayStationAnnouncement.post(text)
                    }
                    cooldown.clear()
                    if NativeR2Flags.storyFlow { nr2Result = NR2StageResultTarget(nodeID: nodeID) }
                } else if new == .pending || new == .failed, case .rejected(_, let message)? = model.issue {
                    UIKitHapticsDriver.ensureInstalled()
                    HapticsService.shared.play(.wrongAnswer)
                    // The answer was not accepted: the button returns to its label and the reason stays beside it.
                    // MP index.js:5293, 7627: r.msg, else 答案还没咬合，再看看四周……
                    var refused: PlayCommandRefusal?
                    if case .failed(let failedID, let refusal)? = model.submitRecovery, failedID == nodeID { refused = refusal }
                    let reason = rejectionReason(message, refusal: refused)
                    rejectionText = reason
                    PlayStationAnnouncement.post(reason)
                    // Only a server-judged wrong answer counts (MP `data.answerWrong`): cooldown, and 揭示 after two.
                    if case .failed(let failedID, let refusal)? = model.submitRecovery, failedID == nodeID, refusal.answerWrong {
                        wrongCount += 1
                        let explicit = model.extras[nodeID]?.mistakeCooldownSec
                        cooldown.start(PlayMistakeCooldown.seconds(explicit: explicit, difficulty: node?.difficulty, enabled: explicit != 0))
                    }
                    // r17 #10: the server wrong count may reach hintReadyAfter.wrong — pulse the entry, never open it.
                    if let wrong = model.answerCost(nodeID: nodeID)?.wrongCount { help?.noteWrong(wrong) }
                }
            }
            .onChange(of: model.reward) { _, reward in
                guard let reward, reward["nodeId"].tolerantInteger == nodeID else { return }
                if let drop = PlayRewardDrop.fromReward(reward) {
                    nodeToastMessage = drop.toastMessage(locale: locale)
                } else if let dispatched = PlayRandomDispatchedTask.fromResponse(reward) {
                    nodeToastMessage = dispatched.revealTitle(locale: locale)
                } else if let node, node.medalName?.isEmpty == false || node.medalImage?.isEmpty == false,
                          (reward["medalRank"].tolerantInteger ?? 0) <= 0 {
                    // MP index.js:8042: medal art configured, but this completion won no rank medal.
                    nodeToastMessage = appLocalized("playx.medal.soldOut", locale: locale)
                }
            }
            .cySheet(item: $nr2Result) { target in
                NR2StageResultSheet(model: model, nodeID: target.nodeID, openNode: openNode)
                    .nativeR2SheetBackdropSource()
            }
            .nativeR2SheetBackdrop(isPresented: nr2Result != nil)
            .modifier(JourneyCheckReviewPresentation(model: journey))
            // The optional check initially renders no rows, so its probe belongs to this stable host.
            // A reload starts it again when its answer is there; until then the stop keeps what it has.
            .task(id: [model.identity, node.map { String($0.id) }, (model.snapshot?.route?.sessionID).map(String.init), (model.snapshot?.route?.version).map(String.init), reachedForCheck ? "arrived" : nil, model.phase == .loading ? "reading" : nil]) {
                if model.isRereading { return }
                if let node {
                    await loadHelp(node: node)
                    if opensHelp, !helpOpenedOnce, helpEnabled { helpOpenedOnce = true; showHelpPanel = true }
                    // A new route version starts this task again and cancels this one; the question itself goes on (`PlayCheckAsk`).
                    await checkAsk.ask(for: journey, arrived: reachedForCheck) {
                        await journey?.probe(nodeDone: model.snapshot?.isDone(node) == true, arrived: reachedForCheck)
                    }
                    guard !Task.isCancelled else { return } // The next task, or leaving the page, looks after the role content.
                    guard self.node?.id == node.id, model.hasCurrentMediaSnapshot else { journey?.roleContent.close(); return }
                    await journey?.roleContent.load(expectedRunID: model.snapshot?.route?.sessionID, minimumStateVersion: model.snapshot?.route?.version)
                } else { journey?.roleContent.close() }
            }
            .onChange(of: nodeDone) { _, done in
                if node != nil { journey?.updateNodeDone(done) }
            }
            // games-1223 #2: the server check (no journey coordinator) loads here; the id changes when the binding arrives.
            .task(id: PlayCheckRuntimeLoader.id(nodeID: nodeID, routeSessionID: model.phase == .loading ? nil : model.snapshot?.route?.sessionID,
                                                 arrived: reachedForCheck,
                                                 binding: journey == nil ? runtimeGap : nil)) {
                if model.isRereading { return }
                let loaded = await PlayCheckRuntimeLoader.load(binding: journey == nil ? runtimeGap : nil, nodeID: nodeID,
                    routeSessionID: model.snapshot?.route?.sessionID, nodeDone: nodeDone)
                guard !Task.isCancelled else { return }
                checkRuntime = loaded
            }
            .playGuardAppealHost(guardAppeal, scope: model.scope, reference: guardReference)
    }

    @ViewBuilder
    private func nodeSections(node: PlayNode, context: PlayInteractionContext?) -> some View {
        if let journey {
            if NativeR2Flags.games { ChanceJourneyCheckView(model: journey, nodeDone: nodeDone) }
            else { PlayJourneyCheckView(model: journey, nodeDone: nodeDone) }
        }
        else { PlayCheckRuntimeSection(runtime: checkRuntime, nodeDone: nodeDone) }
        if let narrative, model.hasCurrentMediaSnapshot, model.snapshot?.isLocked(node) == false {
            NavigationLink("journey.record.questions") {
                JourneyNarrativeView(model: narrative, onChanged: { await model.load() }, nodeNames: journeyNodeNames)
            }.accessibilityIdentifier("journey.record.open.questions.\(nodeID)")
        }
        nodeBriefSection(node: node, context: context)
        if model.hasCurrentMediaSnapshot, model.snapshot?.isLocked(node) == false, node.npc != nil, let shopNPC {
            Section {
                ShopNPCNodeEntrance(name: shopNPC.name, makeCoordinator: shopNPC.makeCoordinator, greeting: shopNPC.greeting,
                    makeScriptedGuide: { scope in ShopNPCScriptedGuideSource(runtime: model, nodeID: nodeID, conversation: scope) })
                    .id(shopNPC.identity)
            }
        }
        if model.snapshot?.result.mode == 2 {
            FreeExplorationVisitSteps(node: node)
        }
        nodeAnswerSection(node: node, context: context)
        nodeHelpAndHintSections(node: node, context: context)
        nodeSensorAndDeviceSections(node: node, context: context)
        if let arrival, arrival.offer(for: node.id) != nil {
            Section { PlayArrivalControl(arrival: arrival, nodeID: node.id, context: context, onScan: model.snapshot?.result.mode == 2 ? nil : { scanArrival = true }) }
        }
        if let card = model.aiScores[node.id] { PlayAIScoreSection(card: card) }
    }

    @ViewBuilder
    private func nodeAnswerSection(node: PlayNode, context: PlayInteractionContext?) -> some View {
        if PlayNodeTask.resolve(mode: model.snapshot?.result.mode, node: node) == .answer {
            Section("playx.answer") {
                if let options = node.options, node.validationMethod == 3 {
                    // N-PLAY-MAP (r10): keyed options (A / B / C) as plain List rows with a checkmark
                    // (MP pages/play/index.wxml answer options); one row per option inside the Section.
                    ForEach(options.keys.sorted(), id: \.self) { key in
                        let on = answer == key
                        Button { answer = key } label: {
                            // kits.js `gameplay-opt`: the letter in a circle, filled when chosen; no tick on the right.
                            HStack(spacing: CYSpacing.md) {
                                PlayAnswerOptionMark(key: key, on: on)
                                Text(verbatim: options[key] ?? key)
                                    .foregroundStyle(Color.primary)
                                    .fixedSize(horizontal: false, vertical: true)
                                Spacer(minLength: 0)
                            }
                            .frame(minHeight: CYSpacing.minTouchTarget)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .cyHaptic(.selection, trigger: on, where: CYHapticTransition.turnedOn)
                        .accessibilityAddTraits(on ? .isSelected : [])
                        .accessibilityIdentifier("playx.answer.option." + key)
                    }
                } else {
                    // MP index.wxml:1290. QA-381: one line; return sends through the same path as 提交.
                    TextField("playx.answer.placeholder.find", text: $answer)
                        .foregroundStyle(palette.textPrimary)
                        .focused($answerFocused)
                        .submitLabel(.send)
                        .autocorrectionDisabled(true)
                        .textInputAutocapitalization(.never)
                        .onSubmit { submitFromKeyboard(context: context) }
                        .frame(minHeight: CYSpacing.minTouchTarget)
                        .accessibilityIdentifier("playx.answer.field")
                }
                // kits.js `hintRow`: 要个提示 inside the task, directly under the answer; the ladder sheet stays.
                if helpEnabled || skippedHere { helpEntry }
                // r17 #9: the cost is written before answering, exactly as the server sends it (「答对 +100 · 答错 −15」).
                let cost = model.answerCost(nodeID: nodeID)
                if let line = cost?.line {
                    Text(verbatim: line).font(CYTypography.meta).foregroundStyle(palette.textSecondary)
                        .accessibilityIdentifier("playx.answer.cost")
                }
                // F-05: a done, locked or not-yet-ready stop says why and keeps its submit disabled.
                let blocker = model.reviewRefusal(nodeID: nodeID)
                if answerPhase == .idle, let shown = refusal ?? blocker, shown != .busy { PlayReviewRefusalRow(refusal: shown) }
                if answerPhase == .idle, let rejectionText = rejectionText ?? wrongAnswer.map({ rejectionReason($0.message, refusal: $0) }) {
                    Label { Text(verbatim: rejectionText).fixedSize(horizontal: false, vertical: true) } icon: {
                        Image(systemName: "xmark.circle.fill").foregroundStyle(palette.danger).accessibilityHidden(true)
                    }
                    .font(CYTypography.bodyCompact).foregroundStyle(palette.textPrimary)
                    .cyErrorShake(trigger: wrongCount)
                    .accessibilityIdentifier("playx.answer.rejected")
                }
                // MP `.gp2__cd` (index.wxml:1374-1377): 线索核对冷却中，N 秒后可再次提交 with a draining bar.
                if answerPhase == .idle, cooldown.active { PlayKitCooldownNotice(clock: cooldown.clock) }
                // r17 #9: the server cooldown (2/5/10 s) and PICK tries also keep the submit disabled; both are server facts.
                TimelineView(.periodic(from: .now, by: 1)) { timeline in
                    let wait = answerWait(at: timeline.date)
                    VStack(alignment: .leading, spacing: CYSpacing.sm) {
                        if wait > 0 {
                            Text("playx.answer.cooldown \(wait)").font(CYTypography.meta).foregroundStyle(palette.textSecondary)
                                .accessibilityIdentifier("playx.answer.cooldown")
                        }
                        // In place: 提交 → 正在提交 → 已完成 in the same capsule (`CYResultButton`); 确认提交？ stays the dialog title.
                        // MP index.wxml:1408: 「N 秒后重试」 while the cooldown runs.
                        let submitTitle: LocalizedStringKey = cooldown.active ? "playkit.cooldown.retryIn \(cooldown.left)" : "playx.submit"
                        CYResultButton(submitTitle, loading: "playx.phase.submitting", done: "playx.completed",
                                       systemImage: "checkmark.circle.fill", phase: answerPhase) {
                            submitAnswer(context: context)
                        }
                        .identifier("playx.answer.review")
                        .disabled(answerSubmitDisabled(wait: wait))
                    }
                }
                .id(Self.answerSubmitRowID)
            }
        }
    }

    @ViewBuilder
    private func nodeHelpAndHintSections(node: PlayNode, context: PlayInteractionContext?) -> some View {
        // A stop without an answer keeps the entry in its own section; an answer stop has it under the answer.
        if helpEnabled || skippedHere, PlayNodeTask.resolve(mode: model.snapshot?.result.mode, node: node) != .answer {
            Section { helpEntry }
        }
        if !helpEnabled, !skippedHere, let extra = model.extras[nodeID], extra.hintLocked == true || extra.puzzleScoring == true {
            legacyHintSection(extra: extra, context: context)
        }
        if !helpEnabled, let hint = model.hint {
            Section("playx.hints") {
                ForEach(Array(hint.hints.enumerated()), id: \.offset) { _, text in
                    Text(verbatim: text)
                }
            }
        }
    }

    @ViewBuilder
    private func nodeSensorAndDeviceSections(node: PlayNode, context: PlayInteractionContext?) -> some View {
        if let preference, node.validationMethod == 6, !PlayPreferenceView.nothingToAsk(preference) {
            NavigationLink("playx.preference.title") { PlayPreferenceView(model: preference) { Task { await model.load() } } }
                .accessibilityIdentifier("playx.preference.open")
        }
        // games lead 12-24: the server refuses every new sensor result, so an open sensor stop starts nothing.
        let sensorMayStart = PlaySensorTaskGate.mayStart(validationMethod: node.validationMethod, done: nodeDone)
        let resolvedTask = PlayNodeTask.resolve(mode: model.snapshot?.result.mode, node: node)
        // A free-exploration (merchant) stop keeps its own store task; only a sensor task closes with one line.
        if !sensorMayStart, resolvedTask == .sensor {
            Text("playx.stop.cannotComplete").accessibilityIdentifier("playx.sensor.cannotComplete")
        }
        if sensorMayStart, let stillness, node.sensorType == "still" {
            NavigationLink("playx.stillness") {
                PlayInteractionBoundContent(context: model.interactionContext) { issuedContext in
                    PlayStillnessStreamView(model: stillness) { prepare(.sensor(type: "still", payload: $0), context: issuedContext) }
                }
            }
        }
        // A stop that is done takes no new recording.
        if sensorMayStart, !nodeDone, node.sensorType == "audio_clip",
           let audioConfig = try? PlayAudioClipConfiguration(raw: model.extras[nodeID]?.sensorConfig ?? .null) {
            NavigationLink("playx.audioClip.title") {
                PlayInteractionBoundContent(context: model.interactionContext) { issuedContext in
                    PlayAudioClipStreamView(
                        configuration: audioConfig,
                        canWrite: model.canWrite,
                        uploadAudio: { bytes, mime in
                            try await model.uploadAudio(bytes, mimeType: mime)
                        },
                        onSubmit: { payload in
                            prepare(.sensor(type: "audio_clip", payload: payload), context: issuedContext)
                        }
                    )
                    // The stop's list is hidden under this page: its confirmation opens here.
                    .modifier(reviewConfirm)
                }
            }
            .accessibilityIdentifier("playx.audioClip.open")
        }
        if let advanced, node.hasAdvancedPrerequisite {
            NavigationLink("playx.advanced") {
                PlayInteractionBoundContent(context: model.interactionContext) { advancedContext in
                    PlayAdvancedView(model: advanced, device: device, mediaScope: mediaScope, makeAudio: makeAudio, approvedArtworkHosts: approvedArtworkHosts, makeSensorProvider: makeSensorProvider, spatialApproval: spatialApproval,
                                      stationQuestion: node.question, stationName: node.playerName, stationPassText: node.passText) { state in
                        try? model.acceptAdvanced(state, context: advancedContext)
                    }
                }
                .playPushedRuntime(pushedRuntime)
            }
        }
        let arrivalReplacesDevice = !scanArrival && arrival?.offer(for: node.id) != nil && (resolvedTask == .arrive || resolvedTask == .merchantScan)
        // Answer and preference already have their own submit path; the device block would only print 暂不支持.
        let deviceTask = scanArrival && resolvedTask == .arrive ? PlayNodeTask.scan : resolvedTask
        let showsDevice = (sensorMayStart || resolvedTask != .sensor) && ![.answer, .preference].contains(deviceTask)
        if showsDevice, let device, !arrivalReplacesDevice { PlayDeviceTaskSection(model: device, task: deviceTask,
            photoFilter: node.sensorType == "filter_shot" ? PlayPhotoFilter(rawValue: model.extras[nodeID]?.sensorConfig["filterStyle"].text ?? "") : nil,
            unsupportedPhotoSubtype: node.validationMethod == 2 && node.sensorType?.isEmpty == false && (node.sensorType != "filter_shot" || PlayPhotoFilter(rawValue: model.extras[nodeID]?.sensorConfig["filterStyle"].text ?? "") == nil), interaction: .init(context: context, current: { model.interactionContext }), onEvidence: { prepare($0, context: $1) },
            onRefresh: { Task { await model.load() } }) }
        else if showsDevice, !arrivalReplacesDevice, resolvedTask != .answer { Text("playx.device.disabled") }
    }
    @ViewBuilder
    private func nodeBriefCard(node: PlayNode) -> some View {
        VStack(alignment: .leading, spacing: CYSpacing.md) {
            HStack(spacing: CYSpacing.sm) {
                if let snapshot = model.snapshot {
                    CYStatusChip(
                        LocalizedStringKey("playx.task." + PlayNodeTask.resolve(mode: snapshot.result.mode, node: node).rawValue),
                        tone: .neutral,
                        systemImage: "flag.fill"
                    )
                }
                CYStatusChip(
                    verbatim: node.arrived == true
                        ? CoreLoopCopy(locale: locale).t("已到达", "Arrived")
                        : (node.needGPS == true || node.needScan == true
                            ? CoreLoopCopy(locale: locale).t("待到达", "Arrival required")
                            : CoreLoopCopy(locale: locale).t("自由打卡", "Open check-in")),
                    tone: .neutral,
                    systemImage: node.arrived == true ? "checkmark.circle.fill" : "location.fill"
                )
            }
            if let result = model.snapshot?.result {
                PlayStationArtwork(image: PlayStationImageResolver.station(for: node, in: result), title: node.playerName ?? "")
                    .accessibilityIdentifier("playx.station.artwork")
            }
            // play-session.js stop sheet / L19LiveStopSheet: 第 N 站 (grey kicker), then the name in the sibling's title3.
            VStack(alignment: .leading, spacing: CYSpacing.xs) {
                if let stopNumber {
                    Text("playx.station.number \(stopNumber)")
                        .cyText(.label)
                        .foregroundStyle(palette.textSecondary)
                }
                PlayNodeTitle(name: node.playerName)
                    .cyText(.sectionTitle)
                    .foregroundStyle(palette.textPrimary)
            }
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(.isHeader)
            .accessibilityIdentifier("playx.station.header")
            if model.snapshot?.isStoryLocked(node) == true {
                CYStatusChip("playFree.story.locked", tone: .neutral, systemImage: "lock.fill")
                    .accessibilityLabel(Text("playFree.story.locked.a11y"))
            } else if let body = node.playerLead {
                Text(verbatim: body)
                    .cyText(.body)
                    .foregroundStyle(palette.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if let instructions = node.playerRuleInstructions {
                Text(verbatim: instructions)
                    .font(CYTypography.bodyCompact)
                    .foregroundStyle(palette.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if let question = node.question {
                Text(verbatim: question)
                    .cyText(.cardTitle)
                    .foregroundStyle(palette.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if model.hasCurrentMediaSnapshot, model.snapshot?.isLocked(node) == false, let image = node.questionImage, !image.isEmpty {
                PlayKitArtwork(source: image, approvedHosts: approvedArtworkHosts)
                    .clipShape(RoundedRectangle(cornerRadius: CYRadius.md, style: .continuous))
                    .accessibilityIdentifier("playx.question.image")
            }
            // MP index.wxml:1396: 现场被围挡/找不到？查看实景参考图继续 (remote fallback image, else the question image).
            if model.hasCurrentMediaSnapshot, model.snapshot?.isLocked(node) == false,
               let reference = [model.extras[node.id]?.remoteFallbackImage, node.questionImage].compactMap({ $0 }).first(where: { !$0.isEmpty }) {
                PlayKitReferenceButton(source: reference, approvedHosts: approvedArtworkHosts, nodeID: node.id,
                                       title: "playkit.reference.remoteFallback")
                    .accessibilityLabel(Text("playkit.reference.remoteFallbackA11y"))
            }
            if let perk = node.perk {
                if perk.included == true { Text("playx.perk.included").cyText(.bodyCompact) }
                if let spend = perk.extraSpendText, !spend.isEmpty { Text(verbatim: spend).cyText(.bodyCompact) }
                if perk.reserveRequired == true { Text("playx.perk.reserve").cyText(.bodyCompact) }
            }
            if let mode = PlayCompletionModePresentation(raw: node.completionMode) {
                Text(LocalizedStringKey(mode.titleKey)).cyText(.bodyCompact).accessibilityIdentifier("playx.completion.mode")
            }
            // Without the kit runtime nothing could be recorded: no 不拍照，继续 that sends nothing.
            if model.extras[node.id]?.photoCheckMode == "RECORD", let advanced {
                PlayContinueWithoutPhoto(advanced: advanced)
            }
            if node.validationMethod == 2, let requirement = node.photoRequirement, !requirement.isEmpty {
                Text(verbatim: requirement)
                    .cyText(.cardTitle)
                    .foregroundStyle(palette.textPrimary)
                    .accessibilityIdentifier("playx.photo.requirement")
            }
            if node.validationMethod == 4 {
                Text("playx.scan.prompt")
                    .cyText(.cardTitle)
                    .foregroundStyle(palette.textPrimary)
                    .accessibilityIdentifier("playx.scan.prompt")
            }
            if model.snapshot?.result.mode != 2 {
                // MP 地点卡 `.sheet-dist` (play-stage-pops.js sheetFacts): 距离 · 分钟步行 · 开放, each only when known.
                let here = PlayHUDReading.gcj02(SessionBackgroundLocationTracker.shared.freshFix(maxAge: 30))
                let meters: Double? = here.flatMap { here in
                    guard let lat = node.latitude, let lng = node.longitude else { return nil }
                    return PlayHUDGeometry.distanceMeters(fromLatitude: here.latitude, longitude: here.longitude, toLatitude: lat, longitude: lng)
                }
                let facts = PlayPlaceFacts.make(node: node, distanceMeters: meters, locale: locale)
                if !facts.isEmpty { PlayPlaceFactsRow(facts: facts) }
            }
            if let address = node.address, !address.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                Label {
                    Text(verbatim: address).fixedSize(horizontal: false, vertical: true)
                } icon: {
                    Image(systemName: "mappin.and.ellipse").foregroundStyle(palette.actionPrimaryBg).accessibilityHidden(true)
                }
                .font(CYTypography.meta)
                .foregroundStyle(palette.textSecondary)
            }
        }
        // play-session.js: the brief sits on the sheet, not in a card (the list draws every row at 16 pt sides).
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    @ViewBuilder
    private func nodeBriefSection(node: PlayNode, context: PlayInteractionContext?) -> some View {
        Section {
            nodeBriefCard(node: node)
            PlatformChapterAudioHost(selection: PlatformChapterAudioSelection.resolve(snapshot: model.snapshot, nodeID: nodeID, extras: model.extras, currentRead: model.hasCurrentMediaSnapshot), scope: mediaScope, makeModel: makeAudio)
            if model.hasCurrentMediaSnapshot, model.snapshot?.isLocked(node) == false {
                // The stop's own sound plays here whenever the chapter host cannot (no chapter, or no playback driver).
                if makeAudio == nil || PlatformChapterAudioSelection.resolve(snapshot: model.snapshot, nodeID: nodeID, extras: model.extras, currentRead: true) == nil,
                   let audio = model.extras[nodeID]?.audioURL?.trimmingCharacters(in: .whitespacesAndNewlines), !audio.isEmpty {
                    NodeNarrationAVPlayer(rawURL: audio)
                }
                if let audio = node.questionAudio, !audio.isEmpty { NodeNarrationAVPlayer(rawURL: audio) }
                // A stop without a place draws no map button: every choice would end in 此地点暂无可用坐标.
                let place = PlatformMapDestination(name: node.playerName ?? "#\(node.id)", address: node.address, latitude: node.latitude, longitude: node.longitude)
                if place.hasCoordinates {
                    PlatformExternalMapHost(destination: place, scope: mediaScope, makeModel: makeExternalMaps)
                }
            }
            if let snapshot = model.snapshot {
                // QA-095: state text only. The stop's one submit button is 提交 in the answer section; the result
                // card above carries refresh. Its callbacks are never shown here, so they do nothing.
                let state = PlayTaskStatusCardMapper.state(
                    node: node,
                    snapshot: snapshot,
                    model: model,
                    locale: locale,
                    ctaTitle: appLocalized("playx.review", locale: locale),
                    onOpen: {},
                    onRefresh: {}
                )
                // Games lead 12-24: only a state the header does not carry, and never the stop's name again.
                if PlayStationStatusCardGate.shows(state) {
                    CYTaskStatusCard(title: appLocalized("playx.player.stationTask", locale: locale), state: state, showsActions: false)
                }
                PlayTaskStatusBadge(node: node, snapshot: snapshot)
            }
        }
    }

    /// kits.js `hintRow`: 要个提示 as a quiet grey link (13 pt), or the skipped line once the stop was skipped.
    @ViewBuilder
    private var helpEntry: some View {
        if skippedHere {
            Label("playHelp.skipped", systemImage: "forward.end").foregroundStyle(CYColor.textSecondary)
                .accessibilityIdentifier("playHelp.skipped")
        } else {
            // r17 #10: hintReadyAfter only pulses the entry; nothing opens the panel by itself.
            Button("playx.hints.ask") { help?.clearPulse(); showHelpPanel = true }
                .cyText(.meta)
                .foregroundStyle(palette.textSecondary)
                .frame(minHeight: CYSpacing.minTouchTarget, alignment: .leading)
                .contentShape(Rectangle())
                .disabled(!model.hasCurrentMediaSnapshot)
                .modifier(HintReadyPulse(active: help?.pulse == true && !helpReduceMotion))
                .accessibilityValue(help?.pulse == true ? Text("playHelp.ready") : Text(verbatim: ""))
                .accessibilityIdentifier("playHelp.open")
                .task(id: help?.projection.ready) {
                    guard let wait = help?.projection.ready?.secondsUntilIdleReady else { return }
                    try? await Task.sleep(for: .seconds(wait))
                    if !Task.isCancelled { help?.noteIdleReached() }
                }
        }
    }

    @ViewBuilder
    private func legacyHintSection(extra: PlayNodeExtras, context: PlayInteractionContext?) -> some View {
        let nextLevel = min(2, (extra.puzzleHintLevel ?? 0) + 1)
        Section("playx.hints") {
            if let cost = extra.hintCost { LabeledContent("playx.hints.cost") { Text(verbatim: String(cost)) } }
            ForEach(Array(extra.usedHints.enumerated()), id: \.offset) { _, text in Text(verbatim: text).font(CYTypography.meta).foregroundStyle(.secondary) }
            if let cap = extra.puzzleScoreCap {
                Text("playx.hints.capLine \(cap)").font(CYTypography.meta).foregroundStyle(.secondary).frame(maxWidth: .infinity)
                    .accessibilityIdentifier("playx.hints.cap")
            }
            Button {
                hintContext = context
                hintLevel = extra.puzzleScoring == true ? nextLevel : nil
                showHint = true
            } label: {
                // MP index.js:7154-7156 `hintLabel`: n/2 (puzzle), N积分 (locked), else used/count.
                if extra.puzzleScoring == true { Text("playx.hints.requestLevel \(nextLevel)") }
                else if extra.hintLocked == true { Text("playx.hints.requestCost \(extra.hintCost ?? 0)") }
                else {
                    let authored = (extra.hint1 == nil ? 0 : 1) + (extra.hint2 == nil ? 0 : 1)
                    let count = (extra.hintCount ?? 0) > 0 ? (extra.hintCount ?? 0) : max(1, authored)
                    Text("playx.hints.requestCount \(max(1, extra.usedHints.count)) \(count)")
                }
            }
            .frame(minHeight: CYSpacing.minTouchTarget)
            .disabled(!model.canWrite || (extra.puzzleScoring != true && extra.hintCost == nil))
            .accessibilityIdentifier("playx.hints.request")
            // K40 J-09b: the legacy ladder's 揭晓答案. The server help ladder (ANSWER → help/use) replaces this
            // section when it is on. Same confirm pattern as the hint request; the server scores the reveal.
            // MP index.wxml:1395; index.js:7153, 7627: 实在解不出，揭示答案 once every hint is used, or after two
            // server-judged wrong answers.
            if extra.puzzleScoring == true,
               ((extra.hintCount ?? 0) > 0 && extra.usedHints.count >= (extra.hintCount ?? 0)) || wrongCount >= 2 {
                Button {
                    hintContext = context
                    showReveal = true
                } label: {
                    Text("playx.hints.revealGiveUp")
                }
                .frame(minHeight: CYSpacing.minTouchTarget)
                .disabled(!model.canWrite)
                .accessibilityIdentifier("playx.hints.reveal")
            }
        }
    }

    /// One read when an unfinished stop opens. A failed read keeps the legacy hint entries.
    private func loadHelp(node: PlayNode) async {
        let done = model.snapshot?.isDone(node) == true
        guard !done, model.snapshot?.isLocked(node) == false, let client = model.helpClient(nodeID: node.id) else {
            if help?.identity.nodeID != node.id || done { help = nil; showHelpPanel = false }
            return
        }
        if teamPool?.nodeID != Int64(node.id) {
            teamPool = makeTeamPool?(node.id)
            teamPool?.onPoolUpdated = { updated in
                if updated.solvedNodeIds?.contains(Int64(node.id)) == true {
                    Task { await model.load() }
                }
            }
        }
        if let help, help.identity == client.identity, help.loaded { await teamPool?.load(); return }
        let next = PlayHelpLadderModel(client: client, store: PlayHelpDefaultsRequestStore.shared)
        help = next
        await next.load()
        await teamPool?.load()
    }
    private var stopTitle: Text {
        if let title = node?.gameTitle?.trimmingCharacters(in: .whitespacesAndNewlines), !title.isEmpty { return Text(verbatim: title) }
        return Text("playx.player.stationTask")
    }
    private var outcomeState: PlayTaskOutcomePresentation.State {
        PlayTaskOutcomePresentation(snapshot: model.snapshot, nodeID: nodeID, phase: model.phase.rawValue,
                                    isCurrentRead: model.hasCurrentMediaSnapshot, unresolved: model.unresolved).state
    }
    /// QA-095: see `PlayTaskOutcomePresentation.showsCard`.
    /// QA-450: the server judged this stop's last answer wrong. That is part of the play, not a fault: the reason stands
    /// beside 提交, without the result card or the recovery row.
    private var wrongAnswer: PlayCommandRefusal? {
        guard let node, !nodeDone, !model.unresolved,
              PlayNodeTask.resolve(mode: model.snapshot?.result.mode, node: node) == .answer,
              case .failed(let failedID, let refusal)? = model.submitRecovery, failedID == nodeID, refusal.answerWrong else { return nil }
        return refusal
    }
    /// The line beside 提交. A Chinese page shows the server's reason as sent. Any other page shows our own line for the
    /// server's Chinese sentence; a text the author wrote for a wrong answer stays as written.
    private func rejectionReason(_ message: String?, refusal: PlayCommandRefusal?) -> String {
        let wrong = appLocalized("playx.answer.wrongDefault", locale: locale)
        guard let message else { return wrong }
        if LocaleDisplay.isChinese(locale) { return message }
        if refusal?.answerWrong == true { return message == "答案不正确" ? wrong : message }
        guard message.range(of: "\\p{Han}", options: .regularExpression) != nil else { return message }
        return BackendErrorCatalog.sentence(code: refusal?.errorCode, message: message, language: .en)
    }
    /// QA-482: the stop is reached, so the server can offer its check. An ordinary run never sends `arrived`; there the
    /// arrival after a solved compass game answers `CHECK_REQUIRED` instead, and the check is asked for at once.
    private var reachedForCheck: Bool {
        if node?.arrived == true { return true }
        guard let failure = model.arrivalFailure else { return false }
        return failure.nodeID == nodeID && failure.checkRequired
    }

    /// QA-454: a refused arrival has its own section with the reason and the next step, so nothing repeats it.
    private var arrivalToldHere: Bool {
        guard !nodeDone, !model.unresolved, let failure = model.arrivalFailure else { return false }
        return failure.nodeID == nodeID && failure.reason != nil
    }
    private var showsOutcomeCard: Bool {
        let recovery = model.submitRecovery.map { $0.nodeID == nodeID } ?? false
        // An unsynced run keeps the card, whose refresh replaces the status card's 立即同步 here.
        let unsynced = model.remoteRunSaveFailed || model.routeNotice == .unsynced
        if wrongAnswer != nil || arrivalToldHere, !unsynced, outcomeState != .submitting { return false }
        return PlayTaskOutcomePresentation.showsCard(state: outcomeState, unresolved: model.unresolved,
                                                     hasIssue: model.issue != nil || unsynced, hasRecovery: recovery,
                                                     recordedDone: nodeDone, hasNode: node != nil)
    }
    /// Seconds left on the server's answer cooldown for this stop.
    private func answerWait(at date: Date) -> Int {
        guard let until = model.answerCooldowns[nodeID] else { return 0 }
        return max(0, Int(ceil(until.timeIntervalSince(date))))
    }
    /// The answer's 提交 is disabled: cooldown, tries used up, no write, a blocker, or an empty answer.
    private func answerSubmitDisabled(wait: Int) -> Bool {
        guard answerPhase == .idle else { return false }
        if cooldown.active || wait > 0 { return true }
        if model.answerCost(nodeID: nodeID)?.triesExhausted == true { return true }
        if !model.canWrite { return true }
        if let blocker = model.reviewRefusal(nodeID: nodeID), blocker != .busy { return true }
        return answer.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }
    /// 提交: the one way an answer goes to the confirmation (`prepare`), never straight to the server.
    private func submitAnswer(context: PlayInteractionContext?) {
        rejectionText = nil
        prepare(.answer(answer), context: context)
    }
    /// QA-381: return on the keyboard does what 提交 does, only while 提交 itself is enabled.
    private func submitFromKeyboard(context: PlayInteractionContext?) {
        guard answerPhase == .idle, !answerSubmitDisabled(wait: answerWait(at: Date())) else { return }
        submitAnswer(context: context)
    }
    private func stateRow(_ key: String, done: Bool) -> some View { Label(LocalizedStringKey(key), systemImage: done ? "checkmark.circle.fill" : "circle") }
    private func prepare(_ evidence: PlayCompletionEvidence, context: PlayInteractionContext?) {
        do { review = try model.review(nodeID: nodeID, evidence: evidence, context: context); showReview = true; refusal = nil }
        catch {
            // F-05: a refused review always shows its reason (inline and as a toast); nothing was sent.
            let reason = model.reviewRefusal(nodeID: nodeID, evidence: evidence) ?? PlayReviewRefusal(error: error)
            refusal = reason
            nodeToastMessage = PlayReviewRefusalRow.text(reason, locale: locale)
        }
    }
}

/// The question whether a stop wants a check (QA-482), kept apart from the page's task. That task starts again whenever
/// the route version changes, and the coordinator counts a question as asked when it starts: a cancelled request left the
/// stop without its check until the page was opened again. Here a question in flight is waited for, not asked again;
/// only the arrival replaces it, because the server offers no check before.
@MainActor final class PlayCheckAsk {
    private struct Running { let id: UUID; let owner: ObjectIdentifier; let arrived: Bool; let request: Task<Void, Never> }
    private var running: Running?

    func ask(for check: AnyObject?, arrived: Bool, _ probe: @escaping @MainActor () async -> Void) async {
        guard let check else { return }
        let owner = ObjectIdentifier(check)
        while let current = running, current.owner == owner, current.arrived || !arrived {
            await current.request.value
            if running?.id == current.id { running = nil }
        }
        // Only the newest page task asks; an answered question is not repeated by the coordinator.
        guard !Task.isCancelled else { return }
        running?.request.cancel()
        let next = Running(id: UUID(), owner: owner, arrived: arrived, request: Task { await probe() })
        running = next
        await next.request.value
        if running?.id == next.id { running = nil }
    }
}

/// What the stop page says when a confirmed submission never left the phone. Nil: it went out, or the page says why already.
enum PlayUnsentLine {
    static func text(_ unsent: PlayExperienceError?, locale: Locale) -> String? {
        switch unsent {
        case nil, .unauthorized?, .rejected?: return nil
        case .unknownResult?, .malformed?: return appLocalized("playkit.error.network", locale: locale)
        // The only input checked this late is the position (`PlayExperienceCoordinator.submit`).
        case .invalidAction?:
            return String(localized: LocalizedStringResource("location.unusable", table: "PlayRecovery", locale: locale))
        default: return appLocalized("orientScore.notice.notSent", locale: locale)
        }
    }
}

/// 不拍照，继续 on the stop page: the same record the photo page sends. It reads the game's own state, so it shows 没拍照，已继续
/// only after the server recorded it, and an open request is checked and then repeated with its own key.
@MainActor struct PlayContinueWithoutPhoto: View {
    enum Step: Equatable { case hidden, offer, sending, check, retry, refused, done }
    let advanced: PlayAdvancedCoordinator
    @State private var asked = false

    /// `own`: the open request is this one. `asked`: this page sent it.
    static func step(phase: String, canInteract: Bool, own: Bool, asked: Bool, recorded: Bool) -> Step {
        if recorded { return .done }
        if own {
            switch phase {
            case "unknown": return .check
            case "retryable": return .retry
            case "submitting", "loading": return .sending
            default: return .hidden // Signed out or the run changed: the page above says so.
            }
        }
        if canInteract { return .offer }
        guard asked else { return .hidden }
        return phase == "submitting" || phase == "loading" ? .sending : phase == "rejected" ? .refused : .hidden
    }

    private var step: Step {
        Self.step(phase: advanced.phase, canInteract: advanced.canInteract,
                  own: advanced.pending?.action == PlayKitInputContract.recordAction, asked: asked,
                  recorded: advanced.state?.playKit["photoCheck"]["passed"].bool == true)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: CYSpacing.xs) {
            switch step {
            case .hidden: EmptyView()
            case .offer, .sending:
                button("playkit.photo.continueWithout", identifier: "playkit.photo.continueWithout") {
                    guard case .success(let submission) = PlayPhotoRecordSubmission.validate(mode: "RECORD", imageURL: nil, textConfirmed: true, submitPhotoCheck: false) else { return }
                    asked = true
                    Task { await PlayKitInputContract.postRecord(submission, through: advanced) }
                }
                .disabled(step == .sending)
                if step == .sending { ProgressView().accessibilityLabel(Text("playx.phase.submitting")) }
            case .check:
                Text("playkit.pendingBoundary").cyText(.bodyCompact)
                button("playkit.reconcile", identifier: "playkit.photo.continueWithout.check") { Task { await advanced.recover() } }
            case .retry:
                Text("playkit.pendingBoundary").cyText(.bodyCompact)
                button("playkit.retryExact", identifier: "playkit.photo.continueWithout.retry") { Task { await advanced.retryExact() } }
            case .refused:
                if let issue = advanced.issue { PlayExperienceIssueView(issue: issue) }
                button("playx.refresh", identifier: "playkit.photo.continueWithout.refresh") { Task { await advanced.refreshAuthoritative() } }
            case .done:
                let without = advanced.state?.playKit["photoCheck"]["textConfirmed"].bool == true
                Label(LocalizedStringKey(without ? "playkit.photo.verdict.textConfirmed" : "playkit.photo.verdict.recorded"), systemImage: "checkmark.circle").cyText(.body)
                    .accessibilityIdentifier("playkit.photo.continueWithout.done")
            }
        }
    }

    /// Its own button style: with the automatic one a tap anywhere on the list row pressed it.
    private func button(_ title: LocalizedStringKey, identifier: String, action: @escaping () -> Void) -> some View {
        Button(title, action: action)
            .buttonStyle(.cy(.secondary))
            .accessibilityIdentifier(identifier)
    }
}

/// U04-03: the server's compatibility verdict before play. Unconfirmed (old/undeclared client) shows
/// nothing; a damaged declaration is "not confirmed", never "supported"; missing keys are listed as sent.
struct PlayCompatibilitySection: View {
    let compatibility: PlayContentCompatibility
    var body: some View {
        switch compatibility.verdict {
        case .supported: EmptyView()
        case .unconfirmed(let source):
            if source == "MALFORMED" || source == "DECLARED_MALFORMED" {
                Section {
                    Label { Text("playCompat.unconfirmed", tableName: "PlayFullStory") } icon: { Image(systemName: "questionmark.circle") }
                        .font(CYTypography.caption).foregroundStyle(CYColor.textSecondary)
                        .accessibilityIdentifier("playCompat.unconfirmed")
                }
            }
        case .unsupported(let missing):
            Section {
                VStack(alignment: .leading, spacing: 8) {
                    Label { Text("playCompat.unsupported.title", tableName: "PlayFullStory").cyText(.cardTitle) }
                        icon: { Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(CYColor.warningText) }
                    Text("playCompat.unsupported.body", tableName: "PlayFullStory").cyText(.body)
                        .foregroundStyle(CYColor.textSecondary).fixedSize(horizontal: false, vertical: true)
                    if !missing.isEmpty {
                        DisclosureGroup {
                            ForEach(missing, id: \.key) { row in
                                Text(verbatim: row.key + " ≥ v" + String(row.minVersion)).font(CYTypography.meta).monospaced()
                                    .foregroundStyle(CYColor.textSecondary)
                            }
                        } label: { Text("playCompat.unsupported.details", tableName: "PlayFullStory").font(CYTypography.caption) }
                        .accessibilityIdentifier("playCompat.missing")
                    }
                }.accessibilityIdentifier("playCompat.unsupported")
            }
        }
    }
}

/// F-05: the reason a stop's submit was refused or is unavailable, beside the submit button.
struct PlayReviewRefusalRow: View {
    let refusal: PlayReviewRefusal
    var identifier = "playx.answer.refusal"
    var body: some View {
        Label {
            Text(LocalizedStringKey(refusal.messageKey), tableName: PlayReviewRefusal.table)
                .fixedSize(horizontal: false, vertical: true)
        } icon: {
            Image(systemName: refusal == .completed ? "checkmark.circle.fill" : "exclamationmark.circle")
        }
        .font(CYTypography.bodyCompact)
        .foregroundStyle(refusal == .completed ? CYColor.successText : CYColor.warningText)
        .accessibilityIdentifier(identifier)
    }
    static func text(_ refusal: PlayReviewRefusal, locale: Locale) -> String {
        String(localized: LocalizedStringResource(String.LocalizationValue(stringLiteral: refusal.messageKey),
                                                  table: PlayReviewRefusal.table, locale: locale))
    }
}
/// The run on screen is an earlier read: why, and a way to read it again. Nothing on it can be sent meanwhile.
@MainActor struct PlayKeptReadNotice: View {
    let model: PlayExperienceCoordinator
    var body: some View {
        if model.lastGoodReadOffline {
            OfflineCapsule(onRetry: reload)
        } else {
            HStack(spacing: CYSpacing.md) {
                Text("roamRetained.readOnly").cyText(.meta).foregroundStyle(CYColor.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                Button("action.retry", action: reload)
                    .cyText(.meta, weight: .semibold).foregroundStyle(CYColor.textPrimary)
                    .frame(minWidth: CYSpacing.minTouchTarget, minHeight: CYSpacing.minTouchTarget)
                    .contentShape(Rectangle())
            }
            .padding(.horizontal, CYSpacing.md)
            .background(CYColor.bgElevated, in: RoundedRectangle(cornerRadius: CYRadius.md, style: .continuous))
        }
    }
    private func reload() { if model.phase != .submitting { Task { await model.load() } } }
}
struct PlayExperienceIssueView: View {
    let issue: PlayExperienceError
    @Environment(\.rootSignIn) private var rootSignIn
    @Environment(\.locale) private var locale
    /// The server writes its reasons in Chinese. A Chinese page shows them; any other page shows our own line for a reason
    /// we know, and nil (the general line) for the rest.
    static func reason(_ message: String?, locale: Locale) -> String? {
        guard let safe = PlayerSafeMessage.display(message) else { return nil }
        if LocaleDisplay.isChinese(locale) { return safe }
        let own = BackendErrorCatalog.sentence(code: nil, message: safe, language: .en)
        return own == BackendErrorCatalog.generic.en ? nil : own
    }
    static func showsReference(_ issue: PlayExperienceError) -> Bool {
        switch issue {
        case .unknownResult, .malformed, .rejected: return true
        default: return false
        }
    }
    var body: some View {
        VStack(alignment: .leading) {
            if case .rejected(let code, let message) = issue {
                Label("playx.rejected", systemImage: "exclamationmark.circle").cyText(.cardTitle)
                // r17 L23 / c7-P2-2: raw server text only when it is a player-facing sentence.
                if let safe = Self.reason(message, locale: locale) {
                    Text(verbatim: safe).fixedSize(horizontal: false, vertical: true)
                } else { Text("playx.error").fixedSize(horizontal: false, vertical: true) }
            } else if issue == .unauthorized {
                // k60-states F19: an expired session is not a refresh problem; it needs the 登录 action, not a dead end.
                Text("playx.signInRequired").fixedSize(horizontal: false, vertical: true)
                if rootSignIn.isAvailable {
                    Button("mp.common.signIn") { rootSignIn() }
                        .buttonStyle(.cy(.primary))
                        .accessibilityIdentifier("playx.issue.signIn")
                }
            } else { Text(LocalizedStringKey(issue == .disabled ? "playx.disabled" : issue == .staleSession ? "playx.session.changed" : issue == .unsupported ? "playx.unsupported" : "playx.error")) }
            // OWN-OPT-072: unknown result or server error carries the server request reference for support.
            if Self.showsReference(issue), let row = RequestReferenceRow(pathFragment: "/api/play/") { row }
        }.foregroundStyle(.secondary).accessibilityIdentifier("playx.issue")
    }
}
@MainActor struct PlayRewardSection: View {
    let reward: PlayWireValue
    var collectionDestination: ((PlayRewardBadgeTarget) -> AnyView)? = nil
    /// MP 勋章颁发 `medal.coupon`: the finished city stop also carries a coupon (`node.couponId`).
    var stopHasCoupon = false
    @Environment(\.locale) private var locale
    var body: some View {
        Section("playx.reward") {
            // Mini-program finish-medals: the earned medals stack first, the ledger rows follow.
            let medals = Self.medals(in: reward, locale: locale)
            if !medals.isEmpty {
                CYMedalDeck(items: medals).padding(.vertical, CYSpacing.sm)
                    .listRowBackground(Color.clear)
            }
            if let xp = reward["xp"].tolerantInteger ?? reward["score"].tolerantInteger { LabeledContent("playx.reward.xp") { Text(verbatim: String(xp)) } }
            if let score = reward["puzzleScore"].tolerantInteger { LabeledContent("playx.reward.puzzle") { Text(verbatim: String(score)) } }
            if let mode = PlayCompletionModePresentation(raw: reward["completionMode"].text) {
                LabeledContent("play.completionMode") { Text(LocalizedStringKey(mode.titleKey)) }
            }
            if let drop = PlayRewardDrop.fromReward(reward) {
                LabeledContent {
                    Text(verbatim: drop.detailText(locale: locale))
                } label: {
                    CYStatusChip(
                        verbatim: CoreLoopCopy(locale: locale).t("随机掉落", "Bonus Drop"),
                        systemImage: "sparkles"
                    )
                }
                .accessibilityIdentifier("playx.reward.drop")
            }
            if let dispatched = PlayRandomDispatchedTask.fromResponse(reward) {
                LabeledContent {
                    Text(verbatim: dispatched.displayName)
                } label: {
                    CYStatusChip(
                        verbatim: CoreLoopCopy(locale: locale).t("今日盲盒任务", "Mystery Task"),
                        systemImage: "shippingbox.fill"
                    )
                }
                .accessibilityIdentifier("playx.reward.dispatchedTask")
            }
            if let medal = reward["medalName"].text { Text(verbatim: medal) }
            if reward["medalName"].text != nil, stopHasCoupon {
                // MP woo__coupon (勋章颁发): 同时到账一张券 · 到店出示核销.
                Label("playx.reward.couponWithMedal", systemImage: "ticket").accessibilityIdentifier("playx.reward.coupon")
            }
            // MP index.js:8010-8011 (g20): the completing station goes straight to the finish card, which carries the medals.
            if reward["completed"].bool != true {
                PlayRewardBadgeRows(targets: PlayRewardBadgeTarget.targets(in: reward), destination: collectionDestination)
                    .id(PlayRewardBadgeTarget.targets(in: reward))
            }
        }.accessibilityIdentifier("playx.reward")
    }
    /// Medals carried by the reward receipt: the topic medal name plus each new badge. Nothing is invented.
    static func medals(in reward: PlayWireValue, locale: Locale) -> [CYMedalItem] {
        var items: [CYMedalItem] = []
        if let medal = reward["medalName"].text, !medal.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            // MP finish-medals.js:39: the topic finish medal reads 「通关 · 主题徽章」.
            items.append(.init(id: "topic-medal", name: medal, subtitle: appLocalized("finishMedals.sub.theme", locale: locale),
                               imageURL: reward["medalImg"].text ?? reward["medalImage"].text, systemImage: "rosette", mpDefault: .trophy))
        }
        for target in PlayRewardBadgeTarget.targets(in: reward) {
            // MP finish-medals.js:44: a medal the theme itself configured reads 「主题勋章」.
            items.append(.init(id: "badge-" + target.code, name: target.name ?? appLocalized("medalDeck.unnamed", locale: locale),
                               subtitle: appLocalized("finishMedals.sub.themeMedal", locale: locale), systemImage: "seal.fill", mpDefault: .glassBadge))
        }
        return items
    }
}
/// cloud-1205 reward-moments: a badge awarded by this run's own reward receipt (`newBadges`) goes to the app celebration
/// queue the moment the receipt arrives, and the finish screen asks for one badge re-read (rule badges the server grants
/// on completion). Presentation only. `onChange` never fires for a receipt that was already there on open, and the queue
/// dedupes by badge code, so a later read cannot replay a cover.
private struct PlayRewardMoments: ViewModifier {
    let reward: PlayWireValue?
    let finished: Bool
    @Environment(\.cyCelebrationCenter) private var celebrations
    @Environment(\.rewardBadgeCheck) private var rewardBadgeCheck

    func body(content: Content) -> some View {
        content
            .onChange(of: reward) { _, reward in
                guard let reward, let celebrations else { return }
                for target in PlayRewardBadgeTarget.targets(in: reward) {
                    celebrations.enqueue(.badge(CYBadgePayload(id: target.code, name: target.name ?? target.code)))
                }
            }
            .onChange(of: finished) { old, new in
                if !old, new { rewardBadgeCheck?.run() }
            }
    }
}
@MainActor private struct PlayLeadSection: View {
    @Bindable var model: PlayExperienceCoordinator
    @State private var text = ""
    @State private var action: PlayLeadAction?
    @State private var review = false
    @State private var actionContext: PlayInteractionContext?
    @Environment(\.playerGapService) private var gapService
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    var body: some View {
        let context = model.interactionContext
        Section("playx.lead.title") {
            Button("playx.lead.load") { Task { await model.loadLead(context: context) } }.accessibilityIdentifier("playx.lead.load")
            if let lead = model.lead {
                if !lead.exists { Text("playx.lead.notStarted") }
                if let broadcast = lead.broadcast { Text(verbatim: broadcast) }
                if let chapter = lead.chapterName { Text(verbatim: chapter) }
                // mp-journey r3 (MP pages/play/index.wxml P1 集合屏, `lead.status == 1`): 队伍集合中, the arrived count as
                // the one number (P1), 已到集合点, then 已签到 for me and 等队长开始行程… for members.
                // mp-journey-b r3: hidden for a free-entry team (MP `!lead.freeEntry`, P-13); the count is over the
                // whole team (`lead.total`, members are capped at eight); member avatars under 已到集合点.
                let gathering = lead.isGathering
                if gathering { PlayLeadGatherBlock(lead: lead) }
                if !gathering, let arrived = lead.arrived, !lead.members.isEmpty {
                    LabeledContent("playx.lead.arrived") {
                        Text(verbatim: "\(arrived) / \(lead.members.count)")
                            .cyNumericRoll(Double(arrived))
                            .accessibilityLabel(Text("a11y.value.ofTotal \(Int(arrived)) \(Int(lead.members.count))"))
                    }
                }
                ForEach(lead.members) { member in
                    Label { if let name = member.name, !name.isEmpty { Text(verbatim: name) } else { Text("playx.player.unnamed") } }
                        icon: { Image(systemName: member.arrived ? "checkmark.circle.fill" : "circle").foregroundStyle(member.arrived ? CYColor.successText : CYColor.textTertiary) }
                }
                if gapService != nil, case .activity(let activityID) = model.scope, lead.exists, !lead.isLeader {
                    // leadArrive (one approved GCJ-02 fix) and the member broadcast; leader tools stay hidden.
                    LeadMemberActionsSection(activityID: activityID, meArrived: lead.meArrived,
                                             reload: { Task { await model.loadLead(context: context) } })
                } else if gapService != nil, case .activity(let activityID) = model.scope, lead.exists, !lead.meArrived {
                    // k60-contracts hand-off: the leader's check-in also sends one GCJ-02 fix (MP pages/play/index.js:5722).
                    LeadMemberActionsSection(activityID: activityID, meArrived: false, showsBroadcast: false,
                                             reload: { Task { await model.loadLead(context: context) } })
                } else if lead.exists && !lead.meArrived { actionButton(context: context, .arrive) }
                if lead.isLeader {
                    if lead.exists, case .activity(let activityID) = model.scope {
                        LeadMemberTicketScanButton(activityID: activityID)
                        // PLAY-8: MP 展示整团码 (`leadShowGroupCode` → scene qr-group-code for this activity). The club
                        // group-code page issues and shows it; its own access check covers a leader without club rights.
                        NavigationLink {
                            PlayLeadGroupCodePage(activityID: activityID)
                        } label: {
                            Label("playTools.lead.showGroupCode", systemImage: "qrcode")
                        }
                        .accessibilityIdentifier("playx.lead.showGroupCode")
                    }
                    TextField("playx.lead.text", text: $text, axis: .vertical).accessibilityIdentifier("playx.lead.text")
                    // MP index.wxml:1103: the leader's 开始行程 is offered before a lead exists and while the team gathers.
                    if !lead.exists || gathering { actionButton(context: context, .start) }
                    if lead.exists {
                        actionButton(context: context, .broadcast)
                        PlayLeadChapterTools(model: model, lead: lead, context: context)
                        actionButton(context: context, .settle)
                    }
                }
                if model.leaderOutcomeUnknown { Text("playx.lead.unknown") }
                if model.leadReadFailed { PlayRuntimePhaseText(phase: "failed") }
            }
            if case .activity(let activityID) = model.scope {
                TeamTrailSection(activityID: activityID, done: { [model] in
                    guard let snapshot = model.snapshot else { return 0 }
                    return snapshot.visibleNodes.filter { snapshot.isDone($0) }.count
                })
            }
        }
        .modifier(PlaySystemConfirm(
            isPresented: review,
            title: appLocalized("playx.review", locale: .current),
            message: appLocalized(String.LocalizationValue(stringLiteral: action == .settle ? "playx.lead.settle.consequence" : "playx.lead.review"), locale: .current),
            cancelTitle: appLocalized("playx.cancel", locale: .current),
            confirmTitle: appLocalized("playx.submit", locale: .current),
            onCancel: { review = false; actionContext = nil },
            onConfirm: {
                review = false
                if let action {
                    let context = actionContext, message = action == .broadcast ? text : nil
                    actionContext = nil
                    Task { await model.performLead(action, text: message, context: context) }
                }
            }
        ))
    }
    private func actionButton(context: PlayInteractionContext?, _ value: PlayLeadAction) -> some View {
        Button(LocalizedStringKey("playx.lead." + value.rawValue)) { action = value; actionContext = context; review = true }
            .disabled(!model.canWrite || model.leaderOutcomeUnknown || (value == .unlockChapter && model.lead?.allArrived != true) || (value == .broadcast && text.isEmpty))
            .accessibilityIdentifier("playx.lead." + value.rawValue)
    }
}

/// 展示整团码 from the lead section and the lead tools: the native `club-group-code` page for this session. The server
/// checks the role. Without the page router (tests, fixtures) the reviewed page stays.
@MainActor private struct PlayLeadGroupCodePage: View {
    let activityID: Int
    var body: some View {
        CheinRoutedPage(id: "club-group-code", params: ["activityId": String(activityID)]) {
            MPReviewedPageScreen(page: "pages/club/group-code/index", query: ["activityId": String(activityID)])
                .cyPushedChrome()
        }
        .environment(\.cheinPushedPage, true)
    }
}

/// mp-journey r3 (MP pages/play/index.wxml:1090-1104 P1 集合屏): 队伍集合中, the arrived count, 已到集合点, the member
/// avatars, then 已签到 for me and 等队长开始行程… for members. Shared by the lead section and the gathering curtain.
struct PlayLeadGatherBlock: View {
    let lead: PlayLeadProgress
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    var body: some View {
        VStack(spacing: CYSpacing.xs) {
            // MP P-13 `lg-wait`: three dots breathing in turn while the team gathers; still under Reduce Motion.
            Image(systemName: "ellipsis")
                .font(.title2)
                .foregroundStyle(.secondary)
                .symbolEffect(.variableColor.iterative, options: .repeating, isActive: !reduceMotion)
                .accessibilityHidden(true)
            Text("playx.lead.gathering").font(.subheadline).foregroundStyle(.secondary)
            (Text(verbatim: "\(lead.arrived ?? 0)").cyText(.dataXL)
                + Text(verbatim: "/\(lead.total ?? lead.members.count)").font(.title3).foregroundStyle(.secondary))
                .cyNumericRoll(Double(lead.arrived ?? 0))
            Text("playerGap.lead.arrived").font(.footnote).foregroundStyle(.secondary)
            PlayLeadGatherAvatars(members: lead.members)
            if lead.meArrived {
                Label("playx.lead.checkedIn", systemImage: "checkmark").font(.subheadline.weight(.semibold))
                    .foregroundStyle(CYColor.successText)
            }
            if !lead.isLeader { Text("playx.lead.waitLeader").font(.footnote).foregroundStyle(.secondary) }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, CYSpacing.sm)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("playx.lead.gather")
    }
}

/// MP `.leadgather` (index.wxml:1090, wxss:281-282): while the team gathers (`lead.exists && status == 1 &&
/// !freeEntry`) the play page is one full-screen decision on a near-black curtain: members check in with 我到了, the
/// leader starts with 开始行程. Same writes as the lead section (`leadArrive`, `api/club/lead/start`), each confirmed.
@MainActor struct PlayLeadGatherCurtain: View {
    @Bindable var model: PlayExperienceCoordinator
    let onClose: () -> Void
    @State private var pending: PlayLeadAction?
    @State private var context: PlayInteractionContext?
    @Environment(\.playerGapService) private var gapService
    @Environment(\.locale) private var locale
    var body: some View {
        NavigationStack {
            ScrollView {
                if let lead = model.lead {
                    VStack(spacing: CYSpacing.lg) {
                        PlayLeadGatherBlock(lead: lead)
                        if !lead.meArrived {
                            if gapService != nil, case .activity(let activityID) = model.scope {
                                LeadMemberActionsSection(activityID: activityID, meArrived: false, showsBroadcast: false,
                                                         reload: { Task { await model.loadLead(context: model.interactionContext) } })
                            } else {
                                // A leader who has not arrived sees 开始 as the one primary; 我已到达 is then secondary.
                                Button("playx.lead.arrive") { context = model.interactionContext; pending = .arrive }
                                    .buttonStyle(CYPillButtonStyle(style: lead.isLeader ? .secondary : .primary, fullWidth: true))
                                    .disabled(!model.canWrite || model.leaderOutcomeUnknown)
                                    .accessibilityIdentifier("playx.lead.curtain.arrive")
                            }
                        }
                        if lead.isLeader {
                            Button("playx.lead.start") { context = model.interactionContext; pending = .start }
                                .buttonStyle(CYPillButtonStyle(style: .primary, fullWidth: true))
                                .disabled(!model.canWrite || model.leaderOutcomeUnknown)
                                .accessibilityIdentifier("playx.lead.curtain.start")
                        }
                    }
                    .frame(maxWidth: 420)
                    .padding(CYSpacing.lg)
                    .frame(maxWidth: .infinity)
                }
            }
            .refreshable { await model.loadLead(context: model.interactionContext) }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("common.close", action: onClose)
                        .accessibilityIdentifier("playx.lead.curtain.close")
                }
            }
            // MP wxss:281 `rgba(8,8,8,.96)`.
            .background(Color.black.opacity(0.96).ignoresSafeArea())
        }
        .preferredColorScheme(.dark)
        .accessibilityIdentifier("playx.lead.curtain")
        .modifier(PlaySystemConfirm(
            isPresented: pending != nil,
            title: appLocalized("playx.review", locale: locale),
            message: appLocalized("playx.lead.review", locale: locale),
            cancelTitle: appLocalized("playx.cancel", locale: locale),
            confirmTitle: appLocalized("playx.submit", locale: locale),
            onCancel: { pending = nil; context = nil },
            onConfirm: {
                let action = pending, frozen = context
                pending = nil; context = nil
                if let action { Task { await model.performLead(action, context: frozen) } }
            }
        ))
    }
}

/// A stop's name, or a neutral placeholder; never the raw id.
struct PlayNodeTitle: View {
    let name: String?
    var body: some View {
        if let name, !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { Text(verbatim: name) }
        else { Text("playx.node.untitled") }
    }
}

struct PlayRuntimePhaseText: View {
    let phase: String
    var body: some View { Text(LocalizedStringKey("playx.phase." + phase)) }
}

/// Freeze authority when this interaction is mounted. A redraw must not bind
/// an old child operation to a newly loaded mode or request generation.
@MainActor struct PlayInteractionBoundContent<Content: View>: View {
    @State private var context: PlayInteractionContext?
    private let currentContext: PlayInteractionContext?
    private let content: (PlayInteractionContext?) -> Content
    init(context: PlayInteractionContext?, @ViewBuilder content: @escaping (PlayInteractionContext?) -> Content) {
        _context = State(initialValue: context); currentContext = context; self.content = content
    }
    @ViewBuilder var body: some View {
        if context != nil, context == currentContext { content(context) }
        else { Text("playMode.unavailable") }
    }
}

/// Session AND coordinator identity delimit one visible runtime. Retaining the previous
/// coordinator prevents pointer reuse from making a replacement look like the old owner.
struct PlayExperiencePresentationKey: Hashable {
    let coordinator: ObjectIdentifier
    let session: String?
    @MainActor init(model: PlayExperienceCoordinator) { coordinator = ObjectIdentifier(model); session = model.identity }
}
@MainActor final class PlayExperiencePresentationMount {
    private var model: PlayExperienceCoordinator?
    private var session: String?
    func enter(_ next: PlayExperienceCoordinator) -> Bool {
        guard model !== next || session != next.identity else { return false }
        model = next; session = next.identity; return true
    }
}

struct PlayStageSettlementTarget: Identifiable, Equatable {
    let chapterID: Int
    var id: Int { chapterID }
}

/// Cast mounts (W1) split out of `PlayExperienceView.body` so the modifier chain type-checks in time.
private struct PlayExperienceCastMounts: ViewModifier {
    let host: PlayExperienceView
    func body(content: Content) -> some View {
        host.castMounts(content)
    }
}

extension PlayExperienceView {
    @ViewBuilder fileprivate func castMounts<C: View>(_ content: C) -> some View {
        content
            .onAppear { adoptCast() }
            .onChange(of: model.castPayload) { _, _ in adoptCast() }
            .onChange(of: model.snapshot?.route?.sessionID) { old, new in
                if old != new { castPlaybillSeen = false }
                adoptCast()
            }
            .onChange(of: castOpeningStep) { _, step in castCover = step != nil }
            .cyFullScreenCover(isPresented: $castCover) {
                if let config = castModel?.config {
                    CastOpeningFlow(config: config, profile: castModel?.profile, routeName: model.snapshot?.result.topicName,
                                    suggestedName: castModel?.profile?.name ?? "", initial: castOpeningStep ?? .playbill,
                                    save: { name, identity in Task { await castModel?.saveProfile(name: name, identityKey: identity) } },
                                    finish: { castPlaybillSeen = true; castCover = false })
                }
            }
            .cySheet(isPresented: $showingCastRoster) {
                if let config = castModel?.config {
                    NavigationStack {
                        CastPlaybillView(config: config, profile: castModel?.profile, routeName: model.snapshot?.result.topicName, reopened: true, start: { showingCastRoster = false })
                    }
                    .cySheet()
                }
            }
    }
}

/// PLAY-2: MP pages/play story map (wxml:102, 145): the route's stops and dashed order line drawn as the play
/// screen's ground, with no chrome. Read-only and not interactive (the full route map stays one push away);
/// it shows only what PlayRouteMapPresentation already exposes (no story, answers or player position).
/// A route without coordinates keeps the placeholder ground.
@MainActor private struct PlayStoryMapGround: View {
    let snapshot: PlaySnapshot?
    var body: some View {
        if let snapshot, let presentation = PlayRouteMapPresentation(snapshot: snapshot), !presentation.mappedStops.isEmpty {
            let points = presentation.mappedStops.compactMap(\.coordinate).map { CLLocationCoordinate2D(latitude: $0.latitude, longitude: $0.longitude) }
            Map(initialPosition: .region(CYMapRegion.boundingRegion(coordinates: points)), interactionModes: []) {
                ForEach(presentation.segments) { segment in
                    MapPolyline(coordinates: [
                        CLLocationCoordinate2D(latitude: segment.start.latitude, longitude: segment.start.longitude),
                        CLLocationCoordinate2D(latitude: segment.end.latitude, longitude: segment.end.longitude),
                    ])
                    .stroke(CYColor.brand, style: StrokeStyle(lineWidth: 3, dash: [6, 5]))
                }
                ForEach(presentation.mappedStops) { stop in
                    if let location = stop.coordinate {
                        Annotation("", coordinate: CLLocationCoordinate2D(latitude: location.latitude, longitude: location.longitude)) {
                            Image(systemName: stop.state.symbol)
                                .font(.body.weight(.semibold))
                                .foregroundStyle(stop.state == .current ? CYColor.textOnAccent : Color.primary)
                                .padding(6)
                                .background(stop.state == .current ? CYColor.actionPrimaryBg : Color(uiColor: .systemBackground), in: Circle())
                        }
                    }
                }
            }
            .mapStyle(.standard(elevation: .flat, emphasis: .muted))
            .background { CYMapPlaceholder(fog: false) }
            // Decorative ground: the stop list in the panel carries the same facts for VoiceOver.
            .accessibilityHidden(true)
            .allowsHitTesting(false)
            .id(presentation.mappedStops.map(\.id))
        } else {
            CYMapPlaceholder()
        }
    }
}

/// Unified Revolut centered confirm modal for play confirmations (MP pages/play uses wx.showModal).
/// Each callback clears the presenting flag itself; scrim tap / escape invokes `onCancel`.
private struct PlaySystemConfirm: ViewModifier {
    let isPresented: Bool
    let title: String
    var message: String = ""
    var cancelTitle: String = "取消"
    var confirmTitle: String = "确认"
    var isDestructive: Bool = false
    var confirmIdentifier: String? = nil
    let onCancel: () -> Void
    let onConfirm: () -> Void

    func body(content: Content) -> some View {
        content.cyRevolutConfirmModal(
            isPresented: Binding(get: { isPresented }, set: { if !$0 { onCancel() } }),
            title: title,
            message: message.isEmpty ? nil : message,
            primaryTitle: confirmTitle,
            secondaryTitle: cancelTitle,
            onPrimary: onConfirm,
            onSecondary: onCancel
        )
    }
}

/// mp-journey r3: MP `.nighthint` 夜深了，注意安全 — one quiet capsule at the result moment, never blocking, gone after
/// 4.6 s. VoiceOver hears it once.
private struct PlayNightHintOverlay: ViewModifier {
    let receipt: PlayWireValue?
    @State private var shown = false
    @State private var token = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content
            .overlay(alignment: .top) {
                if shown {
                    Text("playx.nightHint")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 8)
                        .cyGlass(in: Capsule())
                        .padding(.top, 12)
                        .transition(.cyBlurSwap(distance: CYMotion.Distance.micro, reduceMotion: reduceMotion))
                        .allowsHitTesting(false)
                        .accessibilityIdentifier("playx.nightHint")
                }
            }
            .onChange(of: receipt) { _, value in
                guard PlayNightWarning.isOn(value) else { return }
                token += 1
                let current = token
                withAnimation(reduceMotion ? nil : CYMotion.enter) { shown = true }
                AccessibilityNotification.Announcement(appLocalized("playx.nightHint", locale: .current)).post()
                Task { @MainActor in
                    try? await Task.sleep(for: .seconds(PlayNightWarning.displaySeconds))
                    guard current == token else { return }
                    withAnimation(reduceMotion ? nil : CYMotion.exit) { shown = false }
                }
            }
    }
}

/// mp-journey r3: MP `.flyscore` — `+N 探索值` rises once at the completion moment and is gone after the celebrate beat.
/// Never blocks; VoiceOver hears it once; Reduce Motion shows it in place.
/// MP index.wxss:109-110: the play accent (the look accent inside a theme), large medium weight, with a soft glow.
struct PlayFlyScoreOverlay: ViewModifier {
    let receipt: PlayWireValue?
    /// A second copy (over the open station card) stays silent; the run scene's copy announces.
    var announces = true
    @State private var points: Int?
    @State private var token = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.cyThemeLook) private var look

    func body(content: Content) -> some View {
        let accent = look?.colors.a.swiftUIColor ?? CYColor.brand
        return content
            .overlay {
                if let points {
                    Text("playx.flyScore \(points)")
                        .font(.largeTitle.weight(.medium))
                        .monospacedDigit()
                        .foregroundStyle(accent)
                        .shadow(color: accent.opacity(0.45), radius: 10)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 8)
                        .transition(reduceMotion ? .opacity : .move(edge: .bottom).combined(with: .opacity))
                        .allowsHitTesting(false)
                        .accessibilityIdentifier("playx.flyScore")
                }
            }
            .onChange(of: receipt) { _, value in
                guard let gained = PlayFlyScore.points(value) else { return }
                token += 1
                let current = token
                withAnimation(reduceMotion ? nil : CYMotion.enter) { points = gained }
                if announces { AccessibilityNotification.Announcement(appLocalized("playx.flyScore \(gained)", locale: .current)).post() }
                Task { @MainActor in
                    try? await Task.sleep(for: .seconds(PlayFlyScore.displaySeconds))
                    guard current == token else { return }
                    withAnimation(reduceMotion ? nil : CYMotion.exit) { points = nil }
                }
            }
    }
}

/// mp-journey r3: MP `coupontoast` — 已放入卡券包 · 到店出示核销 · 点击查看 at the top for 5 s when the node just completed
/// carries a coupon; a tap opens the coupon wallet (MP `goCouponWallet`). Heavy haptic, VoiceOver hears it once.
private struct PlayCouponToastOverlay: ViewModifier {
    let receipt: PlayWireValue?
    let snapshot: PlaySnapshot?
    @State private var shown = false
    @State private var token = 0
    @State private var openWallet = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content
            .overlay(alignment: .top) {
                if shown {
                    Button {
                        shown = false
                        openWallet = true
                    } label: {
                        HStack(spacing: 12) {
                            Image(systemName: "ticket.fill")
                                .font(.title3)
                                .foregroundStyle(.tint)
                                .accessibilityHidden(true)
                            VStack(alignment: .leading, spacing: 2) {
                                Text("playx.coupon.title").font(.headline)
                                Text("playx.coupon.detail").font(.footnote).foregroundStyle(.secondary)
                            }
                            Spacer(minLength: 0)
                            Image(systemName: "chevron.right")
                                .font(.footnote.weight(.semibold))
                                .foregroundStyle(.tertiary)
                                .accessibilityHidden(true)
                        }
                        .padding(12)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .cyGlass(in: RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous))
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .padding(.horizontal)
                    .padding(.top, 8)
                    .transition(reduceMotion ? .opacity : .move(edge: .top).combined(with: .opacity))
                    .accessibilityElement(children: .combine)
                    .accessibilityAddTraits(.isButton)
                    .accessibilityIdentifier("playx.coupon.toast")
                }
            }
            .cyHaptic(.impactHeavy, trigger: token)
            .navigationDestination(isPresented: $openWallet) {
                MPParityDestination(route: .screen(page: "subpackageMember/coupon-wallet/index", query: [:]))
            }
            .onChange(of: receipt) { _, value in
                guard PlayCouponToast.shows(receipt: value, snapshot: snapshot) else { return }
                token += 1
                let current = token
                withAnimation(reduceMotion ? nil : CYMotion.enter) { shown = true }
                AccessibilityNotification.Announcement(appLocalized("playx.coupon.title", locale: .current)).post()
                Task { @MainActor in
                    try? await Task.sleep(for: .seconds(PlayCouponToast.displaySeconds))
                    guard current == token else { return }
                    withAnimation(reduceMotion ? nil : CYMotion.exit) { shown = false }
                }
            }
    }
}

/// Games lead 12-24: the station page shows the task status card only for a state its header does not carry:
/// waiting for confirmation (submitting), failed (retryable) and paused (saved offline, waiting to sync).
enum PlayStationStatusCardGate {
    static func shows(_ state: CYTaskStatusState) -> Bool {
        switch state {
        case .submitting, .retryableFailure, .offlineAwaitingSync: return true
        case .locked, .available, .completed: return false
        }
    }
}

/// May this stop's sensor task start? A sensor stop (`validationMethod` 7: still, steps, audio_clip) that is not done
/// starts nothing (no link, no permission, no recording or upload): the server refuses every new sensor result. A done
/// stop, a photo stop (filter_shot is 2) and the game tasks are not sensor stops here. The views, the request path and
/// the recovery of a saved command stay, so this one value can open the task again later.
enum PlaySensorTaskGate {
    static let sensorValidationMethod = 7

    static func mayStart(validationMethod: Int?, done: Bool) -> Bool {
        validationMethod != sensorValidationMethod || done
    }
}

/// The station page speaks a result when it arrives (VoiceOver): the author's pass line (else 对了) after an accepted
/// answer, and the reason a wrong one was not taken. Arrive and scan stops press their stamp instead.
@MainActor enum PlayStationAnnouncement {
    static func right(node: PlayNode?, mode: Int?, locale: Locale) -> String? {
        guard let node else { return nil }
        let task = PlayNodeTask.resolve(mode: mode, node: node)
        guard task != .arrive, task != .scan else { return nil }
        if let pass = node.passText?.trimmingCharacters(in: .whitespacesAndNewlines), !pass.isEmpty { return pass }
        return appLocalized("playx.right.default", locale: locale)
    }

    static func post(_ text: String) {
        AccessibilityNotification.Announcement(text).post()
    }
}

/// kits.js `.gameplay-opt .o`: an option's letter in a circle (outlined, filled when chosen). Black, white and grey;
/// a key that is not one letter or digit keeps its text. Decorative: the option text and the selected trait carry it.
struct PlayAnswerOptionMark: View {
    let key: String
    let on: Bool

    var body: some View {
        Group {
            if let symbol = Self.symbol(for: key, on: on) {
                Image(systemName: symbol).font(.title3)
            } else {
                Text(verbatim: key).font(.headline)
            }
        }
        .foregroundStyle(on ? Color.primary : Color.secondary)
        .accessibilityHidden(true)
    }

    /// `a.circle` / `a.circle.fill` for one ASCII letter or digit; nil for anything else.
    static func symbol(for key: String, on: Bool) -> String? {
        let trimmed = key.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard trimmed.count == 1, let character = trimmed.first, character.isASCII,
              character.isLetter || character.isNumber else { return nil }
        return trimmed + (on ? ".circle.fill" : ".circle")
    }
}

/// mp-journey r3: MP task page (p03) 答对 block — a check with the author's pass text (or 对了), then 碎片.
private struct PlayTaskRightSection: View {
    let passText: String?
    let fragment: String?
    /// MP utils/answer-right-moment.js: the right receipt's `answerReveal`, under the pass line.
    var reveal: String? = nil

    var body: some View {
        Section {
            Label {
                if let passText, !passText.isEmpty { Text(verbatim: passText) } else { Text("playx.right.default") }
            } icon: {
                CYSuccessCheck()
            }
            .font(.headline)
            if let reveal = reveal?.trimmingCharacters(in: .whitespacesAndNewlines), !reveal.isEmpty {
                Text(verbatim: reveal).font(.subheadline).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("playx.right.reveal")
            }
            if let fragment, !fragment.isEmpty {
                LabeledContent {
                    Text(verbatim: fragment).multilineTextAlignment(.trailing)
                } label: {
                    Text("playx.right.fragment")
                }
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("playx.right")
    }
}


/// Start / resume taps land with a medium impact, pause with a light one; typed and split out so the play body
/// type-checks in time. A restored paused record (idle → paused) stays silent because `running` never rose.
private struct PlayClockHaptics: ViewModifier {
    let running: Bool
    let paused: Bool
    @State private var wasRunning = false
    func body(content: Content) -> some View {
        content
            .cyHaptic(.impactMedium, trigger: running, where: Self.rose)
            .cyHaptic(.impactLight, trigger: paused, where: pausedFromRun)
            .onChange(of: running) { _, now in if now { wasRunning = true } }
    }
    private static func rose(_ old: Bool, _ new: Bool) -> Bool { !old && new }
    private func pausedFromRun(_ old: Bool, _ new: Bool) -> Bool { !old && new && wasRunning }
}

/// mp-journey-b r3: MP 集合屏 `lg-members`: one avatar per member that has one, dimmed until that member arrives.
/// Decorative (the arrived count above carries the meaning), so hidden from VoiceOver.
struct PlayLeadGatherAvatars: View {
    let members: [PlayLeadProgress.Member]
    @ScaledMetric(relativeTo: .body) private var size: CGFloat = 32

    var body: some View {
        let shown = members.filter { $0.avatar != nil }
        if !shown.isEmpty {
            HStack(spacing: CYSpacing.xs) {
                ForEach(shown) { member in
                    SquareAuthorAvatar(source: member.avatar, size: size)
                        .opacity(member.arrived ? 1 : 0.4)
                }
            }
            .padding(.top, CYSpacing.xs)
            .accessibilityHidden(true)
            .accessibilityIdentifier("playx.lead.gather.avatars")
        }
    }
}

/// L19 live play (CheinUI play-session): one station on the same coordinator as the full play screen, with
/// every task this page runs (MP pages/play: advanced-game first, then the base task). D20, stillness,
/// narrative and the team hint pool are wired the same way as `SessionPlayRuntimeView`.
@MainActor struct PlayLiveStationPage: View {
    @ObservedObject var session: AppSession
    let scope: PlaySessionScope
    let nodeID: Int
    /// 重新加载 asks `session.playExperience(for:)` again (a new identity re-evaluates the page).
    @State private var reloads = 0
    /// False for the page a shop stop opens itself (its other content), so the two never open each other.
    let opensShop: Bool
    /// Whether this stop opens the store page; nil until the run was read. Decided once: a reload empties the run for a
    /// moment and must not take the open page away.
    @State private var shop: Bool?

    /// The approved replacement opened in place of `nodeID`; Close still leads back to the route.
    @State private var replacementID: Int?

    init(session: AppSession, scope: PlaySessionScope, nodeID: Int, opensShop: Bool = true) {
        self.session = session; self.scope = scope; self.nodeID = nodeID; self.opensShop = opensShop
        _shop = State(initialValue: opensShop ? PlayLiveShopStop.opens(nodeID: nodeID, in: session.playExperience(for: scope)?.snapshot) : false)
    }

    var body: some View {
        Group {
            if shop == true, let model = session.playExperience(for: scope) {
                PlayLiveShopStop(session: session, scope: scope, nodeID: nodeID, run: model)
            } else if let model = session.playExperience(for: scope) {
                let nodeID = replacementID ?? self.nodeID
                let configuration = try? PlayStillnessConfiguration(raw: model.extras[nodeID]?.sensorConfig ?? .null)
                PlayExperienceNodeView(nodeID: nodeID, model: model,
                    device: session.playDevice(scope: scope, nodeID: nodeID, lifetime: model.makeInteractionLifetime()),
                    advanced: session.playAdvanced(scope: scope, nodeID: nodeID, topicID: model.snapshot?.result.topicID, lifetime: model.makeInteractionLifetime()),
                    stillness: configuration.flatMap { session.playStillness(scope: scope, nodeID: nodeID, configuration: $0, lifetime: model.makeInteractionLifetime()) },
                    preference: session.playPreference(scope: scope, nodeID: nodeID, lifetime: model.makeInteractionLifetime()),
                    journey: session.journeyCheck(scope: scope, topicID: model.snapshot?.result.topicID, nodeID: nodeID),
                    narrative: session.journeyNarrative(scope: scope, topicID: model.snapshot?.result.topicID, query: .questions(nodeID: nodeID)),
                    shopNPC: session.shopNPCNodeHost(scope: scope, nodeID: nodeID, runtime: model),
                    mediaScope: session.platformConsumers.scope,
                    makeAudio: session.platformConsumers.audioFactory, makeExternalMaps: session.platformConsumers.mapsFactory,
                    approvedArtworkHosts: session.playKitArtworkHosts, makeSensorProvider: session.playKitSensorFactory,
                    spatialApproval: session.playKitSpatialApproval,
                    makeTeamPool: { session.teamPoolHint(topicID: model.snapshot?.result.topicID, nodeID: $0, runTeamID: model.snapshot?.result.teamID) },
                    openReplacement: { replacementID = $0 })
                    .id(nodeID)
                // QA-410: the stop's 检定 reads the same play-scope binding as `SessionPlayRuntimeView` (nil until the topic is known).
                .environment(\.playRuntimeGap, PlayRuntimeGapBridge.binding(session: session, scope: scope, topicID: model.snapshot?.result.topicID))
                .task { if model.snapshot == nil { await model.load() } }
                .onChange(of: model.snapshot == nil) { _, empty in
                    if !empty, shop == nil { shop = PlayLiveShopStop.opens(nodeID: nodeID, in: model.snapshot) }
                }
            } else {
                // No runtime for this play right now: 加载失败 and 重新加载; the sheet keeps its Close.
                CYEmptyState(systemImage: "gamecontroller", "mp.common.loadFailed", actionTitle: "mp.common.reload",
                             actionIdentifier: "playx.station.reload", action: { reloads += 1 })
            }
        }
        .id(reloads)
        .onChange(of: nodeID) { _, _ in replacementID = nil }
        .environment(\.nativePlatformRuntime, session.nativePlatformRuntime)
        // QA-093: a page pushed over this station (特殊玩法) hosts its own sheets; covering this page must not cancel them.
        .modifier(PlayNativeDeviceSheets(provider: session.playNativeDeviceProvider, onLeave: { session.playNativeDeviceProvider.cancel() }))
    }
}

/// r17 #10 hint-ready pulse on the hint entry. Reduce Motion turns it off at the call site.
private struct HintReadyPulse: ViewModifier {
    let active: Bool
    func body(content: Content) -> some View {
        if active {
            content.phaseAnimator([1.0, 0.45]) { view, phase in view.opacity(phase) } animation: { _ in .easeInOut(duration: 0.8) }
        } else {
            content
        }
    }
}
