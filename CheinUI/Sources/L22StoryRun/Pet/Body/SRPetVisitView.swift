#if canImport(UIKit)
import SwiftUI
import UIKit

/// 做题那一页用的一只。题答完了叫 solved、missed，它自己来自己走。
@MainActor final class SRPetVisitStage: ObservableObject {
    @Published private(set) var visit = SRPetVisit()
    let player: SRPetPlayer
    var pet: DGPet { player.pet }
    var isTucked: Bool { get { visit.isTucked } set { visit.isTucked = newValue } }
    /// 点它要提示。
    var onHint: () -> Void = {}
    weak var feel: DGFeelSink?

    init(pet: DGPet) { player = SRPetPlayer(pet: pet, size: .stage) }
    static func now() -> Double { ProcessInfo.processInfo.systemUptime }

    func open(words: SRPetVisit.Words = .init()) { visit.open(words: words); player.warm([.walk, .cheer, .talk, .sad, .sniff]) }
    func close() { visit.close() }
    func solved(firstTry: Bool) { visit.solved(firstTry: firstTry, now: Self.now()) }
    func missed(livesLeft: Int, hasHint: Bool) { visit.missed(livesLeft: livesLeft, hasHint: hasHint, now: Self.now()) }
    func tap() { if visit.tap(now: Self.now()) { feel?.feel(.tap, strength: 1); onHint() } }
}

/// 铺在题上面的一层，不挡手指，只有它给提示的时候点得到。
struct SRPetVisitView: View {
    @ObservedObject var stage: SRPetVisitStage
    /// 「继续」上沿离底边多高，它站在那上面。
    var floor = 96.0
    /// 回复下面到「继续」还空着多少点；地方小，它就缩小一点。
    var room = 150.0
    @Environment(\.accessibilityReduceMotion) private var reduced
    @State private var pose = SRPetVisit.Pose()
    /// 走掉以后还要留一会儿才拆，让它缩回去。
    @State private var side: SRPetVisit.Side?

    private var size: Double { pose.side == .bad || side == .bad ? 0.9 : min(0.92, max(0.5, room / 150)) }

    var body: some View {
        ZStack(alignment: .bottomTrailing) {
            Color.clear.allowsHitTesting(false)
            if let side {
                HStack(alignment: .top, spacing: -14) {
                    if let line = pose.line {
                        SRPetBubble(text: stage.pet.fill(line), tail: 0, underlined: pose.offersHint)
                            .frame(maxWidth: 210, alignment: .trailing).fixedSize(horizontal: false, vertical: true)
                            .transition(.scale(scale: 0.94, anchor: .bottomTrailing).combined(with: .opacity))
                    }
                    SRPetPicture(player: stage.player, reduced: reduced)
                        .frame(width: 150 * size, height: 159 * size)
                        .offset(y: -pose.hop)
                }
                .contentShape(Rectangle())
                .onTapGesture { stage.tap() }
                .allowsHitTesting(pose.offersHint)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("\(stage.pet.name)：\(pose.line.map(stage.pet.fill) ?? "")")
                .accessibilityAddTraits(pose.offersHint ? .isButton : [])
                .accessibilityAction { stage.tap() }
                .accessibilityHidden(pose.line == nil)
                .padding(.trailing, 4)
                .padding(.bottom, side == .ok ? floor - 9 : 0)
                .modifier(SRPetArrive(side: side, isIn: pose.isIn, reduced: reduced))
            }
        }
        .animation(reduced ? nil : .easeOut(duration: 0.25), value: pose.line)
        .task(id: stage.visit) { await follow(stage.visit) }
    }

    /// 只在它来的这几秒里看表。
    private func follow(_ visit: SRPetVisit) async {
        var spoken: String?
        while !Task.isCancelled {
            let next = visit.pose(now: SRPetVisitStage.now(), reduced: reduced)
            if next.clip != pose.clip || next.side != nil && pose.side == nil { stage.player.set(next.clip) }
            if let now = next.side, now != side { side = now; pose = SRPetVisit.Pose(side: now, clip: next.clip); try? await Task.sleep(for: .milliseconds(34)); continue }   // 先在画外摆好，再走进来
            if next.hop > 0, pose.hop == 0 { stage.feel?.feel(.petHop, strength: 1) }
            if next != pose { pose = next }
            if let line = next.line, line != spoken { spoken = line; UIAccessibility.post(notification: .announcement, argument: "\(stage.pet.name)：\(stage.pet.fill(line))") }
            if visit.isSettled(now: SRPetVisitStage.now()) {
                if next.isIn { return }   // 站着等「继续」
                try? await Task.sleep(for: .milliseconds(450))
                if !Task.isCancelled { side = nil }
                return
            }
            try? await Task.sleep(for: .milliseconds(next.side == nil ? 40 : 16))
        }
    }
}

/// 对：从右边匀速走进来。错：从底下探出来，再缩回去。
private struct SRPetArrive: ViewModifier {
    let side: SRPetVisit.Side, isIn: Bool, reduced: Bool
    func body(content: Content) -> some View {
        if reduced { content.offset(y: side == .bad ? 46 : 0).opacity(isIn ? 1 : 0).animation(.easeInOut(duration: 0.2), value: isIn) }
        else if side == .ok { content.offset(x: isIn ? 0 : 190).animation(.linear(duration: 0.62), value: isIn) }
        else { content.offset(y: isIn ? 46 : 170).animation(isIn ? .timingCurve(0.2, 1.2, 0.4, 1, duration: 0.5) : .timingCurve(0.5, 0, 0.8, 0.6, duration: 0.42), value: isIn) }
    }
}

/// 一格图，自己走帧；看不见就停。
struct SRPetPicture: UIViewRepresentable {
    let player: SRPetPlayer, reduced: Bool
    func makeUIView(context: Context) -> Canvas { Canvas(player) }
    func updateUIView(_ view: Canvas, context: Context) { player.reduced = reduced; view.wake() }
    static func dismantleUIView(_ view: Canvas, coordinator: ()) { view.stop() }

    final class Canvas: UIView {
        private let player: SRPetPlayer, sheets = [CALayer(), CALayer()]
        private var link: CADisplayLink?, last = 0.0
        init(_ player: SRPetPlayer) {
            self.player = player
            super.init(frame: .zero)
            isUserInteractionEnabled = false
            for l in sheets { l.contentsGravity = .resizeAspect; l.minificationFilter = .trilinear; layer.addSublayer(l) }
        }
        @available(*, unavailable) required init?(coder: NSCoder) { fatalError("只从代码里建") }
        override func didMoveToWindow() { super.didMoveToWindow(); if window == nil { stop() } else { player.onImage = { [weak self] in self?.draw() }; wake() } }
        override func layoutSubviews() { super.layoutSubviews(); draw() }
        func wake() {
            guard window != nil, link == nil else { return }
            last = 0
            let l = CADisplayLink(target: Tick(self), selector: #selector(Tick.tick(_:)))
            l.preferredFrameRateRange = CAFrameRateRange(minimum: 15, maximum: 30, preferred: 30)
            l.add(to: .main, forMode: .common); link = l
        }
        func stop() { link?.invalidate(); link = nil }
        fileprivate func tick(_ l: CADisplayLink) { player.step(last == 0 ? 0 : min(0.25, l.timestamp - last)); last = l.timestamp; draw() }
        private func draw() {
            let layers = player.layers
            CATransaction.begin(); CATransaction.setDisableActions(true)
            for (i, l) in sheets.enumerated() {
                l.frame = bounds; l.isHidden = i >= layers.count
                if i < layers.count { l.contents = layers[i].image; l.contentsRect = layers[i].unit; l.opacity = Float(layers[i].alpha) } else { l.contents = nil }
            }
            CATransaction.commit()
        }
    }
    private final class Tick: NSObject {
        weak var canvas: Canvas?
        init(_ canvas: Canvas) { self.canvas = canvas }
        @MainActor @objc func tick(_ link: CADisplayLink) { if let canvas { canvas.tick(link) } else { link.invalidate() } }
    }
}
#endif
