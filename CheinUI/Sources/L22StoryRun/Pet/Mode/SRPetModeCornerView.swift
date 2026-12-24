#if canImport(UIKit)
import SwiftUI
import UIKit

/// 故事页右下角那只：陪着读，点一下去宠物那一面，往右一划收到边上。
@MainActor final class SRPetModeCornerStage: ObservableObject {
    let pet: DGPet, player: SRPetPlayer
    @Published private(set) var line: String?
    @Published var isTucked = false { didSet { if isTucked { line = nil } } }
    @Published private(set) var isAway = false
    /// 正从掷骰的台上走过来。
    @Published private(set) var hand: SRPetModeHand?
    /// 走进来打招呼只有一次；掷完骰子回来不再来一遍。
    private(set) var hasEntered = false
    private var arriving: Task<Void, Never>?
    weak var feel: DGFeelSink?
    private var rule: SRPetModeCorner, talk = SRPetModeTalk(), hiding: Task<Void, Never>?

    /// 屏幕多宽，画面量好了告诉它。框离右边 20，左边至少留 14。
    var width = 390.0
    static let words = SRPetPlace.Say(most: 164)
    var widest: Double { width - 20 - SRPetTalk.margin - Self.words.side * 2 }

    init(pet: DGPet) { self.pet = pet; player = SRPetPlayer(pet: pet, size: .stage); rule = SRPetModeCorner(now: Self.now()) }
    static func now() -> Double { ProcessInfo.processInfo.systemUptime }

    /// 故事页每次滚动叫一次；手碰到屏幕叫一次。
    func scrolled() { rule.scrolled(now: Self.now()) }
    func touched() { if let topic = rule.touched(now: Self.now()) { player.set(.idle); say(topic) } }
    /// 从宠物那一面回来：安静地站着，不接着滚动那一下走路。
    func rest() { rule = rule.rested(now: Self.now()); player.set(.idle) }
    func hello() { play(.poke, 1.1) }
    /// 一站做完回到故事：举手跳一会儿，说一句。
    func cheer() { guard !isTucked else { return }; play(.cheer, 2.8); say(.ok) }
    func stop() { hiding?.cancel(); hiding = nil; line = nil }

    /// 掷骰收场：接过台上那只，从它站的地方走回右下角。
    func take(_ next: SRPetModeHand) {
        hasEntered = true; line = nil; isAway = false
        hand = next
        rule = rule.rested(now: Self.now())
        player.set(.walkr); rule.busy(until: Self.now() + SRPetModeHand.step)
        arriving?.cancel()
        arriving = Task { [weak self] in
            try? await Task.sleep(for: .seconds(SRPetModeHand.step))
            guard !Task.isCancelled else { return }
            self?.player.set(.idle)
            try? await Task.sleep(for: .seconds(SRPetModeHand.seconds - SRPetModeHand.step))
            if !Task.isCancelled { self?.hand = nil }
        }
    }

    func say(_ topic: SRPetModeTopic) { say(talk.line(topic, pet: pet)) }
    func say(_ text: String) {
        guard !isTucked else { return }
        line = text; UIAccessibility.post(notification: .announcement, argument: "\(pet.name)：\(text)")
        hiding?.cancel()
        hiding = Task { [weak self] in try? await Task.sleep(for: .seconds(max(2.8, SRPetBubble.hold(text, say: Self.words, widest: self?.widest)))); if !Task.isCancelled { self?.line = nil } }
    }
    private func play(_ clip: DGPetClip, _ seconds: Double) { player.set(clip); rule.busy(until: Self.now() + seconds) }

    /// 第一次出来：从右边走进来，站定了说一句。
    func walkIn(reduced: Bool) async {
        guard !hasEntered else { return }
        hasEntered = true
        guard !isTucked else { return }
        rule.busy(until: Self.now() + 2.8)
        if !reduced { isAway = true; player.set(.walk); try? await Task.sleep(for: .milliseconds(34)); isAway = false; try? await Task.sleep(for: .seconds(1.45)) }
        guard !Task.isCancelled else { return }
        play(.poke, 1.2); say(.on)
    }
    /// 看得见的时候每 0.12 秒想一下该做什么。
    func follow(stop: SRPetModeStop) async {
        while !Task.isCancelled {
            if let pose = rule.tick(now: Self.now(), stop: stop.number, metersLeft: stop.leg.metersLeft, metersTotal: stop.leg.metersTotal, isTucked: isTucked, isQuiet: stop.isQuiet) {
                if player.clip != pose.clip { player.set(pose.clip) }
                if let topic = pose.topic { say(topic) }
            }
            try? await Task.sleep(for: .milliseconds(120))
        }
    }
}

struct SRPetModeCornerView: View {
    @ObservedObject var stage: SRPetModeStage
    @ObservedObject var corner: SRPetModeCornerStage
    /// 刚翻开这一章：走进来打个招呼。
    var walksIn = false
    /// 头顶那张纸是带给下一站的，这一章没有下一站就不带。
    var isCarrying = true
    @Environment(\.accessibilityReduceMotion) private var reduced
    @Environment(\.srPetBubble) private var tone
    /// 刚横着划过：同一下松手别又当成点它。
    @State private var isSwiping = false
    /// 正按着它。
    @State private var isDown = false

    init(stage: SRPetModeStage, walksIn: Bool = false, isCarrying: Bool = true) { self.stage = stage; corner = stage.corner; self.walksIn = walksIn; self.isCarrying = isCarrying }

    var body: some View {
        // 服务器说这一站安静，它就不冒出来。
        if !stage.stop.isQuiet {
            ZStack(alignment: .bottomTrailing) {
                pet
                if let line = corner.line, !corner.isTucked {
                    SRPetBubble(text: line, tail: 40, say: SRPetModeCornerStage.words, widest: corner.widest)
                        .padding(.trailing, 20).padding(.bottom, 128)
                        .transition(reduced ? .opacity : .scale(scale: 0.94, anchor: .bottomTrailing).combined(with: .opacity))
                        .allowsHitTesting(false).accessibilityHidden(true)
                }
            }
            .animation(reduced ? nil : .easeOut(duration: 0.24), value: corner.line)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing)
            .onGeometryChange(for: Double.self) { Double($0.size.width) } action: { corner.width = $0 }
            .task(id: stage.stop.leg) { if walksIn { await corner.walkIn(reduced: reduced) }; await corner.follow(stop: stage.stop) }
            .onDisappear { corner.stop() }
        }
    }

    private var pet: some View {
        let w = SRPetModeCorner.width, h = SRPetModeCorner.height
        return ZStack(alignment: .topLeading) {
            // 还在走过来的路上：由 SRPetModeHandView 画，这里不画第二只。
            if corner.hand == nil { SRPetModeFigure(stage: stage, reduced: reduced, isCarrying: isCarrying).petPressed(isDown, reduced: reduced, anchor: .bottom) }
            Button { if !isSwiping { stage.send(corner.isTucked ? .unstow : .open) } } label: { Color.clear.contentShape(Rectangle()) }
                .buttonStyle(SRPetHit(isDown: $isDown, haptic: corner.isTucked))  // 打开那一面自己会震，叫出来不会
                .frame(width: w - 46, height: h - 38).offset(x: 26, y: 38)
                .accessibilityLabel(corner.isTucked ? "叫出\(stage.pet.name)" : "和\(stage.pet.name)玩")
                .accessibilityIdentifier("petmode.corner")
            ZStack { if !corner.isTucked, corner.hand == nil {
                Button { stage.send(.stow) } label: {
                    Image(systemName: "chevron.right").font(.system(size: 13, weight: .bold)).foregroundStyle(tone.ink.color)
                        .frame(width: 26, height: 26).background { SRPetBubbleKnob(tone: tone) }
                        .frame(width: 50, height: 50).contentShape(Rectangle())
                }
                .buttonStyle(.storyPressSilent).offset(x: w - 52, y: 2)  // 点了自己会震
                .accessibilityLabel("收起\(stage.pet.name)")
                .transition(.opacity)
            } }
            .animation(reduced ? nil : .linear(duration: SRPetModeHand.fold), value: corner.hand == nil)
        }
        .frame(width: w, height: h, alignment: .topLeading)
        .simultaneousGesture(DragGesture(minimumDistance: 12).onChanged { _ in isSwiping = true }.onEnded { g in
            Task { try? await Task.sleep(for: .milliseconds(400)); isSwiping = false }
            if let tuck = SRPetModeCorner.swiped(g.translation.width) { if tuck != corner.isTucked { stage.send(tuck ? .stow : .unstow) } }
        })
        .scaleEffect(SRPetModeCorner.scale, anchor: .bottomTrailing)
        .rotationEffect(.degrees(corner.isTucked ? -16 : 0), anchor: UnitPoint(x: 0.88, y: 1))
        .offset(x: corner.isAway ? 150 : corner.isTucked ? 92 : 0)
        .padding(.trailing, SRPetModeCorner.right).padding(.bottom, SRPetModeCorner.bottom)
        .animation(reduced ? nil : .timingCurve(0.3, 1.2, 0.4, 1, duration: 0.45), value: corner.isTucked)
        .animation(reduced || corner.isAway ? nil : .linear(duration: 1.4), value: corner.isAway)
    }
}

/// 它自己：脚下的影子、身子、头顶带着的东西。
private struct SRPetModeFigure: View {
    @ObservedObject var stage: SRPetModeStage
    let reduced: Bool, isCarrying: Bool
    var body: some View {
        let w = SRPetModeCorner.width, h = SRPetModeCorner.height
        ZStack(alignment: .topLeading) {
            Ellipse().fill(EllipticalGradient(colors: [.black.opacity(0.34), .black.opacity(0)])).frame(width: w * 0.92, height: 15).offset(x: w * 0.04, y: h - 14)
            // 顶在头后面，露出上半截；大小和位置量自网页
            if isCarrying {
                SRPetArtIcon(code: SRPetArtSource.item(stage.stop.carry.rawValue), mark: stage.machine.isDone ? stage.stop.number : 0).rotationEffect(.degrees(-5))
                    .frame(width: 37, height: 37).position(x: 78, y: 54)
            }
            SRPetPicture(player: stage.corner.player, reduced: reduced).frame(width: w, height: h)
        }
        .frame(width: w, height: h, alignment: .topLeading)
    }
}

/// 掷骰收场走回右下角的那一段。铺满整屏，放在故事页和掷骰的上面：故事那页还在立起来，它不跟着歪。
struct SRPetModeHandView: View {
    let stage: SRPetModeStage, isCarrying: Bool
    @ObservedObject private var corner: SRPetModeCornerStage
    init(stage: SRPetModeStage, isCarrying: Bool = true) { self.stage = stage; self.isCarrying = isCarrying; corner = stage.corner }

    var body: some View {
        ZStack { if let hand = corner.hand { SRPetModeHandWalk(stage: stage, hand: hand, isTucked: corner.isTucked, isCarrying: isCarrying).id(hand.from.x) } }
            .allowsHitTesting(false).accessibilityHidden(true)
    }
}

private struct SRPetModeHandWalk: View {
    let stage: SRPetModeStage, hand: SRPetModeHand, isTucked: Bool, isCarrying: Bool
    @State private var isHome = false

    var body: some View {
        let from = hand.start, rest = hand.rest, leans = isTucked && isHome
        SRPetModeFigure(stage: stage, reduced: false, isCarrying: isCarrying)
            .scaleEffect(SRPetModeCorner.scale, anchor: .bottomTrailing)
            .rotationEffect(.degrees(leans ? -16 : 0), anchor: UnitPoint(x: 0.88, y: 1))
            .offset(x: leans ? 92 : 0)
            .padding(.trailing, SRPetModeCorner.right).padding(.bottom, SRPetModeCorner.bottom)
            .frame(width: hand.width, height: hand.height, alignment: .bottomTrailing)
            .scaleEffect(x: isHome ? 1 : from.scaleX, y: isHome ? 1 : from.scaleY, anchor: UnitPoint(x: (rest.x + rest.width / 2) / hand.width, y: (rest.y + rest.height / 2) / hand.height))
            .offset(x: isHome ? 0 : from.x, y: isHome ? 0 : from.y)
            .onAppear { withAnimation(.timingCurve(0.45, 0.05, 0.35, 1, duration: SRPetModeHand.seconds)) { isHome = true } }
    }
}
#endif
