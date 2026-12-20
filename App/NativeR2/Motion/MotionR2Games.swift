import SwiftUI
import SpriteKit

// R3 scratch-to-win tiles, R4 snow globe (shake → particles settle).

// MARK: - R3 Scratch tiles

/// Coverage of one scratch tile on a coarse grid; a tile counts as scratched at `threshold` (60 %).
struct MotionR2ScratchCoverage: Equatable {
    static let side = 12
    var cells: Set<Int> = []
    var fraction: Double { Double(cells.count) / Double(Self.side * Self.side) }

    /// Marks the cells under a brush of `radius` at `point` in a tile of `size`.
    mutating func scratch(at point: CGPoint, radius: CGFloat, in size: CGSize) {
        guard size.width > 0, size.height > 0 else { return }
        let side = Self.side
        let cellWidth = size.width / CGFloat(side)
        let cellHeight = size.height / CGFloat(side)
        for row in 0..<side {
            for column in 0..<side {
                let center = CGPoint(x: (CGFloat(column) + 0.5) * cellWidth, y: (CGFloat(row) + 0.5) * cellHeight)
                if hypot(center.x - point.x, center.y - point.y) <= radius { cells.insert(row * side + column) }
            }
        }
    }
}

/// R3: three (or `prizes.count`) tiles, each a `Canvas` cover erased by a `DragGesture`. One selection haptic per tile
/// when it passes 60 %, which auto-completes the tile; `onComplete` when every tile is open. Reduce Motion: tap opens
/// a tile (fade). VoiceOver: each tile is a button "刮开第 n 格" with the prize as its value once open.
struct MotionR2ScratchTiles: View {
    let prizes: [String]
    var threshold: Double = 0.6
    var enabled: Bool = true
    var onComplete: (() -> Void)? = nil
    @State private var coverage: [Int: MotionR2ScratchCoverage] = [:]
    @State private var strokes: [Int: [CGPoint]] = [:]
    @State private var opened: Set<Int> = []
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        HStack(spacing: 10) {
            ForEach(Array(prizes.enumerated()), id: \.offset) { index, prize in
                tile(index: index, prize: prize)
            }
        }
        .sensoryFeedback(.selection, trigger: opened.count)
        .sensoryFeedback(.success, trigger: opened.count == prizes.count, condition: CYHapticTransition.turnedOn)
        .accessibilityIdentifier("motion2.scratch.tiles")
    }

    private func tile(index: Int, prize: String) -> some View {
        let isOpen = opened.contains(index)
        return ZStack {
            Text(verbatim: prize)
                .font(.headline)
                .multilineTextAlignment(.center)
                .minimumScaleFactor(0.7)
                .padding(6)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(.fill.tertiary, in: RoundedRectangle(cornerRadius: CYRadius.card, style: .continuous))
                .accessibilityHidden(true)
            if !isOpen { cover(index: index).transition(.opacity) }
        }
        .frame(minHeight: 96)
        .fixedSize(horizontal: false, vertical: true)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("motion2.scratch.tile \(index + 1)"))
        .accessibilityValue(isOpen ? Text(verbatim: prize) : Text("motion2.scratch.covered"))
        .accessibilityAddTraits(isOpen ? [] : .isButton)
        .accessibilityAction { open(index) }
    }

    private func cover(index: Int) -> some View {
        GeometryReader { proxy in
            Canvas { context, size in
                context.fill(Path(roundedRect: CGRect(origin: .zero, size: size), cornerRadius: CYRadius.card), with: .color(.gray))
                context.blendMode = .destinationOut
                for point in strokes[index] ?? [] {
                    context.fill(Path(ellipseIn: CGRect(x: point.x - 18, y: point.y - 18, width: 36, height: 36)), with: .color(.black))
                }
            }
            .compositingGroup()
            .overlay {
                Image(systemName: "hand.draw").font(.title3).foregroundStyle(CYDS.Tone.onMedia).allowsHitTesting(false).accessibilityHidden(true)
            }
            .contentShape(Rectangle())
            .gesture(scratchGesture(index: index, size: proxy.size))
            .onTapGesture { if reduceMotion { open(index) } }
        }
    }

    private func scratchGesture(index: Int, size: CGSize) -> some Gesture {
        DragGesture(minimumDistance: 0)
            .onChanged { value in
                guard enabled, !opened.contains(index) else { return }
                strokes[index, default: []].append(value.location)
                var tileCoverage = coverage[index] ?? MotionR2ScratchCoverage()
                tileCoverage.scratch(at: value.location, radius: 18, in: size)
                coverage[index] = tileCoverage
                if tileCoverage.fraction >= threshold { open(index) }
            }
    }

    private func open(_ index: Int) {
        guard enabled, !opened.contains(index) else { return }
        withAnimation(CYMotion.token(.smooth, reduceMotion: reduceMotion)) { _ = opened.insert(index) }
        if prizes.indices.contains(index) { MotionR2.announce(verbatim: prizes[index]) }
        if opened.count == prizes.count { onComplete?() }
    }
}

// MARK: - R4 Snow globe

/// One particle of the globe: a fixed seed for its column, size and fall speed.
private struct MotionR2Flake {
    let x: Double
    let size: Double
    let speed: Double
    let drift: Double
}

/// SpriteKit runs only during a burst. The existing Canvas draws the same resting frame.
enum MotionR2SnowScene {
    static let settleSeconds = 2.4
    private static let flakes: [MotionR2Flake] = (0..<48).map { index in
        let a = Double((index * 37) % 100) / 100
        let b = Double((index * 61) % 100) / 100
        let c = Double((index * 17) % 100) / 100
        return MotionR2Flake(x: 0.15 + a * 0.7, size: 2 + b * 3, speed: 0.6 + c * 0.6, drift: (b - 0.5) * 0.2)
    }

    static func frame(_ index: Int, size: CGSize, elapsed: TimeInterval) -> CGRect? {
        let radius = min(size.width, size.height) / 2
        let center = CGPoint(x: size.width / 2, y: size.height / 2)
        let time = min(settleSeconds, max(0, elapsed))
        let t = time / settleSeconds
        let flake = flakes[index]
        let fall = 1 - pow(1 - t, 2)
        let settledY = 0.78 + Double(index % 5) * 0.035
        let thrownY = 0.12 + Double(index % 7) * 0.05
        let y = thrownY + (settledY - thrownY) * min(1, fall * (0.8 + 0.2 * flake.speed) * 1.1)
        let wobble = sin(time * 6 + Double(index)) * flake.drift * (1 - t)
        let point = CGPoint(x: center.x + CGFloat(flake.x - 0.5 + wobble) * radius * 1.6,
                            y: center.y + CGFloat(y - 0.5) * radius * 1.8)
        guard hypot(point.x - center.x, point.y - center.y) < radius - 4 else { return nil }
        return CGRect(x: point.x, y: point.y, width: flake.size, height: flake.size)
    }

    @MainActor static func make(tint: UIColor) -> SKScene {
        let scene = SKScene(size: CGSize(width: 180, height: 180))
        scene.backgroundColor = .clear
        scene.scaleMode = .resizeFill
        let image = UIGraphicsImageRenderer(size: CGSize(width: 5, height: 5)).image { _ in
            let dot = UIBezierPath(ovalIn: CGRect(x: 0.25, y: 0.25, width: 4.5, height: 4.5))
            UIColor.white.withAlphaComponent(0.9).setFill(); dot.fill()
            tint.withAlphaComponent(0.4).setStroke(); dot.lineWidth = 0.5; dot.stroke()
        }
        let texture = SKTexture(image: image)
        for _ in flakes {
            let node = SKSpriteNode(texture: texture)
            node.isHidden = true
            scene.addChild(node)
        }
        return scene
    }

    @MainActor static func stir(_ scene: SKScene) {
        scene.run(.customAction(withDuration: settleSeconds) { root, time in
            guard let scene = root as? SKScene else { return }
            for (index, node) in scene.children.enumerated() {
                guard let rect = frame(index, size: scene.size, elapsed: time) else { node.isHidden = true; continue }
                node.isHidden = false
                node.position = CGPoint(x: rect.midX, y: scene.size.height - rect.midY)
                (node as? SKSpriteNode)?.size = rect.size
            }
        }, withKey: "snowfall")
    }

    static func drawRest(in context: inout GraphicsContext, size: CGSize, tint: Color) {
        for index in flakes.indices {
            guard let rect = frame(index, size: size, elapsed: settleSeconds) else { continue }
            context.fill(Path(ellipseIn: rect), with: .color(.white.opacity(0.9)))
            context.stroke(Path(ellipseIn: rect), with: .color(tint.opacity(0.4)), lineWidth: 0.5)
        }
    }
}

struct MotionR2SnowGlobe: View {
    var shakes: Int = 0
    var stirsOnShake: Bool = false
    var tint: Color = CYColor.brand
    @State private var scene: SKScene?
    @State private var burst = 0
    @State private var particlesAllowed = CYLightBudget.particlesAllowed
    @Environment(\.scenePhase) private var phase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var live: Bool { phase == .active && particlesAllowed && MotionR2.live(reduceMotion: reduceMotion) }

    var body: some View {
        Group {
            if let scene, live {
                SpriteView(scene: scene, preferredFramesPerSecond: 30, options: [.allowsTransparency, .ignoresSiblingOrder])
                    .task(id: burst) {
                        do { try await Task.sleep(for: .seconds(MotionR2SnowScene.settleSeconds)) } catch { return }
                        retire()
                    }
            } else {
                Canvas { context, size in MotionR2SnowScene.drawRest(in: &context, size: size, tint: tint) }
            }
        }
        .allowsHitTesting(false)
        .aspectRatio(1, contentMode: .fit)
        .frame(maxWidth: 180)
        .frame(maxWidth: .infinity)
        .background { globe }
        .accessibilityHidden(true)
        .onChange(of: shakes) { _, _ in stir() }
        .cyOnShake(enabled: stirsOnShake && live) { stir() }
        .onReceive(NotificationCenter.default.publisher(for: .NSProcessInfoPowerStateDidChange)) { _ in particlesAllowed = CYLightBudget.particlesAllowed }
        .onReceive(NotificationCenter.default.publisher(for: ProcessInfo.thermalStateDidChangeNotification)) { _ in particlesAllowed = CYLightBudget.particlesAllowed }
        .onChange(of: live) { _, enabled in if !enabled { retire() } }
        .onDisappear { retire() }
        .accessibilityIdentifier("motion2.snowGlobe")
    }

    private var globe: some View {
        ZStack(alignment: .bottom) {
            Circle().fill(tint.opacity(0.12))
            Circle().strokeBorder(tint.opacity(0.35), lineWidth: 2)
        }
        .aspectRatio(1, contentMode: .fit)
        .frame(maxWidth: 180)
    }

    private func stir() {
        guard live else { return }
        let current = scene ?? MotionR2SnowScene.make(tint: UIColor(tint))
        MotionR2SnowScene.stir(current)
        scene = current; burst += 1
    }

    private func retire() {
        scene?.removeAllActions()
        scene = nil
    }
}

#Preview("Motion r2 games") {
    VStack(spacing: 24) {
        MotionR2ScratchTiles(prizes: ["10 积分", "谢谢参与", "徽章"])
        MotionR2SnowGlobe(shakes: 1, stirsOnShake: true)
    }
    .padding()
}
