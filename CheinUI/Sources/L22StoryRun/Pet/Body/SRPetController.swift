#if canImport(UIKit)
import CheinAssets
import SpriteKit
import SwiftUI
import UIKit

/// 站在地上的那只：走、跳、压扁、说话。掷骰、摇球、宠物模式都用它。
@MainActor final class SRPetController: ObservableObject, DGPetHandle {
    let pet: DGPet, player: SRPetPlayer, shape: SRPetShape
    var camera: DGCamera { didSet { if camera != oldValue { changed() } } }
    /// 头顶到脚几个单位。
    var tall = 11.0 { didSet { if tall != oldValue { changed() } } }
    /// 地有多湿（SRGroundTone.wet）。湿地上照出它的倒影，跟着水波晃。
    var wet = 0.0 { didSet { if wet != oldValue { changed() } } }
    /// 脚下铺的是哪张场景图：倒影只留在图上湿的地方。没有就整块照。
    var scene: SRScenePictures.Scene? { didSet { if scene != oldValue { changed() } } }
    fileprivate private(set) var time = 0.0
    var reduced = false { didSet { guard reduced != oldValue else { return }; player.reduced = reduced; if reduced { body.settle() }; changed() } }
    weak var feel: DGFeelSink?
    /// 走到了。
    var onArrive: () -> Void = {}
    /// 每一帧位置变了：地面的光和倒影跟着它。
    var onMove: (DGGround) -> Void = { _ in }

    struct Bubble: Equatable { var text: String, x = 0.0, y = 0.0 }
    @Published private(set) var bubble: Bubble?
    /// 收场时让给右下角那只了：台上立刻不画，一屏只有一只。
    @Published var isHandedOver = false
    /// 截图用：停在这一刻，一帧也不再走。
    var isHalted = false
    /// 手指点得到的一块。走着的时候不跟，站定了才挪过去。
    @Published private(set) var touch = SRPetPlace.Box(x: 0, y: 0, width: 0, height: 0)

    /// 星尘里轻：浮在地上一点点，跳起来、扔出去都落得慢。
    var isLight = false { didSet { if isLight != oldValue { body.isLight = isLight; changed() } } }
    private var hover: Double { isLight ? 0.7 + (reduced ? 0 : sin(time / 0.7) * 0.22) : 0 }
    /// 每画一帧叫一次：骰子照在它身上的光跟着。
    var onDraw: (() -> Void)?
    /// 每一帧先叫它：手拎着、飞着的时候，位置由它算。
    var onFrame: ((Double) -> Void)?
    /// 至少一秒画几次。手在身上时要 60，减弱动态里等着打瞌睡时 10 就够。
    var pace = 0 { didSet { if pace > oldValue { canvas?.wake() } } }

    /// 落地扬的灰什么颜色：地面亮的那一种。
    var dust = "#9a9a9a"
    /// 影子的颜色跟着地面走：纸本褐、末世蓝灰、城市黑。
    var shade = "#000000" { didSet { if shade != oldValue { changed() } } }

    private(set) var walk: SRPetWalk, body = SRPetBody(), puffs = SRPetPuffs()
    private var random = SystemRandomNumberGenerator()
    private var clip = DGPetClip.idle, frame: Int?, clipLeft: Double?, bubbleLeft: Double?
    fileprivate weak var canvas: SRPetCanvas?

    init(pet: DGPet, camera: DGCamera, spot: DGGround = DGGround(distance: 39, x: -2.5), size: SRPetSource.Size = .stage) {
        self.pet = pet; shape = .of(pet); self.camera = camera; walk = SRPetWalk(at: spot); player = SRPetPlayer(pet: pet, size: size)
        player.onImage = { [weak self] in self?.changed() }
    }

    var spot: DGGround { walk.spot }
    var place: SRPetPlace { .make(camera: camera, spot: walk.spot, tall: tall, body: body, shape: shape, hover: hover) }
    var headOnScreen: (x: Double, y: Double) { place.head }

    func play(_ clip: DGPetClip, duration: Double?) { self.clip = clip; frame = nil; clipLeft = duration; apply() }
    func hold(_ clip: DGPetClip, frame: Int) { self.clip = clip; self.frame = frame; clipLeft = nil; apply() }
    func walk(to spot: DGGround, speed: Double) {
        if reduced { walk.jump(to: spot); onMove(spot); apply(); onArrive() } else { walk.go(to: spot, speed: speed); apply() }
    }
    /// 较量里换位置：滑过去，不迈步。
    func slide(to spot: DGGround, quick: Double) { if reduced { put(at: spot) } else { walk.slide(to: spot, quick: quick); apply() } }
    /// 走回家：快慢照网页。
    func walkHome(to spot: DGGround) { if reduced { walk(to: spot, speed: 20) } else { walk.goHome(to: spot); apply() } }
    /// 直接站过去，不走。
    func put(at spot: DGGround) { walk.jump(to: spot); onMove(spot); apply() }
    func hop(_ height: Double) { if !reduced { body.hop(height); feel?.feel(.petHop, strength: 1); changed() } }
    func squash(_ amount: Double) { if !reduced { body.squash(amount); changed() } }
    func lean(_ amount: Double) { if !reduced { body.lean(amount); changed() } }
    // MARK: 手在它身上。点了算什么、说什么由宠物模式定，这里只管身子怎么动。

    /// 屏幕上这一点在它身上哪里：u 离中间多远，v 离脚多高，都按身高算；isOn 是有没有碰着它。
    func locate(x: Double, y: Double) -> (u: Double, v: Double, isOn: Bool) {
        let at = camera.project(walk.spot), h = max(1, tall * at.scale), u = (x - at.x) / h, v = (at.y - (body.height + hover) * at.scale - y) / h
        return (u, v, v * h > -8 && v * h < shape.tall * h + 6 && abs(u) * h < max(26, h * min(0.56, shape.half * 1.1)))
    }
    func press(x: Double, y: Double) { let p = locate(x: x, y: y); if !reduced { body.press(u: p.u, v: p.v); nudged() } }
    /// 看着手指在的那一边；nil 是不看了。
    func look(at x: Double?) {
        let u = x.map { ($0 - camera.project(walk.spot).x) / max(1, tall * camera.scale(at: walk.spot.distance)) }
        body.look(toward: reduced ? nil : u); nudged()
    }
    /// 站住，不往前走了。
    func halt() { guard walk.isWalking else { return }; let here = walk.spot; walk.jump(to: here); apply() }
    /// 自己轻轻跳一下，手上没有感觉。
    func bounce(_ height: Double) { if !reduced { body.hop(height); nudged() } }
    /// 手指挪到这儿，刚才挪了 dx、dy 点。
    func stroke(x: Double, y: Double, dx: Double, dy: Double) {
        guard !reduced else { return }
        let p = locate(x: x, y: y), h = max(1, tall * camera.scale(at: walk.spot.distance))
        body.stroke(u: p.u, v: p.v, du: dx / h, dv: -dy / h); nudged()
    }
    func release() { body.release(); nudged() }
    /// 飞出一撮毛，来回摸每 150 点来一次。
    func tuft(x: Double, y: Double) {
        feel?.feel(.tap, strength: 0.35)
        guard !reduced else { return }
        let p = locate(x: x, y: y)
        puffs.add(1, at: DGGround(distance: walk.spot.distance - 0.3, x: walk.spot.x + p.u * tall), height: body.height + p.v * tall, small: true, color: shape.fur, using: &random)
        nudged()
    }
    /// 轻轻点了一下。返回点的是哪儿。
    @discardableResult func poke(x: Double, y: Double, times: Int) -> SRPetShape.Part {
        let p = locate(x: x, y: y), part = shape.part(at: p.v)
        if reduced { body.release() } else { body.poke(part, u: p.u, v: p.v, right: p.u > 0, times: times) }
        if part == .belly { play(.poke, duration: 1) }
        feel?.feel(.petHop, strength: 0.7); changed()
        return part
    }
    /// 拎起来，之后每一帧用 carry 告诉它在哪。
    func lift() { body.lift(gently: reduced); hold(.cheer, frame: 5); feel?.feel(.petHop, strength: 1); changed() }
    /// 拎着的时候手指在哪，它就该在哪；头顶被捏着，身子垂在下面。
    func held(x: Double, y: Double) -> (spot: DGGround, height: Double) {
        let k = camera.scale(at: walk.spot.distance)
        return (DGGround(distance: walk.spot.distance, x: (x - camera.width / 2) / k + camera.pan), max(0, DGCamera.eye - (y - camera.horizon) / k - tall * 0.82 * shape.tall / 0.98))
    }
    func carry(to spot: DGGround, height: Double, dt: Double) {
        guard body.isHeld, dt > 0 else { return }
        let side = (spot.x - walk.spot.x) / dt
        walk.jump(to: spot); onMove(spot)
        body.carry(height: height, sideSpeed: reduced ? 0 : side, dt: dt); nudged()
    }
    /// 扔出去以后每一帧叫一次。
    func fly(to spot: DGGround, height: Double) {
        guard body.isHeld else { return }
        walk.jump(to: spot); onMove(spot); body.fly(height: height); nudged()
    }
    /// 落地：墩一下，扬一圈灰。
    /// dust：掉进水里、落在垫子上时不扬灰。
    func land(dust hasDust: Bool = true) {
        body.land(); if reduced { body.settle() }
        if hasDust, !reduced { puffs.add(6, at: walk.spot, height: 0, small: false, color: dust, using: &random) }
        feel?.feel(.dieSettle, strength: 0.8); play(.idle, duration: nil)
    }

    func say(_ text: String?, duration: Double?) {
        guard let text = text.map(pet.fill), !text.isEmpty else { bubble = nil; bubbleLeft = nil; return }
        let head = place.speech
        bubble = Bubble(text: text, x: head.x, y: head.y)
        // 太长要拆成几段的，等最后一段说完再收。
        let say = SRPetPlace.say(width: camera.width, height: camera.height)
        bubbleLeft = duration.map { max($0, SRPetBubble.hold(text, say: say, widest: SRPetTalk.widest(screen: camera.width, side: say.side))) }
        UIAccessibility.post(notification: .announcement, argument: "\(pet.name)：\(text)")
        canvas?.wake()
    }

    /// 走着的时候脚归走路管，到了才做别的动作；要做几秒的，从站定那一刻算。
    private func apply() {
        if walk.isWalking { player.set(walk.clip == .idle ? .walkf : walk.clip) } else { player.set(clip, frame: frame) }
        changed()
    }
    private func changed() { follow(); stand(); canvas?.draw(self); onDraw?(); canvas?.wake() }
    /// 手指一秒能报一百多次，画还是一帧画一次：正在走帧就等下一帧。
    private func nudged() { if canvas?.isTicking == true { return }; changed() }
    private func stand() {
        guard !walk.isWalking else { return }
        let now = SRPetPlace.make(camera: camera, spot: walk.spot, tall: tall, body: SRPetBody(), shape: shape, hover: isLight ? 0.7 : 0).touch
        if now != touch { touch = now }
    }
    private func follow() {
        guard var next = bubble else { return }
        let head = place.speech
        if abs(next.x - head.x) + abs(next.y - head.y) > 0.3 { next.x = head.x; next.y = head.y; bubble = next }
    }

    /// 走一帧；返回还要不要接着走，和要多密。
    fileprivate func step(_ dt: Double) -> Int {
        if isHalted { canvas?.draw(self); onDraw?(); return 0 }
        if dt > 0 { onFrame?(dt) }
        let wasWalking = walk.isWalking
        if wasWalking {
            walk.step(dt); onMove(walk.spot)
            player.set(walk.isWalking ? walk.clip : clip, frame: walk.isWalking ? nil : frame)
        } else if let left = clipLeft {
            clipLeft = left - dt
            if left <= dt { clipLeft = nil; clip = .idle; frame = nil; player.set(.idle) }
        }
        let wasSliding = walk.slide != nil
        if wasSliding { walk.stepSlide(dt); onMove(walk.spot) }
        if let left = bubbleLeft { bubbleLeft = left - dt; if left <= dt { bubble = nil; bubbleLeft = nil } }
        body.step(dt); time += dt
        puffs.step(dt)
        player.step(dt, rate: wasWalking ? walk.rate : 1)
        follow()
        canvas?.draw(self); onDraw?()
        if wasWalking, !walk.isWalking { stand(); onArrive() }
        if wasSliding, walk.slide == nil { stand() }
        if walk.isWalking || walk.slide != nil || !body.isResting || !puffs.isEmpty || canvas?.isSoft == true { return 60 }
        return max(pace, reduced ? (clipLeft != nil || bubbleLeft != nil ? 10 : 0) : frame != nil && clipLeft == nil && bubbleLeft == nil && wet <= 0.3 && !isLight ? 10 : 30)
    }
}

/// 两张图叠着放，下面一块影子。只挪图层，不为每一帧新建图片。
final class SRPetCanvas: UIView {
    private weak var controller: SRPetController?
    private var shadeShown = ""
    private let shadow = CAGradientLayer(), ghost = CAShapeLayer(), sheets = [CALayer(), CALayer()]
    /// 倒影的细条，换动作叠化时两张各一组。干的地上不建。
    private let water = CALayer(); private var strips: [[CALayer]] = [[], []]
    /// 湿的地方在哪，拿来裁倒影。
    private var puddles: CALayer?, puddlesShown: String?
    private var link: CADisplayLink?, last = 0.0, isOnScreen = false
    /// 身子软的时候换这一张网来画；平时没有它，不费电。
    private var soft: SRPetSoftView?, tufts: [CAGradientLayer] = [], tuftColors: [String] = []
    fileprivate private(set) var isSoft = false
    fileprivate var isTicking: Bool { link?.isPaused == false && last != 0 }

    init(controller: SRPetController) {
        self.controller = controller
        super.init(frame: .zero)
        isUserInteractionEnabled = false
        shadow.type = .radial; shadow.startPoint = CGPoint(x: 0.5, y: 0.5); shadow.endPoint = CGPoint(x: 1, y: 1)
        shadow.locations = [0, 0.35, 1]
        ghost.fillColor = UIColor.gray.withAlphaComponent(0.35).cgColor
        layer.addSublayer(water)
        for l in [shadow, ghost] + sheets { layer.addSublayer(l) }
        for l in [shadow, ghost, water] + sheets { Self.silence(l) }
        for l in sheets { l.contentsGravity = .resize; l.minificationFilter = .trilinear }
        NotificationCenter.default.addObserver(self, selector: #selector(pause), name: UIApplication.didEnterBackgroundNotification, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(resume), name: UIApplication.willEnterForegroundNotification, object: nil)
    }
    private static func silence(_ l: CALayer) {
        l.actions = ["position": NSNull(), "bounds": NSNull(), "contents": NSNull(), "contentsRect": NSNull(), "opacity": NSNull(), "transform": NSNull(), "path": NSNull(), "hidden": NSNull()]
    }
    @available(*, unavailable) required init?(coder: NSCoder) { fatalError("只从代码里建") }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        isOnScreen = window != nil
        if isOnScreen { controller?.canvas = self; if let controller { draw(controller) }; wake() } else { stop() }
    }
    /// 切到后台：网那张画布的内容系统可能收走，先换回平的，回来再铺。
    @objc private func pause() { link?.isPaused = true; last = 0; flatten(); if let controller { draw(controller, flat: true) } }
    @objc private func resume() { wake() }
    private func flatten() { isSoft = false; soft?.rest() }

    func wake() {
        guard isOnScreen else { return }
        if link == nil {
            let l = CADisplayLink(target: SRPetTick(self), selector: #selector(SRPetTick.tick(_:)))
            l.add(to: .main, forMode: .common); link = l
        }
        guard link?.isPaused != false || last == 0 else { return }
        last = 0; link?.isPaused = false
    }
    func stop() { link?.invalidate(); link = nil; last = 0; soft?.close(); soft = nil; isSoft = false }

    fileprivate func tick(_ l: CADisplayLink) {
        guard let controller else { return stop() }
        let dt = last == 0 ? 0 : min(0.25, l.timestamp - last)
        last = l.timestamp
        let rate = controller.step(dt)
        if rate == 0 { l.isPaused = true; last = 0; return }
        let want = CAFrameRateRange(minimum: Float(min(10, rate)), maximum: Float(rate), preferred: Float(rate))
        if l.preferredFrameRateRange != want { l.preferredFrameRateRange = want }
    }

    fileprivate func draw(_ c: SRPetController, flat: Bool = false) {
        let p = c.place, layers = c.player.layers, flip = c.walk.isWalking && c.walk.isFlipped ? -1.0 : 1.0
        CATransaction.begin(); CATransaction.setDisableActions(true)
        if c.shade != shadeShown { shadeShown = c.shade; let k = SRDieSkin.rgb(c.shade), ink = UIColor(red: k.x, green: k.y, blue: k.z, alpha: 1); shadow.colors = [1, 0.55, 0].map { ink.withAlphaComponent($0).cgColor } }
        shadow.frame = CGRect(x: p.shadow.x, y: p.shadow.y, width: p.shadow.width, height: p.shadow.height); shadow.opacity = Float(p.shadowAlpha)
        // 压扁拉高以脚为准，歪是脚不动、头挪开。
        let shape = CGAffineTransform(a: p.scaleX * flip, b: 0, c: -p.shear * p.scaleY, d: p.scaleY, tx: 0, ty: 0)
        let isBent = !flat && bend(c, p, layers, flip)
        puff(c)
        for (i, l) in sheets.enumerated() {
            guard i < layers.count else { l.isHidden = true; l.contents = nil; continue }
            l.isHidden = isBent
            let cell = layers[i].cell
            l.anchorPoint = CGPoint(x: 0.5, y: 1 - cell.foot); l.bounds = CGRect(x: 0, y: 0, width: p.cell.width * cell.across, height: p.cell.height * cell.up)
            l.position = CGPoint(x: p.cell.x + p.cell.width / 2, y: p.cell.y + p.cell.height * (1 - SRPetPlace.foot))
            l.contents = layers[i].image; l.contentsRect = layers[i].unit; l.opacity = Float(layers[i].alpha); l.setAffineTransform(shape)
        }
        reflect(c, p, layers, flip)
        // 图一张都没到：先立一个淡影子，不空着，也不拿别的宠物顶。
        ghost.isHidden = !layers.isEmpty
        if !ghost.isHidden { ghost.path = CGPath(ellipseIn: CGRect(x: p.touch.x, y: p.touch.y, width: p.touch.width, height: p.touch.height), transform: nil) }
        CATransaction.commit()
    }
}
/// 把一格图铺在 14×14 的网上，手指按哪儿，哪儿就跟着歪。
private final class SRPetSoftView: SKView {
    /// 数画出来几帧。SKView 自己的节拍，和外面叫它摆几次不是一回事。
    private final class Stage: SKScene {
        var drawn = 0
        override func didFinishUpdate() { drawn += 1 }
    }
    private struct Cell: Hashable { var image: ObjectIdentifier, x: CGFloat, y: CGFloat }
    private let stage = Stage(size: CGSize(width: 32, height: 32)), sprites = [SKSpriteNode(), SKSpriteNode()]
    /// 图一起留着，免得它放掉以后别的图占了同一个地址，认错。
    private var textures: [ObjectIdentifier: (image: CGImage, texture: SKTexture)] = [:], cells: [Cell: SKTexture] = [:], isAwake = false
    /// 更新完那一帧还要送到屏幕上，等到第三帧，前两帧肯定已经在上面了。
    var isReady: Bool { isAwake && stage.drawn > 2 }

    init() {
        super.init(frame: .zero)
        isUserInteractionEnabled = false; isAccessibilityElement = false
        allowsTransparency = true; backgroundColor = .clear; isOpaque = false; preferredFramesPerSecond = 60
        layer.zPosition = 1
        stage.backgroundColor = .clear; stage.scaleMode = .resizeFill; stage.anchorPoint = .zero
        for s in sprites { s.isHidden = true; stage.addChild(s) }
        presentScene(stage)
    }
    @available(*, unavailable) required init?(coder: NSCoder) { fatalError("只从代码里建") }

    func show(_ layers: [SRPetPlayer.Layer], cell: SRPetPlace.Box, body: SRPetBody, flipped: Bool) {
        // 画布比一格图大一圈，按 32 点进位，走近走远时不用每一帧重开。
        let side = (cell.height * 1.7 / 32).rounded(.up) * 32, x = (cell.x + cell.width / 2 - side / 2).rounded(), y = (cell.y + cell.height / 2 - side / 2).rounded(), box = CGRect(x: x, y: y, width: side, height: side)
        if frame != box { frame = box }
        if stage.size != box.size { stage.size = box.size }
        if !isAwake { isAwake = true; stage.drawn = 0; isHidden = false; isPaused = false }
        // 刚叫醒时画布上还留着上一回的样子，画好新的再露出来。全透明系统会跳过不画，所以留一点点。
        let now: CGFloat = isReady ? 1 : 0.01
        if alpha != now { alpha = now }
        for (i, s) in sprites.enumerated() {
            guard i < layers.count else { s.isHidden = true; continue }
            let l = layers[i]
            s.texture = texture(l)
            s.size = CGSize(width: cell.width * l.cell.across, height: cell.height * l.cell.up)
            s.position = CGPoint(x: cell.x + cell.width / 2 - x, y: y + side - (cell.y + cell.height / 2))
            s.xScale = flipped ? -1 : 1; s.zPosition = CGFloat(i); s.alpha = l.alpha; s.isHidden = false
            s.warpGeometry = SKWarpGeometryGrid(columns: SRPetMesh.count, rows: SRPetMesh.count, sourcePositions: SRPetMesh.rest, destinationPositions: SRPetMesh.points(body, flipped: flipped, cell: l.cell))
        }
        guard textures.count > layers.count else { return }
        let used = Set(layers.map { ObjectIdentifier($0.image) })
        textures = textures.filter { used.contains($0.key) }; cells = cells.filter { used.contains($0.key.image) }
    }
    /// 一格只切一次，来回播不重切。
    private func texture(_ l: SRPetPlayer.Layer) -> SKTexture {
        let id = ObjectIdentifier(l.image), key = Cell(image: id, x: l.unit.minX, y: l.unit.minY)
        if let old = cells[key] { return old }
        let whole = textures[id]?.texture ?? SKTexture(cgImage: l.image)
        textures[id] = (l.image, whole)
        // 贴图是从左下往上数的。
        let one = SKTexture(rect: CGRect(x: l.unit.minX, y: 1 - l.unit.maxY, width: l.unit.width, height: l.unit.height), in: whole)
        cells[key] = one
        return one
    }
    /// 站定了：收起来，图也放掉。
    func rest() {
        guard isAwake else { return }
        isAwake = false; isHidden = true; isPaused = true; textures = [:]; cells = [:]
        for s in sprites { s.isHidden = true; s.texture = nil; s.warpGeometry = nil }
    }
    func close() { rest(); presentScene(nil); removeFromSuperview() }
}

private extension SRPetCanvas {
    /// 返回 true：网已经画出来了，下面那两张平的可以收起来。
    func bend(_ c: SRPetController, _ p: SRPetPlace, _ layers: [SRPetPlayer.Layer], _ flip: Double) -> Bool {
        guard !c.body.isResting, !layers.isEmpty else {
            if isSoft { flatten() }
            return false
        }
        let view = soft ?? { let v = SRPetSoftView(); addSubview(v); soft = v; return v }()
        view.show(layers, cell: p.cell, body: c.body, flipped: flip < 0)
        isSoft = true
        return view.isReady   // 网真的画出来了才收平的那张，免得闪一下空
    }
    func puff(_ c: SRPetController) {
        while tufts.count < c.puffs.all.count {
            let l = CAGradientLayer(); l.type = .radial; l.startPoint = CGPoint(x: 0.5, y: 0.5); l.endPoint = CGPoint(x: 1, y: 1); l.zPosition = 2
            Self.silence(l); l.actions?["colors"] = NSNull(); l.locations = [0, 0.35, 1]; layer.addSublayer(l); tufts.append(l); tuftColors.append("")
        }
        for (i, l) in tufts.enumerated() {
            guard i < c.puffs.all.count else { l.isHidden = true; continue }
            let one = c.puffs.all[i], q = SRPetPuffs.look(one, camera: c.camera)
            l.isHidden = false; l.opacity = Float(q.alpha)
            if tuftColors[i] != one.color {   // 颜色变了才重配，浓淡照网页那张软圆点
                let color = SRDieSkin.rgb(one.color), paint = UIColor(red: color.x, green: color.y, blue: color.z, alpha: 1)
                l.colors = [paint.cgColor, paint.withAlphaComponent(0.55).cgColor, paint.withAlphaComponent(0).cgColor]; tuftColors[i] = one.color
            }
            l.frame = CGRect(x: q.x - q.width / 2, y: q.y - q.width / 2, width: q.width, height: q.width)
        }
    }
    /// 干的地上照不出来：照水洼图裁一下，图挪到哪它跟到哪。
    func cut(_ c: SRPetController) {
        guard let scene = c.scene, let name = scene.puddles else { if puddles != nil { puddles = nil; puddlesShown = nil; water.mask = nil }; return }
        if puddlesShown != name {
            puddlesShown = name
            puddles = CheinAssets.uiImage(name)?.cgImage.map { image in
                let l = CALayer(); l.contents = image; l.contentsGravity = .resize; Self.silence(l)
                return l
            }
            water.mask = puddles
        }
        let b = SRScenePictures.place(scene.layers, camera: c.camera, still: c.reduced).whole
        water.frame = bounds
        puddles?.frame = CGRect(x: b.x, y: b.y, width: b.width, height: b.height)
    }
    func reflect(_ c: SRPetController, _ p: SRPetPlace, _ layers: [SRPetPlayer.Layer], _ flip: Double) {
        let bands = SRPetReflection.strips(time: c.time, wet: c.wet, still: c.reduced)
        water.isHidden = bands.isEmpty
        guard !bands.isEmpty else { return }
        cut(c)
        // 跳起来的时候，倒影往下离开脚印同样远。
        let foot = p.ground.y + (p.ground.y - (p.cell.y + p.cell.height * (1 - SRPetPlace.foot))), middle = p.cell.x + p.cell.width / 2, tall = p.cell.height * p.scaleY
        for k in strips.indices {
            guard k < layers.count else { strips[k].forEach { $0.isHidden = true; $0.contents = nil }; continue }
            if strips[k].isEmpty {
                strips[k] = bands.map { _ in let l = CALayer(); l.contentsGravity = .resize; l.minificationFilter = .trilinear; Self.silence(l); water.addSublayer(l); return l }
            }
            let picture = layers[k], unit = picture.unit, inner = picture.cell.inner
            for (band, l) in zip(bands, strips[k]) {
                let middleUp = (band.low + band.high) / 2 * tall
                l.isHidden = false; l.contents = picture.image; l.opacity = Float(band.alpha * picture.alpha); l.minificationFilterBias = Float(band.blur)
                l.contentsRect = CGRect(x: unit.minX, y: unit.minY + (inner.y + (1 - SRPetPlace.foot - band.high) * inner.height) * unit.height, width: unit.width, height: (band.high - band.low) * inner.height * unit.height)
                l.bounds = CGRect(x: 0, y: 0, width: p.cell.width * picture.cell.across, height: (band.high - band.low) * tall)
                l.position = CGPoint(x: middle + band.shift * p.cell.width + p.shear * middleUp, y: foot + middleUp)
                l.setAffineTransform(CGAffineTransform(scaleX: p.scaleX * flip, y: -1))
            }
        }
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
    /// 正按着它。
    @State private var isDown = false

    var body: some View {
        ZStack(alignment: .topLeading) {
            let t = controller.touch
            SRPetSurface(controller: controller).accessibilityHidden(true)
                .petPressed(isDown, reduced: reduced, anchor: UnitPoint(x: (t.x + t.width / 2) / max(1, controller.camera.width), y: (t.y + t.height) / max(1, controller.camera.height)))
            if let onTap {
                Button(action: onTap) { Color.clear.contentShape(Rectangle()) }.buttonStyle(SRPetHit(isDown: $isDown)).accessibilityLabel(controller.pet.name).frame(width: t.width, height: t.height).offset(x: t.x, y: t.y)
            }
            if let bubble = controller.bubble {
                let say = SRPetPlace.say(width: controller.camera.width, height: controller.camera.height)
                let at = SRPetPlace.bubble(head: (bubble.x, bubble.y), width: size.width, height: size.height, screen: controller.camera.width, top: min(top, say.top))
                SRPetBubble(text: bubble.text, tail: at.tail, say: say, widest: SRPetTalk.widest(screen: controller.camera.width, side: say.side))
                    .fixedSize()
                    .background { GeometryReader { g in Color.clear.onChange(of: g.size, initial: true) { _, now in size = now } } }
                    .position(x: at.x, y: at.y)
                    .hushedOnEntrance()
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

/// 一句话，尾巴指着头。底、边、字色都从 SRPetBubbleSkin 来。
struct SRPetBubble: View {
    let text: String
    var tail = 0.0, underlined = false, say = SRPetPlace.Say()
    /// 字最宽能到多少：平常的宽放不下四行、或者系统字号大了，才放宽到这里。不给就不放宽。
    var widest: Double?
    @Environment(\.srPetBubble) private var tone
    @ScaledMetric(relativeTo: .callout) private var grown = 1.0
    var body: some View {
        let letter = SRPetTalk.letter(say.letter, grown: grown)
        // 折行在这里定死，框跟着字走；系统不再折，也就不会切。
        SRPetPages(parts: Self.parts(text, say: say, widest: widest, grown: grown), seconds: SRPetTalk.seconds) { words in
            Text(Self.full(words)).hidden().overlay(alignment: .topLeading) { tone.text(words).underline(underlined && tone.isPlain).foregroundStyle(tone.ink.color).fixedSize() }
                .font(.system(size: letter, weight: .medium))
                .multilineTextAlignment(.leading).lineSpacing(max(0, say.line - say.letter * 1.193) * max(1, grown))
                .fixedSize()
        }
            .padding(.vertical, say.above + max(0, say.line - say.letter * 1.193) / 2).padding(.horizontal, say.side)
            .petBubbleArrow(tone, isOn: underlined, pad: say.side)
            .background { SRPetBubblePlate(tone: tone, corners: .init(22), tail: tail, isActive: underlined, shade: .init(alpha: 0.18, radius: 12, y: 6)) }
    }
    @MainActor static func parts(_ text: String, say: SRPetPlace.Say, widest: Double?, grown: Double) -> [[String]] {
        let most = min(widest ?? say.most, say.most * max(1, grown))
        return SRPetRuler.parts(text, letter: SRPetTalk.letter(say.letter, grown: grown), weight: .medium, most: most, widest: widest ?? say.most)
    }
    /// 拆成几段的话，全说完要几秒；不用拆就是 0。
    @MainActor static func hold(_ text: String, say: SRPetPlace.Say = .init(), widest: Double?) -> Double { SRPetTalk.hold(parts(text, say: say, widest: widest, grown: SRPetRuler.grown(.callout))) }
    /// 系统把行尾的句号收窄半格，网页留整格。拿整格的字撑出宽度，画的还是原来那句。
    private static func full(_ words: String) -> String {
        words.split(separator: "\n", omittingEmptySubsequences: false).map { line in line.last.map { "。，！？、；：".contains($0) } == true ? line.dropLast() + "口" : line }.joined(separator: "\n")
    }
}

extension SRPetController {
    /// 说好几秒走到就几秒走到：先快后慢，一路踩四下。到了还是走路的样子，接下来做什么由叫的人换。
    /// 半路被叫去别处、被拎起来，就让给那一边。它借用 onFrame，手在它身上的那几屏别叫。
    func walk(to spot: DGGround, seconds: Double) {
        guard spot.x.isFinite, spot.distance.isFinite, !body.isHeld else { return }
        guard !reduced, seconds > 0 else { put(at: spot); onArrive(); return }
        let from = walk.spot
        var last = from, time = 0.0, steps = 0
        walk.jump(to: from)
        play(.walkf, duration: nil)
        onFrame = { [weak self] dt in
            guard let self else { return }
            guard self.walk.spot == last, !self.walk.isWalking, !self.body.isHeld else { self.onFrame = nil; return }
            time += dt
            let u = self.reduced ? 1 : min(1, time / seconds), k = 1 - pow(1 - u, 1.4)
            last = DGGround(distance: from.distance + (spot.distance - from.distance) * k, x: from.x + (spot.x - from.x) * k)
            self.walk.jump(to: last)
            self.onMove(last)
            if u * 4 > Double(steps) { steps += 1; self.squash(-1.7) }
            if u >= 1 { self.onFrame = nil; self.onArrive() }
        }
    }
}
#endif
