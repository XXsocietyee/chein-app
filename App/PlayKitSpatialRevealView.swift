import SwiftUI
import UIKit
import AVFoundation
import ARKit
import SceneKit
import simd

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
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.openURL) private var openURL
    @Environment(\.locale) private var locale
    private var configuration: PlayKitSpatialRequest? { try? .init(segment: segment, approval: approval) }
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            CYPillButton("playkitSpatial.open") { purpose = true }
                .disabled(configuration == nil || !active || working || failedThisVisit || !ARWorldTrackingConfiguration.isSupported)
            if configuration == nil { Text(LocalizedStringKey("playkitSpatial.error." + configurationError.rawValue)).cyText(.bodyCompact) }
            if !ARWorldTrackingConfiguration.isSupported { Text("playkitSpatial.error.deviceUnavailable").cyText(.bodyCompact) }
            if let issue { Text(LocalizedStringKey("playkitSpatial.error." + issue.rawValue)).cyText(.bodyCompact) }
            if issue == .permissionDenied {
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
        .cySheet(item: $prepared) { item in
            PlayKitSpatialSurfaceHost(prepared: item, reduceMotion: reduceMotion, close: { prepared = nil }, fallback: {
                prepared = nil; failedThisVisit = true; issue = .deviceUnavailable
            }).presentationDetents([.large]).presentationDragIndicator(.visible).privacySensitive()
        }
        .onChange(of: identity) { _, _ in cancel(); failedThisVisit = false; issue = nil }
        .onChange(of: active) { _, value in if !value { cancel() } }
        .onChange(of: scenePhase) { _, value in if value == .background || (value != .active && !authorizing) { cancel() } }
        .onDisappear { if prepared == nil { cancel() } }
    }
    private var configurationError: PlayKitSpatialError {
        do { _ = try PlayKitSpatialRequest(segment: segment, approval: approval); return .disabled }
        catch { return error as? PlayKitSpatialError ?? .assetUnavailable }
    }
    private func prepare() {
        guard active, !working, !failedThisVisit, let configuration, ARWorldTrackingConfiguration.isSupported,
              let purpose = Bundle.main.object(forInfoDictionaryKey: "NSCameraUsageDescription") as? String, !purpose.isEmpty else { return }
        generation = UUID(); let token = generation; working = true; issue = nil
        loadTask = Task {
            do {
                let image = try await PlayKitSpatialAssets.loadImage(configuration.imageURL, approvedHosts: approval.artworkHosts)
                let model: SCNScene?
                if let url = configuration.modelURL { model = try await PlayKitGLBPreparation.load(url, approvedHosts: approval.modelHosts) }
                else { model = nil }
                let marker: UIImage?
                if let url = configuration.markerURL { marker = try await PlayKitSpatialAssets.loadImage(url, approvedHosts: approval.artworkHosts) }
                else { marker = nil }
                guard token == generation, !Task.isCancelled else { return }
                let allowed: Bool
                switch AVCaptureDevice.authorizationStatus(for: .video) {
                case .authorized: allowed = true
                case .notDetermined:
                    authorizing = true
                    if await CYPermissionSystemPrompt.precede(.camera) {
                        allowed = await AVCaptureDevice.requestAccess(for: .video)
                    } else { allowed = false }
                default: allowed = false
                }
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
        let id = UUID(); let request: PlayKitSpatialRequest; let image: UIImage; let marker: UIImage?; let model: SCNScene?
        var title = ""
    }
}

@MainActor private struct PlayKitSpatialSurfaceHost: View {
    let prepared: PlayKitSpatialRevealButton.Prepared; let reduceMotion: Bool
    let close: () -> Void; let fallback: () -> Void
    @State private var phase = PlayKitSpatialPlacement.Phase.searching
    private var pedestalSymbol: String {
        switch phase {
        case .searching: return "viewfinder"
        case .surfaceFound: return "hand.tap"
        case .placed: return "sparkles"
        case .fallback: return "cube.transparent"
        }
    }
    var body: some View {
        NavigationStack {
            ZStack(alignment: .bottom) {
                PlayKitARSurface(prepared: prepared, reduceMotion: reduceMotion, onPhase: { phase = $0 }, onFailure: fallback).ignoresSafeArea()
                LinearGradient(
                    colors: [.clear, CYDS.Tone.bg.opacity(0.84)],
                    startPoint: .top,
                    endPoint: .bottom
                )
                .frame(height: 220)
                .ignoresSafeArea(edges: .bottom)
                .allowsHitTesting(false)
                pedestalHUD
                    .padding(.horizontal, CYDS.Space.pageX)
                    .padding(.bottom, CYDS.Space.x4)
                    .allowsHitTesting(false)
            }
            // MP `sc__pill-t`: the scan title (default 扫描这一站的二维码), not a separate AR name.
            .navigationTitle(prepared.title.isEmpty ? Text("playkit.scan.title") : Text(verbatim: prepared.title))
            .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) { Button("playkit.close", action: close) }
                    ToolbarItem(placement: .primaryAction) {
                        Button("playkitSpatial.fallback", action: fallback).accessibilityLabel(Text("playkitSpatial.fallback.a11y"))
                    }
                }
        }
        .cyPlainPlayer()
        .cyMotion(.smooth, value: phase)
        .cyHaptic(.success, trigger: phase == .placed, where: CYHapticTransition.turnedOn)
        .task {
            // MP `AR_GIVE_UP_MS`: 15 s without a placement falls back to the screen overlay.
            do { try await Task.sleep(for: .seconds(15)) } catch { return }
            if phase != .placed { fallback() }
        }
    }

    private var pedestalHUD: some View {
        let shape = RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous)
        return VStack(spacing: CYDS.Space.x3) {
            pedestalReticle
            if phase != .placed {
                // MP `sc__pill-mk`: in marker mode the pill shows the picture to look for.
                if prepared.request.mode == .marker, let marker = prepared.marker {
                    Image(uiImage: marker).resizable().scaledToFill()
                        .frame(width: 56, height: 56)
                        .clipShape(RoundedRectangle(cornerRadius: CYDS.Radius.inner, style: .continuous))
                        .overlay {
                            RoundedRectangle(cornerRadius: CYDS.Radius.inner, style: .continuous)
                                .strokeBorder(CYDS.Tone.hairline, lineWidth: CYDS.Size.hairline)
                        }
                        .accessibilityLabel(Text("playkitSpatial.markerImage"))
                }
                Text(prepared.request.mode == .marker ? "playkitSpatial.findMarker" : phase == .surfaceFound ? "playkitSpatial.tapPlane" : "playkitSpatial.findPlane")
                    .cyText(.bodyCompact, weight: .semibold)
                    .foregroundStyle(CYDS.Tone.text)
                    .multilineTextAlignment(.center)
            } else if !prepared.request.reply.isEmpty {
                Text(verbatim: prepared.request.reply)
                    .cyText(.body)
                    .foregroundStyle(CYDS.Tone.text)
                    .multilineTextAlignment(.center)
            }
        }
        .padding(.horizontal, CYDS.Space.x4)
        .padding(.vertical, CYDS.Space.x3)
        .frame(maxWidth: .infinity)
        .cyGlass(in: shape)
        .overlay {
            shape.strokeBorder(
                phase == .placed ? CYCollectiblePalette.gold.opacity(0.45) : CYDS.Tone.hairline,
                lineWidth: CYDS.Size.hairline
            )
        }
    }

    private var pedestalReticle: some View {
        ZStack {
            Ellipse()
                .strokeBorder(
                    phase == .placed ? CYCollectiblePalette.gold.opacity(0.65) : CYDS.Tone.hairline,
                    lineWidth: 1
                )
                .frame(width: 56, height: 14)
            Ellipse()
                .fill(
                    RadialGradient(
                        colors: [
                            (phase == .placed ? CYCollectiblePalette.gold : CYDS.Tone.text2).opacity(0.24),
                            .clear
                        ],
                        center: .center,
                        startRadius: 1,
                        endRadius: 24
                    )
                )
                .frame(width: 44, height: 10)
            Image(systemName: pedestalSymbol)
                .cyText(.caption, weight: .semibold)
                .foregroundStyle(phase == .placed ? CYCollectiblePalette.gold : CYDS.Tone.text2)
                .offset(y: -8)
        }
        .frame(height: 24)
        .accessibilityHidden(true)
    }
}

/// Real horizontal-plane raycasts and actual AR image anchors are required.
/// Nothing in this renderer calls the advanced-action or completion service.
@MainActor private struct PlayKitARSurface: UIViewRepresentable {
    let prepared: PlayKitSpatialRevealButton.Prepared; let reduceMotion: Bool
    let onPhase: (PlayKitSpatialPlacement.Phase) -> Void; let onFailure: () -> Void
    func makeCoordinator() -> Coordinator { Coordinator(prepared: prepared, reduceMotion: reduceMotion, onPhase: onPhase, onFailure: onFailure) }
    func makeUIView(context: Context) -> ARSCNView {
        let view = ARSCNView(frame: .zero); view.scene = SCNScene()
        view.delegate = context.coordinator; view.session.delegate = context.coordinator
        view.session.delegateQueue = .main; context.coordinator.view = view
        let configuration = ARWorldTrackingConfiguration(); configuration.planeDetection = [.horizontal]
        if prepared.request.mode == .marker {
            guard let marker = prepared.marker?.cgImage, let width = prepared.request.markerWidthMeters else {
                Task { @MainActor in onFailure() }; return view
            }
            let reference = ARReferenceImage(marker, orientation: .up, physicalWidth: CGFloat(width))
            reference.name = "task-marker"; configuration.detectionImages = [reference]; configuration.maximumNumberOfTrackedImages = 1
        }
        let gesture = UITapGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.tap(_:)))
        view.addGestureRecognizer(gesture)
        view.session.run(configuration, options: [.resetTracking, .removeExistingAnchors])
        return view
    }
    func updateUIView(_ uiView: ARSCNView, context: Context) {
        context.coordinator.reduceMotion = reduceMotion
        if reduceMotion { context.coordinator.finishDecorativeMotion() }
    }
    static func dismantleUIView(_ uiView: ARSCNView, coordinator: Coordinator) {
        coordinator.stopped = true; uiView.session.pause(); uiView.delegate = nil; uiView.session.delegate = nil
        uiView.scene.rootNode.childNodes.forEach { $0.removeFromParentNode() }; coordinator.view = nil
    }
    @MainActor final class Coordinator: NSObject, ARSCNViewDelegate, ARSessionDelegate {
        weak var view: ARSCNView?
        let prepared: PlayKitSpatialRevealButton.Prepared; var reduceMotion: Bool
        let onPhase: (PlayKitSpatialPlacement.Phase) -> Void; let onFailure: () -> Void
        var placement = PlayKitSpatialPlacement(); var content: SCNNode?; var stopped = false
        init(prepared: PlayKitSpatialRevealButton.Prepared, reduceMotion: Bool, onPhase: @escaping (PlayKitSpatialPlacement.Phase) -> Void, onFailure: @escaping () -> Void) {
            self.prepared = prepared; self.reduceMotion = reduceMotion; self.onPhase = onPhase; self.onFailure = onFailure
        }
        @objc func tap(_ gesture: UITapGestureRecognizer) {
            guard !stopped, prepared.request.mode == .plane, let view,
                  let query = view.raycastQuery(from: gesture.location(in: view), allowing: .existingPlaneGeometry, alignment: .horizontal),
                  let result = view.session.raycast(query).first, placement.placeOnPlane(hasActualRaycast: true) else { return }
            place(transform: result.worldTransform); onPhase(placement.phase)
        }
        nonisolated func renderer(_ renderer: SCNSceneRenderer, didAdd node: SCNNode, for anchor: ARAnchor) {
            let transform = anchor.transform
            let plane = anchor is ARPlaneAnchor, marker = anchor is ARImageAnchor
            Task { @MainActor [weak self] in
                guard let self, !self.stopped else { return }
                if self.prepared.request.mode == .plane, plane { self.placement.foundPlane(); self.onPhase(self.placement.phase) }
                if self.prepared.request.mode == .marker, marker, self.placement.lockMarker(hasActualAnchor: true) {
                    // Copy world position once into an independent root. Losing the
                    // marker does not remove or move the displayed card.
                    self.place(transform: transform); self.onPhase(self.placement.phase)
                }
            }
        }
        nonisolated func session(_ session: ARSession, didFailWithError error: Error) {
            Task { @MainActor [weak self] in guard let self, !self.stopped else { return }; self.placement.fail(); self.onFailure() }
        }
        nonisolated func sessionWasInterrupted(_ session: ARSession) {
            Task { @MainActor [weak self] in guard let self, !self.stopped else { return }; self.placement.fail(); self.onFailure() }
        }
        func finishDecorativeMotion() {
            if prepared.model != nil {
                content?.childNodes.first?.removeAllActions()
                content?.childNodes.first?.position.y = 0
                content?.childNodes.first?.scale = SCNVector3(1, 1, 1)
                return
            }
            guard let face = content?.childNodes.first,
                  let height = try? prepared.request.cardHeightMeters(imageWidth: Double(prepared.image.size.width), imageHeight: Double(prepared.image.size.height)) else { return }
            face.removeAllActions(); face.position.y = Float(height / 2); face.scale = SCNVector3(1, 1, 1)
        }
        private func place(transform: simd_float4x4) {
            guard let view, let height = try? prepared.request.cardHeightMeters(imageWidth: Double(prepared.image.size.width), imageHeight: Double(prepared.image.size.height)) else { onFailure(); return }
            content?.removeFromParentNode()
            let root = SCNNode(); root.simdPosition = SIMD3(transform.columns.3.x, transform.columns.3.y, transform.columns.3.z)
            if let model = prepared.model {
                let body = SCNNode(), fitted = SCNNode()
                for child in model.rootNode.childNodes { fitted.addChildNode(child.clone()) }
                let bounds = fitted.boundingBox
                guard let fit = try? PlayKitModelFit(min: (Double(bounds.min.x), Double(bounds.min.y), Double(bounds.min.z)),
                    max: (Double(bounds.max.x), Double(bounds.max.y), Double(bounds.max.z)), targetMeters: prepared.request.modelLongestSideMeters) else { onFailure(); return }
                fitted.scale = SCNVector3(Float(fit.scale), Float(fit.scale), Float(fit.scale))
                fitted.position = SCNVector3(Float(fit.x), Float(fit.y), Float(fit.z))
                // World upright with +Z facing the camera once. No billboard for a
                // model: the player can walk around it, even after marker loss.
                if let camera = view.pointOfView {
                    let delta = camera.simdWorldPosition - root.simdPosition
                    if hypot(delta.x, delta.z) > 0.0001 { body.eulerAngles.y = atan2(delta.x, delta.z) }
                }
                body.addChildNode(fitted); root.addChildNode(body)
                root.addChildNode(makeTurntablePedestal(radius: CGFloat(max(0.06, prepared.request.modelLongestSideMeters * 0.56))))
                view.scene.rootNode.addChildNode(root); content = root
                view.autoenablesDefaultLighting = true
                animate(body)
                return
            }
            let board = SCNPlane(width: CGFloat(prepared.request.cardWidthMeters), height: CGFloat(height))
            let material = SCNMaterial(); material.diffuse.contents = prepared.image; material.isDoubleSided = true; material.lightingModel = .constant
            board.materials = [material]
            let face = SCNNode(geometry: board); face.position.y = Float(height / 2)
            let billboard = SCNBillboardConstraint(); billboard.freeAxes = .Y; face.constraints = [billboard]
            root.addChildNode(face)
            root.addChildNode(makeTurntablePedestal(radius: CGFloat(max(0.06, prepared.request.cardWidthMeters * 0.58))))
            view.scene.rootNode.addChildNode(root); content = root
            animate(face)
        }
        private func makeTurntablePedestal(radius: CGFloat) -> SCNNode {
            let group = SCNNode()
            let platter = SCNCylinder(radius: radius, height: 0.005)
            platter.radialSegmentCount = 48
            let platterMaterial = SCNMaterial()
            platterMaterial.diffuse.contents = CYBadgeShowroomPalette.stageBackground
            platterMaterial.lightingModel = .physicallyBased
            platterMaterial.roughness.contents = NSNumber(value: 0.24)
            platterMaterial.metalness.contents = NSNumber(value: 0.35)
            platter.materials = [platterMaterial]
            let platterNode = SCNNode(geometry: platter)
            platterNode.position.y = 0.0025
            group.addChildNode(platterNode)

            let rim = SCNTorus(ringRadius: radius, pipeRadius: 0.0018)
            rim.ringSegmentCount = 48
            let rimMaterial = SCNMaterial()
            rimMaterial.diffuse.contents = CYBadgeShowroomPalette.accent(style: "glow", rarity: 4)
            rimMaterial.lightingModel = .physicallyBased
            rimMaterial.roughness.contents = NSNumber(value: 0.18)
            rimMaterial.metalness.contents = NSNumber(value: 0.85)
            rim.materials = [rimMaterial]
            let rimNode = SCNNode(geometry: rim)
            rimNode.position.y = 0.0045
            group.addChildNode(rimNode)
            return group
        }
        private func animate(_ face: SCNNode) {
            guard !reduceMotion else { return }
            if prepared.request.mode == .plane {
                face.position.y += 0.3
                let drop = SCNAction.moveBy(x: 0, y: -0.3, z: 0, duration: 0.42); drop.timingMode = .easeIn
                let rise = SCNAction.moveBy(x: 0, y: 0.024, z: 0, duration: 0.09); rise.timingMode = .easeOut
                let settle = SCNAction.moveBy(x: 0, y: -0.024, z: 0, duration: 0.09); settle.timingMode = .easeIn
                face.runAction(.sequence([drop, rise, settle]))
            } else {
                face.scale = SCNVector3(0.02, 0.02, 0.02)
                let grow = SCNAction.scale(to: 1, duration: 0.52); grow.timingMode = .easeOut; face.runAction(grow)
            }
        }
    }
}
