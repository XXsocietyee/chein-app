import SRCore
import SRSkins
import SRStory
import SwiftUI

/// 故事页的底：跟着往下读慢慢走。滚动时只重画这一层，正文不跟着重排。
struct StoryPageBackdrop: View {
    let model: StoryPageModel
    let chapter: Int
    let still: Bool, paused: Bool, dice: Bool, artwork: URL?
    @Environment(\.storySkin) private var skin

    var body: some View {
        SkinBackdrop(skin: skin.base, reducedMotion: still,
                     place: BackdropPlace(chapter: max(0, chapter - 1), scrolled: still ? 0 : model.shownOffset, credited: false,
                                          city: SkinScene.Street.reading(dice: dice, chapter: artwork, topic: nil)), isPaused: paused)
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
            ForEach(0..<count, id: \.self) { _ in Canvas(renderer: stamp).frame(width: 22, height: 22).rotationEffect(.degrees(-8)) }
        }
        .opacity(0.92)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    /// 和章节封面那枚一样：字、边框、没吃上印泥的小点都是从红里挖掉的，右下角磨浅。
    private func stamp(_ context: inout GraphicsContext, _ box: CGSize) {
        let side = Double(box.width), shape = StoryGateBrush.sealShape(), cells = StoryGateBrush.sealCells(2)
        context.drawLayer { layer in
            var block = Path()
            block.addLines(shape.edge.map { CGPoint(x: $0.x * side, y: $0.y * side) })
            block.closeSubpath()
            layer.fill(block, with: .color(StoryPaint.seal))
            layer.blendMode = .destinationOut
            for (i, glyph) in ["城", "印"].enumerated() {
                layer.draw(Text(verbatim: glyph).font(skin.brush(side * 0.35, weight: .black)).foregroundStyle(.black), at: CGPoint(x: cells[i].x * side, y: cells[i].y * side))
            }
            layer.stroke(Path(CGRect(x: side * 0.114, y: side * 0.114, width: side * 0.772, height: side * 0.772)), with: .color(.black), lineWidth: side * 0.025)
            for gap in shape.gaps { layer.fill(Path(ellipseIn: CGRect(x: (gap.at.x - gap.radius) * side, y: (gap.at.y - gap.radius) * side, width: gap.radius * side * 2, height: gap.radius * side * 2)), with: .color(.black)) }
            layer.fill(Path(CGRect(x: 0, y: 0, width: side, height: side)), with: .radialGradient(Gradient(colors: [.black.opacity(0.55), .clear]), center: CGPoint(x: side * 0.9, y: side * 0.9), startRadius: 0, endRadius: side * 0.5))
        }
    }
}
