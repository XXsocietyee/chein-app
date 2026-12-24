#if canImport(UIKit)
import SwiftUI
import UIKit
import UIKit.UIGestureRecognizerSubclass

/// 手和宠物之间的一层：手势进来，身子怎么动、演什么、说什么从这里出去；没人碰的时候它自己溜达、打瞌睡。
/// 故事页、答题后、宠物模式都用它，差别只在 place 和下面几个口子。
@MainActor final class SRPetTouchStage: ObservableObject {
    let controller: SRPetController, place: SRPetTouch.Place
    /// 它平时站哪儿。扔远了、溜达完了都回这里。
    var home: DGGround
    /// 收着、做题、玩小游戏时关掉：手指穿过去，也不自己走。
    @Published var isEnabled = true { didSet { if !isEnabled { cancel() }; settlePace() } }
    /// 没人碰时自己溜达、打瞌睡。故事页那只由故事页管，关掉。
    var roams: Bool { didSet { settlePace() } }
    /// 点了哪儿、连着第几下。返回 true：外面接走了（故事页点它是进宠物模式，头上顶着东西时点它是收下），这里不再反应。
    var onTap: ((SRPetShape.Part, Int) -> Bool)?
    /// 要拎起来了。返回 true：外面接走了。
    var onLift: (() -> Bool)?
    /// 故事页一把划过去：往右收起，往左叫出来。
    var onSwipe: ((_ right: Bool) -> Void)?
    /// 该开口了。给了就由外面说；没给就说自己那几句。
    var onSay: ((SRPetTopic) -> Void)?
    /// 手碰到它了，示范该停了。
    var onTouch: () -> Void = {}
    /// 按住不动被拎起来：手势那一头要马上认下这根手指。
    fileprivate var onClaim: () -> Void = {}

    private var hand: SRPetTouch, flight: SRPetFlight?, roam: SRPetRoam, talk = SRPetTouchTalk(), backAt: Double?, random = SystemRandomNumberGenerator()
    var isHeld: Bool { hand.isLifted || flight != nil }
    var isAsleep: Bool { roam.isAsleep }

    init(controller: SRPetController, home: DGGround, look: DGLook, place: SRPetTouch.Place = .stage) {
        self.controller = controller; self.home = home; self.place = place; roams = place == .stage
        hand = SRPetTouch(shape: controller.shape, place: place); roam = SRPetRoam(now: Self.now())
        controller.isLight = look == .stardust; controller.shade = SRPetPlace.shade(look)
        // 这些随时会用上，先下到手机里，第一次摸、第一次拎才不用等图。
        controller.player.warm([.walkf, .sleep, .cheer, .poke, .talk, .sad, .sniff, .walkb, .walkq, .walks, .walk, .walkr])
        controller.onFrame = { [weak self] dt in self?.frame(dt) }
        settlePace()
    }
    static func now() -> Double { ProcessInfo.processInfo.systemUptime }

    // MARK: 手指

    func isOn(_ at: CGPoint) -> Bool { isEnabled && controller.locate(x: at.x, y: at.y).isOn }

    func down(_ at: CGPoint) {
        let now = Self.now()
        onTouch(); hand.down(at.x, at.y, now: now)
        backAt = nil
        if flight == nil { controller.halt() }
        if roam.touched(now: now) { controller.play(.idle, duration: nil); if place == .page { say(.wake) } }
        controller.press(x: at.x, y: at.y); controller.look(at: Double(at.x)); settlePace()
    }
    func move(_ at: CGPoint) {
        guard hand.isDown else { return }
        let from = hand.point, p = controller.locate(x: at.x, y: at.y), inside = SRPetTouch.isInside(u: p.u, v: p.v, shape: controller.shape)
        let acts = hand.move(at.x, at.y, inside: inside, now: Self.now())
        if !hand.isLifted { controller.look(at: Double(at.x)); if inside, !hand.isStill { controller.stroke(x: at.x, y: at.y, dx: Double(at.x) - from.x, dy: Double(at.y) - from.y) } }
        run(acts)
    }
    func up(_ at: CGPoint) {
        guard hand.isDown else { return }
        let p = controller.locate(x: at.x, y: at.y)
        controller.release()
        run(hand.up(u: p.u, v: p.v, scale: controller.camera.scale(at: controller.spot.distance), now: Self.now()))
        _ = roam.touched(now: Self.now()); resumeHome(); settlePace()
    }
    /// 来电话、切后台、手指归了页面。
    func cancel() {
        guard hand.isDown else { return }
        controller.release(); run(hand.cancel()); _ = roam.touched(now: Self.now()); resumeHome(); settlePace()
    }
    /// 走回家的半路被碰了一下：手一拿开，演完这一下接着走。会溜达的那种由 roam 管。
    private func resumeHome() {
        guard !roams, flight == nil, backAt == nil, gap > 0.3 else { return }
        backAt = Self.now() + 1.3
    }
    /// 离它该站的地方多远。
    private var gap: Double { hypot(controller.spot.x - home.x, controller.spot.distance - home.distance) }

    private func run(_ acts: [SRPetTouch.Act]) {
        let at = hand.point, now = Self.now()
        for act in acts {
            switch act {
            case .tap(let part, let times, _):
                if onTap?(part, times) == true { continue }
                controller.poke(x: at.x, y: at.y, times: times); roam.busy(until: now + 1.3)
                say(SRPetTouch.topic(part, times: times), moving: part != .belly)
            case .rubBegan: controller.play(.sleep, duration: nil)
            case .rubbed: controller.tuft(x: at.x, y: at.y)
            case .rubPurr: say(.rub)
            case .rubEnded: controller.play(.cheer, duration: 1.1); controller.bounce(1); roam.busy(until: now + 1.2)
            case .lifted:
                if onLift?() == true { controller.release(); _ = hand.cancel(); settlePace(); continue }
                flight = nil; controller.lift(); say(.lift); onClaim()
            case .dropped(let side, let away, let up):
                if controller.reduced { controller.put(at: home); landed(.land) } else {
                    flight = SRPetFlight(from: controller.spot, height: controller.body.height, side: side, away: away, up: up, floats: controller.isLight)
                }
            case .swiped(let right): onSwipe?(right)
            }
        }
    }
    private func landed(_ topic: SRPetTopic) {
        flight = nil; controller.land()
        let show = SRPetFlight.show(topic), now = Self.now()
        controller.play(show.clip, duration: show.seconds); say(topic)
        _ = roam.touched(now: now); roam.busy(until: now + max(1, show.seconds)); backAt = roams ? nil : now + max(1, show.seconds)
        if gap > SRPetFlight.strays, !controller.reduced { backAt = nil; controller.walkHome(to: home) }
        settlePace()
    }

    // MARK: 一帧

    private func frame(_ dt: Double) {
        let now = Self.now()
        if hand.isDown { run(hand.hold(now: now)) }
        if hand.isLifted {
            let to = controller.held(x: hand.point.x, y: hand.point.y), here = controller.spot, high = controller.body.height, k = controller.reduced ? 1 : 1 - exp(-dt * 16)
            controller.carry(to: DGGround(distance: here.distance, x: here.x + (to.spot.x - here.x) * k), height: high + (to.height - high) * k, dt: dt)
        } else if var f = flight {
            let hit = f.step(dt)
            flight = f; controller.fly(to: f.spot, height: f.height)
            if hit { landed(SRPetFlight.landing(peak: f.peak, fromHome: hypot(f.spot.x - home.x, f.spot.distance - home.distance))) }
        } else if let at = backAt {
            // 不溜达的那种，扔远了也得自己走回来。
            guard now >= at else { return }
            backAt = nil; settlePace()
            if gap > 0.3 { controller.walk(to: home, speed: 24) }
        } else if !hand.isDown, roams, isEnabled {
            switch roam.tick(now: now, dt: dt, spot: controller.spot, home: home, isWalking: controller.walk.isWalking, reduced: controller.reduced, using: &random) {
            case .walk(let to, let speed)?: if to == home { controller.walkHome(to: home) } else { controller.walk(to: to, speed: speed) }
            case .sniff(let seconds)?: controller.play(.sniff, duration: seconds)
            case .sleep?: controller.play(.sleep, duration: nil); settlePace()
            case nil: break
            }
        }
    }
    /// 手在身上、飞着：满速。减弱动态里本来停着不画，等着打瞌睡时慢慢看表。
    private func settlePace() { controller.pace = hand.isDown || flight != nil ? 60 : backAt != nil ? 30 : roams && isEnabled && !roam.isAsleep ? 10 : 0 }
    /// 外面让它做了别的事（吃饼干、接球）：这么多秒里不自己走。
    func busy(for seconds: Double) { let now = Self.now(); if roam.touched(now: now) { controller.play(.idle, duration: nil) }; roam.busy(until: now + seconds); settlePace() }

    // MARK: 说话

    /// moving：嘴跟着动。肚子被戳、被拎着、闭眼享受时有自己的动作，不抢。
    private func say(_ topic: SRPetTopic, moving: Bool = false) {
        if let onSay { onSay(topic); return }
        guard let line = talk.line(topic, pet: controller.pet, now: Self.now()) else { return }
        speak(line, moving: moving || topic == .wake)
    }
    /// 说一句，嘴动到说完；气泡多留一会儿。
    func speak(_ line: String, moving: Bool = true) {
        let seconds = SRPetTouchTalk.seconds(line)
        controller.say(line, duration: seconds)
        if moving, !isHeld { let mouth = min(1.6, seconds); controller.play(.talk, duration: mouth); roam.busy(until: Self.now() + mouth) }
    }

    // MARK: 旁白

    private var middle: CGPoint {
        let c = controller, at = c.camera.project(c.spot, height: c.tall * c.shape.tall / 2)
        return CGPoint(x: at.x + 1, y: at.y)
    }
    /// 双击：和点肚子一样，故事页里是进宠物模式。
    func pokeForVoice() { guard isEnabled, !isHeld else { return }; let at = middle; down(at); up(at) }
    func rubForVoice() {
        guard isEnabled, !isHeld, !hand.isDown else { return }
        if roam.touched(now: Self.now()) { controller.play(.idle, duration: nil) }
        controller.halt(); let at = middle; controller.tuft(x: at.x, y: at.y); say(.rub)
        controller.play(.cheer, duration: 1.1); controller.bounce(1); roam.busy(until: Self.now() + 1.2)
    }
    /// 拎起来一下，再自己落地站稳。
    func liftForVoice() {
        guard isEnabled, !isHeld, !hand.isDown, onLift?() != true else { return }
        _ = roam.touched(now: Self.now()); controller.halt(); controller.lift(); say(.lift)
        if controller.reduced { landed(.land) } else { flight = SRPetFlight(from: controller.spot, height: 0, side: 0, away: 0, up: 15, floats: controller.isLight); settlePace() }
    }
    /// 画面关了：手里的、飞着的、等着的都不要了。
    func close() { hand = SRPetTouch(shape: controller.shape, place: place); flight = nil; backAt = nil; controller.release(); controller.onFrame = nil; controller.pace = 0; controller.say(nil, duration: nil) }
}

/// 盖在 SRPetView 上面的一层，大小一样。只有落在它身上的手指归这里，别处照样穿过去。
struct SRPetTouchView: View {
    @ObservedObject var stage: SRPetTouchStage
    @ObservedObject private var controller: SRPetController
    init(stage: SRPetTouchStage) { self.stage = stage; controller = stage.controller }

    var body: some View {
        let t = controller.touch, name = controller.pet.name
        ZStack(alignment: .topLeading) {
            SRPetPad(stage: stage).accessibilityHidden(true)
            if stage.isEnabled {
                Color.clear.frame(width: t.width, height: t.height).offset(x: t.x, y: t.y).allowsHitTesting(false)
                    .accessibilityElement().accessibilityLabel(name).accessibilityAddTraits(.isButton)
                    .accessibilityAction { stage.pokeForVoice() }
                    .accessibilityAction(named: "摸一摸") { stage.rubForVoice() }
                    .accessibilityAction(named: "拎起来") { stage.liftForVoice() }
                    .accessibilityIdentifier("pet.touch")
            }
        }
        .frame(width: controller.camera.width, height: controller.camera.height, alignment: .topLeading)
    }
}

private struct SRPetPad: UIViewRepresentable {
    let stage: SRPetTouchStage
    func makeUIView(context: Context) -> SRPetPadView { SRPetPadView(stage) }
    func updateUIView(_ view: SRPetPadView, context: Context) {}
    static func dismantleUIView(_ view: SRPetPadView, coordinator: ()) { view.detach() }
}

/// 宠物模式里手势挂在自己身上。故事页里它盖在滚动的正文上面，挂在自己身上的话竖着划就传不到正文，
/// 所以自己不接手指，手势挂到整页上，只收落在宠物身上的那一根；判给页面时手势认输，正文照常滚。
final class SRPetPadView: UIView, UIGestureRecognizerDelegate {
    fileprivate let stage: SRPetTouchStage
    private lazy var finger = SRPetFinger(pad: self)

    init(_ stage: SRPetTouchStage) {
        self.stage = stage
        super.init(frame: .zero)
        backgroundColor = .clear
        finger.delegate = self
    }
    @available(*, unavailable) required init?(coder: NSCoder) { fatalError("只从代码里建") }

    override func point(inside point: CGPoint, with event: UIEvent?) -> Bool { stage.place == .stage && stage.isOn(point) }
    override func didMoveToWindow() {
        super.didMoveToWindow()
        detach()
        guard window != nil else { return }
        stage.onClaim = { [weak self] in self?.finger.claim() }
        let host: UIView? = stage.place == .stage ? self : page
        host?.addGestureRecognizer(finger)
    }
    func detach() { stage.cancel(); finger.view?.removeGestureRecognizer(finger) }
    /// 装着这一页的那块视图。弹出来的面板不在它里面，挡住时不会误收。
    private var page: UIView? {
        var next: UIResponder? = self.next
        while let now = next, !(now is UIViewController) { next = now.next }
        return (next as? UIViewController)?.view ?? window
    }

    func gestureRecognizer(_ g: UIGestureRecognizer, shouldReceive touch: UITouch) -> Bool { stage.isOn(touch.location(in: self)) }
    /// 滚动、点正文这些都等它先定：归它就没有别人的事，归页面它马上认输。
    func gestureRecognizer(_ g: UIGestureRecognizer, shouldBeRequiredToFailBy other: UIGestureRecognizer) -> Bool { true }
}

/// 一根手指。先看归谁，归它才开始。
private final class SRPetFinger: UIGestureRecognizer {
    private weak var pad: SRPetPadView?
    private var touch: UITouch?, start = CGPoint.zero, startedAt = 0.0, owner = SRPetClaim.waiting

    init(pad: SRPetPadView) { self.pad = pad; super.init(target: nil, action: nil) }

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent) {
        guard touch == nil, let pad, let first = touches.first else { touches.forEach { ignore($0, for: event) }; return }
        for t in touches where t !== first { ignore(t, for: event) }
        touch = first; start = first.location(in: pad); startedAt = first.timestamp
        owner = SRPetClaim.of(dx: 0, dy: 0, elapsed: 0, place: pad.stage.place)
        pad.stage.down(start)
        if owner == .pet { state = .began }
    }
    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent) {
        guard let touch, touches.contains(touch), let pad else { return }
        let at = touch.location(in: pad)
        if owner == .waiting {
            owner = SRPetClaim.of(dx: at.x - start.x, dy: at.y - start.y, elapsed: touch.timestamp - startedAt, place: pad.stage.place)
            switch owner {
            case .waiting: return
            case .page: self.touch = nil; pad.stage.cancel(); state = .failed; return
            case .pet: pad.stage.move(at); state = .began; return
            }
        }
        pad.stage.move(at); state = .changed
    }
    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent) {
        guard let touch, touches.contains(touch), let pad else { return }
        self.touch = nil; pad.stage.up(touch.location(in: pad)); state = .ended
    }
    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent) {
        guard let touch, touches.contains(touch) else { return }
        self.touch = nil; pad?.stage.cancel(); state = owner == .pet ? .cancelled : .failed
    }
    override func reset() { super.reset(); if touch != nil { touch = nil; pad?.stage.cancel() }; owner = .waiting }
    /// 按住不动被拎起来了，这根手指从现在起归它。
    func claim() { if touch != nil, owner == .waiting { owner = .pet; state = .began } }
}
#endif
