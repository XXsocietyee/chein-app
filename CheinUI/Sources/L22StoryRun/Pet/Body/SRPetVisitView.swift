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
    /// 剧情选择写完了：等字都显出来再叫。
    func keepCompany() { visit.keepCompany(now: Self.now()) }
    /// 玩家又把工具拿起来了。
    func lookUp() { visit.lookUp(now: Self.now()) }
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
    /// 答错时从哪儿露头。
    var spot = SRPetVisitSpot.standard
    @Environment(\.accessibilityReduceMotion) private var reduced
    @Environment(\.srPetBubble) private var tone
    @State private var pose = SRPetVisit.Pose()
    /// 走掉以后还要留一会儿才拆，让它缩回去。
    @State private var side: SRPetVisit.Side?
    @State private var width = 390.0
    /// 站在「继续」右边时那句话的框多高。
    @State private var lowHeight = 30.0
    @ScaledMetric(relativeTo: .subheadline) private var grown = 1.0

    private var isBad: Bool { pose.side == .bad || side == .bad }
    /// 回复太长，上面没地方：缩到一半站在「继续」右边，话放到底下那条空里。外面看它，把「继续」往左让到离右边 98。
    static func isLow(room: Double) -> Bool { room / 150 <= 0.7 }
    private var isLow: Bool { !isBad && Self.isLow(room: room) }
    private var size: Double { isBad ? spot.scale : isLow ? 0.5 : min(0.92, room / 150) }
    private var isLeft: Bool { isBad && spot.isLeft }

    var body: some View {
        ZStack(alignment: isLeft ? .bottomLeading : .bottomTrailing) {
            Color.clear.allowsHitTesting(false).onGeometryChange(for: Double.self) { Double($0.size.width) } action: { width = $0 }
            if let side {
                HStack(alignment: .top, spacing: -14) {
                    if !isLeft { bubble }
                    SRPetPicture(player: stage.player, reduced: reduced)
                        .frame(width: 150 * size, height: 159 * size)
                        .scaleEffect(x: pose.flourish.scaleX * (pose.flourish.isFlipped ? -1 : 1), y: pose.flourish.scaleY, anchor: UnitPoint(x: 0.5, y: 0.96))
                        .rotationEffect(.degrees(pose.flourish.degrees))
                        .offset(x: pose.flourish.x, y: -pose.hop * (isLow ? 0.3 : 1))
                    if isLeft { bubble }
                }
                .contentShape(Rectangle())
                .onTapGesture { stage.tap() }
                .allowsHitTesting(pose.offersHint)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("\(stage.pet.name)：\(pose.line.map(stage.pet.fill) ?? "")")
                .accessibilityAddTraits(pose.offersHint ? .isButton : [])
                .accessibilityAction { stage.tap() }
                .accessibilityHidden(pose.line == nil)
                .padding(isLeft ? .leading : .trailing, isBad ? spot.side : 4)
                .padding(.bottom, side == .ok ? (isLow ? floor - 56 : floor - 9 * size) : spot.bottom)
                .modifier(SRPetArrive(side: side, isIn: pose.isIn, reduced: reduced, spot: spot, seconds: pose.arrive))
            }
            if isLow, let line = pose.line {
                // 最多四行，字不缩。按钮底下那条空只够一行，再高就挪到它头顶上。
                let letter = SRPetTalk.letter(15, grown: grown), widest = width - 26 - SRPetTalk.margin - 26
                SRPetPages(parts: SRPetRuler.parts(stage.pet.fill(line), letter: letter, weight: .semibold, most: widest, widest: widest, comfy: .infinity), seconds: SRPetTalk.seconds) { words in
                    tone.text(words).font(.system(size: letter, weight: .semibold)).foregroundStyle(tone.ink.color).fixedSize()
                }
                    .padding(.vertical, 6).padding(.horizontal, 13).background { SRPetBubblePlate(tone: tone, corners: .init(topLeft: 15, topRight: 4, bottomRight: 15, bottomLeft: 15)) }
                    .onGeometryChange(for: Double.self) { Double($0.size.height) } action: { lowHeight = $0 }
                    .padding(.trailing, 26).padding(.bottom, SRPetTalk.lowBottom(height: lowHeight, floor: floor)).transition(.opacity).allowsHitTesting(false).accessibilityHidden(true)
            }
            if isBad, spot.hidesBubble, pose.offersHint {
                Button { stage.tap() } label: {
                    tone.text(SRPetVisit.Words.hint).font(.footnote.weight(.medium)).underline(tone.isPlain).foregroundStyle(tone.ink.color)
                        .padding(.horizontal, 14).frame(minHeight: 36).petBubbleArrow(tone, isOn: true, pad: 14)
                        .background { SRPetBubblePlate(tone: tone, corners: .init(topLeft: 5, topRight: 18, bottomRight: 18, bottomLeft: 18), isActive: true) }
                        .frame(minHeight: 44).contentShape(Rectangle())
                }
                .buttonStyle(.storyPressSilent).padding(.leading, 112).padding(.top, 70)  // 点了自己会震
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                .transition(.scale(scale: 0.9, anchor: .leading).combined(with: .opacity))
            }
        }
        .animation(reduced ? nil : .easeOut(duration: 0.25), value: pose.line)
        .task(id: stage.visit) { await follow(stage.visit) }
    }

    @ViewBuilder private var bubble: some View {
        if let line = pose.line, !isLow, !(isBad && spot.hidesBubble) {
            // 框和它挨着，叠 14；另一头离屏幕边至少 14
            let pads = SRPetPlace.Say().side * 2, beside = (isBad ? spot.side : 4) + 150 * size - 14
            SRPetBubble(text: stage.pet.fill(line), tail: 0, underlined: pose.offersHint, say: .init(most: (isBad ? spot.bubble : 210) - pads), widest: max((isBad ? spot.bubble : 210) - pads, width - beside - SRPetTalk.margin - pads))
                .transition(.scale(scale: 0.94, anchor: isLeft ? .bottomLeading : .bottomTrailing).combined(with: .opacity))
        }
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
    let side: SRPetVisit.Side, isIn: Bool, reduced: Bool, spot: SRPetVisitSpot, seconds: Double
    func body(content: Content) -> some View {
        if reduced { content.offset(y: side == .bad ? spot.sink : 0).opacity(isIn ? 1 : 0).animation(.easeInOut(duration: 0.2), value: isIn) }
        else if side == .ok { content.offset(x: isIn ? 0 : 190).animation(.linear(duration: seconds), value: isIn) }
        else if spot.slidesIn { content.offset(x: isIn ? 0 : 260 * spot.scale).animation(isIn ? .timingCurve(0.3, 0.9, 0.4, 1, duration: 0.5) : .timingCurve(0.5, 0, 0.8, 0.6, duration: 0.45), value: isIn) }
        else { content.offset(y: isIn ? spot.sink : 170 + max(0, spot.bottom) * 1.2).animation(isIn ? .timingCurve(0.2, 1.2, 0.4, 1, duration: 0.5) : .timingCurve(0.5, 0, 0.8, 0.6, duration: 0.42), value: isIn) }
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
            for l in sheets { l.contentsGravity = .resize; l.minificationFilter = .trilinear; layer.addSublayer(l) }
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
            let layers = player.layers, tall = min(bounds.height, bounds.width / SRPetPlace.cellAspect)
            CATransaction.begin(); CATransaction.setDisableActions(true)
            for (i, l) in sheets.enumerated() {
                let cell = i < layers.count ? layers[i].cell : .narrow, w = tall * SRPetPlace.cellAspect * cell.across, h = tall * cell.up
                l.frame = CGRect(x: bounds.midX - w / 2, y: bounds.midY - h / 2, width: w, height: h); l.isHidden = i >= layers.count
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
