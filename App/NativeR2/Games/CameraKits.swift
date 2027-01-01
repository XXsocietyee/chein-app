import SwiftUI
import AVFoundation
import CoreMotion
import PhotosUI
import UIKit
import Vision
import VisionKit

// Native r2 games-b, Template 4: Camera.
// Apple reference: Camera (system `UIImagePickerController` through the existing
// `PlayDeviceCaptureCoordinator`), Photos (system `PHPickerViewController` through the same
// coordinator), Code Scanner (VisionKit `DataScannerViewController` via `NativeQRScanner`).
// Upload, server judging and the purpose / upload-review dialogs are unchanged.

@MainActor private enum CameraKitSettings {
    static var url: URL? { URL(string: UIApplication.openSettingsURLString) }
    /// The player (or a device policy) turned the camera off for this app.
    static var cameraRefused: Bool {
        let status = AVCaptureDevice.authorizationStatus(for: .video)
        return status == .denied || status == .restricted
    }
}

// MARK: - Photo capture (photocheck, objectcard capture)

/// Same flow and coordinator calls as `PlayKitPhotoInput`: purpose dialog -> system camera
/// (or system photo picker) -> preview -> upload-review dialog -> upload -> use.
@MainActor struct CameraPhotoInput: View {
    @Bindable var model: PlayDeviceCaptureCoordinator
    @Environment(\.locale) private var locale
    let identity: String
    let enabled: Bool
    var frame: PlayKitPhotoFrame? = nil
    var submitFailed: Bool = false
    var judging: Bool = false
    /// MP record-only station (`recordOnly`): with the camera denied, 不拍照，继续 after a confirmation.
    var continueWithout: (() -> Void)? = nil
    /// MP main-button ladder: 再拍一张 when a photo is already on file, 这一张已定 once passed, 保存中… for a record-only save.
    var hasPrior = false
    var locked = false
    var recordOnly = false
    /// QA-412: at a checked stop the photo agreement is asked before the photo leaves the phone. Nil elsewhere.
    var beforeUpload: PlayPhotoUploadGate? = nil
    /// The agreement is being read or saved: 提交这张 is disabled and the progress row shows.
    var consentWorking = false
    let onDirty: () -> Void
    let onURL: (String) -> Void
    @State private var capturedIdentity: String?
    @State private var confirmWithout = false
    @State private var cameraPurpose = false
    /// Set by the purpose prompt; the camera opens once the prompt has finished closing.
    @State private var pendingCapture = false
    @State private var uploadReview = false
    @State private var mounted = false
    @Environment(\.openURL) private var openURL
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    private var capturedBytes: Data? {
        guard capturedIdentity == identity, let output = model.output, case .photo(let bytes, _) = output else { return nil }
        return bytes
    }
    private var uploadedURL: String? {
        guard capturedBytes != nil, let evidence = model.reviewedPhoto(), case .photo(let url) = evidence else { return nil }
        return url
    }
    private var denied: Bool { model.issue == .disabled }
    /// The upload confirm opens only after the photo agreement allows it (checked stops); otherwise at once.
    private func openUploadReview() {
        guard let beforeUpload else { uploadReview = true; return }
        let expected = identity
        beforeUpload {
            guard mounted && capturedIdentity == expected && identity == expected else { return }
            // A card iOS dropped leaves `uploadReview` true: show it again rather than leave the button without effect.
            if uploadReview { uploadReview = false; Task { @MainActor in uploadReview = true } } else { uploadReview = true }
        }
    }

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
                                    .buttonStyle(.cy())
                                    .accessibilityIdentifier("playkit.photo.openSettings")
                            }
                            if model.supportsLibraryPhotos {
                                Button("playkitCamera.choosePhoto") { pickFromLibrary() }
                                    .buttonStyle(.cy(.secondary))
                                    .disabled(!enabled || model.busy)
                            }
                            if continueWithout != nil {
                                Button("playkit.photo.continueWithout") { confirmWithout = true }
                                    .buttonStyle(.cy(.text, fullWidth: false))
                                    .disabled(!enabled || model.busy)
                                    .accessibilityIdentifier("playkit.photo.continueWithout")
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
                } else if locked {
                    // MP 这一张已定: the station is settled; the button stays, disabled.
                    Button {} label: {
                        Label("playkit.photo.locked", systemImage: "checkmark.seal")
                    }
                    // A settled, disabled state is not the screen's action: secondary, not a second white primary.
                    .buttonStyle(.cy(.secondary))
                    .disabled(true)
                    .accessibilityIdentifier("playkit.photo.locked")
                } else if !denied {
                    // Prototype photoCheck (owner 12-06): under the viewfinder, one bar — 从相册选 on the left, the round
                    // shutter in the middle, 跳过拍照 on the right (only where the station allows continuing without one).
                    captureBar
                    if !model.supports(.photo) { Label("playkit.camera.gated", systemImage: "camera") }
                }
                if model.busy || consentWorking { ProgressView("playkit.photo.working") }
                if judging { ProgressView(LocalizedStringKey(recordOnly ? "playkit.photo.saving" : "playkit.photo.judging")) }
                if let bytes = capturedBytes {
                    if let url = uploadedURL {
                        Label("playkit.photo.uploaded", systemImage: "checkmark.circle")
                        Button {
                            if mounted && capturedIdentity == identity && enabled { onURL(url) }
                        } label: {
                            Label(LocalizedStringKey(submitFailed ? "playkit.photo.resubmit" : "playkit.photo.use"),
                                  systemImage: submitFailed ? "arrow.clockwise" : "checkmark")
                        }
                        .buttonStyle(.cy())
                        .disabled(!enabled || judging)
                        .accessibilityIdentifier("playkit.photo.use")
                    } else {
                        Button {
                            openUploadReview()
                        } label: {
                            Label("nativeR2.gamesB.camera.uploadSubmit", systemImage: "icloud.and.arrow.up")
                        }
                        .buttonStyle(.cy())
                        .disabled(!enabled || consentWorking || !model.canUpload || bytes.isEmpty || bytes.count > 10 * 1024 * 1024)
                        .accessibilityIdentifier("playkit.photo.upload")
                    }
                    Button {
                        cameraPurpose = true
                    } label: {
                        Label("nativeR2.gamesB.camera.retake", systemImage: "arrow.counterclockwise")
                    }
                    .buttonStyle(.cy(.secondary))
                    .disabled(!enabled || model.busy || judging || !model.supports(.photo))
                    .accessibilityIdentifier("playkit.photo.retake")
                }
                if let issue = model.issue, !denied { PlayExperienceIssueView(issue: issue) }
            }
            // G11: 不拍照继续 is confirmed in the kit confirm sheet (buttons pinned), not an alert.
            .modifier(PlayKitConfirmSheet(isPresented: $confirmWithout, title: "playkit.photo.skipConfirm.title",
                                          message: "playkit.photo.skipConfirm.message",
                                          confirmTitle: "playkit.photo.skipConfirm.continue",
                                          cancelTitle: "playkit.photo.skipConfirm.retry",
                                          confirmIdentifier: "playkit.photo.skipConfirm") { continueWithout?() })
            // Liquid Dark: the camera-purpose prompt is the full-screen permission prompt (std-refs, ref 1688).
            .cyRevolutFullScreenPrompt(
                isPresented: $cameraPurpose,
                systemImage: "camera",
                title: appLocalized("playkit.camera.purpose", locale: locale),
                subtitle: appLocalized("playkit.camera.photoPurpose", locale: locale),
                primaryTitle: appLocalized("playkit.photo.capture", locale: locale),
                secondaryTitle: appLocalized("playkit.cancel", locale: locale),
                // A second presentation cannot start while the prompt's cover is closing.
                onDismiss: {
                    guard pendingCapture else { return }
                    pendingCapture = false
                    takePhoto()
                },
                onPrimary: {
                    pendingCapture = true
                    cameraPurpose = false
                },
                onSecondary: { cameraPurpose = false }
            )
            .modifier(PlayKitConfirmSheet(isPresented: $uploadReview, title: "playkit.photo.uploadReview",
                                          message: "playkit.photo.uploadBoundary", confirmTitle: "playkit.photo.upload",
                                          cancelTitle: "playkit.cancel", confirmIdentifier: "playkit.photo.uploadConfirm") {
                guard capturedIdentity == identity, enabled else { return }
                let expected = identity
                Task { await model.uploadPhoto(); if !mounted || identity != expected { model.cancel() } }
            })
            .cyHaptic(.success, trigger: uploadedURL != nil, where: CYHapticTransition.isOn)
            // MP 提交这张 is one step (upload, then submit the address); the use button stays for 重新提交.
            .onChange(of: uploadedURL) { _, url in
                if let url, mounted, capturedIdentity == identity, enabled { onURL(url) }
            }
            .onAppear { mounted = true; model.cancel() }
            .onChange(of: identity) { _, _ in capturedIdentity = nil; cameraPurpose = false; uploadReview = false; model.cancel() }
            .onDisappear { mounted = false; capturedIdentity = nil; model.cancel() }
        } footer: {
                // MP has no step counter; the footer keeps only the upload / submit notes.
                VStack(alignment: .leading, spacing: 4) {
                    if capturedBytes != nil, !model.canUpload, model.uploadedPhoto == nil, !model.busy {
                        Text("playkit.photo.uploadGate")
                    }
                    // MP `pc__verdict--no`: 上传失败，请重拍 / 提交失败，照片已保留 in the danger colour.
                    if capturedBytes != nil, model.uploadedPhoto == nil, model.issue != nil, !denied {
                        Label("playkit.photo.uploadFailedRetake", systemImage: "exclamationmark.triangle")
                            .foregroundStyle(CYColor.dangerText)
                    }
                    if uploadedURL != nil, submitFailed {
                        Label("playkit.photo.submitFailedKept", systemImage: "arrow.clockwise.circle")
                            .foregroundStyle(CYColor.dangerText)
                    }
                    if model.busy, capturedBytes != nil { Text("nativeR2.gamesB.camera.uploading") }
                }
        }
    }
    /// Prototype photoCheck (owner 12-06): under the viewfinder, one bar — 从相册选 on the left, the round shutter in the
    /// middle, 跳过拍照 on the right. At accessibility text sizes the two text buttons would be squeezed into thin columns
    /// beside the 74 pt shutter, so the bar stacks: shutter first, then the two buttons, each on its own line.
    private var captureBar: some View {
        let stacked = dynamicTypeSize.isAccessibilitySize
        let layout = stacked ? AnyLayout(VStackLayout(alignment: .center, spacing: CYDS.Space.x2))
                             : AnyLayout(HStackLayout(alignment: .center, spacing: CYDS.Space.x2))
        return layout {
            if stacked { shutterButton }
            Group {
                if model.supportsLibraryPhotos {
                    Button { pickFromLibrary() } label: { Text("playkitCamera.choosePhoto") }
                        .buttonStyle(.cy(.text, fullWidth: false))
                        .disabled(!enabled || model.busy)
                        .accessibilityIdentifier("playkit.photo.library")
                } else if !stacked {
                    Color.clear.frame(height: 1)
                }
            }
            .frame(maxWidth: .infinity, alignment: stacked ? .center : .leading)
            if !stacked { shutterButton }
            Group {
                if continueWithout != nil {
                    Button { confirmWithout = true } label: { Text("playkit.photo.skipShot") }
                        .buttonStyle(.cy(.text, fullWidth: false))
                        .disabled(!enabled || model.busy)
                        .accessibilityIdentifier("playkit.photo.continueWithout")
                } else if !stacked {
                    Color.clear.frame(height: 1)
                }
            }
            .frame(maxWidth: .infinity, alignment: stacked ? .center : .trailing)
        }
        .padding(.vertical, CYDS.Space.x2)
    }

    private var shutterButton: some View {
        Button { cameraPurpose = true } label: {
            ZStack {
                Circle().fill(CYDS.Tone.text.opacity(0.18)).frame(width: 74, height: 74)
                Circle().fill(CYDS.Tone.text).frame(width: 60, height: 60)
            }
            .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .disabled(!enabled || model.busy || !model.supports(.photo))
        .opacity(!enabled || model.busy || !model.supports(.photo) ? 0.4 : 1)
        .accessibilityLabel(Text(LocalizedStringKey(hasPrior ? "playkit.photo.again" : "playkit.photo.capture")))
        .accessibilityIdentifier("playkit.photo.capture")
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

/// The first QR code in a picture the player chose. Read on the phone; the picture is neither kept nor sent.
private enum CameraScanPicture {
    static func code(in data: Data) -> String? {
        let request = VNDetectBarcodesRequest()
        request.symbologies = [.qr]
        guard (try? VNImageRequestHandler(data: data).perform([request])) != nil else { return nil }
        return request.results?.compactMap(\.payloadStringValue).first { !$0.isEmpty }
    }
}

/// Live VisionKit scanning when the device supports it; otherwise the existing still photo
/// plus Vision barcode path in `PlayDeviceCaptureCoordinator.capture(.scan)`.
/// Either way the code goes to the same `SUBMIT_SCAN` review.
@MainActor struct CameraScanInput: View {
    @Bindable var model: PlayDeviceCaptureCoordinator
    @Environment(\.locale) private var locale
    let identity: String
    let enabled: Bool
    let onDirty: () -> Void
    let onCode: (String) -> Void
    @State private var purpose = false
    /// Set by the purpose prompt; the scan starts once the prompt has finished closing.
    @State private var pendingScan = false
    @State private var scanning = false
    @State private var liveCode: (identity: String, code: String)?
    /// MP `wx.scanCode({ onlyFromCamera: false })`: a picture of the code does too, also without the camera.
    @State private var choosingPicture = false
    @State private var picture: PhotosPickerItem?
    @State private var pictureHasNoCode = false
    @State private var pictureRead: Task<Void, Never>?
    @Environment(\.scenePhase) private var scenePhase
    @State private var capturedIdentity: String?
    @State private var mounted = false
    @Environment(\.openURL) private var openURL

    private var liveScannerAvailable: Bool {
        #if targetEnvironment(simulator)
        return false
        #else
        // `isAvailable` is false until the camera was allowed; `NativeQRScanner` asks for it itself.
        return DataScannerViewController.isSupported
            && (DataScannerViewController.isAvailable || AVCaptureDevice.authorizationStatus(for: .video) == .notDetermined)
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
            Label("nativeR2.gamesB.scan.start", systemImage: "qrcode.viewfinder")
        }
        .disabled(!enabled || model.busy || (!liveScannerAvailable && !model.supports(.scan)))
        .accessibilityIdentifier("playkit.scan.capture")
    }
    /// 相机暂不可用, with 去设置 when the camera was refused. A phone without a camera gets no button: a refresh could not
    /// change that (review, 12-24); the page's own back is the way on.
    @ViewBuilder private var noCameraWayOn: some View {
        Label("playkit.camera.gated", systemImage: "camera")
        if CameraKitSettings.cameraRefused, let url = CameraKitSettings.url {
            Button("playkit.scan.goSettings") { openURL(url) }
                .buttonStyle(.cy(.secondary))
                .accessibilityIdentifier("playkit.scan.gatedSettings")
        }
    }
    var body: some View {
        // One row carries the cover, dialog and lifecycle (see `CameraPhotoInput`).
        Section {
            VStack(alignment: .leading, spacing: 12) {
                // Approved HTML `K.scan`: the viewfinder box above 扫码 (a picture, hidden from VoiceOver).
                CameraScanViewfinder()
                // One white primary at a time: 扫码 until a code is captured, then 提交 below.
                scanButton.buttonStyle(.cy(code == nil ? .primary : .secondary))
                Button("playkitCamera.choosePhoto") { pictureHasNoCode = false; choosingPicture = true }
                    .buttonStyle(.cy(.text))
                    .disabled(!enabled || model.busy)
                    .accessibilityIdentifier("playkit.scan.fromLibrary")
                if pictureHasNoCode {
                    Text("playkit.scan.noCode").foregroundStyle(.secondary).accessibilityIdentifier("playkit.scan.noCode")
                }
                if !liveScannerAvailable, !model.supports(.scan) { noCameraWayOn }
                if model.busy { ProgressView("playkit.scan.working") }
                if let code {
                    Label("playkit.scan.captured", systemImage: "qrcode")
                    Button {
                        if mounted && enabled { onCode(code) }
                    } label: {
                        Text("playkit.review")
                    }
                    .buttonStyle(.cy())
                    .disabled(!enabled)
                    .accessibilityIdentifier("playkit.scan.submit")
                }
                if let issue = model.issue {
                    // MP `sc__camoff`: 相机没开成。 then 去设置 (WeChat 扫一扫 has no iOS counterpart; 扫码 above retries).
                    Text("playkit.scan.cameraFailed").font(.headline)
                    PlayExperienceIssueView(issue: issue)
                    if issue == .disabled, let url = CameraKitSettings.url {
                        Button("playkit.scan.goSettings") { openURL(url) }
                            .buttonStyle(.cy(.secondary))
                            .accessibilityIdentifier("playkit.scan.openSettings")
                    }
                }
            }
            // A successful camera read, independent of whether the server will accept the code.
            .cyHaptic(.success, trigger: code, where: CYHapticTransition.isSet)
            .photosPicker(isPresented: $choosingPicture, selection: $picture, matching: .images)
            .onChange(of: picture) { _, item in
                guard let item else { return }
                picture = nil
                readPicture(item)
            }
            .cyFullScreenGlassCover(isPresented: $scanning) {
                NativeQRScanner { scanned in
                    guard mounted, enabled else { return }
                    liveCode = (identity, scanned)
                    onDirty()
                }
            }
            // Liquid Dark: the camera-purpose prompt is the full-screen permission prompt (std-refs, ref 1688).
            .cyRevolutFullScreenPrompt(
                isPresented: $purpose,
                systemImage: "qrcode.viewfinder",
                title: appLocalized("playkit.camera.purpose", locale: locale),
                subtitle: appLocalized("playkit.camera.scanPurpose", locale: locale),
                primaryTitle: appLocalized("playkit.scan.capture", locale: locale),
                secondaryTitle: appLocalized("playkit.cancel", locale: locale),
                // A second presentation cannot start while the prompt's cover is closing.
                onDismiss: {
                    guard pendingScan else { return }
                    pendingScan = false
                    let expected = identity
                    capturedIdentity = expected
                    Task {
                        await model.capture(.scan)
                        if !mounted || identity != expected { model.cancel() }
                        else if let output = model.output, case .scan = output { onDirty() }
                    }
                },
                onPrimary: {
                    pendingScan = true
                    purpose = false
                },
                onSecondary: { purpose = false }
            )
            .onAppear { mounted = true; model.cancel() }
            .onChange(of: identity) { _, _ in capturedIdentity = nil; liveCode = nil; purpose = false; scanning = false; pictureHasNoCode = false; model.cancel() }
            .onChange(of: scenePhase) { _, phase in
                if phase == .background {
                    scanning = false
                    pendingScan = false
                    pictureRead?.cancel()
                    model.cancel()
                }
            }
            .onDisappear {
                // NativeQRScanner owns its camera until its own dismissal.
                guard !scanning else { return }
                pictureRead?.cancel()
                mounted = false
                capturedIdentity = nil
                liveCode = nil
                model.cancel()
            }
        }
    }
    /// The code keeps the stop it was read for (`liveCode.identity`), like a scanned one.
    private func readPicture(_ item: PhotosPickerItem) {
        let expected = identity
        pictureRead?.cancel()
        pictureRead = Task {
            let data = try? await item.loadTransferable(type: Data.self)
            let read = await Task.detached { data.flatMap { CameraScanPicture.code(in: $0) } }.value
            guard mounted, !Task.isCancelled, identity == expected else { return }
            guard let found = read else { pictureHasNoCode = true; return }
            liveCode = (expected, found)
            onDirty()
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
    @Environment(\.cyThemeLook) private var look
    /// MP `.album`: the owner's white album space; inside a theme the look's bg / ink / mute (`--alb-*`).
    private var albumBg: Color { CYCameraKitPalette.albumBg(look) }
    private var albumInk: Color { CYCameraKitPalette.albumInk(look) }
    private var albumSub: Color { CYCameraKitPalette.albumSub(look) }
    var body: some View {
        VStack(spacing: 16) {
            Group {
                if projection.title.isEmpty { Text("playkit.album.title") } else { Text(verbatim: projection.title) }
            }
            .font(.headline)
            .foregroundStyle(albumInk)
            .accessibilityAddTraits(.isHeader)
            .accessibilityIdentifier("playkit.album.title")
            if projection.displayPhotos.isEmpty {
                // No preview was supplied.
                RoundedRectangle(cornerRadius: CYRadius.card, style: .continuous)
                    .fill(.quaternary)
                    .frame(minHeight: 320)
                    .accessibilityHidden(true)
            } else {
                TabView(selection: $current) {
                    ForEach(Array(projection.displayPhotos.enumerated()), id: \.element.id) { index, photo in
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
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(Text("playkit.album.carousel"))
                // G6-a11y: the ring wraps like the side taps; swipe up / down pages it for VoiceOver.
                .accessibilityValue(Text("playkit.album.page \(min(current, projection.displayPhotos.count - 1) + 1) \(projection.displayPhotos.count)"))
                .accessibilityAdjustableAction { direction in
                    let count = projection.displayPhotos.count
                    guard count > 1 else { return }
                    switch direction {
                    case .increment: current = (current + 1) % count
                    case .decrement: current = (current - 1 + count) % count
                    @unknown default: break
                    }
                }
                .accessibilityIdentifier("playkit.album.ring")
                // MP `album`: page count right under the photos, then the photo's line (only when it has one).
                let index = min(current, projection.displayPhotos.count - 1)
                let count = projection.displayPhotos.count
                HStack {
                    if count > 1 {
                        Button("media.destination.previous") { current = (index + count - 1) % count }
                            .buttonStyle(.cy(.text, fullWidth: false))
                    }
                    Text(verbatim: "\(index + 1) / \(count)")
                        .font(.footnote).monospacedDigit().foregroundStyle(albumSub)
                        .accessibilityLabel(Text("playkit.album.page \(index + 1) \(count)"))
                    if count > 1 {
                        Button("media.destination.next") { current = (index + 1) % count }
                            .buttonStyle(.cy(.text, fullWidth: false))
                    }
                }
                    .accessibilityIdentifier("playkit.album.count")
                if !projection.displayPhotos[index].line.isEmpty {
                    Text(verbatim: projection.displayPhotos[index].line)
                        .font(.body)
                        .foregroundStyle(albumInk)
                        .multilineTextAlignment(.center)
                        .accessibilityIdentifier("playkit.album.line")
                }
            }
            if projection.completionEnabled && projection.done {
                NativeGameResultCard(outcome: .recorded, open: false, verdictTitle: nil, feedback: nil) {
                    Label("playkit.album.locked", systemImage: "lock")
                    .font(.footnote).foregroundStyle(albumInk)
                    .multilineTextAlignment(.center)
                    .accessibilityIdentifier("playkit.album.locked")
                }
            }
            if projection.completionEnabled && !projection.done {
                if let line = upload.lineKey {
                    Text(LocalizedStringKey(line))
                        .font(.footnote).foregroundStyle(albumInk)
                        .multilineTextAlignment(.center)
                        .accessibilityIdentifier("playkit.album.status")
                }
                if let complete {
                    // MP `album__cta`: the dark capsule (ink fill, album-bg text) = the design-system L primary.
                    Button(action: complete) {
                        Label(LocalizedStringKey(upload.ctaKey), systemImage: "camera")
                    }
                    .buttonStyle(.cy())
                    .accessibilityIdentifier("playkit.album.complete")
                }
                if upload.offersReselect, let reselect {
                    Button("playkit.album.cta.reselect", action: reselect)
                        .buttonStyle(.cy(.text))
                        .accessibilityIdentifier("playkit.album.reselect")
                }
            }
            // MP `album__back`: the dark capsule; `album__back--ghost` (ink outline) while 完成相册 is the main action.
            Button(action: close) { Text("playkit.album.close") }
                .buttonStyle(.cy(projection.completionEnabled && !projection.done ? .secondary : .primary))
                .accessibilityIdentifier("playkit.album.close")
        }
        .padding()
        .frame(maxWidth: .infinity)
        .accessibilityIdentifier("playkit.album.view")
        .themeDomain(.game)
        .background(albumBg.ignoresSafeArea())
        .environment(\.colorScheme, look?.colorScheme ?? .light)
        .onAppear { openedAt = Date(); current = 0 }
        // MP: when the album finishes while open (> 0.5 s), it closes itself 1.2 s later to reveal 继续故事.
        .task(id: projection.done) {
            guard projection.done, Date().timeIntervalSince(openedAt) > 0.5 else { return }
            try? await Task.sleep(for: .milliseconds(1200))
            if !Task.isCancelled { close() }
        }
    }

    private func sideTap(_ x: CGFloat) {
        let count = projection.displayPhotos.count
        guard count > 1, pageWidth > 0 else { return }
        if x < pageWidth * 0.3 { current = (current - 1 + count) % count }
        else if x > pageWidth * 0.7 { current = (current + 1) % count }
    }
}

// MARK: - Object card

/// Native replacement for `PlayObjectCardRevealView` (same inputs, same bounded image loader).
/// No foil, no tilt; the reveal is a plain fade plus success haptic.
/// MP `playkit-objectcard` processing: spinner + tip; `WAIT_MS` (45 s) without a result says so instead of spinning on.
/// The pending write is not cancelled here: the server answer (or the screen's reconcile path) still settles it.
@MainActor struct CameraObjectCardProcessingSection: View {
    static let waitSeconds = 45
    @State private var timedOut = false
    var body: some View {
        Section {
            if timedOut {
                Label("playCard.waitTimeout", systemImage: "clock.badge.exclamationmark")
                    .accessibilityIdentifier("playCard.waitTimeout")
            } else {
                // A busy indicator for the submitted photo (P10), not a page loader.
                ProgressView("nativeR2.gamesB.objectCard.processing")
                    .accessibilityLabel(Text("playCard.processing"))
                    .accessibilityIdentifier("playCard.processing")
            }
        } footer: {
            if !timedOut { Text("playCard.processingTip") }
        }
        .task {
            try? await Task.sleep(for: .seconds(Self.waitSeconds))
            if !Task.isCancelled { timedOut = true }
        }
    }
}

@MainActor struct CameraObjectCardRevealView: View {
    let receipt: PlayObjectCardReceipt
    let approvedHosts: Set<String>
    let isCurrent: () -> Bool
    @State private var scope = UUID()
    @State private var appeared = false
    /// MP: the full-screen `playkit-objectcard` shows one still; inline (story flow) the kit falls back to
    /// `playkit-photocheck`, whose card is the `cy-spin-card` turntable.
    var inline = false
    @State private var frame = 0
    @Environment(\.playObjectCardPlace) private var pagePlace
    /// MP spin-card turntable: the frame where the current drag started.
    @State private var dragStartFrame: Int?
    /// MP spin-card single frame: the card follows the phone's tilt, ±11°.
    @State private var tilt = CardTiltReader()
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private var card: ObjectCard { receipt.card }
    /// MP `oc__form` 地点: the page's 「主题名 · 节点名」, empty without it.
    private var place: String { pagePlace ?? "" }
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
                        if inline {
                            ObjectCardArtwork(url: card.frame(at: frame).isEmpty ? card.thumbnail : card.frame(at: frame), label: card.title,
                                              media: media, expectedScope: scope, currentScope: { isCurrent() ? scope : UUID() },
                                              brokenTitle: card.title)
                                .frame(maxWidth: .infinity, minHeight: 240)
                                .rotation3DEffect(.degrees(tilt.pitch), axis: (x: 1, y: 0, z: 0))
                                .rotation3DEffect(.degrees(tilt.roll), axis: (x: 0, y: 1, z: 0))
                                .onChange(of: scenePhase == .active && !card.hasRotationFrames && !reduceMotion, initial: true) { _, live in
                                    if live { tilt.start() } else { tilt.stop() }
                                }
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
                            // MP `sc__cap`: the card title, then the caption, on the card.
                            Text(verbatim: card.title).font(.headline)
                                .accessibilityIdentifier("playCard.title")
                            if !card.caption.isEmpty {
                                Text(verbatim: card.caption).font(.footnote).foregroundStyle(.secondary)
                                    .accessibilityIdentifier("playCard.caption")
                            }
                            if card.hasRotationFrames {
                                Text("playCard.dragHint").font(.footnote).foregroundStyle(.secondary)
                                    .frame(maxWidth: .infinity)
                                    .accessibilityIdentifier("playCard.dragHint")
                                HStack {
                                    CYGlassIconButton(systemImage: "chevron.backward", label: "objects.previous") { move(-1) }
                                        .accessibilityIdentifier("playCard.previous")
                                    Spacer()
                                    Text(verbatim: "\(frame + 1) / \(card.frames.count)").monospacedDigit().foregroundStyle(.secondary)
                                    Spacer()
                                    CYGlassIconButton(systemImage: "chevron.forward", label: "objects.next") { move(1) }
                                        .accessibilityIdentifier("playCard.next")
                                }
                            }
                        } else {
                            // MP `_showInfo`: one still, cutout → source → frames[0] (the 3D turn lives in the collection).
                            ObjectCardArtwork(url: card.thumbnail, label: card.title,
                                              media: media, expectedScope: scope, currentScope: { isCurrent() ? scope : UUID() },
                                              brokenTitle: card.title)
                                .frame(maxWidth: .infinity, minHeight: 240)
                        }
                        // MP `oc__form` (full screen only): 名称 · 分类 (when sent) → 物品信息 · 地点 → 已收进藏品册
                        // (· 3D 生成中…); no caption, no card style. Inline (`playkit-photocheck` `pc__card`) has no form.
                        if !inline {
                            LabeledContent("objects.name") { Text(verbatim: card.title).font(.headline) }
                                .accessibilityIdentifier("playCard.title")
                            if !card.category.isEmpty { LabeledContent("objects.category", value: card.category) }
                            if !place.isEmpty {
                                Text("playCard.itemInfo").font(.footnote).foregroundStyle(.secondary)
                                    .accessibilityAddTraits(.isHeader)
                                LabeledContent("objects.place", value: place)
                            }
                        }
                        if card.generationStatus == "FAILED" { Text("playCard.framesUnavailable").foregroundStyle(.secondary) }
                    }
                } label: {
                    // MP head 成功！ once the card is revealed; inline the photocheck verdict 这张过了 heads the card.
                    Label(LocalizedStringKey(inline ? "playkit.photo.verdict.passed" : "playCard.success"), systemImage: "checkmark.seal.fill")
                        .foregroundStyle(inline ? CYColor.successText : Color.primary)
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
        .cyHaptic(.success, trigger: appeared, where: CYHapticTransition.isOn)
        .onAppear { withAnimation(CYMotion.enter) { appeared = true } }
        .onDisappear { scope = UUID() }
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

/// Approved HTML `K.scan` viewfinder: 240 pt high, 22 pt corners, dark, a 170 pt white frame and one white line moving
/// between 30 % and 70 % of the height. Reduce Motion: the line stands still. A picture: hidden from VoiceOver.
private struct CameraScanViewfinder: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var sweeping = false
    private static let height: CGFloat = 240
    /// 30 % → 70 % of the height, measured from the centre.
    private static let travel: CGFloat = height * 0.2

    var body: some View {
        RoundedRectangle(cornerRadius: 22, style: .continuous).fill(Color.black)
            .overlay {
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .strokeBorder(Color.white.opacity(0.8), lineWidth: 3)
                    .frame(width: 170, height: 170)
            }
            .overlay {
                Rectangle().fill(Color.white)
                    .frame(height: 2)
                    .padding(.horizontal, 56)
                    .offset(y: sweeping ? Self.travel : -Self.travel)
            }
        .frame(maxWidth: .infinity)
        .frame(height: Self.height)
        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
        .accessibilityHidden(true)
        .onAppear { sweep(!reduceMotion) }
        .onChange(of: reduceMotion) { _, reduce in sweep(!reduce) }
    }

    private func sweep(_ on: Bool) {
        if on {
            withAnimation(.linear(duration: 1.5).repeatForever(autoreverses: true)) { sweeping = true }
        } else {
            var still = Transaction()
            still.disablesAnimations = true
            withTransaction(still) { sweeping = false }
        }
    }
}

/// MP `sc__bub`: the merchant's reply in a white bubble with black text, centred.
private struct CameraScanBubble: View {
    let text: String
    var body: some View {
        Text(verbatim: text)
            .multilineTextAlignment(.center)
            .foregroundStyle(Color.black)
            .padding(.horizontal, 14).padding(.vertical, 11)
            // G11: the bubble is game artwork on its own white paper (design-system `nativeGamePaper`).
            .nativeGamePaper(in: RoundedRectangle(cornerRadius: CYDS.Radius.inner, style: .continuous))
            .frame(maxWidth: .infinity)
            .accessibilityIdentifier("playkit.scan.reply")
    }
}

// MARK: - Stage skin tones (lead `NativeGameSkin`, MP play-surface var(--sub) / var(--soft))

/// MP `color: var(--sub)`: the stage skin's sub colour inside the shell, the system secondary outside it.
struct CameraSkinSub: ViewModifier {
    @Environment(\.nativeGameSkin) private var skin
    func body(content: Content) -> some View {
        if let skin { content.foregroundStyle(skin.sub.swiftUIColor) } else { content.foregroundStyle(.secondary) }
    }
}

/// MP `pc__verdict--ok` / `--no` (`--cy-color-status-success` / `-danger`); no conclusion stays in var(--sub).
private struct CameraVerdictTone: ViewModifier {
    let ok: Bool; let no: Bool
    func body(content: Content) -> some View {
        if ok { content.foregroundStyle(NativeGameSkin.success.swiftUIColor) }
        else if no { content.foregroundStyle(NativeGameSkin.danger.swiftUIColor) }
        else { content.modifier(CameraSkinSub()) }
    }
}

/// Four luminous L-shaped corner focus brackets for the Pro Camera Viewfinder stage.
private struct CameraViewfinderBrackets: Shape {
    var inset: CGFloat = 18
    var armLength: CGFloat = 22
    var cornerRadius: CGFloat = 6

    func path(in rect: CGRect) -> Path {
        let box = rect.insetBy(dx: inset, dy: inset)
        let r = min(cornerRadius, armLength / 2)
        var path = Path()

        // Top-left
        path.move(to: CGPoint(x: box.minX, y: box.minY + armLength))
        path.addLine(to: CGPoint(x: box.minX, y: box.minY + r))
        path.addQuadCurve(to: CGPoint(x: box.minX + r, y: box.minY), control: CGPoint(x: box.minX, y: box.minY))
        path.addLine(to: CGPoint(x: box.minX + armLength, y: box.minY))

        // Top-right
        path.move(to: CGPoint(x: box.maxX - armLength, y: box.minY))
        path.addLine(to: CGPoint(x: box.maxX - r, y: box.minY))
        path.addQuadCurve(to: CGPoint(x: box.maxX, y: box.minY + r), control: CGPoint(x: box.maxX, y: box.minY))
        path.addLine(to: CGPoint(x: box.maxX, y: box.minY + armLength))

        // Bottom-right
        path.move(to: CGPoint(x: box.maxX, y: box.maxY - armLength))
        path.addLine(to: CGPoint(x: box.maxX, y: box.maxY - r))
        path.addQuadCurve(to: CGPoint(x: box.maxX - r, y: box.maxY), control: CGPoint(x: box.maxX, y: box.maxY))
        path.addLine(to: CGPoint(x: box.maxX - armLength, y: box.maxY))

        // Bottom-left
        path.move(to: CGPoint(x: box.minX + armLength, y: box.maxY))
        path.addLine(to: CGPoint(x: box.minX + r, y: box.maxY))
        path.addQuadCurve(to: CGPoint(x: box.minX, y: box.maxY - r), control: CGPoint(x: box.minX, y: box.maxY))
        path.addLine(to: CGPoint(x: box.minX, y: box.maxY - armLength))

        return path
    }
}

/// MP `pc__frame` empty: iOS Pro Camera Viewfinder stage with 4 L-shaped focus brackets,
/// center crosshair reticle, glass camera shutter emblem, and optional remaining-tries pill.
private struct CameraPhotoPlaceholder: View {
    var triesLeft: Int? = nil

    private static let cornerRadius: CGFloat = 22

    var body: some View {
        let frameShape = RoundedRectangle(cornerRadius: Self.cornerRadius, style: .continuous)
        ZStack {
            frameShape
                .fill(CYDS.Tone.card)
                .overlay {
                    frameShape
                        .fill(
                            RadialGradient(
                                colors: [CYDS.Tone.text.opacity(0.06), Color.clear],
                                center: .center,
                                startRadius: 12,
                                endRadius: 148
                            )
                        )
                }
                .overlay {
                    frameShape
                        .strokeBorder(
                            LinearGradient(
                                colors: [CYDS.Tone.text.opacity(0.18), CYDS.Tone.text.opacity(0.05)],
                                startPoint: .top,
                                endPoint: .bottom
                            ),
                            lineWidth: 1
                        )
                }

            CameraViewfinderBrackets()
                .stroke(CYDS.Tone.text.opacity(0.65), style: StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round))
                .accessibilityHidden(true)

            centerReticle
                .accessibilityHidden(true)

            if let triesLeft {
                VStack {
                    Spacer()
                    HStack(spacing: CYDS.Space.x1) {
                        Image(systemName: "arrow.trianglehead.2.counterclockwise")
                            .cyText(.caption, weight: .semibold)
                            .foregroundStyle(CYDS.Tone.text.opacity(0.75))
                            .accessibilityHidden(true)
                        Text("playkit.photo.triesLeft \(triesLeft)")
                            .cyText(.caption, weight: .semibold, monospacedDigit: true)
                            .foregroundStyle(CYDS.Tone.text.opacity(0.92))
                    }
                    .padding(.horizontal, CYDS.Space.x3)
                    .padding(.vertical, CYDS.Space.x1 + 2)
                    .cyGlass(in: Capsule(style: .continuous))
                    .overlay(Capsule(style: .continuous).strokeBorder(CYDS.Tone.text.opacity(0.16), lineWidth: 1))
                    .padding(.bottom, CYDS.Space.x4)
                }
            }
        }
        .frame(height: 256)
        .frame(maxWidth: .infinity)
        .accessibilityHidden(triesLeft == nil)
        .accessibilityIdentifier("playkit.photo.placeholder")
    }

    private var centerReticle: some View {
        ZStack {
            Circle()
                .strokeBorder(CYDS.Tone.text.opacity(0.12), lineWidth: 1)
                .frame(width: 92, height: 92)
            Rectangle()
                .fill(CYDS.Tone.text.opacity(0.16))
                .frame(width: 112, height: 1)
            Rectangle()
                .fill(CYDS.Tone.text.opacity(0.16))
                .frame(width: 1, height: 112)
            Circle()
                .fill(CYDS.Tone.text.opacity(0.08))
                .frame(width: 64, height: 64)
                .overlay(Circle().strokeBorder(CYDS.Tone.text.opacity(0.24), lineWidth: 1))
                .cyGlass(in: Circle())
                .overlay {
                    Image(systemName: "camera.fill")
                        .cyText(.sectionTitle)
                        .foregroundStyle(CYDS.Tone.text.opacity(0.92))
                        .accessibilityHidden(true)
                }
        }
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
        // QA-412: no photo check at this stop (not passed): no viewfinder, tries, retry headline or reason.
        let checkOff = photoCheckOffHere
        let verdict = checkOff ? nil : cameraPhotoVerdict
        let reason = checkOff ? nil : cameraPhotoReason
        let recordOnly = cameraPhotoRecordOnly
        let showsTries = !checkOff && verdict == nil && reason == nil && cap > 0 && !recordOnly && raw["mode"].text != "CARD" && !cameraPhotoUploadFailed
        let triesLeft = max(0, cap - used)
        let hasPrior = !(raw["lastUrl"].text ?? "").isEmpty
        let showsPlaceholder = !hasPrior && !cameraPhotoPending
        Section {
            // MP `pc__note`: elevated prompt card with subtle top specular border.
            if let note = raw["shotNote"].text, !note.isEmpty {
                HStack(alignment: .top, spacing: CYDS.Space.x2) {
                    Image(systemName: "viewfinder")
                        .cyText(.label)
                        .foregroundStyle(CYDS.Tone.text.opacity(0.72))
                        .accessibilityHidden(true)
                    Text(verbatim: note)
                        .cyText(.body)
                        .foregroundStyle(CYDS.Tone.text.opacity(0.90))
                        .fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, CYDS.Space.x4)
                .padding(.vertical, CYDS.Space.x3)
                .background(
                    RoundedRectangle(cornerRadius: CYDS.Radius.inner, style: .continuous)
                        .fill(CYDS.Tone.text.opacity(0.05))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: CYDS.Radius.inner, style: .continuous)
                        .strokeBorder(
                            LinearGradient(
                                colors: [CYDS.Tone.text.opacity(0.20), CYDS.Tone.text.opacity(0.04)],
                                startPoint: .top,
                                endPoint: .bottom
                            ),
                            lineWidth: 1
                        )
                )
            }
            // MP `pc__frame`: the fresh shot (drawn by the capture section below) replaces the last one; with neither,
            // the Pro Camera Viewfinder stage with 4 focus brackets and inline remaining-tries pill.
            if let prior = raw["lastUrl"].text, !prior.isEmpty {
                if !cameraPhotoPending { artwork(prior).accessibilityLabel(Text("playkit.photo.lastShot")) }
            } else if !cameraPhotoPending, !checkOff {
                CameraPhotoPlaceholder(triesLeft: showsTries ? triesLeft : nil)
            }
            if let verdict {
                Label { Text(verdict.text) } icon: {
                    Image(systemName: verdict.ok ? "checkmark.circle.fill" : (verdict.no ? "xmark.circle.fill" : "questionmark.circle"))
                }
                .font(.headline)
                // MP `pc__verdict--ok` / `--no`: status success / danger; no conclusion stays in the sub colour.
                .modifier(CameraVerdictTone(ok: verdict.ok, no: verdict.no))
                .accessibilityIdentifier("playkit.photo.verdict")
            }
            if let reason { Text(verbatim: reason).modifier(CameraSkinSub()) }
            if passed, raw["photoVerified"].bool == true {
                Text("playkit.photo.verified").font(.footnote).modifier(CameraSkinSub())
            }
            if passed, raw["rewardCeiling"].text == "XP_BADGE_ONLY" {
                Text("playkit.rewardNote.xpBadgeOnly").font(.footnote).modifier(CameraSkinSub())
            }
            // MP `triesLabel && !verdict && !reason && !uploadFail` (shown here when not already inside the viewfinder).
            if showsTries, !showsPlaceholder {
                Text("playkit.photo.triesLeft \(triesLeft)").font(.footnote).modifier(CameraSkinSub()).monospacedDigit()
            }
        }
        // QA-412: a checked stop offers going on without a photo after 拒绝, and only that where there is no AI check.
        if !recordOnly { photoConsentRow(passed: passed) }
        if recordOnly || photoModelCheckAllowed { cameraCaptureFlow(recordOnly: recordOnly, passed: passed) }
    }
    /// The capture flow; a checked stop's photo goes through `prepare` (the photo agreement question).
    @ViewBuilder private func cameraCaptureFlow(recordOnly: Bool, passed: Bool) -> some View {
        cameraPhotoInput(frame: cameraPhotoFrame,
                         continueWithout: recordOnly && !passed ? {
                             prepare(PlayKitInputContract.recordAction, PlayKitInputContract.recordBody(.textConfirmed))
                         } : nil) { url in
            // MP `photoSubmitAction`: a record-only station (mode RECORD) writes SUBMIT_PHOTO_RECORD, never a review.
            if recordOnly { prepare(PlayKitInputContract.recordAction, PlayKitInputContract.recordBody(.image(url))) }
            else { prepare("SUBMIT_PHOTO_CHECK", ["imageUrl": .string(url)]) }
        }
    }
    /// MP `frameUrl` / `frameOpacity` outline plus the title for the viewfinder tip (`pcv__tip`).
    private var cameraPhotoFrame: PlayKitPhotoFrame? {
        var frame = PlayKitPhotoFrame(source: raw["frameUrl"].text, opacityPercent: raw["frameOpacity"].double,
                                      approvedHosts: approvedArtworkHosts)
        frame?.title = projection.title
        return frame
    }
    /// A captured photo waiting for 提交这张 (MP `pendingPath`).
    private var cameraPhotoPending: Bool {
        guard let output = device?.output, case .photo = output else { return false }
        return true
    }
    /// MP `uploadFail`: the upload or the submit of the last shot failed.
    private var cameraPhotoUploadFailed: Bool {
        (cameraPhotoPending && device?.uploadedPhoto == nil && device?.issue != nil && device?.issue != .disabled)
            || (model.phase != "submitting" && model.issue != nil)
    }
    /// MP `recordOnly: String(seg.mode).toUpperCase() === 'RECORD'` (the server sends no `recordOnly` flag).
    private var cameraPhotoRecordOnly: Bool { (raw["mode"].text ?? "").uppercased() == "RECORD" }
    /// MP verdict ladder: degraded (no conclusion) → record-only → fallback pass → pass → retake after a try.
    private var cameraPhotoVerdict: (text: LocalizedStringKey, ok: Bool, no: Bool)? {
        let passed = raw["passed"].bool == true
        if raw["degraded"].bool == true {
            return (passed ? "playkit.photo.verdict.degradedPass" : "playkit.photo.verdict.degradedRetry", false, false)
        }
        // MP `passed && (recordOnly || textConfirmed)`: a checked stop the player went on without a photo (QA-412 C).
        // The server recorded it without a model check (agreementRequired false): never shown as checked.
        if passed, cameraPhotoRecordOnly || raw["textConfirmed"].bool == true || PhotoCheckPolicy.recordedWithoutCheck(segment: raw) {
            return (raw["textConfirmed"].bool == true ? "playkit.photo.verdict.textConfirmed" : "playkit.photo.verdict.recorded", true, false)
        }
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
                isCurrent: { model.isCurrent && model.objectCardReceipt == receipt }, inline: presentation == .inline)
                .id("\(receipt.sessionID):\(receipt.nodeID):\(receipt.version):\(receipt.card.id)")
        } else if model.phase == "submitting" {
            // MP 处理中… · 背景越干净，效果越好; after 45 s 这次没等到结果，再拍一次.
            CameraObjectCardProcessingSection()
        } else if raw["passed"].bool == true || raw["flagged"].bool == true {
            // Completion and minting are different server facts; never fake a reveal.
            // MP `_note`: degraded pass 这次没能审，先往下走 · passed without a card 这张过了 · out of tries 机会用完了 (这张先算过).
            Section {
                if raw["degraded"].bool == true, raw["passed"].bool == true {
                    Label("playkit.photo.verdict.degradedPass", systemImage: "questionmark.circle")
                        .accessibilityIdentifier("playCard.degraded")
                } else if raw["passed"].bool == true, raw["flagged"].bool != true {
                    Label("playkit.photo.verdict.passed", systemImage: "checkmark.circle.fill")
                        .accessibilityIdentifier("playCard.noReceipt")
                } else {
                    Label("playCard.outOfTries", systemImage: "info.circle")
                        .accessibilityIdentifier("playCard.noReceipt")
                    if raw["fallback"].text == "pass" { Text("playCard.countsForNow").foregroundStyle(.secondary) }
                }
            }
        } else {
            // QA-412: without a photo check the frame hint and tips are not shown.
            if !photoCheckOffHere {
                Section {
                    if raw["degraded"].bool == true {
                        Text("playkit.photo.verdict.degradedRetry").accessibilityIdentifier("playCard.degraded")
                    }
                } header: {
                    Text("playCard.frameHint")
                } footer: {
                    Text("playCard.tips")
                }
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
                    // MP `sc__sec`: the voice length N″ (`audioSeconds`), only above zero.
                    if let seconds = raw["audioSeconds"].integer, seconds > 0 {
                        Text(verbatim: "\(seconds)″").font(.footnote).monospacedDigit().foregroundStyle(.secondary)
                            .accessibilityIdentifier("playkit.scan.audioSeconds")
                    }
                } else if scanKind == "IMAGE" {
                    if let image = raw["imageUrl"].text, !image.isEmpty {
                        artwork(image)
                    } else {
                        Label("playkit.scan.imagePending", systemImage: "photo")
                            .foregroundStyle(.secondary)
                    }
                }
                // MP: 语音 puts the reply under the voice bar as `sc__sub` (small, grey); 图片 / 文字 in the white bubble
                // (`sc__bub`: "给玩家的话", white with black text, not the stage colours).
                if !reply.isEmpty, scanKind == "VOICE" {
                    Text(verbatim: reply).font(.footnote).foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity).multilineTextAlignment(.center)
                } else if !reply.isEmpty, scanKind != "OVERLAY" { CameraScanBubble(text: reply) }
            }
            if raw["kind"].text == "OVERLAY" || raw["overlayUrl"].text?.isEmpty == false {
                Section {
                    if let overlay = PlayKitScanOverlay(segment: raw, approvedHosts: approvedArtworkHosts) {
                        PlayKitCameraOverlayButton(overlay: overlay, identity: runtimeIdentity,
                            cameraEnabled: device?.supports(.scan) == true, active: model.isCurrent,
                            // An AR stop keeps the page in front: opening by itself, this camera would cover the AR button.
                            autoOpen: presentation != .inline && !["PLANE", "MARKER"].contains(raw["arMode"].text ?? ""))
                    }
                    artwork(raw["overlayUrl"].text)
                    // MP `sc__bub`: the 显形 reply sits with the revealed picture.
                    if scanKind == "OVERLAY", !reply.isEmpty { CameraScanBubble(text: reply) }
                    if ["PLANE", "MARKER"].contains(raw["arMode"].text ?? "") {
                        PlayKitSpatialRevealButton(segment: raw, approval: spatialApproval, identity: runtimeIdentity, active: model.isCurrent)
                    }
                }
            }
        } else if let device {
            CameraScanInput(model: device, identity: cameraEvidenceIdentity, enabled: enabled, onDirty: { dirty = true }) { code in
                nativePrepare("SUBMIT_SCAN", ["code": .string(code)])
            }
        } else {
            Section { Label("playkit.camera.gated", systemImage: "camera") }
        }
    }
    @ViewBuilder private func cameraPhotoInput(frame: PlayKitPhotoFrame? = nil, continueWithout: (() -> Void)? = nil,
                                               onURL: @escaping (String) -> Void) -> some View {
        if let device {
            CameraPhotoInput(
                model: device,
                identity: cameraEvidenceIdentity,
                enabled: enabled,
                frame: frame,
                submitFailed: kind == .photoCheck && model.phase != "submitting" && model.issue != nil,
                judging: kind == .photoCheck && model.phase == "submitting",
                continueWithout: continueWithout,
                hasPrior: !(raw["lastUrl"].text ?? "").isEmpty,
                locked: kind == .photoCheck && raw["passed"].bool == true,
                recordOnly: kind == .photoCheck && (raw["mode"].text ?? "").uppercased() == "RECORD",
                beforeUpload: photoUploadGate,
                consentWorking: photoConsent.working,
                onDirty: { dirty = true },
                onURL: onURL
            )
        } else {
            Section { Label("playkit.camera.gated", systemImage: "camera") }
        }
    }
}
