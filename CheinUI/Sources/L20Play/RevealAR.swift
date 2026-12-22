import CheinAssets
import CheinDesign
import CheinRoute
import SwiftUI
#if os(iOS) && canImport(ARKit)
import ARKit
import Combine
import AVFoundation
import RealityKit
import UIKit
#endif

// MARK: - ar-reveal · 显形 · AR (player: play → 扫码站 · 显形). Full-screen cover, Close leading.

/// Whether this device can run the world-tracking reveal at all (no camera prompt is shown otherwise).
enum RevealAR {
    static var supported: Bool {
        #if os(iOS) && canImport(ARKit) && !targetEnvironment(simulator)
        return ARWorldTrackingConfiguration.isSupported
        #else
        return false
        #endif
    }
}

/// The routed page (CheinHost --page ar-reveal, and the lane stack): the reveal with its own leading Close.
struct ARRevealPage: View {
    @EnvironmentObject private var session: L20Session

    var body: some View {
        ARRevealView(
            start: session.state,
            config: CheinData.showsSample("ar-reveal") && L20RevealSource.data == nil ? L20RevealSample.config(for: session.state == "marker-find" || session.state == "marker-tracked" ? "marker" : "normal") : nil,
            previewOnly: false,
            stationName: session.params["name"]
        )
        .id(session.state)
        .overlay(alignment: .topLeading) {
            CheinGlassClose { session.back() }
                .padding(.leading, CheinSpace.side)
        }
    }
}

struct ARRevealView: View {
    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.openURL) private var openURL
    let start: String
    let config: L20RevealConfig?
    /// The creator's 在镜头里试一下: same view, nothing is recorded.
    let previewOnly: Bool
    var stationName: String?

    @State private var phase: String
    @State private var camera: CameraAccess = .unknown
    @State private var placeRequest = 0
    @State private var placed = 0
    @State private var found = 0

    enum CameraAccess { case unknown, granted, denied }

    init(start: String, config: L20RevealConfig?, previewOnly: Bool, stationName: String? = nil) {
        self.start = start
        self.config = config
        self.previewOnly = previewOnly
        self.stationName = stationName
        _phase = State(initialValue: start)
    }

    private func t(_ zh: String, _ en: String) -> String { L20Copy.both(zh, en).text(lang) }
    private var mode: L20RevealMode { config?.mode ?? .plane }
    private var name: String { stationName ?? config?.stationName ?? t("这一站", "This stop") }
    private var samples: Bool { CheinData.showsSample("ar-reveal") }
    /// Real camera + world tracking; otherwise previews draw the prototype camera picture, and live builds go 2D.
    private var liveAR: Bool { RevealAR.supported && camera == .granted && phase != "fallback" }
    private var revealed: Bool { ["plane-placed", "marker-tracked", "fallback"].contains(phase) }

    var body: some View {
        ZStack {
            backdrop
            overlay
        }
        .ignoresSafeArea()
        .overlay(alignment: .top) { statusCapsule }
        .overlay(alignment: .bottom) { bottom }
        .background(CheinColor.ground.ignoresSafeArea())
        .environment(\.colorScheme, .dark)
        .cheinHaptic(.success, trigger: placed)
        .cheinHaptic(.selection, trigger: found)
        .task { await prepare() }
        .task(id: phase) { await autoAdvance() }
        .animation(reduceMotion ? nil : CheinMotion.pop, value: phase)
        .accessibilityElement(children: .contain)
    }

    // MARK: backdrop

    @ViewBuilder private var backdrop: some View {
        if liveAR {
            #if os(iOS) && canImport(ARKit)
            RevealARSurface(mode: mode, sampleArt: samples, modelURL: config?.model?.fileURL, placeRequest: placeRequest) { next in
                guard next != phase else { return }
                if next == "plane-found" || next == "marker-tracked" { found += 1 }
                if next == "plane-placed" || next == "marker-tracked" { placed += 1 }
                phase = next
            }
            .cheinFrameMeter(.ar)
            #endif
        } else if samples {
            CheinPicture(L20RevealSample.camera)
                .overlay(LinearGradient(stops: [.init(color: CheinColor.ground.opacity(0.35), location: 0), .init(color: .clear, location: 0.22), .init(color: .clear, location: 0.62), .init(color: CheinColor.ground.opacity(0.55), location: 1)], startPoint: .top, endPoint: .bottom))
                .accessibilityHidden(true)
        } else {
            CheinColor.ground
        }
    }

    // MARK: overlays per state (PL in ar-3d.js)

    @ViewBuilder private var overlay: some View {
        let tap = phase == "normal" || phase == "plane-found"
        ZStack {
            if tap {
                Color.clear
                    .contentShape(Rectangle())
                    .onTapGesture { tapped() }
                    .accessibilityAddTraits(.isButton)
                    .accessibilityLabel(Text(phase == "normal" ? t("扫这一站的码", "Scan this stop’s code") : t("把它放在这儿", "Place it here")))
            }
            if !liveAR {
                switch phase {
                case "normal": RevealAim()
                case "plane-find": RevealReticle(found: false, reduceMotion: reduceMotion).placed(at: 0.70)
                case "plane-found": RevealReticle(found: true, reduceMotion: reduceMotion).placed(at: 0.70)
                case "plane-placed": RevealStandIn().placed(at: 0.52)
                case "marker-find", "marker-tracked":
                    RevealMarkerFrame(ok: phase == "marker-tracked", sample: samples)
                        .placed(at: 0.42)
                    if phase == "marker-tracked" { RevealStandIn().placed(at: 0.24) }
                default: EmptyView()
                }
            } else if phase == "normal" {
                RevealAim()
            }
            if phase == "fallback" {
                RevealFlat(sample: samples, url: config?.pictureURL)
                    .padding(.horizontal, 80)
                    .placed(at: 0.36)
            }
        }
    }

    private var statusCapsule: some View {
        HStack(spacing: 6) {
            Circle()
                .fill(revealed ? CheinColor.success : CheinColor.accent)
                .frame(width: 7, height: 7)
                .accessibilityHidden(true)
            Text(revealed ? t("已显形", "Revealed") : t("显形 · AR", "Reveal · AR"))
                .font(.chein(.footnote, weight: .semibold))
                .foregroundStyle(CheinColor.textPrimary)
        }
        .padding(.horizontal, 12)
        .frame(minHeight: 32)
        .background(.ultraThinMaterial, in: Capsule())
        .padding(.top, 6)
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder private var bottom: some View {
        if revealed {
            HStack(alignment: .top, spacing: 12) {
                CheinSeal("显", size: 40, rotation: -8)
                VStack(alignment: .leading, spacing: 4) {
                    Text(name).font(.chein(.body, weight: .semibold)).foregroundStyle(CheinColor.textPrimary)
                    Text(reply).font(.chein(.subhead)).foregroundStyle(CheinColor.textPrimary.opacity(0.85))
                        .fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(16)
            .background(.ultraThinMaterial, in: CheinRadius.continuous(CheinRadius.card))
            .padding(.horizontal, CheinSpace.side)
            .padding(.bottom, CheinSpace.sectionTop)
            .accessibilityElement(children: .combine)
            .transition(.move(edge: .bottom).combined(with: .opacity))
        } else {
            HStack(spacing: 12) {
                if phase == "marker-find" {
                    RevealMarkerThumb(sample: samples, url: config?.markerURL)
                }
                VStack(alignment: .leading, spacing: 2) {
                    Text(name).font(.chein(.body, weight: .semibold)).foregroundStyle(CheinColor.textPrimary)
                    Text(hint).font(.chein(.subhead)).foregroundStyle(CheinColor.textPrimary.opacity(0.75))
                        .fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                if ["plane-find", "plane-found", "marker-find"].contains(phase) {
                    Button { phase = "fallback" } label: {
                        Text(t("改成叠图", "Use a picture"))
                            .font(.chein(.footnote, weight: .semibold))
                            .foregroundStyle(CheinColor.textPrimary)
                            .padding(.horizontal, 12)
                            .frame(minHeight: CheinHit.minimum)
                            .background(CheinColor.textPrimary.opacity(0.14), in: Capsule())
                    }
                    .buttonStyle(RevealPress())
                    .accessibilityLabel(Text(t("看不到，改成镜头叠图", "Can’t see it; use a picture instead")))
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 14)
            .background(.ultraThinMaterial, in: CheinRadius.continuous(24))
            .padding(.horizontal, CheinSpace.side)
            .padding(.bottom, CheinSpace.sectionTop)
            .overlay(alignment: .top) {
                if camera == .denied {
                    Button { openSettings() } label: {
                        Label(t("在设置里允许相机", "Allow the camera in Settings"), systemImage: "camera")
                            .font(.chein(.footnote, weight: .semibold))
                            .foregroundStyle(CheinColor.textPrimary)
                            .padding(.horizontal, 14)
                            .frame(minHeight: CheinHit.minimum)
                            .background(.ultraThinMaterial, in: Capsule())
                    }
                    .buttonStyle(RevealPress())
                    .offset(y: -CheinHit.minimum - 12)
                }
            }
        }
    }

    private var hint: String {
        switch phase {
        case "plane-find": t("对着地面慢慢移动手机", "Move your phone slowly over the floor")
        case "plane-found": t("点一下屏幕，把它放在这儿", "Tap to place it here")
        case "marker-find": t("对准这张图", "Aim at this picture")
        default: t("对准这一站的码", "Aim at this stop’s code")
        }
    }

    private var reply: String {
        if let line = config?.reply, !line.isEmpty {
            return lang == .en && samples ? "Welcome to the Bund Signal Tower. This lamp has told passing ships the time since 1907." : line
        }
        return t("显形出来了", "It appeared")
    }

    // MARK: flow

    private func prepare() async {
        guard RevealAR.supported else {
            // No world tracking on this device: the 2D picture, the same stop (ar-gate.js 回落). Previews keep the state.
            if !samples { phase = "fallback" }
            return
        }
        #if os(iOS) && canImport(ARKit)
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized: camera = .granted
        case .notDetermined:
            // The system prompt (NSCameraUsageDescription); nothing is primed in-app.
            camera = await AVCaptureDevice.requestAccess(for: .video) ? .granted : .denied
        default: camera = .denied
        }
        if camera == .denied { phase = "fallback" }
        #endif
    }

    /// Previews only: the prototype's timed "found" steps. Live AR advances from the session's anchors.
    private func autoAdvance() async {
        guard !liveAR, samples else { return }
        let next: String? = phase == "plane-find" ? "plane-found" : phase == "marker-find" ? "marker-tracked" : nil
        guard let next else { return }
        try? await Task.sleep(for: .seconds(reduceMotion ? 0.5 : 1.8))
        guard !Task.isCancelled else { return }
        found += 1
        if next == "marker-tracked" { placed += 1 }
        phase = next
    }

    private func tapped() {
        switch phase {
        case "normal":
            phase = mode == .marker ? "marker-find" : mode == .none ? "fallback" : "plane-find"
        case "plane-found":
            if liveAR {
                placeRequest += 1
            } else {
                placed += 1
                phase = "plane-placed"
            }
        default: break
        }
    }

    private func openSettings() {
        #if os(iOS)
        if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
        #endif
    }
}

// MARK: - 2D pieces (previews and the fallback)

private extension View {
    /// Centre horizontally at a fraction of the height (the prototype's `top: 70%` reticles).
    func placed(at fraction: CGFloat) -> some View {
        RevealAtHeight(fraction: fraction) { self }
    }
}

/// Places its one child centred at `fraction` of the available height (a Layout, not a GeometryReader).
private struct RevealAtHeight: Layout {
    let fraction: CGFloat

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        proposal.replacingUnspecifiedDimensions()
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        for view in subviews {
            view.place(at: CGPoint(x: bounds.midX, y: bounds.minY + bounds.height * fraction), anchor: .center, proposal: .unspecified)
        }
    }
}

/// `.arp-aim`: four white corners, 220 pt, at 44 %.
struct RevealAim: View {
    var body: some View {
        RevealCorners()
            .stroke(CheinColor.textPrimary, style: StrokeStyle(lineWidth: 4, lineCap: .round, lineJoin: .round))
            .frame(width: 220, height: 220)
            .shadow(color: CheinColor.ground.opacity(0.55), radius: 3)
            .accessibilityHidden(true)
    }
}

struct RevealCorners: Shape {
    func path(in rect: CGRect) -> Path {
        let arm: CGFloat = 34
        var path = Path()
        for (x, y, dx, dy) in [(rect.minX, rect.minY, 1.0, 1.0), (rect.maxX, rect.minY, -1.0, 1.0), (rect.minX, rect.maxY, 1.0, -1.0), (rect.maxX, rect.maxY, -1.0, -1.0)] {
            path.move(to: CGPoint(x: x, y: y + arm * dy))
            path.addLine(to: CGPoint(x: x, y: y))
            path.addLine(to: CGPoint(x: x + arm * dx, y: y))
        }
        return path
    }
}

/// `.arp-ret`: dashed floor ellipse that sways while hunting, solid with a halo once found.
struct RevealReticle: View {
    let found: Bool
    let reduceMotion: Bool
    @State private var sway = false

    var body: some View {
        Ellipse()
            .stroke(CheinColor.textPrimary.opacity(found ? 1 : 0.55), style: StrokeStyle(lineWidth: 3, dash: found ? [] : [8, 6]))
            .background(Ellipse().stroke(CheinColor.textPrimary.opacity(found ? 0.18 : 0), lineWidth: 12))
            .frame(width: 150, height: 56)
            .offset(x: found || reduceMotion ? 0 : (sway ? 26 : -26))
            .onAppear {
                guard !found, !reduceMotion else { return }
                withAnimation(.easeInOut(duration: 0.8).repeatForever(autoreverses: true)) { sway = true }
            }
            .accessibilityHidden(true)
    }
}

struct RevealMarkerFrame: View {
    let ok: Bool
    let sample: Bool

    var body: some View {
        Group {
            if sample { CheinPicture(L20RevealSample.marker) } else { CheinColor.raised }
        }
        .frame(width: 190, height: 140)
        .opacity(0.92)
        .clipShape(CheinRadius.continuous(14))
        .overlay(CheinRadius.continuous(14).strokeBorder(CheinColor.textPrimary.opacity(ok ? 1 : 0.5), lineWidth: 3))
        .shadow(color: CheinColor.textPrimary.opacity(ok ? 0.18 : 0), radius: 6)
        .accessibilityHidden(true)
    }
}

struct RevealMarkerThumb: View {
    @Environment(\.cheinLang) private var lang
    let sample: Bool
    let url: URL?

    var body: some View {
        Group {
            if let url {
                CheinRemotePicture(url: url, fill: CheinColor.raised, ink: CheinColor.textSecondary)
            } else if sample {
                CheinPicture(L20RevealSample.marker)
            } else {
                CheinColor.raised
            }
        }
        .frame(width: 52, height: 52)
        .clipShape(CheinRadius.continuous(CheinRadius.s))
        .overlay(CheinRadius.continuous(CheinRadius.s).strokeBorder(CheinColor.textPrimary.opacity(0.7), lineWidth: 2))
        .accessibilityElement(children: .ignore)
        .accessibilityAddTraits(.isImage)
        .accessibilityLabel(Text(L20Copy.both("要找的那张图", "The picture to find").text(lang)))
    }
}

/// Previews' stand-in for the placed model: the lantern glyph on its shadow.
struct RevealStandIn: View {
    var body: some View {
        VStack(spacing: -6) {
            Image(systemName: "lamp.table.fill")
                .font(.chein(.largeTitle))
                .imageScale(.large)
                .scaleEffect(2)
                .foregroundStyle(CheinColor.warning)
                .padding(.bottom, 30)
            Ellipse().fill(CheinColor.ground.opacity(0.55)).frame(width: 90, height: 20).blur(radius: 6)
        }
        .accessibilityHidden(true)
    }
}

/// `.arp-over`: the 显形图 laid over the camera — the reveal when AR can't run.
struct RevealFlat: View {
    @Environment(\.cheinLang) private var lang
    let sample: Bool
    let url: URL?

    var body: some View {
        Group {
            if let url {
                CheinRemotePicture(url: url, mode: .fit, hugs: true) { state in
                    CheinPicturePlaceholder(state, title: L20Copy.both("图片没有加载出来", "Couldn't load the picture").text(lang),
                                            fill: CheinColor.raised, ink: CheinColor.textSecondary)
                        .aspectRatio(4 / 3, contentMode: .fit)
                }
            } else if sample {
                CheinPicture(L20RevealSample.picture, mode: .fit)
                    .aspectRatio(16 / 9, contentMode: .fit)
            } else {
                Image(systemName: "photo")
                    .font(.chein(.largeTitle))
                    .foregroundStyle(CheinColor.textTertiary)
                    .frame(maxWidth: .infinity)
                    .aspectRatio(4 / 3, contentMode: .fit)
                    .background(CheinColor.raised)
            }
        }
        .clipShape(CheinRadius.continuous(18))
        .shadow(color: CheinColor.ground.opacity(0.5), radius: 25, y: 18)
        .accessibilityElement(children: .ignore)
        .accessibilityAddTraits(.isImage)
        .accessibilityLabel(Text(L20Copy.both("显形出来的图", "The revealed picture").text(lang)))
    }
}

// MARK: - RealityKit surface

#if os(iOS) && canImport(ARKit)
/// World tracking with horizontal plane detection (PLANE) or image detection (MARKER); tap places the model —
/// a USDZ when one is approved, else the 显形图 as an upright card — on a real raycast hit.
struct RevealARSurface: UIViewRepresentable {
    let mode: L20RevealMode
    let sampleArt: Bool
    let modelURL: URL?
    let placeRequest: Int
    let onPhase: (String) -> Void

    func makeCoordinator() -> Coordinator { Coordinator(onPhase: onPhase) }

    func makeUIView(context: Context) -> ARView {
        let view = ARView(frame: .zero, cameraMode: .ar, automaticallyConfigureSession: false)
        view.renderOptions.insert(.disableMotionBlur)
        let configuration = ARWorldTrackingConfiguration()
        configuration.planeDetection = [.horizontal]
        if mode == .marker, sampleArt, let marker = CheinAssets.uiImage(L20RevealSample.marker)?.cgImage {
            let reference = ARReferenceImage(marker, orientation: .up, physicalWidth: 0.2)
            reference.name = "marker"
            configuration.detectionImages = [reference]
            configuration.maximumNumberOfTrackedImages = 1
        }
        context.coordinator.view = view
        // O6: an approved USDZ loads off the main thread (`Entity.load` read and parsed it synchronously here, before
        // the camera could show); the card stand-in has no file to read and is built at once.
        if let modelURL, modelURL.isFileURL {
            context.coordinator.load(modelURL, sampleArt: sampleArt)
        } else {
            context.coordinator.entity = Self.entity(modelURL: nil, sampleArt: sampleArt)
        }
        view.session.delegate = context.coordinator
        view.session.run(configuration, options: [.resetTracking, .removeExistingAnchors])
        return view
    }

    func updateUIView(_ view: ARView, context: Context) {
        context.coordinator.onPhase = onPhase
        if placeRequest != context.coordinator.lastPlace {
            context.coordinator.lastPlace = placeRequest
            context.coordinator.placeAtCentre()
        }
    }

    static func dismantleUIView(_ view: ARView, coordinator: Coordinator) {
        coordinator.loading?.cancel()
        view.session.pause()
        view.session.delegate = nil
    }

    static func entity(modelURL: URL?, sampleArt: Bool) -> Entity {
        if let modelURL, modelURL.isFileURL, let model = try? Entity.load(contentsOf: modelURL) {
            return model
        }
        let card = ModelEntity(mesh: .generatePlane(width: 0.36, height: 0.24, cornerRadius: 0.02))
        var material = UnlitMaterial()
        if sampleArt, let image = CheinAssets.uiImage(L20RevealSample.picture)?.cgImage,
           let texture = try? TextureResource.generate(from: image, options: .init(semantic: .color)) {
            material.color = .init(tint: .white, texture: .init(texture))
        }
        card.model?.materials = [material]
        card.position = [0, 0.12, 0]
        return card
    }

    final class Coordinator: NSObject, ARSessionDelegate {
        var onPhase: (String) -> Void
        weak var view: ARView?
        var entity: Entity?
        var lastPlace = 0
        private var sawPlane = false
        private var placed = false

        var loading: AnyCancellable?
        /// A marker or a place tap that arrived while the USDZ was still loading; served once it is in.
        private var waitingImage: ARImageAnchor?
        private var waitingPlace = false

        init(onPhase: @escaping (String) -> Void) { self.onPhase = onPhase }

        func load(_ url: URL, sampleArt: Bool) {
            loading = Entity.loadAsync(contentsOf: url)
                .receive(on: DispatchQueue.main)
                .sink { [weak self] completion in
                    guard case .failure = completion, let self, self.entity == nil else { return }
                    // Delivered on the main queue: the card stand-in is built where makeUIView built it.
                    MainActor.assumeIsolated { self.loaded(RevealARSurface.entity(modelURL: nil, sampleArt: sampleArt)) }
                } receiveValue: { [weak self] model in
                    self?.loaded(model)
                }
        }

        private func loaded(_ model: Entity) {
            entity = model
            if let image = waitingImage {
                waitingImage = nil
                attach(image)
            } else if waitingPlace {
                waitingPlace = false
                placeAtCentre()
            }
        }

        private func attach(_ image: ARImageAnchor) {
            guard !placed, let entity else { return }
            placed = true
            let holder = AnchorEntity(anchor: image)
            holder.addChild(entity)
            view?.scene.addAnchor(holder)
            DispatchQueue.main.async { self.onPhase("marker-tracked") }
        }

        func session(_ session: ARSession, didAdd anchors: [ARAnchor]) {
            for anchor in anchors {
                if anchor is ARPlaneAnchor, !sawPlane {
                    sawPlane = true
                    DispatchQueue.main.async { self.onPhase("plane-found") }
                }
                if let image = anchor as? ARImageAnchor, !placed {
                    if entity == nil {
                        waitingImage = image
                    } else {
                        attach(image)
                    }
                }
            }
        }

        func placeAtCentre() {
            guard !placed, let view else { return }
            guard let entity else {
                waitingPlace = true
                return
            }
            let centre = CGPoint(x: view.bounds.midX, y: view.bounds.midY * 1.4)
            guard let hit = view.raycast(from: centre, allowing: .estimatedPlane, alignment: .horizontal).first else { return }
            placed = true
            let holder = AnchorEntity(world: hit.worldTransform)
            holder.addChild(entity)
            view.scene.addAnchor(holder)
            DispatchQueue.main.async { self.onPhase("plane-placed") }
        }
    }
}
#endif

// MARK: - Previews (one per prototype state)

#if os(iOS) || os(macOS)
#Preview("station-reveal · normal") { L20PlayHost(pageID: "station-reveal", state: "normal") }
#Preview("station-reveal · off") { L20PlayHost(pageID: "station-reveal", state: "off") }
#Preview("station-reveal · marker") { L20PlayHost(pageID: "station-reveal", state: "marker") }
#Preview("station-reveal · privacy") { L20PlayHost(pageID: "station-reveal", state: "privacy") }
#Preview("station-reveal · uploading") { L20PlayHost(pageID: "station-reveal", state: "uploading") }
#Preview("station-reveal · converting") { L20PlayHost(pageID: "station-reveal", state: "converting") }
#Preview("station-reveal · review") { L20PlayHost(pageID: "station-reveal", state: "review") }
#Preview("station-reveal · usdz") { L20PlayHost(pageID: "station-reveal", state: "usdz") }
#Preview("station-reveal · heavy") { L20PlayHost(pageID: "station-reveal", state: "heavy") }
#Preview("station-reveal · too-big") { L20PlayHost(pageID: "station-reveal", state: "too-big") }
#Preview("station-reveal · approved") { L20PlayHost(pageID: "station-reveal", state: "approved") }
#Preview("station-reveal · rejected") { L20PlayHost(pageID: "station-reveal", state: "rejected") }
#Preview("station-reveal · shared") { L20PlayHost(pageID: "station-reveal", state: "shared") }
#Preview("station-reveal · f-empty") { L20PlayHost(pageID: "station-reveal", state: "f-empty") }
#Preview("station-reveal · f-focused") { L20PlayHost(pageID: "station-reveal", state: "f-focused") }
#Preview("station-reveal · f-filled") { L20PlayHost(pageID: "station-reveal", state: "f-filled") }
#Preview("station-reveal · f-error") { L20PlayHost(pageID: "station-reveal", state: "f-error") }
#Preview("station-reveal · f-loading") { L20PlayHost(pageID: "station-reveal", state: "f-loading") }
#Preview("ar-reveal · normal") { L20PlayHost(pageID: "ar-reveal", state: "normal") }
#Preview("ar-reveal · plane-find") { L20PlayHost(pageID: "ar-reveal", state: "plane-find") }
#Preview("ar-reveal · plane-found") { L20PlayHost(pageID: "ar-reveal", state: "plane-found") }
#Preview("ar-reveal · plane-placed") { L20PlayHost(pageID: "ar-reveal", state: "plane-placed") }
#Preview("ar-reveal · marker-find") { L20PlayHost(pageID: "ar-reveal", state: "marker-find") }
#Preview("ar-reveal · marker-tracked") { L20PlayHost(pageID: "ar-reveal", state: "marker-tracked") }
#Preview("ar-reveal · fallback") { L20PlayHost(pageID: "ar-reveal", state: "fallback") }
#endif
