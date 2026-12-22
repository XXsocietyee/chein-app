import ARKit
import Combine
import CryptoKit
import RealityKit
import Metal
import SwiftUI
import CheinDesign
import UIKit

/// Both surfaces submit the same three symbols. A tracking failure never advances the recording.
struct RadioBeaconPuzzle {
    enum Signal: String, CaseIterable {
        case lamp = "灯", bridge = "桥", rain = "雨"

        var symbol: String {
            switch self {
            case .lamp: "lightbulb.fill"
            case .bridge: "bridge"
            case .rain: "cloud.rain.fill"
            }
        }
    }

    enum Response { case wrong, repeated, lit, restored, finished }

    static let sequence: [Signal] = [.bridge, .rain, .lamp]
    let target: [Signal]
    init(studioPrompt: String? = nil) {
        guard let studioPrompt else { target = Self.sequence; return }
        let orders: [[Signal]] = [[.lamp,.bridge,.rain], [.lamp,.rain,.bridge],
                                  [.bridge,.rain,.lamp], [.bridge,.lamp,.rain],
                                  [.rain,.bridge,.lamp], [.rain,.lamp,.bridge]]
        target = orders[Int(Data(SHA256.hash(data: Data(studioPrompt.utf8)))[0]) % orders.count]
    }
    private(set) var lit: [Signal] = []
    var solved: Bool { lit.count == target.count }
    var litOrder: String? {
        guard solved else { return nil }
        return lit.map { signal in
            switch signal {
            case .lamp: "0"
            case .bridge: "1"
            case .rain: "2"
            }
        }.joined()
    }

    mutating func tap(_ signal: Signal) -> Response {
        guard !solved else { return .finished }
        guard !lit.contains(signal) else { return .repeated }
        guard target[lit.count] == signal else { return .wrong }
        lit.append(signal)
        return solved ? .restored : .lit
    }
}

/// Drag is in screen points. Velocity is metres per second in the table's local axes.
struct RadioTuningShot {
    static let radius: Float = 0.014
    static let origin = SIMD3<Float>(0, radius + 0.001, 0.115)
    static let speedLimit: Float = 1.4
    let velocity: SIMD3<Float>

    init?(dragX: Float, dragY: Float) {
        guard dragX.isFinite, dragY.isFinite, dragY <= -12 else { return nil }
        let strength = min(1, -dragY / 120)
        let slope = min(0.82, max(-0.82, dragX / -dragY))
        let speed = (0.42 + 0.63 * strength) / sqrt(1 + slope * slope)
        velocity = [slope * speed, 0.18 + 0.64 * strength, -speed]
    }

    /// Aiming aid only. Once released all motion and contacts are simulated by RealityKit.
    func guidePoint(at seconds: Float) -> SIMD3<Float> {
        var p = Self.origin + velocity * seconds
        p.y = max(Self.radius, p.y - 4.905 * seconds * seconds)
        return p
    }
}

/// A rebound may strike more than one radio. Only its first signal counts for this throw.
struct RadioTuningFlight {
    private(set) var age = 0.0
    private(set) var contacted = false
    mutating func registerHit() -> Bool {
        guard !contacted else { return false }
        contacted = true
        return true
    }

    mutating func shouldReturn(delta: Double, speed: Float) -> Bool {
        age += max(0, delta)
        return age >= 3 || (age >= 0.6 && speed < 0.03)
    }
}

@MainActor struct RadioSpatialGame: View {
    private let studio: Bool
    let onSolved: (String) -> Void
    private enum Mode { case flat, authorizing, placing, placed, practice }
    @State private var puzzle: RadioBeaconPuzzle

    init(studioPrompt: String? = nil, onSolved: @escaping (String) -> Void) {
        studio = studioPrompt != nil
        self.onSolved = onSolved
        _puzzle = State(initialValue: RadioBeaconPuzzle(studioPrompt: studioPrompt))
    }
    @State private var mode = Mode.flat
    @State private var feedback = ""
    @State private var hints = 0
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOver
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            if studio {
                Text("「\(puzzle.target[2].rawValue)」在「\(puzzle.target[1].rawValue)」之后，「\(puzzle.target[1].rawValue)」紧跟「\(puzzle.target[0].rawValue)」。")
                    .font(.headline).fixedSize(horizontal: false, vertical: true)
                Text("按标注顺序点亮信标。")
            } else {
                Text("“灯亮时，雨已经停了。第一滴雨落下时，我刚过桥。”")
                    .font(.headline).fixedSize(horizontal: false, vertical: true)
                Text("按发生的顺序点亮信标，接回录音。")
            }
            if !puzzle.solved { controls }
            if mode == .placing || mode == .placed || mode == .practice {
                Text(mode == .placing ? "留在原地，对准光线充足的桌面，轻点桌面中央放置球台。" : "在画面中向上拖动蓄力，左右调整虚线，松手发球。每球只认第一个撞到的信标。")
                    .font(.subheadline)
                RadioBeaconAR(usesCamera: mode != .practice, lit: puzzle.lit, pick: pick, placed: {
                    mode = .placed
                    feedback = ""
                }, missed: { feedback = "没碰到信标，球已归位。沿虚线再试一次。" },
                   failure: { useFlat("追踪中断，已切回平面信标。") })
                .frame(height: 314)
                .clipShape(RoundedRectangle(cornerRadius: 16))
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("调谐球台")
                .accessibilityIdentifier("radio.beacons.board")
            } else {
                let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout()) : AnyLayout(HStackLayout())
                layout {
                    ForEach(RadioBeaconPuzzle.Signal.allCases, id: \.self) { signal in
                        beacon(signal)
                    }
                }
            }
            if !feedback.isEmpty {
                Text(verbatim: feedback).font(.callout).fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("radio.beacons.feedback")
            }
            if !puzzle.solved {
                if hints > 0 { Text(verbatim: hint).font(.callout) }
                if hints < 3 {
                    Button(hints == 0 ? "查看提示" : hints == 1 ? "再给点提示" : "显示顺序") { hints += 1 }
                        .frame(minHeight: 44)
                }
            }
        }
        .task(id: mode) {
            if mode == .authorizing {
                let allowed = await PlayKitSpatialCamera.authorize { _ in }
                guard !Task.isCancelled, mode == .authorizing else { return }
                guard allowed, scenePhase == .active, !voiceOver, PlayKitSpatialRenderBudget.current != .fallback else {
                    useFlat("相机未启用，可以直接点亮平面信标。")
                    return
                }
                mode = .placing
            } else if mode == .placing {
                try? await Task.sleep(for: .seconds(25))
                guard !Task.isCancelled, mode == .placing else { return }
                useFlat("没有找到合适的桌面，已切回平面信标。")
            }
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .background { mode = .flat }
        }
        .onChange(of: voiceOver) { _, enabled in if enabled { mode = .flat } }
        .onReceive(NotificationCenter.default.publisher(for: ProcessInfo.thermalStateDidChangeNotification)) { _ in
            if mode != .flat, PlayKitSpatialRenderBudget.current == .fallback { useFlat("设备温度较高，已切回平面信标。") }
        }
        .onDisappear { mode = .flat }
    }

    @ViewBuilder private var controls: some View {
        if mode != .flat {
            Button("切换到平面信标") { useFlat("") }
                .buttonStyle(.cheinSecondary).accessibilityIdentifier("radio.beacons.flat")
        } else if !voiceOver {
            Button("3D 球台练习 · 无需相机") {
                guard MTLCreateSystemDefaultDevice() != nil, PlayKitSpatialRenderBudget.current != .fallback else {
                    useFlat("球台暂不可用，请点亮平面信标。")
                    return
                }
                feedback = ""
                mode = .practice
            }.buttonStyle(.cheinSecondary).accessibilityIdentifier("radio.beacons.practice")
            if ARWorldTrackingConfiguration.isSupported {
                Text("桌面 AR 仅在安全处停稳后使用，无需走动。").font(.footnote)
                Button("使用桌面 AR") {
                    guard let purpose = Bundle.main.object(forInfoDictionaryKey: "NSCameraUsageDescription") as? String,
                          !purpose.isEmpty, PlayKitSpatialRenderBudget.current != .fallback else {
                        useFlat("桌面 AR 暂不可用，请点亮平面信标。")
                        return
                    }
                    feedback = ""
                    mode = .authorizing
                }.buttonStyle(.cheinSecondary).accessibilityIdentifier("radio.beacons.ar")
            }
        }
    }

    private func beacon(_ signal: RadioBeaconPuzzle.Signal) -> some View {
        let index = puzzle.lit.firstIndex(of: signal)
        return Button { pick(signal) } label: {
            VStack(spacing: 8) {
                Image(systemName: signal.symbol).font(.title2)
                Text(verbatim: signal.rawValue).font(.headline)
                if let index {
                    Label("\(index + 1)", systemImage: "checkmark.circle.fill").font(.subheadline.bold())
                }
            }
            .frame(maxWidth: .infinity, minHeight: 98)
            .background(index == nil ? Color.secondary.opacity(0.12) : Color.orange.opacity(0.28),
                        in: RoundedRectangle(cornerRadius: 14))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(verbatim: signal.rawValue))
        .accessibilityValue(Text(verbatim: index.map { "已点亮，第\($0 + 1)段" } ?? "未点亮"))
        .accessibilityIdentifier("radio.beacons." + signal.rawValue)
        .disabled(puzzle.solved)
    }

    private var hint: String {
        if studio {
            let next = puzzle.target.prefix(hints).map(\.rawValue).joined(separator: "、")
            return "从头开始，依次点亮「\(next)」。"
        }
        return switch hints {
        case 1: "录音先说了最后发生的事。"
        case 2: "过桥后才开始下雨。"
        default: "依次点亮「桥」「雨」「灯」。"
        }
    }

    private func useFlat(_ message: String) {
        guard !puzzle.solved else { return }
        mode = .flat
        feedback = message
    }

    private func pick(_ signal: RadioBeaconPuzzle.Signal) {
        switch puzzle.tap(signal) {
        case .finished: return
        case .repeated:
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
            feedback = "「\(signal.rawValue)」已经接好了，找下一段。"
        case .wrong:
            UINotificationFeedbackGenerator().notificationOccurred(.warning)
            feedback = "「\(signal.rawValue)」还没发生，前面还有一段。"
        case .lit:
            UIImpactFeedbackGenerator(style: .medium).impactOccurred()
            feedback = studio ? "已点亮第\(puzzle.lit.count)个信标「\(signal.rawValue)」。"
                : "接回第\(puzzle.lit.count)段，\(signal == .bridge ? "桥板上的脚步声。" : "落在水面的雨声。")"
        case .restored:
            UINotificationFeedbackGenerator().notificationOccurred(.success)
            mode = .flat
            feedback = studio ? "三个信标顺序正确。" : "桥、雨、灯，三段录音已经接上。"
            if let order = puzzle.litOrder { onSolved(order) }
        }
        if voiceOver { UIAccessibility.post(notification: .announcement, argument: feedback) }
    }
}

@MainActor private struct RadioBeaconAR: UIViewRepresentable {
    let usesCamera: Bool
    let lit: [RadioBeaconPuzzle.Signal]
    let pick: (RadioBeaconPuzzle.Signal) -> Void
    let placed: () -> Void
    let missed: () -> Void
    let failure: () -> Void

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    func makeUIView(context: Context) -> ARView {
        let view = ARView(frame: .zero, cameraMode: usesCamera ? .ar : .nonAR, automaticallyConfigureSession: false)
        let coordinator = context.coordinator
        coordinator.view = view
        let drag = UIPanGestureRecognizer(target: coordinator, action: #selector(Coordinator.drag(_:)))
        drag.maximumNumberOfTouches = 1
        drag.delegate = coordinator
        view.addGestureRecognizer(drag)
        if usesCamera {
            view.session.delegateQueue = .main
            view.session.delegate = coordinator
            view.addGestureRecognizer(UITapGestureRecognizer(target: coordinator, action: #selector(Coordinator.tap(_:))))
            let config = ARWorldTrackingConfiguration()
            config.planeDetection = [.horizontal]
            view.session.run(config)
        } else {
            view.environment.background = .color(UIColor(red: 0.025, green: 0.060, blue: 0.070, alpha: 1)) // native-ok: fixed scene palette of the game art (city-play port)
            coordinator.mount(in: view, at: .zero, yaw: 0)
        }
        return view
    }

    func updateUIView(_ uiView: ARView, context: Context) {
        context.coordinator.game = self
        context.coordinator.updateLights()
    }

    static func dismantleUIView(_ view: ARView, coordinator: Coordinator) {
        coordinator.stop()
    }

    @MainActor final class Coordinator: NSObject, ARSessionDelegate, UIGestureRecognizerDelegate {
        typealias Signal = RadioBeaconPuzzle.Signal
        weak var view: ARView?
        var game: RadioBeaconAR
        var lights: [Signal: ModelEntity] = [:]
        private let tray = Entity()
        private var ball: ModelEntity?
        private var flight: RadioTuningFlight?
        private var dots: [ModelEntity] = []
        private var collisions: Cancellable?
        private var updates: Cancellable?
        private let impact = UIImpactFeedbackGenerator(style: .light)
        private var lastImpact = -1.0
        private var springImpulse: Float = 0
        private let mass: Float = 0.045

        init(_ game: RadioBeaconAR) { self.game = game }

        @objc func tap(_ recognizer: UITapGestureRecognizer) {
            guard let view, let frame = view.session.currentFrame, case .normal = frame.camera.trackingState else { return }
            let point = recognizer.location(in: view)
            guard lights.isEmpty else { return }
            guard let hit = view.raycast(from: point, allowing: .existingPlaneGeometry, alignment: .horizontal).first else { return }
            let p = hit.worldTransform.columns.3
            let center = SIMD3<Float>(p.x, p.y, p.z)
            let delta = view.cameraTransform.translation - center
            mount(in: view, at: center, yaw: atan2(delta.x, delta.z))
            game.placed()
        }

        func mount(in view: ARView, at center: SIMD3<Float>, yaw: Float) {
            let anchor = AnchorEntity(world: center)
            if !game.usesCamera {
                let camera = PerspectiveCamera()
                camera.camera.fieldOfViewInDegrees = 46
                camera.look(at: [0, 0.03, 0], from: [0, 0.47, 0.36], relativeTo: nil)
                anchor.addChild(camera)
                let light = DirectionalLight()
                light.light.intensity = 1800
                light.look(at: .zero, from: [-0.25, 0.50, 0.32], relativeTo: nil)
                anchor.addChild(light)
            }
            tray.position.y = 0.012
            tray.orientation = simd_quatf(angle: yaw, axis: [0, 1, 0])
            buildTable()
            for (index, signal) in Signal.allCases.enumerated() {
                let beacon = makeBeacon(signal)
                beacon.position = [Float(index - 1) * 0.094, 0.042, -0.097]
                tray.addChild(beacon)
            }
            anchor.addChild(tray)
            view.scene.addAnchor(anchor)
            resetBall()
            collisions = view.scene.subscribe(to: CollisionEvents.Began.self) { [weak self] event in
                self?.collided(event)
            }
            updates = view.scene.subscribe(to: SceneEvents.Update.self) { [weak self] event in
                self?.tick(event.deltaTime)
            }
            updateLights()
        }

        func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer,
                               shouldBeRequiredToFailBy other: UIGestureRecognizer) -> Bool {
            !lights.isEmpty && other.view is UIScrollView
        }

        @objc func drag(_ gesture: UIPanGestureRecognizer) {
            guard let view, let ball, flight == nil else { return }
            if game.usesCamera {
                guard let frame = view.session.currentFrame, case .normal = frame.camera.trackingState else { return }
            }
            let d = gesture.translation(in: view)
            let shot = RadioTuningShot(dragX: Float(d.x), dragY: Float(d.y))
            guard gesture.state == .began || gesture.state == .changed else {
                for dot in dots { dot.isEnabled = false }
                guard gesture.state == .ended, let shot else { return }
                flight = RadioTuningFlight()
                lastImpact = -1
                ball.physicsBody?.mode = .dynamic
                ball.physicsMotion = PhysicsMotionComponent()
                ball.applyLinearImpulse(shot.velocity * mass, relativeTo: tray)
                impact.impactOccurred(intensity: 0.4)
                return
            }
            for (i, dot) in dots.enumerated() {
                guard let shot else { dot.isEnabled = false; continue }
                let point = shot.guidePoint(at: Float(i + 1) * 0.022)
                dot.isEnabled = point.z > -0.065 && abs(point.x) < 0.143
                dot.position = point
            }
        }

        private func resetBall() {
            ball?.removeFromParent()
            flight = nil
            springImpulse = 0
            let radius = RadioTuningShot.radius
            let steel = SimpleMaterial(color: .lightGray, roughness: 0.2, isMetallic: true)
            let sphere = ModelEntity(mesh: .generateSphere(radius: radius), materials: [steel])
            // An inlaid gold band and a marker reveal the spin as the ball rolls.
            let band = ModelEntity(mesh: .generateSphere(radius: radius + 0.0004),
                                   materials: [UnlitMaterial(color: .systemYellow)])
            band.scale.y = 0.22
            sphere.addChild(band)
            let mark = ModelEntity(mesh: .generateSphere(radius: 0.003), materials: [UnlitMaterial(color: .white)])
            mark.position = [0, 0.012, 0]
            sphere.addChild(mark)
            let shape = ShapeResource.generateSphere(radius: radius)
            sphere.collision = CollisionComponent(shapes: [shape])
            sphere.physicsBody = PhysicsBodyComponent(shapes: [shape], mass: mass,
                material: .generate(friction: 0.33, restitution: 0.6), mode: .kinematic)
            sphere.physicsBody?.isContinuousCollisionDetectionEnabled = true
            sphere.position = RadioTuningShot.origin
            tray.addChild(sphere)
            ball = sphere
        }

        private func collided(_ event: CollisionEvents.Began) {
            guard let ball, let age = flight?.age else { return }
            let target: Entity
            if event.entityA === ball { target = event.entityB }
            else if event.entityB === ball { target = event.entityA }
            else { return }
            if let signal = Signal(rawValue: target.name) {
                guard flight?.registerHit() == true else { return }
                // Low-speed contacts often settle against the grille. The spring releases once,
                // proportional to the measured contact impulse, on the next physics frame.
                springImpulse = min(mass * 0.54, event.impulse * 0.7)
                game.pick(signal)
            } else if age - lastImpact > 0.14, event.impulse > 0.002 {
                lastImpact = age
                impact.impactOccurred(intensity: min(0.7, CGFloat(event.impulse) * 12))
            }
        }

        private func tick(_ delta: TimeInterval) {
            guard let ball, flight != nil else { return }
            if springImpulse > 0 {
                ball.applyLinearImpulse([0, 0, springImpulse], relativeTo: tray)
                springImpulse = 0
                return
            }
            let velocity = ball.physicsMotion?.linearVelocity ?? .zero
            let speed = simd_length(velocity)
            if speed.isFinite, speed > RadioTuningShot.speedLimit {
                ball.physicsMotion?.linearVelocity = velocity * (RadioTuningShot.speedLimit / speed)
            }
            if !speed.isFinite || ball.position.y < -0.04 || flight?.shouldReturn(delta: delta, speed: speed) == true {
                let missed = flight?.contacted == false
                resetBall()
                if missed { game.missed() }
            }
        }

        private func fixedBlock(size: SIMD3<Float>, at point: SIMD3<Float>, color: UIColor,
                                restitution: Float, parent: Entity) -> ModelEntity {
            let cube = ModelEntity(mesh: .generateBox(size: size, cornerRadius: 0.003),
                                   materials: [SimpleMaterial(color: color, roughness: 0.6, isMetallic: false)])
            let shape = ShapeResource.generateBox(size: size)
            cube.collision = CollisionComponent(shapes: [shape])
            cube.physicsBody = PhysicsBodyComponent(shapes: [shape], mass: 1,
                material: .generate(friction: 0.22, restitution: restitution), mode: .static)
            cube.position = point
            parent.addChild(cube)
            return cube
        }

        private func buildTable() {
            let felt = UIColor(red: 0.05, green: 0.30, blue: 0.28, alpha: 1) // native-ok: fixed scene palette of the game art (city-play port)
            _ = fixedBlock(size: [0.323, 0.012, 0.35], at: [0, -0.006, 0], color: felt, restitution: 0.1, parent: tray)
            // The front rail stays low so the player sees the ball in its cradle.
            for side: Float in [-1, 1] {
                _ = fixedBlock(size: [0.012, 0.070, 0.35], at: [0.155 * side, 0.035, 0],
                               color: .brown, restitution: 0.86, parent: tray)
                let h: Float = side > 0 ? 0.025 : 0.07
                _ = fixedBlock(size: [0.298, h, 0.012], at: [0, h / 2, 0.169 * side],
                               color: .brown, restitution: 0.86, parent: tray)
            }
            let bead = MeshResource.generateSphere(radius: 0.0027)
            for _ in 0..<18 {
                let dot = ModelEntity(mesh: bead, materials: [UnlitMaterial(color: .systemYellow)])
                dot.isEnabled = false
                tray.addChild(dot)
                dots.append(dot)
            }
        }

        private func makeBeacon(_ signal: Signal) -> Entity {
            let body = Entity()
            let caseColor = UIColor(red: 0.28, green: 0.13, blue: 0.06, alpha: 1) // native-ok: fixed scene palette of the game art (city-play port)
            let cabinet = fixedBlock(size: [0.078, 0.060, 0.062], at: [0, -0.012, 0],
                                     color: caseColor, restitution: 0.9, parent: body)
            cabinet.name = signal.rawValue
            let ink = UnlitMaterial(color: .white)
            func box(_ size: SIMD3<Float>, at offset: SIMD3<Float>, color: UIColor = .white) {
                let part = ModelEntity(mesh: .generateBox(size: size, cornerRadius: 0.0006),
                                       materials: [UnlitMaterial(color: color)])
                part.position = offset
                body.addChild(part)
            }
            // Grille, brass tuning knob and a luminous scale on a walnut cabinet.
            for i in 0..<6 {
                box([0.003, 0.021, 0.002], at: [-0.03 + Float(i) * 0.006, -0.021, 0.031], color: .black)
            }
            let knob = ModelEntity(mesh: .generateSphere(radius: 0.010),
                                   materials: [SimpleMaterial(color: .systemYellow, isMetallic: true)])
            knob.position = [0.021, -0.021, 0.031]
            body.addChild(knob)
            let plate = ModelEntity(mesh: .generateBox(size: [0.068, 0.012, 0.004], cornerRadius: 0.002),
                                    materials: [UnlitMaterial(color: .darkGray)])
            plate.position = [0, 0.006, 0.032]
            body.addChild(plate)
            lights[signal] = plate
            switch signal {
            case .bridge:
                box([0.066, 0.007, 0.01], at: [0, 0.042, -0.018])
                for x: Float in [-0.021, 0.021] { box([0.007, 0.034, 0.01], at: [x, 0.035, -0.018]) }
            case .rain:
                for x: Float in [-0.018, 0, 0.018] {
                    let h: Float = x == 0 ? 0.035 : 0.023
                    box([0.006, h, 0.008], at: [x, 0.018 + h / 2, -0.018])
                }
            case .lamp:
                box([0.006, 0.025, 0.006], at: [0, 0.030, -0.018])
                let globe = ModelEntity(mesh: .generateSphere(radius: 0.012), materials: [ink])
                globe.position = [0, 0.049, -0.018]
                body.addChild(globe)
            }
            let label = ModelEntity(mesh: .generateText(signal.rawValue, extrusionDepth: 0.001,
                font: .boldSystemFont(ofSize: 0.027)), materials: [ink])
            let bounds = label.visualBounds(relativeTo: label)
            label.orientation = simd_quatf(angle: -.pi / 2, axis: [1, 0, 0])
            label.position = [-bounds.center.x, 0.019, 0.010 + bounds.center.y]
            body.addChild(label)
            return body
        }

        func updateLights() {
            for (signal, plate) in lights where game.lit.contains(signal) {
                plate.model?.materials = [UnlitMaterial(color: .systemOrange)]
                if plate.children.isEmpty {
                    let bulb = PointLight()
                    bulb.light.color = .orange
                    bulb.light.intensity = 0.6
                    bulb.light.attenuationRadius = 0.10
                    bulb.position = [0, 0.006, 0.012]
                    plate.addChild(bulb)
                }
            }
        }

        func stop() {
            collisions?.cancel()
            updates?.cancel()
            collisions = nil
            updates = nil
            flight = nil
            ball = nil
            dots.removeAll()
            lights.removeAll()
            if game.usesCamera {
                view?.session.delegate = nil
                view?.session.pause()
            }
            view?.scene.anchors.removeAll()
            view = nil
        }

        nonisolated func session(_ session: ARSession, cameraDidChangeTrackingState camera: ARCamera) {
            switch camera.trackingState {
            case .normal, .limited(.initializing): break
            default: fail()
            }
        }

        nonisolated func sessionWasInterrupted(_ session: ARSession) { fail() }
        nonisolated func session(_ session: ARSession, didFailWithError error: Error) { fail() }

        nonisolated private func fail() {
            Task { @MainActor [weak self] in
                guard let self, self.view != nil else { return }
                self.stop()
                self.game.failure()
            }
        }
    }
}
