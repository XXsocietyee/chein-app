import SwiftUI
import CoreMotion
import UIKit
import VisionKit

// Native r2 games-b, Template 4: Camera.
// Apple reference: Camera (system `UIImagePickerController` through the existing
// `PlayDeviceCaptureCoordinator`), Photos (system `PHPickerViewController` through the same
// coordinator), Code Scanner (VisionKit `DataScannerViewController` via `NativeQRScanner`).
// Upload, server judging and the purpose / upload-review dialogs are unchanged.

@MainActor private enum CameraKitSettings {
    static var url: URL? { URL(string: UIApplication.openSettingsURLString) }
}

// MARK: - Photo capture (photocheck, objectcard capture)

/// Same flow and coordinator calls as `PlayKitPhotoInput`: purpose dialog -> system camera
/// (or system photo picker) -> preview -> upload-review dialog -> upload -> use.
@MainActor struct CameraPhotoInput: View {
    @Bindable var model: PlayDeviceCaptureCoordinator
    let identity: String
    let enabled: Bool
    var frame: PlayKitPhotoFrame? = nil
    var submitFailed: Bool = false
    var judging: Bool = false
    let onDirty: () -> Void
    let onURL: (String) -> Void
    @State private var capturedIdentity: String?
    @State private var cameraPurpose = false
    @State private var uploadReview = false
    @State private var mounted = false
    @Environment(\.openURL) private var openURL

    private var capturedBytes: Data? {
        guard capturedIdentity == identity, let output = model.output, case .photo(let bytes, _) = output else { return nil }
        return bytes
    }
    private var uploadedURL: String? {
        guard capturedBytes != nil, let evidence = model.reviewedPhoto(), case .photo(let url) = evidence else { return nil }
        return url
    }
    private var step: Int { uploadedURL != nil ? 3 : (capturedBytes != nil ? 2 : 1) }
    private var denied: Bool { model.issue == .disabled }

    var body: some View {
        // One row carries the dialogs and lifecycle: modifiers on a multi-row Section or Group
        // would be applied to every row inside the List (repeated `model.cancel()` on appear).
        Section {
            VStack(alignment: .leading, spacing: 12) {
                if denied {
                        ContentUnavailableView {
                            // MP `utils/media-denied.js`: 打开相机和相册 / 去设置 (the iOS path stays in the hint).
                            Label("playkit.media.denied.title", systemImage: "camera.slash")
                        } description: {
                            Text("nativeR2.gamesB.camera.denied.hint")
                        } actions: { CYStateActions {
                            if let url = CameraKitSettings.url {
                                Button("playkit.media.goSettings") { openURL(url) }
                                    .buttonStyle(.borderedProminent)
                                    .accessibilityIdentifier("playkit.photo.openSettings")
                            }
                            if model.supportsLibraryPhotos {
                                Button("playkitCamera.choosePhoto") { pickFromLibrary() }
                                    .buttonStyle(.bordered)
                                    .disabled(!enabled || model.busy)
                            }
                        } }
                }
                if let bytes = capturedBytes {
                    if let image = UIImage(data: bytes) {
                        Image(uiImage: image)
                            .resizable()
                            .scaledToFit()
                            .clipShape(.rect(cornerRadius: CYRadius.card))
                            .accessibilityLabel(Text("playkit.photo.preview"))
                    }
                    if bytes.count > 10 * 1024 * 1024 { Label("playkit.photo.tooLarge", systemImage: "exclamationmark.triangle") }
                } else if !denied {
                    // i18n r1: stacks "Take a photo" / "Choose a photo" when they don't fit side by side.
                    CYAdaptiveButtonRow(spacing: 12) {
                        Button {
                            cameraPurpose = true
                        } label: {
                            Label("playkit.photo.capture", systemImage: "camera").frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.borderedProminent)
                        .disabled(!enabled || model.busy || !model.supports(.photo))
                        .accessibilityIdentifier("playkit.photo.capture")
                        if model.supportsLibraryPhotos {
                            Button {
                                pickFromLibrary()
                            } label: {
                                Label("playkitCamera.choosePhoto", systemImage: "photo.on.rectangle").frame(maxWidth: .infinity)
                            }
                            .buttonStyle(.bordered)
                            .disabled(!enabled || model.busy)
                            .accessibilityIdentifier("playkit.photo.library")
                        }
                    }
                    .controlSize(.large)
                    if !model.supports(.photo) { Label("playkit.camera.gated", systemImage: "camera") }
                }
                if model.busy { ProgressView("playkit.photo.working") }
                if judging { ProgressView("playkit.photo.judging") }
                if let bytes = capturedBytes {
                    if let url = uploadedURL {
                        Label("playkit.photo.uploaded", systemImage: "checkmark.circle")
                        Button {
                            if mounted && capturedIdentity == identity && enabled { onURL(url) }
                        } label: {
                            Label(LocalizedStringKey(submitFailed ? "playkit.photo.resubmit" : "playkit.photo.use"),
                                  systemImage: submitFailed ? "arrow.clockwise" : "checkmark")
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.borderedProminent)
                        .controlSize(.large)
                        .disabled(!enabled || judging)
                        .accessibilityIdentifier("playkit.photo.use")
                    } else {
                        Button {
                            uploadReview = true
                        } label: {
                            Label("nativeR2.gamesB.camera.uploadSubmit", systemImage: "icloud.and.arrow.up").frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.borderedProminent)
                        .controlSize(.large)
                        .disabled(!enabled || !model.canUpload || bytes.isEmpty || bytes.count > 10 * 1024 * 1024)
                        .accessibilityIdentifier("playkit.photo.upload")
                    }
                    Button {
                        cameraPurpose = true
                    } label: {
                        Label("nativeR2.gamesB.camera.retake", systemImage: "arrow.counterclockwise")
                    }
                    .buttonStyle(.bordered)
                    .disabled(!enabled || model.busy || judging || !model.supports(.photo))
                    .accessibilityIdentifier("playkit.photo.retake")
                }
                if let issue = model.issue, !denied { PlayExperienceIssueView(issue: issue) }
            }
            .confirmationDialog("playkit.camera.purpose", isPresented: $cameraPurpose, titleVisibility: .visible) {
                Button("playkit.photo.capture") { takePhoto() }
                Button("playkit.cancel", role: .cancel) {}
            } message: { Text("playkit.camera.photoPurpose") }
            .confirmationDialog("playkit.photo.uploadReview", isPresented: $uploadReview, titleVisibility: .visible) {
                Button("playkit.photo.upload") {
                    guard capturedIdentity == identity, enabled else { return }
                    let expected = identity
                    Task { await model.uploadPhoto(); if !mounted || identity != expected { model.cancel() } }
                }
                Button("playkit.cancel", role: .cancel) {}
            } message: { Text("playkit.photo.uploadBoundary") }
            .sensoryFeedback(.success, trigger: uploadedURL != nil, condition: CYHapticTransition.isOn)
            .onAppear { mounted = true; model.cancel() }
            .onChange(of: identity) { _, _ in capturedIdentity = nil; cameraPurpose = false; uploadReview = false; model.cancel() }
            .onDisappear { mounted = false; capturedIdentity = nil; model.cancel() }
        } footer: {
                VStack(alignment: .leading, spacing: 4) {
                    Text("nativeR2.gamesB.camera.step \(step) \(3)")
                    if capturedBytes != nil, !model.canUpload, model.uploadedPhoto == nil, !model.busy {
                        Text("playkit.photo.uploadGate")
                    }
                    if capturedBytes != nil, model.uploadedPhoto == nil, model.issue != nil, !denied {
                        Label("playkit.photo.uploadFailedRetake", systemImage: "exclamationmark.triangle")
                    }
                    if uploadedURL != nil, submitFailed {
                        Label("playkit.photo.submitFailedKept", systemImage: "arrow.clockwise.circle")
                    }
                    if model.busy, capturedBytes != nil { Text("nativeR2.gamesB.camera.uploading") }
                }
        }
    }
    private func takePhoto() {
        let expected = identity
        capturedIdentity = expected
        Task {
            await model.capture(.photo, cameraFrame: frame)
            if !mounted || identity != expected { model.cancel() }
            else if let output = model.output, case .photo = output { onDirty() }
        }
    }
    private func pickFromLibrary() {
        let expected = identity
        capturedIdentity = expected
        Task {
            await model.capture(.photo, usePhotoLibrary: true)
            if !mounted || identity != expected { model.cancel() }
            else if let output = model.output, case .photo = output { onDirty() }
        }
    }
}

// MARK: - Scan

/// Live VisionKit scanning when the device supports it; otherwise the existing still photo
/// plus Vision barcode path in `PlayDeviceCaptureCoordinator.capture(.scan)`.
/// Either way the code goes to the same `SUBMIT_SCAN` review.
@MainActor struct CameraScanInput: View {
    @Bindable var model: PlayDeviceCaptureCoordinator
    let identity: String
    let enabled: Bool
    let onDirty: () -> Void
    let onCode: (String) -> Void
    @State private var purpose = false
    @State private var scanning = false
    @State private var liveCode: (identity: String, code: String)?
    @State private var capturedIdentity: String?
    @State private var mounted = false
    @Environment(\.openURL) private var openURL

    private var liveScannerAvailable: Bool {
        #if targetEnvironment(simulator)
        return false
        #else
        return DataScannerViewController.isSupported && DataScannerViewController.isAvailable
        #endif
    }
    private var code: String? {
        if let live = liveCode, live.identity == identity { return live.code }
        if capturedIdentity == identity, let output = model.output, case .scan(let code) = output { return code }
        return nil
    }
    private var scanButton: some View {
        Button {
            if liveScannerAvailable { scanning = true } else { purpose = true }
        } label: {
            Label("nativeR2.gamesB.scan.start", systemImage: "qrcode.viewfinder").frame(maxWidth: .infinity)
        }
        .controlSize(.large)
        .disabled(!enabled || model.busy || (!liveScannerAvailable && !model.supports(.scan)))
        .accessibilityIdentifier("playkit.scan.capture")
    }
    var body: some View {
        // One row carries the cover, dialog and lifecycle (see `CameraPhotoInput`).
        Section {
            VStack(alignment: .leading, spacing: 12) {
                if code == nil {
                    scanButton.buttonStyle(.borderedProminent)
                } else {
                    scanButton.buttonStyle(.bordered)
                }
                if !liveScannerAvailable, !model.supports(.scan) { Label("playkit.camera.gated", systemImage: "camera") }
                if model.busy { ProgressView("playkit.scan.working") }
                if let code {
                    Label("playkit.scan.captured", systemImage: "qrcode")
                    Button {
                        if mounted && enabled { onCode(code) }
                    } label: {
                        Text("playkit.review").frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.large)
                    .disabled(!enabled)
                    .accessibilityIdentifier("playkit.scan.submit")
                }
                if let issue = model.issue {
                    PlayExperienceIssueView(issue: issue)
                    if issue == .disabled, let url = CameraKitSettings.url {
                        Button("playkit.media.openSettings") { openURL(url) }
                            .buttonStyle(.bordered)
                            .accessibilityIdentifier("playkit.scan.openSettings")
                    }
                }
            }
            .sensoryFeedback(.success, trigger: code, condition: CYHapticTransition.isSet)
            .cyFullScreenCover(isPresented: $scanning) {
                NativeQRScanner { scanned in
                    guard mounted, enabled else { return }
                    liveCode = (identity, scanned)
                    onDirty()
                }
            }
            .confirmationDialog("playkit.camera.purpose", isPresented: $purpose, titleVisibility: .visible) {
                Button("playkit.scan.capture") {
                    let expected = identity
                    capturedIdentity = expected
                    Task {
                        await model.capture(.scan)
                        if !mounted || identity != expected { model.cancel() }
                        else if let output = model.output, case .scan = output { onDirty() }
                    }
                }
                Button("playkit.cancel", role: .cancel) {}
            } message: { Text("playkit.camera.scanPurpose") }
            .onAppear { mounted = true; model.cancel() }
            .onChange(of: identity) { _, _ in capturedIdentity = nil; liveCode = nil; purpose = false; scanning = false; model.cancel() }
            .onDisappear { mounted = false; capturedIdentity = nil; liveCode = nil; model.cancel() }
        }
    }
}

// MARK: - Album

/// Native replacement for `PlayKitAlbumView` (same inputs). Photos one-up pager instead of the 3D ring.
@MainActor struct CameraAlbumView: View {
    let projection: PlayKitAlbumProjection
    var approvedHosts: Set<String> = []
    var complete: (() -> Void)? = nil
    var close: () -> Void
    /// MP `uploaded` / `uploadFailure`: drives the status line, the CTA label and 重新选择照片.
    var upload: PlayKitAlbumUploadState = .none
    var reselect: (() -> Void)? = nil
    @State private var current = 0
    @State private var pageWidth: CGFloat = 0
    @State private var openedAt = Date()
    var body: some View {
        VStack(spacing: 16) {
            Group {
                if projection.title.isEmpty { Text("playkit.album.title") } else { Text(verbatim: projection.title) }
            }
            .font(.headline)
            .accessibilityAddTraits(.isHeader)
            .accessibilityIdentifier("playkit.album.title")
            if projection.photos.isEmpty {
                // MP: an R5 album before completion is the bare glass — no photo, no count.
                RoundedRectangle(cornerRadius: CYRadius.card, style: .continuous)
                    .fill(.quaternary)
                    .frame(minHeight: 320)
                    .accessibilityHidden(true)
            } else {
                TabView(selection: $current) {
                    ForEach(Array(projection.photos.enumerated()), id: \.element.id) { index, photo in
                        PlayKitArtwork(source: photo.url, approvedHosts: approvedHosts)
                            .accessibilityLabel(photo.line.isEmpty ? Text("playkit.image") : Text(verbatim: photo.line))
                            .tag(index)
                    }
                }
                .tabViewStyle(.page(indexDisplayMode: .automatic))
                .indexViewStyle(.page(backgroundDisplayMode: .always))
                .frame(minHeight: 320)
                // MP album-glass: tap the left 30% / right 70% for the previous / next photo; the ring wraps.
                .background(GeometryReader { geometry in
                    Color.clear
                        .onAppear { pageWidth = geometry.size.width }
                        .onChange(of: geometry.size.width) { _, width in pageWidth = width }
                })
                .simultaneousGesture(SpatialTapGesture().onEnded { value in sideTap(value.location.x) })
                .accessibilityLabel(Text("playkit.album.carousel"))
                .accessibilityIdentifier("playkit.album.ring")
                // MP `album`: page count right under the photos, then the photo's line (only when it has one).
                let index = min(current, projection.photos.count - 1)
                Text(verbatim: "\(index + 1) / \(projection.photos.count)")
                    .font(.footnote).monospacedDigit().foregroundStyle(.secondary)
                    .accessibilityLabel(Text("playkit.album.page \(index + 1) \(projection.photos.count)"))
                    .accessibilityIdentifier("playkit.album.count")
                if !projection.photos[index].line.isEmpty {
                    Text(verbatim: projection.photos[index].line)
                        .font(.body)
                        .multilineTextAlignment(.center)
                        .accessibilityIdentifier("playkit.album.line")
                }
            }
            if projection.completionEnabled && projection.done {
                Label("playkit.album.locked", systemImage: "lock")
                    .font(.footnote).foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .accessibilityIdentifier("playkit.album.locked")
            }
            if projection.completionEnabled && !projection.done {
                if let line = upload.lineKey {
                    Text(LocalizedStringKey(line))
                        .font(.footnote).foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                        .accessibilityIdentifier("playkit.album.status")
                }
                if let complete {
                    Button(action: complete) {
                        Label(LocalizedStringKey(upload.ctaKey), systemImage: "camera").frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.large)
                    .accessibilityIdentifier("playkit.album.complete")
                }
                if upload.offersReselect, let reselect {
                    Button("playkit.album.cta.reselect", action: reselect)
                        .accessibilityIdentifier("playkit.album.reselect")
                }
            }
            Button("playkit.album.close", action: close)
                .buttonStyle(.bordered)
                .controlSize(.large)
                .accessibilityIdentifier("playkit.album.close")
        }
        .padding()
        .frame(maxWidth: .infinity)
        .accessibilityIdentifier("playkit.album.view")
        .cyDomainScreen(.game)
        .onAppear { openedAt = Date(); current = 0 }
        // MP: when the album finishes while open (> 0.5 s), it closes itself 1.2 s later to reveal 继续故事.
        .onChange(of: projection.done) { old, next in
            guard !old, next, Date().timeIntervalSince(openedAt) > 0.5 else { return }
            Task { @MainActor in
                try? await Task.sleep(for: .milliseconds(1200))
                close()
            }
        }
    }

    private func sideTap(_ x: CGFloat) {
        let count = projection.photos.count
        guard count > 1, pageWidth > 0 else { return }
        if x < pageWidth * 0.3 { current = (current - 1 + count) % count }
        else if x > pageWidth * 0.7 { current = (current + 1) % count }
    }
}

// MARK: - Object card

/// Native replacement for `PlayObjectCardRevealView` (same inputs, same bounded image loader).
/// No foil, no tilt; the reveal is a plain fade plus success haptic.
@MainActor struct CameraObjectCardRevealView: View {
    let receipt: PlayObjectCardReceipt
    let approvedHosts: Set<String>
    let isCurrent: () -> Bool
    @State private var frame = 0
    @State private var scope = UUID()
    @State private var appeared = false
    /// MP spin-card turntable: the frame where the current drag started.
    @State private var dragStartFrame: Int?
    /// MP spin-card single frame: the card follows the phone's tilt, ±11°.
    @State private var tilt = CardTiltReader()
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private var card: ObjectCard { receipt.card }
    private var media: (any ObjectCardImageLoading)? {
        let origins = Set(approvedHosts.compactMap { host -> String? in
            let origin = "https://" + host
            return ObjectCardMediaPolicy.origin(origin) == origin ? origin : nil
        })
        return origins.isEmpty ? nil : ObjectCardBoundedImageLoader(policy: .init(approvedOrigins: origins))
    }
    var body: some View {
        Section {
            if isCurrent() {
                GroupBox {
                    VStack(alignment: .leading, spacing: 12) {
                        ObjectCardArtwork(url: card.frame(at: frame).isEmpty ? card.thumbnail : card.frame(at: frame), label: card.title,
                                          media: media, expectedScope: scope, currentScope: { isCurrent() ? scope : UUID() },
                                          brokenTitle: card.title)
                            .frame(maxWidth: .infinity, minHeight: 240)
                            .rotation3DEffect(.degrees(tilt.pitch), axis: (x: 1, y: 0, z: 0))
                            .rotation3DEffect(.degrees(tilt.roll), axis: (x: 0, y: 1, z: 0))
                            .onAppear { if !card.hasRotationFrames && !reduceMotion { tilt.start() } }
                            .onDisappear { tilt.stop() }
                            // MP `cy-spin-card`: drag sideways to turn the card, one frame per 30 pt.
                            .gesture(DragGesture(minimumDistance: 8).onChanged { value in
                                guard isCurrent(), card.hasRotationFrames else { return }
                                let start = dragStartFrame ?? frame
                                if dragStartFrame == nil { dragStartFrame = start }
                                let count = card.frames.count
                                let step = Int((value.translation.width / 30).rounded(.towardZero))
                                frame = ((start + step) % count + count) % count
                            }.onEnded { _ in dragStartFrame = nil })
                            .accessibilityLabel(Text("playCard.spinLabel \(card.title)"))
                            .accessibilityAdjustableAction { direction in
                                guard isCurrent(), card.hasRotationFrames else { return }
                                switch direction { case .increment: move(1); case .decrement: move(-1); @unknown default: break }
                            }
                        // MP `sc__cap`: the caption sits under the card title on the card.
                        if !card.caption.isEmpty {
                            Text(verbatim: card.caption).font(.footnote).foregroundStyle(.secondary)
                                .accessibilityIdentifier("playCard.caption")
                        }
                        if card.hasRotationFrames {
                            Text("playCard.dragHint").font(.footnote).foregroundStyle(.secondary)
                                .frame(maxWidth: .infinity)
                                .accessibilityIdentifier("playCard.dragHint")
                            HStack {
                                Button("objects.previous", systemImage: "chevron.backward") { move(-1) }
                                    .labelStyle(.iconOnly)
                                    .accessibilityIdentifier("playCard.previous")
                                Spacer()
                                Text(verbatim: "\(frame + 1) / \(card.frames.count)").monospacedDigit().foregroundStyle(.secondary)
                                Spacer()
                                Button("objects.next", systemImage: "chevron.forward") { move(1) }
                                    .labelStyle(.iconOnly)
                                    .accessibilityIdentifier("playCard.next")
                            }
                            .buttonStyle(.bordered)
                        }
                        // MP `oc__form`: 名称 · 分类 (when sent) → 物品信息 · 地点 → 已收进藏品册 (· 3D 生成中…); no caption,
                        // no card style.
                        LabeledContent("objects.name") { Text(verbatim: card.title).font(.headline) }
                            .accessibilityIdentifier("playCard.title")
                        if !card.category.isEmpty { LabeledContent("objects.category", value: card.category) }
                        if !card.place.isEmpty {
                            Text("playCard.itemInfo").font(.footnote).foregroundStyle(.secondary)
                                .accessibilityAddTraits(.isHeader)
                            LabeledContent("objects.place", value: card.place)
                        }
                        if card.generationStatus == "FAILED" { Text("playCard.framesUnavailable").foregroundStyle(.secondary) }
                    }
                } label: {
                    Label("playCard.received", systemImage: "rectangle.portrait.on.rectangle.portrait")
                        .accessibilityIdentifier("playCard.received")
                }
                .opacity(appeared ? 1 : 0)
            } else {
                Text("objects.sessionChanged")
            }
        } footer: {
            Text(card.generating ? LocalizedStringKey("playCard.savedGenerating") : LocalizedStringKey("playCard.saved"))
        }
        .privacySensitive()
        .accessibilityIdentifier("playCard.reveal")
        .sensoryFeedback(.success, trigger: appeared, condition: CYHapticTransition.isOn)
        .onAppear { withAnimation(.easeOut) { appeared = true } }
        .onDisappear { scope = UUID(); frame = 0 }
    }
    private func move(_ delta: Int) {
        guard isCurrent(), card.hasRotationFrames else { return }
        frame = ((frame + delta) % card.frames.count + card.frames.count) % card.frames.count
    }
}

/// MP `cy-spin-card` tilt: device attitude relative to where the card was first seen, clamped to ±11°.
@MainActor @Observable final class CardTiltReader {
    private(set) var pitch = 0.0
    private(set) var roll = 0.0
    @ObservationIgnored private let manager = CMMotionManager()
    @ObservationIgnored private var base: (pitch: Double, roll: Double)?

    func start() {
        guard manager.isDeviceMotionAvailable, !manager.isDeviceMotionActive else { return }
        base = nil
        manager.deviceMotionUpdateInterval = 1.0 / 30
        manager.startDeviceMotionUpdates(to: .main) { [weak self] motion, _ in
            guard let self, let motion else { return }
            let p = motion.attitude.pitch * 180 / .pi, r = motion.attitude.roll * 180 / .pi
            if self.base == nil { self.base = (p, r) }
            guard let base = self.base else { return }
            self.pitch = min(11, max(-11, p - base.pitch))
            self.roll = min(11, max(-11, r - base.roll))
        }
    }
    func stop() {
        manager.stopDeviceMotionUpdates()
        pitch = 0; roll = 0; base = nil
    }
}

// MARK: - PlayKitScreen hosts (same actions and payloads as the forms they replace)

extension PlayKitScreen {
    private var cameraEvidenceIdentity: String {
        "\(model.state?.sessionID ?? -1):\(model.state?.version ?? -1):\(kind.rawValue)"
    }
    /// Replaces `photoCheckForm` (`SUBMIT_PHOTO_CHECK` with `imageUrl`).
    @ViewBuilder var cameraPhotoCheckForm: some View {
        if raw["mode"].text == "CARD" { cameraObjectCardForm } else { cameraOrdinaryPhotoCheck }
    }
    /// MP `playkit-photocheck` under the shell kicker (title, default 拍一张): shotNote → last photo → verdict → reason →
    /// 照片已核验 → reward note → 还能重拍 N 次 (only while there is no verdict) → capture flow. The framing outline is used
    /// only inside the camera (MP `pcv`), never drawn on the page.
    @ViewBuilder private var cameraOrdinaryPhotoCheck: some View {
        let passed = raw["passed"].bool == true
        let used = raw["tries"].integer ?? 0
        let cap = raw["maxTries"].integer ?? 0
        let verdict = cameraPhotoVerdict
        let reason = cameraPhotoReason
        Section {
            if let note = raw["shotNote"].text, !note.isEmpty { Text(verbatim: note).font(.headline) }
            if let prior = raw["lastUrl"].text, !prior.isEmpty {
                artwork(prior).accessibilityLabel(Text("playkit.photo.lastShot"))
            }
            if let verdict {
                Label { Text(verdict.text) } icon: {
                    Image(systemName: verdict.ok ? "checkmark.circle.fill" : (verdict.no ? "xmark.circle.fill" : "questionmark.circle"))
                }
                .font(.headline)
                .foregroundStyle(verdict.ok ? Color.green : (verdict.no ? Color.orange : Color.secondary))
                .accessibilityIdentifier("playkit.photo.verdict")
            }
            if let reason { Text(verbatim: reason).foregroundStyle(.secondary) }
            if passed, raw["photoVerified"].bool == true {
                Text("playkit.photo.verified").font(.footnote).foregroundStyle(.secondary)
            }
            if passed, raw["rewardCeiling"].text == "XP_BADGE_ONLY" {
                Text("playkit.rewardNote.xpBadgeOnly").font(.footnote).foregroundStyle(.secondary)
            }
            if verdict == nil, reason == nil, cap > 0, raw["recordOnly"].bool != true {
                Text("playkit.photo.triesLeft \(max(0, cap - used))").font(.footnote).foregroundStyle(.secondary).monospacedDigit()
            }
        }
        cameraPhotoInput(frame: PlayKitPhotoFrame(source: raw["frameUrl"].text, opacityPercent: raw["frameOpacity"].double,
                                                  approvedHosts: approvedArtworkHosts)) { url in
            prepare("SUBMIT_PHOTO_CHECK", ["imageUrl": .string(url)])
        }
    }
    /// MP verdict ladder: degraded (no conclusion) → record-only → fallback pass → pass → retake after a try.
    private var cameraPhotoVerdict: (text: LocalizedStringKey, ok: Bool, no: Bool)? {
        let passed = raw["passed"].bool == true
        if raw["degraded"].bool == true {
            return (passed ? "playkit.photo.verdict.degradedPass" : "playkit.photo.verdict.degradedRetry", false, false)
        }
        if passed, raw["recordOnly"].bool == true { return ("playkit.photo.verdict.recorded", true, false) }
        if passed, raw["flagged"].bool == true { return ("playkit.photo.verdict.fallback", true, false) }
        if passed { return ("playkit.photo.verdict.passed", true, false) }
        if (raw["tries"].integer ?? 0) > 0 { return ("playkit.photo.retryTitle", false, true) }
        return nil
    }
    /// The server's real reason, only after a failed try or an unjudged retake.
    private var cameraPhotoReason: String? {
        guard raw["passed"].bool != true else { return nil }
        guard raw["degraded"].bool == true || (raw["tries"].integer ?? 0) > 0 else { return nil }
        // MP `tidyText` (utils/keep-numerals.js) on the photo-check reason.
        let reason = PlayKitTerminalProjection.tidy(raw["lastReason"].text?.trimmingCharacters(in: .whitespacesAndNewlines) ?? "")
        return reason.isEmpty ? nil : reason
    }
    @ViewBuilder private var cameraObjectCardForm: some View {
        if let receipt = model.objectCardReceipt {
            CameraObjectCardRevealView(receipt: receipt, approvedHosts: approvedArtworkHosts,
                isCurrent: { model.isCurrent && model.objectCardReceipt == receipt })
                .id("\(receipt.sessionID):\(receipt.nodeID):\(receipt.version):\(receipt.card.id)")
        } else if model.phase == "submitting" {
            Section {
                ProgressView("nativeR2.gamesB.objectCard.processing")
                    .frame(maxWidth: .infinity)
                    .accessibilityLabel(Text("playCard.processing"))
                    .accessibilityIdentifier("playCard.processing")
            }
        } else if raw["passed"].bool == true || raw["flagged"].bool == true {
            // Completion and minting are different server facts; never fake a reveal.
            Section {
                Label("playCard.noReceipt", systemImage: "rectangle.badge.questionmark")
                    .accessibilityIdentifier("playCard.noReceipt")
            } footer: {
                Text("playCard.noReceiptDetail")
            }
        } else {
            Section {
                if raw["degraded"].bool == true { Text("playCard.degraded").accessibilityIdentifier("playCard.degraded") }
            } header: {
                Text("playCard.capture")
            }
            cameraOrdinaryPhotoCheck
        }
    }
    /// Replaces `scanForm` (`SUBMIT_SCAN` with `code`).
    @ViewBuilder var cameraScanForm: some View {
        if projection.complete {
            // MP `sc__wrap` per kind: 语音 = the merchant's voice, then the reply; 图片 = the picture (or 扫完给的那张图), then
            // the reply; 文字 = the reply only. A kind's media is never shown under another kind.
            let scanKind = (raw["kind"].text ?? "TEXT").uppercased()
            let reply = raw["reply"].text?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            Section {
                if scanKind == "VOICE" {
                    PlatformAudioHost(rawURL: raw["audioUrl"].text, scope: mediaScope, makeModel: makeAudio)
                } else if scanKind == "IMAGE" {
                    if let image = raw["imageUrl"].text, !image.isEmpty {
                        artwork(image)
                    } else {
                        Label("playkit.scan.imagePending", systemImage: "photo")
                            .foregroundStyle(.secondary)
                    }
                }
                if !reply.isEmpty, scanKind != "OVERLAY" { Text(verbatim: reply).font(.headline) }
            }
            if raw["kind"].text == "OVERLAY" || raw["overlayUrl"].text?.isEmpty == false {
                Section {
                    if let overlay = PlayKitScanOverlay(segment: raw, approvedHosts: approvedArtworkHosts) {
                        PlayKitCameraOverlayButton(overlay: overlay, identity: runtimeIdentity,
                            cameraEnabled: device?.supports(.scan) == true, active: model.isCurrent)
                    }
                    artwork(raw["overlayUrl"].text)
                    if ["PLANE", "MARKER"].contains(raw["arMode"].text ?? "") {
                        PlayKitSpatialRevealButton(segment: raw, approval: spatialApproval, identity: runtimeIdentity, active: model.isCurrent)
                    }
                }
            }
        } else if let device {
            CameraScanInput(model: device, identity: cameraEvidenceIdentity, enabled: enabled, onDirty: { dirty = true }) { code in
                prepare("SUBMIT_SCAN", ["code": .string(code)])
            }
        } else {
            Section { Label("playkit.camera.gated", systemImage: "camera") }
        }
    }
    @ViewBuilder private func cameraPhotoInput(frame: PlayKitPhotoFrame? = nil, onURL: @escaping (String) -> Void) -> some View {
        if let device {
            CameraPhotoInput(
                model: device,
                identity: cameraEvidenceIdentity,
                enabled: enabled,
                frame: frame,
                submitFailed: kind == .photoCheck && model.phase != "submitting" && model.issue != nil,
                judging: kind == .photoCheck && model.phase == "submitting",
                onDirty: { dirty = true },
                onURL: onURL
            )
        } else {
            Section { Label("playkit.camera.gated", systemImage: "camera") }
        }
    }
}
