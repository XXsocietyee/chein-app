import CheinDesign
import SRCore
import SRStory
import SwiftUI

public extension View {
    /// 当前要做的事自己动一下示范。`active` 为真时出现示范一次，五秒没动再来一次，手一碰就停，碰过它就不再来；
    /// 做完把 `active` 设回假。不依赖故事页，骰子和题目都能用。`aim` 不给就用这种动作的默认方向。
    func storyCue(active: Bool, kind: StoryCueKind, aim: StoryCueAim? = nil) -> some View {
        modifier(StoryCueModifier(active: active, kind: kind, aim: aim ?? StoryCuePose.aim(kind)))
    }

    /// 等结果：慢慢明暗；减弱动态时静静暗着。
    func storyCueWaiting(_ waiting: Bool) -> some View { modifier(StoryCueWaitingModifier(waiting: waiting)) }

    /// 包在整页外面：`covered` 是弹层打开，里面所有示范暂停。旁白转子多一项，能直接去到当前目标；
    /// 目标还没滚进屏幕时用 `onSeek` 先滚过去。
    func storyCueHost(covered: Bool, onSeek: @escaping () -> Void = {}) -> some View {
        modifier(StoryCueHostModifier(covered: covered, onSeek: onSeek))
    }
}

private struct StoryCueCoveredKey: EnvironmentKey { static let defaultValue = false }
private struct StoryCueSpaceKey: EnvironmentKey { static let defaultValue: Namespace.ID? = nil }

private extension EnvironmentValues {
    var storyCueCovered: Bool {
        get { self[StoryCueCoveredKey.self] }
        set { self[StoryCueCoveredKey.self] = newValue }
    }
    var storyCueSpace: Namespace.ID? {
        get { self[StoryCueSpaceKey.self] }
        set { self[StoryCueSpaceKey.self] = newValue }
    }
}

private enum StoryCueRotor {
    static let id = "story.cue"
    static let label = CheinCopy(zh: "现在要做的", en: "Next step")
}

private struct StoryCueHostModifier: ViewModifier {
    let covered: Bool
    let onSeek: () -> Void
    @Environment(\.cheinLang) private var lang
    @Namespace private var space

    func body(content: Content) -> some View {
        let label = Text(StoryCueRotor.label.text(lang))
        content
            .environment(\.storyCueCovered, covered)
            .environment(\.storyCueSpace, space)
            .accessibilityRotor(label) {
                AccessibilityRotorEntry(label, id: StoryCueRotor.id, in: space, prepare: onSeek)
            }
    }
}

private struct StoryCueModifier: ViewModifier {
    let active: Bool
    let kind: StoryCueKind
    let aim: StoryCueAim

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.storyCueCovered) private var covered
    @Environment(\.storyCueSpace) private var hostSpace
    @Namespace private var ownSpace
    @State private var beat: StoryCueBeat?
    @State private var progress = 0.0
    @State private var wake = 0
    @State private var onScreen = false

    func body(content: Content) -> some View {
        content
            .modifier(StoryCueMotion(progress: progress, kind: kind, aim: aim, still: beat?.look == .still))
            .background { if active { StoryCueTouchWatch(onDown: { on in change { $0.touch(at: $1, onTarget: on) } }, onUp: { change { $0.release(at: $1) } }) } }
            .accessibilityRotorEntry(id: active ? StoryCueRotor.id : "", in: active ? (hostSpace ?? ownSpace) : ownSpace)
            .onAppear { onScreen = true; restart() }
            .onDisappear { onScreen = false; restart() }
            .onChange(of: active) { restart() }
            .onChange(of: kind) { restart() }
            .onChange(of: reduceMotion) { change { $0.setReduced(reduceMotion, at: $1) } }
            .onChange(of: covered) { change { covered ? $0.pause(.covered, at: $1) : $0.resume(.covered, at: $1) } }
            .onChange(of: scenePhase) { change { scenePhase == .active ? $0.resume(.hidden, at: $1) : $0.pause(.hidden, at: $1) } }
            .task(id: wake) { await keepTime() }
    }

    private var now: TimeInterval { ProcessInfo.processInfo.systemUptime }

    /// 换了目标、换了动作、重新上屏：从头来。做完或离屏：收掉。
    private func restart() {
        guard active, onScreen else {
            if beat != nil { change { beat, _ in beat.finish() } }
            beat = nil
            return
        }
        var fresh = StoryCueBeat(kind: kind, reduced: reduceMotion)
        if covered { fresh.pause(.covered, at: now) }
        if scenePhase != .active { fresh.pause(.hidden, at: now) }
        fresh.appear(at: now)
        show(from: beat, to: fresh)
        wake += 1
    }

    private func change(_ edit: (inout StoryCueBeat, TimeInterval) -> Void) {
        guard let old = beat else { return }
        var new = old
        edit(&new, now)
        show(from: old, to: new)
        wake += 1
    }

    /// 睡到下一次该动或该停，不逐帧跑。
    private func keepTime() async {
        while let old = beat, let delay = old.nextChange {
            do { try await Task.sleep(for: .seconds(delay)) } catch { return }
            guard var new = beat else { return }
            new.advance(to: now)
            show(from: old, to: new, played: true)
        }
    }

    /// `played`：到点自己演完的；其余的停都是被打断，顺着原路收回去。
    private func show(from old: StoryCueBeat?, to new: StoryCueBeat, played: Bool = false) {
        beat = new
        let was = old?.isMoving ?? false
        guard was != new.isMoving else { return }
        if new.isMoving {
            withAnimation(.linear(duration: new.length)) { progress = 1 }
        } else if played {
            settle()
        } else {
            withAnimation(.easeOut(duration: 0.14)) { progress = 0 }
        }
    }

    /// 演完：首尾同一个样子，直接归零，看不出来。
    private func settle() {
        var plain = Transaction()
        plain.disablesAnimations = true
        withTransaction(plain) { progress = 0 }
    }
}

/// 把纯数值的样子画出来。只改偏移、大小、明暗和一道线，不改版式。
private struct StoryCueMotion: ViewModifier, Animatable {
    var progress: Double
    let kind: StoryCueKind
    let aim: StoryCueAim
    let still: Bool
    @Environment(\.storySkin) private var skin

    var animatableData: Double {
        get { progress }
        set { progress = newValue }
    }

    func body(content: Content) -> some View {
        let pose = still ? StoryCuePose.rest : StoryCuePose.at(progress, kind: kind, aim: aim)
        let light = still ? StoryCueStill.of(kind).light : pose.light
        content
            .brightness((skin.isLight ? -0.12 : 0.14) * light)
            .shadow(color: skin.accent.opacity(0.5 * light), radius: 8 * light)
            .scaleEffect(pose.scale)
            .offset(x: pose.dx, y: pose.dy)
            .overlay { StoryCueLine(kind: kind, aim: aim, still: still, reach: pose.reach) }
    }
}

/// 连线示范伸出去的那截线，和减弱动态时的那道线。
private struct StoryCueLine: View {
    let kind: StoryCueKind
    let aim: StoryCueAim
    let still: Bool
    let reach: Double
    @Environment(\.storySkin) private var skin

    var body: some View {
        GeometryReader { box in
            let mark = StoryCueStill.of(kind)
            let wide = aim.x != 0
            let ax = CGFloat(aim.x), ay = CGFloat(aim.y), thick = CGFloat(mark.width)
            let edge = CGPoint(x: box.size.width / 2 * (1 + ax), y: box.size.height / 2 * (1 + ay))
            if kind == .connect {
                let out = CGFloat(still ? StoryCuePose.maxReach : reach)
                if out > 0 {
                    Capsule().fill(skin.accent)
                        .frame(width: wide ? out : thick, height: wide ? thick : out)
                        .position(x: edge.x + ax * out / 2, y: edge.y + ay * out / 2)
                }
            } else if still {
                let long = (wide ? box.size.height : box.size.width) * CGFloat(mark.span)
                Capsule().fill(skin.accent)
                    .frame(width: wide ? thick : long, height: wide ? long : thick)
                    .position(x: edge.x + ax * thick, y: edge.y + ay * thick)
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

private struct StoryCueWaitingModifier: ViewModifier {
    let waiting: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var dim = false

    func body(content: Content) -> some View {
        content
            .opacity(dim ? 0.5 : 1)
            .onAppear { breathe() }
            .onChange(of: waiting) { breathe() }
            .onChange(of: reduceMotion) { breathe() }
    }

    private func breathe() {
        if waiting, !reduceMotion {
            dim = false
            withAnimation(.easeInOut(duration: 1.1).repeatForever(autoreverses: true)) { dim = true }
        } else {
            withAnimation(reduceMotion ? nil : .easeOut(duration: 0.2)) { dim = waiting }
        }
    }
}
