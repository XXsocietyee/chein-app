import SwiftUI
import UIKit
import AVFoundation
import PhotosUI

/// Shutter-independent framing: loading failure removes only the guide. Native
/// camera controls and the original captured pixels remain untouched.
@MainActor struct PlayKitViewfinderFrame: View {
    let frame: PlayKitPhotoFrame
    var body: some View {
        AsyncImage(url: frame.imageURL) { phase in
            if let image = phase.image { image.resizable().scaledToFit().opacity(frame.opacity) }
            else { Color.clear }
        }.padding(.horizontal, 16).allowsHitTesting(false).accessibilityHidden(true)
            // MP `pcv__tip`: 「{title || 这一景} —— 把它套进轮廓里」 in a glass pill near the top of the viewfinder.
            .overlay(alignment: .top) {
                let name = frame.title.trimmingCharacters(in: .whitespacesAndNewlines)
                Group {
                    if name.isEmpty { Text("playkit.photo.frameTip.scene") } else { Text("playkit.photo.frameTip \(name)") }
                }
                .font(.footnote)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 16).padding(.vertical, 8)
                .cyGlass(in: Capsule())
                .frame(maxWidth: 320)
                .padding(.top, 96)
                .allowsHitTesting(false)
            }
    }
}

@MainActor struct PlayKitCameraOverlayButton: View {
    let overlay: PlayKitScanOverlay; let identity: String
    @Environment(\.locale) private var locale
    let cameraEnabled: Bool; let active: Bool
    /// MP scan 显形: once the code is confirmed the overlay comes up by itself. Only when the camera is already
    /// allowed (no purpose dialog or system prompt is skipped); otherwise the button below stays the way in.
    var autoOpen = false
    @State private var purpose = false
    /// Set by the purpose prompt; authorizing (which opens the camera sheet) waits until the prompt has closed.
    @State private var pendingAuthorize = false
    @State private var authorizing = false
    @State private var showing = false
    @State private var failed = false
    @State private var denied = false
    @State private var generation = UUID()
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.openURL) private var openURL
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Button("playkitCamera.openOverlay") { purpose = true }.buttonStyle(.cy()).disabled(!cameraEnabled || !active || authorizing)
            Text("playkitCamera.screenSpaceOnly").cyText(.bodyCompact).foregroundStyle(.secondary)
            if !cameraEnabled { Text("playkitCamera.configGate").cyText(.bodyCompact) }
            if failed { Text("playkitCamera.failedFallback").cyText(.bodyCompact) }
            if denied {
                Button(action: openCameraSettings) { Text("scanner.openSettings") }
                    .buttonStyle(.cy(.secondary))
                    .accessibilityIdentifier("playkit.camera.openSettings")
                    .accessibilityLabel(Text("scanner.openSettings"))
                    .accessibilityValue(Text("scanner.openSettings"))
                    .accessibilityHint(Text("playkitCamera.screenSpaceOnly"))
            }
            if authorizing { ProgressView("playkitCamera.authorizing") }
        }
        // Liquid Dark: the camera permission explainer is the full-screen prompt (std-refs, ref 1688).
        .cyRevolutFullScreenPrompt(
            isPresented: $purpose,
            systemImage: "camera.viewfinder",
            title: appLocalized("playkitCamera.purpose", locale: locale),
            subtitle: appLocalized("playkitCamera.overlayPurpose", locale: locale),
            primaryTitle: appLocalized("playkitCamera.openOverlay", locale: locale),
            secondaryTitle: appLocalized("playkit.cancel", locale: locale),
            // A second presentation cannot start while the prompt's cover is closing.
            onDismiss: {
                guard pendingAuthorize else { return }
                pendingAuthorize = false
                authorize()
            },
            onPrimary: {
                pendingAuthorize = true
                purpose = false
            },
            onSecondary: { purpose = false }
        )
        .cySheet(isPresented: $showing) {
            // Full-height camera sheet: grabber + the 48 pt glass ✕ (std-refs §1, the only chrome allowed here).
            ZStack(alignment: .topTrailing) {
                PlayKitCameraOverlaySurface(overlay: overlay).ignoresSafeArea()
                CYCircleButton.close { showing = false }
                    .padding(CYDS.Space.pageX)
            }
            .privacySensitive()
            .presentationDetents([.large])
            .presentationDragIndicator(.visible)
            .preferredColorScheme(.dark)
        }
        .onAppear {
            if autoOpen, cameraEnabled, active, scenePhase == .active,
               AVCaptureDevice.authorizationStatus(for: .video) == .authorized { authorize() }
        }
        .onChange(of: identity) { _, _ in cancel() }
        .onChange(of: active) { _, value in if !value { cancel() } }
        .onChange(of: scenePhase) { _, value in
            if value == .background || (value != .active && !authorizing) { cancel() }
        }
        .onDisappear { if !showing { cancel() } }
    }
    private func authorize() {
        guard cameraEnabled, active, !authorizing,
              UIImagePickerController.isSourceTypeAvailable(.camera), UIImagePickerController.isCameraDeviceAvailable(.rear),
              let purpose = Bundle.main.object(forInfoDictionaryKey: "NSCameraUsageDescription") as? String, !purpose.isEmpty else { failed = true; return }
        generation = UUID(); let token = generation; authorizing = true; failed = false; denied = false
        Task {
            let allowed: Bool
            var declinedPrimer = false
            switch AVCaptureDevice.authorizationStatus(for: .video) {
            case .authorized: allowed = true
            case .notDetermined:
                if await CYPermissionSystemPrompt.precede(.camera) {
                    allowed = await AVCaptureDevice.requestAccess(for: .video)
                } else { allowed = false; declinedPrimer = true }
            case .denied, .restricted: allowed = false; denied = true
            default: allowed = false
            }
            guard generation == token else { return }
            authorizing = false
            if denied { return }
            guard allowed, active, scenePhase == .active, !Task.isCancelled else {
                if declinedPrimer { return }
                let status = AVCaptureDevice.authorizationStatus(for: .video)
                if status == .denied || status == .restricted { denied = true } else { failed = true }
                return
            }
            showing = true
        }
    }
    private func openCameraSettings() {
        if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
    }
    private func cancel() { generation = UUID(); authorizing = false; purpose = false; showing = false }
}

/// A screen-space camera overlay, explicitly distinct from spatial AR. The source
/// overlayScale controls image width. No shutter, QR submission or reward action.
@MainActor private struct PlayKitCameraOverlaySurface: UIViewControllerRepresentable {
    let overlay: PlayKitScanOverlay
    func makeCoordinator() -> Coordinator { Coordinator() }
    func makeUIViewController(context: Context) -> UIImagePickerController {
        let camera = UIImagePickerController(); camera.sourceType = .camera; camera.cameraDevice = .rear
        camera.showsCameraControls = false; camera.isModalInPresentation = true
        let host = UIHostingController(rootView: OverlayContent(overlay: overlay))
        host.overrideUserInterfaceStyle = .dark // player domain is dark-only (v3 §3)
        host.view.backgroundColor = .clear; host.view.isUserInteractionEnabled = false
        host.view.frame = camera.view.bounds; host.view.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        context.coordinator.host = host; camera.cameraOverlayView = host.view
        return camera
    }
    func updateUIViewController(_ controller: UIImagePickerController, context: Context) {}
    static func dismantleUIViewController(_ controller: UIImagePickerController, coordinator: Coordinator) {
        controller.cameraOverlayView = nil; coordinator.host = nil
    }
    final class Coordinator { var host: UIHostingController<OverlayContent>? }
    struct OverlayContent: View {
        let overlay: PlayKitScanOverlay
        var body: some View {
            GeometryReader { geometry in
                VStack(spacing: 20) {
                    Spacer()
                    AsyncImage(url: overlay.imageURL) { phase in
                        if let image = phase.image { image.resizable().scaledToFit() }
                        else if phase.error != nil { Text("playkit.imageUnavailable").padding().cyGlass(in: Rectangle()) }
                        else { ProgressView("playkit.imageLoading") }
                    }.frame(width: geometry.size.width * CGFloat(overlay.widthFraction), height: geometry.size.height * 0.55)
                    if !overlay.reply.isEmpty { Text(verbatim: overlay.reply).padding().cyGlass(in: RoundedRectangle(cornerRadius: CYRadius.card)) }
                    Spacer()
                }.frame(maxWidth: .infinity).padding(.vertical, 60)
            }.allowsHitTesting(false)
        }
    }
}

/// System photo selection grants access only to the user-selected image. No
/// broad photo-library authorization or persistent media access is requested.
@MainActor struct PlayKitNativePhotoLibrarySheet: UIViewControllerRepresentable {
    let provider: PlayNativeDeviceProvider
    func makeCoordinator() -> Coordinator { Coordinator(provider: provider) }
    func makeUIViewController(context: Context) -> PHPickerViewController {
        var configuration = PHPickerConfiguration(); configuration.selectionLimit = 1
        configuration.filter = .images; configuration.preferredAssetRepresentationMode = .compatible
        let picker = PHPickerViewController(configuration: configuration); picker.delegate = context.coordinator; return picker
    }
    func updateUIViewController(_ controller: PHPickerViewController, context: Context) {}
    final class Coordinator: NSObject, PHPickerViewControllerDelegate {
        let provider: PlayNativeDeviceProvider; let generation: UInt64
        init(provider: PlayNativeDeviceProvider) { self.provider = provider; generation = provider.cameraOperationGeneration }
        func picker(_ picker: PHPickerViewController, didFinishPicking results: [PHPickerResult]) {
            guard let selected = results.first, selected.itemProvider.canLoadObject(ofClass: UIImage.self) else {
                provider.finishCamera(nil, generation: generation); return
            }
            let provider = provider, generation = generation
            selected.itemProvider.loadObject(ofClass: UIImage.self) { value, _ in
                Task { @MainActor in provider.finishCamera(value as? UIImage, generation: generation) }
            }
        }
    }
}
