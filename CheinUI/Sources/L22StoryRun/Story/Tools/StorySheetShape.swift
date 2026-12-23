import SRCore
import SRSkins
import SRStory
import SwiftUI

public extension View {
    /// 故事页里弹层的外形：离边 8 的一块，四套各一种材料，自己画顶上那一小条。放在 sheet 里面那个视图的最外层。
    /// 里面的 `storySkin` 会换成弹层自己的字色。`content`：正文量出来的高，弹层就这么高，还能拉到最高、往下拉关掉；不给就是半屏。
    /// `isFull`：正在看大图，直接到最高。
    func storySheetShape(content: CGFloat? = nil, isFull: Bool = false) -> some View { modifier(StorySheetShape(content: content, isFull: isFull)) }
}

extension StorySkin {
    /// 弹层里用的那一套：底不一样，字色跟着换。字体不变。
    var inSheet: StorySkin { StorySkin(dressing: self) }

    private init(dressing page: StorySkin) {
        let base = StorySheetFace.dress(page.base)
        look = page.look; pal = page.pal; self.base = base; bodyFont = page.bodyFont; handFont = page.handFont
        ground = Color(base.ground); ink = Color(base.ink); inkSoft = Color(base.dim); accent = Color(base.accent); isLight = base.isLight
    }
}

private struct StorySheetShape: ViewModifier {
    let content: CGFloat?, isFull: Bool
    @Environment(\.storySkin) private var skin
    /// 底下的安全区。系统算高度时不含它，要减掉。
    @State private var safeBottom: CGFloat = 0

    func body(content view: Content) -> some View {
        let face = StorySheetFace(skin.base), outline = StorySheetOutline(face: face), inset = StorySheetFace.inset
        VStack(spacing: 0) {
            RoundedRectangle(cornerRadius: face.grab.radius).fill(Color(face.ink).opacity(StorySheetFace.grabAlpha))
                .frame(width: face.grab.width, height: face.grab.height).padding(.top, StorySheetFace.grabTop)
                .accessibilityHidden(true)
            view.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        }
        .environment(\.storySkin, skin.inSheet)
        .clipShape(outline)
        .background { StorySheetPanel(face: face, skin: skin.base) }
        .padding(.horizontal, inset).padding(.bottom, inset)
        .ignoresSafeArea(.container, edges: .bottom)
        .background {
            // 键盘出来也是「安全区」，不能算进高度里。
            Color.clear.onGeometryChange(for: CGFloat.self) { $0.safeAreaInsets.bottom } action: { safeBottom = $0 }.ignoresSafeArea(.keyboard)
        }
        .presentationDetents(detents(face))
        .presentationDragIndicator(.hidden)
        .presentationCornerRadius(0)
        .presentationBackground(.clear)
    }

    /// 有正文的高就只有「正好」和「最高」两档：换页时高度变了，原来那一档不在了，系统自己落到新的那一档。
    private func detents(_ face: StorySheetFace) -> Set<PresentationDetent> {
        if isFull { return [.large] }
        guard let content, content > 0 else { return [.medium, .large] }
        return [.height(StorySheetFace.height(content: content, grab: face.grab, safeBottom: safeBottom)), .large]
    }
}

/// 这一块的边：圆角，或者纸的毛边。
struct StorySheetOutline: Shape {
    let face: StorySheetFace
    /// 毛边外面那一圈半透的纤维。
    var fringe = false
    func path(in rect: CGRect) -> Path {
        guard case .paper = face.material else { return Path(roundedRect: rect, cornerRadius: face.radius, style: .circular) }
        return StoryPoints.path(StoryTornEdge.path(width: rect.width, height: rect.height, fringe: fringe), in: rect)
    }
}

enum StoryPoints {
    static func path(_ points: [StoryTornEdge.Point], in rect: CGRect) -> Path {
        Path { p in p.addLines(points.map { CGPoint(x: rect.minX + $0.x, y: rect.minY + $0.y) }); p.closeSubpath() }
    }
}

/// 弹层的材料。
struct StorySheetPanel: View {
    let face: StorySheetFace, skin: Skin
    @Environment(\.accessibilityReduceTransparency) private var solid

    var body: some View {
        let outline = StorySheetOutline(face: face)
        ZStack {
            // 影子只画在外面，玻璃后面不能发黑。
            outline.fill(Color(face.solid)).shadow(color: Color(RGBA(0, face.shadow.alpha)), radius: face.shadow.radius / 2, y: face.shadow.y / 2)
                .mask { Rectangle().padding(-60).overlay { outline.blendMode(.destinationOut) }.compositingGroup() }
            switch face.material {
            case .glass(let rim, let dew): glass(rim, dew).clipShape(outline)
            case .paper(let lift, let vignette):
                StorySheetOutline(face: face, fringe: true).fill(Color(face.solid).opacity(0.72))
                paper(lift, vignette).clipShape(outline)
            case .card(let stripe): card(stripe, outline).clipShape(outline)
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    // MARK: 玻璃

    private func glass(_ rim: Double, _ dew: StorySheetFace.Dew) -> some View {
        let edge = RoundedRectangle(cornerRadius: face.radius)
        return ZStack {
            if solid { Color(face.solid) } else {
                Rectangle().fill(.ultraThinMaterial).environment(\.colorScheme, face.isLight ? .light : .dark)
                Color(face.fill[0])
                // 四边比中间暗一点，只有星尘有。
                if skin.look == .stardust {
                    EllipticalGradient(stops: [.init(color: Color(RGBA(0, 0)), location: 0.56), .init(color: Color(RGBA(0, 0.24)), location: 1)], center: UnitPoint(x: 0.5, y: 0.42), startRadiusFraction: 0, endRadiusFraction: 1)
                }
                if let shine = face.shine {
                    LinearGradient(stops: [.init(color: Color(shine), location: 0), .init(color: Color(RGBA(0xFFFFFF, 0)), location: 0.46)], startPoint: .top, endPoint: .bottom)
                }
                StorySheetDew(dew: dew)
            }
            if skin.look == .stardust {
                edge.strokeBorder(StoryRim.chroma, lineWidth: 1.25).opacity(rim)
            } else {
                edge.strokeBorder(StoryRim.fringe(rim), lineWidth: 1.2)
            }
        }
    }

    // MARK: 纸

    /// 和页面背后同一张纸，只画一次：高度跟着手指变的时候不重画，纸放得够高，露多少算多少。
    private func paper(_ lift: Double, _ vignette: RGBA) -> some View {
        ZStack {
            Color(face.solid)
            GeometryReader { box in
                SkinBackdrop(skin: skin, reducedMotion: true).frame(width: box.size.width, height: 960).clipped()
            }
            Color(RGBA(0xFFFFFF, lift))
            EllipticalGradient(stops: [.init(color: Color(RGBA(0, 0)), location: 0.62), .init(color: Color(vignette), location: 1)], center: UnitPoint(x: 0.5, y: 0.45), startRadiusFraction: 0, endRadiusFraction: 0.9)
        }
    }

    // MARK: 交通卡

    private func card(_ stripe: Double, _ outline: StorySheetOutline) -> some View {
        ZStack {
            LinearGradient(colors: face.fill.map { Color($0) }, startPoint: .top, endPoint: .bottom)
            StoryStripe(radius: face.radius, height: stripe).fill(Color(face.accent))
        }
    }
}

/// 顶上那道线路色，跟着圆角弯下去：整块减去往下挪了一点的自己。
private struct StoryStripe: Shape {
    let radius: Double, height: Double
    func path(in rect: CGRect) -> Path {
        let all = Path(roundedRect: rect, cornerRadius: radius, style: .circular)
        return all.subtracting(Path(roundedRect: rect.offsetBy(dx: 0, dy: height), cornerRadius: radius, style: .circular))
            .intersection(Path(CGRect(x: rect.minX, y: rect.minY, width: rect.width, height: radius + height)))
    }
}

/// 玻璃边上的彩光。
enum StoryRim {
    /// 星尘：左上青、右下橙，一圈里只亮三段。网页从 210° 起算，零点在正上方；这里零点在右边，差 90°。
    static let chroma: AngularGradient = {
        let stops: [(UInt32, Double, Double)] = [(0x00DCFF, 0, 0), (0x00DCFF, 0.9, 24), (0x5060FF, 0.8, 42), (0xBE5AFF, 0.45, 58), (0x000000, 0, 80), (0x000000, 0, 148), (0xFFB028, 0.8, 174),
                                                 (0xFF4660, 0.75, 196), (0x000000, 0, 222), (0x000000, 0, 288), (0x6EFFBE, 0.6, 318), (0x00DCFF, 0, 360)]
        return AngularGradient(stops: stops.map { .init(color: Color(RGBA($0.0, $0.1)), location: $0.2 / 360) }, center: .center, angle: .degrees(120))
    }()
    /// 末世的弹层和两套玻璃上的按钮：左上一线青，右下一线橙。
    static func fringe(_ alpha: Double) -> LinearGradient {
        LinearGradient(stops: [.init(color: Color(RGBA(0x00D6FF, alpha)), location: 0), .init(color: Color(RGBA(0x00D6FF, 0)), location: 0.3), .init(color: Color(RGBA(0xFF6E46, 0)), location: 0.7),
                               .init(color: Color(RGBA(0xFF6E46, alpha * 0.92)), location: 1)], startPoint: .topLeading, endPoint: .bottomTrailing)
    }
}

/// 末世玻璃上的水珠、霜、阳光、雾。
private struct StorySheetDew: View {
    let dew: StorySheetFace.Dew
    /// 一格多大、点在格子的哪里、点多大、多亮。
    private struct Spot { let tile: CGSize, at: CGPoint, size: CGSize, alpha: Double }
    private static let drops = [Spot(tile: CGSize(width: 61, height: 73), at: CGPoint(x: 0.22, y: 0.30), size: CGSize(width: 1.1, height: 1.6), alpha: 0.22),
                                Spot(tile: CGSize(width: 89, height: 67), at: CGPoint(x: 0.68, y: 0.62), size: CGSize(width: 1.4, height: 2.2), alpha: 0.16),
                                Spot(tile: CGSize(width: 43, height: 97), at: CGPoint(x: 0.44, y: 0.82), size: CGSize(width: 0.9, height: 1.3), alpha: 0.2),
                                Spot(tile: CGSize(width: 113, height: 101), at: CGPoint(x: 0.84, y: 0.18), size: CGSize(width: 1.8, height: 2.6), alpha: 0.14)]
    private static let frost = [Spot(tile: CGSize(width: 47, height: 53), at: CGPoint(x: 0.22, y: 0.30), size: CGSize(width: 1, height: 1), alpha: 0.2),
                                Spot(tile: CGSize(width: 71, height: 61), at: CGPoint(x: 0.68, y: 0.62), size: CGSize(width: 1.3, height: 1.3), alpha: 0.16),
                                Spot(tile: CGSize(width: 37, height: 89), at: CGPoint(x: 0.44, y: 0.82), size: CGSize(width: 0.8, height: 0.8), alpha: 0.2)]

    var body: some View {
        switch dew {
        case .none: EmptyView()
        case .drops: spots(Self.drops)
        case .frost: spots(Self.frost)
        case .glare: glow(0xFFE2AA, 0.3, UnitPoint(x: 0.88, y: -0.06), 0.62)
        case .mist: ZStack { glow(0xFFECD2, 0.5, UnitPoint(x: 0.2, y: 1.1), 0.6); glow(0xFFFFFF, 0.6, UnitPoint(x: 0.9, y: -0.1), 0.6) }
        }
    }

    private func glow(_ color: UInt32, _ alpha: Double, _ at: UnitPoint, _ reach: Double) -> some View {
        EllipticalGradient(stops: [.init(color: Color(RGBA(color, alpha)), location: 0), .init(color: Color(RGBA(color, 0)), location: 1)], center: at, startRadiusFraction: 0, endRadiusFraction: reach)
    }

    private func spots(_ all: [Spot]) -> some View {
        Canvas { context, size in
            for spot in all {
                var path = Path()
                for x in stride(from: spot.tile.width * spot.at.x, to: size.width, by: spot.tile.width) {
                    for y in stride(from: spot.tile.height * spot.at.y, to: size.height, by: spot.tile.height) {
                        path.addEllipse(in: CGRect(x: x - spot.size.width, y: y - spot.size.height, width: spot.size.width * 2, height: spot.size.height * 2))
                    }
                }
                // 网页的点是中间亮、边上化掉，平均下来约六成。
                context.fill(path, with: .color(Color(RGBA(0xFFFFFF, spot.alpha * 0.6))))
            }
        }
    }
}

#if DEBUG
#Preview("四套外形") {
    ScrollView(.horizontal) {
        HStack(spacing: 0) {
            ForEach(Look.allCases, id: \.self) { look in
                let skin = StorySkin(look)
                Color.clear.frame(width: 390, height: 420).storySheetShape().background { SkinBackdrop(skin: skin.base, reducedMotion: true) }.environment(\.storySkin, skin)
            }
        }
    }
}
#endif
