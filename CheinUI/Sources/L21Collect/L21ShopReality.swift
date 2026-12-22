import CheinDesign
import SwiftUI
#if canImport(RealityKit)
import RealityKit
import simd
#endif
#if canImport(Combine)
import Combine
#endif
#if canImport(ARKit) && os(iOS) && !targetEnvironment(simulator)
import ARKit
#endif
#if canImport(AVFoundation)
import AVFoundation
#endif
#if canImport(CoreLocation)
import CoreLocation
#endif

// sc-find — the parts that talk to the device: camera permission, one position fix, the AR camera and the stand.
// Everything that needs ARKit is behind `canImport(ARKit) && os(iOS) && !targetEnvironment(simulator)`, so the package
// builds for the simulator and macOS; there, and on phones without world tracking, the object is shown on the stand.

enum L21ShopDevice {
    /// The phone can run world tracking with horizontal planes.
    static var arSupported: Bool {
        #if canImport(ARKit) && os(iOS) && !targetEnvironment(simulator)
        return ARWorldTrackingConfiguration.isSupported
        #else
        return false
        #endif
    }

    enum Camera: Equatable { case allowed, denied, unknown }

    /// Asked only when the person opens the page, and only where the camera is used.
    static func cameraAccess() async -> Camera {
        #if canImport(AVFoundation) && os(iOS)
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized: return .allowed
        case .denied, .restricted: return .denied
        case .notDetermined: return await AVCaptureDevice.requestAccess(for: .video) ? .allowed : .denied
        @unknown default: return .unknown
        }
        #else
        return .unknown
        #endif
    }
}

#if canImport(CoreLocation)
/// One position reading when the person taps 收下; nothing runs in the background and nothing is kept here.
@MainActor
final class L21ShopLocator: NSObject, CLLocationManagerDelegate {
    private let manager = CLLocationManager()
    private var waiting: CheckedContinuation<L21ShopFix, Never>?
    /// Which reading the running timer belongs to, so an old timer never ends a newer reading.
    private var reading = 0
    static let timeout: UInt64 = 12_000_000_000

    override init() {
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyBest
    }

    func fix() async -> L21ShopFix {
        guard waiting == nil else { return .unavailable }
        return await withCheckedContinuation { continuation in
            waiting = continuation
            switch manager.authorizationStatus {
            case .denied, .restricted: finish(.denied)
            // No timer while the system question is on screen: it starts when the reading is asked for.
            case .notDetermined: manager.requestWhenInUseAuthorization()
            default: read()
            }
        }
    }

    /// Asks for one reading and starts its timer.
    private func read() {
        reading += 1
        let current = reading
        manager.requestLocation()
        Task { @MainActor [weak self] in
            try? await Task.sleep(nanoseconds: Self.timeout)
            guard let self, self.reading == current else { return }
            self.finish(.unavailable)
        }
    }

    private func finish(_ fix: L21ShopFix) {
        guard let waiting else { return }
        self.waiting = nil
        waiting.resume(returning: fix)
    }

    nonisolated func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        let status = manager.authorizationStatus
        Task { @MainActor in
            guard self.waiting != nil else { return }
            switch status {
            case .denied, .restricted: self.finish(.denied)
            case .notDetermined: break
            default: self.read()
            }
        }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let last = locations.last else { return }
        let fix = L21ShopFix.fix(latitude: last.coordinate.latitude, longitude: last.coordinate.longitude, accuracy: last.horizontalAccuracy)
        Task { @MainActor in self.finish(fix) }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        Task { @MainActor in self.finish(.unavailable) }
    }
}
#endif

#if canImport(RealityKit)
/// Loads the model without blocking the main thread: RealityKit's asynchronous load (`loadModelAsync`, a Combine
/// publisher that reads and decodes the file in the background and delivers on the main queue).
@MainActor
enum L21ShopModelLoader {
    static func load(_ file: URL) async throws -> ModelEntity {
        var request: AnyCancellable?
        return try await withCheckedThrowingContinuation { continuation in
            var done = false
            request = Entity.loadModelAsync(contentsOf: file)
                .sink(receiveCompletion: { completion in
                    if case let .failure(error) = completion, !done {
                        done = true
                        continuation.resume(throwing: error)
                    }
                    _ = request
                }, receiveValue: { model in
                    guard !done else { return }
                    done = true
                    continuation.resume(returning: model)
                })
        }
    }
}
#endif

// MARK: - the stand (RealityKit without the camera)

/// One drag on the stand: whether it turns the object, and the yaw it started from.
struct L21ShopStandDrag: Equatable {
    let turns: Bool
    let start: Double
}

/// The object alone on the stand: one light, drag to turn, a clear end of loading. `light` 0 … 1 lights it up
/// (the code page); `outline` draws only its dark shape. Without a model file the flat picture stands in.
struct L21ShopStand: View {
    let item: L21ShopItem
    let light: Double
    let outline: Bool
    let turnable: Bool
    @State private var yaw: Double = -0.45
    /// Decided once per drag (whether it turns, and the yaw it started from). A `@GestureState`, so a drag the system
    /// cancels (the scroll view takes it, a sheet comes up) resets it as well as one that ends.
    @GestureState private var drag: L21ShopStandDrag?
    @State private var loaded = false
    @State private var failed = false
    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    init(item: L21ShopItem, light: Double = 1, outline: Bool = false, turnable: Bool = true) {
        self.item = item
        self.light = light
        self.outline = outline
        self.turnable = turnable
    }

    private func t(_ zh: String, _ en: String) -> String { lang == .en ? en : zh }

    var body: some View {
        ZStack {
            content
            if item.modelFile != nil && !loaded && !failed {
                ProgressView().accessibilityLabel(Text(t("正在载入", "Loading")))
            }
        }
        .contentShape(Rectangle())
        // Simultaneous, so a mostly vertical drag that starts on the stand still scrolls the page around it; only a
        // mostly horizontal one turns the object.
        .simultaneousGesture(turn, including: turnable && !outline ? .all : .subviews)
        .accessibilityElement()
        .accessibilityLabel(Text(label))
        .accessibilityAddTraits(.isImage)
        .accessibilityAdjustableAction { direction in
            guard turnable && !outline else { return }
            switch direction {
            case .increment: yaw += 0.4
            case .decrement: yaw -= 0.4
            @unknown default: break
            }
        }
    }

    /// A drag turns the object only when it is mostly horizontal.
    static func turns(width: CGFloat, height: CGFloat) -> Bool {
        abs(width) > abs(height) * 1.2
    }

    private var label: String {
        let name = item.name ?? t("还没找到的东西", "Not found yet")
        if outline { return t("\(name)，只看得到轮廓", "\(name), outline only") }
        return turnable ? t("\(name)，左右拖可以转", "\(name), drag to turn") : name
    }

    @ViewBuilder private var content: some View {
        #if canImport(RealityKit)
        if let file = item.modelFile, !failed {
            L21ShopStandScene(file: file, yaw: yaw, light: outline ? 0.06 : light, loaded: $loaded, failed: $failed)
        } else {
            flat
        }
        #else
        flat
        #endif
    }

    @ViewBuilder private var flat: some View {
        if let art = item.sampleArt {
            L21Sticker(art: art, size: 190, silhouette: outline)
                .opacity(outline ? 1 : 0.35 + 0.65 * light)
                .rotation3DEffect(.radians(yaw + 0.45), axis: (x: 0, y: 1, z: 0), perspective: 0.5)
        } else {
            Image(systemName: "cube")
                .font(.chein(.largeTitle))
                .imageScale(.large)
                .foregroundStyle(CheinPalette.player.strong)
                .accessibilityHidden(true)
        }
    }

    private var turn: some Gesture {
        DragGesture(minimumDistance: 8)
            .updating($drag) { value, state, _ in
                guard state == nil else { return }
                state = L21ShopStandDrag(turns: L21ShopStand.turns(width: value.translation.width, height: value.translation.height),
                                         start: yaw)
            }
            .onChanged { value in
                guard let drag, drag.turns else { return }
                yaw = drag.start + value.translation.width * 0.011
            }
            .onEnded { value in
                // The gesture state is already reset here; the whole drag decides whether it ran out.
                guard L21ShopStand.turns(width: value.translation.width, height: value.translation.height), !reduceMotion else { return }
                // let go and it runs out a little
                withAnimation(.easeOut(duration: 0.6)) { yaw += (value.predictedEndTranslation.width - value.translation.width) * 0.004 }
            }
    }
}

#if canImport(RealityKit)
#if canImport(UIKit)
private typealias L21ShopRepresentable = UIViewRepresentable
private typealias L21ShopColor = UIColor
#else
private typealias L21ShopRepresentable = NSViewRepresentable
private typealias L21ShopColor = NSColor
#endif

/// RealityKit's view with no camera: a black ground, one directional light, the model fitted to 30 cm.
private struct L21ShopStandScene: L21ShopRepresentable {
    let file: URL
    let yaw: Double
    let light: Double
    @Binding var loaded: Bool
    @Binding var failed: Bool

    final class Coordinator {
        var model: Entity?
        var lamp: DirectionalLight?
        var loading: URL?
    }

    func makeCoordinator() -> Coordinator { Coordinator() }

    #if canImport(UIKit)
    func makeUIView(context: Context) -> ARView { make(context) }
    func updateUIView(_ view: ARView, context: Context) { update(view, context) }
    #else
    func makeNSView(context: Context) -> ARView { make(context) }
    func updateNSView(_ view: ARView, context: Context) { update(view, context) }
    #endif

    private func make(_ context: Context) -> ARView {
        #if canImport(UIKit)
        let view = ARView(frame: .zero, cameraMode: .nonAR, automaticallyConfigureSession: false)
        #else
        let view = ARView(frame: .zero)
        #endif
        view.environment.background = .color(L21ShopColor.black)
        let root = AnchorEntity(world: .zero)
        let camera = PerspectiveCamera()
        camera.look(at: [0, 0.08, 0], from: [0, 0.2, 0.62], relativeTo: nil)
        root.addChild(camera)
        let lamp = DirectionalLight()
        lamp.light.intensity = 0
        lamp.look(at: .zero, from: [-0.6, 0.9, 0.7], relativeTo: nil)
        root.addChild(lamp)
        view.scene.addAnchor(root)
        context.coordinator.lamp = lamp
        load(into: root, context)
        return view
    }

    private func load(into root: AnchorEntity, _ context: Context) {
        let coordinator = context.coordinator
        guard coordinator.loading != file else { return }
        coordinator.loading = file
        Task { @MainActor in
            do {
                let model = try await L21ShopModelLoader.load(file)
                let size = model.visualBounds(relativeTo: nil).extents
                let longest = max(size.x, max(size.y, size.z))
                if longest > 0 { model.scale = SIMD3(repeating: 0.3 / longest) }
                let bottom = model.visualBounds(relativeTo: nil).min.y
                model.position.y -= bottom
                root.addChild(model)
                coordinator.model = model
                apply(coordinator)
                loaded = true
            } catch {
                failed = true
            }
        }
    }

    private func update(_ view: ARView, _ context: Context) {
        apply(context.coordinator)
    }

    private func apply(_ coordinator: Coordinator) {
        coordinator.model?.orientation = simd_quatf(angle: Float(yaw), axis: [0, 1, 0])
        coordinator.lamp?.light.intensity = Float(3000 * max(0, min(1, light)))
    }
}
#endif

// MARK: - the shop (the AR camera)

#if canImport(ARKit) && os(iOS) && !targetEnvironment(simulator)
/// The camera with the system's plane coaching; the model stands on the first horizontal plane. Drag to turn.
struct L21ShopARScene: UIViewRepresentable {
    let file: URL
    var onPlaced: () -> Void
    var onLight: (_ lowLight: Bool) -> Void
    var onDark: () -> Void
    var onFailed: () -> Void
    /// A tap on the placed object opens it on the stand.
    var onTapObject: () -> Void

    final class Coordinator: NSObject, ARSessionDelegate {
        var parent: L21ShopARScene
        var model: Entity?
        var anchoring: Cancellable?
        var started = Date()
        var placed = false
        var darkSent = false
        var pan: CGFloat = 0
        init(_ parent: L21ShopARScene) { self.parent = parent }

        func session(_ session: ARSession, didUpdate frame: ARFrame) {
            guard !placed else { return }
            let ambient = frame.lightEstimate?.ambientIntensity ?? 1000
            var lowLight = ambient < 250
            if case .limited(.insufficientFeatures) = frame.camera.trackingState { lowLight = true }
            DispatchQueue.main.async { self.parent.onLight(lowLight) }
            // Too dark for too long: the page offers the code.
            if lowLight, !darkSent, Date().timeIntervalSince(started) > 20 {
                darkSent = true
                DispatchQueue.main.async { self.parent.onDark() }
            }
        }

        @objc func tap(_ gesture: UITapGestureRecognizer) {
            guard placed, let view = gesture.view as? ARView, let model else { return }
            var hit = view.entity(at: gesture.location(in: view))
            while let entity = hit {
                if entity === model {
                    parent.onTapObject()
                    return
                }
                hit = entity.parent
            }
        }

        @objc func turn(_ gesture: UIPanGestureRecognizer) {
            guard let model else { return }
            let x = gesture.translation(in: gesture.view).x
            model.orientation = simd_quatf(angle: Float((x - pan) * 0.011), axis: [0, 1, 0]) * model.orientation
            pan = gesture.state == .ended || gesture.state == .cancelled ? 0 : x
        }
    }

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    func makeUIView(context: Context) -> ARView {
        let view = ARView(frame: .zero, cameraMode: .ar, automaticallyConfigureSession: false)
        let configuration = ARWorldTrackingConfiguration()
        configuration.planeDetection = [.horizontal]
        configuration.isLightEstimationEnabled = true
        view.session.delegate = context.coordinator
        view.session.run(configuration)

        let coaching = ARCoachingOverlayView()
        coaching.session = view.session
        coaching.goal = .horizontalPlane
        coaching.activatesAutomatically = true
        coaching.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        view.addSubview(coaching)

        let anchor = AnchorEntity(plane: .horizontal, minimumBounds: [0.2, 0.2])
        view.scene.addAnchor(anchor)
        let coordinator = context.coordinator
        coordinator.anchoring = view.scene.subscribe(to: SceneEvents.AnchoredStateChanged.self, on: anchor) { event in
            guard event.isAnchored, !coordinator.placed else { return }
            coordinator.placed = true
            coordinator.parent.onPlaced()
        }
        view.addGestureRecognizer(UIPanGestureRecognizer(target: coordinator, action: #selector(Coordinator.turn(_:))))
        view.addGestureRecognizer(UITapGestureRecognizer(target: coordinator, action: #selector(Coordinator.tap(_:))))
        Task { @MainActor in
            do {
                let model = try await L21ShopModelLoader.load(file)
                let size = model.visualBounds(relativeTo: nil).extents
                let longest = max(size.x, max(size.y, size.z))
                if longest > 0 { model.scale = SIMD3(repeating: 0.25 / longest) }
                model.generateCollisionShapes(recursive: true)
                anchor.addChild(model)
                coordinator.model = model
            } catch {
                onFailed()
            }
        }
        return view
    }

    func updateUIView(_ view: ARView, context: Context) {
        context.coordinator.parent = self
    }

    static func dismantleUIView(_ view: ARView, coordinator: Coordinator) {
        coordinator.anchoring?.cancel()
        view.session.pause()
    }
}
#endif
