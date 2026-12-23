import SRCore
import SRStory
import SwiftUI

public extension View {
    /// 恢复球的位置：盖在整页故事上。归零以后等一会儿，整页的字退下去，球进来；`ball` 演完叫一声，字再回来，滚到哪里不变。
    /// `zero`：服务器说归零的那几样。`inQuestion`：题还开着。`busy`：题没收起来、骰子没掷完、东西没收好。
    /// 球由外面给，这里不画、不算撞了几下。
    func storyHealSpot<Ball: View>(zero: [StatKind], inQuestion: Bool = false, busy: Bool = false,
                                   @ViewBuilder ball: @escaping (_ close: @escaping () -> Void) -> Ball) -> some View {
        modifier(StoryHealSpotModifier(cause: StoryHealSpot.cause(zero), inQuestion: inQuestion, busy: busy, ball: ball))
    }
}

private struct StoryHealSpotModifier<Ball: View>: ViewModifier {
    let cause: StoryHealSpot.Cause?, inQuestion: Bool, busy: Bool
    let ball: (@escaping () -> Void) -> Ball

    /// 等的时候忙不忙会变，等的那段要看最新的。
    private final class Now { var inQuestion = false, busy = false }

    @Environment(\.storySkin) private var skin
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var now = Now()
    @State private var isOpen = false

    func body(content: Content) -> some View {
        content
            .opacity(isOpen ? 0 : 1)
            .animation(.easeInOut(duration: StoryHealSpot.textFade), value: isOpen)
            .allowsHitTesting(!isOpen)
            .accessibilityHidden(isOpen)
            .background { skin.ground.opacity(isOpen ? 1 : 0).ignoresSafeArea() }
            .overlay {
                ZStack {
                    if isOpen { ball { isOpen = false }.ignoresSafeArea().transition(.opacity) }
                }
                .animation(.easeInOut(duration: StoryHealSpot.ballFade), value: isOpen)
            }
            .onChange(of: inQuestion, initial: true) { now.inQuestion = inQuestion }
            .onChange(of: busy, initial: true) { now.busy = busy }
            .task(id: cause) { await wait() }
    }

    @MainActor private func wait() async {
        // 不归零了也不在这里关：球自己演完「活过来了」才叫 close。
        guard let cause, !isOpen else { return }
        now.inQuestion = inQuestion; now.busy = busy
        let delay = StoryHealSpot.delay(cause, inQuestion: inQuestion, reduced: reduceMotion), start = ProcessInfo.processInfo.systemUptime
        var rest = delay
        while (try? await Task.sleep(for: .seconds(rest))) != nil {
            if StoryHealSpot.opens(cause, waited: ProcessInfo.processInfo.systemUptime - start + 0.01, delay: delay, busy: now.busy) { isOpen = true; return }
            rest = StoryHealSpot.retry
        }
    }
}

#if DEBUG
#Preview("字退下去，球进来") {
    VStack(alignment: .leading, spacing: 22) {
        StoryTextView(text: "柜台的灯还亮着。架子上只剩一只旧收音机。", revealed: true)
        StoryTextView(text: "你拧了一下旋钮，它自己响了起来。", revealed: true)
    }
    .padding(30).frame(maxWidth: .infinity, maxHeight: .infinity)
    .storyHealSpot(zero: [.hp]) { close in
        GeometryReader { geo in
            let at = StoryHealSpot.start(width: geo.size.width)
            Circle().fill(StorySkin.preview.ink).frame(width: StoryHealSpot.radius * 2, height: StoryHealSpot.radius * 2).position(x: at.x, y: at.y)
        }
        .task { try? await Task.sleep(for: .seconds(2)); close() }
    }
    .background(StorySkin.preview.ground).environment(\.storySkin, .preview)
}
#endif
