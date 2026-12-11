import AVFoundation
import SwiftUI
import UIKit

/// Native r2 stamp capture (spec §9, the system Camera capture + "Retake / Use Photo" review). The camera is the
/// existing `RoamNativeStampCamera` (4:5 crop, EXIF stripped) in a full-screen cover; the review is a grouped
/// `Form` with the photo, the optional caption (validation in the footer) and the phase. Toolbar: 重拍 (cancel
/// side) and 存入集邮册 (confirm side). Writes are `RoamStampCaptureCoordinator.upload()` then `create()` with the
/// same idempotency key, and the optional citystamp exchange, exactly as `RoamStampCameraView`.
@MainActor struct NativeStampCaptureView: View {
    var coordinator: RoamStampCaptureCoordinator? = nil
    var cameraEnabled = false
    var album: RoamStampAlbumContinuation? = nil
    var exchange: (@MainActor (Int) async throws -> RoamStampExchangeReceipt)? = nil
    var showsCaption = false
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.openURL) private var openURL
    @Environment(\.dismiss) private var dismiss
    @Environment(\.locale) private var locale
    @Environment(\.offlineWriteSession) private var offlineWriteSession
    @State private var cameraDenied = false
    private enum ExchangePhase: Equatable { case idle, working, failed, done(RoamStampExchangeReceipt) }
    @State private var exchangePhase: ExchangePhase = .idle
    @State private var showingCamera = false
    @State private var cameraIssue = false
    @State private var revision = 0
    @State private var captureGeneration = 0
    @State private var work: Task<Void, Never>?
    @State private var localDraft = RoamCityStampDraft()
    @State private var createdStampTarget: RoamCreatedStampTarget?
    private var pageContract: StampCameraPageContract { StampCameraPageContract(hasAlbumReader: album != nil) }

    var body: some View {
        let _ = revision
        Group {
            if cameraDenied {
                ContentUnavailableView {
                    Label("media.stamp.cameraDenied.title", systemImage: "camera")
                } description: {
                    Text("media.stamp.cameraDenied.message")
                } actions: { CYStateActions {
                    Button {
                        if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
                    } label: {
                        // MP stamp-camera wxml:28: the Settings button is 去设置里开启. The location key stays 打开设置.
                        Text(verbatim: ChannelCopy.text("去设置里开启", "Open Settings", locale: locale))
                    }
                    .buttonStyle(.cy(.primary, fullWidth: false))
                    .accessibilityIdentifier("media.stamp.openSettings")
                    Button("action.back") { dismiss() }
                } }
                .accessibilityIdentifier("media.stamp.cameraDenied")
            } else {
                form
            }
        }
        .navigationTitle(Text("media.stamp.title"))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar { toolbar }
        .safeAreaInset(edge: .bottom) { captureButton }
        .sensoryFeedback(.success, trigger: createdStampID, condition: CYHapticTransition.isSet)
        .navigationDestination(item: $createdStampTarget) { target in
            if let album, target.isCurrent(reader: album.reader) {
                RoamCreatedStampView(target: target, album: album)
            } else {
                RouteUnavailableState(identifier: "roam.createdStamp.changed", title: Text("roam.createdStamp.changed"))
            }
        }
        // burn6 (std §7 tier 3): the viewfinder is a full-screen glass cover (drag down closes it like 取消).
        .cyFullScreenGlassCover(isPresented: $showingCamera) {
            if cameraEnabled {
                let ticket = captureGeneration
                RoamNativeStampCamera { result in
                    guard ticket == captureGeneration, scenePhase == .active, cameraEnabled else { return }
                    showingCamera = false
                    switch result {
                    case .success(let image): if let image { coordinator?.captured(image); revision += 1 }
                    case .failure: cameraIssue = true
                    }
                }
                .ignoresSafeArea()
            }
        }
        // P-072: a created stamp is the seal's bounce in the form plus one arrival island (was a particle burst).
        .onChange(of: createdStampID) { _, id in if let id { announceCreatedStamp(id) } }
        .onChange(of: createdStampID) { _, id in if id != nil { MotionR2Checklist.shared.mark(.stamp) } } // motion r2 R10
        .onAppear {
            coordinator?.changed = { revision += 1 }
            // SCAM-2: the MP page opens the viewfinder on arrival.
            if coordinator?.selection == nil, coordinator?.pending == nil { requestCamera() }
        }
        .onDisappear { if !showingCamera { stop() } }
        .onChange(of: scenePhase) { _, phase in if phase == .background { invalidateCapture() } }
        .onChange(of: cameraEnabled) { _, enabled in if !enabled { invalidateCapture() } }
        .cyPlainPlayer()
        .accessibilityIdentifier("nativeR2.stamp.capture")
    }

    private var createdStampID: Int? {
        if case .created(let id)? = coordinator?.phase { return id }
        return nil
    }

    // MARK: Form

    private var form: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: CYDS.Space.section) {
            if !cameraEnabled || cameraIssue {
                LiquidFormSection {
                    if !cameraEnabled { Label("media.stamp.disabled", systemImage: "camera") }
                    if cameraIssue {
                        Label("media.stamp.cameraIssue", systemImage: "exclamationmark.triangle")
                        // MP sc-err: a camera error that cannot open Settings offers 返回上一页.
                        Button("action.back") { dismiss() }
                            .accessibilityIdentifier("media.stamp.cameraIssue.back")
                    }
                }
            }
            if let coordinator {
                // vf 12-11: the P3 stamp-camera route reviews the shot the MP way (photo card, inline save error,
                // 重拍 / 存入集邮册 under the photo). The citystamp route (showsCaption) keeps its form.
                if mpOwnsPhase(coordinator.phase) { mpReview(coordinator) }
                if !mpOwnsPhase(coordinator.phase) {
                LiquidFormSection {
                    if let bytes = coordinator.selection?.jpeg, let image = UIImage(data: bytes) {
                        Image(uiImage: image)
                            .resizable()
                            .scaledToFit()
                            .frame(maxWidth: .infinity, maxHeight: 360)
                            .accessibilityLabel(Text("media.stamp.capturedPreview"))
                    }
                    LabeledContent("nativeR2.freeExplore.capture.status") {
                        if isBusy, !showsCaption {
                            // MP stamp-camera wxml:42: visible 存入中…; aria-label 正在存入集邮册.
                            ProgressView {
                                Text("media.stamp.saving").accessibilityHidden(true)
                            }
                            .accessibilityLabel(Text("media.stamp.saving.accessibility"))
                        } else if isBusy {
                            ProgressView().accessibilityLabel(Text(LocalizedStringKey(phaseKey(coordinator.phase))))
                        } else {
                            Text(LocalizedStringKey(phaseKey(coordinator.phase)))
                        }
                    }
                    if case .created = coordinator.phase {
                        Label("scan.stamp.created", systemImage: "checkmark.seal.fill")
                            .foregroundStyle(CYColor.successText)
                            .nativeR2BounceOnAppear()
                        if NativeR2Flags.motion2 {
                            // Motion r2 R1: the stamp presses onto the album page, the outline draws under it.
                            MotionR2StampPress(imageData: coordinator.selection?.jpeg)
                        }
                    }
                } footer: {
                    if !pageContract.showsCreate {
                        Text("media.stamp.createDormant").accessibilityIdentifier("media.stamp.createDormant")
                    } else {
                        Text("media.stamp.purpose")
                    }
                }
                }
            }
            if showsCaption { captionSection }
            if let coordinator {
                if coordinator.pending != nil, pageContract.showsCreate {
                    LiquidFormSection {
                        Button("media.stamp.create") { create(coordinator) }
                            .disabled(!coordinator.canCreate)
                    }
                }
                LiquidFormSection {
                    CYScreenOfflineWriteBanner(routes: ["/api/roam/stamp/create"], session: offlineWriteSession.session)
                }
                // MP subpackageP3 stamp-camera: 存入集邮册 → 已入册 → album, no exchange; 投一张换一张 is the citystamp route only.
                if showsCaption, case .created(let stampID) = coordinator.phase, let exchange, pageContract.showsExchange {
                    exchangeSection(stampID: stampID, exchange: exchange)
                }
                if case .created = coordinator.phase, let album {
                    LiquidFormSection {
                        Button {
                            guard createdStampTarget == nil else { return }
                            createdStampTarget = RoamCreatedStampTarget(phase: coordinator.phase, origin: coordinator.scope, reader: album.reader)
                        } label: {
                            Label("roam.createdStamp.open", systemImage: "rectangle.stack")
                        }
                        .disabled(createdStampTarget != nil || RoamCreatedStampTarget(phase: coordinator.phase, origin: coordinator.scope, reader: album.reader) == nil)
                        .accessibilityIdentifier("roam.createdStamp.open")
                    }
                }
            }
            }
            .padding(.horizontal, CYDS.Space.pageX)
            .padding(.vertical, CYDS.Space.x4)
        }
        .scrollDismissesKeyboard(.interactively)
        .cyLiquidCanvas()
    }

    private var captionText: String { coordinator?.caption ?? localDraft.caption }

    private var captionSection: some View {
        LiquidFormSection {
            TextField("roam.experience.caption", text: Binding(get: { captionText }, set: { value in
                if let coordinator { coordinator.updateCaption(value) } else { localDraft.caption = value }
            }), axis: .vertical)
            .lineLimit(2...5)
            .submitLabel(.done)
            .disabled(showingCamera || !(coordinator?.canEditCaption ?? true))
            .accessibilityIdentifier("media.stamp.caption")
        } header: {
            Text("roam.experience.caption")
        } footer: {
            HStack {
                if !RoamExperienceMath.validCaption(captionText) {
                    Text("roam.experience.captionLimit").accessibilityIdentifier("media.stamp.caption.limit")
                }
                Spacer(minLength: 8)
                // Measured UTF-16 length from StampCameraPageReady; an over-limit caption shows its real count.
                let units = StampCameraPageReady.captionUnits(captionText)
                let used: String = units.phase == .ready ? units.text : String(captionText.utf16.count)
                Text(verbatim: used + "/30")
                    .monospacedDigit()
                    .accessibilityLabel(Text("a11y.value.ofTotalText \(used) \("30")"))
                    .accessibilityIdentifier("media.stamp.caption.remaining")
            }
        }
        .accessibilityIdentifier("media.stamp.caption.section")
    }

    // MARK: Exchange (投一张换一张)

    @ViewBuilder private func exchangeSection(stampID: Int, exchange: @escaping @MainActor (Int) async throws -> RoamStampExchangeReceipt) -> some View {
        switch exchangePhase {
        case .done(let receipt):
            let slip = RoamStampSlip(receipt)
            if slip.got, NativeR2Flags.motion2 {
                // Motion r2 R6: a stamp received in exchange arrives as a gift box with stickers.
                LiquidFormSection { MotionR2GiftBox(label: "motion2.gift.stamp") }
            }
            if slip.got {
                if let picture = slip.pictureURL, let url = NativeStampAlbumTile.safeURL(picture) {
                    LiquidFormSection {
                        CYAsyncImage(url: url) { phase in
                            if let image = phase.image {
                                image.resizable().scaledToFit()
                            } else if phase.error != nil {
                                Image(systemName: "seal")
                                    .font(.largeTitle)
                                    .foregroundStyle(.secondary)
                            } else {
                                // cloud-1205 page-motion: the stamp image's own shape while it downloads.
                                CYSkeletonPlaceholder(.photo, label: Text("cy.state.loading"))
                                    .frame(height: 120)
                            }
                        }
                        .frame(maxWidth: .infinity, minHeight: 120)
                        .accessibilityLabel(Text("roam.experience.stampImage"))
                    }
                }
                LiquidFormSection {
                    LabeledContent("roamSub.w208.stamp.departure") { Text("roamSub.w208.stamp.defaultPlace") }
                    LabeledContent("roamSub.w208.stamp.serialLabel") { Text(verbatim: slip.serial).monospacedDigit() }
                    LabeledContent("roamSub.w208.stamp.leftBy") { Text("roamSub.w208.stamp.someone") }
                    LabeledContent("roamSub.w208.stamp.leftAt") {
                        if let leftAt = slip.leftAt {
                            Text(verbatim: LocaleDisplay.civil(leftAt, locale: locale)).monospacedDigit()
                        } else {
                            Text(verbatim: "—").accessibilityLabel(Text("growth.unknownValue"))
                        }
                    }
                }
                LiquidFormSection("roamSub.w208.stamp.forYou") {
                    if let caption = slip.caption { Text(verbatim: caption) } else { Text("roamSub.w208.stamp.noCaption") }
                }
            } else {
                LiquidFormSection {
                    ContentUnavailableView {
                        if let reason = slip.reason {
                            Label { Text(verbatim: reason) } icon: { Image(systemName: "envelope") }
                        } else {
                            Label("roamSub.w208.stamp.noTicket", systemImage: "envelope")
                        }
                    } description: {
                        Text("roamSub.w208.stamp.noTicketHint")
                    }
                    .accessibilityIdentifier("roamSub.w208.stamp.noExchange")
                }
            }
            LiquidFormSection {
                // burn6 (std §5): the floating 拍照 capsule is the page's one primary; 完成 is the stroked secondary.
                Button { dismiss() } label: { Text("roamSub.w208.stamp.done") }
                    .buttonStyle(CYDSButtonStyle(kind: .secondary))
                    .accessibilityIdentifier("roamSub.w208.stamp.done")
            }
        case .working:
            LiquidFormSection { ProgressView("roam.stamp.exchange.working") }
        case .idle, .failed:
            LiquidFormSection {
                if exchangePhase == .failed {
                    Label("roam.stamp.exchange.failed", systemImage: "exclamationmark.triangle")
                }
                Button(LocalizedStringKey(exchangePhase == .failed ? "action.retry" : "roam.stamp.exchange.button")) {
                    startExchange(stampID: stampID, exchange: exchange)
                }
                .accessibilityIdentifier("media.stamp.exchange")
            } footer: {
                Text("roam.stamp.exchange.footer")
            }
        }
    }

    // MARK: Toolbar and shutter

    @ToolbarContentBuilder private var toolbar: some ToolbarContent {
        // vf 12-11: on the P3 route 重拍 / 存入集邮册 sit under the photo (mpReviewActions), not in the bar.
        if let coordinator, coordinator.phase == .review, showsCaption {
            ToolbarItem(placement: .cancellationAction) {
                Button("media.stamp.retake") { coordinator.retake(); revision += 1 }
                    .disabled(!coordinator.canCapture)
                    .accessibilityIdentifier("media.stamp.retake")
            }
            ToolbarItem(placement: .confirmationAction) {
                // SCAM-1: upload and create are one 存入集邮册 step (stamp-camera/index/index.js:350-391).
                Button("media.stamp.upload") { save(coordinator) }
                    .disabled(!coordinator.canUpload || (!pageContract.showsCreate && coordinator.pending == nil))
                    .accessibilityIdentifier("media.stamp.upload")
            }
        }
        if isBusy, showsCaption {
            ToolbarItem(placement: .confirmationAction) {
                if showsCaption { ProgressView() }
                else {
                    // MP stamp-camera wxml:42: visible 存入中…; aria-label 正在存入集邮册.
                    ProgressView {
                        Text("media.stamp.saving").accessibilityHidden(true)
                    }
                    .accessibilityLabel(Text("media.stamp.saving.accessibility"))
                }
            }
        }
    }

    @ViewBuilder private var captureButton: some View {
        if cameraEnabled, !cameraDenied, coordinator?.canCapture == true, coordinator?.phase != .review {
            Button { requestCamera() } label: {
                Label("media.stamp.capture", systemImage: "camera.fill").frame(maxWidth: .infinity)
            }
            .buttonStyle(.cy(.primary))
            .padding()
            // G11 §6.3: the page primary floats; no bar or background behind it.
            .accessibilityIdentifier("media.stamp.capture")
        }
    }

    // MARK: MP review (vf 12-11, subpackageP3/pages/stamp-camera/index)

    /// The phases the MP review card owns on the P3 route: the shot is on screen, being saved, or failed to save.
    private func mpOwnsPhase(_ phase: RoamStampCaptureCoordinator.Phase) -> Bool {
        guard !showsCaption, coordinator?.selection != nil else { return false }
        return phase == .review || phase == .uploading || phase == .creating || phase == .failed
    }

    /// MP .sc-card (radius 42rpx, black, 352 pt tall at the 390 pt prototype width) holding the shot aspect-fill;
    /// .sc-save-error lays cy-inline-error + 重试 inside the card's bottom edge (padding 16rpx); .sc-review-actions
    /// puts 重拍 and 存入集邮册 under it.
    @ViewBuilder private func mpReview(_ coordinator: RoamStampCaptureCoordinator) -> some View {
        if let bytes = coordinator.selection?.jpeg, let image = UIImage(data: bytes) {
            let card = RoundedRectangle(cornerRadius: StampCameraMP.cardRadius, style: .continuous)
            VStack(spacing: CYDS.Space.x4) {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
                    .frame(maxWidth: .infinity)
                    .frame(height: StampCameraMP.cardHeight)
                    .background(CYDS.Tone.bg)
                    .clipShape(card)
                    .accessibilityLabel(Text("media.stamp.capturedPreview"))
                    .overlay {
                        if coordinator.phase == .failed {
                            VStack(spacing: 0) {
                                Spacer(minLength: 0)
                                mpSaveError(coordinator)
                            }
                            .padding(StampCameraMP.rpx(16))
                        }
                    }
                mpReviewActions(coordinator)
            }
        }
    }

    /// MP cy-inline-error (title = the failed step's copy, action 重试 → onSave). A create failure keeps its pending
    /// command, so 重试 replays create with the same key; a failed upload has nothing to replay and offers 重拍 below.
    private func mpSaveError(_ coordinator: RoamStampCaptureCoordinator) -> some View {
        var retry: (() -> Void)? = nil
        if coordinator.canCreate { retry = { create(coordinator) } }
        return CYInlineError(text: Text(LocalizedStringKey(phaseKey(coordinator.phase))),
                             retryTitle: "action.retry",
                             retryIdentifier: "media.stamp.saveError.retry",
                             onRetry: retry)
            .padding(StampCameraMP.rpx(16))
            .background(CYDS.Tone.card, in: RoundedRectangle(cornerRadius: StampCameraMP.rpx(24), style: .continuous))
            .accessibilityIdentifier("media.stamp.saveError")
    }

    /// MP .sc-review-actions: centred, gap 16rpx. 存入集邮册 reads 存入中… while saving (aria 正在存入集邮册); both dim to 60%.
    private func mpReviewActions(_ coordinator: RoamStampCaptureCoordinator) -> some View {
        let saving = isBusy
        return HStack(spacing: StampCameraMP.rpx(16)) {
            Button { coordinator.retake(); revision += 1 } label: {
                Text("media.stamp.retake").modifier(StampCameraMP.PhysicalAction(primary: false, busy: saving))
            }
            .buttonStyle(.plain)
            .disabled(saving || !coordinator.canCapture)
            .accessibilityIdentifier("media.stamp.retake")
            Button { save(coordinator) } label: {
                Text(LocalizedStringKey(saving ? "media.stamp.saving" : "media.stamp.upload"))
                    .modifier(StampCameraMP.PhysicalAction(primary: true, busy: saving))
            }
            .buttonStyle(.plain)
            .disabled(saving || !coordinator.canUpload || (!pageContract.showsCreate && coordinator.pending == nil))
            .accessibilityLabel(Text(LocalizedStringKey(saving ? "media.stamp.saving.accessibility" : "media.stamp.upload")))
            .accessibilityIdentifier("media.stamp.upload")
        }
        .frame(maxWidth: .infinity)
        .sensoryFeedback(.impact(weight: .light), trigger: saving)
    }

    // MARK: Actions (unchanged from RoamStampCameraView)

    private var isBusy: Bool { coordinator?.phase == .uploading || coordinator?.phase == .creating }

    private func save(_ coordinator: RoamStampCaptureCoordinator) {
        run {
            await coordinator.upload()
            guard pageContract.showsCreate, coordinator.pending != nil, coordinator.canCreate else { return }
            await SessionOfflineSyncModel.shared.performWriteOptIn(
                environmentSession: offlineWriteSession.session,
                routes: ["/api/roam/stamp/create"]
            ) {
                await coordinator.create()
            }
            if showsCaption, pageContract.showsExchange, case .created(let stampID) = coordinator.phase, let exchange {
                startExchange(stampID: stampID, exchange: exchange)
            }
        }
    }

    private func create(_ coordinator: RoamStampCaptureCoordinator) {
        run {
            await SessionOfflineSyncModel.shared.performWriteOptIn(
                environmentSession: offlineWriteSession.session,
                routes: ["/api/roam/stamp/create"]
            ) {
                await coordinator.create()
            }
        }
    }

    private func invalidateCapture() {
        captureGeneration += 1; showingCamera = false
        work?.cancel(); work = nil; coordinator?.cancel()
    }

    /// iOS asks for camera access itself; `CYPermissionSystemPrompt.precede` keeps the existing one-time primer rule.
    private func requestCamera() {
        guard cameraEnabled, coordinator?.canCapture == true, !showingCamera else { return }
        captureGeneration += 1
        let ticket = captureGeneration
        cameraIssue = false
        work = Task { @MainActor in
            guard let reason = Bundle.main.object(forInfoDictionaryKey: "NSCameraUsageDescription") as? String, !reason.isEmpty,
                  UIImagePickerController.isSourceTypeAvailable(.camera) else { cameraIssue = true; return }
            let status = AVCaptureDevice.authorizationStatus(for: .video)
            if status == .denied || status == .restricted { cameraDenied = true; cameraIssue = false; return }
            cameraDenied = false
            let granted: Bool
            if status == .notDetermined {
                guard await CYPermissionSystemPrompt.precede(.camera) else { cameraIssue = false; return }
                granted = await AVCaptureDevice.requestAccess(for: .video)
            } else {
                granted = status == .authorized
            }
            guard !Task.isCancelled, ticket == captureGeneration, scenePhase == .active, cameraEnabled else { return }
            showingCamera = granted
            cameraIssue = !granted
        }
    }

    private func announceCreatedStamp(_ stampID: Int) {
        guard IslandCenter.isEnabled else {
            // Without the island, VoiceOver still hears the result the form now shows.
            AccessibilityNotification.Announcement(appLocalized("scan.stamp.created", locale: locale)).post()
            return
        }
        var actions: [IslandAction] = []
        if let album, let coordinator,
           RoamCreatedStampTarget(phase: coordinator.phase, origin: coordinator.scope, reader: album.reader) != nil {
            actions.append(IslandAction(title: .key("roam.createdStamp.open"), systemImage: "rectangle.stack", prominent: true) {
                guard createdStampTarget == nil, let current = self.coordinator else { return }
                createdStampTarget = RoamCreatedStampTarget(phase: current.phase, origin: current.scope, reader: album.reader)
            })
        }
        IslandCenter.shared.show(IslandItem(kind: .arrival, title: .key("scan.stamp.created"),
                                            systemImage: "checkmark.seal.fill", actions: actions,
                                            lifetime: .seconds(5), dedupeKey: "stamp.created." + String(stampID)))
    }

    private func stop() {
        captureGeneration += 1; work?.cancel(); work = nil
        coordinator?.cancel(); coordinator?.changed = nil; localDraft = RoamCityStampDraft()
    }

    /// `api/roam/stamp/exchange {givenStampId}`; a retry reuses the created stamp (MP citystamp/index.js:270).
    private func startExchange(stampID: Int, exchange: @escaping @MainActor (Int) async throws -> RoamStampExchangeReceipt) {
        guard exchangePhase != .working else { return }
        exchangePhase = .working
        Task {
            do { exchangePhase = .done(try await exchange(stampID)) }
            catch is CancellationError { exchangePhase = .idle }
            catch { exchangePhase = .failed }
        }
    }

    private func run(_ action: @escaping @MainActor () async -> Void) {
        work?.cancel()
        work = Task { await action(); revision += 1 }
    }

    private func phaseKey(_ phase: RoamStampCaptureCoordinator.Phase) -> String {
        let suffix: String
        switch phase {
        case .ready: suffix = "ready"
        case .review: suffix = "review"
        case .uploading: suffix = "uploading"
        case .awaitingCreate: suffix = "awaitingCreate"
        case .creating: suffix = "creating"
        case .unknown: suffix = "unknown"
        case .created: suffix = "created"
        case .unavailable: suffix = "unavailable"
        case .failed:
            // G1-collect: the P3 stamp-camera route (no caption) uses its own MP copy (stamp-camera index.js:375, 407).
            switch coordinator?.failedStep {
            case .upload?: suffix = showsCaption ? "failed.upload" : "p3.failed.upload"
            case .create?: suffix = showsCaption ? "failed.create" : "p3.failed.create"
            case nil: suffix = "failed"
            }
        }
        return "media.stamp.phase." + suffix
    }
}

/// Liquid Dark stand-in for a `Form` `Section`: optional 13 pt text2 header, one `CYGroupedCard`, optional meta footer (std-refs §6).
private struct LiquidFormSection<Header: View, Content: View, Footer: View>: View {
    private let header: Header
    private let content: Content
    private let footer: Footer
    init(@ViewBuilder content: () -> Content, @ViewBuilder header: () -> Header, @ViewBuilder footer: () -> Footer) {
        self.header = header(); self.content = content(); self.footer = footer()
    }
    var body: some View {
        VStack(alignment: .leading, spacing: CYDS.Space.x3) {
            header.cyText(.label).foregroundStyle(CYDS.Tone.text2)
            CYGroupedCard {
                VStack(alignment: .leading, spacing: CYDS.Space.x3) { content }
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            footer.cyText(.meta).foregroundStyle(CYDS.Tone.text2)
        }
    }
}

extension LiquidFormSection where Header == EmptyView, Footer == EmptyView {
    init(@ViewBuilder content: () -> Content) { self.init(content: content, header: { EmptyView() }, footer: { EmptyView() }) }
}

extension LiquidFormSection where Header == Text, Footer == EmptyView {
    init(_ titleKey: LocalizedStringKey, @ViewBuilder content: () -> Content) {
        self.init(content: content, header: { Text(titleKey) }, footer: { EmptyView() })
    }
    @_disfavoredOverload
    init<S: StringProtocol>(_ title: S, @ViewBuilder content: () -> Content) {
        self.init(content: content, header: { Text(title) }, footer: { EmptyView() })
    }
}

extension LiquidFormSection where Header == EmptyView {
    init(@ViewBuilder content: () -> Content, @ViewBuilder footer: () -> Footer) {
        self.init(content: content, header: { EmptyView() }, footer: footer)
    }
}

extension LiquidFormSection where Footer == EmptyView {
    init(@ViewBuilder content: () -> Content, @ViewBuilder header: () -> Header) {
        self.init(content: content, header: header, footer: { EmptyView() })
    }
}

/// vf 12-11: MP subpackageP3/pages/stamp-camera/index (index.wxss + layout.js) literals at the 390 pt prototype width.
enum StampCameraMP {
    /// rpx → pt: value × 390 / 750 (the MP 1px = 1.923rpx prototype scale).
    static func rpx(_ value: CGFloat) -> CGFloat { value * 390 / 750 }
    /// .sc-card border-radius 42rpx (prototype .cam 22px).
    static let cardRadius: CGFloat = 22
    /// layout.js PROTO_CARD_H.
    static let cardHeight: CGFloat = 352

    /// MP .sc-physical-action: min-width 124rpx, padding 16rpx 18rpx, pill, 12px / 800; glass fill with a 2rpx
    /// --cy-color-border-strong edge; the primary is the inverse white. `.on` (saving) is 60% opacity.
    struct PhysicalAction: ViewModifier {
        let primary: Bool
        let busy: Bool
        func body(content: Content) -> some View {
            content
                .cyText(.caption, weight: .heavy)
                .foregroundStyle(primary ? CYDS.Tone.onAccent : CYDS.Tone.text)
                .padding(.vertical, StampCameraMP.rpx(16))
                .padding(.horizontal, StampCameraMP.rpx(18))
                .frame(minWidth: StampCameraMP.rpx(124))
                .background(primary ? CYDS.Tone.accent : CYDS.Tone.card.opacity(0.82), in: Capsule())
                .overlay { if !primary { Capsule().strokeBorder(Color.white.opacity(0.16), lineWidth: StampCameraMP.rpx(2)) } }
                .opacity(busy ? 0.6 : 1)
                .frame(minHeight: CYDS.Size.touch)
                .contentShape(Rectangle())
        }
    }
}
