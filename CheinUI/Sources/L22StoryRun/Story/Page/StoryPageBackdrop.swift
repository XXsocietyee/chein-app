import SRCore
import SRSkins
import SwiftUI

/// 故事页的底：跟着往下读慢慢走。滚动时只重画这一层，正文不跟着重排。
struct StoryPageBackdrop: View {
    let model: StoryPageModel
    let chapter: Int
    let still: Bool, paused: Bool
    @Environment(\.storySkin) private var skin

    var body: some View {
        SkinBackdrop(skin: skin.base, reducedMotion: still,
                     place: BackdropPlace(chapter: max(0, chapter - 1), scrolled: still ? 0 : model.shownOffset, credited: false), isPaused: paused)
            .ignoresSafeArea()
            .accessibilityHidden(true)
    }
}

/// 纸本的红印：走完一站盖一方。只是痕迹，旁白不念，也点不到。
struct StorySeals: View {
    let count: Int
    @Environment(\.storySkin) private var skin

    var body: some View {
        HStack(spacing: 4) {
            ForEach(0..<count, id: \.self) { _ in
                RoundedRectangle(cornerRadius: 1.5)
                    .fill(StoryPaint.seal)
                    .overlay { RoundedRectangle(cornerRadius: 1).strokeBorder(skin.ground.opacity(0.8), lineWidth: 0.8).padding(1.8) }
                    .overlay {
                        Text(verbatim: "城印").font(skin.fixedBody(7.5)).fontWeight(.bold).foregroundStyle(skin.ground.opacity(0.9))  // 验收放行 S17：红印上刻的字，是图案，旁白不念
                            .frame(width: 9).multilineTextAlignment(.center).lineSpacing(-1)
                    }
                    .frame(width: 22, height: 22)
                    .rotationEffect(.degrees(-8))
            }
        }
        .opacity(0.92)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}
