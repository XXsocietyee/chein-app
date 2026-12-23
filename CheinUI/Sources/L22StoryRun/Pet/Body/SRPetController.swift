#if canImport(UIKit)
import SwiftUI
import UIKit

/// 站在地上的那只：走、跳、压扁、说话。掷骰、摇球、宠物模式都用它。
@MainActor final class SRPetController: ObservableObject, DGPetHandle {
    let pet: DGPet, player: SRPetPlayer
    var camera: DGCamera { didSet { if camera != oldValue { changed() } } }
    /// 头顶到脚几个单位。
    var tall = 11.0 { didSet { if tall != oldValue { changed() } } }
    var reduced = false { didSet { guard reduced != oldValue else { return }; player.reduced = reduced; if reduced { body.settle() }; changed() } }
    weak var feel: DGFeelSink?
    /// 走到了。
    var onArrive: () -> Void = {}
    /// 每一帧位置变了：地面的光和倒影跟着它。
    var onMove: (DGGround) -> Void = { _ in }

    struct Bubble: Equatable { var text: String, x = 0.0, y = 0.0 }
    @Published private(set) var bubble: Bubble?

    private(set) var walk: SRPetWalk, body = SRPetBody()
    private var clip = DGPetClip.idle, frame: Int?, clipLeft: Double?, bubbleLeft: Double?
    fileprivate weak var canvas: SRPetCanvas?

    init(pet: DGPet, camera: DGCamera, spot: DGGround = DGGround(distance: 39, x: -2.5), size: SRPetSource.Size = .stage) {
        self.pet = pet; self.camera = camera; walk = SRPetWalk(at: spot); player = SRPetPlayer(pet: pet, size: size)
        player.onImage = { [weak self] in self?.changed() }
    }

    var spot: DGGround { walk.spot }
    var place: SRPetPlace { .make(camera: camera, spot: walk.spot, tall: tall, body: body) }
    var headOnScreen: (x: Double, y: Double) { place.head }

    func play(_ clip: DGPetClip, duration: Double?) { self.clip = clip; frame = nil; clipLeft = duration; apply() }
    func hold(_ clip: DGPetClip, frame: Int) { self.clip = clip; self.frame = frame; clipLeft = nil; apply() }
    func walk(to spot: DGGround, speed: Double) {
        if reduced { walk.jump(to: spot); onMove(spot); apply(); onArrive() } else { walk.go(to: spot, speed: speed); apply() }
    }
    /// 直接站过去，不走。
    func put(at spot: DGGround) { walk.jump(to: spot); onMove(spot); apply() }
    func hop(_ height: Double) { if !reduced { body.hop(height); feel?.feel(.petHop, strength: 1); changed() } }
    func squash(_ amount: Double) { if !reduced { body.squash(amount); changed() } }
    func lean(_ amount: Double) { if !reduced { body.lean(amount); changed() } }
    func say(_ text: String?, duration: Double?) {
        guard let text = text.map(pet.fill), !text.isEmpty else { bubble = nil; bubbleLeft = nil; return }
        let head = place.head
        bubble = Bubble(text: text, x: head.x, y: head.y); bubbleLeft = duration
        UIAccessibility.post(notification: .announcement, argument: "\(pet.name)：\(text)")
        canvas?.wake()
    }

    /// 走着的时候脚归走路管，到了才做别的动作；要做几秒的，从站定那一刻算。
    private func apply() {
        if walk.isWalking { player.set(walk.clip == .idle ? .walkf : walk.clip) } else { player.set(clip, frame: frame) }
        changed()
    }
    private func changed() { follow(); canvas?.draw(self); canvas?.wake() }
    private func follow() {
        guard var next = bubble else { return }
        let head = place.head
        if abs(next.x - head.x) + abs(next.y - head.y) > 0.3 { next.x = head.x; next.y = head.y; bubble = next }
    }

    /// 走一帧；返回还要不要接着走，和要多密。
    fileprivate func step(_ dt: Double) -> Int {
        let wasWalking = walk.isWalking
        if wasWalking {
            walk.step(dt); onMove(walk.spot)
            player.set(walk.isWalking ? walk.clip : clip, frame: walk.isWalking ? nil : frame)
        } else if let left = clipLeft {
            clipLeft = left - dt
            if left <= dt { clipLeft = nil; clip = .idle; frame = nil; player.set(.idle) }
        }
        if let left = bubbleLeft { bubbleLeft = left - dt; if left <= dt { bubble = nil; bubbleLeft = nil } }
        body.step(dt)
        player.step(dt, rate: wasWalking ? walk.rate : 1)
        follow()
        canvas?.draw(self)
        if wasWalking, !walk.isWalking { onArrive() }
        if walk.isWalking || !body.isResting { return 60 }
        return reduced ? (clipLeft != nil || bubbleLeft != nil ? 10 : 0) : frame != nil && clipLeft == nil && bubbleLeft == nil ? 10 : 30
    }
}

/// 两张图叠着放，下面一块影子。只挪图层，不为每一帧新建图片。
final class SRPetCanvas: UIView {
    private weak var controller: SRPetController?
    private let shadow = CAGradientLayer(), ghost = CAShapeLayer(), sheets = [CALayer(), CALayer()]
    private var link: CADisplayLink?, last = 0.0, isOnScreen = false

    init(controller: SRPetController) {
        self.controller = controller
        super.init(frame: .zero)
        isUserInteractionEnabled = false
        shadow.type = .radial; shadow.startPoint = CGPoint(x: 0.5, y: 0.5); shadow.endPoint = CGPoint(x: 1, y: 1)
        shadow.colors = [UIColor.black.cgColor, UIColor.black.withAlphaComponent(0.45).cgColor, UIColor.clear.cgColor]; shadow.locations = [0, 0.45, 1]
        ghost.fillColor = UIColor.gray.withAlphaComponent(0.35).cgColor
        for l in [shadow, ghost] + sheets { layer.addSublayer(l); l.actions = ["position": NSNull(), "bounds": NSNull(), "contents": NSNull(), "contentsRect": NSNull(), "opacity": NSNull(), "transform": NSNull(), "path": NSNull(), "hidden": NSNull()] }
        for l in sheets { l.contentsGravity = .resize; l.minificationFilter = .trilinear; l.anchorPoint = CGPoint(x: 0.5, y: 1 - SRPetPlace.foot) }
        NotificationCenter.default.addObserver(self, selector: #selector(pause), name: UIApplication.didEnterBackgroundNotification, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(resume), name: UIApplication.willEnterForegroundNotification, object: nil)
    }
    @available(*, unavailable) required init?(coder: NSCoder) { fatalError("只从代码里建") }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        isOnScreen = window != nil
        if isOnScreen { controller?.canvas = self; if let controller { draw(controller) }; wake() } else { stop() }
    }
    @objc private func pause() { link?.isPaused = true }
    @objc private func resume() { wake() }

    func wake() {
        guard isOnScreen else { return }
        if link == nil {
            let l = CADisplayLink(target: SRPetTick(self), selector: #selector(SRPetTick.tick(_:)))
            l.add(to: .main, forMode: .common); link = l
        }
        guard link?.isPaused != false || last == 0 else { return }
        last = 0; link?.isPaused = false
    }
    func stop() { link?.invalidate(); link = nil; last = 0 }

    fileprivate func tick(_ l: CADisplayLink) {
        guard let controller else { return stop() }
        let dt = last == 0 ? 0 : min(0.25, l.timestamp - last)
        last = l.timestamp
        let rate = controller.step(dt)
        if rate == 0 { l.isPaused = true; last = 0; return }
        let want = CAFrameRateRange(minimum: Float(min(10, rate)), maximum: Float(rate), preferred: Float(rate))
        if l.preferredFrameRateRange != want { l.preferredFrameRateRange = want }
    }

    fileprivate func draw(_ c: SRPetController) {
        let p = c.place, layers = c.player.layers, flip = c.walk.isWalking && c.walk.isFlipped ? -1.0 : 1.0
        CATransaction.begin(); CATransaction.setDisableActions(true)
        shadow.frame = CGRect(x: p.shadow.x, y: p.shadow.y, width: p.shadow.width, height: p.shadow.height); shadow.opacity = Float(p.shadowAlpha)
        // 压扁拉高以脚为准，歪是脚不动、头挪开。
        let shape = CGAffineTransform(a: p.scaleX * flip, b: 0, c: -p.shear * p.scaleY, d: p.scaleY, tx: 0, ty: 0)
        for (i, l) in sheets.enumerated() {
            guard i < layers.count else { l.isHidden = true; l.contents = nil; continue }
            l.isHidden = false
            l.bounds = CGRect(x: 0, y: 0, width: p.cell.width, height: p.cell.height)
            l.position = CGPoint(x: p.cell.x + p.cell.width / 2, y: p.cell.y + p.cell.height * (1 - SRPetPlace.foot))
            l.contents = layers[i].image; l.contentsRect = layers[i].unit; l.opacity = Float(layers[i].alpha); l.setAffineTransform(shape)
        }
        // 图一张都没到：先立一个淡影子，不空着，也不拿别的宠物顶。
        ghost.isHidden = !layers.isEmpty
        if !ghost.isHidden { ghost.path = CGPath(ellipseIn: CGRect(x: p.touch.x, y: p.touch.y, width: p.touch.width, height: p.touch.height), transform: nil) }
        CATransaction.commit()
    }
}
/// 定时器会一直抓着它的目标，隔一层，免得画面关了还放不掉。
private final class SRPetTick: NSObject {
    weak var canvas: SRPetCanvas?
    init(_ canvas: SRPetCanvas) { self.canvas = canvas }
    @MainActor @objc func tick(_ link: CADisplayLink) { if let canvas { canvas.tick(link) } else { link.invalidate() } }
}

private struct SRPetSurface: UIViewRepresentable {
    let controller: SRPetController
    func makeUIView(context: Context) -> SRPetCanvas { SRPetCanvas(controller: controller) }
    func updateUIView(_ view: SRPetCanvas, context: Context) { view.wake() }
    static func dismantleUIView(_ view: SRPetCanvas, coordinator: ()) { view.stop() }
}

/// 铺满全屏的一层：宠物、影子、气泡。大小要和 controller.camera 的宽高一样。
struct SRPetView: View {
    @ObservedObject var controller: SRPetController
    /// 气泡最高到哪里，不压顶栏。
    var top = 60.0
    var onTap: (() -> Void)?
    @Environment(\.accessibilityReduceMotion) private var reduced
    @State private var size = CGSize(width: 120, height: 46)

    var body: some View {
        ZStack(alignment: .topLeading) {
            SRPetSurface(controller: controller).accessibilityHidden(true)
            if let onTap {
                let t = controller.place.touch
                Button(controller.pet.name, action: onTap).buttonStyle(SRPetHit()).frame(width: t.width, height: t.height).offset(x: t.x, y: t.y)
            }
            if let bubble = controller.bubble {
                let at = SRPetPlace.bubble(head: (bubble.x, bubble.y), width: size.width, height: size.height, screen: controller.camera.width, top: top)
                SRPetBubble(text: bubble.text, tail: at.tail)
                    .frame(maxWidth: 270)
                    .fixedSize()
                    .background { GeometryReader { g in Color.clear.onChange(of: g.size, initial: true) { _, now in size = now } } }
                    .position(x: at.x, y: at.y)
                    .transition(.opacity)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)   // 说的时候已经念过一遍
            }
        }
        .frame(width: controller.camera.width, height: controller.camera.height, alignment: .topLeading)
        .animation(.easeInOut(duration: 0.22), value: controller.bubble?.text)
        .onChange(of: reduced, initial: true) { _, on in controller.reduced = on }
    }
}
private struct SRPetHit: ButtonStyle { func makeBody(configuration: Configuration) -> some View { Color.clear.contentShape(Rectangle()) } }

/// 白底黑字的一句话，尾巴指着头。
struct SRPetBubble: View {
    let text: String
    var tail = 0.0, underlined = false
    var body: some View {
        Text(text)
            .font(.callout.weight(.medium)).underline(underlined)
            .foregroundStyle(Color(white: 0.07))
            .multilineTextAlignment(.leading)
            .padding(.vertical, 13).padding(.horizontal, 18)
            .background {
                RoundedRectangle(cornerRadius: 22, style: .continuous).fill(.white)
                    .overlay(alignment: .bottom) {
                        RoundedRectangle(cornerRadius: 3).fill(.white).frame(width: 14, height: 14).rotationEffect(.degrees(45)).offset(x: tail, y: 5)
                    }
                    .compositingGroup().shadow(color: .black.opacity(0.18), radius: 12, y: 6)
            }
    }
}
#endif
