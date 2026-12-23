#if DEBUG
import CheinDesign
import SRCore
import SRStory
import SwiftUI

// 只用虚构主题《最后一件失物》。颜色照原型各主题的默认配色和一种浅色配色，只给预览用。
private enum StoryCardSample {
    static let title = "最后一件失物"
    static let said = StorySaid(text: "把门留着，等她自己来拿")
    static let side = StorySaid(text: "在墨点旁边写上「我来过」")
    static let long = StorySaid(text: "我想在天亮以前，把这一屋子没有人来认领的东西，一件一件地擦干净，摆整齐，然后把灯留着，把门也留着，等他们自己来拿。")
    static let ending = StoryEnding(id: "e1", name: "结局 · 她自己来拿", blocks: [StoryBlock(id: "t", kind: .text("天快亮了。\n柜台上只剩一盏灯，和一把没有人来拿的伞。门还开着。"))], perfect: true)
    static let rolls = [DieResult(shown: 12, need: 11, ok: true, lucky: false), DieResult(shown: 2, need: 16, ok: true, lucky: true), DieResult(shown: 19, need: 22, ok: false, lucky: false)]
    static let extras = StoryCardExtras(heading: "收下最后一张签", place: "白塔渡口", date: "2026.12.23", serial: "失物 2101", chapters: ["最后一夜", "簿子上的名字", "对岸的灯"])

    static func skin(_ look: Look, light: Bool = false) -> StorySkin {
        func c(_ v: UInt32) -> Color { StoryCardHue(v).color }
        let (g, i, s, a, pal): (UInt32, UInt32, UInt32, UInt32, Palette) = switch (look, light) {
        case (.stardust, false): (0x0A0A0A, 0xF2F2F0, 0x9AA0AA, 0xE9E2D0, .standard)
        case (.stardust, true): (0xF5F6F8, 0x111318, 0x575E6C, 0x111318, .white)
        case (.paper, false): (0x1C1A18, 0xEEE6D2, 0xBDB299, 0xD9A93F, .standard)
        case (.paper, true): (0xF2EAD8, 0x2A2420, 0x5D524C, 0xB02C24, .red)
        case (.survival, false): (0x0E1012, 0xE4E7E9, 0xCACED2, 0xFF8A3D, .standard)
        case (.survival, true): (0xE3E9EE, 0x14202B, 0x3B4753, 0xD4561E, .white)
        case (.cyber, _): (0x0B0B0F, 0xECEBE4, 0xBEBEBF, 0xF3E600, .standard)
        }
        return StorySkin(look: look, pal: pal, ground: c(g), ink: c(i), inkSoft: c(s), accent: c(a), isLight: light && look != .cyber)
    }

    static func page(_ look: Look, light: Bool = false, said: StorySaid? = StoryCardSample.said, side: StorySaid? = StoryCardSample.side, rolls: [DieResult] = StoryCardSample.rolls, pet: Pet = .peng) -> some View {
        StoryCardView(title: title, ending: ending, said: said, sideSaid: side, rolls: rolls, pet: pet, extras: extras, onAgain: {}, onRecord: {})
            .environment(\.storySkin, skin(look, light: light))
    }
    static func faces(_ look: Look, light: Bool = false, side: StorySaid? = StoryCardSample.side) -> some View {
        HStack(spacing: 12) {
            StoryCardFront(title: title, ending: "她自己来拿", hero: .said(said), dice: StoryCardDice.place(rolls), pet: .douya, extras: extras)
            StoryCardBack(title: title, side: side, extras: extras)
        }
        .environment(\.storySkin, skin(look, light: light))
        .padding(12)
        .background(CheinColor.settingsGround)
    }
}

#Preview("星尘 · 整页") { StoryCardSample.page(.stardust) }
#Preview("纸本 · 整页") { StoryCardSample.page(.paper, light: true, pet: .gudu) }
#Preview("末世 · 整页") { StoryCardSample.page(.survival, pet: .mashu) }
#Preview("城市 · 整页") { StoryCardSample.page(.cyber, pet: .mian) }
#Preview("星尘 · 正反面", traits: .sizeThatFitsLayout) { StoryCardSample.faces(.stardust) }
#Preview("纸本 · 正反面", traits: .sizeThatFitsLayout) { StoryCardSample.faces(.paper) }
#Preview("末世 · 正反面", traits: .sizeThatFitsLayout) { StoryCardSample.faces(.survival) }
#Preview("城市 · 正反面", traits: .sizeThatFitsLayout) { StoryCardSample.faces(.cyber) }
#Preview("浅色 · 正反面", traits: .sizeThatFitsLayout) {
    VStack { StoryCardSample.faces(.stardust, light: true); StoryCardSample.faces(.survival, light: true) }
}
#Preview("没有支线", traits: .sizeThatFitsLayout) { StoryCardSample.faces(.paper, light: true, side: nil) }
#Preview("没有骰子") { StoryCardSample.page(.stardust, rolls: []) }
#Preview("一颗骰子") { StoryCardSample.page(.cyber, rolls: Array(StoryCardSample.rolls.prefix(1))) }
#Preview("没写过话") { StoryCardSample.page(.paper, said: nil, side: nil) }
#Preview("最长一句") { StoryCardSample.page(.survival, said: StoryCardSample.long) }
#Preview("英文 · 大字号") {
    StoryCardSample.page(.stardust).environment(\.cheinLang, .en).environment(\.dynamicTypeSize, .accessibility5)
}
#endif
