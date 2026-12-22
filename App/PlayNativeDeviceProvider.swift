import SwiftUI
import UIKit
import CoreLocation
import CoreMotion
import Vision
import CoreImage
import AVFoundation
import PhotosUI

/// OS access remains opt-in. Construction, sheet hosting and supported inspection
/// do not request permissions, start a sensor, or open a camera.
@MainActor @Observable final class PlayNativeDeviceProvider: NSObject, PlayKitFramedPhotoProviding, PlayKitPhotoLibraryProviding, PlayDevicePermissionStateProviding, @preconcurrency CLLocationManagerDelegate {
    let supported: Set<PlayDeviceKind>
    var showingCamera = false
    var showingLibraryPicker = false
    /// Hosts that can present the camera and library sheets, innermost last; only the innermost presents,
    /// since a sheet raised by a view under an open kit sheet dismisses that kit sheet.
    private(set) var sheetHosts: [UUID] = []
    /// QA-093: the host that was on screen when the running capture started. Its camera / library wait ends when that
    /// host leaves; a page covered by a push does not end a capture started on the page pushed over it.
    private var captureHost: UUID?
    private(set) var photoFrame: PlayKitPhotoFrame?
    private(set) var authorizationInFlight = false
    private var cameraGeneration: UInt64 = 0
    var cameraOperationGeneration: UInt64 { cameraGeneration }
    private var cameraReply: CheckedContinuation<Data, Error>?
    private var locationReply: CheckedContinuation<PlayDeviceOutput, Error>?
    private var motionReply: CheckedContinuation<PlayDeviceOutput, Error>?
    private var locationManager: CLLocationManager?
    private var locationGeneration: UInt64 = 0
    private var locationRequestStarted = false
    private var motionManager: CMMotionManager?
    private let makeLocationManager: () -> CLLocationManager
    init(grants: Set<PlayDeviceKind> = [], makeLocationManager: @escaping () -> CLLocationManager = { CLLocationManager() }) {
        self.makeLocationManager = makeLocationManager
        supported = grants.intersection([.photo, .scan, .location, .motion]); super.init()
    }
    func captureLibraryPhoto(context: PlayDeviceContext) async throws -> PlayDeviceOutput {
        guard supported.contains(.photo) else { throw PlayExperienceError.disabled }
        // QA-093: no mounted host means nobody would present the picker; answer now instead of waiting forever.
        guard let host = sheetHosts.last else { throw PlayExperienceError.unsupported }
        guard cameraReply == nil, !authorizationInFlight, UIApplication.shared.applicationState == .active else { throw PlayExperienceError.busy }
        cameraGeneration &+= 1; captureHost = host
        let bytes: Data = try await withCheckedThrowingContinuation { cameraReply = $0; showingLibraryPicker = true }
        return .photo(bytes, mimeType: "image/jpeg")
    }
    func capturePhoto(frame: PlayKitPhotoFrame, context: PlayDeviceContext) async throws -> PlayDeviceOutput {
        guard supported.contains(.photo) else { throw PlayExperienceError.disabled }
        guard cameraReply == nil, !authorizationInFlight else { throw PlayExperienceError.busy }
        photoFrame = frame
        defer { photoFrame = nil }
        return try await capture(.photo, context: context)
    }
    func capture(_ kind: PlayDeviceKind, context: PlayDeviceContext) async throws -> PlayDeviceOutput {
        guard supported.contains(kind) else { throw PlayExperienceError.disabled }
        switch kind {
        case .photo, .scan:
            guard cameraReply == nil, !authorizationInFlight, let host = sheetHosts.last, UIImagePickerController.isSourceTypeAvailable(.camera), UIImagePickerController.isCameraDeviceAvailable(.rear) else { throw PlayExperienceError.unsupported }
            guard let purpose = Bundle.main.object(forInfoDictionaryKey: "NSCameraUsageDescription") as? String, !purpose.isEmpty else { throw PlayExperienceError.disabled }
            // QA-093: the asking host is remembered before the permission prompt, so a page that leaves meanwhile sees it.
            cameraGeneration &+= 1; let generation = cameraGeneration; captureHost = host
            let allowed: Bool
            switch AVCaptureDevice.authorizationStatus(for: .video) {
            case .authorized: allowed = true
            case .notDetermined:
                authorizationInFlight = true
                if await CYPermissionSystemPrompt.precede(.camera) {
                    allowed = await AVCaptureDevice.requestAccess(for: .video)
                } else { allowed = false }
            default: allowed = false
            }
            guard cameraGeneration == generation else { throw CancellationError() }
            authorizationInFlight = false
            guard allowed else { throw PlayExperienceError.disabled }
            guard !Task.isCancelled, UIApplication.shared.applicationState == .active else { throw CancellationError() }
            // The asking host may have left while the permission prompt was up: never open the camera on another page.
            guard sheetHosts.contains(host) else { throw PlayExperienceError.unsupported }
            let bytes: Data = try await withCheckedThrowingContinuation { cameraReply = $0; showingCamera = true }
            if kind == .photo { return .photo(bytes, mimeType: "image/jpeg") }
            let request = VNDetectBarcodesRequest(); request.symbologies = [.qr]
            try VNImageRequestHandler(data: bytes).perform([request])
            guard let code = request.results?.first?.payloadStringValue, !code.isEmpty else { throw PlayExperienceError.invalidAction }
            return .scan(code)
        case .location:
            guard await UsageConsentLocationGate.ensure() else { throw PlayExperienceError.disabled }
            guard locationReply == nil else { throw PlayExperienceError.invalidAction }
            try Task.checkCancellation()
            captureHost = sheetHosts.last
            // OWN-D-07.b: a running play hold already streams fixes; a fresh one answers without a second manager.
            if let held = SessionBackgroundLocationTracker.shared.freshFix(),
               let output = try? Self.locationOutput(held) { return output }
            locationGeneration &+= 1; let generation = locationGeneration
            return try await withTaskCancellationHandler(operation: {
                try await withCheckedThrowingContinuation { reply in
                    locationReply = reply; let manager = makeLocationManager(); locationManager = manager; manager.delegate = self
                    if manager.authorizationStatus == .notDetermined {
                        Task { @MainActor [weak self] in
                            let allowed = await CYPermissionSystemPrompt.precede(.location)
                            guard let self, self.locationGeneration == generation, let manager = self.locationManager else { return }
                            guard allowed else {
                                self.takeLocationReply(manager)?.resume(throwing: PlayExperienceError.disabled)
                                return
                            }
                            manager.requestWhenInUseAuthorization()
                        }
                    }
                    else { requestLocationIfAuthorized(manager) }
                }
            }, onCancel: { [weak self] in
                Task { @MainActor in
                    guard let self, self.locationGeneration == generation, let manager = self.locationManager else { return }
                    self.takeLocationReply(manager)?.resume(throwing: CancellationError())
                }
            })
        case .motion:
            guard motionReply == nil else { throw PlayExperienceError.invalidAction }
            let manager = CMMotionManager()
            guard manager.isAccelerometerAvailable else { throw PlayExperienceError.unsupported }
            motionManager = manager; captureHost = sheetHosts.last
            return try await withCheckedThrowingContinuation { reply in
                motionReply = reply; manager.accelerometerUpdateInterval = 0.1
                manager.startAccelerometerUpdates(to: .main) { [weak self] data, _ in
                    Task { @MainActor in
                        guard let self else { return }
                        self.motionManager?.stopAccelerometerUpdates(); self.motionManager = nil
                        let pending = self.motionReply; self.motionReply = nil
                        if let data { pending?.resume(returning: .sample(.init(x: data.acceleration.x, y: data.acceleration.y, z: data.acceleration.z, timestamp: data.timestamp))) }
                        else { pending?.resume(throwing: PlayExperienceError.unsupported) }
                    }
                }
            }
        default: throw PlayExperienceError.unsupported
        }
    }
    func finishCamera(_ image: UIImage?, generation: UInt64? = nil) {
        if let generation, generation != cameraGeneration { return }
        let reply = cameraReply; cameraReply = nil; showingCamera = false; showingLibraryPicker = false
        if let bytes = image?.jpegData(compressionQuality: 0.9) { reply?.resume(returning: bytes) }
        else { reply?.resume(throwing: CancellationError()) }
    }
    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) { requestLocationIfAuthorized(manager) }
    private func requestLocationIfAuthorized(_ manager: CLLocationManager) {
        guard manager === locationManager, locationReply != nil else { return }
        switch manager.authorizationStatus {
        case .authorizedWhenInUse, .authorizedAlways:
            guard !locationRequestStarted else { return }
            locationRequestStarted = true
            manager.requestLocation()
        case .denied, .restricted: locationManager(manager, didFailWithError: PlayExperienceError.disabled)
        default: break
        }
    }
    /// Take only the current manager's continuation. Queued callbacks from a
    /// cancelled/finished manager must never consume a successor's request.
    private func takeLocationReply(_ manager: CLLocationManager) -> CheckedContinuation<PlayDeviceOutput, Error>? {
        guard manager === locationManager, let reply = locationReply else { return nil }
        locationReply = nil; locationManager = nil; locationRequestStarted = false
        manager.delegate = nil; manager.stopUpdatingLocation()
        return reply
    }
    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let reply = takeLocationReply(manager) else { return }
        do {
            guard let location = locations.last else { throw PlayExperienceError.invalidAction }
            reply.resume(returning: try Self.locationOutput(location))
        } catch { reply.resume(throwing: error) }
    }
    private static func locationOutput(_ location: CLLocation) throws -> PlayDeviceOutput {
        guard location.coordinate.longitude.isFinite, location.coordinate.latitude.isFinite,
              abs(location.coordinate.longitude) <= 180, abs(location.coordinate.latitude) <= 90 else { throw PlayExperienceError.invalidAction }
        try PlayLocationMeasurement.validate(accuracyMeters: location.horizontalAccuracy, measuredAt: location.timestamp)
        // CoreLocation is WGS84. Never relabel it GCJ02 or award local arrival.
        return .location(location.coordinate.longitude, location.coordinate.latitude, coordinateSystem: "WGS84", accuracyMeters: location.horizontalAccuracy, measuredAt: location.timestamp)
    }
    func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        takeLocationReply(manager)?.resume(throwing: error)
    }
    func enterSheetHost(_ id: UUID) { sheetHosts.removeAll { $0 == id }; sheetHosts.append(id) }
    /// A camera / library wait ends with the host it started on, and when no host is left: it would never end otherwise.
    func leaveSheetHost(_ id: UUID) {
        sheetHosts.removeAll { $0 == id }
        if cameraReply != nil, captureHost == id || sheetHosts.isEmpty { finishCamera(nil) }
    }
    func presentsSheets(_ id: UUID) -> Bool { sheetHosts.last == id }
    /// QA-093: true while device work started on another host that is still mounted, such as the page just pushed
    /// over `id`: a camera / library wait, its permission prompt, or this provider's own location / motion read.
    /// A page that leaves then keeps that work running instead of cancelling it. A location fix that goes through
    /// `RuntimePlayDeviceProvider.location` does not pass through here, so this check does not see it.
    func runsCaptureForAnotherHost(_ id: UUID) -> Bool {
        guard let captureHost, captureHost != id, sheetHosts.contains(captureHost) else { return false }
        return cameraReply != nil || authorizationInFlight || locationReply != nil || motionReply != nil
    }
    func cancel() {
        cameraGeneration &+= 1; authorizationInFlight = false
        finishCamera(nil)
        if let manager = locationManager { takeLocationReply(manager)?.resume(throwing: CancellationError()) }
        motionManager?.stopAccelerometerUpdates(); motionManager = nil
        let motion = motionReply; motionReply = nil; motion?.resume(throwing: CancellationError())
    }
}

extension PlayDeviceCaptureCoordinator {
    /// QA-093: the native provider this coordinator's camera / library captures wait on, found from the coordinator itself.
    var nativeDeviceHost: PlayNativeDeviceProvider? {
        if let runtime = deviceProvider as? RuntimePlayDeviceProvider { return runtime.nativeProvider }
        return deviceProvider as? PlayNativeDeviceProvider
    }
}

private struct PlayNativeDeviceHostKey: EnvironmentKey { static let defaultValue: PlayNativeDeviceProvider? = nil }
extension EnvironmentValues {
    var playNativeDeviceHost: PlayNativeDeviceProvider? {
        get { self[PlayNativeDeviceHostKey.self] }
        set { self[PlayNativeDeviceHostKey.self] = newValue }
    }
}

/// Camera and library sheets for `PlayNativeDeviceProvider`, presented by the innermost mounted host.
/// QA-093: mount it on the screen that asks (the page itself, or the kit sheet over it) with a provider handed to that
/// screen (`PlayDeviceCaptureCoordinator.nativeDeviceHost`): a pushed page does not get the environment of the page under it.
@MainActor struct PlayNativeDeviceSheets: ViewModifier {
    let provider: PlayNativeDeviceProvider?
    /// Device work to end when this screen leaves. It is skipped while a capture started on another mounted host
    /// (a page pushed over this one) is running, since the covered page leaves after the pushed page appeared.
    var onLeave: (@MainActor () -> Void)? = nil
    @State private var host = UUID()

    func body(content: Content) -> some View {
        if let provider {
            content
                .environment(\.playNativeDeviceHost, provider)
                .cySheet(isPresented: Binding(get: { provider.showingCamera && provider.presentsSheets(host) }, set: { if !$0 { provider.cancel() } })) {
                    PlayNativeCameraSheet(provider: provider).ignoresSafeArea().cySheet(detents: [.large])
                }
                .cySheet(isPresented: Binding(get: { provider.showingLibraryPicker && provider.presentsSheets(host) }, set: { if !$0 { provider.cancel() } })) {
                    PlayKitNativePhotoLibrarySheet(provider: provider).cySheet(detents: [.large])
                }
                .onAppear { provider.enterSheetHost(host) }
                .onDisappear {
                    provider.leaveSheetHost(host)
                    if let onLeave, !provider.runsCaptureForAnotherHost(host) { onLeave() }
                }
        } else {
            content.onDisappear { onLeave?() }
        }
    }
}

@MainActor struct PlayNativeCameraSheet: UIViewControllerRepresentable {
    let provider: PlayNativeDeviceProvider
    func makeCoordinator() -> Coordinator { Coordinator(provider) }
    func makeUIViewController(context: Context) -> UIImagePickerController {
        let picker = UIImagePickerController(); picker.sourceType = .camera
        picker.cameraDevice = .rear; picker.mediaTypes = ["public.image"]; picker.delegate = context.coordinator
        context.coordinator.installFrame(provider.photoFrame, in: picker)
        return picker
    }
    func updateUIViewController(_ controller: UIImagePickerController, context: Context) {}
    final class Coordinator: NSObject, UIImagePickerControllerDelegate, UINavigationControllerDelegate {
        let provider: PlayNativeDeviceProvider
        let generation: UInt64
        private var frameHost: UIHostingController<PlayKitViewfinderFrame>?
        func installFrame(_ frame: PlayKitPhotoFrame?, in picker: UIImagePickerController) {
            guard let frame else { return }
            let host = UIHostingController(rootView: PlayKitViewfinderFrame(frame: frame))
            host.overrideUserInterfaceStyle = .dark // §3: the viewfinder guide is player domain (dark-only).
            host.view.backgroundColor = .clear; host.view.isUserInteractionEnabled = false
            host.view.frame = picker.view.bounds; host.view.autoresizingMask = [.flexibleWidth, .flexibleHeight]
            frameHost = host; picker.cameraOverlayView = host.view
            // Camera output remains UIImagePickerController.originalImage. The guide
            // is never burned into, uploaded with, or scored as part of the photo.
        }
        init(_ provider: PlayNativeDeviceProvider) { self.provider = provider; generation = provider.cameraOperationGeneration }
        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) { provider.finishCamera(nil, generation: generation) }
        func imagePickerController(_ picker: UIImagePickerController, didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]) {
            provider.finishCamera(info[.originalImage] as? UIImage, generation: generation)
        }
    }
}

/// Source filter_shot_camera.dart transforms actual pixels, not just the preview.
@MainActor enum PlayNativePhotoFilter {
    static func render(_ bytes: Data, style: PlayPhotoFilter) throws -> Data {
        guard let original = UIImage(data: bytes), original.size.width > 0, original.size.height > 0,
              original.size.width * original.size.height <= 24_000_000 else { throw PlayExperienceError.invalidAction }
        let format = UIGraphicsImageRendererFormat(); format.scale = 1; format.opaque = true
        let bounds = CGRect(origin: .zero, size: original.size)
        // Normalize UIImage orientation before source-strip cropping and filtering.
        let normalized = UIGraphicsImageRenderer(size: original.size, format: format).image { _ in original.draw(in: bounds) }
        guard let sourceCG = normalized.cgImage else { throw PlayExperienceError.invalidAction }
        var nightImage: UIImage?
        if style == .nightVision {
            guard let filter = CIFilter(name: "CIColorMatrix") else { throw PlayExperienceError.unsupported }
            filter.setValue(CIImage(cgImage: sourceCG), forKey: kCIInputImageKey)
            filter.setValue(CIVector(x: 0.05, y: 0.10, z: 0.02, w: 0), forKey: "inputRVector")
            filter.setValue(CIVector(x: 0.28, y: 0.68, z: 0.18, w: 0), forKey: "inputGVector")
            filter.setValue(CIVector(x: 0.04, y: 0.15, z: 0.04, w: 0), forKey: "inputBVector")
            filter.setValue(CIVector(x: 0, y: 18.0 / 255, z: 0, w: 0), forKey: "inputBiasVector")
            guard let result = filter.outputImage, let cg = CIContext().createCGImage(result, from: result.extent) else { throw PlayExperienceError.invalidAction }
            nightImage = UIImage(cgImage: cg)
        }
        let output = UIGraphicsImageRenderer(size: original.size, format: format).image { renderer in
            let context = renderer.cgContext
            switch style {
            case .nightVision:
                nightImage?.draw(in: bounds)
                let step = max(3, bounds.height / 180)
                context.setStrokeColor(UIColor(red: 124.0/255, green: 1, blue: 138.0/255, alpha: 0.20).cgColor)
                context.setLineWidth(max(1, step / 3))
                for y in stride(from: CGFloat.zero, to: bounds.height, by: step) { context.move(to: CGPoint(x: 0, y: y)); context.addLine(to: CGPoint(x: bounds.width, y: y)) }
                context.strokePath()
            case .petPOV:
                for strip in 0..<72 {
                    let t = Double(strip) / 71, crop = bounds.width * CGFloat(min(0.28, 0.05 + 0.20 * pow(abs(t - 0.18), 1.65)))
                    let source = CGRect(x: crop, y: CGFloat(strip) * bounds.height / 72, width: bounds.width - crop * 2, height: bounds.height / 72 + 1)
                    let destination = CGRect(x: 0, y: CGFloat(strip) * bounds.height / 72, width: bounds.width, height: bounds.height / 72 + 1)
                    if let cropped = sourceCG.cropping(to: source) { UIImage(cgImage: cropped).draw(in: destination) }
                }
                if let gradient = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: [UIColor.black.withAlphaComponent(0).cgColor, UIColor.black.withAlphaComponent(0.54).cgColor] as CFArray, locations: [0, 1]) {
                    context.drawLinearGradient(gradient, start: CGPoint(x: 0, y: bounds.height * 0.48), end: CGPoint(x: 0, y: bounds.height), options: [])
                }
                let inset = max(4, min(bounds.width, bounds.height) * 0.05)
                UIColor(red: 1, green: 182.0/255, blue: 210.0/255, alpha: 1).setStroke()
                let frame = UIBezierPath(roundedRect: bounds.insetBy(dx: inset, dy: inset), cornerRadius: inset * 0.7)
                frame.lineWidth = max(2, min(bounds.width, bounds.height) * 0.018); frame.stroke()
            }
        }
        guard let png = output.pngData() else { throw PlayExperienceError.invalidAction }; return png
    }
}
