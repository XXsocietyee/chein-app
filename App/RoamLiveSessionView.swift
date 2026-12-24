import CoreLocation
import MapKit
import SwiftUI
import UIKit
import Combine
#if canImport(QuestifyCore)
import QuestifyCore
#endif

@MainActor private final class RoamLiveViewModel: ObservableObject {
    let controller: RoamLiveSessionController
    let finishedHistory: RoamFinishedHistoryReader
    @Published private var revision = 0
    /// Port of `utils/roam-sync-status.js`: 2 consecutive transport errors or offline path shows sync banner.
    private(set) var syncStatus = RoamSyncStatusTracker()
    private var lastObservedPresenceError = false
    /// Frozen when the walk finishes. The settle chip reads this; a later clear of places does not erase it.
    var finishAddress = RoamFinishAddress.Snapshot()
    init(_ controller: RoamLiveSessionController, offlineExample: Bool) {
        self.controller = controller
        finishedHistory = controller.makeFinishedHistoryReader(offlineExample: offlineExample)
        controller.onChange = { [weak self] in
            self?.captureFinishAddress()
            self?.updateSyncStatus()
            self?.revision &+= 1
        }
    }
    func updateSyncStatus() {
        let transportOffline = controller.presenceError || isTransportError(controller.placesReadError) || isTransportError(controller.error)
        if transportOffline {
            if !lastObservedPresenceError { syncStatus.recordOutcome(netFail: true) }
        } else if controller.phase == .active && controller.error == nil {
            syncStatus.recordOutcome(netFail: false, code: 200)
        }
        lastObservedPresenceError = controller.presenceError
    }
    func syncReachability(isOffline: Bool) {
        syncStatus.recordSystemConnectivity(isConnected: !isOffline)
        revision &+= 1
    }
    private func isTransportError(_ error: Error?) -> Bool {
        guard let urlError = error as? URLError else { return false }
        return HTTPRequestRetrySupport.isTransientTransportError(urlError)
    }
    func captureFinishAddress() {
        guard controller.phase != .finished else { return }
        let next = RoamFinishAddress.snapshot(phase: controller.phase, places: controller.places, confirmedPOIIDs: controller.record?.confirmedPOIIDs ?? [])
        if next != finishAddress { finishAddress = next }
    }
}
@MainActor struct RoamLiveSessionView: View {
    @Environment(\.openURL) private var openURL
    let offlineExample: Bool
    let localHistoryReader: (any RoamExperienceReading)?
    let albumMetadataReader: RoamAlbumMetadataReader?
    /// MP `roamDemoPois` / `roamNpcEvent`. Missing reader stays off: a demo pin is never implied.
    let featureFlags: (() async -> LaunchFeatureFlags)?
    /// Device tile memory for the footprint edge (`buildFootprintHint` revealed set). Nil reads none.
    let tileMemoryReader: (any RoamExperienceReading)?
    /// A fixture map + fog behind the HUD. nil: the live marker map with this walk's own fog (gap #24, `RoamLiveFogHost`).
    private(set) var fogMap: RoamLiveFogMap? = nil
    func withFogMap(_ value: RoamLiveFogMap?) -> Self { var copy = self; copy.fogMap = value; return copy }
    @StateObject private var browse: RoamPausedBrowsePresentation
    @StateObject private var model: RoamLiveViewModel
    /// MP shop strip BL-70 「N 人打过卡」 (`_loadShopStripVisitors`, sourceType 2 = registered merchant).
    @StateObject private var shopVisitors = RoamShopVisitorsModel()
    @Environment(\.socialRoamCapabilities) private var socialCapabilities
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.locale) private var locale
    /// The appearance around the screen: the finish report shown in place of the live map follows it.
    @Environment(\.colorScheme) private var surroundingScheme
    @Environment(\.accessibilityReduceMotion) private var systemReduceMotion
    /// ROAM-9b: the system setting, or the MP in-roam 减少动态效果 (`PlayReducedMotionPreference`, pages/roam/index.js:880).
    private var reduceMotion: Bool { _ = playReducedMotion; return systemReduceMotion || PlayReducedMotionPreference.isEnabled(in: .standard) }
    @AppStorage(PlayReducedMotionPreference.storageKey) private var playReducedMotion = false
    /// ROAM-9b: MP `roam_fog_off` (stored true = fog layer off) and `cy_map_kind`.
    @AppStorage(RoamFogPreference.storageKey) private var fogOff = false
    @AppStorage(FreeMapKind.storageKey) private var mapKindRaw = FreeMapKind.black.rawValue
    @State private var showTools = false
    /// MP pcard__rules 查看玩法说明 (pages/roam/index.wxml:550): the HUD info button opens the 怎么玩 sheet.
    @State private var howToShown = false
    /// MP `cy-map-address-search` (输入地址) on the live map; a pick moves the camera (MP `onSearchPick`).
    @State private var addressSearchShown = false
    @State private var mapCamera: MapCameraPosition = .userLocation(fallback: .automatic)
    /// ROAM-9a: MP `_runners` (pages/roam/index.js:2827-2842); a failed read keeps the previous rows.
    @Environment(\.playRoamGapService) private var roamGap
    @State private var runners: [RoamNearbyRunner] = []
    /// V16 live map rail: currently tracked teammate ID (nil = self-tracking).
    @State private var trackedRunnerID: Int?
    /// V16 live map dock: compass heading follow mode for the center 追踪 / 领航 glass control.
    @State private var headingFollowEnabled = false
    /// Local ghost override when presenceSwitch is unavailable (pre-start or offline fixture).
    @State private var localGhostOverride: Bool?
    /// Haptic selection trigger shared by the right-edge teammate rail and bottom 3-button glass dock.
    @State private var dockSelectionTick = 0
    @Environment(\.analyticsEventClient) private var analytics
    /// cloud-1205 reward-moments: the app celebration queue (nil in fixtures) and the badge re-read after a finish.
    @Environment(\.cyCelebrationCenter) private var celebrations
    @Environment(\.rewardBadgeCheck) private var rewardBadgeCheck
    @Environment(\.offlineWriteSession) private var offlineWriteSession
    @Environment(\.roamFinishedRecordsArchive) private var roamFinishedRecordsArchive
    @State private var uploadedFinishedRecords: Set<Int> = []
    /// Location-purpose consent is asked once, on the first GO, by the inline card; the stored answer seeds this state and
    /// still feeds `owner.start(purposeAccepted:)`, which stays the source of truth.
    @AppStorage("roamLivePurposeAcceptedV1") private var storedPurposeAccepted = false
    @State private var purposeAccepted = false
    @State private var presenceAccepted = false
    @State private var confirmFinish = false
    /// MP `endHoldPct`: the end control's hold ring, 0...1.
    @State private var finishHold: CGFloat = 0
    @State private var showingLocationPriming = false
    @State private var locationPrimingAllowed = false
    /// ROAM-2: pages/roam `openCheckinView` after a confirmed visit → 城市贴纸 / 今日城市签.
    @State private var checkin: RoamCheckinTarget?
    /// The last place visit that failed (MP `_sendCheckin` / `_discoverRoamPoi` toasts are per operation).
    @State private var visitFailure: RoamVisitFailureCopy.Failure?
    /// MP 主题半屏 (`openTopicView`): a registered shop carrying a topic.
    @State private var topicShop: RoamLiveTopicShop?
    @State private var revealTick = 0
    @State private var revealToastShown = false
    @State private var revealToastTask: Task<Void, Never>?
    @State private var nearbyExpanded = true
    /// B04: once the walk is settled and archived the screen becomes the mini-program finish report.
    @State private var finishReport: RoamFinishReport?
    /// Start tapped, waiting for the controller; a refused start clears it.
    @State private var goCommitted = false
    /// P-040: the session list is a persistent system sheet over the map (Apple Maps / Fitness pattern).
    @State private var sessionSheetShown = false
    /// fix/1128c: the roam guide (漫游提示) sheet and its journal of reviewed lines for this session.
    @State private var guideShown = false
    @State private var guideJournal = AIGuideJournal()
    @State private var sessionDetent: PresentationDetent = .medium
    /// ROAM-r11-3: the place marker the player tapped.
    @State private var selectedPlaceID: Int?
    /// MP `onMarkerTap`: one map selection for place pins and merchant pins (ids of the two layers may collide).
    @State private var mapPick: RoamLiveMapPick?
    /// Dev seeds (`selectDemoRoamPois`) only when `roamDemoPois` is exactly on. Release builds stay off.
    @State private var demoPinsEnabled = false
    /// MP `roamNpcEvent === true`. The footprint card and the 72 m circle stay off otherwise.
    @State private var footprintEdgeEnabled = false
    @State private var footprintHint: RoamFootprintHint?
    /// MP `closeFootprintHint`: dismissed for the rest of this map visit.
    @State private var footprintDismissed = false
    /// MP `closeNearbyBanner` keys (`shop:` + id) for the demo merchant card.
    @State private var dismissedDemoBanners: Set<Int> = []
    /// Seed offsets are taken once from the map centre (`_initWorld`), not from every later fix.
    @State private var demoCenter: RoamCoordinate?
    /// MP BL-02 (`utils/roam-idle.js`): display-only stationary detector; never touches time, distance or reveal.
    @State private var idle = RoamLiveIdleDetector()
    /// ROAM-r11-1: the official event carried in from 去漫游 (MP onLoad `eventId` / `missionCode`).
    @ObservedObject private var officialHandoff = RoamOfficialEventHandoff.shared
    @Environment(\.roamOfficialArrival) private var officialArrival
    @Environment(\.roamPresenceVisibility) private var roamPresenceVisibility
    @Environment(\.roamClearLocal) private var roamClearLocal
    @Environment(\.roamDiscoverDestinations) private var discoverDestinations
    /// MP P-32 `liveCards`: nearby activity + team cards from the map home's entry read; nil hides the strip.
    @Environment(\.roamLiveCards) private var liveCards
    /// 迷雾 Mist v2 (`NativeR2Flags.mistV2`, default off): narrow fog, streets, loops, riddles, pocket.
    @StateObject private var mist = MistSessionModel()
    private var mistOn: Bool { NativeR2Flags.mistV2 }
    init(controller: RoamLiveSessionController, offlineExample: Bool = false, localHistoryReader: (any RoamExperienceReading)? = nil, albumMetadataReader: RoamAlbumMetadataReader? = nil, tileMemoryReader: (any RoamExperienceReading)? = nil, featureFlags: (() async -> LaunchFeatureFlags)? = nil, browsePresentation: RoamPausedBrowsePresentation? = nil) {
        self.offlineExample = offlineExample; self.localHistoryReader = localHistoryReader; self.albumMetadataReader = albumMetadataReader
        self.tileMemoryReader = tileMemoryReader; self.featureFlags = featureFlags
        _browse = StateObject(wrappedValue: browsePresentation ?? RoamPausedBrowsePresentation())
        _model = StateObject(wrappedValue: RoamLiveViewModel(controller, offlineExample: offlineExample))
    }
    private var owner: RoamLiveSessionController { model.controller }
    private func browseReader(for kind: RoamPausedBrowseKind) -> (any RoamExperienceReading)? {
        if kind == .album, let albumMetadataReader { return albumMetadataReader }
        return localHistoryReader
    }
    private var currentBrowseReader: (any RoamExperienceReading)? {
        browseReader(for: browse.target?.context.kind ?? .history)
    }
    /// ROAM-4 / P-040 (hand-off PL-20, MP B1 实时漫游地图): the map is the screen. A map fills it and the metrics,
    /// status, nearby and trace lists sit in one persistent system sheet with the Apple Maps detents.
    /// MP roam finish modal copy (结束本次漫游?) on `CYSheet`: destructive confirm and cancel pinned at the bottom.
    private var finishConfirmSheet: some View {
        let title = PlayAreaPopupCopy.text("结束本次漫游?", "End this roam?", locale: locale)
        let message = PlayAreaPopupCopy.text(
            "足迹和探店都会保存,结算后可领足迹卡。本次漫游立即结算,结束后不能继续这一次漫游。",
            "Your footprints and shop visits are saved. After settlement you can collect the footprint card. This roam settles now and can't be continued.",
            locale: locale)
        return CYSheet(verbatim: title) {
            Text(verbatim: message)
                .cyText(.body)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
        } footer: {
            VStack(spacing: CYDS.Space.x2) {
                Button {
                    confirmFinish = false
                    Task { await owner.finish() }
                } label: {
                    Text(verbatim: PlayAreaPopupCopy.text("结束漫游", "End roam", locale: locale))
                }
                .buttonStyle(.cy(.destructive, .l))
                .accessibilityIdentifier("roam.live.finish.confirm")
                Button { confirmFinish = false } label: {
                    Text(verbatim: PlayAreaPopupCopy.text("取消", "Cancel", locale: locale))
                }
                .buttonStyle(.cy(.secondary, .l))
            }
        }
    }

    private var sessionContent: some View {
        liveMapGround
        .overlay(alignment: .top) {
            if let runner = trackedRunner {
                CYLiveTrackingStatusPill(
                    runner: runner,
                    distanceText: CYLiveTeammateMapRail.distanceText(for: runner, from: playerCoordinate, locale: locale),
                    onReturn: returnToSelfTracking
                )
                .padding(.top, CYDS.Space.x2)
                .transition(reduceMotion ? .opacity : .move(edge: .top).combined(with: .opacity))
            }
        }
        .overlay(alignment: .top) {
            // MP prompt-slot: the footprint card yields to visit, the event overlay, the nearby banner, and a reward modal.
            // The 72 m circle is painted from `footprintHint.show`, which is separate from that slot.
            if demoMerchantBanner != nil || showsFootprintCard {
                VStack(alignment: .leading, spacing: CYSpacing.sm) {
                    if let banner = demoMerchantBanner {
                        demoMerchantBannerCard(banner)
                    }
                    if showsFootprintCard, let hint = footprintHint {
                        footprintEdgeCard(hint)
                    }
                }
                .padding(.horizontal, CYSpacing.md)
                .padding(.top, CYDS.Space.x2)
            }
        }
        .overlay(alignment: .trailing) {
            if owner.phase != .unavailable {
                CYLiveTeammateMapRail(
                    runners: runners,
                    trackedRunnerID: trackedRunnerID,
                    playerCoordinate: playerCoordinate,
                    reduceMotion: reduceMotion,
                    onSelectRunner: toggleTrackRunner,
                    onOpenTeamList: {
                        dockSelectionTick += 1
                        showTools = true
                    },
                    onRecenter: returnToSelfTracking
                )
                .padding(.trailing, CYDS.Space.x3)
            }
        }
        .sensoryFeedback(.selection, trigger: dockSelectionTick)
        .modifier(RoamLiveMapWeather(latitude: weatherPoint?.latitude, longitude: weatherPoint?.longitude))
        .environment(\.aiGuideJournal, guideJournal)
        .safeAreaInset(edge: .bottom, spacing: 0) {
            floatingHUD
        }
        .toolbar {
            // MP 输入地址 (pages/roam/index.wxml:297): the one search entry on the live map.
            ToolbarItem(placement: .topBarTrailing) {
                Button { addressSearchShown = true } label: { Label("roam.live.addressSearch.title", systemImage: "magnifyingglass") }
                    .accessibilityIdentifier("roam.live.addressSearch")
            }
            if PlayerLaunch.aiFeaturesEnabled {
                ToolbarItem(placement: .topBarTrailing) {
                    AIGuideToolbarButton(surface: .roam, journal: guideJournal, open: openGuide)
                }
            }
            ToolbarItem(placement: .topBarTrailing) {
                InGameChannelToolbarButton(
                    scope: .roam(district: fogMap?.area.label ?? "nearby"),
                    titleKey: "ingame.channel.roam",
                    accessibilityID: "ingame.channel.roamLive.entry",
                    reloadTrigger: fogMap?.area.label ?? ""
                )
            }
            // MP pbar 更多 (roam-more): one entry for 附近正在走的人 / 玩法说明 / 设置; the rules are a row inside it.
            ToolbarItem(placement: .topBarTrailing) {
                Button { showTools = true } label: { Label("roamTools.more.title", systemImage: "ellipsis.circle") }
                    .accessibilityIdentifier("roam.live.tools")
            }
        }
        .onDisappear { sessionSheetShown = false }
        .sheet(isPresented: $sessionSheetShown) { sessionSheet }
        .sheet(item: firstDiscoveryBinding) { place in
            if let discoverDestinations { RoamFirstDiscoverySheet(place: place, destinations: discoverDestinations) }
        }
        .sheet(isPresented: $guideShown) { AIGuideSheet(context: guideContext, journal: guideJournal) }
        .sheet(isPresented: $howToShown) {
            NavigationStack { if mistOn { MistRulesView() } else { RoamLiveHowToView() } }
                .presentationDetents([.large])
                .presentationDragIndicator(.visible)
        }
        .sheet(isPresented: $addressSearchShown) {
            Group {
                RoamLiveAddressSearchSheet(places: owner.places, shops: owner.registeredShops, center: addressSearchCenter,
                                           makeExternalMaps: discoverDestinations?.makeExternalMaps, onPick: pickAddress)
            }.cySheet(detents: [.large])
        }
        .sheet(isPresented: $showTools) {
            // Mist v2: nearby walkers without percentages, and the Mist rules.
            RoamSessionToolsSheetView(runners: runners, presenceEnabled: owner.presenceEnabled, ownExplorePercent: mistOn ? nil : owner.explorationPercent,
                                      fogOn: fogOnBinding, mapKind: mapKindBinding, reduceMotion: reducedMotionBinding,
                                      onSetPresence: presenceSwitch, onClearLocal: roamClearLocal,
                                      hidesPercentages: mistOn, mistRules: mistOn)
        }
        .fullScreenCover(isPresented: $showingLocationPriming, onDismiss: {
            guard locationPrimingAllowed else { return }
            locationPrimingAllowed = false
            Task {
                await SessionOfflineSyncModel.shared.performWriteOptIn(
                    environmentSession: offlineWriteSession.session,
                    routes: ["/api/roam/reveal", "/api/compliance/consents"]
                ) {
                    await owner.start(purposeAccepted: purposeAccepted, presenceAccepted: presenceAccepted)
                }
            }
        }) { Group {
            CYPermissionPrimerScreen(kind: .location, onPrimary: {
                CYPermissionSystemPrompt.notePrimed(.location)
                locationPrimingAllowed = true
                showingLocationPriming = false
            }, onSecondary: { showingLocationPriming = false })
        }.roleThemedPresentation() }
        .cySheet(isPresented: $confirmFinish) { finishConfirmSheet }
        .sheet(item: $checkin) { target in Group { RoamCheckinSheet(target: target) }.cySheet(detents: [.medium, .large]) }
        .sheet(item: $topicShop) { target in
            Group { RoamLiveTopicSheet(target: target, service: roamGap, topicDestination: discoverDestinations?.topic) }
                .cySheet(detents: [.large])
        }
        .background {
            if let target = browse.target {
                RoamPausedBrowseSheetOwner(presentation: browse, target: target,
                    owner: owner, reader: browseReader(for: target.context.kind)).id(target.id)
            }
        }
        .task(id: runnersReadKey) { await readRunners() }
        .cyPageTitle("roam.experience.live")
    }
    /// On-demand details sheet opened by the left `更多` button or tapping a map pin.
    private var sessionSheet: some View {
        NavigationStack {
            sessionList
                .navigationTitle(Text("roam.live.more"))
                .navigationBarTitleDisplayMode(.inline)
        }
        .presentationDetents([.medium, .large], selection: $sessionDetent)
        .presentationDragIndicator(.visible)
    }
    /// Dismisses `sessionSheet` before presenting a sibling parent-attached sheet so UIKit never drops it.
    private func presentAfterDismissingSessionSheet(_ action: @escaping @MainActor () -> Void) {
        if sessionSheetShown {
            sessionSheetShown = false
            Task { @MainActor in
                try? await Task.sleep(for: .milliseconds(350))
                action()
            }
        } else {
            action()
        }
    }
    private var fogOnBinding: Binding<Bool> {
        Binding(get: { !fogOff }, set: { fogOff = RoamFogPreference.setFogOff(!$0, in: .standard) })
    }
    private var mapKindBinding: Binding<FreeMapKind> {
        Binding(get: { FreeMapKind(rawValue: mapKindRaw) ?? .black },
                set: { kind in _ = FreeMapKind.save(kind, in: .standard); mapKindRaw = kind.rawValue })
    }
    private var reducedMotionBinding: Binding<Bool> {
        Binding(get: { _ = playReducedMotion; return PlayReducedMotionPreference.isEnabled(in: .standard) },
                set: { on in PlayReducedMotionPreference.set(on, in: .standard); playReducedMotion = on })
    }
    /// MP `_fetchRunners` runs only while `presenceVisible` and walking; off clears the rows (`_clearNearbyRunners`).
    /// G6-perf: the rows are only drawn on screen, so the 45 s read also stops while the app is in the background
    /// (a walk holding background location kept polling for nobody); returning to the foreground reads at once.
    private var runnersReadKey: Bool { owner.presenceEnabled && owner.phase == .active && roamGap != nil && scenePhase == .active }
    private func readRunners() async {
        guard runnersReadKey, let roamGap else { runners = []; return }
        while !Task.isCancelled {
            // MP sends the GCJ-02 player point with radius ROAM_POI_RADIUS_M (3000), at most every RUNNERS_MS (45 s).
            if let fix = owner.lastFix, let point = try? RuntimeLocationProjection.gcj02(fix) {
                let reply = await roamGap.fetchNearbyRunners(latitude: point.coordinate.latitude,
                                                             longitude: point.coordinate.longitude, radius: 3000)
                guard !Task.isCancelled else { return }
                // Not ok: keep the previous batch. Ok with no one: an empty batch still lands.
                if case .ok(let data, _) = reply {
                    if case .array(let rows) = data { runners = RoamNearbyRunner.normalized(rows) } else { runners = [] }
                }
            }
            try? await Task.sleep(nanoseconds: 45_000_000_000)
        }
    }
    /// Map ground (static fog backdrop when the live reveal is off).
    /// MP `cy-map-weather` reads the GCJ-02 map centre; the live map follows the player, so the player's GCJ-02 fix.
    private var weatherPoint: (latitude: Double, longitude: Double)? {
        guard let fix = owner.lastFix, let point = try? RuntimeLocationProjection.gcj02(fix) else { return nil }
        return (point.coordinate.latitude, point.coordinate.longitude)
    }
    @ViewBuilder private var liveMapGround: some View {
        if PersonalFogFeature.liveRevealEnabled, let fogMap {
            RoamFogMapView(area: fogMap.area, items: fogMap.items, fillsHeight: true, fog: fogMap.presentation,
                           reveal: fogMap.reveal, enabled: PersonalFogFeature.liveRevealEnabled && !fogOff,
                           onBaked: fogMap.onBaked, onSelect: { _ in })
                .ignoresSafeArea()
        } else if mistOn {
            // Mist v2: a narrow band along every walk (this one and the stored ones) and every closed loop.
            MistMapHost(mist: mist, fogOn: !fogOff) { liveMarkerMap }
        } else {
            // Gap #24 (1128 plan R-02d): the fog lifts where this walk went, above the marker map.
            RoamLiveFogHost(fog: liveFog) { liveMarkerMap }
        }
    }
    /// MP `onSearchPick`: move the map to the picked place and select its pin (the 地点卡 facts open in 附近).
    /// MP `cy-map-address-search` `lat` / `lng` = the map centre; the live map follows the player, so the GCJ-02 fix
    /// (same point as the weather read), else the first located place.
    private var addressSearchCenter: CLLocationCoordinate2D? {
        if let point = weatherPoint { return CLLocationCoordinate2D(latitude: point.latitude, longitude: point.longitude) }
        guard let first = owner.places.first(where: { $0.coordinate != nil }), let point = first.coordinate else { return nil }
        return CLLocationCoordinate2D(latitude: point.latitude, longitude: point.longitude)
    }
    /// MP `onSearchPick`: the map moves there; a session place is also selected (its 地点卡 opens), a remote row only moves.
    private func pickAddress(_ row: RoamLiveAddressRow) {
        let center = CLLocationCoordinate2D(latitude: row.latitude, longitude: row.longitude)
        let region = MKCoordinateRegion(center: center, latitudinalMeters: 600, longitudinalMeters: 600)
        if reduceMotion {
            mapCamera = .region(region)
        } else {
            withAnimation(CYMotion.smooth) { mapCamera = .region(region) }
        }
        if let placeID = row.localPlaceID { mapPick = .place(placeID) }
        else if let shopID = row.shopID { mapPick = .shop(shopID) }
    }
    /// Gap #24: this walk's revealed cells (Core `RoamLiveFogProjection`); nil while none, or when 迷雾 is switched off.
    private var liveFog: FogPresentation? {
        guard !fogOff, let projection = RoamLiveFogProjection.make(record: owner.record, owner: owner.record?.clientSessionKey) else { return nil }
        return FogPresentation(projection)
    }
    private func livePinName(_ place: RoamPlace) -> String {
        let name = place.name.isEmpty ? appLocalized("roam.unnamed", locale: locale) : place.name
        // MP marker callout: `演示点 · 非真实` plus the name.
        guard place.isDemoBrowse else { return name }
        return appLocalized("roam.demo.markerPrefix", locale: locale) + name
    }
    private func liveShopName(_ shop: RoamRouteNode) -> String {
        shop.addressName.isEmpty ? appLocalized("nativeR2.mapHome.kind.merchant", locale: locale) : shop.addressName
    }
    private func placePinBinding(_ place: RoamPlace) -> Binding<RoamPlace?> {
        Binding(
            get: { mapPick == .place(place.id) ? place : nil },
            set: { mapPick = $0.map { .place($0.id) } }
        )
    }
    private func shopPinBinding(_ shop: RoamRouteNode) -> Binding<RoamRouteNode?> {
        Binding(
            get: { mapPick == .shop(shop.id) ? shop : nil },
            set: { mapPick = $0.map { .shop($0.id) } }
        )
    }
    private func livePlacePin(_ place: RoamPlace) -> some View {
        let picked = mapPick == .place(place.id)
        let hasSelection = mapPick != nil
        let symbol = RoamLivePlaceLevel.symbol(place.nodeLevel)
        return CYPhotoPin(
            title: livePinName(place),
            url: RoamLivePhotoPin.url(for: place),
            systemImage: symbol,
            selected: picked,
            dimmed: hasSelection && !picked,
            showsLabel: !hasSelection
        )
        .cyMotion(.morph, value: mapPick)
        .cyPinPopOut(item: placePinBinding(place), anchor: .bottom, alignment: .bottom) { selectedPlace in
            CYPinPlaceCard(title: livePinName(selectedPlace), url: RoamLivePhotoPin.url(for: selectedPlace)) {
                if selectedPlace.isDemoBrowse {
                    Text("roam.demo.browseCaption")
                } else {
                    Text(verbatim: selectedPlace.address ?? "")
                }
            }
            .fixedSize()
            .offset(y: -(CYPhotoPin.side + CYDS.Space.x3))
            .allowsHitTesting(false)
        }
        .zIndex(picked ? 10 : 0)
    }
    private func liveShopPin(_ shop: RoamRouteNode) -> some View {
        let picked = mapPick == .shop(shop.id)
        let hasSelection = mapPick != nil
        return CYPhotoPin(
            title: liveShopName(shop),
            url: RoamLivePhotoPin.url(for: shop),
            systemImage: "storefront.fill",
            selected: picked,
            dimmed: hasSelection && !picked,
            showsLabel: !hasSelection
        )
        .cyMotion(.morph, value: mapPick)
        .cyPinPopOut(item: shopPinBinding(shop), anchor: .bottom, alignment: .bottom) { selectedShop in
            CYPinPlaceCard(title: liveShopName(selectedShop), url: RoamLivePhotoPin.url(for: selectedShop)) {
                Text("nativeR2.mapHome.kind.merchant")
            }
            .fixedSize()
            .offset(y: -(CYPhotoPin.side + CYDS.Space.x3))
            .allowsHitTesting(false)
        }
        .zIndex(picked ? 10 : 0)
    }
    @ViewBuilder private var liveMarkerMap: some View {
            // ROAM-r11-3: the session's nearby places as markers tinted by node level (普通 / 精选 / 官方合作 / 主题路线),
            // independent of the fog flag. Tapping one opens the 附近 list. MP pages/roam/index.wxml:301-433,
            // index.js:2575 (`buildNodeLevelMarkerStyle`), node-level-style.js.
            Map(position: $mapCamera, selection: $mapPick) {
                UserAnnotation()
                // G11 (refs-1201/places.jpg): every nearby place is a round photo pin with a label; the selected pin
                // pops its place card. A participating shop with a cover shows the photo (MP photo-pins.js `pinPhoto`,
                // media allowlist); the others show the node-level symbol (MP `buildNodeLevelMarkerStyle`).
                ForEach(mapPlaces.filter { $0.coordinate != nil && mistShowsPlace($0) }) { place in
                    if let point = place.coordinate {
                        Annotation(livePinName(place),
                                   coordinate: CLLocationCoordinate2D(latitude: point.latitude, longitude: point.longitude),
                                   anchor: .center) {
                            livePlacePin(place)
                        }
                        .annotationTitles(.hidden)
                        .tag(RoamLiveMapPick.place(place.id))
                    }
                }
                // MP `_fetchNearbyMerchants` merchant layer: shop pins, name or 商家 when blank.
                ForEach(owner.registeredShops.filter { $0.coordinate != nil }) { shop in
                    if let point = shop.coordinate {
                        Annotation(liveShopName(shop),
                                   coordinate: CLLocationCoordinate2D(latitude: point.latitude, longitude: point.longitude),
                                   anchor: .center) {
                            liveShopPin(shop)
                        }
                        .annotationTitles(.hidden)
                        .tag(RoamLiveMapPick.shop(shop.id))
                    }
                }
                if let hint = footprintHint, !footprintDismissed {
                    MapCircle(center: CLLocationCoordinate2D(latitude: hint.coordinate.latitude, longitude: hint.coordinate.longitude),
                              radius: RoamFootprintHint.circleRadiusM)
                        .foregroundStyle(Color.white.opacity(0.12))
                }
            }
                // MP maps set show-location="{{false}}": no locate-me button (fix-r11 N-r11-2). Compass + scale stay.
                .mapStyle(mistOn ? mistMapStyle : .standard(elevation: .flat, emphasis: .muted, pointsOfInterest: .excludingAll, showsTraffic: false))
                .environment(\.colorScheme, mistOn ? mistMapScheme : .dark)
                .overlay { if mistOn { mistMapTint } }
                .mapControls {
                    MapCompass()
                    MapScaleView()
                }
                .onChange(of: mapPick) { _, pick in
                    guard let pick else { selectedPlaceID = nil; return }
                    switch pick {
                    case .place(let id):
                        selectedPlaceID = id
                        nearbyExpanded = true
                        sessionDetent = .medium
                        sessionSheetShown = true
                    case .shop(let id):
                        selectedPlaceID = nil
                        // MP `_openPlaceDetail`: a merchant pin with a topic opens the topic half-screen;
                        // otherwise the shop strip opens on it (native: the 附近 shop rows).
                        if roamGap != nil, let shop = owner.registeredShops.first(where: { $0.id == id }),
                           let topic = RoamLiveTopicShop(shop: shop) {
                            topicShop = topic
                        } else {
                            nearbyExpanded = true
                            sessionDetent = .medium
                            sessionSheetShown = true
                        }
                    }
                }
                .accessibilityIdentifier("roam.live.map")
    }
    /// Mist v2: a place shows on the map once it has shown itself (passed within 45 m, or inside a closed loop).
    private func mistShowsPlace(_ place: RoamPlace) -> Bool {
        !mistOn || mist.engine?.isSeen(placeID: place.id) == true
    }
    /// Mist v2 applies the 白 / 黑 / 纸本 / 2077 choice from the tools sheet (`cy_map_kind`). The base map is
    /// MapKit's: 白 and 纸本 use its light appearance, 黑 and 2077 its dark one; 纸本 and 2077 add a tint.
    private var mistMapKind: FreeMapKind { FreeMapKind(rawValue: mapKindRaw) ?? .black }
    private var mistMapStyle: MapStyle {
        mistMapKind == .year2077
            ? .standard(elevation: .flat, emphasis: .automatic, pointsOfInterest: .excludingAll, showsTraffic: false)
            : .standard(elevation: .flat, emphasis: .muted, pointsOfInterest: .excludingAll, showsTraffic: false)
    }
    private var mistMapScheme: ColorScheme { [.white, .paper].contains(mistMapKind) ? ColorScheme.light : ColorScheme.dark }
    @ViewBuilder private var mistMapTint: some View {
        switch mistMapKind {
        case .paper:
            Rectangle().fill(CYMist.paperTint.swiftUIColor).blendMode(.multiply).opacity(0.55)
                .allowsHitTesting(false).accessibilityHidden(true).ignoresSafeArea()
        case .year2077:
            Rectangle().fill(CYMist.cyberTint.swiftUIColor).blendMode(.overlay).opacity(0.22)
                .allowsHitTesting(false).accessibilityHidden(true).ignoresSafeArea()
        case .white, .black:
            EmptyView()
        }
    }
    private var firstDiscoveryBinding: Binding<RoamPlace?> {
        Binding(get: { discoverDestinations == nil ? nil : owner.firstShopDiscovery },
                set: { if $0 == nil, owner.firstShopDiscovery != nil { owner.consumeFirstShopDiscovery() } })
    }
    /// ROAM-r11-5: the server-confirmed presence change also switches this walk's presence reports.
    private var presenceSwitch: (@MainActor (Bool) async -> Bool?)? {
        guard let roamPresenceVisibility, [.active, .paused].contains(owner.phase), owner.presenceAvailable else { return nil }
        return { visible in
            let saved = await roamPresenceVisibility(owner.record?.sessionID, visible)
            if let saved {
                owner.setPresenceSharing(saved)
                if !saved { runners = [] }
            }
            return saved
        }
    }
    /// MP `retryEventReport`. Unknown stays unknown (no second send, no zero). A failed report is sent again.
    private func retryOfficialEventReport() async {
        guard officialHandoff.eventReport == .failed,
              let actions = officialArrival?.actions,
              let eventID = officialHandoff.target?.eventID, eventID > 0 else { return }
        do {
            let review = try await actions.prepare(.complete(eventID))
            _ = try await actions.confirm(review)
            officialHandoff.markEventReport(.confirmed)
        } catch {
            let mark = RoamEventReportMark.classify(error)
            if mark != .idle { officialHandoff.markEventReport(mark) }
        }
    }
    /// ROAM-r11-1: MP 官方活动 · 到达验证 overlay, shown only in an event context.
    @ViewBuilder private var officialArrivalSection: some View {
        if let deps = officialArrival, let target = officialHandoff.target {
            RoamOfficialArrivalSection(deps: deps, target: target, sessionID: owner.record?.sessionID, fix: owner.lastFix,
                                       finished: owner.phase == .finished,
                                       explored: (owner.record?.distanceMeters ?? 0) > 0 || !(owner.record?.confirmedPOIIDs.isEmpty ?? true),
                                       onClose: { officialHandoff.clear() })
        }
    }
    // MARK: - Floating Dark HUD (MP pcard + pbar)

    private var trackedRunner: RoamNearbyRunner? {
        guard let trackedRunnerID else { return nil }
        return runners.first { $0.id == trackedRunnerID }
    }

    private var playerCoordinate: CLLocationCoordinate2D? {
        guard let fix = owner.lastFix else { return nil }
        return CLLocationCoordinate2D(latitude: fix.coordinate.latitude, longitude: fix.coordinate.longitude)
    }

    private var isGhostActive: Bool {
        if let localGhostOverride { return localGhostOverride }
        if [.active, .paused].contains(owner.phase) { return !owner.presenceEnabled }
        return !presenceAccepted
    }

    private func toggleTrackRunner(_ runner: RoamNearbyRunner) {
        if trackedRunnerID == runner.id {
            returnToSelfTracking()
            return
        }
        withAnimation(CYMotion.resolve(CYMotion.snappy, reduceMotion: reduceMotion)) {
            trackedRunnerID = runner.id
            headingFollowEnabled = false
        }
        dockSelectionTick += 1
        if let lat = runner.latitude, let lng = runner.longitude {
            let region = MKCoordinateRegion(
                center: CLLocationCoordinate2D(latitude: lat, longitude: lng),
                latitudinalMeters: 500,
                longitudinalMeters: 500
            )
            withAnimation(CYMotion.resolve(CYMotion.smooth, reduceMotion: reduceMotion)) {
                mapCamera = .region(region)
            }
        }
    }

    private func returnToSelfTracking() {
        withAnimation(CYMotion.resolve(CYMotion.snappy, reduceMotion: reduceMotion)) {
            trackedRunnerID = nil
        }
        dockSelectionTick += 1
        withAnimation(CYMotion.resolve(CYMotion.smooth, reduceMotion: reduceMotion)) {
            mapCamera = .userLocation(followsHeading: headingFollowEnabled, fallback: .automatic)
        }
    }

    private func toggleGhostMode() {
        dockSelectionTick += 1
        if let toggle = presenceSwitch {
            let targetVisible = !owner.presenceEnabled
            withAnimation(CYMotion.resolve(CYMotion.snappy, reduceMotion: reduceMotion)) {
                localGhostOverride = !targetVisible
            }
            Task {
                let saved = await toggle(targetVisible)
                localGhostOverride = saved.map { !$0 }
            }
        } else {
            let nextGhost = !isGhostActive
            withAnimation(CYMotion.resolve(CYMotion.snappy, reduceMotion: reduceMotion)) {
                localGhostOverride = nextGhost
                presenceAccepted = !nextGhost
            }
        }
    }

    private func toggleTrackingMode() {
        if trackedRunnerID != nil {
            returnToSelfTracking()
            return
        }
        withAnimation(CYMotion.resolve(CYMotion.snappy, reduceMotion: reduceMotion)) {
            headingFollowEnabled.toggle()
        }
        dockSelectionTick += 1
        withAnimation(CYMotion.resolve(CYMotion.smooth, reduceMotion: reduceMotion)) {
            mapCamera = .userLocation(followsHeading: headingFollowEnabled, fallback: .automatic)
        }
    }

    private var floatingHUD: some View {
        VStack(spacing: CYDS.Space.x3) {
            floatingAlerts
            if owner.phase != .unavailable {
                if mistOn, owner.record != nil, [.active, .paused, .acquiring].contains(owner.phase) {
                    MistStatCard(mist: mist)
                } else if mistOn, owner.record == nil, [.ready, .locationDenied].contains(owner.phase), purposeAccepted {
                    MistPassportCard(mist: mist, canGo: !owner.busy && !goCommitted, onGo: commitGo)
                } else {
                    floatingStatCard
                }
                floatingGlassModeDock
                floatingControlDock
            }
        }
        .padding(.horizontal, CYDS.Space.pageX)
        .padding(.bottom, CYDS.Space.x2)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("roam.live.session")
    }

    /// V16 jacobrodri OLED dark liquid glass 3-button mode dock: 隐身 / 追踪 / 队伍.
    private var floatingGlassModeDock: some View {
        let trackingActive = trackedRunnerID != nil || headingFollowEnabled
        let squadActive = showTools || !runners.isEmpty
        return CYGlassMorphContainer {
            HStack(spacing: CYDS.Space.x6) {
                CYLiveGlassDockButton(
                    systemImage: isGhostActive ? "eye.slash.fill" : "eye.fill",
                    title: isGhostActive ? "roam.live.dock.ghost.on" : "roam.live.dock.ghost",
                    isActive: isGhostActive,
                    activeTone: CYDS.Tone.accent,
                    action: toggleGhostMode
                )
                .accessibilityIdentifier("roam.live.dock.ghost")

                CYLiveGlassDockButton(
                    systemImage: headingFollowEnabled ? "location.north.line.fill" : "location.fill",
                    title: trackedRunnerID != nil ? "roam.live.dock.tracking" : (headingFollowEnabled ? "roam.live.dock.leading" : "roam.live.dock.track"),
                    isActive: trackingActive,
                    activeTone: CYDS.Tone.link,
                    action: toggleTrackingMode
                )
                .accessibilityIdentifier("roam.live.dock.track")

                CYLiveGlassDockButton(
                    systemImage: "person.2.wave.2.fill",
                    title: runners.isEmpty ? "roam.live.dock.team" : "roam.live.dock.team.count \(runners.count)",
                    isActive: squadActive,
                    activeTone: CYDS.Tone.success,
                    action: {
                        dockSelectionTick += 1
                        showTools = true
                    }
                )
                .accessibilityIdentifier("roam.live.dock.squad")
            }
        }
        .frame(maxWidth: .infinity)
    }

    @ViewBuilder private var floatingAlerts: some View {
        if model.syncStatus.isOffline {
            CYStatusOfflineBanner(
                messageKey: RoamSyncStatusTracker.offlineKey,
                serious: true,
                onRetry: {
                    if owner.canRetryNearbyRead {
                        Task { await owner.retryNearbyRead() }
                    }
                }
            )
        }
        if owner.phase == .unavailable {
            VStack(alignment: .leading, spacing: CYDS.Space.x2) {
                Label("roam.live.notApproved", systemImage: "lock.shield")
                    .cyText(.bodyMedium)
                    .foregroundStyle(CYDS.Tone.text)
                Text("roam.live.notApprovedHint")
                    .cyText(.bodyCompact)
                    .foregroundStyle(CYDS.Tone.text2)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(CYDS.Space.x4)
            .background(CYDS.Tone.card.opacity(0.92), in: RoundedRectangle(cornerRadius: CYDS.Radius.sheet, style: .continuous))
            .cyGlass(in: RoundedRectangle(cornerRadius: CYDS.Radius.sheet, style: .continuous))
        } else {
            if [.ready, .locationDenied, .paused].contains(owner.phase), !purposeAccepted {
                consentCard
                    .padding(CYDS.Space.x4)
                    .background(CYDS.Tone.card.opacity(0.92), in: RoundedRectangle(cornerRadius: CYDS.Radius.sheet, style: .continuous))
                    .cyGlass(in: RoundedRectangle(cornerRadius: CYDS.Radius.sheet, style: .continuous))
            }
            if owner.phase == .locationDenied {
                VStack(alignment: .leading, spacing: CYDS.Space.x2) {
                    Label("roam.g1.location.denied", systemImage: "location.slash")
                        .cyText(.bodyMedium)
                        .foregroundStyle(CYDS.Tone.text)
                    Text("roam.g1.location.deniedHint")
                        .cyText(.bodyCompact)
                        .foregroundStyle(CYDS.Tone.text2)
                    Button("roam.g1.location.settings") {
                        if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
                    }
                    .buttonStyle(.cy(.secondary, .l))
                    .accessibilityIdentifier("roam.live.openSettings")
                    .accessibilityLabel(Text("roam.g1.location.settings"))
                    .accessibilityValue(Text("roam.g1.location.denied"))
                    .accessibilityHint(Text("roam.g1.location.deniedHint"))
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(CYDS.Space.x4)
                .background(CYDS.Tone.card.opacity(0.92), in: RoundedRectangle(cornerRadius: CYDS.Radius.sheet, style: .continuous))
                .cyGlass(in: RoundedRectangle(cornerRadius: CYDS.Radius.sheet, style: .continuous))
                .accessibilityIdentifier("roam.live.locationDenied")
            }
            if owner.phase == .recoveryRequired {
                VStack(alignment: .leading, spacing: CYDS.Space.x2) {
                    Label {
                        Text("roam.live.recoveryTitle").cyText(.bodyMedium).foregroundStyle(CYDS.Tone.text)
                    } icon: {
                        Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(CYColor.warningText)
                    }
                    Text("roam.live.recoveryHint")
                        .cyText(.bodyCompact)
                        .foregroundStyle(CYDS.Tone.text2)
                        .fixedSize(horizontal: false, vertical: true)
                    Button("roam.live.recover", systemImage: "arrow.clockwise") {
                        Task {
                            await SessionOfflineSyncModel.shared.performWriteOptIn(
                                environmentSession: offlineWriteSession.session,
                                routes: ["/api/roam/reveal", "/api/compliance/consents"]
                            ) {
                                if owner.record == nil { owner.prepare() }
                                await owner.recover()
                            }
                        }
                    }
                    .buttonStyle(.cy(.primary, .l))
                    .disabled(owner.busy)
                    .accessibilityIdentifier("roam.live.recover")
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(CYDS.Space.x4)
                .background(CYDS.Tone.card.opacity(0.92), in: RoundedRectangle(cornerRadius: CYDS.Radius.sheet, style: .continuous))
                .cyGlass(in: RoundedRectangle(cornerRadius: CYDS.Radius.sheet, style: .continuous))
                .accessibilityElement(children: .contain)
                .accessibilityIdentifier("roam.live.recoveryCard")
            }
            if let error = owner.error {
                Label {
                    Text(errorText(error)).cyText(.bodyCompact).foregroundStyle(CYDS.Tone.text)
                } icon: {
                    Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(CYColor.warningText)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, CYDS.Space.x4)
                .padding(.vertical, CYDS.Space.x3)
                .background(CYDS.Tone.card.opacity(0.92), in: RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous))
                .cyGlass(in: RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous))
                .accessibilityIdentifier("roam.live.error")
            }
        }
    }

    private var floatingStatCard: some View {
        let active = owner.phase == .active
        let coverage = RoamLiveCoveragePresentation(controller: owner)
        let turfValue = coverage.percentage.map { "\($0)%" } ?? "—"
        let distanceLabel: LocalizedStringKey = LocaleDisplay.usesMiles(locale) ? "unit.mile.abbr" : "roam.live.stat.distance"
        return VStack(spacing: CYDS.Space.x3) {
            HStack(alignment: .center, spacing: CYDS.Space.x2) {
                Circle()
                    .fill(active ? CYDS.Tone.success : CYDS.Tone.text2)
                    .frame(width: 8, height: 8)
                    .accessibilityHidden(true)
                Text(active ? "roam.live.goal" : phaseText)
                    .cyText(owner.phase == .paused ? .bodyMedium : .label)
                    .foregroundStyle(owner.phase == .paused || active ? CYDS.Tone.text : CYDS.Tone.text2)
                    .lineLimit(1)
                    .accessibilityAddTraits(owner.phase == .paused ? .isHeader : [])
                    .accessibilityIdentifier("roam.live.phase")
                Spacer(minLength: CYDS.Space.x2)
                if active {
                    TimelineView(.animation(minimumInterval: 5, paused: !active)) { context in
                        let still = idle.isIdle(at: context.date)
                        Label {
                            Text(still ? "roam.live.idle" : phaseText).cyText(.caption)
                        } icon: {
                            Image(systemName: still ? "mappin" : roamPhase.statusSymbol)
                                .symbolEffect(.bounce, value: revealTick)
                                .accessibilityHidden(true)
                        }
                        .foregroundStyle(CYDS.Tone.text2)
                        .accessibilityIdentifier("roam.live.statusTag")
                    }
                }
                Button { howToShown = true } label: {
                    Image(systemName: "info.circle")
                        .cyText(.label)
                        .foregroundStyle(CYDS.Tone.text2)
                        .frame(minWidth: CYDS.Size.touch, minHeight: CYDS.Size.touch)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(G8JR.text("g8jr.hud.rules"))
                .accessibilityIdentifier("roam.live.hud.rules")
            }

            Divider()

            TimelineView(.animation(minimumInterval: RoamLiveTick.interval(reduceMotion: reduceMotion), paused: owner.phase != .active || !owner.foreground)) { _ in
                let elapsedSeconds = owner.record == nil ? nil : owner.localForegroundElapsedSeconds
                let elapsedText = elapsedSeconds.map { RoamLiveElapsedCopy(locale: Locale(identifier: "en")).value(seconds: $0) } ?? "—"
                HStack(spacing: 0) {
                    floatingStatCell(value: elapsedText, label: "roam.live.stat.time")
                        .accessibilityIdentifier("roam.live.foregroundElapsed")
                    Divider().frame(height: 28)
                    floatingStatCell(value: turfValue, label: "roam.live.stat.turf")
                        .accessibilityIdentifier("roam.live.localCoverage")
                    Divider().frame(height: 28)
                    floatingStatCell(value: hudDistance, label: distanceLabel)
                        .accessibilityIdentifier("roam.live.distance")
                }
            }
        }
        .padding(.horizontal, CYDS.Space.x4)
        .padding(.vertical, CYDS.Space.x3)
        .background(CYDS.Tone.card.opacity(0.88), in: RoundedRectangle(cornerRadius: CYDS.Radius.sheet, style: .continuous))
        .cyGlass(in: RoundedRectangle(cornerRadius: CYDS.Radius.sheet, style: .continuous))
    }

    private func floatingStatCell(value: String, label: LocalizedStringKey) -> some View {
        VStack(spacing: CYDS.Space.x1) {
            Text(verbatim: value)
                .cyText(.numericTitle, monospacedDigit: true)
                .foregroundStyle(CYDS.Tone.text)
                .contentTransition(.numericText())
                .cyMotion(.snappy, value: value)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
            Text(label)
                .cyText(.caption)
                .foregroundStyle(CYDS.Tone.text2)
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(label))
        .accessibilityValue(Text(verbatim: value))
    }

    private var floatingControlDock: some View {
        let canStart = [.ready, .locationDenied, .paused].contains(owner.phase)
        let showsPause = owner.phase == .active
        // Mist v2: 出发 lives on the passport card (one primary action).
        let showsStart = canStart && owner.record == nil && purposeAccepted && !mistOn
        let showsResume = canStart && owner.record != nil && owner.record?.finishRequested == false
        let canFinish = [.active, .paused].contains(owner.phase) && owner.record != nil
        return HStack(spacing: CYDS.Space.x4) {
            dockCircleButton(systemImage: "ellipsis", title: "更多") {
                sessionDetent = .medium
                sessionSheetShown = true
            }
            .accessibilityIdentifier("roam.live.more")

            Spacer(minLength: 0)

            HStack(spacing: CYDS.Space.x3) {
                if showsPause {
                    Button { owner.pause() } label: {
                        Label("roam.live.pause", systemImage: "pause.fill")
                            .cyText(.button)
                            .foregroundStyle(CYDS.Tone.onAccent)
                            .padding(.horizontal, CYDS.Space.x6)
                            .frame(minHeight: CYDS.Size.button)
                            .background(CYDS.Tone.accent, in: Capsule(style: .continuous))
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("roam.live.pause")
                } else if showsStart {
                    Button { commitGo() } label: {
                        Label("roam.w208.intro.start", systemImage: "figure.walk")
                            .cyText(.button)
                            .foregroundStyle(CYDS.Tone.onAccent)
                            .padding(.horizontal, CYDS.Space.x6)
                            .frame(minHeight: CYDS.Size.button)
                            .background(CYDS.Tone.accent, in: Capsule(style: .continuous))
                    }
                    .buttonStyle(.plain)
                    .disabled(owner.busy || goCommitted)
                    .accessibilityIdentifier("roam.live.start")
                } else if showsResume {
                    Button {
                        Task {
                            await SessionOfflineSyncModel.shared.performWriteOptIn(
                                environmentSession: offlineWriteSession.session,
                                routes: ["/api/roam/reveal", "/api/compliance/consents"]
                            ) {
                                await owner.resume(purposeAccepted: purposeAccepted, presenceAccepted: presenceAccepted)
                            }
                        }
                    } label: {
                        Label("roam.live.resume", systemImage: "play.fill")
                            .cyText(.button)
                            .foregroundStyle(CYDS.Tone.onAccent)
                            .padding(.horizontal, CYDS.Space.x6)
                            .frame(minHeight: CYDS.Size.button)
                            .background(CYDS.Tone.accent, in: Capsule(style: .continuous))
                    }
                    .buttonStyle(.plain)
                    .disabled(!purposeAccepted || owner.busy)
                    .accessibilityIdentifier("roam.live.resume")
                }

                if canFinish {
                    // MP pages/roam `onCenterHoldStart`: hold 3 s to end, release to cancel. The hold is the
                    // confirmation; VoiceOver, Switch Control and Reduce Motion open the confirm sheet instead.
                    CYHoldToEnd(
                        progress: $finishHold,
                        enabled: !owner.busy,
                        accessibilityLabel: Text("roam.live.finish"),
                        accessibilityHint: Text("roam.live.finish.hold"),
                        onConfirmFallback: { confirmFinish = true },
                        onComplete: { Task { await owner.finish() } }
                    ) { phase in
                        Image(systemName: "flag.checkered")
                            .cyText(.bodyMedium)
                            .foregroundStyle(phase == .completed ? CYDS.Tone.onMedia : CYDS.Tone.danger)
                            .frame(width: CYDS.Size.button, height: CYDS.Size.button)
                            .background(phase == .completed ? CYDS.Tone.danger : CYDS.Tone.card.opacity(0.88), in: Circle())
                            .cyGlass(in: Circle())
                            .accessibilityLabel(Text("roam.live.finish"))
                            .overlay { CYHoldToEndRing(progress: finishHold, completed: phase == .completed) }
                            .overlay(alignment: .top) {
                                if phase == .holding || phase == .hint {
                                    Text(phase == .holding ? LocalizedStringKey("cy.holdEnd.release") : LocalizedStringKey("roam.live.finish.hold"))
                                        .cyText(.caption)
                                        .foregroundStyle(CYDS.Tone.text)
                                        .lineLimit(1)
                                        .fixedSize()
                                        .padding(.horizontal, CYDS.Space.x3)
                                        .padding(.vertical, CYDS.Space.x1)
                                        .background(CYDS.Tone.card.opacity(0.88), in: Capsule(style: .continuous))
                                        .alignmentGuide(.top) { $0[.bottom] + CYDS.Space.x3 }
                                        .transition(.opacity)
                                        .accessibilityHidden(true)
                                }
                            }
                            .cyMotion(.snappy, value: phase)
                    }
                    .accessibilityIdentifier("roam.live.finish")
                }
            }

            Spacer(minLength: 0)

            dockCircleButton(systemImage: "camera.fill", title: "roam.live.dock.camera") {
                let nearestName = owner.places.first?.name
                checkin = RoamCheckinTarget(place: (nearestName?.isEmpty == false) ? nearestName : nil, at: Date())
            }
            .accessibilityIdentifier("roam.live.camera")
        }
        .padding(.horizontal, CYDS.Space.x2)
    }

    private func dockCircleButton(systemImage: String, title: LocalizedStringKey, action: @escaping () -> Void) -> some View {
        CYLiveGlassDockButton(
            systemImage: systemImage,
            title: title,
            isActive: false,
            activeTone: CYDS.Tone.accent
        ) {
            dockSelectionTick += 1
            action()
        }
    }

    private var sessionList: some View {
        List {
            // MP P-32 strip: on the live map while no shop strip / topic sheet is open; an empty read shows nothing.
            if let liveCards, topicShop == nil, [.ready, .acquiring, .active, .paused].contains(owner.phase) {
                RoamLiveCardsSection(feed: liveCards)
            }
            officialArrivalSection
            if offlineExample { RoamExperienceNotice(offline: true) }
            if model.syncStatus.isOffline {
                Section {
                    CYStatusOfflineBanner(
                        messageKey: RoamSyncStatusTracker.offlineKey,
                        serious: true,
                        onRetry: {
                            if owner.canRetryNearbyRead {
                                Task { await owner.retryNearbyRead() }
                            }
                        }
                    )
                }
                .listRowBackground(Color.clear)
                .listRowInsets(EdgeInsets(top: 4, leading: 0, bottom: 4, trailing: 0))
            }
            // Mini-program pcard (goal line, then 用时 / 地盘 / 距离): the HUD now sits over the map (ROAM-4).
            if owner.phase == .unavailable {
                Section {
                    Label("roam.live.notApproved", systemImage: "lock.shield")
                    Text("roam.live.notApprovedHint").cyText(.body).foregroundStyle(.secondary)
                }
            } else {
                status
                if let medals = RoamFinishedMedalsPresentation(controller: owner) {
                    RoamFinishedMedalsSection(presentation: medals)
                }
                if let story = RoamFinishedStoryPresentation(controller: owner) {
                    RoamFinishedStorySection(presentation: story)
                }
                if let track = owner.finishedRouteTrack {
                    RoamLiveRouteOverviewSection(track: track, paused: false, finished: true)
                }
                if owner.canContinueUnstartedRoam {
                    // MP pages/roam/index.js:1775 recovery line + wxml:931 继续本次探索 (G8 R).
                    Section {
                        G8JR.text("g8jr.unstarted.note").cyText(.bodyCompact).foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                            .accessibilityIdentifier("roam.unstarted.note")
                        Button { owner.continueUnstartedRoam() } label: {
                            Label { G8JR.text("g8jr.unstarted.continue") } icon: { Image(systemName: "arrow.uturn.backward") }
                        }
                            .accessibilityIdentifier("roam.unstarted.continue")
                    }
                }
                if owner.phase == .finished, let saved = owner.completedHistory, model.finishedHistory.identity != nil {
                    Section("roam.finishedHistory.title") {
                        NavigationLink {
                            RoamHistoryDetailView(reader: model.finishedHistory, timestamp: saved.timestamp)
                        } label: {
                            Label("roam.finishedHistory.thisWalk", systemImage: "book.closed")
                        }.accessibilityIdentifier("roam.finishedHistory.record.open")
                        NavigationLink {
                            RoamHistoryView(reader: model.finishedHistory)
                        } label: {
                            Label("roam.experience.history", systemImage: "clock.arrow.circlepath")
                        }.accessibilityIdentifier("roam.finishedHistory.history.open")
                    }
                }
                if [.ready, .locationDenied, .paused].contains(owner.phase) {
                    Section {
                        if !purposeAccepted { consentCard }
                        if owner.phase == .locationDenied {
                            VStack(alignment: .leading, spacing: 6) {
                                // MP pages/roam: toast 未授权定位，无法开启实时漫游 + 需要定位权限 modal (在设置里允许… / 去设置).
                                Label("roam.g1.location.denied", systemImage: "location.slash").cyText(.bodyMedium)
                                Text("roam.g1.location.deniedHint").cyText(.bodyCompact).foregroundStyle(.secondary)
                                Button("roam.g1.location.settings") {
                                    if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
                                }.frame(minHeight: 44).accessibilityIdentifier("roam.live.openSettings")
                                    .accessibilityLabel(Text("roam.g1.location.settings"))
                                    .accessibilityValue(Text("roam.g1.location.denied"))
                                    .accessibilityHint(Text("roam.g1.location.deniedHint"))
                            }.accessibilityIdentifier("roam.live.locationDenied")
                        }
                        if owner.presenceAvailable {
                            Toggle("roam.live.presenceConsent", isOn: $presenceAccepted)
                        }
                    } footer: {
                        // Disclosure of what nearby players see; kept because it is a consent.
                        if owner.presenceAvailable { Text("roam.live.presencePrivacy") }
                    }
                }
                if owner.phase == .active {
                    if owner.continuesInBackground {
                        // OWN-D-07: say plainly that location keeps running after Home, and how to stop it.
                        Section {
                            Label("roam.live.backgroundLocationOn", systemImage: "location.fill")
                                .cyText(.bodyMedium).foregroundStyle(CYColor.textPrimary)
                            Text("roam.live.backgroundLocationHint").cyText(.bodyCompact).foregroundStyle(CYColor.textSecondary)
                        }
                        .accessibilityElement(children: .combine)
                        .accessibilityIdentifier("roam.live.backgroundLocation")
                    }
                    Section {
                        Label(owner.presenceEnabled ? "roam.live.presenceOn" : "roam.live.presenceOff",
                              systemImage: owner.presenceEnabled ? "person.wave.2" : "person.crop.circle")
                        if owner.presenceError { Text("roam.live.presenceFailed").foregroundStyle(.secondary) }
                    }
                    if let memory = owner.placeMemory {
                        RoamPlaceMemorySection(placeName: memory.placeName, text: memory.text) {
                            owner.dismissPlaceMemory(id: memory.id)
                        }
                        .onAppear {
                            MiniProgramAnalytics.track(analytics, "roam_poi_meaning_shown", bizType: "roam", pagePath: "/pages/roam/index")
                        }
                    }
                    nearby
                    trace
                }
                if owner.phase == .paused { trace }
                pauseAndBrowse
                if owner.phase == .recoveryRequired {
                    Section {
                        VStack(alignment: .leading, spacing: CYSpacing.xs) {
                            Label {
                                Text("roam.live.recoveryTitle").cyText(.bodyMedium)
                            } icon: {
                                Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(CYColor.warningText)
                            }
                            Text("roam.live.recoveryHint").cyText(.bodyCompact).foregroundStyle(.secondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .accessibilityElement(children: .combine)
                        .accessibilityIdentifier("roam.live.recoveryCard")
                        Button("roam.live.recover", systemImage: "arrow.clockwise") {
                            Task {
                                await SessionOfflineSyncModel.shared.performWriteOptIn(
                                    environmentSession: offlineWriteSession.session,
                                    routes: ["/api/roam/reveal", "/api/compliance/consents"]
                                ) {
                                    if owner.record == nil { owner.prepare() }
                                    await owner.recover()
                                }
                            }
                        }
                            .disabled(owner.busy).accessibilityIdentifier("roam.live.recover")
                    }
                }
            }
            CYScreenOfflineWriteSection(
                routes: ["/api/roam/reveal", "/api/compliance/consents"],
                session: offlineWriteSession.session
            )
            if let error = owner.error {
                Section {
                    Label { Text(errorText(error)) } icon: { Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(CYColor.warningText) }
                        .accessibilityIdentifier("roam.live.error")
                }
            }
        }
        .listStyle(.insetGrouped)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("roam.live.detailsSheet")
    }
    /// First GO only: one inline card instead of a toggle the player must find first. Agreeing records the consent and
    /// starts the roam through the same path as the Go button (location priming still comes first when undecided).
    private var consentCard: some View {
        VStack(alignment: .leading, spacing: CYSpacing.sm) {
            Label("roam.live.consentCard.title", systemImage: "location.fill").cyText(.bodyMedium)
            Text("roam.live.consentCard.body").cyText(.bodyCompact).foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            // PL-20 / PL-25 (HIG Privacy): one button that leads to the system location prompt.
            Button {
                purposeAccepted = true; storedPurposeAccepted = true
                if !owner.busy, owner.record == nil { beginStart() }
            } label: {
                // MP askConsent modal confirmText 同意并开启.
                Text("roam.g1.consent.accept").frame(maxWidth: .infinity)
            }
            .buttonStyle(.cy(.primary, .l, fullWidth: false))
            .disabled(owner.busy)
            .accessibilityIdentifier("roam.live.consent")
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("roam.live.consentCard")
    }
    private func beginStart() {
        if CLLocationManager().authorizationStatus == .notDetermined { showingLocationPriming = true; return }
        Task {
            await SessionOfflineSyncModel.shared.performWriteOptIn(
                environmentSession: offlineWriteSession.session,
                routes: ["/api/roam/reveal", "/api/compliance/consents"]
            ) {
                await owner.start(purposeAccepted: purposeAccepted, presenceAccepted: presenceAccepted)
            }
        }
    }
    private var sessionObservers: some View {
        // A ZStack keeps one identity: swapping in the report must not run the session's onDisappear (pause).
        ZStack {
            if let finishReport {
                RoamFinishReportView(report: finishReport, history: model.finishedHistory,
                                     onRetryEventReport: { Task { await retryOfficialEventReport() } },
                                     mistResult: mistOn ? mist.result : nil, mistModel: mistOn ? mist : nil)
            } else {
                sessionContent
            }
        }
        .onAppear {
            ActiveSessionStore.shared.setRoamScreenVisible(true)
            purposeAccepted = storedPurposeAccepted; owner.setForeground(scenePhase == .active); owner.prepare(); model.captureFinishAddress(); browse.appear()
        }
        .onDisappear { nearbyExpanded = true; browse.parentHidden(); owner.pause() }
        .onDisappear { ActiveSessionStore.shared.setRoamScreenVisible(false) }
        .modifier(MistSessionHooks(mist: mist, enabled: mistOn, phase: owner.phase, fix: owner.lastFix?.coordinate,
                                   places: owner.places, shopKeys: owner.record?.confirmedShops ?? [],
                                   poiIDs: owner.record?.confirmedPOIIDs ?? [], tiles: owner.record?.allTiles ?? [],
                                   scopeKey: owner.experienceScopeKey, locale: locale, reduceMotion: reduceMotion))
        .onChange(of: owner.phase) { previous, phase in
            // MP pages/roam/index.wxml:252 (owner, 2026-12-02): no opening layer; GO lands on the live map at once.
            if phase != .active { nearbyExpanded = true; idle.reset() }
            browse.retireIfStale(owner: owner, reader: currentBrowseReader)
        }
        .onChange(of: owner.lastFix) { _, fix in
            if owner.phase == .active, let fix { idle.update(fix.coordinate, at: fix.measuredAt) } else { idle.reset() }
            captureDemoCenterIfNeeded()
            if footprintHint == nil, !footprintDismissed { Task { await loadFootprintHint() } }
        }
        .onChange(of: owner.firstShopDiscovery?.id) { _, id in
            // First merchant discovery clears the footprint hint so it cannot return after the reward card closes.
            if id != nil { footprintDismissed = true; footprintHint = nil }
        }
        .task { await loadRoamMapParity() }
        .onChange(of: scenePhase) { _, value in
            if value != .active { browse.retire() }
            owner.setForeground(value == .active)
        }
        .onChange(of: owner.localBrowseIdentity) { _, _ in browse.retireIfStale(owner: owner, reader: currentBrowseReader) }
        .onChange(of: owner.record?.clientSessionKey) { _, _ in browse.retireIfStale(owner: owner, reader: currentBrowseReader) }
        .onChange(of: localHistoryReader?.identity) { _, _ in browse.retireIfStale(owner: owner, reader: currentBrowseReader) }
        .onChange(of: localHistoryReader.map { ObjectIdentifier($0) }) { _, _ in browse.retireIfStale(owner: owner, reader: currentBrowseReader) }
        .onChange(of: albumMetadataReader?.scope) { _, _ in browse.retireIfStale(owner: owner, reader: currentBrowseReader) }
        .onChange(of: albumMetadataReader.map { ObjectIdentifier($0) }) { _, _ in browse.retireIfStale(owner: owner, reader: currentBrowseReader) }
    }
    /// Split out of `body`: the closure made the modifier chain too large for the type checker.
    private func settledSessionChanged(_ id: Int?) {
        if id == nil {
            finishReport = nil
        } else {
            QuestWidgetBoardPublisher.roamHistory((try? model.finishedHistory.history()) ?? [])
            if var report = RoamFinishReport(controller: owner, history: model.finishedHistory) {
                report.currentAddress = model.finishAddress.text(chinese: AppLanguage.interfaceIsChinese(locale))
                finishReport = report
            } else {
                finishReport = nil
            }
        }
        // The finish already settled. This posts the in-memory tile times and does not change that outcome.
        if let id, let bundle = owner.settledSessionArchive, let upload = roamFinishedRecordsArchive,
           uploadedFinishedRecords.insert(id).inserted {
            Task { await upload(bundle) }
        }
        // Presentation only: the summary follows the existing settled-and-archived state; the queue dedupes a re-delivery
        // (key `roam:<server session id>`), so re-entering a finished walk never replays it.
        if id != nil, let celebrations, let payload = RoamSummaryCelebration.payload(owner, history: model.finishedHistory) {
            celebrations.enqueue(.roamSummary(payload))
            // A badge this walk earned shows after the summary, from the same queue.
            rewardBadgeCheck?.run()
        }
        if id != nil {
            let result = owner.settlement?.result
            MiniProgramAnalytics.track(analytics, "roam_finish", bizType: "roam",
                bizID: MiniProgramAnalytics.bizID(owner.completedHistory?.serverSessionID), pagePath: "/pages/roam/index",
                properties: ["shops": .integer(Int64(result?.sessionShops ?? 0)), "pois": .integer(Int64(result?.newPois ?? 0))])
        }
    }
    private func openGuide() { guideShown = true }
    private var guideContext: AIGuideContext {
        AIGuideContext(surface: .roam, place: owner.placeMemory?.placeName ?? fogMap?.area.label, stop: nil, nodeKind: nil, weather: nil)
    }
    // Split out of `body` so the type checker stays within its limit (body took ~2 s locally).
    private var sessionChrome: some View {
        sessionObservers
        // Design hand-off r1 PL-20: no tab bar during a session; the map and the session controls own the screen.
        .cyHideTabBar()
        // PL-20: a medium impact on pause and on resume.
        .cyHaptic(.impactMedium, trigger: owner.phase == .paused)
        .task(id: owner.phase) { await pulseWhileActive() }
        .modifier(G6RoamNPCPromptModifier(walking: roamPhase == .walking, finished: roamPhase == .finished, uniqueTiles: owner.record?.allTiles.count, sessionID: owner.record?.sessionID ?? 0, journal: guideJournal))
        .modifier(RoamGuideJournalFeed(journal: guideJournal, placeName: owner.placeMemory?.placeName, placeText: owner.placeMemory?.text,
                                       routeStory: owner.settlement?.result?.routeStory))
        // P-040: the settle moment is a system success haptic (the summary itself is the finish report).
        // cloud-1205: with the celebration queue mounted the summary plays the one success haptic itself.
        .sensoryFeedback(.success, trigger: celebrations == nil ? RoamSummaryCelebration.settledSessionID(owner) : nil) { old, new in new != nil && new != old }
        // MP `_triggerCelebration('checkin-success')` (pages/roam/index.js:4582): a confirmed shop check-in is a success haptic.
        .sensoryFeedback(.success, trigger: owner.record?.confirmedShops.count ?? 0, condition: CYHapticTransition.increased)
        .onChange(of: RoamSummaryCelebration.settledSessionID(owner), initial: true) { _, id in settledSessionChanged(id) }
    }
    var body: some View {
        sessionChrome
        .modifier(MistOverlays(mist: mist, enabled: mistOn && finishReport == nil, walking: owner.phase == .active,
                               blocked: sessionSheetShown || showTools || howToShown || checkin != nil || mapPick != nil))
        .onChange(of: mist.cameraFocus) { _, focus in mistPullBack(focus) }
        .overlay(alignment: .top) {
            if revealToastShown, !mistOn {
                CYRevealToast(percent: RoamLiveCoveragePresentation(controller: owner).percentage)
                    // a11y-dt: one-line toast over the live map; capped so it stays on screen at AX sizes.
                    .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                    .padding(.top, CYSpacing.sm)
                    .transition(reduceMotion ? .opacity : .cyRevealToast)
            }
        }
        .onChange(of: owner.record?.allTiles.count) { old, new in
            // Presentation only: a higher tile count than before means new ground; the toast follows it.
            guard let old, let new, new > old else { return }
            revealTick += 1
            withAnimation(reduceMotion ? CYMotion.fade : CYMotion.enter) { revealToastShown = true }
            revealToastTask?.cancel()
            revealToastTask = Task { @MainActor in
                try? await Task.sleep(for: .seconds(2.6))
                guard !Task.isCancelled else { return }
                withAnimation(CYMotion.resolve(CYMotion.smooth, reduceMotion: reduceMotion)) { revealToastShown = false }
            }
        }
        .background {
            RoamPausedBrowseLifetimeAnchor(presentation: browse).frame(width: 0, height: 0)
        }
        // Dark-only screen (light-mode 12-10): the live roam map; the finish report that replaces it is an ordinary page.
        .environment(\.colorScheme, finishReport == nil ? .dark : surroundingScheme)
        .preferredColorScheme(finishReport == nil ? .dark : nil)
    }
    /// Mist v2: a closed loop pulls the camera back to show the whole loop, then it follows the walker again.
    private func mistPullBack(_ focus: MistCameraFocus?) {
        guard mistOn, let focus, trackedRunnerID == nil else { return }
        let sw = focus.southWest, ne = focus.northEast
        let center = CLLocationCoordinate2D(latitude: (sw.lat + ne.lat) / 2, longitude: (sw.lng + ne.lng) / 2)
        let span = MKCoordinateSpan(latitudeDelta: abs(ne.lat - sw.lat) * 1.6 + 0.0008, longitudeDelta: abs(ne.lng - sw.lng) * 1.6 + 0.0008)
        CYMotion.animate(.smooth, reduceMotion: reduceMotion) { mapCamera = .region(MKCoordinateRegion(center: center, span: span)) }
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(CYMist.Time.loopCamera))
            guard trackedRunnerID == nil else { return }
            CYMotion.animate(.smooth, reduceMotion: reduceMotion) {
                mapCamera = .userLocation(followsHeading: headingFollowEnabled, fallback: .automatic)
            }
        }
    }
    private func pulseWhileActive() async {
        guard owner.phase == .active else { return }
        while !Task.isCancelled && owner.phase == .active {
            do { try await Task.sleep(for: .seconds(3)) } catch { return }
            // OWN-D-07.c: a walk holding background location keeps pulsing after Home; otherwise only in the foreground.
            guard !Task.isCancelled, scenePhase == .active || owner.continuesInBackground else { return }
            await owner.pulse()
        }
    }
    private var roamPhase: RoamPhase { RoamPhase(owner.phase) }
    /// Mini-program pcard as a system list section: the goal line with the phase, then 用时 / 地盘 / 距离 (公里)
    /// as `LabeledContent` rows. Built inline so every controller change redraws it.
    @ViewBuilder private var hud: some View {
        let active = owner.phase == .active
        // Design pass roam (P1/P2): one hero number (distance, rolling) and a quiet row for 用时 / 地盘 under it,
        // instead of three equal list rows. Same readings and identifiers as the MP pcard (用时 / 地盘 / 距离).
        Section {
            // i18n r1 locale: miles in the US, km in CN (same unit key as before).
            RoamLiveHeroDistance(value: hudDistance, unit: LocaleDisplay.usesMiles(locale) ? "unit.mile.abbr" : "roam.live.stat.distance", live: active)
                .accessibilityIdentifier("roam.live.distance")
            TimelineView(.animation(minimumInterval: RoamLiveTick.interval(reduceMotion: reduceMotion), paused: owner.phase != .active || !owner.foreground)) { _ in
                RoamLiveSecondaryStats(seconds: owner.record == nil ? nil : owner.localForegroundElapsedSeconds,
                                       coverage: RoamLiveCoveragePresentation(controller: owner))
            }
        } header: {
            HStack(alignment: .firstTextBaseline) {
                // P50: a paused walk changes the panel header itself (已暂停 as a headline), not just the icon.
                Text(active ? "roam.live.goal" : phaseText)
                    .font(owner.phase == .paused ? .headline : nil)
                    .foregroundStyle(owner.phase == .paused ? Color.primary : Color.secondary)
                    .accessibilityAddTraits(owner.phase == .paused ? .isHeader : [])
                    .accessibilityIdentifier("roam.live.phase")
                Spacer(minLength: 8)
                // PL-14: a labelled status, never a symbol alone. New ground bounces the symbol (P-040).
                // MP BL-02 maptip: 原地停留中 while walking (not paused) and under 3 m for 60 s; status only, no action.
                // Shown only while walking: in every other phase the header already says the phase (no 已暂停 … 已暂停).
                if active {
                    TimelineView(.animation(minimumInterval: 5, paused: !active)) { context in
                        let still = idle.isIdle(at: context.date)
                        Label {
                            Text(still ? "roam.live.idle" : phaseText)
                        } icon: {
                            Image(systemName: still ? "mappin" : roamPhase.statusSymbol)
                                .symbolEffect(.bounce, value: revealTick)
                                .accessibilityHidden(true)
                        }
                        .accessibilityIdentifier("roam.live.statusTag")
                    }
                }
                // MP pcard__rules (pages/roam/index.wxml:550): the info button on the goal row opens 怎么玩.
                Button { presentAfterDismissingSessionSheet { howToShown = true } } label: {
                    Image(systemName: "info.circle")
                        .frame(minWidth: CYSpacing.minTouchTarget, minHeight: CYSpacing.minTouchTarget)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(G8JR.text("g8jr.hud.rules"))
                .accessibilityIdentifier("roam.live.hud.rules")
            }
            .textCase(nil)
        }
    }
    private var hudDistance: String {
        guard let meters = owner.record?.distanceMeters, meters.isFinite, meters >= 0 else { return "—" }
        return LocaleDisplay.roadNumber(kilometers: meters / 1000, locale: locale).formatted(.number.precision(.fractionLength(1)).locale(locale))
    }
    /// Bottom bar of the session sheet. Every button keeps its identifier and controller call (P-040: system buttons,
    /// a tap on 开始 instead of hold-to-start).
    @ViewBuilder private var actionBar: some View {
        let canStart = [.ready, .locationDenied, .paused].contains(owner.phase)
        let showsPause = owner.phase == .active
        let showsStart = canStart && owner.record == nil && purposeAccepted
        let showsResume = canStart && owner.record != nil && owner.record?.finishRequested == false
        let canFinish = [.active, .paused].contains(owner.phase) && owner.record != nil
        if owner.phase != .unavailable && (showsPause || showsStart || showsResume || canFinish) {
            HStack(spacing: 12) {
                if showsPause {
                    Button { owner.pause() } label: {
                        Label("roam.live.pause", systemImage: "pause.fill").frame(maxWidth: .infinity, minHeight: CYSpacing.minTouchTarget)
                    }
                    .buttonStyle(.cy(.secondary, .l, fullWidth: false))
                    .accessibilityIdentifier("roam.live.pause")
                } else if showsStart {
                    // PL-20 / PL-25: 开始 appears only once location use is allowed. Before that the consent card's
                    // single 允许使用位置 button is the only primary on the screen.
                    Button { commitGo() } label: {
                        Label("roam.w208.intro.start", systemImage: "figure.walk")
                            .frame(maxWidth: .infinity, minHeight: CYSpacing.minTouchTarget)
                    }
                    .buttonStyle(.cy(.primary, .l, fullWidth: false))
                    .disabled(owner.busy || goCommitted)
                    .accessibilityIdentifier("roam.live.start")
                } else if showsResume {
                    Button {
                        Task {
                            await SessionOfflineSyncModel.shared.performWriteOptIn(
                                environmentSession: offlineWriteSession.session,
                                routes: ["/api/roam/reveal", "/api/compliance/consents"]
                            ) {
                                await owner.resume(purposeAccepted: purposeAccepted, presenceAccepted: presenceAccepted)
                            }
                        }
                    } label: {
                        Label("roam.live.resume", systemImage: "play.fill").frame(maxWidth: .infinity, minHeight: CYSpacing.minTouchTarget)
                    }
                    .buttonStyle(.cy(.primary, .l, fullWidth: false))
                    .disabled(!purposeAccepted || owner.busy).accessibilityIdentifier("roam.live.resume")
                }
                if canFinish {
                    // Same confirmation dialog and identifier; a secondary system button beside the primary one.
                    Button(role: .destructive) { presentAfterDismissingSessionSheet { confirmFinish = true } } label: {
                        Label("roam.live.finish", systemImage: "flag.checkered")
                            .frame(minHeight: CYSpacing.minTouchTarget)
                    }
                    .buttonStyle(.cy(.destructive, .l, fullWidth: false))
                    .disabled(owner.busy).accessibilityIdentifier("roam.live.finish")
                }
            }
            .padding(.horizontal).padding(.vertical, CYDS.Space.x2)
        }
    }
    /// 开始 tapped: start through the same path as before. A refused start re-enables the button.
    private func commitGo() {
        if CLLocationManager().authorizationStatus == .notDetermined {
            presentAfterDismissingSessionSheet { showingLocationPriming = true }
            return
        }
        goCommitted = true
        Task {
            await SessionOfflineSyncModel.shared.performWriteOptIn(
                environmentSession: offlineWriteSession.session,
                routes: ["/api/roam/reveal", "/api/compliance/consents"]
            ) {
                await owner.start(purposeAccepted: purposeAccepted, presenceAccepted: presenceAccepted)
            }
            if owner.phase != .active { goCommitted = false }
        }
    }
    @ViewBuilder private var pauseAndBrowse: some View {
        if owner.localBrowseIdentity != nil {
            Section {
                ForEach(RoamPausedBrowseKind.allCases, id: \.self) { kind in
                    let entryID = browse.entryID
                    let reader = browseReader(for: kind)
                    let context = RoamPausedBrowseContext.capture(kind: kind, owner: owner, reader: reader)
                    if let context {
                        Button {
                            presentAfterDismissingSessionSheet {
                                browse.open(context, entryID: entryID, owner: owner, reader: reader)
                            }
                        } label: {
                            Label(LocalizedStringKey(kind.titleKey), systemImage: kind.symbol)
                        }
                        .accessibilityIdentifier(kind.accessibilityID)
                    }
                }
            } header: { Text("roam.live.more") }
        }
    }
    @ViewBuilder private var status: some View {
        let settled = owner.settlement.map { $0.hasCompleteSettlement } ?? false
        if owner.busy || owner.record != nil || settled {
            Section {
                if owner.busy { CYSkeleton() }
                if let record = owner.record {
                    LabeledContent("roam.live.tiles", value: String(record.allTiles.count - record.pendingTiles.count))
                    if !record.pendingTiles.isEmpty { LabeledContent("roam.live.pendingTiles", value: String(record.pendingTiles.count)) }
                    if owner.pendingActionCount > 0 { Text("roam.live.unknownVisit").foregroundStyle(.secondary) }
                }
                if let fact = owner.settlement, fact.hasCompleteSettlement,
                   let totalXp = fact.result?.totalXp, let sessionShops = fact.result?.sessionShops {
                    LabeledContent("roam.live.confirmedXP", value: String(totalXp))
                    LabeledContent("roam.live.confirmedShops", value: String(sessionShops))
                    if owner.phase != .finished { Text("roam.live.archivePending").foregroundStyle(.secondary) }
                }
            } header: { Text("roam.live.sessionStatus") }
        }
    }
    private var phaseText: LocalizedStringKey {
        switch owner.phase {
        case .ready: return "roam.live.ready"
        case .acquiring: return "roam.live.acquiring"
        case .active: return "roam.live.active"
        case .paused: return "roam.live.paused"
        case .recovering, .recoveryRequired: return "roam.live.needsRecovery"
        case .finishing: return "roam.live.finishing"
        case .finished: return "roam.live.finished"
        case .locationDenied: return "roam.live.locationProblem"
        case .unavailable: return "roam.live.notApproved"
        }
    }
    @ViewBuilder private var trace: some View {
        if let track = owner.currentRouteTrack, owner.phase == .paused || track.count > 1 {
            RoamLiveRouteOverviewSection(track: track, paused: owner.phase == .paused)
        }
    }
    private var shopVisitorSources: [RoamPlayerExtrasService.VisitorSource] {
        owner.registeredShops.prefix(8).map { RoamPlayerExtrasService.VisitorSource(sourceType: 2, sourceID: $0.id) }
    }
    @ViewBuilder private var nearby: some View {
        nearbySection
            .task(id: shopVisitorSources) {
                guard let socialCapabilities, !shopVisitorSources.isEmpty else { return }
                await shopVisitors.load(shopVisitorSources, client: socialCapabilities.client)
            }
    }
    @ViewBuilder private var nearbySection: some View {
        Section("roam.live.nearby") {
            if owner.nearbyReadFailed {
                // ds-consistency r3 run 70: kit section failure (which reads failed, then the shared hint).
                CYSectionFailure(detail: Text("roam.liveRead.failed")) {
                    VStack(alignment: .leading, spacing: CYSpacing.xs) {
                        if owner.placesReadError != nil {
                            Text("roam.liveRead.placesFailed")
                                .accessibilityIdentifier("roam.liveRead.placesFailed")
                        }
                        if owner.registeredShopsReadError != nil {
                            Text("roam.liveRead.shopsFailed")
                                .accessibilityIdentifier("roam.liveRead.shopsFailed")
                        }
                    }
                } actions: {
                    if owner.canRetryNearbyRead {
                        Button("action.retry") { Task { await owner.retryNearbyRead() } }
                            .accessibilityIdentifier("roam.liveRead.retry")
                    }
                }
                .accessibilityIdentifier("roam.liveRead.failed")
            } else if owner.places.isEmpty && owner.registeredShops.isEmpty {
                Text("roam.live.noPlaces").foregroundStyle(.secondary)
            }
            if !owner.places.isEmpty || !owner.registeredShops.isEmpty {
                RoamNearbyVisibilityButton(expanded: $nearbyExpanded)
            }
            ForEach(owner.registeredShops) { shop in
                if nearbyExpanded || owner.busy || owner.error != nil || owner.registeredShopUnresolved(shop) || owner.registeredShopConfirmed(shop) {
                    VStack(alignment: .leading, spacing: 8) {
                        if shop.addressName.isEmpty { Text("roam.unnamed").cyText(.cardTitle) } else { Text(verbatim: shop.addressName).cyText(.cardTitle) }
                        goHereButton(name: liveShopName(shop), identifier: "shop.\(shop.id)") { goToShop(shop) }
                        if let meters = shop.distance, meters.isFinite, meters > 0 {
                            Text("roam.live.topic.meters \(Int(meters.rounded()))").cyText(.meta).foregroundStyle(.secondary)
                                .accessibilityIdentifier("roam.live.shop.distance")
                        }
                        RoamShopVisitorsStack(source: RoamPlayerExtrasService.VisitorSource(sourceType: 2, sourceID: shop.id),
                                              visitors: shopVisitors.visitors[RoamPlayerExtrasService.VisitorSource(sourceType: 2, sourceID: shop.id)])
                        if let topic = RoamLiveTopicShop(shop: shop), roamGap != nil {
                            Button { presentAfterDismissingSessionSheet { topicShop = topic } } label: {
                                Label("roam.live.topic.entry", systemImage: "map")
                            }
                            .buttonStyle(.cy(.text, .l, fullWidth: false))
                            .accessibilityIdentifier("roam.live.topic.entry")
                        }
                        if owner.registeredShopUnresolved(shop) { Text("roam.live.unknownVisit").cyText(.meta) }
                        // MP wxml:460 visit card (checkinOk): 打卡成功 · 可拍照留邮票.
                        else if owner.registeredShopConfirmed(shop) { Label { G8JR.text("g8jr.shop.checkedIn") } icon: { Image(systemName: "checkmark.circle") } }
                        else {
                            Button("roam.live.visitShop") {
                                Task {
                                    await owner.visitRegisteredShop(shop)
                                    if owner.registeredShopConfirmed(shop) {
                                        let target = RoamCheckinTarget(place: shop.addressName.isEmpty ? nil : shop.addressName, at: Date())
                                        presentAfterDismissingSessionSheet { checkin = target }
                                    }
                                }
                            }
                                .buttonStyle(.cy(.text, .l, fullWidth: false))
                                .disabled(owner.busy || owner.registeredShopGap(shop) != 0)
                            if let gap = owner.registeredShopGap(shop), gap > 0 { Text("roam.g1.checkin.far \(gap)").cyText(.meta).foregroundStyle(.secondary) }
                        }
                    }.padding(.vertical, CYDS.Space.x1)
                }
            }
            ForEach(mapPlaces) { place in
                if nearbyExpanded || owner.busy || owner.error != nil || owner.actionUnresolved(place, shop: false) || owner.actionUnresolved(place, shop: true)
                    || owner.actionConfirmed(place, shop: false) || owner.actionConfirmed(place, shop: true) {
                    VStack(alignment: .leading, spacing: 8) {
                        RoamTitle(place.name).cyText(.cardTitle)
                        if place.isDemoBrowse {
                            demoPlaceFacts(place)
                        } else {
                        if selectedPlaceID == place.id {
                            RoamLivePlaceCardFacts(place: place, showsBody: owner.merchantDescription(for: place) == nil, distanceMeters: placeDistance(place))
                        }
                        if let text = owner.merchantDescription(for: place) {
                            RoamLiveMerchantDescriptionRow(text: text)
                        }
                        arrivalButton(place, shop: false)
                        if place.type == 2 { arrivalButton(place, shop: true) }
                        if selectedPlaceID == place.id {
                            placeCardActions(place)
                        }
                        }
                    }.padding(.vertical, CYDS.Space.x1)
                }
            }
        }
    }
    /// Server places plus dev seeds offset from the player (`_initWorld` `P(x, y)`), only while `roamDemoPois` is on.
    private var mapPlaces: [RoamPlace] {
        guard demoPinsEnabled, let center = demoCenter else { return owner.places }
        let existing = Set(owner.places.map(\.id))
        return owner.places + RoamDemoPins.places(around: center).filter { !existing.contains($0.id) }
    }
    private func captureDemoCenterIfNeeded() {
        guard demoPinsEnabled, demoCenter == nil, let center = playerMapCoordinate else { return }
        demoCenter = center
    }
    private var playerMapCoordinate: RoamCoordinate? {
        guard let point = weatherPoint else { return nil }
        return RoamCoordinate(latitude: point.latitude, longitude: point.longitude)
    }
    /// MP nearby banner (`NEAR_M` 80): a merchant this close shows the banner and takes the prompt slot.
    private var nearbyMerchantWithinBanner: Bool {
        guard let here = playerMapCoordinate else { return false }
        if owner.registeredShops.contains(where: { shop in
            guard let point = shop.coordinate else { return false }
            return RoamExperienceMath.distanceMeters(here, point) <= 80
        }) { return true }
        return mapPlaces.contains { place in
            guard place.type == 2, let point = place.coordinate else { return false }
            return RoamExperienceMath.distanceMeters(here, point) <= 80
        }
    }
    /// Nearest undismissed demo merchant inside the banner radius. The card says 仅浏览 and 演示点 · 非真实商家.
    private var demoMerchantBanner: RoamPlace? {
        guard let here = playerMapCoordinate else { return nil }
        return mapPlaces
            .filter { place in
                guard place.isDemoBrowse, place.type == 2, !dismissedDemoBanners.contains(place.id), let point = place.coordinate else { return false }
                return RoamExperienceMath.distanceMeters(here, point) <= 80
            }
            .min { lhs, rhs in
                let left = lhs.coordinate.map { RoamExperienceMath.distanceMeters(here, $0) } ?? .greatestFiniteMagnitude
                let right = rhs.coordinate.map { RoamExperienceMath.distanceMeters(here, $0) } ?? .greatestFiniteMagnitude
                return left < right
            }
    }
    /// Footprint card only when its prompt slot wins. The circle stays while the hint is showing.
    private var showsFootprintCard: Bool {
        guard footprintHint != nil, !footprintDismissed else { return false }
        if checkin != nil { return false }
        if owner.firstShopDiscovery != nil { return false }
        if officialArrival != nil, officialHandoff.target != nil { return false }
        if nearbyMerchantWithinBanner { return false }
        return true
    }
    @ViewBuilder private func demoMerchantBannerCard(_ place: RoamPlace) -> some View {
        VStack(alignment: .leading, spacing: CYSpacing.xs) {
            HStack(alignment: .firstTextBaseline) {
                Text(verbatim: place.name).cyText(.label)
                Spacer(minLength: CYSpacing.sm)
                Text("roam.demo.browseOnly").cyText(.meta)
                Button { dismissedDemoBanners.insert(place.id) } label: { Image(systemName: "xmark").accessibilityHidden(true) }
                    .accessibilityLabel(Text("roam.demo.bannerClose"))
                    .accessibilityIdentifier("roam.live.demoBanner.close")
            }
            Text("roam.demo.merchantBanner").cyText(.meta).foregroundStyle(.secondary)
        }
        .padding(CYSpacing.sm)
        .frame(maxWidth: .infinity, alignment: .leading)
        .cyGlass(in: RoundedRectangle(cornerRadius: CYRadius.md, style: .continuous))
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("roam.live.demoBanner")
    }
    @ViewBuilder private func footprintEdgeCard(_: RoamFootprintHint) -> some View {
        VStack(alignment: .leading, spacing: CYSpacing.xs) {
            HStack {
                Text("roam.footprintEdge.title").cyText(.label)
                Spacer(minLength: CYSpacing.sm)
                Button {
                    footprintDismissed = true
                    footprintHint = nil
                } label: { Image(systemName: "xmark").accessibilityHidden(true) }
                    .accessibilityLabel(Text("roam.footprintEdge.close"))
                    .accessibilityIdentifier("roam.live.footprintEdge.close")
            }
            Text("roam.footprintEdge.body").cyText(.bodyCompact).foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(CYSpacing.sm)
        .frame(maxWidth: .infinity, alignment: .leading)
        .cyGlass(in: RoundedRectangle(cornerRadius: CYRadius.md, style: .continuous))
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("roam.live.footprintEdge")
    }
    /// Demo row: 仅浏览 replaces check-in. Merchants also get 去这儿, which only recenters (a seed has no roam id).
    @ViewBuilder private func demoPlaceFacts(_ place: RoamPlace) -> some View {
        if place.type == 2 { Text("roam.demo.merchantBanner").cyText(.meta) }
        Text("roam.demo.browseOnly").cyText(.meta)
        if selectedPlaceID == place.id {
            Text("roam.demo.browseCaption").cyText(.caption).foregroundStyle(CYColor.warningText)
            Text("roam.demo.checkInBlocked").cyText(.meta).foregroundStyle(.secondary)
        }
        if place.type == 2 {
            goHereButton(name: place.name, identifier: "demo.\(place.id)") { goToDemoMerchant(place) }
        }
    }
    @ViewBuilder private func goHereButton(name: String, identifier: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text("roam.goHere")
        }
        .buttonStyle(.cy(.text, .l, fullWidth: false))
        .accessibilityLabel(Text("roam.goHere.a11y \(name)"))
        .accessibilityIdentifier("roam.live.goHere.\(identifier)")
    }
    /// MP `onShopStripGo`: close the strip, open the place when the pin carries a roam id, otherwise move the map there.
    private func goToShop(_ shop: RoamRouteNode) {
        nearbyExpanded = false
        if let nodeID = shop.nodeId, nodeID > 0, let place = owner.places.first(where: { $0.id == nodeID }) {
            mapPick = .place(place.id)
            selectedPlaceID = place.id
            sessionDetent = .medium
            sessionSheetShown = true
            nearbyExpanded = true
            return
        }
        if let point = shop.coordinate { recenter(on: point) }
    }
    /// A demo merchant has no `_roamId`, so 去这儿 only moves the map and closes the strip.
    private func goToDemoMerchant(_ place: RoamPlace) {
        nearbyExpanded = false
        if let point = place.coordinate { recenter(on: point) }
    }
    private func recenter(on coordinate: RoamCoordinate) {
        let center = CLLocationCoordinate2D(latitude: coordinate.latitude, longitude: coordinate.longitude)
        let region = MKCoordinateRegion(center: center, latitudinalMeters: 600, longitudinalMeters: 600)
        if reduceMotion { mapCamera = .region(region) } else { withAnimation(CYMotion.smooth) { mapCamera = .region(region) } }
    }
    private func loadRoamMapParity() async {
        if let featureFlags {
            let flags = await featureFlags()
            applyRoamFlags(flags)
            // `app.loadFeatureFlags` can arrive after the map. One short retry, then stay silent.
            if !footprintEdgeEnabled {
                try? await Task.sleep(for: .milliseconds(1200))
                guard !Task.isCancelled else { return }
                applyRoamFlags(await featureFlags())
            }
        }
        captureDemoCenterIfNeeded()
        await loadFootprintHint()
    }
    private func applyRoamFlags(_ flags: LaunchFeatureFlags) {
        #if DEBUG
        demoPinsEnabled = flags.isOn("roamDemoPois")
        #else
        demoPinsEnabled = false
        #endif
        footprintEdgeEnabled = flags.isOn("roamNpcEvent")
    }
    /// `buildFootprintHint`: latest saved track edge, current fix is only the validity gate, empty tiles stay silent.
    private func loadFootprintHint() async {
        guard footprintEdgeEnabled, !footprintDismissed, let current = playerMapCoordinate else {
            if !footprintEdgeEnabled || playerMapCoordinate == nil { footprintHint = nil }
            return
        }
        let records = (try? localHistoryReader?.history()) ?? []
        var revealed = Set<String>()
        if let reader = tileMemoryReader ?? localHistoryReader {
            var after = 0
            for _ in 0..<4 {
                guard let page = try? await reader.tilePage(afterID: after, limit: 2000) else { break }
                revealed.formUnion(page.tiles)
                if !page.hasMore || page.nextAfterId <= after { break }
                after = page.nextAfterId
            }
        }
        guard !Task.isCancelled, !footprintDismissed else { return }
        footprintHint = RoamFootprintHint.build(records: records, current: current, revealedTiles: revealed)
    }
    /// MP paceCard actions after 确认到点 / 已到达 (pages/roam/index.wxml:412-413): 开始挑战 (city nodes) → 导航 (has a point).
    /// A demo pin hides both (`!paceCard.demo` on 导航; seeds have no challenge).
    @ViewBuilder private func placeCardActions(_ place: RoamPlace) -> some View {
        if place.isDemoBrowse { EmptyView() }
        else if place.type == 1, let challenge = discoverDestinations?.challenge {
            NavigationLink { challenge(place.id) } label: {
                Label("nativeR2.mapHome.card.challenge", systemImage: "flag.checkered")
            }
            .accessibilityIdentifier("roam.live.place.challenge")
        }
        if !place.isDemoBrowse, let point = place.coordinate, let makeMaps = discoverDestinations?.makeExternalMaps, let scope = discoverDestinations?.mapsScope {
            PlatformExternalMapHost(destination: .init(name: place.name, address: place.address, latitude: point.latitude, longitude: point.longitude),
                                    scope: scope, makeModel: makeMaps)
                .accessibilityIdentifier("roam.live.place.navigate")
        }
    }
    /// MP paceCard `distText`: straight-line metres from the current GCJ-02 fix; nil without a fix or place point.
    private func placeDistance(_ place: RoamPlace) -> Int? {
        guard let target = place.coordinate, let fix = owner.lastFix,
              let point = try? RuntimeLocationProjection.gcj02(fix) else { return nil }
        let meters = RoamExperienceMath.distanceMeters(point.coordinate, target)
        guard meters.isFinite, meters >= 0 else { return nil }
        return Int(meters.rounded())
    }
    private func arrivalButton(_ place: RoamPlace, shop: Bool) -> some View {
        VStack(alignment: .leading) {
            if owner.actionUnresolved(place, shop: shop) { Text("roam.live.unknownVisit").cyText(.meta) }
            // MP wxml:411 已到达 (place) / wxml:460 打卡成功 · 可拍照留邮票 (shop).
            else if owner.actionConfirmed(place, shop: shop) {
                Label { if shop { G8JR.text("g8jr.shop.checkedIn") } else { G8JR.text("g8jr.place.arrived") } } icon: { Image(systemName: "checkmark.circle") }
            }
            else {
                Button {
                    Task {
                        let before = owner.actionConfirmed(place, shop: false)
                        if shop { await owner.visitShop(place) } else { await owner.discover(place) }
                        if let failed = owner.error, !owner.actionConfirmed(place, shop: shop) {
                            visitFailure = .init(shop: shop, errorID: String(reflecting: failed), gap: owner.gapMeters(place, shop: shop))
                        } else { visitFailure = nil }
                        if owner.actionConfirmed(place, shop: shop) {
                            let target = RoamCheckinTarget(place: place.name.isEmpty ? nil : place.name, at: Date())
                            presentAfterDismissingSessionSheet { checkin = target }
                        }
                        if !shop, !before, owner.actionConfirmed(place, shop: false) {
                            MiniProgramAnalytics.track(analytics, "roam_poi_found", bizType: "roam",
                                bizID: MiniProgramAnalytics.bizID(place.id), pagePath: "/pages/roam/index")
                        }
                    }
                } label: {
                    // MP wxml:409 pc-action 确认到点 (place); shops keep 探店打卡.
                    if shop { Text("roam.live.visitShop") } else { G8JR.text("g8jr.place.confirm") }
                }
                    .disabled(owner.busy || owner.gapMeters(place, shop: shop) != 0)
                if let gap = owner.gapMeters(place, shop: shop), gap > 0 {
                    // MP nearby card `zc-far`: 还差 N 米才能打卡 (shops); places show the MP pc-hint 靠近后可确认地点 (wxml:408).
                    if shop { Text("roam.g1.checkin.far \(gap)").cyText(.meta).foregroundStyle(.secondary) }
                    else { Text("roam.g1.discover.near").cyText(.meta).foregroundStyle(.secondary) }
                }
            }
        }
    }
    private func errorText(_ error: Error) -> LocalizedStringKey {
        if let failure = visitFailure, failure.errorID == String(reflecting: error) {
            return RoamVisitFailureCopy.text(error, failure: failure)
        }
        if error as? RoamLiveFailure == .locationQuality { return "roam.live.locationQuality" }
        if error as? RoamLiveFailure == .outOfRange { return "roam.live.outOfRange" }
        if error as? RoamLiveFailure == .journalUnavailable { return "roam.live.storageError" }
        if error as? RoamLiveFailure == .unresolvedVisit { return "roam.live.unknownVisit" }
        if error as? RoamExperienceFailure == .incompleteSettlement { return "roam.live.incomplete" }
        return "roam.live.operationError"
    }
}
/// A display-only projection of the current controller's accepted in-memory samples.
/// Saved tile totals and timestamps do not establish this local-area estimate.
struct RoamLiveCoveragePresentation: Equatable {
    let percentage: Int?
    @MainActor init(controller: RoamLiveSessionController) {
        guard controller.isAvailable, controller.foreground,
              [.active, .paused].contains(controller.phase),
              let record = controller.record, !record.finishRequested, record.pendingWrite == nil,
              !controller.track.isEmpty else { percentage = nil; return }
        percentage = controller.explorationPercent
    }
    func value(locale: Locale) -> String {
        percentage.map { "\($0)%" } ?? RoamLiveCoverageCopy(locale: locale).unknown
    }
}

struct RoamLiveCoverageCopy {
    let title: String
    let unknown: String
    let hint: String
    init(locale: Locale) {
        title = appLocalized("roamLive.r3.coverage.title", locale: locale)
        unknown = "—"
        hint = appLocalized("roamLive.r3.coverage.hint", locale: locale)
    }
}

/// HUD tile 地盘: the explored percentage, or — when it isn't known.
@MainActor struct RoamLiveCoverageRow: View {
    let presentation: RoamLiveCoveragePresentation
    var body: some View {
        RoamLiveStatTile(value: presentation.percentage.map { "\($0)%" } ?? "—", label: "roam.live.stat.turf")
            .accessibilityIdentifier("roam.live.localCoverage")
    }
}

/// Design pass roam (P1 one glance, one number): the walk's distance as the hero value. Small label above, the
/// number large and monospaced with its unit on the baseline; it rolls as it grows (P2).
struct RoamLiveHeroDistance: View {
    let value: String
    var unit: LocalizedStringKey = "roam.live.stat.distance"
    var live: Bool = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: CYSpacing.xs) {
                if live {
                    Image(systemName: "figure.walk.motion")
                        .symbolEffect(.pulse, options: .repeating, isActive: !reduceMotion)
                        .foregroundStyle(.tint)
                        .accessibilityHidden(true)
                }
                Text("roam.live.hero.distance")
                    .cyText(.caption)
                    .foregroundStyle(.secondary)
            }
            HStack(alignment: .firstTextBaseline, spacing: CYSpacing.xs) {
                Text(verbatim: value)
                    .cyText(.data2XL, monospacedDigit: true)
                    .contentTransition(.numericText())
                    .animation(reduceMotion ? nil : .snappy, value: value)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                Text(unit)
                    .cyText(.label)
                    .foregroundStyle(.secondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.vertical, CYSpacing.xs)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("roam.live.hero.distance"))
        .accessibilityValue(Text(verbatim: value + " ") + Text(unit))
    }
}

/// Design pass roam: the quiet row under the hero — 用时 and 地盘 side by side, stacked when they do not fit (P12).
struct RoamLiveSecondaryStats: View {
    let seconds: Int?
    let coverage: RoamLiveCoveragePresentation
    private var timeValue: String {
        guard let seconds, seconds >= 0 else { return "—" }
        return RoamLiveElapsedCopy(locale: Locale(identifier: "en")).value(seconds: seconds)
    }
    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(alignment: .top, spacing: CYSpacing.lg) { columns }
            VStack(alignment: .leading, spacing: CYSpacing.sm) { columns }
        }
    }
    @ViewBuilder private var columns: some View {
        RoamLiveStatColumn(value: timeValue, label: "roam.live.stat.time")
            .accessibilityIdentifier("roam.live.foregroundElapsed")
        RoamLiveStatColumn(value: coverage.percentage.map { "\($0)%" } ?? "—", label: "roam.live.stat.turf")
            .accessibilityIdentifier("roam.live.localCoverage")
    }
}

/// One secondary reading: small label above, monospaced value below.
struct RoamLiveStatColumn: View {
    let value: String
    let label: LocalizedStringKey
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label).cyText(.caption).foregroundStyle(.secondary).lineLimit(1)
            Text(verbatim: value)
                .cyText(.numericBody, monospacedDigit: true)
                .contentTransition(.numericText())
                .animation(reduceMotion ? nil : .snappy, value: value)
                .lineLimit(1)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(label))
        .accessibilityValue(Text(verbatim: value))
    }
}

/// One HUD reading: a short label and its value, as in the mini-program pstat.
struct RoamLiveStatTile: View {
    let value: String
    let label: LocalizedStringKey
    var body: some View {
        // P-040: a system `LabeledContent` row (Fitness summary) instead of a big-number tile.
        LabeledContent {
            Text(verbatim: value).monospacedDigit()
                // PL-20 / PL-48: live numbers roll instead of jumping.
                .contentTransition(.numericText())
                .animation(CYMotion.smooth, value: value)
        } label: {
            Text(label)
        }
        .accessibilityElement(children: .combine)
    }
}

struct RoamLiveElapsedCopy {
    let locale: Locale
    private var chinese: Bool { locale.language.languageCode?.identifier == "zh" }
    var title: String { appLocalized("roamLive.r3.elapsed.title", locale: locale) }
    var unknown: String { "—" }
    var hint: String { appLocalized("roamLive.r3.elapsed.hint", locale: locale) }
    func value(seconds: Int?) -> String {
        guard let seconds, seconds >= 0 else { return unknown }
        let minutes = seconds / 60, remainder = seconds % 60
        return "\(minutes < 10 ? "0" : "")\(minutes):\(remainder < 10 ? "0" : "")\(remainder)"
    }
}
/// HUD tile 用时: mm:ss of this walk's foreground time, or — when it isn't known.
struct RoamLiveElapsedRow: View {
    let seconds: Int?
    var body: some View {
        let known = seconds.map { $0 >= 0 } ?? false
        RoamLiveStatTile(value: known ? RoamLiveElapsedCopy(locale: Locale(identifier: "en")).value(seconds: seconds) : "—",
                         label: "roam.live.stat.time")
            .accessibilityIdentifier("roam.live.foregroundElapsed")
    }
}

/// Only displays fields of the complete, current settlement after the existing archive succeeds.
/// A missing field is not evidence that no medal was awarded.
struct RoamFinishedMedalsPresentation: Equatable {
    let journey: String?
    let shop: String?
    @MainActor init?(controller: RoamLiveSessionController) {
        guard controller.phase == .finished, controller.isAvailable, controller.foreground,
              !controller.busy, controller.record == nil,
              controller.makeFinishedHistoryReader().identity != nil,
              let reference = controller.completedHistory,
              let fact = controller.settlement, fact.hasCompleteSettlement,
              fact.sessionID == reference.serverSessionID, let result = fact.result else { return nil }
        journey = Self.provided(result.medal)
        shop = Self.provided(result.shopMedal?.name)
    }
    private static func provided(_ value: String?) -> String? {
        guard let value, !value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return nil }
        return value
    }
}

struct RoamFinishedMedalsCopy {
    let title: String
    let journey: String
    let shop: String
    let unavailable: String
    let hint: String
    init(locale: Locale) {
        title = appLocalized("roamLive.r3.medals.title", locale: locale)
        journey = appLocalized("roamLive.r3.medals.journey", locale: locale)
        shop = appLocalized("roamLive.r3.medals.shop", locale: locale)
        unavailable = appLocalized("roamLive.r3.medals.unavailable", locale: locale)
        hint = appLocalized("roamLive.r3.medals.hint", locale: locale)
    }
}

struct RoamFinishedMedalsSection: View {
    let presentation: RoamFinishedMedalsPresentation
    @Environment(\.locale) private var locale
    var body: some View {
        Section {
            LabeledContent {
                Text(verbatim: presentation.journey ?? "—").accessibilityLabel(PageTemplateVoiceOver.spoken(optional: presentation.journey))
            } label: { Label("roam.live.medal.journey", systemImage: "medal") }
                .accessibilityIdentifier("roam.live.finishedMedals.journey")
            LabeledContent {
                Text(verbatim: presentation.shop ?? "—").accessibilityLabel(PageTemplateVoiceOver.spoken(optional: presentation.shop))
            } label: { Label("roam.live.medal.shop", systemImage: "storefront") }
                .accessibilityIdentifier("roam.live.finishedMedals.shop")
        } header: { Text("roam.live.medal.title") }
    }
}

struct RoamPlaceMemoryCopy {
    let title: String
    let close: String
    init(locale: Locale) {
        title = appLocalized("roamLive.r3.placeMemory.title", locale: locale)
        close = appLocalized("roamLive.r3.placeMemory.close", locale: locale)
    }
}
struct RoamPlaceMemorySection: View {
    let placeName: String
    let text: String
    let close: () -> Void
    @Environment(\.locale) private var locale
    var body: some View {
        Section {
            if !placeName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                Text(verbatim: placeName).cyText(.cardTitle)
            }
            Text(verbatim: text).fixedSize(horizontal: false, vertical: true)
                .accessibilityIdentifier("roam.live.placeMemory.text")
            Button(action: close) { Text("roam.live.placeMemory.close") }
                .accessibilityIdentifier("roam.live.placeMemory.close")
        } header: { Text("roam.live.placeMemory.title") }
    }
}

/// Only the currently owned, fully archived settlement may provide this display text.
struct RoamFinishedStoryPresentation: Equatable {
    let text: String
    @MainActor init?(controller: RoamLiveSessionController) {
        guard controller.phase == .finished, controller.isAvailable, controller.foreground,
              !controller.busy, controller.record == nil,
              controller.makeFinishedHistoryReader().identity != nil,
              let reference = controller.completedHistory,
              let fact = controller.settlement, fact.hasCompleteSettlement,
              fact.sessionID == reference.serverSessionID,
              let text = fact.result?.routeStory else { return nil }
        self.text = text
    }
}
struct RoamFinishedStoryCopy {
    let title: String
    let hint: String
    init(locale: Locale) {
        title = appLocalized("roamLive.r3.story.title", locale: locale)
        hint = appLocalized("roamLive.r3.story.hint", locale: locale)
    }
}
struct RoamFinishedStorySection: View {
    let presentation: RoamFinishedStoryPresentation
    @Environment(\.locale) private var locale
    var body: some View {
        Section {
            Text(verbatim: presentation.text).cyText(.body).italic()
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityIdentifier("roam.live.finishedStory.text")
        } header: { Text("roam.live.story.title") }
    }
}

/// mp-roam r3: MP 地标 · 地点卡 half-screen (pages/roam/index.wxml:387–425) opened by a pin tap. The native pin tap
/// expands the 附近 list; the tapped place's row carries the MP card facts in MP order under its name:
/// cover (`pc-cover`, safe https only) → address (`pc-body cy-addr-tap`) → body (`paceCard.body`).
struct RoamLivePlaceCardFacts: View {
    let place: RoamPlace
    let showsBody: Bool
    var distanceMeters: Int? = nil
    private var kindKey: LocalizedStringKey { LocalizedStringKey(Self.kindKeyName(RoamPinCategory(place: place))) }
    /// MP `presentationForPoi` catLabel (utils/roam-poi-presentation.js:5-24): roam:park 公园绿地 / roam:street 宝藏街道 /
    /// roam:shop 推荐店铺 / else 文化地标; type 2 stays 商家 (`RoamPlace` carries no merchantId to tell 合作商家 · 探店 from 商家据点).
    static func kindKeyName(_ category: RoamPinCategory) -> String {
        switch category {
        case .merchant: return "nativeR2.mapHome.kind.merchant"
        case .park: return "roam.cityGuide.category.park"
        case .street: return "roam.cityGuide.category.street"
        case .shop: return "roam.cityGuide.category.shop"
        case .landmark: return "roam.cityGuide.category.landmark"
        }
    }
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if let cover = place.coverImage, QuestifyCardArtwork.safeURL(cover) != nil {
                RoamEntryCover(source: cover)
                    .frame(height: 140)
                    .clipShape(RoundedRectangle(cornerRadius: CYRadius.md, style: .continuous))
                    .accessibilityHidden(true)
                    .accessibilityIdentifier("roam.live.place.cover")
            }
            // MP pc-body `catLabel · distText` (pages/roam/index.wxml:397), before the address.
            HStack(spacing: 4) {
                Text(kindKey)
                if let distanceMeters {
                    Text(verbatim: "·").accessibilityHidden(true)
                    Text("roam.live.topic.meters \(distanceMeters)")
                }
            }
            .cyText(.meta).foregroundStyle(.secondary)
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("roam.live.place.meta")
            if let address = place.address?.trimmingCharacters(in: .whitespacesAndNewlines), !address.isEmpty {
                Label { Text(verbatim: address) } icon: { Image(systemName: "mappin.and.ellipse") }
                    .cyText(.meta).foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("roam.live.place.address")
            }
            if showsBody, let text = place.description?.trimmingCharacters(in: .whitespacesAndNewlines), !text.isEmpty {
                Text(verbatim: text).cyText(.body)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("roam.live.place.body")
            }
            // MP pc-quote reason → 资料来源 → cy-roam-place-note tags (wxml:400-408), same rows as the map-home card.
            if let note = RoamPlaceNote.lookup(tags: place.tags) {
                RoamPlaceNoteRows(note: note)
            }
            let tags = RoamPlaceNote.visibleTags(place.tags)
            if !tags.isEmpty {
                Text(verbatim: tags.joined(separator: " · "))
                    .cyText(.meta).foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("roam.live.place.tags")
            }
        }
    }
}

struct RoamLiveMerchantDescriptionCopy {
    let title: String
    init(locale: Locale) {
        title = locale.language.languageCode?.identifier == "zh" ? "商家介绍" : "About this merchant"
    }
}
struct RoamLiveMerchantDescriptionRow: View {
    let text: String
    @Environment(\.locale) private var locale
    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("roam.live.merchant.about")
                .cyText(.meta).foregroundStyle(.secondary)
            Text(verbatim: text).fixedSize(horizontal: false, vertical: true)
        }.accessibilityIdentifier("roam.live.merchantDescription")
    }
}

struct RoamNearbyVisibilityCopy {
    let hide, show, expanded, collapsed, hint: String
    init(locale: Locale) {
        hide = appLocalized("roamLive.r3.nearbyVisibility.hide", locale: locale)
        show = appLocalized("roamLive.r3.nearbyVisibility.show", locale: locale)
        expanded = appLocalized("roamLive.r3.nearbyVisibility.expanded", locale: locale)
        collapsed = appLocalized("roamLive.r3.nearbyVisibility.collapsed", locale: locale)
        hint = appLocalized("roamLive.r3.nearbyVisibility.hint", locale: locale)
    }
}
struct RoamNearbyVisibilityButton: View {
    @Binding var expanded: Bool
    @Environment(\.locale) private var locale
    func toggle() { expanded = !expanded }
    var body: some View {
        Button(action: toggle) {
            Label(expanded ? "roam.live.nearby.hide" : "roam.live.nearby.show", systemImage: expanded ? "chevron.up" : "chevron.down")
        }
        .accessibilityIdentifier("roam.live.nearby.visibility")
    }
}

struct RoamLiveRouteOverviewCopy {
    let pausedHint, finishedHint, missing, onePoint, recordedPoints: String
    init(locale: Locale) {
        pausedHint = appLocalized("roamLive.r3.routeOverview.pausedHint", locale: locale)
        finishedHint = appLocalized("roamLive.r3.routeOverview.finishedHint", locale: locale)
        missing = appLocalized("roamLive.r3.routeOverview.missing", locale: locale)
        onePoint = appLocalized("roamLive.r3.routeOverview.onePoint", locale: locale)
        recordedPoints = appLocalized("roamLive.r3.routeOverview.recordedPoints", locale: locale)
    }
}
struct RoamLiveRouteOverviewSection: View {
    let track: [RoamHistoryPoint]
    let paused: Bool
    var finished = false
    @Environment(\.locale) private var locale
    var hasDrawableRoute: Bool { track.count > 1 }
    var body: some View {
        Section("roam.live.route.title") {
            if hasDrawableRoute {
                let sketch = RoamRouteSketch(track: track, places: [])
                Canvas { context, size in
                    var path = Path()
                    for (index, point) in sketch.track.enumerated() {
                        let value = CGPoint(x: point.x * size.width, y: point.y * size.height)
                        if index == 0 { path.move(to: value) } else { path.addLine(to: value) }
                    }
                    context.stroke(path, with: .color(CYColor.brand), style: StrokeStyle(lineWidth: 4, lineCap: .round))
                }.frame(height: 180).accessibilityHidden(true)
                    .accessibilityIdentifier("roam.live.routeOverview.points")
            } else {
                Text("roam.live.route.empty")
                    .foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("roam.live.routeOverview.unavailable")
            }
        }.accessibilityIdentifier("roam.live.routeOverview")
    }
}


enum RoamPausedBrowseKind: CaseIterable, Hashable {
    case history, settings, album
    var symbol: String { switch self { case .history: return "clock.arrow.circlepath"; case .settings: return "location.slash"; case .album: return "rectangle.stack" } }
    var titleKey: String { switch self { case .history: return "roam.live.more.history"; case .settings: return "roam.live.more.settings"; case .album: return "roam.live.more.album" } }
    var accessibilityID: String { switch self { case .history: return "roam.live.pausedHistory.open"; case .settings: return "roam.live.pausedSettings.open"; case .album: return "roam.live.pausedAlbum.open" } }
}
struct RoamPausedBrowseContext: Equatable {
    let kind: RoamPausedBrowseKind
    let controllerID: ObjectIdentifier
    let identity: RoamExperienceIdentity
    let clientSessionKey: String
    let readerID: ObjectIdentifier?
    var albumReadScope: UUID? = nil
    @MainActor static func capture(kind: RoamPausedBrowseKind, owner: RoamLiveSessionController,
                                  reader: (any RoamExperienceReading)?) -> Self? {
        guard let identity = owner.localBrowseIdentity, let key = owner.record?.clientSessionKey else { return nil }
        if kind != .settings {
            guard let reader, reader.identity == identity else { return nil }
            return .init(kind: kind, controllerID: ObjectIdentifier(owner), identity: identity, clientSessionKey: key, readerID: ObjectIdentifier(reader), albumReadScope: (reader as? RoamAlbumMetadataReader)?.scope)
        }
        return .init(kind: kind, controllerID: ObjectIdentifier(owner), identity: identity, clientSessionKey: key, readerID: nil)
    }
}
@MainActor struct RoamPausedBrowseTarget: Identifiable {
    let id: UUID
    let context: RoamPausedBrowseContext
    let historyReader: RoamPausedLocalHistoryReader?
    let albumScope: RoamStampAlbumReadOnlyScope?
}
@MainActor final class RoamPausedBrowsePresentation: @preconcurrency ObservableObject {
    let objectWillChange = ObservableObjectPublisher()
    private(set) var target: RoamPausedBrowseTarget?
    private(set) var entryID = UUID()
    private var visible = false
    private var attached = false
    private var lifetimeID: UUID?
    func appear() {
        let returning = !visible
        if returning { entryID = UUID() }
        visible = true; attached = true
        if returning { objectWillChange.send() }
    }
    func parentHidden() { visible = false; if target == nil { retire(publishing: false) } }
    func attachLifetime() -> UUID {
        // Replacing a native host expires its authority before the new host can appear.
        if lifetimeID != nil { disappear() }
        let id = UUID(); lifetimeID = id; return id
    }
    func isCurrentLifetime(_ id: UUID) -> Bool { lifetimeID == id }
    func dismantleLifetime(_ id: UUID) {
        guard isCurrentLifetime(id) else { return }
        lifetimeID = nil; disappear()
    }
    func parentDisappeared(departing: Bool, coveredByPresentation: Bool) {
        if !departing && coveredByPresentation && target != nil { parentHidden() }
        else { disappear() }
    }
    func disappear() { visible = false; attached = false; retire(publishing: false) }
    func retire() { retire(publishing: true) }
    private func retire(publishing: Bool) {
        let album = target?.albumScope
        target = nil; entryID = UUID()
        // Native teardown may run inside GraphHost.invalidate. Revoke synchronously,
        // without notifying that dying graph (including the observable album scope).
        // Both readers already check this target's exact UUID before and after reads.
        if publishing { album?.retire(); objectWillChange.send() }
    }
    func open(_ rendered: RoamPausedBrowseContext, entryID: UUID, owner: RoamLiveSessionController,
              reader: (any RoamExperienceReading)?) {
        guard attached, visible, self.entryID == entryID, target == nil,
              rendered == RoamPausedBrowseContext.capture(kind: rendered.kind, owner: owner, reader: reader) else { return }
        owner.pause()
        guard attached, visible, self.entryID == entryID, target == nil, owner.phase == .paused,
              rendered == RoamPausedBrowseContext.capture(kind: rendered.kind, owner: owner, reader: reader) else { return }
        let id = UUID()
        let history: RoamPausedLocalHistoryReader?
        if rendered.kind == .history, let reader {
            history = .init(base: reader, expected: rendered.identity, isCurrent: { [weak self, weak owner] in
                guard let self, let owner, let current = self.target, current.id == id else { return false }
                return self.matches(current, owner: owner, reader: reader)
            })
        } else { history = nil }
        let album: RoamStampAlbumReadOnlyScope?
        if rendered.kind == .album, let reader {
            album = .init(reader: reader, identity: rendered.identity, isCurrent: { [weak self, weak owner] in
                guard let self, let owner, let current = self.target, current.id == id else { return false }
                return self.matches(current, owner: owner, reader: reader)
            })
        } else { album = nil }
        target = .init(id: id, context: rendered, historyReader: history, albumScope: album)
        objectWillChange.send()
    }
    func matches(_ offered: RoamPausedBrowseTarget, owner: RoamLiveSessionController,
                 reader: (any RoamExperienceReading)?) -> Bool {
        attached && target?.id == offered.id && owner.phase == .paused &&
        offered.context == RoamPausedBrowseContext.capture(kind: offered.context.kind, owner: owner, reader: reader)
    }
    func retireIfStale(owner: RoamLiveSessionController, reader: (any RoamExperienceReading)?) {
        if let target, !matches(target, owner: owner, reader: reader) { retire() }
    }
    func close(id: UUID) { if target?.id == id { retire() } }
    func binding(for offered: RoamPausedBrowseTarget?, owner: RoamLiveSessionController, reader: (any RoamExperienceReading)?) -> Binding<RoamPausedBrowseTarget?> {
        return Binding(get: {
            guard let offered, self.matches(offered, owner: owner, reader: reader) else { return nil }
            return offered
        }, set: { value in
            if value == nil, let offered { self.close(id: offered.id) }
        })
    }
}
/// Only the two existing local reads are delegated. This presentation grants no remote capability.
@MainActor final class RoamPausedLocalHistoryReader: RoamExperienceReading {
    private let base: any RoamExperienceReading
    private let expected: RoamExperienceIdentity
    private let isCurrent: () -> Bool
    init(base: any RoamExperienceReading, expected: RoamExperienceIdentity, isCurrent: @escaping () -> Bool) {
        self.base = base; self.expected = expected; self.isCurrent = isCurrent
    }
    var identity: RoamExperienceIdentity? { isCurrent() && base.identity == expected ? expected : nil }
    var isConfigured: Bool { false }
    var isOfflineExample: Bool { base.isOfflineExample }
    func history() throws -> [RoamHistoryRecord] {
        guard identity != nil else { throw CancellationError() }
        let result = try base.history()
        guard identity != nil else { throw CancellationError() }
        return result
    }
    func localWalkStatus() throws -> RoamLocalWalkStatus {
        guard identity != nil else { throw CancellationError() }
        let result = try base.localWalkStatus()
        guard identity != nil else { throw CancellationError() }
        return result
    }
    func sessionFact(_ query: RoamRecoveryQuery) async throws -> RoamSessionFact { throw APIError.notConfigured }
    func album(page: Int, pageSize: Int) async throws -> RoamAlbumPage { throw APIError.notConfigured }
    func tilePage(afterID: Int, limit: Int) async throws -> RoamTileMemoryPage { throw APIError.notConfigured }
    func shopBadge() async throws -> RoamShopBadge? { throw APIError.notConfigured }
}
struct RoamPausedBrowseCopy {
    let title, hint, history, settings, album: String
    init(locale: Locale) {
        title = appLocalized("roamLive.r3.pausedBrowse.title", locale: locale)
        hint = appLocalized("roamLive.r3.pausedBrowse.hint", locale: locale)
        history = appLocalized("roamLive.r3.pausedBrowse.history", locale: locale)
        settings = appLocalized("roamLive.r3.pausedBrowse.settings", locale: locale)
        album = appLocalized("roamLive.r3.pausedBrowse.album", locale: locale)
    }
    func label(_ kind: RoamPausedBrowseKind) -> String {
        switch kind { case .history: return history; case .settings: return settings; case .album: return album }
    }
}


@MainActor private struct RoamPausedBrowseSheetOwner: View {
    let presentation: RoamPausedBrowsePresentation
    let target: RoamPausedBrowseTarget
    let owner: RoamLiveSessionController
    let reader: (any RoamExperienceReading)?
    var body: some View {
        Color.clear.frame(width: 0, height: 0)
            .sheet(item: presentation.binding(for: target, owner: owner, reader: reader),
                   onDismiss: { presentation.close(id: target.id) }) { offered in Group {
                NavigationStack {
                    if presentation.matches(offered, owner: owner, reader: reader) {
                        Group {
                            switch offered.context.kind {
                            case .history:
                                if let local = offered.historyReader { RoamHistoryView(reader: local) }
                            case .settings: RoamLocationSettingsDestination()
                            case .album:
                                if let reader, let scope = offered.albumScope, scope.matches(reader) {
                                    RoamStampAlbumView(reader: reader, readOnlyScope: scope)
                                }
                            }
                        }
                        .toolbar { ToolbarItem(placement: .confirmationAction) {
                            Button("action.done") { presentation.close(id: offered.id) }
                        } }
                    }
                }
            }.cySheet(detents: [.large]) }
    }
}
/// Native attachment distinguishes a covering sheet from the source leaving its hierarchy.
@MainActor struct RoamPausedBrowseLifetimeAnchor: UIViewControllerRepresentable {
    let presentation: RoamPausedBrowsePresentation
    func makeUIViewController(context: Context) -> RoamPausedBrowseLifetimeController {
        RoamPausedBrowseLifetimeController(presentation: presentation)
    }
    func updateUIViewController(_ controller: RoamPausedBrowseLifetimeController, context: Context) {}
    static func dismantleUIViewController(_ controller: RoamPausedBrowseLifetimeController, coordinator: ()) {
        controller.presentation?.dismantleLifetime(controller.lifetimeID)
    }
}
@MainActor final class RoamPausedBrowseLifetimeController: UIViewController {
    weak var presentation: RoamPausedBrowsePresentation?
    let lifetimeID: UUID
    private var departing = false
    init(presentation: RoamPausedBrowsePresentation) {
        self.presentation = presentation; lifetimeID = presentation.attachLifetime()
        super.init(nibName: nil, bundle: nil)
    }
    required init?(coder: NSCoder) { return nil }
    private var ancestry: [UIViewController] {
        var result: [UIViewController] = [], next: UIViewController? = self
        while let value = next { result.append(value); next = value.parent }
        return result
    }
    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        guard let presentation, presentation.isCurrentLifetime(lifetimeID) else { return }
        departing = false; presentation.appear()
    }
    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        departing = ancestry.contains { $0.isMovingFromParent || $0.isBeingDismissed }
    }
    override func viewDidDisappear(_ animated: Bool) {
        super.viewDidDisappear(animated)
        guard let presentation, presentation.isCurrentLifetime(lifetimeID) else { return }
        let source = ancestry
        presentation.parentDisappeared(
            departing: departing || source.contains { $0.isMovingFromParent || $0.isBeingDismissed },
            coveredByPresentation: source.contains { $0.presentedViewController != nil })
    }
}

/// The live HUD clock ticks every second; with Reduce Motion on it refreshes less often.
enum RoamLiveTick {
    static func interval(reduceMotion: Bool) -> TimeInterval { reduceMotion ? 5 : 1 }
}

/// ROAM-2: the MP `openCheckinView` half sheet. Name, 已打卡 HH:mm · 在这儿留下点什么, then the two citystamp rows.
struct RoamCheckinTarget: Identifiable {
    let id = UUID()
    let place: String?
    let at: Date
}
@MainActor struct RoamCheckinSheet: View {
    let target: RoamCheckinTarget
    @Environment(\.locale) private var locale
    var body: some View {
        NavigationStack {
            List {
                Section {
                    Text("roam.checkin.sub \(LocaleDisplay.time(target.at, locale: locale))")
                        .cyText(.bodyCompact).foregroundStyle(.secondary)
                        .accessibilityIdentifier("roam.checkin.sub")
                    RoamCheckinStampRows(place: target.place)
                }
            }
            .navigationTitle(target.place.map { Text(verbatim: $0) } ?? Text("roamSub.w208.stamp.defaultPlace")).navigationBarTitleDisplayMode(.inline)
            // std-refs 12-10 Liquid Dark: the stamp rows float on the black canvas with its ambient glow.
            .scrollContentBackground(.hidden)
            .cyLiquidCanvas()
        }
        .presentationDetents([.medium])
        .presentationDragIndicator(.visible)
        .accessibilityIdentifier("roam.checkin.sheet")
    }
}

/// ROAM-r11-3: MP pages/roam/node-level-style.js STYLES (1 普通 ● / 2 精选 ◆ / 3 官方合作 ★ / 4 主题路线 ⬟) as
/// system marker symbols and tints. A missing level is 普通, as `getNodeLevelStyle` does.
/// ROAM-r11-3: round cover pin for a participating shop (MP photo-pins.js PIN_SIZE 40).
@MainActor struct RoamLivePhotoPin: View {
    let url: URL
    let tint: Color
    @State private var image: UIImage?
    /// MP `isParticipating` + `pinPhoto`: shops (type 2) with a cover; only allowlisted media origins.
    static func url(for place: RoamPlace) -> URL? {
        guard place.type == 2, let raw = place.coverImage?.trimmingCharacters(in: .whitespacesAndNewlines), !raw.isEmpty,
              ObjectCardMediaPolicy.origin(raw) != nil else { return nil }
        return URL(string: raw)
    }
    /// Merchant layer: MP `photo: n.picUrl ? imgUrl : ''`; same media allowlist.
    static func url(for shop: RoamRouteNode) -> URL? {
        guard let raw = shop.picUrl?.trimmingCharacters(in: .whitespacesAndNewlines), !raw.isEmpty,
              ObjectCardMediaPolicy.origin(raw) != nil else { return nil }
        return URL(string: raw)
    }
    var body: some View {
        Group {
            if let image {
                Image(uiImage: image).resizable().scaledToFill()
            } else {
                Image(systemName: "storefront.fill").foregroundStyle(CYDS.Tone.onMedia).padding(CYDS.Space.x2)
            }
        }
        .frame(width: 40, height: 40)
        .background(tint)
        .clipShape(Circle())
        .overlay(Circle().stroke(CYDS.Tone.onMedia, lineWidth: 2))
        .accessibilityHidden(true)
        .task(id: url) { image = await PlayerFeedImages.image(for: url, maxPixel: 120) }
    }
}

/// Tag of a live-map pin: a roam place (`/api/roam/...` places) or a registered shop (merchant layer).
enum RoamLiveMapPick: Hashable {
    case place(Int)
    case shop(Int)
}

enum RoamLivePlaceLevel {
    static func symbol(_ level: Int?) -> String {
        switch level ?? 1 {
        case 2: return "diamond.fill"
        case 3: return "star.fill"
        case 4: return "shield.fill"
        default: return "circle.fill"
        }
    }
    static func tint(_ level: Int?) -> Color {
        switch level ?? 1 {
        case 2: return .teal
        case 3: return .orange
        case 4: return .red
        default: return .blue
        }
    }
}

/// Port of MP `utils/roam-idle.js` (BL-02): movement under 3 m for 60 s reads as 原地停留中. Display only.
struct RoamLiveIdleDetector: Equatable {
    static let radiusMeters: Double = 3
    static let holdSeconds: TimeInterval = 60
    private(set) var anchor: RoamCoordinate?
    private(set) var since: Date?
    mutating func update(_ point: RoamCoordinate, at now: Date) {
        if let anchor, let since, now >= since,
           RoamExperienceMath.distanceMeters(anchor, point) < Self.radiusMeters {
            return
        }
        anchor = point
        since = now
    }
    mutating func reset() {
        anchor = nil
        since = nil
    }
    /// The device may stop sending fixes while standing still, so the hold is measured against the clock.
    func isIdle(at now: Date) -> Bool {
        guard anchor != nil, let since else { return false }
        return now.timeIntervalSince(since) >= Self.holdSeconds
    }
}

/// MP pages/roam `_sendCheckin` (shop 打卡) and `_discoverRoamPoi` (确认到点) failure toasts, keyed by the failure kind.
enum RoamVisitFailureCopy {
    struct Failure: Equatable { let shop: Bool; let errorID: String; let gap: Int? }
    static func text(_ error: Error, failure: Failure) -> LocalizedStringKey {
        let live = error as? RoamLiveFailure
        let network = error is URLError
        let unknown: Bool = {
            if live == .unresolvedVisit { return true }
            if case .httpStatus? = error as? APIError { return true }
            return false
        }()
        if failure.shop {
            if live == .outOfRange, let gap = failure.gap, gap > 0 { return "roam.g1.checkin.gap \(gap)" }
            if network { return "roam.g1.checkin.net" }
            if live == .recoveryRequired { return "roam.g1.checkin.noSession" }
            if unknown { return "roam.g1.checkin.unknown" }
            if live == .locationQuality { return "roam.live.locationQuality" }
            return "roam.g1.checkin.failed"
        }
        if network { return "roam.g1.discover.net" }
        if live == .recoveryRequired { return "roam.g1.discover.noSession" }
        if unknown { return "roam.g1.discover.unknown" }
        if live == .outOfRange { return "roam.g1.discover.near" }
        if live == .locationQuality { return "roam.live.locationQuality" }
        return "roam.g1.discover.failed"
    }
}

// MARK: - V16 Live Multiplayer Map Rail & OLED Liquid Glass Controls

/// Floating trailing-edge vertical teammate avatar rail over the dark live roam map.
/// Displays nearby online teammates with colored status rings, compact distance/speed badges,
/// and bottom circular glass buttons for team-list and recenter.
@MainActor struct CYLiveTeammateMapRail: View {
    let runners: [RoamNearbyRunner]
    let trackedRunnerID: Int?
    let playerCoordinate: CLLocationCoordinate2D?
    let reduceMotion: Bool
    let onSelectRunner: (RoamNearbyRunner) -> Void
    let onOpenTeamList: () -> Void
    let onRecenter: () -> Void
    @Environment(\.locale) private var locale

    private static let maxVisibleRunners = 4

    var body: some View {
        CYGlassMorphContainer {
            VStack(spacing: CYDS.Space.x3) {
                ForEach(Array(runners.prefix(Self.maxVisibleRunners))) { runner in
                    runnerAvatarItem(runner)
                }

                if !runners.isEmpty {
                    Divider()
                        .frame(width: CYDS.Space.x5)
                        .overlay(CYDS.Tone.hairline)
                }

                railGlassActionButton(
                    systemImage: "person.2.fill",
                    badgeCount: runners.count,
                    isActive: false,
                    accessibilityLabel: "roam.live.rail.teamList.a11y",
                    action: onOpenTeamList
                )
                .accessibilityIdentifier("roam.live.rail.teamList")

                railGlassActionButton(
                    systemImage: trackedRunnerID == nil ? "location.fill" : "location.viewfinder",
                    badgeCount: 0,
                    isActive: trackedRunnerID != nil,
                    accessibilityLabel: "roam.live.rail.recenter.a11y",
                    action: onRecenter
                )
                .accessibilityIdentifier("roam.live.rail.recenter")
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("roam.live.teammateRail")
    }

    private func runnerAvatarItem(_ runner: RoamNearbyRunner) -> some View {
        let isTracked = trackedRunnerID == runner.id
        let ringColor = isTracked ? CYDS.Tone.accent : Self.ringTone(for: runner.id)
        let badge = Self.badgeText(for: runner, from: playerCoordinate, locale: locale)
        return Button {
            onSelectRunner(runner)
        } label: {
            VStack(spacing: CYDS.Space.x1) {
                ZStack(alignment: .bottomTrailing) {
                    ZStack {
                        Circle()
                            .fill(CYDS.Tone.card)
                        Text(verbatim: runner.initial.isEmpty ? appLocalized("roam.live.runner.initialFallback", locale: locale) : runner.initial)
                            .cyText(.label, weight: .semibold)
                            .foregroundStyle(CYDS.Tone.text)
                        if let avatar = runner.avatarURL {
                            BoundedMediaThumbnail(url: avatar) { Color.clear }
                                .clipShape(Circle())
                        }
                    }
                    .frame(width: CYDS.Size.glassIcon, height: CYDS.Size.glassIcon)
                    .overlay(
                        Circle()
                            .stroke(ringColor, lineWidth: isTracked ? 2.5 : 1.75)
                    )
                    .shadow(color: isTracked ? CYDS.Tone.accent.opacity(0.45) : .clear, radius: 6, y: 0)

                    Circle()
                        .fill(CYDS.Tone.success)
                        .frame(width: 10, height: 10)
                        .overlay(Circle().stroke(CYDS.Tone.bg, lineWidth: 1.5))
                }
                .scaleEffect(isTracked && !reduceMotion ? 1.08 : 1.0)
                .cyMotion(.snappy, value: isTracked)

                if !badge.isEmpty {
                    Text(verbatim: badge)
                        .cyText(.caption, monospacedDigit: true)
                        .foregroundStyle(isTracked ? CYDS.Tone.accent : CYDS.Tone.text)
                        .lineLimit(1)
                        .padding(.horizontal, CYDS.Space.x1)
                        .padding(.vertical, 2)
                        .background(
                            CYDS.Tone.card.opacity(0.92),
                            in: RoundedRectangle(cornerRadius: CYDS.Radius.inner, style: .continuous)
                        )
                        .cyGlass(in: RoundedRectangle(cornerRadius: CYDS.Radius.inner, style: .continuous))
                }
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(verbatim: "\(runner.nickname) \(badge)"))
        .accessibilityAddTraits(isTracked ? .isSelected : [])
        .accessibilityIdentifier("roam.live.rail.runner.\(runner.id)")
    }

    private func railGlassActionButton(
        systemImage: String,
        badgeCount: Int,
        isActive: Bool,
        accessibilityLabel: LocalizedStringKey,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            ZStack(alignment: .topTrailing) {
                Image(systemName: systemImage)
                    .cyText(.label, weight: .semibold)
                    .foregroundStyle(isActive ? CYDS.Tone.link : CYDS.Tone.text)
                    .frame(width: CYDS.Size.glassIcon, height: CYDS.Size.glassIcon)
                    .background(CYDS.Tone.card.opacity(0.88), in: Circle())
                    .cyGlass(in: Circle())
                    .overlay(
                        Circle()
                            .stroke(isActive ? CYDS.Tone.link : CYDS.Tone.hairline, lineWidth: isActive ? 1.5 : 0.75)
                    )

                if badgeCount > 0 {
                    Text(verbatim: "\(min(badgeCount, 99))")
                        .cyText(.caption, monospacedDigit: true)
                        .foregroundStyle(CYDS.Tone.onAccent)
                        .padding(.horizontal, CYDS.Space.x1)
                        .background(
                            CYDS.Tone.accent,
                            in: RoundedRectangle(cornerRadius: CYDS.Radius.inner, style: .continuous)
                        )
                        .offset(x: 4, y: -4)
                }
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(accessibilityLabel))
    }

    private static func ringTone(for runnerID: Int) -> Color {
        switch abs(runnerID) % 4 {
        case 0: return CYDS.Tone.success
        case 1: return CYDS.Tone.link
        case 2: return Color.orange
        default: return Color.mint
        }
    }

    static func distanceText(for runner: RoamNearbyRunner, from playerCoordinate: CLLocationCoordinate2D?, locale: Locale) -> String? {
        let meters: Int?
        if let direct = runner.distanceMeters, direct >= 0 {
            meters = direct
        } else if let playerCoordinate, let lat = runner.latitude, let lng = runner.longitude {
            let fromLoc = CLLocation(latitude: playerCoordinate.latitude, longitude: playerCoordinate.longitude)
            let toLoc = CLLocation(latitude: lat, longitude: lng)
            let computed = fromLoc.distance(from: toLoc)
            meters = computed.isFinite && computed >= 0 ? Int(computed.rounded()) : nil
        } else {
            meters = nil
        }
        guard let meters else { return nil }
        let zhText = meters < 1000 ? "\(meters)m" : String(format: "%.1fkm", Double(meters) / 1000.0)
        return LocaleDisplay.distanceArgument(meters: Double(meters), zhText: zhText, locale: locale)
    }

    private static func badgeText(for runner: RoamNearbyRunner, from playerCoordinate: CLLocationCoordinate2D?, locale: Locale) -> String {
        if let distance = distanceText(for: runner, from: playerCoordinate, locale: locale) {
            return distance
        }
        if let explore = runner.explorePercent {
            return "\(explore)%"
        }
        if !runner.elapsedLabel.isEmpty {
            return runner.elapsedLabel
        }
        return appLocalized("roam.live.runner.online", locale: locale)
    }
}

/// Top-center floating live status pill shown while tracking a teammate from `CYLiveTeammateMapRail`.
@MainActor private struct CYLiveTrackingStatusPill: View {
    let runner: RoamNearbyRunner
    let distanceText: String?
    let onReturn: () -> Void
    @Environment(\.locale) private var locale

    private var statusLine: String {
        if let distanceText, !distanceText.isEmpty {
            return appLocalized("roam.live.tracking.distance \(runner.nickname) \(distanceText)", locale: locale)
        }
        return appLocalized("roam.live.tracking \(runner.nickname)", locale: locale)
    }

    var body: some View {
        Button(action: onReturn) {
            HStack(spacing: CYDS.Space.x2) {
                Circle()
                    .fill(CYDS.Tone.success)
                    .frame(width: 8, height: 8)
                Text(verbatim: statusLine)
                    .cyText(.label, monospacedDigit: true)
                    .foregroundStyle(CYDS.Tone.text)
                Image(systemName: "arrow.uturn.backward.circle.fill")
                    .cyText(.label)
                    .foregroundStyle(CYDS.Tone.text2)
            }
            .padding(.horizontal, CYDS.Space.x4)
            .padding(.vertical, CYDS.Space.x2)
            .background(
                CYDS.Tone.card.opacity(0.92),
                in: RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous)
            )
            .cyGlass(in: RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous)
                    .stroke(CYDS.Tone.hairline, lineWidth: CYDS.Size.hairline)
            )
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text("roam.live.tracking.a11y \(statusLine)"))
        .accessibilityIdentifier("roam.live.trackingPill")
    }
}

/// Circular OLED dark liquid glass dock button with crisp active ring glow.
@MainActor private struct CYLiveGlassDockButton: View {
    let systemImage: String
    let title: LocalizedStringKey
    let isActive: Bool
    let activeTone: Color
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: CYDS.Space.x1) {
                Image(systemName: systemImage)
                    .cyText(.bodyMedium)
                    .foregroundStyle(isActive ? activeTone : CYDS.Tone.text)
                    .frame(width: CYDS.Size.button, height: CYDS.Size.button)
                    .background(CYDS.Tone.card.opacity(0.88), in: Circle())
                    .cyGlass(in: Circle())
                    .overlay(
                        Circle()
                            .stroke(isActive ? activeTone : CYDS.Tone.hairline, lineWidth: isActive ? 2 : 0.75)
                    )
                    .shadow(color: isActive ? activeTone.opacity(0.4) : .clear, radius: 8, y: 0)
                    .cyMotion(.snappy, value: isActive)
                Text(title)
                    .cyText(.caption)
                    .foregroundStyle(isActive ? CYDS.Tone.text : CYDS.Tone.text2)
                    .lineLimit(2)
                    .multilineTextAlignment(.center)
            }
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isActive ? .isSelected : [])
    }
}
