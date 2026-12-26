import SwiftUI
import UIKit
import AVFoundation
import ARKit
import RealityKit
import Combine
import simd

/// What the page offers after the server confirmed the scan: the AR button, one short line in its place, or nothing.
/// The revealed picture is on the page in every case, and nothing here counts for the stop.
enum PlayKitSpatialOffer: Equatable {
    /// The segment is no confirmed 显形 (another reply kind, or not scanned yet).
    case hidden
    /// AR can be opened; the line is the last try's reason, if any.
    case button(PlayKitSpatialError?)
    /// AR cannot run here, so there is no button that would do nothing.
    case line(PlayKitSpatialError)

    static func of(segment: PlayWireValue, approval: PlayKitSpatialApproval, deviceSupported: Bool,
                   failedThisVisit: Bool, issue: PlayKitSpatialError?) -> PlayKitSpatialOffer {
        do { _ = try PlayKitSpatialRequest(segment: segment, approval: approval) }
        catch {
            let reason = error as? PlayKitSpatialError ?? .assetUnavailable
            return reason == .unvalidatedScan ? .hidden : .line(reason)
        }
        guard deviceSupported else { return .line(.deviceUnavailable) }
        if failedThisVisit { return .line(issue ?? .interrupted) }
        // Only Settings can change a refusal; its button stands under the line.
        if issue == .permissionDenied { return .line(.permissionDenied) }
        return .button(issue)
    }
}

@MainActor struct PlayKitSpatialRevealButton: View {
    let segment: PlayWireValue; let approval: PlayKitSpatialApproval
    let identity: String; let active: Bool
    @State private var purpose = false
    @State private var working = false
    @State private var authorizing = false
    @State private var generation = UUID()
    @State private var loadTask: Task<Void, Never>?
    @State private var issue: PlayKitSpatialError?
    @State private var prepared: Prepared?
    @State private var failedThisVisit = false
    /// The artwork was placed in this AR visit; the success haptic waits until the camera cover has closed (§3.9).
    @State private var placedInSession = false
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.openURL) private var openURL
    @Environment(\.locale) private var locale
    private var configuration: PlayKitSpatialRequest? { try? .init(segment: segment, approval: approval) }
    private var offer: PlayKitSpatialOffer {
        .of(segment: segment, approval: approval, deviceSupported: ARWorldTrackingConfiguration.isSupported,
            failedThisVisit: failedThisVisit, issue: issue)
    }
    @ViewBuilder var body: some View {
        if offer != .hidden { reveal }
    }
    private var reveal: some View {
        VStack(alignment: .leading, spacing: 10) {
            switch offer {
            case .hidden: EmptyView()
            case .button(let reason):
                CYPillButton("playkitSpatial.open") { purpose = true }
                    .disabled(!active || working)
                    .accessibilityIdentifier("playkit.spatial.open")
                if let reason { line(reason) }
            case .line(let reason): line(reason)
            }
            if offer == .line(.permissionDenied) {
                Button(action: openCameraSettings) { Text("scanner.openSettings") }
                    .buttonStyle(.cy(.secondary))
                    .accessibilityIdentifier("playkit.spatial.openSettings")
                    .accessibilityLabel(Text("scanner.openSettings"))
                    .accessibilityValue(Text("playkitSpatial.error.permissionDenied"))
                    .accessibilityHint(Text("playkitSpatial.purposeDetail"))
            }
            if working { CYSkeleton(label: "playkitSpatial.loading") }
        }
        .cyRevolutConfirmModal(
            isPresented: $purpose,
            title: appLocalized("playkitSpatial.purpose", locale: locale),
            message: appLocalized("playkitSpatial.purposeDetail", locale: locale),
            primaryTitle: appLocalized("playkitSpatial.open", locale: locale),
            secondaryTitle: appLocalized("playkit.cancel", locale: locale),
            onPrimary: {
                purpose = false
                prepare()
            },
            onSecondary: {
                purpose = false
            }
        )
        .cyFullScreenCover(item: $prepared, onDismiss: {
            // NATIVE-RULES §3.9: no haptics while the camera runs. The cover is gone, so the AR session has ended.
            guard placedInSession else { return }
            placedInSession = false
            CYHaptics.success.play()
        }) { item in
            PlayKitSpatialSurfaceHost(prepared: item, reduceMotion: reduceMotion, close: { prepared = nil }, fallback: {
                prepared = nil; failedThisVisit = true; issue = .interrupted
            }, onPlaced: { placedInSession = true }, choosePicture: { prepared = nil }, interrupted: { prepared = nil }).privacySensitive()
        }
        .onChange(of: identity) { _, _ in cancel(); failedThisVisit = false; issue = nil }
        .onChange(of: active) { _, value in if !value { cancel() } }
        .onChange(of: scenePhase) { _, value in if value == .background || (value != .active && !authorizing) { cancel() } }
        .onDisappear { if prepared == nil { cancel() } }
    }
    private func line(_ reason: PlayKitSpatialError) -> some View {
        Text(LocalizedStringKey("playkitSpatial.error." + reason.rawValue)).cyText(.bodyCompact)
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityIdentifier("playkit.spatial.line")
    }
    private func prepare() {
        guard active, !working, !failedThisVisit, let configuration, ARWorldTrackingConfiguration.isSupported,
              let purpose = Bundle.main.object(forInfoDictionaryKey: "NSCameraUsageDescription") as? String, !purpose.isEmpty else { return }
        generation = UUID(); let token = generation; working = true; issue = nil; placedInSession = false
        loadTask = Task {
            do {
                let image = try await PlayKitSpatialAssets.loadImage(configuration.imageURL, approvedHosts: approval.artworkHosts)
                let model: Entity?
                if let url = configuration.modelURL { model = try await PlayKitRealityModel.load(url, approvedHosts: approval.modelHosts) }
                else { model = nil }
                let marker: UIImage?
                if let url = configuration.markerURL { marker = try await PlayKitSpatialAssets.loadImage(url, approvedHosts: approval.artworkHosts) }
                else { marker = nil }
                guard token == generation, !Task.isCancelled else { return }
                let allowed = await PlayKitSpatialCamera.authorize { authorizing = $0 }
                guard token == generation else { return }; authorizing = false
                guard allowed else {
                    working = false
                    let status = AVCaptureDevice.authorizationStatus(for: .video)
                    if status == .denied || status == .restricted { issue = .permissionDenied }
                    return
                }
                guard UIApplication.shared.applicationState == .active, !Task.isCancelled else { throw PlayKitSpatialError.interrupted }
                working = false; prepared = Prepared(request: configuration, image: image, marker: marker, model: model, title: scanTitle)
            } catch {
                guard token == generation else { return }
                working = false; authorizing = false; issue = error as? PlayKitSpatialError ?? .assetUnavailable
            }
        }
    }
    /// MP `sc__pill-t`: the scan's `titleText` (the server title, else 扫描这一站的二维码) heads the AR view.
    private var scanTitle: String {
        segment["title"].text?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
    }
    private func cancel() { generation = UUID(); loadTask?.cancel(); loadTask = nil; working = false; authorizing = false; prepared = nil; purpose = false }
    private func openCameraSettings() {
        if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
    }
    struct Prepared: Identifiable {
        let id = UUID(); let request: PlayKitSpatialRequest; let image: UIImage; let marker: UIImage?; let model: Entity?
        var title = ""
    }
}

/// The camera grant for AR: the app's own pre-prompt, then the system one.
@MainActor enum PlayKitSpatialCamera {
    static func authorize(_ asking: (Bool) -> Void) async -> Bool {
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized: return true
        case .notDetermined:
            asking(true)
            defer { asking(false) }
            guard await CYPermissionSystemPrompt.precede(.camera) else { return false }
            return await AVCaptureDevice.requestAccess(for: .video)
        default: return false
        }
    }
}

/// Apple Store "Placing an object" chrome: × top-left, title pill top-centre, 改成叠图 top-right; the system coaching
/// overlay while ARKit gets its bearings, then one status pill at the bottom.
@MainActor struct PlayKitSpatialSurfaceHost: View {
    let prepared: PlayKitSpatialRevealButton.Prepared; let reduceMotion: Bool
    let close: () -> Void; let fallback: () -> Void
    /// The creator's 在 AR 里试放 never falls back on its own: there is no overlay to fall back to.
    var givesUp = true
    /// Told once the artwork is placed. The host plays no haptic while the camera runs (NATIVE-RULES §3.9).
    var onPlaced: (() -> Void)? = nil
    /// 改成叠图 is the player's choice, not a failure: back to the picture, and AR can be opened again. Nil uses `fallback`.
    var choosePicture: (() -> Void)? = nil
    /// A call or the app switcher stopped the camera. That is no failure either: AR can be opened again. Nil uses `fallback`.
    var interrupted: (() -> Void)? = nil
    @State private var phase = PlayKitSpatialPlacement.Phase.searching
    @State private var coaching = true
    @State private var limited: String?
    var body: some View {
        ZStack {
            PlayKitARSurface(prepared: prepared, reduceMotion: reduceMotion, onPhase: { phase = $0 },
                             onCoaching: { coaching = $0 }, onLimited: { limited = $0 }, onFailure: fallback, onInterrupted: interrupted ?? fallback)
                .ignoresSafeArea()
            VStack(spacing: CYDS.Space.x3) {
                topBar
                if let limited, !coaching {
                    Text(LocalizedStringKey(limited)).cyText(.caption, weight: .semibold).foregroundStyle(CYDS.Tone.text)
                        .padding(.horizontal, CYDS.Space.x3).padding(.vertical, CYDS.Space.x2)
                        .cyGlass(in: Capsule())
                        .transition(.opacity)
                        .accessibilityIdentifier("playkit.spatial.limited")
                }
                Spacer()
                if !coaching || phase == .placed {
                    statusCard
                        .transition(reduceMotion ? .opacity : .move(edge: .bottom).combined(with: .opacity))
                }
            }
            .padding(.horizontal, CYDS.Space.pageX)
            .padding(.vertical, CYDS.Space.x2)
        }
        .cyPlainPlayer()
        .cyMotion(.smooth, value: phase)
        .cyMotion(.smooth, value: coaching)
        .onChange(of: phase) { (_: PlayKitSpatialPlacement.Phase, next: PlayKitSpatialPlacement.Phase) in
            if next == .placed { onPlaced?() }
        }
        .task {
            // MP `AR_GIVE_UP_MS`: 15 s without a placement falls back to the screen overlay.
            guard givesUp else { return }
            do { try await Task.sleep(for: .seconds(15)) } catch { return }
            if phase != .placed { fallback() }
        }
    }

    private var topBar: some View {
        HStack(spacing: CYDS.Space.x2) {
            CYGlassIconButton.close(action: close).accessibilityIdentifier("playkit.spatial.close")
            Spacer(minLength: CYDS.Space.x2)
            // MP `sc__pill-t`: the scan title (default 扫描这一站的二维码), not a separate AR name.
            (prepared.title.isEmpty ? Text("playkit.scan.title") : Text(verbatim: prepared.title))
                // Large text wraps to a second line instead of cutting the scan title.
                .cyText(.caption, weight: .semibold).foregroundStyle(CYDS.Tone.text).lineLimit(2)
                .multilineTextAlignment(.center)
                .padding(.horizontal, CYDS.Space.x3).padding(.vertical, CYDS.Space.x2)
                .cyGlass(in: Capsule())
                .accessibilityAddTraits(.isHeader)
            Spacer(minLength: CYDS.Space.x2)
            if givesUp {
                Button(action: choosePicture ?? fallback) {
                    Text("playkitSpatial.fallback").cyText(.caption, weight: .semibold).foregroundStyle(CYDS.Tone.text)
                        .padding(.horizontal, CYDS.Space.x3).padding(.vertical, CYDS.Space.x2)
                        .cyGlass(in: Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Text("playkitSpatial.fallback.a11y"))
                .accessibilityIdentifier("playkit.spatial.fallback")
            } else {
                Color.clear.frame(width: CYDS.Size.touch, height: CYDS.Size.touch)
            }
        }
    }

    private var statusCard: some View {
        let shape = RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous)
        return HStack(spacing: CYDS.Space.x3) {
            if phase != .placed, prepared.request.mode == .marker, let marker = prepared.marker {
                // MP `sc__pill-mk`: in marker mode the pill shows the picture to look for.
                Image(uiImage: marker).resizable().scaledToFill()
                    .frame(width: 56, height: 56)
                    .clipShape(RoundedRectangle(cornerRadius: CYDS.Radius.inner, style: .continuous))
                    .accessibilityLabel(Text("playkitSpatial.markerImage"))
            } else {
                Image(systemName: phase == .placed ? "hand.draw" : prepared.request.mode == .marker ? "viewfinder" : "hand.tap")
                    .cyText(.bodyMedium, weight: .semibold).foregroundStyle(CYDS.Tone.text).accessibilityHidden(true)
            }
            VStack(alignment: .leading, spacing: CYDS.Space.x1) {
                if phase != .placed {
                    Text(prepared.request.mode == .marker ? "playkitSpatial.findMarker" : phase == .surfaceFound ? "playkitSpatial.tapPlane" : "playkitSpatial.findPlane")
                        .cyText(.bodyCompact, weight: .semibold).foregroundStyle(CYDS.Tone.text)
                } else {
                    if !prepared.request.reply.isEmpty {
                        Text(verbatim: prepared.request.reply).cyText(.body).foregroundStyle(CYDS.Tone.text)
                    }
                    Text(prepared.model == nil ? "playkitSpatial.adjustCard" : "playkitSpatial.adjust")
                        .cyText(.caption).foregroundStyle(CYDS.Tone.text2)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.horizontal, CYDS.Space.x4)
        .padding(.vertical, CYDS.Space.x3)
        .cyGlass(in: shape)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("playkit.spatial.status")
    }
}

/// RealityKit `ARView` on a world-tracking session. Real horizontal-plane raycasts and actual AR image anchors are
/// required. Nothing in this renderer calls the advanced-action or completion service.
/// Based on: Apple "Placing objects and handling 3D interaction", ynagatomo/ARBasicApp (occlusion toggles),
/// sceneview/sceneview iOS samples (tap-to-place, people + LiDAR occlusion), WWDC25 RealityKit (287).
@MainActor private struct PlayKitARSurface: UIViewRepresentable {
    let prepared: PlayKitSpatialRevealButton.Prepared; let reduceMotion: Bool
    let onPhase: (PlayKitSpatialPlacement.Phase) -> Void
    let onCoaching: (Bool) -> Void
    let onLimited: (String?) -> Void
    let onFailure: () -> Void
    let onInterrupted: () -> Void
    func makeCoordinator() -> Coordinator {
        Coordinator(prepared: prepared, reduceMotion: reduceMotion, onPhase: onPhase, onCoaching: onCoaching, onLimited: onLimited,
                    onFailure: onFailure, onInterrupted: onInterrupted)
    }
    func makeUIView(context: Context) -> ARView {
        let view = ARView(frame: .zero, cameraMode: .ar, automaticallyConfigureSession: false)
        view.session.delegate = context.coordinator
        view.session.delegateQueue = .main; context.coordinator.view = view
        let configuration = ARWorldTrackingConfiguration(); configuration.planeDetection = [.horizontal]
        configuration.environmentTexturing = .automatic
        if ARWorldTrackingConfiguration.supportsFrameSemantics(.personSegmentationWithDepth) {
            configuration.frameSemantics.insert(.personSegmentationWithDepth)
        }
        if ARWorldTrackingConfiguration.supportsSceneReconstruction(.mesh) {
            // LiDAR: the room mesh hides the model behind real furniture.
            configuration.sceneReconstruction = .mesh
            view.environment.sceneUnderstanding.options.insert(.occlusion)
        }
        if prepared.request.mode == .marker {
            guard let marker = prepared.marker?.cgImage, let width = prepared.request.markerWidthMeters else {
                Task { @MainActor in onFailure() }; return view
            }
            let reference = ARReferenceImage(marker, orientation: .up, physicalWidth: CGFloat(width))
            reference.name = "task-marker"; configuration.detectionImages = [reference]; configuration.maximumNumberOfTrackedImages = 1
            configuration.automaticImageScaleEstimationEnabled = prepared.request.markerScaleEstimated
        }
        let coaching = ARCoachingOverlayView(frame: view.bounds)
        coaching.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        coaching.session = view.session
        coaching.goal = prepared.request.mode == .plane ? .horizontalPlane : .tracking
        coaching.activatesAutomatically = true
        coaching.delegate = context.coordinator
        view.addSubview(coaching)
        let gesture = UITapGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.tap(_:)))
        view.addGestureRecognizer(gesture)
        view.session.run(configuration, options: [.resetTracking, .removeExistingAnchors])
        return view
    }
    func updateUIView(_ uiView: ARView, context: Context) {
        context.coordinator.reduceMotion = reduceMotion
        if reduceMotion { context.coordinator.finishDecorativeMotion() }
    }
    static func dismantleUIView(_ uiView: ARView, coordinator: Coordinator) {
        coordinator.stopped = true; coordinator.facing?.cancel(); uiView.session.pause(); uiView.session.delegate = nil
        uiView.scene.anchors.removeAll(); coordinator.view = nil
    }
    @MainActor final class Coordinator: NSObject, ARSessionDelegate, ARCoachingOverlayViewDelegate {
        weak var view: ARView?
        let prepared: PlayKitSpatialRevealButton.Prepared; var reduceMotion: Bool
        let onPhase: (PlayKitSpatialPlacement.Phase) -> Void
        let onCoaching: (Bool) -> Void
        let onLimited: (String?) -> Void
        let onFailure: () -> Void
        let onInterrupted: () -> Void
        var placement = PlayKitSpatialPlacement(); var content: AnchorEntity?; var stopped = false
        var facing: Cancellable?
        private var shown: Entity?; private var rest: Transform?
        init(prepared: PlayKitSpatialRevealButton.Prepared, reduceMotion: Bool, onPhase: @escaping (PlayKitSpatialPlacement.Phase) -> Void,
             onCoaching: @escaping (Bool) -> Void, onLimited: @escaping (String?) -> Void, onFailure: @escaping () -> Void,
             onInterrupted: @escaping () -> Void) {
            self.prepared = prepared; self.reduceMotion = reduceMotion; self.onPhase = onPhase
            self.onCoaching = onCoaching; self.onLimited = onLimited; self.onFailure = onFailure; self.onInterrupted = onInterrupted
        }
        @objc func tap(_ gesture: UITapGestureRecognizer) {
            guard !stopped, prepared.request.mode == .plane, let view else { return }
            let point = gesture.location(in: view)
            // A tap on the placed thing belongs to its gestures, not to a new placement.
            if let shown, var hit = view.entity(at: point) {
                while hit !== shown, let parent = hit.parent { hit = parent }
                if hit === shown { return }
            }
            guard let query = view.makeRaycastQuery(from: point, allowing: .existingPlaneGeometry, alignment: .horizontal),
                  let result = view.session.raycast(query).first, placement.placeOnPlane(hasActualRaycast: true) else { return }
            place(transform: result.worldTransform); onPhase(placement.phase)
        }
        nonisolated func session(_ session: ARSession, didAdd anchors: [ARAnchor]) {
            let plane = anchors.contains { $0 is ARPlaneAnchor }
            let marker = anchors.first { anchor in anchor is ARImageAnchor }?.transform
            Task { @MainActor [weak self] in
                guard let self, !self.stopped else { return }
                if self.prepared.request.mode == .plane, plane { self.placement.foundPlane(); self.onPhase(self.placement.phase) }
                if self.prepared.request.mode == .marker, let marker, self.placement.lockMarker(hasActualAnchor: true) {
                    // Copy world position once into an independent root. Losing the
                    // marker does not remove or move the displayed card.
                    self.place(transform: marker); self.onPhase(self.placement.phase)
                }
            }
        }
        nonisolated func session(_ session: ARSession, cameraDidChangeTrackingState camera: ARCamera) {
            let key: String?
            switch camera.trackingState {
            case .limited(.insufficientFeatures): key = "playkitSpatial.limited.features"
            case .limited(.excessiveMotion): key = "playkitSpatial.limited.motion"
            case .notAvailable: key = "playkitSpatial.limited.light"
            default: key = nil
            }
            Task { @MainActor [weak self] in guard let self, !self.stopped else { return }; self.onLimited(key) }
        }
        nonisolated func session(_ session: ARSession, didFailWithError error: Error) {
            Task { @MainActor [weak self] in guard let self, !self.stopped else { return }; self.placement.fail(); self.onFailure() }
        }
        nonisolated func sessionWasInterrupted(_ session: ARSession) {
            Task { @MainActor [weak self] in guard let self, !self.stopped else { return }; self.placement.fail(); self.onInterrupted() }
        }
        nonisolated func coachingOverlayViewWillActivate(_ coachingOverlayView: ARCoachingOverlayView) {
            Task { @MainActor [weak self] in self?.onCoaching(true) }
        }
        nonisolated func coachingOverlayViewDidDeactivate(_ coachingOverlayView: ARCoachingOverlayView) {
            Task { @MainActor [weak self] in self?.onCoaching(false) }
        }
        func finishDecorativeMotion() {
            guard let shown, let rest else { return }
            shown.stopAllAnimations(); shown.transform = rest
        }
        private func place(transform: simd_float4x4) {
            guard let view else { onFailure(); return }
            content?.removeFromParent(); facing?.cancel(); facing = nil
            let root = AnchorEntity(world: SIMD3(transform.columns.3.x, transform.columns.3.y, transform.columns.3.z))
            let body = ModelEntity()
            let footprint: Float
            if let model = prepared.model {
                guard let fitted = try? PlayKitRealityModel.fitted(model, longestSide: prepared.request.modelLongestSideMeters) else { onFailure(); return }
                body.addChild(fitted)
                // World upright, facing the camera once. No billboard for a model: the player can walk around it,
                // even after marker loss.
                let delta = view.cameraTransform.translation - root.position(relativeTo: nil)
                if hypot(delta.x, delta.z) > 0.0001 { body.orientation = simd_quatf(angle: atan2(delta.x, delta.z), axis: [0, 1, 0]) }
                footprint = Float(prepared.request.modelLongestSideMeters)
            } else {
                guard let height = try? prepared.request.cardHeightMeters(imageWidth: Double(prepared.image.size.width), imageHeight: Double(prepared.image.size.height)) else { onFailure(); return }
                let width = Float(prepared.request.cardWidthMeters)
                let face = ModelEntity(mesh: .generatePlane(width: width, height: Float(height)), materials: [cardMaterial()])
                face.position.y = Float(height / 2)
                body.addChild(face)
                // A card turns about Y to keep facing the player, like the source billboard.
                facing = view.scene.subscribe(to: SceneEvents.Update.self) { [weak self, weak body] _ in
                    guard let self, let body, let view = self.view else { return }
                    let delta = view.cameraTransform.translation - body.position(relativeTo: nil)
                    if hypot(delta.x, delta.z) > 0.0001 { body.setOrientation(simd_quatf(angle: atan2(delta.x, delta.z), axis: [0, 1, 0]), relativeTo: nil) }
                }
                footprint = width
            }
            ground(body, footprint: footprint)
            let bounds = body.visualBounds(relativeTo: body)
            body.collision = CollisionComponent(shapes: [ShapeResource.generateBox(size: pointwiseMax(bounds.extents, SIMD3<Float>(repeating: 0.02))).offsetBy(translation: bounds.center)])
            root.addChild(body)
            view.scene.addAnchor(root); content = root
            view.installGestures(prepared.model == nil ? [.scale, .translation] : [.rotation, .scale, .translation], for: body)
            shown = body; rest = body.transform
            animate(body)
        }
        private func cardMaterial() -> UnlitMaterial {
            var material = UnlitMaterial()
            if let image = prepared.image.cgImage, let texture = try? TextureResource.generate(from: image, options: .init(semantic: .color)) {
                material.color = .init(tint: .white, texture: .init(texture))
            }
            material.blending = .transparent(opacity: 1.0)
            if #available(iOS 18.0, *) { material.faceCulling = .none }
            return material
        }
        /// iOS 18 grounding shadows on every mesh; before that a soft contact disc.
        private func ground(_ body: Entity, footprint: Float) {
            if #available(iOS 18.0, *) {
                func visit(_ entity: Entity) {
                    if entity.components.has(ModelComponent.self) { entity.components.set(GroundingShadowComponent(castsShadow: true)) }
                    entity.children.forEach(visit)
                }
                visit(body)
                if prepared.model != nil { return }
            }
            let size = max(0.06, footprint * 0.9)
            var shade = UnlitMaterial(color: .black)
            shade.blending = .transparent(opacity: 0.22)
            let disc = ModelEntity(mesh: .generatePlane(width: size, depth: size, cornerRadius: size / 2), materials: [shade])
            disc.position.y = 0.001
            body.addChild(disc)
        }
        /// Spring scale-in, like a system sheet settling (back-out curve); Reduce Motion shows it in place.
        private func animate(_ entity: Entity) {
            guard !reduceMotion else { return }
            let target = entity.transform
            var start = target; start.scale = target.scale * 0.02
            if prepared.request.mode == .plane { start.translation.y += 0.12 }
            entity.transform = start
            entity.move(to: target, relativeTo: entity.parent, duration: 0.55,
                        timingFunction: .cubicBezier(controlPoint1: [0.34, 1.56], controlPoint2: [0.64, 1]))
        }
    }
}
