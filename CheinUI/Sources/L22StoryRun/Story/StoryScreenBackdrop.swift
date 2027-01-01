import SRCore
import SRSkins
import SwiftUI

/// 整屏的主题背景，给这个目标外面的页面用（普通主题的题面）。
public struct StoryScreenBackdrop: View {
    let look: Look, palette: Palette
    @Environment(\.accessibilityReduceMotion) private var reduced
    @Environment(\.storyStill) private var still

    public init(look: Look, palette: Palette) { self.look = look; self.palette = palette }

    public var body: some View {
        SkinBackdrop(skin: Skin.of(look, palette), reducedMotion: reduced || still, place: BackdropPlace(credited: false))
    }
}

#Preview("题后面的背景") { StoryScreenBackdrop(look: .survival, palette: .standard) }
