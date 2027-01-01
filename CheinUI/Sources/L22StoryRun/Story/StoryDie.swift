import SRCore
import SwiftUI

/// 故事、结局、纪念卡、「这一趟」里的小骰子，画法用掷骰组的 `SRDieMarkView`。`roll` 是 nil：还没掷。
/// 旁白的话由外面写。
struct StoryDie: View {
    let roll: DieResult?, size: Double
    /// 暗底、里面透光的那种：结尾和卡上。
    var glowing = false
    var turn = 0.0
    @Environment(\.storySkin) private var skin
    @Environment(\.accessibilityDifferentiateWithoutColor) private var withoutColor

    private var state: SRDieMark.State {
        guard let roll else { return .waiting }
        return roll.lucky ? .lucky(roll.shown) : roll.ok ? .passed(roll.shown) : .failed(roll.shown)
    }

    var body: some View {
        SRDieMarkView(skin: .make(look: DGLook(rawValue: skin.look.rawValue)!, palette: DGPalette(rawValue: skin.pal.rawValue)!), state: state, size: size, glowing: glowing)
            // 「不只靠颜色区分」：没过的外面多一圈虚线。
            .overlay {
                if withoutColor, let roll, !roll.ok {
                    Circle().stroke(skin.ink, style: StrokeStyle(lineWidth: 1.5, dash: [3, 3])).padding(-3)
                }
            }
            .rotationEffect(.degrees(turn))
            .accessibilityHidden(true)
    }
}

/// 点骰子时把它在屏幕上的位置交出去，大骰子从那里飞起来。
struct StoryDieSpot: ViewModifier {
    let moved: (CGRect) -> Void
    func body(content: Content) -> some View {
        content.onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { moved($0) }
    }
}
