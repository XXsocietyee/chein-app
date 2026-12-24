import AVFoundation
import Combine
import Foundation
import SwiftUI
import UIKit
import L03RoamLive
#if canImport(QuestifyCore)
import QuestifyCore
#endif

/// The engines behind the native place page's photo and scanner covers (CheinUI `L03PhotoCapturePage`,
/// `L03ScannerPage`, std-poi-parts-1224). The module draws the frame, the states and the words; the app keeps what the
/// old views did underneath:
/// - photo: the scoped uploader of `makeChallengePOIPhotoUploader` (`api/common/uploadOSS`), the stamp camera
///   `RoamNativeStampCamera` (4:5 crop, 1600 × 2000 at most, metadata stripped, `RetainedSelectedImage` limits) and the
///   same camera prompts (`CYPermissionSystemPrompt`, then the system's), as `ChallengePOIPhotoCapture`;
/// - scanner: the `NativeQRScanner` session and camera (`QRScannerSession`, `QRScannerCamera`, VisionKit), plus the torch.

/// One photo of a check-in: kept after the shot, uploaded (again after a failure) until 重拍 drops it.
@MainActor final class L03PhotoEngineLive: L03PhotoEngine {
    private let uploader: any RetainedImageUploading
    private var picture: RetainedSelectedImage?
    private var previewImage: UIImage?

    init(uploader: any RetainedImageUploading) {
        self.uploader = uploader
        super.init()
    }

    override func cameraAccess() async -> L03CameraAccess {
        guard uploader.isConfigured, uploader.scope != nil,
              UIImagePickerController.isSourceTypeAvailable(.camera) else { return .unavailable }
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized:
            return .granted
        case .denied, .restricted:
            return .denied
        case .notDetermined:
            guard await CYPermissionSystemPrompt.precede(.camera) else { return .declined }
            return await AVCaptureDevice.requestAccess(for: .video) ? .granted : .denied
        @unknown default:
            return .unavailable
        }
    }

    override func camera(finished: @escaping (L03ShotResult) -> Void) -> AnyView? {
        AnyView(RoamNativeStampCamera { [weak self] result in
            switch result {
            case .success(let image?):
                self?.keep(image)
                finished(.taken)
            case .success(nil):
                finished(.cancelled)
            case .failure:
                finished(.failed)
            }
        })
    }

    override var preview: AnyView? {
        previewImage.map { AnyView(Image(uiImage: $0).resizable().scaledToFill()) }
    }

    override func upload() async -> L03PhotoUpload {
        guard let picture, let scope = uploader.scope else { return .failed }
        do {
            let uploaded: RetainedUploadedImage = try await uploader.upload(RetainedImageUploadReview(scope: scope, selection: picture))
            return .uploaded(uploaded.url.absoluteString)
        } catch {
            return .failed
        }
    }

    override func discard() {
        picture = nil
        previewImage = nil
        objectWillChange.send()
    }

    override func openSettings() {
        guard let url = URL(string: UIApplication.openSettingsURLString) else { return }
        UIApplication.shared.open(url)
    }

    private func keep(_ image: RetainedSelectedImage) {
        picture = image
        previewImage = UIImage(data: image.jpeg)
        objectWillChange.send()
    }
}

/// The `NativeQRScanner` session behind the module's scanner frame; every change of the session is one redraw.
@MainActor final class L03ScanEngineLive: L03ScanEngine {
    private let session: QRScannerSession
    private var changes: AnyCancellable?

    init(session: QRScannerSession) {
        self.session = session
        super.init()
        changes = session.objectWillChange.sink { [weak self] _ in
            // `objectWillChange` fires before the value changes: read it on the next turn.
            Task { @MainActor [weak self] in self?.publish() }
        }
        publish()
    }

    private func publish() {
        let next = Self.phase(session.status, active: session.isActive)
        if next != phase {
            phase = next
        } else {
            // A new attempt keeps the phase but needs a new camera.
            objectWillChange.send()
        }
    }

    private static func phase(_ status: QRScannerSession.Status, active: Bool) -> L03ScanPhase {
        switch status {
        case .checking: return .checking
        case .permissionRequired: return .askPermission
        case .requestingPermission: return .requesting
        case .denied: return .denied
        case .restricted: return .restricted
        case .unsupported: return .unsupported
        case .misconfigured: return .misconfigured
        case .unavailable: return .unavailable
        case .ready: return active ? .ready : .paused
        case .finished: return .finished
        }
    }

    override func begin(active: Bool) { session.begin(isActive: active) }

    override func setActive(_ active: Bool) { session.setActive(active) }

    override func end() {
        _ = setTorch(false)
        session.end()
    }

    override func requestPermission() { session.requestPermission() }

    override func retry() { session.retry() }

    override func resume() { session.resume() }

    override func camera(onCode: @escaping (String) -> Void) -> AnyView? {
        // This attempt's identity, so a late callback of a controller being taken down delivers nothing.
        let attempt = session.attempt
        return AnyView(
            QRScannerCamera(
                onPayload: { [weak self] payload in
                    guard let self, let accepted = self.session.accept(payload, attempt: attempt) else { return }
                    onCode(accepted)
                },
                onUnavailable: { [weak self] in self?.session.scannerBecameUnavailable(attempt: attempt) }
            )
            .id(attempt)
        )
    }

    override var torchAvailable: Bool { AVCaptureDevice.default(for: .video)?.hasTorch == true }

    override func setTorch(_ on: Bool) -> Bool {
        guard let device = AVCaptureDevice.default(for: .video), device.hasTorch else { return false }
        if !on, device.torchMode == .off { return true }
        do {
            try device.lockForConfiguration()
            defer { device.unlockForConfiguration() }
            if on {
                guard device.isTorchAvailable else { return false }
                try device.setTorchModeOn(level: AVCaptureDevice.maxAvailableTorchLevel)
            } else {
                device.torchMode = .off
            }
            return true
        } catch {
            return false
        }
    }

    override func openSettings() {
        // This fixed system URL is unrelated to any scanned content.
        guard let url = URL(string: UIApplication.openSettingsURLString) else { return }
        UIApplication.shared.open(url)
    }
}
