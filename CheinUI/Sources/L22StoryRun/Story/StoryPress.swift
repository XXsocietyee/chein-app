import CheinDesign
import SRStory
import SwiftUI

// 这一块的按钮都用 App 的 `CheinPressStyle`：按下去看得见、有轻震，减弱动态时只变明暗。
// 这里只给它几个短名字，没有第二套样子。`Checks/fast/press.mjs` 查有没有漏掉的。
extension ButtonStyle where Self == CheinPressStyle {
    static var storyPress: CheinPressStyle { CheinPressStyle(.pill, haptic: true) }
    /// 点了以后自己会震的：按下去只变样子，不震第二次。
    static var storyPressSilent: CheinPressStyle { CheinPressStyle(.pill, haptic: false) }
    /// 大块的：卡片、图。
    static var storyCard: CheinPressStyle { CheinPressStyle(.card, haptic: true) }
    static var storyCardSilent: CheinPressStyle { CheinPressStyle(.card, haptic: false) }
    /// 整行宽的：只变明暗，不缩。
    static var storyRow: CheinPressStyle { CheinPressStyle(.row, haptic: true) }
    static var storyRowSilent: CheinPressStyle { CheinPressStyle(.row, haptic: false) }
}

/// 自己什么都不画、盖在画面上的按钮：按着时蒙一层淡淡的影子，松开就没了。
struct StoryClearPress<S: Shape>: ButtonStyle {
    let shape: S
    @Environment(\.storySkin) private var skin
    init(shape: S) { self.shape = shape }

    func makeBody(configuration: Configuration) -> some View {
        CheinPressStyle(.row, haptic: true).makeBody(configuration: configuration)
            .overlay { shape.fill(skin.ink.opacity(configuration.isPressed ? 0.12 : 0)).allowsHitTesting(false) }
    }
}

/// 盖在宠物身上的按钮：自己是透明的，按没按着告诉外面，由宠物那张图变。
struct SRPetHit: ButtonStyle {
    @Binding var isDown: Bool
    var haptic = true
    func makeBody(configuration: Configuration) -> some View {
        CheinPressStyle(.card, haptic: haptic).makeBody(configuration: configuration)
            .onChange(of: configuration.isPressed) { _, now in isDown = now }
    }
}
extension View {
    /// 按着的那只：和 `CheinPressStyle` 的卡片一样，淡一点、缩一点；减弱动态时只变明暗。
    func petPressed(_ isDown: Bool, reduced: Bool, anchor: UnitPoint = .center) -> some View {
        opacity(isDown ? 0.9 : 1).scaleEffect(isDown && !reduced ? 0.97 : 1, anchor: anchor)
            .animation(isDown ? CheinMotion.press : CheinMotion.pop, value: isDown)
    }
}

/// 要等服务器的按钮现在该是什么样子，从外面给。
struct StoryWaitSign: Equatable { var look: StoryWaitLook?, ink: Color? }
private struct StoryWaitSignKey: EnvironmentKey { static let defaultValue = StoryWaitSign(look: nil, ink: nil) }
extension EnvironmentValues {
    var storyWaitSign: StoryWaitSign {
        get { self[StoryWaitSignKey.self] }
        set { self[StoryWaitSignKey.self] = newValue }
    }
}

/// 同一个按钮，等久了里面换成三个点，再久换成「再试一次」。平时和 `storyPress` 一样。
struct StoryWaitPress: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        CheinPressStyle(.pill, haptic: true).makeBody(configuration: configuration).modifier(StoryWaitFace())
    }
}
private struct StoryWaitFace: ViewModifier {
    @Environment(\.storyWaitSign) private var sign
    @Environment(\.storySkin) private var skin
    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduced
    @State private var hasDots = false

    func body(content: Content) -> some View {
        content.opacity(sign.look == .waiting || sign.look == .again ? 0 : 1)
            .overlay {
                if hasDots, sign.look == .sent || sign.look == .waiting { QZWaitDots(ink: sign.ink ?? skin.ink, isStill: reduced) }
            }
            .overlay(alignment: .leading) {
                if sign.look == .again {
                    Text(StoryStopCopy.retry.text(lang)).font(.footnote.weight(.semibold)).foregroundStyle(sign.ink ?? skin.ink).lineLimit(1).fixedSize().padding(.leading, 10).allowsHitTesting(false)
                }
            }
            .task(id: sign.look == nil || sign.look == .again) {
                hasDots = false
                guard sign.look == .sent || sign.look == .waiting else { return }
                // 三个点自己要过 0.4 秒才出来，加起来正好是 0.6
                try? await Task.sleep(for: .milliseconds(200))
                if !Task.isCancelled { hasDots = true }
            }
    }
}
