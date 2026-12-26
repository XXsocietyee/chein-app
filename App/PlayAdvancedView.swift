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
    /// The one playkit sheet over the pack. Opening another replaces it; closing the panel closes it.
    @State private var openKit: PlayAdvancedKitSheet?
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
    @Environment(\.locale) private var locale
    @Environment(\.nativePlatformRuntime) private var nativePlatform
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.offlineWriteSession) private var offlineWriteSession
    /// Read once per station open; the 背景音乐 toggle lives on the play page, which owns the stored preference.
    private var stationBGMOn: Bool { PlaySoundSettings.shared.musicOn }
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ViewBuilder var body: some View {
        // QA-093: one stable view (not a `Group`), so the device sheet host below appears and leaves once, not per branch.
        ZStack {
            if !model.hasCurrentReadLifetime { Text("playMode.recoveryBlocked") }
            else if let refusal = model.refusal { PlayBusinessRefusalView(refusal: refusal) }
            else { currentContent }
        }
        // PLAY-r11-1: station 背景音乐 (`playKit.backgroundMusic`, MP pages/play/index.js:4175-4192, :1513-1518).
        .task(id: PlayThemeMusicKey(url: model.state?.playKit["backgroundMusic"]["audioUrl"].text, enabled: stationBGMOn)) {
            let music = model.state?.playKit["backgroundMusic"]
            PlayBackgroundMusic.shared.syncStation(rawURL: music?["audioUrl"].text, loop: music?["loop"].bool != false,
                                                   enabled: stationBGMOn, approvedHosts: approvedArtworkHosts)
        }
        .onDisappear { PlayBackgroundMusic.shared.stopStation() }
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
                         style: state.readyForBase ? .secondary : .primary) {
                Task { await model.submit(kind: "random", action: "DRAW") }
            }
            .listRowBackground(Color.clear)
            .disabled(model.pending != nil || model.phase == "unknown" || state.draws.count >= total)
            .accessibilityIdentifier("playx.advanced.random.draw")
        } header: {
            HStack {
                Text("playx.advanced.random.title")
                Spacer()
                Text("playx.advanced.random.count \(state.draws.count) \(total)").monospacedDigit()
            }
        }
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
                if model.phase == "unknown" {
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
                    if state.readyForBase {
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
                if state.config["random"]["enabled"].bool == true {
                    randomCard(state)
                }
                ForEach(PlayKitScreenKind.present(in: state)) { kind in
                    Section {
                        kitRow(.screen(kind), title: state.playKit[kind.rawValue]["title"].text,
                               recorded: PlayKitScreenProjection(kind: kind, segment: state.playKit[kind.rawValue]).complete)
                    }
                }
                if state.playKit["hangman"].object != nil {
                    Section { kitRow(.hangman, title: state.playKit["hangman"]["title"].text, recorded: state.playKit["hangman"]["solved"].bool == true) }
                }
                ForEach(DeductionKitKind.present(in: state.playKit)) { kind in
                    Section { kitRow(.deduction(kind), title: state.playKit[kind.rawValue]["title"].text ?? state.playKit[kind.rawValue]["prompt"].text,
                                     recorded: DeductionVerdict(state.playKit[kind.rawValue]).done(kind)) }
                }
                if state.playKit["album"].object != nil {
                    Section { kitRow(.album, title: state.playKit["album"]["title"].text, recorded: state.playKit["album"]["done"].bool == true) }
                }
                // Existing non-screen kits remain explicitly distinct from this migration.
                ForEach((state.playKit.object ?? [:]).keys.filter { PlayKitScreenKind(rawValue: $0) == nil && !PlayAdvancedKitSheet.ownKeys.contains($0) }.sorted(), id: \.self) { kind in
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
        .task(id: model.state.map { "\($0.sessionID)@\($0.deadlineAt ?? 0)@\($0.status)" }) { await model.settleDeadline() }
        .onDisappear { teamSurfaceVisible = false; model.endTeamSurface(id: teamSurfaceID); model.closeAdvancedPanel() }
        .cySheet(item: $openKit, onDismiss: { kitDirty = false; albumCapture = false; model.closePlayKitSheet() }) { sheet in
            NavigationStack { kitSheet(sheet) }
                .modifier(PlayNativeDeviceSheets(provider: nativeDeviceHost))
                .cyDomainSheet(detents: sheet.halfSheet ? [.half, .full] : [.full])
                .interactiveDismissDisabled(kitDirty)
        }
        .cyModalOverlay(isPresented: showingAlbumRetry) {
            PlayKitAlbumRetryModal(
                onCancel: { showingAlbumRetry = false },
                onConfirm: {
                    showingAlbumRetry = false
                    albumCapture = true
                }
            )
        }
        .cyToast(verbatimMessage: $toastMessage)
        .onChange(of: model.playKitPresentation.playKitOpen) { _, open in if !open { openKit = nil } }
        .onChange(of: scenePhase) { _, phase in
            if phase == .background { model.endTeamSurface(id: teamSurfaceID) }
            else if phase == .active && teamSurfaceVisible { model.beginTeamSurface(id: teamSurfaceID); Task { await model.loadAdvancedLeaderboard(surfaceID: teamSurfaceID) } }
        }
    }
}

extension PlayAdvancedView {
    private func kitRow(_ sheet: PlayAdvancedKitSheet, title: String?, recorded: Bool) -> some View {
        Button {
            // r17-L16: story → full-screen game opens without the slide when Reduce Motion is on.
            var transaction = Transaction()
            transaction.disablesAnimations = StoryGameTransition.duration(reduceMotion: reduceMotion) == 0
            withTransaction(transaction) { openKit = sheet }
            model.openPlayKitSheet()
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
                    if let issue = model.issue { PlayExperienceIssueView(issue: issue) }
                    PlayKitHangmanView(projection: PlayKitHangmanProjection(segment: segment), enabled: model.canInteract,
                        stationQuestion: stationQuestion, stationName: stationName, stationPassText: stationPassText,
                        submit: ugHangmanWrite ?? hangmanWrite, close: { openKit = nil },
                        segment: segment, nodeID: model.state?.nodeID)
                        .padding()
                    }
                    .scrollDismissesKeyboard(.interactively)
                    .nativeGameStageSurface(.page)
                } else { CYEmptyState(systemImage: "rectangle.slash", "playkit.unavailable") }
            }
            .modifier(PlayAdvancedKitSheetChrome(key: sheet.key, close: { openKit = nil }))
        case .deduction(let kind):
            Group {
                if let segment = model.state?.playKit[kind.rawValue], segment.object != nil {
                    ScrollView {
                        if let issue = model.issue { PlayExperienceIssueView(issue: issue) }
                        DeductionKitView(kind: kind, segment: segment, enabled: model.canInteract, submit: deductionWrite(kind), close: { openKit = nil })
                            .padding()
                    }
                } else { CYEmptyState(systemImage: "rectangle.slash", "playkit.unavailable") }
            }
            .modifier(PlayAdvancedKitSheetChrome(key: sheet.key, close: { openKit = nil }))
        case .album:
            Group {
                if let state = model.state, let album = PlayKitAlbumProjection(state: state) {
                    ScrollView {
                        if NativeR2Flags.games {
                            CameraAlbumView(projection: album, approvedHosts: approvedArtworkHosts, complete: albumComplete ?? albumFinish, close: { openKit = nil },
                                            upload: albumUpload, reselect: albumFinish == nil ? nil : { albumUpload = .none; albumSourceChoice = true })
                        } else {
                            PlayKitAlbumView(projection: album, approvedHosts: approvedArtworkHosts, complete: albumComplete ?? albumFinish, close: { openKit = nil })
                        }
                        albumCapturePanel
                        if let issue = model.issue { PlayExperienceIssueView(issue: issue).padding(.horizontal) }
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
            .modifier(PlayAdvancedKitSheetChrome(key: sheet.key, close: { openKit = nil }))
        }
    }

    /// r17 deduction kits through the same advanced review and offline write opt-in as hangman.
    private func deductionWrite(_ kind: DeductionKitKind) -> DeductionKitWrite {
        { action, payload in
            Task {
                await SessionOfflineSyncModel.shared.performWriteOptIn(
                    environmentSession: offlineWriteSession.session,
                    routes: ["/api/play/advanced/action"]
                ) {
                    await model.submit(kind: kind.rawValue, action: action, detail: payload)
                }
            }
        }
    }

    /// SUBMIT_HANGMAN through the advanced review. An unknown result keeps the saved request id.
    private var hangmanWrite: PlayKitHangmanWrite {
        { payload in
            Task {
                await SessionOfflineSyncModel.shared.performWriteOptIn(
                    environmentSession: offlineWriteSession.session,
                    routes: ["/api/play/advanced/action"]
                ) {
                    await model.submit(kind: PlayKitPublishedWrites.hangmanKind, action: PlayKitPublishedWrites.hangmanAction, detail: payload)
                }
            }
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
        Task {
            await device.capture(.photo, usePhotoLibrary: library)
            guard device.output != nil else {
                if device.issue != nil { albumUpload = .reselect }
                return
            }
            await albumUploadAndSubmit()
        }
    }

    private func albumUploadAndSubmit() async {
        guard let device else { return }
        if device.reviewedPhoto() == nil { await device.uploadPhoto() }
        guard case .photo(uploadedURL: let url)? = device.reviewedPhoto() else {
            albumUpload = PlayKitAlbumUploadState.failure(device.issue)
            return
        }
        albumUploadedURL = url; albumUpload = .uploaded
        submitAlbum(url: url)
    }

    @ViewBuilder private var albumCapturePanel: some View {
        if model.phase == "unknown", model.pending?.action == PlayKitPublishedWrites.albumAction {
            VStack(alignment: .leading, spacing: CYSpacing.sm) {
                // The saved request id is kept for the exact retry; it is not shown to the player.
                Text("playkit.pendingBoundary")
                Button("playkit.reconcile") {
                    Task {
                        await SessionOfflineSyncModel.shared.performWriteOptIn(
                            environmentSession: offlineWriteSession.session,
                            routes: ["/api/play/advanced/action"]
                        ) {
                            await model.recover()
                        }
                    }
                }
                    .buttonStyle(.cy(.primary))
                    .accessibilityIdentifier("playkit.album.reconcile")
                Button {
                    showingAlbumRetry = true
                } label: {
                    Text(verbatim: PlayCloseCopy.text("查看/重试审核", "View / retry review", locale))
                }
                .buttonStyle(.cy(.secondary))
                .accessibilityIdentifier("playkit.album.retryReview")
            }
            .padding(.horizontal)
            .accessibilityIdentifier("playkit.album.unknown")
        } else if albumCapture {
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
        Task {
            await model.submit(kind: PlayKitPublishedWrites.albumKind, action: PlayKitPublishedWrites.albumAction,
                               detail: PlayKitPublishedWrites.albumDetail(imageURL: accepted))
        }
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
    private static let halfSheetKinds: Set<PlayKitScreenKind> = [.timeWindow, .blindTaste, .silentOrder, .diyName, .musicCorner, .steps, .dailySign, .slowTask]
    /// The mini-program v5.1 kits open as a half sheet over the pack; the full-screen kits use the whole sheet.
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
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("playkit.close", action: close).accessibilityIdentifier("playkit.close") } }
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
        case .needPass: return "Your self-play pass is no longer valid"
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
