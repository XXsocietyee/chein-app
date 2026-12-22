import SwiftUI
import MapKit
import Observation

@MainActor struct WalkingNavigationView: View {
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var model: WalkingNavigationCoordinator?
    @State private var showsSteps = false
    @State private var savedDestination: WalkingSavedDestination?
    @State private var checkpointFailed = false
    @State private var power = WalkingPowerPresentation()
    @QuestifyReduceMotion private var reduceMotion
    @State private var restoreReadGate = WalkingCheckpointReadGate()
    @State private var restorationAttempted = false
    // Explicit controls adjust the camera within one authorized scope. Same-scope
    // refresh preserves manual pan; a privacy boundary discards the old viewport.
    @State private var cameraPosition: MapCameraPosition = WalkingNavigationView.neutralCamera
    @State private var cameraGate = WalkingMapCamera.Gate()
    @State private var retainedCameraScope: WalkingMapCamera.Scope?
    #if DEBUG
    @State private var cameraAction = "none"
    #endif
    @AccessibilityFocusState private var stepsFocused: Bool
    let reference: WalkingTargetReference
    let factory: NativeWalkingNavigationFactory
    var offline = false
    var onOpenVerification: (() -> Void)? = nil
    var restoringDestination: WalkingSavedDestination? = nil
    var powerPolicy = WalkingNavigationRefreshPolicy()
    var readLowPowerMode: () -> Bool = { ProcessInfo.processInfo.isLowPowerModeEnabled }
    /// r17-L10 route voice + cast moments for a story stop; composition supplies it (nil = unchanged screen).
    var corridor: CorridorVoiceController? = nil

    var body: some View {
        GeometryReader { geometry in
            mapContent
                .transaction { if power.isLowPowerMode || reduceMotion { $0.animation = nil } }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                // This reduces the map's safe area; it never paints over Apple attribution.
                .safeAreaInset(edge: .bottom, spacing: 0) {
                    ScrollView {
                        if let model {
                            ActiveDestinationSummary(phase: model.phase, target: model.target, route: model.route, progress: model.progress) {
                                actions(model)
                            }
                        } else {
                            if restoringDestination != nil {
                                let offered = restoreReadGate.ticket
                                CYEmptyState(systemImage: "figure.walk", "walking.error.unavailable", detail: "walking.saved.restoreUnavailable",
                                             actionTitle: "walking.saved.retryRead", kind: .failure) { restoreSavedDestination(offered) }
                                    .disabled(offered == nil || !factory.available)
                                    .accessibilityIdentifier("walking.unavailable")
                            } else {
                                // k60-states 308 (F11): same words, plus 返回 / Back when pushed, not a dead end.
                                RouteUnavailableState(title: Text("walking.error.unavailable"))
                                    .accessibilityIdentifier("walking.unavailable")
                            }
                        }
                    }
                    .frame(maxHeight: geometry.size.height * (typeSize.isAccessibilitySize ? 0.72 : 0.54))
                    .background(CYDS.Tone.card.ignoresSafeArea(edges: .bottom))
                    .accessibilityIdentifier("walking.summary")
                }
        }
        .appNavigationTitle("walking.title")
        .navigationBarTitleDisplayMode(.inline)
        .cySheet(isPresented: $showsSteps, onDismiss: { stepsFocused = model?.route != nil }) {
            NavigationStack {
                if let model { WalkingStepsDetail(model: model) }
            }
            .dynamicTypeSize(typeSize)
            .presentationDetents([.large])
            .presentationDragIndicator(.visible)
        }
        .task(id: scenePhase) {
            guard !Task.isCancelled else { return }
            restoreReadGate.appear(active: scenePhase == .active)
            power.refresh(using: readLowPowerMode)
            if model == nil {
                if restoringDestination != nil {
                    if !restorationAttempted { restoreSavedDestination(restoreReadGate.ticket) }
                } else { model = factory.make(reference: reference) }
            }
            model?.setForeground(scenePhase == .active)
            while !Task.isCancelled {
                let tick = NativePerformanceSignposts.shared.begin(.walkingRefreshTick)
                model?.synchronize()
                synchronizeCamera()
                if scenePhase == .active { await model?.update() }
                synchronizeCamera()
                tick.end()
                let interval = powerPolicy.interval(foreground: scenePhase == .active, lowPowerMode: power.isLowPowerMode)
                do { try await Task.sleep(for: .seconds(interval)) } catch { break }
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: .NSProcessInfoPowerStateDidChange)) { _ in
            power.refresh(using: readLowPowerMode)
        }
        .onChange(of: model?.phase) { _, _ in
            if model?.route == nil { showsSteps = false }
        }
        .onChange(of: model?.cameraSnapshot) { _, _ in cameraGate.invalidate() }
        .onChange(of: model?.cameraScope) { _, _ in synchronizeCamera() }
        .onChange(of: scenePhase) { _, value in
            restoreReadGate.setActive(value == .active)
            model?.setForeground(value == .active)
        }
        .onDisappear { restoreReadGate.disappear(); cameraGate.invalidate(); showsSteps = false; model?.pause(); synchronizeCamera() }
        .modifier(OptionalCorridorVoice(controller: corridor, navigating: model != nil))
    }

    private func restoreSavedDestination(_ offered: UUID?) {
        guard restoreReadGate.accepts(offered), model == nil, let restoringDestination,
              factory.savedDestinationIsCurrent(restoringDestination) else { return }
        restorationAttempted = true
        model = restoreReadGate.restore(offered, saved: restoringDestination, factory: factory)
        if model != nil { savedDestination = restoringDestination }
        // The restored model remains ready. This local read never calls start or update.
    }

    @ViewBuilder private var mapContent: some View {
        if offline {
            if let model, isCameraScopeCurrent(model), model.cameraSnapshot != nil {
                Label("walking.offlineFixture", systemImage: "map")
                    .accessibilityIdentifier("walking.fixtureMap")
                    #if DEBUG
                    .accessibilityValue(Text(verbatim: "cameraAction=\(cameraAction)"))
                    #endif
            } else {
                ContentUnavailableView("walking.mapPending", systemImage: "map")
            }
        } else if let model, isCameraScopeCurrent(model) {
            // A map first appears only after an already-authorized route is supplied.
            // Keep the same map only during authorized same-scope refresh. A lost
            // scope unmounts it immediately, even before the next synchronization tick.
            Map(position: $cameraPosition) {
                if let snapshot = model.cameraSnapshot {
                    let route = snapshot.route
                    let target = snapshot.target
                    // Convert once per render; casing and route share the same geometry.
                    let coordinates = route.coordinates.map { CLLocationCoordinate2D(latitude: $0.latitude, longitude: $0.longitude) }
                    MapPolyline(coordinates: coordinates)
                        .stroke(QuestifyMapAppearance.routeCasing, lineWidth: 9)
                    MapPolyline(coordinates: coordinates)
                        .stroke(QuestifyMapAppearance.route, lineWidth: 5)
                    Marker(target.title, coordinate: .init(latitude: target.coordinate.point.latitude, longitude: target.coordinate.point.longitude))
                }
            }.mapStyle(QuestifyMapAppearance.baseStyle)
                .background { CYMapPlaceholder(fog: false) }
                .mapControls {
                    MapCompass().mapControlVisibility(.visible)
                    MapScaleView()
                }
                .id(retainedCameraScope?.id)
                .accessibilityIdentifier("walkingCamera.map")
        } else {
            ContentUnavailableView("walking.mapPending", systemImage: "map")
        }
    }

    private static var neutralCamera: MapCameraPosition {
        .region(MKCoordinateRegion(center: CLLocationCoordinate2D(latitude: 0, longitude: 0),
                                  span: MKCoordinateSpan(latitudeDelta: 150, longitudeDelta: 360)))
    }
    private func isCameraScopeCurrent(_ model: WalkingNavigationCoordinator) -> Bool {
        guard let current = model.cameraScope else { return false }
        return current.id == retainedCameraScope?.id
    }
    private func synchronizeCamera() {
        model?.synchronizeCameraScope()
        let current = model?.cameraScope
        if current?.id != retainedCameraScope?.id {
            cameraGate.invalidate()
            // This is a privacy reset while the prior map is unmounted, never a
            // recenter of the same authorized map after a refresh or manual pan.
            cameraPosition = Self.neutralCamera
            #if DEBUG
            cameraAction = "none"
            #endif
        }
        retainedCameraScope = current
    }

    private func cameraControl(_ model: WalkingNavigationCoordinator, action: WalkingMapCamera.Action) -> some View {
        let request = cameraGate.request(action, snapshot: model.cameraSnapshot)
        let key = action == .route ? "walkingCamera.showRoute" : "walkingCamera.showTarget"
        return VStack(alignment: .leading, spacing: 4) {
            Button {
                // Query the live coordinator at action time, even before a scope-change
                // render arrives. Old buttons cannot focus a revoked or replaced route.
                let interval = NativePerformanceSignposts.shared.begin(.walkingCameraFit)
                defer { interval.end() }
                guard isCameraScopeCurrent(model) else { synchronizeCamera(); return }
                guard let request, let fit = cameraGate.consume(request, current: model.cameraSnapshot) else {
                    synchronizeCamera(); return
                }
                cameraPosition = .region(MKCoordinateRegion(
                    center: CLLocationCoordinate2D(latitude: fit.latitude, longitude: fit.longitude),
                    span: MKCoordinateSpan(latitudeDelta: fit.latitudeSpan, longitudeDelta: fit.longitudeSpan)))
                #if DEBUG
                cameraAction = action == .route ? "route" : "target"
                #endif
            } label: {
                Label(LocalizedStringKey(key), systemImage: action == .route ? "point.topleft.down.to.point.bottomright.curvepath" : "scope")
                    .fixedSize(horizontal: false, vertical: true)
            }.buttonStyle(.cy(.secondary, fullWidth: false)).frame(minHeight: 44)
                .disabled(request == nil)
                .accessibilityHint(Text("walkingCamera.focusHint"))
                .accessibilityIdentifier(key)
        }
    }

    @ViewBuilder private func actions(_ model: WalkingNavigationCoordinator) -> some View {
        WalkingPowerNotice(presentation: power)
        if isCameraScopeCurrent(model), model.cameraSnapshot != nil {
            cameraControl(model, action: .route)
            cameraControl(model, action: .target)
        }
        if model.route != nil {
            CYPillButton("walking.steps", style: .secondary) { showsSteps = true }
                .accessibilityIdentifier("walking.steps.open").accessibilityFocused($stepsFocused)
        }
        // v3 §5: one white primary — 去核销 near the destination, otherwise 开始 / 继续 (the phases never overlap).
        let offered = model.verificationRevision
        let verifies = offered != nil && onOpenVerification != nil
        if verifies || model.phase.mayStart {
            CYPillButton(LocalizedStringKey(verifies ? "walking.openVerification" : (model.phase == .ready ? "walking.start" : "walking.resume"))) {
                if verifies {
                    guard scenePhase == .active, model.reference == reference, let offered,
                          model.verificationRevision == offered else { return }
                    onOpenVerification?(); return
                }
                Task {
                    await model.start()
                    guard !offline, model.phase == .navigating || model.phase == .nearDestination else { return }
                    do { savedDestination = try factory.saveDestination(from: model); checkpointFailed = false }
                    catch { checkpointFailed = true }
                }
            }.accessibilityIdentifier(verifies ? "walking.openVerification" : "walking.start")
        }
        if model.phase.mayPause {
            CYPillButton("walking.pause", style: .secondary) { model.pause() }
                .accessibilityIdentifier("walking.pause")
        }
        if checkpointFailed {
            CYStatusChip("walking.saved.failed", tone: .warning, systemImage: "exclamationmark.triangle").accessibilityIdentifier("walking.saved.failed")
        } else if let savedDestination, factory.savedDestinationIsCurrent(savedDestination) {
            Text("walking.saved.notice").cyText(.meta).accessibilityIdentifier("walking.saved.notice")
        }
        CYPillButton("walking.cancel", style: .tertiary) {
            model.cancel()
            if let savedDestination {
                do { try factory.removeSavedDestination(savedDestination); self.savedDestination = nil; checkpointFailed = false }
                catch { checkpointFailed = true }
            }
        }
            .accessibilityIdentifier("walking.cancel")
    }
}

/// Reads the live coordinator instead of retaining a route snapshot after invalidation.
@MainActor private struct WalkingStepsDetail: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var typeSize
    let model: WalkingNavigationCoordinator
    #if DEBUG
    @Environment(\.walkingFixtureScopeExpiry) private var expireFixtureScope
    #endif
    var body: some View {
        List {
            if let route = model.route {
                Section("walking.destinationDetails") {
                    if let target = model.target {
                        Text(verbatim: target.title).cyText(.cardTitle)
                        if let address = target.address { Text(verbatim: address) }
                        if let businessTime = target.businessTime { LabeledContent("walking.businessTime", value: businessTime) }
                    }
                    LabeledContent("walking.routeDistance") { WalkingDistanceText(meters: route.distanceMeters) }
                    if let seconds = route.etaSeconds { LabeledContent("walking.routeETA") { WalkingDurationText(seconds: seconds) } }
                    if let accuracy = model.accuracyMeters { LabeledContent("walking.accuracy") { WalkingDistanceText(meters: accuracy) } }
                }
                Section("walking.steps") {
                    ForEach(Array(route.steps.enumerated()), id: \.offset) { index, step in
                        VStack(alignment: .leading, spacing: 6) {
                            if model.progress?.stepIndex == index { Label("walking.nextStep", systemImage: "arrow.turn.up.right").cyText(.meta) }
                            Text(verbatim: step.instruction).fixedSize(horizontal: false, vertical: true)
                            WalkingDistanceText(meters: step.distanceMeters).foregroundStyle(.secondary)
                        }.accessibilityElement(children: .combine)
                            .accessibilityAddTraits(model.progress?.stepIndex == index ? .isSelected : [])
                            .accessibilityIdentifier("walking.step.\(index)")
                    }
                }
                if let provider = route.provider {
                    Section("walking.providerDetails") {
                        Text(verbatim: provider.attribution).accessibilityIdentifier("walking.provider")
                        ForEach(Array(provider.advisoryNotices.enumerated()), id: \.offset) { _, notice in Text(verbatim: notice) }
                    }
                }
            } else {
                CYEmptyState(systemImage: "figure.walk", "walking.error.unavailable")
                    .accessibilityIdentifier("walking.steps.unavailable")
            }
            // One safety line; arrival and foreground rules are not repeated here.
            Section { Label("walking.safety", systemImage: "exclamationmark.triangle") }.cyText(.bodyCompact)
        }.accessibilityIdentifier("walking.steps.list")
            #if DEBUG
            .accessibilityValue(Text(verbatim: typeSize == .accessibility5 ? "dynamicTypeSize=accessibility5" : "dynamicTypeSize=other"))
            #endif
            .appNavigationTitle("walking.steps")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("walking.closeSteps") { dismiss() }.accessibilityIdentifier("walking.steps.close")
                }
                #if DEBUG
                if let expireFixtureScope {
                    ToolbarItem(placement: .bottomBar) {
                        Button("Expire synthetic scope", action: expireFixtureScope)
                            .accessibilityIdentifier("walking.fixture.expireScope")
                    }
                }
                #endif
            }
    }
}

/// Observes a local OS setting only. Changes never invoke a navigation action.
@MainActor @Observable final class WalkingPowerPresentation {
    private(set) var isLowPowerMode = false
    func refresh(using read: () -> Bool) { isLowPowerMode = read() }
}

@MainActor struct WalkingPowerNotice: View {
    let presentation: WalkingPowerPresentation
    var body: some View {
        if presentation.isLowPowerMode {
            Label("walking.power.notice", systemImage: "battery.25percent")
                .cyText(.bodyCompact).fixedSize(horizontal: false, vertical: true)
                .accessibilityIdentifier("walking.power.notice")
        }
    }
}
