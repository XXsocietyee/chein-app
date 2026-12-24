#if canImport(UIKit)
import SRCore
import SRSkins
import SRStory
import SwiftUI

/// 点「开始游戏」那一刻票夹那一屏：整屏的图、票上那张图、票在哪。单位是点。有它才有进场。
public struct StoryRunLaunch {
    let input: SREntranceInput
    public init(page: CGImage, cover: CGImage, ticket: CGRect, size: CGSize, scale: CGFloat) {
        input = SREntranceInput(page: page, cover: cover, ticket: ticket, size: size, scale: scale)
    }
    /// 票停在屏上时先备好着色器，点下去不卡。
    @MainActor public static func warm(_ look: Look, _ palette: Palette) { StoryEntrancePlan(look, palette, reduced: false).warm() }
}

/// 四套进场各有多长、几时开始露出底下那一屏。
struct StoryEntrancePlan {
    let look: Look, palette: Palette, pet: Pet, reduced: Bool
    init(_ look: Look, _ palette: Palette, pet: Pet = .peng, reduced: Bool) { self.look = look; self.palette = palette; self.pet = pet; self.reduced = reduced }
    private var ground: DGPalette { DGPalette(rawValue: palette.rawValue) ?? .standard }

    var length: Double {
        if reduced { return 200 }
        return switch look {
        case .stardust: SREntranceStardust.length
        case .survival: SREntranceSurvival.length
        case .cyber: SREntranceCyber.length
        case .paper: SREntrancePaper.length
        }
    }
    /// 底下那一屏还没备好，就停在这一刻等：再往后它就露出来了。
    var hold: Double {
        if reduced { return 0 }
        return switch look {
        case .stardust: SREntranceStardustPath.hand
        case .survival: SREntranceSurvivalPath.near
        case .cyber: SREntranceCyberPath.join
        case .paper: SREntrancePaperPath.stand
        }
    }
    func pose(at ms: Double, in size: CGSize) -> SREntrancePose {
        if reduced { return SREntrancePose() }
        return switch look {
        case .stardust: SREntranceStardust.pose(at: ms, in: size)
        case .survival: SREntranceSurvival.pose(at: ms, in: size)
        case .cyber: SREntranceCyber.pose(at: ms, in: size)
        case .paper: SREntrancePaper.pose(at: ms, in: size)
        }
    }
    @ViewBuilder func scene(_ input: SREntranceInput, _ ms: Double) -> some View {
        if reduced { fade(input, ms) } else {
            switch look {
            case .stardust: SREntranceStardust(input: input, ms: ms)
            case .survival: SREntranceSurvival(input: input, ms: ms)
            case .cyber: SREntranceCyber(input: input, ms: ms)
            case .paper: paper(input, ms)
            }
        }
    }
    private func paper(_ input: SREntranceInput, _ ms: Double) -> some View {
        var s = SREntrancePaper(input: input, ms: ms)
        s.palette = ground; s.pet = DGPet(server: pet.rawValue)
        return s
    }
    private func fade(_ input: SREntranceInput, _ ms: Double) -> some View {
        Image(decorative: input.page, scale: input.scale).resizable().frame(width: input.size.width, height: input.size.height).opacity(1 - ms / length)
    }
    @MainActor func warm() {
        switch look {
        case .stardust: SREntranceStardust.warm()
        case .survival: SREntranceSurvival.warm()
        case .cyber: SREntranceCyber.warm()
        case .paper: SREntrancePaper.warm(ground)
        }
    }
}

/// 底下那一屏此刻的镜头。只有用它的那一层每帧重算。
@MainActor final class StoryEntranceLens: ObservableObject {
    @Published var pose = SREntrancePose() { didSet { onMove?(pose) } }
    /// 骰子那一层自己照着画，不等整屏重算。
    var onMove: ((SREntrancePose) -> Void)?
}
private struct SREntranceLensKey: EnvironmentKey { static let defaultValue: StoryEntranceLens? = nil }
extension EnvironmentValues { var srEntrance: StoryEntranceLens? { get { self[SREntranceLensKey.self] } set { self[SREntranceLensKey.self] = newValue } } }
/// 只在画的时候变，排版不理它：直接用 scaleEffect，里面铺满全屏的底会缩成安全区那么高，停稳时跳一下。
struct StoryEntrancePose: ViewModifier {
    @ObservedObject var lens: StoryEntranceLens
    /// 整屏的正中，从安全区的左上角量。
    let middle: CGPoint
    func body(content: Content) -> some View {
        let p = lens.pose
        content.overlay { if p.light < 1 { Color.black.opacity(1 - p.light).ignoresSafeArea().allowsHitTesting(false) } }
            .modifier(Turn(pose: p, middle: middle).ignoredByLayout())
    }

    private struct Turn: GeometryEffect {
        let pose: SREntrancePose, middle: CGPoint
        func effectValue(size: CGSize) -> ProjectionTransform {
            ProjectionTransform(CGAffineTransform(translationX: middle.x + pose.x, y: middle.y + pose.y).rotated(by: pose.turn * .pi / 180).scaledBy(x: pose.scale, y: pose.scale).translatedBy(x: -middle.x, y: -middle.y))
        }
    }
}

/// 盖在最上面的进场。底下是真的那一屏，两边是同一只宠物、同一颗骰子。
struct StoryEntranceView: View {
    let input: SREntranceInput, plan: StoryEntrancePlan, skin: Skin, canReveal: Bool, failed: Bool
    let retry: () -> Void, leave: () -> Void, onDone: () -> Void
    @StateObject private var clock: StoryEntranceClock
    @Environment(\.scenePhase) private var phase

    init(input: SREntranceInput, plan: StoryEntrancePlan, lens: StoryEntranceLens, skin: Skin, canReveal: Bool, failed: Bool, retry: @escaping () -> Void, leave: @escaping () -> Void, onDone: @escaping () -> Void) {
        self.input = input; self.plan = plan; self.skin = skin; self.canReveal = canReveal; self.failed = failed
        self.retry = retry; self.leave = leave; self.onDone = onDone
        _clock = StateObject(wrappedValue: StoryEntranceClock(plan, input.size, lens))
    }

    var body: some View {
        ZStack {
            // 走完以前底下点不到
            Color.clear.contentShape(Rectangle())
            plan.scene(input, clock.time.ms)
            if failed, clock.time.isHeld { StoryHostRetry(skin: skin, act: retry) }
        }
        .overlay(alignment: .topLeading) {
            // 头一帧那张图上就有票夹自己的返回，在同一个地方
            Button(action: leave) { Color.clear.frame(width: 60, height: 60).contentShape(Rectangle()) }
                .buttonStyle(.plain).padding(.top, StoryBackFace.top - 8).accessibilityLabel("返回").accessibilityIdentifier("nav.back")
        }
        .ignoresSafeArea()
        .onAppear { clock.canReveal = canReveal; clock.onDone = onDone; if phase == .active { clock.start() } }
        .onDisappear { clock.stop() }
        .onChange(of: canReveal) { _, now in clock.canReveal = now }
        .onChange(of: phase) { _, now in if now == .active { clock.start() } else { clock.stop() } }
    }
}

@MainActor final class StoryEntranceClock: ObservableObject {
    @Published private(set) var time: StoryEntranceTime
    var canReveal = false, onDone: () -> Void = {}
    private let plan: StoryEntrancePlan, size: CGSize, lens: StoryEntranceLens
    private var link: CADisplayLink?, last: Double?

    init(_ plan: StoryEntrancePlan, _ size: CGSize, _ lens: StoryEntranceLens) {
        self.plan = plan; self.size = size; self.lens = lens
        time = StoryEntranceTime(length: plan.length, hold: plan.hold)
        lens.pose = plan.pose(at: 0, in: size)
    }

    func start() {
        guard link == nil, !time.isDone else { return }
        let link = CADisplayLink(target: Beat(self), selector: #selector(Beat.tick(_:)))
        link.preferredFrameRateRange = SRDuelClock.fast
        link.add(to: .main, forMode: .common)
        self.link = link
    }
    func stop() { link?.invalidate(); link = nil; last = nil }

    fileprivate func frame(_ now: Double) {
        let dt = now - (last ?? now)
        last = now
        var next = time
        next.pass(dt, canReveal: canReveal)
        guard next != time else { return }
        time = next
        lens.pose = next.isDone ? SREntrancePose() : plan.pose(at: next.ms, in: size)
        if next.isDone { stop(); onDone() }
    }

    @MainActor private final class Beat: NSObject {
        private weak var clock: StoryEntranceClock?
        init(_ clock: StoryEntranceClock) { self.clock = clock }
        @objc func tick(_ link: CADisplayLink) { if let clock { clock.frame(link.timestamp) } else { link.invalidate() } }
    }
}

/// 进场还没走完：掷骰那一屏的字、气泡、返回先不出来，不然会跟着镜头由小变大。
private struct SRHushedKey: EnvironmentKey { static let defaultValue = false }
extension EnvironmentValues { var srHushed: Bool { get { self[SRHushedKey.self] } set { self[SRHushedKey.self] = newValue } } }
private struct SRHush: ViewModifier {
    @Environment(\.srHushed) private var hushed
    func body(content: Content) -> some View { content.opacity(hushed ? 0 : 1).animation(.linear(duration: 0.2), value: hushed) }
}
extension View { func hushedOnEntrance() -> some View { modifier(SRHush()) } }
#endif
