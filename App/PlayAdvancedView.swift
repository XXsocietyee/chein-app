import SwiftUI

@MainActor struct PlayAdvancedView: View {
    @Bindable var model: PlayAdvancedCoordinator
    var device: PlayDeviceCaptureCoordinator? = nil
    var mediaScope: UUID = UUID()
    var makeAudio: (@MainActor () -> PlatformAudioPlayback)? = nil
    var approvedArtworkHosts: Set<String> = []
    var makeSensorProvider: (@MainActor () -> any PlayKitSensorProviding)? = nil
    var spatialApproval = PlayKitSpatialApproval()
    /// Override for SUBMIT_HANGMAN. Nil uses the advanced-action review on this screen.
    var ugHangmanWrite: PlayKitHangmanWrite? = nil
    /// Override for accusation. Nil lets the qa screen publish SUBMIT_QA when UG-03 is publishable.
    var ugAccusationWrite: PlayKitAccusationWrite? = nil
    /// Override for album completion. Nil uploads one photo, then posts SUBMIT_ALBUM.
    var albumComplete: (() -> Void)? = nil
    /// Hangman title fallback: station question, then place name. Pass text is the solved line when the kit has none.
    var stationQuestion: String? = nil
    var stationName: String? = nil
    var stationPassText: String? = nil
    let onReady: (PlayAdvancedState) -> Void
    @State private var teamSurfaceID = UUID()
    @State private var teamSurfaceVisible = false
    @State private var continueReason: String?
    /// Only one game may be presented. App-only tools keep their half-sheet presentation.
    @State private var openKit: PlayAdvancedKitSheet?
    @State private var fullKit: PlayAdvancedKitSheet?
    @State private var packReview: PlayKitActionReview?
    @State private var packSending = false
    @State private var visit = UUID()
    private var currentKit: PlayAdvancedKitSheet? { fullKit ?? openKit }
    @Environment(\.playNativeDeviceHost) private var environmentDeviceHost
    /// QA-093: this page is pushed, so the station page's environment does not reach it. The host provider comes from
    /// its own `device`; the environment is only a fallback.
    private var nativeDeviceHost: PlayNativeDeviceProvider? { device?.nativeDeviceHost ?? environmentDeviceHost }
    @State private var kitDirty = false
    @State private var albumCapture = false
    @State private var showingAlbumRetry = false
    /// MP album completion: one pick (camera or library) → upload → SUBMIT_ALBUM, with its upload state.
    @State private var albumUpload: PlayKitAlbumUploadState = .none
    @State private var albumUploadedURL: String?
    @State private var albumSourceChoice = false
    @State private var toastMessage: String?
    @Environment(\.nativePlatformRuntime) private var nativePlatform
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.offlineWriteSession) private var offlineWriteSession
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ViewBuilder var body: some View {
        // QA-093: one stable view (not a `Group`), so the device sheet host below appears and leaves once, not per branch.
        ZStack {
            if !model.hasCurrentReadLifetime { Text("playMode.recoveryBlocked") }
            else if let refusal = model.refusal { PlayBusinessRefusalView(refusal: refusal) }
            else { currentContent }
        }
        // QA-093: the page hosts the camera / library sheets while no kit sheet is open; an open kit sheet hosts them itself.
        .modifier(PlayNativeDeviceSheets(provider: nativeDeviceHost))
    }
    /// MP advanced-game 随机卡: 已翻开 N / M, the drawn cards (label · content), then 翻开一张 (翻开中… while sending),
    /// off once every card is drawn. The server draws (`DRAW`); nothing is picked on the phone.
    @ViewBuilder private func randomCard(_ state: PlayAdvancedState) -> some View {
        let total = state.config["random"]["drawCount"].integer ?? 0
        Section {
            ForEach(Array(state.draws.enumerated()), id: \.offset) { _, draw in
                VStack(alignment: .leading, spacing: CYSpacing.xxs) {
                    if let label = draw["label"].text { Text(verbatim: label).cyText(.label) }
                    if let content = draw["content"].text { Text(verbatim: content).cyText(.body) }
                }
                .accessibilityElement(children: .combine)
            }
            // v3 §5 one primary: once the pack is ready for base, 继续 below is the primary and the draw steps back.
            CYPillButton(LocalizedStringKey(model.pending != nil ? "playx.advanced.random.drawing" : "playx.advanced.random.draw"),
                         style: state.readyForBase || terminal != nil ? .secondary : .primary) {
                presentKit(.screen(.random))
            }
            .listRowBackground(Color.clear)
            .disabled(!model.canInteract || state.draws.count >= total)
            .accessibilityIdentifier("playx.advanced.random.draw")
        } header: {
            HStack {
                Text("playx.advanced.random.title")
                Spacer()
                Text("playx.advanced.random.count \(state.draws.count) \(total)").monospacedDigit()
            }
        }
    }
    /// The round ended without a pass and the server says what comes next (MP `terminal-result`).
    private var terminal: PlayKitTerminalProjection? {
        guard model.isCurrent, let state = model.state else { return nil }
        return PlayKitTerminalProjection(state: state)
    }
    private var currentContent: some View {
        List {
            Section {
                if let issue = model.issue { PlayExperienceIssueView(issue: issue) }
                if model.state == nil && model.phase == "loading" {
                    // MP advanced-game `ag__loading`.
                    Text("playx.advanced.preparing").cyText(.bodyCompact).foregroundStyle(CYColor.textSecondary)
                        .accessibilityIdentifier("playx.advanced.preparing")
                }
                if model.state == nil && ["idle", "rejected", "disabled"].contains(model.phase) { CYPillButton("playx.advanced.start") { Task { await model.start() } }.listRowBackground(Color.clear) }
                if model.state != nil && model.pending == nil { CYPillButton("playx.refresh", style: .secondary) { Task { await model.refreshAuthoritative() } }.listRowBackground(Color.clear) }
                // A failed read with nothing waiting has 刷新 above as its one way on.
                if PlayKitWayOn.of(model) == .check {
                    CYPillButton("playx.reconcile", style: .secondary) {
                        Task {
                            await SessionOfflineSyncModel.shared.performWriteOptIn(
                                environmentSession: offlineWriteSession.session,
                                routes: ["/api/play/advanced/action"]
                            ) {
                                await model.recover()
                            }
                        }
                    }.listRowBackground(Color.clear)
                }
                if model.phase == "retryable" {
                    CYPillButton("playx.retryExact", style: .tertiary) {
                        Task {
                            await SessionOfflineSyncModel.shared.performWriteOptIn(
                                environmentSession: offlineWriteSession.session,
                                routes: ["/api/play/advanced/action"]
                            ) {
                                await model.retryExact()
                            }
                        }
                    }.listRowBackground(Color.clear)
                }
            }
            CYScreenOfflineWriteSection(
                routes: ["/api/play/advanced/action"],
                session: offlineWriteSession.session
            )
            if let receipt = model.modInstallationActionReceipt, let requestID = model.modInstallationActionKey {
                ModInstallationNativeActionReceiptView(receipt: receipt, requestID: requestID)
            }
            if model.state == nil, nativePlatform?.acceptance.localRemindersEnabled == true {
                Section { NativeTimeWindowHostView(advanced: model, segment: .null) }
            }
            if let state = model.state {
                Section("playx.advanced.authority") {
                    // Mini-program summary strip (advanced-game index.wxml:20): the MP status word for
                    // RUNNING / COMPLETED / FAILED / EXPIRED only (else nothing, never "—" or the raw enum),
                    // then 得分 only when the score is above 0.
                    let statusKey = PlayAdvancedStatusWord.key(for: state.status)
                    let shownScore = state.score.flatMap { $0 > 0 ? $0 : nil }
                    if statusKey != nil || shownScore != nil {
                        HStack(spacing: CYSpacing.xl) {
                            if let statusKey { Text(statusKey) }
                            if let shownScore { Text("playx.advanced.scoreLine \(shownScore)").monospacedDigit() }
                        }
                        .cyText(.body)
                        .accessibilityElement(children: .combine)
                        .accessibilityIdentifier("playx.advanced.summary")
                    }
                    if state.deadlineAt != nil {
                        Label("playkit.timedRound", systemImage: "timer")
                            .cyText(.label).foregroundStyle(CYColor.textSecondary)
                            .accessibilityIdentifier("playx.advanced.timedRound")
                    }
                    // MP advanced-game: a failed or timed-out round starts again from the panel, whatever the stop holds.
                    if let terminal, terminal.canRetry {
                        CYPillButton(LocalizedStringKey(PlayAdvancedPackRules.retryKey(terminal))) { Task { await model.retryTerminal() } }
                            .listRowBackground(Color.clear)
                            .disabled(!model.canRetryTerminal)
                            .accessibilityIdentifier("playx.advanced.retry")
                    }
                    if PlayAdvancedPackRules.canContinue(state) {
                        CYPillButton("playx.advanced.continue") {
                            let ready = model.pending == nil && model.isCurrent && model.phase == "ready"
                            if let reason = DisabledCallToAction.reason(enabled: ready) {
                                continueReason = reason
                                return
                            }
                            continueReason = nil
                            onReady(state)
                            dismiss()
                        }
                            .listRowBackground(Color.clear)
                            .accessibilityIdentifier("playx.advanced.continue")
                        if let continueReason {
                            Text(verbatim: continueReason)
                                .cyText(.bodyCompact)
                                .accessibilityIdentifier("playx.advanced.continue.reason")
                        }
                    }
                }
                ForEach(orderedKits(state)) { sheet in
                    if sheet.key == "random", state.playKit["random"].object == nil {
                        randomCard(state)
                    } else {
                        Section {
                            let segment = state.playKit[sheet.key]
                            kitRow(sheet, title: segment["title"].text ?? segment["prompt"].text,
                                   recorded: recorded(sheet, state))
                        }
                    }
                }
                // Existing non-screen kits remain explicitly distinct from this migration.
                ForEach((state.playKit.object ?? [:]).keys.filter { PlayKitScreenKind(rawValue: $0) == nil && !PlayAdvancedKitSheet.ownKeys.contains($0) && state.playKit[$0].object != nil }.sorted(), id: \.self) { kind in
                    Section {
                        Group {
                            if let title = state.playKit[kind]["title"].text, !title.isEmpty { Text(verbatim: title) }
                            else { Text("playx.advanced") }
                        }
                        .cyText(.cardTitle)
                        if let description = state.playKit[kind]["description"].text { Text(verbatim: description) }
                        // Same as the stop page: a task this app cannot run is never a dead end.
                        Text("playx.stop.cannotComplete").cyText(.bodyCompact)
                            .accessibilityIdentifier("playx.stop.cannotComplete")
                        CYPillButton("playx.refresh", style: .secondary, systemImage: "arrow.clockwise") {
                            Task { await model.refreshAuthoritative() }
                        }
                        .listRowBackground(Color.clear)
                        .disabled(model.pending != nil)
                        .accessibilityIdentifier("playx.stop.refresh")
                    }
                }
                if state.isMultiplayer {
                    Section("playx.advanced.roles") { PlayAdvancedTeamControls(model: model, surfaceID: teamSurfaceID) }
                }
                if state.config["leaderboard"]["enabled"].bool == true {
                    Section("advancedBoard.title") { PlayAdvancedLeaderboardView(model: model, surfaceID: teamSurfaceID) }
                }
            }
        }.cyGroupedSurface().scrollContentBackground(.hidden).cyLiquidCanvas().privacySensitive().navigationTitle("playx.advanced").navigationBarTitleDisplayMode(.inline).accessibilityIdentifier("playx.advanced.view")
        .onAppear { teamSurfaceVisible = true; model.beginTeamSurface(id: teamSurfaceID) }
        .task(id: model.state?.version) { await model.loadAdvancedLeaderboard(surfaceID: teamSurfaceID) }
        // r17 L23 self-check P1: a timed station re-reads the server at its deadline until the end state arrives.
        .task(id: fullKit == nil ? model.state.map { "\($0.sessionID)@\($0.deadlineAt ?? 0)@\($0.status)" } : nil) {
            if fullKit == nil { await model.settleDeadline() }
        }
        .onDisappear {
            // A fullScreenCover hides the pack. Only popping the pack ends the advanced session surface.
            guard fullKit == nil else { return }
            teamSurfaceVisible = false; model.endTeamSurface(id: teamSurfaceID)
            model.closeAdvancedPanel()
        }
        .cySheet(item: $openKit, onDismiss: endKit) { sheet in
            kitPage(sheet).cyDomainSheet(detents: [.half, .full])
        }
        .cyFullScreenCover(item: $fullKit, onDismiss: endKit) { sheet in
            kitPage(sheet)
                .modifier(PlayKitEntrance())
                .task(id: model.state.map { "\($0.sessionID)@\($0.deadlineAt ?? 0)@\($0.status)" }) { await model.settleDeadline() }
        }
        .cyToast(verbatimMessage: Binding(get: { currentKit == nil ? toastMessage : nil }, set: { toastMessage = $0 }))
        .onChange(of: model.playKitPresentation.playKitOpen) { _, open in if !open { closeKit() } }
        .onChange(of: scenePhase) { _, phase in
            if phase == .background { model.endTeamSurface(id: teamSurfaceID) }
            else if phase == .active && teamSurfaceVisible { model.beginTeamSurface(id: teamSurfaceID); Task { await model.loadAdvancedLeaderboard(surfaceID: teamSurfaceID) } }
        }
    }

    private func orderedKits(_ state: PlayAdvancedState) -> [PlayAdvancedKitSheet] {
        let screens = PlayKitScreenKind.present(in: state).filter { PlayAdvancedPackRules.lists($0, in: state) }
        var kits = screens.map(PlayAdvancedKitSheet.screen)
        if state.playKit["hangman"].object != nil { kits.append(.hangman) }
        kits += DeductionKitKind.present(in: state.playKit).map(PlayAdvancedKitSheet.deduction)
        if state.playKit["album"].object != nil { kits.append(.album) }
        let keys = PlayAdvancedPackRules.ordered(kits.map(\.key), r5: state.config["outcomeRulesVersion"].integer == 1,
                                                albumDone: state.playKit["album"]["done"].bool == true)
        return keys.compactMap { key in kits.first { $0.key == key } }
    }

}

extension PlayAdvancedView {
    private func closeKit() {
        packReview = nil
        fullKit = nil
        openKit = nil
    }

    private func endKit() {
        visit = UUID()
        device?.cancel()
        kitDirty = false
        packReview = nil
        albumCapture = false
        albumSourceChoice = false
        showingAlbumRetry = false
        albumUploadedURL = nil
        albumUpload = .none
        model.closePlayKitSheet()
    }

    private func kitPage(_ sheet: PlayAdvancedKitSheet) -> some View {
        NavigationStack {
            kitSheet(sheet)
                .toolbar {
                    ToolbarItem(placement: .topBarTrailing) {
                        PlayPetStill(topicID: model.state?.topicID, compact: true)
                    }
                }
                .cySheet(item: $packReview) { item in packConfirmation(item) }
        }
        .modifier(PlayNativeDeviceSheets(provider: nativeDeviceHost))
        .interactiveDismissDisabled(kitDirty)
        .cyToast(verbatimMessage: $toastMessage)
        .onChange(of: scenePhase) { _, phase in
            if phase != .active { packReview = nil }
            if phase == .background { device?.cancel() }
        }
    }

    private func reviewPackAction(kind: String, action: String, detail: [String: PlayWireValue] = [:]) {
        guard packReview == nil, !packSending, scenePhase == .active else { return }
        do { packReview = try model.review(kind: kind, action: action, detail: detail) }
        catch { toastMessage = appLocalized("playkit.unavailable", locale: .current) }
    }

    private func packConfirmation(_ item: PlayKitActionReview) -> some View {
        CYSheet("playkit.submitQuestion", detents: [.half, .full]) {
            Text(LocalizedStringKey("playkit.kind." + item.kind)).cyText(.cardTitle)
        } footer: {
            VStack(spacing: CYDS.Space.x2) {
                CYButton("确认") {
                    guard packReview?.id == item.id, !packSending, scenePhase == .active else { return }
                    packReview = nil
                    sendPackAction(item)
                }
                .disabled(!model.canInteract || model.state?.sessionID != item.sessionID || model.state?.version != item.version)
                .accessibilityIdentifier("playkit.review.confirm")
                CYButton("playkit.cancel", variant: .secondary) { packReview = nil }
            }
        }
    }

    private func presentKit(_ sheet: PlayAdvancedKitSheet) {
        guard currentKit == nil else { return }
        visit = UUID()
        var transaction = Transaction()
        transaction.disablesAnimations = !sheet.halfSheet || StoryGameTransition.duration(reduceMotion: reduceMotion) == 0
        withTransaction(transaction) {
            if sheet.halfSheet { openKit = sheet } else { fullKit = sheet }
        }
        model.openPlayKitSheet()
    }

    private func kitRow(_ sheet: PlayAdvancedKitSheet, title: String?, recorded: Bool) -> some View {
        Button {
            presentKit(sheet)
        } label: {
            HStack {
                VStack(alignment: .leading, spacing: 6) {
                    Text(LocalizedStringKey("playkit.kind." + sheet.key)).cyText(.cardTitle)
                    if let title, !title.isEmpty { Text(verbatim: title).font(.subheadline) }
                    if recorded { Text("playkit.result.recorded").cyText(.meta) }
                }
                Spacer(minLength: CYSpacing.sm)
                Image(systemName: "chevron.up").font(.footnote.weight(.semibold)).foregroundStyle(CYColor.textTertiary).accessibilityHidden(true)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("playkit.open." + sheet.key)
    }

    @ViewBuilder private func kitSheet(_ sheet: PlayAdvancedKitSheet) -> some View {
        switch sheet {
        case .screen(let kind):
            PlayKitScreen(model: model, kind: kind, presentation: .sheet, reportDirty: { kitDirty = $0 }, device: device, mediaScope: mediaScope,
                makeAudio: makeAudio, approvedArtworkHosts: approvedArtworkHosts, makeSensorProvider: makeSensorProvider, spatialApproval: spatialApproval,
                ugAccusationWrite: ugAccusationWrite)
        case .hangman:
            Group {
                if let segment = model.state?.playKit["hangman"], segment.object != nil {
                    ScrollView {
                    PlayKitSheetStatus(model: model, kit: sheet.key)
                    if let terminal { terminalPanel(terminal) }
                    else {
                        PlayKitHangmanView(projection: PlayKitHangmanProjection(segment: segment), enabled: model.canInteract && !packSending,
                            stationQuestion: stationQuestion, stationName: stationName, stationPassText: stationPassText,
                            submit: ugHangmanWrite ?? hangmanWrite, close: closeKit,
                            segment: segment, nodeID: model.state?.nodeID, playKit: model.state?.playKit ?? .null,
                            approvedHosts: approvedArtworkHosts, version: model.state?.version,
                            answering: model.pending != nil || model.phase == "submitting", refused: model.wasRefused)
                            .padding()
                    }
                    }
                    .scrollDismissesKeyboard(.interactively)
                    .nativeGameStageSurface(.page)
                } else { CYEmptyState(systemImage: "rectangle.slash", "playkit.unavailable") }
            }
            .modifier(PlayAdvancedKitSheetChrome(key: sheet.key, close: closeKit))
        case .deduction(let kind):
            Group {
                if let segment = model.state?.playKit[kind.rawValue], segment.object != nil {
                    ScrollView {
                        PlayKitSheetStatus(model: model, kit: sheet.key)
                        if let terminal { terminalPanel(terminal) }
                        else {
                            DeductionKitView(kind: kind, segment: segment, enabled: model.canInteract && packReview == nil && !packSending, submit: deductionWrite(kind), close: closeKit)
                                .padding()
                        }
                    }
                } else { CYEmptyState(systemImage: "rectangle.slash", "playkit.unavailable") }
            }
            .modifier(PlayAdvancedKitSheetChrome(key: sheet.key, close: closeKit))
        case .album:
            Group {
                if let state = model.state, let album = PlayKitAlbumProjection(state: state) {
                    ScrollView {
                        PlayKitSheetStatus(model: model, kit: sheet.key)
                        if let terminal {
                            terminalPanel(terminal)
                        } else if NativeR2Flags.games {
                            CameraAlbumView(projection: album, approvedHosts: approvedArtworkHosts, complete: albumComplete ?? albumFinish, close: closeKit,
                                            upload: albumUpload, reselect: albumFinish == nil ? nil : { albumUpload = .none; albumSourceChoice = true })
                        } else {
                            PlayKitAlbumView(projection: album, approvedHosts: approvedArtworkHosts, complete: albumComplete ?? albumFinish, close: closeKit)
                        }
                        if terminal == nil { albumCapturePanel }
                    }
                    // On the album itself: on the page under this sheet nobody could see it. 查看重试 sends the same photo again.
                    .cyModalOverlay(isPresented: showingAlbumRetry) {
                        PlayKitAlbumRetryModal(
                            onCancel: { showingAlbumRetry = false },
                            onConfirm: {
                                showingAlbumRetry = false
                                Task { await albumUploadAndSubmit() }
                            }
                        )
                    }
                    // MP `wx.chooseMedia` sourceType camera + album, one photo.
                    .confirmationDialog(Text("playkit.album.complete"), isPresented: $albumSourceChoice, titleVisibility: .hidden) {
                        Button("playkit.album.source.camera") { albumChoose(library: false) }
                        if device?.supportsLibraryPhotos == true {
                            Button("playkit.album.source.library") { albumChoose(library: true) }
                        }
                        Button("playkit.cancel", role: .cancel) {}
                    }
                    .onChange(of: albumIdentity) { _, _ in albumUpload = .none; albumUploadedURL = nil }
                } else { CYEmptyState(systemImage: "rectangle.slash", "playkit.unavailable") }
            }
            .modifier(PlayAdvancedKitSheetChrome(key: sheet.key, close: closeKit))
        }
    }

    private func recorded(_ sheet: PlayAdvancedKitSheet, _ state: PlayAdvancedState) -> Bool {
        let segment = state.playKit[sheet.key]
        switch sheet {
        case .screen(let kind):
            if kind == .branch, PlayAdvancedPackRules.feedbackOpen(state) {
                return PlayKitScreenProjection(kind: .branch, segment: state.branch).complete
            }
            return ChapterInlineKitSelection.complete(kind, in: state)
        case .hangman: return segment["solved"].bool == true
        case .album: return segment["done"].bool == true
        case .deduction(let kind): return DeductionVerdict(segment).done(kind)
        }
    }

    private func terminalPanel(_ terminal: PlayKitTerminalProjection) -> some View {
        PlayAdvancedTerminalPanel(model: model, terminal: terminal, approvedHosts: approvedArtworkHosts, close: closeKit)
    }

    /// r17 deduction kits through the same advanced review and offline write opt-in as hangman.
    private func deductionWrite(_ kind: DeductionKitKind) -> DeductionKitWrite {
        { action, payload in
            guard !packSending, packReview == nil, scenePhase == .active else { return false }
            if PlayAdvancedPackRules.needsConfirmation(action: action, alreadyConfirmed: false) {
                reviewPackAction(kind: kind.rawValue, action: action, detail: payload)
                return packReview != nil
            }
            do {
                sendPackAction(try model.review(kind: kind.rawValue, action: action, detail: payload))
                return true
            } catch {
                toastMessage = appLocalized("playkit.unavailable", locale: .current)
                return false
            }
        }
    }

    // Hangman already shows 确认 on its own board. Freeze that version before scheduling the write.
    private var hangmanWrite: PlayKitHangmanWrite {
        { payload in
            guard !packSending, scenePhase == .active else { return }
            do {
                let item = try model.review(kind: PlayKitPublishedWrites.hangmanKind,
                                            action: PlayKitPublishedWrites.hangmanAction, detail: payload)
                sendPackAction(item)
            } catch { toastMessage = appLocalized("playkit.unavailable", locale: .current) }
        }
    }

    private func sendPackAction(_ item: PlayKitActionReview) {
        guard !packSending else { return }
        packSending = true
        Task {
            defer { packSending = false }
            _ = await SessionOfflineSyncModel.shared.performWriteOptIn(
                environmentSession: offlineWriteSession.session, routes: ["/api/play/advanced/action"],
                explicitKey: item.id.uuidString
            ) { await model.submit(item) }
        }
    }

    /// R5 albums that are not done open the photo step. An in-flight unknown SUBMIT_ALBUM does not start another.
    private var albumFinish: (() -> Void)? {
        guard model.phase != "unknown", model.pending?.action != PlayKitPublishedWrites.albumAction,
              let state = model.state, let album = PlayKitAlbumProjection(state: state),
              album.completionEnabled, !album.done, model.canInteract else { return nil }
        return { albumCTA() }
    }

    /// MP `onCta`: review_pending → the review modal; uploaded → resubmit the same evidence; retry → upload the
    /// same photo again; otherwise pick a photo. Without a device provider the gated capture panel shows instead.
    private func albumCTA() {
        guard device != nil else { albumCapture = true; return }
        switch albumUpload {
        case .reviewPending: showingAlbumRetry = true
        case .uploaded:
            if let url = albumUploadedURL { submitAlbum(url: url) } else { albumSourceChoice = true }
        case .retry: Task { await albumUploadAndSubmit() }
        case .none, .rejected, .reselect: albumSourceChoice = true
        }
    }

    private func albumChoose(library: Bool) {
        guard let device else { albumCapture = true; return }
        albumUpload = .none; albumUploadedURL = nil
        let lifetime = visit, identity = albumIdentity
        Task {
            await device.capture(.photo, usePhotoLibrary: library)
            guard visit == lifetime, currentKit == .album, identity == albumIdentity else { return }
            guard device.output != nil else {
                if device.issue != nil { albumUpload = .reselect }
                return
            }
            await albumUploadAndSubmit()
        }
    }

    private func albumUploadAndSubmit() async {
        guard let device else { return }
        let lifetime = visit, identity = albumIdentity
        if device.reviewedPhoto() == nil { await device.uploadPhoto() }
        guard visit == lifetime, currentKit == .album, identity == albumIdentity else { return }
        guard case .photo(uploadedURL: let url)? = device.reviewedPhoto() else {
            albumUpload = PlayKitAlbumUploadState.failure(device.issue)
            return
        }
        albumUploadedURL = url; albumUpload = .uploaded
        submitAlbum(url: url)
    }

    @ViewBuilder private var albumCapturePanel: some View {
        // `PlayKitSheetStatus` above carries a photo whose result is not known yet.
        if albumCapture, !(model.phase == "unknown" && model.pending?.action == PlayKitPublishedWrites.albumAction) {
            Group {
                if let device {
                    PlayKitPhotoInput(model: device, identity: albumIdentity, enabled: model.canInteract && model.pending == nil,
                                      onDirty: { kitDirty = true }, onURL: submitAlbum(url:))
                } else {
                    Label("playkit.camera.gated", systemImage: "camera")
                }
            }
            .padding(.horizontal)
            .accessibilityIdentifier(device == nil || device?.issue != nil ? "playkit.album.uploadFailed" : "playkit.album.upload")
        }
    }

    private var albumIdentity: String { "\(model.state?.sessionID ?? -1):\(model.state?.version ?? -1):album" }

    /// Upload failure stays failed and does not post. A ready https URL posts SUBMIT_ALBUM.
    private func submitAlbum(url: String) {
        guard model.pending == nil, model.phase != "unknown",
              case .ready(let accepted) = PlayAlbumUploadOutcome.resolve(url: url, issue: device?.issue) else { return }
        reviewPackAction(kind: PlayKitPublishedWrites.albumKind, action: PlayKitPublishedWrites.albumAction,
                         detail: PlayKitPublishedWrites.albumDetail(imageURL: accepted))
    }
}

/// Word guess, deduction and album draw outside `NativeGameShell`: the same end page as the games inside it.
@MainActor private struct PlayAdvancedTerminalPanel: View {
    let model: PlayAdvancedCoordinator
    let terminal: PlayKitTerminalProjection
    let approvedHosts: Set<String>
    let close: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: CYSpacing.md) {
            NativeGameTerminalCard(terminal: terminal) {
                ForEach(terminal.images, id: \.self) { url in PlayKitArtwork(source: url, approvedHosts: approvedHosts) }
            }
            if terminal.canRetry {
                CYPillButton(LocalizedStringKey(PlayAdvancedPackRules.retryKey(terminal))) { Task { await model.retryTerminal() } }
                    .disabled(!model.canRetryTerminal)
                    .accessibilityIdentifier("playkit.terminal.retry")
            }
            CYPillButton("playkit.terminal.close", style: terminal.canRetry ? .secondary : .primary, action: close)
                .accessibilityIdentifier("playkit.terminal.close")
        }
        .foregroundStyle(CYDS.Tone.text)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding()
    }
}

/// Fade the play surface without moving its controls under the player's hand.
struct PlayKitEntrance: ViewModifier {
    @QuestifyReduceMotion private var reduceMotion
    @State private var visible = false
    func body(content: Content) -> some View {
        content
            .opacity(visible || reduceMotion ? 1 : 0)
            .onAppear { withAnimation(reduceMotion ? nil : CYMotion.fade) { visible = true } }
    }
}

/// Which playkit sits in the sheet over the advanced pack.
enum PlayAdvancedKitSheet: Identifiable, Equatable {
    case screen(PlayKitScreenKind), hangman, album, deduction(DeductionKitKind)
    /// playKit keys with their own native sheet outside PlayKitScreenKind.
    static let ownKeys: Set<String> = Set(["hangman", "album"] + DeductionKitKind.allCases.map(\.rawValue))
    var key: String {
        switch self {
        case .screen(let kind): return kind.rawValue
        case .deduction(let kind): return kind.rawValue
        case .hangman: return "hangman"
        case .album: return "album"
        }
    }
    var id: String { key }
    private static let halfSheetKinds: Set<PlayKitScreenKind> = [.silentOrder, .diyName, .musicCorner, .slowTask]
    /// Current mini-program games always use a fullScreenCover.
    var halfSheet: Bool {
        guard case .screen(let kind) = self else { return false }
        return Self.halfSheetKinds.contains(kind)
    }
}

private struct PlayAdvancedKitSheetChrome: ViewModifier {
    let key: String; let close: () -> Void
    func body(content: Content) -> some View {
        content.navigationTitle(Text(LocalizedStringKey("playkit.kind." + key)))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                // The same word as the games in the shell: 退出, not a second 返回.
                ToolbarItem(placement: .cancellationAction) {
                    Button("nativeGames.exit", action: close)
                        .accessibilityLabel(Text("nativeGames.exit.a11y"))
                        .accessibilityIdentifier("playkit.close")
                }
            }
            .accessibilityIdentifier("playkit.screen." + key)
    }
}

enum PlayAdvancedStatusWord {
    /// MP advanced-game status words (index.wxml:20); any other status shows no word.
    static func key(for status: String) -> LocalizedStringKey? {
        switch status.uppercased() {
        case "RUNNING": return "playx.advanced.status.running"
        case "COMPLETED": return "playx.advanced.status.completed"
        case "FAILED": return "playx.advanced.status.failed"
        case "EXPIRED": return "playx.advanced.status.expired"
        default: return nil
        }
    }
}

/// r17 #8: the full-screen state for an entitlement / run-end refusal (mini program `emptyTip` + `emptyKind`).
struct PlayBusinessRefusalView: View {
    let refusal: PlayBusinessRefusal
    @Environment(\.dismiss) private var dismiss
    @Environment(\.locale) private var locale
    /// The server's reason in Chinese when it is a sentence for people; our own line otherwise and in English.
    static func line(_ refusal: PlayBusinessRefusal, chinese: Bool) -> String {
        if chinese {
            // Our own Chinese line is the tip the same refusal has without a server text.
            let code = refusal.next == .missing ? PlayBusinessRefusal.sessionEnded : PlayBusinessRefusal.passRequired
            let own = PlayBusinessRefusal.state(errorCode: code, message: nil, selfPlay: refusal.next == .needPass)
            return PlayerSafeMessage.display(refusal.tip) ?? own?.tip ?? ""
        }
        switch refusal.next {
        case .missing: return "This run has ended"
        case .needPass: return "Your ticket is no longer valid"
        case .signup: return "Your registration is no longer valid"
        }
    }
    var body: some View {
        ContentUnavailableView {
            Label { Text(verbatim: Self.line(refusal, chinese: ChannelCopy.isChinese(locale))) } icon: {
                Image(systemName: refusal.next == .missing ? "flag.checkered" : "ticket")
            }
        } actions: {
            Button("playx.refusal.close") { dismiss() }
                .buttonStyle(.cy(.primary))
                .accessibilityIdentifier("playx.refusal.close")
        }
        .accessibilityIdentifier("playx.refusal." + refusal.next.rawValue)
    }
}
