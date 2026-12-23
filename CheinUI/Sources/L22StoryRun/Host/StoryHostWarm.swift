#if canImport(UIKit)
import SRCore
import SwiftUI

/// 玩家还在看出发页、读故事的时候，先把骰子、输赢、地面的着色器和数字贴图备好，点了就能出来。
/// 第一次才花时间，以后都是现成的；没有显卡就什么也不做，画面照样走二维画法。
@MainActor enum StoryHostWarm {
    /// 数字贴图没人用会自己放掉，这一局里替它拿着。离开这一局随总入口一起放。
    static func dice(_ look: Look, _ palette: Palette) async -> AnyObject? {
        guard let gpu = await SRDieGPU.load() else { return nil }
        let glyphs = await SRDieGlyphs.load(kind: SRDieSkin.make(look: DGLook(look), palette: DGPalette(rawValue: palette.rawValue)!).kind, device: gpu.device)
        await Task.detached(priority: .utility) { _ = SRWinKit.shared; _ = SRGroundKit.shared }.value
        return glyphs
    }
}
#endif
