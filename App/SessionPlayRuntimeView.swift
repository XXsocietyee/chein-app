import CheinRoute
import SwiftUI
import UIKit

/// Observes the actual AppSession publisher so logout/relogin tears down all displayed
/// journey data even while a nested runtime destination is visible. Factories remain off.
@MainActor struct SessionPlayRuntimeView: View {
    enum Destination { case journey(PlaySessionScope), director(Int), prefab(PlaySessionScope) }
    @ObservedObject var session: AppSession
    let destination: Destination
    /// PLAYC-r7-1: MP pages/play `?inviteCode=` (old circle links and shared play links). Consumed once on open through
    /// `api/circle-theme/session/join` (PlayCircleCoordinator.open), as MP `_consumeInviteCode` does before its first read.
    var inviteCode: String? = nil
    /// PLAYC-r7-1: MP `?registrationId=` (ticket-wallet links): the play page can show this ticket's 入场码.
    var registrationID: Int? = nil
    @State private var consumedInviteCode = false
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.playThemeAuxiliaryProvider) private var auxiliaryProvider
    @State private var auxiliaryStore = PlayThemeAuxiliaryStore()
    @State private var finishRoute: PlayFinishRouteRecommendationCoordinator?
    @State private var teamBackpack: PlayTeamBackpackCoordinator?
    @State private var replay = PlayReplayNewRunStore()
    var body: some View {
        Group {
            switch destination {
            case .journey(let scope):
                VStack(spacing: 0) {
                    // 1.0: city board receipts (`api/city-game/*`) are not served (CheinUnservedFeature.territoryGame).
                    if CheinUnservedFeature.territoryGame.isShown, let recovery=session.cityOriginalRecovery(scope:scope) {
                        CityOrientationOriginalRecoveryView(model:recovery)
                    }
                if let model = session.playExperience(for: scope) {
                    let auxiliary = auxiliaryStore.models(revision: session.sessionRevision, scope: scope, topicID: model.snapshot?.result.topicID,
                        provider: auxiliaryProvider ?? session.playThemeAuxiliaryProvider)
                    PlayExperienceView(model: model,
                        deviceModel: { nodeID in session.playDevice(scope: scope, nodeID: nodeID, lifetime: model.makeInteractionLifetime()) },
                        advancedModel: { nodeID in session.playAdvanced(scope: scope, nodeID: nodeID, topicID: model.snapshot?.result.topicID, lifetime: model.makeInteractionLifetime()) },
                        motionModel: { nodeID, configuration in session.playStillness(scope: scope, nodeID: nodeID, configuration: configuration, lifetime: model.makeInteractionLifetime()) },
                        preferenceModel: { nodeID in session.playPreference(scope: scope, nodeID: nodeID, lifetime: model.makeInteractionLifetime()) },
                        summaryModel: { session.playOperatingSummary(topicID: $0) },
                        playerModel: session.playPlayer(scope: scope),
                        circleModel: session.productionPlayCircle(topicID: model.snapshot?.result.topicID) ?? session.playCircle(topicID: model.snapshot?.result.topicID),
                        finishRouteModel: finishRoute,
                        finishRouteDestination: { activityID in
                            // The native event page; the old one has the old sign-up.
                            AnyView(CheinRoutedPage(id: "activity-detail", params: ["id": String(activityID)])
                                .environment(\.cheinPushedPage, true))
                        },
                        themeRecordsModel: auxiliary.records,
                        backpackModel: auxiliary.backpack,
                        teamBackpackModel: teamBackpack,
                        entryCode: registrationID.flatMap { $0 > 0 ? PlayEntryCodeContext(registrationID: $0, openTicketWallet: nil) : nil },
                        cityGameModel: session.playCityGame,
                        prefabModel: session.playPrefab(scope: scope),
                        journeyModel: { session.journeyCheck(scope: scope, topicID: model.snapshot?.result.topicID, nodeID: $0) },
                        ambientModel: session.journeyAmbient(scope: scope),
                        narrativeModel: { session.journeyNarrative(scope: scope, topicID: model.snapshot?.result.topicID, query: $0) },
                        narrativeImageReader: session.journeyNarrativeImageReader, shopNPCModel: { session.shopNPCNodeHost(scope: scope, nodeID: $0, runtime: model) },
                        invalidateShopNPC: session.invalidateShopNPCConversations,
                        storeDayModel: { nodeID in session.playStoreDay(scope: scope, nodeID: nodeID, evidence: PlayStoreDayDeviceEvidence(makeDevice: {
                            session.playDevice(scope: scope, nodeID: nodeID, lifetime: model.makeInteractionLifetime()) })) },
                        teamPoolModel: { session.teamPoolHint(topicID: model.snapshot?.result.topicID, nodeID: $0, runTeamID: model.snapshot?.result.teamID) },
                        mediaScope: session.platformConsumers.scope,
                        makeAudio: session.platformConsumers.audioFactory, makeExternalMaps: session.platformConsumers.mapsFactory,
                        approvedArtworkHosts: session.playKitArtworkHosts, makeSensorProvider: session.playKitSensorFactory,
                        spatialApproval: session.playKitSpatialApproval,
                        rewardCollectionDestination: { target in
                            AnyView(PlayRewardBadgeCollectionView(target: target, reader: session.profileReader,
                                growthReader: session.growthCenterReader, isCurrent: { model.identity != nil }).id(session.profileReader.identity))
                        },
                        characterReadback: { topicID, activityID in
                            session.characterCardReadback(topicID: topicID, activityID: activityID, scope: scope)
                        })
                        .environment(\.playThemeReplay, replay.binding(PlayThemeReplayBridge.binding(session: session, scope: scope, topicID: model.snapshot?.result.topicID), model: model))
                        .environment(\.inGameChannelHost, session.inGameChannelHost)
                        .task(id: session.cityPlayerReadIdentity) { await session.loadCityGamePlayRead() }
                        .environment(\.playRuntimeGap, PlayRuntimeGapBridge.binding(session: session, scope: scope, topicID: model.snapshot?.result.topicID))
                        .environment(\.playToolsSessionStatsLoader, PlayToolsSessionStatsRead.make(session: session))
                        .environment(\.playScoreScreenLoader, PlayToolsSessionStatsRead.makeScreen(session: session))
                        .environment(\.playOrientBoardLoader, OrientScoreBoardRead.make(session: session))
                        // cloud-1209: the d20 属性 HUD line reads the same character card as 我的角色.
                        .environment(\.playHUDCharacterCard, { topicID in
                            if case .activity(let activityID) = scope {
                                return session.characterCardReadback(topicID: topicID, activityID: activityID, scope: scope)
                            }
                            return session.characterCardReadback(topicID: topicID, activityID: nil, scope: scope)
                        })
                        .task(id: session.sessionRevision) { await mountTeamAndFinish(scope: scope, model: model) }
                        .task(id: session.sessionRevision) { await consumeInviteCode(scope: scope) }
                } else { CYEmptyState(systemImage: "gamecontroller", "playx.disabled") }
                }
            case .director(let activityID):
                if CheinDirector.canRead, let model = session.playDirector(activityID: activityID) { PlayDirectorView(model: model) }
                else { CYEmptyState(systemImage: "gamecontroller", "playx.disabled") }
            case .prefab(let scope):
                #if DEBUG
                if let model = session.playPrefab(scope: scope) { PlayPrefabRuntimeView(model: model) }
                else { CYEmptyState(systemImage: "gamecontroller", "playx.disabled") }
                #else
                let _ = scope
                CYEmptyState(systemImage: "gamecontroller", "playx.disabled")
                #endif
            }
        }.id(session.sessionRevision).privacySensitive()
        .environment(\.nativePlatformRuntime, session.nativePlatformRuntime)
        .task(id: session.sessionRevision) { await session.nativePlatformRuntime?.reconcileOwnedRequests() }
        .onReceive(NotificationCenter.default.publisher(for: UIApplication.significantTimeChangeNotification)) { _ in session.nativePlatformRuntime?.clockChanged() }
        // QA-093: leaving (also when a stop page is pushed over this one) ends device work, unless the pushed page has
        // already started a capture of its own.
        .modifier(PlayNativeDeviceSheets(provider: session.playNativeDeviceProvider, onLeave: { session.playNativeDeviceProvider.cancel() }))
        .onChange(of: session.sessionRevision) { _, _ in session.playNativeDeviceProvider.cancel() }
        .onChange(of: scenePhase) { _, phase in if phase == .background { session.nativePlatformRuntime?.suspendMotion() }; if phase == .active { Task { await session.nativePlatformRuntime?.reconcileOwnedRequests() } }; if phase == .background || (phase != .active && !session.playNativeDeviceProvider.authorizationInFlight) { session.playNativeDeviceProvider.cancel() } }
    }

    /// PLAYC-r7-1: one join per opened link. The coordinator keeps its own guards (signed-in owner, offers read,
    /// no open card, write grant); a refused join leaves the page as a normal topic play.
    private func consumeInviteCode(scope: PlaySessionScope) async {
        guard !consumedInviteCode, let code = inviteCode?.trimmingCharacters(in: .whitespacesAndNewlines), !code.isEmpty,
              case .topic(let topicID) = scope,
              let circle = session.productionPlayCircle(topicID: topicID) ?? session.playCircle(topicID: topicID) else { return }
        consumedInviteCode = true
        await circle.loadOffers()
        await circle.open(inviteCode: code)
    }

    private func mountTeamAndFinish(scope: PlaySessionScope, model: PlayExperienceCoordinator) async {
        let activityID: Int?
        if case .activity(let id) = scope {
            activityID = id
            teamBackpack = session.playTeamBackpack(activityID: id)
        } else {
            activityID = nil
            teamBackpack = nil
        }
        let enabled = await session.finishNearbyRouteEnabled()
        guard !Task.isCancelled else { return }
        let topicID = model.snapshot?.result.topicID
        let coordinator = PlayFinishRouteRecommendationCoordinator(featureEnabled: enabled, reader: session.playFinishRouteReader(),
            currentActivityID: activityID, currentTopicID: topicID)
        finishRoute = coordinator
        guard model.snapshot?.availability == .completed, let snapshot = model.snapshot else { return }
        let origin = PlayFinishOrigin.resolve(snapshot.visibleNodes.map { node in
            (done: snapshot.isDone(node), latitude: node.latitude, longitude: node.longitude, doneAt: nil as Double?)
        })
        await coordinator.show(origin: origin)
    }
}

/// 再玩一次 from this play's records or result page: the same request, then the play page loads the run it started.
@MainActor final class PlayReplayNewRun: PlayThemeReplayBinding {
    fileprivate let base: any PlayThemeReplayBinding
    fileprivate weak var model: PlayExperienceCoordinator?
    init(base: any PlayThemeReplayBinding, model: PlayExperienceCoordinator) { self.base = base; self.model = model }
    var allowed: Bool { base.allowed }
    var showsUnknown: Bool { base.showsUnknown }
    func focus(sessionID: Int) async -> Bool { await base.focus(sessionID: sessionID) }
    func replay() async -> Bool {
        let started = await base.replay()
        if started { await model?.loadNewRun() }
        return started
    }
}

/// One wrapper per binding and play, so a redraw hands pushed pages the same object.
@MainActor final class PlayReplayNewRunStore {
    private var held: PlayReplayNewRun?
    func binding(_ base: (any PlayThemeReplayBinding)?, model: PlayExperienceCoordinator) -> (any PlayThemeReplayBinding)? {
        guard let base else { return nil }
        if let held, held.base === base, held.model === model { return held }
        let next = PlayReplayNewRun(base: base, model: model)
        held = next
        return next
    }
}

/// QA-410: a page pushed on the shell's NavigationStack is built in the stack's environment, not in the environment
/// of the page that pushed it, so the three run values set on the play page above never reached it. They belong to
/// one run (session, scope, topic), so they are not set at the app root: the pushing page reads them from its own
/// environment (`\.playPushedRuntime`) and puts `.playPushedRuntime(values)` on each page it pushes.
struct PlayPushedRuntimeValues {
    var nativePlatform: NativePlatformRuntime?
    var runtimeGap: PlayRuntimeGapProduction?
    var themeReplay: (any PlayThemeReplayBinding)?

    /// Only a value the pushing page holds is written. A missing one is left as the pushed page's own environment
    /// has it (nil on the shell stack); nothing is made up here.
    func apply(to environment: inout EnvironmentValues) {
        if let nativePlatform { environment.nativePlatformRuntime = nativePlatform }
        if let runtimeGap { environment.playRuntimeGap = runtimeGap }
        if let themeReplay { environment.playThemeReplay = themeReplay }
    }
}

extension PlayPushedRuntimeValues: Equatable {
    /// Same objects, not equal contents: each value is one run's binding.
    static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.nativePlatform === rhs.nativePlatform && lhs.runtimeGap === rhs.runtimeGap && lhs.themeReplay === rhs.themeReplay
    }
}

extension EnvironmentValues {
    /// The three run values of the page that reads them, in one value to hand to a pushed page.
    var playPushedRuntime: PlayPushedRuntimeValues {
        PlayPushedRuntimeValues(nativePlatform: nativePlatformRuntime, runtimeGap: playRuntimeGap, themeReplay: playThemeReplay)
    }
}

/// See `PlayPushedRuntimeValues`.
struct PlayPushedRuntime: ViewModifier {
    let values: PlayPushedRuntimeValues
    func body(content: Content) -> some View {
        content.transformEnvironment(\.self) { environment in values.apply(to: &environment) }
    }
}

extension View {
    /// QA-410: hands the pushing page's run values to a page pushed on the shell's NavigationStack.
    func playPushedRuntime(_ values: PlayPushedRuntimeValues) -> some View {
        modifier(PlayPushedRuntime(values: values))
    }
}
