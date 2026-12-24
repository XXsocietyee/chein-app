import SRCore
import SRSkins
import SwiftUI

/// 返回钮的样子，数是网页上量的（`.cb`）：42 见方，离左边 16、离安全区 6；城市是右上、左下各切掉 8 的方块。
/// 出发页、故事页、题里都用这一个。
public struct StoryBackFace {
    public static let size: CGFloat = 42, left: CGFloat = 16, top: CGFloat = 6
    public let look: Look, palette: Palette
    public init(look: Look, palette: Palette) { self.look = look; self.palette = palette }

    public var tint: RGBA {
        let skin = Skin.of(look, palette)
        switch look {
        case .paper: return skin.isLight ? RGBA(0xFFFCF4, 0.7) : RGBA(0x3E3933, 0.82)
        case .cyber: return RGBA(0x19F0FF, 0.1)
        case .stardust, .survival: return skin.glass
        }
    }
    public var fill: Color { Color(.sRGB, red: tint.r, green: tint.g, blue: tint.b, opacity: tint.a) }
    public var shape: AnyShape { look == .cyber ? AnyShape(StoryCutSquare()) : AnyShape(Circle()) }
}

/// 画出来的返回钮，42 见方。`bare`：圆点选择题的颜色铺满整屏时，网页去掉底，只留箭头。
public struct StoryBackMark: View {
    private let face: StoryBackFace, ink: Color, bare: Bool
    public init(face: StoryBackFace, ink: Color, bare: Bool = false) { self.face = face; self.ink = ink; self.bare = bare }

    public var body: some View {
        Image(systemName: "chevron.backward")
            .font(.system(size: 15, weight: .semibold))
            .foregroundStyle(ink)
            .frame(width: StoryBackFace.size, height: StoryBackFace.size)
            .background {
                if !bare { StoryFaceGround(shape: face.shape, fill: face.fill, solid: Color(Skin.of(face.look, face.palette).ground), isLight: Skin.of(face.look, face.palette).isLight) }
            }
    }
}

/// 顶上那几个圆的底：糊住后面，再盖一层主题的色。「降低透明度」时先垫实底。
struct StoryFaceGround: View {
    let shape: AnyShape, fill: Color, solid: Color, isLight: Bool
    @Environment(\.accessibilityReduceTransparency) private var isSolid
    var body: some View {
        ZStack {
            if isSolid { shape.fill(solid) } else { shape.fill(.ultraThinMaterial) }
            shape.fill(fill)
        }
        // 磨砂跟主题走，不跟手机：手机开着浅色时，深色主题里会变成白底白箭头
        .environment(\.colorScheme, isLight ? .light : .dark)
    }
}

private struct StoryCutSquare: Shape {
    func path(in rect: CGRect) -> Path {
        let cut: CGFloat = 8
        var path = Path()
        path.move(to: CGPoint(x: rect.minX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX - cut, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY + cut))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.minX + cut, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.minX, y: rect.maxY - cut))
        path.closeSubpath()
        return path
    }
}
