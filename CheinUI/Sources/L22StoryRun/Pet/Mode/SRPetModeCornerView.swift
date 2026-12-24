#if canImport(UIKit)
import SwiftUI
import UIKit

/// 故事页右下角那只：陪着读，点一下去宠物那一面，往右一划收到边上。
@MainActor final class SRPetModeCornerStage: ObservableObject {
    let pet: DGPet, player: SRPetPlayer
    @Published private(set) var line: String?
    @Published var isTucked = false { didSet { if isTucked { line = nil } } }
    @Published private(set) var isAway = false
    weak var feel: DGFeelSink?
    private var rule: SRPetModeCorner, talk = SRPetModeTalk(), hiding: Task<Void, Never>?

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

    func say(_ topic: SRPetModeTopic) { say(talk.line(topic, pet: pet)) }
    func say(_ text: String) {
        guard !isTucked else { return }
        line = text; UIAccessibility.post(notification: .announcement, argument: "\(pet.name)：\(text)")
        hiding?.cancel()
        hiding = Task { [weak self] in try? await Task.sleep(for: .seconds(2.8)); if !Task.isCancelled { self?.line = nil } }
    }
    private func play(_ clip: DGPetClip, _ seconds: Double) { player.set(clip); rule.busy(until: Self.now() + seconds) }

    /// 第一次出来：从右边走进来，站定了说一句。
    func walkIn(reduced: Bool) async {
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
    @Environment(\.accessibilityReduceMotion) private var reduced
    @State private var hasEntered = false
    /// 刚横着划过：同一下松手别又当成点它。
    @State private var isSwiping = false

    init(stage: SRPetModeStage, walksIn: Bool = false) { self.stage = stage; corner = stage.corner; self.walksIn = walksIn }

    var body: some View {
        // 服务器说这一站安静，它就不冒出来。
        if !stage.stop.isQuiet {
            ZStack(alignment: .bottomTrailing) {
                pet
                if let line = corner.line, !corner.isTucked {
                    SRPetBubble(text: line, tail: 40).frame(maxWidth: 200, alignment: .trailing).fixedSize(horizontal: false, vertical: true)
                        .padding(.trailing, 20).padding(.bottom, 128)
                        .transition(reduced ? .opacity : .scale(scale: 0.94, anchor: .bottomTrailing).combined(with: .opacity))
                        .allowsHitTesting(false).accessibilityHidden(true)
                }
            }
            .animation(reduced ? nil : .easeOut(duration: 0.24), value: corner.line)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing)
            .task(id: stage.stop.leg) { if walksIn, !hasEntered { hasEntered = true; await corner.walkIn(reduced: reduced) }; await corner.follow(stop: stage.stop) }
            .onDisappear { corner.stop() }
        }
    }

    private var pet: some View {
        let w = SRPetModeCorner.width, h = SRPetModeCorner.height
        return ZStack(alignment: .topLeading) {
            Ellipse().fill(RadialGradient(colors: [.black.opacity(0.34), .black.opacity(0)], center: .center, startRadius: 0, endRadius: 60)).frame(width: 96, height: 15).offset(x: 30, y: h - 14)
            SRPetPicture(player: corner.player, reduced: reduced).frame(width: w, height: h)
            SRPetArtIcon(code: SRPetArtSource.item(stage.stop.carry.rawValue), mark: stage.machine.isDone ? stage.stop.number : 0).rotationEffect(.degrees(-5))
                .frame(width: 52, height: 44).offset(x: w / 2 - 26, y: -6)
            Button { if !isSwiping { stage.send(corner.isTucked ? .unstow : .open) } } label: { Color.clear.contentShape(Rectangle()) }
                .buttonStyle(.plain)
                .frame(width: w - 46, height: h - 38).offset(x: 26, y: 38)
                .accessibilityLabel(corner.isTucked ? "叫出\(stage.pet.name)" : "和\(stage.pet.name)玩")
                .accessibilityIdentifier("petmode.corner")
            if !corner.isTucked {
                Button { stage.send(.stow) } label: {
                    Image(systemName: "chevron.right").font(.system(size: 13, weight: .bold)).foregroundStyle(Color(white: 0.07))
                        .frame(width: 26, height: 26).background(.white.opacity(0.92), in: Circle()).shadow(color: .black.opacity(0.2), radius: 4, y: 2)
                        .frame(width: 50, height: 50).contentShape(Rectangle())
                }
                .buttonStyle(.plain).offset(x: w - 52, y: 2)
                .accessibilityLabel("收起\(stage.pet.name)")
            }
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
#endif
