import CheinDesign
import SRCore
import SRStory
import SwiftUI
#if os(iOS)
import Combine
import CoreMotion
#endif

/// 会转的那张卡：跟手、惯性、点一下翻面、进场转一圈半、自己歪一下示范。规则都在 Logic/StoryCardSpin.swift。
struct StoryCardTurner<Front: View, Back: View>: View {
    let scale: Double
    let spokenFront: String, spokenBack: String
    let onFeel: (String) -> Void
    @ViewBuilder let front: Front
    @ViewBuilder let back: Back

    @State private var spin = StoryCardSpin()
    @State private var hint = StoryCardHint()
    @State private var lean = 0.0
    @State private var arrived = false
    @State private var faded = false
    @GestureState private var touching = false
    @Environment(\.storySkin) private var skin
    @Environment(\.accessibilityReduceMotion) private var systemStill
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.storyStill) private var storyStill
    #if os(iOS)
    @StateObject private var tilt = StoryCardTilt()
    #endif

    /// 系统的减弱动态，或应用里关了动态效果。
    private var reduceMotion: Bool { systemStill || storyStill }

    private var paused: Bool {
        !arrived || reduceMotion || scenePhase != .active || (hint.over && spin.resting(lean: lean))
    }

    var body: some View {
        if storyStill {
            // 结局卡只做渐隐。原生按钮不会抢走大字版的竖向滚动。
            Button(action: flip) {
                ZStack {
                    front.opacity(spin.restsOnBack ? 0 : 1)
                    back.opacity(spin.restsOnBack ? 1 : 0)
                }
                .frame(width: StoryCardLayout.cardWidth, height: StoryCardLayout.cardHeight)
                .clipShape(RoundedRectangle(cornerRadius: StoryCardLook(skin.base).corner, style: .continuous))
                .scaleEffect(scale)
                .frame(width: StoryCardLayout.cardWidth * scale, height: StoryCardLayout.cardHeight * scale)
                .animation(.easeInOut(duration: systemStill ? 0.15 : 0.3), value: spin.restsOnBack)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(Text(verbatim: spin.restsOnBack ? spokenBack : spokenFront))
        } else {
            turningCard
        }
    }

    private var turningCard: some View {
        TimelineView(.animation(paused: paused)) { context in
            card.onChange(of: context.date) { old, new in step(new.timeIntervalSince(old)) }
        }
        .frame(width: StoryCardLayout.cardWidth, height: StoryCardLayout.cardHeight)
        .contentShape(Rectangle())
        .gesture(turning)
        .onChange(of: touching) { _, down in if !down, spin.dragging { spin.cancel() } }
        .scaleEffect(scale * (arrived || reduceMotion ? 1 : 0.8))
        .frame(width: StoryCardLayout.cardWidth * scale, height: StoryCardLayout.cardHeight * scale)
        .offset(y: arrived || reduceMotion ? 0 : -120)
        .opacity(faded ? 1 : 0)
        .onAppear(perform: arrive)
        #if os(iOS)
        // 停着的时候也要能被叫醒：倾斜一变，卡就不算停稳了。
        .onReceive(tilt.$x.combineLatest(tilt.$y)) { x, y in if !reduceMotion { spin.lean(x: x, y: y) } }
        #endif
        .onDisappear { stopTilt() }
        .onChange(of: scenePhase) { _, phase in if phase == .active { startTilt() } else { stopTilt() } }
        .onChange(of: reduceMotion) { _, still in
            if still { hint.touched(); lean = 0; spin.cancel(); stopTilt() } else { startTilt() }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: spin.restsOnBack ? spokenBack : spokenFront))
        .accessibilityAddTraits(.isButton)
        .accessibilityAction { flip() }
    }

    private var card: some View {
        let shape = RoundedRectangle(cornerRadius: StoryCardLook(skin.base).corner, style: .continuous)
        let angle = reduceMotion ? spin.target : spin.angle
        let isBack = StoryCardSpin.isBack(angle)
        // 减弱动态时不演示范：没碰过的卡描一圈亮边，碰过就没有了；平时和网页一样没有边。
        let calling = reduceMotion && !spin.restsOnBack && !hint.over
        return ZStack {
            front.opacity(isBack ? 0 : 1)
            back.rotation3DEffect(.degrees(180), axis: (x: 0, y: 1, z: 0)).opacity(isBack ? 1 : 0)
            glare(angle)
        }
        .compositingGroup()
        .clipShape(shape)
        .overlay { if calling { shape.strokeBorder(skin.ink.opacity(0.7), lineWidth: 2.5) } }
        .shadow(color: StoryPaint.dark.opacity(0.35), radius: 25, y: 18)
        .rotation3DEffect(.degrees(angle), axis: (x: 0, y: 1, z: 0), perspective: 0.38)
        .rotation3DEffect(.degrees(reduceMotion ? 0 : spin.tilt), axis: (x: 1, y: 0, z: 0), perspective: 0.38)
    }

    /// 反光只在屏幕上有，分享图不画它。
    private func glare(_ angle: Double) -> some View {
        let at = StoryCardGlare.place(angle: angle, lightX: spin.lightX, lightY: spin.lightY, width: StoryCardLayout.cardWidth, height: StoryCardLayout.cardHeight)
        return RadialGradient(colors: [StoryPaint.light.opacity(StoryCardGlare.peak), StoryPaint.light.opacity(0)],
                              center: UnitPoint(x: at.x, y: at.y), startRadius: 0, endRadius: at.radius)
            .opacity(StoryCardGlare.strength)
            .blendMode(.softLight)
            .allowsHitTesting(false)
    }

    // MARK: 动作

    private var turning: some Gesture {
        DragGesture(minimumDistance: 0, coordinateSpace: .local)
            .updating($touching) { _, down, _ in down = true }
            .onChanged { v in
                let t = v.time.timeIntervalSinceReferenceDate
                if !spin.dragging {
                    spin.touch(x: v.startLocation.x, at: t)
                    hint.touched(); lean = 0
                }
                spin.drag(x: v.location.x, at: t, fx: v.location.x / StoryCardLayout.cardWidth,
                          fy: v.location.y / StoryCardLayout.cardHeight, still: reduceMotion)
            }
            .onEnded { v in
                switch spin.release(at: v.time.timeIntervalSinceReferenceDate, still: reduceMotion) {
                case .flipped: onFeel("card.flip")
                case .settled: onFeel("card.settle")
                case .none: break
                }
            }
    }

    private func flip() {
        hint.touched(); lean = 0
        spin.flip(still: reduceMotion)
        onFeel("card.flip")
    }

    private func step(_ seconds: Double) {
        lean = hint.tick(seconds, settled: spin.resting(lean: lean))
        spin.step(seconds, hint: lean)
    }

    private func arrive() {
        startTilt()
        guard !arrived else { return }
        if reduceMotion {
            withAnimation(.easeOut(duration: 0.2)) { arrived = true; faded = true }
        } else {
            spin = StoryCardSpin(entering: true)
            withAnimation(.timingCurve(0.25, 0.1, 0.25, 1, duration: 0.6)) { faded = true }
            withAnimation(.timingCurve(0.22, 1.25, 0.36, 1, duration: 1.2)) { arrived = true }
        }
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(reduceMotion ? 0 : 900))
            onFeel("card.arrive")
        }
    }

    private func startTilt() {
        #if os(iOS)
        if !reduceMotion { tilt.start() }
        #endif
    }
    private func stopTilt() {
        #if os(iOS)
        tilt.stop()
        #endif
    }
}

#if os(iOS)
/// 手机歪一点，卡和反光跟着歪一点。只读重力方向，不需要权限；量程照原型：左右 25 度、前后以 50 度为中间。
@MainActor
final class StoryCardTilt: ObservableObject {
    @Published private(set) var x = 0.0
    @Published private(set) var y = 0.0
    private let manager = CMMotionManager()

    func start() {
        guard manager.isDeviceMotionAvailable, !manager.isDeviceMotionActive else { return }
        manager.deviceMotionUpdateInterval = 1 / 30
        manager.startDeviceMotionUpdates(to: .main) { [weak self] motion, _ in
            guard let g = motion?.gravity else { return }
            let side = asin(min(1, max(-1, g.x))) * 180 / .pi / 25
            let front = (atan2(-g.y, -g.z) * 180 / .pi - 50) / 25
            MainActor.assumeIsolated { self?.take(min(1, max(-1, side)), min(1, max(-1, front))) }
        }
    }
    func stop() { manager.stopDeviceMotionUpdates() }

    private func take(_ nx: Double, _ ny: Double) {
        guard abs(nx - x) > 0.02 || abs(ny - y) > 0.02 else { return }
        x += (nx - x) * 0.3; y += (ny - y) * 0.3
    }
}
#endif
